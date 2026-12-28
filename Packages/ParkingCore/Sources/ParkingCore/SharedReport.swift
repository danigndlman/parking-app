import Foundation

/// How a report looks in the database that all phones share, and which ones a phone asks for.
/// It holds the place and the time of the report, and nothing about the driver.
public struct SharedReport: Hashable, Sendable {
    /// Squares of about 2 km. A phone asks for the squares around it, never for an exact place.
    static let cellSize = 0.02

    public let id: String
    public let cell: String
    public let latitude: Double
    public let longitude: Double
    public let street: String
    public let kind: String
    public let reportedAt: Date

    public init(id: String, latitude: Double, longitude: Double, street: String, kind: String, reportedAt: Date) {
        self.id = id
        // About 10 m, which is enough to find the space.
        self.latitude = (latitude * 10_000).rounded() / 10_000
        self.longitude = (longitude * 10_000).rounded() / 10_000
        self.street = street
        self.kind = kind
        self.reportedAt = reportedAt
        cell = SharedReport.cell(row: SharedReport.index(latitude), column: SharedReport.index(longitude))
    }

    public init(_ report: ParkingReport) {
        let kind: String
        if case .level(let level) = report.kind { kind = level.rawValue } else { kind = "leaving" }
        self.init(id: report.id, latitude: report.coordinate.latitude, longitude: report.coordinate.longitude,
                  street: report.street, kind: kind, reportedAt: report.reportedAt)
    }

    /// Other phones write these, so nothing in them is taken for granted.
    public func report(at date: Date = Date()) -> ParkingReport? {
        let known: ParkingReport.Kind
        if kind == "leaving" {
            known = .leaving
        } else if let level = ParkingLevel(rawValue: kind) {
            known = .level(level)
        } else {
            return nil
        }
        guard abs(latitude) <= 90, abs(longitude) <= 180, !street.isEmpty, street.count <= 80,
              street.rangeOfCharacter(from: .controlCharacters.union(.newlines)) == nil,
              reportedAt.timeIntervalSince(date) < 60 else { return nil }
        let report = ParkingReport(id: id, kind: known, coordinate: Coordinate(latitude: latitude, longitude: longitude),
                                   street: street, reportedAt: min(reportedAt, date), isMine: false)
        return report.isCurrent(at: date) ? report : nil
    }

    /// The square of a place and the eight around it.
    public static func cells(around place: Coordinate) -> [String] {
        let row = index(place.latitude), column = index(place.longitude)
        return (-1...1).flatMap { up in (-1...1).map { cell(row: row + up, column: column + $0) } }
    }

    /// A number that is no place at all would stop the app here, so it becomes 0.
    private static func index(_ degrees: Double) -> Int {
        abs(degrees) <= 360 ? Int((degrees / cellSize).rounded(.down)) : 0
    }
    private static func cell(row: Int, column: Int) -> String { "\(row):\(column)" }
}
