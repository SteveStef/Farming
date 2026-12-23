// Turns the sprite code in art.js into the PNG files the game loads.
// Run from the project folder:  node tools/export.js
const fs = require('fs');
const path = require('path');
const zlib = require('zlib');
const A = require('./art.js')();

const ROOT = path.join(__dirname, '..', 'assets');
const T = 16;

// ---------- tiny PNG writer ----------
const CRC = new Int32Array(256).map((_, n) => { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; return c; });
const crc32 = buf => { let c = -1; for (const b of buf) c = CRC[(c ^ b) & 255] ^ (c >>> 8); return (c ^ -1) >>> 0; };
const chunk = (type, data) => {
  const len = Buffer.alloc(4); len.writeUInt32BE(data.length);
  const td = Buffer.concat([Buffer.from(type), data]); const crc = Buffer.alloc(4); crc.writeUInt32BE(crc32(td));
  return Buffer.concat([len, td, crc]);
};
const rgba = c => {
  if (!c) return [0, 0, 0, 0];
  if (c.startsWith('rgba')) { const [r, g, b, a] = c.slice(5, -1).split(',').map(Number); return [r, g, b, Math.round(a * 255)]; }
  return [parseInt(c.slice(1, 3), 16), parseInt(c.slice(3, 5), 16), parseInt(c.slice(5, 7), 16), 255];
};
const canvas = (W, H) => ({ W, H, px: new Uint8Array(W * H * 4) });
const blit = (cv, s, ox, oy, opts = {}) => {
  for (let y = 0; y < s.H; y++) for (let x = 0; x < s.W; x++) {
    const sx = opts.flip ? s.W - 1 - x : x, c = s.c[y * s.W + sx];
    if (!c) continue;
    const X = ox + x, Y = oy + y; if (X < 0 || Y < 0 || X >= cv.W || Y >= cv.H) continue;
    const [r, g, b, a] = rgba(c), i = (Y * cv.W + X) * 4, da = cv.px[i + 3] / 255, sa = a / 255, oa = sa + da * (1 - sa);
    if (oa <= 0) continue;
    cv.px[i] = Math.round((r * sa + cv.px[i] * da * (1 - sa)) / oa); cv.px[i + 1] = Math.round((g * sa + cv.px[i + 1] * da * (1 - sa)) / oa);
    cv.px[i + 2] = Math.round((b * sa + cv.px[i + 2] * da * (1 - sa)) / oa); cv.px[i + 3] = Math.round(oa * 255);
  }
};
const save = (rel, cv) => {
  const raw = Buffer.alloc((cv.W * 4 + 1) * cv.H);
  for (let y = 0; y < cv.H; y++) { raw[y * (cv.W * 4 + 1)] = 0; Buffer.from(cv.px.buffer, y * cv.W * 4, cv.W * 4).copy(raw, y * (cv.W * 4 + 1) + 1); }
  const ihdr = Buffer.alloc(13); ihdr.writeUInt32BE(cv.W, 0); ihdr.writeUInt32BE(cv.H, 4); ihdr[8] = 8; ihdr[9] = 6;
  const png = Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ihdr), chunk('IDAT', zlib.deflateSync(raw, { level: 9 })), chunk('IEND', Buffer.alloc(0))]);
  const file = path.join(ROOT, rel); fs.mkdirSync(path.dirname(file), { recursive: true }); fs.writeFileSync(file, png);
  console.log('  ' + rel.padEnd(28) + cv.W + ' x ' + cv.H);
};
const one = s => { const cv = canvas(s.W, s.H); blit(cv, s, 0, 0); return cv; };
const crop = (s, x0, y0, w, h) => { const o = A.spr(w, h); for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) o.c[y * w + x] = s.c[(y0 + y) * s.W + x0 + x]; return o; };

console.log('Writing assets:');

