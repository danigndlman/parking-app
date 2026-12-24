import XCTest
@testable import ParkingCore

final class RouteTests: XCTestCase {
    // North for about 556 m, then right (east) for about 471 m.
    let a = Coordinate(latitude: 32.0000, longitude: 34.8000)
    let corner = Coordinate(latitude: 32.0050, longitude: 34.8000)
    let b = Coordinate(latitude: 32.0050, longitude: 34.8050)

    /// The instruction belongs to the end of the step, as in "drive, then turn".
    var endStyle: [RouteStep] {
        [RouteStep(instruction: "", path: [a]),
         RouteStep(instruction: "Turn right onto Herzl", path: [a, corner]),
         RouteStep(instruction: "The destination is on your left", path: [corner, b])]
    }

    /// The instruction belongs to the start of the step, as in "turn, then drive".
    var startStyle: [RouteStep] {
        [RouteStep(instruction: "Head north", path: [a, corner]),
         RouteStep(instruction: "פנו ימינה לרחוב הרצל", path: [corner, b]),
         RouteStep(instruction: "Arrive at the destination", path: [b])]
    }

    func testTurnIsPlacedAtTheCornerInBothStyles() throws {
        for steps in [endStyle, startStyle] {
            let tracker = RouteTracker(steps: steps)
            let turn = try XCTUnwrap(tracker.maneuvers.first { $0.direction == .right })
            XCTAssertEqual(turn.position, a.distance(to: corner), accuracy: 1)
            XCTAssertEqual(try XCTUnwrap(tracker.maneuvers.last).position, tracker.length, accuracy: 1)
        }
    }

    func testProgressAlongTheRoute() {
        var tracker = RouteTracker(steps: endStyle)
        let progress = tracker.update(at: Coordinate(latitude: 32.0025, longitude: 34.80005))
        XCTAssertEqual(progress.travelled, 278, accuracy: 2)
        XCTAssertEqual(progress.distanceToManeuver, 278, accuracy: 2)
        XCTAssertEqual(progress.distanceFromRoute, 4.7, accuracy: 0.5)
        XCTAssertEqual(progress.heading, 0, accuracy: 0.1)
    }

    func testCarIsMovedOntoTheRoadAndTurnsWithIt() {
        var tracker = RouteTracker(steps: endStyle)
        // About 9 m beside the first street, then beside the second one.
        let first = tracker.update(at: Coordinate(latitude: 32.0025, longitude: 34.8001))
        XCTAssertEqual(first.onRoad.longitude, 34.8, accuracy: 0.000_001)
        XCTAssertEqual(first.onRoad.latitude, 32.0025, accuracy: 0.000_001)
        let second = tracker.update(at: Coordinate(latitude: 32.0051, longitude: 34.8020))
        XCTAssertEqual(second.onRoad.latitude, 32.005, accuracy: 0.000_001)
        XCTAssertEqual(second.heading, 90, accuracy: 0.1)
    }

    func testStreetNameIsTakenFromTheInstruction() {
        func street(_ text: String) -> String? {
            Maneuver(instruction: text, position: 0, direction: .right).street
        }
        XCTAssertEqual(street("Turn right onto Herzl St"), "Herzl St")
        XCTAssertEqual(street("פנה/י ימינה אל רח׳ לורד מלצ׳ט"), "רח׳ לורד מלצ׳ט")
        XCTAssertNil(street("The destination is on your left"))
        XCTAssertNil(street("היעד בצד שמאל"))
    }

    func testOnlyTheRoadAheadIsLeft() {
        var tracker = RouteTracker(steps: endStyle)
        let whole = tracker.pathAhead(of: tracker.update(at: Coordinate(latitude: 32, longitude: 34.8)))
        let progress = tracker.update(at: Coordinate(latitude: 32.0051, longitude: 34.8020))
        let ahead = tracker.pathAhead(of: progress)
        XCTAssertEqual(ahead.first, progress.onRoad)
        XCTAssertEqual(ahead.last, whole.last)
        XCTAssertLessThan(ahead.count, whole.count)
    }

