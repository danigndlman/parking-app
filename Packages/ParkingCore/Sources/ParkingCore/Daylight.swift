import Foundation

/// Whether the sun is up, so that the map is bright by day and dark by night.
public enum Daylight {
    public static func isDay(at place: Coordinate, on date: Date = Date()) -> Bool {
        let days = date.timeIntervalSince1970 / 86_400 + 2_440_587.5 - 2_451_545
        let radians = Double.pi / 180
        let anomaly = (357.529 + 0.98560028 * days) * radians
        let longitude = (280.459 + 0.98564736 * days + 1.915 * sin(anomaly) + 0.02 * sin(2 * anomaly)) * radians
        let tilt = 23.439 * radians
        let declination = asin(sin(tilt) * sin(longitude))
        let ascension = atan2(cos(tilt) * sin(longitude), cos(longitude))
        let sidereal = (280.46061837 + 360.98564736629 * days + place.longitude) * radians
        let latitude = place.latitude * radians
        let height = asin(sin(latitude) * sin(declination)
            + cos(latitude) * cos(declination) * cos(sidereal - ascension))
        return height > -3 * radians // it is still light just after sunset
    }
}
