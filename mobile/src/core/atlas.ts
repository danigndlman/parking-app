import { between, Coordinate, distance } from './geo';
import { Facts, Spot, Structure } from './parking';

type AtlasFile = { names: string[]; english: string[]; lots: number[]; streets: number[] };
type StretchFile = { name: string; english?: string; paid?: boolean; zone?: string; path: number[] };
export type Stretch = { name: string; english?: string; isPaid?: boolean; zone?: string; path: Coordinate[] };

const unit = 100_000;
const structures: Structure[] = ['plain', 'underground', 'multiStorey', 'parkAndRide'];
const point = (latitude: number, longitude: number) => ({ latitude: latitude / unit, longitude: longitude / unit });

/** Every known car park and street in Israel, from open data. It never says how full a place is. */
export class Atlas {
  constructor(private file: AtlasFile) {}

  private name(key: number, english: boolean): string | undefined {
    return (english && this.file.english[key]) || this.file.names[key] || undefined;
  }

  /** The rows go from south to north, so only a narrow band has to be measured. */
  private near(table: number[], width: number, centre: Coordinate, radius: number) {
    const span = Math.floor((radius / 111_000) * unit) + 1;
    const middle = Math.trunc(centre.latitude * unit);
    let low = 0, high = table.length / width;
    while (low < high) {
      const half = (low + high) >> 1;
      if (table[half * width] < middle - span) low = half + 1; else high = half;
    }
    const found: { row: number; at: Coordinate; far: number }[] = [];
    for (let row = low * width; row < table.length && table[row] <= middle + span; row += width) {
      const at = point(table[row], table[row + 1]);
      if (Math.abs(at.longitude - centre.longitude) > 0.2) continue;
      const far = distance(at, centre);
      if (far <= radius) found.push({ row, at, far });
    }
    return found.sort((a, b) => a.far - b.far);
  }

  carParks(centre: Coordinate, radius: number, limit: number, english: boolean, unnamed: (street?: string) => string): Spot[] {
    const { lots } = this.file;
    return this.near(lots, 8, centre, radius).slice(0, limit).map(({ row, at }) => {
      const street = this.name(lots[row + 3], english);
      const facts: Facts = {
        address: street,
        spaces: lots[row + 4] > 0 ? lots[row + 4] : undefined,
        isPaid: [undefined, false, true][lots[row + 5]],
        structure: structures[lots[row + 6]] ?? 'plain',
        disabledSpaces: lots[row + 7] === 0 ? undefined : Math.max(0, lots[row + 7]),
      };
      return { id: `atlas|${lots[row]}|${lots[row + 1]}`, name: this.name(lots[row + 2], english) ?? unnamed(street), at, kind: 'carPark', facts };
    });
  }

  /** Streets nearby, each at its nearest point. Whether parking is allowed there is not known. */
  streets(centre: Coordinate, radius: number, atLeast: number, limit: number, english: boolean): Spot[] {
    const seen = new Set<number>();
    const result: Spot[] = [];
    for (const { row, at, far } of this.near(this.file.streets, 3, centre, radius)) {
      if (result.length >= limit) break;
      const key = this.file.streets[row + 2];
      if (far < atLeast || seen.has(key)) continue;
      seen.add(key);
      const name = this.name(key, english);
      if (name) result.push({ id: `street|${this.file.names[key]}`, name, otherName: this.name(key, !english), at, kind: 'unverified' });
    }
    return result;
  }

  private inEnglish?: Map<string, string>;
  /** The English name of a street, for directions that come with Hebrew names. */
  englishOf(name: string): string | undefined {
    this.inEnglish ??= new Map(this.file.names.flatMap((hebrew, key) => (this.file.english[key] ? [[hebrew, this.file.english[key]]] : [])));
    return this.inEnglish.get(name);
  }
}

/** The point of a line nearest to `centre` that is at least `atLeast` metres away. */
export function closest(path: Coordinate[], centre: Coordinate, atLeast = 0) {
  let best: { at: Coordinate; far: number } | undefined;
  for (let i = 1; i < path.length; i++) {
    const pieces = Math.max(1, Math.floor(distance(path[i - 1], path[i]) / 10));
    for (let piece = 0; piece <= pieces; piece++) {
      const at = between(path[i - 1], path[i], piece / pieces);
      const far = distance(at, centre);
      if (far >= atLeast && far < (best?.far ?? Infinity)) best = { at, far };
    }
  }
  return best;
}

/** Every known stretch where parking is allowed, from OpenStreetMap. */
export class StreetMap {
  private stretches: Stretch[];

  constructor(file: StretchFile[]) {
    this.stretches = file.map(({ name, english, paid, zone, path }) => {
      const points: Coordinate[] = [];
      for (let i = 0; i + 1 < path.length; i += 2) points.push(point(path[i], path[i + 1]));
      return { name, english, isPaid: paid, zone, path: points };
    });
  }

  near(centre: Coordinate, radius: number): Stretch[] {
    const span = radius / 111_000, narrow = Math.cos((centre.latitude * Math.PI) / 180);
    return this.stretches.filter(stretch => stretch.path.some(place =>
      Math.abs(place.latitude - centre.latitude) <= span && Math.abs(place.longitude - centre.longitude) * narrow <= span
      && distance(place, centre) <= radius));
  }

  /** One place for each street, at its nearest point; nearest street first. */
  spots(centre: Coordinate, radius: number, atLeast: number, limit: number, english: boolean): Spot[] {
    const nearest = new Map<string, { stretch: Stretch; at: Coordinate; far: number }>();
    for (const stretch of this.near(centre, radius)) {
      const found = closest(stretch.path, centre, atLeast);
      if (found && found.far <= radius && found.far < (nearest.get(stretch.name)?.far ?? Infinity)) nearest.set(stretch.name, { stretch, ...found });
    }
    return [...nearest.values()].sort((a, b) => a.far - b.far).slice(0, limit).map(({ stretch, at }) => ({
      id: `street|${stretch.name}`,
      name: (english && stretch.english) || stretch.name,
      otherName: english ? stretch.name : stretch.english,
      at, kind: 'allowed', isPaid: stretch.isPaid, zone: stretch.zone,
    }));
  }

  /** The street a driver stands on. */
  streetAt(place: Coordinate, radius = 35): Stretch | undefined {
    let best: { stretch: Stretch; far: number } | undefined;
    // Points of one stretch can be far apart, so look wider before measuring.
    for (const stretch of this.near(place, 400)) {
      const found = closest(stretch.path, place);
      if (found && found.far <= radius && found.far < (best?.far ?? Infinity)) best = { stretch, far: found.far };
    }
    return best?.stretch;
  }
}
