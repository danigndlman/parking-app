/** A point on Earth. */
export type Coordinate = { latitude: number; longitude: number };

const earthRadius = 6_371_000;
const rad = Math.PI / 180;

/** Great-circle distance in metres. */
export function distance(a: Coordinate, b: Coordinate): number {
  const dLat = (b.latitude - a.latitude) * rad;
  const dLon = (b.longitude - a.longitude) * rad;
  const h = Math.sin(dLat / 2) ** 2
    + Math.cos(a.latitude * rad) * Math.cos(b.latitude * rad) * Math.sin(dLon / 2) ** 2;
  return 2 * earthRadius * Math.asin(Math.min(1, Math.sqrt(h)));
}

/** Initial bearing in degrees, clockwise from north. */
export function bearing(a: Coordinate, b: Coordinate): number {
  const dLon = (b.longitude - a.longitude) * rad;
  const y = Math.sin(dLon) * Math.cos(b.latitude * rad);
  const x = Math.cos(a.latitude * rad) * Math.sin(b.latitude * rad)
    - Math.sin(a.latitude * rad) * Math.cos(b.latitude * rad) * Math.cos(dLon);
  return (Math.atan2(y, x) / rad + 360) % 360;
}

export function between(a: Coordinate, b: Coordinate, share: number): Coordinate {
  return {
    latitude: a.latitude + (b.latitude - a.latitude) * share,
    longitude: a.longitude + (b.longitude - a.longitude) * share,
  };
}

/** The point this many metres away, for distances within a city. */
export function moved(from: Coordinate, metres: number, towards: number): Coordinate {
  const angle = metres / earthRadius / rad;
  return {
    latitude: from.latitude + angle * Math.cos(towards * rad),
    longitude: from.longitude + (angle * Math.sin(towards * rad)) / Math.cos(from.latitude * rad),
  };
}

export const same = (a?: Coordinate | null, b?: Coordinate | null) =>
  !!a && !!b && a.latitude === b.latitude && a.longitude === b.longitude;
