import type { Level } from './core/parking';

/** The colours of the logo. The three levels mean only how full a place is. */
export const colours = {
  ink: '#002458', curb: '#0B62DC', paint: '#FFFFFF', panel: '#002A66', fill: '#0B4494', soft: '#A9C4EE', pin: '#FF6A00',
  open: '#12864E', few: '#FF9A2E', full: '#D3342C',
};
export const levelColour = (level?: Level) => (level ? colours[level] : colours.curb);
/** Orange carries dark letters. */
export const levelInk = (level?: Level) => (level === 'few' ? colours.ink : colours.paint);

export const carColours = { sun: '#FFB400', coral: '#E8432E', mint: '#17A67F', sky: '#1F6FE0', pearl: '#E9EDF2' };
export type CarColour = keyof typeof carColours;
