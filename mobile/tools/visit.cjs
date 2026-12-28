// Walks through the web version of the app like a driver would, and keeps a picture of every screen.
// Usage: EXPO_PUBLIC_DEMO=1 npx expo export -p web --output-dir /tmp/web && node tools/visit.cjs /tmp/web /tmp/shots he [night]
const { chromium } = require('playwright');
const fs = require('fs'), http = require('http'), path = require('path');
const [, , root, out, language = 'he', light = 'day'] = process.argv;
const words = JSON.parse(fs.readFileSync(path.join(__dirname, '../src/words.json')))[language];
const types = { '.html': 'text/html', '.js': 'text/javascript', '.ttf': 'font/ttf', '.png': 'image/png' };

(async () => {
  const server = http.createServer((request, answer) => {
    const file = path.join(root, path.normalize(decodeURIComponent(request.url.split('?')[0])));
    const found = fs.existsSync(file) && fs.statSync(file).isFile() ? file : path.join(root, 'index.html');
    answer.setHeader('content-type', types[path.extname(found)] ?? 'application/octet-stream');
    fs.createReadStream(found).pipe(answer);
  }).listen(0);
  await new Promise(done => server.once('listening', done));
  const proxy = process.env.HTTPS_PROXY ? { server: process.env.HTTPS_PROXY, bypass: 'localhost' } : undefined;
  const browser = await chromium.launch({ proxy, args: ['--use-gl=angle', '--use-angle=swiftshader', '--ignore-gpu-blocklist'] });
  const context = await browser.newContext({
    viewport: { width: 402, height: 874 }, hasTouch: true, ignoreHTTPSErrors: true, locale: language === 'he' ? 'he-IL' : 'en-US', timezoneId: 'Asia/Jerusalem',
    colorScheme: light === 'night' ? 'dark' : 'light', geolocation: { latitude: 32.0704, longitude: 34.7737 }, permissions: ['geolocation'],
  });
  const page = await context.newPage();
  const problems = [];
  page.on('pageerror', error => problems.push(error.message));
  page.on('console', message => { if (message.type() === 'error') problems.push(message.text().slice(0, 300)); });
  // The clock is set to noon or to the evening, so that the pictures do not depend on when they are taken.
  await page.clock.install({ time: new Date(light === 'night' ? '2026-12-28T21:00:00+02:00' : '2026-12-28T12:00:00+02:00') });
  let count = 0;
  const shot = async name => { await page.screenshot({ path: `${out}/${language}-${light}-${String(++count).padStart(2, '0')}-${name}.png` }); };
  const by = (key, ...values) => { let i = 0; const text = words[key].replace(/%(\.1f|d|@)/g, () => values[i++]); return page.getByRole('button', { name: text }).last(); };
  const wait = ms => new Promise(done => setTimeout(done, ms));
  const close = async () => { await page.getByRole('button', { name: words['common.close'], exact: true }).last().click(); await wait(500); };
  const step = async (name, act) => {
    try { await act(); } catch (error) { problems.push(`${name}: ${error.message.split('\n')[0]}`); await shot(`${name}-FAILED`); }
  };
  page.setDefaultTimeout(6000);

  await page.goto(`http://localhost:${server.address().port}/`);
  await step('welcome', async () => { await by('onboarding.continue').waitFor(); await shot('welcome'); await by('onboarding.continue').click(); });
  await step('lobby', async () => { await by('lobby.go').waitFor({ timeout: 15000 }); await wait(8000); await shot('lobby'); });
  await step('report', async () => {
    await by('report.button').click(); await wait(500); await shot('report');
    await by('level.open').click(); await wait(1200); await shot('reported');
  });
  await step('list', async () => { await by('lobby.seeAll').click(); await wait(500); await shot('list'); await page.getByRole('button', { name: /[a-zא-ת]/i }).nth(-3).click(); await wait(700); await shot('details'); await close(); });
  await step('search', async () => {
    await by('home.search').click(); await wait(600); await page.keyboard.type(language === 'he' ? 'דיזנגוף' : 'dizengoff', { delay: 20 }); await wait(1500); await shot('search');
    await page.keyboard.press('Enter'); await wait(7000); await shot('destination');
  });
  await step('room', async () => { await by('filter.room').click(); await wait(500); await shot('room'); await by('filter.room').click(); });
  await step('settings', async () => { await by('home.settings').click(); await wait(500); await shot('settings'); await by('settings.privacy').click(); await wait(500); await shot('privacy'); await close(); await wait(300); await by('garage.title').click(); await wait(500); await by('garage.coral').click(); await shot('garage'); await close(); });
  await step('drive', async () => {
    await by('lobby.go').click(); await wait(2500); await shot('drive-start');
    await page.evaluate(() => { simulateDrive(11); }); await wait(9000); await shot('drive');
    await by('report.quick').click(); await wait(300); await shot('drive-report'); await by('level.full').click(); await wait(300);
    await by('nav.taken').click(); await wait(3500); await shot('drive-next');
    await page.evaluate(() => { simulateDrive(60); });
    await by('nav.savePark').waitFor({ timeout: 60000 }); await wait(500); await shot('arrived'); await by('nav.savePark').click(); await wait(700); await shot('car');
    await close(); await wait(4000); await shot('lobby-parked');
  });
  await browser.close();
  server.close();
  console.log(problems.length ? [...new Set(problems)].join('\n') : 'No problems');
})();
