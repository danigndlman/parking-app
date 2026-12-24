import Foundation

public struct ParkingSpot: Identifiable, Hashable, Codable, Sendable {
    public let id: String
    public let name: String
    public let coordinate: Coordinate
    public let address: String?
    public let phone: String?
    public let website: URL?

    public init(name: String, coordinate: Coordinate, address: String? = nil,
                phone: String? = nil, website: URL? = nil) {
        self.name = name
        self.coordinate = coordinate
        self.address = address
        self.phone = phone
        self.website = website
        // About one metre of precision: stable between searches of the same place.
        let lat = Int((coordinate.latitude * 100_000).rounded())
        let lon = Int((coordinate.longitude * 100_000).rounded())
        self.id = "\(name)|\(lat)|\(lon)"
    }
}
