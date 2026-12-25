import ParkingCore
import SwiftUI

/// The colours of the parking levels. Colour never stands alone: a word or a sign says the same.
extension ParkingLevel {
    var fill: Color {
        switch self {
        case .open: return Color("LevelOpen")
        case .few: return Color("LevelFew")
        case .full: return Color("LevelFull")
        }
    }

    /// Text on top of `fill`.
    var ink: Color { self == .few ? Color("Ink") : .white }

    var symbol: String {
        switch self {
        case .open: return "checkmark"
        case .few: return "exclamationmark"
        case .full: return "xmark"
        }
    }
}
