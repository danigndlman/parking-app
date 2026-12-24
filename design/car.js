// The car, modelled in metres: x to the right, y up, z towards the front.
import * as THREE from './lib/three.module.min.js';
export {THREE};
export const COLORS = {sun: 0xffb400, coral: 0xe8432e, mint: 0x17a67f, sky: 0x1f6fe0, pearl: 0xe9edf2};

const mix = (a, b, t) => a + (b - a) * t;
const smooth = (a, b, x) => { const t = Math.min(1, Math.max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t); };
const power = (v, p) => Math.sign(v) * Math.abs(v) ** p;
/** Reads a smooth curve through [position, value] points. */
const curve = points => x => {
  let i = 0;
  while (i < points.length - 2 && x > points[i + 1][0]) i++;
  const [a, b] = [points[i], points[i + 1]];
  return mix(a[1], b[1], smooth(a[0], b[0], x));
};

// Lower body: rounded outlines stacked from the sill to the bonnet, then closed over the top.
const top = curve([[-2.1, .9], [-1.75, 1.0], [.7, .97], [1.75, .84], [2.12, .7]]);
const SIDE = .72;
function bodyPoint(turn, level) {
  const c = Math.cos(turn), s = Math.sin(turn);
  const up = Math.min(1, level / SIDE), over = Math.max(0, (level - SIDE) / (1 - SIDE));
  const inset = .1 * (1 - smooth(0, .22, up)) ** 2 + .035 * smooth(.62, 1, up) + .02 * (1 - smooth(.3, .62, up));
  const wide = .92 - inset, front = 2.12 - inset * 1.6 - .1 * smooth(.45, 1, up), back = 2.06 - inset * 1.3 - .06 * smooth(.6, 1, up);
  let x = power(c, 2 / 6) * wide, z = power(s, 2 / 6.5) * (s > 0 ? front : back);
  // The nose and the tail narrow a little, and the wheels sit under fuller wings.
  x *= 1 - .13 * smooth(1.6, 2.15, z) - .08 * smooth(1.6, 2.1, -z);
  x *= 1 + .025 * Math.exp(-(((Math.abs(z) - 1.25) / .42) ** 2)) * smooth(.25, .7, up);
  const edge = Math.sin(over * Math.PI / 2), keep = 1 - .13 * edge - Math.max(0, over - .35) / .65 * .87;
  if (over > 0) { x *= keep; z *= keep; }
  const y = mix(.27, top(z) - .07, up) + .07 * edge + .03 * edge * (1 - (x / .9) ** 2);
  return new THREE.Vector3(x, y, z);
}

// Cabin: outlines from the waist to the roof. The screens lean, the sides less so.
const WALL = .74;
function cabinPoint(turn, level) {
  const c = Math.cos(turn), s = Math.sin(turn);
  const up = Math.min(1, level / WALL), over = Math.max(0, (level - WALL) / (1 - WALL));
  const wide = mix(.8, .63, up ** 1.15), front = mix(1.02, .14, up ** .92), back = mix(1.82, 1.34, up ** 1.5);
  let x = power(c, 2 / 5.5) * wide, z = power(s, 2 / 4.6) * (front + back) / 2 + (front - back) / 2;
  z -= .1 * (s > 0 ? (c * c) : 0) * (1 - up);
  const edge = Math.sin(over * Math.PI / 2), keep = 1 - .1 * edge - Math.max(0, over - .3) / .7 * .9;
  if (over > 0) { x *= keep; z = (z + .6) * keep - .6; }
  return new THREE.Vector3(x, mix(.93, 1.4, up) + .055 * edge + .03 * edge * (1 - (x / .63) ** 2), z);
}

