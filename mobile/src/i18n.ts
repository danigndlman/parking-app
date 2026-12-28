import words from './words.json';

export type Language = 'he' | 'en';
export type TextKey = keyof typeof words.he;
export type Say = (key: TextKey, ...values: (string | number)[]) => string;

/** Texts keep the marks of the iPhone app: %d, %@ and %.1f. */
export const speaker = (language: Language): Say => (key, ...values) => {
  let next = 0;
  return ((words[language] as Record<string, string>)[key] ?? words.en[key] ?? key).replace(/%(\d\$)?(\.1f|d|@)/g, (_, _place, kind) => {
    const value = values[next++] ?? '';
    return kind === '.1f' ? Number(value).toFixed(1) : kind === 'd' ? String(Math.round(Number(value))) : String(value);
  });
};

export const metres = (say: Say, far: number) =>
  far < 950 ? say('unit.metres', Math.max(10, Math.round(far / 10) * 10)) : say('unit.kilometres', far / 1000);
export const minutes = (say: Say, seconds: number) => say('unit.minutes', Math.max(1, Math.round(seconds / 60)));
export const walkTime = (far: number) => (far * 1.3) / 1.35;
export const clock = (time: number) => {
  const date = new Date(time);
  return `${date.getHours()}:${String(date.getMinutes()).padStart(2, '0')}`;
};
