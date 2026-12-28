import { Coordinate, distance } from './geo';

/** How full a place is: green, orange and red. Always from a source, never a guess. */
export type Level = 'open' | 'few' | 'full';
export type Source = 'city' | 'driver' | 'example';
export type Reading = { level: Level; at: number; source: Source };

const minute = 60_000;
export const reportLifetime = 10 * minute;
export const cityLifetime = 30 * minute;

/** Too old says nothing about now. A time still to come means that a clock is wrong. */
export function isCurrent(reading: Reading, now: number): boolean {
  const age = now - reading.at;
  return age > -5 * minute && age < (reading.source === 'city' ? cityLifetime : reportLifetime);
}

export type Structure = 'plain' | 'underground' | 'multiStorey' | 'parkAndRide';
export type Facts = { address?: string; spaces?: number; isPaid?: boolean; structure: Structure; disabledSpaces?: number };

export type Spot = {
  id: string;
  /** The street, or the car park. */
  name: string;
  /** The street in the other language: a report can come from a phone that uses it. */
  otherName?: string;
  at: Coordinate;
  kind: 'leaving' | 'reported' | 'allowed' | 'unverified' | 'carPark';
  isPaid?: boolean;
  zone?: string;
  facts?: Facts;
  /** Missing when nobody knows how full it is. */
  reading?: Reading;
};

export const isCarPark = (spot: Spot) => spot.kind === 'carPark';
export const hasRoom = (spot: Spot) => spot.reading?.level === 'open' || spot.reading?.level === 'few';

/** The same place without a level that has become too old. */
export function current(spot: Spot, now: number): Spot {
  if (!spot.reading || isCurrent(spot.reading, now)) return spot;
  return { ...spot, reading: undefined, kind: spot.kind === 'leaving' ? 'reported' : spot.kind };
}

// Reports

export type Report = {
  id: string;
  kind: Level | 'leaving';
  at: Coordinate;
  street: string;
  time: number;
  isMine: boolean;
};

/** One space that opens up is only a few. */
export const readingOf = (report: Report): Reading =>
  ({ level: report.kind === 'leaving' ? 'few' : report.kind, at: report.time, source: 'driver' });

const sameSpace = 10;
const reach = 300;

/** Adds a report, and drops old ones and earlier ones about the same space. */
export function addReport(board: Report[], report: Report): Report[] {
  const isSame = (other: Report) => other.id === report.id || distance(other.at, report.at) < sameSpace;
  // Reports of other drivers can arrive late.
  if (!report.isMine && board.some(other => isSame(other) && other.time > report.time)) return board;
  return [...board.filter(other => report.time - other.time < reportLifetime && !isSame(other)), report];
}

const names = (spot: Spot) => [spot.name, spot.otherName].filter(Boolean) as string[];
const latest = (reports: Report[]) => reports.reduce<Report | undefined>((a, b) => (a && a.time >= b.time ? a : b), undefined);

/** A street goes on, but a car park is in one place, and many of them share a name. */
const reachOf = (spot: Spot) => (isCarPark(spot) ? 30 : reach);

/** How full a street is near `places`, by the newest report. */
export function readingOn(board: Report[], street: string[], places: Coordinate[], now: number, within = reach): Reading | undefined {
  const found = latest(board.filter(report => report.kind !== 'leaving' && isCurrent(readingOf(report), now)
    && street.includes(report.street) && places.some(place => distance(place, report.at) <= within)));
  return found && readingOf(found);
}

/** The streets and car parks with what drivers say about them, and the places only drivers know. */
export function withReports(places: Spot[], board: Report[], centre: Coordinate, radius: number, now: number): Spot[] {
  const known = places.map(spot => {
    const reading = readingOn(board, names(spot), [spot.at], now, reachOf(spot));
    return reading && !(spot.reading && spot.reading.at > reading.at) ? { ...spot, reading } : spot;
  });
  const extra = board.filter(report => {
    if (!isCurrent(readingOf(report), now) || distance(report.at, centre) > radius) return false;
    // The driver is not sent to the space they are leaving.
    if (report.kind === 'leaving') return !report.isMine;
    return !places.some(spot => names(spot).includes(report.street) && distance(spot.at, report.at) <= reachOf(spot))
      && !board.some(other => other.kind !== 'leaving' && other.street === report.street && other.time > report.time
        && distance(other.at, report.at) <= reach);
  });
  return [...extra.map((report): Spot => ({
    id: report.id, name: report.street, at: report.at,
    kind: report.kind === 'leaving' ? 'leaving' : 'reported', reading: readingOf(report),
  })), ...known];
}

