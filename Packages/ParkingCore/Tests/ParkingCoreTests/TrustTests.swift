import XCTest
@testable import ParkingCore

/// What comes from outside the phone may be wrong, old or made to do harm.
final class TrustTests: XCTestCase {
    let here = Coordinate(latitude: 32.0704, longitude: 34.7737)
    let now = Date(timeIntervalSince1970: 1_798_204_000)

    private func report(_ level: ParkingLevel, minutesAgo: Double, street: String = "a", isMine: Bool = false) -> ParkingReport {
        ParkingReport(kind: .level(level), coordinate: here, street: street,
                      reportedAt: now.addingTimeInterval(-minutesAgo * 60), isMine: isMine)
    }

    // MARK: - Reports from other phones

    func testImpossiblePlaceDoesNotStopTheApp() {
        for number in [Double.nan, .infinity, -.infinity, 1e300, 91] {
            let shared = SharedReport(id: "x", latitude: number, longitude: 34.77, street: "a", kind: "open", reportedAt: now)
            XCTAssertNil(shared.report(at: now), "\(number)")
        }
    }

    func testStreetNameCannotHoldHiddenCharacters() {
        func street(_ name: String) -> String? {
            SharedReport(id: "x", latitude: 32.07, longitude: 34.77, street: name, kind: "open", reportedAt: now)
                .report(at: now)?.street
        }
        XCTAssertEqual(street("רוטשילד"), "רוטשילד")
        XCTAssertEqual(street("Ben-Yehuda St."), "Ben-Yehuda St.")
        XCTAssertNil(street("a\nb"))
        XCTAssertNil(street("a\u{202E}b"), "This one turns the rest of the line around")
    }

    func testOlderReportDoesNotReplaceANewerOne() {
        var board = ReportBoard()
        board.add(report(.full, minutesAgo: 1, isMine: true))
        board.add(report(.open, minutesAgo: 6))
        XCTAssertEqual(board.reading(on: ["a"], near: [here], at: now)?.level, .full)
    }

    // MARK: - Time

    func testReportFromTheFutureSaysNothing() {
        XCTAssertFalse(report(.open, minutesAgo: -30).isCurrent(at: now), "The phone's clock was changed")
        XCTAssertTrue(report(.open, minutesAgo: 0).isCurrent(at: now))
    }

    /// A drive can take longer than a report lives.
    func testPlaceLosesItsLevelOnTheWay() {
        let level = ParkingSpot(report(.open, minutesAgo: 0))
        XCTAssertEqual(level.current(at: now.addingTimeInterval(300)).level, .open)
        XCTAssertNil(level.current(at: now.addingTimeInterval(700)).level)
        let leaving = ParkingSpot(ParkingReport(id: "l", kind: .leaving, coordinate: here, street: "a", reportedAt: now, isMine: false))
        let later = leaving.current(at: now.addingTimeInterval(700))
        XCTAssertEqual(later.kind, .reported, "Nobody is leaving this space any more")
        XCTAssertEqual(later.id, "l")
        XCTAssertNil(later.level)
    }

    // MARK: - The city's list

    func testClosedCarParksAndFutureStatusesAreLeftOut() throws {
        func line(_ code: Int, _ note: String?, _ time: Double) -> String {
            let note = note.map { "\"\($0)\"" } ?? "null"
            return """
            {"attributes":{"code_achoza":\(code),"shem_chenyon":"\(code)","ktovet":"","status_chenyon":"פנוי",
            "tr_status_chenyon":\(time * 1_000),"hearot_taarif":\(note)},"geometry":{"x":34.7737,"y":32.0704}}
            """
        }
        let time = now.timeIntervalSince1970
        let lines = [line(1, "החניון נסגר לטובת עבודות", time), line(2, "סגור החל מה-10/11/2014", time),
                     line(3, "בחניון זה ניתנת הנחת תושב", time), line(4, nil, time + 7_200)]
        let list = try CityCarParks(data: Data("{\"features\":[\(lines.joined(separator: ","))]}".utf8))
        let spots = list.spots(around: here, within: 500, at: now)
        XCTAssertEqual(Set(spots.map(\.name)), ["3", "4"])
        XCTAssertEqual(spots.first { $0.name == "3" }?.level, .open)
        XCTAssertEqual(spots.first { $0.name == "4" }?.level, .some(nil))
    }

    // MARK: - Two languages

    func testReportInTheOtherLanguageFindsItsStreet() {
        let map = StreetMap([ParkingStretch(name: "רוטשילד", englishName: "Rothschild",
                                            path: [here, here.moved(by: 200, towards: 90)])])
        var board = ReportBoard()
        board.add(report(.full, minutesAgo: 1, street: "רוטשילד"))
        let english = map.spots(around: here, within: 500, inEnglish: true)
        let spots = board.applied(to: english, around: here, within: 500, at: now)
        XCTAssertEqual(spots.map(\.name), ["Rothschild"], "Not a second place for the same street")
        XCTAssertEqual(spots.first?.level, .full)
    }
}