// ---------- ground tiles ----------
// Each non-grass terrain gets a 16 x 17 atlas. The tile at (mask % 16, mask / 16) is that terrain with grass
// on the neighbours set in the 8-bit mask: N=1 NE=2 E=4 SE=8 S=16 SW=32 W=64 NW=128. Row 16 holds plain variants.
const DIRS = [[0, -1], [1, -1], [1, 0], [1, 1], [0, 1], [-1, 1], [-1, 0], [-1, -1]];
for (const [code, name] of [['d', 'dirt'], ['t', 'soil'], ['w', 'water']]) {
  const cv = canvas(16 * T, 17 * T);
  for (let m = 0; m < 256; m++) {
    const map = [[code, code, code], [code, code, code], [code, code, code]];
    DIRS.forEach(([dx, dy], i) => { if (m & (1 << i)) map[1 + dy][1 + dx] = 'g'; });
    const s = A.terrain(map.map(r => r.join('')), 100 + m, code);
    blit(cv, crop(s, T, T, T, T), (m % 16) * T, Math.floor(m / 16) * T);
  }
  for (let v = 0; v < 4; v++) blit(cv, crop(A.terrain([code + code + code, code + code + code, code + code + code], 900 + v, code), T, T, T, T), v * T, 16 * T);
  save('tiles/' + name + '.png', cv);
}
// grass: 3 plain variants and one with flowers
{
  const cv = canvas(4 * T, T);
  for (let v = 0; v < 4; v++) {
    const s = crop(A.terrain(['ggg', 'ggg', 'ggg'], 40 + v), T, T, T, T);
    if (v === 3) [[3, 4, 'white.4'], [11, 3, 'pink.3'], [7, 11, 'white.4'], [13, 12, 'berry.3']].forEach(([x, y, c]) => {
      A.set(s, x, y + 1, 'grass.1'); [[-1, 0], [1, 0], [0, -1], [0, 1]].forEach(([a, b]) => A.set(s, x + a, y + b, c)); A.set(s, x, y, 'gold.3'); });
    blit(cv, s, v * T, 0);
  }
  save('tiles/grass.png', cv);
}

// ---------- farmer: idle then the walk cycle, x 3 rows (down, up, side facing right) ----------
// Frames are 16 x 22; the idle feet rest on row 20. The style is one of A.FARMER_STYLES (see the
// walking-options canvas); 'soft' is 7 columns: idle + a 6-pose cycle.
const FARMER_WALK = 'soft';
{
  const st = A.FARMER_STYLES[FARMER_WALK], H = A.FARMER.height, cols = st.down.length, cv = canvas(cols * 16, 3 * H);
  ['down', 'up', 'side'].forEach((d, row) => st[d].forEach((rows, colI) => blit(cv, A.farmerFrame(rows), colI * 16, row * H)));
  save('sprites/farmer.png', cv);
}
// ---------- animals (face left): walkers get idle + a 4-pose cycle in one row; the duck is one frame ----------
const ANIMAL_WALK = 'nod';
for (const [n, s] of Object.entries(A.animals)) {
  const walk = A.ANIMAL_WALKS[n];
  if (!walk) { save('sprites/' + n + '.png', one(s)); continue; }
  const frames = walk[ANIMAL_WALK], cv = canvas(frames.length * s.W, s.H);
  frames.forEach((f, i) => blit(cv, f, i * s.W, 0));
  save('sprites/' + n + '.png', cv);
}

// ---------- crops: rows carrot, tomato, wheat, pumpkin, strawberry, cabbage; columns seeds, sprout, growing, ready, harvested ----------
const V = require('./village.js')(A);
const U = require('./upkeep.js')(A);
{
  const all = [...A.crops, ...V.newCrops], cv = canvas(5 * T, all.length * T);
  all.forEach(([, st], r) => st.forEach((s, c) => blit(cv, s, c * T, r * T)));
  save('sprites/crops.png', cv);
}

// ---------- props ----------
const PROP_FILES = { 'Oak': 'oak', 'Autumn birch': 'birch', 'Bush': 'bush', 'Berry bush': 'berry_bush', 'Rock': 'rock', 'Stump': 'stump',
  'Crop sign': 'sign', 'Barrel': 'barrel', 'Picket fence': 'picket_fence', 'Wood fence': 'wood_fence', 'Bee': 'bee' };
A.props.forEach(([n, s]) => save('props/' + PROP_FILES[n] + '.png', one(s)));

// ---------- decor: tall grass x2, daisies, tulips, bluebells; lily pads (plain, flowering) ----------
{
  const cv = canvas(5 * T, T); A.decor.forEach((s, i) => blit(cv, s, i * T, 0)); save('props/decor.png', cv);
  const lv = canvas(2 * T, T); A.lilies.forEach((s, i) => blit(lv, s, i * T, 0)); save('props/lily.png', lv);
}

