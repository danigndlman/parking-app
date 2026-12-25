import XCTest
@testable import ParkingCore

final class SharedReportTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let place = Coordinate(latitude: 32.07043, longitude: 34.77371)

    private func shared(_ kind: String = "few", street: String = "Allenby", minutesAgo: Double = 1) -> SharedReport {
        SharedReport(id: "a", latitude: place.latitude, longitude: place.longitude, street: street, kind: kind,
                     reportedAt: now.addingTimeInterval(-minutesAgo * 60))
    }

    func testAReportArrivesOnAnotherPhone() throws {
        for kind in [ParkingReport.Kind.leaving, .level(.open), .level(.few), .level(.full)] {
            let mine = ParkingReport(kind: kind, coordinate: place, street: "Allenby", reportedAt: now)
            let theirs = try XCTUnwrap(SharedReport(mine).report(at: now))
            XCTAssertEqual(theirs.kind, kind)
            XCTAssertEqual(theirs.id, mine.id)
            XCTAssertFalse(theirs.isMine)
            XCTAssertLessThan(theirs.coordinate.distance(to: place), 10)
        }
    }

    func testNonsenseIsLeftOut() {
        XCTAssertNotNil(shared().report(at: now))
        XCTAssertNil(shared("hello").report(at: now))
        XCTAssertNil(shared(street: "").report(at: now))
        XCTAssertNil(shared(street: String(repeating: "x", count: 500)).report(at: now))
        XCTAssertNil(shared(minutesAgo: 11).report(at: now), "Too old")
        XCTAssertNil(shared(minutesAgo: -30).report(at: now), "From the future")
    }

    func testAPhoneAsksForTheSquaresAroundIt() {
        let cells = SharedReport.cells(around: place)
        XCTAssertEqual(Set(cells).count, 9)
        XCTAssertTrue(cells.contains(shared().cell))
        let near = Coordinate(latitude: place.latitude + 0.015, longitude: place.longitude - 0.015)
        XCTAssertTrue(SharedReport.cells(around: near).contains(shared().cell), "1.7 km away")
        let far = Coordinate(latitude: 32.8, longitude: 35)
        XCTAssertFalse(SharedReport.cells(around: far).contains(shared().cell))
    }
}
