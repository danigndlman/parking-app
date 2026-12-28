import CoreLocation
import MapKit
import Observation
import ParkingCore
import SwiftUI
import WidgetKit

/// Where the app looks for parking.
enum SearchArea: Equatable {
    case aroundMe
    case destination(name: String, coordinate: Coordinate)
    case mapArea(Coordinate)
}

enum SearchState: Equatable {
    case idle, searching, loaded, failed
}

@Observable
@MainActor
final class AppModel {
    /// Siri and the Shortcuts app work with the same model as the screens.
    static let shared = AppModel()

    let localizer = Localizer()
    let location = LocationService()
    let car = ParkedCarStore()
    let carMonitor = CarMonitor()
    let navigation: NavigationSession
    /// A part of the app that a widget or Siri asked for. The lobby opens it.
    var askedFor: AppLink?

    private(set) var area: SearchArea = .aroundMe
    private(set) var state: SearchState = .idle
    private(set) var streets: [ParkingSpot] = []
    private(set) var carParks: [ParkingSpot] = []
    var filter: ParkingFilter = .all {
        didSet {
            if filter != oldValue { filterChanged() }
        }
    }
    /// Hides full places and those nobody knows about.
    var onlyWithRoom = false {
        didSet {
            if onlyWithRoom != oldValue { filterChanged() }
        }
    }
    /// Shows only car parks that have all of these.
    var needs: Set<ParkingNeed> = [] {
        didSet {
            if needs != oldValue { filterChanged() }
        }
    }
    /// Only what some car park here is known to have.
    var availableNeeds: [ParkingNeed] {
        ParkingNeed.allCases.filter { need in needs.contains(need) || carParks.contains { need.isMet(by: $0) } }
    }
    /// Everything around the centre, with what is known about it now.
    private var allSpots: [ParkingSpot] = []
    /// The kerbs drawn on the map.
    private(set) var kerbs: [ParkingKerb] = []
    private(set) var driveTimes: [String: TimeInterval] = [:]
    /// The way on foot from a space to the destination.
    private(set) var walks: [String: (path: [Coordinate], time: TimeInterval)] = [:]
    private(set) var taken = TakenSpots()
    /// Moves on with `tick()`, so that old reports leave the screen.
    private(set) var now = Date()
    /// A short confirmation over the map.
    var notice: String?
    var selectedID: String?
    var sortOrder: ParkingOrder = .distance

    var voiceEnabled: Bool {
        didSet { UserDefaults.standard.set(voiceEnabled, forKey: "voiceEnabled") }
    }
    var showsTraffic: Bool {
        didSet { UserDefaults.standard.set(showsTraffic, forKey: "showsTraffic") }
    }
    var carStyle: CarStyle {
        didSet { UserDefaults.standard.set(carStyle.rawValue, forKey: "carStyle") }
    }
    let places = PlacesStore()
    let reports = ReportStore()
    let score = DriverScoreStore()

    private static let reportRadius = 1_000.0
    private static let kerbRadius = 500.0
    private let library = ParkingLibrary.load()
    private let finder = StreetFinder()
    private let carParkFinder = CarParkFinder()
    private var stretches: [ParkingStretch] = []
    private var searchTask: Task<Void, Never>?
    private var timesTask: Task<Void, Never>?
    private var lastSearchCentre: Coordinate?

    init() {
        let defaults = UserDefaults.standard
        voiceEnabled = defaults.object(forKey: "voiceEnabled") as? Bool ?? true
        showsTraffic = defaults.object(forKey: "showsTraffic") as? Bool ?? false
        carStyle = defaults.string(forKey: "carStyle").flatMap(CarStyle.init(rawValue:)) ?? .sun
        navigation = NavigationSession(localizer: localizer, location: location)
        navigation.isVoiceEnabled = { [weak self] in self?.voiceEnabled ?? false }
        navigation.nextSpot = { [weak self] current in self?.markTakenAndPickNext(current) }
        navigation.latest = { [weak self] spot in self.map { ($0.latest(spot), $0.status(of: $0.latest(spot))) } }
        // Not through the screens, because a drive goes on while the phone is locked.
        location.moved = { [weak self] in self?.moved() }
        carMonitor.parked = { [weak self] in self?.parkedByItself() }
        car.changed = { [weak self] in self?.updateWidget() }
        updateWidget()
        #if DEBUG
        // `-demoDestination "name,latitude,longitude"` opens the app with a search there, for the screen tests.
        let demo = defaults.string(forKey: "demoDestination")?.split(separator: ",").map(String.init) ?? []
        if demo.count == 3, let latitude = Double(demo[1]), let longitude = Double(demo[2]) {
            search(.destination(name: demo[0], coordinate: Coordinate(latitude: latitude, longitude: longitude)))
        }
        #endif
    }

