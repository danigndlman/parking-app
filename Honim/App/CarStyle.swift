import ParkingCore
import SwiftUI

/// The driver's car, drawn on the map, while driving and in the lobby.
enum CarStyle: String, CaseIterable, Identifiable {
    case sun, coral, mint, sky, pearl
    var id: String { rawValue }

    /// The full studio picture, which lines up with the `kerb` picture.
    @MainActor var stage: Image { Image("stage-\(rawValue)") }
    @MainActor var side: Image { Image("car-side-\(rawValue)") }
    @MainActor var rear: Image { Image("car-rear-\(rawValue)") }
    @MainActor var top: Image { Image("car-top-\(rawValue)") }

    var nameKey: TextKey {
        switch self {
        case .sun: return .garageSun
        case .coral: return .garageCoral
        case .mint: return .garageMint
        case .sky: return .garageSky
        case .pearl: return .garagePearl
        }
    }
}
