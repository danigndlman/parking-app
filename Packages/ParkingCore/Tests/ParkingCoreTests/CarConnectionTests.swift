import XCTest
@testable import ParkingCore

final class CarConnectionTests: XCTestCase {
    private let car = CarConnection.Device(name: "MAZDA", isCertainlyCar: false)
    private let headphones = CarConnection.Device(name: "AirPods", isCertainlyCar: false)
    private let start = Date(timeIntervalSince1970: 1_798_204_000)

    private func drive(_ connection: inout CarConnection, with device: CarConnection.Device, seconds: Int, speed: Double = 12) {
        for second in 0...seconds { connection.drove(at: speed, with: device, on: start.addingTimeInterval(Double(second))) }
    }

    func testHeadphonesAreNotACar() {
        var connection = CarConnection()
        drive(&connection, with: headphones, seconds: 300, speed: 1.5)
        XCTAssertFalse(connection.isParked(afterLosing: headphones))
    }

    func testLearnsTheCarAfterAMinuteOfDriving() {
        var connection = CarConnection()
        drive(&connection, with: car, seconds: 30)
        XCTAssertFalse(connection.isParked(afterLosing: car))
        drive(&connection, with: car, seconds: 60)
        XCTAssertTrue(connection.isParked(afterLosing: car))
        XCTAssertFalse(connection.isParked(afterLosing: headphones))
    }

    func testStandingAtALightDoesNotStartAgain() {
        var connection = CarConnection()
        drive(&connection, with: car, seconds: 40)
        connection.drove(at: 0, with: car, on: start.addingTimeInterval(50))
        XCTAssertTrue(connection.drove(at: 12, with: car, on: start.addingTimeInterval(61)))
    }

    func testCarPlayIsAlwaysACar() {
        XCTAssertTrue(CarConnection().isParked(afterLosing: .init(name: "CarPlay", isCertainlyCar: true)))
    }
}
