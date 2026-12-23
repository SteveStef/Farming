// The farmer holding and using things: the hoe, the watering can and seed packets.
// Built on the farmer's walk sheet from art.js (soft step), with tools drawn in the same outlined pixel style.
// Every frame is 40 x 40 with the 16 x 22 farmer in the middle (at 12, 10), so a tool can reach
// the tile in front in any direction. Side frames face right; flip them for left, like the walk sheet.
//
//   const H = HeldArt(makeArt())
//   H.walk(dir, item, style, tier)  -> frames (idle + walk cycle) for style 'hand' | 'carry' | 'badge'
//   H.use(dir, item, tier)          -> frames of the action: hoe swing, watering, sowing
// item: 'hoe' | 'can' | 'seeds:carrot' (any crop) ; tier: 0 basic, 1 copper, 2 gold
function HeldArt(A, look) {
  // look: optional { head, pal } to draw a villager or worker (art.js person) in place of the farmer
  const { R } = A;
  const W = 40, H = 40, FX = 12, FY = 10, K = '#2b1d1e';
  const STYLE = look ? A.personRows(A.HEADS[look.head]) : A.FARMER_STYLES.soft;
  const TIER = { hoe: ['stone', 'orange', 'gold'], can: ['water', 'orange', 'gold'], axe: ['stone', 'orange', 'gold'], pick: ['stone', 'orange', 'gold'], rod: ['stone', 'orange', 'gold'] };
  const CROP_RADISH = 'red';
  const CROP = { carrot: 'orange', tomato: 'red', wheat: 'straw', pumpkin: 'orange', strawberry: 'red', cabbage: 'leaf', radish: CROP_RADISH };
  const PACKET = { carrot: 'orange', tomato: 'red', wheat: 'straw', pumpkin: 'orange', strawberry: 'pink', cabbage: 'leaf', radish: 'red' };

  // ---------- layers: plain colour grids ----------
  const layer = () => ({ W, H, c: new Array(W * H).fill(null) });
  const put = (l, x, y, c) => { x = Math.round(x); y = Math.round(y); if (x >= 0 && y >= 0 && x < W && y < H) l.c[y * W + x] = c; };
  const get = (l, x, y) => (x >= 0 && y >= 0 && x < W && y < H ? l.c[y * W + x] : null);
  const line = (l, x0, y0, x1, y1, c) => {
    const n = Math.max(Math.abs(x1 - x0), Math.abs(y1 - y0)) || 1;
    for (let i = 0; i <= n; i++) put(l, x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n, typeof c === 'function' ? c(i / n) : c);
  };
  const stamp = (l, ox, oy, rows, legend, flip) => rows.forEach((r, y) => [...r].forEach((ch, x) => {
    if (legend[ch]) put(l, ox + (flip ? r.length - 1 - x : x), oy + y, legend[ch]);
  }));
  // the game's outline: a dark pixel on every empty side of the shape
  const outlined = (l) => {
    const o = layer();
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
      if (l.c[y * W + x]) { o.c[y * W + x] = l.c[y * W + x]; continue; }
      if (get(l, x - 1, y) || get(l, x + 1, y) || get(l, x, y - 1) || get(l, x, y + 1)) o.c[y * W + x] = K;
    }
    return o;
  };
  const over = (base, top) => { top.c.forEach((c, i) => { if (c) base.c[i] = c; }); return base; };

  // ---------- the farmer ----------
  const farmer = (rows) => { const s = look ? A.personFrame(rows, look.pal) : A.farmerFrame(rows), l = layer();
    for (let y = 0; y < s.H; y++) for (let x = 0; x < s.W; x++) { const c = s.c[y * s.W + x]; if (c) put(l, FX + x, FY + y, c); }
    return l; };
  // hands are the skin pixels below the face
  const hands = (rows) => { const out = [];
    rows.forEach((r, y) => { if (y < 14) return; [...r].forEach((ch, x) => { if (ch === 's') out.push({ x: FX + x, y: FY + y }); }); });
    return out; };
  // take the arms off so they can be drawn holding something
  const noArms = (rows, dir, which = 'both') => rows.map((r, y) => {
    let a = [...r];
    if (dir === 'side') { if (y >= 14 && y <= 18) a = a.map((ch) => (ch === 's' ? 'b' : ch)); return a.join(''); }
    if (y === 15 || y === 16 || y === 17) {
      // the arms sit outside the body outline at x 4 and x 11
      if (which !== 'right') { for (let x = 0; x < 4; x++) a[x] = '.'; }
      if (which !== 'left') { for (let x = 12; x < 16; x++) a[x] = '.'; }
    }
    return a.join('');
  });
  const shoulder = { down: [[FX + 3, FY + 14], [FX + 12, FY + 14]], up: [[FX + 3, FY + 14], [FX + 12, FY + 14]], side: [[FX + 7, FY + 14]] };
  const SKIN = (look && look.pal.s) || R.skin[3], SLEEVE = (look && look.pal.w) || R.white[3];
  // an arm from the shoulder to the hand: a sleeve, then the hand
  const arm = (l, [sx, sy], [hx, hy]) => {
    line(l, sx, sy, hx, hy, (t) => (t > 0.72 ? SKIN : SLEEVE));
    put(l, hx, hy, SKIN);
  };

  // ---------- the things ----------
  const ramp = (name) => R[name];
  // a hoe from its head (hx, hy) back along (dx, dy) for len pixels; the blade sticks out along (bx, by)
  const hoe = (l, hx, hy, dx, dy, len, bx, by, tier = 0) => {
    const m = ramp(TIER.hoe[tier]), n = Math.hypot(dx, dy); dx /= n; dy /= n;
    line(l, hx + dx, hy + dy, hx + dx * len, hy + dy * len, (t) => (t > 0.85 ? R.wood[1] : R.wood[3]));
    put(l, hx, hy, m[3]); put(l, hx + bx, hy + by, m[3]); put(l, hx + 2 * bx, hy + 2 * by, m[2]);
    put(l, hx + 2 * bx + dx, hy + 2 * by + dy, m[1]); put(l, hx + bx - dx * 0, hy + by, m[4]);
  };
  // the axe: a wide wedge on the blade side; the pickaxe: a curved point on both sides; the rod: a long thin pole, line and float
  const axe = (l, hx, hy, dx, dy, len, bx, by, tier = 0) => {
    const m = ramp(TIER.axe[tier]), n = Math.hypot(dx, dy); dx /= n; dy /= n;
    line(l, hx + dx, hy + dy, hx + dx * len, hy + dy * len, (t) => (t > 0.85 ? R.wood[1] : R.wood[3]));
    const px_ = (a, b, c) => put(l, hx + bx * a + dx * b, hy + by * a + dy * b, c);
    if (!bx && !by) { bx = -dy; by = dx; }
    px_(0, 0, m[3]); px_(1, 0, m[3]); px_(1, 1, m[2]); px_(2, 0, m[4]); px_(2, 1, m[3]); px_(2, -1, m[3]); px_(1, -1, m[2]);
  };
  const pick = (l, hx, hy, dx, dy, len, bx, by, tier = 0) => {
    const m = ramp(TIER.pick[tier]), n = Math.hypot(dx, dy); dx /= n; dy /= n;
    line(l, hx + dx, hy + dy, hx + dx * len, hy + dy * len, (t) => (t > 0.85 ? R.wood[1] : R.wood[3]));
    if (!bx && !by) { bx = -dy; by = dx; }
    const px_ = (a, b, c) => put(l, hx + bx * a + dx * b, hy + by * a + dy * b, c);
    px_(0, 0, m[3]); px_(1, 0, m[4]); px_(2, 1, m[3]); px_(-1, 0, m[3]); px_(-2, 1, m[2]); px_(3, 2, m[2]); px_(-3, 2, m[1]);
  };
  const rod = (l, hx, hy, dx, dy, len, bx, by, tier = 0) => {
    const n = Math.hypot(dx, dy); dx /= n; dy /= n; const L = len + 4, m = ramp(TIER.rod[tier]);
    line(l, hx - dx * 3, hy - dy * 3, hx + dx * L, hy + dy * L, (t) => (t > 0.8 ? R.stone[1] : t > 0.25 ? R.wood[3] : R.wood[4]));
    put(l, hx + dx * (L - 2), hy + dy * (L - 2), m[3]); put(l, hx + dx * (L - 3), hy + dy * (L - 3), m[2]); // the reel
    if (tier) put(l, hx - dx * 3, hy - dy * 3, m[4]); // a shiny tip
  };
  // the shovel: a pointed blade straight on from the handle, and a T grip at the far end
  const shovel = (l, hx, hy, dx, dy, len) => {
    const m = ramp('stone'), n = Math.hypot(dx, dy); dx /= n; dy /= n;
    line(l, hx + dx, hy + dy, hx + dx * len, hy + dy * len, (t) => (t > 0.85 ? R.wood[1] : R.wood[3]));
    const ax = -dy, ay = dx; // across the handle
    const P = (a, b, c) => put(l, hx + ax * a - dx * b, hy + ay * a - dy * b, c);
    P(-1, 0, m[2]); P(0, 0, m[3]); P(1, 0, m[2]); P(-1, 1, m[3]); P(0, 1, m[4]); P(1, 1, m[3]); P(0, 2, m[3]);
    const ex = hx + dx * len, ey = hy + dy * len;
    put(l, ex + ax, ey + ay, R.wood[2]); put(l, ex - ax, ey - ay, R.wood[2]);
  };
  const HEADS = { hoe, axe, pick, rod, shovel };
  const CAN_LEVEL = ['.aaa....', 'a...a...', 'aaaaa..b', 'laaaa.b.', 'laaaab..', 'aaaasa..', 'sssss...'];
  const CAN_POUR = ['.aaa....', 'a...a...', 'aaaaa...', 'laaaa...', 'laaaab..', 'aaaasab.', 'sssss..b'];
  const can = (l, x, y, tier = 0, pour = false, flip = false) => {
    const r = ramp(TIER.can[tier]);
    stamp(l, x, y, pour ? CAN_POUR : CAN_LEVEL, { a: r[3], l: r[4], s: r[1], b: r[2] }, flip);
  };
  const packet = (l, x, y, crop) => {
    const p = ramp(PACKET[crop] || 'orange'), c = ramp(CROP[crop] || 'orange');
    stamp(l, x, y, ['pppp', 'wccw', 'wccw', 'wwww'], { p: p[3], w: R.white[3], c: c[3] });
  };
  const pouch = (l, x, y) => stamp(l, x, y, ['.tt.', 'dDDd', 'dddd', '.dd.'], { t: R.red[3], d: R.dirt[3], D: R.dirt[4] });
  // little icons for the badge style (8 x 8, drawn inside an outlined bubble)
  const MINI = {
    hoe: (l, x, y, tier) => hoe(l, x + 5, y + 1, -1, 1, 6, 1, 0, tier),
    can: (l, x, y, tier) => can(l, x, y + 1, tier),
    seeds: (l, x, y, crop) => packet(l, x + 2, y + 2, crop),
  };
  const bubble = (l, x, y) => { for (let j = 0; j < 10; j++) for (let i = 0; i < 10; i++) {
    const corner = (i === 0 || i === 9) && (j === 0 || j === 9); if (!corner) put(l, x + i, y + j, R.white[4]); }
    put(l, x + 1, y + 10, R.white[4]); put(l, x + 2, y + 10, R.white[4]); put(l, x + 1, y + 11, R.white[4]); };

  const seed = (l, x, y, crop) => put(l, x, y, ramp(crop === 'wheat' ? 'straw' : 'dirt')[crop === 'wheat' ? 2 : 4]);
  const drops = (l, pts) => pts.forEach(([x, y]) => put(l, x, y, R.water[4]));
  let dustColor = R.dirt[3];
  const dust = (l, pts) => { if (dustColor) pts.forEach(([x, y]) => put(l, x, y, dustColor)); };

  // put one frame together: things behind the farmer, the farmer, then things in front
  const compose = (rows, front, back, loose) => {
    const out = layer();
    if (back) over(out, outlined(back));
    over(out, farmer(rows));
    if (front) over(out, outlined(front));
    if (loose) over(out, loose); // drops, seeds and dust have no outline
    return out;
  };

  const parse = (item) => { const [kind, crop] = item.split(':'); return { kind, crop: crop || 'carrot' }; };

  // ---------- holding, while standing and walking ----------
  function walk(dir, item, style, tier = 0) {
    let { kind, crop } = parse(item);
    const hoe = HEADS[kind] || HEADS.hoe; if (HEADS[kind]) kind = 'hoe';
    return STYLE[dir].map((rows0, f) => {
      let rows = rows0, front = layer(), back = null, loose = null;
      const dy = (() => { // how far the body has dipped in this frame: find the hat's top row
        const top = rows0.findIndex((r) => r.includes('k')); return top - 1; })();
      if (style === 'badge') {
        const b = layer(); bubble(b, FX + 13, FY - 6 + dy);
        const icon = layer(); MINI[kind](icon, FX + 14, FY - 5 + dy, kind === 'seeds' ? crop : tier);
        front = over(b, outlined(icon));
        return compose(rows, null, null, outlined(front));
      }
      if (style === 'hand') {
        const hs = hands(rows0);
        // which hand holds it: the right one from the front, the left from behind, the visible one from the side
        const h = dir === 'down' ? hs.filter((p) => p.x >= FX + 8).pop() : dir === 'up' ? hs.filter((p) => p.x < FX + 8)[0] : hs[hs.length - 1];
        if (!h) return compose(rows);
        const flip = dir === 'up';
        if (kind === 'hoe') hoe(front, h.x + (flip ? -1 : 1) * 0, h.y - 8, 0, 1, 11, flip ? -1 : 1, 0, tier);
        else if (kind === 'can') can(front, flip ? h.x - 5 : h.x - 2, h.y, tier, false, flip);
        else packet(front, h.x - 1, h.y, crop);
        put(front, h.x, h.y, SKIN); // fingers round the handle
        return compose(rows, front);
      }
      // carry: hoe on the shoulder, can held in front with both hands, seeds in a pouch on the belt
      if (kind === 'hoe') {
        if (dir === 'side') { const b = layer(); hoe(b, FX - 3, FY + 6 + dy, 1, 0.9, 13, 0, 1, tier); back = b; rows = noArms(rows0, 'side');
          arm(front, [shoulder.side[0][0], shoulder.side[0][1] + dy], [FX + 8, FY + 13 + dy]); }
        else if (dir === 'down') { rows = noArms(rows0, 'down', 'right'); const [sx, sy] = shoulder.down[1];
          hoe(front, FX + 15, FY + 2 + dy, -0.35, 1, 14, 1, 0, tier); arm(front, [sx, sy + dy], [FX + 12, FY + 16 + dy]); }
        else { rows = noArms(rows0, 'up', 'left'); const [sx, sy] = shoulder.up[0];
          hoe(front, FX + 0, FY + 2 + dy, 0.35, 1, 14, -1, 0, tier); arm(front, [sx, sy + dy], [FX + 3, FY + 16 + dy]); }
      } else if (kind === 'can') {
        rows = noArms(rows0, dir);
        if (dir === 'down') { can(front, FX + 4, FY + 14 + dy, tier); shoulder.down.forEach((s, i) => arm(front, [s[0], s[1] + dy], [FX + (i ? 10 : 4), FY + 17 + dy])); }
        else if (dir === 'side') { can(front, FX + 8, FY + 14 + dy, tier); arm(front, [shoulder.side[0][0], shoulder.side[0][1] + dy], [FX + 9, FY + 15 + dy]); }
        else { const b = layer(); can(b, FX + 4, FY + 12 + dy, tier); back = b; shoulder.up.forEach((s, i) => arm(front, [s[0], s[1] + dy], [FX + (i ? 11 : 4), FY + 16 + dy])); }
      } else {
        const at = dir === 'side' ? [FX + 4, FY + 16 + dy] : dir === 'down' ? [FX + 10, FY + 17 + dy] : [FX + 2, FY + 17 + dy];
        pouch(front, at[0], at[1]);
      }
      return compose(rows, front, back, loose);
    });
  }

  // ---------- using: swing the hoe, pour water, scatter seeds ----------
  function use(dir, item, tier = 0) {
    let { kind, crop } = parse(item); const base = STYLE[dir][0], real = kind;
    const hoe = HEADS[kind] || HEADS.hoe; if (HEADS[kind]) kind = 'hoe';
    const frames = [];
    const frame = (fn) => { const rows = noArms(base, dir), front = layer(), loose = layer(), back = layer(); fn(front, loose, back); frames.push(compose(rows, front, back, loose)); };
    const S = shoulder[dir];
    dustColor = real === 'rod' ? null : real === 'pick' ? R.stone[3] : real === 'axe' ? R.wood[4] : R.dirt[3]; // the shovel throws dirt
    // the tile in front: centre of the next tile in that direction, at the farmer's feet
    if (kind === 'hoe') {
      if (dir === 'side') {
        frame((f, l, b) => { hoe(b, FX - 1, FY + 1, 0.75, 1, 17, -1, 0, tier); arm(f, S[0], [FX + 10, FY + 14]); });
        frame((f) => { hoe(f, FX + 22, FY + 8, -1, 0.15, 12, 0, 1, tier); arm(f, S[0], [FX + 12, FY + 13]); });
        frame((f, l) => { hoe(f, FX + 21, FY + 22, -0.7, -1, 11, -1, 0, tier); arm(f, S[0], [FX + 13, FY + 15]);
          dust(l, [[FX + 18, FY + 22], [FX + 23, FY + 21], [FX + 19, FY + 20], [FX + 24, FY + 23]]); });
        frame((f) => { hoe(f, FX + 21, FY + 23, -0.7, -1, 11, -1, 0, tier); arm(f, S[0], [FX + 13, FY + 15]); });
      } else if (dir === 'down') {
        frame((f) => { hoe(f, FX + 18, FY + 1, -0.45, 1, 14, 1, 0, tier); arm(f, S[0], [FX + 9, FY + 16]); arm(f, S[1], [FX + 11, FY + 15]); });
        frame((f, l) => { hoe(f, FX + 8, FY + 27, 0, -1, 11, 1, 0, tier); arm(f, S[0], [FX + 7, FY + 18]); arm(f, S[1], [FX + 9, FY + 18]);
          dust(l, [[FX + 5, FY + 26], [FX + 12, FY + 27], [FX + 6, FY + 28], [FX + 11, FY + 25]]); });
        frame((f) => { hoe(f, FX + 8, FY + 27, 0, -1, 11, 1, 0, tier); arm(f, S[0], [FX + 7, FY + 18]); arm(f, S[1], [FX + 9, FY + 18]); });
      } else {
        frame((_, __, b) => { hoe(b, FX + 14, FY - 2, -0.3, 1, 14, 1, 0, tier); });
        frame((f, l, b) => { hoe(b, FX + 8, FY - 7, 0, 1, 15, 1, 0, tier); dust(l, [[FX + 5, FY - 6], [FX + 11, FY - 7], [FX + 6, FY - 4], [FX + 10, FY - 5]]); });
        frame((f, l, b) => { hoe(b, FX + 8, FY - 7, 0, 1, 15, 1, 0, tier); });
      }
    } else if (kind === 'can') {
      const D = {
        side: { can: [FX + 12, FY + 11], hand: [FX + 13, FY + 12], spout: [FX + 20, FY + 18] },
        down: { can: [FX + 4, FY + 17], hand: [FX + 6, FY + 18], spout: [FX + 11, FY + 23] },
        up: { can: [FX + 4, FY + 9], hand: [FX + 6, FY + 13], spout: [FX + 11, FY + 15] },
      }[dir];
      [0, 1, 2].forEach((k) => frame((f, l, b) => {
        const target = dir === 'up' ? b : f;
        can(target, D.can[0], D.can[1], tier, true);
        if (dir !== 'up') S.forEach((s, i) => arm(f, s, [D.hand[0] - (S.length > 1 && !i ? 3 : 0), D.hand[1]]));
        const [sx, sy] = D.spout;
        const fall = dir === 'up' ? [[0, -6], [-2, -9], [2, -8], [-1, -12], [1, -14]] : [[0, 1], [-1, 3], [1, 4], [0, 6], [-1, 7], [1, 8]];
        drops(l, fall.map(([x, y], i) => [sx + x + (dir === 'up' ? -3 : 0), sy + y + ((i + k) % 3) - (dir === 'up' ? 1 : 0)]).filter((_, i) => (i + k) % 2 === 0 || i < 2));
      }));
    } else {
      const reach = { side: [FX + 15, FY + 14], down: [FX + 10, FY + 20], up: [FX + 12, FY + 9] }[dir];
      const fall = { side: [[19, 18], [21, 20], [18, 21], [22, 23]], down: [[6, 24], [10, 26], [8, 28], [12, 25]], up: [[6, -2], [10, -4], [8, -6], [11, -1]] }[dir];
      frame((f) => { S.forEach((s, i) => arm(f, s, i === S.length - 1 ? [reach[0] - 3, reach[1] + 2] : [s[0], s[1] + 3])); packet(f, reach[0] - 4, reach[1] + 2, crop); });
      frame((f, l) => { S.forEach((s, i) => arm(f, s, i === S.length - 1 ? reach : [s[0], s[1] + 3])); fall.slice(0, 2).forEach(([x, y]) => seed(l, FX + x, FY + y, crop)); });
      frame((f, l) => { S.forEach((s, i) => arm(f, s, i === S.length - 1 ? reach : [s[0], s[1] + 3])); fall.forEach(([x, y]) => seed(l, FX + x, FY + y + 1, crop)); });
    }
    return frames;
  }

  return { W, H, FX, FY, walk, use, crops: Object.keys(CROP) };
}
if (typeof module !== 'undefined') module.exports = HeldArt;
