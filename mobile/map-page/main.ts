import maplibregl, { GeoJSONSource, LngLatBounds, Map as CityMap, Marker } from 'maplibre-gl';
import type { Coordinate, FromMap, MapContents, ToMap } from '../src/map/types';
import { CarLayer } from './car';
import { colours, pinElement } from './pins';
import { cityStyle } from './style';

declare const RTL_PLUGIN: string;
const host = window as any;
const send = (message: FromMap) => {
  const text = JSON.stringify(message);
  if (host.ReactNativeWebView) host.ReactNativeWebView.postMessage(text); else window.parent.postMessage(text, '*');
};
window.onerror = (_event, _source, _line, _column, error) => send({ kind: 'error', text: String(error?.stack ?? error) });

// The plug-in that puts Hebrew letters in the right order.
// As a data address, because a page without a server may not load a blob in its worker.
maplibregl.setRTLTextPlugin(`data:text/javascript;base64,${RTL_PLUGIN}`, false);

const lngLat = (at: Coordinate): [number, number] => [at.longitude, at.latitude];
const line = (path: Coordinate[], properties = {}) =>
  ({ type: 'Feature' as const, properties, geometry: { type: 'LineString' as const, coordinates: path.map(lngLat) } });
const lines = (features: ReturnType<typeof line>[]) => ({ type: 'FeatureCollection' as const, features });
const calm = matchMedia('(prefers-reduced-motion: reduce)').matches;

let contents: MapContents | undefined;
let insets = { top: 0, bottom: 0 };
let look = '';
let frameKey = '';
let isFollowing = false;
/** A finger moved the map away, and the app does not know it yet. */
let isReleased = false;

const map = new CityMap({
  container: 'map', style: cityStyle(false, 'he'), center: [34.78, 32.08], zoom: 13, pitch: 45, maxPitch: 65,
  attributionControl: false, fadeDuration: 150, pixelRatio: Math.min(2, devicePixelRatio),
});
map.addControl(new maplibregl.AttributionControl({ compact: true }), 'top-left');
// Only its sign, until it is tapped.
map.once('idle', () => document.querySelector('.maplibregl-ctrl-attrib')?.classList.remove('maplibregl-compact-show'));
const car = new CarLayer();

// Lines

const ways = ['way-others', 'way'] as const;
function addLines() {
  for (const id of ['kerbs', ...ways]) map.addSource(id, { type: 'geojson', data: lines([]), tolerance: 0.2 });
  const under = map.getLayer('houses') ? 'houses' : undefined;
  const round = { 'line-cap': 'round' as const, 'line-join': 'round' as const };
  const size = (narrow: number, wide: number): any => ['interpolate', ['exponential', 1.5], ['zoom'], 13, narrow, 18, wide];
  map.addLayer({ id: 'kerbs-edge', type: 'line', source: 'kerbs', layout: round, paint: { 'line-color': contents?.isNight ? '#0c2147' : '#fff', 'line-width': size(4, 17) } }, under);
  map.addLayer({ id: 'kerbs', type: 'line', source: 'kerbs', layout: round,
    paint: { 'line-color': ['get', 'colour'], 'line-width': ['interpolate', ['exponential', 1.5], ['zoom'], 13, ['get', 'narrow'], 18, ['get', 'wide']] } }, under);
  map.addLayer({ id: 'way-others', type: 'line', source: 'way-others', layout: round, paint: { 'line-color': '#5b7299', 'line-width': size(6, 18), 'line-opacity': 0.85 } }, under);
  map.addLayer({ id: 'way-edge', type: 'line', source: 'way', layout: round, paint: { 'line-color': '#0b62dc', 'line-width': size(9, 27) } });
  map.addLayer({ id: 'way', type: 'line', source: 'way', layout: round, paint: { 'line-color': '#fff', 'line-width': size(6, 21) } });
  map.addLayer({ id: 'way-dashes', type: 'line', source: 'way', paint: { 'line-color': '#ff6a00', 'line-width': size(2.2, 5), 'line-dasharray': [5, 5] } });
  map.addLayer(car);
}

function setLines(id: string, features: ReturnType<typeof line>[]) {
  (map.getSource(id) as GeoJSONSource | undefined)?.setData(lines(features));
}

// Signs