// ---------- effects: 16 x 8 cells, one effect per row, frames left to right ----------
// rows: 0 rain splash, 1 rain ripple, 2 big ripple, 3 dust puff, 4 sparkle, 5 green leaf, 6 orange leaf,
//       7 orange butterfly, 8 white butterfly, 9 blue butterfly, 10 puddles, 11 duck wake
{
  const W = 16, H = 8, cv = canvas(6 * W, 12 * H);
  const put = (col, row, x, y, c) => { if (x < 0 || y < 0 || x >= W || y >= H) return; const o = A.spr(1, 1); o.c[0] = c; blit(cv, o, col * W + x, row * H + y); };
  // 1 px ellipse outline centred between pixels 7 and 8, so it is symmetric
  const ring = (col, row, rx, ry, c) => {
    const inside = (x, y) => ((x + 0.5 - 8) / rx) ** 2 + ((y + 0.5 - 4) / ry) ** 2 <= 1;
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++)
      if (inside(x, y) && (!inside(x + 1, y) || !inside(x - 1, y) || !inside(x, y + 1) || !inside(x, y - 1))) put(col, row, x, y, c);
  };
  const map = (col, row, rows, legend) => rows.forEach((r, y) => [...r].forEach((ch, x) => { if (legend[ch]) put(col, row, x, y, legend[ch]); }));
  const FOAM = '#d8f0ff', LIGHT = 'rgba(216,240,255,0.75)', FAINT = 'rgba(216,240,255,0.45)';
  // rain splash
  [[[7, 5], [8, 5]], [[6, 4], [9, 4], [7, 3], [8, 3]], [[5, 4], [10, 4], [6, 2], [9, 2], [7, 5], [8, 5]], [[4, 5], [11, 5], [5, 3], [10, 3]]]
    .forEach((pts, f) => pts.forEach(([x, y]) => put(f, 0, x, y, f === 3 ? FAINT : FOAM)));
  // rain ripple and big ripple
  [[1.2, 0.8, FOAM], [2.2, 1.3, FOAM], [3.2, 1.8, LIGHT], [4.2, 2.3, FAINT]].forEach(([rx, ry, c], f) => ring(f, 1, rx, ry, c));
  [[2.2, 1.3, FOAM], [3.2, 1.8, FOAM], [4.2, 2.3, FOAM], [5.2, 2.8, LIGHT], [6.2, 3.3, LIGHT], [7.2, 3.8, FAINT]].forEach(([rx, ry, c], f) => {
    ring(f, 2, rx, ry, c); if (f > 1 && f < 5) ring(f, 2, rx - 2.4, ry - 1.2, FAINT); });
  // dust puff
  const DUST = ['#f6e8cc', '#dcc49c', '#c2a67c'];
  [[1.4], [2.2], [2.8], [3.0]].forEach(([r], f) => {
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
      const dx = x + 0.5 - 7.5, dy = (y + 0.5 - 5) * 1.3, d = Math.hypot(dx, dy);
      if (d > r) continue;
      if (f === 3 && (x + y) % 2) continue;
      put(f, 3, x, y, dy > r * 0.35 ? DUST[1] : (d > r - 0.8 && dy > -0.5 ? DUST[1] : DUST[0]));
    }
  });
  // sparkle
  const SPK = '#ffffff', SPK2 = '#bfe8ff';
  map(0, 4, ['', '', '', '.......X'], { X: SPK2 });
  map(1, 4, ['', '', '.......o', '......oXo', '.......o'], { X: SPK, o: SPK2 });
  map(2, 4, ['', '.......o', '.......o', '.....ooXoo', '.......o', '.......o'], { X: SPK, o: SPK2 });
  map(3, 4, ['', '', '', '.......o'], { o: SPK2 });
  // leaves: four tumbling frames
  const LEAF = [['......aB', '.....aab', '.....bb'], ['......a', '......aB', '......ab', '......b'], ['.....Ba', '.....baa', '......bb'], ['.....aa', '.....ab', '......b']];
  [[5, R2('leaf')], [6, R2('autumn')]].forEach(([row, r]) => LEAF.forEach((rows, f) => map(f, row, ['', '', ...rows], { a: r[3], b: r[1], B: r[4] })));
  function R2(n) { return A.R[n]; }
  // butterflies: wings open, wings up
  [[7, 'orange'], [8, 'white'], [9, 'denim']].forEach(([row, n]) => {
    const r = A.R[n], L = { a: r[3], b: r[2], k: '#2b1d1e', s: r[4] };
    map(0, row, ['', '.....ab.ba', '.....aakaa', '.....sbkbs', '......a.a'], L);
    map(1, row, ['', '......ak', '......aka', '......bk', '.......k'], L);
  });
  // puddles
  const Wt = A.R.water;
  for (const [f, rx, ry] of [[0, 5.2, 2.4], [1, 3.6, 1.8]]) {
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
      const dx = (x + 0.5 - 7.5) / rx, dy = (y + 0.5 - 4) / ry, d = dx * dx + dy * dy;
      if (d > 1) continue;
      put(f, 10, x, y, d > 0.6 && dy > 0 ? 'rgba(44,100,168,0.85)' : (dx < -0.2 && dy < -0.1 && d > 0.35 ? 'rgba(168,220,250,0.9)' : 'rgba(62,134,204,0.8)'));
    }
  }
  // duck wake
  map(0, 11, ['', '', '', '', '...o......o', '....o....o'], { o: FOAM });
  map(1, 11, ['', '', '', '', '..o........o', '...o......o'], { o: LIGHT });
  map(2, 11, ['', '', '', '', '.o..........o', '..o........o'], { o: FAINT });
  save('fx/fx.png', cv);
}

