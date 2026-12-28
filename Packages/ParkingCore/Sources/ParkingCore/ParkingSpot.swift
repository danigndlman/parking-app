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
        case carPark(CarParkFacts)
    }

    public let id: String
    /// The street, or the car park.
    public let name: String
    public let coordinate: Coordinate
    public private(set) var kind: Kind
    /// The street in the other language, because a report can come from a phone that uses it.
    public private(set) var otherName: String?
    /// Nil when nobody knows how full it is.
    public private(set) var reading: LevelReading?

    /// A street is known by its name, so that it stays the same one when its nearest point moves.
    public init(street name: String, otherName: String? = nil, coordinate: Coordinate, kind: Kind,
                reading: LevelReading? = nil) {
        self.id = "street|\(name)"
        self.name = name
        self.otherName = otherName
        self.coordinate = coordinate
        self.kind = kind
        self.reading = reading
    }

    public init(carPark name: String, id: String, coordinate: Coordinate, facts: CarParkFacts = CarParkFacts(),
                reading: LevelReading? = nil) {
        self.id = id
        self.name = name
        self.coordinate = coordinate
        kind = .carPark(facts)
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

    /// The same place without a level that has become too old.
    public func current(at date: Date = Date()) -> ParkingSpot {
        guard let reading, !reading.isCurrent(at: date) else { return self }
        var spot = self
        spot.reading = nil
        if spot.kind == .leaving { spot.kind = .reported }
        return spot
    }

    var names: [String] { [name, otherName].compactMap { $0 } }

    public var level: ParkingLevel? { reading?.level }

    /// Somebody says that there is room now.
    public var hasRoom: Bool { level == .open || level == .few }

    public var isCarPark: Bool {
        if case .carPark = kind { return true }
        return false
    }

    /// The same car park, completed with what another source knows about it.
    public func with(_ facts: CarParkFacts) -> ParkingSpot {
        guard case .carPark(var own) = kind else { return self }
        own.address = own.address ?? facts.address
        own.spaces = own.spaces ?? facts.spaces
        own.isPaid = own.isPaid ?? facts.isPaid
        own.disabledSpaces = own.disabledSpaces ?? facts.disabledSpaces
        own.hasCharging = own.hasCharging || facts.hasCharging
        if own.structure == .plain { own.structure = facts.structure }
        return ParkingSpot(carPark: name, id: id, coordinate: coordinate, facts: own, reading: reading)
    }

    public var facts: CarParkFacts? {
        if case .carPark(let facts) = kind { return facts }
        return nil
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
