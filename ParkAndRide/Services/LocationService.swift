import CoreLocation
import Observation

@Observable
@MainActor
final class LocationService: NSObject {
    private(set) var current: CLLocation? {
        didSet { if current != nil { moved() } }
    }
    @ObservationIgnored var moved: () -> Void = {}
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

    /// False when the driver gave the app only an approximate place, which can be kilometres off.
    var isExact: Bool { current.map { $0.horizontalAccuracy <= 250 } ?? false }

    /// Asks for the exact place until the app is closed, when only an approximate one was allowed.
    func askForExactPlace() {
        guard isAuthorized, manager.accuracyAuthorization == .reducedAccuracy else { return }
        // The text is in Info.plist. Without a yes, the approximate place stays.
        manager.requestTemporaryFullAccuracyAuthorization(withPurposeKey: "ExactPlace") { _ in }
    }

    func useNavigationAccuracy() {
        askForExactPlace()
        manager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        manager.distanceFilter = kCLDistanceFilterNone
        manager.activityType = .automotiveNavigation
        // The drive goes on with the screen locked. The phone shows a blue sign meanwhile.
        manager.allowsBackgroundLocationUpdates = true
        manager.showsBackgroundLocationIndicator = true
        manager.pausesLocationUpdatesAutomatically = false
    }

    /// Where the phone is now, or nil when it does not find out in a few seconds.
    func freshPlace() async -> CLLocation? {
        for attempt in 0..<16 {
            if let current, isExact, current.timestamp.timeIntervalSinceNow > -20 { return current }
            if attempt == 0, isAuthorized {
                // A phone that lies still gets no new position until the updates start again.
                manager.stopUpdatingLocation()
                manager.startUpdatingLocation()
            }
            try? await Task.sleep(for: .milliseconds(500))
        }
        return nil
    }

    func useBrowsingAccuracy() {
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        manager.distanceFilter = 15
        manager.activityType = .other
        manager.allowsBackgroundLocationUpdates = false
        manager.pausesLocationUpdatesAutomatically = true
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
