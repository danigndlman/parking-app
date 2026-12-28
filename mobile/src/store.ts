import AsyncStorage from '@react-native-async-storage/async-storage';
import { getLocales } from 'expo-localization';
import * as Location from 'expo-location';
import { create } from 'zustand';
import { Atlas, Stretch } from './core/atlas';
import { bearing, Coordinate, distance } from './core/geo';
import {
  addReport, hasRoom, isCurrent, isTaken, nextSpot, rank, readingOf, readingOn, Report, Spot, Taken, takenLifetime, withReports,
} from './core/parking';
import { announce, follow, placeAt, Progress, Route, Spoken, strays } from './core/route';
import { cityNear, joinCity } from './core/city';
import { clock, Language, metres, Say, speaker } from './i18n';
import { atlas, cityCarParks, streetMap } from './services/data';
import { forgetReminder, remind } from './services/reminder';
import { isShared, sendReport, Sent, sharedReports } from './services/reports';
import { driveTimes, findRoutes } from './services/routes';
import { hush, speak } from './services/voice';
import type { CarColour } from './theme';

export type Place = { name: string; at: Coordinate };
export type Parked = { at: Coordinate; street?: string; time: number; note?: string; remindAt?: number };
export type Filter = 'all' | 'streets' | 'carParks';
export type Sheet = 'search' | 'home' | 'work' | 'favourite' | 'list' | 'details' | 'report' | 'car' | 'garage' | 'settings' | 'privacy' | 'signIn';

type Saved = {
  language?: Language;
  voice: boolean;
  car: CarColour;
  isWelcomed: boolean;
  home?: Place;
  work?: Place;
  favourites: Place[];
  recent: Place[];
  parked?: Parked;
  /** Reports and places without room are short-lived, but closing the app does not make them untrue. */
  board: Report[];
  taken: Taken;
};

export type Drive = {
  spot: Spot;
  /** Missing while the way is being worked out. */
  route?: Route;
  progress?: Progress;
  speed: number;
  hasFailed: boolean;
  hasArrived: boolean;
};

type State = Saved & {
  isLoaded: boolean;
  here?: Coordinate;
  heading: number;
  isDenied: boolean;
  isLocating: boolean;
  /** Where parking is looked for: the driver, a destination, or a part of the map. */
  centre?: Coordinate;
  destination?: Place;
  isMapArea: boolean;
  isSearching: boolean;
  streets: Spot[];
  carParks: Spot[];
  kerbs: Stretch[];
  spots: Spot[];
  times: Record<string, number>;
  filter: Filter;
  onlyRoom: boolean;
  order: 'distance' | 'driveTime';
  chosen?: string;
  ways: Route[];
  way: number;
  movedTo?: Coordinate;
  frame: number;
  sheet?: Sheet;
  notice?: string;
  drive?: Drive;
  isFollowing: boolean;
};

const reportReach = 1000, kerbReach = 500, atLeast = 60;

export const useStore = create<State>()(() => ({
  isLoaded: false, voice: true, car: 'sun', isWelcomed: false, favourites: [], recent: [],
  heading: 0, isDenied: false, isLocating: false, isMapArea: false, isSearching: false,
  streets: [], carParks: [], kerbs: [], spots: [], board: [], taken: {}, times: {},
  filter: 'all', onlyRoom: false, order: 'distance', ways: [], way: 0, frame: 0, isFollowing: true,
}));
const get = useStore.getState, set = useStore.setState;

// Language

export const languageOf = (state: Pick<State, 'language'>): Language =>
  state.language ?? (['he', 'iw'].includes(getLocales()[0]?.languageCode ?? 'en') ? 'he' : 'en');
export const say: Say = (...words) => speaker(languageOf(get()))(...words);

// What stays on the phone

const savedKey = 'saved';
const savedParts: (keyof Saved)[] = ['language', 'voice', 'car', 'isWelcomed', 'home', 'work', 'favourites', 'recent', 'parked', 'board', 'taken'];

