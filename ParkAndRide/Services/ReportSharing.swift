import CloudKit
import ParkingCore

/// Shares reports between all phones through the public database of the app's iCloud container.
/// It is off until the container's name is in `ReportContainer` in Info.plist, because asking
/// for a container that the app has no right to use stops the app. See docs/SHARING.md.
actor ReportSharing {
    static let shared = ReportSharing()

    nonisolated static let isOn = container != nil
    private nonisolated static var container: String? {
        let name = Bundle.main.object(forInfoDictionaryKey: "ReportContainer") as? String ?? ""
        return name.isEmpty ? nil : name
    }

    private static let type = "Report"
    private lazy var database = ReportSharing.container.map { CKContainer(identifier: $0).publicCloudDatabase }
    private var lastFetch: (cells: [String], date: Date)?

    /// Needs a driver who is signed in to iCloud. Returns false when the report could not be sent.
    @discardableResult
    func send(_ report: ParkingReport) async -> Bool {
        guard let database, !report.isExample else { return false }
        let shared = SharedReport(report)
        let record = CKRecord(recordType: ReportSharing.type, recordID: CKRecord.ID(recordName: shared.id))
        record["cell"] = shared.cell
        record["latitude"] = shared.latitude
        record["longitude"] = shared.longitude
        record["street"] = shared.street
        record["kind"] = shared.kind
        record["reportedAt"] = shared.reportedAt
        do {
            _ = try await database.save(record)
            return true
        } catch {
            return false
        }
    }

    /// Takes back one's own report, and is also used to clean up when it is too old.
    func delete(_ id: String) async {
        _ = try? await database?.deleteRecord(withID: CKRecord.ID(recordName: id))
    }

    /// The current reports around a place, at most twice a minute for the same area.
    func reports(around place: Coordinate) async -> [ParkingReport] {
        guard let database else { return [] }
        let cells = SharedReport.cells(around: place)
        if let lastFetch, lastFetch.cells == cells, Date().timeIntervalSince(lastFetch.date) < 30 { return [] }
        let oldest = Date().addingTimeInterval(-ParkingReport.lifetime)
        let query = CKQuery(recordType: ReportSharing.type,
                            predicate: NSPredicate(format: "cell IN %@ AND reportedAt > %@", cells, oldest as NSDate))
        query.sortDescriptors = [NSSortDescriptor(key: "reportedAt", ascending: false)]
        guard let answer = try? await database.records(matching: query, resultsLimit: 200) else { return [] }
        lastFetch = (cells, Date())
        return answer.matchResults.compactMap { id, result in
            guard let record = try? result.get(),
                  let latitude = record["latitude"] as? Double, let longitude = record["longitude"] as? Double,
                  let street = record["street"] as? String, let kind = record["kind"] as? String,
                  let date = record["reportedAt"] as? Date else { return nil }
            return SharedReport(id: id.recordName, latitude: latitude, longitude: longitude, street: street,
                                kind: kind, reportedAt: date).report()
        }
    }
}
