import ParkingCore
import SwiftUI

/// The driver's car, drawn on the map, while driving and in the lobby.
enum CarStyle: String, CaseIterable, Identifiable {
    case sun, coral, mint, sky, pearl
    var id: String { rawValue }

    /// The same colours as in `design/car.js`.
    var paint: UIColor {
        switch self {
        case .sun: return UIColor(red: 1, green: 0.706, blue: 0, alpha: 1)
        case .coral: return UIColor(red: 0.91, green: 0.263, blue: 0.18, alpha: 1)
        case .mint: return UIColor(red: 0.09, green: 0.651, blue: 0.498, alpha: 1)
        case .sky: return UIColor(red: 0.122, green: 0.435, blue: 0.878, alpha: 1)
        case .pearl: return UIColor(red: 0.914, green: 0.929, blue: 0.949, alpha: 1)
        }
    }

    /// The full studio picture, which lines up with the `kerb` picture.
    @MainActor var stage: Image { Image("stage-\(rawValue)") }
    @MainActor var side: Image { Image("car-side-\(rawValue)") }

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
