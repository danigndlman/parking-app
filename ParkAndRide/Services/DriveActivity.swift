import ActivityKit
import Foundation

/// Keeps the drive on the lock screen and in the Dynamic Island.
@MainActor
final class DriveActivity {
    typealias State = DriveActivityAttributes.ContentState
    private var activity: Activity<DriveActivityAttributes>?
    private var shown: State?
    private var shownAt = Date.distantPast

    init() {
        // One can be left over when the app was closed in the middle of a drive.
        for old in Activity<DriveActivityAttributes>.activities {
            Task { await old.end(nil, dismissalPolicy: .immediate) }
        }
    }

    func show(_ state: State, to spotName: String, isRightToLeft: Bool) {
        let content = ActivityContent(state: state, staleDate: Date().addingTimeInterval(180))
        if let activity, activity.attributes.spotName == spotName {
            // A new turn at once, and small changes now and then, to spare the battery.
            guard state != shown, state.street != shown?.street || state.level != shown?.level
                    || Date().timeIntervalSince(shownAt) > 3 else { return }
            Task { await activity.update(content) }
        } else {
            end()
            guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
            activity = try? Activity.request(
                attributes: DriveActivityAttributes(spotName: spotName, isRightToLeft: isRightToLeft), content: content)
        }
        shown = state
        shownAt = Date()
    }

    func end() {
        guard let activity else { return }
        self.activity = nil
        shown = nil
        Task { await activity.end(nil, dismissalPolicy: .immediate) }
    }
}