    // MARK: - Results

    var here: Coordinate? { location.current.map { Coordinate($0.coordinate) } }

    /// Good enough to find a parked car again, or to say which street this is.
    var exactHere: Coordinate? { location.isExact ? here : nil }

    /// The point that "nearest" is measured from.
    var centre: Coordinate? {
        switch area {
        case .aroundMe: return here
        case .destination(_, let coordinate), .mapArea(let coordinate): return coordinate
        }
    }

    var hasDestination: Bool {
        if case .destination = area { return true }
        return false
    }

    private var spots: [ParkingSpot] {
        allSpots.filter { spot in
            filter.includes(spot) && (!onlyWithRoom || (spot.hasRoom && !isTaken(spot)))
                && needs.allSatisfy { $0.isMet(by: spot) }
        }
    }

    private func filterChanged() {
        selectedID = nil
        updateSpots()
        timesTask?.cancel()
        timesTask = Task { await loadDriveTimes() }
    }

    /// Puts the reports on the streets. Called whenever something changes, because the map
    /// asks for the result many times a second.
    private func updateSpots() {
        now = Date()
        guard let centre else {
            allSpots = []
            kerbs = []
            return
        }
        let board = reports.board
        allSpots = board.applied(to: streets, around: centre, within: AppModel.reportRadius, at: now)
            + carParks.map { $0.current(at: now) }
        kerbs = filter == .carParks ? [] : stretches.map { stretch in
            ParkingKerb(stretch: stretch, level: board.reading(on: [stretch.name, stretch.englishName].compactMap { $0 },
                                                        near: stretch.path, at: now)?.level)
        }
        .filter { !onlyWithRoom || $0.level == .open || $0.level == .few }
    }

    var ranked: [ParkingSpot] {
        guard let centre else { return [] }
        return ParkingRanker.rank(spots, from: centre, by: sortOrder,
                                  driveTimes: driveTimes, taken: taken, now: now)
    }

    /// The same place with what is known about it now. A place that has left the results, such as
    /// a report that got too old during the drive, does not keep its level.
    func latest(_ spot: ParkingSpot) -> ParkingSpot { allSpots.first { $0.id == spot.id } ?? spot.current(at: now) }

    /// The place shown in the main card: the chosen one, or the best one.
    var featured: ParkingSpot? {
        let ranked = ranked
        return ranked.first { $0.id == selectedID } ?? ranked.first
    }

    func tick() {
        updateSpots()
        lookForNews()
    }

    // MARK: - A place that opens up on the way

    /// A place near the destination that got room during the drive.
    private(set) var news: ParkingSpot?
    @ObservationIgnored private var freed: FreedPlaces?

    private func lookForNews() {
        // Without shared reports there is nothing new to hear on the way.
        guard ReportSharing.isOn || Community.isDemo, case .destination(_, let goal) = area,
              navigation.phase == .driving, let target = navigation.spot.map(latest) else {
            freed = nil
            news = nil
            return
        }
        if let current = news.map(latest), !current.hasRoom || isTaken(current) || current.id == target.id { news = nil }
        var places = freed ?? FreedPlaces()
        var found = places.update(with: spots, around: goal, target: target, taken: taken, at: now)
        #if DEBUG
        if Community.isDemo, freed != nil, news == nil { found = spots.first { $0.hasRoom && $0.id != target.id } }
        #endif
        freed = places
        guard let found else { return }
        news = found
        navigation.say(localizer(.newsSpeak, found.name))
    }

    func takeNews() {
        guard let spot = news else { return }
        news = nil
        freed = nil
        selectedID = spot.id
        navigation.start(to: spot)
    }

    func declineNews() { news = nil }

    /// Asks the city again how full its car parks are.
    func refreshCarParks() async {
        guard state == .loaded, let centre = lastSearchCentre,
              carParks.contains(where: { $0.id.hasPrefix("city|") }) else { return }
        let updated = await carParkFinder.updated(carParks, around: centre)
        // A new search may have started in the meantime.
        guard state == .loaded, centre == lastSearchCentre else { return }
        carParks = updated
        updateSpots()
    }

    /// Looks for parking around one of the driver's places.
    func go(to place: Place) {
        places.store(place, as: .destination)
        search(.destination(name: place.name, coordinate: place.coordinate))
    }

    func isTaken(_ spot: ParkingSpot) -> Bool { taken.contains(spot.id, at: now) }

