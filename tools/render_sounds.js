// Renders the sounds the game uses from tools/sound.js into assets/audio/*.ogg.
// Run from the project folder:  (cd tools && npm install) once, then  node tools/render_sounds.js
// Needs ffmpeg for the Ogg Vorbis encoding.
//
// Which sound of each kind is used is set in PICKS below (chosen on the "Farm game sounds" page).
// Music and ambience are rendered a little longer than their loop and the end is crossfaded into the
// start, so they loop without a seam.
const fs = require('fs');
const path = require('path');
const { execFileSync } = require('child_process');
const { OfflineAudioContext } = require('node-web-audio-api');
const FS = require('./sound.js');

const PICKS = {
  music: ['porch'],
  weather: { sunny: 0, cloudy: 1, rain: 0, storm: 0, snow: 0, fog: 0, windy: 0, night: 0 },
  style: 'soft',
};
const SR = 44100, OUT = path.join(__dirname, '..', 'assets', 'audio'), TMP = path.join(OUT, '.tmp.wav');
fs.mkdirSync(OUT, { recursive: true });

function wav(file, chans) {
  const n = chans[0].length, data = Buffer.alloc(n * chans.length * 2);
  for (let i = 0; i < n; i++) for (let c = 0; c < chans.length; c++) {
    const v = Math.max(-1, Math.min(1, chans[c][i])); data.writeInt16LE(Math.round(v * 32767), (i * chans.length + c) * 2);
  }
  const h = Buffer.alloc(44);
  h.write('RIFF', 0); h.writeUInt32LE(36 + data.length, 4); h.write('WAVE', 8); h.write('fmt ', 12);
  h.writeUInt32LE(16, 16); h.writeUInt16LE(1, 20); h.writeUInt16LE(chans.length, 22); h.writeUInt32LE(SR, 24);
  h.writeUInt32LE(SR * chans.length * 2, 28); h.writeUInt16LE(chans.length * 2, 32); h.writeUInt16LE(16, 34);
  h.write('data', 36); h.writeUInt32LE(data.length, 40);
  fs.writeFileSync(file, Buffer.concat([h, data]));
}
function ogg(name, chans, quality = 5) {
  wav(TMP, chans);
  execFileSync('ffmpeg', ['-y', '-loglevel', 'error', '-i', TMP, '-c:a', 'libvorbis', '-q:a', String(quality), path.join(OUT, name + '.ogg')]);
  fs.unlinkSync(TMP);
  const peak = Math.max(...chans.map((d) => d.reduce((m, x) => Math.max(m, Math.abs(x)), 0)));
  console.log(name.padEnd(16), (chans[0].length / SR).toFixed(2) + ' s', 'peak', peak.toFixed(2));
}
async function render(secs, fn) {
  const ctx = new OfflineAudioContext(2, Math.ceil(SR * secs), SR);
  const mix = FS.mixer(ctx);
  fn(ctx, mix);
  const b = await ctx.startRendering();
  return [b.getChannelData(0), b.getChannelData(1)].map((d) => Float32Array.from(d));
}
// keep `len` seconds starting at `from`, with what comes after mixed into the start (equal-power crossfade)
function seamless(chans, from, len, fade) {
  const s = Math.round(from * SR), n = Math.round(len * SR), f = Math.round(fade * SR);
  return chans.map((d) => {
    const o = new Float32Array(n);
    for (let i = 0; i < n; i++) o[i] = d[s + i];
    for (let i = 0; i < f; i++) { const t = i / f; o[i] = d[s + i] * Math.sin(t * Math.PI / 2) + d[s + n + i] * Math.cos(t * Math.PI / 2); }
    return o;
  });
}
// cut the silence off the end of a sound effect
function trim(chans, floor = 0.0015) {
  let end = chans[0].length - 1;
  while (end > 0 && chans.every((d) => Math.abs(d[end]) < floor)) end--;
  const n = Math.min(chans[0].length, end + Math.round(0.05 * SR));
  return chans.map((d) => { const o = d.slice(0, n); for (let i = 0; i < 200 && i < n; i++) o[n - 1 - i] *= i / 200; return o; });
}

(async () => {
  // ONLY=sfx renders just the effects (or a comma list of effect ids: ONLY=caw,chop)
  const only = process.env.ONLY ? process.env.ONLY.split(',') : null;
  if (!only) for (const id of PICKS.music) {
    const tr = FS.tracks[id], loop = (60 / tr.bpm) * tr.bpb * tr.loop, fade = 3;
    const ch = await render(loop + fade + 1, (ctx, mix) => { const m = FS.music(ctx, mix.music, id); m.startAt(0.5); m.schedule(loop + fade + 1); });
    // starts 0.5 s in, after the reverb has had a moment; the crossfade carries the last bar's tail into bar one
    ogg('music_' + id, seamless(ch, 0.5, loop, fade), 6);
  }
  if (!only) for (const [id, v] of Object.entries(PICKS.weather)) {
    const len = id === 'storm' ? 60 : 36, fade = 3;
    const ch = await render(len + fade + 3, (ctx, mix) => { const w = FS.weather(ctx, mix.weather, id, v); w.events(0, len + fade + 3); });
    ogg('amb_' + id, seamless(ch, 2, len, fade), 4);
  }
  for (const id of Object.keys(FS.sfx)) {
    if (only && only[0] !== 'sfx' && !only.includes(id)) continue;
    const secs = (FS.sfx[id].demo || 1) + 2;
    let ch = await render(secs, (ctx, mix) => FS.sfx[id].play(ctx, mix.sfx, 0.01, PICKS.style));
    if (id === 'step') ch = ch.map((d) => d.slice(0, Math.round(0.2 * SR))); // one footstep, not the four of the demo
    ogg('sfx_' + id, trim(ch), 5);
  }
})().catch((e) => { console.error(e); process.exit(1); });
