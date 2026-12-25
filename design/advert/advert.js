// The advert as a function of time: `frame(seconds)` draws one picture. `film.cjs` calls it.
import {World, PLACE, clamp, mix, ease} from './world.js';

const $ = id => document.getElementById(id);
const world = new World($('c'), 1080, 1920);
const out = t => 1 - (1 - clamp(t)) ** 4;
const back = t => { t = clamp(t); return 1 + 2.3 * (t - 1) ** 3 + 1.3 * (t - 1) ** 2; };
const show = id => { for (const layer of document.querySelectorAll('.layer')) layer.style.display = layer.id === id ? 'block' : 'none'; };

/** Lines that rise out of the ground one after the other, with a road drawn under the last. */
function words(box, lines, t, leave = Infinity, road = true) {
  const key = lines.join('|');
  if (box.dataset.key !== key) { box.dataset.key = key; box.innerHTML = lines.map(l => `<div class="line"><span>${l}</span></div>`).join('') + (road ? '<div class="road"></div>' : ''); }
  box.querySelectorAll('.line>span').forEach((s, i) => { s.style.transform = `translateY(${(1 - out((t - i * .1) / .5)) * 115 - out((t - leave) / .3) * 115}%)`; });
  const r = box.querySelector('.road'); if (r) r.style.transform = `scaleX(${out((t - .25) / .6) - out((t - leave) / .25)})`;
}

const G = PLACE.goal;
function street(t) {
  show('street');
  const {hero, pin, space, reds} = world, cry = $('cry');
  pin.visible = false; space.material.opacity = 0; for (const r of reds) r.visible = false;
  $('dusk').style.opacity = clamp((t - 6) / .3);
  if (t < 2) { // beside the car, close to the ground
    const z = -30 + t * 9; world.drive(z);
    world.look(LANE(3.6), 1.25, z + 8.2 - t * .7, LANE(-.6), 1.15, z - 1, 42);
    cry.style.top = '170px'; words(cry, ['עוד', 'סיבוב.'], t - .1, 1.75);
  } else if (t < 4) { // from above: no gap anywhere
    const u = t - 2, z = -12 + u * 9; world.drive(z);
    world.look(-.6, 25 - u * 1.6, z + 1.5, -.6, 0, z + 3.4, 40);
    cry.style.top = '150px'; words(cry, ['ועוד', 'סיבוב.'], u - .05, 1.75);
  } else if (t < 6) { // behind the car, with red pins landing ahead
    const u = t - 4, z = 2 + u * 7; world.drive(z);
    world.look(.5, 3.9, z - 9.5, -.5, 1.6, z + 9, 44);
    reds.forEach((r, i) => { const k = back((u - i * .14) / .42); r.visible = u > i * .14; r.position.set(i % 2 ? PLACE.parked : -PLACE.parked, 1.7 + (1 - k) * 7, 12 + i * PLACE.bay * .75); r.scale.setScalar(.62); });
    cry.style.top = '170px'; words(cry, ['הכול', 'תפוס?'], u - .05, 1.75);
  } else { // one space turns green, and the car takes it
    const u = t - 6, a = ease(clamp(u / 3.5));
    world.park(clamp((u - .75) / 2.05));
    const from = [3.2, 15, G - 15], to = [5.8, 5.4, G + 9.5];
    world.look(mix(from[0], to[0], a), mix(from[1], to[1], a), mix(from[2], to[2], a), mix(-2.6, PLACE.parked + .8, a), mix(-1, .4, a), mix(G - 1.5, G, a), mix(42, 40, a));
    space.material.opacity = out(u / .3) * (.62 + .25 * Math.sin(u * 12)) * (1 - clamp((u - 2.3) / .4));
    const k = back((u - .1) / .55); pin.visible = u > .1;
    pin.position.set(PLACE.parked, .2 + (1 - k) * 12 + ease(clamp((u - 1.5) / .8)) * 2, G); pin.scale.setScalar(.95); pin.rotation.y = u * 1.4 + .3;
    cry.style.top = '1330px'; words(cry, ['מצאנו', 'לך מקום.'], u - .35, 3.2);
  }
  if (t < 6) pin.rotation.y = 0;
  const cam = world.camera; for (const r of reds) r.lookAt(cam.position.x, r.position.y, cam.position.z);
  world.render();
}
const LANE = x => PLACE.lane + x;

const SHOTS = [
  {clip: 'lobby', lines: ['רואים איפה', 'יש מקום.'], back: '#0b62dc', road: '#ffffff', path: 'M-200 1500 C 300 1250 500 900 1300 760', turn: [-26, 7]},
  {clip: 'cities', lines: ['חניות', 'בכל הארץ.'], back: '#ffffff', ink: '#00307a', road: '#0b62dc', path: 'M1300 1650 C 700 1500 400 1000 -200 820', turn: [24, -6]},
  {clip: 'drive', lines: ['נוסעים ישר', 'לחניה.'], back: '#002a66', road: '#ffffff', path: 'M-200 640 C 300 600 1000 800 1010 1250 C 1020 1600 700 1800 640 2150', turn: [-14, 3]},
  {clip: 'report', lines: ['מדווחים', 'בלחיצה.'], back: '#ff6a00', ink: '#002458', road: '#ffffff', path: 'M-200 900 C 400 1000 700 1500 1300 1600', turn: [20, -8]},
];
const LONG = 3;
const LEVELS = [['יש מקום', '#12864e', '#fff'], ['מעט מקומות', '#ff9a2e', '#002458'], ['אין מקום', '#d3342c', '#fff']];

