import Foundation

public struct ParkingSpot: Identifiable, Hashable, Codable, Sendable {
    /// What kind of place this is. `reading` says whether there is room.
    public enum Kind: Hashable, Codable, Sendable {
        /// A single street space that a driver is leaving.
        case leaving
        /// A driver reported on a street that is not on the map of allowed streets.
        case reported
        /// Parking is allowed here.
        case allowed(isPaid: Bool?, zone: String?)
        /// A street nearby. The driver has to check the signs.
        case unverified
        case carPark(address: String?)
    }

    public let id: String
    /// The street, or the car park.
    public let name: String
    public let coordinate: Coordinate
    public let kind: Kind
    /// Nil when nobody knows how full it is.
    public private(set) var reading: LevelReading?

    /// A street is known by its name, so that it stays the same one when its nearest point moves.
    public init(street name: String, coordinate: Coordinate, kind: Kind, reading: LevelReading? = nil) {
        self.id = "street|\(name)"
        self.name = name
        self.coordinate = coordinate
        self.kind = kind
        self.reading = reading
    }

    public init(carPark name: String, id: String, coordinate: Coordinate, address: String? = nil,
                reading: LevelReading? = nil) {
        self.id = id
        self.name = name
        self.coordinate = coordinate
        kind = .carPark(address: address)
        self.reading = reading
    }

    public init(_ report: ParkingReport) {
        id = report.id
        name = report.street
        coordinate = report.coordinate
        kind = report.kind == .leaving ? .leaving : .reported
        reading = report.reading
    }

    public func with(_ reading: LevelReading?) -> ParkingSpot {
        var spot = self
        spot.reading = reading
        return spot
    }

    public var level: ParkingLevel? { reading?.level }

    public var isCarPark: Bool {
        if case .carPark = kind { return true }
        return false
    }

    /// Lower is better: known room, then places worth a look, then full ones.
    var rank: Int {
        switch level {
        case .open, .few: return 0
        case .full: return 3
        case nil: return kind == .unverified ? 2 : 1
        }
    }

    /// A few spaces may be gone on arrival, so a place with plenty of room may be a little
    /// further away. A space being left right now is worth going to at once.
    var handicap: Double { level == .few && kind != .leaving ? 200 : 0 }
}
