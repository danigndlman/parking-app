import ParkingCore
import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var model = model
        let t = model.localizer
        NavigationStack {
            Form {
                Section {
                    NavigationLink {
                        GarageView()
                            .ignoresSafeArea(edges: .top)
                    } label: {
                        HStack(spacing: 14) {
                            model.carStyle.side.resizable().scaledToFit().frame(width: 72)
                                .accessibilityHidden(true)
                            Text(t(.garageTitle))
                        }
                    }
                    .accessibilityIdentifier("settings.garage")
                }
                Section {
                    Picker(t(.settingsLanguage), selection: language) {
                        Text(t(.settingsLanguageSystem)).tag(AppLanguage.system)
                        // Each language is written in itself, so anyone can find theirs.
                        Text(verbatim: "עברית").tag(AppLanguage.he)
                        Text(verbatim: "English").tag(AppLanguage.en)
                    }
                    .accessibilityIdentifier("settings.language")
                } footer: {
                    Text(t(.settingsLanguageNote))
                }
                Section {
                    Toggle(t(.settingsVoice), isOn: $model.voiceEnabled)
                    Toggle(t(.settingsTraffic), isOn: $model.showsTraffic)
                }
                Section {
                    NavigationLink(t(.settingsPrivacy)) {
                        ScrollView {
                            Text(t(.privacyText))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding()
                        }
                        .navigationTitle(t(.settingsPrivacy))
                    }
                    LabeledContent(t(.settingsVersion), value: version)
                }
                Section(t(.settingsAbout)) {
                    Text(t(.settingsAboutText)).foregroundStyle(.secondary)
                }
            }
            .navigationTitle(t(.settingsTitle))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(t(.commonDone)) { dismiss() }
                }
            }
        }
    }

    private var language: Binding<AppLanguage> {
        Binding(get: { model.localizer.language }, set: { model.localizer.select($0) })
    }

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }
}
