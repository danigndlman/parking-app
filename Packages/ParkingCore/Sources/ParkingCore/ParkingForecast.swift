import Foundation

/// How full a street usually is at an hour of the week, learned from drivers' reports.
/// It says nothing until there are enough of them, and nothing when they disagree.
public struct ParkingForecast: Codable, Sendable {
    /// Israel's week: Sunday to Thursday, then Friday and Saturday, which are each different.
    public enum DayKind: String, Codable, Sendable { case weekday, friday, saturday }

    public struct Expectation: Hashable, Sendable {
        public let level: ParkingLevel
        public let reports: Int
    }

    public static let enoughReports = 20
    public static let enoughDays = 5
    static let agreement = 0.6
    /// Streets change, so reports from half a year ago no longer count.
    static let memory: TimeInterval = 180 * 86_400

    private struct Slot: Codable, Hashable, Sendable {
        let street: String
        let day: DayKind
        let hour: Int
    }
    private struct Entry: Codable, Hashable, Sendable {
        let level: ParkingLevel
        let date: Date
    }

    private var entries: [Slot: [Entry]] = [:]
    private let calendar: Calendar

    public init(timeZone: TimeZone = TimeZone(identifier: "Asia/Jerusalem") ?? .current) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        self.calendar = calendar
    }

    /// `street` needs the city in it, because many cities share street names. A space that
    /// opens up says nothing about the whole street, so only levels count.
    public mutating func learn(_ level: ParkingLevel, on street: String, at date: Date) {
        entries[slot(street, date), default: []].append(Entry(level: level, date: date))
    }

    public func expectation(on street: String, at date: Date, now: Date = Date()) -> Expectation? {
        let past = (entries[slot(street, date)] ?? []).filter { $0.date <= now && now.timeIntervalSince($0.date) < ParkingForecast.memory }
        let days = Set(past.map { calendar.startOfDay(for: $0.date) })
        guard past.count >= ParkingForecast.enoughReports, days.count >= ParkingForecast.enoughDays else { return nil }
        // One vote a day, so that one busy evening does not decide for all the others.
        let votes = days.compactMap { day -> ParkingLevel? in
            let levels = past.filter { calendar.isDate($0.date, inSameDayAs: day) }.map(\.level)
            return ParkingForecast.winner(of: levels)?.level
        }
        guard let winner = ParkingForecast.winner(of: votes),
              Double(winner.count) >= ParkingForecast.agreement * Double(days.count) else { return nil }
        return Expectation(level: winner.level, reports: past.count)
    }

    private func slot(_ street: String, _ date: Date) -> Slot {
        let parts = calendar.dateComponents([.weekday, .hour], from: date)
        let day: DayKind = parts.weekday == 6 ? .friday : parts.weekday == 7 ? .saturday : .weekday
        return Slot(street: street, day: day, hour: parts.hour ?? 0)
    }

    /// Nil when two levels are equally common.
    private static func winner(of levels: [ParkingLevel]) -> (level: ParkingLevel, count: Int)? {
        let counts = Dictionary(grouping: levels, by: { $0 }).mapValues(\.count)
        guard let most = counts.values.max() else { return nil }
        let first = counts.filter { $0.value == most }
        guard first.count == 1, let level = first.keys.first else { return nil }
        return (level, most)
    }
}
