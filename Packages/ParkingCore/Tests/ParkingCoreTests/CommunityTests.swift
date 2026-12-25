import XCTest
@testable import ParkingCore

/// What drivers' reports lead to: news on the way, points, and one day a forecast.
final class CommunityTests: XCTestCase {
    private let goal = Coordinate(latitude: 32.0704, longitude: 34.7737)
    private let now = Date(timeIntervalSince1970: 1_798_204_000)

    private func street(_ name: String, _ metres: Double, _ level: ParkingLevel?) -> ParkingSpot {
        ParkingSpot(street: name, coordinate: goal.moved(by: metres, towards: 0), kind: .allowed(isPaid: nil, zone: nil),
                    reading: level.map { LevelReading($0, at: now, from: .driver) })
    }

    // MARK: - A place opens up

    func testTellsOnceAboutAPlaceThatOpensUp() {
        var places = FreedPlaces()
        let full = street("A", 100, .full), target = street("B", 300, .full)
        XCTAssertNil(places.update(with: [full, target], around: goal, target: target, at: now))
        let open = street("A", 100, .open)
        XCTAssertEqual(places.update(with: [open, target], around: goal, target: target, at: now)?.id, open.id)
        XCTAssertNil(places.update(with: [open, target], around: goal, target: target, at: now))
    }

    func testWhatWasOpenAtTheStartIsNoNews() {
        var places = FreedPlaces()
        XCTAssertNil(places.update(with: [street("A", 100, .open)], around: goal, target: nil, at: now))
        XCTAssertNil(places.update(with: [street("A", 100, .open)], around: goal, target: nil, at: now))
    }

    func testStaysQuietWhenItWouldNotHelp() {
        let target = street("B", 100, .open)
        for news in [street("A", 900, .open), street("A", 200, .open), street("A", 50, .full), target] {
            var places = FreedPlaces()
            _ = places.update(with: [], around: goal, target: target, at: now)
            XCTAssertNil(places.update(with: [news], around: goal, target: target, at: now), news.name)
        }
    }

    func testAPlaceTheDriverFoundTakenIsNoNews() {
        var places = FreedPlaces(), taken = TakenSpots()
        let open = street("A", 100, .open)
        taken.mark(open.id, at: now)
        _ = places.update(with: [], around: goal, target: nil, at: now)
        XCTAssertNil(places.update(with: [open], around: goal, target: nil, taken: taken, at: now))
    }

    // MARK: - Points

    private func report(_ kind: ParkingReport.Kind, _ street: String = "A", after minutes: Double = 0,
                        isMine: Bool = true) -> ParkingReport {
        ParkingReport(kind: kind, coordinate: goal, street: street, reportedAt: now.addingTimeInterval(minutes * 60), isMine: isMine)
    }

    func testReportsEarnPoints() {
        var score = DriverScore()
        XCTAssertEqual(score.count(report(.level(.full))), DriverScore.pointsForLevel)
        XCTAssertEqual(score.count(report(.leaving, "B")), DriverScore.pointsForLeaving)
        XCTAssertEqual(score.reports, 2)
        XCTAssertEqual(score.badges, [.first])
        XCTAssertEqual(score.next, .regular)
    }

    func testRepeatsAndOtherDriversEarnNothing() {
        var score = DriverScore()
        score.count(report(.level(.full)))
        XCTAssertEqual(score.count(report(.level(.open), after: 5)), 0)
        XCTAssertEqual(score.count(report(.level(.open), "B", isMine: false)), 0)
        XCTAssertGreaterThan(score.count(report(.level(.open), after: 11)), 0)
    }

    func testTheScoreSurvivesBeingSaved() throws {
        var score = DriverScore()
        score.count(report(.level(.full)))
        XCTAssertEqual(try JSONDecoder().decode(DriverScore.self, from: JSONEncoder().encode(score)), score)
    }

    // MARK: - Forecast

    /// A Friday, at 15:06 in Israel.
    private func evening(_ weeksAgo: Int) -> Date { now.addingTimeInterval(-Double(weeksAgo) * 7 * 86_400) }

    private func forecast(days: Int, perDay: Int, _ level: (Int) -> ParkingLevel) -> ParkingForecast {
        var forecast = ParkingForecast()
        for day in 1...days {
            for number in 0..<perDay { forecast.learn(level(day), on: "A, Tel Aviv", at: evening(day).addingTimeInterval(Double(number) * 60)) }
        }
        return forecast
    }

    func testSaysNothingWithoutEnoughReportsOrDays() {
        XCTAssertNil(ParkingForecast().expectation(on: "A, Tel Aviv", at: now, now: now))
        XCTAssertNil(forecast(days: 6, perDay: 3) { _ in .full }.expectation(on: "A, Tel Aviv", at: now, now: now))
        XCTAssertNil(forecast(days: 4, perDay: 9) { _ in .full }.expectation(on: "A, Tel Aviv", at: now, now: now))
    }

    func testLearnsAnHourOfTheWeek() {
        let learned = forecast(days: 5, perDay: 4) { _ in .full }
        XCTAssertEqual(learned.expectation(on: "A, Tel Aviv", at: now, now: now), .init(level: .full, reports: 20))
        XCTAssertNil(learned.expectation(on: "A, Haifa", at: now, now: now))
        XCTAssertNil(learned.expectation(on: "A, Tel Aviv", at: now.addingTimeInterval(3 * 3_600), now: now))
        XCTAssertNil(learned.expectation(on: "A, Tel Aviv", at: now.addingTimeInterval(86_400), now: now))
    }

    func testSaysNothingWhenDaysDisagree() {
        let mixed = forecast(days: 6, perDay: 4) { $0 % 2 == 0 ? .full : .open }
        XCTAssertNil(mixed.expectation(on: "A, Tel Aviv", at: now, now: now))
    }

    func testOneBusyEveningDoesNotDecide() {
        var learned = forecast(days: 5, perDay: 4) { _ in .open }
        for number in 0..<40 { learned.learn(.full, on: "A, Tel Aviv", at: evening(6).addingTimeInterval(Double(number) * 30)) }
        XCTAssertEqual(learned.expectation(on: "A, Tel Aviv", at: now, now: now)?.level, .open)
    }

    func testForgetsOldReports() {
        let learned = forecast(days: 5, perDay: 4) { _ in .full }
        XCTAssertNil(learned.expectation(on: "A, Tel Aviv", at: now, now: now.addingTimeInterval(170 * 86_400)))
    }
}
