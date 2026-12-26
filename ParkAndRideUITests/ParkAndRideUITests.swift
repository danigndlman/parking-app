import CoreLocation
import XCTest

/// Walks through the main screens in each language and keeps a picture of each.
final class ParkAndRideUITests: XCTestCase {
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

            XCTAssertTrue(app.buttons["home.navigate"].waitForExistence(timeout: 150))
            sleep(4)
            picture("2-lobby-\(language)", app)

            app.buttons["home.navigate"].tap()
            XCTAssertTrue(app.buttons["nav.end"].waitForExistence(timeout: 90))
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
        XCTAssertTrue(app.buttons["nav.next"].waitForExistence(timeout: 90))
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
        XCTAssertTrue(app.buttons["report.open"].waitForExistence(timeout: 60))
        sleep(2)
        picture("10-report-he", app)
        app.buttons["report.open"].tap()
        let source = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "דיווח של נהג")).firstMatch
        XCTAssertTrue(source.waitForExistence(timeout: 90))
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
        for need in ["covered", "charging", "disabled"] where app.buttons["need.\(need)"].exists {
            app.buttons["need.\(need)"].tap()
            sleep(3)
            picture("11-need-\(need)-he", app)
            app.buttons["need.\(need)"].tap()
        }
        app.descendants(matching: .any)["home.featured"].firstMatch.swipeRight()
        sleep(4)
        picture("11-swiped-he", app)
    }

    /// A long drive has several ways. `-demoFasterWay` offers one without waiting for a jam.
    func testChoosesAWay() {
        let points = TelAvivDrive.points
        move(to: points[0], speed: 0)
        let app = launchLobby(with: ["-demoDestination", "ירושלים,31.7820,35.2190", "-demoFasterWay", "YES"])
        XCTAssertTrue(app.buttons["home.ways"].waitForExistence(timeout: 90))
        app.buttons["home.ways"].tap()
        sleep(12)
        picture("12-ways-he", app)
        let other = app.buttons["way.1"]
        if other.exists { other.tap() }
        sleep(3)
        picture("12-other-way-he", app)
        app.buttons["home.navigate"].tap()
        XCTAssertTrue(app.buttons["nav.end"].waitForExistence(timeout: 90))
        for point in points.prefix(40) where !app.buttons["nav.faster"].exists {
            move(to: point, speed: 3)
            sleep(1)
        }
        picture("12-faster-he", app)
        if app.buttons["nav.faster"].exists { app.buttons["nav.faster"].tap() }
        sleep(4)
        picture("12-took-it-he", app)
    }

    /// What waits for shared reports, switched on for the pictures only.
    func testShowsWhatSharedReportsBring() {
        let points = TelAvivDrive.points
        move(to: points[0], speed: 0)
        let app = launchLobby(with: ["-demoDestination", "כיכר דיזנגוף,32.0779,34.7742", "-demoReports", "YES",
                                     "-demoCommunity", "YES"])
        app.buttons["home.settings"].tap()
        XCTAssertTrue(app.buttons["settings.score"].waitForExistence(timeout: 10))
        app.buttons["settings.score"].tap()
        sleep(2)
        picture("15-score-he", app)
        app.terminate()
        let again = launchLobby(with: ["-demoDestination", "כיכר דיזנגוף,32.0779,34.7742", "-demoReports", "YES",
                                       "-demoCommunity", "YES"])
        sleep(4)
        picture("15-near-destination-he", again)
        again.buttons["home.navigate"].tap()
        XCTAssertTrue(again.buttons["nav.end"].waitForExistence(timeout: 90))
        _ = again.buttons["nav.news"].waitForExistence(timeout: 150)
        picture("15-news-he", again)
    }

    /// The Dynamic Island during a drive, and the widget next to the other apps. Pictures only,
    /// because these screens belong to iOS and change with every version.
    func testDriveOutsideTheApp() {
        let points = TelAvivDrive.points
        move(to: points[0], speed: 0)
        let app = launchLobby()
        app.buttons["home.navigate"].tap()
        XCTAssertTrue(app.buttons["nav.next"].waitForExistence(timeout: 90))
        for point in points.prefix(5) {
            move(to: point, speed: 9)
            sleep(1)
        }
        let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        XCUIDevice.shared.press(.home)
        sleep(2)
        move(to: points[5], speed: 9)
        sleep(3)
        picture("13-island-he", home)
        home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.035)).press(forDuration: 1.2)
        sleep(2)
        picture("13-island-open-he", home)
        for point in points.dropFirst(5).prefix(6) { // still driving, behind the home screen
            move(to: point, speed: 9)
            sleep(1)
        }
        picture("13-island-later-he", home)
        app.activate()
        app.buttons["nav.end"].tap()
        XCTAssertTrue(app.buttons["home.car"].waitForExistence(timeout: 10))
        app.buttons["home.car"].tap()
        if app.buttons["car.save"].waitForExistence(timeout: 5) { app.buttons["car.save"].tap() }
        app.swipeUp()
        sleep(1)
        picture("13-car-photo-he", app)
        addWidget(home)
    }

    private func addWidget(_ home: XCUIApplication) {
        XCUIDevice.shared.press(.home)
        sleep(1)
        home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.72)).press(forDuration: 2)
        let edit = home.buttons.matching(NSPredicate(format: "label IN {'Edit', 'עריכה'}")).firstMatch
        guard edit.waitForExistence(timeout: 5) else { return picture("14-widget-he", home) }
        edit.tap()
        let add = home.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Add Widget'")).firstMatch
        guard add.waitForExistence(timeout: 5) else { return picture("14-widget-he", home) }
        add.tap()
        let search = home.searchFields.firstMatch
        guard search.waitForExistence(timeout: 8) else { return picture("14-widget-he", home) }
        search.tap()
        search.typeText("Park")
        sleep(2)
        picture("14-widget-search-he", home)
        let found = home.cells.containing(NSPredicate(format: "label CONTAINS 'Park & Ride'")).firstMatch
        if found.exists { found.tap() }
        sleep(3)
        picture("14-widget-he", home)
        home.swipeLeft()
        sleep(2)
        picture("14-widget-wide-he", home)
        XCUIDevice.shared.press(.home)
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
        XCTAssertTrue(app.buttons["home.navigate"].waitForExistence(timeout: 150))
        return app
    }

    private func move(to point: (latitude: Double, longitude: Double, course: Double), speed: Double) {
        let place = CLLocationCoordinate2D(latitude: point.latitude, longitude: point.longitude)
        XCUIDevice.shared.location = XCUILocation(location: CLLocation(
            coordinate: place, altitude: 20, horizontalAccuracy: 5, verticalAccuracy: 5,
            course: point.course, speed: speed, timestamp: Date()))
    }

    private func picture(_ name: String, _ app: XCUIApplication) {
        if ProcessInfo.processInfo.environment["NO_PICTURES"] != nil { return }
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
