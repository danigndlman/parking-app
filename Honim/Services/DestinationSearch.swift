import MapKit
import Observation
import ParkingCore

/// Suggestions while the driver types a destination.
@Observable
@MainActor
final class DestinationSearch: NSObject {
    private(set) var results: [MKLocalSearchCompletion] = []
    private(set) var hasNoResults = false
    @ObservationIgnored private let completer = MKLocalSearchCompleter()

    override init() {
        super.init()
        completer.delegate = self
        completer.resultTypes = [.address, .pointOfInterest]
    }

    func update(query: String, near centre: Coordinate?) {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        hasNoResults = false
        guard !text.isEmpty else {
            completer.cancel()
            results = []
            return
        }
        if let centre {
            completer.region = MKCoordinateRegion(center: centre.clCoordinate,
                                                  latitudinalMeters: 50_000,
                                                  longitudinalMeters: 50_000)
        }
        completer.queryFragment = text
    }

    func coordinate(of completion: MKLocalSearchCompletion) async throws -> Coordinate? {
        let request = MKLocalSearch.Request(completion: completion)
        let response = try await MKLocalSearch(request: request).start()
        return response.mapItems.first.map { Coordinate($0.placemark.coordinate) }
    }

    private func show(_ new: [MKLocalSearchCompletion]) {
        results = new
        hasNoResults = new.isEmpty
    }
}

extension DestinationSearch: MKLocalSearchCompleterDelegate {
    // MapKit calls these on the main thread.
    nonisolated func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        MainActor.assumeIsolated { show(completer.results) }
    }

    nonisolated func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        MainActor.assumeIsolated { show([]) }
    }
}