// ---------- icons: hoe, watering can, axe, pickaxe, seed bag, heart, coin, sun ----------
{
  const cv = canvas(8 * T, T);
  A.tools.forEach(([, s], i) => blit(cv, s, i * T, 0));
  save('ui/icons.png', cv);
}

// ---------- wet soil: the soil atlas with darker, damp colours (used for watered tiles) ----------
{
  const wet = { '#2e1a12': '#1e110c', '#5e3a24': '#3e2516', '#7a4c2e': '#50301c', '#94603a': '#623c24', '#ae7a4c': '#7a4e30' };
  // same loop as the soil atlas above, then swap the colours
  const cv = canvas(16 * T, 17 * T);
  for (let m = 0; m < 256; m++) {
    const mp = [['t', 't', 't'], ['t', 't', 't'], ['t', 't', 't']];
    DIRS.forEach(([dx, dy], i) => { if (m & (1 << i)) mp[1 + dy][1 + dx] = 'g'; });
    blit(cv, crop(A.terrain(mp.map(r => r.join('')), 100 + m, 't'), T, T, T, T), (m % 16) * T, Math.floor(m / 16) * T);
  }
  for (let v = 0; v < 4; v++) blit(cv, crop(A.terrain(['ttt', 'ttt', 'ttt'], 900 + v, 't'), T, T, T, T), v * T, 16 * T);
  const hex = (r, g, b) => '#' + [r, g, b].map(v => v.toString(16).padStart(2, '0')).join('');
  for (let i = 0; i < cv.px.length; i += 4) {
    const to = wet[hex(cv.px[i], cv.px[i + 1], cv.px[i + 2])];
    if (to && cv.px[i + 3]) { cv.px[i] = parseInt(to.slice(1, 3), 16); cv.px[i + 1] = parseInt(to.slice(3, 5), 16); cv.px[i + 2] = parseInt(to.slice(5, 7), 16); }
  }
  save('tiles/soil_wet.png', cv);
}

// ---------- village: buildings, stall, notice board, bridge, signs, festival decorations ----------
for (const [n, s] of Object.entries(V.buildings)) save('buildings/' + n + '.png', one(s));
save('buildings/market_stall.png', one(V.stall(false)));
save('buildings/market_stall_broken.png', one(V.stall(true)));
save('buildings/notice_board.png', one(V.noticeBoard()));
save('buildings/bridge.png', one(V.bridge(false)));
save('buildings/bridge_broken.png', one(V.bridge(true)));
save('props/for_sale.png', one(V.forSale()));
save('props/bunting.png', one(V.bunting()));
save('props/lamp.png', one(V.lamp()));

// ---------- animal goods (egg, milk, wool, truffle) and seed packets, 16 x 16 each in a row ----------
{
  const cv = canvas(V.goods.length * T, T); V.goods.forEach(([, s], i) => blit(cv, s, i * T, 0)); save('sprites/goods.png', cv);
  const pv = canvas(V.packets.length * T, T); V.packets.forEach(([, s], i) => blit(pv, s, i * T, 0)); save('ui/seeds.png', pv);
  // tools: hoe basic, copper, gold, then watering can basic, copper, gold, then axe, pickaxe, fishing rod
  // rows: hoe, can, axe, pickaxe, rod, shovel (one kind only, in the first column); columns: basic, copper, gold
  const tlist = [...V.tools, ...U.tiers(U.axeIcon, 'stone'), ...U.tiers(U.pickIcon, 'stone'), U.rodTier(0), U.rodTier(1), U.rodTier(2)];
  const tv = canvas(3 * T, 6 * T); tlist.forEach((s, i) => blit(tv, s, (i % 3) * T, Math.floor(i / 3) * T));
  blit(tv, U.shovelIcon(), 0, 5 * T); save('ui/tools.png', tv);
  // hand, backpack, worker, star
  const uv = canvas(V.ui.length * T, T); V.ui.forEach(([, s], i) => blit(uv, s, i * T, 0)); save('ui/extra.png', uv);
}

