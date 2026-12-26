// The advert as a function of time: `frame(seconds)` draws one picture. `film.cjs` calls it.
// The city is drawn here (world.js). The phone is path traced beforehand (blender/phone.py), and gets the real screens and the words.
import {World, PLACE} from './world.js';
const $ = id => document.getElementById(id);
const clamp = t => Math.min(1, Math.max(0, t)), mix = (a, b, t) => a + (b - a) * t;
const ease = t => { t = clamp(t); return t * t * (3 - 2 * t); }, out = t => 1 - (1 - clamp(t)) ** 3;
const show = id => { for (const layer of document.querySelectorAll('.layer')) layer.style.display = layer.id === id ? 'block' : 'none'; };
const name = n => `${String(n).padStart(5, '0')}.jpg`, FPS = 24;
const pictures = [];
const put = (id, src) => { const e = $(id); if (e.getAttribute('src') !== src) { e.src = src; pictures.push(e.decode()); } };

const LAPS = ['19:31', '19:38', '19:46'], G = PLACE.goal;
const back = t => { t = clamp(t); return 1 + 2.3 * (t - 1) ** 3 + 1.3 * (t - 1) ** 2; }, settle = t => 1 - (1 - clamp(t)) ** 4;
let world;
/** Two seconds each: beside the car, from above, behind it, and then the free space. */
function drive(t) {
  world ??= new World($('city'), 1080, 1920);
  const {pin, space, reds} = world;
  pin.visible = false; space.material.opacity = 0; for (const r of reds) r.visible = false;
  if (t < 2) {
    const z = -30 + t * 9; world.drive(z);
    world.look(PLACE.lane + 3.6, 1.25, z + 8.2 - t * .7, PLACE.lane - .6, .75, z - 1, 42);
  } else if (t < 4) {
    const u = t - 2, z = -12 + u * 9; world.drive(z);
    world.look(-.6, 25 - u * 1.6, z - 1, -.6, 0, z + .9, 40);
  } else if (t < 6) { // red pins land on the full spaces ahead
    const u = t - 4, z = 2 + u * 7; world.drive(z);
    world.look(-.7, 3.9, z - 10.5, -.9, .5, z + 9, 44);
    reds.forEach((r, i) => { const k = back((u - i * .14) / .42); r.visible = u > i * .14; r.position.set(i % 2 ? PLACE.parked : -PLACE.parked, 1.7 + (1 - k) * 7, 12 + i * PLACE.bay * .75); r.scale.setScalar(.62); });
  } else { // one space turns green, and the car takes it
    const u = t - 6, a = ease(u / 3.5);
    world.park(clamp((u - .75) / 2.05));
    world.look(mix(3.2, 5.8, a), mix(15, 5.4, a), mix(G - 15, G + 9.5, a), mix(-2.6, PLACE.parked + .8, a), mix(-1, .5, a) + .9 * Math.sin(a * Math.PI), mix(G - 1.5, G, a), mix(42, 40, a));
    space.material.opacity = settle(u / .3) * (.62 + .25 * Math.sin(u * 12)) * (1 - clamp((u - 2.3) / .4));
    const k = back((u - .1) / .55); pin.visible = u > .1;
    pin.position.set(PLACE.parked, .2 + (1 - k) * 12 + ease((u - 1.5) / .8) * 1.75, G); pin.scale.setScalar(.8);
  }
  const {x, z} = world.camera.position; pin.lookAt(x, pin.position.y, z); pin.rotation.y += .3 * Math.sin(t * 2);
  for (const r of reds) r.lookAt(x, r.position.y, z);
  world.render();
}

function street(t) {
  show('street'); drive(t);
  const found = t >= 6, u = t - 6;
  $('clock').textContent = found ? '' : LAPS[Math.floor(t / 2)];
  $('line').textContent = found ? 'או שפשוט יודעים איפה יש מקום.' : 'עוד סיבוב אחד.';
  $('caption').style.opacity = found ? out((u - .9) / .5) : out((t - .25) / .4);
}

