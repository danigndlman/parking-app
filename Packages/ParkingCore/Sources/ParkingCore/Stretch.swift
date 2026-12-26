import Foundation

extension [Coordinate] {
    /// In metres along the line.
    public var length: Double {
        zip(self, dropFirst()).reduce(0) { $0 + $1.0.distance(to: $1.1) }
    }

    /// The part of the line between two distances from its start.
    public func stretch(from low: Double, to high: Double) -> [Coordinate] {
        var result: [Coordinate] = []
        var travelled = 0.0
        for (a, b) in zip(self, dropFirst()) {
            let metres = a.distance(to: b)
            defer { travelled += metres }
            guard metres > 0, travelled + metres > low else { continue }
            guard travelled < high else { break }
            func point(at distance: Double) -> Coordinate {
                let t = Swift.min(1, Swift.max(0, (distance - travelled) / metres))
                return Coordinate(latitude: a.latitude + t * (b.latitude - a.latitude),
                                  longitude: a.longitude + t * (b.longitude - a.longitude))
            }
            if result.isEmpty { result.append(point(at: low)) }
            result.append(point(at: high))
        }
        return result
    }
}
