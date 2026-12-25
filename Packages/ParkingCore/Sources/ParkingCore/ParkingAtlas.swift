import Foundation

/// What is known about a car park besides how full it is.
public struct CarParkFacts: Hashable, Codable, Sendable {
    public enum Structure: Int, Codable, Sendable {
        case plain, underground, multiStorey, parkAndRide
    }

    public var address: String?
    public var spaces: Int?
    /// Nil when no source says.
    public var isPaid: Bool?
    public var structure: Structure

    public init(address: String? = nil, spaces: Int? = nil, isPaid: Bool? = nil, structure: Structure = .plain) {
        self.address = address
        self.spaces = spaces
        self.isPaid = isPaid
        self.structure = structure
    }
}

/// Every known car park and street in Israel, from open data. It never says how full a place is.
/// `tools/parking-atlas.py` makes the file.
public struct ParkingAtlas: Sendable {
    private struct File: Decodable {
        let names: [String]
        let english: [String]
        let lots: [Int]
        let streets: [Int]
    }

    private let names: [String]
    private let english: [String]
    /// Seven numbers for each car park: place, name, street, spaces, fee and structure.
    private let lots: [Int]
    /// Three numbers for each point on a street: place and name.
    private let points: [Int]

    public init() {
        (names, english, lots, points) = ([], [], [], [])
    }

    public init(data: Data) throws {
        let file = try JSONDecoder().decode(File.self, from: data)
        (names, english, lots, points) = (file.names, file.english, file.lots, file.streets)
    }

    public var carParkCount: Int { lots.count / 7 }

    /// Nearest first. `unnamed` makes a name out of the street, or out of nothing.
    public func carParks(around centre: Coordinate, within radius: Double, limit: Int = 25, inEnglish: Bool = false,
                         unnamed: (String?) -> String) -> [ParkingSpot] {
        nearest(in: lots, width: 7, to: centre, within: radius).prefix(limit).map { row, place, _ in
            let street = name(lots[row + 3], inEnglish)
            let facts = CarParkFacts(address: street, spaces: lots[row + 4] > 0 ? lots[row + 4] : nil,
                                     isPaid: [1: false, 2: true][lots[row + 5]],
                                     structure: CarParkFacts.Structure(rawValue: lots[row + 6]) ?? .plain)
            return ParkingSpot(carPark: name(lots[row + 2], inEnglish) ?? unnamed(street),
                               id: "atlas|\(lots[row])|\(lots[row + 1])", coordinate: place, facts: facts)
        }
    }

    /// Streets nearby, each at its nearest point. Whether parking is allowed there is not known.
    public func streets(around centre: Coordinate, within radius: Double, atLeast minimum: Double = 0,
                        limit: Int = 12, inEnglish: Bool = false) -> [ParkingSpot] {
        var seen = Set<Int>()
        var result: [ParkingSpot] = []
        for (row, place, distance) in nearest(in: points, width: 3, to: centre, within: radius)
        where distance >= minimum && result.count < limit {
            let key = points[row + 2]
            if seen.insert(key).inserted, let name = name(key, inEnglish) {
                result.append(ParkingSpot(street: name, coordinate: place, kind: .unverified))
            }
        }
        return result
    }

    private func name(_ key: Int, _ inEnglish: Bool) -> String? {
        guard names.indices.contains(key), !names[key].isEmpty else { return nil }
        return inEnglish && !english[key].isEmpty ? english[key] : names[key]
    }

    /// The rows are sorted from south to north, so only a narrow band has to be measured.
    private func nearest(in table: [Int], width: Int, to centre: Coordinate,
                         within radius: Double) -> [(row: Int, place: Coordinate, distance: Double)] {
        let reach = Int(radius / 111_000 * 100_000) + 1
        let middle = Int(centre.latitude * 100_000)
        var (low, high) = (0, table.count / width)
        while low < high {
            let half = (low + high) / 2
            if table[half * width] < middle - reach { low = half + 1 } else { high = half }
        }
        var found: [(row: Int, place: Coordinate, distance: Double)] = []
        var row = low * width
        while row < table.count, table[row] <= middle + reach {
            let place = Coordinate(latitude: Double(table[row]) / 100_000, longitude: Double(table[row + 1]) / 100_000)
            // A degree of longitude is never longer than one of latitude.
            if abs(place.longitude - centre.longitude) < 0.2 {
                let distance = place.distance(to: centre)
                if distance <= radius { found.append((row, place, distance)) }
            }
            row += width
        }
        return found.sorted { $0.distance < $1.distance }
    }
}
