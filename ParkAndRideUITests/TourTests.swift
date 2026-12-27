import CoreLocation
import XCTest

/// One visit to the app at a calm pace. The build records the screen while it runs. The app
/// moves in slow motion, because a simulator cannot draw every frame in time, and the video is
/// sped up again by the same factor.
final class TourTests: XCTestCase {
    private let slowness = Double(ProcessInfo.processInfo.environment["SLOW"] ?? "") ?? 3

    func testTour() {
        XCUIDevice.shared.location = XCUILocation(location: CLLocation(latitude: 32.0704, longitude: 34.7737))
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(he)", "-hasSeenOnboarding", "<true/>", "-demoDrive", "YES",
                               "-demoReports", "YES", "-demoSlow", "\(slowness)", "-mapLight", "day"]
        app.launch()
        XCTAssertTrue(app.buttons["home.navigate"].waitForExistence(timeout: 150))
        rest(4)
        for _ in 0..<2 {
            app.buttons["home.navigate"].swipeRight() // the next card, in Hebrew
            rest(3)
        }
        app.buttons["filter.carParks"].tap()
        rest(3.5)
        searchDestination(app)
        app.buttons["filter.streets"].tap()
        rest(3)
        app.buttons["home.navigate"].tap()
        XCTAssertTrue(app.buttons["nav.savePark"].waitForExistence(timeout: 700))
        rest(4)
        app.buttons["nav.savePark"].tap()
        XCTAssertTrue(app.buttons["home.report"].waitForExistence(timeout: 90))
        rest(2)
        app.buttons["home.report"].tap()
        XCTAssertTrue(app.buttons["report.open"].waitForExistence(timeout: 60))
        rest(2.5)
        app.buttons["report.open"].tap()
        rest(4)
    }

    /// Looks for parking at another place, and comes back. The recording goes on without it
    /// when Apple's search has no answer.
    private func searchDestination(_ app: XCUIApplication) {
        app.buttons["home.search"].tap()
        let field = app.textFields["search.field"]
        guard field.waitForExistence(timeout: 30) else { return }
        field.typeText("דיזנגוף סנטר")
        let result = app.buttons["search.result"].firstMatch
        if result.waitForExistence(timeout: 30) {
            rest(1)
            result.tap()
        }
        let back = app.buttons["קרוב אליי"]
        if back.waitForExistence(timeout: 20) {
            rest(5)
            back.tap()
            rest(3)
        } else if app.buttons["סגירה"].exists {
            app.buttons["סגירה"].tap()
            rest(1)
        }
    }

    private func rest(_ seconds: Double) { Thread.sleep(forTimeInterval: seconds * slowness) }
}
