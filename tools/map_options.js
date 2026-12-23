// Draws map layout options with the game's real sprites, for the "Farm game map layouts" canvas.
// Run: node tools/map_options.js <out folder>   (writes option_a.png, option_b.png, option_c.png)
const fs = require('fs');
const path = require('path');
const zlib = require('zlib');
const A = require('./art.js')();
const V = require('./village.js')(A);
const U = require('./upkeep.js')(A);
const T = 16;

// ---------- png ----------
const CRC = new Int32Array(256).map((_, n) => { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; return c; });
const crc32 = (buf) => { let c = -1; for (const b of buf) c = CRC[(c ^ b) & 255] ^ (c >>> 8); return (c ^ -1) >>> 0; };
const chunk = (type, data) => { const len = Buffer.alloc(4); len.writeUInt32BE(data.length); const td = Buffer.concat([Buffer.from(type), data]); const crc = Buffer.alloc(4); crc.writeUInt32BE(crc32(td)); return Buffer.concat([len, td, crc]); };
const rgba = (c) => { if (!c) return [0, 0, 0, 0]; if (c.startsWith('rgba')) { const [r, g, b, a] = c.slice(5, -1).split(',').map(Number); return [r, g, b, Math.round(a * 255)]; } return [parseInt(c.slice(1, 3), 16), parseInt(c.slice(3, 5), 16), parseInt(c.slice(5, 7), 16), 255]; };
const canvas = (W, H) => ({ W, H, px: new Uint8Array(W * H * 4) });
const paint = (cv, X, Y, [r, g, b, a]) => {
  if (X < 0 || Y < 0 || X >= cv.W || Y >= cv.H || !a) return;
  const i = (Y * cv.W + X) * 4, da = cv.px[i + 3] / 255, sa = a / 255, oa = sa + da * (1 - sa);
  cv.px[i] = Math.round((r * sa + cv.px[i] * da * (1 - sa)) / oa); cv.px[i + 1] = Math.round((g * sa + cv.px[i + 1] * da * (1 - sa)) / oa);
  cv.px[i + 2] = Math.round((b * sa + cv.px[i + 2] * da * (1 - sa)) / oa); cv.px[i + 3] = Math.round(oa * 255);
};
const blit = (cv, s, ox, oy, flip) => { for (let y = 0; y < s.H; y++) for (let x = 0; x < s.W; x++) { const c = s.c[y * s.W + (flip ? s.W - 1 - x : x)]; if (c) paint(cv, ox + x, oy + y, rgba(c)); } };
const save = (file, cv) => {
  const raw = Buffer.alloc((cv.W * 4 + 1) * cv.H);
  for (let y = 0; y < cv.H; y++) Buffer.from(cv.px.buffer, y * cv.W * 4, cv.W * 4).copy(raw, y * (cv.W * 4 + 1) + 1);
  const ihdr = Buffer.alloc(13); ihdr.writeUInt32BE(cv.W, 0); ihdr.writeUInt32BE(cv.H, 4); ihdr[8] = 8; ihdr[9] = 6;
  fs.writeFileSync(file, Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ihdr), chunk('IDAT', zlib.deflateSync(raw)), chunk('IEND', Buffer.alloc(0))]));
};

// ---------- sprites ----------
const prop = (n) => A.props.find(([k]) => k === n)[1];
const SPR = {
  oak: prop('Oak'), birch: prop('Autumn birch'), bush: prop('Bush'), berry: prop('Berry bush'), barrel: prop('Barrel'),
  picket: prop('Picket fence'), wood: prop('Wood fence'), rock: U.rock(), stump: U.stump(), bramble: U.bramble(),
  stall: V.stall(false), board: V.noticeBoard(), lamp: V.lamp(), sale: V.forSale(), bridge: V.bridge(false),
  chicken: A.animals.chicken, cow: A.animals.cow, sheep: A.animals.sheep, pig: A.animals.pig, duck: A.animals.duck,
  scarecrow: U.scarecrow(), ...V.buildings,
};
const CROPS = [...A.crops, ...V.newCrops].map(([, st]) => st[3]);

