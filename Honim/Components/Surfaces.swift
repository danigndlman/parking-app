import SwiftUI

/// The shape of everything in the app: a sign with softly rounded corners.
struct Plate: InsettableShape {
    let radius: CGFloat
    private var inset: CGFloat = 0

    init(_ radius: CGFloat) { self.radius = radius }

    func path(in rect: CGRect) -> Path {
        RoundedRectangle(cornerRadius: max(0, radius - inset), style: .continuous).path(in: rect.insetBy(dx: inset, dy: inset))
    }

    func inset(by amount: CGFloat) -> Plate {
        var plate = self
        plate.inset += amount
        return plate
    }
}

/// Gives way a little under the finger.
struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(.smooth(duration: Motion.time(0.18)), value: configuration.isPressed)
    }
}

/// A large button for the one main action on a screen: the white of the lines on the road.
struct MainActionStyle: ButtonStyle {
    var isQuiet = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.app(.title3, .bold))
            .foregroundStyle(isQuiet ? Color("Paint") : Color("Ink"))
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(isQuiet ? Color("PanelFill") : Color("Paint"), in: Plate(15))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.smooth(duration: Motion.time(0.18)), value: configuration.isPressed)
            .contentShape(Rectangle())
            .sensoryFeedback(.impact(weight: .light), trigger: configuration.isPressed) { _, pressed in pressed }
    }
}

/// Words, and a road with running orange dashes that leads to the pin of the logo.
struct RoadLabel: View {
    let text: String

    var body: some View {
        HStack(spacing: 14) {
            Text(text).fixedSize()
            RoadDashes(isRunning: true, weight: 5)
            ZStack(alignment: .top) {
                PinShape().fill(Color("Pin"))
                Circle().fill(.white).frame(width: 10, height: 10).padding(.top, 6)
            }
            .frame(width: 22, height: 30)
            .accessibilityHidden(true)
        }
        .padding(.horizontal, 20)
    }
}

/// The pin of the logo. Its tip is the place.
struct PinShape: Shape {
    func path(in rect: CGRect) -> Path {
        let radius = rect.width / 2
        let middle = CGPoint(x: rect.midX, y: rect.minY + radius)
        let tip = CGPoint(x: rect.midX, y: rect.maxY)
        let lower = rect.minY + radius + (rect.height - radius) * 0.42
        var path = Path()
        path.move(to: tip)
        path.addCurve(to: CGPoint(x: rect.minX, y: middle.y), control1: CGPoint(x: rect.midX - radius * 0.3, y: rect.maxY - radius * 0.35),
                      control2: CGPoint(x: rect.minX, y: lower))
        path.addArc(center: middle, radius: radius, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        path.addCurve(to: tip, control1: CGPoint(x: rect.maxX, y: lower),
                      control2: CGPoint(x: rect.midX + radius * 0.3, y: rect.maxY - radius * 0.35))
        path.closeSubpath()
        return path
    }
}
