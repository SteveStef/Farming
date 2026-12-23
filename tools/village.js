// Village and economy art: buildings, market stall, notice board, bridge, signs, new crops, animal goods,
// seed packets, upgraded tools and villager colours. Uses the painter from art.js, so everything shares
// its ramps, outlines and shading. Called by export.js.
module.exports = A => {
  const { R, spr, set, ell, rr, tube, px, ln, shadow, sil } = A;
  const box = (s, x, y, w, h, c) => { for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) set(s, x + i, y + j, c); };
  const map = (s, ox, oy, rows, legend) => rows.forEach((r, y) => [...r].forEach((ch, x) => { if (legend[ch]) set(s, ox + x, oy + y, legend[ch]); }));

  // ---------- buildings ----------
  // o: w (tiles), h (px), roof (y where the walls start), roofRamp, wall ('wood' | 'stone' | 'white' | 'dirt' | 'red'),
  // door ('single' | 'barn'), icon (sign above the door), chimney, flag, boarded
  const ICONS = {
    seed: { rows: ['...a...', '.aa.aa.', '.aaaaa.', '...b...', '..ccc..'], legend: { a: 'leaf.3', b: 'leaf.1', c: 'soil.2' } },
    bread: { rows: ['.aaaaa.', 'abababa', 'aaaaaaa', '.ccccc.'], legend: { a: 'straw.3', b: 'orange.2', c: 'orange.1' } },
    anvil: { rows: ['aaaaaa.', '.aaaaab', '..aaa..', '.aaaaa.'], legend: { a: 'stone.2', b: 'stone.1' } },
    star: { rows: ['...a...', '..aaa..', 'aaaaaaa', '.aaaaa.', '.aa.aa.'], legend: { a: 'gold.3' } },
    mug: { rows: ['.bbbb..', '.aaaab.', '.aaaa.b', '.aaaab.', '.aaaa..'], legend: { a: 'orange.3', b: 'white.4' } },
    cow: { rows: ['a.....a', '.bbbbb.', '.bcbcb.', '.bbbbb.', '..ddd..'], legend: { a: 'straw.3', b: 'white.4', c: 'ink.1', d: 'pink.3' } },
  };
  const building = o => {
    const W = o.w * 16, H = o.h, s = spr(W, H), wallTop = o.roof, wallBot = H - 4, top = o.chimney || o.flag ? 8 : 2;
    shadow(s, W / 2, H - 3, W / 2 - 1, 2.6);
    const wall = o.wall;
    // walls
    box(s, 3, wallTop, W - 6, wallBot - wallTop, wall + '.3');
    if (wall === 'wood' || wall === 'red') for (let x = 6; x < W - 4; x += 5) ln(s, x, wallTop + 2, x, wallBot - 1, wall + '.2');
    if (wall === 'stone') for (let y = wallTop + 3; y < wallBot; y += 4) { ln(s, 3, y, W - 4, y, 'stone.2');
      for (let x = 5 + (y % 8 ? 0 : 4); x < W - 4; x += 8) set(s, x, y - 1, 'stone.2'), set(s, x, y - 2, 'stone.2'), set(s, x, y - 3, 'stone.2'); }
    if (wall === 'white' || wall === 'dirt') { for (let x = 3; x < W - 3; x++) set(s, x, wallTop + 1, wall + '.2'); box(s, 3, wallBot - 3, W - 6, 3, 'wood.2'); }
    box(s, 3, wallBot - 1, W - 6, 1, wall + '.1');
    // corner posts
    if (wall !== 'stone') { box(s, 3, wallTop, 2, wallBot - wallTop, 'wood.1'); box(s, W - 5, wallTop, 2, wallBot - wallTop, 'wood.1'); }
    // door
    const dw = o.door === 'barn' ? 18 : 10, dh = o.door === 'barn' ? 20 : 14, dx = Math.round(W / 2 - dw / 2), dy = wallBot - dh;
    box(s, dx - 1, dy - 1, dw + 2, dh + 1, 'wood.0');
    box(s, dx, dy, dw, dh, o.door === 'barn' ? 'white.3' : 'wood.2');
    if (o.door === 'barn') { box(s, dx + 2, dy + 2, dw / 2 - 3, dh - 2, 'red.2'); box(s, dx + dw / 2 + 1, dy + 2, dw / 2 - 3, dh - 2, 'red.2');
      ln(s, dx + 2, dy + 2, dx + dw / 2 - 2, dy + dh - 1, 'white.3'); ln(s, dx + dw / 2 - 2, dy + 2, dx + 2, dy + dh - 1, 'white.3');
      ln(s, dx + dw / 2 + 1, dy + 2, dx + dw - 2, dy + dh - 1, 'white.3'); ln(s, dx + dw - 2, dy + 2, dx + dw / 2 + 1, dy + dh - 1, 'white.3');
      ln(s, dx + dw / 2, dy, dx + dw / 2, dy + dh - 1, 'wood.0'); }
    else { ln(s, dx + 3, dy + 1, dx + 3, dy + dh - 1, 'wood.1'); ln(s, dx + 6, dy + 1, dx + 6, dy + dh - 1, 'wood.1');
      box(s, dx, dy, dw, 1, 'wood.3'); set(s, dx + dw - 3, dy + 8, 'gold.3'); }
    box(s, dx - 1, wallBot, dw + 2, 2, 'stone.3'); box(s, dx - 1, wallBot + 1, dw + 2, 1, 'stone.2');
    // windows with flower boxes
    const wins = [];
    const nWin = o.w >= 5 ? 2 : 1;
    for (let i = 0; i < nWin; i++) { wins.push(8 + i * 14); wins.push(W - 18 - i * 14); }
    const wy = wallTop + (o.door === 'barn' ? 4 : 6);
    for (const wx of wins) {
      if (wx + 10 > dx - 2 && wx < dx + dw + 2) continue;
      box(s, wx, wy, 10, 9, 'wood.0'); box(s, wx + 1, wy + 1, 8, 7, 'water.3'); box(s, wx + 1, wy + 1, 8, 1, 'water.1');
      set(s, wx + 2, wy + 3, 'water.4'); set(s, wx + 3, wy + 2, 'water.4'); set(s, wx + 6, wy + 5, 'water.4');
      ln(s, wx + 5, wy + 1, wx + 5, wy + 7, 'white.3'); ln(s, wx + 1, wy + 4, wx + 8, wy + 4, 'white.3');
      if (o.boarded) { ln(s, wx, wy + 1, wx + 9, wy + 6, 'wood.3'); ln(s, wx, wy + 2, wx + 9, wy + 7, 'wood.2'); ln(s, wx, wy + 6, wx + 9, wy + 2, 'wood.3'); }
      else if (o.flowers !== false) { box(s, wx - 1, wy + 9, 12, 2, 'wood.2'); box(s, wx - 1, wy + 10, 12, 1, 'wood.1');
        [[0, 'red.3'], [3, 'gold.3'], [6, 'pink.3'], [9, 'red.3']].forEach(([i, c]) => { set(s, wx + i, wy + 8, 'leaf.2'); set(s, wx + i + 1, wy + 8, c); }); }
    }
    if (o.boarded) { ln(s, dx - 1, dy + 2, dx + dw, dy + 9, 'wood.3'); ln(s, dx - 1, dy + 3, dx + dw, dy + 10, 'wood.4'); ln(s, dx - 1, dy + 10, dx + dw, dy + 4, 'wood.3'); }
    // roof
    const roofBot = wallTop + 2, rr0 = o.roofRamp;
    for (let y = top; y <= roofBot; y++) {
      const inset = Math.max(0, 3 - (y - top));
      for (let x = inset; x < W - inset; x++) {
        const band = Math.floor((roofBot - y) / 4), row = (roofBot - y) % 4;
        let c = rr0 + '.3';
        if (y - top < 2) c = rr0 + '.4';
        else if (row === 0) c = rr0 + '.2';
        else if (row === 3 && (x + band * 3) % 6 === 0) c = rr0 + '.2';
        set(s, x, y, c);
      }
    }
    for (let x = 0; x < W; x++) { set(s, x, roofBot, rr0 + '.1'); set(s, x, roofBot + 1, 'rgba(20,16,24,0.35)'); }
    if (o.boarded) [[10, top + 6], [W - 20, top + 10], [W / 2 + 4, top + 4]].forEach(([x, y]) => box(s, x, y, 4, 3, rr0 + '.1'));
    // chimney
    if (o.chimney) { const cx = W - 16; box(s, cx, 1, 7, top + 6, 'stone.3'); box(s, cx, 1, 7, 2, 'stone.4'); box(s, cx + 5, 3, 2, top + 4, 'stone.2'); }
    // flag
    if (o.flag) { const fx = Math.floor(W / 2); ln(s, fx, 0, fx, top + 2, 'wood.1'); box(s, fx + 1, 0, 6, 4, 'red.3'); box(s, fx + 1, 3, 6, 1, 'red.2'); }
    sil(s);
    // sign above the door
    if (o.icon) {
      const ic = ICONS[o.icon], sx = Math.round(W / 2 - 6), sy = dy - 9;
      box(s, sx, sy, 13, 8, 'wood.0'); box(s, sx + 1, sy + 1, 11, 6, o.boarded ? 'wood.2' : 'straw.4');
      if (!o.boarded) map(s, sx + 3, sy + 1 + (ic.rows.length < 5 ? 1 : 0), ic.rows, ic.legend);
    }
    return s;
  };

  // ---------- market stall: striped awning over a counter of produce ----------
  const stall = broken => {
    const s = spr(48, 44); shadow(s, 24, 41, 22, 2.4);
    // back posts
    box(s, 3, 8, 3, 32, 'wood.2'); box(s, 42, broken ? 12 : 8, 3, broken ? 28 : 32, 'wood.2');
    // counter
    box(s, 2, 26, 44, 14, 'wood.3'); for (let x = 6; x < 44; x += 6) ln(s, x, 28, x, 39, 'wood.2');
    box(s, 1, 24, 46, 3, 'wood.4'); box(s, 1, 26, 46, 1, 'wood.2');
    if (broken) { box(s, 18, 30, 8, 7, 'wood.0'); box(s, 19, 31, 6, 5, 'ink.2'); }
    else {
      [[8, 'orange'], [15, 'red'], [22, 'leaf'], [29, 'straw'], [36, 'orange'], [41, 'red']].forEach(([x, r], i) => {
        ell(s, x, 22.5, 2.6, 2.2, r, { stroke: 1 }); if (i % 2) ell(s, x + 2.5, 22.8, 2.2, 1.9, r, { stroke: 1 }); });
      box(s, 5, 30, 10, 7, 'straw.2'); box(s, 6, 31, 8, 1, 'straw.4'); box(s, 33, 30, 10, 7, 'straw.2'); box(s, 34, 31, 8, 1, 'straw.4');
    }
    // awning
    const stripe = broken ? ['stone.3', 'white.2'] : ['red.3', 'white.4'];
    for (let x = 0; x < 48; x++) {
      const sag = broken ? Math.floor(Math.max(0, x - 30) / 5) : 0;
      const k = Math.floor(x / 6) % 2, bottom = 14 + sag + (Math.abs((x % 6) - 2.5) < 2 ? 1 : 0);
      for (let y = 4 + sag; y <= bottom; y++) {
        if (broken && ((x > 12 && x < 18 && y > 9) || (x > 24 && x < 27 && y > 11))) continue;
        set(s, x, y, y < 6 + sag ? stripe[k].replace(/\.\d/, '.4') : stripe[k]);
      }
      set(s, x, bottom, stripe[k].replace(/\.\d/, '.2'));
    }
    sil(s);
    return s;
  };

  const noticeBoard = () => { const s = spr(32, 32); shadow(s, 16, 29.5, 13, 2);
    box(s, 4, 6, 3, 23, 'wood.2'); box(s, 25, 6, 3, 23, 'wood.2');
    box(s, 2, 4, 28, 18, 'wood.3'); box(s, 2, 4, 28, 2, 'wood.4'); box(s, 2, 21, 28, 1, 'wood.1');
    box(s, 1, 2, 30, 3, 'red.3'); box(s, 1, 2, 30, 1, 'red.4');
    sil(s);
    [[5, 8, 7, 9], [14, 7, 6, 7], [22, 9, 6, 8], [14, 15, 7, 5]].forEach(([x, y, w, h], i) => {
      box(s, x, y, w, h, 'white.4'); box(s, x, y + h - 1, w, 1, 'white.2');
      for (let j = y + 2; j < y + h - 1; j += 2) ln(s, x + 1, j, x + w - 2 - (j % 3), j, 'ink.3');
      set(s, x + Math.floor(w / 2), y, ['red.3', 'denim.3', 'gold.3', 'leaf.3'][i]); });
    return s; };

  // ---------- bridge: planks running east-west, rails on both sides (2 tiles wide, 4 tall) ----------
  const bridge = broken => { const s = spr(32, 64);
    for (let y = 0; y < 64; y += 4) {
      if (broken && [16, 20, 28, 36, 40, 44].includes(y)) continue;
      const short = broken && (y === 24 || y === 32) ? 12 : 0;
      box(s, 3 + short, y, 26 - short, 3, (y / 4) % 2 ? 'wood.3' : 'wood.4'); box(s, 3 + short, y + 2, 26 - short, 1, 'wood.2');
    }
    for (const x of [0, 29]) {
      for (let y = 0; y < 64; y++) { if (broken && x === 29 && y > 18 && y < 46) continue; if (broken && x === 0 && y > 30 && y < 40) continue;
        set(s, x, y, 'wood.2'); set(s, x + 1, y, 'wood.3'); set(s, x + 2, y, 'wood.1'); }
      for (const y of [0, 20, 40, 60]) if (!(broken && x === 29 && y > 18 && y < 46)) box(s, x, y, 3, 4, 'wood.4');
    }
    return sil(s); };

  const forSale = () => { const s = spr(16, 16); shadow(s, 8, 14.6, 4, 1);
    box(s, 7, 8, 2, 7, 'wood.2'); box(s, 1, 1, 14, 9, 'wood.3'); box(s, 1, 1, 14, 1, 'wood.4');
    sil(s); box(s, 2, 2, 12, 7, 'white.4');
    ell(s, 8, 5.5, 2.6, 2.6, 'gold', { stroke: 1 }); set(s, 8, 4, 'gold.1'); set(s, 8, 5, 'gold.1'); set(s, 8, 6, 'gold.1');
    return s; };

  const bunting = () => { const s = spr(64, 16);
    const colors = ['red.3', 'gold.3', 'denim.3', 'leaf.3', 'pink.3', 'orange.3'];
    for (let x = 0; x < 64; x++) set(s, x, Math.round(2 + 4 * Math.sin(Math.PI * x / 63)), 'wood.1');
    for (let i = 0; i < 9; i++) { const x0 = 3 + i * 7, y0 = Math.round(3 + 4 * Math.sin(Math.PI * (x0 + 2) / 63));
      for (let j = 0; j < 6; j++) for (let k = j >> 1; k < 5 - (j >> 1); k++) set(s, x0 + k, y0 + j, colors[i % 6]); }
    return s; };

  const lamp = () => { const s = spr(16, 32); shadow(s, 8, 30, 4, 1.2);
    box(s, 7, 10, 2, 20, 'ink.3'); box(s, 5, 28, 6, 2, 'ink.2'); box(s, 4, 2, 8, 9, 'ink.2'); box(s, 5, 3, 6, 7, 'gold.4'); box(s, 5, 8, 6, 2, 'gold.3');
    box(s, 3, 1, 10, 2, 'ink.3'); return sil(s); };

  // ---------- new crops: strawberry and cabbage (seeds, sprout, growing, ready, item like the others) ----------
  const strawberryGrow = () => { const s = spr(16, 16);
    [[5, 10, 2.6], [11, 10, 2.6], [8, 8, 2.8], [8, 12, 2.4]].forEach(([x, y, r]) => ell(s, x, y, r, r * 0.8, 'leaf', { stroke: 1 }));
    sil(s); px(s, [[5, 8], [11, 8]], 'white.4'); px(s, [[5, 9], [11, 9]], 'gold.3'); return s; };
  const strawberryReady = () => { const s = spr(16, 16);
    [[4.5, 9, 3], [11.5, 9, 3], [8, 7, 3.2], [8, 11.5, 2.8]].forEach(([x, y, r]) => ell(s, x, y, r, r * 0.8, 'leaf', { stroke: 1 }));
    sil(s);
    [[4, 11], [11, 12], [7, 5], [12, 7], [8, 13]].forEach(([x, y]) => { px(s, [[x, y], [x + 1, y], [x, y + 1], [x + 1, y + 1], [x, y + 2]], 'red.3'); px(s, [[x, y]], 'red.4'); px(s, [[x + 1, y + 1]], 'gold.4'); });
    return s; };
  const strawberryItem = () => { const s = spr(16, 16);
    ell(s, 8, 9.5, 5, 4.2, 'red', {}); ell(s, 8, 12.5, 2.6, 1.8, 'red', { stroke: 0 });
    px(s, [[6, 4], [7, 4], [8, 3], [9, 4], [10, 4], [8, 4], [7, 5], [9, 5]], 'leaf.2');
    sil(s); px(s, [[6, 8], [9, 7], [11, 9], [7, 11], [10, 11], [8, 9]], 'gold.4'); px(s, [[5, 7]], 'red.4'); return s; };
  const cabbageGrow = () => { const s = spr(16, 16);
    [[5, 10, 2.8, 2], [11, 10, 2.8, 2], [8, 8.5, 2.6, 2.4]].forEach(([x, y, a, b]) => ell(s, x, y, a, b, 'grass', { stroke: 1 }));
    ell(s, 8, 11, 2.4, 2, 'leaf', { stroke: 1, min: 3 }); return sil(s); };
  const cabbageReady = () => { const s = spr(16, 16);
    [[3.5, 10, 3, 2.4], [12.5, 10, 3, 2.4], [8, 12.5, 4.5, 2]].forEach(([x, y, a, b]) => ell(s, x, y, a, b, 'grass', { stroke: 1 }));
    ell(s, 8, 8.5, 5, 4.6, 'leaf', { min: 2 }); ln(s, 8, 5, 8, 11, 'leaf.2'); ln(s, 6, 7, 7, 10, 'leaf.2'); ln(s, 10, 7, 9, 10, 'leaf.2');
    return sil(s); };
  const cabbageItem = () => { const s = spr(16, 16);
    ell(s, 8, 9, 6, 5.4, 'leaf', { min: 2 }); ell(s, 3.4, 10, 2, 3, 'grass', { stroke: 1 }); ell(s, 12.6, 10, 2, 3, 'grass', { stroke: 1 });
    ln(s, 8, 5, 8, 12, 'leaf.2'); ln(s, 5, 7, 6, 11, 'leaf.2'); ln(s, 11, 7, 10, 11, 'leaf.2'); px(s, [[6, 5], [5, 6]], 'leaf.4');
    return sil(s); };
  // radish: a quick crop, leafy tops with the pink root showing as it swells
  const radishGrow = () => { const s = spr(16, 16);
    [[6, 8, 2.2, 3], [10, 8, 2.2, 3], [8, 7, 2, 3.4]].forEach(([x, y, a, b]) => ell(s, x, y, a, b, 'leaf', { stroke: 1 }));
    ell(s, 8, 12, 2.2, 1.6, 'pink', { stroke: 1, min: 2 }); return sil(s); };
  const radishReady = () => { const s = spr(16, 16);
    [[5, 6, 2.4, 3.4], [11, 6, 2.4, 3.4], [8, 5, 2.2, 3.8]].forEach(([x, y, a, b]) => ell(s, x, y, a, b, 'leaf', { stroke: 1 }));
    ell(s, 8, 11.5, 3.6, 3, 'red', { min: 2 }); px(s, [[8, 15]], 'white.3'); sil(s); px(s, [[6, 10], [7, 10]], 'pink.4'); return s; };
  const radishItem = () => { const s = spr(16, 16);
    ell(s, 8, 10, 4.4, 4, 'red', { min: 2 }); px(s, [[8, 14], [8, 15]], 'white.3');
    [[6, 3], [7, 4], [8, 2], [8, 3], [8, 4], [9, 4], [10, 3], [8, 5]].forEach((p) => px(s, [p], 'leaf.3'));
    sil(s); px(s, [[6, 8], [7, 7]], 'pink.4'); return s; };
  const newCrops = [
    ['Strawberry', [A.items.seeds(), A.items.sprout(), strawberryGrow(), strawberryReady(), strawberryItem()]],
    ['Cabbage', [A.items.seeds(), A.items.sprout(), cabbageGrow(), cabbageReady(), cabbageItem()]],
    ['Radish', [A.items.seeds(), A.items.sprout(), radishGrow(), radishReady(), radishItem()]]];

  // ---------- animal goods ----------
  const egg = () => { const s = spr(16, 16); shadow(s, 8, 13.5, 4.5, 1.1); ell(s, 8, 9, 3.8, 4.6, 'white', { min: 2 }); px(s, [[6, 6], [6, 7]], 'white.4');
    return sil(s); };
  const milk = () => { const s = spr(16, 16); shadow(s, 8, 14.5, 4.5, 1.1);
    rr(s, 4, 6, 8, 9, 2, 'white', { min: 2 }); rr(s, 6, 2, 4, 5, 0, 'white', { min: 3 }); box(s, 5, 1, 6, 2, 'denim.3'); box(s, 5, 9, 6, 3, 'denim.3');
    set(s, 7, 10, 'white.4'); set(s, 8, 10, 'white.4'); px(s, [[5, 7], [5, 8]], 'white.4'); return sil(s); };
  const wool = () => { const s = spr(16, 16); shadow(s, 8, 14, 6, 1.2);
    ell(s, 8, 9.5, 6, 4.6, 'white', { min: 2 });
    [[4, 7], [8, 5.5], [12, 7], [5, 11], [10, 11.5]].forEach(([x, y]) => ell(s, x, y, 2.2, 2, 'white', { stroke: 1, min: 3 }));
    sil(s); [[5, 6], [8, 4], [11, 6]].forEach(([x, y]) => set(s, x, y, 'white.4')); [[7, 9], [10, 8], [6, 12]].forEach(([x, y]) => set(s, x, y, 'white.1'));
    return s; };
  const truffle = () => { const s = spr(16, 16); shadow(s, 8, 13.8, 5.5, 1.1);
    ell(s, 8, 9, 5, 4.4, 'soil', { min: 2 }); ell(s, 5, 7.5, 2, 1.8, 'soil', { stroke: 1, min: 2 }); ell(s, 11, 8, 2.2, 2, 'soil', { stroke: 1, min: 2 });
    sil(s); [[6, 9], [9, 7], [10, 11], [7, 11], [12, 9]].forEach(([x, y]) => set(s, x, y, 'soil.4')); [[8, 9], [5, 11]].forEach(([x, y]) => set(s, x, y, 'soil.1'));
    return s; };
  const goods = [['Egg', egg()], ['Milk', milk()], ['Wool', wool()], ['Truffle', truffle()]];

  // ---------- seed packets: paper packet with a coloured top and a picture of the crop ----------
  const packet = (ramp, dots) => { const s = spr(16, 16);
    rr(s, 3, 2, 10, 13, 1, 'straw', { stroke: 0, min: 3, max: 4 }); box(s, 3, 2, 10, 4, ramp + '.3'); box(s, 3, 5, 10, 1, ramp + '.2');
    sil(s); px(s, [[4, 3], [5, 3]], ramp + '.4');
    map(s, 5, 8, dots.rows, dots.legend); return s; };
  const packets = [
    ['carrot', packet('orange', { rows: ['...ab', '..aa.', '.aa..', 'aa...'], legend: { a: 'orange.3', b: 'leaf.3' } })],
    ['tomato', packet('red', { rows: ['.bbb.', 'aaaaa', 'aaaaa', '.aaa.'], legend: { a: 'red.3', b: 'leaf.3' } })],
    ['wheat', packet('straw', { rows: ['a.a.a', 'aaaaa', '.aaa.', '..b..'], legend: { a: 'straw.2', b: 'leaf.2' } })],
    ['pumpkin', packet('orange', { rows: ['..b..', 'aaaaa', 'aaaaa', '.aaa.'], legend: { a: 'orange.2', b: 'leaf.2' } })],
    ['strawberry', packet('pink', { rows: ['.bbb.', 'aaaaa', '.aca.', '..a..'], legend: { a: 'red.3', b: 'leaf.3', c: 'gold.4' } })],
    ['cabbage', packet('leaf', { rows: ['.aaa.', 'abbba', 'abbba', '.aaa.'], legend: { a: 'grass.2', b: 'leaf.3' } })],
    ['radish', packet('red', { rows: ['.b.b.', '..b..', '.aaa.', '.aaa.'], legend: { a: 'red.3', b: 'leaf.3' } })]];

  // ---------- upgraded tools: copper and gold heads ----------
  const recolor = (s, from, to) => { const o = spr(s.W, s.H); s.c.forEach((c, i) => { const k = R[from].indexOf(c); o.c[i] = k >= 0 ? R[to][k] : c; o.m[i] = s.m[i]; }); return o; };
  const tools = [A.items.hoe(), recolor(A.items.hoe(), 'stone', 'orange'), recolor(A.items.hoe(), 'stone', 'gold'),
    A.items.can(), recolor(A.items.can(), 'water', 'orange'), recolor(A.items.can(), 'water', 'gold')];

  // ---------- ui extras: hand, backpack, worker, star, clock ----------
  const hand = () => { const s = spr(16, 16); rr(s, 4, 6, 8, 8, 2, 'skin', { min: 2 });
    [4, 6, 8, 10].forEach((x, i) => rr(s, x, 2 + (i === 0 || i === 3 ? 2 : 0), 2, 6, 1, 'skin', { min: 2 })); rr(s, 11, 8, 3, 2, 1, 'skin', { min: 2 }); return sil(s); };
  const backpack = () => { const s = spr(16, 16); rr(s, 3, 4, 10, 11, 3, 'wood', { min: 2 }); rr(s, 5, 9, 6, 4, 1, 'wood', { stroke: 1, min: 3 });
    tube(s, [[5.5, 4.5], [8, 2], [10.5, 4.5]], 0.6, 'wood'); set(s, 8, 10, 'gold.3'); return sil(s); };
  const workerIcon = () => { const s = spr(16, 16); ell(s, 8, 9, 4.6, 4.6, 'skin', { min: 2 }); box(s, 3, 4, 10, 3, 'leaf.3'); box(s, 2, 6, 12, 1, 'leaf.2');
    set(s, 6, 9, 'ink.1'); set(s, 10, 9, 'ink.1'); set(s, 5, 11, 'pink.2'); set(s, 11, 11, 'pink.2'); return sil(s); };
  const starIcon = () => { const s = spr(16, 16);
    map(s, 1, 1, ['.......a......', '......aaa.....', '......aba.....', '.....aabaa....', 'aaaaaabbbaaaaa', '.aabbbbbbbbaa.', '..aabbbbbbaa..',
      '...aabbbbaa...', '...abbbbbba...', '..aabbaabbaa..', '..abba..abba..', '..aaa....aaa..'], { a: 'gold.0', b: 'gold.3' }); return s; };
  const ui = [['Hand', hand()], ['Backpack', backpack()], ['Worker', workerIcon()], ['Star', starIcon()]];

  // ---------- building sheet ----------
  const buildings = {
    farmhouse: building({ w: 4, h: 60, roof: 30, roofRamp: 'red', wall: 'wood', chimney: true }),
    seed_shop: building({ w: 4, h: 60, roof: 30, roofRamp: 'leaf', wall: 'dirt', icon: 'seed' }),
    mayor_hall: building({ w: 5, h: 68, roof: 34, roofRamp: 'denim', wall: 'stone', icon: 'star', flag: true }),
    bakery: building({ w: 4, h: 60, roof: 30, roofRamp: 'orange', wall: 'white', icon: 'bread', chimney: true }),
    blacksmith: building({ w: 4, h: 60, roof: 30, roofRamp: 'stone', wall: 'stone', icon: 'anvil', chimney: true, flowers: false }),
    inn: building({ w: 5, h: 68, roof: 34, roofRamp: 'berry', wall: 'wood', icon: 'mug', chimney: true }),
    inn_boarded: building({ w: 5, h: 68, roof: 34, roofRamp: 'berry', wall: 'wood', icon: 'mug', chimney: true, boarded: true }),
    barn: building({ w: 5, h: 68, roof: 32, roofRamp: 'stone', wall: 'red', door: 'barn', icon: 'cow', flowers: false }),
  };

  // ---------- villagers and workers: [head, colours] ----------
  const P = (hat, hair, shirt, pants, skin = 'skin', extra = {}) => ({
    y: R[hat][3], Y: R[hat][1], z: R[hat][4], h: R[hair][2], H: R[hair][1], s: R[skin][3], S: R[skin][1],
    w: R[shirt][3], W: R[shirt][1], b: R[pants][2], B: R[pants][1], ...extra });
  const DEEP = ['#3a1e14', '#6a3a22', '#8a4e2c', '#a8683c', '#c8884e'];
  const TAN = ['#3a2218', '#b0704c', '#c88660', '#dca07a', '#f0c4a0'];
  R.deep = DEEP; R.tan = TAN;
  const people = {
    mayor: ['tophat', P('ink', 'white', 'denim', 'ink', 'skin')],
    mira: ['bun', P('red', 'orange', 'leaf', 'wood', 'skin')],
    bram: ['hair', P('ink', 'ink', 'stone', 'wood', 'tan')],
    hollis: ['kerchief', P('white', 'gold', 'white', 'orange', 'skin')],
    juniper: ['cap', P('red', 'deep', 'red', 'denim', 'deep')],
    tobias: ['hair', P('ink', 'wood', 'berry', 'ink', 'skin')],
    worker_green: ['cap', P('leaf', 'wood', 'leaf', 'denim', 'skin')],
    worker_blue: ['cap', P('denim', 'gold', 'denim', 'wood', 'tan')],
    worker_orange: ['cap', P('orange', 'deep', 'orange', 'denim', 'deep')],
    worker_pink: ['kerchief', P('pink', 'ink', 'pink', 'denim', 'skin')],
    worker_purple: ['cap', P('berry', 'orange', 'berry', 'wood', 'skin')],
    worker_white: ['kerchief', P('white', 'wood', 'white', 'leaf', 'tan')],
  };
  return { buildings, stall, noticeBoard, bridge, forSale, bunting, lamp, newCrops, goods, packets, tools, ui, people };
};
