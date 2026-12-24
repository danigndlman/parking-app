import CoreLocation
import MapKit
import ParkingCore

struct DrivingRoute {
    let steps: [RouteStep]
    let line: [CLLocationCoordinate2D]
    let travelTime: TimeInterval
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

extension MKPolyline {
    var coordinates: [CLLocationCoordinate2D] {
        var result = [CLLocationCoordinate2D](repeating: CLLocationCoordinate2D(), count: pointCount)
        getCoordinates(&result, range: NSRange(location: 0, length: pointCount))
        return result
    }
}
