// The street of the advert: a blue evening city in the colours of the logo.
import {THREE, makeCar, light, shadow} from '../../car.js';

const BAY = 5.9, KERB = -5.4, PARKED = -4.25, LANE = -1.75, HERO_BAY = 7;
const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
const mix = (a, b, t) => a + (b - a) * t;
const ease = t => t * t * (3 - 2 * t);

/** Joins the parts of a car that share a material, so that a full street stays quick to draw. */
function parts(color) {
  const car = makeCar(color), lists = new Map();
  car.updateMatrixWorld(true);
  car.traverse(o => {
    if (!o.isMesh) return;
    const g = (o.geometry.index ? o.geometry.toNonIndexed() : o.geometry.clone()).applyMatrix4(o.matrixWorld);
    if (!lists.has(o.material)) lists.set(o.material, []);
    lists.get(o.material).push(g);
  });
  return [...lists].map(([material, list]) => {
    const g = new THREE.BufferGeometry();
    for (const name of ['position', 'normal']) {
      const all = new Float32Array(list.reduce((n, x) => n + x.attributes[name].array.length, 0));
      let at = 0;
      for (const x of list) { all.set(x.attributes[name].array, at); at += x.attributes[name].array.length; }
      g.setAttribute(name, new THREE.BufferAttribute(all, 3));
    }
    return {geometry: g, material, isPaint: material === car.userData.paint};
  });
}

function pin(color) {
  const s = new THREE.Shape(), r = 1;
  s.moveTo(0, -1.64); s.bezierCurveTo(-.32, -1.28, -1, -.55, -1, 0); s.absarc(0, 0, r, Math.PI, 0, true); s.bezierCurveTo(1, -.55, .32, -1.28, 0, -1.64);
  const g = new THREE.ExtrudeGeometry(s, {depth: .34, bevelSize: .06, bevelThickness: .06, bevelSegments: 4, curveSegments: 40});
  g.translate(0, 1.64, -.17);
  const group = new THREE.Group();
  group.add(new THREE.Mesh(g, new THREE.MeshStandardMaterial({color, roughness: .35, emissive: color, emissiveIntensity: .35})));
  const disc = new THREE.Mesh(new THREE.CylinderGeometry(.63, .63, .5, 48).rotateX(Math.PI / 2), new THREE.MeshBasicMaterial({color: 0xffffff}));
  disc.position.y = 1.64; group.add(disc);
  group.userData.materials = [group.children[0].material];
  return group;
}

