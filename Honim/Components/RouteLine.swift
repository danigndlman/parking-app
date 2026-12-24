import MapKit
import SwiftUI

/// The way to the car park: one bold line that stays readable among 3D buildings.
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
