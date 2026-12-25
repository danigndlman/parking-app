import Foundation
import Observation
import ParkingCore

/// Drivers' reports about parking on the street: this phone's own, and those of other drivers
/// when `ReportSharing` is on.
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
        guard ReportSharing.isOn, report.isMine else { return }
        Task {
            guard await ReportSharing.shared.send(report) else { return }
            try? await Task.sleep(for: .seconds(ParkingReport.lifetime))
            await ReportSharing.shared.delete(report.id)
        }
    }

    func remove(_ id: String) {
        board.remove(id)
        save()
    }

    /// Brings in what other drivers report around here.
    func refresh(around place: Coordinate) async {
        guard ReportSharing.isOn else { return }
        let known = Set(board.reports.map(\.id))
        let new = await ReportSharing.shared.reports(around: place).filter { !known.contains($0.id) }
        guard !new.isEmpty else { return }
        // The oldest first, so that the newest one wins on the same space.
        for report in new.sorted(by: { $0.reportedAt < $1.reportedAt }) { board.add(report) }
        save()
    }

    private func save() {
        UserDefaults.standard.set(try? JSONEncoder().encode(board), forKey: ReportStore.storageKey)
    }

    #if DEBUG
    static var showsExamples: Bool { UserDefaults.standard.bool(forKey: "demoReports") }

    /// Made-up reports on real streets, for recordings. Started with the launch argument
    /// `-demoReports YES`. The screen calls them examples, and they are not in the App Store build.
    func addExamples(on streets: [ParkingSpot]) {
        guard !board.reports.contains(where: \.isExample) else { return }
        let levels: [Int: ParkingLevel] = [0: .full, 3: .full, 5: .full, 7: .full, 10: .few, 13: .few, 16: .open, 19: .open]
        for (index, level) in levels where streets.indices.contains(index) {
            board.add(ParkingReport(id: "example-\(index)", kind: .level(level),
                                    coordinate: streets[index].coordinate, street: streets[index].name,
                                    isMine: false, isExample: true))
        }
    }
    #endif
}
