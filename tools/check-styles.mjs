import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const styleDir = path.join(root, 'App', 'Resources', 'styles');
const forbidden = [];
const remote = /https?:\/\//i;

const requiredAssets = [
  'App/Resources/geo/vietnam.geojson',
  ...['Regular', 'Medium', 'Italic'].flatMap((weight) =>
    ['0-255', '256-511', '768-1023', '7680-7935', '8192-8447'].map((range) =>
      `App/Resources/fonts/Noto Sans ${weight}/${range}.pbf`)),
  ...['light', 'dark'].flatMap((theme) =>
    ['', '@2x'].flatMap((scale) => ['json', 'png'].map((extension) =>
      `App/Resources/sprites/${theme}${scale}.${extension}`))),
];
for (const relativePath of requiredAssets) {
  if (!fs.existsSync(path.join(root, relativePath))) {
    throw new Error(`Missing local asset: ${relativePath}`);
  }
}

for (const name of fs.readdirSync(styleDir).filter((name) => name.endsWith('.json'))) {
  const style = JSON.parse(fs.readFileSync(path.join(styleDir, name), 'utf8'));
  const walk = (value, keyPath) => {
    if (typeof value === 'string' && remote.test(value)) forbidden.push(`${name}:${keyPath}=${value}`);
    if (Array.isArray(value)) value.forEach((item, index) => walk(item, `${keyPath}[${index}]`));
    else if (value && typeof value === 'object') {
      for (const [key, item] of Object.entries(value)) walk(item, `${keyPath}.${key}`);
    }
  };
  walk(style, '$');
  const sourceIDs = new Set(Object.keys(style.sources ?? {}));
  const layerIDs = (style.layers ?? []).map((layer) => layer.id);
  if (new Set(layerIDs).size !== layerIDs.length) {
    throw new Error(`${name}: duplicate layer id`);
  }
  for (const layer of style.layers ?? []) {
    if (layer.source && !sourceIDs.has(layer.source)) {
      throw new Error(`${name}: layer ${layer.id} references missing source ${layer.source}`);
    }
    if (layer.source === 'protomaps' && !layer['source-layer']) {
      throw new Error(`${name}: layer ${layer.id} is missing source-layer`);
    }
  }
  if (name !== 'placeholder.json') {
    if (!style.layers.some((layer) => layer.id === 'buildings-3d' && layer.type === 'fill-extrusion')) {
      throw new Error(`${name}: missing buildings-3d layer`);
    }
    if (!style.layers.some((layer) => layer.id === 'outside-vietnam-mask')) {
      throw new Error(`${name}: missing Vietnam mask`);
    }
    const maskRings = style.sources['vietnam-mask']?.data?.features?.[0]?.geometry?.coordinates;
    const signedArea = (ring) => ring.reduce((sum, point, index) => {
      const next = ring[(index + 1) % ring.length];
      return sum + point[0] * next[1] - next[0] * point[1];
    }, 0) / 2;
    if (!Array.isArray(maskRings) || maskRings.length < 2 || signedArea(maskRings[0]) <= 0 || maskRings.slice(1).some((ring) => signedArea(ring) >= 0)) {
      throw new Error(`${name}: Vietnam mask ring winding is invalid`);
    }
    if (!style.glyphs.startsWith('{{BUNDLE}}/') || !style.sprite.startsWith('{{BUNDLE}}/')) {
      throw new Error(`${name}: local asset placeholder missing or has a duplicate file scheme`);
    }
    if (!style.sources.protomaps.url.startsWith('pmtiles://{{MAP_FILE}}')) {
      throw new Error(`${name}: PMTiles source placeholder missing`);
    }
  }
}

if (forbidden.length) throw new Error(`Remote URLs found:\n${forbidden.join('\n')}`);
console.log('Style checks passed: local assets only; all layer sources exist; 3D and mask present.');
