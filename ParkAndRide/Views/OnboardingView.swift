import ParkingCore
import SwiftUI

/// The first screen: what the colours mean, before the app asks for the location.
struct OnboardingView: View {
    @Environment(AppModel.self) private var model
    let finish: () -> Void
    @State private var level = ParkingLevel.open

    var body: some View {
        let t = model.localizer
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                LogoMark(width: 74)
                Text(t(.appName)).font(.app(.title2, .bold)).foregroundStyle(Color("Ink"))
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 8)
            .background(Color.white.ignoresSafeArea())
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    BayScene(car: model.carStyle, drivesIn: true)
                        .frame(height: 230)
                        .padding(.horizontal, -22)
                    Text(t(.onboardingTitle)).font(.app(.largeTitle, .heavy)).minimumScaleFactor(0.7)
                    levels(t)
                    point("arrow.triangle.swap", t(.onboardingNextTitle), t(.onboardingNextText))
                    point("car.fill", t(.onboardingCarTitle), t(.onboardingCarText))
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 20)
            }
            VStack(spacing: 12) {
                Text(t(.onboardingLocation)).font(.app(.footnote)).opacity(0.75).multilineTextAlignment(.center)
                Button(t(.onboardingContinue)) {
                    model.location.requestPermission()
                    finish()
                }
                .buttonStyle(MainActionStyle())
                .accessibilityIdentifier("onboarding.continue")
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 12)
        }
        .foregroundStyle(Color("Paint"))
        .background(Color("Panel").ignoresSafeArea())
    }

    /// The bays fill up while the colour changes from green to orange and red.
    private func levels(_ t: Localizer) -> some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 14) {
                    BayMeter(level: level, ink: level.ink, height: 56).id(level)
                    Text(t(level.nameKey)).font(.app(.title2, .heavy)).minimumScaleFactor(0.7)
                    Spacer(minLength: 0)
                }
                .foregroundStyle(level.ink)
                .padding(16)
                .background(level.fill)
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(t(.onboardingFindTitle)).font(.app(.headline, .bold))
                    Text(t(.onboardingFindText)).opacity(0.8)
                }
                .padding([.horizontal, .bottom], 16)
            }
        }
        .background(Color("PanelFill"))
        .clipShape(Plate(22))
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(Motion.time(2.2)))
                guard !Task.isCancelled else { return }
                withAnimation(Motion.fade) { level = level == .open ? .few : level == .few ? .full : .open }
            }
        }
    }

    private func point(_ symbol: String, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: symbol)
                .font(.title3.bold())
                .frame(width: 48, height: 48)
                .background(Color("PanelFill"), in: Plate(14))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.app(.headline, .bold))
                Text(text).opacity(0.8)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
