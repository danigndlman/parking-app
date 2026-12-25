import XCTest
@testable import ParkingCore

final class StreetParkingTests: XCTestCase {
    let here = Coordinate(latitude: 32.0704, longitude: 34.7737)
    let now = Date()

    private func report(_ kind: ParkingReport.Kind = .level(.open),metresNorth: Double = 100,
                        minutesAgo: Double = 0, isMine: Bool = false) -> ParkingReport {
        ParkingReport(kind: kind,
                      coordinate: Coordinate(latitude: here.latitude + metresNorth / 111_195,
                                             longitude: here.longitude),
                      street: "Allenby", reportedAt: now.addingTimeInterval(-minutesAgo * 60), isMine: isMine)
    }

    // MARK: - Reports

    func testReportsExpire() {
        var board = ReportBoard()
        board.add(report(metresNorth: 50, minutesAgo: 9))
        board.add(report(metresNorth: 100, minutesAgo: 11))
        XCTAssertEqual(board.applied(to: [], around: here, within: 1_000, at: now).count, 1)
    }

    func testOnlyReportsNearbyAreOffered() {
        var board = ReportBoard()
        board.add(report(metresNorth: 200))
        board.add(report(metresNorth: 3_000))
        XCTAssertEqual(board.applied(to: [], around: here, within: 1_000, at: now).count, 1)
    }

    func testDriverIsNotSentToTheSpaceTheyAreLeaving() {
        var board = ReportBoard()
        board.add(report(.leaving, isMine: true))
        XCTAssertTrue(board.applied(to: [], around: here, within: 1_000, at: now).isEmpty)
        board.add(report(.leaving, metresNorth: 200))
        XCTAssertEqual(board.applied(to: [], around: here, within: 1_000, at: now).count, 1)
    }

    func testSecondReportOfOneSpaceReplacesTheFirst() {
        var board = ReportBoard()
        board.add(report(metresNorth: 100, minutesAgo: 5))
        let newer = report(metresNorth: 105)
        board.add(newer)
        XCTAssertEqual(board.reports, [newer])
        board.remove(newer.id)
        XCTAssertTrue(board.reports.isEmpty)
    }

    // MARK: - Order

    func testReportedSpaceComesBeforeNearerStreets() {
        let street = ParkingSpot(street: "Near", coordinate: here, kind: .allowed(isPaid: nil, zone: nil))
        let unknown = ParkingSpot(street: "Unknown", coordinate: here, kind: .unverified)
        let reported = ParkingSpot(report(metresNorth: 300))
        XCTAssertEqual(ParkingRanker.rank([unknown, street, reported], from: here).map(\.name),
                       ["Allenby", "Near", "Unknown"])
        var taken = TakenSpots()
        taken.mark(reported.id)
        XCTAssertEqual(ParkingRanker.next(in: [unknown, street, reported], from: here, taken: taken), street)
    }

    // MARK: - Streets

    private func stretch(_ name: String, metresNorth: Double) -> ParkingStretch {
        let latitude = here.latitude + metresNorth / 111_195
        return ParkingStretch(name: name, englishName: name.uppercased(), isPaid: true, zone: "6", path: [
            Coordinate(latitude: latitude, longitude: here.longitude - 0.002),
            Coordinate(latitude: latitude, longitude: here.longitude + 0.002)])
    }

    func testOnePlacePerStreetAtItsNearestPoint() throws {
        let map = StreetMap([stretch("b", metresNorth: 300), stretch("a", metresNorth: 100),
                             stretch("a", metresNorth: 200), stretch("far", metresNorth: 2_000)])
        let spots = map.spots(around: here, within: 700)
        XCTAssertEqual(spots.map(\.name), ["a", "b"])
        XCTAssertEqual(try XCTUnwrap(spots.first).coordinate.distance(to: here), 100, accuracy: 3)
        XCTAssertEqual(spots.first?.kind, .allowed(isPaid: true, zone: "6"))
        XCTAssertEqual(map.spots(around: here, within: 700, inEnglish: true).map(\.name), ["A", "B"])
    }

    /// Otherwise the drive to the street the car is on would end before it starts.
    func testPlaceOnTheDriversOwnStreetIsAShortDriveAway() throws {
        let spot = try XCTUnwrap(StreetMap([stretch("a", metresNorth: 0)])
            .spots(around: here, within: 700, atLeast: 60).first)
        XCTAssertEqual(spot.coordinate.distance(to: here), 65, accuracy: 6)
    }

    func testStreetsOfTheAppCanBeRead() throws {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { root.deleteLastPathComponent() }
        let file = root.appendingPathComponent("ParkAndRide/Resources/Streets/street-parking.json")
        let map = try StreetMap(data: Data(contentsOf: file))
        let spots = map.spots(around: here, within: 700)
        XCTAssertEqual(spots.count, 20)
        XCTAssertTrue(spots.allSatisfy { !$0.name.isEmpty })
    }
}
