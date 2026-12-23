// Writes maps/farm_ground.txt and maps/farm_objects.txt: the pinwheel village (option D on the
// "Farm game map layouts" canvas). Four farm lots sit round a shared village square, each with its land
// running clockwise from it; the woods, the big pond, the quarry and the river are shared.
//   your lot: west of the square, land for sale to the north
//   the north, east and south lots: empty farmhouses, kept for friends in a shared village
//   the river runs along the south; the bridge (a village project) leads to Juniper's ranch and two more plots
// Plot rectangles, the bridge and the villagers' tiles live in scripts/data.gd and scripts/main.gd:
// keep them in step with this file. Run: node tools/make_map.js
const fs = require('fs');
const path = require('path');

const W = 80, H = 56;
const ground = Array.from({ length: H }, () => Array(W).fill('g'));
const objects = Array.from({ length: H }, () => Array(W).fill('.'));

const inMap = (x, y) => x >= 0 && y >= 0 && x < W && y < H;
function fill(x, y, w, h, t) {
  for (let j = y; j < y + h; j++) for (let i = x; i < x + w; i++) if (inMap(i, j)) ground[j][i] = t;
}
function put(ch, x, y) { if (inMap(x, y)) objects[y][x] = ch; }
const free = (x, y) => inMap(x, y) && ground[y][x] === 'g' && objects[y][x] === '.';
// a row of fence from x0 to x1, leaving gaps
function fenceRow(ch, x0, x1, y, gaps = []) { for (let x = x0; x <= x1; x++) if (!gaps.includes(x)) put(ch, x, y); }
function fenceCol(ch, x, y0, y1) { for (let y = y0; y <= y1; y++) put(ch, x, y); }
// a little seeded random, so the map comes out the same every run
let seed = 12345;
const rnd = () => { seed = (seed * 1103515245 + 12345) & 0x7fffffff; return (seed >> 8) / (0x7fffff + 1); };
// sprinkles things over free grass in a rectangle, about one tile in `every`
function scatter(x, y, w, h, kinds, every) {
  for (let j = y; j < y + h; j++) for (let i = x; i < x + w; i++)
    if (free(i, j) && rnd() < 1 / every) put(kinds[Math.floor(rnd() * kinds.length)], i, j);
}
// a pond: a rectangle of water with its corners rounded off
function pond(x, y, w, h) {
  fill(x, y, w, h, 'w');
  if (w > 3 && h > 2) for (const [i, j] of [[x, y], [x + w - 1, y], [x, y + h - 1], [x + w - 1, y + h - 1]]) ground[j][i] = 'g';
}

// ---------- the edges: a line of trees ----------
for (let x = 1; x < W; x += 3) { put('T', x, 0); put('T', x, H - 1); }

// ---------- the village square ----------
fill(30, 18, 20, 14, 'd');
fill(36, 11, 2, 7, 'd');   // north road, to the north lot
fill(42, 32, 2, 7, 'd');   // south road, to the south lot
fill(3, 27, 27, 2, 'd');   // west road, from your farm
fill(50, 25, 13, 2, 'd');  // east road, to the east lot
put('K', 31, 20); put('I', 38, 20); put('M', 44, 20);   // seed shop, inn, mayor's hall
put('X', 37, 25); put('N', 41, 25);                     // market stall, notice board
put('Q', 31, 29); put('A', 45, 29);                     // bakery, smithy
for (const [x, y] of [[35, 23], [44, 23], [36, 31], [39, 31], [29, 26], [50, 24]]) put('L', x, y);
put('o', 35, 28); put('o', 49, 21); put('b', 30, 18); put('b', 49, 18);

// ---------- your lot (west) ----------
fenceRow('f', 3, 14, 19);
fenceRow('f', 3, 14, 26, [9]);
fill(4, 20, 10, 6, 't');   // the home field's tilled soil
const startCrops = ['1111111111', '2222222222', '3333344444', '5555566666', '7777788888'];
startCrops.forEach((row, j) => [...row].forEach((ch, i) => put(ch, 4 + i, 20 + j)));
put('n', 14, 21); put('o', 15, 20);
put('H', 16, 23);          // your farmhouse; the door is the tile below its second column
put('P', 18, 27);
fill(20, 1, 1, 26, 'd');   // the lane north to the land for sale
fenceRow('F', 3, 13, 30, [8]);
fenceRow('F', 3, 13, 36);
put('c', 6, 32); put('c', 10, 34);   // your two chickens
pond(15, 31, 5, 3);        // your own pond, for the can and the rod
put('b', 19, 30); put('e', 14, 35); put('T', 1, 22); put('T', 1, 30); put('B', 1, 36);
// land for sale, north: Lane field, Hill field, Ridge field (rects in data.gd)
put('T', 1, 8); put('T', 1, 15); put('B', 1, 3);
for (const [x, y] of [[9, 8], [14, 3], [6, 14], [12, 9], [17, 14]]) put(x % 2 ? 'r' : 's', x, y);

