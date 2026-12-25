import Foundation

/// Turns one position a second into smooth movement for every frame on the screen.
public struct DriveMotion: Sendable {
    /// Metres along the route.
    public private(set) var travelled: Double
    private var target: Double
    private var speed: Double
    private var sinceFix = 0.0

    public init(at travelled: Double = 0) {
        self.travelled = travelled
        target = travelled
        speed = 0
    }

    /// A new position from GPS.
    public mutating func fix(_ position: Double, speed: Double) {
        target = position
        self.speed = max(0, speed)
        sinceFix = 0
        // After a tunnel or a new route it is better to be right than smooth.
        if abs(position - travelled) > 80 { travelled = position }
    }

    /// Moves on by one frame. The car never drives backwards.
    public mutating func advance(by seconds: Double) {
        sinceFix += seconds
        // Without news for a while, wait where the car should be by now.
        let expected = target + speed * min(sinceFix, 2)
        let pull = (expected - travelled) * 1.8
        let pace = sinceFix < 2 ? speed : 0
        travelled += min(max(0, pace + pull), speed * 1.8 + 12) * seconds
    }
}

public enum Heading {
    /// Moves from one direction towards another the short way round. `share` 1 goes all the way.
    public static func step(from start: Double, to end: Double, by share: Double) -> Double {
        var change = (end - start).truncatingRemainder(dividingBy: 360)
        if change > 180 { change -= 360 }
        if change < -180 { change += 360 }
        let result = (start + change * min(1, max(0, share))).truncatingRemainder(dividingBy: 360)
        return result < 0 ? result + 360 : result
    }
}
