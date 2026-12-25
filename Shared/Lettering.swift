import SwiftUI
import UIKit

/// The app's own letters: Rubik, the same as in the logo. They grow with the text size that the
/// driver has chosen in the phone's settings.
enum Lettering: String {
    case regular = "Rubik-Regular"
    case medium = "Rubik-Medium"
    case semibold = "Rubik-SemiBold"
    case bold = "Rubik-Bold"
    case heavy = "Rubik-ExtraBold"

    static func size(of style: Font.TextStyle) -> CGFloat {
        switch style {
        case .largeTitle: return 34
        case .title: return 28
        case .title2: return 22
        case .title3: return 20
        case .headline, .body: return 17
        case .callout: return 16
        case .subheadline: return 15
        case .footnote: return 13
        case .caption: return 12
        default: return 11
        }
    }
}

extension Font {
    static func app(_ style: Font.TextStyle, _ weight: Lettering = .regular) -> Font {
        .custom(weight.rawValue, size: Lettering.size(of: style), relativeTo: style)
    }

    /// For the few numbers that must be read from a distance.
    static func app(size: CGFloat, _ weight: Lettering = .heavy) -> Font {
        .custom(weight.rawValue, size: size, relativeTo: .largeTitle)
    }
}

extension UIFont {
    static func app(size: CGFloat, _ weight: Lettering) -> UIFont {
        UIFont(name: weight.rawValue, size: size) ?? .systemFont(ofSize: size, weight: .bold)
    }
}