/** Builds one smooth skin and gives each patch the material that `pick` names. */
function skin(point, turns, levels, pick, materials, group) {
  const at = [], normal = [], n = turns.length;
  for (const l of levels) for (const a of turns) {
    const e = 1e-3, p = point(a, l), low = l > 1 - e;
    const u = point(a + e, l).sub(point(a - e, l)), v = point(a, low ? l : l + e).sub(point(a, Math.max(0, l - e)));
    const q = v.cross(u).normalize(); if (!isFinite(q.x) || q.lengthSq() < .5) q.set(0, 1, 0);
    at.push(p); normal.push(q);
  }
  const parts = {};
  for (let j = 0; j < levels.length - 1; j++) for (let i = 0; i < n; i++) {
    const k = (i + 1) % n, a = j * n + i, b = j * n + k, c = a + n, d = b + n;
    const mid = at[a].clone().add(at[d]).multiplyScalar(.5);
    const out = (parts[pick(mid, (levels[j] + levels[j + 1]) / 2, Math.abs(Math.cos(turns[i] + Math.PI / n)))] ??= {p: [], n: []});
    for (const t of [a, c, b, b, c, d]) { out.p.push(...at[t].toArray()); out.n.push(...normal[t].toArray()); }
  }
  for (const [name, part] of Object.entries(parts)) {
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.Float32BufferAttribute(part.p, 3));
    g.setAttribute('normal', new THREE.Float32BufferAttribute(part.n, 3));
    group.add(new THREE.Mesh(g, materials[name]));
  }
}

