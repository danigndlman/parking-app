#if DEBUG
import CoreLocation
import ParkingCore

/// Drives the route by itself, for recordings of the app. Started with the launch
/// argument `-demoDrive YES`. It is not part of the App Store build.
@MainActor
enum DemoDrive {
    static var isOn: Bool { UserDefaults.standard.bool(forKey: "demoDrive") }
    private static let speed = 11.0
    private static var task: Task<Void, Never>?

    static func start(along tracker: RouteTracker, moving location: LocationService) {
        task?.cancel()
        task = Task {
            var travelled = 0.0
            while travelled < tracker.length, !Task.isCancelled {
                let place = tracker.place(at: travelled)
                location.simulate(CLLocation(
                    coordinate: place.coordinate.clCoordinate, altitude: 20,
                    horizontalAccuracy: 5, verticalAccuracy: 5,
                    course: place.heading, speed: speed, timestamp: Date()))
                try? await Task.sleep(for: .seconds(Motion.time(1)))
                travelled += speed
            }
        }
    }

    static func stop() { task?.cancel() }
}
#endif
