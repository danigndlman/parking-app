import XCTest
@testable import ParkingCore

final class RankerTests: XCTestCase {
    let home = Coordinate(latitude: 32.0780, longitude: 34.7740)
    lazy var near = street("Near", 32.0790)
    lazy var middle = street("Middle", 32.0820)
    lazy var far = street("Far", 32.0900)

    private func street(_ name: String, _ latitude: Double) -> ParkingSpot {
        ParkingSpot(street: name, coordinate: Coordinate(latitude: latitude, longitude: 34.7740), kind: .unverified)
    }

    func testDistanceOfOneDegreeOfLatitude() {
        let a = Coordinate(latitude: 32, longitude: 34)
        let b = Coordinate(latitude: 33, longitude: 34)
        XCTAssertEqual(a.distance(to: b), 111_195, accuracy: 10)
        XCTAssertEqual(a.bearing(to: b), 0, accuracy: 0.01)
    }

    func testNearestComesFirst() {
        let ranked = ParkingRanker.rank([far, near, middle], from: home)
        XCTAssertEqual(ranked.map(\.name), ["Near", "Middle", "Far"])
    }

    func testDriveTimeOrderKeepsUnknownTimesLast() {
        let ranked = ParkingRanker.rank([near, middle, far], from: home, by: .driveTime,
                                        driveTimes: [far.id: 60, middle.id: 90])
        XCTAssertEqual(ranked.map(\.name), ["Far", "Middle", "Near"])
    }

    func testTakenPlaceGoesLastAndNextSkipsIt() {
        var taken = TakenSpots()
        let now = Date()
        taken.mark(near.id, at: now)
        let ranked = ParkingRanker.rank([near, middle, far], from: home, taken: taken, now: now)
        XCTAssertEqual(ranked.map(\.name), ["Middle", "Far", "Near"])
        XCTAssertEqual(ParkingRanker.next(in: [near, middle, far], from: home, taken: taken, now: now), middle)
    }

    func testTakenMarkExpires() {
        var taken = TakenSpots()
        let now = Date()
        taken.mark(near.id, at: now)
        XCTAssertFalse(taken.contains(near.id, at: now.addingTimeInterval(TakenSpots.lifetime + 1)))
    }

    func testNoNextWhenAllAreTaken() {
        var taken = TakenSpots()
        taken.mark(near.id)
        XCTAssertNil(ParkingRanker.next(in: [near], from: home, taken: taken))
    }
}
