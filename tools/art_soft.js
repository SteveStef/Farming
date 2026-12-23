// The second art style, in the soft muted look: sage greens, slate outlines, flat two-tone shading,
// big-headed characters. Same painter as art.js; sprites are new or recoloured. Run tools/sheet_soft.js.
function makeSoftArt() {
  // ---------- colour ramps: [outline, shade, base, light, highlight] ----------
  const O = '#303b3d';
  const R = {
    grass: ['#6a9584', '#85aa86', '#93c093', '#a2ca9d', '#b4d6ab'],
    tall: ['#5f8d7f', '#679784', '#72a68f', '#7eb096', '#8dbb9f'],
    pine: [O, '#3c6a70', '#56887e', '#77ab90', '#8cbf9c'],
    leaf: [O, '#5b8d6c', '#6fa57c', '#89bd8d', '#a3d3a0'],
    dirt: [O, '#b9987c', '#ceb293', '#dcc4a6', '#e8d6bb'],
    soil: [O, '#6c5450', '#84675e', '#98796b', '#ab8b7a'],
    wood: [O, '#8a6a5e', '#b79475', '#cfb08d', '#dfc6a4'],
    straw: [O, '#c79c52', '#ddb86a', '#eacd88', '#f4e1aa'],
    skin: [O, '#dcac92', '#e6ccae', '#efdbc2', '#f7eadb'],
    denim: [O, '#5d86b6', '#739dcd', '#8cb1db', '#a9c7e8'],
    white: [O, '#d4d0cd', '#ecf0ee', '#f6f8f6', '#ffffff'],
    red: [O, '#9c4c4c', '#bd5f58', '#d17c6f', '#e39d8c'],
    orange: [O, '#c27a4c', '#d9955e', '#e6ae78', '#f0c696'],
    pink: [O, '#c38d8d', '#d8a8a6', '#e7c1bd', '#f2d8d3'],
    stone: [O, '#6e6e6e', '#a2a2a0', '#b5b2ac', '#d4d0cd'],
    water: [O, '#5c8eaa', '#73a6c2', '#8dbdd4', '#b4dbe9'],
    gold: [O, '#c4994c', '#dcb662', '#eacb80', '#f4e0a6'],
    autumn: [O, '#bf8f5b', '#d3a86b', '#e2bf85', '#eed5a5'],
    berry: [O, '#86729f', '#9f8cbc', '#b6a6d2', '#cec2e5'],
    ink: [O, '#2c3537', '#434c4f', '#5c6567', '#77807f']
  };
  const SHADOW = 'rgba(48,59,61,0.14)';

  // ---------- painter ----------
  const L = [-0.55, -0.75];
  const spr = (W, H) => ({ W, H, c: new Array(W * H).fill(null), m: new Array(W * H).fill(null) });
  const col = v => (v[0] === '#' || v.startsWith('rgba')) ? v : R[v.split('.')[0]][+v.split('.')[1]];
  const set = (s, x, y, c, mat) => {
    x = Math.floor(x); y = Math.floor(y);
    if (x < 0 || y < 0 || x >= s.W || y >= s.H) return;
    const i = y * s.W + x; s.c[i] = col(c); s.m[i] = mat || (c[0] === '#' ? 'px' : c.split('.')[0]);
  };
  const tone = t => t > 0.62 ? 3 : t > -0.42 ? 2 : 1;  // flat: base, one light, one shade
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
  const sil = (s, openX, openY) => {
    const solid = (x, y) => { if (openX && (x < 0 || x >= s.W)) x = Math.max(0, Math.min(s.W - 1, x)); if (openY && (y < 0 || y >= s.H)) y = Math.max(0, Math.min(s.H - 1, y));
      return x >= 0 && y >= 0 && x < s.W && y < s.H && s.c[y * s.W + x] && s.m[y * s.W + x] !== 'shadow'; };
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
  const PM = { o: O, h: '#3b4648', H: '#55615f', s: R.skin[2], S: R.skin[1], e: O, b: '#e3a090', w: R.white[3], W: R.white[1],
    u: R.denim[2], U: R.denim[1], k: R.wood[1] };
  const pm = rows => { const W = Math.max(...rows.map(r => r.length)), s = spr(W, rows.length);
    rows.forEach((r, y) => [...r].forEach((ch, x) => { if (PM[ch]) set(s, x, y, PM[ch], 'px'); })); return s; };
  const withShadow = (s, rx) => { const o = spr(s.W, s.H); shadow(o, s.W / 2, s.H - 1.2, rx, 1.3); s.c.forEach((c, i) => { if (c) { o.c[i] = c; o.m[i] = s.m[i]; } }); return o; };
  const blitS = (dst, src, ox, oy) => { for (let y = 0; y < src.H; y++) for (let x = 0; x < src.W; x++) { const c = src.c[y * src.W + x];
    const di = (oy + y) * dst.W + ox + x;
    if (c && src.m[y * src.W + x] === 'shadow' && dst.c[di]) continue;
    if (c && ox + x >= 0 && oy + y >= 0 && ox + x < dst.W && oy + y < dst.H) { dst.c[(oy + y) * dst.W + ox + x] = c; dst.m[(oy + y) * dst.W + ox + x] = src.m[y * src.W + x]; } } };

  // ---------- farmer (hand drawn, 16 x 18, big head) ----------
  const LOWER = ['..oossssssssoo..', '...oowuuuuwoo...', '.osowuuuuuuwoso.', '..ooouuUUuuooo..', '....ouuuuuuo....', '....ouuoouuo....', '....okkookko....', '.....oo..oo.....', '................'];
  const FRONT = ['....oooooooo....', '...ohhhhhhhho...', '..ohhHHhhhhhho..', '.ohhHhhhhhhhhho.', '.ohhhhsssshhhho.', '.ohhsssssssshho.',
    '.ohssessssessho.', '.ohssessssessho.', '.ohbssssssssbho.', ...LOWER];
  const BACK = ['....oooooooo....', '...ohhhhhhhho...', '..ohhHHhhhhhho..', '.ohhHhhhhhhhhho.', '.ohhhhhhhhhhhho.', '.ohhhHhhhhhhhho.',
    '.ohhhhhhhhhhhho.', '.ohhhhhhhhhhhho.', '.ohhhhhhhhhhhho.', '..oohhhhhhhhoo..', '...oowuwwuwoo...', '.osowuwwwwuwoso.', ...LOWER.slice(3)];
  const SIDE = ['.....oooooo.....', '....ohhhhhhoo...', '...ohhHHhhhhho..', '..ohhhhhhhhhhho.', '..ohhhhhhhsssso.', '..ohhhhhhssssso.',
    '..ohhhhhsssseso.', '..ohhhhhsssseso.', '..oohhhssssbsso.', '...ooosssssoo...', '....owuuuuwo....', '....owuuuuoso...',
    '....ouuUuuo.....', '....ouuuuuo.....', '....ouuouuo.....', '....okkokkko....', '.....oo.ooo.....', '................'];
  const farmer = { front: withShadow(pm(FRONT), 5), back: withShadow(pm(BACK), 5), side: withShadow(pm(SIDE), 4.5) };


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
      const tx = x >> 4, ty = y >> 4; if ('gh'.includes(T(tx, ty))) { G[y * W + x] = 1; continue; }
      let d = 99;
      for (let j = -1; j <= 1; j++) for (let i = -1; i <= 1; i++) if ('gh'.includes(T(tx + i, ty + j))) {
        const x0 = (tx + i) * 16, y0 = (ty + j) * 16, dx = Math.max(x0 - (x + 0.5), 0, (x + 0.5) - (x0 + 16)), dy = Math.max(y0 - (y + 0.5), 0, (y + 0.5) - (y0 + 16));
        const a = dx > dy ? y : x, b = 0.7 + 1.35 * (1 + Math.sin(1.1781 * a + 0.5)); // 3 bumps per 16 px tile, so tiles join seamlessly
        d = Math.min(d, Math.hypot(dx, dy) - b); }
      if (d < 0) G[y * W + x] = 1;
    }
    const g = (x, y) => x < 0 || y < 0 || x >= W || y >= H ? 1 : G[y * W + x];
    const base = { d: 'dirt.2', t: 'soil.2', w: 'water.2' };  // 'h' (tall grass) is grass here; tallGrassPatches() adds it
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
  const barrel = () => { const s = spr(16, 16); shadow(s, 8, 14.6, 6, 1.2);
    rr(s, 3, 2, 10, 13, 3, 'wood', { stroke: 0 }); rr(s, 3, 5, 10, 1, 0, 'stone', { tone: 2 }); rr(s, 3, 11, 10, 1, 0, 'stone', { tone: 2 });
    ln(s, 6, 3, 6, 13, 'wood.1'); ln(s, 10, 3, 10, 13, 'wood.1'); ell(s, 8, 2.6, 4.2, 1.4, 'wood', { tone: 4 }); return sil(s); };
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

  // ---------- new in this style ----------
  // pine: stacked tiers with jagged bottoms, each tier outlined over the one below it
  const pine = (W, H, tiers) => { const s = spr(W, H), cx = W / 2; shadow(s, cx, H - 2.2, W * 0.4, 1.9);
    const trunkH = 5; rr(s, cx - 2, H - trunkH - 2, 4, trunkH + 0.5, 0, 'wood', { stroke: 0, max: 2 }); px(s, [[Math.floor(cx) - 1, H - 4]], 'wood.1');
    const bottom = H - trunkH - 1.5, tierH = (bottom - 1) / (tiers * 0.62 + 0.38);
    const layers = [];
    for (let i = 0; i < tiers; i++) {
      const bot = bottom - i * tierH * 0.62, top = bot - tierH, half = (W / 2 - 0.5) * (1 - i * 0.19), t = spr(W, H);
      for (let y = Math.max(0, Math.floor(top)); y < Math.ceil(bot); y++) for (let x = 0; x < W; x++) {
        const fx = x + 0.5 - cx, fy = y + 0.5, k = (fy - top) / (bot - top);
        const w = half * Math.min(1, 0.18 + k * 1.15);
        if (Math.abs(fx) > w) continue;
        // scalloped bottom: little bumps every 4 px
        const sc = Math.abs(((x + i * 2) % 4) - 1.5);
        if (fy > bot - sc * 0.9) continue;
        const shade = fy > bot - 2.6 - sc * 0.6 ? 1 : (fx < 0.5 && k < 0.8 && fx > -w + 1.5 && ((x + y * 2) % 5 < 3) ? 3 : 2);
        set(t, x, y, 'pine.' + shade, 'pine');
      }
      layers.push(sil(t)); }
    layers.forEach(t => blitS(s, t, 0, 0));
    return sil(s); };
  const sprig = v => { const s = spr(16, 16); const tips = v ? [[5, 6], [8, 3], [11, 6]] : [[4, 8], [7, 4], [10, 5], [12, 9]];
    tips.forEach(([x, y], i) => tube(s, [[6 + i * 1.4, 14.5], [x, y]], 0.8, 'pine', { min: 2, max: 3 })); return sil(s); };
  const mossyRock = () => { const s = rock(); [[11, 13], [13, 12], [12, 11]].forEach(([x, y]) => ell(s, x, y, 1.2, 1, 'leaf', { stroke: 0, min: 2 })); return sil(s); };
  const chick = () => { const s = spr(10, 9); shadow(s, 5, 8, 3.6, 1);
    ell(s, 5.2, 4.8, 3.6, 3.2, 'gold', {}); px(s, [[0, 4], [1, 4], [1, 5]], 'orange.2'); px(s, [[3, 3], [3, 4]], O);
    px(s, [[6, 5], [7, 5], [6, 6]], 'gold.1'); px(s, [[4, 8], [6, 8]], 'orange.1'); return sil(s); };
  const cowLying = () => { const s = spr(24, 16); shadow(s, 12.5, 14.4, 10.5, 1.6);
    ln(s, 22, 8, 23, 11, 'white.1'); px(s, [[23, 12]], 'ink.2');
    ell(s, 14.5, 10, 8.6, 4.6, 'white', { clip: (x, y) => y <= 14 });
    ell(s, 17, 8, 3, 2.2, 'ink', { on: ['white'], tone: 2 }); ell(s, 20, 11.5, 2, 1.6, 'ink', { on: ['white'], tone: 2 });
    ell(s, 2.2, 4.6, 1.7, 1.2, 'pink', { stroke: 0 }); ell(s, 11, 4.2, 1.7, 1.2, 'pink', { stroke: 0 });
    ell(s, 6.6, 8, 5.2, 4.6, 'white', {});
    ell(s, 9.6, 5.4, 2.6, 2, 'ink', { on: ['white'], tone: 2 });
    ell(s, 6.6, 11.2, 4.2, 2.1, 'skin', { min: 2 });
    px(s, [[4, 8], [4, 9], [9, 8], [9, 9]], O); px(s, [[3, 10], [10, 10]], '#e3a090'); px(s, [[5, 11], [8, 11]], 'skin.1');
    return sil(s); };
  const fencePost = () => { const s = spr(16, 16); shadow(s, 8, 14.6, 4, 1);
    rr(s, 5, 2, 6, 13, 2.2, 'wood', { stroke: 0 }); rr(s, 5, 7, 6, 1, 0, 'wood', { tone: 1 }); ell(s, 8, 3.2, 2.2, 1, 'wood', { tone: 4, on: ['wood'] }); return sil(s); };
  const fenceRail = () => { const s = spr(16, 16); rr(s, 0, 8, 16, 2, 0, 'wood', { stroke: 0, min: 2 });
    rr(s, 5, 2, 6, 13, 2.2, 'wood', { stroke: 0 }); rr(s, 5, 7, 6, 1, 0, 'wood', { tone: 1 }); ell(s, 8, 3.2, 2.2, 1, 'wood', { tone: 4, on: ['wood'] }); return sil(s, true); };
  const fenceSide = () => { const s = spr(16, 16); rr(s, 7, 0, 2, 16, 0, 'wood', { stroke: 0, min: 1, max: 2 });
    rr(s, 5, 5, 6, 10, 2.2, 'wood', { stroke: 0 }); rr(s, 5, 9, 6, 1, 0, 'wood', { tone: 1 }); ell(s, 8, 6.2, 2.2, 1, 'wood', { tone: 4, on: ['wood'] }); return sil(s, false, true); };
  const crate = () => { const s = spr(16, 16); shadow(s, 8, 14.8, 7.5, 1);
    rr(s, 1, 2, 14, 13, 0.6, 'wood', { stroke: 0, min: 2, max: 3 }); rr(s, 1, 2, 14, 2, 0, 'wood', { tone: 4 });
    [6, 10].forEach(y => ln(s, 1, y, 14, y, 'wood.1')); [[1, 2], [14, 2], [1, 14], [14, 14], [2, 2], [13, 2]].forEach(p => px(s, [p], 'stone.4'));
    return sil(s); };
  const crateStack = () => { const s = spr(30, 28), c = crate(); blitS(s, c, 0, 12); blitS(s, c, 14, 12); blitS(s, c, 7, 0); return s; };
  const signBoard = () => { const s = spr(16, 16); shadow(s, 8, 14.6, 6, 1);
    rr(s, 3, 9, 2, 6, 0, 'wood', { stroke: 0 }); rr(s, 11, 9, 2, 6, 0, 'wood', { stroke: 0 });
    rr(s, 1, 2, 14, 8, 1, 'wood', { stroke: 0, min: 2 }); rr(s, 1, 2, 14, 1, 0, 'wood', { tone: 4 });
    ln(s, 4, 5, 6, 5, 'wood.1'); ln(s, 5, 6, 5, 7, 'wood.1'); ln(s, 8, 5, 8, 7, 'wood.1'); ln(s, 9, 6, 11, 6, 'wood.1'); return sil(s); };
  const roundTree = () => { const s = spr(26, 34); shadow(s, 13, 31.5, 9, 2);
    rr(s, 11, 20, 4, 11, 1, 'wood', { stroke: 0 });
    [[13, 11, 8.5], [7, 15, 5.5], [19, 15, 5.5], [13, 18, 6.5]].forEach(([x, y, r]) => ell(s, x, y, r, r * 0.92, 'leaf', { stroke: 1 }));
    [[10, 7, 2.2], [17, 9, 1.6], [6, 13, 1.4]].forEach(([x, y, r]) => ell(s, x, y, r, r * 0.6, 'leaf', { tone: 3, on: ['leaf'] }));
    return sil(s); };

  // tall grass: darker patches over the grass with a spiky fringe, drawn from 'h' tiles in a map
  const tallGrassPatches = (s, map, seed) => { const TW = map[0].length, TH = map.length, W = s.W, H = s.H, r = rng(seed || 9);
    const isH = (tx, ty) => tx >= 0 && ty >= 0 && tx < TW && ty < TH && map[ty][tx] === 'h';
    const M = new Uint8Array(W * H);
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { const tx = x >> 4, ty = y >> 4;
      if (isH(tx, ty)) { M[y * W + x] = 1; continue; }
      let d = 99;
      for (let j = -1; j <= 1; j++) for (let i = -1; i <= 1; i++) if (isH(tx + i, ty + j)) {
        const x0 = (tx + i) * 16, y0 = (ty + j) * 16, dx = Math.max(x0 - (x + 0.5), 0, (x + 0.5) - (x0 + 16)), dy = Math.max(y0 - (y + 0.5), 0, (y + 0.5) - (y0 + 16));
        const a = dx > dy ? y : x, spike = (a % 4 === 1) ? 2.2 : (a % 4 === 2 ? 1.1 : 0.2);
        d = Math.min(d, Math.max(dx, dy) - spike); }
      if (d < 0) M[y * W + x] = 1; }
    const m = (x, y) => x >= 0 && y >= 0 && x < W && y < H && M[y * W + x];
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { if (!m(x, y)) continue;
      const edge = !m(x - 1, y) || !m(x + 1, y) || !m(x, y - 1) || !m(x, y + 1);
      set(s, x, y, edge ? 'tall.1' : 'tall.2', 'tall'); }
    for (let ty = 0; ty < TH; ty++) for (let tx = 0; tx < TW; tx++) if (isH(tx, ty)) for (let k = 0; k < 2; k++) {
      const x = tx * 16 + 2 + Math.floor(r() * 12), y = ty * 16 + 3 + Math.floor(r() * 11);
      if (m(x, y) && m(x + 2, y) && m(x, y - 2)) { set(s, x, y, 'tall.1'); set(s, x + 1, y - 1, 'tall.1'); set(s, x + 2, y, 'tall.1'); } }
    return s; };
  const ground = (map, seed) => tallGrassPatches(terrain(map, seed), map, seed);

  return {
    R, spr, pm, withShadow, blitS, ground, rng, set,
    farmer,
    animals: { chicken: chicken(), chick: chick(), cowLying: cowLying(), cow: cow(), pig: pig(), sheep: sheep(), duck: duck() },
    nature: { pine: pine(30, 44, 4), pineSmall: pine(22, 34, 3), roundTree: roundTree(), bush: bush(), berryBush: berryBush(),
      sprigA: sprig(0), sprigB: sprig(1), daisies: flowerPatch('daisy'), tulips: flowerPatch('tulip'),
      bells: flowerPatch('bell'), rock: rock(), mossyRock: mossyRock(), stump: stump(), lily: lily(true) },
    props: { post: fencePost(), fence: fenceRail(), fenceSide: fenceSide(), crate: crate(), crateStack: crateStack(), barrel: barrel(), sign: signBoard() },
    crops: [
      ['Carrot', [seeds(), sprout(), carrotGrow(), carrotReady(), carrotItem()]],
      ['Tomato', [seeds(), sprout(), tomatoGrow(), tomatoReady(), tomatoItem()]],
      ['Wheat', [seeds(), sprout(), wheatPlant(false), wheatPlant(true), wheatItem()]],
      ['Pumpkin', [seeds(), sprout(), pumpkinGrow(), pumpkinReady(), pumpkinItem()]]],
    tools: [['Hoe', hoe()], ['Watering can', can()], ['Axe', axe()], ['Pickaxe', pick()], ['Seed bag', seedBag()], ['Heart', heartIcon()], ['Coin', coin()], ['Sun', sun()]]
  };
}
if (typeof module !== 'undefined') module.exports = makeSoftArt;
