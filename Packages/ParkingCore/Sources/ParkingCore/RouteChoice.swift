import Foundation

/// Compares several ways to the same place.
///
/// Apple's routes come with a time for an empty road. Only its arrival estimate counts expected
/// traffic, and that one does not say which way it takes. So a way is measured in two parts, over
/// a point that only this way passes.
public enum RouteChoice {
    /// Ways that never get this far apart are the same way.
    static let apart = 150.0

    /// The point of `path` that is furthest from all the others. Nil when it follows one of them.
    public static func point(of path: [Coordinate], apartFrom others: [[Coordinate]]) -> Coordinate? {
        let candidates = thinned(path, to: 80)
        let rest = others.map { thinned($0, to: 400) }
        guard !candidates.isEmpty else { return nil }
        if rest.isEmpty { return candidates[candidates.count / 2] }
        let measured = candidates.map { point in
            (point, rest.map { distance(from: point, to: $0) }.min() ?? 0)
        }
        guard let best = measured.max(by: { $0.1 < $1.1 }), best.1 >= apart else { return nil }
        return best.0
    }

    public struct Leg: Sendable {
        public let time: TimeInterval
        let distance: Double

        public init(time: TimeInterval, distance: Double) {
            self.time = time
            self.distance = distance
        }
    }

    /// The time of the whole way. Nil when the two parts did not follow it, which shows in their
    /// length: a point on the wrong side of a divided road can mean a long detour.
    public static func time(of legs: [Leg], along length: Double) -> TimeInterval? {
        let driven = legs.map(\.distance).reduce(0, +)
        guard length > 0, abs(driven - length) <= max(300, length * 0.08) else { return nil }
        return legs.map(\.time).reduce(0, +)
    }

    /// Whole minutes saved by changing to the other way. Nil when it is not worth the trouble.
    public static func minutesSaved(from current: TimeInterval, to other: TimeInterval) -> Int? {
        let saved = current - other
        guard saved >= 120, saved >= current * 0.1 else { return nil }
        return Int(saved / 60)
    }

    /// Whether a driver here can still take this way.
    public static func passes(_ place: Coordinate, _ path: [Coordinate]) -> Bool {
        distance(from: place, to: path) < 60
    }

    // MARK: - Geometry

    private static func thinned(_ path: [Coordinate], to count: Int) -> [Coordinate] {
        guard path.count > count else { return path }
        return (0..<count).map { path[$0 * (path.count - 1) / (count - 1)] }
    }

    /// To the line itself, because its points can be far apart on a straight road.
    private static func distance(from place: Coordinate, to path: [Coordinate]) -> Double {
        let scale = Coordinate.earthRadius * .pi / 180
        let east = scale * cos(place.latitude * .pi / 180)
        let points = path.map { (x: ($0.longitude - place.longitude) * east, y: ($0.latitude - place.latitude) * scale) }
        guard points.count > 1 else { return points.first.map { hypot($0.x, $0.y) } ?? .infinity }
        return zip(points, points.dropFirst()).map { a, b in
            let (dx, dy) = (b.x - a.x, b.y - a.y)
            let squared = dx * dx + dy * dy
            let t = squared > 0 ? min(1, max(0, -(a.x * dx + a.y * dy) / squared)) : 0
            return hypot(a.x + t * dx, a.y + t * dy)
        }.min() ?? .infinity
    }
}
