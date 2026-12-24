import XCTest

/// Walks through the main screens in each language and keeps a picture of each.
final class HonimUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testMainFlowInHebrew() { walkThrough(language: "he") }
    func testMainFlowInEnglish() { walkThrough(language: "en") }

    private func walkThrough(language: String) {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(\(language))", "-hasSeenOnboarding", "<false/>"]
        app.resetAuthorizationStatus(for: .location)
        app.launch()

        let start = app.buttons["onboarding.continue"]
        XCTAssertTrue(start.waitForExistence(timeout: 20))
        sleep(2)
        picture("1-welcome-\(language)", app)
    }

    /// Needs a simulated location and an internet connection.
    func testFindsParkingNearSimulatedLocation() {
        for language in ["he", "en"] {
            let app = XCUIApplication()
            app.launchArguments = ["-AppleLanguages", "(\(language))", "-hasSeenOnboarding", "<true/>"]
            app.launch()

            XCTAssertTrue(app.buttons["home.navigate"].waitForExistence(timeout: 60))
            sleep(4)
            picture("2-lobby-\(language)", app)

            app.buttons["home.navigate"].tap()
            XCTAssertTrue(app.buttons["nav.end"].waitForExistence(timeout: 30))
            sleep(6)
            picture("3-driving-\(language)", app)
            app.buttons["nav.end"].tap()

            XCTAssertTrue(app.buttons["home.car"].waitForExistence(timeout: 10))
            app.buttons["home.car"].tap()
            if app.buttons["car.save"].waitForExistence(timeout: 5) { app.buttons["car.save"].tap() }
            sleep(3)
            picture("4-car-\(language)", app)
            app.terminate()
        }
    }

    func testLobbyAtNight() {
        XCUIDevice.shared.appearance = .dark
        defer { XCUIDevice.shared.appearance = .light }
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(he)", "-hasSeenOnboarding", "<true/>"]
        app.launch()
        XCTAssertTrue(app.buttons["home.navigate"].waitForExistence(timeout: 60))
        sleep(5)
        picture("5-night-he", app)
    }

    private func picture(_ name: String, _ app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
