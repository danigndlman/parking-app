import MapKit
import ParkingCore
import SwiftUI

/// A stretch of street where parking is allowed, and how full it is when somebody knows.
struct ParkingKerb: Hashable {
    let stretch: ParkingStretch
    let level: ParkingLevel?
}

/// Blue dashes, like the kerb, where nobody knows how full the street is.
/// A solid line in the colour of the level where a driver reported.
struct KerbLines: MapContent {
    let kerbs: [ParkingKerb]
    var opacity = 0.6

    var body: some MapContent {
        ForEach(kerbs, id: \.self) { kerb in
            let line = kerb.stretch.path.map(\.clCoordinate)
            if let level = kerb.level {
                MapPolyline(coordinates: line)
                    .stroke(.white, style: StrokeStyle(lineWidth: 11, lineCap: .round, lineJoin: .round))
                MapPolyline(coordinates: line)
                    .stroke(level.fill, style: StrokeStyle(lineWidth: 7, lineCap: .round, lineJoin: .round))
            } else {
                MapPolyline(coordinates: line)
                    .stroke(Color("CurbBlue").opacity(opacity), style: StrokeStyle(lineWidth: 4, dash: [9, 7]))
            }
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
