import SceneKit
import SwiftUI

/// The driver's car in a real 3D parking bay, between other parked cars. With `drivesIn` it
/// comes along the street and turns into the bay.
struct BayScene: UIViewRepresentable {
    let car: CarStyle
    var drivesIn = false

    func makeCoordinator() -> BayStage { BayStage() }

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.scene = context.coordinator.scene
        view.pointOfView = context.coordinator.camera
        view.backgroundColor = UIColor(named: "Panel")
        view.antialiasingMode = .multisampling4X
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = false
        context.coordinator.paint(car)
        if drivesIn, !UIAccessibility.isReduceMotionEnabled { context.coordinator.driveIn() }
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) { context.coordinator.paint(car) }
}

@MainActor
final class BayStage {
    let scene = SCNScene()
    let camera = SCNNode()
    private let car = CarScene.model()
    private static let bay: Float = 2.7

    init() {
        scene.background.contents = UIColor(named: "Panel")
        scene.lightingEnvironment.contents = CarScene.studio()
        scene.lightingEnvironment.intensity = 0.9
        scene.fogColor = UIColor(named: "Panel") ?? .black
        scene.fogStartDistance = 15
        scene.fogEndDistance = 34
        scene.rootNode.addChildNode(car.node)
        car.node.eulerAngles.y = .pi
        addGround()
        addNeighbours()
        addLight()
        camera.camera = SCNCamera()
        // The same width of the car park in a low picture and on a whole screen.
        camera.camera?.projectionDirection = .horizontal
        camera.camera?.fieldOfView = 54
        camera.camera?.wantsHDR = false
        camera.position = SCNVector3(6.4, 5.6, 9.4)
        camera.look(at: SCNVector3(-0.2, 0.35, 0.2))
        scene.rootNode.addChildNode(camera)
    }

    func paint(_ style: CarStyle) { car.paint.diffuse.contents = style.paint }

    /// Along the street from the right, then into the bay, slower and slower.
    func driveIn() {
        let points = [SIMD2<Float>(17, 7), SIMD2<Float>(3.2, 7.4), SIMD2<Float>(0, 6.4), SIMD2<Float>(0, 0)]
        func place(_ t: Float) -> SIMD2<Float> {
            let u = 1 - t
            let a = points[0] * (u * u * u) + points[1] * (3 * u * u * t)
            return a + points[2] * (3 * u * t * t) + points[3] * (t * t * t)
        }
        let time = Motion.time(2.4)
        car.node.runAction(.customAction(duration: time) { node, elapsed in
            let share = min(1, Float(elapsed / time))
            let t = 1 - pow(1 - share, 2.4)
            let here = place(t)
            let way = place(min(1, t + 0.01)) - place(max(0, t - 0.01))
            node.position = SCNVector3(here.x, 0, here.y)
            if simd_length(way) > 0.001 { node.eulerAngles.y = atan2(way.x, way.y) }
        })
        let end = camera.position
        camera.position = SCNVector3(9.6, 7.6, 14)
        let look = SCNLookAtConstraint(target: scene.rootNode)
        look.isGimbalLockEnabled = true
        camera.constraints = [look]
        let approach = SCNAction.move(to: end, duration: Motion.time(2.8))
        approach.timingMode = .easeOut
        camera.runAction(approach)
    }

    private func addGround() {
        // Not SCNFloor: it reports an error for every frame. The fog hides the edge of this one.
        let ground = SCNPlane(width: 120, height: 120)
        ground.firstMaterial = plain(UIColor(red: 0.2, green: 0.22, blue: 0.25, alpha: 1), roughness: 0.95)
        let floor = SCNNode(geometry: ground)
        floor.eulerAngles.x = -.pi / 2
        scene.rootNode.addChildNode(floor)
        for index in -3...4 {
            let line = box(0.12, 0.012, 5.2, .paint)
            line.position = SCNVector3((Float(index) - 0.5) * BayStage.bay, 0.006, 0.1)
            scene.rootNode.addChildNode(line)
        }
        // The kerb at the head of the bays: blue and white, where parking is allowed.
        for index in -9...9 {
            let block = box(1.2, 0.17, 0.34, index.isMultiple(of: 2) ? .curb : .paint)
            block.position = SCNVector3(Float(index) * 1.2, 0.085, -2.95)
            scene.rootNode.addChildNode(block)
        }
        let pavement = box(23, 0.16, 5, UIColor(red: 0.42, green: 0.44, blue: 0.46, alpha: 1))
        pavement.position = SCNVector3(0, 0.08, -5.65)
        scene.rootNode.addChildNode(pavement)
    }

    private func addNeighbours() {
        let colours: [(Int, UIColor)] = [(-2, UIColor(white: 0.62, alpha: 1)), (-1, UIColor(red: 0.2, green: 0.25, blue: 0.32, alpha: 1)),
                                         (1, UIColor(white: 0.86, alpha: 1)), (3, UIColor(red: 0.35, green: 0.12, blue: 0.13, alpha: 1))]
        for (bay, colour) in colours {
            let other = CarScene.model()
            other.paint.diffuse.contents = colour
            other.node.position = SCNVector3(Float(bay) * BayStage.bay, 0, bay.isMultiple(of: 2) ? 0.15 : -0.1)
            other.node.eulerAngles.y = bay == 1 ? 0 : .pi
            scene.rootNode.addChildNode(other.node)
        }
    }

    private func addLight() {
        let sun = SCNNode()
        sun.light = SCNLight()
        sun.light?.type = .directional
        sun.light?.intensity = 950
        sun.light?.castsShadow = true
        sun.light?.shadowRadius = 5
        sun.light?.shadowSampleCount = 8
        sun.light?.shadowColor = UIColor.black.withAlphaComponent(0.45)
        sun.light?.orthographicScale = 14
        sun.position = SCNVector3(-6, 12, 7)
        sun.look(at: SCNVector3(0, 0, 0))
        scene.rootNode.addChildNode(sun)
    }

    private func box(_ width: CGFloat, _ height: CGFloat, _ length: CGFloat, _ colour: UIColor) -> SCNNode {
        let shape = SCNBox(width: width, height: height, length: length, chamferRadius: min(height, 0.05) / 2)
        shape.firstMaterial = plain(colour, roughness: 0.8)
        return SCNNode(geometry: shape)
    }

    private func plain(_ colour: UIColor, roughness: Double) -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .physicallyBased
        material.diffuse.contents = colour
        material.roughness.contents = roughness
        return material
    }
}
