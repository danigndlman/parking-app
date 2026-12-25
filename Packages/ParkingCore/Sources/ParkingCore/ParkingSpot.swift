import Foundation

public struct ParkingSpot: Identifiable, Hashable, Codable, Sendable {
    /// What is known about parking here. Only a report says that a space is open.
    public enum Kind: Hashable, Codable, Sendable {
        /// A driver reported an open space.
        case reported(at: Date)
        /// Parking is allowed here, but nobody knows whether there is room.
        case allowed(isPaid: Bool?, zone: String?)
        /// A street nearby. The driver has to check the signs.
        case unverified
    }

    public let id: String
    /// The street.
    public let name: String
    public let coordinate: Coordinate
    public let kind: Kind

    /// A street is known by its name, so that it stays the same one when its nearest point moves.
    public init(street name: String, coordinate: Coordinate, kind: Kind) {
        self.id = "street|\(name)"
        self.name = name
        self.coordinate = coordinate
        self.kind = kind
    }

    public init(_ report: ParkingReport) {
        id = report.id
        name = report.street
        coordinate = report.coordinate
        kind = .reported(at: report.reportedAt)
    }

    public var isReported: Bool {
        if case .reported = kind { return true }
        return false
    }

    /// Lower is better.
    var rank: Int {
        switch kind {
        case .reported: return 0
        case .allowed: return 1
        case .unverified: return 2
        }
    }
}
