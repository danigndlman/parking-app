import MapKit
import ParkingCore
import SwiftUI

/// The one map of the app. It uses MapKit's own view, because the car and the camera move with
/// every frame, and SwiftUI would rebuild the whole screen each time.
struct RoadMap: UIViewRepresentable {
    let contents: MapContents
    var shot: MapShot?
    /// Set while driving: the map then follows the car.
    var drive: NavigationSession?
    /// False after the driver has moved the map while driving.
    var isFollowing = true
    /// Parts of the screen covered by panels.
    var insets = EdgeInsets()
    var select: (String) -> Void = { _ in }
    var chooseWay: (Int) -> Void = { _ in }
    /// Called with the new middle after the map has been moved, and with whether a finger did it.
    var moved: (Coordinate, Bool) -> Void = { _, _ in }

    func makeCoordinator() -> RoadMapDirector { RoadMapDirector() }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        // Flat ground: over real hills the lines on the streets sink into the road here and there.
        let look = MKStandardMapConfiguration(elevationStyle: .flat, emphasisStyle: .muted)
        look.pointOfInterestFilter = .excludingAll
        map.preferredConfiguration = look
        map.showsCompass = false
        map.showsUserLocation = false
        map.isPitchEnabled = true
        // Until the driver's place is known. MapKit would start with a map of the world.
        map.camera = MKMapCamera(lookingAtCenter: CLLocationCoordinate2D(latitude: 32.07, longitude: 34.79),
                                 fromDistance: 9_000, pitch: 45, heading: 0)
        context.coordinator.attach(to: map)
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        map.layoutMargins = UIEdgeInsets(top: insets.top, left: 10, bottom: insets.bottom, right: 10)
        context.coordinator.select = select
        context.coordinator.chooseWay = chooseWay
        context.coordinator.moved = moved
        context.coordinator.show(contents)
        context.coordinator.follow(drive, isFollowing: isFollowing)
        if drive == nil, let shot { context.coordinator.look(at: shot) }
    }

    static func dismantleUIView(_ map: MKMapView, coordinator: RoadMapDirector) { coordinator.stop() }
}

/// Moves the camera and the car, and draws the streets, the route and the signs.
@MainActor
final class RoadMapDirector: NSObject {
    var select: (String) -> Void = { _ in }
    var chooseWay: (Int) -> Void = { _ in }
    var moved: (Coordinate, Bool) -> Void = { _, _ in }

    private weak var map: MKMapView?
    private var contents = MapContents()
    private var shot: MapShot?
    private weak var drive: NavigationSession?
    private var isFollowing = false
    private var clock: CADisplayLink?
    private var isMovedByHand = false
    private var hasPlacedCamera = false

    private var kerbs: [MKOverlay] = []
    private var routeLines: [MKPolyline] = []
    private var otherLines: [MKOverlay] = []
    private var wayTags: [WayTagAnnotation] = []
    private var routeRenderers: [MKPolylineRenderer] = []
    /// How much of a new route is drawn: it grows from the car to the space.
    private var routeGrowth = 1.0
    private var routeStart = 0.0
    private var routeLength = 0.0
    private var dashLine: MKPolyline?
    private var dashRenderer: MKPolylineRenderer?
    /// The part of the way, in metres, that has its dashes now.
    private var dashed: ClosedRange<Double>?
    private var styles: [ObjectIdentifier: LineStyle] = [:]
    private var pins: [String: PinAnnotation] = [:]
    private var destination: PlaceAnnotation?
    private var parkedCar: PlaceAnnotation?
    private var waves: PlaceAnnotation?
    private let car = CarAnnotation()
    private var carHeading = 0.0
    private var cameraDistance = 420.0

    private struct LineStyle {
        let colour: UIColor
        let width: CGFloat
        var dash: [NSNumber]?
        var cap: CGLineCap = .round
    }

    // MARK: - Contents

