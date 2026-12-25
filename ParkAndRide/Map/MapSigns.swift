import MapKit
import ParkingCore
import SceneKit
import SwiftUI
import UIKit

extension UIColor {
    static let asphalt = UIColor(named: "Panel") ?? .black
    static let paint = UIColor(named: "Paint") ?? .white
    static let curb = UIColor(named: "CurbBlue") ?? .systemBlue
    static let ink = UIColor(named: "Ink") ?? .black
    static let pin = UIColor(named: "Pin") ?? .systemOrange
}

extension ParkingLevel {
    var uiFill: UIColor {
        switch self {
        case .open: return UIColor(named: "LevelOpen") ?? .systemGreen
        case .few: return UIColor(named: "LevelFew") ?? .systemOrange
        case .full: return UIColor(named: "LevelFull") ?? .systemRed
        }
    }

    var uiInk: UIColor { self == .few ? .ink : .white }
}

// MARK: - Parking signs

final class PinAnnotation: NSObject, MKAnnotation {
    @objc dynamic var coordinate: CLLocationCoordinate2D
    var pin: MapPin
    let order: Int

    init(_ pin: MapPin, order: Int) {
        self.pin = pin
        self.order = order
        coordinate = pin.coordinate.clCoordinate
    }
}

/// The pin of the logo in the colour of the level. The chosen one is larger, with a plate that
/// says more.
final class PinView: MKAnnotationView {
    static let reuse = "pin"
    private let drop = CAShapeLayer()
    private let disc = UIView()
    private let icon = UIImageView()
    private let plate = UIView()
    private let label = UILabel()

