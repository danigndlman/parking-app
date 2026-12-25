import Foundation
import ParkingCore

/// What the app tells the widget on the home screen. It stays on the phone.
struct WidgetSnapshot: Codable {
    static let group = "group.com.danigendelman.parkandride"
    private static let key = "widget"

    var language: String
    var car: ParkedCar?

    static func load() -> WidgetSnapshot? {
        UserDefaults(suiteName: group)?.data(forKey: key).flatMap { try? JSONDecoder().decode(WidgetSnapshot.self, from: $0) }
    }

    func save() {
        UserDefaults(suiteName: WidgetSnapshot.group)?.set(try? JSONEncoder().encode(self), forKey: WidgetSnapshot.key)
    }
}

/// Links that open a part of the app.
enum AppLink: String {
    case find, car
    static let scheme = "parkandride"
    var url: URL { URL(string: "\(AppLink.scheme)://\(rawValue)")! }

    init?(_ url: URL) {
        guard url.scheme == AppLink.scheme, let link = url.host().flatMap(AppLink.init(rawValue:)) else { return nil }
        self = link
    }
}
