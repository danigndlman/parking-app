import Foundation
import Observation
import ParkingCore

/// What a chosen address is for.
enum PlacePurpose: Hashable {
    case destination, home, work, favourite
}

/// Home, work, saved places and recent destinations. Stored only on the phone.
@Observable
@MainActor
final class PlacesStore {
    private static let storageKey = "savedPlaces"
    private(set) var saved = SavedPlaces()

    init() {
        if let data = UserDefaults.standard.data(forKey: PlacesStore.storageKey),
           let stored = try? JSONDecoder().decode(SavedPlaces.self, from: data) {
            saved = stored
        }
    }

    func change(_ edit: (inout SavedPlaces) -> Void) {
        edit(&saved)
        if let data = try? JSONEncoder().encode(saved) {
            UserDefaults.standard.set(data, forKey: PlacesStore.storageKey)
        }
    }

    func toggleFavourite(_ place: Place) {
        change { $0.isFavourite(place) ? $0.removeFavourite(place) : $0.addFavourite(place) }
    }

    func store(_ place: Place, as purpose: PlacePurpose) {
        change {
            switch purpose {
            case .destination: $0.visited(place)
            case .home: $0.home = place
            case .work: $0.work = place
            case .favourite: $0.addFavourite(place)
            }
        }
    }
}
