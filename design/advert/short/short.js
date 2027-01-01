// The YouTube Short as a function of time: `frame(seconds)` draws one picture, `film.cjs` calls it.
// Cut on the music: 120 beats a minute. The last picture runs into the first, so that it plays round and round.
import {World, PLACE, clamp, mix} from './world.js';
import {THREE} from '../../car.js';

const $ = id => document.getElementById(id), world = new World($('city'), 1080, 1920);
const ease = t => { t = clamp(t); return t * t * (3 - 2 * t); }, out = t => 1 - (1 - clamp(t)) ** 3;
const back = t => { t = clamp(t); return 1 + 2.3 * (t - 1) ** 3 + 1.3 * (t - 1) ** 2; };
const {lane: LANE, goal: G, parked: PARKED, bay: BAY} = PLACE, {pin, space, reds, hero} = world;

// The phone, six metres high, with the real recording on its screen.
const H = 6, W = H * 7.16 / 14.96, STOP = 6, PHONE = STOP + 17;
const round = (w, h, r) => { const s = new THREE.Shape(), x = w / 2, y = h / 2; s.moveTo(-x + r, -y); s.lineTo(x - r, -y); s.absarc(x - r, -y + r, r, -Math.PI / 2, 0); s.lineTo(x, y - r); s.absarc(x - r, y - r, r, 0, Math.PI / 2); s.lineTo(-x + r, y); s.absarc(-x + r, y - r, r, Math.PI / 2, Math.PI); s.lineTo(-x, -y + r); s.absarc(-x + r, -y + r, r, Math.PI, Math.PI * 1.5); return s; };
const phone = new THREE.Group(), screen = new THREE.Texture(); screen.colorSpace = THREE.SRGBColorSpace; screen.anisotropy = 8;
{
  const body = new THREE.ExtrudeGeometry(round(W - .1, H - .1, .42), {depth: .2, bevelSize: .05, bevelThickness: .05, bevelSegments: 6, curveSegments: 24});
  const part = (g, m, z) => { const o = new THREE.Mesh(g, m); o.position.z = z; o.castShadow = true; phone.add(o); return o; };
  part(body, new THREE.MeshStandardMaterial({color: 0x9fb0c8, metalness: .9, roughness: .25}), -.15);
  part(new THREE.ShapeGeometry(round(W - .07, H - .07, .44), 24), new THREE.MeshBasicMaterial({color: 0x04060b}), .157);
  const glass = new THREE.ShapeGeometry(round(W - .22, H - .22, .37), 24), at = glass.attributes.position, uv = glass.attributes.uv;
  for (let i = 0; i < at.count; i++) uv.setXY(i, at.getX(i) / (W - .22) + .5, at.getY(i) / (H - .22) + .5);
  part(glass, new THREE.MeshBasicMaterial({map: screen, toneMapped: false, fog: false}), .162).castShadow = false;
  world.scene.add(phone);
}
const pictures = new Map();
async function film(clip, share) {
  const list = window.clips[clip], src = list[Math.round(clamp(share) * (list.length - 1))];
  if (!pictures.has(src)) { const image = new Image(); image.src = src; await image.decode(); pictures.set(src, image); }
  if (screen.image !== pictures.get(src)) { screen.image = pictures.get(src); screen.needsUpdate = true; }
}

function words(html, since) {
  const e = $('words'); if (e.dataset.html !== html) { e.dataset.html = html; e.innerHTML = html; }
  e.style.transform = `scale(${mix(1.06, 1, out(since / .16))})`; e.style.opacity = html ? 1 : 0;
}
const shown = (id, k) => { $(id).style.opacity = k; $(id).style.visibility = k > 0 ? 'visible' : 'hidden'; };
/** Red pins on the full spaces, `land` seconds after the first one fell. */
function full(from, land) {
  reds.forEach((r, i) => { const k = back((land - i * .1) / .36); r.visible = land > i * .1; r.position.set(i % 2 ? PARKED : -PARKED, 1.7 + (1 - k) * 7, from + i * BAY * .75); r.scale.setScalar(.62); });
}
function chase(z) { world.drive(z); world.look(-.7, 3.9, z - 10.5, -.9, 1.7, z + 9, 44); }

