import ParkingCore
import SwiftUI

/// A short opening: the logo builds itself, with the car on its way to the pin. A tap skips it.
struct SplashView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// After the first time the logo is there at once, because people open the app to do something.
    let isShort: Bool
    let finish: () -> Void
    @State private var isBuilt: Bool
    @State private var isNamed: Bool

    init(isShort: Bool, finish: @escaping () -> Void) {
        self.isShort = isShort
        self.finish = finish
        _isBuilt = State(initialValue: isShort)
        _isNamed = State(initialValue: isShort)
    }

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
            try? await Task.sleep(for: .seconds(Motion.time(isShort ? 0.4 : 2.1)))
            finish()
        }
    }
}