// Shared reports. Other phones write these, so nothing in them is taken for granted.

export type SharedReport = { id: string; latitude: number; longitude: number; street: string; kind: string; reported_at: string };

const cellSize = 0.02;
const cellIndex = (degrees: number) => Math.floor(degrees / cellSize);

/** Squares of about 2 km: a phone asks for the ones around it, never for an exact place. */
export function cellsAround(place: Coordinate): string[] {
  const row = cellIndex(place.latitude), column = cellIndex(place.longitude);
  return [-1, 0, 1].flatMap(up => [-1, 0, 1].map(right => `${row + up}:${column + right}`));
}

export function readShared(raw: SharedReport, now: number): Report | undefined {
  const { latitude, longitude, street, kind } = raw;
  const time = Date.parse(raw.reported_at);
  if (kind !== 'leaving' && kind !== 'open' && kind !== 'few' && kind !== 'full') return;
  if (typeof raw.id !== 'string' || typeof street !== 'string') return;
  if (!Number.isFinite(latitude) || !Number.isFinite(longitude) || Math.abs(latitude) > 90 || Math.abs(longitude) > 180) return;
  // Control characters and signs that turn the direction of the text.
  if (!street.trim() || street.length > 80 || /[\p{Cc}\p{Cf}\p{Zl}\p{Zp}]/u.test(street)) return;
  if (!Number.isFinite(time) || time - now > minute) return;
  const report: Report = { id: raw.id, kind, at: { latitude, longitude }, street, time: Math.min(time, now), isMine: false };
  return isCurrent(readingOf(report), now) ? report : undefined;
}

// Order

export const takenLifetime = 20 * minute;
/** Places where the driver found no room, and when. */
export type Taken = Record<string, number>;
export const isTaken = (taken: Taken, id: string, now: number) => id in taken && now - taken[id] < takenLifetime;

function rankOf(spot: Spot): number {
  if (hasRoom(spot)) return 0;
  if (spot.reading?.level === 'full') return 3;
  return spot.kind === 'unverified' ? 2 : 1;
}

/** Known room first, then places nobody knows about, then full ones; nearest first in each group. */
export function rank(spots: Spot[], from: Coordinate, taken: Taken, now: number,
                     order: 'distance' | 'driveTime' = 'distance', times: Record<string, number> = {}): Spot[] {
  return spots.map(spot => ({
    spot,
    taken: isTaken(taken, spot.id, now),
    group: rankOf(spot),
    // A few spaces may be gone on arrival, so a place with plenty may be a little further away.
    far: distance(spot.at, from) + (spot.reading?.level === 'few' && spot.kind !== 'leaving' ? 200 : 0),
    time: times[spot.id] ?? Infinity,
  })).sort((a, b) => Number(a.taken) - Number(b.taken) || a.group - b.group
    || (order === 'driveTime' && a.time !== b.time ? a.time - b.time : 0)
    || a.far - b.far || (a.spot.id < b.spot.id ? -1 : 1)).map(entry => entry.spot);
}

/** The best place that is not full or marked as taken. */
export const nextSpot = (spots: Spot[], from: Coordinate, taken: Taken, now: number) =>
  rank(spots, from, taken, now).find(spot => spot.reading?.level !== 'full' && !isTaken(taken, spot.id, now));

/** The first places that are far enough apart for their pins not to cover each other. */
export function spread(spots: Spot[], first: Spot | undefined, gap: number, limit: number): Spot[] {
  const chosen = first ? [first] : [];
  for (const spot of spots) {
    if (chosen.length >= limit) break;
    if (chosen.every(other => other.id !== spot.id && distance(other.at, spot.at) >= gap)) chosen.push(spot);
  }
  return chosen;
}
