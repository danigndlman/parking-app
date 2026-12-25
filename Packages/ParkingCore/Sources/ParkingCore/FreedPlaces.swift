import Foundation

/// Notices when a place near the driver's destination gets room during the drive.
/// Tells about each piece of news once, and never repeats what was already known at the start.
public struct FreedPlaces: Sendable {
    /// About five minutes on foot.
    static let reach = 400.0
    private var known: Set<String>?

    public init() {}

    /// Call with every change. `target` is where the driver is heading now.
    public mutating func update(with spots: [ParkingSpot], around destination: Coordinate, target: ParkingSpot?,
                                taken: TakenSpots = TakenSpots(), at date: Date = Date()) -> ParkingSpot? {
        let open = spots.filter {
            $0.hasRoom && !taken.contains($0.id, at: date) && $0.coordinate.distance(to: destination) <= FreedPlaces.reach
        }
        defer { known = Set(open.map(\.id)) }
        guard let known else { return nil }
        let news = open.filter { !known.contains($0.id) && $0.id != target?.id }
        guard let best = news.min(by: { $0.coordinate.distance(to: destination) < $1.coordinate.distance(to: destination) })
        else { return nil }
        // Not worth a word when the driver's own place has room and is as close.
        if let target, target.hasRoom,
           target.coordinate.distance(to: destination) <= best.coordinate.distance(to: destination) + 50 { return nil }
        return best
    }
}