// ---------- a scene: ground letters plus things standing on tiles ----------
function Scene(W, H) {
  const g = Array.from({ length: H }, () => Array(W).fill('g'));
  const things = [];
  const lines = [];
  const s = {
    W, H, g, things, lines,
    fill(x, y, w, h, t) { for (let j = y; j < y + h; j++) for (let i = x; i < x + w; i++) if (j >= 0 && i >= 0 && j < H && i < W) g[j][i] = t; return s; },
    // a thing whose bottom-left tile is (x, y); wide sprites (buildings) start there, narrow ones centre on it
    put(kind, x, y, opt = {}) { things.push({ kind, x, y, ...opt }); return s; },
    trees(list, kind = 'oak') { list.forEach(([x, y]) => s.put(kind, x, y)); return s; },
    fence(x0, y0, x1, y1, kind = 'picket') { for (let x = x0; x <= x1; x++) { s.put(kind, x, y0); s.put(kind, x, y1); } for (let y = y0 + 1; y < y1; y++) { s.put(kind, x0, y); s.put(kind, x1, y); } return s; },
    field(x, y, w, h, seed = 0) { s.fill(x, y, w, h, 't'); for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) s.put('crop', x + i, y + j, { crop: (Math.floor((j + seed) / 2)) % CROPS.length }); return s; },
    plot(x, y, w, h, color) { lines.push({ x, y, w, h, color }); return s; },
    scatter(x, y, w, h, kinds, every, seed) { let k = seed; for (let j = y; j < y + h; j++) for (let i = x; i < x + w; i++) { k = (k * 1103515245 + 12345) & 0x7fffffff; if ((k >> 16) % every === 0 && g[j][i] === 'g') s.put(kinds[(k >> 8) % kinds.length], i, j); } return s; },
  };
  return s;
}

function render(s, file, seed) {
  const cv = canvas(s.W * T, s.H * T);
  blit(cv, A.terrain(s.g.map((r) => r.join('')), seed, 'g'), 0, 0);
  // plots for sale or for other farmers: a dashed outline
  for (const p of s.lines) {
    const c = rgba(p.color), x0 = p.x * T, y0 = p.y * T, x1 = (p.x + p.w) * T - 1, y1 = (p.y + p.h) * T - 1;
    for (let x = x0; x <= x1; x++) if ((x >> 2) % 2 === 0) { paint(cv, x, y0, c); paint(cv, x, y0 + 1, c); paint(cv, x, y1, c); paint(cv, x, y1 - 1, c); }
    for (let y = y0; y <= y1; y++) if ((y >> 2) % 2 === 0) { paint(cv, x0, y, c); paint(cv, x0 + 1, y, c); paint(cv, x1, y, c); paint(cv, x1 - 1, y, c); }
  }
  const order = s.things.slice().sort((a, b) => a.y - b.y || a.x - b.x);
  for (const t of order) {
    if (t.kind === 'crop') { blit(cv, CROPS[t.crop], t.x * T, t.y * T); continue; }
    const sp = SPR[t.kind];
    if (!sp) throw new Error('no sprite ' + t.kind);
    const wide = sp.W > 20;
    const ox = t.kind === 'bridge' ? t.x * T : wide && V.buildings[t.kind] ? t.x * T : t.x * T + 8 - Math.floor(sp.W / 2);
    const oy = t.kind === 'bridge' ? t.y * T : (t.y + 1) * T - sp.H;
    blit(cv, sp, ox, oy, t.flip);
  }
  save(file, cv);
  console.log(file, cv.W + 'x' + cv.H);
}

const out = process.argv[2] || '.';
const W = 56, H = 36;

// ---------- A: the village square in the middle, farm lots around it ----------
{
  const s = Scene(W, H);
  s.fill(0, 31, W, 3, 'w'); // the river
  s.fill(20, 12, 16, 10, 'd'); // the square
  s.fill(8, 16, 12, 2, 'd'); // west road to your farm
  s.fill(36, 16, 12, 2, 'd'); // east road
  s.fill(27, 3, 2, 9, 'd'); // north road
  s.fill(27, 22, 2, 14, 'd'); // south road and the bridge
  // your farm (west)
  s.field(3, 5, 9, 6, 0).put('farmhouse', 12, 14).fill(13, 15, 2, 1, 'd').fence(2, 4, 12, 11);
  s.fence(3, 19, 10, 24, 'wood').put('chicken', 5, 21).put('chicken', 8, 22).put('scarecrow', 13, 8);
  // the square: market and board in the middle, shops round it
  s.put('stall', 26, 17).put('board', 30, 17).put('lamp', 22, 14).put('lamp', 33, 14).put('lamp', 22, 20).put('lamp', 33, 20);
  s.put('seed_shop', 20, 11).put('mayor_hall', 30, 11).put('blacksmith', 21, 24).put('bakery', 31, 24).put('barrel', 25, 21);
  // ranch to the east
  s.put('barn', 44, 14).fence(42, 18, 52, 25, 'wood').put('cow', 45, 21).put('sheep', 48, 20).put('pig', 50, 23).put('sheep', 44, 23);
  s.put('inn', 37, 11);
  // lots: north-west woods, north-east rocks, south pond, far bank field
  s.fill(40, 4, 6, 4, 'w').put('duck', 42, 5);
  s.scatter(31, 2, 22, 7, ['rock', 'rock', 'bramble'], 9, 5);
  s.scatter(2, 25, 22, 5, ['stump', 'bramble', 'stump'], 7, 9);
  s.trees([[1, 1], [6, 1], [16, 1], [22, 2], [20, 6], [53, 9], [54, 26], [38, 27], [44, 28], [18, 27]]);
  s.trees([[11, 1], [25, 7], [50, 2]], 'birch');
  s.scatter(0, 34, W, 2, ['oak', 'bush'], 4, 3);
  s.put('bridge', 27, 31);
  s.plot(2, 4, 11, 8, 'rgba(255,214,72,0.9)'); // yours
  s.plot(31, 2, 22, 8, 'rgba(255,255,255,0.7)');
  s.plot(2, 25, 22, 5, 'rgba(255,255,255,0.7)');
  s.plot(36, 26, 18, 4, 'rgba(255,255,255,0.7)');
  s.plot(0, 34, W, 2, 'rgba(255,255,255,0.7)');
  render(s, path.join(out, 'option_a.png'), 21);
}