export function makeCar(color) {
  const car = new THREE.Group(), std = (c, r, m = 0) => new THREE.MeshStandardMaterial({color: c, roughness: r, metalness: m});
  const paint = new THREE.MeshPhysicalMaterial({color: COLORS[color], roughness: .38, metalness: .12, clearcoat: 1, clearcoatRoughness: .06});
  const materials = {
    paint, glass: std(0x0d1522, .06, .55), dark: std(0x171b22, .72), black: std(0x0b0d11, .3, .2), rim: std(0xc9d0d9, .24, .85),
    plate: std(0xffc91f, .6), lamp: new THREE.MeshBasicMaterial({color: 0xfff7e2}), tail: new THREE.MeshBasicMaterial({color: 0xff2a1c}),
  };
  const turns = [], N = 132;
  for (let i = 0; i < N; i++) turns.push((i + .5) / N * Math.PI * 2);
  const steps = (...stops) => stops.slice(1).flatMap(([to, count], i) => Array.from({length: count}, (_, k) => mix(stops[i][0], to, k / count))).concat(stops.at(-1)[0]);
  const S = SIDE;
  skin(bodyPoint, turns, steps([0], [.12 * S, 3], [.3 * S, 2], [.44 * S, 2], [.6 * S, 2], [.7 * S, 1], [.86 * S, 3], [S, 3], [.82, 5], [1, 5]), (p, l, c) => {
    const u = l / S;
    if (u < .12) return 'black';
    if (p.z > 0 && c < .55) {
      if (u > .7 && u < .86 && c > .1) return 'lamp';
      if (u > .7 && u < .86 && c <= .1) return 'black';
      if (u > .12 && u < .44 && c < .24) return 'black';
    }
    if (p.z < 0 && c < .6) {
      if (u > .7 && u < .86) return c > .06 ? 'tail' : 'black';
      if (u < .3 && c < .3) return 'dark';
    }
    return 'paint';
  }, materials, car);
  const W = WALL;
  skin(cabinPoint, turns, steps([0], [.1 * W, 1], [.9 * W, 8], [W, 2], [.83, 4], [1, 5]), (p, l, c) => {
    if (l > .9 * W) return l > .83 ? 'glass' : 'paint';
    if (p.z > -.4 ? c > .62 && c < .8 : c > .66 && c < .93) return 'paint'; // the screen pillars
    return 'glass';
  }, materials, car);

  const add = (g, m, x, y, z) => { const o = new THREE.Mesh(g, materials[m]); o.position.set(x, y, z); car.add(o); return o; };
  const box = (w, h, d, m, x, y, z, r = .02) => {
    const s = new THREE.Shape(), a = w / 2 - r, b = h / 2 - r;
    s.moveTo(-a, -b); s.lineTo(a, -b); s.lineTo(a, b); s.lineTo(-a, b); s.closePath();
    const deep = Math.max(.004, d - 2 * r), g = new THREE.ExtrudeGeometry(s, {depth: deep, bevelSize: r, bevelThickness: r, bevelSegments: 3});
    g.translate(0, 0, -deep / 2); return add(g, m, x, y, z);
  };
  // Door lines follow the skin of the body.
  const sideAt = (point, z, level) => { let a = 0, b = Math.PI / 2 * Math.sign(z || 1); for (let i = 0; i < 30; i++) { const m = (a + b) / 2; Math.abs(point(m, level).z) < Math.abs(z) ? a = m : b = m; } return point(a, level); };
  for (const side of [1, -1]) {
    const seam = (point, z, from, to, half) => {
      const p = [], n = [];
      for (let i = 0; i < 14; i++) {
        const q = [i, i + 1].map(k => sideAt(point, z, mix(from, to, k / 14)));
        const v = (o, d) => [side * (o.x + .004), o.y, z + d * side];
        for (const [o, d] of [[q[0], half], [q[0], -half], [q[1], half], [q[1], half], [q[0], -half], [q[1], -half]]) { p.push(...v(o, d)); n.push(side, 0, 0); }
      }
      const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(p, 3)); g.setAttribute('normal', new THREE.Float32BufferAttribute(n, 3));
      car.add(new THREE.Mesh(g, materials.black));
    };
    seam(bodyPoint, .72, .13 * S, S, .006); seam(bodyPoint, -.36, .13 * S, S, .006); seam(bodyPoint, -1.32, .62 * S, S, .006);
    seam(cabinPoint, -.42, 0, .9 * W, .045);
    for (const z of [-.2, -1.1]) box(.035, .035, .2, 'rim', side * .912, .83, z, .014);
    // Mirror on a short arm.
    const mirror = add(new THREE.SphereGeometry(1, 18, 12), 'paint', side * .98, 1.03, .7); mirror.scale.set(.12, .075, .075);
    const arm = add(new THREE.SphereGeometry(1, 10, 8), 'black', side * .87, .985, .7); arm.scale.set(.1, .025, .04);
    for (const z of [-1.25, 1.27]) {
      const turnOut = g => { g.rotateZ(-Math.PI / 2 * side); return g; };
      // The dark wheel well is only its upper half, so that nothing shows under the sill.
      const well = new THREE.CylinderGeometry(.42, .42, .3, 36, 1, false, 0, Math.PI); well.rotateZ(Math.PI / 2);
      add(well, 'black', side * .795, .33, z);
      const flare = new THREE.TorusGeometry(.43, .028, 8, 36, Math.PI); flare.rotateY(Math.PI / 2);
      add(flare, 'paint', side * .935, .33, z);
      const tyre = new THREE.LatheGeometry([[.235, -.11], [.33, -.115], [.355, -.085], [.36, 0], [.355, .085], [.33, .115], [.235, .11]].map(q => new THREE.Vector2(...q)), 40);
      add(turnOut(tyre), 'dark', side * .858, .36, z);
      add(turnOut(new THREE.CylinderGeometry(.24, .24, .16, 36)), 'black', side * .858, .36, z);
      const ring = new THREE.TorusGeometry(.232, .016, 8, 40); ring.rotateY(Math.PI / 2); add(ring, 'rim', side * .967, .36, z);
      for (let i = 0; i < 10; i++) {
        const a = Math.floor(i / 2) * Math.PI * 2 / 5 + (i % 2 ? .17 : -.17), spoke = new THREE.BoxGeometry(.026, .2, .034);
        spoke.translate(0, .125, 0); spoke.rotateX(a); add(spoke, 'rim', side * .958, .36, z);
      }
      add(turnOut(new THREE.CylinderGeometry(.05, .058, .05, 20)), 'rim', side * .962, .36, z);
    }
  }
  box(.52, .115, .03, 'plate', 0, .5, 2.115, .008); box(.52, .115, .03, 'plate', 0, .62, -2.065, .008);
  car.userData.paint = paint;
  return car;
}
export function light(scene, night) {
  scene.add(new THREE.HemisphereLight(night ? 0x9db4ff : 0xffffff, night ? 0x3a4670 : 0xb9c0c8, night ? 2.2 : 1.5));
  const sun = new THREE.DirectionalLight(night ? 0xbfd0ff : 0xfff3dd, night ? 2.4 : 2.9);
  sun.position.set(-3, 6, 2); scene.add(sun);
  const back = new THREE.DirectionalLight(0xffffff, .9); back.position.set(3, 3, -5); scene.add(back);
}