export async function load() {
  try {
    const text = await AsyncStorage.getItem(savedKey);
    if (text) set(JSON.parse(text));
  } catch {
    // Starts as new.
  }
  set({ isLoaded: true });
  useStore.subscribe((state, before) => {
    if (savedParts.every(part => state[part] === before[part])) return;
    AsyncStorage.setItem(savedKey, JSON.stringify(Object.fromEntries(savedParts.map(part => [part, state[part]])))).catch(() => {});
  });
}
export const change = (saved: Partial<Saved>) => set(saved);

// Location

let watch: Location.LocationSubscription | undefined;

export async function locate() {
  if (get().isLocating) return;
  set({ isLocating: true });
  try {
    const { granted } = await Location.requestForegroundPermissionsAsync();
    if (!granted) return set({ isLocating: false, isDenied: true });
    set({ isDenied: false });
    const last = await Location.getLastKnownPositionAsync({ maxAge: 120_000 }).catch(() => null);
    if (last) moveTo(last.coords);
    watch?.remove();
    const how = { accuracy: Location.Accuracy.BestForNavigation, distanceInterval: 3, timeInterval: 1000 };
    const heard: Location.LocationCallback = ({ coords }) => { if (!isSimulated) moveTo(coords); };
    // Android may offer to switch on Google's exact location. Whoever says no still gets what the phone knows.
    watch = await Location.watchPositionAsync(how, heard).catch(() => Location.watchPositionAsync({ ...how, mayShowUserSettingsDialog: false }, heard));
  } catch {
    set({ isLocating: false });
  }
}

/** The app is on the screen again, perhaps from the phone's settings, where the location was allowed. */
export async function resume() {
  tick();
  if (get().isDenied && (await Location.getForegroundPermissionsAsync().catch(() => undefined))?.granted) locate();
}

function moveTo(coords: { latitude: number; longitude: number; heading?: number | null; speed?: number | null; accuracy?: number | null }) {
  const here = { latitude: coords.latitude, longitude: coords.longitude };
  const isMoving = (coords.speed ?? 0) > 1.5 && (coords.heading ?? -1) >= 0;
  set({ here, isLocating: false, heading: isMoving ? coords.heading! : get().heading });
  const { drive, centre, destination, isMapArea, isSearching, sheet, movedTo } = get();
  if (drive) return advance(here, Math.max(0, coords.speed ?? 0), coords.accuracy ?? 10);
  // What is near changes on the way. A chosen area stays, and nothing changes under an open sheet or a finger on the map.
  if (!centre || (!destination && !isMapArea && !isSearching && !sheet && !movedTo && distance(centre, here) > 300)) find(here);
}

// Finding

let search = 0;

export async function find(centre: Coordinate, destination?: Place, isMapArea = false) {
  const mine = ++search;
  const { frame } = get();
  set({ centre, destination, isMapArea, isSearching: true, chosen: undefined, ways: [], way: 0, times: {}, movedTo: undefined, spots: [], frame: frame + 1 });
  // Lets the screen draw before the large files are read.
  await new Promise(done => setTimeout(done, 30));
  if (mine !== search) return;
  const english = languageOf(get()) === 'en';
  const allowed = streetMap().spots(centre, kerbReach, atLeast, 14, english);
  const known = new Set(allowed.map(spot => spot.id));
  const others = allowed.length < 4 ? atlas().streets(centre, kerbReach, atLeast, 14, english).filter(spot => !known.has(spot.id)) : [];
  const lots = atlas().carParks(centre, reportReach, 40, english, street => (street ? say('carPark.onStreet', street) : say('carPark.unnamed')));
  set({ streets: [...allowed, ...others], kerbs: streetMap().near(centre, kerbReach), carParks: lots });
  refresh();
  const [city] = await Promise.all([cityCarParks(centre), hear(centre)]);
  if (mine !== search) return;
  set({ carParks: joinCity(cityNear(city, centre, reportReach, Date.now()), lots), isSearching: false });
  refresh();
  // The city's list can take seconds. Whoever chose a place in the meantime keeps it.
  if (!spotOf(get())) choose(visible(get())[0]?.id);
  await loadTimes(mine);
}

async function loadTimes(mine: number) {
  const { here } = get();
  if (!here) return;
  try {
    const times = await driveTimes(here, visible(get()).slice(0, 12).map(({ id, at }) => ({ id, at })));
    if (mine === search) { set({ times }); refresh(); }
  } catch {
    // The cards show the distance alone.
  }
}

