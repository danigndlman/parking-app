import ParkingCore
import SwiftUI

/// A short opening: the car drives up to the kerb. A tap skips it.
struct SplashView: View {
    @Environment(AppModel.self) private var model
    let finish: () -> Void

    var body: some View {
        let t = model.localizer
        StreetScene(car: model.carStyle, carWidth: 290, drivesIn: true)
            .overlay(alignment: .top) {
                VStack(spacing: 6) {
                    Text(verbatim: t.isRightToLeft ? "חונים" : "Honim")
                        .font(.system(size: 68, weight: .heavy, design: .rounded))
                    Text(t(.onboardingTitle)).font(.title3)
                }
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.35), radius: 10, y: 3)
                .padding(.top, 140)
            }
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture(perform: finish)
            .task {
                try? await Task.sleep(for: .seconds(1.9))
                finish()
            }
    }
}
