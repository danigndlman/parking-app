import XCTest
@testable import ParkingCore

final class SavedPlacesTests: XCTestCase {
    private func place(_ name: String, _ latitude: Double = 32) -> Place {
        Place(name: name, coordinate: Coordinate(latitude: latitude, longitude: 34.8))
    }

    func testVisitingAgainMovesToTheTop() {
        var places = SavedPlaces()
        for name in ["A", "B", "A"] { places.visited(place(name)) }
        XCTAssertEqual(places.recent.map(\.name), ["A", "B"])
    }

    func testRecentListIsLimited() {
        var places = SavedPlaces()
        for i in 0..<20 { places.visited(place("P\(i)")) }
        XCTAssertEqual(places.recent.count, SavedPlaces.recentLimit)
        XCTAssertEqual(places.recent.first?.name, "P19")
    }

    func testFavouriteIsAddedOnce() {
        var places = SavedPlaces()
        places.addFavourite(place("Gym"))
        places.addFavourite(place("Gym", 32.0001))
        XCTAssertEqual(places.favourites.count, 1)
        places.removeFavourite(place("Gym"))
        XCTAssertTrue(places.favourites.isEmpty)
    }

    func testPlacesSurviveSaving() throws {
        var places = SavedPlaces()
        places.home = place("Home")
        places.visited(place("A"))
        let data = try JSONEncoder().encode(places)
        XCTAssertEqual(try JSONDecoder().decode(SavedPlaces.self, from: data), places)
    }

    func testGreetingFollowsTheClock() {
        XCTAssertEqual([4, 5, 12, 17, 22].map(Greeting.key(hour:)),
                       [.lobbyNight, .lobbyMorning, .lobbyAfternoon, .lobbyEvening, .lobbyNight])
    }
}
