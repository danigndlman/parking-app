import ParkingCore
import SwiftUI

/// A short opening: the logo builds itself, with the car on its way to the pin. A tap skips it.
struct SplashView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let finish: () -> Void
    @State private var isBuilt = false
    @State private var isNamed = false

    var body: some View {
        VStack(spacing: 26) {
            LogoMark(isBuilt: isBuilt, width: 250)
            VStack(spacing: 14) {
                Text(model.localizer(.appName))
                    .font(.app(size: 40, .semibold))
                    .foregroundStyle(Color("Ink"))
                RoadDashes().frame(width: isNamed ? 250 : 0)
            }
            .opacity(isNamed ? 1 : 0)
            .offset(y: isNamed ? 0 : 18)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.white)
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture(perform: finish)
        .task {
            isBuilt = true
            withAnimation(reduceMotion ? nil : .smooth(duration: Motion.time(0.6)).delay(Motion.time(1))) { isNamed = true }
            try? await Task.sleep(for: .seconds(Motion.time(2.1)))
            finish()
        }
    }
}
