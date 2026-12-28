import Foundation

/// A stretch of road where parking is allowed, according to OpenStreetMap.
public struct ParkingStretch: Decodable, Hashable, Sendable {
    public let name: String
    public let englishName: String?
    /// Nil when the map does not say.
    public let isPaid: Bool?
    /// The number of the residents' permit zone.
    public let zone: String?
    public let path: [Coordinate]

    public init(name: String, englishName: String? = nil, isPaid: Bool? = nil,
                zone: String? = nil, path: [Coordinate]) {
        self.name = name
        self.englishName = englishName
        self.isPaid = isPaid
        self.zone = zone
        self.path = path
    }

    private enum CodingKeys: String, CodingKey {
        case name, zone, path
        case englishName = "english"
        case isPaid = "paid"
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        name = try values.decode(String.self, forKey: .name)
        englishName = try values.decodeIfPresent(String.self, forKey: .englishName)
        isPaid = try values.decodeIfPresent(Bool.self, forKey: .isPaid)
        zone = try values.decodeIfPresent(String.self, forKey: .zone)
        // Latitude and longitude in turn, in steps of 0.00001 degree.
        let numbers = try values.decode([Int].self, forKey: .path)
        path = stride(from: 0, to: numbers.count - 1, by: 2).map {
            Coordinate(latitude: Double(numbers[$0]) / 100_000,
                       longitude: Double(numbers[$0 + 1]) / 100_000)
        }
    }

    /// The point nearest to `centre` that is at least `minimum` metres away.
    func closestPoint(to centre: Coordinate, atLeast minimum: Double) -> (point: Coordinate, distance: Double)? {
        let step = 10.0
        var best: (point: Coordinate, distance: Double)?
        for (a, b) in zip(path, path.dropFirst()) {
            let pieces = max(1, Int(a.distance(to: b) / step))
            for piece in 0...pieces {
                let share = Double(piece) / Double(pieces)
                let point = Coordinate(latitude: a.latitude + (b.latitude - a.latitude) * share,
                                       longitude: a.longitude + (b.longitude - a.longitude) * share)
                let distance = point.distance(to: centre)
                if distance >= minimum, distance < best?.distance ?? .infinity { best = (point, distance) }
            }
        }
        return best
    }
}

/// Every known stretch where parking is allowed.
public struct StreetMap: Sendable {
    private let stretches: [ParkingStretch]

    public init(_ stretches: [ParkingStretch] = []) { self.stretches = stretches }

    public init(data: Data) throws {
        stretches = try JSONDecoder().decode([ParkingStretch].self, from: data)
    }

    public func stretches(around centre: Coordinate, within radius: Double) -> [ParkingStretch] {
        stretches.filter { stretch in
            // Points are close together, so the ends of each piece are near enough.
            stretch.path.contains { isRoughlyNear($0, centre, radius) && $0.distance(to: centre) <= radius }
        }
    }

    /// One place for each street, at its nearest point; nearest street first.
    public func spots(around centre: Coordinate, within radius: Double, atLeast minimum: Double = 0,
                      limit: Int = 20, inEnglish: Bool = false) -> [ParkingSpot] {
        var nearest: [String: (stretch: ParkingStretch, point: Coordinate, distance: Double)] = [:]
        for stretch in stretches(around: centre, within: radius) {
            guard let place = stretch.closestPoint(to: centre, atLeast: minimum),
                  place.distance <= radius,
                  place.distance < nearest[stretch.name]?.distance ?? .infinity else { continue }
            nearest[stretch.name] = (stretch, place.point, place.distance)
        }
        return nearest.values.sorted { ($0.distance, $0.stretch.name) < ($1.distance, $1.stretch.name) }
            .prefix(limit)
            .map { street in
                let name = inEnglish ? street.stretch.englishName ?? street.stretch.name : street.stretch.name
                return ParkingSpot(street: name, otherName: inEnglish ? street.stretch.name : street.stretch.englishName,
                                   coordinate: street.point,
                                   kind: .allowed(isPaid: street.stretch.isPaid, zone: street.stretch.zone))
            }
    }

    /// The street a driver stands on.
    public func street(at place: Coordinate, within radius: Double = 35) -> ParkingStretch? {
        // Points of one stretch can be far apart, so look wider before measuring.
        stretches(around: place, within: 400)
            .compactMap { stretch in stretch.closestPoint(to: place, atLeast: 0).map { (stretch, $0.distance) } }
            .filter { $0.1 <= radius }
            .min { $0.1 < $1.1 }?.0
    }

    /// Cheap test that spares most of the exact distances.
    private func isRoughlyNear(_ a: Coordinate, _ b: Coordinate, _ radius: Double) -> Bool {
        let latitudes = radius / 111_000
        return abs(a.latitude - b.latitude) <= latitudes
            && abs(a.longitude - b.longitude) * cos(b.latitude * .pi / 180) <= latitudes
    }
}