    /// What is known about parking at this place.
    func status(of spot: ParkingSpot) -> String {
        if isTaken(spot) { return localizer(.spotTaken) }
        if spot.kind == .leaving { return localizer(.spotLeaving) }
        if let level = spot.level { return localizer(level.nameKey) }
        switch spot.kind {
        case .allowed(isPaid: true, _): return localizer(.spotAllowedPaid)
        case .allowed: return localizer(.spotAllowed)
        case .unverified: return localizer(.spotUnverified)
        case .carPark: return localizer(.carParkUnnamed)
        case .leaving, .reported: return localizer(.levelUnknown)
        }
    }

    /// What kind of car park it is, from open data. Never a price, and never how full it is.
    func facts(of spot: ParkingSpot) -> [String] {
        guard let facts = spot.facts else { return [] }
        var texts: [String] = []
        if let spaces = facts.spaces { texts.append(localizer(.carParkSpaces, spaces)) }
        if let isPaid = facts.isPaid { texts.append(localizer(isPaid ? .carParkPaid : .carParkNoFee)) }
        switch facts.structure {
        case .plain: break
        case .underground: texts.append(localizer(.carParkUnderground))
        case .multiStorey: texts.append(localizer(.carParkMultiStorey))
        case .parkAndRide: texts.append(localizer(.carParkAndRide))
        }
        if let count = facts.disabledSpaces {
            texts.append(count > 0 ? localizer(.carParkDisabledCount, count) : localizer(.carParkDisabled))
        }
        if facts.hasCharging { texts.append(localizer(.carParkCharging)) }
        return texts
    }

    /// Who says how full it is, and how long ago.
    func source(of spot: ParkingSpot) -> String? {
        guard !isTaken(spot), let reading = spot.reading else { return nil }
        let minutes = Int(now.timeIntervalSince(reading.date) / 60)
        let age = minutes < 1 ? localizer(.levelNow) : localizer(.levelAgo, minutes)
        switch reading.source {
        case .city: return localizer(.levelFromCity, age)
        case .driver: return localizer(.levelFromDriver, age)
        case .example: return localizer(.levelExample)
        }
    }

    func distance(to spot: ParkingSpot) -> Double? {
        centre.map { spot.coordinate.distance(to: $0) }
    }

    /// Minutes on foot from the space to the destination, by Apple's paths where they are known.
    func walkMinutes(from spot: ParkingSpot) -> Int? {
        guard hasDestination, let distance = distance(to: spot) else { return nil }
        return walks[spot.id].map { DisplayMinutes.from($0.time) } ?? DisplayMinutes.walking(metres: distance)
    }

    /// Only for the chosen place, because Apple limits the requests.
    func loadWalk() async {
        guard case .destination(_, let target) = area, let spot = featured, walks[spot.id] == nil else { return }
        try? await Task.sleep(for: .milliseconds(600))
        guard !Task.isCancelled, let walk = await RouteService.walk(from: spot.coordinate, to: target),
              case .destination(_, let now) = area, now == target else { return }
        walks[spot.id] = walk
    }

    func toggleTaken(_ spot: ParkingSpot) {
        if isTaken(spot) {
            taken.unmark(spot.id)
        } else {
            taken.mark(spot.id)
            if selectedID == spot.id { selectedID = nil }
        }
        tick()
    }

    private func markTakenAndPickNext(_ current: ParkingSpot) -> ParkingSpot? {
        taken.mark(current.id)
        tick()
        // With a destination, stay close to it; otherwise stay close to the driver.
        guard let origin = hasDestination ? centre : (here ?? centre) else { return nil }
        let next = ParkingRanker.next(in: spots, from: origin, taken: taken, now: now)
        selectedID = next?.id
        return next
    }

    /// Saves where the car is. The space is not open any more.
    func park(in spot: ParkingSpot?) {
        guard let coordinate = exactHere ?? spot?.coordinate else { return }
        car.park(at: coordinate, placeName: spot?.name)
        if let spot { reports.remove(spot.id) }
    }

    private func moved() {
        if navigation.isActive {
            carMonitor.drove(at: location.current?.speed ?? 0)
            navigation.locationChanged()
        } else {
            locationChanged()
        }
    }

    /// The car's Bluetooth is gone. A connection that drops on the road is not a parked car.
    private func parkedByItself() {
        Task {
            // The last known place can be an old one, from before the drive.
            guard let place = await location.freshPlace(), place.speed < 3 else { return }
            let here = Coordinate(place.coordinate)
            let target = navigation.spot.flatMap { $0.coordinate.distance(to: here) < 150 ? $0 : nil }
            if navigation.isActive { navigation.end() }
            guard !isJustSaved(at: here) else { return }
            park(in: target)
            notice = localizer(.autoSaved)
            car.notifySaved(localizer(.autoSaved), localizer(.autoSavedText))
        }
    }

    /// For the Shortcuts app, which can run this while the app is closed.
    func parkWhereverThisIs() async -> Bool {
        guard let place = await location.freshPlace() else { return false }
        if !isJustSaved(at: Coordinate(place.coordinate)) { park(in: nil) }
        return true
    }

