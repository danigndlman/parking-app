import CoreLocation
import MapKit
import ParkingCore

/// Finds car parks with Apple Maps.
struct ParkingSearch {
    private let radii: [CLLocationDistance] = [700, 1_800, 5_000]
    private let enough = 6

    /// Widens the circle until there are enough results to choose from.
    func carParks(around centre: Coordinate, unnamed: String) async throws -> [ParkingSpot] {
        var found: [ParkingSpot] = []
        var succeeded = false
        var lastError: Error?
        for radius in radii {
            try Task.checkCancellation()
            do {
                found += try await parkingPlaces(around: centre, radius: radius, unnamed: unnamed)
                succeeded = true
            } catch {
                lastError = error
            }
            found = ParkingRanker.removingDuplicates(found)
            if found.count >= enough { break }
        }
        if !succeeded, let lastError { throw lastError }
        return found
    }

    private func parkingPlaces(around centre: Coordinate, radius: CLLocationDistance,
                               unnamed: String) async throws -> [ParkingSpot] {
        let request = MKLocalPointsOfInterestRequest(center: centre.clCoordinate, radius: radius)
        request.pointOfInterestFilter = MKPointOfInterestFilter(including: [.parking])
        do {
            let response = try await MKLocalSearch(request: request).start()
            return response.mapItems.map { ParkingSpot($0, unnamed: unnamed) }
        } catch let error as MKError where error.code == .placemarkNotFound {
            // Apple Maps reports "nothing here" as an error.
            return []
        }
    }
}

extension ParkingSpot {
    init(_ item: MKMapItem, unnamed: String) {
        let name = item.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        self.init(name: name.isEmpty ? unnamed : name,
                  coordinate: Coordinate(item.placemark.coordinate),
                  address: item.placemark.title,
                  phone: item.phoneNumber,
                  website: item.url)
    }

    @MainActor
    func openInAppleMaps() {
        coordinate.openInAppleMaps(name: name, mode: MKLaunchOptionsDirectionsModeDriving)
    }
}

extension Coordinate {
    @MainActor
    func openInAppleMaps(name: String?, mode: String) {
        let item = MKMapItem(placemark: MKPlacemark(coordinate: clCoordinate))
        item.name = name
        item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: mode])
    }
}