    func testPlaceAlongTheRoadMatchesProgress() {
        var tracker = RouteTracker(steps: endStyle)
        for metres in [0, 100, 600, tracker.length - 1] {
            let place = tracker.place(at: metres)
            let progress = tracker.update(at: place.coordinate)
            XCTAssertEqual(progress.travelled, metres, accuracy: 0.5)
            XCTAssertEqual(progress.heading, place.heading, accuracy: 0.1)
        }
        XCTAssertEqual(tracker.place(at: tracker.length + 50).coordinate.latitude, 32.005, accuracy: 0.000_01)
    }

    func testNextManeuverChangesAfterTheCorner() {
        var tracker = RouteTracker(steps: endStyle)
        let progress = tracker.update(at: Coordinate(latitude: 32.0050, longitude: 34.8020))
        XCTAssertEqual(progress.nextManeuverIndex.map { tracker.maneuvers[$0].instruction },
                       "The destination is on your left")
    }

    func testDistanceFromRouteWhenDriverLeavesIt() {
        var tracker = RouteTracker(steps: endStyle)
        let progress = tracker.update(at: Coordinate(latitude: 32.0025, longitude: 34.7980))
        XCTAssertGreaterThan(progress.distanceFromRoute, 150)
    }

    func testCrossingRouteDoesNotJumpToTheLaterPass() {
        // Out 2 km and back on the same street.
        let far = Coordinate(latitude: 32.0200, longitude: 34.8000)
        var tracker = RouteTracker(steps: [RouteStep(instruction: "Go", path: [a, far, a])])
        let progress = tracker.update(at: Coordinate(latitude: 32.0010, longitude: 34.8000))
        XCTAssertEqual(progress.travelled, 111, accuracy: 2)
    }

    func testEmptyRouteIsHarmless() {
        var tracker = RouteTracker(steps: [])
        let progress = tracker.update(at: a)
        XCTAssertEqual(progress.remaining, 0)
        XCTAssertNil(progress.nextManeuverIndex)
    }

    func testAnnouncerSpeaksTwicePerTurn() {
        var tracker = RouteTracker(steps: endStyle)
        var announcer = Announcer()
        var spoken: [Announcement] = []
        for step in 0...100 {
            let latitude = 32.0 + 0.005 * Double(step) / 100
            let progress = tracker.update(at: Coordinate(latitude: latitude, longitude: 34.8))
            if let said = announcer.update(progress: progress, maneuvers: tracker.maneuvers, speed: 10),
               said.instruction.contains("Herzl") {
                spoken.append(said)
            }
        }
        XCTAssertEqual(spoken.count, 2)
        XCTAssertEqual(spoken.last?.timing, .now)
    }

    func testDistancesAreRounded() {
        XCTAssertEqual(DisplayDistance(43), .metres(40))
        XCTAssertEqual(DisplayDistance(430), .metres(450))
        XCTAssertEqual(DisplayDistance(1_240), .kilometres(1.2))
        XCTAssertEqual(DisplayDistance(.infinity), .metres(0))
        XCTAssertEqual(DisplayMinutes.from(61), 2)
        XCTAssertEqual(DisplayMinutes.from(0), 1)
    }

    func testVoiceFollowsTheText() {
        XCTAssertEqual(SpeechLanguage.code(for: "פנו ימינה"), "he-IL")
        XCTAssertEqual(SpeechLanguage.code(for: "Turn right"), "en-US")
    }

    func testLinksUsePlainDecimalNumbers() {
        let target = Coordinate(latitude: 32.0853, longitude: 34.7818)
        XCTAssertEqual(NavigationLinks.waze(to: target)?.absoluteString,
                       "https://waze.com/ul?ll=32.085300,34.781800&navigate=yes")
    }
}
