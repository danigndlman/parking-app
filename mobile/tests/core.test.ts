import { describe, expect, it } from 'vitest';
import atlasFile from '../assets/data/parking-atlas.json';
import placesFile from '../assets/data/places.json';
import streetFile from '../assets/data/street-parking.json';
import { Atlas, StreetMap } from '../src/core/atlas';
import { cityCovers, joinCity, readCity } from '../src/core/city';
import { distance, moved } from '../src/core/geo';
import {
  addReport, cellsAround, current, isCurrent, nextSpot, rank, readingOn, readShared, Report, SharedReport, Spot, spread, withReports,
} from '../src/core/parking';
import { announce, follow, lengths, readTrip, Route, Spoken, strays, unpack } from '../src/core/route';
import { readPlaces, SearchIndex } from '../src/core/search';
import words from '../src/words.json';
import { metres, speaker } from '../src/i18n';

const now = Date.parse('2026-12-28T12:00:00Z'), minute = 60_000;
const here = { latitude: 32.0704, longitude: 34.7737 };
const spot = (id: string, far: number, more: Partial<Spot> = {}): Spot => ({ id, name: id, at: moved(here, far, 90), kind: 'allowed', ...more });
const report = (more: Partial<Report> = {}): Report => ({ id: 'r', kind: 'open', at: here, street: 'א', time: now, isMine: false, ...more });
const level = (kind: 'open' | 'few' | 'full', at = now) => ({ reading: { level: kind, at, source: 'driver' as const } });

describe('levels', () => {
  it('get old: a report in 10 minutes, the city in 30', () => {
    expect(isCurrent({ level: 'open', at: now - 9 * minute, source: 'driver' }, now)).toBe(true);
    expect(isCurrent({ level: 'open', at: now - 11 * minute, source: 'driver' }, now)).toBe(false);
    expect(isCurrent({ level: 'open', at: now - 29 * minute, source: 'city' }, now)).toBe(true);
    expect(isCurrent({ level: 'open', at: now + 6 * minute, source: 'city' }, now)).toBe(false);
    expect(current(spot('a', 0, level('open', now - 11 * minute)), now).reading).toBeUndefined();
  });
  it('put known room first and full places last', () => {
    const spots = [spot('full', 10, level('full')), spot('unknown', 20), spot('room', 400, level('open')), spot('sign', 5, { kind: 'unverified' })];
    expect(rank(spots, here, {}, now).map(({ id }) => id)).toEqual(['room', 'unknown', 'sign', 'full']);
  });
  it('prefer plenty of room a little further away over the last few spaces', () => {
    expect(rank([spot('few', 100, level('few')), spot('open', 250, level('open'))], here, {}, now)[0].id).toBe('open');
  });
  it('order by drive time when asked, and unknown times last', () => {
    expect(rank([spot('a', 10), spot('b', 20), spot('c', 5)], here, {}, now, 'driveTime', { a: 90, b: 30 }).map(({ id }) => id)).toEqual(['b', 'a', 'c']);
  });
  it('skip taken and full places for the next one', () => {
    const spots = [spot('a', 10), spot('b', 20, level('full')), spot('c', 30)];
    expect(nextSpot(spots, here, { a: now - minute }, now)?.id).toBe('c');
    expect(nextSpot(spots, here, { a: now - 21 * minute }, now)?.id).toBe('a');
    expect(nextSpot([spots[1]], here, {}, now)).toBeUndefined();
  });
  it('keep pins apart and the chosen one first', () => {
    const spots = [spot('a', 0), spot('b', 20), spot('c', 200)];
    expect(spread(spots, spots[1], 70, 5).map(({ id }) => id)).toEqual(['b', 'c']);
  });
});

