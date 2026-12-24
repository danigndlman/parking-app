import Foundation
import Observation
import ParkingCore
import SwiftUI

enum AppLanguage: String, CaseIterable, Identifiable {
    case system, he, en
    var id: String { rawValue }
}

/// Looks up texts in the language chosen in Settings, which can be changed
/// without restarting the app.
@Observable
@MainActor
final class Localizer {
    private static let storageKey = "appLanguage"
    private(set) var language: AppLanguage
    private var bundle: Bundle
    private(set) var code: String

    init() {
        let saved = UserDefaults.standard.string(forKey: Localizer.storageKey)
            .flatMap(AppLanguage.init(rawValue:)) ?? .system
        let code = Localizer.code(for: saved)
        language = saved
        self.code = code
        bundle = Localizer.bundle(for: code)
    }

    func select(_ newLanguage: AppLanguage) {
        let defaults = UserDefaults.standard
        defaults.set(newLanguage.rawValue, forKey: Localizer.storageKey)
        // Apple Maps picks its language when the app starts, from this setting.
        if newLanguage == .system {
            defaults.removeObject(forKey: "AppleLanguages")
        } else {
            defaults.set([newLanguage.rawValue], forKey: "AppleLanguages")
        }
        language = newLanguage
        code = Localizer.code(for: newLanguage)
        bundle = Localizer.bundle(for: code)
    }

    var isRightToLeft: Bool { code == "he" }
    var locale: Locale { Locale(identifier: code == "he" ? "he_IL" : "en_IL") }

    func callAsFunction(_ key: TextKey) -> String {
        bundle.localizedString(forKey: key.rawValue, value: nil, table: nil)
    }

    func callAsFunction(_ key: TextKey, _ arguments: CVarArg...) -> String {
        String(format: self(key), locale: locale, arguments: arguments)
    }

    func distance(_ metres: Double) -> String {
        switch DisplayDistance(metres) {
        case .metres(let value): return self(.unitMetres, value)
        case .kilometres(let value): return self(.unitKilometres, value)
        }
    }

    func spokenDistance(_ metres: Double) -> String {
        switch DisplayDistance(metres) {
        case .metres(let value): return self(.navSpeakMetres, value)
        case .kilometres(let value): return self(.navSpeakKilometres, value)
        }
    }

    func minutes(_ seconds: TimeInterval) -> String {
        self(.unitMinutes, DisplayMinutes.from(seconds))
    }

    func time(_ date: Date) -> String {
        date.formatted(.dateTime.hour().minute().locale(locale))
    }

    private static func code(for language: AppLanguage) -> String {
        guard language == .system else { return language.rawValue }
        // Read directly, because Locale.preferredLanguages is fixed at launch.
        let phone = UserDefaults.standard.stringArray(forKey: "AppleLanguages")
            ?? Locale.preferredLanguages
        return Bundle.preferredLocalizations(from: ["en", "he"], forPreferences: phone).first ?? "en"
    }

    private static func bundle(for code: String) -> Bundle {
        Bundle.main.path(forResource: code, ofType: "lproj").flatMap(Bundle.init(path:)) ?? .main
    }
}

extension View {
    /// Applies the chosen language, its reading direction and the app's rounded
    /// lettering. Sheets need it too.
    func appLanguage(_ localizer: Localizer) -> some View {
        fontDesign(.rounded)
            .environment(\.locale, localizer.locale)
            .environment(\.layoutDirection, localizer.isRightToLeft ? .rightToLeft : .leftToRight)
    }
}
