import Foundation

/// A point on Earth. Kept free of CoreLocation so the logic can be tested anywhere.
public struct Coordinate: Codable, Hashable, Sendable {
    public var latitude: Double
    public var longitude: Double

    public init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }

    static let earthRadius = 6_371_000.0

    /// Great-circle distance in metres.
    public func distance(to other: Coordinate) -> Double {
        let lat1 = latitude * .pi / 180
        let lat2 = other.latitude * .pi / 180
        let dLat = lat2 - lat1
        let dLon = (other.longitude - longitude) * .pi / 180
        let a = sin(dLat / 2) * sin(dLat / 2)
            + cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2)
        return 2 * Coordinate.earthRadius * asin(min(1, sqrt(a)))
    }

    /// The point this many metres away, for distances within a city.
    public func moved(by metres: Double, towards bearing: Double) -> Coordinate {
        let angle = metres / Coordinate.earthRadius * 180 / .pi
        let direction = bearing * .pi / 180
        return Coordinate(latitude: latitude + angle * cos(direction),
                          longitude: longitude + angle * sin(direction) / cos(latitude * .pi / 180))
    }

    /// Initial bearing in degrees, 0..<360, clockwise from north.
    public func bearing(to other: Coordinate) -> Double {
        let lat1 = latitude * .pi / 180
        let lat2 = other.latitude * .pi / 180
        let dLon = (other.longitude - longitude) * .pi / 180
        let y = sin(dLon) * cos(lat2)
        let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dLon)
        let degrees = atan2(y, x) * 180 / .pi
        return degrees < 0 ? degrees + 360 : degrees
    }
}