    func attach(to map: MKMapView) {
        self.map = map
        map.delegate = self
        map.register(PinView.self, forAnnotationViewWithReuseIdentifier: PinView.reuse)
        map.register(PlaceView.self, forAnnotationViewWithReuseIdentifier: PlaceView.reuse)
        map.register(WayTagView.self, forAnnotationViewWithReuseIdentifier: WayTagView.reuse)
    }

    func stop() {
        clock?.invalidate()
        clock = nil
    }

    func show(_ new: MapContents) {
        guard let map, new != contents || !hasPlacedCamera else { return }
        let old = contents
        contents = new
        map.overrideUserInterfaceStyle = new.isNight ? .dark : .light
        if new.showsTraffic != old.showsTraffic || !hasPlacedCamera {
            (map.preferredConfiguration as? MKStandardMapConfiguration)?.showsTraffic = new.showsTraffic
        }
        if new.kerbs != old.kerbs { drawKerbs() }
        if new.route != old.route { drawRoute() }
        if new.otherRoutes != old.otherRoutes || new.walk != old.walk { drawOtherRoutes() }
        if new.wayTags != old.wayTags {
            map.removeAnnotations(wayTags)
            wayTags = new.wayTags.map { WayTagAnnotation($0) }
            map.addAnnotations(wayTags)
        }
        if new.pins != old.pins { placePins() }
        place(\.destination, new.destination, as: .destination)
        place(\.parkedCar, new.parkedCar, as: .parkedCar)
        place(\.waves, new.searchCentre, as: .waves)
        if let place = new.car, drive == nil {
            carHeading = place.heading
            move(carTo: place.coordinate)
        }
        car.view?.scene.paint(new.carStyle)
    }

    private func place(_ slot: ReferenceWritableKeyPath<RoadMapDirector, PlaceAnnotation?>, _ coordinate: Coordinate?,
                       as kind: PlaceAnnotation.Kind) {
        if let shown = self[keyPath: slot] {
            if shown.place == coordinate { return }
            map?.removeAnnotation(shown)
            self[keyPath: slot] = nil
        }
        guard let coordinate else { return }
        let annotation = PlaceAnnotation(kind, at: coordinate)
        self[keyPath: slot] = annotation
        map?.addAnnotation(annotation)
    }

    /// One overlay for each colour. A separate one for each street would make the map stutter.
    private func drawKerbs() {
        guard let map else { return }
        forget(kerbs)
        kerbs = []
        for (level, stretches) in Dictionary(grouping: contents.kerbs, by: \.level) {
            func add(_ style: LineStyle) {
                let lines = stretches.map { kerb -> MKPolyline in
                    let points = kerb.stretch.path.map(\.clCoordinate)
                    return MKPolyline(coordinates: points, count: points.count)
                }
                let overlay = MKMultiPolyline(lines)
                styles[ObjectIdentifier(overlay)] = style
                kerbs.append(overlay)
            }
            if let level {
                add(LineStyle(colour: .white, width: 17))
                add(LineStyle(colour: level.uiFill, width: 12))
            } else {
                // Thin and pale, so that the streets with a report stand out.
                add(LineStyle(colour: .curb.withAlphaComponent(0.42), width: 3, cap: .butt))
            }
        }
        map.addOverlays(kerbs, level: .aboveRoads)
    }

    /// The way is the road of the logo: white, with orange dashes, on blue.
    private func drawRoute() {
        forget(routeLines)
        routeLines = []
        routeRenderers = []
        forgetDashes()
        guard let map, let route = contents.route, route.path.count > 1 else { return }
        let points = route.path.map(\.clCoordinate)
        for style in [LineStyle(colour: .curb, width: 15 * roadScale), LineStyle(colour: .white, width: 10.5 * roadScale)] {
            let line = MKPolyline(coordinates: points, count: points.count)
            styles[ObjectIdentifier(line)] = style
            routeLines.append(line)
        }
        routeLength = route.path.length
        routeStart = 0
        routeGrowth = drive == nil && !UIAccessibility.isReduceMotionEnabled ? 0.02 : 1
        map.addOverlays(routeLines, level: .aboveLabels)
        drawDashes()
        runClock()
    }

