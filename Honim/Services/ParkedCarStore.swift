import Foundation
import Observation
import ParkingCore
import UserNotifications

/// The saved parking spot and its reminder. Stored only on the phone.
@Observable
@MainActor
final class ParkedCarStore {
    private static let storageKey = "parkedCar"
    private static let notificationID = "parkingReminder"

    private(set) var car: ParkedCar?
    private(set) var remindersDenied = false

    init() {
        if let data = UserDefaults.standard.data(forKey: ParkedCarStore.storageKey) {
            car = try? JSONDecoder().decode(ParkedCar.self, from: data)
        }
    }

    func park(at coordinate: Coordinate, placeName: String?) {
        removeNotification()
        car = ParkedCar(coordinate: coordinate, placeName: placeName)
        save()
    }

    func setNote(_ note: String) {
        guard car != nil, car?.note != note else { return }
        car?.note = note
        save()
    }

    func clear() {
        removeNotification()
        car = nil
        save()
    }

    func setReminder(after interval: TimeInterval?, title: String, body: String) async {
        removeNotification()
        car?.reminderAt = nil
        save()
        guard let interval, let parked = car else { return }

        let centre = UNUserNotificationCenter.current()
        let allowed = (try? await centre.requestAuthorization(options: [.alert, .sound])) ?? false
        remindersDenied = !allowed
        // The car may have been cleared while the permission question was open.
        guard allowed, car?.parkedAt == parked.parkedAt else { return }

        let content = UNMutableNotificationContent()
        content.title = title
        content.body = [body, parked.placeName].compactMap { $0 }.joined(separator: "\n")
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        let request = UNNotificationRequest(identifier: ParkedCarStore.notificationID,
                                            content: content, trigger: trigger)
        do {
            try await centre.add(request)
            car?.reminderAt = Date().addingTimeInterval(interval)
            save()
        } catch {
            car?.reminderAt = nil
            save()
        }
    }

    private func removeNotification() {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [ParkedCarStore.notificationID])
    }

    private func save() {
        let data = car.flatMap { try? JSONEncoder().encode($0) }
        UserDefaults.standard.set(data, forKey: ParkedCarStore.storageKey)
    }
}
