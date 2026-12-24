import Foundation

public enum ParkingOrder: String, CaseIterable, Codable, Sendable {
    case distance
    case driveTime
}

/// Car parks the driver found full, remembered for a limited time.
public struct FullLots: Sendable {
    public static let lifetime: TimeInterval = 45 * 60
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
        return date.timeIntervalSince(marked) < FullLots.lifetime
    }
}

public enum ParkingRanker {
    /// Two results closer than this with the same name are the same car park.
    static let duplicateRadius = 40.0

    public static func removingDuplicates(_ spots: [ParkingSpot]) -> [ParkingSpot] {
        var kept: [ParkingSpot] = []
        for spot in spots {
            let isDuplicate = kept.contains {
                $0.id == spot.id
                    || ($0.name == spot.name
                        && $0.coordinate.distance(to: spot.coordinate) < duplicateRadius)
            }
            if !isDuplicate { kept.append(spot) }
        }
        return kept
    }

    /// Nearest first. Car parks marked full go to the end, but stay visible.
    /// With `.driveTime`, places without a known time follow the ones with a time.
    public static func rank(_ spots: [ParkingSpot], from origin: Coordinate,
                            by order: ParkingOrder = .distance,
                            driveTimes: [String: TimeInterval] = [:],
                            full: FullLots = FullLots(), now: Date = Date()) -> [ParkingSpot] {
        let entries = removingDuplicates(spots).map { spot in
            (spot: spot,
             isFull: full.contains(spot.id, at: now),
             distance: spot.coordinate.distance(to: origin),
             time: driveTimes[spot.id] ?? .infinity)
        }
        return entries.sorted { a, b in
            if a.isFull != b.isFull { return !a.isFull }
            if order == .driveTime, a.time != b.time { return a.time < b.time }
            if a.distance != b.distance { return a.distance < b.distance }
            return a.spot.id < b.spot.id
        }.map(\.spot)
    }

    /// The best car park that is not marked full.
    public static func next(in spots: [ParkingSpot], from origin: Coordinate,
                            full: FullLots, now: Date = Date()) -> ParkingSpot? {
        rank(spots, from: origin, full: full, now: now)
            .first { !full.contains($0.id, at: now) }
    }
}
