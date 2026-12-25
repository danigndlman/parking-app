import XCTest

/// The map is dark after sunset. `-mapLight night` shows it at any hour.
final class NightTests: XCTestCase {
    func testLobbyAndDrivingAtNight() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(he)", "-hasSeenOnboarding", "<true/>", "-demoReports", "YES",
                               "-mapLight", "night"]
        app.launch()
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow While Using App"]
        if allow.waitForExistence(timeout: 5) { allow.tap() }
        XCTAssertTrue(app.buttons["home.navigate"].waitForExistence(timeout: 150))
        sleep(4)
        picture("5-night-lobby-he", app)
        app.buttons["home.navigate"].tap()
        XCTAssertTrue(app.buttons["nav.next"].waitForExistence(timeout: 90))
        sleep(4)
        picture("5-night-driving-he", app)
    }

    private func picture(_ name: String, _ app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
