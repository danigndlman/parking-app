import Foundation
import XCTest
@testable import ParkingCore

final class AtlasTests: XCTestCase {
    private let centre = Coordinate(latitude: 32, longitude: 35)

    private func atlas() throws -> ParkingAtlas {
        try ParkingAtlas(data: Data("""
        {"names":["","הרצל","חניון הכיכר"],"english":["","Herzl",""],
         "lots":[3190000,3500000,0,1,0,0,0,0, 3200000,3500100,2,1,40,1,1,3, 3200100,3500300,0,1,0,2,0,0, 3200200,3500000,0,0,0,0,0,-1],
         "streets":[3200000,3500100,1, 3200100,3500000,1]}
        """.utf8))
    }

    func testCarParksNearestFirstWithTheirFacts() throws {
        let found = try atlas().carParks(around: centre, within: 1_000) { $0.map { "ליד \($0)" } ?? "חניון" }
        XCTAssertEqual(found.map(\.name), ["חניון הכיכר", "חניון", "ליד הרצל"])
        guard case .carPark(let facts) = found[0].kind else { return XCTFail("not a car park") }
        XCTAssertEqual(facts, CarParkFacts(address: "הרצל", spaces: 40, isPaid: false, structure: .underground, disabledSpaces: 3))
        XCTAssertEqual(found.map { ParkingNeed.disabled.isMet(by: $0) }, [true, true, false])
        XCTAssertEqual(found.map { ParkingNeed.covered.isMet(by: $0) }, [true, false, false])
        XCTAssertTrue(found.allSatisfy { $0.level == nil }, "the atlas must not say how full a place is")
    }

    func testStreetsAppearOnceAndInTheChosenLanguage() throws {
        XCTAssertEqual(try atlas().streets(around: centre, within: 500, inEnglish: true).map(\.name), ["Herzl"])
        XCTAssertTrue(try atlas().streets(around: centre, within: 500, atLeast: 200).isEmpty)
    }

    func testBundledAtlasCoversTheCountry() throws {
        let file = URL(fileURLWithPath: #filePath)
            .appendingPathComponent("../../../../../ParkAndRide/Resources/Streets/parking-atlas.json").standardized
        let atlas = try ParkingAtlas(data: Data(contentsOf: file))
        XCTAssertGreaterThan(atlas.carParkCount, 10_000)
        let cities = [(32.8156, 34.9892), (31.7820, 35.2190), (31.2430, 34.7930), (29.5560, 34.9520),
                      (32.0704, 34.7737), (33.2073, 35.5690)]
        for (latitude, longitude) in cities {
            let place = Coordinate(latitude: latitude, longitude: longitude)
            XCTAssertFalse(atlas.carParks(around: place, within: 1_000) { _ in "" }.isEmpty, "\(place)")
            XCTAssertGreaterThan(atlas.streets(around: place, within: 700).count, 3, "\(place)")
        }
    }
}

final class MotionTests: XCTestCase {
    func testMovesEvenlyBetweenPositions() {
        var motion = DriveMotion()
        var steps: [Double] = []
        for second in 0..<10 {
            motion.fix(Double(second) * 11, speed: 11)
            for _ in 0..<60 {
                let before = motion.travelled
                motion.advance(by: 1 / 60)
                if second > 3 { steps.append(motion.travelled - before) }
            }
        }
        XCTAssertEqual(motion.travelled, 110, accuracy: 3)
        XCTAssertEqual(steps.min()!, steps.max()!, accuracy: 0.03, "the car must not stutter")
    }

    func testNeverDrivesBackwardsAndStopsWithoutNews() {
        var motion = DriveMotion(at: 50)
        motion.fix(45, speed: 0)
        for _ in 0..<120 { motion.advance(by: 1 / 60) }
        XCTAssertEqual(motion.travelled, 50)
        motion.fix(50, speed: 10)
        for _ in 0..<1_200 { motion.advance(by: 1 / 60) }
        XCTAssertLessThan(motion.travelled, 75)
        motion.fix(900, speed: 10)
        XCTAssertEqual(motion.travelled, 900)
    }

    func testTurnsTheShortWayRound() {
        XCTAssertEqual(Heading.step(from: 350, to: 10, by: 0.5), 0, accuracy: 0.001)
        XCTAssertEqual(Heading.step(from: 10, to: 350, by: 1), 350, accuracy: 0.001)
    }

    func testDaylightInTelAviv() {
        let place = Coordinate(latitude: 32.07, longitude: 34.77)
        let noon = Date(timeIntervalSince1970: 1_798_192_800) // 25.12.2026, 12:00 in Israel
        XCTAssertTrue(Daylight.isDay(at: place, on: noon))
        XCTAssertFalse(Daylight.isDay(at: place, on: noon.addingTimeInterval(10 * 3_600)))
        XCTAssertFalse(Daylight.isDay(at: place, on: noon.addingTimeInterval(6 * 3_600)))
        XCTAssertTrue(Daylight.isDay(at: place, on: noon.addingTimeInterval(4 * 3_600)))
    }
}
