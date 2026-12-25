import ParkingCore
import SwiftUI

/// The kerb where parking is allowed: painted blue and white.
struct Kerb: View {
    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color("CurbBlue")))
            for x in stride(from: 30.0, to: size.width, by: 60) {
                context.fill(Path(CGRect(x: x, y: 0, width: 30, height: size.height)), with: .color(Color("Paint")))
            }
        }
        .frame(height: 9)
        .accessibilityHidden(true)
    }
}

/// A kerb whose blocks run past while something is loading.
struct RunningKerb: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isRunning = false

    var body: some View {
        GeometryReader { geometry in
            Kerb()
                .frame(width: geometry.size.width + 120)
                .offset(x: isRunning ? 0 : -60)
                .onAppear {
                    guard !reduceMotion else { return }
                    withAnimation(.linear(duration: Motion.time(0.7)).repeatForever(autoreverses: false)) {
                        isRunning = true
                    }
                }
        }
        .frame(height: 9)
        .clipped()
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

/// How far the trip has come: a kerb that fills up along the edge of the panel.
struct TripKerb: View {
    let fraction: Double

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Color("PanelFill")
                Kerb().frame(width: geometry.size.width)
                    .mask(alignment: .leading) {
                        Rectangle().frame(width: geometry.size.width * min(1, max(0, fraction)))
                    }
            }
        }
        .frame(height: 9)
        .animation(.linear(duration: Motion.time(1)), value: fraction)
        .accessibilityHidden(true)
    }
}