describe('reports', () => {
  it('replace an earlier one about the same space, unless it came late', () => {
    const first = report({ id: '1', time: now - 5 * minute }), second = report({ id: '2', kind: 'full' });
    expect(addReport([first], second)).toEqual([second]);
    expect(addReport([second], first)).toEqual([second]);
  });
  it('colour a street in both languages, near the report only', () => {
    const board = [report({ street: 'Dizengoff' })];
    expect(readingOn(board, ['דיזנגוף', 'Dizengoff'], [moved(here, 200, 0)], now)?.level).toBe('open');
    expect(readingOn(board, ['דיזנגוף', 'Dizengoff'], [moved(here, 400, 0)], now)).toBeUndefined();
  });
  it('show a freed space to others but not to the driver who leaves it', () => {
    expect(withReports([], [report({ kind: 'leaving' })], here, 500, now)).toHaveLength(1);
    expect(withReports([], [report({ kind: 'leaving', isMine: true })], here, 500, now)).toHaveLength(0);
  });
  it('about a car park colour that car park, and add no second place on top of it', () => {
    const lot = spot('lot', 0, { kind: 'carPark', name: 'חניון' }), other = spot('other', 100, { kind: 'carPark', name: 'חניון' });
    const found = withReports([lot, other], [report({ kind: 'full', street: 'חניון' })], here, 500, now);
    expect(found.map(({ id, reading }) => [id, reading?.level])).toEqual([['lot', 'full'], ['other', undefined]]);
  });
  it('do not replace what the city said later', () => {
    const lot = spot('lot', 0, { kind: 'carPark', reading: { level: 'open', at: now - minute, source: 'city' } });
    expect(withReports([lot], [report({ street: 'lot', kind: 'full', time: now - 2 * minute })], here, 500, now)[0].reading?.level).toBe('open');
    expect(withReports([lot], [report({ street: 'lot', kind: 'full' })], here, 500, now)[0].reading?.level).toBe('full');
  });
  it('about the street beside a car park say nothing about the car park', () => {
    const found = withReports([spot('lot', 0, { kind: 'carPark' })], [report({ street: 'אלנבי', kind: 'full' })], here, 500, now);
    expect(found.map(({ name, reading }) => [name, reading?.level])).toEqual([['אלנבי', 'full'], ['lot', undefined]]);
  });
  it('from other phones are checked', () => {
    const raw: SharedReport = { id: 'x', latitude: 32, longitude: 34, street: 'אלנבי', kind: 'few', reported_at: new Date(now).toISOString() };
    expect(readShared(raw, now)?.kind).toBe('few');
    for (const bad of [{ latitude: 91 }, { latitude: NaN }, { longitude: 181 }, { kind: 'free' }, { street: ' ' }, { street: 'א'.repeat(81) }, { street: 'א\u202eב' },
      { street: 5 as any }, { reported_at: 'today' }, { reported_at: new Date(now + 2 * minute).toISOString() }, { reported_at: new Date(now - 11 * minute).toISOString() }]) {
      expect(readShared({ ...raw, ...bad }, now), JSON.stringify(bad)).toBeUndefined();
    }
  });
  it('are asked for by nine squares around the driver', () => {
    expect(new Set(cellsAround(here)).size).toBe(9);
    expect(cellsAround({ latitude: 32.0704, longitude: 34.7737 })).toContain('1603:1738');
  });
});

describe('Tel Aviv', () => {
  const row = (more: object) => ({ attributes: { code_achoza: 1, shem_chenyon: ' גולדה ', status_chenyon: 'מעט', tr_status_chenyon: now, ...more }, geometry: { x: 34.78, y: 32.07 } });
  it('reads levels, and leaves out closed car parks', () => {
    expect(readCity({ features: [row({})] })[0]).toMatchObject({ name: 'גולדה', reading: { level: 'few', source: 'city' } });
    expect(readCity({ features: [row({ status_chenyon: 'פעיל' })] })[0].reading).toBeUndefined();
    expect(readCity({ features: [row({ status_chenyon: 'סגור' }), row({ status_chenyon: null, hearot_taarif: 'סגור לשיפוצים' })] })).toEqual([]);
    expect(() => readCity({ error: {} })).toThrow();
    expect(cityCovers(here)).toBe(true);
    expect(cityCovers({ latitude: 31.78, longitude: 35.22 })).toBe(false);
  });
  it('takes the place of the same car parks in the atlas, also when its list comes late', () => {
    const lots = [spot('a', 0, { kind: 'carPark' }), spot('b', 300, { kind: 'carPark' })];
    const city = [spot('city|1', 20, { kind: 'carPark' })];
    expect(joinCity(city, lots).map(({ id }) => id)).toEqual(['city|1', 'b']);
    expect(joinCity(city, joinCity(city, lots)).map(({ id }) => id)).toEqual(['city|1', 'b']);
  });
});

describe('the atlas', () => {
  const atlas = new Atlas(atlasFile), streets = new StreetMap(streetFile as any);
  it('finds car parks nearest first', () => {
    const lots = atlas.carParks(here, 1000, 40, false, () => 'חניון');
    expect(lots.length).toBeGreaterThan(5);
    const far = lots.map(lot => distance(lot.at, here));
    expect(far).toEqual([...far].sort((a, b) => a - b));
    expect(far[far.length - 1]).toBeLessThanOrEqual(1000);
  });
  it('knows streets across the country, each once', () => {
    for (const place of [{ latitude: 31.2518, longitude: 34.7913 }, { latitude: 32.794, longitude: 34.9896 }, { latitude: 29.5577, longitude: 34.9519 }]) {
      const found = atlas.streets(place, 500, 60, 14, false);
      expect(found.length).toBeGreaterThan(3);
      expect(new Set(found.map(({ id }) => id)).size).toBe(found.length);
    }
  });
  it('knows where parking is allowed, and the street underfoot', () => {
    const found = streets.spots(here, 500, 60, 14, false);
    expect(found.length).toBeGreaterThan(3);
    expect(found.every(({ at }) => distance(at, here) >= 60 && distance(at, here) <= 500)).toBe(true);
    expect(streets.streetAt(here)?.name).toBe('העבודה');
  });
});

