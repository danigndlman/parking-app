// Writes the 3D car as a mesh the app can load. Usage: node export-mesh.mjs <car.js> <output.json>
import fs from 'fs';
import path from 'path';
const [, , source, output] = process.argv;
const {THREE, makeCar} = await import(path.resolve(source));
const car = makeCar('sun'); car.updateMatrixWorld(true);
const parts = new Map();
car.traverse(o => {
  if (!o.isMesh) return;
  const g = (o.geometry.index ? o.geometry.toNonIndexed() : o.geometry.clone()).applyMatrix4(o.matrixWorld), m = o.material;
  const isPaint = m === car.userData.paint, key = isPaint ? 'paint' : m.type + m.color.getHexString();
  const part = parts.get(key) ?? {color: m.color.getHexString(), isPaint, glows: m.type === 'MeshBasicMaterial', roughness: m.roughness ?? 1, metalness: m.metalness ?? 0, p: [], n: []};
  part.p.push(...g.attributes.position.array); part.n.push(...g.attributes.normal.array); parts.set(key, part);
});
const pack = a => Buffer.from(Float32Array.from(a).buffer).toString('base64');
const out = [...parts.values()].map(({p, n, ...rest}) => ({...rest, count: p.length / 3, positions: pack(p), normals: pack(n)}));
fs.writeFileSync(output, JSON.stringify(out));
console.log(out.map(o => `${o.isPaint ? 'paint' : o.color} ${o.count}`).join(', '));
