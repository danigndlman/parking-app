import Foundation

/// What a driver says about parking on a street.
public struct ParkingReport: Identifiable, Hashable, Codable, Sendable {
    public enum Kind: Hashable, Codable, Sendable {
        /// The driver is leaving a space.
        case leaving
        /// How full the street is.
        case level(ParkingLevel)
    }

    /// Streets fill up quickly, so an old report is worth nothing.
    public static let lifetime: TimeInterval = 10 * 60

    public let id: String
    public let kind: Kind
    public let coordinate: Coordinate
    public let street: String
    public let reportedAt: Date
    public let isMine: Bool
    /// Made up for a recording.
    public let isExample: Bool

    public init(id: String = UUID().uuidString, kind: Kind, coordinate: Coordinate, street: String,
                reportedAt: Date = Date(), isMine: Bool = true, isExample: Bool = false) {
        self.id = id
        self.kind = kind
        self.coordinate = coordinate
        self.street = street
        self.reportedAt = reportedAt
        self.isMine = isMine
        self.isExample = isExample
    }

    /// One space that opens up is only a few.
    public var reading: LevelReading {
        let level: ParkingLevel
        if case .level(let reported) = kind { level = reported } else { level = .few }
        return LevelReading(level, at: reportedAt, from: isExample ? .example : .driver)
    }

    public func isCurrent(at date: Date = Date()) -> Bool {
        reading.isCurrent(at: date)
    }
}

/// The reports this phone knows about.
public struct ReportBoard: Codable, Sendable {
    /// Two reports this close are about the same space.
    static let sameSpace = 10.0
    /// A report says something about this many metres of its street.
    static let reach = 300.0
    public private(set) var reports: [ParkingReport] = []

    public init() {}

    public mutating func add(_ report: ParkingReport) {
        func isSameSpace(_ other: ParkingReport) -> Bool {
            other.coordinate.distance(to: report.coordinate) < ReportBoard.sameSpace
        }
        // Reports of other drivers can arrive late.
        if !report.isMine, reports.contains(where: { isSameSpace($0) && $0.reportedAt > report.reportedAt }) { return }
        reports.removeAll {
            report.reportedAt.timeIntervalSince($0.reportedAt) >= ParkingReport.lifetime || isSameSpace($0)
        }
        reports.append(report)
    }

    public mutating func remove(_ id: String) {
        reports.removeAll { $0.id == id }
    }

    /// How full a street is around `place`, by the newest report. `names` are the street's
    /// names in different languages.
    public func reading(on names: [String], near place: [Coordinate], at date: Date = Date()) -> LevelReading? {
        reports.filter { report in
            report.kind != .leaving && report.isCurrent(at: date) && names.contains(report.street)
                && place.contains { $0.distance(to: report.coordinate) <= ReportBoard.reach }
        }
        .max { $0.reportedAt < $1.reportedAt }?.reading
    }

    /// The streets with what drivers say about them, and the places only drivers know.
    /// The driver is not sent to the space they are leaving.
    public func applied(to streets: [ParkingSpot], around centre: Coordinate, within radius: Double,
                        at date: Date = Date()) -> [ParkingSpot] {
        let known = streets.map { street in
            reading(on: street.names, near: [street.coordinate], at: date).map(street.with) ?? street
        }
        let extra = reports.filter { report in
            guard report.isCurrent(at: date), report.coordinate.distance(to: centre) <= radius else { return false }
            if report.kind == .leaving { return !report.isMine }
            // One place for each street, with the newest report.
            return !streets.contains {
                $0.names.contains(report.street) && $0.coordinate.distance(to: report.coordinate) <= ReportBoard.reach
            } && !reports.contains {
                $0.kind != .leaving && $0.street == report.street && $0.reportedAt > report.reportedAt
                    && $0.coordinate.distance(to: report.coordinate) <= ReportBoard.reach
            }
        }
        return extra.map { ParkingSpot($0) } + known
    }
}