function phones(t) {
  show('phones');
  const i = Math.min(SHOTS.length - 1, Math.floor(t / LONG)), s = SHOTS[i], u = t - i * LONG;
  $('phones').style.background = s.back; $('words').style.color = s.ink ?? '#fff';
  words($('words'), s.lines, u - .05, LONG - .3, false);
  const r1 = $('r1'), r2 = $('r2'); r1.setAttribute('d', s.path); r2.setAttribute('d', s.path);
  r1.setAttribute('stroke', s.road); r1.setAttribute('stroke-dashoffset', 1 - out(u / .9)); r2.style.opacity = clamp((u - .45) / .3); r2.setAttribute('stroke-dashoffset', -u * 260);
  if (s.back === '#ff6a00') r2.setAttribute('stroke', '#0b62dc'); else r2.setAttribute('stroke', '#ff6a00');
  const come = out(u / .7), go = clamp((u - (LONG - .28)) / .28) ** 2, sign = i % 2 ? 1 : -1;
  $('phone').style.transform = `translate3d(${sign * (1 - come) * 900 - sign * go * 1000}px,${(1 - come) * 500 - Math.sin(u * 1.3) * 12}px,0) rotateY(${mix(s.turn[0] * 2.6, s.turn[0] * mix(1, .35, u / LONG), come)}deg) rotateX(${5 - 3 * u / LONG}deg) rotateZ(${mix(s.turn[1] * 3, s.turn[1] * mix(1, .4, u / LONG), come)}deg)`;
  const clip = window.clips?.[s.clip];
  if (clip) $('shot').src = clip[Math.min(clip.length - 1, Math.floor(u * 60))];
  let chips = '';
  const chip = (text, fill, ink, x, y, at, tilt) => { const k = back((u - at) / .4) * (1 - go); if (u > at) chips += `<div class="chip" style="background:${fill};color:${ink};${x};top:${y}px;transform:scale(${Math.max(0, k)}) rotate(${tilt}deg)">${text}</div>`; };
  if (s.clip === 'lobby') LEVELS.forEach(([text, fill, ink], k) => chip(text, fill, ink, k % 2 ? 'right:40px' : 'left:40px', 700 + k * 270, .7 + k * .5, k % 2 ? 4 : -4));
  if (s.clip === 'cities') { const n = Math.round(13702 * out((u - .5) / 1.6)); chip(`${n.toLocaleString('en')} חניונים`, '#ff6a00', '#002458', 'left:40px', 1560, .45, -4); }
  $('chips').innerHTML = chips;
  $('small').textContent = s.clip === 'cities' ? '' : 'צולם באייפון מדומה. דיווחי הרחוב הם לדוגמה.'; $('small').style.color = s.ink ?? '#fff';
}

function brand(t, isEnd) {
  show('brand');
  const mark = document.querySelector('.mark');
  $('letter').style.transform = `scale(${mix(.8, 1, out(t / .5))})`; $('letter').style.transformOrigin = '570px 620px'; $('letter').style.opacity = clamp(t / .2);
  $('way').setAttribute('stroke-dashoffset', 1 - ease(clamp((t - .2) / .7)));
  // The corner beside the pin is cut out only once the pin covers it.
  const p = $('letter').firstElementChild; p.dataset.cut ??= p.getAttribute('d'); p.setAttribute('d', t > 1.15 ? p.dataset.cut : p.dataset.cut.replace('C730 100 800 122 862 164L1011 256V505L1052 517', 'C860 100 1052 240 1052 517'));
  const c = out((t - .4) / .8); $('logocar').style.transform = `translate(${-460 * (1 - c)}px,${460 * (1 - c)}px)`; $('logocar').style.opacity = clamp((t - .4) / .15);
  $('logopin').style.transform = `translateY(${-900 * (1 - back((t - .85) / .55))}px)`; $('logopin').style.opacity = clamp((t - .85) / .1);
  const lift = isEnd ? 0 : 90; mark.style.transform = `translateY(${lift}px) scale(${1 + t * .006})`;
  const n = out((t - 1.1) / .6), name = $('name'); name.style.opacity = n; name.style.transform = `translateY(${lift + (1 - n) * 60}px)`;
  const rule = document.querySelector('.rule'); rule.style.width = `${640 * out((t - 1.3) / .7)}px`; rule.style.marginTop = lift + 'px';
  for (const [id, at] of [['tag', 1.7], ['store', 2.2]]) { const e = $(id), k = out((t - at) / .5); e.style.display = isEnd ? '' : 'none'; e.style.opacity = k; e.style.marginTop = `${(1 - k) * 50}px`; }
}

export const LENGTH = 30;
window.frame = async t => {
  if (t < 9.5) street(t); else if (t < 13) brand(t - 9.5, false); else if (t < 25) phones(t - 13); else brand(t - 25, true);
  const img = $('shot'); if (t >= 13 && t < 25 && img.src) await img.decode().catch(() => {});
};
window.LENGTH = LENGTH; window.ready = true;
