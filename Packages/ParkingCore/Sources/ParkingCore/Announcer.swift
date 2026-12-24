import Foundation

public struct Announcement: Equatable, Sendable {
    public enum Timing: Equatable, Sendable {
        case ahead(metres: Double)
        case now
    }
    public let timing: Timing
    public let instruction: String
}

/// Decides when a turn is read aloud: once well ahead, and once just before it.
public struct Announcer: Sendable {
    private var maneuver: Int?
    private var saidAhead = false
    private var saidNow = false

    public init() {}

    public mutating func update(progress: RouteProgress, maneuvers: [Maneuver],
                                speed: Double) -> Announcement? {
        guard let index = progress.nextManeuverIndex, maneuvers.indices.contains(index) else {
            return nil
        }
        if index != maneuver {
            maneuver = index
            saidAhead = false
            saidNow = false
        }
        let distance = progress.distanceToManeuver
        // About six seconds of warning, and never less than 40 m.
        let nowDistance = max(40, speed * 6)
        let aheadDistance = max(300, speed * 25)
        let text = maneuvers[index].instruction

        if distance <= nowDistance, !saidNow {
            saidNow = true
            saidAhead = true
            return Announcement(timing: .now, instruction: text)
        }
        if distance <= aheadDistance, distance > nowDistance * 1.5, !saidAhead {
            saidAhead = true
            return Announcement(timing: .ahead(metres: distance), instruction: text)
        }
        return nil
    }
}
