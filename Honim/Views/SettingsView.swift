import ParkingCore
import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        let t = model.localizer
        NavigationStack {
            SheetPage(title: t(.settingsTitle)) {
                NavigationLink { GarageView(isInside: true) } label: { car(t) }
                    .buttonStyle(PressStyle())
                    .accessibilityIdentifier("settings.garage")
                if DriverScoreStore.isOn {
                    Rows {
                        NavigationLink { ScoreView() } label: { ActionRow(t(.scoreTitle), "crown.fill") }
                            .buttonStyle(PressStyle())
                            .accessibilityIdentifier("settings.score")
                    }
                }
                Rows {
                    Toggle(t(.settingsVoice), isOn: $model.voiceEnabled)
                    Toggle(t(.settingsTraffic), isOn: $model.showsTraffic)
                }
                .toggleStyle(BayToggleStyle())
                autoSave(t)
                VStack(alignment: .leading, spacing: 10) {
                    Text(t(.settingsLanguage)).font(.app(.headline, .bold))
                    // Each language is written in itself, so anyone can find theirs.
                    Choices(options: [(.system, t(.settingsLanguageSystem)), (.he, "עברית"), (.en, "English")],
                            choice: language)
                    Text(t(.settingsLanguageNote)).font(.app(.footnote)).opacity(0.7)
                }
                Rows {
                    NavigationLink {
                        SheetPage(title: t(.settingsPrivacy), isInside: true) {
                            Text(t(.privacyText)).lineSpacing(4)
                            Text(t(ReportSharing.isOn ? .privacyReportsShared : .privacyReports)).lineSpacing(4)
                        }
                    } label: { ActionRow(t(.settingsPrivacy), "hand.raised.fill") }
                    .buttonStyle(PressStyle())
                    Fact(t(.settingsVersion), version)
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text(t(.settingsAbout)).font(.app(.headline, .bold))
                    Text(t(.settingsAboutText)).font(.app(.subheadline)).opacity(0.75)
                }
            }
        }
    }

    @ViewBuilder
    private func autoSave(_ t: Localizer) -> some View {
        @Bindable var monitor = model.carMonitor
        VStack(alignment: .leading, spacing: 10) {
            Rows {
                Toggle(t(.settingsAutoSave), isOn: $monitor.isOn).toggleStyle(BayToggleStyle())
                if monitor.isOn, let name = monitor.connection.carName {
                    Fact(t(.settingsAutoSaveCar), name)
                    Button { monitor.forget() } label: { ActionRow(t(.settingsAutoSaveForget), "arrow.counterclockwise") }
                        .buttonStyle(PressStyle())
                }
                NavigationLink {
                    SheetPage(title: t(.settingsAutoSaveAlways), isInside: true) {
                        Text(t(.settingsAutoSaveSteps)).lineSpacing(6)
                    }
                } label: { ActionRow(t(.settingsAutoSaveAlways), "questionmark.circle.fill") }
                    .buttonStyle(PressStyle())
            }
            Text(t(.settingsAutoSaveNote)).font(.app(.footnote)).opacity(0.7)
        }
    }

    private func car(_ t: Localizer) -> some View {
        HStack(spacing: 16) {
            model.carStyle.side.resizable().scaledToFit().frame(width: 104).accessibilityHidden(true)
            Text(t(.garageTitle)).font(.app(.title3, .bold)).multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Image(systemName: "chevron.forward").font(.headline.bold()).accessibilityHidden(true)
        }
        .padding(18)
        .background(Color("PanelFill"), in: Plate(20))
    }

    private var language: Binding<AppLanguage> {
        Binding(get: { model.localizer.language }, set: { model.localizer.select($0) })
    }

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }
}
