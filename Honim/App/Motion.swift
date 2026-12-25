import ParkingCore
import SwiftUI

/// All movement in the app goes through here, so that it has one character.
enum Motion {
    /// Recordings run in slow motion and are sped up afterwards, because a simulator cannot
    /// draw every frame in time. Always 1 in the App Store build.
    static let slowness: Double = {
        #if DEBUG
        return max(1, UserDefaults.standard.double(forKey: "demoSlow"))
        #else
        return 1
        #endif
    }()

    static func time(_ seconds: Double) -> Double { seconds * slowness }

    /// Things that move to a new place.
    static var move: Animation { .smooth(duration: time(0.42)) }
    /// Things that appear, with a little weight.
    static var land: Animation { .spring(duration: time(0.5), bounce: 0.28) }
    static var fade: Animation { .easeOut(duration: time(0.3)) }
}

/// The map is bright by day and dark by night, by the sun and not by the phone's setting.
@MainActor
enum MapLight {
    static func isNight(at place: Coordinate?) -> Bool {
        #if DEBUG
        if let forced = UserDefaults.standard.string(forKey: "mapLight") { return forced == "night" }
        #endif
        return !Daylight.isDay(at: place ?? Coordinate(latitude: 32.07, longitude: 34.77))
    }
}
