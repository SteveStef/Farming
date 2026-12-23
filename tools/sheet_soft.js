// Renders the soft-style art (tools/art_soft.js) to PNGs: a test scene plus every sprite on its own.
// Usage: node tools/sheet_soft.js <output folder>
const fs = require('fs');
const path = require('path');
const zlib = require('zlib');
const A = require('./art_soft.js')();
const OUT = process.argv[2] || path.join(__dirname, '..', 'build', 'soft');
fs.mkdirSync(OUT, { recursive: true });

const CRC = new Int32Array(256).map((_, n) => { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; return c; });
const crc32 = buf => { let c = -1; for (const b of buf) c = CRC[(c ^ b) & 255] ^ (c >>> 8); return (c ^ -1) >>> 0; };
const chunk = (type, data) => { const len = Buffer.alloc(4); len.writeUInt32BE(data.length);
  const td = Buffer.concat([Buffer.from(type), data]); const crc = Buffer.alloc(4); crc.writeUInt32BE(crc32(td)); return Buffer.concat([len, td, crc]); };
const rgba = c => { if (!c) return [0, 0, 0, 0];
  if (c.startsWith('rgba')) { const [r, g, b, a] = c.slice(5, -1).split(',').map(Number); return [r, g, b, Math.round(a * 255)]; }
  return [parseInt(c.slice(1, 3), 16), parseInt(c.slice(3, 5), 16), parseInt(c.slice(5, 7), 16), 255]; };
const canvas = (W, H) => ({ W, H, px: new Uint8Array(W * H * 4) });
const blit = (cv, s, ox, oy, flip) => {
  for (let y = 0; y < s.H; y++) for (let x = 0; x < s.W; x++) {
    const c = s.c[y * s.W + (flip ? s.W - 1 - x : x)]; if (!c) continue;
    const X = ox + x, Y = oy + y; if (X < 0 || Y < 0 || X >= cv.W || Y >= cv.H) continue;
    const [r, g, b, a] = rgba(c), i = (Y * cv.W + X) * 4, sa = a / 255, da = cv.px[i + 3] / 255, oa = sa + da * (1 - sa);
    if (oa <= 0) continue;
    for (let k = 0; k < 3; k++) cv.px[i + k] = Math.round(([r, g, b][k] * sa + cv.px[i + k] * da * (1 - sa)) / oa);
    cv.px[i + 3] = Math.round(oa * 255);
  } };
const save = (name, cv) => {
  const raw = Buffer.alloc((cv.W * 4 + 1) * cv.H);
  for (let y = 0; y < cv.H; y++) Buffer.from(cv.px.buffer, y * cv.W * 4, cv.W * 4).copy(raw, y * (cv.W * 4 + 1) + 1);
  const ihdr = Buffer.alloc(13); ihdr.writeUInt32BE(cv.W, 0); ihdr.writeUInt32BE(cv.H, 4); ihdr[8] = 8; ihdr[9] = 6;
  fs.writeFileSync(path.join(OUT, name + '.png'), Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ihdr),
    chunk('IDAT', zlib.deflateSync(raw)), chunk('IEND', Buffer.alloc(0))]));
};
const one = s => { const cv = canvas(s.W, s.H); blit(cv, s, 0, 0); return cv; };
const manifest = {};
const out = (group, name, s) => { save(name, one(s)); (manifest[group] = manifest[group] || []).push({ name, w: s.W, h: s.H }); };

// ---------- test scene: 22 x 14 tiles ----------
const MAP = [
  'gggggggggggggggggggggg',
  'gggghhhhhggggggggggggg',
  'ggghhhhhhhgggggggwwwgg',
  'gggghhhhhggggggwwwwwwg',
  'ggggggggggddgggwwwwwgg',
  'ggttttttggddggggwwwggg',
  'ggttttttggddggghhhhggg',
  'ggttttttggdddddhhhhhgg',
  'ggggggggggddddddhhhggg',
  'gggggghhhhggggggdggggg',
  'ggggghhhhhhgggggdggggg',
  'gggggghhhhhgggggdggggg',
  'gggggggggggggggggggggg',
  'gggggggggggggggggggggg'];
