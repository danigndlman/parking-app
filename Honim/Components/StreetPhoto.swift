import MapKit
import ParkingCore
import SwiftUI

/// A real street picture from Apple's Look Around. Shows nothing where Apple has none.
struct StreetPhoto: View {
    let coordinate: Coordinate
    @State private var picture: UIImage?

    var body: some View {
        ZStack {
            if let picture {
                Image(uiImage: picture).resizable().scaledToFill()
                    .frame(width: 84, height: 84)
                    .clipShape(RoundedRectangle(cornerRadius: 20))
                    .transition(.opacity.combined(with: .scale(scale: 0.9)))
            }
        }
        .accessibilityHidden(true)
        .task(id: coordinate) { await load() }
    }

    private func load() async {
        picture = nil
        guard let scene = try? await MKLookAroundSceneRequest(coordinate: coordinate.clCoordinate).scene
        else { return }
        let options = MKLookAroundSnapshotter.Options()
        options.size = CGSize(width: 184, height: 184)
        guard let snapshot = try? await MKLookAroundSnapshotter(scene: scene, options: options).snapshot,
              !Task.isCancelled else { return }
        withAnimation(.easeOut(duration: 0.3)) { picture = snapshot.image }
    }
}