    override init(annotation: MKAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        drop.strokeColor = UIColor.white.cgColor
        drop.shadowColor = UIColor.black.cgColor
        drop.shadowOpacity = 0.3
        drop.shadowRadius = 3
        drop.shadowOffset = CGSize(width: 0, height: 2)
        disc.backgroundColor = .white
        icon.contentMode = .center
        plate.backgroundColor = .asphalt
        plate.layer.borderColor = UIColor.white.cgColor
        plate.layer.borderWidth = 2
        plate.layer.cornerRadius = 11
        plate.layer.cornerCurve = .continuous
        label.font = .app(size: 18, .bold)
        label.textColor = .paint
        label.textAlignment = .center
        label.lineBreakMode = .byTruncatingTail
        plate.addSubview(label)
        addSubview(plate)
        layer.addSublayer(drop)
        addSubview(disc)
        disc.addSubview(icon)
        isAccessibilityElement = true
        accessibilityTraits = .button
        collisionMode = .rectangle
        displayPriority = .required
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func prepareForReuse() {
        super.prepareForReuse()
        transform = .identity
        alpha = 1
    }

    func show(_ pin: MapPin, animated: Bool) {
        accessibilityLabel = pin.label
        zPriority = pin.isChosen ? .max : pin.level == nil ? .min : .defaultUnselected
        // The camera may be moving, and UIKit would stretch the pin along with it.
        UIView.performWithoutAnimation { arrange(pin) }
        guard animated, pin.isChosen, !UIAccessibility.isReduceMotionEnabled else { return }
        // A small hop, with the tip on the place.
        UIView.performWithoutAnimation {
            transform = CGAffineTransform(translationX: 0, y: bounds.height * 0.2).scaledBy(x: 0.6, y: 0.6)
        }
        UIView.animate(withDuration: Motion.time(0.5), delay: 0, usingSpringWithDamping: 0.6, initialSpringVelocity: 0,
                       options: [.allowUserInteraction, .beginFromCurrentState]) { self.transform = .identity }
    }

    private func arrange(_ pin: MapPin) {
        let fill = pin.isTaken ? UIColor.systemGray : pin.level?.uiFill ?? .curb
        // A known level is large and carries its sign; the others stay in the background.
        let level = pin.isTaken ? nil : pin.level
        let width: CGFloat = pin.isChosen ? 54 : level == nil ? 19 : 40
        let height = (width * 1.32).rounded()
        label.text = pin.isChosen ? pin.text : nil
        let textWidth = label.text == nil ? 0 : min(170, label.sizeThatFits(CGSize(width: 400, height: 40)).width.rounded(.up))
        // The plate reaches out to both sides, so that the tip stays in the middle.
        let side = textWidth > 0 ? textWidth + 18 : 0
        let whole = width + side * 2
        bounds = CGRect(x: 0, y: 0, width: whole, height: height)
        centerOffset = CGPoint(x: 0, y: -height / 2)
        let head = CGRect(x: side, y: 0, width: width, height: height)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        drop.path = PinShape().path(in: head).cgPath
        drop.shadowPath = drop.path
        drop.fillColor = fill.cgColor
        drop.lineWidth = pin.isChosen ? 3 : 1.5
        CATransaction.commit()
        let hole = width * 0.64
        disc.frame = CGRect(x: head.midX - hole / 2, y: (width - hole) / 2, width: hole, height: hole)
        // A square sign for a car park, a round one for a street.
        disc.layer.cornerRadius = pin.isCarPark ? hole * 0.24 : hole / 2
        icon.frame = disc.bounds
        icon.image = UIImage(systemName: level?.symbol ?? (pin.isCarPark ? "parkingsign" : "road.lanes"),
                             withConfiguration: UIImage.SymbolConfiguration(pointSize: hole * (level == nil ? 0.56 : 0.64),
                                                                            weight: level == nil ? .heavy : .black))
        icon.tintColor = pin.level == .few && !pin.isTaken ? .ink : fill
        plate.isHidden = textWidth == 0
        let isRightToLeft = effectiveUserInterfaceLayoutDirection == .rightToLeft
        plate.frame = CGRect(x: isRightToLeft ? 0 : head.midX, y: width / 2 - 18, width: side + width / 2, height: 36)
        label.frame = CGRect(x: isRightToLeft ? 8 : width / 2 + 4, y: 0, width: textWidth + 4, height: 36)
    }

    /// Grows out of the ground.
    func land(after delay: Double) {
        guard !UIAccessibility.isReduceMotionEnabled else { return }
        let low = CGAffineTransform(translationX: 0, y: bounds.height / 2).scaledBy(x: 0.05, y: 0.05)
        UIView.performWithoutAnimation {
            transform = low
            alpha = 0
        }
        UIView.animate(withDuration: Motion.time(0.5), delay: Motion.time(delay), usingSpringWithDamping: 0.65,
                       initialSpringVelocity: 0, options: .allowUserInteraction) {
            self.transform = .identity
            self.alpha = 1
        }
    }
}

// MARK: - Several ways

final class WayTagAnnotation: NSObject, MKAnnotation {
    let tag: WayTag
    var coordinate: CLLocationCoordinate2D { tag.coordinate.clCoordinate }

    init(_ tag: WayTag) { self.tag = tag }
}

/// The time of a way, beside its road. The chosen one is white.
final class WayTagView: MKAnnotationView {
    static let reuse = "way"
    private let plate = UILabel()

    override init(annotation: MKAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        plate.font = .app(size: 18, .bold)
        plate.textAlignment = .center
        plate.layer.cornerRadius = 11
        plate.layer.cornerCurve = .continuous
        plate.layer.borderWidth = 2
        plate.clipsToBounds = true
        addSubview(plate)
        isAccessibilityElement = true
        displayPriority = .required
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func show(_ tag: WayTag) {
        plate.text = tag.text
        plate.textColor = tag.isChosen ? .ink : .paint
        plate.backgroundColor = tag.isChosen ? .paint : .asphalt
        plate.layer.borderColor = (tag.isChosen ? UIColor.curb : .paint).cgColor
        let width = plate.sizeThatFits(CGSize(width: 200, height: 40)).width.rounded(.up) + 22
        // Larger than the plate, for the finger.
        bounds = CGRect(x: 0, y: 0, width: max(48, width), height: 48)
        plate.frame = CGRect(x: (bounds.width - width) / 2, y: 6, width: width, height: 36)
        zPriority = tag.isChosen ? .defaultSelected : .defaultUnselected
        accessibilityLabel = tag.text
        accessibilityIdentifier = "way.\(tag.index)"
        accessibilityTraits = tag.isChosen ? [.button, .selected] : .button
    }
}

// MARK: - Other places

final class PlaceAnnotation: NSObject, MKAnnotation {
    enum Kind { case destination, parkedCar, waves }
    let kind: Kind
    let place: Coordinate
    var coordinate: CLLocationCoordinate2D { place.clCoordinate }

