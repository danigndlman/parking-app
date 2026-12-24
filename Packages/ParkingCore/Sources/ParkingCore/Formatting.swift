import Foundation

public enum DisplayDistance: Equatable, Sendable {
    case metres(Int)
    case kilometres(Double)

    public init(_ metres: Double) {
        let value = metres.isFinite ? max(0, metres) : 0
        if value < 95 {
            self = .metres(Int((value / 10).rounded()) * 10)
        } else if value < 975 {
            self = .metres(Int((value / 50).rounded()) * 50)
        } else {
            self = .kilometres((value / 100).rounded() / 10)
        }
    }
}

public enum DisplayMinutes {
    /// Whole minutes, rounded up, never below one.
    public static func from(_ seconds: TimeInterval) -> Int {
        guard seconds.isFinite else { return 1 }
        return max(1, Int((seconds / 60).rounded(.up)))
    }

    /// Straight-line distance with a street detour factor, at 80 m a minute.
    public static func walking(metres: Double) -> Int {
        from(metres * 1.3 / 80 * 60)
    }
}

public enum SpeechLanguage {
    /// Street instructions come in the language Apple Maps chose, which can differ
    /// from the app's language, so the voice follows the text.
    public static func code(for text: String) -> String {
        let hasHebrew = text.unicodeScalars.contains { (0x0590...0x05FF).contains($0.value) }
        return hasHebrew ? "he-IL" : "en-US"
    }
}
