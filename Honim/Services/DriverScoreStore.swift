import Foundation
import Observation
import ParkingCore

/// Points and badges for reporting. They appear only when reports reach other drivers,
/// because until then a report helps nobody else.
@Observable
@MainActor
final class DriverScoreStore {
    private static let storageKey = "driverScore"
    private(set) var score = DriverScore()

    static var isOn: Bool { ReportSharing.isOn || Community.isDemo }

    init() {
        if let data = UserDefaults.standard.data(forKey: DriverScoreStore.storageKey) {
            score = (try? JSONDecoder().decode(DriverScore.self, from: data)) ?? DriverScore()
        }
    }

    func count(_ report: ParkingReport) -> Int {
        let earned = score.count(report)
        if earned > 0 { UserDefaults.standard.set(try? JSONEncoder().encode(score), forKey: DriverScoreStore.storageKey) }
        return earned
    }
}

/// `-demoCommunity YES` (debug builds only) shows what needs shared reports, for the screen tests.
enum Community {
    static var isDemo: Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: "demoCommunity")
        #else
        false
        #endif
    }
}
