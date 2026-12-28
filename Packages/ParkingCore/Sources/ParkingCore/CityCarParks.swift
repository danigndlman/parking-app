import Foundation

/// The live list of Tel Aviv's municipal car parks, from the city's open map service.
/// The whole list is asked for, so the city never learns where the driver is.
public struct CityCarParks: Sendable {
    /// An older status says nothing about now.
    public static let lifetime: TimeInterval = 30 * 60
    public static let url = URL(string: "https://gisn.tel-aviv.gov.il/arcgis/rest/services/IView2/MapServer/970/query"
        + "?where=1%3D1&outFields=code_achoza,shem_chenyon,ktovet,status_chenyon,tr_status_chenyon,hearot_taarif&outSR=4326&f=json")!

    public let spots: [ParkingSpot]

    /// Whether the list is worth asking for around this place.
    public static func covers(_ place: Coordinate) -> Bool {
        (32.02...32.16).contains(place.latitude) && (34.73...34.87).contains(place.longitude)
    }

    public init(data: Data) throws {
        spots = try JSONDecoder().decode(Answer.self, from: data).features.compactMap(\.spot)
    }

    /// Nearest first. A status that has become too old is left out.
    public func spots(around centre: Coordinate, within radius: Double, limit: Int = 12,
                      at date: Date = Date()) -> [ParkingSpot] {
        spots.map { ($0, $0.coordinate.distance(to: centre)) }
            .filter { $0.1 <= radius }
            .sorted { $0.1 < $1.1 }
            .prefix(limit)
            .map { spot, _ in spot.current(at: date) }
    }

    private struct Answer: Decodable {
        let features: [Feature]
    }

    private struct Feature: Decodable {
        struct Attributes: Decodable {
            let code_achoza: Int?
            let shem_chenyon: String?
            let ktovet: String?
            let status_chenyon: String?
            let tr_status_chenyon: Double?
            let hearot_taarif: String?

            /// Some closed car parks have no status, and only the note says so.
            var isClosed: Bool {
                let note = hearot_taarif?.trimmingCharacters(in: .whitespaces) ?? ""
                return status_chenyon == "סגור" || note.hasPrefix("סגור") || note.contains("החניון נסגר")
            }
        }
        struct Point: Decodable {
            let x: Double
            let y: Double
        }
        let attributes: Attributes
        let geometry: Point?

        var spot: ParkingSpot? {
            guard let geometry, let code = attributes.code_achoza,
                  let name = attributes.shem_chenyon?.trimmingCharacters(in: .whitespaces), !name.isEmpty,
                  !attributes.isClosed else { return nil }
            let level: ParkingLevel?
            switch attributes.status_chenyon {
            case "פנוי": level = .open
            case "מעט": level = .few
            case "מלא": level = .full
            default: level = nil // "פעיל": open for business, without a word about room
            }
            let time = attributes.tr_status_chenyon ?? 0
            let date = Date(timeIntervalSince1970: time / 1_000)
            let reading = time > 0 ? level.map { LevelReading($0, at: date, from: .city) } : nil
            return ParkingSpot(carPark: name, id: "city|\(code)",
                               coordinate: Coordinate(latitude: geometry.y, longitude: geometry.x),
                               facts: CarParkFacts(address: attributes.ktovet?.trimmingCharacters(in: .whitespaces)),
                               reading: reading)
        }
    }
}
