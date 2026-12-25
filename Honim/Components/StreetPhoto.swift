import MapKit
import ParkingCore
import SwiftUI

/// A real street picture from Apple's Look Around. Shows nothing where Apple has none.
struct StreetPhoto: View {
    let coordinate: Coordinate
    /// Loads only for the card in the middle, to keep swiping smooth.
    var isWanted = true
    @State private var picture: UIImage?

    var body: some View {
        ZStack {
            if let picture {
                Image(uiImage: picture).resizable().scaledToFill()
                    .frame(width: 60, height: 60)
                    .clipShape(Plate(14))
                    .transition(.opacity.combined(with: .scale(scale: 0.9)))
            }
        }
        .accessibilityHidden(true)
        .task(id: isWanted) { if isWanted, picture == nil { await load() } }
    }

    private func load() async {
        guard let scene = try? await MKLookAroundSceneRequest(coordinate: coordinate.clCoordinate).scene
        else { return }
        let options = MKLookAroundSnapshotter.Options()
        options.size = CGSize(width: 184, height: 184)
        guard let snapshot = try? await MKLookAroundSnapshotter(scene: scene, options: options).snapshot,
              !Task.isCancelled else { return }
        withAnimation(Motion.fade) { picture = snapshot.image }
    }
}
