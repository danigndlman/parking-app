import { Atlas, StreetMap } from '../core/atlas';
import { cityCovers, cityUrl, readCity } from '../core/city';
import type { Coordinate } from '../core/geo';
import type { Spot } from '../core/parking';
import { readPlaces, SearchIndex } from '../core/search';

const once = <T>(make: () => T) => { let made: T | undefined; return () => (made ??= make()); };

// Read only when first needed: together they are 4 MB.
export const atlas = once(() => new Atlas(require('../../assets/data/parking-atlas.json')));
export const streetMap = once(() => new StreetMap(require('../../assets/data/street-parking.json')));
export const places = once(() => new SearchIndex(readPlaces(require('../../assets/data/places.json'))));

let city: { at: number; spots: Spot[] } | undefined;

/** Tel Aviv's live list, at most once a minute. */
export async function cityCarParks(centre: Coordinate): Promise<Spot[]> {
  if (!cityCovers(centre)) return [];
  if (city && Date.now() - city.at < 60_000) return city.spots;
  const stop = new AbortController();
  const timer = setTimeout(() => stop.abort(), 10_000);
  try {
    const answer = await fetch(cityUrl, { signal: stop.signal });
    city = { at: Date.now(), spots: readCity(await answer.json()) };
  } catch {
    // The car parks of the atlas still show, without a level.
  } finally {
    clearTimeout(timer);
  }
  return city?.spots ?? [];
}
