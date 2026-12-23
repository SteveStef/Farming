// Writes sprite sheets for every walk style, for the walking-options canvas.
// Usage: node tools/walk_preview.js <output folder>
const fs = require('fs');
const path = require('path');
const zlib = require('zlib');
const A = require('./art.js')();
const OUT = process.argv[2] || path.join(__dirname, '..', 'build', 'walks');
fs.mkdirSync(OUT, { recursive: true });

const CRC = new Int32Array(256).map((_, n) => { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; return c; });
const crc32 = buf => { let c = -1; for (const b of buf) c = CRC[(c ^ b) & 255] ^ (c >>> 8); return (c ^ -1) >>> 0; };
const chunk = (type, data) => { const len = Buffer.alloc(4); len.writeUInt32BE(data.length);
  const td = Buffer.concat([Buffer.from(type), data]); const crc = Buffer.alloc(4); crc.writeUInt32BE(crc32(td)); return Buffer.concat([len, td, crc]); };
const rgba = c => { if (!c) return [0, 0, 0, 0];
  if (c.startsWith('rgba')) { const [r, g, b, a] = c.slice(5, -1).split(',').map(Number); return [r, g, b, Math.round(a * 255)]; }
  return [parseInt(c.slice(1, 3), 16), parseInt(c.slice(3, 5), 16), parseInt(c.slice(5, 7), 16), 255]; };
const sheet = (cells, fw, fh, cols) => { const rows = Math.ceil(cells.length / cols), W = cols * fw, H = rows * fh, px = new Uint8Array(W * H * 4);
  cells.forEach((s, i) => { const ox = (i % cols) * fw, oy = Math.floor(i / cols) * fh;
    for (let y = 0; y < s.H; y++) for (let x = 0; x < s.W; x++) { const [r, g, b, a] = rgba(s.c[y * s.W + x]); if (!a) continue;
      const j = ((oy + y) * W + ox + x) * 4; px[j] = r; px[j + 1] = g; px[j + 2] = b; px[j + 3] = a; } });
  const raw = Buffer.alloc((W * 4 + 1) * H);
  for (let y = 0; y < H; y++) Buffer.from(px.buffer, y * W * 4, W * 4).copy(raw, y * (W * 4 + 1) + 1);
  const ihdr = Buffer.alloc(13); ihdr.writeUInt32BE(W, 0); ihdr.writeUInt32BE(H, 4); ihdr[8] = 8; ihdr[9] = 6;
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ihdr), chunk('IDAT', zlib.deflateSync(raw)), chunk('IEND', Buffer.alloc(0))]); };

const manifest = { farmer: {}, animals: {} };
for (const [name, st] of Object.entries(A.FARMER_STYLES)) {
  const n = st.down.length, cells = ['down', 'up', 'side'].flatMap(d => st[d].map(A.farmerFrame));
  fs.writeFileSync(path.join(OUT, `farmer_${name}.png`), sheet(cells, 16, 22, n));
  manifest.farmer[name] = { cols: n, ppp: st.ppp };
}
for (const [name, w] of Object.entries(A.ANIMAL_WALKS)) {
  const s = w.walk[0];
  for (const style of ['walk', 'nod']) fs.writeFileSync(path.join(OUT, `${name}_${style}.png`), sheet(w[style], s.W, s.H, w[style].length));
  manifest.animals[name] = { w: s.W, h: s.H, cols: w.walk.length, ppp: w.ppp };
}
fs.writeFileSync(path.join(OUT, 'manifest.json'), JSON.stringify(manifest, null, 1));
console.log(JSON.stringify(manifest));