    init(_ kind: Kind, at place: Coordinate) {
        self.kind = kind
        self.place = place
    }
}

/// The destination's flag, the parked car, or the waves of a search.
final class PlaceView: MKAnnotationView {
    static let reuse = "place"

    override init(annotation: MKAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        isEnabled = false
        displayPriority = .required
        isUserInteractionEnabled = false
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func show(_ kind: PlaceAnnotation.Kind) {
        subviews.forEach { $0.removeFromSuperview() }
        layer.sublayers?.forEach { $0.removeFromSuperlayer() }
        switch kind {
        case .destination: badge("flag.fill", .paint, .ink)
        case .parkedCar: badge("car.fill", .asphalt, .paint)
        case .waves: waves()
        }
    }

    private func badge(_ symbol: String, _ fill: UIColor, _ ink: UIColor) {
        let view = UIImageView(image: UIImage(systemName: symbol, withConfiguration:
            UIImage.SymbolConfiguration(pointSize: 16, weight: .bold)))
        view.contentMode = .center
        view.tintColor = ink
        view.backgroundColor = fill
        view.frame = CGRect(x: 0, y: 0, width: 38, height: 38)
        view.layer.cornerRadius = 19
        view.layer.borderWidth = 2.5
        view.layer.borderColor = ink.cgColor
        bounds = view.frame
        addSubview(view)
        zPriority = .defaultSelected
    }

    /// Drawn by the system between frames, so they stay smooth while the app is busy searching.
    private func waves() {
        bounds = CGRect(x: 0, y: 0, width: 440, height: 440)
        zPriority = .min
        guard !UIAccessibility.isReduceMotionEnabled else { return }
        for index in 0..<3 {
            let ring = CAShapeLayer()
            ring.frame = bounds
            ring.path = UIBezierPath(ovalIn: bounds.insetBy(dx: 4, dy: 4)).cgPath
            ring.fillColor = UIColor.curb.withAlphaComponent(0.1).cgColor
            ring.strokeColor = UIColor.curb.cgColor
            ring.lineWidth = 3
            ring.opacity = 0
            layer.addSublayer(ring)
            let grow = CABasicAnimation(keyPath: "transform")
            grow.fromValue = CATransform3DMakeScale(0.08, 0.055, 1) // flat, as if on the ground
            grow.toValue = CATransform3DMakeScale(1, 0.7, 1)
            let fade = CABasicAnimation(keyPath: "opacity")
            fade.fromValue = 0.9
            fade.toValue = 0
            let both = CAAnimationGroup()
            both.animations = [grow, fade]
            both.duration = Motion.time(2.1)
            both.beginTime = CACurrentMediaTime() + Motion.time(Double(index) * 0.7)
            both.repeatCount = .infinity
            both.timingFunction = CAMediaTimingFunction(name: .easeOut)
            both.isRemovedOnCompletion = false
            ring.add(both, forKey: "wave")
        }
    }
}

// MARK: - The driver's car

final class CarAnnotation: NSObject, MKAnnotation {
    @objc dynamic var coordinate = CLLocationCoordinate2D()
    var isOnMap = false
    var view: CarView?
}

final class CarView: MKAnnotationView {
    let scene = CarScene()

    init(annotation: MKAnnotation?, isLarge: Bool) {
        super.init(annotation: annotation, reuseIdentifier: nil)
        let size: CGFloat = isLarge ? 176 : 112
        bounds = CGRect(x: 0, y: 0, width: size, height: size)
        let picture = SCNView(frame: bounds)
        picture.scene = scene.scene
        picture.pointOfView = scene.camera
        picture.backgroundColor = .clear
        picture.isOpaque = false
        picture.antialiasingMode = .multisampling4X
        addSubview(picture)
        isEnabled = false
        isUserInteractionEnabled = false
        isAccessibilityElement = false
        displayPriority = .required
        zPriority = .defaultSelected
    }

    required init?(coder: NSCoder) { fatalError("not used") }
}