export class World {
  constructor(canvas, w, h) {
    this.renderer = new THREE.WebGLRenderer({canvas, antialias: true, preserveDrawingBuffer: true});
    this.renderer.setSize(w, h, false);
    this.renderer.toneMapping = THREE.NeutralToneMapping; this.renderer.toneMappingExposure = .95;
    const s = this.scene = new THREE.Scene();
    s.background = new THREE.Color(0x0a3f96); s.fog = new THREE.Fog(0x0a3f96, 34, 105);
    const sky = new THREE.Scene(), pane = (c, pw, ph, x, y, z) => { const m = new THREE.Mesh(new THREE.PlaneGeometry(pw, ph), new THREE.MeshBasicMaterial({color: c, side: THREE.DoubleSide})); m.position.set(x, y, z); m.lookAt(0, 0, 0); sky.add(m); };
    sky.background = new THREE.Color(0x4a78c4); pane(0xffffff, 9, 4, 0, 7, 1); pane(0xffd9b0, 3, 5, -8, 3, 2); pane(0xffffff, 2, 5, 7, 3, 5); pane(0x0b2a5e, 30, 30, 0, -4, 0);
    s.environment = new THREE.PMREMGenerator(this.renderer).fromScene(sky, .03).texture; s.environmentIntensity = .75;
    light(s, false);
    this.camera = new THREE.PerspectiveCamera(38, w / h, .1, 300);
    this.ground(); this.city(); this.cars();
    this.hero = new THREE.Group();
    for (const p of parts('sun')) this.hero.add(new THREE.Mesh(p.geometry, p.material));
    this.hero.add(shadow()); s.add(this.hero);
    const beam = document.createElement('canvas'); beam.width = 128; beam.height = 256;
    const q = beam.getContext('2d'), grad = q.createLinearGradient(0, 256, 0, 0); grad.addColorStop(0, 'rgba(255,240,200,.75)'); grad.addColorStop(1, 'rgba(255,240,200,0)');
    q.fillStyle = grad; q.beginPath(); q.moveTo(38, 256); q.lineTo(90, 256); q.lineTo(128, 0); q.lineTo(0, 0); q.fill();
    const glow = new THREE.Mesh(new THREE.PlaneGeometry(4.6, 9), new THREE.MeshBasicMaterial({map: new THREE.CanvasTexture(beam), transparent: true, depthWrite: false, blending: THREE.AdditiveBlending}));
    glow.rotation.set(-Math.PI / 2, 0, Math.PI); glow.position.set(0, .05, 6.4); this.hero.add(glow); this.glow = glow;
    this.space = new THREE.Mesh(new THREE.PlaneGeometry(2.3, BAY - .3), new THREE.MeshBasicMaterial({color: 0x1fd07c, transparent: true, opacity: 0}));
    this.space.rotation.x = -Math.PI / 2; this.space.position.set(PARKED, .04, HERO_BAY * BAY); s.add(this.space);
    this.pin = pin(0x18a866); s.add(this.pin);
    this.reds = Array.from({length: 9}, (_, i) => { const p = pin(0xe03a30); p.scale.setScalar(.6); s.add(p); p.position.set(i % 2 ? PARKED : -PARKED, 0, (i - 1) * BAY * .5 * 2); return p; });
  }
  box(w, h, d, color, x, y, z, extra = {}) {
    const m = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), new THREE.MeshStandardMaterial({color, roughness: .9, ...extra}));
    m.position.set(x, y, z); this.scene.add(m); return m;
  }
  ground() {
    this.box(400, .1, 500, 0x0c2f6e, 0, -.05, 60);
    for (const side of [1, -1]) {
      this.box(9, .22, 500, 0x4d7fd0, side * (-KERB + 4.6), .06, 60);
      const n = 190, blocks = new THREE.InstancedMesh(new THREE.BoxGeometry(.34, .26, 1.18), new THREE.MeshStandardMaterial({roughness: .7}), n), m = new THREE.Matrix4();
      for (let i = 0; i < n; i++) { m.setPosition(side * -KERB, .13, (i - 50) * 1.2); blocks.setMatrixAt(i, m); blocks.setColorAt(i, new THREE.Color(i % 2 ? 0x0b62dc : 0xffffff)); }
      this.scene.add(blocks);
    }
    const dashes = new THREE.InstancedMesh(new THREE.PlaneGeometry(.26, 2.6).rotateX(-Math.PI / 2), new THREE.MeshBasicMaterial({color: 0xff7a14}), 60), m = new THREE.Matrix4();
    for (let i = 0; i < 60; i++) { m.setPosition(0, .02, (i - 12) * 4.6); dashes.setMatrixAt(i, m); }
    this.scene.add(dashes);
    const lines = new THREE.InstancedMesh(new THREE.PlaneGeometry(2.4, .12).rotateX(-Math.PI / 2), new THREE.MeshBasicMaterial({color: 0xffffff}), 90);
    for (let i = 0; i < 90; i++) { m.setPosition(i % 2 ? PARKED : -PARKED, .021, (Math.floor(i / 2) - 10.5) * BAY); lines.setMatrixAt(i, m); }
    this.scene.add(lines);
  }
  city() {
    let seed = 7; const rnd = () => (seed = seed * 16807 % 2147483647) / 2147483647;
    const c = document.createElement('canvas'); c.width = 256; c.height = 512; const g = c.getContext('2d');
    g.fillStyle = '#000'; g.fillRect(0, 0, 256, 512);
    for (let y = 0; y < 8; y++) for (let x = 0; x < 4; x++) { const v = rnd(); g.fillStyle = v > .62 ? '#ffd79a' : v > .4 ? '#6b90cf' : '#16305f'; g.fillRect(14 + x * 62, 16 + y * 62, 40, 36); }
    const lit = new THREE.CanvasTexture(c); lit.colorSpace = THREE.SRGBColorSpace; lit.anisotropy = 8;
    for (const side of [1, -1]) for (let i = -5; i < 17; i++) {
      const h = 9 + rnd() * 13, w = 9.6, color = [0x1c56b4, 0x2b6bd0, 0x123f8e, 0x3b7ce0][Math.floor(rnd() * 4)];
      this.box(9, h, w, color, side * (14.2 + rnd() * .8), h / 2, i * 10.4, {emissive: 0xffffff, emissiveMap: lit, emissiveIntensity: .55});
    }
    // Round trees and lamps along the pavement.
    const crown = new THREE.InstancedMesh(new THREE.IcosahedronGeometry(1.15, 3), new THREE.MeshStandardMaterial({color: 0x1a6f8c,roughness: .9}), 40), trunk = new THREE.InstancedMesh(new THREE.CylinderGeometry(.11, .14, 2.2), new THREE.MeshStandardMaterial({color: 0x0a2350}), 40), m = new THREE.Matrix4();
    for (let i = 0; i < 40; i++) { const x = (i % 2 ? 1 : -1) * 7, z = (Math.floor(i / 2) - 3) * 11.8 + 3; m.setPosition(x, 3, z); crown.setMatrixAt(i, m); m.setPosition(x, 1.1, z); trunk.setMatrixAt(i, m); }
    this.scene.add(crown, trunk);
  }
  cars() {
    const colors = [0xe9edf2, 0x8fa6c6, 0x1f6fe0, 0x24334d, 0xc9d3e0, 0x5d7396], spots = [];
    for (let i = -8; i < 26; i++) for (const side of [1, -1]) if (!(i === HERO_BAY && side < 0)) spots.push([side, i]);
    const m = new THREE.Matrix4(), turn = new THREE.Quaternion(), up = new THREE.Vector3(0, 1, 0);
    const place = (mesh, y = 0) => { spots.forEach(([side, i], k) => { turn.setFromAxisAngle(up, side > 0 ? Math.PI : 0); m.compose(new THREE.Vector3(side * -PARKED + ((k * 37) % 7 - 3) * .02, y, i * BAY + ((k * 53) % 9 - 4) * .05), turn, new THREE.Vector3(1, 1, 1)); mesh.setMatrixAt(k, m); }); mesh.frustumCulled = false; this.scene.add(mesh); };
    for (const p of parts('pearl')) {
      const material = p.material.clone(); if (p.isPaint) material.color.set(0xffffff);
      const mesh = new THREE.InstancedMesh(p.geometry, material, spots.length); place(mesh);
      if (p.isPaint) spots.forEach((_, k) => mesh.setColorAt(k, new THREE.Color(colors[(k * 5 + (k >> 2)) % 6])));
    }
    const blob = shadow(); place(new THREE.InstancedMesh(blob.geometry.clone().rotateX(-Math.PI / 2), blob.material, spots.length), .03);
  }
  look(x, y, z, tx, ty, tz, fov = 38) { const c = this.camera; c.position.set(x, y, z); c.fov = fov; c.updateProjectionMatrix(); c.lookAt(tx, ty, tz); }

  /** Where the hero car is, `u` from 0 (passing by) to 1 (in the bay). */
  park(u) {
    const goal = HERO_BAY * BAY, zs = goal - 17;
    // Forward into a long gap: along the lane, then a soft S into the bay.
    const t = 1 - (1 - u) ** 2.2, z = mix(zs, goal, t), side = x => { const k = ease(clamp((x - zs - 6) / 10)); return mix(LANE, PARKED, k); };
    this.hero.position.set(side(z), 0, z);
    this.hero.rotation.y = Math.atan2(side(z + .1) - side(z - .1), .2);
  }
  drive(z) { this.hero.position.set(LANE, 0, z); this.hero.rotation.y = 0; }

  render() { this.renderer.render(this.scene, this.camera); }
}
export const PLACE = {goal: HERO_BAY * BAY, parked: PARKED, lane: LANE, bay: BAY};
export {clamp, mix, ease};
