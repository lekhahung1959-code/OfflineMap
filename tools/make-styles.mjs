import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { layers, namedFlavor } from '@protomaps/basemaps';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const outDir = path.join(root, 'App', 'Resources', 'styles');
fs.mkdirSync(outDir, { recursive: true });

const vietnam = JSON.parse(fs.readFileSync(path.join(root, 'App', 'Resources', 'geo', 'vietnam.geojson'), 'utf8'));
const geometry = vietnam.geometry;
const polygons = geometry.type === 'Polygon' ? [geometry.coordinates] : geometry.coordinates;

// A world polygon whose holes are Vietnam's outer rings. The fill layer is last,
// so foreign content near the border is hidden while Vietnamese labels remain.
const worldRing = [
  [-180, -85], [180, -85], [180, 85], [-180, 85], [-180, -85],
];
// Natural Earth outer rings are clockwise (negative signed area), which is the
// required winding for holes inside our counterclockwise world ring.
const holes = polygons.map((polygon) => [...polygon[0]]);
const mask = {
  type: 'FeatureCollection',
  features: [{
    type: 'Feature',
    properties: { name: 'world-minus-vietnam' },
    geometry: { type: 'Polygon', coordinates: [worldRing, ...holes] },
  }],
};
const outline = {
  type: 'FeatureCollection',
  features: [{ type: 'Feature', properties: { name: 'Việt Nam' }, geometry }],
};

function buildings3D(theme) {
  return {
    id: 'buildings-3d',
    type: 'fill-extrusion',
    source: 'protomaps',
    'source-layer': 'buildings',
    minzoom: 14.5,
    maxzoom: 18.5,
    filter: ['in', ['get', 'kind'], ['literal', ['building', 'building_part']]],
    paint: {
      'fill-extrusion-color': theme === 'dark' ? '#334155' : '#cbd5e1',
      'fill-extrusion-height': ['coalesce', ['get', 'height'], 6],
      'fill-extrusion-base': ['coalesce', ['get', 'min_height'], 0],
      'fill-extrusion-opacity': 0.85,
      'fill-extrusion-vertical-gradient': true,
    },
  };
}

for (const theme of ['light', 'dark']) {
  const baseLayers = layers('protomaps', namedFlavor(theme), { lang: 'vi' });
  const buildingsIndex = baseLayers.findIndex((layer) => layer.id === 'buildings');
  baseLayers.splice(buildingsIndex + 1, 0, buildings3D(theme));
  baseLayers.push({
    id: 'vietnam-outline',
    type: 'line',
    source: 'vietnam-outline',
    paint: {
      'line-color': theme === 'dark' ? '#f8fafc' : '#0f172a',
      'line-width': 1.2,
      'line-opacity': 0.65,
    },
  });
  baseLayers.push({
    id: 'outside-vietnam-mask',
    type: 'fill',
    source: 'vietnam-mask',
    paint: { 'fill-color': theme === 'dark' ? '#020617' : '#e2e8f0' },
  });

  const style = {
    version: 8,
    name: `Bản Đồ Offline Việt Nam – ${theme}`,
    glyphs: '{{BUNDLE}}/fonts/{fontstack}/{range}.pbf',
    sprite: `{{BUNDLE}}/sprites/${theme}`,
    sources: {
      protomaps: {
        type: 'vector',
        url: 'pmtiles://{{MAP_FILE}}',
        attribution: '© OpenStreetMap contributors',
      },
      'vietnam-outline': {
        type: 'geojson',
        data: outline,
        attribution: 'Natural Earth (public domain)',
      },
      'vietnam-mask': {
        type: 'geojson',
        data: mask,
        attribution: 'Natural Earth (public domain)',
      },
    },
    layers: baseLayers,
    light: {
      anchor: 'viewport',
      color: '#ffffff',
      intensity: theme === 'dark' ? 0.25 : 0.4,
      position: [1.5, 210, 30],
    },
    metadata: {
      'offline-map:data': 'OpenStreetMap via Protomaps',
      'offline-map:boundary': 'Natural Earth 50m',
      'offline-map:maxzoom': 15,
    },
  };
  fs.writeFileSync(path.join(outDir, `style-${theme}.json`), `${JSON.stringify(style, null, 2)}\n`);
}

const placeholder = {
  version: 8,
  name: 'Bản Đồ Offline – chờ dữ liệu',
  sources: {},
  layers: [{
    id: 'background',
    type: 'background',
    paint: { 'background-color': '#eef2f5' },
  }],
};
fs.writeFileSync(path.join(outDir, 'placeholder.json'), `${JSON.stringify(placeholder, null, 2)}\n`);
console.log('Generated light/dark styles and placeholder.');
