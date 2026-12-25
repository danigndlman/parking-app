import ActivityKit

/// The drive as the lock screen and the Dynamic Island show it. The texts arrive ready, in the
/// language of the app.
struct DriveActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// The arrow of the next turn.
        var symbol: String
        var distance: String
        var street: String
        var minutes: String
        var arrival: String
        /// How full the place is: the raw value of a `ParkingLevel`, and its name.
        var level: String?
        var levelName: String
        var fraction: Double
    }

    let spotName: String
    let isRightToLeft: Bool
}
