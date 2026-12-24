import SwiftUI

/// The driver's car beside a blue and white kerb. Day or night follows the
/// phone's appearance.
struct StreetScene: View {
    let car: CarStyle
    var drivesIn = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasArrived = false

    var body: some View {
        StudioGround()
            .overlay {
                // Both pictures were made from the same viewpoint, so they share a frame.
                ZStack {
                    Image("kerb").resizable()
                    car.stage.resizable()
                        // Along the kerb, from its far end.
                        .scaleEffect(isWaiting ? 0.55 : 1)
                        .offset(x: isWaiting ? 420 : 0, y: isWaiting ? -110 : 0)
                }
                .aspectRatio(1.29, contentMode: .fit)
                .fixedSize(horizontal: false, vertical: true)
                .environment(\.layoutDirection, .leftToRight)
            }
            .clipped()
            .accessibilityHidden(true)
            .onAppear {
                withAnimation(.easeOut(duration: 1.1)) { hasArrived = true }
            }
    }

    private var isWaiting: Bool { drivesIn && !hasArrived && !reduceMotion }
}

/// Sky and floor behind the car, by day or by night.
struct StudioGround: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let isNight = colorScheme == .dark
        let sky = isNight ? [Color(red: 0.04, green: 0.07, blue: 0.19), Color(red: 0.14, green: 0.21, blue: 0.39)]
            : [Color(red: 0.73, green: 0.87, blue: 0.96), Color(red: 0.92, green: 0.96, blue: 0.98)]
        let floor = isNight ? Color(red: 0.11, green: 0.15, blue: 0.26) : Color(red: 0.84, green: 0.87, blue: 0.88)
        return LinearGradient(stops: [.init(color: sky[0], location: 0), .init(color: sky[1], location: 0.46),
                                      .init(color: floor, location: 0.462), .init(color: floor, location: 1)],
                              startPoint: .top, endPoint: .bottom)
    }
}

/// Paper pieces falling over the arrival picture.
struct Confetti: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let colors: [Color] = [Color("Sun"), .white, Color("Mint"), .red]

    var body: some View {
        if !reduceMotion {
            TimelineView(.animation) { timeline in
                Canvas { context, size in
                    let time = timeline.date.timeIntervalSinceReferenceDate
                    for index in 0..<32 {
                        let seed = Double(index) * 0.618
                        let phase = (time / (2.6 + seed.truncatingRemainder(dividingBy: 1)) + seed)
                            .truncatingRemainder(dividingBy: 1)
                        var piece = context
                        piece.translateBy(x: size.width * seed.truncatingRemainder(dividingBy: 1),
                                          y: (size.height + 40) * phase - 20)
                        piece.rotate(by: .radians(phase * 9 + seed))
                        piece.fill(Path(CGRect(x: -5, y: -8, width: 10, height: 16)),
                                   with: .color(colors[index % colors.count]))
                    }
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}