export const SHOTS = [
  {clip: 'lobby', long: 3.5, line: 'רואים איפה יש מקום'},
  {clip: 'cities', long: 4, line: '13,702 חניונים בכל הארץ', parts: [[0, 44], [56, 86], [98, 132], [146, 189]]}, // a city a second
  {clip: 'drive', long: 4, line: 'נוסעים ישר לשם'},
  {clip: 'report', long: 4, line: 'יוצאים? מדווחים בלחיצה'},
];
const SCREEN = [616, 1338];
/** The CSS matrix that lays a w by h box on four corners. */
function onto([w, h], [[x0, y0], [x1, y1], [x2, y2], [x3, y3]]) {
  const dx1 = x1 - x2, dx2 = x3 - x2, sx = x0 - x1 + x2 - x3, dy1 = y1 - y2, dy2 = y3 - y2, sy = y0 - y1 + y2 - y3, d = dx1 * dy2 - dx2 * dy1;
  const g = (sx * dy2 - dx2 * sy) / d, k = (dx1 * sy - sx * dy1) / d;
  return `matrix3d(${[(x1 - x0 + g * x1) / w, (y1 - y0 + g * y1) / w, 0, g / w, (x3 - x0 + k * x3) / h, (y3 - y0 + k * y3) / h, 0, k / h, 0, 0, 1, 0, x0, y0, 0, 1]})`;
}
function studio(t) {
  show('studio'); const n = Math.min(window.corners.length - 1, Math.round(t * FPS)); put('set', `/phone/${name(n)}`);
  let u = t, i = 0; while (u >= SHOTS[i].long - 1e-6 && i < 3) u -= SHOTS[i++].long;
  const s = SHOTS[i], clip = window.clips[s.clip];
  const [from, to] = s.parts?.[Math.min(3, Math.floor(u + 1e-6))] ?? [0, clip.length - 1], k = s.parts ? (u + 1e-6) % 1 : clamp(u / s.long);
  put('screen', clip[Math.round(mix(from, to, k))]);
  $('screen').style.transform = onto(SCREEN, window.corners[n].map(([x, y]) => [x * 1080, y * 1920]));
  $('words').textContent = s.line; $('words').style.opacity = out((u - .15) / .45);
}

function brand(t) {
  show('brand');
  $('letter').style.opacity = out(t / .5);
  $('way').setAttribute('stroke-dashoffset', 1 - ease((t - .25) / .9));
  const c = out((t - .55) / .9); $('logocar').style.transform = `translate(${-90 * (1 - c)}px,${90 * (1 - c)}px)`; $('logocar').style.opacity = clamp(c * 1.4 - .2);
  // The corner beside the pin is cut out only once the pin covers it.
  const p = $('letter').firstElementChild; p.dataset.cut ??= p.getAttribute('d'); p.setAttribute('d', t > 1.1 ? p.dataset.cut : p.dataset.cut.replace('C730 100 800 122 862 164L1011 256V505L1052 517', 'C860 100 1052 240 1052 517'));
  const k = out((t - .95) / .6); $('logopin').style.transform = `translateY(${-120 * (1 - k)}px)`; $('logopin').style.opacity = clamp((t - .95) / .15); $('tail').style.opacity = clamp((t - 1.35) / .3);
  document.querySelector('.mark').style.transform = `scale(${1 + t * .005})`;
  for (const [id, at] of [['name', 1.4], ['tag', 1.9], ['store', 2.4]]) $(id).style.opacity = out((t - at) / .6);
}

export const LENGTH = 30;
window.frame = async t => { pictures.length = 0; if (t < 9.5 - 1e-6) street(t); else if (t < 25 - 1e-6) studio(t - 9.5); else brand(t - 25); await Promise.all(pictures); };
window.LENGTH = LENGTH; window.ready = true;
