import Foundation
import Observation
import ParkingCore
import UIKit
import UserNotifications

/// The saved parking spot and its reminder. Stored only on the phone.
@Observable
@MainActor
final class ParkedCarStore {
    private static let storageKey = "parkedCar"
    private static let notificationID = "parkingReminder"

    private(set) var car: ParkedCar?
    /// The floor, the pillar or the street, as the driver saw it.
    private(set) var photo: UIImage?
    private(set) var remindersDenied = false
    @ObservationIgnored var changed: () -> Void = {}
    private static let photoFile = URL.applicationSupportDirectory.appending(path: "parkedCar.jpg")

    init() {
        photo = (try? Data(contentsOf: ParkedCarStore.photoFile)).flatMap(UIImage.init(data:))
        if let data = UserDefaults.standard.data(forKey: ParkedCarStore.storageKey) {
            car = try? JSONDecoder().decode(ParkedCar.self, from: data)
        }
    }

    func setPhoto(_ image: UIImage?) {
        // A picture can take a while to load, and the car may have been cleared meanwhile.
        guard image == nil || car != nil else { return }
        // A phone's picture is far larger than any screen.
        let small = image.flatMap { image -> UIImage? in
            let scale = min(1, 1_600 / max(image.size.width, image.size.height))
            return image.preparingThumbnail(of: CGSize(width: image.size.width * scale, height: image.size.height * scale))
        }
        photo = small
        if let data = small?.jpegData(compressionQuality: 0.8) {
            try? FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
            try? data.write(to: ParkedCarStore.photoFile, options: .atomic)
        } else {
            try? FileManager.default.removeItem(at: ParkedCarStore.photoFile)
        }
    }

    /// Tells the driver that the place was saved. Quietly, and without asking for permission first.
    func notifySaved(_ title: String, _ body: String) {
        Task {
            let centre = UNUserNotificationCenter.current()
            guard (try? await centre.requestAuthorization(options: [.alert, .sound, .provisional])) == true else { return }
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            try? await centre.add(UNNotificationRequest(identifier: "parkingSaved", content: content, trigger: nil))
        }
    }

    func park(at coordinate: Coordinate, placeName: String?) {
        removeNotification()
        setPhoto(nil)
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
        setPhoto(nil)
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
        changed()
    }
}