const N = A.nature, P = A.props, AN = A.animals, CR = A.crops;
const things = [];
const at = (s, tx, ty, flip) => things.push({ s, x: tx * 16 + 8, y: (ty + 1) * 16, flip });
// crops in the field: rows of carrots, tomatoes, wheat and pumpkins at different stages
[[3, 2], [3, 2], [3, 3], [2, 3], [3, 3], [1, 3]].forEach(([stage, crop], i) => at(CR[crop][1][stage], 2 + i, 5));
[[3, 1], [3, 1], [2, 1], [3, 0], [3, 0], [2, 0]].forEach(([stage, crop], i) => at(CR[crop][1][stage], 2 + i, 6));
[[1, 0], [1, 0], [0, 0], [0, 0], [1, 0], [2, 2]].forEach(([stage, crop], i) => at(CR[crop][1][stage], 2 + i, 7));
for (let y = 3; y <= 11; y++) at(P.fenceSide, 21, y);
for (let x = 13; x <= 21; x++) if (x < 15 || x > 16) at(x === 21 ? P.post : P.fence, x, 12);
at(P.crateStack, 15.4, 12.9); at(P.crate, 17, 12);
at(P.sign, 12, 4); at(P.barrel, 9, 4); at(P.crate, 9, 8);
at(N.pine, 1, 12); at(N.pineSmall, 3, 11); at(N.pine, 3, 13.2); at(N.pineSmall, 5, 13); at(N.pine, 0, 9.6);
at(N.roundTree, 13, 0.4); at(N.roundTree, 19, 1.2);
at(N.bush, 0, 3); at(N.berryBush, 10, 1); at(N.stump, 7, 12.6);
at(N.mossyRock, 19, 10); at(N.rock, 7, 0); at(N.rock, 6, 13.3);
[[11, 2], [14, 4], [19, 13], [13, 9], [1, 6], [20, 4], [12, 11], [20, 8], [4, 0]].forEach(([x, y], i) => at(i % 2 ? N.sprigA : N.sprigB, x, y));
at(N.daisies, 1, 1); at(N.bells, 18, 9); at(N.tulips, 14, 13); at(N.daisies, 8, 13);
at(A.farmer.front, 11, 8.2);
at(AN.cowLying, 8, 10.4); at(AN.cowLying, 17, 7, true); at(AN.cow, 14, 11);
at(AN.chicken, 6, 3.6); at(AN.chick, 7.2, 3.8); at(AN.chick, 5.2, 4); at(AN.pig, 13, 2.4); at(AN.sheep, 16, 9.8, true);
{
  const W = MAP[0].length * 16, H = MAP.length * 16, cv = canvas(W, H);
  blit(cv, A.ground(MAP, 21), 0, 0);
  // lily pads and a duck on the pond (drawn flat, before everything that stands up)
  blit(cv, N.lily, 17 * 16, 3 * 16); blit(cv, AN.duck, 18 * 16 + 4, 2 * 16 + 6);
  things.sort((a, b) => a.y - b.y).forEach(t => blit(cv, t.s, Math.round(t.x - t.s.W / 2), Math.round(t.y - t.s.H), t.flip));
  save('scene', cv);
  manifest.scene = { w: W, h: H };
}

// ---------- every sprite on its own ----------
out('characters', 'farmer_front', A.farmer.front); out('characters', 'farmer_back', A.farmer.back); out('characters', 'farmer_side', A.farmer.side);
for (const [n, s] of Object.entries(AN)) out('characters', n, s);
for (const [n, s] of Object.entries(N)) out('nature', n, s);
for (const [n, s] of Object.entries(P)) out('props', n, s);
// crops: one sheet, rows carrot / tomato / wheat / pumpkin, columns seeds, sprout, growing, ready, harvested (20 px cells)
{ const cv = canvas(5 * 20, 4 * 20); A.crops.forEach(([, stages], r) => stages.forEach((s, c) => blit(cv, s, c * 20 + 2, r * 20 + 2)));
  save('crops_sheet', cv); manifest.crops = { w: cv.W, h: cv.H, rows: A.crops.map(c => c[0]) }; }
// tools and icons: one strip of 20 px cells
{ const cv = canvas(A.tools.length * 20, 20); A.tools.forEach(([, s], i) => blit(cv, s, i * 20 + 2, 2));
  save('tools_sheet', cv); manifest.tools = { w: cv.W, h: cv.H, names: A.tools.map(t => t[0]) }; }
// ground samples: 3 x 3 tiles of each terrain with grass around it, and a tall-grass patch
const sample = (name, map) => { const s = A.ground(map, 5); save(name, one(s)); (manifest.tiles = manifest.tiles || []).push({ name, w: s.W, h: s.H }); };
sample('tile_grass', ['ggg', 'ggg', 'ggg']);
sample('tile_tall', ['gggg', 'ghhg', 'ghhg', 'gggg']);
sample('tile_path', ['gggg', 'gddg', 'gddg', 'gggg']);
sample('tile_soil', ['gggg', 'gttg', 'gttg', 'gggg']);
sample('tile_water', ['gggg', 'gwwg', 'gwwg', 'gggg']);
fs.writeFileSync(path.join(OUT, 'manifest.json'), JSON.stringify(manifest));
console.log('wrote', fs.readdirSync(OUT).length, 'files to', OUT);
