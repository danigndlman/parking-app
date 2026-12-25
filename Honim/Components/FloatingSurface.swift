import SwiftUI

extension View {
    /// The system's glass on iOS 26, and its blur material before that.
    @ViewBuilder
    func floatingSurface(cornerRadius: CGFloat = 26) -> some View {
        if #available(iOS 26, *) {
            glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
        } else {
            background(.regularMaterial, in: RoundedRectangle(cornerRadius: cornerRadius))
        }
    }
}

/// A large button for the one main action on a screen.
struct MainActionStyle: ButtonStyle {
    enum Tone { case blue, sun, ink }
    var tone: Tone = .blue

    private var fill: String {
        switch tone {
        case .blue: return "CurbBlue"
        case .sun: return "Sun"
        case .ink: return "Ink"
        }
    }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.title3.bold())
            .foregroundStyle(tone == .sun ? Color("Ink") : .white)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(Color(fill), in: RoundedRectangle(cornerRadius: 18))
            .brightness(configuration.isPressed ? -0.07 : 0)
            .contentShape(Rectangle())
            .sensoryFeedback(.impact(weight: .light), trigger: configuration.isPressed) { _, pressed in pressed }
    }
}