    /// Many drivers save the place, take a picture and set a reminder before they switch the car
    /// off. Saving it again by itself would delete all that.
    private func isJustSaved(at place: Coordinate) -> Bool {
        guard let saved = car.car else { return false }
        return saved.parkedAt.timeIntervalSinceNow > -900 && saved.coordinate.distance(to: place) < 100
    }

    func open(_ link: AppLink) {
        if link == .find, !navigation.isActive, area != .aroundMe { search(.aroundMe) }
        askedFor = link
    }

    /// The names of the places come in the language of the app.
    func languageChanged() {
        updateWidget()
        if state == .loaded, !navigation.isActive { retry() }
    }

    func updateWidget() {
        WidgetSnapshot(language: localizer.code, car: car.car).save()
        WidgetCenter.shared.reloadAllTimelines()
    }

    // MARK: - Reports

    func report(_ kind: ParkingReport.Kind) {
        // A driver who walks back may report on the way, so the saved place is the better one.
        let saved = kind == .leaving ? car.car?.coordinate : nil
        guard let place = saved ?? exactHere else {
            location.askForExactPlace()
            notice = localizer(.carNoLocation)
            return
        }
        if kind == .leaving { car.clear() }
        Task {
            let report = ParkingReport(kind: kind, coordinate: place,
                                       street: await streetName(at: place) ?? localizer(.reportUnnamed))
            reports.add(report)
            tick()
            let earned = DriverScoreStore.isOn ? score.count(report) : 0
            notice = earned > 0 ? localizer(.reportThanksPoints, earned) : localizer(.reportThanks)
        }
    }

    /// The app's own name for the street, so that a report finds its street, or else Apple's.
    func streetName(at place: Coordinate) async -> String? {
        if let street = await library.value.streets.street(at: place) {
            return localizer.locale.language.languageCode == .hebrew ? street.name : street.englishName ?? street.name
        }
        return try? await StreetFinder.streetName(at: place, locale: localizer.locale)
    }

    // MARK: - Search

    /// Searches again when the driver has moved well away from the last search.
    func locationChanged() {
        guard area == .aroundMe, !navigation.isActive, let here else { return }
        if state == .searching { return }
        if state == .loaded, let last = lastSearchCentre, last.distance(to: here) < 300 { return }
        if state == .failed, let last = lastSearchCentre, last.distance(to: here) < 100 { return }
        search(.aroundMe)
    }

    func search(_ newArea: SearchArea) {
        if newArea != area { selectedID = nil }
        area = newArea
        guard let centre else {
            // Waits for the first location; locationChanged() continues from here.
            state = .idle
            return
        }
        searchTask?.cancel()
        timesTask?.cancel()
        lastSearchCentre = centre
        state = .searching
        streets = []
        carParks = []
        stretches = []
        walks = [:]
        updateSpots()
        let locale = localizer.locale
        let minimum = newArea == .aroundMe ? 60.0 : 0
        searchTask = Task {
            let library = await library.value
            guard !Task.isCancelled else { return }
            stretches = library.streets.stretches(around: centre, within: AppModel.kerbRadius)
            updateSpots()
            let known = library.atlas.carParks(around: centre, within: CarParkFinder.radius,
                                               inEnglish: !localizer.isRightToLeft) { street in
                street.map { localizer(.carParkOnStreet, $0) } ?? localizer(.carParkUnnamed)
            }
            async let parks = carParkFinder.carParks(around: centre, known: known)
            let found = try? await finder.streets(around: centre, atLeast: minimum, in: library, locale: locale)
            let foundParks = await parks
            guard !Task.isCancelled else { return }
            streets = found ?? []
            carParks = foundParks
            driveTimes = [:]
            #if DEBUG
            if ReportStore.showsExamples { reports.addExamples(on: streets) }
            #endif
            updateSpots()
            state = found == nil && foundParks.isEmpty ? .failed : .loaded
            await loadDriveTimes()
        }
    }

    func retry() { search(area) }

    /// Only the nearest few, because Apple limits how often routes can be requested.
    private func loadDriveTimes() async {
        guard let here, let centre else { return }
        for spot in ParkingRanker.rank(spots, from: centre, taken: taken).prefix(6) where driveTimes[spot.id] == nil {
            guard !Task.isCancelled else { return }
            if let time = await RouteService.driveTime(from: here, to: spot.coordinate),
               !Task.isCancelled {
                driveTimes[spot.id] = time
            }
        }
    }
}

extension Coordinate {
    init(_ coordinate: CLLocationCoordinate2D) {
        self.init(latitude: coordinate.latitude, longitude: coordinate.longitude)
    }

    var clCoordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}
