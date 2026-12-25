import CoreLocation
import ParkingCore

/// Finds streets to park on: first the ones known to allow parking, then others nearby.
struct StreetFinder {
    private static let radius = 700.0
    /// With this many known streets there is no need to look for others.
    private static let enough = 4

    /// `minimum` keeps the driver from being sent to the place they are already in.
    func streets(around centre: Coordinate, atLeast minimum: Double, in library: ParkingLibrary,
                 locale: Locale) async throws -> [ParkingSpot] {
        let inEnglish = locale.language.languageCode != .hebrew
        let known = library.streets.spots(around: centre, within: StreetFinder.radius, atLeast: minimum,
                                          inEnglish: inEnglish)
        if known.count >= StreetFinder.enough { return known }
        let names = Set(known.map(\.name))
        let nearby = library.atlas.streets(around: centre, within: StreetFinder.radius, atLeast: minimum,
                                           inEnglish: inEnglish).filter { !names.contains($0.name) }
        if !nearby.isEmpty || !known.isEmpty { return known + nearby }
        // Outside Israel.
        return try await fromApple(around: centre, atLeast: minimum, locale: locale)
    }

    static func streetName(at place: Coordinate, locale: Locale) async throws -> String? {
        let location = CLLocation(latitude: place.latitude, longitude: place.longitude)
        // A new geocoder each time, because one geocoder answers only one question at a time.
        return try await CLGeocoder().reverseGeocodeLocation(location, preferredLocale: locale)
            .first?.thoroughfare
    }

    /// Asks Apple Maps for the street names at points on two rings around the centre.
    private func fromApple(around centre: Coordinate, atLeast minimum: Double,
                           locale: Locale) async throws -> [ParkingSpot] {
        let points = [130.0, 270.0].flatMap { distance in
            stride(from: 0.0, to: 360, by: 60).map { centre.moved(by: distance, towards: $0) }
        }
        return try await withThrowingTaskGroup(of: ParkingSpot?.self) { group in
            for point in points where point.distance(to: centre) >= minimum {
                group.addTask {
                    guard let name = try await StreetFinder.streetName(at: point, locale: locale) else { return nil }
                    return ParkingSpot(street: name, coordinate: point, kind: .unverified)
                }
            }
            var nearest: [String: ParkingSpot] = [:]
            var lastError: Error?
            while let result = await group.nextResult() {
                switch result {
                case .success(let spot?):
                    if let known = nearest[spot.name],
                       known.coordinate.distance(to: centre) <= spot.coordinate.distance(to: centre) { break }
                    nearest[spot.name] = spot
                case .success(nil): break
                case .failure(let error): lastError = error
                }
            }
            if nearest.isEmpty, let lastError { throw lastError }
            return Array(nearest.values)
        }
    }
}
