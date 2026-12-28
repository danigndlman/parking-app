// Makes src/words.json: the texts of the iPhone app, with the ones that differ here put on top.
// Usage: node tools/words.mjs
import fs from 'node:fs';
const root = new URL('../../ParkAndRide/Resources/', import.meta.url);
const read = language => Object.fromEntries([...fs.readFileSync(new URL(`${language}.lproj/Localizable.strings`, root), 'utf8')
  .matchAll(/^"(.+?)" = "((?:[^"\\]|\\.)*)";/gm)].map(([, key, text]) => [key, JSON.parse(`"${text}"`)]));
const changes = JSON.parse(fs.readFileSync(new URL('words-changes.json', import.meta.url), 'utf8'));
const out = {};
for (const language of ['he', 'en']) out[language] = { ...read(language), ...changes[language] };
const missing = Object.keys({ ...out.he, ...out.en }).filter(key => !out.he[key] || !out.en[key]);
if (missing.length) throw new Error(`Only in one language: ${missing}`);
fs.writeFileSync(new URL('../src/words.json', import.meta.url), JSON.stringify(out, null, 1) + '\n');