    private var roadScale: CGFloat { drive == nil ? 1.2 : 2.7 }

    /// Seen from close by, a drive between cities has tens of thousands of dashes, and MapKit
    /// works out all of them, also outside the screen. So only the part near the car gets them, and in the lobby a way that is short enough for the view.
    private func drawDashes() {
        guard let map, let route = contents.route, routeLength > 0 else { return }
        let wanted: ClosedRange<Double>?
        if drive == nil {
            wanted = routeLength < 12 * map.camera.centerCoordinateDistance ? 0...routeLength : nil
        } else {
            let travelled = routeStart * routeLength
            if let dashed, dashed.contains(travelled), dashed.upperBound >= min(routeLength, travelled + 3_000) { return }
            wanted = max(0, travelled - 100)...min(routeLength, travelled + 7_000)
        }
        guard wanted != dashed else { return }
        forgetDashes()
        guard let wanted else { return }
        let points = route.path.stretch(from: wanted.lowerBound, to: wanted.upperBound).map(\.clCoordinate)
        guard points.count > 1 else { return }
        let line = MKPolyline(coordinates: points, count: points.count)
        let dash = NSNumber(value: Double(8 * roadScale))
        styles[ObjectIdentifier(line)] = LineStyle(colour: .pin, width: 2.6 * roadScale, dash: [dash, dash], cap: .butt)
        dashLine = line
        dashed = wanted
        map.addOverlay(line, level: .aboveLabels)
    }

    private func forgetDashes() {
        if let dashLine { forget([dashLine]) }
        dashLine = nil
        dashRenderer = nil
        dashed = nil
    }

    private func trimDashes() {
        guard let dashRenderer, let dashed, dashed.upperBound > dashed.lowerBound else { return }
        func share(_ fraction: Double) -> Double {
            min(1, max(0, (fraction * routeLength - dashed.lowerBound) / (dashed.upperBound - dashed.lowerBound)))
        }
        dashRenderer.strokeStart = share(routeStart)
        dashRenderer.strokeEnd = max(share(routeStart), share(routeGrowth))
        dashRenderer.setNeedsDisplay()
    }

    /// Under the chosen way, and without its white road.
    private func drawOtherRoutes() {
        forget(otherLines)
        func lines(_ route: MapRoute, _ looks: [LineStyle]) -> [MKOverlay] {
            let points = route.path.map(\.clCoordinate)
            return looks.map { style in
                // A group of one line, so that it does not grow with the chosen way.
                let line = MKMultiPolyline([MKPolyline(coordinates: points, count: points.count)])
                styles[ObjectIdentifier(line)] = style
                return line
            }
        }
        let quiet = UIColor(red: 0.45, green: 0.58, blue: 0.8, alpha: 1)
        otherLines = contents.otherRoutes.flatMap {
            lines($0, [LineStyle(colour: .white, width: 13), LineStyle(colour: quiet, width: 9)])
        }
        if let walk = contents.walk {
            // Round steps, as on other maps.
            otherLines += lines(walk, [LineStyle(colour: .asphalt, width: 11, dash: [0.1, 15]),
                                       LineStyle(colour: .white, width: 7, dash: [0.1, 15])])
        }
        map?.addOverlays(otherLines, level: .aboveRoads)
    }

    private func forget(_ overlays: [MKOverlay]) {
        map?.removeOverlays(overlays)
        for overlay in overlays { styles[ObjectIdentifier(overlay)] = nil }
    }