/** Puts the places in order again: a report came, or a level has become too old. */
export function refresh() {
  const { streets, carParks, centre, taken, order, times } = get(), now = Date.now();
  // The privacy text promises that old reports are deleted, not just hidden.
  const board = get().board.filter(report => isCurrent(readingOf(report), now));
  if (board.length < get().board.length) set({ board });
  if (!centre) return;
  const all = [...streets, ...cityNear(carParks, centre, Infinity, now)];
  set({ spots: rank(withReports(all, board, centre, reportReach, now), centre, taken, now, order, times) });
}

async function hear(centre: Coordinate) {
  if (!isShared) return;
  try {
    const heard = await sharedReports(centre);
    // A report of this phone comes back from the others too.
    set({ board: heard.reduce((board, report) => (board.some(old => old.id === report.id) ? board : addReport(board, report)), get().board) });
  } catch {
    // Tried again in 20 seconds.
  }
}

/** Every 20 seconds while the app is open. */
export async function tick() {
  const { centre } = get();
  if (!centre) return;
  const [city] = await Promise.all([cityCarParks(centre), hear(centre)]);
  if (get().centre !== centre || get().isSearching) return;
  set({ carParks: joinCity(cityNear(city, centre, reportReach, Date.now()), get().carParks) });
  refresh();
}

export const visible = ({ spots, filter, onlyRoom }: Pick<State, 'spots' | 'filter' | 'onlyRoom'>) => spots.filter(spot =>
  (filter === 'all' || (spot.kind === 'carPark') === (filter === 'carParks')) && (!onlyRoom || hasRoom(spot)));

export function sift(part: Partial<Pick<State, 'filter' | 'onlyRoom' | 'order'>>) {
  set(part);
  refresh();
  const list = visible(get());
  if (!list.some(spot => spot.id === get().chosen)) choose(list[0]?.id);
}

export const spotOf = (state: Pick<State, 'spots' | 'chosen'>) => state.spots.find(spot => spot.id === state.chosen);

let wayAsk = 0;
/** Shows a place, and the ways to it once the finger rests. */
export function choose(id?: string) {
  if (id === get().chosen && get().ways.length) return;
  const mine = ++wayAsk;
  set({ chosen: id, ways: [], way: 0 });
  setTimeout(async () => {
    const { here } = get(), spot = spotOf(get());
    if (mine !== wayAsk || !here || !spot || get().drive) return;
    try {
      const ways = await findRoutes(here, spot.at, languageOf(get()));
      if (mine === wayAsk) set({ ways, times: { ...get().times, [spot.id]: ways[0].time } });
    } catch {
      // The drive asks again.
    }
  }, 450);
}

export const chooseWay = (way: number) => set({ way });
export const open = (sheet?: Sheet) => set({ sheet });
let noticeTimer: ReturnType<typeof setTimeout>;
export function tell(notice: string) {
  clearTimeout(noticeTimer);
  set({ notice });
  noticeTimer = setTimeout(() => set({ notice: undefined }), 3500);
}
export const mapMoved = (centre: Coordinate) => {
  const { centre: old, drive } = get();
  if (drive) return set({ isFollowing: false });
  if (!old || distance(old, centre) > 350) set({ movedTo: centre });
};

export function goTo(place: Place) {
  const recent = [place, ...get().recent.filter(old => old.name !== place.name)].slice(0, 6);
  set({ recent, sheet: undefined });
  find(place.at, place);
}

export const samePlace = (a: Place, b: Place) => distance(a.at, b.at) < 15;
export function toggleFavourite(place: Place) {
  const { favourites } = get();
  const others = favourites.filter(old => !samePlace(old, place));
  set({ favourites: others.length < favourites.length ? others : [place, ...favourites].slice(0, 12) });
}

export function toggleTaken(id: string) {
  const { taken } = get(), now = Date.now();
  const kept = Object.fromEntries(Object.entries(taken).filter(([key, time]) => key !== id && now - time < takenLifetime));
  set({ taken: isTaken(taken, id, now) ? kept : { ...kept, [id]: now } });
  refresh();
}

// Reports

