import XCTest
@testable import ParkingCore

final class RankerTests: XCTestCase {
    let home = Coordinate(latitude: 32.0780, longitude: 34.7740)
    lazy var near = ParkingSpot(name: "Near", coordinate: Coordinate(latitude: 32.0790, longitude: 34.7740))
    lazy var middle = ParkingSpot(name: "Middle", coordinate: Coordinate(latitude: 32.0820, longitude: 34.7740))
    lazy var far = ParkingSpot(name: "Far", coordinate: Coordinate(latitude: 32.0900, longitude: 34.7740))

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

    func testFullLotGoesLastAndNextSkipsIt() {
        var full = FullLots()
        let now = Date()
        full.mark(near.id, at: now)
        let ranked = ParkingRanker.rank([near, middle, far], from: home, full: full, now: now)
        XCTAssertEqual(ranked.map(\.name), ["Middle", "Far", "Near"])
        XCTAssertEqual(ParkingRanker.next(in: [near, middle, far], from: home, full: full, now: now), middle)
    }

    func testFullMarkExpires() {
        var full = FullLots()
        let now = Date()
        full.mark(near.id, at: now)
        XCTAssertFalse(full.contains(near.id, at: now.addingTimeInterval(FullLots.lifetime + 1)))
    }

    func testNoNextWhenAllAreFull() {
        var full = FullLots()
        full.mark(near.id)
        XCTAssertNil(ParkingRanker.next(in: [near], from: home, full: full))
    }

    func testDuplicatesAreRemovedButNamesakesStay() {
        let twin = ParkingSpot(name: "Near", coordinate: Coordinate(latitude: 32.0791, longitude: 34.7740))
        let namesake = ParkingSpot(name: "Near", coordinate: Coordinate(latitude: 32.0850, longitude: 34.7740))
        XCTAssertEqual(ParkingRanker.removingDuplicates([near, twin, namesake]), [near, namesake])
    }
}
