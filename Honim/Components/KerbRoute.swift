import MapKit
import SwiftUI

/// The route, painted like the blue and white kerb of a street with paid parking.
struct KerbRoute: MapContent {
    let line: [CLLocationCoordinate2D]
    let width: CGFloat

    var body: some MapContent {
        MapPolyline(coordinates: line)
            .stroke(Color("CurbBlue"), style: StrokeStyle(lineWidth: width * 1.5, lineCap: .round, lineJoin: .round))
        MapPolyline(coordinates: line)
            .stroke(.white, style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
        MapPolyline(coordinates: line)
            .stroke(Color("CurbBlue"), style: StrokeStyle(lineWidth: width, lineJoin: .round,
                                                         dash: [width * 2.2, width * 2.2]))
    }
}
