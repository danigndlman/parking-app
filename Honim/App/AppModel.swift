import CoreLocation
import MapKit
import Observation
import ParkingCore
import SwiftUI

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
    let localizer = Localizer()
    let location = LocationService()
    let car = ParkedCarStore()
    let navigation: NavigationSession

    private(set) var area: SearchArea = .aroundMe
    private(set) var state: SearchState = .idle
    private(set) var streets: [ParkingSpot] = []
    /// The kerbs drawn on the map.
    private(set) var stretches: [ParkingStretch] = []
    private(set) var driveTimes: [String: TimeInterval] = [:]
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

    private static let reportRadius = 1_000.0
    private static let kerbRadius = 500.0
    private let finder = StreetFinder()
    private var searchTask: Task<Void, Never>?
    private var lastSearchCentre: Coordinate?

    init() {
        let defaults = UserDefaults.standard
        voiceEnabled = defaults.object(forKey: "voiceEnabled") as? Bool ?? true
        showsTraffic = defaults.object(forKey: "showsTraffic") as? Bool ?? true
        carStyle = defaults.string(forKey: "carStyle").flatMap(CarStyle.init(rawValue:)) ?? .sun
        navigation = NavigationSession(localizer: localizer, location: location)
        navigation.isVoiceEnabled = { [weak self] in self?.voiceEnabled ?? false }
        navigation.nextSpot = { [weak self] current in self?.markTakenAndPickNext(current) }
    }

    // MARK: - Results

    var here: Coordinate? { location.current.map { Coordinate($0.coordinate) } }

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

    /// Reported spaces, and streets to look on.
    private var spots: [ParkingSpot] {
        guard let centre else { return [] }
        return reports.board.open(around: centre, within: AppModel.reportRadius, at: now)
            .map { ParkingSpot($0) } + streets
    }

    var ranked: [ParkingSpot] {
        guard let centre else { return [] }
        return ParkingRanker.rank(spots, from: centre, by: sortOrder,
                                  driveTimes: driveTimes, taken: taken, now: now)
    }

    /// The place shown in the main card: the chosen one, or the best one.
    var featured: ParkingSpot? {
        let ranked = ranked
        return ranked.first { $0.id == selectedID } ?? ranked.first
    }

    func tick() { now = Date() }

    /// Looks for parking around one of the driver's places.
    func go(to place: Place) {
        places.store(place, as: .destination)
        search(.destination(name: place.name, coordinate: place.coordinate))
    }

    func isTaken(_ spot: ParkingSpot) -> Bool { taken.contains(spot.id, at: now) }

    /// What is known about parking at this place.
    func status(of spot: ParkingSpot) -> String {
        if isTaken(spot) { return localizer(.spotTaken) }
        switch spot.kind {
        case .reported(let date):
            let minutes = Int(now.timeIntervalSince(date) / 60)
            return minutes < 1 ? localizer(.spotReportedNow) : localizer(.spotReportedAgo, minutes)
        case .allowed(isPaid: true, _): return localizer(.spotAllowedPaid)
        case .allowed: return localizer(.spotAllowed)
        case .unverified: return localizer(.spotUnverified)
        }
    }

    func distance(to spot: ParkingSpot) -> Double? {
        centre.map { spot.coordinate.distance(to: $0) }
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
        guard let coordinate = here ?? spot?.coordinate else { return }
        car.park(at: coordinate, placeName: spot?.name)
        if let spot { reports.remove(spot.id) }
    }

    // MARK: - Reports

    func report(_ kind: ParkingReport.Kind) {
        // A driver who walks back may report on the way, so the saved place is the better one.
        let saved = kind == .leaving ? car.car?.coordinate : nil
        guard let place = saved ?? here else {
            notice = localizer(.carNoLocation)
            return
        }
        if kind == .leaving { car.clear() }
        let locale = localizer.locale
        Task {
            let street = try? await StreetFinder.streetName(at: place, locale: locale)
            reports.add(ParkingReport(kind: kind, coordinate: place,
                                      street: street ?? localizer(.reportUnnamed)))
            tick()
            notice = localizer(.reportThanks)
        }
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
        lastSearchCentre = centre
        state = .searching
        stretches = finder.map.stretches(around: centre, within: AppModel.kerbRadius)
        tick()
        let locale = localizer.locale
        let minimum = newArea == .aroundMe ? 60.0 : 0
        searchTask = Task {
            do {
                let found = try await finder.streets(around: centre, atLeast: minimum, locale: locale)
                guard !Task.isCancelled else { return }
                streets = found
                driveTimes = [:]
                #if DEBUG
                if ReportStore.showsExamples {
                    reports.addExamples(on: finder.map.spots(around: centre, within: 900, atLeast: 350, limit: 4))
                }
                #endif
                state = .loaded
                await loadDriveTimes()
            } catch {
                guard !Task.isCancelled else { return }
                streets = []
                driveTimes = [:]
                state = .failed
            }
        }
    }

    func retry() { search(area) }

    /// Only the nearest few, because Apple limits how often routes can be requested.
    private func loadDriveTimes() async {
        guard let here, let centre else { return }
        for spot in ParkingRanker.rank(spots, from: centre).prefix(6) {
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
