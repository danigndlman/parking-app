import Foundation

/// How full a street or a car park is: green, orange and red on the screen.
/// Always from a source: the city's live list, or a driver. Never a guess.
public enum ParkingLevel: String, CaseIterable, Codable, Sendable {
    /// Room to park.
    case open
    /// A few spaces, soon gone.
    case few
    /// No room.
    case full
}

/// A level together with who says so, and since when.
public struct LevelReading: Hashable, Codable, Sendable {
    public enum Source: String, Codable, Sendable {
        case city, driver
        /// Made up for a recording. The screen says so.
        case example
    }

    public let level: ParkingLevel
    public let date: Date
    public let source: Source

    public init(_ level: ParkingLevel, at date: Date, from source: Source) {
        self.level = level
        self.date = date
        self.source = source
    }

    /// Too old says nothing about now, and neither does a time that is still to come, which
    /// means that one of the clocks is wrong.
    public func isCurrent(at date: Date = Date()) -> Bool {
        let age = date.timeIntervalSince(self.date)
        let lifetime = source == .city ? CityCarParks.lifetime : ParkingReport.lifetime
        return age > -300 && age < lifetime
    }
}

/// What the driver wants to see.
public enum ParkingFilter: String, CaseIterable, Sendable {
    case all, streets, carParks

    public func includes(_ spot: ParkingSpot) -> Bool {
        switch self {
        case .all: return true
        case .streets: return !spot.isCarPark
        case .carParks: return spot.isCarPark
        }
    }
}
