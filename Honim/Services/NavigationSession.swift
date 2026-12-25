import CoreLocation
import Observation
import ParkingCore
import UIKit

/// One drive to a parking place, from the first route to arrival.
@Observable
@MainActor
final class NavigationSession {
    enum Phase: Equatable { case idle, routing, driving, arrived, failed }

    private(set) var phase: Phase = .idle
    private(set) var spot: ParkingSpot?
    private(set) var route: DrivingRoute?
    /// Goes up with every new route.
    private(set) var routeNumber = 0
    private(set) var progress: RouteProgress?
    /// True after "next space" was tapped and none was left.
    var ranOutOfSpots = false

    @ObservationIgnored var isVoiceEnabled: () -> Bool = { true }
    @ObservationIgnored var nextSpot: (ParkingSpot) -> ParkingSpot? = { _ in nil }

    @ObservationIgnored private let localizer: Localizer
    @ObservationIgnored private let location: LocationService
    @ObservationIgnored private let voice = VoiceGuide()
    @ObservationIgnored private var announcer = Announcer()
    @ObservationIgnored private var offRouteCount = 0
    @ObservationIgnored private var lastRouteAt = Date.distantPast
    @ObservationIgnored private var routeTask: Task<Void, Never>?
    private var tracker: RouteTracker?

    init(localizer: Localizer, location: LocationService) {
        self.localizer = localizer
        self.location = location
    }

    var isActive: Bool { phase != .idle }

    var nextManeuver: Maneuver? {
        guard let tracker, let index = progress?.nextManeuverIndex,
              tracker.maneuvers.indices.contains(index) else { return nil }
        return tracker.maneuvers[index]
    }

    /// The turn after the next one, shown early when it follows closely.
    var followingManeuver: Maneuver? {
        guard let tracker, let index = progress?.nextManeuverIndex,
              tracker.maneuvers.indices.contains(index + 1) else { return nil }
        let following = tracker.maneuvers[index + 1]
        return following.position - tracker.maneuvers[index].position < 400 ? following : nil
    }

    // MARK: - Movement on the screen

    /// Where the car is right now, between one GPS position and the next. The map asks for
    /// every frame, so none of this goes through SwiftUI.
    struct Frame {
        let place: Coordinate
        let heading: Double
        /// Nil away from the route.
        let fraction: Double?
        let speed: Double
    }

    var path: [Coordinate] { tracker?.path ?? [] }
    @ObservationIgnored private var motion = DriveMotion()
    @ObservationIgnored private var shownPlace: Coordinate?
    @ObservationIgnored private var shownHeading: Double?

    func frame(after seconds: Double) -> Frame? {
        guard let current = location.current else { return nil }
        let share = 1 - exp(-seconds / 0.35)
        let speed = max(0, current.speed)
        var fraction: Double?
        let target: (coordinate: Coordinate, heading: Double)
        if let tracker, let progress, progress.distanceFromRoute < 35 {
            motion.advance(by: seconds)
            target = tracker.place(at: motion.travelled)
            // The line starts under the car, so that no gap shows in front of it.
            fraction = tracker.length > 0 ? min(1, max(0, motion.travelled - 16) / tracker.length) : 0
            shownPlace = target.coordinate
        } else {
            let place = Coordinate(current.coordinate)
            let last = shownPlace ?? place
            shownPlace = last.distance(to: place) > 80 ? place
                : Coordinate(latitude: last.latitude + (place.latitude - last.latitude) * share,
                             longitude: last.longitude + (place.longitude - last.longitude) * share)
            target = (place, location.lastCourse ?? shownHeading ?? 0)
        }
        let heading = Heading.step(from: shownHeading ?? target.heading, to: target.heading, by: share)
        shownHeading = heading
        return Frame(place: shownPlace ?? target.coordinate, heading: heading, fraction: fraction, speed: speed)
    }

    var remainingTime: TimeInterval? {
        guard let route, let progress else { return nil }
        return route.travelTime * (1 - progress.fraction)
    }

