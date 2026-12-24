import SwiftUI

/// The trip as a kerb: the car moves along it towards the car park.
struct TripBar: View {
    let fraction: Double
    let car: CarStyle
    @Environment(\.layoutDirection) private var direction

    var body: some View {
        GeometryReader { geometry in
            let carWidth = 58.0
            let track = max(1, geometry.size.width - carWidth)
            let place = track * min(1, max(0, fraction))
            ZStack(alignment: .bottomLeading) {
                Capsule().fill(Color("PanelFill")).frame(height: 10)
                Kerb()
                    .frame(width: place + carWidth / 2, height: 10)
                    .clipShape(Capsule())
                // The picture faces left, which is forwards in Hebrew.
                car.side.resizable().scaledToFit()
                    .scaleEffect(x: direction == .rightToLeft ? 1 : -1)
                    .frame(width: carWidth)
                    .offset(x: direction == .rightToLeft ? -place : place, y: -5)
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .frame(height: 42)
        .animation(.linear(duration: 0.95), value: fraction)
        .accessibilityHidden(true)
    }
}

/// Blue and white blocks, as on a street with paid parking.
private struct Kerb: View {
    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color("CurbBlue")))
            for x in stride(from: 22.0, to: size.width, by: 44) {
                context.fill(Path(CGRect(x: x, y: 1.5, width: 22, height: size.height - 3)), with: .color(.white))
            }
        }
    }
}
