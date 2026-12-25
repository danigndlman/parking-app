import SwiftUI

/// A place on the map: a P with the drive time, or with the street while driving.
/// Green means that a driver reported an open space.
struct ParkingPin: View {
    let text: String?
    var isChosen = false
    var isReported = false
    var isTaken = false

    var body: some View {
        VStack(spacing: -1) {
            HStack(spacing: 6) {
                Text(verbatim: "P")
                    .font(.system(size: isChosen ? 17 : 14, weight: .bold, design: .rounded))
                    .foregroundStyle(isChosen ? fill : .white)
                    .frame(width: isChosen ? 28 : 23, height: isChosen ? 28 : 23)
                    .background(isChosen ? .white : accent, in: Circle())
                if let text {
                    Text(text)
                        .font(.system(size: isChosen ? 17 : 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(isChosen ? .white : Color("Ink"))
                        .lineLimit(1)
                        .padding(.trailing, 6)
                }
            }
            .padding(5)
            .background(fill, in: Capsule())
            PinTip().fill(fill).frame(width: 15, height: 8)
        }
        .fixedSize()
        .shadow(color: .black.opacity(0.28), radius: 4, y: 2)
    }

    private var accent: Color { isTaken ? .gray : Color(isReported ? "Mint" : "CurbBlue") }
    private var fill: Color { isChosen ? accent : .white }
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