    private func placePins() {
        guard let map else { return }
        let wanted = Dictionary(contents.pins.map { ($0.id, $0) }) { first, _ in first }
        for (id, annotation) in pins where wanted[id] == nil {
            map.removeAnnotation(annotation)
            pins[id] = nil
        }
        for (order, pin) in contents.pins.enumerated() {
            if let shown = pins[pin.id] {
                if shown.pin == pin { continue }
                if shown.pin.coordinate != pin.coordinate { shown.coordinate = pin.coordinate.clCoordinate }
                shown.pin = pin
                (map.view(for: shown) as? PinView)?.show(pin, animated: true)
            } else {
                let annotation = PinAnnotation(pin, order: order)
                pins[pin.id] = annotation
                map.addAnnotation(annotation)
            }
        }
    }

    // MARK: - Camera

    func look(at new: MapShot) {
        guard let map, new != shot else { return }
        shot = new
        let camera = MKMapCamera(lookingAtCenter: new.middle.clCoordinate, fromDistance: new.distance,
                                 pitch: new.pitch, heading: new.heading)
        guard hasPlacedCamera, map.window != nil, !UIAccessibility.isReduceMotionEnabled else {
            map.camera = camera
            hasPlacedCamera = true
            return
        }
        UIView.animate(withDuration: Motion.time(0.9), delay: 0,
                       options: [.curveEaseInOut, .allowUserInteraction, .beginFromCurrentState]) {
            map.camera = camera
        }
    }

    func follow(_ session: NavigationSession?, isFollowing: Bool) {
        drive = session
        self.isFollowing = isFollowing
        hasPlacedCamera = hasPlacedCamera || session != nil
        if session != nil { runClock() }
    }

    private func runClock() {
        guard clock == nil else { return }
        let clock = CADisplayLink(target: self, selector: #selector(drawFrame))
        clock.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
        clock.add(to: .main, forMode: .common)
        self.clock = clock
    }

    @objc private func drawFrame(_ clock: CADisplayLink) {
        let seconds = min(0.25, clock.targetTimestamp - clock.timestamp) / Motion.slowness
        let elapsed = lastFrame.map { min(0.5, clock.timestamp - $0) / Motion.slowness } ?? seconds
        lastFrame = clock.timestamp
        if routeGrowth < 1 {
            routeGrowth = min(1, routeGrowth + elapsed / 0.8)
            updateRouteRenderers()
        }
        if let drive {
            driveFrame(drive, after: elapsed)
        } else if routeGrowth >= 1 {
            stop()
            lastFrame = nil
        }
    }

    private var lastFrame: CFTimeInterval?

    private func driveFrame(_ session: NavigationSession, after seconds: Double) {
        guard let map, session.phase == .driving || session.phase == .routing,
              let frame = session.frame(after: seconds) else { return }
        carHeading = frame.heading
        // On a long way a thousandth is a lot of road, so there every 20 metres count.
        if let fraction = frame.fraction, fraction != routeStart,
           abs(fraction - routeStart) > min(0.001, 20 / max(1, routeLength)) || fraction == 1 {
            routeStart = fraction
            updateRouteRenderers()
            drawDashes()
        }
        if isFollowing {
            // Faster driving needs to see further ahead.
            let wanted = 330 + min(25, frame.speed) * 11
            cameraDistance += (wanted - cameraDistance) * (1 - exp(-seconds / 1.2))
            // Looking ahead of the car leaves it low on the screen, with the road above it.
            let ahead = frame.place.moved(by: cameraDistance * 0.13, towards: frame.heading)
            map.camera = MKMapCamera(lookingAtCenter: ahead.clCoordinate, fromDistance: cameraDistance,
                                     pitch: 60, heading: frame.heading)
        }
        move(carTo: frame.place)
    }

    private func updateRouteRenderers() {
        for renderer in routeRenderers {
            renderer.strokeStart = routeStart
            renderer.strokeEnd = max(routeStart, routeGrowth)
            renderer.setNeedsDisplay()
        }
        trimDashes()
    }

    private func move(carTo place: Coordinate) {
        car.coordinate = place.clCoordinate
        if !car.isOnMap {
            car.isOnMap = true
            map?.addAnnotation(car)
        }
        turnCar()
    }

    /// The car is seen from the same side as the map.
    private func turnCar() {
        guard let map, let view = car.view else { return }
        view.scene.tilt(to: map.camera.pitch)
        view.scene.turn(to: carHeading - map.camera.heading, animated: false)
    }
}

// MARK: - MapKit's questions

extension RoadMapDirector: MKMapViewDelegate {
    func mapView(_ map: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
        guard let style = styles[ObjectIdentifier(overlay)] else { return MKOverlayRenderer(overlay: overlay) }
        if let lines = overlay as? MKMultiPolyline {
            let renderer = MKMultiPolylineRenderer(multiPolyline: lines)
            apply(style, to: renderer)
            return renderer
        }
        guard let line = overlay as? MKPolyline else { return MKOverlayRenderer(overlay: overlay) }
        let renderer = MKPolylineRenderer(polyline: line)
        apply(style, to: renderer)
        if line === dashLine {
            dashRenderer = renderer
            trimDashes()
            return renderer
        }
        renderer.strokeStart = routeStart
        renderer.strokeEnd = routeGrowth
        routeRenderers.append(renderer)
        return renderer
    }