const LAPS = [2, 3, 8, 19];
window.frame = async t => {
  pin.visible = phone.visible = false; space.material.opacity = 0; for (const r of reds) r.visible = false; world.glow.visible = true;
  let shade = 1, levels = 0, note = 0, end = 0;
  if (t < 2) { // the question, already there in the first picture
    chase(-6 + t * 8); full(4, t + .55);
    words('כמה סיבובים<br>בשביל חניה אחת?', 1);
  } else if (t < 4) { // four laps, one on every beat
    const i = Math.floor((t - 2) / .5 + 1e-6), u = t - 2 - i * .5, z = [-18, 2, 12, -4][i] + u * 11;
    world.drive(z); full(z - 6, 9);
    if (i === 0) world.look(LANE + 3.9, 1.2, z + 8.4, LANE - .5, 1.9, z - 1, 46);
    if (i === 1) { world.look(-.6, 25, z - .2, -.6, 0, z + 1.7, 40); for (const r of reds) r.visible = false; }
    if (i === 2) world.look(LANE + 2.4, .75, z - 5.6, LANE - .5, 1.9, z + 6, 54);
    if (i === 3) world.look(.4, 9, z + 15, -.6, 2.6, z - 2, 40);
    words(`סיבוב<b>${LAPS[i]}</b>`, u);
  } else if (t < 11) { // the phone lands on the road, and the car stops in front of it
    const u = t - 4, z = mix(-3, STOP, out(u / .9)); world.drive(z);
    phone.visible = true;
    const fall = clamp(u / .26) ** 2, shake = u > .26 ? Math.exp(-(u - .26) * 7) * Math.sin(u * 70) : 0;
    phone.position.set(-.3, H / 2 + .05 + (1 - fall) * 16, PHONE); phone.rotation.set(0, Math.PI + mix(.5, 0, out(u / 2)) + .16 * Math.sin((u - 2) * .75), 0);
    const near = ease((u - .95) / .95), into = ease((t - 10.15) / .85) ** 1.5;
    const d = mix(mix(z - 10.5, PHONE - 15.5 + (t - 6) * .22, near), PHONE - 2.35, into);
    world.look(mix(mix(-.7, .1, near), -.3, into), mix(mix(3.9, 3.9, near), 3.06, into) + shake * .25, d, mix(mix(-.9, -.3, near), -.3, into), mix(mix(2.6, 4.02, near), 3.06, into) + shake * .1, PHONE, mix(44, 38, near));
    if (into > .5) phone.rotation.y = mix(phone.rotation.y, Math.PI, (into - .5) * 2);
    if (t < 9) await film('lobby', (t - 4.6) / 4.4); else await film('drive', (t - 9) * .24);
    if (t < 6) words('די להסתובב.', u - .26); else if (t < 9) words('רואים איפה<br>יש מקום', t - 6); else words('ונוסעים<br>ישר לשם', t - 9);
    if (t < 4.26) words('', 1);
    if (t > 10.35) $('words').style.opacity = 1 - clamp((t - 10.35) / .15);
    levels = t >= 6.5 && t < 9 ? 1 : 0; note = t >= 5.9 && t < 10.3 ? 1 : 0; shade = mix(1, .0, clamp((t - 10.2) / .3)) * mix(1, .55, near);
    [...$('levels').children].forEach((e, i) => { e.style.opacity = out((t - 6.5 - i * .5) / .15); });
  } else if (t < 12) { // the same picture as on the phone, but real
    const u = t - 11, z = G - 26 + u * 9; world.drive(z);
    world.look(LANE + .1 - u * .6, 9 + u * 2.5, z - 8.6 - u * 1.6, LANE + .12 - u * .5, .7 + u * .9, z + u * 1.2, 40);
    words('ונוסעים<br>ישר לשם', u); shade = clamp(u / .15);
  } else if (t < 17) { // one free space, and the car takes it
    const u = (t - 12) * 1.35, a = ease(u / 3.5), v = Math.max(0, t - 14.5);
    world.park(clamp((u - .5) / 2.05));
    world.look(mix(3.2, 5.8, a) + v * .5, mix(15, 5.4, a) + v * .35, mix(G - 15, G + 9.5, a) + v * .3, mix(-2.6, PARKED + .8, a), mix(-.2, 1.9, a) + .9 * Math.sin(a * Math.PI), mix(G - 1.5, G, a), mix(42, 44, a));
    space.material.opacity = out(u / .3) * (.62 + .25 * Math.sin(u * 12)) * (1 - clamp((u - 2.3) / .4));
    const k = back((u - .1) / .55); pin.visible = u > .1;
    pin.position.set(PARKED, .2 + (1 - k) * 12 + ease((u - 1.5) / .8) * 1.75, G); pin.scale.setScalar(.8);
    words(t < 13 ? '' : 'וחונים.', t - 13); shade = clamp((t - 12.9) / .2);
    end = clamp((t - 14.5) / .18);
    if (end) words('', 1);
    $('tile').style.transform = `translateY(${(1 - back((t - 14.5) / .4)) * -260}px)`;
    shown('name', out((t - 14.85) / .25)); $('dash').style.clipPath = `inset(0 0 0 ${100 - 100 * out((t - 15) / .5)}%)`; shown('soon', out((t - 15.3) / .25));
  } else { // back on the road, up to the first picture
    chase(-6 + (t - 18) * 8); full(4, .55 + (t - 18)); end = 1 - clamp((t - 17) / .25);
    words('כמה סיבובים<br>בשביל חניה אחת?', t - 17.5); if (t < 17.5) words('', 1);
    shade = clamp((t - 17.3) / .2);
  }
  const {x, z} = world.camera.position; pin.lookAt(x, pin.position.y, z); pin.rotation.y += .3 * Math.sin(t * 2);
  for (const r of reds) r.lookAt(x, r.position.y, z);
  shown('shade', shade); shown('levels', levels); shown('note', note * .8); shown('end', end);
  world.render();
};
window.LENGTH = 18; window.ready = true;
