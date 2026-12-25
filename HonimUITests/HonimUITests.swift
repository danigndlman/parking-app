import CoreLocation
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
        move(to: TelAvivDrive.points[0], speed: 0)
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

    /// Moves the phone's GPS along a real street and round a corner.
    func testCarFollowsTheRoad() {
        let points = TelAvivDrive.points
        move(to: points[0], speed: 0)
        let app = launchLobby(with: ["-demoReports", "YES"])
        picture("6-reported-he", app)
        app.buttons["home.navigate"].tap()
        XCTAssertTrue(app.buttons["nav.next"].waitForExistence(timeout: 30))
        for (index, point) in points.enumerated() {
            move(to: point, speed: 9)
            usleep(900_000)
            if [12, 24, 26, 28, 40].contains(index) { picture("6-moving-\(index)-he", app) }
        }
    }

    /// The app is for drivers everywhere, not for one city.
    func testFindsParkingInOtherCities() {
        let cities = [("haifa", 32.8156, 34.9892), ("jerusalem", 31.7820, 35.2190),
                      ("beersheba", 31.2430, 34.7930), ("eilat", 29.5560, 34.9520),
                      ("london", 51.5136, -0.1365)]
        for (name, latitude, longitude) in cities {
            move(to: (latitude, longitude, 0), speed: 0)
            let app = launchLobby()
            sleep(4)
            picture("7-\(name)-he", app)
            app.terminate()
        }
    }

    /// Reports a space, and expects it on the main card. Away from the other tests'
    /// streets, because the report stays on the phone for a while. Tests run by name, and
    /// this one has to come before `testMainFlow…`, which takes the location permission away.
    func testAReportedSpaceComesFirst() {
        move(to: (32.0905, 34.7800, 0), speed: 0)
        let app = launchLobby()
        app.buttons["home.report"].tap()
        XCTAssertTrue(app.buttons["report.open"].waitForExistence(timeout: 10))
        sleep(2)
        picture("10-report-he", app)
        app.buttons["report.open"].tap()
        let source = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "דיווח של נהג")).firstMatch
        XCTAssertTrue(source.waitForExistence(timeout: 20))
        sleep(3)
        picture("10-reported-he", app)
    }

    /// Car parks alone, streets alone, and the list, in central Tel Aviv.
    func testCarParksAndStreets() {
        move(to: TelAvivDrive.points[0], speed: 0)
        let app = launchLobby(with: ["-demoReports", "YES"])
        picture("11-all-he", app)
        for filter in ["carParks", "streets"] {
            app.buttons["filter.\(filter)"].tap()
            XCTAssertTrue(app.buttons["home.navigate"].waitForExistence(timeout: 10))
            sleep(5)
            picture("11-\(filter)-he", app)
        }
        app.buttons["filter.all"].tap()
        app.buttons["filter.room"].tap()
        XCTAssertTrue(app.buttons["home.navigate"].waitForExistence(timeout: 10))
        sleep(4)
        picture("11-room-he", app)
        app.buttons["filter.room"].tap()
        app.descendants(matching: .any)["home.featured"].firstMatch.swipeRight()
        sleep(4)
        picture("11-swiped-he", app)
    }

    /// A long drive has several ways. `-demoFasterWay` offers one without waiting for a jam.
    func testChoosesAWay() {
        let points = TelAvivDrive.points
        move(to: points[0], speed: 0)
        let app = launchLobby(with: ["-demoDestination", "ירושלים,31.7820,35.2190", "-demoFasterWay", "YES"])
        XCTAssertTrue(app.buttons["home.ways"].waitForExistence(timeout: 30))
        app.buttons["home.ways"].tap()
        sleep(12)
        picture("12-ways-he", app)
        let other = app.buttons["way.1"]
        if other.exists { other.tap() }
        sleep(3)
        picture("12-other-way-he", app)
        app.buttons["home.navigate"].tap()
        XCTAssertTrue(app.buttons["nav.end"].waitForExistence(timeout: 30))
        for point in points.prefix(40) where !app.buttons["nav.faster"].exists {
            move(to: point, speed: 3)
            sleep(1)
        }
        picture("12-faster-he", app)
        if app.buttons["nav.faster"].exists { app.buttons["nav.faster"].tap() }
        sleep(4)
        picture("12-took-it-he", app)
    }

    func testChangesSettingsAndCar() {
        let app = launchLobby()
        app.buttons["home.search"].tap()
        XCTAssertTrue(app.textFields["search.field"].waitForExistence(timeout: 10))
        sleep(2)
        picture("8-search-he", app)
        app.buttons["סגירה"].tap()
        sleep(1)
        app.buttons["home.settings"].tap()
        XCTAssertTrue(app.buttons["settings.garage"].waitForExistence(timeout: 10))
        sleep(1)
        picture("8-settings-he", app)
        app.buttons["settings.garage"].tap()
        sleep(3)
        picture("8-garage-he", app)
    }

    func testDetails() {
        move(to: TelAvivDrive.points[0], speed: 0)
        let app = launchLobby()
        sleep(3)
        app.descendants(matching: .any)["home.featured"].firstMatch.tap()
        sleep(5)
        picture("9-details-he", app)
    }

    private func launchLobby(with arguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(he)", "-hasSeenOnboarding", "<true/>"] + arguments
        app.launch()
        XCTAssertTrue(app.buttons["home.navigate"].waitForExistence(timeout: 60))
        return app
    }

    private func move(to point: (latitude: Double, longitude: Double, course: Double), speed: Double) {
        let place = CLLocationCoordinate2D(latitude: point.latitude, longitude: point.longitude)
        XCUIDevice.shared.location = XCUILocation(location: CLLocation(
            coordinate: place, altitude: 20, horizontalAccuracy: 5, verticalAccuracy: 5,
            course: point.course, speed: speed, timestamp: Date()))
    }

    private func picture(_ name: String, _ app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
