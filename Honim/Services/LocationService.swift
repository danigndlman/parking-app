import CoreLocation
import Observation

@Observable
@MainActor
final class LocationService: NSObject {
    private(set) var current: CLLocation?
    /// The last direction of travel. GPS has none while the car stands still.
    private(set) var lastCourse: Double?
    private(set) var authorization: CLAuthorizationStatus = .notDetermined
    @ObservationIgnored private let manager = CLLocationManager()

    override init() {
        super.init()
        authorization = manager.authorizationStatus
        manager.delegate = self
        useBrowsingAccuracy()
        if isAuthorized { manager.startUpdatingLocation() }
    }

    var isAuthorized: Bool {
        authorization == .authorizedWhenInUse || authorization == .authorizedAlways
    }

    var isDenied: Bool { authorization == .denied || authorization == .restricted }

    func requestPermission() {
        if authorization == .notDetermined { manager.requestWhenInUseAuthorization() }
    }

    func useNavigationAccuracy() {
        manager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        manager.distanceFilter = kCLDistanceFilterNone
        manager.activityType = .automotiveNavigation
    }

    func useBrowsingAccuracy() {
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        manager.distanceFilter = 15
        manager.activityType = .other
    }

    #if DEBUG
    /// Takes the place of GPS while the demo drive runs.
    func simulate(_ place: CLLocation) {
        manager.stopUpdatingLocation()
        lastCourse = place.course
        current = place
    }
    #endif

    private func authorizationChanged(to status: CLAuthorizationStatus) {
        authorization = status
        if isAuthorized {
            manager.startUpdatingLocation()
        } else {
            manager.stopUpdatingLocation()
            current = nil
        }
    }
}

extension LocationService: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in self.authorizationChanged(to: status) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager,
                                     didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last, latest.horizontalAccuracy >= 0 else { return }
        Task { @MainActor in
            if latest.course >= 0, latest.speed > 1.5 { self.lastCourse = latest.course }
            self.current = latest
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager,
                                     didFailWithError error: Error) {
        // Temporary: Core Location keeps trying. A refusal arrives as an
        // authorization change, which the screens explain.
    }
}