export function streetHere(at: Coordinate): string | undefined {
  const english = languageOf(get()) === 'en';
  const stretch = streetMap().streetAt(at);
  return stretch ? (english && stretch.english) || stretch.name : atlas().streets(at, 90, 0, 1, english)[0]?.name;
}

export async function report(kind: Report['kind'], about?: Spot): Promise<Sent | undefined> {
  const { here, parked } = get();
  // Whoever walks back to the car may report on the way, so the saved place is the better one.
  const left = kind === 'leaving' && !about ? parked : undefined;
  const at = about?.at ?? left?.at ?? here;
  if (!at) return void tell(say('car.noLocation'));
  const made: Report = {
    id: newId(), kind, at, street: about?.name ?? left?.street ?? streetHere(at) ?? say('report.unnamed'), time: Date.now(), isMine: true,
  };
  if (left) unpark();
  set({ board: addReport(get().board, made), sheet: undefined });
  refresh();
  const sent = await sendReport(made);
  if (sent === 'signIn') set({ sheet: 'signIn' });
  else tell(say(sent === 'sent' ? 'report.thanks' : sent === 'tooMany' ? 'report.tooMany' : 'report.failed'));
  return sent;
}

const newId = () => 'xxxxxxxx-xxxx-4xxx-8xxx-xxxxxxxxxxxx'.replace(/x/g, () => Math.floor(Math.random() * 16).toString(16));

// The parked car

export function park(spot?: Spot) {
  const { here } = get();
  const at = here ?? spot?.at;
  if (!at) return tell(say('car.noLocation'));
  forgetReminder();
  set({ parked: { at, street: spot?.name ?? streetHere(at), time: Date.now() }, sheet: 'car' });
}
export const note = (text: string) => { const { parked } = get(); if (parked) set({ parked: { ...parked, note: text.slice(0, 200) } }); };
export function unpark() { forgetReminder(); set({ parked: undefined, sheet: undefined }); }

export async function remindIn(minutes?: number) {
  const { parked } = get();
  if (!parked) return;
  await forgetReminder();
  if (!minutes) return set({ parked: { ...parked, remindAt: undefined } });
  const at = Date.now() + minutes * 60_000;
  const isAllowed = await remind(at, say('car.notification.title'), say('car.notification.text'));
  // The car may have left, or got a note, while the phone asked for the permission.
  const now = get().parked;
  if (now?.time !== parked.time) return void forgetReminder();
  if (!isAllowed) tell(say('car.reminder.denied'));
  set({ parked: { ...now, remindAt: isAllowed ? at : undefined } });
}

// The drive

let spoken: Spoken = { ahead: false, now: false };
let away = 0, isRerouting = false, askedAt = 0;
/** Said once, however often the server has to be asked. */
let hasSaidLost = false;
let isSimulated = false;
const aloud = (text: string, waits = false) => { if (get().voice) speak(text, languageOf(get()), waits); };
export function setVoice(voice: boolean) {
  set({ voice });
  if (!voice) hush();
}

export async function startDrive(spot: Spot) {
  const { ways, way, chosen } = get();
  spoken = { ahead: false, now: false };
  away = 0;
  set({ drive: { spot, speed: 0, hasFailed: false, hasArrived: false }, chosen: spot.id, sheet: undefined, isFollowing: true });
  if (chosen === spot.id && ways[way]) return begin(ways[way]);
  await reroute();
}

function begin(route: Route) {
  const { drive, here } = get();
  if (!drive || !here) return;
  const progress = follow(route, here);
  set({ drive: { ...drive, route, progress, hasFailed: false }, ways: [], heading: progress.heading });
  hasSaidLost = false;
  // After the news that came before it: a new way, or the next place.
  if (route.maneuvers[0]) aloud(route.maneuvers[0].text, true);
  spoken = { maneuver: progress.next, ahead: true, now: false };
}

