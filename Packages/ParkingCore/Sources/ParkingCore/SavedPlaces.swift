import Foundation

public struct Place: Codable, Hashable, Identifiable, Sendable {
    public let name: String
    public let coordinate: Coordinate
    public var id: String { "\(name)|\(coordinate.latitude)|\(coordinate.longitude)" }

    public init(name: String, coordinate: Coordinate) {
        self.name = name
        self.coordinate = coordinate
    }

    func isSame(as other: Place) -> Bool {
        name == other.name && coordinate.distance(to: other.coordinate) < 50
    }
}

/// The driver's own places, shown in the lobby.
public struct SavedPlaces: Codable, Equatable, Sendable {
    public static let recentLimit = 8
    public var home: Place?
    public var work: Place?
    public private(set) var favourites: [Place] = []
    public private(set) var recent: [Place] = []

    public init() {}

    /// Newest first. Going to the same place again moves it to the top.
    public mutating func visited(_ place: Place) {
        recent.removeAll { $0.isSame(as: place) }
        recent.insert(place, at: 0)
        recent = Array(recent.prefix(SavedPlaces.recentLimit))
    }

    public mutating func clearRecent() { recent = [] }

    public mutating func addFavourite(_ place: Place) {
        guard !favourites.contains(where: { $0.isSame(as: place) }) else { return }
        favourites.append(place)
    }

    public mutating func removeFavourite(_ place: Place) {
        favourites.removeAll { $0 == place }
    }
}

public enum Greeting {
    public static func key(hour: Int) -> TextKey {
        switch hour {
        case 5..<12: return .lobbyMorning
        case 12..<17: return .lobbyAfternoon
        case 17..<22: return .lobbyEvening
        default: return .lobbyNight
        }
    }
}