const markers = new Map<string, { marker: Marker; look: string }>();
function sign(key: string, at: Coordinate, signLook: string, make: () => HTMLElement, anchor: 'bottom' | 'center' = 'bottom') {
  const old = markers.get(key);
  if (old?.look === signLook) return void old.marker.setLngLat(lngLat(at));
  old?.marker.remove();
  const element = make();
  if (old) element.classList.add('known');
  markers.set(key, { look: signLook, marker: new Marker({ element, anchor, subpixelPositioning: true }).setLngLat(lngLat(at)).addTo(map) });
}
const element = (name: string, html = '') => Object.assign(document.createElement('div'), { className: name, innerHTML: html });

function show(next: MapContents) {
  const before = contents;
  contents = next;
  const nextLook = `${next.isNight}|${next.language}`;
  if (nextLook !== look) {
    look = nextLook;
    document.body.classList.toggle('night', next.isNight);
    // The lines and the car come back with `style.load`.
    map.setStyle(cityStyle(next.isNight, next.language), { diff: false });
    return;
  }
  if (!map.getSource('way')) return;
  const changed = <Key extends keyof MapContents>(key: Key) => JSON.stringify(before?.[key]) !== JSON.stringify(next[key]);
  draw(changed);
}

function draw(changed: (key: keyof MapContents) => boolean) {
  const next = contents!;
  if (changed('kerbs')) setLines('kerbs', next.kerbs.map(kerb => line(kerb.path, {
    colour: kerb.level ? colours[kerb.level][0] : next.isNight ? '#4d95ff' : '#0b62dc', narrow: kerb.level ? 3 : 1.5, wide: kerb.level ? 13 : 6,
  })));
  if (changed('way')) setLines('way', next.way && next.way.length > 1 ? [line(next.way)] : []);
  if (changed('otherWays')) setLines('way-others', (next.otherWays ?? []).map(path => line(path)));
  const wanted = new Set<string>();
  const put: typeof sign = (key, ...rest) => { wanted.add(key); sign(key, ...rest); };
  for (const pin of next.pins) put(`pin ${pin.id}`, pin.at, JSON.stringify([pin.level, pin.isTaken, pin.isChosen, pin.text, pin.label]), () => {
    const made = pinElement(pin);
    made.addEventListener('click', event => { event.stopPropagation(); send({ kind: 'pin', id: pin.id }); });
    return made;
  });
  for (const tag of next.tags ?? []) put(`tag ${tag.index}`, tag.at, tag.text + tag.isChosen, () => {
    const made = element(`tag${tag.isChosen ? ' chosen' : ''}`);
    made.append(Object.assign(document.createElement('span'), { textContent: tag.text, dir: 'auto' }));
    made.addEventListener('click', event => { event.stopPropagation(); send({ kind: 'way', index: tag.index }); });
    return made;
  }, 'center');
  if (next.destination) put('destination', next.destination, 'flag', () => element('badge flag',
    '<svg viewBox="0 0 24 24" width="20" height="20"><path d="M6 22V3h12l-3 4.500 3 4.500H8.500V22z" fill="#002458"/></svg>'), 'center');
  if (next.parkedCar) put('parked', next.parkedCar, 'car', () => element('badge',
    '<svg viewBox="0 0 24 24" width="22" height="22"><path fill="#fff" d="M5 11l1.600-4.600A2.200 2.200 0 018.700 5h6.600c1 0 1.800.6 2.100 1.400L19 11c1 .3 1.600 1.200 1.600 2.200V19h-3v-2H6.400v2h-3v-5.800c0-1 .6-1.900 1.600-2.200zm2.200 0h9.600l-1.200-3.500H8.400z"/></svg>'), 'center');
  if (next.waves && !calm) put('waves', next.waves, 'waves', () => element('waves', '<i></i><i></i><i></i>'), 'center');
  for (const [key, { marker }] of markers) if (!wanted.has(key)) { marker.remove(); markers.delete(key); }
  car.paint(next.carColour);
  if (next.car && !isFollowing) car.moveTo(next.car.at, next.car.heading);
  car.isShown = !!next.car || isFollowing;
  map.triggerRepaint();
  thin();
}

