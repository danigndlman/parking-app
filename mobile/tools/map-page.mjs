// Puts the map page, with everything it needs, into src/map/page.json as one text.
// Usage: node tools/map-page.mjs
import { build } from 'esbuild';
import fs from 'node:fs';
import { createRequire } from 'node:module';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
const require = createRequire(import.meta.url);
const root = fileURLToPath(new URL('..', import.meta.url));
const read = file => fs.readFileSync(require.resolve(file), 'utf8');
const out = await build({
  entryPoints: [path.join(root, 'map-page/main.ts')], bundle: true, minify: true, write: false, format: 'iife', target: 'es2020', legalComments: 'none',
  define: { RTL_PLUGIN: JSON.stringify(Buffer.from(read('@mapbox/mapbox-gl-rtl-text/mapbox-gl-rtl-text.min.js')).toString('base64')) },
  plugins: [{ name: 'three', setup(b) { b.onResolve({ filter: /three\.module/ }, () => ({ path: require.resolve('three').replace('three.cjs', 'three.module.js') })); } }],
});
const script = out.outputFiles[0].text.replace(/<\/script/gi, '<\\/script');
const css = read('maplibre-gl/dist/maplibre-gl.css') + fs.readFileSync(path.join(root, 'map-page/page.css'), 'utf8');
const html = `<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no"><style>${css}</style></head><body><div id="map"></div><script>${script}</script></body></html>`;
fs.writeFileSync(path.join(root, 'src/map/page.json'), JSON.stringify({ html }));
console.log(`${Math.round(html.length / 1024)} KB`);
