// The car, modelled in metres: x to the right, y up, z towards the front.
import * as THREE from './lib/three.module.min.js';
export {THREE};
export const COLORS = {sun: 0xffb400, coral: 0xe8432e, mint: 0x17a67f, sky: 0x1f6fe0, pearl: 0xe9edf2};

function slab(points, width, bevel, material) {
  const shape = new THREE.Shape();
  shape.moveTo(...points[0]);
  for (const p of points.slice(1)) p.length === 2 ? shape.lineTo(...p) : shape.quadraticCurveTo(...p);
  shape.closePath();
  const g = new THREE.ExtrudeGeometry(shape, {depth: width - 2 * bevel, bevelEnabled: true, bevelSize: bevel, bevelThickness: bevel, bevelSegments: 4, curveSegments: 14});
  g.translate(0, 0, -(width - 2 * bevel) / 2);
  g.rotateY(-Math.PI / 2);
  return new THREE.Mesh(g, material);
}

export function makeCar(color) {
  const car = new THREE.Group();
  const paint = new THREE.MeshStandardMaterial({color: COLORS[color], roughness: .24, metalness: .25});
  const glass = new THREE.MeshStandardMaterial({color: 0x16243a, roughness: .12, metalness: .4});
  const dark = new THREE.MeshStandardMaterial({color: 0x1b2029, roughness: .8});
  const rim = new THREE.MeshStandardMaterial({color: 0xd5dbe3, roughness: .35, metalness: .5});
  const glow = c => new THREE.MeshBasicMaterial({color: c});
  const box = (w, h, d, m, x, y, z, round = .04) => {
    const s = new THREE.Shape(), a = w / 2 - round, b = h / 2 - round;
    s.moveTo(-a, -b); s.lineTo(a, -b); s.lineTo(a, b); s.lineTo(-a, b); s.closePath();
    const g = new THREE.ExtrudeGeometry(s, {depth: Math.max(.01, d - 2 * round), bevelSize: round, bevelThickness: round, bevelSegments: 3});
    g.translate(0, 0, -Math.max(.01, d - 2 * round) / 2);
    const mesh = new THREE.Mesh(g, m); mesh.position.set(x, y, z); car.add(mesh); return mesh;
  };
  // Lower body with wheel arches, drawn from the side. First number runs back to front.
  const arch = (z, r = .4) => [[z - r, .34], [z - r, .74, z, .74], [z + r, .74, z + r, .34]];
  car.add(slab([[-1.92, .34], ...arch(-1.2), ...arch(1.22), [1.92, .34], [2, .36, 2, .5], [2, .72, 1.86, .8], [1.5, .93, .95, .96], [-1.7, 1], [-1.98, 1, -1.99, .84], [-2.02, .42, -1.92, .34]], 1.78, .09, paint));
  // Glasshouse, then a painted roof and pillars.
  car.add(slab([[-1.78, .96], [1.02, .94], [.42, 1.4], [.3, 1.47, .1, 1.47], [-1.2, 1.45], [-1.45, 1.44, -1.55, 1.3]], 1.5, .1, glass));
  car.add(slab([[-1.42, 1.44], [.3, 1.45], [.1, 1.55, -.1, 1.56], [-1.1, 1.55], [-1.36, 1.54, -1.42, 1.44]], 1.42, .06, paint));
  for (const x of [-.8, .8]) {
    box(.16, .14, .2, paint, x * 1.24, 1.04, .72, .05);
    box(.02, .04, .2, rim, x * 1.125, .84, -.02, .008);
    box(.02, .04, .2, rim, x * 1.125, .84, -1, .008);
    box(.42, .13, .1, glow(0xfff6dc), x * .74, .74, 2.05, .04);
    box(.4, .13, .1, glow(0xff3426), x * .77, .82, -2.08, .04);
    for (const z of [-1.2, 1.22]) {
      const tyre = new THREE.Mesh(new THREE.CylinderGeometry(.34, .34, .24, 28), dark);
      const hub = new THREE.Mesh(new THREE.CylinderGeometry(.21, .21, .25, 7), rim);
      for (const w of [tyre, hub]) { w.rotation.z = Math.PI / 2; w.position.set(x * 1.01, .34, z); car.add(w); }
    }
  }
  box(1.5, .16, .12, dark, 0, .42, -2.02); box(1.5, .16, .12, dark, 0, .42, 2.03);
  box(.56, .13, .06, new THREE.MeshStandardMaterial({color: 0xffc91f, roughness: .6}), 0, .64, -2.12, .02);
  box(.56, .13, .06, new THREE.MeshStandardMaterial({color: 0xffc91f, roughness: .6}), 0, .5, 2.1, .02);
  box(.95, .1, .06, dark, 0, .72, 2.08, .03);
  car.userData.paint = paint;
  return car;
}

export function light(scene, night) {
  scene.add(new THREE.HemisphereLight(night ? 0x9db4ff : 0xffffff, night ? 0x3a4670 : 0xb9c0c8, night ? 2.6 : 2));
  const sun = new THREE.DirectionalLight(night ? 0xbfd0ff : 0xfff3dd, night ? 2.4 : 2.6);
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