let shadowTexture;
export function shadow() {
  if (!shadowTexture) {
    const c = document.createElement('canvas'); c.width = c.height = 128;
    const g = c.getContext('2d'), q = g.createRadialGradient(64, 64, 20, 64, 64, 64);
    q.addColorStop(0, 'rgba(8,16,36,.55)'); q.addColorStop(1, 'rgba(8,16,36,0)');
    g.fillStyle = q; g.fillRect(0, 0, 128, 128); shadowTexture = new THREE.CanvasTexture(c);
  }
  const m = new THREE.Mesh(new THREE.PlaneGeometry(2.9, 5.4), new THREE.MeshBasicMaterial({map: shadowTexture, transparent: true, depthWrite: false}));
  m.rotation.x = -Math.PI / 2; m.position.y = .03; return m;
}

// A studio view of the car beside a blue and white kerb.
export class Stage {
  constructor(canvas) {
    this.renderer = new THREE.WebGLRenderer({canvas, antialias: true, alpha: true});
    const sky = new THREE.Scene(), pane = (c, w, h, x, y, z) => { const m = new THREE.Mesh(new THREE.PlaneGeometry(w, h), new THREE.MeshBasicMaterial({color: c, side: THREE.DoubleSide})); m.position.set(x, y, z); m.lookAt(0, 0, 0); sky.add(m); };
    sky.background = new THREE.Color(0x8fa3b8); pane(0xffffff, 9, 4, 0, 7, 1); pane(0xffffff, 2, 5, -8, 3, 2); pane(0xffffff, 2, 5, 7, 3, 5); pane(0x3a4656, 30, 30, 0, -4, 0);
    this.sky = new THREE.PMREMGenerator(this.renderer).fromScene(sky, .03).texture;
    this.camera = new THREE.PerspectiveCamera(24, 1, .1, 200);
    this.angle = .75; this.color = 'sun'; this.enter = 0;
    let x = null;
    canvas.addEventListener('pointerdown', e => { x = e.clientX; canvas.setPointerCapture(e.pointerId); });
    canvas.addEventListener('pointermove', e => { if (x !== null) { this.angle += (e.clientX - x) * .01; x = e.clientX; } });
    canvas.addEventListener('pointerup', () => x = null);
    canvas.addEventListener('pointercancel', () => x = null);
  }
  set(color, night, kerb) {
    this.scene = new THREE.Scene(); light(this.scene, night); this.scene.environment = this.sky; this.scene.environmentIntensity = night ? .5 : .8;
    this.turn = new THREE.Group(); this.car = makeCar(color); this.turn.add(this.car, shadow());
    this.scene.add(this.turn); this.kerb = kerb;
    if (kerb) {
      const g = new THREE.BoxGeometry(.28, .2, .97);
      for (let i = -9; i < 10; i++) {
        const b = new THREE.Mesh(g, new THREE.MeshStandardMaterial({color: i % 2 ? 0x0b5bd3 : 0xffffff, roughness: .8}));
        b.position.set(1.45, .1, i); this.turn.add(b);
      }
    }
  }
  render(dt, still) {
    const c = this.renderer.domElement, w = c.clientWidth, h = c.clientHeight;
    if (!w || !this.scene) return;
    const d = Math.min(2, devicePixelRatio || 1);
    if (this.w !== w || this.h !== h) { this.w = w; this.h = h; this.renderer.setPixelRatio(d); this.renderer.setSize(w, h, false); this.camera.aspect = w / h; this.camera.updateProjectionMatrix(); }
    this.enter = still ? 1 : Math.min(1, this.enter + dt / 1.1);
    const ease = 1 - (1 - this.enter) ** 3;
    if (!this.kerb && !still) this.angle += dt * .35;
    this.turn.rotation.y = this.angle; this.car.position.z = this.kerb ? -7 * (1 - ease) : 0;
    const far = Math.max(11.5, 14 / this.camera.aspect);
    this.camera.position.set(0, far * .27, far); this.camera.lookAt(0, .62, 0);
    this.renderer.render(this.scene, this.camera);
  }
}
