import AVFoundation
import Observation
import ParkingCore

/// Notices when the phone loses the car's Bluetooth or CarPlay, which means that it was parked.
/// Works while the app is open, and during a drive also with the screen locked.
@Observable
@MainActor
final class CarMonitor {
    private static let storageKey = "carConnection"
    private(set) var connection = CarConnection()
    var isOn: Bool {
        didSet { UserDefaults.standard.set(isOn, forKey: "savesParkingByItself") }
    }
    @ObservationIgnored var parked: () -> Void = {}

    init() {
        isOn = UserDefaults.standard.object(forKey: "savesParkingByItself") as? Bool ?? true
        if let data = UserDefaults.standard.data(forKey: CarMonitor.storageKey) {
            connection = (try? JSONDecoder().decode(CarConnection.self, from: data)) ?? CarConnection()
        }
        NotificationCenter.default.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil,
                                               queue: .main) { [weak self] note in
            let reason = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
            let before = note.userInfo?[AVAudioSessionRouteChangePreviousRouteKey] as? AVAudioSessionRouteDescription
            guard reason == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue,
                  let lost = before.flatMap(CarMonitor.device) else { return }
            MainActor.assumeIsolated { self?.lost(lost) }
        }
    }

    /// Called with every position during a drive.
    func drove(at speed: Double) {
        guard isOn else { return }
        let learned = connection.drove(at: speed, with: CarMonitor.device(of: AVAudioSession.sharedInstance().currentRoute))
        if learned { save() }
    }

    func forget() {
        connection.forget()
        save()
    }

    private func lost(_ device: CarConnection.Device) {
        if isOn, connection.isParked(afterLosing: device) { parked() }
    }

    private func save() {
        UserDefaults.standard.set(try? JSONEncoder().encode(connection), forKey: CarMonitor.storageKey)
    }

    nonisolated private static func device(of route: AVAudioSessionRouteDescription) -> CarConnection.Device? {
        for output in route.outputs {
            switch output.portType {
            case .carAudio: return .init(name: output.portName, isCertainlyCar: true)
            case .bluetoothA2DP, .bluetoothHFP, .bluetoothLE: return .init(name: output.portName, isCertainlyCar: false)
            default: continue
            }
        }
        return nil
    }
}
