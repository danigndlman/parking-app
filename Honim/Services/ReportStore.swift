import Foundation
import Observation
import ParkingCore

/// Drivers' reports of open spaces. For now they stay on this phone; sharing them
/// between phones needs a shared database, which will be connected here.
@Observable
@MainActor
final class ReportStore {
    private static let storageKey = "reports"
    private(set) var board = ReportBoard()

    init() {
        if let data = UserDefaults.standard.data(forKey: ReportStore.storageKey) {
            board = (try? JSONDecoder().decode(ReportBoard.self, from: data)) ?? ReportBoard()
        }
    }

    func add(_ report: ParkingReport) {
        board.add(report)
        save()
    }

    func remove(_ id: String) {
        board.remove(id)
        save()
    }

    private func save() {
        UserDefaults.standard.set(try? JSONEncoder().encode(board), forKey: ReportStore.storageKey)
    }

    #if DEBUG
    static var showsExamples: Bool { UserDefaults.standard.bool(forKey: "demoReports") }

    /// Two made-up reports on real streets, for recordings. Started with the launch
    /// argument `-demoReports YES`. They are not part of the App Store build.
    func addExamples(on streets: [ParkingSpot]) {
        guard board.reports.allSatisfy(\.isMine) else { return }
        for (index, minutes) in [(0, 1.0), (3, 4.0)] where streets.indices.contains(index) {
            board.add(ParkingReport(id: "example-\(index)", kind: .leaving,
                                    coordinate: streets[index].coordinate, street: streets[index].name,
                                    reportedAt: Date().addingTimeInterval(-minutes * 60), isMine: false))
        }
    }
    #endif
}
