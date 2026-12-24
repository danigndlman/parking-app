import ParkingCore
import SwiftUI

struct OnboardingView: View {
    @Environment(AppModel.self) private var model
    let finish: () -> Void

    var body: some View {
        let t = model.localizer
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                StreetScene(car: model.carStyle, carWidth: 240)
                    .frame(height: 300)
                    .padding(.horizontal, -24)
                Text(t(.onboardingTitle))
                    .font(.largeTitle.bold())
                point("parkingsign", t(.onboardingFindTitle), t(.onboardingFindText))
                point("arrow.triangle.swap", t(.onboardingNextTitle), t(.onboardingNextText))
                point("car", t(.onboardingCarTitle), t(.onboardingCarText))
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .ignoresSafeArea(edges: .top)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 14) {
                Text(t(.onboardingLocation))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button(t(.onboardingContinue)) {
                    model.location.requestPermission()
                    finish()
                }
                .buttonStyle(MainActionStyle())
                .accessibilityIdentifier("onboarding.continue")
            }
            .padding(24)
            .background(.background)
        }
    }

    private func point(_ symbol: String, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(.tint)
                .frame(width: 36)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text(text).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
