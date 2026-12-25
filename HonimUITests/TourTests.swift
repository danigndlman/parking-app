import CoreLocation
import XCTest

/// One visit to the app at a calm pace. The build records the screen while it runs.
final class TourTests: XCTestCase {
    func testTour() {
        XCUIDevice.shared.location = XCUILocation(location: CLLocation(latitude: 32.0704, longitude: 34.7737))
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(he)", "-hasSeenOnboarding", "<true/>", "-demoDrive", "YES",
                               "-demoReports", "YES"]
        app.launch()
        XCTAssertTrue(app.buttons["home.navigate"].waitForExistence(timeout: 60))
        sleep(5)
        app.buttons["filter.carParks"].tap()
        sleep(5)
        searchDestination(app)
        app.buttons["filter.streets"].tap()
        sleep(5)
        app.buttons["home.navigate"].tap()
        XCTAssertTrue(app.buttons["nav.savePark"].waitForExistence(timeout: 240))
        sleep(4)
        app.buttons["nav.savePark"].tap()
        XCTAssertTrue(app.buttons["home.car"].waitForExistence(timeout: 10))
        sleep(3)
        app.buttons["home.car"].tap()
        XCTAssertTrue(app.buttons["car.leave"].waitForExistence(timeout: 10))
        sleep(4)
        app.buttons["car.leave"].tap()
        sleep(2)
        app.buttons["home.report"].tap()
        XCTAssertTrue(app.buttons["report.open"].waitForExistence(timeout: 10))
        sleep(4)
        app.buttons["report.open"].tap()
        sleep(5)
    }

    /// Looks for parking at another place, and comes back. The recording goes on without it
    /// when Apple's search has no answer.
    private func searchDestination(_ app: XCUIApplication) {
        app.buttons["home.search"].tap()
        let field = app.searchFields.firstMatch
        guard field.waitForExistence(timeout: 5) else { return }
        field.tap()
        field.typeText("דיזנגוף סנטר")
        let result = app.cells.buttons.firstMatch
        if result.waitForExistence(timeout: 10) {
            sleep(1)
            result.tap()
        }
        let back = app.buttons["קרוב אליי"]
        if back.waitForExistence(timeout: 10) {
            sleep(8)
            back.tap()
            sleep(4)
        } else if app.buttons["סגירה"].exists {
            app.buttons["סגירה"].tap()
            sleep(1)
        }
    }
}