// ---------- farm upkeep and fishing (tools/upkeep.js) ----------
// props/wild.png: rock, stump, bramble. sprites/weeds.png: 2 looks. sprites/crow.png: stand, peck, wings up, wings down.
// props/scarecrow.png 16 x 24. sprites/fish.png: one 16 x 16 fish per column in the order of upkeep.js FISH. sprites/bobber.png 8 x 8.
{
  const row = (list, name) => { const cv = canvas(list.length * T, T); list.forEach((s, i) => blit(cv, s, i * T, 0)); save(name, cv); };
  row([U.rock(), U.stump(), U.bramble()], 'props/wild.png');
  row([U.weed(0), U.weed(1)], 'sprites/weeds.png');
  row([0, 1, 2, 3].map(U.crow), 'sprites/crow.png');
  row(U.FISH.map(([, s]) => s), 'sprites/fish.png');
  save('props/scarecrow.png', one(U.scarecrow()));
  save('sprites/bobber.png', one(U.bobber()));
}

// ---------- the farmer carrying and using tools (tools/held.js), frames 40 x 40 with the farmer at (12, 10) ----------
// farmer_carry.png: 7 columns like farmer.png; rows hoe basic/copper/gold, can basic/copper/gold, seeds, axe, pickaxe, rod, shovel,
//   3 rows each (down, up, side facing right).
// farmer_use.png: up to 4 columns; rows hoe x3 tiers, can x3 tiers, then seeds for each crop in crops.png row order, axe, pickaxe, rod, shovel,
//   3 rows each (down, up, side).
{
  const HA = require('./held.js')(A), F = 40, DIRS = ['down', 'up', 'side'];
  const carry = [['hoe', 0], ['hoe', 1], ['hoe', 2], ['can', 0], ['can', 1], ['can', 2], ['seeds:carrot', 0],
    ['axe', 0], ['axe', 1], ['axe', 2], ['pick', 0], ['pick', 1], ['pick', 2], ['rod', 0], ['rod', 1], ['rod', 2], ['shovel', 0]];
  const cv = canvas(7 * F, carry.length * 3 * F);
  carry.forEach(([item, tier], k) => DIRS.forEach((d, r) => HA.walk(d, item, 'carry', tier).forEach((f, col) => blit(cv, f, col * F, (k * 3 + r) * F))));
  save('sprites/farmer_carry.png', cv);
  const crops = ['carrot', 'tomato', 'wheat', 'pumpkin', 'strawberry', 'cabbage', 'radish'];
  const use = [['hoe', 0], ['hoe', 1], ['hoe', 2], ['can', 0], ['can', 1], ['can', 2], ...crops.map((c) => ['seeds:' + c, 0]),
    ['axe', 0], ['axe', 1], ['axe', 2], ['pick', 0], ['pick', 1], ['pick', 2], ['rod', 0], ['rod', 1], ['rod', 2], ['shovel', 0]];
  const uv = canvas(4 * F, use.length * 3 * F);
  use.forEach(([item, tier], k) => DIRS.forEach((d, r) => HA.use(d, item, tier).forEach((f, col) => blit(uv, f, col * F, (k * 3 + r) * F))));
  save('sprites/farmer_use.png', uv);
}

// ---------- villagers and workers: same layout as farmer.png (7 columns x 3 rows: down, up, side) ----------
for (const [n, [head, pal]] of Object.entries(V.people)) {
  const p = A.person(head, pal), cv = canvas(7 * 16, 3 * 22);
  ['down', 'up', 'side'].forEach((d, row) => p[d].forEach((f, col) => blit(cv, f, col * 16, row * 22)));
  save('people/' + n + '.png', cv);
  // workers fish with the farmer's rod: the cast from farmer_use.png in their own look, 4 columns x (rod tiers 0-2 x down, up, side)
  if (n.startsWith('worker_')) {
    const HW = require('./held.js')(A, { head, pal }), F = 40, fv = canvas(4 * F, 9 * F);
    [0, 1, 2].forEach((tier) => ['down', 'up', 'side'].forEach((d, r) => HW.use(d, 'rod', tier).forEach((f, col) => blit(fv, f, col * F, (tier * 3 + r) * F))));
    save('people/' + n + '_fish.png', fv);
  }
}
console.log('Done.');