// ---------- B: a river valley, farm and village side by side on the north bank ----------
{
  const s = Scene(W, H);
  s.fill(0, 19, W, 3, 'w'); // the river through the middle
  s.fill(2, 14, 52, 2, 'd'); // the river road
  s.fill(26, 6, 2, 8, 'd').fill(21, 6, 13, 2, 'd'); // the village lane
  s.fill(15, 16, 2, 3, 'd').fill(15, 22, 2, 8, 'd'); s.fill(40, 16, 2, 3, 'd').fill(40, 22, 2, 8, 'd'); // two bridges
  // your farm: west, north bank
  s.field(2, 4, 9, 6, 1).put('farmhouse', 11, 12).fence(1, 3, 10, 10).fence(2, 11, 9, 13, 'wood');
  s.put('chicken', 4, 12).put('chicken', 7, 12);
  // the village: just east of the farm
  s.put('stall', 18, 12).put('board', 22, 12).put('seed_shop', 20, 5).put('mayor_hall', 28, 5).put('bakery', 22, 11).put('blacksmith', 28, 12);
  s.put('inn', 33, 12).put('lamp', 19, 9).put('lamp', 31, 9);
  // south bank: ranch and plots
  s.put('barn', 44, 26).fence(42, 29, 53, 34, 'wood').put('cow', 45, 31).put('sheep', 48, 31).put('pig', 51, 32);
  s.scatter(2, 23, 11, 10, ['rock', 'rock', 'bramble'], 8, 3);
  s.scatter(19, 23, 18, 4, ['stump', 'bramble'], 9, 4);
  s.fill(23, 29, 7, 4, 'w').put('duck', 25, 30);
  // north-east woods
  s.scatter(37, 2, 16, 9, ['stump', 'bramble', 'stump'], 7, 11);
  s.trees([[1, 0], [6, 0], [13, 1], [18, 1], [36, 1], [44, 0], [52, 1], [54, 12], [0, 34], [14, 34], [34, 34]]);
  s.trees([[24, 1], [48, 3], [10, 34]], 'birch');
  s.put('bridge', 15, 19).put('bridge', 40, 19);
  s.plot(1, 3, 10, 8, 'rgba(255,214,72,0.9)');
  s.plot(37, 2, 17, 10, 'rgba(255,255,255,0.7)');
  s.plot(2, 23, 12, 11, 'rgba(255,255,255,0.7)');
  s.plot(18, 23, 20, 11, 'rgba(255,255,255,0.7)');
  render(s, path.join(out, 'option_b.png'), 33);
}

// ---------- C: compact, the village right next door and land growing round your farm ----------
{
  const s = Scene(W, H);
  s.fill(0, 30, W, 3, 'w');
  s.fill(4, 16, 46, 2, 'd'); // main road
  s.fill(34, 8, 2, 8, 'd').fill(30, 8, 14, 2, 'd'); // village lane
  s.fill(21, 18, 2, 15, 'd'); // to the bridge
  // your farm in the middle-left
  s.field(8, 8, 10, 6, 2).put('farmhouse', 18, 15).fence(7, 7, 18, 14).fence(8, 19, 15, 24, 'wood').put('chicken', 10, 21).put('chicken', 13, 22);
  // village right next door
  s.put('stall', 25, 15).put('board', 29, 15).put('seed_shop', 29, 7).put('mayor_hall', 36, 7).put('blacksmith', 31, 21).put('bakery', 37, 21);
  s.put('inn', 43, 14).put('lamp', 27, 12).put('lamp', 33, 12);
  s.put('barn', 44, 23).fence(43, 26, 53, 29, 'wood').put('cow', 45, 28).put('sheep', 49, 27);
  // land around the farm: woods north, rocks west, pond south, river field across the bridge
  s.scatter(6, 1, 18, 5, ['stump', 'bramble'], 6, 2);
  s.scatter(0, 8, 6, 18, ['rock', 'rock', 'bramble'], 6, 7);
  s.fill(12, 25, 7, 4, 'w').put('duck', 14, 26);
  s.trees([[2, 1], [26, 1], [30, 2], [42, 1], [50, 2], [54, 8], [1, 27], [26, 26], [52, 34], [8, 34], [30, 34]]);
  s.trees([[46, 3], [18, 34]], 'birch');
  s.put('bridge', 21, 30);
  s.plot(7, 7, 12, 8, 'rgba(255,214,72,0.9)');
  s.plot(6, 1, 18, 5, 'rgba(255,255,255,0.7)');
  s.plot(0, 8, 6, 18, 'rgba(255,255,255,0.7)');
  s.plot(6, 25, 14, 4, 'rgba(255,255,255,0.7)');
  s.plot(0, 33, W, 3, 'rgba(255,255,255,0.7)');
  render(s, path.join(out, 'option_c.png'), 45);
}

