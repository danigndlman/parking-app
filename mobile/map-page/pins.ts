import { Level, Pin } from '../src/map/types';

export const colours: Record<Level, [fill: string, ink: string]> = { open: ['#12864e', '#fff'], few: ['#ff9a2e', '#002458'], full: ['#d3342c', '#fff'] };
const blue = '#0b62dc', grey = '#7c8696';

const signs: Record<string, string> = {
  open: '<path d="M7 16.5l6 6L25 10" fill="none" stroke-width="4.6" stroke-linecap="round" stroke-linejoin="round"/>',
  few: '<path d="M16 7v11" fill="none" stroke-width="5" stroke-linecap="round"/><circle cx="16" cy="25" r="2.9" stroke="none"/>',
  full: '<path d="M9 9l14 14M23 9L9 23" fill="none" stroke-width="4.8" stroke-linecap="round"/>',
  park: '<path d="M11.5 25V8h6a5.2 5.2 0 010 10.400h-6" fill="none" stroke-width="4.200" stroke-linecap="round" stroke-linejoin="round"/>',
  road: '<path d="M9 25l4-18M23 25L19 7M16 8v3M16 14.500v3.500M16 21.500v3.500" fill="none" stroke-width="3" stroke-linecap="round"/>',
};

/** The pin of the logo in the colour of the level. */
function drawing(pin: Pin, width: number): string {
  const height = Math.round(width * 1.32), r = width / 2 - 2, cx = width / 2, top = 2 + r, tip = height - 2, low = top + (tip - top) * 0.42;
  const level = pin.isTaken ? undefined : pin.level;
  const fill = pin.isTaken ? grey : level ? colours[level][0] : blue;
  const hole = width * 0.62, at = cx - hole / 2, y = top - hole / 2;
  const ink = level === 'few' ? '#002458' : fill;
  const sign = signs[level ?? (pin.isCarPark ? 'park' : 'road')];
  return `<svg width="${width}" height="${height}" viewBox="0 0 ${width} ${height}">
    <path d="M${cx} ${tip}C${cx - r * 0.3} ${tip - r * 0.35} ${cx - r} ${low} ${cx - r} ${top}A${r} ${r} 0 0 1 ${cx + r} ${top}C${cx + r} ${low} ${cx + r * 0.3} ${tip - r * 0.35} ${cx} ${tip}Z"
      fill="${fill}" stroke="#fff" stroke-width="${pin.isChosen ? 3 : 1.6}"/>
    <rect x="${at}" y="${y}" width="${hole}" height="${hole}" rx="${pin.isCarPark ? hole * 0.24 : hole / 2}" fill="#fff"/>
    <svg x="${at + hole * 0.1}" y="${y + hole * 0.1}" width="${hole * 0.8}" height="${hole * 0.8}" viewBox="0 0 32 32" stroke="${ink}" fill="${ink}">${sign}</svg>
  </svg>`;
}

export function pinElement(pin: Pin): HTMLElement {
  const outer = document.createElement('div');
  outer.className = `pin${pin.isChosen ? ' chosen' : ''}`;
  outer.style.zIndex = String(pin.isChosen ? 9 : pin.level ? 5 : 2);
  outer.setAttribute('role', 'button');
  outer.setAttribute('aria-label', pin.label);
  outer.dataset.id = pin.id;
  const inner = document.createElement('div');
  inner.className = 'hop';
  inner.innerHTML = drawing(pin, pin.isChosen ? 54 : pin.level && !pin.isTaken ? 40 : 22);
  if (pin.isChosen && pin.text) {
    const plate = document.createElement('span');
    plate.className = 'plate';
    plate.dir = 'auto';
    plate.textContent = pin.text;
    inner.prepend(plate);
  }
  outer.append(inner);
  return outer;
}