    /// `known` is a route from here that was already loaded.
    func start(to spot: ParkingSpot, by known: DrivingRoute? = nil) {
        self.spot = spot
        route = nil
        progress = nil
        tracker = nil
        phase = .routing
        location.useNavigationAccuracy()
        UIApplication.shared.isIdleTimerDisabled = true
        if let known {
            routeTask?.cancel()
            lastRouteAt = Date()
            offRouteCount = 0
            follow(known)
        } else {
            requestRoute()
        }
    }

    func retry() {
        phase = .routing
        requestRoute()
    }

    func goToNextSpot() {
        guard let spot else { return }
        guard let next = nextSpot(spot) else {
            ranOutOfSpots = true
            return
        }
        speak(localizer(.navSpeakNext, next.name))
        start(to: next)
    }

    func end() {
        routeTask?.cancel()
        #if DEBUG
        DemoDrive.stop()
        #endif
        voice.stop()
        phase = .idle
        spot = nil
        route = nil
        progress = nil
        tracker = nil
        ranOutOfSpots = false
        shownPlace = nil
        shownHeading = nil
        location.useBrowsingAccuracy()
        UIApplication.shared.isIdleTimerDisabled = false
    }

    func stopSpeaking() { voice.stop() }

    /// Called for every new location while navigating.
    func locationChanged() {
        guard let current = location.current, let spot else { return }
        let here = Coordinate(current.coordinate)
        if phase == .routing, routeTask == nil { requestRoute() }
        guard phase == .driving, var tracker else { return }

        let progress = tracker.update(at: here)
        self.tracker = tracker
        self.progress = progress
        motion.fix(progress.travelled, speed: current.speed)

        let straightLine = here.distance(to: spot.coordinate)
        if straightLine < 35 || (progress.remaining < 25 && progress.distanceFromRoute < 40) {
            arrive()
            return
        }
        let speed = max(0, current.speed)
        // A parked car is often far from the road, so only a moving one can leave the route.
        if speed > 2, isOffRoute(progress, accuracy: current.horizontalAccuracy) {
            speak(localizer(.navSpeakRerouting))
            requestRoute()
            return
        }
        if let next = announcer.update(progress: progress, maneuvers: tracker.maneuvers, speed: speed) {
            announce(next)
        }
    }

    // MARK: - Private

    private func requestRoute() {
        routeTask?.cancel()
        routeTask = nil
        guard let spot, let current = location.current else { return }
        lastRouteAt = Date()
        offRouteCount = 0
        routeTask = Task {
            do {
                let new = try await RouteService.route(from: Coordinate(current.coordinate),
                                                       to: spot.coordinate)
                guard !Task.isCancelled else { return }
                follow(new)
            } catch {
                guard !Task.isCancelled else { return }
                routeTask = nil
                // While driving, the old route is still better than an error screen.
                if phase != .driving { phase = .failed }
            }
        }
    }

    private func follow(_ new: DrivingRoute) {
        route = new
        tracker = RouteTracker(steps: new.steps)
        routeNumber += 1
        motion = DriveMotion()
        announcer = Announcer()
        phase = .driving
        routeTask = nil
        locationChanged()
        #if DEBUG
        if DemoDrive.isOn, let tracker { DemoDrive.start(along: tracker, moving: location) }
        #endif
    }

    /// Three bad positions in a row, so that one GPS jump does not cause a new route.
    private func isOffRoute(_ progress: RouteProgress, accuracy: Double) -> Bool {
        guard routeTask == nil, accuracy < 60 else { return false }
        offRouteCount = progress.distanceFromRoute > max(45, accuracy * 1.5) ? offRouteCount + 1 : 0
        return offRouteCount >= 3 && Date().timeIntervalSince(lastRouteAt) > 10
    }

    private func arrive() {
        routeTask?.cancel()
        routeTask = nil
        phase = .arrived
        speak(localizer(spot?.isCarPark == true ? .navSpeakArrivedCarPark : .navSpeakArrived))
    }

    private func announce(_ announcement: Announcement) {
        switch announcement.timing {
        case .now:
            speak(announcement.instruction)
        case .ahead(let metres):
            speak(localizer(.navSpeakAhead, localizer.spokenDistance(metres), announcement.instruction))
        }
    }

    private func speak(_ text: String) {
        if isVoiceEnabled() { voice.say(text) }
    }
}
