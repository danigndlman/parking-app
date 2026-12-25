import MapKit
import ParkingCore
import SwiftUI

/// Blue and white, like the kerb: the streets where parking is allowed.
struct KerbLines: MapContent {
    let stretches: [ParkingStretch]
    var opacity = 0.75

    var body: some MapContent {
        ForEach(stretches, id: \.self) { stretch in
            MapPolyline(coordinates: stretch.path.map(\.clCoordinate))
                .stroke(Color("CurbBlue").opacity(opacity), style: StrokeStyle(lineWidth: 4, dash: [9, 7]))
        }
    }
}

/// The way to the space: one bold line that stays readable among 3D buildings.
struct RouteLine: MapContent {
    let line: [CLLocationCoordinate2D]
    let width: CGFloat

    var body: some MapContent {
        MapPolyline(coordinates: line)
            .stroke(.white, style: StrokeStyle(lineWidth: width * 1.6, lineCap: .round, lineJoin: .round))
            .mapOverlayLevel(level: .aboveLabels)
        MapPolyline(coordinates: line)
            .stroke(Color("CurbBlue"), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            .mapOverlayLevel(level: .aboveLabels)
    }
}
