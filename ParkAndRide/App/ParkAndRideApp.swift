import SwiftUI

@main
struct ParkAndRideApp: App {
    @State private var model = AppModel.shared

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding = false
    @State private var isOpening = true

    var body: some View {
        ZStack {
            if isOpening {
                // Recordings run in slow motion, and show the whole opening.
                SplashView(isShort: hasSeenOnboarding && Motion.slowness == 1) { withAnimation(.easeOut(duration: 0.35)) { isOpening = false } }
                    .transition(.opacity)
            } else if hasSeenOnboarding {
                LobbyView()
            } else {
                OnboardingView { hasSeenOnboarding = true }
            }
        }
        .appLanguage(model.localizer)
        .onOpenURL { url in AppLink(url).map(model.open) }
        .onChange(of: model.localizer.code) { model.languageChanged() }
    }
}