export async function reroute(heading?: number) {
  const { here, drive } = get();
  if (!drive || isRerouting) return;
  if (!here) return set({ drive: { ...drive, hasFailed: true } });
  isRerouting = true;
  askedAt = Date.now();
  set({ drive: { ...drive, hasFailed: false } });
  try {
    const [route] = await findRoutes(here, drive.spot.at, languageOf(get()), heading);
    if (get().drive?.spot.id === drive.spot.id) begin(route);
  } catch {
    const now = get().drive;
    if (now?.spot.id === drive.spot.id && !now.route) set({ drive: { ...now, hasFailed: true } });
  } finally {
    isRerouting = false;
    // The driver may have gone on to another place in the meantime.
    const now = get().drive;
    if (now && now.spot.id !== drive.spot.id && !now.route) reroute();
  }
}

function advance(here: Coordinate, speed: number, accuracy: number) {
  const { drive } = get();
  if (drive?.hasArrived) return set({ drive: { ...drive, speed } });
  if (!drive?.route) return;
  const progress = follow(drive.route, here, drive.progress?.travelled);
  away = strays(away, progress, accuracy, speed);
  // Without a connection the server is asked again every ten seconds, not at every position.
  if (away >= 3 && !isRerouting && Date.now() - askedAt > 10_000) {
    away = 0;
    if (!hasSaidLost) aloud(say('nav.speak.rerouting'));
    hasSaidLost = true;
    reroute(speed > 3 ? get().heading : undefined);
  }
  const hasArrived = progress.remaining < 25 || (progress.remaining < 80 && distance(here, drive.spot.at) < 25);
  set({ drive: { ...drive, progress, speed, hasArrived }, heading: progress.offset < 45 ? progress.heading : get().heading });
  if (hasArrived) return aloud(say(drive.spot.kind === 'carPark' ? 'nav.speak.arrived.carPark' : 'nav.speak.arrived'));
  const { state, say: when } = announce(spoken, progress, speed);
  spoken = state;
  const text = progress.next === undefined ? undefined : drive.route.maneuvers[progress.next].text;
  if (!when || !text) return;
  const far = progress.toManeuver < 950 ? say('nav.speak.metres', Math.round(progress.toManeuver / 50) * 50 || 50)
    : say('nav.speak.kilometres', progress.toManeuver / 1000);
  aloud(when === 'now' ? text : say('nav.speak.ahead', far, text));
}

/** No room there: remember that, and go on to the next one. */
export function takenNext() {
  const { drive, here, spots, taken } = get();
  if (!drive) return;
  const now = Date.now();
  const nowTaken = { ...taken, [drive.spot.id]: now };
  set({ taken: nowTaken });
  const next = nextSpot(spots.filter(spot => spot.id !== drive.spot.id), get().destination?.at ?? here ?? drive.spot.at, nowTaken, now);
  refresh();
  if (!next) return tell(say('nav.noMore'));
  startDrive(next);
  aloud(say('nav.speak.next', next.name));
}

export function endDrive() {
  hush();
  isSimulated = false;
  const { here, frame, drive } = get();
  set({ drive: undefined, ways: [], frame: frame + 1 });
  // After the arrival the destination is behind us. Before it, the driver may choose again.
  if (drive?.hasArrived && here) find(here);
  else choose(visible(get())[0]?.id);
}
export const recentre = () => set({ isFollowing: true });
export const arrivalTime = (drive: Drive) =>
  drive.route && drive.progress ? clock(Date.now() + drive.route.time * (1 - drive.progress.fraction) * 1000) : '';

/** For pictures and tests, in development only: the car drives its own way. */
export async function simulate(metresPerSecond = 13) {
  if (!__DEV__ && process.env.EXPO_PUBLIC_DEMO !== '1') return;
  isSimulated = true;
  let travelled = 0, route: Route | undefined;
  while (isSimulated && get().drive && !get().drive!.hasArrived) {
    const now = get().drive!.route;
    if (now !== route) { route = now; travelled = 0; }
    if (route) {
      const at = placeAt(route, travelled), next = placeAt(route, travelled + 5);
      moveTo({ ...at, heading: bearing(at, next), speed: metresPerSecond });
      travelled += metresPerSecond;
    }
    await new Promise(done => setTimeout(done, 1000));
  }
}

export { metres };
export type { State, Atlas };
export const levelOn = (stretch: Stretch, board: Report[], now: number) =>
  readingOn(board, [stretch.name, stretch.english].filter(Boolean) as string[], stretch.path, now)?.level;
