import Foundation
import ParkingCore

/// The parking data that comes with the app. Reading it takes a moment, so it happens
/// away from the screen.
struct ParkingLibrary: Sendable {
    /// Streets where parking is allowed, mostly in Tel Aviv.
    let streets: StreetMap
    /// Every known car park and street in Israel.
    let atlas: ParkingAtlas

    static func load() -> Task<ParkingLibrary, Never> {
        Task.detached(priority: .userInitiated) {
            ParkingLibrary(streets: data("street-parking").flatMap { try? StreetMap(data: $0) } ?? StreetMap(),
                           atlas: data("parking-atlas").flatMap { try? ParkingAtlas(data: $0) } ?? ParkingAtlas())
        }
    }

    private static func data(_ name: String) -> Data? {
        Bundle.main.url(forResource: name, withExtension: "json").flatMap { try? Data(contentsOf: $0) }
    }
}
