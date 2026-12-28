import { bearing, between, Coordinate, distance } from './geo';

export type Turn = 'straight' | 'slightLeft' | 'slightRight' | 'left' | 'right' | 'uTurn' | 'roundabout' | 'arrive';
export type Maneuver = { text: string; street?: string; turn: Turn; /** Metres from the start. */ position: number };
export type Route = { path: Coordinate[]; along: number[]; length: number; time: number; maneuvers: Maneuver[] };
export type Progress = {
  travelled: number; remaining: number; offset: number; heading: number; onRoad: Coordinate;
  next?: number; toManeuver: number; fraction: number;
};

/** Valhalla packs the line into text: differences in steps of a millionth of a degree. */
export function unpack(text: string): Coordinate[] {
  const path: Coordinate[] = [];
  let i = 0, latitude = 0, longitude = 0;
  const number = () => {
    let shift = 0, value = 0, byte;
    do {
      byte = text.charCodeAt(i++) - 63;
      value |= (byte & 31) << shift;
      shift += 5;
    } while (byte >= 32);
    return value & 1 ? ~(value >> 1) : value >> 1;
  };
  while (i < text.length) {
    latitude += number();
    longitude += number();
    path.push({ latitude: latitude / 1e6, longitude: longitude / 1e6 });
  }
  return path;
}

export function lengths(path: Coordinate[]): number[] {
  const along = [0];
  for (let i = 1; i < path.length; i++) along.push(along[i - 1] + distance(path[i - 1], path[i]));
  return along;
}

const turns: Record<number, Turn> = {
  4: 'arrive', 5: 'arrive', 6: 'arrive', 9: 'slightRight', 10: 'right', 11: 'right', 12: 'uTurn', 13: 'uTurn', 14: 'left', 15: 'left',
  16: 'slightLeft', 18: 'slightRight', 19: 'slightLeft', 20: 'slightRight', 21: 'slightLeft', 23: 'slightRight', 24: 'slightLeft', 26: 'roundabout',
};

/** One way out of Valhalla's answer. */
export function readTrip(trip: any): Route {
  const path: Coordinate[] = [], maneuvers: Maneuver[] = [];
  const starts: { index: number; maneuver: any }[] = [];
  for (const leg of trip.legs) {
    const offset = path.length;
    path.push(...unpack(leg.shape));
    for (const maneuver of leg.maneuvers) starts.push({ index: offset + maneuver.begin_shape_index, maneuver });
  }
  if (path.length < 2) throw new Error('a way needs two points');
  const along = lengths(path);
  for (const { index, maneuver } of starts) {
    // The way out of a roundabout is part of the instruction at its entrance.
    if (maneuver.type === 27) continue;
    maneuvers.push({
      text: maneuver.instruction, street: maneuver.street_names?.[0],
      turn: turns[maneuver.type] ?? 'straight', position: along[Math.min(index, along.length - 1)],
    });
  }
  return { path, along, length: along[along.length - 1], time: trip.summary.time, maneuvers };
}

/** Where the driver is on the way. Looks near the last known place first, so that a way that crosses itself does not jump. */
export function follow(route: Route, here: Coordinate, before = 0): Progress {
  const { path, along, length, maneuvers } = route;
  const perDegree = (6_371_000 * Math.PI) / 180, narrow = perDegree * Math.cos((here.latitude * Math.PI) / 180);
  const snap = (low: number, high: number) => {
    let best: { travelled: number; offset: number; index: number; share: number } | undefined;
    for (let i = 0; i + 1 < path.length; i++) {
      if (along[i + 1] < low || along[i] > high) continue;
      const ax = (path[i].longitude - here.longitude) * narrow, ay = (path[i].latitude - here.latitude) * perDegree;
      const dx = (path[i + 1].longitude - path[i].longitude) * narrow, dy = (path[i + 1].latitude - path[i].latitude) * perDegree;
      const square = dx * dx + dy * dy;
      const share = square > 0 ? Math.min(1, Math.max(0, -(ax * dx + ay * dy) / square)) : 0;
      const offset = Math.hypot(ax + share * dx, ay + share * dy);
      if (!best || offset < best.offset) best = { travelled: along[i] + share * (along[i + 1] - along[i]), offset, index: i, share };
    }
    return best;
  };
  const near = snap(before - 100, before + 1000);
  const best = near && near.offset < 60 ? near : snap(-1, Infinity)!;
  const found = maneuvers.findIndex(maneuver => maneuver.position > best.travelled + 5);
  const next = found < 0 ? undefined : found;
  return {
    travelled: best.travelled, remaining: Math.max(0, length - best.travelled), offset: best.offset,
    heading: bearing(path[best.index], path[best.index + 1]),
    onRoad: between(path[best.index], path[best.index + 1], best.share),
    next, toManeuver: Math.max(0, (next === undefined ? length : maneuvers[next].position) - best.travelled),
    fraction: length > 0 ? Math.min(1, best.travelled / length) : 1,
  };
}

/** How many positions in a row are away from the way: at three it needs a new one. A weak signal and a car that stands say nothing. */
export function strays(count: number, progress: Progress, accuracy: number, speed: number): number {
  if (accuracy >= 60 || speed <= 2) return count;
  return progress.offset > Math.max(45, accuracy * 1.5) ? count + 1 : 0;
}

/** The part of the way that is still to be driven. */
export const ahead = (route: Route, progress: Progress): Coordinate[] =>
  [progress.onRoad, ...route.path.filter((_, i) => route.along[i] > progress.travelled)];

/** The place this many metres from the start. */
export function placeAt(route: Route, travelled: number): Coordinate {
  const { path, along } = route;
  const end = Math.max(1, along.findIndex(metres => metres > travelled));
  if (travelled >= route.length) return path[path.length - 1];
  return between(path[end - 1], path[end], (travelled - along[end - 1]) / (along[end] - along[end - 1]));
}

/** A point only this way passes, for the sign with its time. */
export function apart(path: Coordinate[], others: Coordinate[][]): Coordinate {
  let best = path[path.length >> 1], far = -1;
  const step = Math.max(1, Math.floor(path.length / 40));
  for (let i = 0; i < path.length; i += step) {
    const gap = Math.min(...others.map(other => Math.min(...other.map(place => distance(place, path[i])))));
    if (gap > far) { far = gap; best = path[i]; }
  }
  return best;
}

export type Spoken = { maneuver?: number; ahead: boolean; now: boolean };

/** When a turn is read aloud: once well ahead, and once just before it. */
export function announce(state: Spoken, progress: Progress, speed: number): { state: Spoken; say?: 'ahead' | 'now' } {
  if (progress.next === undefined) return { state };
  if (state.maneuver !== progress.next) state = { maneuver: progress.next, ahead: false, now: false };
  // About six seconds of warning, and never less than 40 m.
  const soon = Math.max(40, speed * 6);
  if (progress.toManeuver <= soon) return state.now ? { state } : { state: { ...state, ahead: true, now: true }, say: 'now' };
  if (progress.toManeuver <= Math.max(300, speed * 25) && progress.toManeuver > soon * 1.5 && !state.ahead) {
    return { state: { ...state, ahead: true }, say: 'ahead' };
  }
  return { state };
}
