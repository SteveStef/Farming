// Farm upkeep and fishing art: rocks, stumps and brambles on wild land, weeds in the fields, the crow,
// the scarecrow, the fishing rod, the bobber and the fish. Uses the painter from art.js. Called by export.js.
module.exports = A => {
  const { spr, set, ell, rr, tube, px, ln, shadow, sil } = A;
  const box = (s, x, y, w, h, c) => { for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) set(s, x + i, y + j, c); };

  // ---------- wild land: 16 x 16, each with a ground shadow ----------
  const rock = () => { const s = spr(16, 16); shadow(s, 8, 13.5, 6, 1.8);
    ell(s, 8, 9.5, 6, 4.6, 'stone', {}); ell(s, 5, 8, 2.6, 2, 'stone', { stroke: 1, min: 3 }); sil(s);
    px(s, [[6, 6], [7, 6], [5, 7]], 'stone.4'); ln(s, 9, 8, 11, 11, 'stone.1'); return s; };
  const stump = () => { const s = spr(16, 16); shadow(s, 8, 14, 6, 1.8);
    rr(s, 3, 6, 10, 8, 2, 'wood', {}); ell(s, 8, 6.5, 5, 2.2, 'wood', { tone: 4 }); ell(s, 8, 6.5, 3, 1.2, 'wood', { tone: 3 });
    px(s, [[2, 13], [3, 13], [13, 13], [12, 13]], 'wood.2'); sil(s); set(s, 8, 6, 'wood.2'); return s; };
  // a bramble: a dark thorny tangle with berries, unlike the round bushes on the map
  const bramble = () => { const s = spr(16, 16); shadow(s, 8, 14, 6.5, 1.8);
    // arched canes behind the leaves
    [[[3, 11], [4, 4], [8, 3]], [[13, 11], [12, 4.5], [9.5, 3.5]]].forEach((pts) => tube(s, pts, 0.5, 'wood', { min: 1, max: 2 }));
    [[4.5, 10.5, 3.4, 2.8], [11.5, 10.5, 3.4, 2.8], [8, 8.8, 4, 3.2]].forEach(([x, y, a, b]) => ell(s, x, y, a, b, 'leaf', { min: 0, max: 2 }));
    sil(s);
    px(s, [[3, 5], [5, 3], [12, 5], [11, 3]], 'wood.3'); // thorns
    [[5, 10], [10, 11], [9, 7], [12, 9], [7, 12]].forEach(([x, y]) => { px(s, [[x, y], [x + 1, y], [x, y + 1]], 'berry.2'); px(s, [[x, y]], 'berry.4'); });
    return s; };
  // weeds grow in a corner of the tile, in front of the crop: a dandelion (yellow) or a thistle (purple)
  const weed = (v) => { const s = spr(16, 16); const x0 = v ? 10 : 1;
    const leaves = [[0, 15, -1.5, 11], [2, 15, 2.5, 10.5], [4, 15, 6, 11.5], [3, 15, 4.5, 12.5], [1, 15, 0.5, 12.5]];
    leaves.forEach(([x, y, x1, y1]) => tube(s, [[x0 + x, y], [x0 + x1, y1]], 1, 'grass', { min: 1, max: 3 }));
    ln(s, x0 + 2, 14, x0 + 2, 7, 'grass.1');
    sil(s);
    if (v) { ell(s, x0 + 2, 5.5, 1.8, 1.6, 'pink', { min: 1, max: 3 }); px(s, [[x0 + 1, 7], [x0 + 2, 7], [x0 + 3, 7]], 'grass.3'); px(s, [[x0 + 1, 5]], 'pink.4'); }
    else { ell(s, x0 + 2, 6, 2, 1.8, 'straw', { min: 3 }); px(s, [[x0 + 2, 6]], 'gold.2'); }
    sil(s);
    [[x0 - 1, 11], [x0 + 6, 11]].forEach(([x, y]) => set(s, x, y, 'leaf.4'));
    return s; };

  // ---------- the crow: standing, pecking, two wing beats ----------
  const crow = (pose) => { const s = spr(16, 16);
    const fly = pose >= 2, dy = fly ? -2 : 0;
    if (!fly) shadow(s, 8, 14, 4, 1.2);
    ell(s, 7, 10 + dy, 4, 2.8, 'ink', { min: 2 }); // body
    const head = pose === 1 ? [11, 11] : [11, 7 + dy];
    ell(s, head[0], head[1], 2.2, 2, 'ink', { min: 2 });
    tube(s, [[3.5, 9 + dy], [1.5, 7.5 + dy]], 1, 'ink', { min: 1 }); // tail
    if (fly) tube(s, pose === 2 ? [[6, 8 + dy], [3, 3]] : [[6, 10 + dy], [3, 14]], 1.4, 'ink', { min: 2 }); // wing
    else { px(s, [[6, 13], [6, 14], [8, 13], [8, 14]], 'gold.1'); }
    sil(s);
    px(s, [[head[0] + 2, head[1]], [head[0] + 3, head[1] + 1]], 'gold.3'); // beak
    set(s, head[0] + 1, head[1] - 1, 'white.4'); return s; };

  // ---------- the scarecrow: 16 x 24 ----------
  const scarecrow = () => { const s = spr(16, 24); shadow(s, 8, 22.5, 4, 1.2);
    box(s, 7, 9, 2, 14, 'wood.2'); box(s, 2, 11, 12, 2, 'wood.3');
    rr(s, 5, 10, 6, 7, 1, 'red', { min: 2 }); ln(s, 5, 13, 10, 13, 'red.1'); ln(s, 8, 10, 8, 16, 'red.4');
    px(s, [[2, 13], [1, 14], [13, 13], [14, 14], [3, 13]], 'straw.3');
    ell(s, 8, 6.5, 3.2, 3, 'dirt', { min: 3 }); px(s, [[7, 6], [9, 6]], 'ink.1'); ln(s, 7, 8, 9, 8, 'ink.2');
    rr(s, 3, 3, 10, 2, 0.5, 'straw', { min: 2 }); rr(s, 5, 0, 6, 4, 1, 'straw', { min: 2 });
    return sil(s); };

  // ---------- fishing: the rod icon, the bobber, the fish ----------
  const rodIcon = () => { const s = spr(16, 16);
    tube(s, [[3, 14], [13, 2.5]], 0.7, 'wood', { min: 2 }); ell(s, 4.5, 12, 1.6, 1.6, 'stone', { min: 2 }); sil(s);
    ln(s, 13, 3, 13, 11, 'white.3'); ell(s, 13, 12.5, 1.5, 1.5, 'red', { min: 3 }); set(s, 13, 13, 'white.4'); return s; };
  const bobber = () => { const s = spr(8, 8); ell(s, 4, 4, 2.6, 2.6, 'red', { min: 2 }); box(s, 2, 5, 5, 2, 'white.4'); sil(s); set(s, 3, 3, 'red.4'); return s; };
  // a fish facing right: body ramp, belly ramp, tail, optional stripe or spots, length
  const fish = (o) => { const s = spr(16, 16); const L = o.long || 5.5, H = o.tall || 3;
    ell(s, 8.5, 8.5, L, H, o.ramp, { min: 2 });
    tube(s, [[8.5 - L + 0.5, 8.5], [8.5 - L - 2, 6.2]], 1.1, o.ramp, { min: 2 }); tube(s, [[8.5 - L + 0.5, 8.5], [8.5 - L - 2, 10.8]], 1.1, o.ramp, { min: 2 });
    ell(s, 8.5, 6 - (H - 3), 2.2, 1, o.fin || o.ramp, { stroke: 1, min: 2 });
    if (o.belly) ell(s, 9, 10 + (H - 3) * 0.5, L * 0.6, 1, o.belly, { stroke: 1, min: 3, max: 4 });
    sil(s);
    if (o.stripe) ln(s, 5, 8, 12, 8, o.stripe);
    (o.spots || []).forEach(([x, y]) => set(s, x, y, o.spot || 'ink.2'));
    if (o.whiskers) px(s, [[14, 10], [15, 11], [14, 7]], 'ink.1');
    set(s, 8.5 + L - 2, 7.5, 'white.4'); set(s, 8.5 + L - 2, 8, 'ink.1'); return s; };
  const FISH = [
    ['minnow', fish({ ramp: 'stone', belly: 'white', long: 3.6, tall: 2 })],
    ['carp', fish({ ramp: 'gold', belly: 'straw', fin: 'orange', spots: [[7, 7], [9, 8], [6, 9]], spot: 'gold.1' })],
    ['sunfish', fish({ ramp: 'orange', belly: 'gold', tall: 3.8, long: 4.6, stripe: 'water.3', fin: 'water' })],
    ['catfish', fish({ ramp: 'dirt', belly: 'straw', long: 6, whiskers: true, spots: [[6, 7], [8, 7]], spot: 'dirt.1' })],
    ['trout', fish({ ramp: 'leaf', belly: 'white', stripe: 'pink.3', spots: [[6, 6], [9, 6], [11, 7], [7, 10]], spot: 'ink.2' })],
    ['salmon', fish({ ramp: 'red', belly: 'pink', long: 6, fin: 'stone' })],
    ['pike', fish({ ramp: 'grass', belly: 'straw', long: 6.5, tall: 2.4, spots: [[5, 8], [8, 7], [11, 8], [7, 9]], spot: 'straw.4' })],
    ['eel', (() => { const s = spr(16, 16); tube(s, [[1.5, 10], [5, 7], [9, 10], [13.5, 7]], 1.6, 'ink', { min: 2 }); sil(s);
      set(s, 13, 6, 'white.4'); px(s, [[4, 7], [8, 10]], 'water.2'); return s; })()],
  ];

  // a pickaxe with a chunky head, so its copper and gold versions read clearly
  const pickIcon = () => { const s = spr(16, 16); tube(s, [[3, 14], [9.5, 6]], 0.9, 'wood');
    tube(s, [[1.5, 8], [4.5, 4.5], [8.5, 3.2], [12, 4.5], [14.5, 8]], 1.25, 'stone', { min: 2 }); return sil(s); };
  // a shovel: wooden handle with a T grip, and a pointed steel blade at the bottom left
  const shovelIcon = () => { const s = spr(16, 16); tube(s, [[12.5, 3], [7, 9]], 0.9, 'wood');
    tube(s, [[10.8, 1.8], [14.2, 4.6]], 0.8, 'wood'); tube(s, [[6.8, 9.2], [3.6, 12.4]], 2.3, 'stone', { min: 2 }); return sil(s); };
  // the rock and stump match the ones already on the map (art.js props)
  const prop = (n) => A.props.find(([name]) => name === n)[1];
  const icon = (n) => A.tools.find(([name]) => name === n)[1];
  const recolor = (s, from, to) => { const o = spr(s.W, s.H); s.c.forEach((c, i) => { const k = A.R[from].indexOf(c); o.c[i] = k >= 0 ? A.R[to][k] : c; o.m[i] = s.m[i]; }); return o; };
  // the rod's tiers recolour its reel and float; axe and pickaxe heads go copper and gold
  const tiers = (make, from) => [make(), recolor(make(), from, 'orange'), recolor(make(), from, 'gold')];
  const rodTier = (t) => { const s = rodIcon(); if (!t) return s; const o = recolor(s, 'stone', t === 1 ? 'orange' : 'gold'); return o; };
  return { tiers, rodTier, rock: () => prop('Rock'), stump: () => prop('Stump'), bramble, weed, crow, scarecrow, rodIcon, bobber, FISH,
    axeIcon: () => icon('Axe'), pickIcon, shovelIcon };
};
