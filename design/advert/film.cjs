// Films the advert: node film.cjs <out folder> <from> <to> <frames per second> [seconds to draw as stills]
// The rendered pictures are read from the folder RENDERS: toy/00000.jpg, 00002.jpg.. and toy/corners.json.
const {chromium} = require('playwright'), http = require('http'), fs = require('fs'), path = require('path');
const [, , out, from, to, fps, stills] = process.argv, root = path.resolve(__dirname, '..'), renders = process.env.RENDERS;
const font = path.join(__dirname, 'Rubik.ttf'), types = {'.js': 'text/javascript', '.html': 'text/html', '.ttf': 'font/ttf', '.jpg': 'image/jpeg'};
const server = http.createServer((q, r) => { const u = decodeURI(q.url.split('?')[0]), f = u === '/font.ttf' ? font : /^\/toy\//.test(u) ? path.join(renders, u) : path.join(root, u); fs.readFile(f, (e, d) => { r.writeHead(e ? 404 : 200, {'content-type': types[path.extname(f)] || 'application/octet-stream'}); r.end(d); }); });
server.listen(0, async () => {
  const b = await chromium.launch({args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader']});
  const p = await b.newPage({viewport: {width: 1080, height: 1920}});
  p.on('pageerror', e => console.log(e.message)); p.on('console', m => m.type() === 'error' && console.log(m.text()));
  await p.goto(`http://localhost:${server.address().port}/advert/index.html`); await p.waitForFunction(() => window.ready, null, {timeout: 120000});
  const clips = {}, dir = path.join(__dirname, 'screens');
  for (const c of fs.existsSync(dir) ? fs.readdirSync(dir) : []) clips[c] = fs.readdirSync(path.join(dir, c)).sort().map(f => `screens/${c}/${f}`);
  await p.evaluate(async c => { window.clips = c; window.corners = await (await fetch('/toy/corners.json')).json(); await document.fonts.load('600 40px Rubik', 'חניה'); }, clips);
  const list = stills ? stills.split(',').map(Number) : Array.from({length: Math.round((to - from) * fps)}, (_, i) => +from + i / fps);
  fs.mkdirSync(out, {recursive: true}); const start = Date.now();
  for (const t of list) { await p.evaluate(t => frame(t), t); await p.screenshot({path: `${out}/${String(Math.round(t * fps)).padStart(5, '0')}.jpg`, type: 'jpeg', quality: 93}); }
  console.log(`${list.length} frames, ${((Date.now() - start) / list.length / 1000).toFixed(2)} s each`); await b.close(); server.close();
});
