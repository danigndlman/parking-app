import Foundation

/// Points for drivers who report. Kept only on the phone, so there is no ranking of people.
public struct DriverScore: Codable, Hashable, Sendable {
    public enum Badge: Int, CaseIterable, Sendable {
        case first = 1, regular = 10, guide = 50, legend = 200
    }

    public static let pointsForLevel = 5
    /// A space that opens up helps one driver for sure.
    public static let pointsForLeaving = 10

    public private(set) var reports = 0
    public private(set) var points = 0
    private var last: [String: Date] = [:]

    public init() {}

    /// Returns the points it earned. The same street counts once in the life of a report,
    /// so that tapping again and again earns nothing.
    @discardableResult
    public mutating func count(_ report: ParkingReport) -> Int {
        guard report.isMine, !report.isExample else { return 0 }
        last = last.filter { report.reportedAt.timeIntervalSince($0.value) < ParkingReport.lifetime }
        guard last[report.street] == nil else { return 0 }
        last[report.street] = report.reportedAt
        let earned = report.kind == .leaving ? DriverScore.pointsForLeaving : DriverScore.pointsForLevel
        reports += 1
        points += earned
        return earned
    }

    public var badges: [Badge] { Badge.allCases.filter { reports >= $0.rawValue } }
    public var next: Badge? { Badge.allCases.first { reports < $0.rawValue } }
}
