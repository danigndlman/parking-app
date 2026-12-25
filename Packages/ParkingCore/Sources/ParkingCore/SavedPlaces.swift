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

    /// Recent places that have no button of their own yet.
    public var otherRecent: [Place] {
        let known = [home, work].compactMap { $0 } + favourites
        return recent.filter { place in !known.contains { $0.isSame(as: place) } }
    }

    public func isFavourite(_ place: Place) -> Bool { favourites.contains { $0.isSame(as: place) } }

    public mutating func clearRecent() { recent = [] }

    public mutating func addFavourite(_ place: Place) {
        guard !favourites.contains(where: { $0.isSame(as: place) }) else { return }
        favourites.append(place)
    }

    public mutating func removeFavourite(_ place: Place) {
        favourites.removeAll { $0.isSame(as: place) }
    }
}
