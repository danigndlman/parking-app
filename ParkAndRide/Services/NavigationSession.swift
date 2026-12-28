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

    /// The place as it is known now, and the words for it.
    @ObservationIgnored var latest: (ParkingSpot) -> (ParkingSpot, String)? = { _ in nil }

    @ObservationIgnored private let lockScreen = DriveActivity()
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
        return route.time * (1 - progress.fraction)
    }

    // MARK: - A faster way

    struct FasterWay {
        let route: DrivingRoute
        let minutesSaved: Int
        let spotID: String
    }

    /// Offered to the driver, who can take it with one tap.
    private(set) var fasterWay: FasterWay?
    @ObservationIgnored private var fasterTask: Task<Void, Never>?
    @ObservationIgnored private var lastFasterCheck = Date()

    func takeFasterWay() {
        guard let way = fasterWay, way.spotID == spot?.id else { return }
        lastRouteAt = Date()
        offRouteCount = 0
        follow(way.route)
    }

    func declineFasterWay() { fasterWay = nil }

    private func forgetFasterWay() {
        fasterTask?.cancel()
        fasterTask = nil
        fasterWay = nil
        lastFasterCheck = Date()
    }

    /// Every few minutes on a longer drive, because it takes several requests to Apple.
    private func lookForFasterWay(from here: Coordinate) {
        #if DEBUG
        let isDemo = UserDefaults.standard.bool(forKey: "demoFasterWay")
        #else
        let isDemo = false
        #endif
        guard fasterTask == nil, fasterWay == nil, let spot, let tracker, let progress,
              progress.distanceFromRoute < 35, (remainingTime ?? 0) > 360,
              Date().timeIntervalSince(lastFasterCheck) > (isDemo ? 4 : 240) else { return }
        lastFasterCheck = Date()
        let ahead = tracker.pathAhead(of: progress)
        let number = routeNumber
        fasterTask = Task {
            defer { if number == routeNumber { fasterTask = nil } }
            guard let found = try? await RouteService.routes(from: here, to: spot.coordinate), !Task.isCancelled else { return }
            let others = found.filter { RouteChoice.point(of: $0.path, apartFrom: [ahead]) != nil }.prefix(2)
            guard !others.isEmpty else { return }
            var ways: [(path: [Coordinate], length: Double)] = [(ahead, progress.remaining)]
            for route in others { ways.append((route.path, route.length)) }
            let times = await RouteService.trafficTimes(of: ways)
            guard !Task.isCancelled, number == routeNumber, phase == .driving else { return }
            let known = zip(others, times.dropFirst()).compactMap { route, time in time.map { (route, $0) } }
            guard var best = known.min(by: { $0.1 < $1.1 }) ?? (isDemo ? others.first.map { ($0, $0.idealTime) } : nil) else { return }
            best.0.trafficTime = best.1
            let saved = times[0].flatMap { RouteChoice.minutesSaved(from: $0, to: best.1) }
            // A recording cannot wait for real traffic.
            guard let minutes = saved ?? (isDemo ? 3 : nil) else { return }
            fasterWay = FasterWay(route: best.0, minutesSaved: minutes, spotID: spot.id)
            speak(localizer(.navSpeakFaster, minutes))
            try? await Task.sleep(for: .seconds(Motion.time(30)))
            if !Task.isCancelled, number == routeNumber { fasterWay = nil }
        }
    }

    /// `known` is a route from here that was already loaded.
    func start(to spot: ParkingSpot, by known: DrivingRoute? = nil) {
        self.spot = spot
        forgetFasterWay()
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
        location.useNavigationAccuracy()
        UIApplication.shared.isIdleTimerDisabled = true
        requestRoute()
    }

    /// The screen offers another try. Until then the GPS and the screen need not stay on.
    private func fail() {
        phase = .failed
        location.useBrowsingAccuracy()
        UIApplication.shared.isIdleTimerDisabled = false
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
        lockScreen.end()
        routeTask?.cancel()
        forgetFasterWay()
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

    /// For news that is not about the route.
    func say(_ text: String) { speak(text) }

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
        if let way = fasterWay, !RouteChoice.passes(here, way.route.path) { fasterWay = nil }
        lookForFasterWay(from: here)
        showOnLockScreen(progress)
    }

    // MARK: - Private

    private func showOnLockScreen(_ progress: RouteProgress) {
        guard let spot, let time = remainingTime else { return }
        let (now, status) = latest(spot) ?? (spot, "")
        let turn = nextManeuver
        lockScreen.show(DriveActivity.State(
            symbol: (turn?.direction ?? .straight).symbol,
            distance: localizer.distance(progress.distanceToManeuver),
            street: turn.map { $0.street ?? $0.instruction } ?? localizer(.navContinue),
            minutes: localizer.minutes(time),
            arrival: localizer(.navArrival, localizer.time(Date().addingTimeInterval(time))),
            level: now.level?.rawValue,
            levelName: now.level == nil ? localizer(.levelUnknown) : status,
            fraction: (progress.fraction * 100).rounded() / 100), to: spot.name, isRightToLeft: localizer.isRightToLeft)
    }

    private func requestRoute() {
        routeTask?.cancel()
        routeTask = nil
        guard let spot else { return }
        guard let current = location.current else {
            // The first position is on its way, but without permission it never comes.
            if location.isDenied { fail() }
            return
        }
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
                if phase != .driving { fail() }
            }
        }
    }

    private func follow(_ new: DrivingRoute) {
        route = new
        tracker = RouteTracker(steps: new.steps)
        routeNumber += 1
        forgetFasterWay()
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
        forgetFasterWay()
        lockScreen.end()
        phase = .arrived
        speak(localizer(spot?.isCarPark == true ? .navSpeakArrivedCarPark : .navSpeakArrived))
        // A forgotten arrival screen must not keep the GPS on in the driver's pocket.
        let number = routeNumber
        Task {
            try? await Task.sleep(for: .seconds(600))
            if phase == .arrived, number == routeNumber { end() }
        }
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
