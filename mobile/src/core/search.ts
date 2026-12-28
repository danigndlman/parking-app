import { Coordinate, distance } from './geo';

/** `kind`: t town, s street, p well known place. */
export type Entry = { name: string; english: string; town: string; townEnglish: string; at: Coordinate; kind: 't' | 's' | 'p' };

/** Hebrew writes the same name with different quotes and dashes, and with or without "רחוב". */
export const plain = (text: string) => text.toLowerCase().normalize('NFKC').replace(/[\u0591-\u05c7]/g, '')
  .replace(/["'`׳״’”]/g, '').replace(/[-־–.,/]/g, ' ').replace(/^(רחוב|רח|street)\s+/, '').replace(/\s+/g, ' ').trim();

type PlacesFile = { kinds: string; names: string[]; english: string[]; towns: number[]; at: number[] };

export const readPlaces = ({ kinds, names, english, towns, at }: PlacesFile): Entry[] => names.map((name, i) => ({
  name, english: english[i], kind: kinds[i] as Entry['kind'],
  town: names[towns[i]] ?? '', townEnglish: english[towns[i]] ?? '',
  at: { latitude: at[i * 2] / 100_000, longitude: at[i * 2 + 1] / 100_000 },
}));

type Row = Entry & { keys: string[]; words: string };

export class SearchIndex {
  private rows: Row[];

  constructor(entries: Entry[]) {
    this.rows = entries.map(entry => {
      const keys = [plain(entry.name), plain(entry.english)].filter(Boolean);
      return { ...entry, keys, words: ` ${keys.join(' ')} ${plain(entry.town)} ${plain(entry.townEnglish)}` };
    });
  }

  /** Every word has to begin some word of the name or the town. Names that begin like the text come first, then near ones. */
  find(text: string, near?: Coordinate, limit = 20): Entry[] {
    // A house number is not in the list, so it does not count.
    const query = plain(text).replace(/(\s)\d+[א-ת]?(?=\s|$)/g, '').trim();
    if (query.length < 2) return [];
    const words = query.split(' ');
    const found: { row: Row; score: number }[] = [];
    for (const row of this.rows) {
      if (!words.every(word => row.words.includes(` ${word}`))) continue;
      const exact = row.keys.some(key => key === query) ? 0 : row.keys.some(key => key.startsWith(query)) ? 1 : 2;
      const far = near ? distance(near, row.at) / 1000 : 0;
      // 10 km further away weighs as much as a worse match, and towns and known places come before streets.
      found.push({ row, score: exact * 10 + Math.min(far, 60) + (row.kind === 't' ? -25 : row.kind === 'p' ? -6 : 0) });
    }
    found.sort((a, b) => a.score - b.score);
    const seen = new Set<string>();
    return found.filter(({ row }) => {
      const key = `${row.name}|${row.town}`;
      return !seen.has(key) && seen.add(key);
    }).slice(0, limit).map(({ row }) => row);
  }
}
