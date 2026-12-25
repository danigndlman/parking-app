import CoreLocation
import MapKit
import ParkingCore

struct DrivingRoute {
    let steps: [RouteStep]
    let line: [CLLocationCoordinate2D]
    let travelTime: TimeInterval
}

/// The way to the chosen place, shown in the lobby before setting off.
struct RoutePreview {
    let route: DrivingRoute
    let origin: Coordinate
    let spotID: String
    var line: [CLLocationCoordinate2D] { route.line }
    /// Where the car stands on the road, and which way it faces.
    let start: RouteProgress

    init(_ route: DrivingRoute, from here: Coordinate, to spot: ParkingSpot) {
        var tracker = RouteTracker(steps: route.steps)
        self.route = route
        origin = here
        spotID = spot.id
        start = tracker.update(at: here)
    }
}

@MainActor
enum RouteService {
    static func route(from origin: Coordinate, to target: Coordinate) async throws -> DrivingRoute {
        let response = try await MKDirections(request: request(from: origin, to: target)).calculate()
        guard let route = response.routes.first else { throw MKError(.directionsNotFound) }
        let steps = route.steps.map {
            RouteStep(instruction: $0.instructions,
                      path: $0.polyline.coordinates.map { Coordinate($0) })
        }
        return DrivingRoute(steps: steps, line: route.polyline.coordinates,
                            travelTime: route.expectedTravelTime)
    }

    static func driveTime(from origin: Coordinate, to target: Coordinate) async -> TimeInterval? {
        let directions = MKDirections(request: request(from: origin, to: target))
        return try? await directions.calculateETA().expectedTravelTime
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
