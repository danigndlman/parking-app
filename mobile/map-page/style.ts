import type { StyleSpecification } from 'maplibre-gl';

/** The city in the colours of the logo: quiet and blue, so that the levels stand out. */
const day = {
  land: '#e9eff8', park: '#cfe6d6', water: '#a9cdf5', road: '#ffffff', edge: '#c3d1e6', big: '#fdf0dc', bigEdge: '#e4c79b',
  house: '#d5dfee', houseTop: '#dfe7f3', text: '#26456f', halo: '#ffffff', rail: '#b4c0d2', sand: '#f3ead6',
};
const night: typeof day = {
  land: '#0c2147', park: '#0f3345', water: '#071634', road: '#2b4a80', edge: '#132d5c', big: '#3c5f9e', bigEdge: '#132d5c',
  house: '#17346a', houseTop: '#1d3d79', text: '#c9dbf7', halo: '#0c2147', rail: '#29457a', sand: '#1a3057',
};

const width = (at14: number, at18: number): any => ['interpolate', ['exponential', 1.6], ['zoom'], 11, at14 / 4, 14, at14, 18, at18];

export function cityStyle(isNight: boolean, language: 'he' | 'en'): StyleSpecification {
  const c = isNight ? night : day;
  const name: any = ['coalesce', ['get', `name:${language}`], ['get', 'name']];
  const roads = (id: string, classes: string[], from: number, narrow: number, wide: number, colour: string, edge: string): any[] => {
    const filter = ['match', ['get', 'class'], classes, true, false];
    const layout = { 'line-cap': 'round', 'line-join': 'round' };
    const base = { type: 'line', source: 'map', 'source-layer': 'transportation', minzoom: from, filter, layout };
    return [
      { ...base, id: `${id}-edge`, paint: { 'line-color': edge, 'line-width': width(narrow + 1.6, wide + 4) } },
      { ...base, id, paint: { 'line-color': colour, 'line-width': width(narrow, wide) } },
    ];
  };
  const [smallEdge, small] = roads('small', ['minor', 'service', 'busway'], 12.5, 2.4, 22, c.road, c.edge);
  const [middleEdge, middle] = roads('middle', ['secondary', 'tertiary'], 10, 4, 30, c.road, c.edge);
  const [bigEdge, big] = roads('big', ['motorway', 'trunk', 'primary'], 6, 5.5, 36, c.big, c.bigEdge);
  const fill = (id: string, layer: string, colour: string, filter?: any): any =>
    ({ id, type: 'fill', source: 'map', 'source-layer': layer, ...(filter && { filter }), paint: { 'fill-color': colour } });
  const label = (id: string, layer: string, size: any, extra: any): any => ({
    id, type: 'symbol', source: 'map', 'source-layer': layer, ...extra,
    layout: { 'text-field': name, 'text-font': ['Noto Sans Bold'], 'text-size': size, 'text-max-width': 8, ...extra.layout },
    paint: { 'text-color': c.text, 'text-halo-color': c.halo, 'text-halo-width': 1.6 },
  });
  return {
    version: 8,
    glyphs: 'https://tiles.openfreemap.org/fonts/{fontstack}/{range}.pbf',
    sources: { map: { type: 'vector', url: 'https://tiles.openfreemap.org/planet' } },
    light: { anchor: 'map', position: [1.3, 210, 35], intensity: isNight ? 0.25 : 0.32, color: '#ffffff' },
    layers: [
      { id: 'land', type: 'background', paint: { 'background-color': c.land } },
      fill('sand', 'landcover', c.sand, ['==', ['get', 'class'], 'sand']),
      fill('green', 'landcover', c.park, ['match', ['get', 'class'], ['grass', 'wood'], true, false]),
      fill('park', 'park', c.park),
      fill('water', 'water', c.water),
      { id: 'rail', type: 'line', source: 'map', 'source-layer': 'transportation', minzoom: 11, filter: ['==', ['get', 'class'], 'rail'],
        paint: { 'line-color': c.rail, 'line-width': width(1.2, 5), 'line-dasharray': [3, 1.5] } },
      { id: 'paths', type: 'line', source: 'map', 'source-layer': 'transportation', minzoom: 15,
        filter: ['match', ['get', 'class'], ['path', 'pedestrian'], true, false],
        paint: { 'line-color': c.road, 'line-opacity': 0.6, 'line-width': width(0.8, 7) } },
      smallEdge, middleEdge, bigEdge, small, middle, big,
      { id: 'houses', type: 'fill-extrusion', source: 'map', 'source-layer': 'building', minzoom: 14.5,
        paint: {
          'fill-extrusion-color': ['interpolate', ['linear'], ['coalesce', ['get', 'render_height'], 8], 0, c.house, 60, c.houseTop],
          'fill-extrusion-height': ['interpolate', ['linear'], ['zoom'], 14.5, 0, 15.5, ['coalesce', ['get', 'render_height'], 8]],
          'fill-extrusion-base': ['coalesce', ['get', 'render_min_height'], 0], 'fill-extrusion-opacity': isNight ? 0.85 : 0.8,
          'fill-extrusion-vertical-gradient': true,
        } },
      label('street-names', 'transportation_name', ['interpolate', ['linear'], ['zoom'], 13, 10, 18, 15],
        { minzoom: 13, layout: { 'symbol-placement': 'line', 'text-max-angle': 30, 'symbol-spacing': 320 } }),
      label('quarters', 'place', 12, { minzoom: 12, maxzoom: 15.5, filter: ['match', ['get', 'class'], ['suburb', 'quarter', 'neighbourhood'], true, false] }),
      label('towns', 'place', ['interpolate', ['linear'], ['zoom'], 6, 12, 12, 18],
        { maxzoom: 14, filter: ['match', ['get', 'class'], ['city', 'town', 'village'], true, false] }),
    ],
  };
}
