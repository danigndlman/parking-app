import SceneKit
import SwiftUI

/// The driver's car as a real 3D model on a clear background. It is seen from
/// the same angle as the map, so it can be turned to follow the road.
struct CarModelView: UIViewRepresentable {
    let style: CarStyle
    /// Direction of travel in degrees, clockwise from the top of the screen.
    var heading: Double
    /// The map's tilt: 0 looks straight down, 90 along the ground.
    var pitch: Double

    func makeCoordinator() -> CarScene { CarScene() }

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.scene = context.coordinator.scene
        view.pointOfView = context.coordinator.camera
        view.backgroundColor = .clear
        view.isOpaque = false
        view.antialiasingMode = .multisampling4X
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = false
        context.coordinator.turn(to: heading, animated: false)
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        context.coordinator.paint(style)
        context.coordinator.tilt(to: pitch)
        context.coordinator.turn(to: heading, animated: true)
    }
}

@MainActor
final class CarScene {
    let scene = SCNScene()
    let camera = SCNNode()
    private let car: SCNNode
    private let paintMaterial: SCNMaterial
    private var angle = 0.0

    /// The car facing the viewer, and the material that carries its colour.
    static func model() -> (node: SCNNode, paint: SCNMaterial) {
        let paint = SCNMaterial()
        paint.lightingModel = .physicallyBased
        paint.roughness.contents = 0.38
        paint.metalness.contents = 0.12
        paint.clearCoat.contents = 1.0
        paint.clearCoatRoughness.contents = 0.06
        let car = SCNNode()
        for part in CarMesh.parts { car.addChildNode(node(for: part, paint: paint)) }
        return (car, paint)
    }

    init() {
        (car, paintMaterial) = CarScene.model()
        car.addChildNode(shadow())
        scene.rootNode.addChildNode(car)

        camera.camera = SCNCamera()
        camera.camera?.fieldOfView = 22
        camera.camera?.zNear = 1
        scene.rootNode.addChildNode(camera)
        scene.lightingEnvironment.contents = CarScene.studio()
        scene.lightingEnvironment.intensity = 1.1
        addLight(.directional, intensity: 900, from: SCNVector3(-3, 6, 3))
        addLight(.directional, intensity: 300, from: SCNVector3(4, 3, -4))
    }

    func paint(_ style: CarStyle) {
        paintMaterial.diffuse.contents = style.paint
    }

    func tilt(to pitch: Double) {
        let elevation = Float(min(90, max(6, 90 - pitch)) * .pi / 180)
        let distance: Float = 15
        camera.position = SCNVector3(0, 0.6 + distance * sin(elevation), distance * cos(elevation))
        camera.eulerAngles = SCNVector3(-elevation, 0, 0)
    }

    /// Takes the short way round, so that 359° to 1° is a small turn.
    func turn(to heading: Double, animated: Bool) {
        var change = (heading - angle).truncatingRemainder(dividingBy: 360)
        if change > 180 { change -= 360 }
        if change < -180 { change += 360 }
        angle += change
        SCNTransaction.begin()
        SCNTransaction.animationDuration = animated ? 0.25 : 0
        // The model faces the viewer; at 0° it must face away, up the road.
        car.eulerAngles = SCNVector3(0, Float(.pi - angle * .pi / 180), 0)
        SCNTransaction.commit()
    }

    private static func node(for part: CarMesh.Part, paint: SCNMaterial) -> SCNNode {
        let geometry = part.geometry()
        if part.isPaint {
            geometry.materials = [paint]
        } else {
            let material = SCNMaterial()
            material.lightingModel = part.glows ? .constant : .physicallyBased
            material.diffuse.contents = part.uiColor
            if !part.glows {
                material.roughness.contents = part.roughness
                material.metalness.contents = part.metalness
            }
            geometry.materials = [material]
        }
        return SCNNode(geometry: geometry)
    }

