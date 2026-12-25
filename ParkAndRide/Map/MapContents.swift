import MapKit
import ParkingCore

/// A stretch of street where parking is allowed, and how full it is when somebody knows.
struct ParkingKerb: Hashable {
    let stretch: ParkingStretch
    let level: ParkingLevel?
}

struct MapPin: Equatable, Identifiable {
    let id: String
    let coordinate: Coordinate
    let isCarPark: Bool
    let level: ParkingLevel?
    var isTaken = false
    var isChosen = false
    /// The drive time or the name, shown on the chosen sign only.
    var text: String?
    /// For VoiceOver.
    let label: String
}

/// `number` is enough to tell two routes apart, so the points are not compared.
struct MapRoute: Equatable {
    let number: String
    let path: [Coordinate]
    static func == (a: MapRoute, b: MapRoute) -> Bool { a.number == b.number }
}

/// The time of one of several ways, written where it runs apart from the others.
struct WayTag: Equatable {
    let index: Int
    let coordinate: Coordinate
    let text: String
    let isChosen: Bool
}

/// What the map shows. The map changes only the parts that differ from before.
struct MapContents: Equatable {
    struct Car: Equatable {
        let coordinate: Coordinate
        let heading: Double
    }

    var kerbs: [ParkingKerb] = []
    var pins: [MapPin] = []
    var route: MapRoute?
    /// The ways that were not chosen, and the times of all of them.
    var otherRoutes: [MapRoute] = []
    var wayTags: [WayTag] = []
    /// On foot from the space to the destination.
    var walk: MapRoute?
    /// Where the driver is going, when parking is looked for around it.
    var destination: Coordinate?
    var parkedCar: Coordinate?
    /// Waves spread from here while the app is looking for parking.
    var searchCentre: Coordinate?
    /// The driver's car. While driving, the map asks for its place itself.
    var car: Car?
    var carStyle = CarStyle.sun
    var showsTraffic = false
    var isNight = false
}

/// Where the map looks. A new value moves it there.
struct MapShot: Equatable {
    let middle: Coordinate
    let distance: Double
    var heading = 0.0
    var pitch = 45.0

    /// Shows all the points, from an angle.
    static func framing(_ points: [Coordinate], minimum: Double = 800) -> MapShot? {
        guard let first = points.first else { return nil }
        var (south, north, west, east) = (first.latitude, first.latitude, first.longitude, first.longitude)
        for point in points {
            south = min(south, point.latitude)
            north = max(north, point.latitude)
            west = min(west, point.longitude)
            east = max(east, point.longitude)
        }
        // The screen is narrow, so places beside each other need more height than places in a row.
        let corner = Coordinate(latitude: south, longitude: west)
        let width = corner.distance(to: Coordinate(latitude: south, longitude: east))
        let length = corner.distance(to: Coordinate(latitude: north, longitude: west))
        return MapShot(middle: Coordinate(latitude: (south + north) / 2, longitude: (west + east) / 2),
                       distance: max(minimum, width * 6.4, length * 4.6))
    }
}
