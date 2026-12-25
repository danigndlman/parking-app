import Foundation

/// A street space that a driver says is open.
public struct ParkingReport: Identifiable, Hashable, Codable, Sendable {
    public enum Kind: String, Codable, Sendable {
        /// The driver is leaving the space.
        case leaving
        /// The driver passed an empty space.
        case seen
    }

    /// A street space rarely stays open for long, so an old report is worth nothing.
    public static let lifetime: TimeInterval = 10 * 60

    public let id: String
    public let kind: Kind
    public let coordinate: Coordinate
    public let street: String
    public let reportedAt: Date
    public let isMine: Bool

    public init(id: String = UUID().uuidString, kind: Kind, coordinate: Coordinate, street: String,
                reportedAt: Date = Date(), isMine: Bool = true) {
        self.id = id
        self.kind = kind
        self.coordinate = coordinate
        self.street = street
        self.reportedAt = reportedAt
        self.isMine = isMine
    }

    public func isCurrent(at date: Date = Date()) -> Bool {
        date.timeIntervalSince(reportedAt) < ParkingReport.lifetime
    }
}

/// The reports this phone knows about.
public struct ReportBoard: Codable, Sendable {
    /// Two reports this close are about the same space.
    static let sameSpace = 10.0
    public private(set) var reports: [ParkingReport] = []

    public init() {}

    public mutating func add(_ report: ParkingReport) {
        reports.removeAll {
            !$0.isCurrent(at: report.reportedAt)
                || $0.coordinate.distance(to: report.coordinate) < ReportBoard.sameSpace
        }
        reports.append(report)
    }

    public mutating func remove(_ id: String) {
        reports.removeAll { $0.id == id }
    }

    /// Spaces to offer the driver, who does not need the space they are leaving.
    public func open(around centre: Coordinate, within radius: Double,
                     at date: Date = Date()) -> [ParkingReport] {
        reports.filter {
            $0.isCurrent(at: date) && !($0.isMine && $0.kind == .leaving)
                && $0.coordinate.distance(to: centre) <= radius
        }
    }
}
