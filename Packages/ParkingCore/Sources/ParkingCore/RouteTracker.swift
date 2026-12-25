import Foundation

public struct RouteStep: Sendable {
    public let instruction: String
    public let path: [Coordinate]

    public init(instruction: String, path: [Coordinate]) {
        self.instruction = instruction
        self.path = path
    }
}

public enum TurnDirection: Sendable, Equatable {
    case straight, slightLeft, slightRight, left, right, uTurn
}

public struct Maneuver: Sendable, Equatable {
    public let instruction: String
    /// Metres from the start of the route.
    public let position: Double
    public let direction: TurnDirection

    /// The street to turn into, without "turn right onto". Nil when none is named.
    public var street: String? {
        for word in [" onto ", " on to ", " אל "] {
            if let found = instruction.range(of: word) {
                let name = instruction[found.upperBound...].trimmingCharacters(in: .whitespaces)
                return name.isEmpty ? nil : name
            }
        }
        return nil
    }
}

public struct RouteProgress: Sendable, Equatable {
    public let travelled: Double
    public let remaining: Double
    public let distanceFromRoute: Double
    public let nextManeuverIndex: Int?
    public let distanceToManeuver: Double
    /// Direction of the road at the driver's position, in degrees.
    public let heading: Double
    /// The driver's position moved onto the road.
    public let onRoad: Coordinate

    public var fraction: Double {
        let total = travelled + remaining
        return total > 0 ? min(1, max(0, travelled / total)) : 1
    }
}

/// Follows a driver along a route: how far is left, and what the next turn is.
public struct RouteTracker: Sendable {
    /// MapKit does not document whether a step's instruction happens at the start
    /// or at the end of the step's path, so it is worked out from the route itself.
    enum Placement { case start, end }

    public let maneuvers: [Maneuver]
    public let length: Double
    public let path: [Coordinate]
    let cumulative: [Double]
    private var lastTravelled = 0.0

    public init(steps: [RouteStep]) {
        var path: [Coordinate] = []
        var cumulative: [Double] = []
        var starts: [Int] = []
        var ends: [Int] = []
        for step in steps {
            // A step normally begins at the point where the previous one ended.
            starts.append(path.isEmpty || step.path.first == path.last || step.path.isEmpty
                ? max(0, path.count - 1) : path.count)
            for point in step.path where point != path.last {
                if let last = path.last, let total = cumulative.last {
                    cumulative.append(total + last.distance(to: point))
                } else {
                    cumulative.append(0)
                }
                path.append(point)
            }
            ends.append(max(0, path.count - 1))
        }
        self.path = path
        self.cumulative = cumulative
        self.length = cumulative.last ?? 0

        let placement = RouteTracker.placement(steps: steps, starts: starts, ends: ends,
                                               path: path, cumulative: cumulative)
        maneuvers = steps.indices.compactMap { i in
            let text = steps[i].instruction.trimmingCharacters(in: .whitespacesAndNewlines)
            let index = placement == .start ? starts[i] : ends[i]
            guard !text.isEmpty, cumulative.indices.contains(index) else { return nil }
            let angle = RouteTracker.turnAngle(at: index, path: path, cumulative: cumulative)
            return Maneuver(instruction: text, position: cumulative[index],
                            direction: RouteTracker.direction(angle))
        }
    }

    /// Finds the driver's position on the route. Looks near the last known position
    /// first, so that a route that crosses itself does not make progress jump.
    public mutating func update(at location: Coordinate) -> RouteProgress {
        let nearby = nearestPoint(to: location,
                                  between: lastTravelled - 100, and: lastTravelled + 1_000)
        let best: Snap
        if let nearby, nearby.offset < 60 {
            best = nearby
        } else {
            best = nearestPoint(to: location, between: -1, and: .infinity)
                ?? Snap(travelled: 0, offset: .infinity, heading: 0, point: location)
        }
        lastTravelled = best.travelled
        let next = maneuvers.firstIndex { $0.position > best.travelled + 5 }
        let target = next.map { maneuvers[$0].position } ?? length
        return RouteProgress(travelled: best.travelled,
                             remaining: max(0, length - best.travelled),
                             distanceFromRoute: best.offset,
                             nextManeuverIndex: next,
                             distanceToManeuver: max(0, target - best.travelled),
                             heading: best.heading,
                             onRoad: best.point)
    }

    /// The part of the road that is still to be driven.
    public func pathAhead(of progress: RouteProgress) -> [Coordinate] {
        [progress.onRoad] + path.indices.filter { cumulative[$0] > progress.travelled }.map { path[$0] }
    }

    /// The point on the road this many metres from the start, and the way it faces.
    public func place(at travelled: Double) -> (coordinate: Coordinate, heading: Double) {
        guard path.count > 1 else { return (path.first ?? Coordinate(latitude: 0, longitude: 0), 0) }
        let end = cumulative.indices.dropFirst().first { cumulative[$0] > travelled } ?? path.count - 1
        let a = path[end - 1]
        let b = path[end]
        let t = min(1, max(0, (travelled - cumulative[end - 1]) / (cumulative[end] - cumulative[end - 1])))
        return (Coordinate(latitude: a.latitude + t * (b.latitude - a.latitude),
                           longitude: a.longitude + t * (b.longitude - a.longitude)),
                a.bearing(to: b))
    }

