import AppIntents
import CoreLocation
import ParkingCore

/// "Siri, find parking with Park & Ride". The words are in `AppShortcuts.strings`.
struct FindParkingIntent: AppIntent {
    static let title: LocalizedStringResource = "intent.find"
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        AppModel.shared.open(.find)
        return .result()
    }
}

/// Shows where the car was left.
struct FindCarIntent: AppIntent {
    static let title: LocalizedStringResource = "intent.car"
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        AppModel.shared.open(.car)
        return .result()
    }
}

/// Saves the car's place without opening the app. An automation in Apple's Shortcuts app can run
/// it when the car's Bluetooth disconnects.
struct SaveCarIntent: AppIntent {
    static let title: LocalizedStringResource = "intent.save"

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let model = AppModel.shared
        let saved = await model.parkWhereverThisIs()
        return .result(dialog: IntentDialog(stringLiteral: model.localizer(saved ? .autoSaved : .carNoLocation)))
    }
}

struct ParkingShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: FindParkingIntent(), phrases: ["Find parking with \(.applicationName)"],
                    shortTitle: "intent.find", systemImageName: "parkingsign")
        AppShortcut(intent: SaveCarIntent(), phrases: ["Save my parking with \(.applicationName)"],
                    shortTitle: "intent.save", systemImageName: "mappin.and.ellipse")
        AppShortcut(intent: FindCarIntent(), phrases: ["Where is my car with \(.applicationName)"],
                    shortTitle: "intent.car", systemImageName: "car.fill")
    }
}