    private func apply(_ style: LineStyle, to renderer: MKOverlayPathRenderer) {
        renderer.strokeColor = style.colour
        renderer.lineWidth = style.width
        renderer.lineDashPattern = style.dash
        renderer.lineCap = style.cap
        renderer.lineJoin = .round
    }

    func mapView(_ map: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
        switch annotation {
        case let pin as PinAnnotation:
            let view = map.dequeueReusableAnnotationView(withIdentifier: PinView.reuse, for: pin)
            (view as? PinView)?.show(pin.pin, animated: false)
            return view
        case let place as PlaceAnnotation:
            let view = map.dequeueReusableAnnotationView(withIdentifier: PlaceView.reuse, for: place)
            (view as? PlaceView)?.show(place.kind)
            return view
        case let way as WayTagAnnotation:
            let view = map.dequeueReusableAnnotationView(withIdentifier: WayTagView.reuse, for: way)
            (view as? WayTagView)?.show(way.tag)
            return view
        case let car as CarAnnotation:
            let view = car.view ?? CarView(annotation: car, isLarge: drive != nil)
            car.view = view
            view.scene.paint(contents.carStyle)
            turnCar()
            return view
        default:
            return nil
        }
    }

    func mapView(_ map: MKMapView, didAdd views: [MKAnnotationView]) {
        for case let view as PinView in views {
            view.land(after: Double(min(14, (view.annotation as? PinAnnotation)?.order ?? 0)) * 0.035)
        }
    }

    func mapView(_ map: MKMapView, didSelect annotation: MKAnnotation) {
        map.deselectAnnotation(annotation, animated: false)
        if let pin = annotation as? PinAnnotation { select(pin.pin.id) }
        if let way = annotation as? WayTagAnnotation { chooseWay(way.tag.index) }
    }

    func mapView(_ map: MKMapView, regionWillChangeAnimated animated: Bool) {
        isMovedByHand = map.subviews.first?.gestureRecognizers?.contains {
            $0.state == .began || $0.state == .changed || $0.state == .ended
        } ?? false
        if isMovedByHand { moved(Coordinate(map.centerCoordinate), true) }
    }

    func mapViewDidChangeVisibleRegion(_ map: MKMapView) {
        if drive == nil { turnCar() }
    }

    func mapView(_ map: MKMapView, regionDidChangeAnimated animated: Bool) {
        // While following the car this comes with every frame, and nobody needs it.
        guard drive == nil else { return }
        drawDashes()
        moved(Coordinate(map.centerCoordinate), isMovedByHand)
    }
}
