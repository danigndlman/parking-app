import XCTest
@testable import ParkingCore

final class RouteChoiceTests: XCTestCase {
    private let start = Coordinate(latitude: 32.05, longitude: 34.77)
    private var end: Coordinate { start.moved(by: 6_000, towards: 0) }

    /// From start to end, bulging to the east by this many metres.
    private func way(_ bulge: Double) -> [Coordinate] {
        (0...60).map { step in
            let share = Double(step) / 60
            return start.moved(by: 6_000 * share, towards: 0).moved(by: bulge * sin(share * .pi), towards: 90)
        }
    }

    func testPointIsWhereTheWayIsOnItsOwn() throws {
        let point = try XCTUnwrap(RouteChoice.point(of: way(1_000), apartFrom: [way(0), way(-800)]))
        XCTAssertEqual(point.distance(to: start.moved(by: 3_000, towards: 0)), 1_000, accuracy: 60)
    }

    func testTheSameWayHasNoPointOfItsOwn() {
        XCTAssertNil(RouteChoice.point(of: way(60), apartFrom: [way(0)]))
        XCTAssertNil(RouteChoice.point(of: way(500), apartFrom: [way(0), way(480)]))
    }

    /// On a straight road the points of a line can be kilometres apart.
    func testDistanceIsMeasuredToTheLine() {
        XCTAssertNil(RouteChoice.point(of: way(0), apartFrom: [[start, end]]))
    }

    func testTheOtherWayIsGoneAfterTheFork() {
        XCTAssertTrue(RouteChoice.passes(start.moved(by: 100, towards: 0), way(1_000)))
        XCTAssertFalse(RouteChoice.passes(start.moved(by: 1_500, towards: 0), way(1_000)))
    }

    func testTimeNeedsPartsThatFollowTheWay() {
        let legs = [RouteChoice.Leg(time: 300, distance: 4_000), RouteChoice.Leg(time: 420, distance: 5_100)]
        XCTAssertEqual(RouteChoice.time(of: legs, along: 9_000), 720)
        XCTAssertNil(RouteChoice.time(of: legs, along: 6_000), "The parts took a detour")
    }

    func testOnlyARealSavingIsOffered() {
        XCTAssertEqual(RouteChoice.minutesSaved(from: 1_500, to: 1_200), 5)
        XCTAssertNil(RouteChoice.minutesSaved(from: 600, to: 510), "Less than two minutes")
        XCTAssertNil(RouteChoice.minutesSaved(from: 3_600, to: 3_400), "Three minutes of an hour")
        XCTAssertNil(RouteChoice.minutesSaved(from: 600, to: 700))
    }
}
