import CoreLocation
import MapKit
import ParkingCore

struct DrivingRoute {
    let name: String
    let steps: [RouteStep]
    let path: [Coordinate]
    let length: Double
    /// On an empty road.
    let idealTime: TimeInterval
    /// With the traffic Apple expects. Nil until it is known.
    var trafficTime: TimeInterval?

    var time: TimeInterval { trafficTime ?? idealTime }
}

/// The ways to the chosen place, shown in the lobby before setting off.
struct RoutePreview {
    private(set) var routes: [DrivingRoute]
    private(set) var chosen = 0
    let origin: Coordinate
    let spotID: String
    /// Where the car stands on the road, and which way it faces.
    private(set) var start: RouteProgress

    /// Keeps the way that was chosen before, when it still exists.
    init?(_ routes: [DrivingRoute], from here: Coordinate, to spot: ParkingSpot, keeping name: String? = nil) {
        guard !routes.isEmpty else { return nil }
        self.routes = routes
        origin = here
        spotID = spot.id
        chosen = routes.firstIndex { $0.name == name } ?? 0
        start = RoutePreview.start(of: routes[chosen], at: here)
    }

    var route: DrivingRoute { routes[chosen] }

    /// A choice is only worth offering on a longer drive.
    var hasChoice: Bool { routes.count > 1 && route.time >= 300 }

    mutating func choose(_ index: Int) {
        guard routes.indices.contains(index) else { return }
        chosen = index
        start = RoutePreview.start(of: routes[index], at: origin)
    }

    mutating func set(_ times: [TimeInterval?]) {
        for (index, time) in times.enumerated() where routes.indices.contains(index) { routes[index].trafficTime = time }
    }

    private static func start(of route: DrivingRoute, at here: Coordinate) -> RouteProgress {
        var tracker = RouteTracker(steps: route.steps)
        return tracker.update(at: here)
    }
}

@MainActor
enum RouteService {
    static func route(from origin: Coordinate, to target: Coordinate) async throws -> DrivingRoute {
        guard let best = try await routes(from: origin, to: target, others: false).first else {
            throw MKError(.directionsNotFound)
        }
        return best
    }

    /// The best way first, then up to two others.
    static func routes(from origin: Coordinate, to target: Coordinate, others: Bool = true) async throws -> [DrivingRoute] {
        let request = request(from: origin, to: target)
        request.requestsAlternateRoutes = others
        let response = try await MKDirections(request: request).calculate()
        return response.routes.prefix(3).map { route in
            DrivingRoute(name: route.name,
                         steps: route.steps.map {
                             RouteStep(instruction: $0.instructions, path: $0.polyline.coordinates.map { Coordinate($0) })
                         },
                         path: route.polyline.coordinates.map { Coordinate($0) },
                         length: route.distance, idealTime: route.expectedTravelTime)
        }
    }

    /// With the traffic Apple expects.
    static func driveTime(from origin: Coordinate, to target: Coordinate) async -> TimeInterval? {
        await leg(from: origin, to: target)?.time
    }

    static func walk(from origin: Coordinate, to target: Coordinate) async -> (path: [Coordinate], time: TimeInterval)? {
        let request = request(from: origin, to: target)
        request.transportType = .walking
        guard let route = try? await MKDirections(request: request).calculate().routes.first else { return nil }
        return (route.polyline.coordinates.map { Coordinate($0) }, route.expectedTravelTime)
    }

    /// The time of each way with expected traffic, nil where it cannot be told. See `RouteChoice`.
    static func trafficTimes(of ways: [(path: [Coordinate], length: Double)]) async -> [TimeInterval?] {
        var times: [TimeInterval?] = []
        for (index, way) in ways.enumerated() {
            let others = ways.enumerated().filter { $0.offset != index }.map(\.element.path)
            guard let start = way.path.first, let end = way.path.last, !Task.isCancelled,
                  let middle = RouteChoice.point(of: way.path, apartFrom: others),
                  let first = await leg(from: start, to: middle), let second = await leg(from: middle, to: end) else {
                times.append(nil)
                continue
            }
            times.append(RouteChoice.time(of: [first, second], along: way.length))
        }
        return times
    }

    private static func leg(from origin: Coordinate, to target: Coordinate) async -> RouteChoice.Leg? {
        let directions = MKDirections(request: request(from: origin, to: target))
        guard let answer = try? await directions.calculateETA() else { return nil }
        return RouteChoice.Leg(time: answer.expectedTravelTime, distance: answer.distance)
    }

    private static func request(from origin: Coordinate, to target: Coordinate) -> MKDirections.Request {
        let request = MKDirections.Request()
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: origin.clCoordinate))
        request.destination = MKMapItem(placemark: MKPlacemark(coordinate: target.clCoordinate))
        request.transportType = .automobile
        return request
    }
}

extension ParkingSpot {
    @MainActor
    func openInAppleMaps() {
        coordinate.openInAppleMaps(name: name, mode: MKLaunchOptionsDirectionsModeDriving)
    }
}

extension Coordinate {
    @MainActor
    func openInAppleMaps(name: String?, mode: String) {
        let item = MKMapItem(placemark: MKPlacemark(coordinate: clCoordinate))
        item.name = name
        item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: mode])
    }
}

extension MKPolyline {
    var coordinates: [CLLocationCoordinate2D] {
        var result = [CLLocationCoordinate2D](repeating: CLLocationCoordinate2D(), count: pointCount)
        getCoordinates(&result, range: NSRange(location: 0, length: pointCount))
        return result
    }
}
