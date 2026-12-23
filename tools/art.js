function makeArt() {
  // ---------- colour ramps: [outline, shadow, mid, base, light] ----------
  const R = {
    grass: ['#1f3d24', '#3d7a34', '#4f9a3f', '#66b34a', '#8fd060'],
    leaf: ['#1d3a22', '#3b8a3a', '#56ad45', '#7ccc52', '#b0e86a'],
    dirt: ['#5a3220', '#b8743f', '#cf8a50', '#e0a466', '#f0c28a'],
    soil: ['#2e1a12', '#5e3a24', '#7a4c2e', '#94603a', '#ae7a4c'],
    wood: ['#33190f', '#6e3c22', '#8f5530', '#b06e3e', '#d08e56'],
    straw: ['#5a3a08', '#d0901c', '#efb02c', '#ffd448', '#fff09a'],
    skin: ['#4a2a22', '#e0906c', '#f5ac84', '#ffc8a0', '#ffe4c8'],
    denim: ['#1a2350', '#2c4594', '#3d5ec0', '#5a82e0', '#8eb0f4'],
    white: ['#2e2c40', '#9ca0bc', '#c9ccdf', '#eef0f8', '#ffffff'],
    red: ['#4a1420', '#a82c3c', '#d84452', '#f06a70', '#ffa8a8'],
    orange: ['#5a2010', '#c4501c', '#ec7424', '#ff9a3c', '#ffc87a'],
    pink: ['#5a2438', '#cc6a88', '#ec92aa', '#ffb8c8', '#ffdce6'],
    stone: ['#2a2a38', '#6a6a80', '#8e8ea4', '#b4b4c8', '#dadae6'],
    water: ['#16305e', '#2c64a8', '#3e86cc', '#5aa8e4', '#a8dcfa'],
    gold: ['#5a3a08', '#c08a18', '#e8b020', '#ffd648', '#fff2a0'],
    autumn: ['#4a2e08', '#b87818', '#dca024', '#f2c440', '#fce27a'],
    berry: ['#2a1a4a', '#5a3a9a', '#7a52c4', '#a07ae0', '#ccb0f6'],
    ink: ['#1a1220', '#2b1d2e', '#4a3a4e', '#6a5a6e', '#8a7a8e']
  };
  const SHADOW = 'rgba(20,40,16,0.30)';

  // ---------- painter ----------
  const L = [-0.55, -0.75];
  const spr = (W, H) => ({ W, H, c: new Array(W * H).fill(null), m: new Array(W * H).fill(null) });
  const col = v => (v[0] === '#' || v.startsWith('rgba')) ? v : R[v.split('.')[0]][+v.split('.')[1]];
  const set = (s, x, y, c, mat) => {
    x = Math.floor(x); y = Math.floor(y);
    if (x < 0 || y < 0 || x >= s.W || y >= s.H) return;
    const i = y * s.W + x; s.c[i] = col(c); s.m[i] = mat || (c[0] === '#' ? 'px' : c.split('.')[0]);
  };
  const tone = t => t > 0.55 ? 4 : t > -0.3 ? 3 : t > -0.75 ? 2 : 1;
  const fillN = (s, b, nf, ramp, o = {}) => {
    const ins = (x, y) => x >= 0 && y >= 0 && x < s.W && y < s.H && nf(x + 0.5, y + 0.5) && (!o.clip || o.clip(x, y)) && (!o.on || o.on.includes(s.m[y * s.W + x]));
    const hit = [];
    for (let y = Math.max(0, Math.floor(b[1])); y <= Math.min(s.H - 1, Math.ceil(b[3])); y++)
      for (let x = Math.max(0, Math.floor(b[0])); x <= Math.min(s.W - 1, Math.ceil(b[2])); x++) {
        if (!ins(x, y)) continue;
        const n = nf(x + 0.5, y + 0.5);
        let k;
        if (o.stroke !== undefined && !(ins(x - 1, y) && ins(x + 1, y) && ins(x, y - 1) && ins(x, y + 1))) k = o.stroke;
        else if (o.tone !== undefined) k = o.tone;
        else k = Math.max(o.min ?? 1, Math.min(o.max ?? 4, tone(L[0] * n[0] + L[1] * n[1] + (o.lift || 0))));
        hit.push([x, y, k]);
      }
    hit.forEach(([x, y, k]) => set(s, x, y, ramp + '.' + k, ramp));
  };
  const ell = (s, cx, cy, rx, ry, ramp, o) => fillN(s, [cx - rx - 1, cy - ry - 1, cx + rx + 1, cy + ry + 1],
    (px, py) => { const a = (px - cx) / rx, b = (py - cy) / ry; return a * a + b * b <= 1 ? [a, b] : null; }, ramp, o);
  const rr = (s, x, y, w, h, r, ramp, o) => {
    const cx = x + w / 2, cy = y + h / 2, rx = w / 2, ry = h / 2;
    fillN(s, [x - 1, y - 1, x + w + 1, y + h + 1], (px, py) => {
      const ax = Math.abs(px - cx), ay = Math.abs(py - cy);
      if (ax > rx || ay > ry) return null;
      const qx = ax - (rx - r), qy = ay - (ry - r);
      if (r > 0 && qx > 0 && qy > 0 && qx * qx + qy * qy > r * r) return null;
      return [(px - cx) / rx * 0.7, (py - cy) / ry];
    }, ramp, o);
  };
  const heart = (s, cx, cy, rx, ry, ramp, o) => fillN(s, [cx - rx - 1, cy - ry - 1, cx + rx + 1, cy + ry + 1], (px, py) => {
    const X = (px - cx) / rx * 1.15, Y = -(py - cy) / ry * 1.2 + 0.2;
    const q = X * X + Y * Y - 1; return q * q * q - X * X * Y * Y * Y <= 0 ? [(px - cx) / rx, (py - cy) / ry] : null;
  }, ramp, o);
  const segN = (px, py, ax, ay, bx, by) => {
    const dx = bx - ax, dy = by - ay, l2 = dx * dx + dy * dy || 1;
    const t = Math.max(0, Math.min(1, ((px - ax) * dx + (py - ay) * dy) / l2));
    return [px - (ax + dx * t), py - (ay + dy * t), t];
  };
  const tube = (s, pts, r, ramp, o) => {
    const xs = pts.map(p => p[0]), ys = pts.map(p => p[1]);
    fillN(s, [Math.min(...xs) - r - 1, Math.min(...ys) - r - 1, Math.max(...xs) + r + 1, Math.max(...ys) + r + 1], (px, py) => {
      let best = null;
      for (let i = 0; i < pts.length - 1; i++) {
        const [vx, vy] = segN(px, py, pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1]);
        const d = Math.hypot(vx, vy); if (d <= r && (!best || d < best[2])) best = [vx / r, vy / r, d];
      }
      return best;
    }, ramp, o);
  };
  const cone = (s, x0, y0, r0, x1, y1, r1, ramp, o) => fillN(s, [Math.min(x0, x1) - r1 - 1, Math.min(y0, y1) - r1 - 1, Math.max(x0, x1) + r1 + 1, Math.max(y0, y1) + r1 + 1], (px, py) => {
    const [vx, vy, t] = segN(px, py, x0, y0, x1, y1); const r = r0 + (r1 - r0) * t, d = Math.hypot(vx, vy);
    return d <= r ? [vx / r, vy / r] : null;
  }, ramp, o);
  const px = (s, list, c) => list.forEach(([x, y]) => set(s, x, y, c));
  const ln = (s, x0, y0, x1, y1, c) => { const n = Math.max(Math.abs(x1 - x0), Math.abs(y1 - y0)) || 1; for (let i = 0; i <= n; i++) set(s, Math.round(x0 + (x1 - x0) * i / n), Math.round(y0 + (y1 - y0) * i / n), c); };
  const shadow = (s, cx, cy, rx, ry) => { for (let y = 0; y < s.H; y++) for (let x = 0; x < s.W; x++) { const a = (x + 0.5 - cx) / rx, b = (y + 0.5 - cy) / ry; if (a * a + b * b <= 1) set(s, x, y, SHADOW, 'shadow'); } };
  const sil = (s, openX) => {
    const solid = (x, y) => (openX && (x < 0 || x >= s.W)) ? !!s.c[y * s.W + Math.max(0, Math.min(s.W - 1, x))] : x >= 0 && y >= 0 && x < s.W && y < s.H && s.c[y * s.W + x] && s.m[y * s.W + x] !== 'shadow';
    const edge = [];
    for (let y = 0; y < s.H; y++) for (let x = 0; x < s.W; x++) {
      if (!solid(x, y)) continue; const m = s.m[y * s.W + x];
      if (R[m] && !(solid(x - 1, y) && solid(x + 1, y) && solid(x, y - 1) && solid(x, y + 1))) edge.push([x, y, R[m][0]]);
    }
    edge.forEach(([x, y, c]) => { s.c[y * s.W + x] = c; });
    return s;
  };
  const rng = seed => () => { seed |= 0; seed = seed + 0x6D2B79F5 | 0; let t = Math.imul(seed ^ seed >>> 15, 1 | seed); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
  // hand-drawn pixel maps
  const PM = { k: '#2b1d1e', y: R.straw[3], Y: R.straw[1], z: R.straw[4], h: R.wood[2], H: R.wood[1], s: R.skin[3], S: R.skin[1],
    p: '#ff8f8f', w: R.white[3], W: R.white[1], b: R.denim[2], B: R.denim[1], N: R.wood[1], x: '#2b1d1e', c: R.water[3] };
  const pm = rows => { const W = Math.max(...rows.map(r => r.length)), s = spr(W, rows.length);
    rows.forEach((r, y) => [...r].forEach((ch, x) => { if (PM[ch]) set(s, x, y, PM[ch], 'px'); })); return s; };
  const withShadow = (s, rx) => { const o = spr(s.W, s.H); shadow(o, s.W / 2, s.H - 1, rx, 1.3); s.c.forEach((c, i) => { if (c) { o.c[i] = c; o.m[i] = s.m[i]; } }); return o; };

  // ---------- farmer (hand drawn, 16 x 20) ----------
  const HAT = ['................', '.....kkkkkk.....', '....kyyyyyyk....', '....kyzyyyyk....', '...kYYYYYYYYk...',
    '.kkyyyyyyyyyykk.', 'kyzyyyyyyyyyyyyk', '.kkYYYYYYYYYYkk.'];
  const FRONT = [...HAT,
    '...khhsssshhk...', '...khsxssxshk...', '...khsxssxshk...', '...kspsssspsk...', '....kssssssk....',
    '...kwbwwwwbwk...', '..kwkbbbbbbkwk..', '..kskbbbbbbksk..', '...kkbbBBbbkk...', '....kbbkkbbk....',
    '....kNNkkNNk....', '....kkk..kkk....'];
  const BACK = [...HAT,
    '...khhhhhhhhk...', '...khhhhhhhhk...', '...khhHhhHhhk...', '...kHhhhhhhHk...', '....kSssssSk....',
    '...kwbwwwwbwk...', '..kwkbwwwwbkwk..', '..kskbbbbbbksk..', '...kkbbbbbbkk...', '....kbbkkbbk....',
    '....kNNkkNNk....', '....kkk..kkk....'];
  const SIDE = [...HAT,
    '...khhhhsssssk..', '...khhhssssxsk..', '...khhsssssxsk..', '...khssssssspk..', '....kkssssssk...',
    '....kwwbwwk.....', '....kwbbbbk.....', '....kbbsbbk.....', '....kbbbbbk.....', '....kbbkbbk.....',
    '....kNNkNNNk....', '....kkkkkkkk....'];
  // ---------- farmer walk cycle (frames 16 x 22) ----------
  // Poses: idle, contact A, passing A, contact B, passing B. On contact the body dips a pixel, one foot
  // reaches forward (lower on screen) and the opposite arm swings forward. On passing the body rises a
  // pixel and the back foot lifts. Frames have a spare row above and below the idle pose for this.
  const FH = 22;
  const blank = () => Array.from({ length: FH }, () => [...'................']);
  const put = (g, x, y, str) => [...str].forEach((ch, i) => { if (ch !== '_' && y >= 0 && y < FH) g[y][x + i] = ch; });
  const text = g => g.map(r => r.join(''));
  // a front/back leg at cols c..c+3: denim from top down, then the boot, then its outline row (at foot)
  const leg = (g, c, top, foot) => { for (let y = top; y <= foot - 2; y++) put(g, c, y, 'kbbk');
    put(g, c, foot - 1, 'kNNk'); put(g, c, foot, c < 8 ? 'kkk.' : '.kkk'); };
  const armForward = (g, x, y) => { put(g, x, y, 'kwk'); put(g, x, y + 1, 'ksk'); put(g, x + 1, y + 2, 'k'); };
  const armBack = (g, x, y) => put(g, x, y, x < 8 ? '.kk' : 'kk.');
  // dy: body offset from idle (+1 dips, -1 rises); upper = original rows 0-16 (hat to hips)
  const body = (rows, dy) => { const g = blank(); rows.slice(0, 17).forEach((r, y) => put(g, 0, y + 1 + dy, r)); return g; };
  const frontBack = rows => {
    const idle = body(rows, 0); leg(idle, 4, 18, 20); leg(idle, 8, 18, 20);
    const contact = (fwdLeg, fwdArm, backArm) => { const g = body(rows, 1);
      leg(g, fwdLeg, 19, 21); leg(g, fwdLeg === 4 ? 8 : 4, 19, 20);
      armForward(g, fwdArm, 16); armBack(g, backArm, 16); return text(g); };
    const passing = liftLeg => { const g = body(rows, -1);
      leg(g, liftLeg, 17, 19); leg(g, liftLeg === 4 ? 8 : 4, 17, 20); return text(g); };
    return [text(idle), contact(4, 11, 2), passing(8), contact(8, 2, 11), passing(4)];
  };
  // side view (facing right): head is original rows 0-12, then a torso and legs per pose
  const sideFrame = (dy, torso, legs) => { const g = blank();
    [...SIDE.slice(0, 13), ...torso, ...legs].forEach((r, y) => put(g, 0, y + 1 + dy, r)); return text(g); };
  const T_IDLE = SIDE.slice(13, 17);
  const T_FWD = ['....kwwbwwk.....', '....kwbbbbwk....', '....kbbbbbksk...', '....kbbbbbkk....'];
  const T_BACK = ['....kwwbwwk.....', '...kwwbbbbk.....', '..kskbbbbbk.....', '...kkbbbbbk.....'];
  const SIDE_WALK = [
    sideFrame(0, T_IDLE, SIDE.slice(17)),
    sideFrame(1, T_FWD, ['...kbbk.kBBk....', '..kNNNk.kNNNk...', '..kkkkk.kkkkk...']),
    sideFrame(-1, T_IDLE, ['....kbbkbbk.....', '...kNNkkbbk.....', '...kkk.kNNNk....', '.......kkkkk....']),
    sideFrame(1, T_BACK, ['...kBBk.kbbk....', '..kNNNk.kNNNk...', '..kkkkk.kkkkk...']),
    sideFrame(-1, T_IDLE, ['....kBBkbbk.....', '...kNNkkbbk.....', '...kkk.kNNNk....', '.......kkkkk....']),
  ];
  const FARMER = { down: frontBack(FRONT), up: frontBack(BACK), side: SIDE_WALK, height: FH };

  // ---------- other walk styles to choose from (shown side by side in the walking-options canvas) ----------
  // Each: frames per direction (idle first) and how many pixels walked per pose.
  const S_STRIDE_A = ['...kbbk.kBBk....', '..kNNNk.kNNNk...', '..kkkkk.kkkkk...'];
  const S_STRIDE_B = ['...kBBk.kbbk....', '..kNNNk.kNNNk...', '..kkkkk.kkkkk...'];
  const S_PASS_A = ['...kNNkkbbk.....', '...kkk.kNNNk....', '.......kkkkk....'];
  const S_PASS_B = ['...kNNkkBBk.....', '...kkk.kNNNk....', '.......kkkkk....'];
  const S_DIP_A = ['..kNNNk.kNNNk...', '..kkkkk.kkkkk...'];
  const S_DIP_B = ['..kNNNk.kNNNk...', '..kkkkk.kkkkk...'];
  const frontPose = (rows, dy, legsAt, arms) => { const g = body(rows, dy);
    legsAt.forEach(([c, foot]) => leg(g, c, 18 + dy, foot));
    if (arms) { armForward(g, arms[0], 16 + dy); armBack(g, arms[1], 16 + dy); }
    return text(g); };
  const FARMER_STYLES = {
    // what the game has now: the body dips on each step and rises in between (2 px of bounce)
    now: { ppp: 8, down: FARMER.down, up: FARMER.up, side: FARMER.side },
    // no bounce at all: only legs and arms move
    grounded: { ppp: 8, ...Object.fromEntries([['down', FRONT], ['up', BACK]].map(([d, r]) => [d, [
      frontPose(r, 0, [[4, 20], [8, 20]]),
      frontPose(r, 0, [[4, 21], [8, 20]], [11, 2]), frontPose(r, 0, [[4, 20], [8, 19]]),
      frontPose(r, 0, [[4, 20], [8, 21]], [2, 11]), frontPose(r, 0, [[4, 19], [8, 20]])]])),
      side: [SIDE_WALK[0], sideFrame(0, T_FWD, S_STRIDE_A), sideFrame(0, T_IDLE, S_PASS_A),
        sideFrame(0, T_BACK, S_STRIDE_B), sideFrame(0, T_IDLE, S_PASS_B)] },
    // six poses: step, a small 1 px dip as the weight lands, then the pass; never rises above standing
    soft: { ppp: 16 / 3, ...Object.fromEntries([['down', FRONT], ['up', BACK]].map(([d, r]) => [d, [
      frontPose(r, 0, [[4, 20], [8, 20]]),
      frontPose(r, 0, [[4, 21], [8, 20]], [11, 2]), frontPose(r, 1, [[4, 21], [8, 20]], [11, 2]), frontPose(r, 0, [[4, 20], [8, 19]]),
      frontPose(r, 0, [[4, 20], [8, 21]], [2, 11]), frontPose(r, 1, [[4, 20], [8, 21]], [2, 11]), frontPose(r, 0, [[4, 19], [8, 20]])]])),
      side: [SIDE_WALK[0], sideFrame(0, T_FWD, S_STRIDE_A), sideFrame(1, T_FWD, S_DIP_A), sideFrame(0, T_IDLE, S_PASS_A),
        sideFrame(0, T_BACK, S_STRIDE_B), sideFrame(1, T_BACK, S_DIP_B), sideFrame(0, T_IDLE, S_PASS_B)] },
    // quick little steps under the body, two per tile, no bounce and no stride
    shuffle: { ppp: 4, ...Object.fromEntries([['down', FRONT], ['up', BACK]].map(([d, r]) => [d, [
      frontPose(r, 0, [[4, 20], [8, 20]]),
      frontPose(r, 0, [[4, 19], [8, 20]]), frontPose(r, 0, [[4, 20], [8, 20]]),
      frontPose(r, 0, [[4, 20], [8, 19]]), frontPose(r, 0, [[4, 20], [8, 20]])]])),
      side: [SIDE_WALK[0], sideFrame(0, T_IDLE, ['....kNNkbbk.....', '....kkkkNNNk....', '.......kkkkk....']), SIDE_WALK[0],
        sideFrame(0, T_IDLE, ['....kbbkNNNk....', '....kNNkkkkk....', '....kkkk........']), SIDE_WALK[0]] },
  };
  // shadow sits under the idle feet (row 20), not at the very bottom of the frame
  const farmerFrame = rows => { const f = pm(rows), o = spr(f.W, f.H); shadow(o, f.W / 2, 20.4, 5, 1.3);
    f.c.forEach((c, i) => { if (c) { o.c[i] = c; o.m[i] = f.m[i]; } }); return o; };

  // ---------- villagers and workers ----------
  // The farmer's soft-step sheet with a different head (top 8 rows) and colours. Heads are [front, back, side].
  const HAIR_F = ['................', '................', '................', '.....kkkkkk.....', '....khhhhhhk....', '...khhhhhhhhk...', '...khhhhhhhhk...', '...khhhhhhhhk...'];
  const HAIR_S = ['................', '................', '................', '.....kkkkkk.....', '....khhhhhhkk...', '...khhhhhhhhhk..', '...khhhhhhhhhk..', '...khhhhhhhhhk..'];
  const BUN_F = ['................', '......kkkk......', '.....khhhhk.....', '....kkhhhhkk....', '....khhhhhhk....', '...khhhhhhhhk...', '...khhhhhhhhk...', '...khhhhhhhhk...'];
  const BUN_S = ['................', '....kkkk........', '...khhhhk.......', '...khhhhkkk.....', '....khhhhhhkk...', '...khhhhhhhhhk..', '...khhhhhhhhhk..', '...khhhhhhhhhk..'];
  const CAP_F = ['................', '................', '................', '.....kkkkkk.....', '....kyyzyyyk....', '...kyyyyyyyyk...', '...kYYYYYYYYk...', '..kkYYYYYYYYkk..'];
  const CAP_B = ['................', '................', '................', '.....kkkkkk.....', '....kyyyyyyk....', '...kyyyyyyyyk...', '...kYYYYYYYYk...', '...kYYYYYYYYk...'];
  const CAP_S = ['................', '................', '................', '.....kkkkkk.....', '....kyyzyyyk....', '...kyyyyyyyyk...', '...kYYYYYYYYkkk.', '...kYYYYYYYYYYYk'];
  const TOP_F = ['.....kkkkkk.....', '.....kyzyyk.....', '.....kyyyyk.....', '.....kYYYYk.....', '.....kyyyyk.....', '...kkkkkkkkkk...', '...khhhhhhhhk...', '...khhhhhhhhk...'];
  const TOP_S = ['.....kkkkkk.....', '.....kyzyyk.....', '.....kyyyyk.....', '.....kYYYYk.....', '.....kyyyyk.....', '...kkkkkkkkkkk..', '...khhhhhhhhhk..', '...khhhhhhhhhk..'];
  const asHat = rows => rows.map(r => r.replace(/h/g, 'y'));
  const HEADS = { straw: [HAT, HAT, HAT], hair: [HAIR_F, HAIR_F, HAIR_S], bun: [BUN_F, BUN_F, BUN_S], cap: [CAP_F, CAP_B, CAP_S],
    tophat: [TOP_F, TOP_F, TOP_S], kerchief: [asHat(HAIR_F), asHat(HAIR_F), asHat(HAIR_S)] };
  const personRows = ([hatF, hatB, hatS]) => {
    const F = [...hatF, ...FRONT.slice(8)], B = [...hatB, ...BACK.slice(8)], S = [...hatS, ...SIDE.slice(8)];
    const sf = (dy, torso, legs) => { const g = blank(); [...S.slice(0, 13), ...torso, ...legs].forEach((r, y) => put(g, 0, y + 1 + dy, r)); return text(g); };
    const fb = r => [frontPose(r, 0, [[4, 20], [8, 20]]),
      frontPose(r, 0, [[4, 21], [8, 20]], [11, 2]), frontPose(r, 1, [[4, 21], [8, 20]], [11, 2]), frontPose(r, 0, [[4, 20], [8, 19]]),
      frontPose(r, 0, [[4, 20], [8, 21]], [2, 11]), frontPose(r, 1, [[4, 20], [8, 21]], [2, 11]), frontPose(r, 0, [[4, 19], [8, 20]])];
    return { down: fb(F), up: fb(B), side: [sf(0, T_IDLE, SIDE.slice(17)), sf(0, T_FWD, S_STRIDE_A), sf(1, T_FWD, S_DIP_A), sf(0, T_IDLE, S_PASS_A),
      sf(0, T_BACK, S_STRIDE_B), sf(1, T_BACK, S_DIP_B), sf(0, T_IDLE, S_PASS_B)] };
  };
  // pal overrides the pixel-map letters: y Y z hat, h H hair, s S skin, w W shirt, b B trousers, N boots, p cheeks
  const personFrame = (rows, pal) => { const f = spr(16, rows.length);
    rows.forEach((r, y) => [...r].forEach((ch, x) => { const c = pal[ch] || PM[ch]; if (c) set(f, x, y, c, 'px'); }));
    const o = spr(f.W, f.H); shadow(o, f.W / 2, 20.4, 5, 1.3);
    f.c.forEach((c, i) => { if (c) { o.c[i] = c; o.m[i] = f.m[i]; } }); return o; };
  const person = (head, pal) => { const st = personRows(HEADS[head]);
    return { down: st.down.map(r => personFrame(r, pal)), up: st.up.map(r => personFrame(r, pal)), side: st.side.map(r => personFrame(r, pal)) }; };

  // ---------- animals ----------
  // Animals take an optional pose for walking: legs = [[dx, lift], ...] per leg, head = [dx, dy].
  const POSE0 = { legs: [[0, 0], [0, 0], [0, 0], [0, 0]], head: [0, 0] };
  const chicken = (p = POSE0) => { const s = spr(16, 16); shadow(s, 8.5, 14.6, 5, 1.2);
    const [hx, hy] = p.head;
    [[7, 6], [10, 11]].forEach(([x, toe], i) => { const [dx, lift] = p.legs[i];
      if (lift) px(s, [[x + dx, 13]], 'orange.2'); else px(s, [[x + dx, 13], [x + dx, 14], [toe + dx, 14]], 'orange.2'); });
    ell(s, 12.5, 6.5, 2.2, 3, 'white'); ell(s, 8.5, 9.5, 5.2, 4.2, 'white');
    ell(s, 5.5 + hx, 2.4 + hy, 1.6, 1.3, 'red', { stroke: 0 }); ell(s, 6 + hx, 5.5 + hy, 3.2, 3, 'white');
    ell(s, 10, 9.8, 2.6, 1.8, 'white', { stroke: 1, max: 3 });
    px(s, [[2 + hx, 5 + hy], [2 + hx, 6 + hy], [1 + hx, 6 + hy]], 'orange.3'); px(s, [[3 + hx, 8 + hy]], 'red.2');
    px(s, [[4 + hx, 5 + hy]], 'ink.1'); px(s, [[5 + hx, 7 + hy]], 'pink.2'); return sil(s); };
  const pig = (p = POSE0) => { const s = spr(20, 16); shadow(s, 10.5, 14.6, 7.5, 1.3);
    const [hx, hy] = p.head;
    [[4, 11, 3], [7, 12, 2], [13, 12, 2], [16, 11, 3]].forEach(([x, y, h], i) => rr(s, x + p.legs[i][0], y, 2, h - p.legs[i][1], 0, 'pink', { max: 2 }));
    px(s, [[18, 6], [19, 5], [19, 7]], 'pink.1');
    ell(s, 11.5, 8.5, 7, 4.5, 'pink');
    ell(s, 3.6 + hx, 3.2 + hy, 1.4, 1.7, 'pink', { stroke: 0 }); ell(s, 8 + hx, 3 + hy, 1.4, 1.7, 'pink', { stroke: 0 });
    ell(s, 5.8 + hx, 7 + hy, 4.3, 3.8, 'pink', { stroke: 1 });
    ell(s, 2.4 + hx, 8.2 + hy, 1.8, 1.5, 'pink', { tone: 4, stroke: 1 }); px(s, [[2 + hx, 8 + hy]], 'pink.0');
    px(s, [[4 + hx, 6 + hy], [4 + hx, 7 + hy], [8 + hx, 6 + hy], [8 + hx, 7 + hy]], 'ink.1'); px(s, [[6 + hx, 9 + hy], [9 + hx, 9 + hy]], 'pink.1'); return sil(s); };
  const cow = (p = POSE0) => { const s = spr(24, 20); shadow(s, 12.5, 18.6, 9.5, 1.4);
    const [hx, hy] = p.head;
    [5, 8, 16, 19].forEach((x0, i) => { const [dx, lift] = p.legs[i], x = x0 + dx;
      rr(s, x, 13, 3, 5 - lift, 0, 'white', { max: 3 }); rr(s, x, 16 - lift, 3, 2, 0, 'ink', {}); });
    ln(s, 22, 6, 23, 10, 'white.1'); px(s, [[23, 11]], 'ink.2');
    ell(s, 13.5, 10, 9, 5.5, 'white');
    ell(s, 16, 7.5, 3, 2, 'ink', { on: ['white'], min: 2, max: 3 }); ell(s, 10, 13, 2.2, 1.6, 'ink', { on: ['white'], min: 2, max: 3 }); ell(s, 20, 12, 1.8, 2, 'ink', { on: ['white'], min: 2, max: 3 });
    ell(s, 1.6 + hx, 5 + hy, 1.6, 1, 'white', { stroke: 0 }); ell(s, 9.6 + hx, 5 + hy, 1.6, 1, 'white', { stroke: 0 });
    px(s, [[3 + hx, 1 + hy], [3 + hx, 2 + hy], [8 + hx, 1 + hy], [8 + hx, 2 + hy]], 'straw.3');
    ell(s, 5.6 + hx, 6.5 + hy, 4, 4, 'white', { stroke: 0 });
    ell(s, 5.6 + hx, 9.6 + hy, 3.3, 2, 'pink', { stroke: 0 }); px(s, [[4 + hx, 9 + hy], [7 + hx, 9 + hy]], 'pink.0');
    px(s, [[3 + hx, 6 + hy], [3 + hx, 7 + hy], [8 + hx, 6 + hy], [8 + hx, 7 + hy]], 'ink.1'); px(s, [[9 + hx, 12 + hy], [9 + hx, 13 + hy]], 'gold.3'); return sil(s); };
  const sheep = (p = POSE0) => { const s = spr(20, 16); shadow(s, 10.5, 14.6, 7.5, 1.3);
    const [hx, hy] = p.head;
    [5, 8, 12, 15].forEach((x, i) => rr(s, x + p.legs[i][0], 11, 2, 4 - p.legs[i][1], 0, 'ink', { min: 2 }));
    [[15, 5, 3], [11, 4.5, 3], [14, 9, 3.4], [7.5, 8, 3], [10.5, 8.5, 4], [16.5, 9.5, 2.6], [8, 11, 2.6], [12, 11.5, 3]].forEach(([x, y, r]) => ell(s, x, y, r, r, 'white', { stroke: 1, min: 2 }));
    px(s, [[1 + hx, 6 + hy], [8 + hx, 6 + hy]], 'skin.1');
    ell(s, 4.5 + hx, 8 + hy, 2.8, 3, 'skin', { stroke: 0 }); ell(s, 4.8 + hx, 4.6 + hy, 2.3, 1.6, 'white', { stroke: 1 });
    px(s, [[3 + hx, 7 + hy], [3 + hx, 8 + hy], [6 + hx, 7 + hy], [6 + hx, 8 + hy]], 'ink.1'); px(s, [[2 + hx, 9 + hy], [7 + hx, 9 + hy]], 'pink.2'); return sil(s); };

  // Animal walk cycles. Four legs move in diagonal pairs (front-near with back-far); a pair reaches
  // forward (dx -1, the animals face left), passes under the body lifted a pixel, then pushes back.
  // 'nod' adds a head dip as each foot lands; the chicken pushes its head forward instead.
  const quad = nod => [
    { legs: [[-1, 0], [1, 0], [-1, 0], [1, 0]], head: [0, nod ? 1 : 0] },
    { legs: [[0, 0], [0, 1], [0, 0], [0, 1]], head: [0, 0] },
    { legs: [[1, 0], [-1, 0], [1, 0], [-1, 0]], head: [0, nod ? 1 : 0] },
    { legs: [[0, 1], [0, 0], [0, 1], [0, 0]], head: [0, 0] }];
  const biped = nod => [
    { legs: [[-1, 0], [1, 0]], head: [nod ? -1 : 0, 0] },
    { legs: [[0, 0], [0, 1]], head: [0, 0] },
    { legs: [[1, 0], [-1, 0]], head: [nod ? -1 : 0, 0] },
    { legs: [[0, 1], [0, 0]], head: [0, 0] }];
  const ANIMAL_WALKS = Object.fromEntries([['chicken', chicken, biped, 3], ['pig', pig, quad, 4], ['sheep', sheep, quad, 4], ['cow', cow, quad, 4]]
    .map(([n, draw, gait, ppp]) => [n, { ppp, walk: [draw(), ...gait(false).map(draw)], nod: [draw(), ...gait(true).map(draw)] }]));

  // ---------- crops (16 x 16) ----------
  const seeds = () => { const s = spr(16, 16); ell(s, 8, 11.5, 4, 2, 'soil', { min: 3 }); px(s, [[6, 10], [9, 11], [7, 12], [10, 10]], 'straw.4'); return sil(s); };
  const sprout = () => { const s = spr(16, 16); ell(s, 8, 13, 3.5, 1.4, 'soil', { stroke: 0 });
    tube(s, [[8, 13], [8, 9]], 0.6, 'leaf'); ell(s, 5.6, 8.4, 2.4, 1.4, 'leaf', { stroke: 0 }); ell(s, 10.4, 7.8, 2.4, 1.4, 'leaf', { stroke: 0 }); return sil(s); };
  const carrotGrow = () => { const s = spr(16, 16);
    ell(s, 8, 12.6, 2.4, 1.4, 'orange', { stroke: 0 });
    [[6, 9, 1.6, 2.8], [10, 9, 1.6, 2.8], [8, 8, 1.7, 3.4]].forEach(([x, y, a, b]) => ell(s, x, y, a, b, 'leaf', { stroke: 1 }));
    return sil(s); };
  const carrotReady = () => { const s = spr(16, 16);
    ell(s, 8, 12.4, 3.4, 2.2, 'orange', { stroke: 0 }); px(s, [[6, 13], [9, 12]], 'orange.1');
    [[4.5, 6.5, 1.7, 3.6], [11.5, 6.5, 1.7, 3.6], [6.5, 5, 1.8, 4.2], [9.5, 5, 1.8, 4.2], [8, 4, 1.8, 4.2]].forEach(([x, y, a, b]) => ell(s, x, y, a, b, 'leaf', { stroke: 1 }));
    px(s, [[6, 2], [8, 1], [4, 4]], 'leaf.4'); return sil(s); };
  const carrotItem = () => { const s = spr(16, 16);
    ell(s, 11.5, 3.5, 1.3, 2.6, 'leaf', { stroke: 0 }); ell(s, 13.2, 5.2, 2.6, 1.3, 'leaf', { stroke: 0 });
    cone(s, 3, 13.5, 0.6, 10, 6.5, 2.8, 'orange', {}); px(s, [[6, 11], [8, 8], [9, 10]], 'orange.1'); px(s, [[9, 6]], 'orange.4'); return sil(s); };
  const tomatoGrow = () => { const s = spr(16, 16); rr(s, 7, 4, 2, 11, 0, 'wood', {});
    [[5.5, 11, 2.6], [10.5, 10, 2.6], [6, 7, 2.2], [10, 6, 2.2]].forEach(([x, y, r]) => ell(s, x, y, r, r, 'leaf', { stroke: 1 }));
    px(s, [[5, 9], [11, 8]], 'gold.3'); return sil(s); };
  const tomatoReady = () => { const s = spr(16, 16); rr(s, 7, 1, 2, 14, 0, 'wood', {});
    [[8, 3, 2.4], [5, 6, 2.8], [11, 5.5, 2.8], [4.5, 10, 3], [11.5, 10, 3], [8, 12, 2.8]].forEach(([x, y, r]) => ell(s, x, y, r, r, 'leaf', { stroke: 1 }));
    [[4.5, 9.5], [11.5, 8.5], [7.5, 6], [9, 12.5]].forEach(([x, y]) => { ell(s, x, y, 1.6, 1.6, 'red', { stroke: 0 }); px(s, [[Math.floor(x - 0.5), Math.floor(y - 0.5)]], 'red.4'); });
    return sil(s); };
  const tomatoItem = () => { const s = spr(16, 16); ell(s, 8, 9.5, 6, 5.2, 'red', {});
    ell(s, 5.5, 7.5, 1.4, 1, 'red', { tone: 4 }); px(s, [[5, 7]], 'white.4');
    px(s, [[6, 4], [7, 4], [9, 4], [10, 4], [8, 3], [8, 4], [8, 2]], 'leaf.2'); px(s, [[8, 1]], 'leaf.1'); return sil(s); };
  const wheatPlant = ripe => { const s = spr(16, 16), ramp = ripe ? 'straw' : 'leaf';
    const ears = ripe ? [[3.5, 5], [6.5, 3], [9.5, 3], [12.5, 5], [5, 8.5], [11, 8.5]] : [[4, 8], [7, 6.5], [10, 6.5], [12.5, 8.5]];
    ears.forEach(([x, y]) => tube(s, [[8, 14.5], [x, y + 2]], 0.5, ramp));
    ears.forEach(([x, y]) => ell(s, x, y, 1.3, ripe ? 2.4 : 2, ramp, { stroke: 0 }));
    ears.forEach(([x, y]) => px(s, [[Math.floor(x), Math.floor(y) - 1]], ramp + '.4'));
    return sil(s); };
  const wheatItem = () => { const s = spr(16, 16);
    [[4.5, 4], [8, 3], [11.5, 4]].forEach(([x, y]) => tube(s, [[8, 9], [x, y + 2]], 0.5, 'straw'));
    [[5, 14.5], [8, 14.5], [11, 14.5]].forEach(([x, y]) => tube(s, [[8, 9], [x, y]], 0.5, 'straw'));
    [[4.5, 4], [8, 3], [11.5, 4]].forEach(([x, y]) => ell(s, x, y, 1.4, 2.6, 'straw', { stroke: 0 }));
    rr(s, 6, 8, 4, 3, 0, 'red', { stroke: 0 }); return sil(s); };
  const pumpkinBody = (s, cx, cy, k, ramp) => {
    ell(s, cx - 2.6 * k, cy, 3 * k, 3.4 * k, ramp, { stroke: 0 }); ell(s, cx + 2.6 * k, cy, 3 * k, 3.4 * k, ramp, { stroke: 0 });
    ell(s, cx, cy, 2.8 * k, 3.7 * k, ramp, { stroke: 0 }); px(s, [[Math.floor(cx - 2 * k), Math.floor(cy - 2 * k)]], ramp + '.4'); };
  const pumpkinGrow = () => { const s = spr(16, 16);
    ell(s, 4.5, 8, 3, 2.2, 'leaf', { stroke: 1 }); ell(s, 11.5, 7.5, 3, 2.2, 'leaf', { stroke: 1 });
    pumpkinBody(s, 8, 11.5, 0.6, 'leaf'); px(s, [[11, 3], [10, 4], [12, 4], [11, 5]], 'gold.3'); px(s, [[11, 4]], 'orange.2'); return sil(s); };
  const pumpkinReady = () => { const s = spr(16, 16);
    ell(s, 3.5, 6.5, 2.8, 2, 'leaf', { stroke: 1 }); pumpkinBody(s, 8, 10.5, 1, 'orange'); rr(s, 7, 5, 2, 3, 0, 'wood', { stroke: 0 }); return sil(s); };
  const pumpkinItem = () => { const s = spr(16, 16); pumpkinBody(s, 8, 9.5, 1, 'orange'); rr(s, 7, 4, 2, 3, 0, 'wood', { stroke: 0 }); px(s, [[10, 4], [11, 4]], 'leaf.2'); return sil(s); };

  // ---------- terrain (16 px tiles, grass overlaps with a bumpy edge) ----------
  const terrain = (map, seed, out) => {
    const TW = map[0].length, TH = map.length, W = TW * 16, H = TH * 16, s = spr(W, H), r = rng(seed || 3);
    const T = (tx, ty) => (tx < 0 || ty < 0 || tx >= TW || ty >= TH) ? (out || 'g') : map[ty][tx];
    const G = new Uint8Array(W * H);
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
      const tx = x >> 4, ty = y >> 4; if (T(tx, ty) === 'g') { G[y * W + x] = 1; continue; }
      let d = 99;
      for (let j = -1; j <= 1; j++) for (let i = -1; i <= 1; i++) if (T(tx + i, ty + j) === 'g') {
        const x0 = (tx + i) * 16, y0 = (ty + j) * 16, dx = Math.max(x0 - (x + 0.5), 0, (x + 0.5) - (x0 + 16)), dy = Math.max(y0 - (y + 0.5), 0, (y + 0.5) - (y0 + 16));
        const a = dx > dy ? y : x, b = 0.7 + 1.35 * (1 + Math.sin(1.1781 * a + 0.5)); // 3 bumps per 16 px tile, so tiles join seamlessly
        d = Math.min(d, Math.hypot(dx, dy) - b); }
      if (d < 0) G[y * W + x] = 1;
    }
    const g = (x, y) => x < 0 || y < 0 || x >= W || y >= H ? 1 : G[y * W + x];
    const base = { d: 'dirt.2', t: 'soil.2', w: 'water.2' };
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) set(s, x, y, g(x, y) ? 'grass.2' : base[T(x >> 4, y >> 4)] || 'dirt.2');
    // textures
    for (let ty = 0; ty < TH; ty++) for (let tx = 0; tx < TW; tx++) {
      const t = T(tx, ty), ox = tx * 16, oy = ty * 16;
      const on = (x, y, c, k) => { if (x >= 0 && y >= 0 && x < W && y < H && !!g(x, y) === k) set(s, x, y, c); };
      if (t === 'g') for (let i = 0; i < 3; i++) { const x = ox + Math.floor(r() * 13), y = oy + 2 + Math.floor(r() * 12);
        if (r() < 0.8) { on(x, y, 'grass.1', true); on(x + 1, y + 1, 'grass.1', true); on(x + 2, y, 'grass.1', true); }
        else { on(x, y, 'grass.3', true); on(x + 1, y, 'grass.3', true); } }
      if (t === 'd') for (let i = 0; i < 3; i++) { const x = ox + Math.floor(r() * 13), y = oy + Math.floor(r() * 14);
        if (r() < 0.6) { on(x, y, 'dirt.1', false); on(x + 1, y, 'dirt.1', false); on(x + 1, y + 1, 'dirt.1', false); on(x + 2, y + 1, 'dirt.1', false); }
        else on(x, y, 'dirt.3', false); }
      if (t === 't') { for (let x = 0; x < 16; x++) { on(ox + x, oy + 1, 'soil.3', false); on(ox + x, oy + 6, 'soil.1', false); on(ox + x, oy + 7, 'soil.1', false); on(ox + x, oy + 9, 'soil.3', false); on(ox + x, oy + 14, 'soil.1', false); on(ox + x, oy + 15, 'soil.1', false); }
        for (let i = 0; i < 3; i++) on(ox + Math.floor(r() * 16), oy + 2 + 8 * Math.floor(r() * 2) + Math.floor(r() * 3), r() < 0.5 ? 'soil.3' : 'soil.1', false); }
      if (t === 'w') for (let i = 0; i < 2; i++) { const x = ox + 2 + Math.floor(r() * 10), y = oy + 3 + Math.floor(r() * 10);
        on(x, y, 'water.3', false); on(x + 1, y - 1, 'water.3', false); on(x + 2, y - 1, 'water.3', false); on(x + 3, y, 'water.3', false); if (r() < 0.5) on(x + 5, y + 3, 'water.4', false); }
    }
    // edges: dark outline, light rim inside, shadow or foam outside
    const edge = (x, y) => g(x, y) && (!g(x - 1, y) || !g(x + 1, y) || !g(x, y - 1) || !g(x, y + 1));
    const E = new Uint8Array(W * H); for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) if (edge(x, y)) E[y * W + x] = 1;
    const e = (x, y) => x >= 0 && y >= 0 && x < W && y < H && E[y * W + x];
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
      if (E[y * W + x]) { set(s, x, y, 'grass.0'); continue; }
      if (g(x, y)) { if (e(x - 1, y) || e(x + 1, y) || e(x, y - 1) || e(x, y + 1)) set(s, x, y, 'grass.3'); continue; }
      const t = T(x >> 4, y >> 4);
      if (t === 'w') { if (e(x - 1, y) || e(x + 1, y) || e(x, y - 1) || e(x, y + 1)) set(s, x, y, 'water.4'); else if (e(x, y - 2) || e(x - 2, y) || e(x + 2, y)) set(s, x, y, 'water.3'); }
      else if (e(x, y - 1) || e(x, y - 2)) set(s, x, y, t === 't' ? 'soil.0' : 'dirt.1');
    }
    return s;
  };

  // ---------- props ----------
  const LO = { stroke: 1 };
  const oak = () => { const s = spr(32, 40); shadow(s, 16, 37.5, 11, 2.4);
    ell(s, 11, 36, 3, 1.8, 'wood', { stroke: 0 }); ell(s, 21, 36, 3, 1.8, 'wood', { stroke: 0 });
    rr(s, 12, 22, 8, 15, 2, 'wood', { stroke: 0 }); ln(s, 14, 26, 14, 34, 'wood.1'); ln(s, 17, 28, 17, 33, 'wood.4');
    [[16, 12, 10], [10, 9, 6], [22, 9, 6], [8, 17, 6.5], [24, 17, 6.5], [16, 20, 8]].forEach(([x, y, r]) => ell(s, x, y, r, r * 0.95, 'leaf', LO));
    [[11, 6, 2.4], [20, 5, 2], [7, 14, 2], [16, 15, 2.2], [24, 13, 1.6]].forEach(([x, y, r]) => ell(s, x, y, r, r * 0.6, 'leaf', { tone: 4, on: ['leaf'] }));
    return sil(s); };
  const birch = () => { const s = spr(24, 40); shadow(s, 12, 37.5, 7, 2);
    rr(s, 10, 14, 4, 24, 1, 'white', { stroke: 0 }); px(s, [[11, 20], [12, 20], [12, 26], [13, 26], [11, 31], [12, 33], [13, 33]], 'ink.2');
    [[12, 9, 7], [6, 14, 4.6], [18, 14, 4.6], [12, 17, 5.5], [8, 6, 4], [16, 6, 4]].forEach(([x, y, r]) => ell(s, x, y, r, r, 'autumn', LO));
    [[8, 4, 1.6], [15, 7, 1.8], [5, 12, 1.4]].forEach(([x, y, r]) => ell(s, x, y, r, r * 0.6, 'autumn', { tone: 4, on: ['autumn'] }));
    px(s, [[3, 26], [20, 30], [6, 33]], 'autumn.2'); return sil(s); };
  const bush = () => { const s = spr(16, 16); shadow(s, 8, 14.3, 7, 1.4);
    [[8, 7, 5], [4.5, 9.5, 3.6], [11.5, 9.5, 3.6], [8, 10.5, 4]].forEach(([x, y, r]) => ell(s, x, y, r, r * 0.92, 'leaf', LO));
    ell(s, 6, 4.5, 1.8, 1, 'leaf', { tone: 4, on: ['leaf'] }); px(s, [[3, 8], [10, 6]], 'leaf.4'); return sil(s); };
  const berryBush = () => { const s = bush(); [[5, 9], [10, 7], [9, 11], [12, 10]].forEach(([x, y]) => { px(s, [[x, y], [x + 1, y], [x, y + 1], [x + 1, y + 1]], 'berry.2'); px(s, [[x, y]], 'berry.4'); }); return s; };
  const rock = () => { const s = spr(16, 16); shadow(s, 8, 14.3, 7, 1.3);
    [[8, 9, 5], [4.5, 11, 3.2], [11.5, 11, 3.4]].forEach(([x, y, r]) => ell(s, x, y, r, r * 0.9, 'stone', LO));
    px(s, [[6, 6], [7, 6]], 'stone.4'); px(s, [[10, 8], [10, 9]], 'stone.1'); return sil(s); };
  const stump = () => { const s = spr(16, 16); shadow(s, 8, 14.3, 7, 1.3);
    ell(s, 3.5, 13, 2.2, 1.4, 'wood', { stroke: 0 }); ell(s, 12.5, 13, 2.2, 1.4, 'wood', { stroke: 0 });
    rr(s, 3, 6, 10, 8, 2, 'wood', { stroke: 0 }); ln(s, 6, 9, 6, 12, 'wood.1');
    ell(s, 8, 6, 5, 2.2, 'dirt', { stroke: 0, min: 3 }); px(s, [[7, 6], [8, 6], [9, 6]], 'dirt.1'); return sil(s); };
  const sign = () => { const s = spr(16, 16); shadow(s, 8, 14.6, 4, 1);
    rr(s, 7, 9, 2, 6, 0, 'wood', { stroke: 0 }); rr(s, 1, 2, 14, 8, 1.5, 'wood', { stroke: 0, min: 3 });
    ell(s, 8, 6.3, 2.4, 2, 'orange', { stroke: 0 }); px(s, [[8, 4]], 'leaf.1'); return sil(s); };
  const barrel = () => { const s = spr(16, 16); shadow(s, 8, 14.6, 6, 1.2);
    rr(s, 3, 2, 10, 13, 3, 'wood', { stroke: 0 }); rr(s, 3, 5, 10, 1, 0, 'stone', { tone: 2 }); rr(s, 3, 11, 10, 1, 0, 'stone', { tone: 2 });
    ln(s, 6, 3, 6, 13, 'wood.1'); ln(s, 10, 3, 10, 13, 'wood.1'); ell(s, 8, 2.6, 4.2, 1.4, 'wood', { tone: 4 }); return sil(s); };
  const picket = () => { const s = spr(16, 16);
    rr(s, 0, 6, 16, 2, 0, 'white', { max: 2 }); rr(s, 0, 11, 16, 2, 0, 'white', { max: 2 });
    [1, 5, 9, 13].forEach(x => { rr(s, x, 2, 3, 13, 1.4, 'white', { stroke: 0 }); px(s, [[x + 1, 4]], 'white.4'); }); return sil(s, true); };
  const woodFence = () => { const s = spr(16, 16);
    rr(s, 0, 5, 16, 3, 0, 'wood', { stroke: 0 }); rr(s, 0, 10, 16, 3, 0, 'wood', { stroke: 0 });
    [2, 11].forEach(x => rr(s, x, 2, 4, 13, 1.5, 'wood', { stroke: 0 })); return sil(s, true); };
  const bee = () => { const s = spr(10, 8);
    ell(s, 4, 2, 1.6, 1.4, 'white', { stroke: 1 }); ell(s, 6.5, 2, 1.6, 1.4, 'white', { stroke: 1 });
    ell(s, 5, 5, 3.4, 2.4, 'gold', { stroke: 0 }); px(s, [[5, 3], [5, 4], [5, 5], [5, 6], [7, 4], [7, 5]], 'ink.1'); px(s, [[2, 4]], 'ink.1'); px(s, [[3, 4]], 'gold.4'); return s; };

  // ---------- tools & ui (16 x 16) ----------
  const hoe = () => { const s = spr(16, 16); tube(s, [[2.5, 13.5], [10, 6]], 0.9, 'wood');
    rr(s, 9, 2, 6, 3, 0.5, 'stone', { stroke: 0 }); rr(s, 12, 2, 3, 6, 0.5, 'stone', { stroke: 0 }); return sil(s); };
  const can = () => { const s = spr(16, 16);
    tube(s, [[3.5, 7], [4, 3.5], [8.5, 3.5], [9.5, 7]], 0.7, 'water'); tube(s, [[10, 11], [14, 5.5]], 0.8, 'water'); ell(s, 14, 4.8, 1.4, 1.7, 'water', { stroke: 0 });
    rr(s, 1, 6, 11, 8, 2.5, 'water', { stroke: 0 }); heart(s, 6.5, 10, 2.2, 1.9, 'white', { min: 3 }); return sil(s); };
  const axe = () => { const s = spr(16, 16); tube(s, [[3, 14], [11, 3.5]], 0.9, 'wood');
    rr(s, 9, 2, 4, 5, 1, 'stone', { stroke: 0, max: 2 }); ell(s, 7, 4.5, 3.5, 4, 'stone', { stroke: 0, min: 3, clip: x => x <= 8 }); return sil(s); };
  const pick = () => { const s = spr(16, 16); tube(s, [[3, 14], [10, 6]], 0.9, 'wood');
    tube(s, [[1.5, 7.5], [4.5, 4], [8.5, 3], [12, 4], [14.5, 7.5]], 0.85, 'stone'); return sil(s); };
  const seedBag = () => { const s = spr(16, 16); ell(s, 8, 10.5, 5.5, 4.5, 'dirt', { min: 2 });
    rr(s, 6, 3, 4, 4, 1, 'dirt', { stroke: 0 }); ell(s, 8, 3, 3, 1.4, 'dirt', { stroke: 0 }); rr(s, 5, 6, 6, 1, 0, 'red', { stroke: 0 });
    px(s, [[8, 11], [8, 10], [7, 9], [9, 9]], 'leaf.2'); return sil(s); };
  const heartIcon = () => { const s = spr(16, 16); heart(s, 8, 8.5, 7, 6.5, 'red', {}); px(s, [[4, 5], [4, 6], [5, 5]], 'white.4'); return sil(s); };
  const coin = () => { const s = spr(16, 16); ell(s, 8, 8, 6.5, 6.5, 'gold', { stroke: 0 }); ell(s, 8, 8, 4, 4, 'gold', { stroke: 1, tone: 3 });
    px(s, [[8, 6], [8, 7], [8, 8], [8, 9], [7, 6], [9, 6]], 'gold.1'); px(s, [[4, 5], [5, 4]], 'gold.4'); return sil(s); };
  const sun = () => { const s = spr(16, 16);
    for (let i = 0; i < 8; i++) { const a = i * Math.PI / 4; ell(s, 8 + Math.cos(a) * 6.6, 8 + Math.sin(a) * 6.6, 1.3, 1.3, 'orange', { stroke: 0 }); }
    ell(s, 8, 8, 4.6, 4.6, 'gold', { stroke: 0 }); px(s, [[6, 7], [10, 7]], 'ink.1'); px(s, [[7, 9], [8, 10], [9, 9]], 'orange.0'); px(s, [[5, 9], [11, 9]], 'pink.2'); return sil(s); };

  // ---------- decor: tall grass, flowers, lily pads, duck ----------
  // tall grass tufts, drawn by hand: 0 dark outline, 1 shadow, 2 mid, 3 light, 4 tip highlight
  const GRASS_TUFTS = [[
    '................', '................', '................', '.......0........', '......040.......',
    '..0...030...0...', '.040..030..040..', '.030.0320.0330..', '.0320.320.0320..', '..0320322.0320..',
    '..03320322.320..', '...0332232332...', '...0322223320...', '...0221222210...', '....01111110....', '.....000000.....'], [
    '................', '................', '.........0......', '........040.....', '...0....030.....',
    '..040...030..0..', '..030..0320.040.', '..0320.0320.030.', '...0320320.0320.', '...0332320.320..',
    '..0.03223203320.', '.0403322232320..', '.0300332223330..', '..0321222221110.', '...011111111100.', '....0000000000..']];
  const tallGrass = v => { const s = spr(16, 16);
    GRASS_TUFTS[v].forEach((r, y) => [...r].forEach((ch, x) => { if (ch !== '.') set(s, x, y, R.grass[+ch], 'px'); }));
    return s; };
  const flowerPatch = kind => { const s = spr(16, 16);
    const heads = [[4, 7], [9, 5], [12, 9], [7, 10]];
    heads.forEach(([x, y]) => tube(s, [[x, 15.4], [x, y + 1]], 0.5, 'leaf', {}));
    ell(s, 5, 14, 2.2, 1.2, 'leaf', { stroke: 0 }); ell(s, 11, 14, 2.2, 1.2, 'leaf', { stroke: 0 });
    sil(s);
    heads.forEach(([x, y]) => {
      if (kind === 'daisy') { px(s, [[x - 1, y], [x + 1, y], [x, y - 1], [x, y + 1]], 'white.4'); px(s, [[x, y]], 'gold.3'); }
      else if (kind === 'tulip') { px(s, [[x - 1, y - 1], [x + 1, y - 1], [x - 1, y], [x, y], [x + 1, y], [x, y + 1]], 'red.3'); px(s, [[x - 1, y], [x, y + 1]], 'red.2'); px(s, [[x - 1, y - 1]], 'red.4'); }
      else { px(s, [[x, y - 1], [x - 1, y], [x + 1, y], [x - 1, y + 1], [x + 1, y + 1]], 'berry.3'); px(s, [[x, y - 1]], 'berry.4'); px(s, [[x - 1, y + 1], [x + 1, y + 1]], 'berry.2'); }
    });
    return s; };
  const lily = bloom => { const s = spr(16, 16);
    ell(s, 8, 9, 6, 4, 'leaf', { clip: (x, y) => !(x >= 9 && Math.abs(y + 0.5 - 9) < (x + 0.5 - 9) * 0.3) });
    sil(s);
    if (bloom) { px(s, [[5, 7], [7, 7], [6, 6], [6, 8], [5, 6], [7, 6]], 'pink.3'); px(s, [[6, 7]], 'gold.3'); px(s, [[5, 6]], 'pink.4'); }
    else px(s, [[5, 8], [6, 7], [7, 9]], 'leaf.4');
    return s; };
  const duck = () => { const s = spr(16, 16);
    ell(s, 9.5, 10.5, 5.6, 3.4, 'white', { clip: (x, y) => y <= 12 });
    px(s, [[14, 7], [15, 6], [14, 8]], 'white.3');
    ell(s, 5, 6.5, 2.9, 2.7, 'white');
    ell(s, 10.5, 9.6, 2.8, 1.6, 'white', { stroke: 1, max: 3 });
    px(s, [[1, 6], [2, 6], [1, 7], [2, 7]], 'orange.3');
    sil(s);
    px(s, [[4, 5]], 'ink.1'); px(s, [[5, 7]], 'pink.2');
    [[3, 13], [4, 13], [7, 13], [8, 13], [9, 13], [12, 13], [13, 13], [15, 13]].forEach(p => px(s, [p], 'water.4'));
    return s; };

  const flip = s => { const o = spr(s.W, s.H); for (let y = 0; y < s.H; y++) for (let x = 0; x < s.W; x++) { o.c[y * s.W + x] = s.c[y * s.W + (s.W - 1 - x)]; o.m[y * s.W + x] = s.m[y * s.W + (s.W - 1 - x)]; } return o; };
  return {
    R, spr, flip, terrain, pm, withShadow, rng, set, FARMER, farmerFrame, FARMER_STYLES, ANIMAL_WALKS,
    ell, rr, tube, cone, px, ln, shadow, sil, heart, person, personRows, personFrame, HEADS,
    items: { carrot: carrotItem, tomato: tomatoItem, wheat: wheatItem, pumpkin: pumpkinItem, seeds, sprout, hoe, can, coin, sun, seedBag, heartIcon },
    animals: { chicken: chicken(), pig: pig(), sheep: sheep(), cow: cow(), duck: duck() },
    decor: [tallGrass(0), tallGrass(1), flowerPatch('daisy'), flowerPatch('tulip'), flowerPatch('bell')],
    lilies: [lily(false), lily(true)],
    chars: [['Front', withShadow(pm(FRONT), 5)], ['Walking', withShadow(pm(FARMER.down[2]), 5)], ['Back', withShadow(pm(BACK), 5)], ['Side', withShadow(pm(SIDE), 5)],
      ['Chicken', chicken()], ['Pig', pig()], ['Sheep', sheep()], ['Cow', cow()]],
    crops: [
      ['Carrot', [seeds(), sprout(), carrotGrow(), carrotReady(), carrotItem()]],
      ['Tomato', [seeds(), sprout(), tomatoGrow(), tomatoReady(), tomatoItem()]],
      ['Wheat', [seeds(), sprout(), wheatPlant(false), wheatPlant(true), wheatItem()]],
      ['Pumpkin', [seeds(), sprout(), pumpkinGrow(), pumpkinReady(), pumpkinItem()]]],
    props: [['Oak', oak()], ['Autumn birch', birch()], ['Bush', bush()], ['Berry bush', berryBush()], ['Rock', rock()], ['Stump', stump()],
      ['Crop sign', sign()], ['Barrel', barrel()], ['Picket fence', picket()], ['Wood fence', woodFence()], ['Bee', bee()]],
    tools: [['Hoe', hoe()], ['Watering can', can()], ['Axe', axe()], ['Pickaxe', pick()], ['Seed bag', seedBag()], ['Heart', heartIcon()], ['Coin', coin()], ['Sun, clock', sun()]]
  };
}
if (typeof module !== 'undefined') module.exports = makeArt;
