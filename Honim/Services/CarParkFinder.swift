import Foundation
import MapKit
import ParkingCore

/// Finds car parks: the city's live list in Tel Aviv, Apple Maps, and the atlas of Israel.
/// Never fails: without an answer there are just no car parks to show.
@MainActor
final class CarParkFinder {
    static let radius = 1_000.0
    /// The city does not update its list more often than this.
    private static let refreshAfter: TimeInterval = 90
    /// Two car parks this close are one car park on both lists.
    private static let samePlace = 60.0
    /// A charging point this close belongs to the car park.
    private static let chargerReach = 80.0

    private var city: (list: CityCarParks, at: Date)?

    /// `known` comes from the atlas, which has the most places but seldom their names.
    func carParks(around centre: Coordinate, known: [ParkingSpot]) async -> [ParkingSpot] {
        async let apple = fromApple(around: centre)
        async let chargers = chargers(around: centre)
        var result = await fromCity(around: centre)
        for spot in await apple where !result.contains(where: { isSamePlace($0, spot) }) { result.append(spot) }
        var facts = known
        result = result.map { spot in
            guard let match = facts.first(where: { isSamePlace($0, spot) })?.facts else { return spot }
            facts.removeAll { isSamePlace($0, spot) }
            return spot.with(match)
        }
        let chargers = await chargers
        return (result + facts).map { spot in
            let hasOne = chargers.contains { $0.distance(to: spot.coordinate) < CarParkFinder.chargerReach }
            return hasOne ? spot.with(CarParkFacts(hasCharging: true)) : spot
        }
    }

    /// The charging points that Apple Maps knows.
    private func chargers(around centre: Coordinate) async -> [Coordinate] {
        let request = MKLocalPointsOfInterestRequest(center: centre.clCoordinate, radius: CarParkFinder.radius)
        request.pointOfInterestFilter = MKPointOfInterestFilter(including: [.evCharger])
        guard let answer = try? await MKLocalSearch(request: request).start() else { return [] }
        return answer.mapItems.map { Coordinate($0.placemark.coordinate) }
    }

    private func isSamePlace(_ a: ParkingSpot, _ b: ParkingSpot) -> Bool {
        a.coordinate.distance(to: b.coordinate) < CarParkFinder.samePlace
    }

    /// The newest levels for car parks that are already on the screen.
    func updated(_ spots: [ParkingSpot], around centre: Coordinate) async -> [ParkingSpot] {
        let fresh = Dictionary(await fromCity(around: centre).map { ($0.id, $0) }) { first, _ in first }
        return spots.map { old in
            if let new = fresh[old.id] { return old.facts.map { new.with($0) } ?? new }
            return old.reading?.source == .city ? old.with(LevelReading?.none) : old
        }
    }

    private func fromCity(around centre: Coordinate) async -> [ParkingSpot] {
        guard CityCarParks.covers(centre) else { return [] }
        if city.map({ Date().timeIntervalSince($0.at) > CarParkFinder.refreshAfter }) ?? true {
            var request = URLRequest(url: CityCarParks.url, cachePolicy: .reloadIgnoringLocalCacheData,
                                     timeoutInterval: 6)
            request.setValue("application/json", forHTTPHeaderField: "Accept")
            if let (data, _) = try? await URLSession.shared.data(for: request),
               let list = try? CityCarParks(data: data) {
                city = (list, Date())
            }
        }
        return city?.list.spots(around: centre, within: CarParkFinder.radius) ?? []
    }

    private func fromApple(around centre: Coordinate) async -> [ParkingSpot] {
        let request = MKLocalPointsOfInterestRequest(center: centre.clCoordinate, radius: CarParkFinder.radius)
        request.pointOfInterestFilter = MKPointOfInterestFilter(including: [.parking])
        guard let answer = try? await MKLocalSearch(request: request).start() else { return [] }
        return answer.mapItems.compactMap { item in
            guard let name = item.name else { return nil }
            let place = Coordinate(item.placemark.coordinate)
            let id = "apple|\(name)|\(Int(place.latitude * 10_000))|\(Int(place.longitude * 10_000))"
            return ParkingSpot(carPark: name, id: id, coordinate: place,
                               facts: CarParkFacts(address: item.placemark.title))
        }
        .sorted { $0.coordinate.distance(to: centre) < $1.coordinate.distance(to: centre) }
        .prefix(12)
        .map { $0 }
    }
}