    // MARK: - Geometry

    private struct Snap {
        let travelled: Double
        let offset: Double
        let heading: Double
        let point: Coordinate
    }

    private func nearestPoint(to location: Coordinate, between low: Double,
                              and high: Double) -> Snap? {
        guard path.count > 1 else {
            return path.first.map {
                Snap(travelled: 0, offset: $0.distance(to: location), heading: 0, point: $0)
            }
        }
        // Flat projection around the driver: accurate to centimetres at this scale.
        let metresPerDegree = Coordinate.earthRadius * .pi / 180
        let lonScale = metresPerDegree * cos(location.latitude * .pi / 180)
        func project(_ c: Coordinate) -> (x: Double, y: Double) {
            ((c.longitude - location.longitude) * lonScale,
             (c.latitude - location.latitude) * metresPerDegree)
        }
        var best: Snap?
        for i in 0..<(path.count - 1) where cumulative[i + 1] >= low && cumulative[i] <= high {
            let a = project(path[i])
            let b = project(path[i + 1])
            let dx = b.x - a.x
            let dy = b.y - a.y
            let squared = dx * dx + dy * dy
            let t = squared > 0 ? min(1, max(0, -(a.x * dx + a.y * dy) / squared)) : 0
            let x = a.x + t * dx
            let y = a.y + t * dy
            let offset = (x * x + y * y).squareRoot()
            if offset < (best?.offset ?? .infinity) {
                let along = cumulative[i] + t * (cumulative[i + 1] - cumulative[i])
                best = Snap(travelled: along, offset: offset,
                            heading: path[i].bearing(to: path[i + 1]),
                            point: Coordinate(
                                latitude: path[i].latitude + t * (path[i + 1].latitude - path[i].latitude),
                                longitude: path[i].longitude + t * (path[i + 1].longitude - path[i].longitude)))
            }
        }
        return best
    }

    /// Signed change of direction at a point: positive is right, negative is left.
    /// Uses points about 15 m away, because map data rounds corners.
    static func turnAngle(at index: Int, path: [Coordinate], cumulative: [Double]) -> Double {
        guard index > 0, index < path.count - 1 else { return 0 }
        let here = cumulative[index]
        let before = (0..<index).last { here - cumulative[$0] >= 15 } ?? 0
        let after = ((index + 1)..<path.count).first { cumulative[$0] - here >= 15 }
            ?? path.count - 1
        var angle = path[index].bearing(to: path[after]) - path[before].bearing(to: path[index])
        if angle > 180 { angle -= 360 }
        if angle < -180 { angle += 360 }
        return angle
    }

    static func direction(_ angle: Double) -> TurnDirection {
        switch angle {
        case let a where abs(a) >= 160: return .uTurn
        case 50...: return .right
        case 20..<50: return .slightRight
        case ..<(-50): return .left
        case ..<(-20): return .slightLeft
        default: return .straight
        }
    }

    static func placement(steps: [RouteStep], starts: [Int], ends: [Int],
                          path: [Coordinate], cumulative: [Double]) -> Placement {
        // Compare the words "left" and "right" with the real bends of the road.
        var startVotes = 0
        var endVotes = 0
        for i in steps.indices {
            guard let expected = spokenSide(steps[i].instruction) else { continue }
            let atStart = turnAngle(at: starts[i], path: path, cumulative: cumulative)
            let atEnd = turnAngle(at: ends[i], path: path, cumulative: cumulative)
            if abs(atStart) > 25 { startVotes += atStart * expected > 0 ? 1 : -1 }
            if abs(atEnd) > 25 { endVotes += atEnd * expected > 0 ? 1 : -1 }
        }
        if startVotes != endVotes { return startVotes > endVotes ? .start : .end }

        // No usable turns: an arrival step without length means "at the start".
        guard let lastStart = starts.last, let lastEnd = ends.last,
              cumulative.indices.contains(lastEnd) else { return .end }
        return cumulative[lastEnd] - cumulative[lastStart] < 1 ? .start : .end
    }

    /// 1 for a right turn, -1 for a left turn, nil when the text names no turn.
    static func spokenSide(_ instruction: String) -> Double? {
        let text = instruction.lowercased()
        func mentions(_ words: [String]) -> Bool {
            words.contains { text.range(of: $0) != nil }
        }
        // "The destination is on your right" is not a turn.
        if mentions(["destination", "arrive", "יעד"]) { return nil }
        let right = mentions(["turn right", "right turn", "ימינה"])
        let left = mentions(["turn left", "left turn", "שמאלה"])
        if right == left { return nil }
        return right ? 1 : -1
    }
}
