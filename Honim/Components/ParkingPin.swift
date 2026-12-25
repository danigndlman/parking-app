import SwiftUI

/// A place on the map, in the colour of its level: a road for a street or a P for a car
/// park, with the drive time, or with the name while driving.
struct ParkingPin: View {
    let symbol: String
    let text: String?
    let colours: SpotColours
    var isChosen = false
    /// Pins drop onto the map one after the other.
    var delay = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasLanded = false

    var body: some View {
        let size: CGFloat = isChosen ? 34 : 24
        VStack(spacing: -1) {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: size * 0.52, weight: .heavy))
                    .foregroundStyle(colours.fill)
                    .frame(width: size, height: size)
                    .background(.white, in: Circle())
                if let text {
                    Text(text)
                        .font(.system(size: isChosen ? 20 : 15, weight: .bold, design: .rounded))
                        .foregroundStyle(colours.ink)
                        .lineLimit(1)
                        .padding(.trailing, isChosen ? 9 : 6)
                }
            }
            .padding(isChosen ? 5 : 4)
            .background(colours.fill, in: Capsule())
            .overlay(Capsule().strokeBorder(.white, lineWidth: isChosen ? 3 : 1.5))
            PinTip().fill(isChosen ? .white : colours.fill).frame(width: 15, height: 8)
        }
        .fixedSize()
        .shadow(color: .black.opacity(0.3), radius: 4, y: 2)
        .scaleEffect(hasLanded || reduceMotion ? 1 : 0.01, anchor: .bottom)
        .onAppear {
            withAnimation(.spring(duration: 0.45, bounce: 0.45).delay(delay)) { hasLanded = true }
        }
    }
}

private struct PinTip: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}
