import XCTest
@testable import ParkingCore

final class LevelTests: XCTestCase {
    let here = Coordinate(latitude: 32.0704, longitude: 34.7737)
    let now = Date(timeIntervalSince1970: 1_798_204_000)

    private func north(_ metres: Double) -> Coordinate { here.moved(by: metres, towards: 0) }

    private func street(_ name: String, _ metres: Double, _ level: ParkingLevel? = nil) -> ParkingSpot {
        ParkingSpot(street: name, coordinate: north(metres), kind: .allowed(isPaid: nil, zone: nil),
                    reading: level.map { LevelReading($0, at: now, from: .driver) })
    }

    private func carPark(_ name: String, _ metres: Double, _ level: ParkingLevel? = nil) -> ParkingSpot {
        ParkingSpot(carPark: name, id: name, coordinate: north(metres),
                    reading: level.map { LevelReading($0, at: now, from: .city) })
    }

    private func report(_ level: ParkingLevel, on street: String, _ metres: Double,
                        minutesAgo: Double = 0) -> ParkingReport {
        ParkingReport(kind: .level(level), coordinate: north(metres), street: street,
                      reportedAt: now.addingTimeInterval(-minutesAgo * 60))
    }

    // MARK: - The city's list

    /// Real lines of the city's answer, shortened.
    private let answer = Data("""
    {"features":[
    {"attributes":{"code_achoza":42,"shem_chenyon":"התרבות","ktovet":"הוברמן 1","status_chenyon":"פנוי","tr_status_chenyon":1798203750497},"geometry":{"x":34.7780,"y":32.0730}},
    {"attributes":{"code_achoza":170,"shem_chenyon":"קצה השדרה","ktovet":"רוטשילד 1","status_chenyon":"מעט","tr_status_chenyon":1798203750620},"geometry":{"x":34.7690,"y":32.0630}},
    {"attributes":{"code_achoza":54,"shem_chenyon":"מונטיפיורי","ktovet":"מונטיפיורי 5","status_chenyon":"מלא","tr_status_chenyon":1798203750560},"geometry":{"x":34.7700,"y":32.0640}},
    {"attributes":{"code_achoza":2021,"shem_chenyon":"הרב קוק","ktovet":"הרב קוק","status_chenyon":"פעיל","tr_status_chenyon":1798203750590},"geometry":{"x":34.7690,"y":32.0710}},
    {"attributes":{"code_achoza":7,"shem_chenyon":"שרתון","ktovet":"","status_chenyon":"סגור","tr_status_chenyon":1798203750560},"geometry":{"x":34.7690,"y":32.0720}},
    {"attributes":{"code_achoza":8,"shem_chenyon":"אחימאיר","ktovet":null,"status_chenyon":"","tr_status_chenyon":0},"geometry":{"x":34.7990,"y":32.1200}}
    ]}
    """.utf8)

    func testCityStatusesBecomeLevels() throws {
        let list = try CityCarParks(data: answer)
        let levels = Dictionary(uniqueKeysWithValues: list.spots.map { ($0.name, $0.level) })
        XCTAssertEqual(levels["התרבות"], .open)
        XCTAssertEqual(levels["קצה השדרה"], .few)
        XCTAssertEqual(levels["מונטיפיורי"], .full)
        XCTAssertEqual(levels["הרב קוק"], .some(nil), "In use, but nobody says how full it is")
        XCTAssertFalse(levels.keys.contains("שרתון"), "Closed car parks are not offered")
        XCTAssertEqual(list.spots.count, 5)
    }

    func testOldCityStatusIsNotShown() throws {
        let list = try CityCarParks(data: answer)
        XCTAssertEqual(list.spots(around: here, within: 700, at: now).first { $0.name == "התרבות" }?.level, .open)
        let later = now.addingTimeInterval(45 * 60)
        let spots = list.spots(around: here, within: 700, at: later)
        XCTAssertFalse(spots.isEmpty)
        XCTAssertTrue(spots.allSatisfy { $0.level == nil })
    }

    func testCityListIsOnlyForTelAviv() {
        XCTAssertTrue(CityCarParks.covers(here))
        XCTAssertFalse(CityCarParks.covers(Coordinate(latitude: 31.782, longitude: 35.219)))
    }

    // MARK: - Reports on a street

    func testReportColoursItsStreet() {
        var board = ReportBoard()
        board.add(report(.full, on: "a", 50, minutesAgo: 6))
        board.add(report(.few, on: "a", 80, minutesAgo: 2))
        let spots = board.applied(to: [street("a", 60), street("b", 60)], around: here, within: 700, at: now)
        XCTAssertEqual(spots.map(\.name), ["a", "b"], "No second place for the same street")
        XCTAssertEqual(spots.map(\.level), [.few, nil], "The newest report counts")
        XCTAssertEqual(board.applied(to: [street("a", 60)], around: here, within: 700,
                                     at: now.addingTimeInterval(700)).map(\.level), [nil])
    }

    func testReportSaysNothingAboutTheFarEndOfTheStreet() {
        var board = ReportBoard()
        board.add(report(.full, on: "a", 600))
        let spots = board.applied(to: [street("a", 60)], around: here, within: 700, at: now)
        XCTAssertEqual(spots.first { $0.id == "street|a" }?.level, .some(nil))
        XCTAssertEqual(spots.count, 2)
        XCTAssertNil(board.reading(on: ["a"], near: [here], at: now))
        XCTAssertEqual(board.reading(on: ["x", "a"], near: [here, north(500)], at: now)?.level, .full)
    }

    // MARK: - Order

    func testKnownRoomFirstAndFullLast() {
        let spots = [carPark("full", 10, .full), street("unknown", 20), carPark("few", 150, .few),
                     street("open", 300, .open)]
        XCTAssertEqual(ParkingRanker.rank(spots, from: here).map(\.name), ["open", "few", "unknown", "full"])
        XCTAssertEqual(ParkingRanker.rank([spots[2], street("far", 900, .open)], from: here).map(\.name),
                       ["few", "far"])
    }

    func testNextPlaceIsNeverAFullOne() {
        XCTAssertNil(ParkingRanker.next(in: [carPark("full", 10, .full)], from: here, taken: TakenSpots()))
    }

    func testFilter() {
        let spots = [street("s", 10), carPark("c", 10)]
        XCTAssertEqual(spots.filter(ParkingFilter.all.includes).count, 2)
        XCTAssertEqual(spots.filter(ParkingFilter.streets.includes).map(\.name), ["s"])
        XCTAssertEqual(spots.filter(ParkingFilter.carParks.includes).map(\.name), ["c"])
    }

    func testPinsDoNotCoverEachOther() {
        let spots = [street("a", 0), street("b", 30), street("c", 120), street("d", 240)]
        XCTAssertEqual(ParkingRanker.spread(spots, keeping: nil, gap: 80, limit: 9).map(\.name), ["a", "c", "d"])
        XCTAssertEqual(ParkingRanker.spread(spots, keeping: spots[1], gap: 80, limit: 2).map(\.name), ["b", "c"])
    }

    // MARK: - Where a report belongs

    func testStreetUnderTheDriver() {
        let map = StreetMap([ParkingStretch(name: "a", path: [north(20), north(20).moved(by: 300, towards: 90)]),
                             ParkingStretch(name: "b", path: [north(60), north(60).moved(by: 300, towards: 90)])])
        XCTAssertEqual(map.street(at: here)?.name, "a")
        XCTAssertNil(map.street(at: north(-100)))
    }
}
