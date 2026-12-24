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
    private(set) var spots: [ParkingSpot] = []
    private(set) var driveTimes: [String: TimeInterval] = [:]
    private(set) var full = FullLots()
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

    private let parkingSearch = ParkingSearch()
    private var searchTask: Task<Void, Never>?
    private var lastSearchCentre: Coordinate?

    init() {
        let defaults = UserDefaults.standard
        voiceEnabled = defaults.object(forKey: "voiceEnabled") as? Bool ?? true
        showsTraffic = defaults.object(forKey: "showsTraffic") as? Bool ?? true
        carStyle = defaults.string(forKey: "carStyle").flatMap(CarStyle.init(rawValue:)) ?? .sun
        navigation = NavigationSession(localizer: localizer, location: location)
        navigation.isVoiceEnabled = { [weak self] in self?.voiceEnabled ?? false }
        navigation.nextSpot = { [weak self] current in self?.markFullAndPickNext(current) }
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

    var ranked: [ParkingSpot] {
        guard let centre else { return [] }
        return ParkingRanker.rank(spots, from: centre, by: sortOrder,
                                  driveTimes: driveTimes, full: full)
    }

    /// The car park shown in the main card: the chosen one, or the best one.
    var featured: ParkingSpot? {
        spots.first { $0.id == selectedID } ?? ranked.first
    }

    /// By distance, whatever order the list is shown in.
    var nearest: ParkingSpot? {
        centre.flatMap { ParkingRanker.rank(spots, from: $0, full: full).first }
    }

    /// Looks for parking around one of the driver's places.
    func go(to place: Place) {
        places.store(place, as: .destination)
        search(.destination(name: place.name, coordinate: place.coordinate))
    }

    func isFull(_ spot: ParkingSpot) -> Bool { full.contains(spot.id) }

    func distance(to spot: ParkingSpot) -> Double? {
        centre.map { spot.coordinate.distance(to: $0) }
    }

    func toggleFull(_ spot: ParkingSpot) {
        if isFull(spot) {
            full.unmark(spot.id)
        } else {
            full.mark(spot.id)
            if selectedID == spot.id { selectedID = nil }
        }
    }

    private func markFullAndPickNext(_ current: ParkingSpot) -> ParkingSpot? {
        full.mark(current.id)
        // With a destination, stay close to it; otherwise stay close to the driver.
        guard let origin = hasDestination ? centre : (here ?? centre) else { return nil }
        let next = ParkingRanker.next(in: spots, from: origin, full: full)
        selectedID = next?.id
        return next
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
        let fallbackName = localizer(.spotUnnamed)
        searchTask = Task {
            do {
                let found = try await parkingSearch.carParks(around: centre, unnamed: fallbackName)
                guard !Task.isCancelled else { return }
                spots = found
                driveTimes = [:]
                state = .loaded
                await loadDriveTimes()
            } catch {
                guard !Task.isCancelled else { return }
                spots = []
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
