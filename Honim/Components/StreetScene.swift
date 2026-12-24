import SwiftUI

/// The illustrated street with the driver's car beside the kerb. Day or night
/// follows the phone's appearance.
struct StreetScene: View {
    let car: CarStyle
    var carWidth: CGFloat = 270
    var carAlignment: Alignment = .bottom
    var drivesIn = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasArrived = false

    var body: some View {
        Color.clear
            .overlay(alignment: .bottom) {
                Image("scene").resizable().scaledToFill()
            }
            .overlay(alignment: carAlignment) {
                car.side
                    .resizable()
                    .scaledToFit()
                    .flipsForRightToLeftLayoutDirection(true)
                    .frame(width: carWidth)
                    .padding(.horizontal, 10)
                    .offset(x: isWaiting ? -420 : 0)
            }
            .clipped()
            .accessibilityHidden(true)
            .onAppear {
                withAnimation(.spring(duration: 1.1, bounce: 0.18)) { hasArrived = true }
            }
    }

    private var isWaiting: Bool { drivesIn && !hasArrived && !reduceMotion }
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
