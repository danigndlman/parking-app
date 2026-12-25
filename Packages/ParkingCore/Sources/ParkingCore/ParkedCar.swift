import Foundation

public struct ParkedCar: Codable, Equatable, Sendable {
    public var coordinate: Coordinate
    public var placeName: String?
    public var parkedAt: Date
    public var note: String
    public var reminderAt: Date?

    public init(coordinate: Coordinate, placeName: String? = nil, parkedAt: Date = Date(),
                note: String = "", reminderAt: Date? = nil) {
        self.coordinate = coordinate
        self.placeName = placeName
        self.parkedAt = parkedAt
        self.note = note
        self.reminderAt = reminderAt
    }
}

public enum NavigationLinks {
    public static func waze(to c: Coordinate) -> URL? {
        make("https://waze.com/ul", [("ll", pair(c)), ("navigate", "yes")])
    }

    public static func googleMaps(to c: Coordinate) -> URL? {
        make("https://www.google.com/maps/dir/",
             [("api", "1"), ("destination", pair(c)), ("travelmode", "driving")])
    }

    /// Shows a place on any phone or computer, for sharing.
    public static func map(of c: Coordinate) -> URL? {
        make("https://www.google.com/maps/search/", [("api", "1"), ("query", pair(c))])
    }

    private static func pair(_ c: Coordinate) -> String {
        let locale = Locale(identifier: "en_US_POSIX")
        return String(format: "%.6f,%.6f", locale: locale, c.latitude, c.longitude)
    }

    private static func make(_ base: String, _ items: [(String, String)]) -> URL? {
        var parts = URLComponents(string: base)
        parts?.queryItems = items.map { URLQueryItem(name: $0.0, value: $0.1) }
        return parts?.url
    }
}
