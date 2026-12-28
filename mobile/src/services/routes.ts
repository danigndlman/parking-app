import type { Coordinate } from '../core/geo';
import { readTrip, Route } from '../core/route';
import type { Language } from '../i18n';
import { atlas } from './data';

/** The public Valhalla server of FOSSGIS is for light use. Before a launch in the stores, set the address of our own. */
const server = process.env.EXPO_PUBLIC_ROUTES_URL ?? 'https://valhalla1.openstreetmap.de';
const point = (at: Coordinate) => ({ lat: Number(at.latitude.toFixed(5)), lon: Number(at.longitude.toFixed(5)) });

async function ask(path: string, body: object): Promise<any> {
  const stop = new AbortController();
  const timer = setTimeout(() => stop.abort(), 12_000);
  try {
    const answer = await fetch(`${server}/${path}`, { method: 'POST', body: JSON.stringify(body), signal: stop.signal });
    if (!answer.ok) throw new Error(`routes: ${answer.status}`);
    return await answer.json();
  } finally {
    clearTimeout(timer);
  }
}

/** Up to three ways, best first. `heading` keeps a moving car from being told to turn back. */
export async function findRoutes(from: Coordinate, to: Coordinate, language: Language, heading?: number): Promise<Route[]> {
  const start = heading === undefined ? point(from) : { ...point(from), heading: Math.round(heading) % 360, heading_tolerance: 60 };
  const answer = await ask('route', {
    locations: [start, point(to)], costing: 'auto', alternates: 2,
    language: language === 'he' ? 'he-IL' : 'en-US', units: 'kilometers',
  });
  const others = Array.isArray(answer.alternates) ? answer.alternates.map((other: any) => readTrip(other.trip)) : [];
  const found: Route[] = [readTrip(answer.trip), ...others];
  if (language === 'he') return found;
  // The server knows only the Hebrew names.
  return found.map(route => ({ ...route, maneuvers: route.maneuvers.map(maneuver => {
    const english = maneuver.street && atlas().englishOf(maneuver.street);
    return english ? { ...maneuver, text: maneuver.text.replace(maneuver.street!, english) } : maneuver;
  }) }));
}

/** Seconds of driving to each place. One request for all of them. */
export async function driveTimes(from: Coordinate, places: { id: string; at: Coordinate }[]): Promise<Record<string, number>> {
  if (!places.length) return {};
  const answer = await ask('sources_to_targets', { sources: [point(from)], targets: places.map(({ at }) => point(at)), costing: 'auto' });
  const times: Record<string, number> = {};
  (answer.sources_to_targets?.[0] ?? []).forEach((cell: any, i: number) => {
    if (places[i] && Number.isFinite(cell?.time)) times[places[i].id] = cell.time;
  });
  return times;
}