// ---------- the woods (shared), north-west of the square ----------
scatter(22, 1, 8, 16, ['T', 'T', 'T', 'B', 'b', 'e', 's'], 3);

// ---------- the north lot: an empty farmhouse, its field, and its land to the east ----------
fenceRow('f', 31, 41, 2);
fenceRow('f', 31, 41, 7, [36]);
put('G', 34, 10);
pond(39, 9, 3, 2);
scatter(43, 2, 17, 10, ['T', 'b', 'r', 's', 'B'], 9);

// ---------- the big pond (shared), north-east ----------
pond(62, 3, 12, 7);
put('D', 65, 5); put('D', 70, 7);
scatter(60, 1, 19, 13, ['T', 'B', 'b', 'e'], 7);

// ---------- the east lot, and its land to the south ----------
put('G', 62, 24);
fenceRow('F', 66, 76, 16);
fenceRow('F', 66, 76, 22, [70]);
pond(60, 18, 3, 2);
scatter(60, 29, 17, 14, ['T', 'T', 'B', 'b', 's'], 8);
put('T', 78, 20); put('T', 78, 27); put('T', 78, 35); put('T', 78, 42);

// ---------- the south lot, and its land to the west ----------
put('G', 38, 36);
fill(38, 37, 4, 1, 'd');
fenceRow('f', 37, 47, 39, [42]);
fenceRow('f', 37, 47, 43);
pond(45, 35, 3, 2);
scatter(20, 33, 16, 11, ['T', 'b', 'r', 's', 'e'], 9);
scatter(50, 33, 9, 10, ['T', 'B', 'b'], 9);

// ---------- the quarry (shared), south-west ----------
fill(2, 38, 16, 6, 'd');
for (let j = 38; j < 44; j++) for (let i = 2; i < 18; i++) if ((i * 7 + j * 3) % 5 === 0 && rnd() < 0.7) put('r', i, j);
put('T', 1, 44); put('T', 19, 40);

// ---------- the river along the south, the bridge (see BRIDGE in main.gd), and the far bank ----------
fill(0, 45, W, 3, 'w');
put('D', 12, 46); put('D', 70, 46);
fill(57, 48, 2, 6, 'd');
fill(55, 53, 13, 1, 'd');
put('R', 60, 52);          // Juniper's barn, back from the water; she stands at (66, 53)
fenceRow('F', 68, 77, 48);
fenceRow('F', 68, 77, 54);
fenceCol('F', 68, 49, 53); fenceCol('F', 77, 49, 53);
objects[53][68] = '.';     // the paddock gate
put('C', 71, 50); put('S', 74, 51); put('p', 72, 53); put('c', 75, 49);
scatter(0, 48, 18, 7, ['T', 'B', 'b'], 6);
for (const [x, y] of [[26, 51], [31, 50], [44, 52], [49, 50]]) put(x % 2 ? 's' : 'r', x, y);
put('T', 38, 49); put('T', 55, 51); put('B', 79, 50);

// make sure nothing landed on a tile that has to stay walkable or in the water
for (let j = 0; j < H; j++) for (let i = 0; i < W; i++) {
  if (ground[j][i] === 'w' && objects[j][i] !== '.' && objects[j][i] !== 'D') objects[j][i] = '.';
}

const out = path.join(__dirname, '..', 'maps');
fs.writeFileSync(path.join(out, 'farm_ground.txt'), ground.map(r => r.join('')).join('\n') + '\n');
fs.writeFileSync(path.join(out, 'farm_objects.txt'), objects.map(r => r.join('')).join('\n') + '\n');
console.log(`wrote ${W} x ${H} maps to ${out}`);
