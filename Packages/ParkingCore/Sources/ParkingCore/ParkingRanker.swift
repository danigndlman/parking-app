import Foundation

public enum ParkingOrder: String, CaseIterable, Codable, Sendable {
    case distance
    case driveTime
}

/// Places where the driver found no room, remembered for a limited time.
public struct TakenSpots: Sendable {
    /// Cars on a street come and go, so it is worth another look later.
    public static let lifetime: TimeInterval = 20 * 60
    private var markedAt: [String: Date] = [:]

    public init() {}

    public mutating func mark(_ id: String, at date: Date = Date()) {
        markedAt[id] = date
    }

    public mutating func unmark(_ id: String) {
        markedAt[id] = nil
    }

    public func contains(_ id: String, at date: Date = Date()) -> Bool {
        guard let marked = markedAt[id] else { return false }
        return date.timeIntervalSince(marked) < TakenSpots.lifetime
    }
}

public enum ParkingRanker {
    /// Places with known room first, then places nobody knows about, then full ones;
    /// nearest first in each group. Taken places go to the end, but stay visible.
    /// With `.driveTime`, places without a known time follow the ones with a time.
    public static func rank(_ spots: [ParkingSpot], from origin: Coordinate,
                            by order: ParkingOrder = .distance,
                            driveTimes: [String: TimeInterval] = [:],
                            taken: TakenSpots = TakenSpots(), now: Date = Date()) -> [ParkingSpot] {
        let entries = spots.map { spot in
            (spot: spot,
             isTaken: taken.contains(spot.id, at: now),
             distance: spot.coordinate.distance(to: origin) + spot.handicap,
             time: driveTimes[spot.id] ?? .infinity)
        }
        return entries.sorted { a, b in
            if a.isTaken != b.isTaken { return !a.isTaken }
            if a.spot.rank != b.spot.rank { return a.spot.rank < b.spot.rank }
            if order == .driveTime, a.time != b.time { return a.time < b.time }
            if a.distance != b.distance { return a.distance < b.distance }
            return a.spot.id < b.spot.id
        }.map(\.spot)
    }

    /// The best place that is not full or marked as taken.
    public static func next(in spots: [ParkingSpot], from origin: Coordinate,
                            taken: TakenSpots, now: Date = Date()) -> ParkingSpot? {
        rank(spots, from: origin, taken: taken, now: now)
            .first { $0.level != .full && !taken.contains($0.id, at: now) }
    }

    /// The first places that are at least `gap` metres apart, so that their pins do not
    /// cover each other. `first` always stays.
    public static func spread(_ spots: [ParkingSpot], keeping first: ParkingSpot?, gap: Double,
                              limit: Int) -> [ParkingSpot] {
        var chosen = first.map { [$0] } ?? []
        for spot in spots where chosen.count < limit {
            if chosen.allSatisfy({ $0.id != spot.id && $0.coordinate.distance(to: spot.coordinate) >= gap }) {
                chosen.append(spot)
            }
        }
        return chosen
    }
}
