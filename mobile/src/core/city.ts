import { Coordinate, distance } from './geo';
import { current, Level, Spot } from './parking';

/** Tel Aviv's live list. The whole list is asked for, so the city never learns where the driver is. */
export const cityUrl = 'https://gisn.tel-aviv.gov.il/arcgis/rest/services/IView2/MapServer/970/query'
  + '?where=1%3D1&outFields=code_achoza,shem_chenyon,ktovet,status_chenyon,tr_status_chenyon,hearot_taarif&outSR=4326&f=json';

export const cityCovers = (place: Coordinate) =>
  place.latitude >= 32.02 && place.latitude <= 32.16 && place.longitude >= 34.73 && place.longitude <= 34.87;

const levels: Record<string, Level> = { 'פנוי': 'open', 'מעט': 'few', 'מלא': 'full' };

export function readCity(answer: any): Spot[] {
  if (!Array.isArray(answer?.features)) throw new Error('not a list of car parks');
  return answer.features.flatMap((feature: any): Spot[] => {
    const facts = feature?.attributes ?? {};
    const name = typeof facts.shem_chenyon === 'string' ? facts.shem_chenyon.trim() : '';
    const { x, y } = feature?.geometry ?? {};
    const note = typeof facts.hearot_taarif === 'string' ? facts.hearot_taarif.trim() : '';
    // Some closed car parks have no status, and only the note says so.
    const isClosed = facts.status_chenyon === 'סגור' || note.startsWith('סגור') || note.includes('החניון נסגר');
    if (!name || facts.code_achoza == null || !Number.isFinite(x) || !Number.isFinite(y) || isClosed) return [];
    const level = levels[facts.status_chenyon]; // "פעיל": open for business, without a word about room
    const at = Number(facts.tr_status_chenyon) || 0;
    return [{
      id: `city|${facts.code_achoza}`, name, at: { latitude: y, longitude: x }, kind: 'carPark',
      facts: { address: facts.ktovet?.trim() || undefined, structure: 'plain' },
      reading: level && at > 0 ? { level, at, source: 'city' } : undefined,
    }];
  });
}

/** The city's car parks, and the others that are not the same ones under another name. */
export const joinCity = (city: Spot[], lots: Spot[]): Spot[] =>
  [...city, ...lots.filter(lot => city.every(other => other.id !== lot.id && distance(other.at, lot.at) > 60))];

export const cityNear =(spots: Spot[], centre: Coordinate, radius: number, now: number) =>
  spots.filter(spot => distance(spot.at, centre) <= radius).map(spot => current(spot, now));
