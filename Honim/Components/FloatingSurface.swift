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

/// A large raised button for the one main action on a screen. It sinks when pressed.
struct MainActionStyle: ButtonStyle {
    enum Tone { case blue, sun }
    var tone: Tone = .blue
    var fillsWidth = true

    func makeBody(configuration: Configuration) -> some View {
        let depth: CGFloat = 5
        let shape = RoundedRectangle(cornerRadius: 19)
        configuration.label
            .font(.title3.weight(.heavy))
            .foregroundStyle(tone == .sun ? Color("Ink") : .white)
            .frame(maxWidth: fillsWidth ? .infinity : nil, minHeight: 56)
            .background(Color(tone == .sun ? "Sun" : "CurbBlue"), in: shape)
            .offset(y: configuration.isPressed ? depth : 0)
            .background(shape.fill(Color(tone == .sun ? "SunShade" : "CurbShade")).offset(y: depth))
            .padding(.bottom, depth)
            .contentShape(Rectangle())
            .sensoryFeedback(.impact(weight: .light), trigger: configuration.isPressed) { _, pressed in pressed }
    }
}