// ---------- D: pinwheel for multiplayer; 4 farm lots round a shared square, each lot's land spins clockwise ----------
{
  const s = Scene(80, 50);
  const YOU = 'rgba(255,214,72,0.95)', FRIEND = 'rgba(140,200,255,0.95)', SALE = 'rgba(255,255,255,0.75)';
  // shared village square, roads to each lot
  s.fill(30, 18, 20, 14, 'd').fill(36, 12, 2, 6, 'd').fill(42, 32, 2, 6, 'd').fill(19, 26, 11, 2, 'd').fill(50, 24, 10, 2, 'd');
  s.put('stall', 38, 25).put('board', 42, 25).put('lamp', 32, 20).put('lamp', 47, 20).put('lamp', 32, 30).put('lamp', 47, 30);
  s.put('seed_shop', 31, 22).put('mayor_hall', 44, 22).put('bakery', 31, 30).put('blacksmith', 45, 30).put('barrel', 35, 28);
  s.put('inn', 23, 23).put('barn', 52, 22).fence(51, 27, 58, 31, 'wood').put('cow', 53, 29).put('sheep', 56, 28).put('pig', 55, 30);
  // N lot, land east
  s.fence(31, 2, 41, 7).field(32, 3, 9, 4, 0).put('farmhouse', 35, 11).put('chicken', 40, 10).put('chicken', 41, 9);
  s.scatter(43, 2, 16, 10, ['bramble', 'stump', 'rock'], 7, 13);
  // E lot, land south
  s.fence(64, 17, 71, 26).field(65, 18, 6, 8, 1).put('farmhouse', 60, 26).put('chicken', 61, 28).put('chicken', 63, 28);
  s.scatter(60, 29, 12, 16, ['stump', 'stump', 'bramble'], 7, 17);
  // S lot, land west
  s.fence(37, 43, 47, 47).field(38, 44, 9, 3, 2).put('farmhouse', 41, 42).put('chicken', 46, 41).put('chicken', 47, 40);
  s.scatter(21, 38, 16, 10, ['bramble', 'rock', 'stump'], 7, 19);
  // W lot (you), land north
  s.fence(8, 21, 14, 31).field(9, 22, 5, 9, 3).put('farmhouse', 15, 27).put('chicken', 16, 30).put('chicken', 18, 29);
  s.scatter(8, 5, 12, 16, ['rock', 'rock', 'bramble'], 7, 23);
  // shared wild land: woods NW, pond NE, quarry SW, river SE with the bridge to the far bank
  s.scatter(20, 0, 11, 17, ['oak', 'oak', 'birch', 'stump'], 4, 29);
  s.fill(62, 4, 11, 6, 'w').put('duck', 65, 5).put('duck', 69, 7);
  s.fill(2, 37, 13, 9, 'd').scatter(2, 37, 13, 9, ['rock'], 1, 31);
  for (let j = 37; j < 46; j++) for (let i = 2; i < 15; i++) if ((i * 7 + j * 3) % 5 === 0) s.put('rock', i, j);
  s.fill(48, 45, 32, 3, 'w').put('bridge', 57, 45).put('duck', 70, 46);
  s.trees([[1, 2], [4, 1], [1, 8], [3, 15], [1, 20], [2, 33], [76, 3], [77, 12], [76, 20], [77, 28], [75, 36], [77, 42], [50, 34], [53, 40], [59, 2], [60, 13], [74, 14], [17, 47], [5, 48]]);
  s.trees([[0, 27], [78, 33], [61, 34]], 'birch');
  s.plot(8, 21, 12, 12, YOU).plot(8, 5, 12, 16, SALE);
  s.plot(31, 2, 12, 10, FRIEND).plot(43, 2, 16, 10, SALE);
  s.plot(60, 17, 12, 12, FRIEND).plot(60, 29, 12, 16, SALE);
  s.plot(37, 38, 12, 10, FRIEND).plot(21, 38, 16, 10, SALE);
  render(s, path.join(out, 'option_d.png'), 57);
}
