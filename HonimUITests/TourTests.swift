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
        sleep(6)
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
        XCTAssertTrue(app.buttons["report.seen"].waitForExistence(timeout: 10))
        sleep(3)
        app.buttons["report.seen"].tap()
        sleep(5)
    }
}
