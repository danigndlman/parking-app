import Foundation

/// Learns which Bluetooth device is the driver's car, and notices when the car is switched off.
/// Headphones use Bluetooth too, so a device only counts as the car after driving with it.
public struct CarConnection: Codable, Equatable, Sendable {
    /// What the phone plays sound through.
    public struct Device: Codable, Hashable, Sendable {
        public let name: String
        /// CarPlay, or a connection that says it is a car.
        public let isCertainlyCar: Bool

        public init(name: String, isCertainlyCar: Bool) {
            self.name = name
            self.isCertainlyCar = isCertainlyCar
        }
    }

    /// 25 km/h: nobody runs that fast with headphones.
    static let drivingSpeed = 7.0
    static let drivingTime: TimeInterval = 60

    public private(set) var carName: String?
    private var candidate: String?
    private var drivingSince: Date?

    public init() {}

    /// Called with every position while driving with the app. True when a car was learned.
    @discardableResult
    public mutating func drove(at speed: Double, with device: Device?, on date: Date = Date()) -> Bool {
        guard let device, speed >= CarConnection.drivingSpeed else {
            // A red light does not start the minute again, but another device does.
            if device?.name != candidate { (candidate, drivingSince) = (nil, nil) }
            return false
        }
        if candidate != device.name { (candidate, drivingSince) = (device.name, date) }
        guard carName != device.name, let since = drivingSince,
              device.isCertainlyCar || date.timeIntervalSince(since) >= CarConnection.drivingTime else { return false }
        carName = device.name
        return true
    }

    /// Whether losing this device means that the car has been parked.
    public func isParked(afterLosing device: Device) -> Bool {
        device.isCertainlyCar || (carName != nil && device.name == carName)
    }

    public mutating func forget() { self = CarConnection() }
}