describe('the way', () => {
  const path = [0, 200, 400].map(far => moved(here, far, 0)).concat([moved(moved(here, 400, 0), 300, 90)]);
  const along = lengths(path);
  const route: Route = { path, along, length: along[3], time: 100, maneuvers: [
    { text: 'start', turn: 'straight', position: 0 }, { text: 'right', turn: 'right', position: along[2] }, { text: 'there', turn: 'arrive', position: along[3] }] };
  it('unpacks the line of the server', () => {
    // Google's own example, with six digits.
    expect(unpack('_izlhA~rlgdF_{geC~ywl@_kwzCn`{nI')).toEqual([
      { latitude: 38.5, longitude: -120.2 }, { latitude: 40.7, longitude: -120.95 }, { latitude: 43.252, longitude: -126.453 }]);
    expect(() => readTrip({ legs: [{ shape: '', maneuvers: [] }], summary: { time: 0 } })).toThrow();
  });
  it('follows the driver and counts down to the turn', () => {
    const progress = follow(route, moved(moved(here, 250, 0), 8, 90), 240);
    expect(progress.travelled).toBeCloseTo(250, 0);
    expect(progress.offset).toBeCloseTo(8, 0);
    expect(progress.next).toBe(1);
    expect(progress.toManeuver).toBeCloseTo(150, 0);
    expect(progress.heading).toBeCloseTo(0, 0);
    expect(follow(route, path[3]).remaining).toBeCloseTo(0, 0);
  });
  it('is lost after three good positions away from it, not by a weak signal or a parked car', () => {
    const away = follow(route, moved(here, 90, 270));
    const after = (accuracy: number, speed: number) => [1, 2, 3].reduce(count => strays(count, away, accuracy, speed), 0);
    expect(after(10, 8)).toBe(3);
    expect(after(200, 8)).toBe(0);
    expect(after(10, 0.5)).toBe(0);
    // Between 45 m and what the signal can tell apart.
    expect(after(59, 8)).toBe(3);
    expect(strays(2, follow(route, path[1]), 10, 8)).toBe(0);
  });
  it('says each turn once ahead and once at the turn', () => {
    let state: Spoken = { ahead: false, now: false };
    const said: string[] = [];
    for (let far = 0; far < 400; far += 10) {
      const step = announce(state, follow(route, moved(here, far, 0), far), 10);
      state = step.state;
      if (step.say) said.push(step.say);
    }
    expect(said).toEqual(['ahead', 'now']);
  });
});

describe('the search', () => {
  const index = new SearchIndex(readPlaces(placesFile));
  const first = (text: string) => index.find(text, here)[0];
  it('finds streets, towns and places in both languages', () => {
    expect(first('דיזנגוף')).toMatchObject({ kind: 's', town: expect.stringContaining('תל אביב') });
    expect(first('dizengoff').name).toBe('דיזנגוף');
    expect(first('חיפה')).toMatchObject({ kind: 't', name: 'חיפה' });
    expect(first('הרצל חיפה').town).toBe('חיפה');
    expect(first('רחוב הרצל 12, חיפה').town).toBe('חיפה');
    expect(first('יפו').name).toContain('יפו');
    expect(index.find('zzqx', here)).toEqual([]);
    expect(index.find('א', here)).toEqual([]);
  });
  it('is quick enough to answer every letter', () => {
    const start = performance.now();
    for (const text of ['הר', 'הרצ', 'הרצל', 'הרצל ח']) index.find(text, here);
    expect((performance.now() - start) / 4).toBeLessThan(120);
  });
});

describe('texts', () => {
  it('have the same values in both languages', () => {
    const marks = (text: string) => (text.match(/%(\d\$)?(\.1f|d|@)/g) ?? []).sort().join();
    for (const key of Object.keys(words.he) as (keyof typeof words.he)[]) expect(marks(words.he[key]), key).toBe(marks(words.en[key]));
  });
  it('are filled in', () => {
    expect(speaker('he')('nav.speak.ahead', '200 מטרים', 'פנו ימינה')).toBe('בעוד 200 מטרים, פנו ימינה');
    expect(metres(speaker('en'), 1234)).toBe('1.2 km');
    expect(metres(speaker('en'), 3)).toBe('10 m');
  });
});