    /// What the paint reflects: sky above, ground below and soft lamps, wrapped round the car.
    static func studio() -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: 512, height: 256), format: format).image { context in
            let colours = [UIColor(white: 1, alpha: 1), UIColor(red: 0.72, green: 0.82, blue: 0.93, alpha: 1),
                           UIColor(red: 0.42, green: 0.46, blue: 0.52, alpha: 1), UIColor(white: 0.22, alpha: 1)]
            if let gradient = CGGradient(colorsSpace: nil, colors: colours.map(\.cgColor) as CFArray,
                                         locations: [0, 0.47, 0.53, 1]) {
                context.cgContext.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: 256), options: [])
            }
            UIColor.white.setFill()
            for lamp in [CGRect(x: 40, y: 44, width: 90, height: 34), CGRect(x: 230, y: 30, width: 130, height: 30),
                         CGRect(x: 420, y: 52, width: 60, height: 40)] {
                UIBezierPath(roundedRect: lamp, cornerRadius: 10).fill()
            }
        }
    }

    private func shadow() -> SCNNode {
        let size = CGSize(width: 128, height: 128)
        let picture = UIGraphicsImageRenderer(size: size).image { context in
            let colours = [UIColor.black.withAlphaComponent(0.5).cgColor, UIColor.clear.cgColor]
            guard let gradient = CGGradient(colorsSpace: nil, colors: colours as CFArray,
                                            locations: [0.3, 1]) else { return }
            let middle = CGPoint(x: 64, y: 64)
            context.cgContext.drawRadialGradient(gradient, startCenter: middle, startRadius: 0,
                                                 endCenter: middle, endRadius: 64, options: [])
        }
        let plane = SCNPlane(width: 2.9, height: 5.4)
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.diffuse.contents = picture
        material.writesToDepthBuffer = false
        plane.materials = [material]
        let node = SCNNode(geometry: plane)
        node.eulerAngles = SCNVector3(-Float.pi / 2, 0, 0)
        node.position = SCNVector3(0, 0.02, 0)
        node.renderingOrder = -1
        return node
    }

    private func addLight(_ type: SCNLight.LightType, intensity: CGFloat, from position: SCNVector3) {
        let node = SCNNode()
        node.light = SCNLight()
        node.light?.type = type
        node.light?.intensity = intensity
        node.position = position
        node.look(at: SCNVector3(0, 0, 0))
        scene.rootNode.addChildNode(node)
    }
}

/// The car's shape, exported from `design/car.js` to `car.json`.
enum CarMesh {
    struct Part: Decodable {
        let color: String
        let isPaint: Bool
        let glows: Bool
        let roughness: Double
        let metalness: Double
        let count: Int
        let positions: Data
        let normals: Data

        var uiColor: UIColor {
            let value = Int(color, radix: 16) ?? 0
            return UIColor(red: CGFloat(value >> 16 & 255) / 255, green: CGFloat(value >> 8 & 255) / 255,
                           blue: CGFloat(value & 255) / 255, alpha: 1)
        }

        func geometry() -> SCNGeometry {
            func source(_ data: Data, _ semantic: SCNGeometrySource.Semantic) -> SCNGeometrySource {
                SCNGeometrySource(data: data, semantic: semantic, vectorCount: count,
                                  usesFloatComponents: true, componentsPerVector: 3,
                                  bytesPerComponent: 4, dataOffset: 0, dataStride: 12)
            }
            let order = (0..<Int32(count)).map { $0 }
            return SCNGeometry(sources: [source(positions, .vertex), source(normals, .normal)],
                               elements: [SCNGeometryElement(indices: order, primitiveType: .triangles)])
        }
    }

    static let parts: [Part] = {
        guard let url = Bundle.main.url(forResource: "car", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let parts = try? JSONDecoder().decode([Part].self, from: data) else {
            assertionFailure("car.json is missing or damaged")
            return []
        }
        return parts
    }()
}
