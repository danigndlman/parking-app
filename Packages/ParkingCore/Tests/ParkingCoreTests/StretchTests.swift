import XCTest
@testable import ParkingCore

final class StretchTests: XCTestCase {
    private let start = Coordinate(latitude: 32, longitude: 34.8)
    /// A corner after the first kilometre.
    private var line: [Coordinate] {
        let corner = start.moved(by: 1_000, towards: 0)
        return [start, corner, corner.moved(by: 1_000, towards: 90)]
    }

    func testCutsOutThePartAskedFor() throws {
        let part = line.stretch(from: 400, to: 1_300)
        XCTAssertEqual(part.count, 3)
        XCTAssertEqual(part.length, 900, accuracy: 2)
        XCTAssertLessThan(try XCTUnwrap(part.first).distance(to: start.moved(by: 400, towards: 0)), 1)
        XCTAssertLessThan(part[1].distance(to: line[1]), 0.01)
    }

    func testStaysInsideTheLine() {
        XCTAssertEqual(line.stretch(from: -200, to: 9_000).length, line.length, accuracy: 0.01)
        XCTAssertTrue(line.stretch(from: 5_000, to: 9_000).isEmpty)
        XCTAssertTrue([start].stretch(from: 0, to: 10).isEmpty)
    }
}
