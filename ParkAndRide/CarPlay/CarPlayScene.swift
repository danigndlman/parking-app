import CarPlay
import MapKit
import ParkingCore

/// The nearest places on the car's own screen. Off until Apple grants the app its CarPlay
/// permission: nothing starts this scene while `Info.plist` does not name it. See docs/CARPLAY.md.
///
/// Apple lets parking apps show places, not their own driving map, so the drive opens in Apple Maps.
@MainActor
final class CarPlayScene: UIResponder, CPTemplateApplicationSceneDelegate, CPPointOfInterestTemplateDelegate {
    /// CarPlay shows no more than this.
    private static let limit = 12
    private let model = AppModel.shared
    private weak var scene: CPTemplateApplicationScene?
    private var template: CPPointOfInterestTemplate?
    private var updates: Task<Void, Never>?

    func templateApplicationScene(_ scene: CPTemplateApplicationScene, didConnect controller: CPInterfaceController) {
        self.scene = scene
        let template = CPPointOfInterestTemplate(title: model.localizer(.intentFind), pointsOfInterest: [], selectedIndex: NSNotFound)
        template.pointOfInterestDelegate = self
        self.template = template
        controller.setRootTemplate(template, animated: false, completion: nil)
        model.location.requestPermission()
        model.locationChanged()
        updates = Task { [weak self] in
            var shown: [String] = []
            while !Task.isCancelled {
                guard let self else { return }
                let spots = Array(self.model.ranked.prefix(CarPlayScene.limit))
                let now = spots.map { $0.id + self.model.status(of: $0) }
                // Only when something changed, so that the driver's choice stays.
                if now != shown {
                    template.setPointsOfInterest(spots.map(self.point), selectedIndex: NSNotFound)
                    shown = now
                }
                try? await Task.sleep(for: .seconds(3))
            }
        }
    }

    func templateApplicationScene(_ scene: CPTemplateApplicationScene, didDisconnectInterfaceController controller: CPInterfaceController) {
        updates?.cancel()
        template = nil
    }

    /// The list stays the nearest places, so that nothing jumps while driving.
    func pointOfInterestTemplate(_ template: CPPointOfInterestTemplate, didChangeMapRegion region: MKCoordinateRegion) {}

    private func point(_ spot: ParkingSpot) -> CPPointOfInterest {
        let t = model.localizer
        let item = MKMapItem(placemark: MKPlacemark(coordinate: spot.coordinate.clCoordinate))
        item.name = spot.name
        let point = CPPointOfInterest(location: item, title: spot.name, subtitle: model.status(of: spot),
                                      summary: model.distance(to: spot).map { t.distance($0) },
                                      detailTitle: spot.name, detailSubtitle: model.status(of: spot),
                                      detailSummary: model.source(of: spot), pinImage: nil)
        point.primaryButton = CPTextButton(title: t(.homeNavigate), textStyle: .confirm) { [weak self] _ in
            let place = spot.coordinate
            guard let url = URL(string: "maps://?daddr=\(place.latitude),\(place.longitude)&dirflg=d") else { return }
            self?.scene?.open(url, options: nil, completionHandler: nil)
        }
        return point
    }
}