/** Hides pins that would cover a better place. The list comes best first, and the chosen one always shows. */
function thin() {
  const pins = contents?.pins ?? [];
  const taken: { x: number; y: number }[] = [];
  for (const pin of [...pins].sort((a, b) => Number(b.isChosen) - Number(a.isChosen))) {
    const spot = map.project(lngLat(pin.at));
    const isClear = pin.isChosen || taken.every(other => Math.abs(other.x - spot.x) > 30 || Math.abs(other.y - spot.y) > 36);
    if (isClear) taken.push(spot);
    markers.get(`pin ${pin.id}`)?.marker.getElement().classList.toggle('covered', !isClear);
  }
}
map.on('zoomend', thin);
map.on('moveend', thin);

map.on('style.load', () => { addLines(); if (contents) draw(() => true); });

// Camera

/** The way turns the short way round. */
const turned = (from: number, to: number, share: number) => from + (((to - from + 540) % 360) - 180) * share;
let target: { at: Coordinate; heading: number; speed: number } | undefined;
let shown: { at: Coordinate; heading: number } | undefined;
let lastFrame = 0;

/** The place comes once a second. Between two of them the car keeps rolling, and corrects itself a little every frame. */
function drive(time: number) {
  if (!isFollowing || !target) return;
  const seconds = Math.min(0.1, (time - lastFrame) / 1000 || 0.016);
  lastFrame = time;
  shown ??= { at: target.at, heading: target.heading };
  const share = 1 - Math.exp(-seconds * 2.6);
  const mix = (a: number, b: number) => a + (b - a) * share;
  shown = {
    at: { latitude: mix(shown.at.latitude, target.at.latitude), longitude: mix(shown.at.longitude, target.at.longitude) },
    heading: turned(shown.heading, target.heading, share),
  };
  car.moveTo(shown.at, shown.heading);
  // `speed` is in km/h: a fast road is seen from higher up.
  const zoom = 17.9 - Math.min(1.7, target.speed / 65);
  map.jumpTo({
    center: lngLat(shown.at), bearing: shown.heading, pitch: 58, zoom: mix(map.getZoom(), zoom),
    padding: { top: insets.top + 240, bottom: insets.bottom, left: 0, right: 0 },
  });
  requestAnimationFrame(drive);
}

function aim(camera: NonNullable<ToMap['camera']>) {
  if (camera.kind === 'follow') {
    target = camera;
    if (!isFollowing) {
      isFollowing = true;
      lastFrame = performance.now();
      requestAnimationFrame(drive);
    }
    return;
  }
  isFollowing = false;
  target = shown = undefined;
  if (camera.key === frameKey || !camera.points.length) return;
  frameKey = camera.key;
  const bounds = camera.points.reduce((all, at) => all.extend(lngLat(at)), new LngLatBounds());
  map.fitBounds(bounds, {
    padding: { top: insets.top + 70, bottom: insets.bottom + 26, left: 54, right: 54 }, maxZoom: 16.6, pitch: 45, bearing: 0,
    duration: calm ? 0 : 1100, essential: true,
  });
}

const release = (event: any) => {
  // Only a finger moves the map away from the car.
  if (!event.originalEvent) return;
  if (isFollowing) { isFollowing = false; isReleased = true; target = shown = undefined; }
};
map.on('dragstart', release);
map.on('moveend', event => {
  if (!(event as any).originalEvent) return;
  // The middle of what is not covered by the panels.
  const { clientWidth: width, clientHeight: height } = map.getContainer();
  const middle = map.unproject([width / 2, (insets.top + height - insets.bottom) / 2]);
  send({ kind: 'moved', centre: { latitude: middle.lat, longitude: middle.lng } });
});

function receive(text: unknown) {
  if (typeof text !== 'string') return;
  let message: ToMap;
  try { message = JSON.parse(text); } catch { return; }
  if (message.insets) {
    insets = message.insets;
    document.body.style.setProperty('--credit', `${insets.top}px`);
  }
  if (!message.camera) isReleased = false;
  else if (message.camera.kind === 'frame' || !isReleased) aim(message.camera);
  if (message.contents) show(message.contents);
}
host.receive = receive;
window.addEventListener('message', event => { if (event.source === window.parent && event.source !== window) receive(event.data); });
host.cityMap = map;
send({ kind: 'ready' });
