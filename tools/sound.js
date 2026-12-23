/* Farm game sounds. Every sound is made from scratch with the Web Audio API: no recordings.
 * The same code plays in the browser (tools/sounds-page) and renders to files offline for Godot.
 *
 *   const mix = FarmSound.mixer(ctx)                     buses: mix.music, mix.weather, mix.sfx
 *   const song = FarmSound.music(ctx, mix.music, "morning")  then song.schedule(untilTime), song.stop(t)
 *   const amb = FarmSound.weather(ctx, mix.weather, "rain", 0)  then amb.events(from, to), amb.stop(t)
 *   FarmSound.sfx.till.play(ctx, mix.sfx, t, "soft")      styles: soft, crisp, retro
 */
(function (root) {
  'use strict';

  // ---------- basics ----------

  const stores = new WeakMap();
  const store = (ctx) => { let s = stores.get(ctx); if (!s) { s = {}; stores.set(ctx, s); } return s; };
  const rand = Math.random;
  const pick = (a) => a[Math.floor(rand() * a.length)];
  const between = (a, b) => a + rand() * (b - a);
  const hz = (m) => 440 * 2 ** ((m - 69) / 12);

  function seeded(seed) {
    let s = (seed >>> 0) || 1;
    return () => { s ^= s << 13; s >>>= 0; s ^= s >>> 17; s ^= s << 5; s >>>= 0; return s / 4294967296; };
  }

  // looping noise, with the end crossfaded into the start so it never clicks
  function noiseBuffer(ctx, kind = 'white', secs = 4) {
    const st = store(ctx), key = 'noise-' + kind + secs;
    if (st[key]) return st[key];
    const n = Math.floor(ctx.sampleRate * secs), fade = Math.floor(ctx.sampleRate * 0.05);
    const raw = new Float32Array(n + fade), r = seeded(kind.length * 7919 + secs * 31);
    let b0 = 0, b1 = 0, b2 = 0, b3 = 0, b4 = 0, b5 = 0, b6 = 0, last = 0, held = 0;
    for (let i = 0; i < raw.length; i++) {
      const w = r() * 2 - 1;
      if (kind === 'pink') {
        b0 = 0.99886 * b0 + w * 0.0555179; b1 = 0.99332 * b1 + w * 0.0750759; b2 = 0.969 * b2 + w * 0.153852;
        b3 = 0.8665 * b3 + w * 0.3104856; b4 = 0.55 * b4 + w * 0.5329522; b5 = -0.7616 * b5 - w * 0.016898;
        raw[i] = (b0 + b1 + b2 + b3 + b4 + b5 + b6 + w * 0.5362) * 0.11; b6 = w * 0.115926;
      } else if (kind === 'brown') {
        last = (last + 0.02 * w) / 1.02; raw[i] = last * 3.5;
      } else if (kind === 'crush') { // 8-bit style: each value held for a few samples
        if (i % 6 === 0) held = Math.round(w * 4) / 4; raw[i] = held;
      } else raw[i] = w;
    }
    const b = ctx.createBuffer(1, n, ctx.sampleRate), d = b.getChannelData(0);
    for (let i = 0; i < n; i++) d[i] = i < fade ? raw[i] * (i / fade) + raw[n + i] * (1 - i / fade) : raw[i];
    st[key] = b;
    return b;
  }

  function panned(ctx, dest, p) {
    if (p == null || !ctx.createStereoPanner) return dest;
    const s = ctx.createStereoPanner(); s.pan.value = Math.max(-1, Math.min(1, p)); s.connect(dest);
    return s;
  }

  // attack, then fall away
  function hit(param, t, peak, a, d) {
    param.setValueAtTime(0.0001, t);
    param.exponentialRampToValueAtTime(Math.max(peak, 0.0002), t + a);
    param.exponentialRampToValueAtTime(0.0001, t + a + d);
  }

  // attack, hold, release
  function held(param, t, peak, a, hold, r) {
    param.setValueAtTime(0, t);
    param.linearRampToValueAtTime(peak, t + a);
    param.setValueAtTime(peak, t + a + hold);
    param.linearRampToValueAtTime(0, t + a + hold + r);
  }

  function pulseWave(ctx, duty) {
    const st = store(ctx), key = 'pulse' + duty;
    if (st[key]) return st[key];
    const n = 32, re = new Float32Array(n), im = new Float32Array(n);
    for (let k = 1; k < n; k++) {
      re[k] = (2 / (k * Math.PI)) * Math.sin(2 * Math.PI * k * duty);
      im[k] = (2 / (k * Math.PI)) * (1 - Math.cos(2 * Math.PI * k * duty));
    }
    return (st[key] = ctx.createPeriodicWave(re, im));
  }

  function setType(ctx, o, type) {
    if (type === 'pulse') o.setPeriodicWave(pulseWave(ctx, 0.25));
    else if (type === 'pulse12') o.setPeriodicWave(pulseWave(ctx, 0.125));
    else o.type = type || 'sine';
  }

  /* A single oscillator note.
   * {type, f, f2 (glide to), glide, gain, a, d, pan, lp (lowpass), vib, vibRate} */
  function tone(ctx, dest, t, o) {
    const a = o.a ?? 0.005, d = o.d ?? 0.2;
    const osc = ctx.createOscillator(); setType(ctx, osc, o.type);
    osc.frequency.setValueAtTime(o.f, t);
    if (o.f2) osc.frequency.exponentialRampToValueAtTime(o.f2, t + (o.glide ?? a + d));
    if (o.vib) {
      const l = ctx.createOscillator(), lg = ctx.createGain();
      l.frequency.value = o.vibRate || 6; lg.gain.value = o.vib; l.connect(lg); lg.connect(osc.frequency);
      l.start(t); l.stop(t + a + d + 0.05);
    }
    const g = ctx.createGain(); hit(g.gain, t, o.gain ?? 0.3, a, d);
    let out = g;
    if (o.lp) { const f = ctx.createBiquadFilter(); f.type = 'lowpass'; f.frequency.value = o.lp; g.connect(f); out = f; }
    osc.connect(g); out.connect(panned(ctx, dest, o.pan));
    osc.start(t); osc.stop(t + a + d + 0.05);
    return osc;
  }

  /* A burst of filtered noise.
   * {kind, filter, f, f2, q, gain, a, d, pan, rate} */
  function hiss(ctx, dest, t, o) {
    const a = o.a ?? 0.005, d = o.d ?? 0.2;
    const s = ctx.createBufferSource(); s.buffer = noiseBuffer(ctx, o.kind || 'white'); s.loop = true;
    s.playbackRate.value = o.rate || 1;
    const f = ctx.createBiquadFilter(); f.type = o.filter || 'bandpass'; f.Q.value = o.q ?? 1;
    f.frequency.setValueAtTime(o.f || 1000, t);
    if (o.f2) f.frequency.exponentialRampToValueAtTime(o.f2, t + a + d);
    const g = ctx.createGain(); hit(g.gain, t, o.gain ?? 0.2, a, d);
    s.connect(f); f.connect(g); g.connect(panned(ctx, dest, o.pan));
    s.start(t, rand() * 3); s.stop(t + a + d + 0.05);
  }

  // a bell or glass ping: a few inharmonic sine partials
  function bell(ctx, dest, t, f, gain, d = 1.2, pan) {
    const out = panned(ctx, dest, pan);
    [[1, 1, 1], [2.76, 0.35, 0.45], [5.4, 0.15, 0.25], [8.9, 0.06, 0.12]].forEach(([m, g, dm]) =>
      tone(ctx, out, t, { f: f * m, gain: gain * g, a: 0.002, d: d * dm }));
  }

  function musicBoxNote(ctx, dest, t, m, v = 1, pan) {
    const f = hz(m), out = panned(ctx, dest, pan);
    tone(ctx, out, t, { f, gain: 0.22 * v, a: 0.002, d: 1.8 });
    tone(ctx, out, t, { f: f * 2, gain: 0.05 * v, a: 0.002, d: 0.7 });
    tone(ctx, out, t, { f: f * 4.02, gain: 0.04 * v, a: 0.001, d: 0.25 });
    tone(ctx, out, t, { f: f * 6.9, gain: 0.012 * v, a: 0.001, d: 0.1 });
  }

  // plucked string (Karplus-Strong), worked out once per pitch
  function pluckBuffer(ctx, m, bright) {
    const st = store(ctx), key = 'pluck' + m + bright;
    if (st[key]) return st[key];
    const sr = ctx.sampleRate, n = Math.floor(sr * 2.6), p = Math.max(2, Math.round(sr / hz(m)));
    const b = ctx.createBuffer(1, n, sr), d = b.getChannelData(0), r = seeded(m * 101 + 7);
    let lp = 0;
    for (let i = 0; i < p; i++) { lp += ((r() * 2 - 1) - lp) * bright; d[i] = lp; }
    const decay = 0.996 + Math.min(0.0035, m * 0.00003);
    for (let i = p; i < n; i++) d[i] = decay * 0.5 * (d[i - p] + d[i - p - 1 >= 0 ? i - p - 1 : i - p]);
    let peak = 0;
    for (let i = 0; i < n; i++) peak = Math.max(peak, Math.abs(d[i]));
    for (let i = 0; i < n; i++) d[i] /= peak || 1;
    return (st[key] = b);
  }

  function pluck(ctx, dest, t, m, v = 1, o = {}) {
    const s = ctx.createBufferSource(); s.buffer = pluckBuffer(ctx, m, o.bright ?? 0.5);
    const g = ctx.createGain(); g.gain.value = 0.32 * v;
    const f = ctx.createBiquadFilter(); f.type = 'lowpass'; f.frequency.value = o.lp || 3200;
    s.connect(f); f.connect(g); g.connect(panned(ctx, dest, o.pan));
    s.start(t); s.stop(t + (o.len || 2.5));
    if (o.len) { g.gain.setValueAtTime(0.32 * v, t + o.len - 0.08); g.gain.linearRampToValueAtTime(0, t + o.len); }
  }

  // a soft electric piano (two-operator FM)
  function epiano(ctx, dest, t, m, v = 1, len = 2, pan) {
    const f = hz(m), car = ctx.createOscillator(), mod = ctx.createOscillator(), mg = ctx.createGain(), g = ctx.createGain();
    car.frequency.value = f; mod.frequency.value = f;
    mg.gain.setValueAtTime(f * 1.6 * v, t); mg.gain.exponentialRampToValueAtTime(f * 0.15, t + 0.6);
    mod.connect(mg); mg.connect(car.frequency);
    g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(0.13 * v, t + 0.006);
    len = Math.max(len, 0.55);
    g.gain.exponentialRampToValueAtTime(0.05 * v, t + 0.5); g.gain.setValueAtTime(0.05 * v, t + len); g.gain.setTargetAtTime(0, t + len, 0.25);
    car.connect(g); g.connect(panned(ctx, dest, pan));
    const end = t + len + 1.5; car.start(t); mod.start(t); car.stop(end); mod.stop(end);
  }

  function pad(ctx, dest, t, notes, len, o = {}) {
    const g = ctx.createGain(), f = ctx.createBiquadFilter();
    f.type = 'lowpass'; f.frequency.value = o.lp || 900; f.Q.value = 0.3;
    held(g.gain, t, o.gain || 0.035, o.a || 1.2, Math.max(0, len - (o.a || 1.2)), o.r || 1.6);
    g.connect(f); f.connect(dest);
    const end = t + len + (o.r || 1.6) + 0.1;
    notes.forEach((m) => [-7, 7].forEach((c) => {
      const osc = ctx.createOscillator(); osc.type = o.type || 'sawtooth'; osc.frequency.value = hz(m); osc.detune.value = c;
      osc.connect(g); osc.start(t); osc.stop(end);
    }));
  }

  function flute(ctx, dest, t, m, len, v = 1) {
    const f = hz(m), g = ctx.createGain(), osc = ctx.createOscillator(), o2 = ctx.createOscillator(), o2g = ctx.createGain();
    osc.frequency.value = f; o2.type = 'triangle'; o2.frequency.value = f * 2; o2g.gain.value = 0.12;
    const l = ctx.createOscillator(), lg = ctx.createGain(); l.frequency.value = 5; lg.gain.setValueAtTime(0, t);
    lg.gain.linearRampToValueAtTime(f * 0.006, t + Math.min(0.5, len)); l.connect(lg); lg.connect(osc.frequency);
    held(g.gain, t, 0.09 * v, 0.07, Math.max(0.02, len - 0.12), 0.18);
    osc.connect(g); o2.connect(o2g); o2g.connect(g); g.connect(dest);
    const end = t + len + 0.3;
    [osc, o2, l].forEach((x) => { x.start(t); x.stop(end); });
    hiss(ctx, dest, t, { kind: 'pink', f: f * 2, q: 2, gain: 0.012 * v, a: 0.05, d: Math.min(len, 0.4) });
  }

  function chip(ctx, dest, t, m, len, o = {}) {
    const g = ctx.createGain(), osc = ctx.createOscillator(), f = ctx.createBiquadFilter();
    setType(ctx, osc, o.type || 'triangle'); osc.frequency.value = hz(m);
    f.type = 'lowpass'; f.frequency.value = o.lp || 2600;
    held(g.gain, t, o.gain || 0.08, 0.004, Math.max(0.01, len - 0.06), 0.05);
    osc.connect(f); f.connect(g); g.connect(panned(ctx, dest, o.pan));
    osc.start(t); osc.stop(t + len + 0.1);
  }

  function softKick(ctx, dest, t, v = 1) { tone(ctx, dest, t, { f: 120, f2: 42, glide: 0.12, gain: 0.32 * v, a: 0.003, d: 0.28 }); }
  function brush(ctx, dest, t, v = 1) { hiss(ctx, dest, t, { f: 7000, q: 0.7, gain: 0.03 * v, a: 0.004, d: 0.07, pan: 0.3 }); }

  // a reverb tail made of decaying stereo noise
  function impulse(ctx, secs) {
    const n = Math.floor(ctx.sampleRate * secs), b = ctx.createBuffer(2, n, ctx.sampleRate), r = seeded(99);
    for (let c = 0; c < 2; c++) {
      const d = b.getChannelData(c); let lp = 0;
      for (let i = 0; i < n; i++) { lp += ((r() * 2 - 1) - lp) * 0.35; d[i] = lp * (1 - i / n) ** 2.6; }
    }
    return b;
  }

  // ---------- mixer ----------

  function mixer(ctx, out) {
    out = out || ctx.destination;
    const comp = ctx.createDynamicsCompressor();
    comp.threshold.value = -16; comp.knee.value = 12; comp.ratio.value = 3; comp.attack.value = 0.01; comp.release.value = 0.25;
    const master = ctx.createGain(); master.gain.value = 0.9; master.connect(comp); comp.connect(out);
    const verb = ctx.createConvolver(); verb.buffer = impulse(ctx, 2.6); verb.connect(master);
    const bus = (level, send) => {
      const g = ctx.createGain(); g.gain.value = level; g.connect(master);
      const s = ctx.createGain(); s.gain.value = send; g.connect(s); s.connect(verb);
      return g;
    };
    return { master, music: bus(0.8, 0.38), weather: bus(0.85, 0.06), sfx: bus(0.9, 0.14) };
  }

  // ---------- music ----------

  // chord: bass note plus the pitch classes that sound good over it
  const ch = (bass, pcs) => ({ bass, pcs });

  function inScale(scale, lo, hi) {
    const out = [];
    for (let m = lo - 12; m <= hi + 12; m++) if (scale.includes(((m % 12) + 12) % 12)) out.push(m);
    return out;
  }

  // a singable melody: chord tones on the downbeats, steps in the scale between, home at the end
  function melody(seed, chords, scale, bars, bpb, lo, hi, sparse = 0) {
    const r = seeded(seed), out = [], notes = inScale(scale, lo, hi);
    const pats = bpb === 3
      ? [[[0, 2], [2, 1]], [[0, 1], [1, 1], [2, 1]], [[0, 3]], [[0, 1.5], [1.5, 0.5], [2, 1]], [[0, 2], [2, 0.5], [2.5, 0.5]]]
      : [[[0, 2], [2, 2]], [[0, 1], [1, 1], [2, 2]], [[0, 3], [3, 1]], [[0, 1.5], [1.5, 0.5], [2, 1], [3, 1]],
        [[0, 2], [2, 1], [3, 1]], [[0, 1], [1, 0.5], [1.5, 0.5], [2, 2]]];
    let prev = Math.round((lo + hi) / 2);
    for (let b = 0; b < bars; b++) {
      const c = chords[b % chords.length], last = b === bars - 1;
      const pat = last ? [[0, bpb]] : pats[Math.floor(r() * pats.length)];
      pat.forEach(([beat, len], i) => {
        let m;
        if (i === 0) {
          const pcs = last ? [scale[0]] : c.pcs;
          const opts = notes.filter((x) => x >= lo && x <= hi && pcs.includes(((x % 12) + 12) % 12))
            .sort((x, y) => Math.abs(x - prev) - Math.abs(y - prev));
          m = opts[r() < 0.7 || opts.length < 2 ? 0 : 1];
        } else {
          let at = notes.indexOf(notes.reduce((x, y) => (Math.abs(y - prev) < Math.abs(x - prev) ? y : x)));
          let step = [-2, -1, -1, 1, 1, 2][Math.floor(r() * 6)];
          if (notes[at + step] > hi || notes[at + step] < lo) step = -step;
          m = notes[at + step];
        }
        if (!last && i === pat.length - 1 && pat.length > 1 && r() < sparse) return; // breathe
        out.push({ bar: b, beat, len, m }); prev = m;
      });
    }
    return out;
  }

  const TRACKS = {
    morning: {
      name: 'Morning dew', bpm: 70, bpb: 4, loop: 24,
      chords: [ch(48, [0, 4, 7, 11]), ch(45, [9, 0, 4, 7]), ch(41, [5, 9, 0, 4]), ch(43, [7, 11, 2, 4])],
      scale: [0, 2, 4, 7, 9],
      setup() { this.tune = melody(11, this.chords, this.scale, 8, 4, 74, 88).concat(melody(23, this.chords, this.scale, 8, 4, 72, 86).map((n) => ({ ...n, bar: n.bar + 8 }))); },
      bar(ctx, out, t, i, spb) {
        const c = this.chords[i % 4], up = c.pcs.map((p) => 60 + p).sort((a, b) => a - b);
        pad(ctx, out, t, [c.bass + 12, ...up.slice(0, 3)], spb * 4, { type: 'triangle', gain: 0.045, lp: 1200, a: 1.5 });
        tone(ctx, out, t, { f: hz(c.bass), gain: 0.12, a: 0.02, d: spb * 3.5 });
        const arp = [c.bass + 12, up[0], up[1], up[2], up[1] + 12, up[2], up[1], up[0]];
        arp.forEach((m, k) => pluck(ctx, out, t + k * spb / 2, m, 0.45 - (k % 2) * 0.12, { bright: 0.35, pan: (k % 4) / 4 - 0.4 }));
        const sec = i % this.loop;
        if (sec >= 4 && sec < 20) this.tune.filter((n) => n.bar === sec - 4).forEach((n) => musicBoxNote(ctx, out, t + n.beat * spb, n.m, 0.9, 0.15));
        if (sec >= 20) musicBoxNote(ctx, out, t + spb * 2, 84 + this.scale[(sec * 3) % 5], 0.5, -0.2);
      },
    },
    meadow: {
      name: 'Meadow walk', bpm: 100, bpb: 3, loop: 24,
      chords: [ch(43, [7, 11, 2]), ch(38, [2, 6, 9]), ch(40, [4, 7, 11, 2]), ch(36, [0, 4, 7, 11]),
        ch(43, [7, 11, 2]), ch(38, [2, 6, 9]), ch(36, [0, 4, 7]), ch(38, [2, 6, 9, 0])],
      scale: [7, 9, 11, 2, 4],
      setup() { this.tune = melody(5, this.chords, [7, 9, 11, 0, 2, 4, 6], 16, 3, 67, 83, 0.25); },
      bar(ctx, out, t, i, spb) {
        const c = this.chords[i % 8], up = c.pcs.map((p) => 55 + ((p - 7 + 12) % 12)).sort((a, b) => a - b);
        pluck(ctx, out, t, c.bass, 0.8, { bright: 0.4, lp: 1800, pan: -0.2 });
        [1, 2].forEach((beat) => up.slice(0, 3).forEach((m, k) =>
          pluck(ctx, out, t + beat * spb + k * 0.018, m + 12, 0.32, { bright: 0.55, pan: 0.25 })));
        const sec = i % this.loop;
        if (sec >= 4 && sec < 20) this.tune.filter((n) => n.bar === sec - 4).forEach((n) => flute(ctx, out, t + n.beat * spb, n.m, n.len * spb * 0.95, 0.9));
      },
    },
    porch: {
      name: 'Porch lights', bpm: 66, bpb: 4, loop: 16,
      chords: [ch(38, [2, 6, 9, 1, 4]), ch(35, [11, 2, 6, 9]), ch(43, [7, 11, 2, 6]), ch(45, [9, 2, 4, 7])],
      scale: [2, 4, 6, 9, 11],
      setup() { this.tune = melody(77, this.chords, this.scale, 8, 4, 69, 83, 0.6); },
      bar(ctx, out, t, i, spb) {
        const c = this.chords[i % 4], up = c.pcs.slice(1).map((p) => 57 + ((p - 9 + 12) % 12)).sort((a, b) => a - b);
        const sw = spb * 0.62; // swung eighths
        up.forEach((m, k) => epiano(ctx, out, t + k * 0.012, m, 0.8, spb * 1.4, -0.15));
        up.slice(0, 3).forEach((m, k) => epiano(ctx, out, t + spb * 2 + sw * 0 + spb * 0.5 + k * 0.012, m, 0.55, spb, 0.15));
        tone(ctx, out, t, { f: hz(c.bass), gain: 0.2, a: 0.01, d: spb * 2.2, lp: 400 });
        tone(ctx, out, t + spb * 2.5, { f: hz(c.bass + 7), gain: 0.13, a: 0.01, d: spb * 1.2, lp: 400 });
        softKick(ctx, out, t, 0.7); softKick(ctx, out, t + spb * 2.5, 0.45);
        for (let b = 0; b < 4; b++) { brush(ctx, out, t + b * spb, 0.8); brush(ctx, out, t + b * spb + sw, 0.5); }
        const sec = i % this.loop;
        if (sec >= 4 && sec < 12) this.tune.filter((n) => n.bar === sec - 4).forEach((n) => musicBoxNote(ctx, out, t + n.beat * spb, n.m, 0.55, 0.25));
      },
    },
    pixel: {
      name: 'Pixel lullaby', bpm: 84, bpb: 4, loop: 24,
      chords: [ch(41, [5, 9, 0]), ch(38, [2, 5, 9]), ch(46, [10, 2, 5]), ch(48, [0, 4, 7])],
      scale: [5, 7, 9, 0, 2],
      setup() { this.tune = melody(42, this.chords, [5, 7, 9, 10, 0, 2, 4], 16, 4, 72, 86, 0.2); },
      bar(ctx, out, t, i, spb) {
        const c = this.chords[i % 4], up = c.pcs.map((p) => 65 + ((p - 5 + 12) % 12)).sort((a, b) => a - b);
        for (let k = 0; k < 8; k++) chip(ctx, out, t + k * spb / 2, k % 2 ? c.bass + 7 + 12 : c.bass + 12, spb * 0.45, { gain: 0.11 });
        const arp = [up[0], up[1], up[2], up[1] + 12, up[2], up[1]];
        for (let k = 0; k < 8; k++) chip(ctx, out, t + k * spb / 2, arp[k % 6], spb * 0.3, { type: 'pulse12', gain: 0.022, lp: 1800, pan: 0.3 });
        const sec = i % this.loop;
        if (sec >= 4 && sec < 20) this.tune.filter((n) => n.bar === sec - 4).forEach((n) => chip(ctx, out, t + n.beat * spb, n.m, n.len * spb * 0.85, { type: 'pulse', gain: 0.045, lp: 2400, pan: -0.1 }));
      },
    },
  };

  function music(ctx, dest, id) {
    const tr = Object.create(TRACKS[id]); tr.setup();
    const out = ctx.createGain(); out.gain.value = 1; out.connect(dest);
    const spb = 60 / tr.bpm;
    let next = ctx.currentTime + 0.08, bar = 0, stopped = false;
    return {
      name: tr.name, barSecs: spb * tr.bpb, loopSecs: spb * tr.bpb * tr.loop,
      schedule(until) { while (!stopped && next < until) { tr.bar(ctx, out, next, bar, spb); next += spb * tr.bpb; bar++; } },
      startAt(t) { next = t; },
      stop(when = ctx.currentTime) {
        stopped = true; out.gain.setTargetAtTime(0, when, 0.35);
        if (typeof setTimeout === 'function') setTimeout(() => out.disconnect(), Math.max(0, (when - ctx.currentTime + 3) * 1000));
      },
    };
  }

  // ---------- weather and ambience ----------

  function bed(ctx, dest, kind, type, f, q, gain) {
    const s = ctx.createBufferSource(); s.buffer = noiseBuffer(ctx, kind, 6); s.loop = true;
    const fl = ctx.createBiquadFilter(); fl.type = type; fl.frequency.value = f; fl.Q.value = q;
    const g = ctx.createGain(); g.gain.value = gain;
    s.connect(fl); fl.connect(g); g.connect(dest); s.start(ctx.currentTime, rand() * 5);
    return { s, f: fl, g, gain, freq: f };
  }

  function drop(ctx, dest, t, o = {}) {
    const f = between(o.lo || 2200, o.hi || 5200);
    tone(ctx, dest, t, { f, f2: f * 0.55, glide: 0.02, gain: between(0.006, o.g || 0.025), a: 0.001, d: 0.025, pan: between(-0.9, 0.9) });
  }

  function tap(ctx, dest, t, g = 0.05) {
    hiss(ctx, dest, t, { f: between(700, 1900), q: 4, gain: between(0.01, g), a: 0.001, d: 0.03, pan: between(-0.8, 0.8) });
  }

  function thunder(ctx, dest, t, close) {
    const far = !close;
    if (close) hiss(ctx, dest, t, { filter: 'highpass', f: 1200, gain: 0.22, a: 0.004, d: 0.35 });
    const n = close ? 4 : 3;
    for (let k = 0; k < n; k++) {
      const at = t + (far ? 0.4 : 0.05) + k * between(0.35, 0.9);
      hiss(ctx, dest, at, { kind: 'brown', filter: 'lowpass', f: far ? 260 : 520, f2: 60, q: 0.5, gain: (far ? 0.35 : 0.6) / (k + 1) ** 0.5, a: far ? 0.5 : 0.08, d: between(2.5, 4.5), rate: 0.6 });
    }
  }

  function bird(ctx, dest, t) {
    const kind = Math.floor(rand() * 4), p = between(-0.8, 0.8), g = between(0.025, 0.06);
    if (kind === 0) { // tweet tweet
      const n = 2 + Math.floor(rand() * 3), f = between(3600, 4600);
      for (let k = 0; k < n; k++) tone(ctx, dest, t + k * 0.14, { f, f2: f * 0.62, glide: 0.07, gain: g, a: 0.005, d: 0.08, pan: p });
    } else if (kind === 1) { // trill
      const f = between(2800, 3600);
      for (let k = 0; k < 9; k++) tone(ctx, dest, t + k * 0.045, { f: f * (1 + (k % 2) * 0.06), gain: g * 0.7, a: 0.003, d: 0.025, pan: p });
    } else if (kind === 2) { // warble
      tone(ctx, dest, t, { f: between(2600, 3400), gain: g, a: 0.03, d: 0.35, vib: 500, vibRate: 13, pan: p });
    } else { // whistle up and down
      const f = between(2000, 2600);
      tone(ctx, dest, t, { f, f2: f * 1.5, glide: 0.12, gain: g, a: 0.02, d: 0.12, pan: p });
      tone(ctx, dest, t + 0.16, { f: f * 1.45, f2: f * 1.1, glide: 0.16, gain: g * 0.9, a: 0.01, d: 0.16, pan: p });
    }
  }

  function chirp(ctx, dest, t, f, p) {
    for (let k = 0; k < 3; k++) tone(ctx, dest, t + k * 0.042, { f, gain: 0.03, a: 0.003, d: 0.022, pan: p });
  }

  function owl(ctx, dest, t) {
    [[0, 0.32], [0.55, 0.16], [0.78, 0.42]].forEach(([at, len]) =>
      tone(ctx, dest, t + at, { f: 390, f2: 345, glide: len, gain: 0.07, a: 0.05, d: len, lp: 900, pan: -0.5 }));
  }

  function crow(ctx, dest, t) {
    const n = 2 + Math.floor(rand() * 2);
    for (let k = 0; k < n; k++) {
      const at = t + k * 0.42;
      tone(ctx, dest, at, { type: 'sawtooth', f: 720, f2: 560, glide: 0.25, gain: 0.025, a: 0.02, d: 0.25, lp: 1600, pan: 0.6 });
      hiss(ctx, dest, at, { f: 1400, q: 2, gain: 0.02, a: 0.02, d: 0.22, pan: 0.6 });
    }
  }

  function chime(ctx, dest, t) {
    const notes = [84, 86, 88, 91, 93, 96], n = 2 + Math.floor(rand() * 4);
    for (let k = 0; k < n; k++) bell(ctx, dest, t + k * between(0.12, 0.4), hz(pick(notes)), 0.025, 2.6, between(-0.5, 0.5));
  }

  function dripSound(ctx, dest, t, g = 0.05) {
    const f = between(800, 1500);
    tone(ctx, dest, t, { f, f2: f * 2.2, glide: 0.03, gain: g, a: 0.002, d: 0.06, pan: between(-0.7, 0.7) });
  }

  function bubble(ctx, dest, t, g = 0.02) {
    const f = between(500, 1500);
    tone(ctx, dest, t, { f, f2: f * 1.7, glide: 0.03, gain: g, a: 0.002, d: 0.035, pan: between(-0.6, 0.6) });
  }

  // per weather: the steady bed of noise, and things that happen now and then
  const WEATHER = {
    sunny: {
      name: 'Sunny', variants: ['Birdsong', 'Birds and a brook'],
      beds: (v) => [['pink', 'bandpass', 520, 0.5, 0.12]].concat(v ? [['pink', 'bandpass', 2400, 0.35, 0.1]] : []),
      events(ctx, out, t0, t1, v) {
        for (let t = t0 + between(0, 1.5); t < t1; t += between(0.9, 3.2)) bird(ctx, out, t);
        if (v) for (let t = t0; t < t1; t += between(0.03, 0.09)) bubble(ctx, out, t, 0.018);
      },
    },
    cloudy: {
      name: 'Cloudy', variants: ['Soft breeze', 'Breeze and rustling leaves'],
      beds: () => [['pink', 'bandpass', 450, 0.6, 0.3]], gusty: 0.4,
      events(ctx, out, t0, t1, v) {
        for (let t = t0 + between(2, 6); t < t1; t += between(6, 14)) bird(ctx, out, t);
        if (v) for (let t = t0 + between(0, 2); t < t1; t += between(1.2, 3.5))
          hiss(ctx, out, t, { kind: 'pink', filter: 'highpass', f: 2600, gain: between(0.03, 0.07), a: between(0.15, 0.4), d: between(0.4, 0.9), pan: between(-0.8, 0.8) });
      },
    },
    rain: {
      name: 'Rain', variants: ['On the leaves', 'On the roof'],
      beds: (v) => v ? [['brown', 'lowpass', 900, 0.5, 0.22], ['pink', 'bandpass', 1600, 0.4, 0.06]]
        : [['pink', 'bandpass', 3200, 0.45, 0.4], ['pink', 'highpass', 7000, 0.5, 0.1]],
      events(ctx, out, t0, t1, v) {
        for (let t = t0; t < t1; t += between(0.01, v ? 0.05 : 0.035)) v ? tap(ctx, out, t, 0.04) : drop(ctx, out, t);
        if (v) for (let t = t0 + between(0, 1); t < t1; t += between(0.6, 1.8)) dripSound(ctx, out, t, 0.04);
      },
    },
    storm: {
      name: 'Thunderstorm', variants: ['Far away', 'Right overhead'],
      beds: (v) => [['pink', 'bandpass', 2400, 0.4, v ? 0.26 : 0.2], ['brown', 'lowpass', 600, 0.5, v ? 0.4 : 0.3]], gusty: 0.6,
      events(ctx, out, t0, t1, v) {
        for (let t = t0; t < t1; t += between(0.008, 0.025)) drop(ctx, out, t, { g: 0.03 });
        const st = this.state;
        if (st.thunder == null) st.thunder = t0 + between(2, 4);
        while (st.thunder < t1) { thunder(ctx, out, st.thunder, v && rand() < 0.7); st.thunder += v ? between(7, 13) : between(10, 20); }
      },
    },
    snow: {
      name: 'Snow', variants: ['Quiet hush', 'Hush and wind chimes'],
      beds: () => [['brown', 'lowpass', 380, 0.5, 0.22], ['pink', 'bandpass', 900, 0.5, 0.025]], gusty: 0.5,
      events(ctx, out, t0, t1, v) {
        if (v) for (let t = t0 + between(1, 4); t < t1; t += between(4, 9)) chime(ctx, out, t);
      },
    },
    fog: {
      name: 'Fog', variants: ['Dripping', 'Dripping and a far-off crow'],
      beds: () => [['brown', 'lowpass', 260, 0.5, 0.16]],
      events(ctx, out, t0, t1, v) {
        for (let t = t0 + between(0, 1.5); t < t1; t += between(0.7, 2.6)) dripSound(ctx, out, t, between(0.02, 0.06));
        if (v) for (let t = t0 + between(4, 10); t < t1; t += between(10, 20)) crow(ctx, out, t);
      },
    },
    windy: {
      name: 'Windy', variants: ['Breezy', 'Gusty, with a whistle'],
      beds: (v) => [['pink', 'bandpass', 600, 0.6, 0.2], ['brown', 'lowpass', 400, 0.5, 0.25]].concat(v ? [['white', 'bandpass', 1500, 30, 0.12]] : []),
      gusty: 1,
      events(ctx, out, t0, t1, v) {
        for (let t = t0 + between(0, 2); t < t1; t += between(1.5, 4))
          hiss(ctx, out, t, { kind: 'pink', filter: 'highpass', f: 3000, gain: between(0.03, 0.06), a: 0.3, d: 0.6, pan: between(-0.8, 0.8) });
      },
    },
    night: {
      name: 'Night', variants: ['Crickets', 'Crickets and an owl'],
      beds: () => [['brown', 'lowpass', 300, 0.5, 0.1]],
      events(ctx, out, t0, t1, v) {
        const st = this.state;
        st.crickets = st.crickets || [[4600, 0.78, -0.6], [5100, 0.93, 0.5], [4300, 1.31, 0.1]].map(([f, per, p]) => ({ f, per, p, next: t0 + rand() }));
        st.crickets.forEach((c) => { while (c.next < t1) { chirp(ctx, out, c.next, c.f, c.p); c.next += c.per * between(0.94, 1.06); } });
        if (v) { if (st.owl == null) st.owl = t0 + between(3, 6); while (st.owl < t1) { owl(ctx, out, st.owl); st.owl += between(12, 22); } }
      },
    },
  };

  function weather(ctx, dest, id, variant = 0) {
    const w = Object.create(WEATHER[id]); w.state = {};
    const out = ctx.createGain(); out.connect(dest);
    out.gain.setValueAtTime(0, ctx.currentTime); out.gain.linearRampToValueAtTime(1, ctx.currentTime + 1.5);
    const beds = w.beds(variant).map((b) => bed(ctx, out, ...b));
    let windAt = ctx.currentTime;
    return {
      name: w.name + ': ' + w.variants[variant],
      events(from, to) {
        w.events(ctx, out, from, to, variant);
        // the wind rises and falls by itself
        if (w.gusty) for (; windAt < to; windAt += between(1.5, 3)) beds.forEach((b) => {
          if (b.f.type === 'lowpass' && b.f.frequency.value < 500) return;
          b.g.gain.setTargetAtTime(b.gain * between(1 - 0.6 * w.gusty, 1 + 0.5 * w.gusty), windAt, 0.8);
          b.f.frequency.setTargetAtTime(b.freq * between(0.8, 1.25), windAt, 1);
        });
      },
      stop(when = ctx.currentTime) {
        out.gain.cancelScheduledValues(when); out.gain.setValueAtTime(out.gain.value, when); out.gain.linearRampToValueAtTime(0, when + 1.2);
        beds.forEach((b) => b.s.stop(when + 1.3));
      },
    };
  }

  // ---------- sound effects ----------
  // each: play(ctx, dest, t, style) for style 'soft' (cozy, rounded), 'crisp' (closer to real) or 'retro' (8-bit)

  function coin(ctx, dest, t, g = 0.07) {
    const f = between(2500, 3300);
    [[1, 1, 0.3], [2.4, 0.5, 0.18], [3.9, 0.3, 0.1]].forEach(([m, gg, d]) => tone(ctx, dest, t, { f: f * m, gain: g * gg, a: 0.001, d }));
  }

  function tok(ctx, dest, t, f = 900, g = 0.2) {
    tone(ctx, dest, t, { f, f2: f * 0.7, glide: 0.04, gain: g, a: 0.001, d: 0.05 });
    hiss(ctx, dest, t, { f: 2500, q: 1.5, gain: g * 0.3, a: 0.001, d: 0.012 });
  }

  // an animal voice: a buzzy tone pushed through vowel-like filters
  function voice(ctx, dest, t, o) {
    if (o.cute) { o = { ...o, points: o.points.map(([a, f]) => [a * 0.85, f * 1.3]), gain: o.gain * 0.8 }; }
    if (o.type === 'square') o = { ...o, gain: o.gain * 0.4 };
    const len = o.points[o.points.length - 1][0], osc = ctx.createOscillator(), g = ctx.createGain();
    setType(ctx, osc, o.type || 'sawtooth');
    osc.frequency.setValueAtTime(o.points[0][1], t);
    o.points.slice(1).forEach(([at, f]) => osc.frequency.linearRampToValueAtTime(f, t + at));
    if (o.vib) {
      const l = ctx.createOscillator(), lg = ctx.createGain(); l.frequency.value = o.vibRate || 7; lg.gain.value = o.vib;
      l.connect(lg); lg.connect(osc.frequency); l.start(t); l.stop(t + len + 0.1);
    }
    held(g.gain, t, o.gain, o.a || 0.02, Math.max(0, len - (o.a || 0.02) - (o.r || 0.08)), o.r || 0.08);
    osc.connect(g);
    const out = panned(ctx, dest, o.pan);
    if (o.formants) o.formants.forEach(([f, q, fg, f2]) => {
      const b = ctx.createBiquadFilter(), bg = ctx.createGain(); b.type = 'bandpass'; b.Q.value = q;
      b.frequency.setValueAtTime(f, t); if (f2) b.frequency.linearRampToValueAtTime(f2, t + len * 0.6);
      bg.gain.value = fg; g.connect(b); b.connect(bg); bg.connect(out);
    });
    else { const lp = ctx.createBiquadFilter(); lp.type = 'lowpass'; lp.frequency.value = o.lp || 2500; g.connect(lp); lp.connect(out); }
    osc.start(t); osc.stop(t + len + 0.1);
  }

  const SFX = {
    till: {
      name: 'Hoe the dirt', icon: ['icons', 0],
      play(ctx, d, t, s) {
        if (s === 'retro') { tone(ctx, d, t, { type: 'square', f: 220, f2: 70, glide: 0.09, gain: 0.08, d: 0.09 }); hiss(ctx, d, t, { kind: 'crush', filter: 'lowpass', f: 2200, gain: 0.18, d: 0.1 }); return; }
        tone(ctx, d, t, { f: s === 'soft' ? 140 : 120, f2: 50, glide: 0.12, gain: 0.45, a: 0.003, d: 0.16 });
        hiss(ctx, d, t, { kind: 'brown', filter: 'lowpass', f: 900, f2: 300, gain: s === 'soft' ? 0.5 : 0.35, a: 0.003, d: 0.15 });
        if (s === 'crisp') {
          for (let k = 0; k < 7; k++) hiss(ctx, d, t + k * 0.013 + rand() * 0.01, { f: between(1500, 4000), q: 2, gain: 0.12, a: 0.001, d: between(0.02, 0.05) });
          hiss(ctx, d, t + 0.03, { kind: 'pink', filter: 'highpass', f: 3000, gain: 0.05, a: 0.01, d: 0.25 });
        } else hiss(ctx, d, t + 0.01, { f: 2400, q: 1.2, gain: 0.07, a: 0.002, d: 0.06 });
      },
    },
    water: {
      name: 'Water a crop', icon: ['icons', 1],
      play(ctx, d, t, s) {
        if (s === 'retro') {
          [72, 76, 79, 76, 81, 79, 84, 83, 88, 86].forEach((m, k) => tone(ctx, d, t + k * 0.06, { type: 'square', f: hz(m), gain: 0.04, a: 0.002, d: 0.05 }));
          hiss(ctx, d, t, { kind: 'crush', filter: 'highpass', f: 3000, gain: 0.05, a: 0.05, d: 0.6 }); return;
        }
        hiss(ctx, d, t, { kind: s === 'soft' ? 'pink' : 'white', f: s === 'soft' ? 1800 : 3000, q: 0.7, gain: s === 'soft' ? 0.22 : 0.16, a: 0.08, d: 0.85 });
        const n = s === 'soft' ? 18 : 28;
        for (let k = 0; k < n; k++) bubble(ctx, d, t + 0.05 + rand() * 0.8, s === 'soft' ? 0.1 : 0.08);
        if (s === 'crisp') hiss(ctx, d, t + 0.15, { kind: 'pink', f: 1200, f2: 600, q: 0.6, gain: 0.12, a: 0.05, d: 0.6 });
      },
    },
    refill: {
      name: 'Fill the can at the pond', icon: ['icons', 1],
      play(ctx, d, t, s) {
        if (s === 'retro') { [60, 64, 67, 72, 76].forEach((m, k) => tone(ctx, d, t + k * 0.07, { type: 'triangle', f: hz(m), gain: 0.15, d: 0.08 })); hiss(ctx, d, t, { kind: 'crush', filter: 'lowpass', f: 1800, gain: 0.12, d: 0.2 }); return; }
        hiss(ctx, d, t, { kind: s === 'soft' ? 'pink' : 'white', filter: 'lowpass', f: 2600, f2: 600, gain: 0.3, a: 0.005, d: 0.35 });
        for (let k = 0; k < 5; k++) tone(ctx, d, t + 0.16 + k * 0.1, { f: 200 + k * 45, f2: 380 + k * 60, glide: 0.07, gain: s === 'soft' ? 0.16 : 0.12, a: 0.004, d: 0.08 });
      },
    },
    plant: {
      name: 'Plant seeds', icon: ['icons', 4],
      play(ctx, d, t, s) {
        if (s === 'retro') { tone(ctx, d, t, { type: 'triangle', f: hz(67), gain: 0.18, d: 0.06 }); tone(ctx, d, t + 0.09, { type: 'triangle', f: hz(72), gain: 0.18, d: 0.09 }); return; }
        const grains = s === 'soft' ? 5 : 12;
        for (let k = 0; k < grains; k++) hiss(ctx, d, t + rand() * 0.12, { filter: 'highpass', f: s === 'soft' ? 4500 : 3500, gain: s === 'soft' ? 0.04 : 0.07, a: 0.001, d: 0.012 });
        [0.14, 0.27].forEach((at) => {
          hiss(ctx, d, t + at, { kind: 'brown', filter: 'lowpass', f: 700, gain: 0.4, a: 0.002, d: 0.07 });
          tone(ctx, d, t + at, { f: 160, f2: 90, glide: 0.06, gain: s === 'soft' ? 0.2 : 0.14, a: 0.002, d: 0.06 });
        });
      },
    },
    harvest: {
      name: 'Harvest a crop', icon: ['crops', 4, 0],
      play(ctx, d, t, s) {
        if (s === 'retro') { tone(ctx, d, t, { type: 'square', f: 330, f2: 990, glide: 0.08, gain: 0.08, d: 0.1 }); return; }
        hiss(ctx, d, t, { kind: s === 'soft' ? 'pink' : 'white', filter: s === 'soft' ? 'bandpass' : 'highpass', f: s === 'soft' ? 2500 : 3000, q: 0.7, gain: 0.11, a: 0.02, d: 0.15 });
        if (s === 'crisp') hiss(ctx, d, t + 0.07, { f: 1800, q: 3, gain: 0.3, a: 0.001, d: 0.03 });
        tone(ctx, d, t + 0.06, { type: s === 'soft' ? 'sine' : 'triangle', f: 280, f2: 680, glide: 0.07, gain: s === 'soft' ? 0.35 : 0.22, a: 0.004, d: 0.12 });
      },
    },
    collect: {
      name: 'Pick up an egg or milk', icon: ['goods', 0],
      play(ctx, d, t, s) {
        if (s === 'retro') { tone(ctx, d, t, { type: 'square', f: 988, gain: 0.06, d: 0.06 }); tone(ctx, d, t + 0.07, { type: 'square', f: 1319, gain: 0.06, d: 0.25 }); return; }
        if (s === 'crisp') for (let k = 0; k < 4; k++) tone(ctx, d, t + k * 0.03, { f: between(2500, 4200), gain: 0.03, a: 0.001, d: 0.2 });
        bell(ctx, d, t, hz(88), 0.1, 0.5); bell(ctx, d, t + 0.08, hz(95), 0.09, 0.8);
      },
    },
    sell: {
      name: 'Sell at the market', icon: ['icons', 6],
      play(ctx, d, t, s) {
        if (s === 'retro') { [79, 83, 86, 91].forEach((m, k) => tone(ctx, d, t + k * 0.05, { type: 'square', f: hz(m), gain: 0.05, d: 0.06 })); return; }
        const n = s === 'soft' ? 3 : 6;
        for (let k = 0; k < n; k++) coin(ctx, d, t + k * (s === 'soft' ? 0.08 : 0.045) + rand() * 0.02, s === 'soft' ? 0.06 : 0.07);
        if (s === 'crisp') { tok(ctx, d, t + 0.32, 500, 0.15); bell(ctx, d, t + 0.34, hz(96), 0.06, 1.2); }
      },
    },
    buy: {
      name: 'Buy something', icon: ['seeds', 0],
      play(ctx, d, t, s) {
        if (s === 'retro') { tone(ctx, d, t, { type: 'square', f: 1568, gain: 0.05, d: 0.07 }); tone(ctx, d, t + 0.08, { type: 'square', f: 1175, gain: 0.05, d: 0.12 }); return; }
        coin(ctx, d, t, 0.06); coin(ctx, d, t + 0.09, 0.05);
        hiss(ctx, d, t + 0.16, { kind: 'pink', f: 3000, q: 0.8, gain: s === 'soft' ? 0.05 : 0.09, a: 0.02, d: 0.14 });
      },
    },
    tend: {
      name: 'Tend an animal', icon: ['icons', 5],
      play(ctx, d, t, s) {
        const notes = [84, 88, 91];
        if (s === 'retro') { notes.concat(96).forEach((m, k) => tone(ctx, d, t + k * 0.06, { type: 'square', f: hz(m), gain: 0.045, d: 0.08 })); return; }
        notes.forEach((m, k) => (s === 'soft' ? tone(ctx, d, t + k * 0.09, { f: hz(m), gain: 0.12, a: 0.004, d: 0.35 }) : bell(ctx, d, t + k * 0.08, hz(m), 0.08, 0.6)));
      },
    },
    step: {
      name: 'Footsteps', icon: ['farmer', 0, 0, 16, 22], demo: 1.2,
      play(ctx, d, t, s) {
        for (let k = 0; k < 4; k++) {
          const at = t + k * 0.24, p = k % 2 ? 0.15 : -0.15;
          if (s === 'retro') hiss(ctx, d, at, { kind: 'crush', filter: 'lowpass', f: 1400, gain: 0.07, a: 0.001, d: 0.03, pan: p });
          else if (s === 'soft') hiss(ctx, d, at, { kind: 'pink', filter: 'lowpass', f: 1100, gain: 0.16, a: 0.005, d: 0.06, pan: p });
          else for (let g = 0; g < 3; g++) hiss(ctx, d, at + g * 0.012, { filter: 'highpass', f: 2800, gain: 0.05, a: 0.001, d: 0.03, pan: p });
        }
      },
    },
    click: {
      name: 'Pick a hotbar slot', icon: ['tools', 0, 0],
      play(ctx, d, t, s) {
        if (s === 'retro') tone(ctx, d, t, { type: 'square', f: 660, gain: 0.05, d: 0.03 });
        else if (s === 'soft') tok(ctx, d, t, 900, 0.18);
        else { hiss(ctx, d, t, { filter: 'highpass', f: 4000, gain: 0.12, a: 0.001, d: 0.015 }); tone(ctx, d, t, { f: 1800, gain: 0.08, a: 0.001, d: 0.02 }); }
      },
    },
    open: {
      name: 'Open a menu', icon: ['extra', 1],
      play(ctx, d, t, s) {
        if (s === 'retro') { tone(ctx, d, t, { type: 'square', f: hz(72), gain: 0.05, d: 0.05 }); tone(ctx, d, t + 0.06, { type: 'square', f: hz(79), gain: 0.05, d: 0.08 }); return; }
        hiss(ctx, d, t, { kind: 'pink', f: 800, f2: 2200, q: 0.8, gain: s === 'soft' ? 0.08 : 0.12, a: 0.03, d: 0.13 });
        s === 'soft' ? tok(ctx, d, t + 0.12, 700, 0.14) : tok(ctx, d, t + 0.12, 1400, 0.12);
      },
    },
    error: {
      name: "Can't do that", icon: ['extra', 0],
      play(ctx, d, t, s) {
        if (s === 'retro') { tone(ctx, d, t, { type: 'square', f: 196, gain: 0.07, d: 0.08 }); tone(ctx, d, t + 0.1, { type: 'square', f: 147, gain: 0.07, d: 0.12 }); return; }
        [0, 0.12].forEach((at, k) => (s === 'soft'
          ? tone(ctx, d, t + at, { f: 240 - k * 30, f2: 200 - k * 30, glide: 0.08, gain: 0.22, a: 0.004, d: 0.1 })
          : tok(ctx, d, t + at, 420 - k * 60, 0.25)));
      },
    },
    sleep: {
      name: 'Go to bed', icon: ['icons', 7], demo: 2,
      play(ctx, d, t, s) {
        const notes = [79, 76, 72, 67];
        notes.forEach((m, k) => {
          const at = t + k * 0.32;
          if (s === 'retro') chip(ctx, d, at, m, 0.28, { gain: 0.1 });
          else if (s === 'soft') musicBoxNote(ctx, d, at, m, 0.9);
          else pluck(ctx, d, at, m - 12, 0.8, { bright: 0.6 });
        });
      },
    },
    morning: {
      name: 'Good morning', icon: ['icons', 7], demo: 2,
      play(ctx, d, t, s) {
        [72, 76, 79, 84].forEach((m, k) => {
          const at = t + k * 0.14;
          if (s === 'retro') chip(ctx, d, at, m, 0.12, { type: 'pulse', gain: 0.05 });
          else if (s === 'soft') musicBoxNote(ctx, d, at, m, 0.9);
          else pluck(ctx, d, at, m - 12, 0.8, { bright: 0.6 });
        });
        if (s !== 'retro') bird(ctx, d, t + 0.8);
      },
    },
    milestone: {
      name: 'Village project done', icon: ['extra', 3], demo: 2.5,
      play(ctx, d, t, s) {
        const run = [72, 76, 79], chord = [72, 76, 79, 84];
        if (s === 'retro') {
          run.forEach((m, k) => chip(ctx, d, t + k * 0.1, m, 0.09, { type: 'pulse', gain: 0.05 }));
          chord.forEach((m) => chip(ctx, d, t + 0.32, m, 0.8, { type: 'pulse', gain: 0.03 }));
          return;
        }
        run.forEach((m, k) => (s === 'soft' ? musicBoxNote(ctx, d, t + k * 0.1, m, 0.8) : pluck(ctx, d, t + k * 0.1, m - 12, 0.8, { bright: 0.6 })));
        chord.forEach((m) => (s === 'soft' ? musicBoxNote(ctx, d, t + 0.34, m, 0.7) : pluck(ctx, d, t + 0.34, m - 12, 0.6, { bright: 0.7 })));
        for (let k = 0; k < 8; k++) bell(ctx, d, t + 0.4 + k * 0.06, hz(96 + [0, 2, 4, 7, 9, 12, 14, 16][k]), 0.025, 0.8, k / 8 - 0.5);
      },
    },
    // ---------- farm upkeep and fishing (soft style only; the game uses soft) ----------
    pull: {
      name: 'Pull a weed', icon: ['icons', 0],
      play(ctx, d, t) {
        hiss(ctx, d, t, { kind: 'pink', filter: 'bandpass', f: 1400, f2: 3200, q: 1, gain: 0.16, a: 0.01, d: 0.16 });
        tone(ctx, d, t + 0.1, { f: 420, f2: 260, glide: 0.06, gain: 0.16, a: 0.002, d: 0.07 });
      },
    },
    chop: {
      name: 'Chop with the axe', icon: ['icons', 0],
      play(ctx, d, t) {
        tone(ctx, d, t, { type: 'triangle', f: 210, f2: 120, glide: 0.07, gain: 0.4, a: 0.001, d: 0.12 });
        hiss(ctx, d, t, { kind: 'brown', filter: 'bandpass', f: 1100, q: 1.4, gain: 0.5, a: 0.001, d: 0.08 });
        hiss(ctx, d, t + 0.01, { f: 3200, q: 2, gain: 0.08, a: 0.001, d: 0.03 });
      },
    },
    crack: {
      name: 'Break a rock', icon: ['icons', 0],
      play(ctx, d, t) {
        tone(ctx, d, t, { f: 1500, f2: 900, glide: 0.03, gain: 0.12, a: 0.001, d: 0.06 });
        tone(ctx, d, t, { f: 2300, gain: 0.05, a: 0.001, d: 0.09 });
        hiss(ctx, d, t, { kind: 'pink', filter: 'bandpass', f: 2400, q: 1.2, gain: 0.3, a: 0.001, d: 0.05 });
        for (let k = 0; k < 4; k++) tok(ctx, d, t + 0.05 + k * 0.035 + rand() * 0.02, between(700, 1300), 0.06);
      },
    },
    cleared: {
      name: 'Clear rubble away', icon: ['icons', 0],
      play(ctx, d, t) {
        hiss(ctx, d, t, { kind: 'brown', filter: 'lowpass', f: 900, f2: 250, gain: 0.45, a: 0.004, d: 0.25 });
        bell(ctx, d, t + 0.12, hz(84), 0.05, 0.4); bell(ctx, d, t + 0.2, hz(91), 0.04, 0.5);
      },
    },
    caw: {
      name: 'Crow', icon: ['icons', 0],
      play(ctx, d, t) {
        [0, 0.24].forEach((at, k) => voice(ctx, d, t + at, { type: 'sawtooth', gain: 0.12 - k * 0.03, a: 0.01, r: 0.06,
          points: [[0, 700], [0.05, 820], [0.16, 560]], formants: [[900, 4, 1.2], [1700, 5, 0.6]], vib: 30, vibRate: 40 }));
      },
    },
    cast: {
      name: 'Cast the line', icon: ['icons', 1],
      play(ctx, d, t) {
        hiss(ctx, d, t, { filter: 'bandpass', f: 1800, f2: 5200, q: 2, gain: 0.08, a: 0.04, d: 0.22 });
        tone(ctx, d, t + 0.42, { f: 300, f2: 700, glide: 0.04, gain: 0.18, a: 0.002, d: 0.07 });
        for (let k = 0; k < 5; k++) bubble(ctx, d, t + 0.44 + rand() * 0.2, 0.05);
      },
      demo: 1,
    },
    bite: {
      name: 'A fish bites', icon: ['icons', 1],
      play(ctx, d, t) {
        tone(ctx, d, t, { f: 240, f2: 600, glide: 0.05, gain: 0.3, a: 0.002, d: 0.08 });
        tone(ctx, d, t + 0.09, { f: 300, f2: 760, glide: 0.05, gain: 0.25, a: 0.002, d: 0.08 });
        bell(ctx, d, t + 0.02, hz(93), 0.06, 0.4);
      },
    },
    catch: {
      name: 'Catch a fish', icon: ['icons', 1],
      play(ctx, d, t) {
        hiss(ctx, d, t, { kind: 'pink', filter: 'lowpass', f: 3000, f2: 800, gain: 0.25, a: 0.004, d: 0.3 });
        [79, 83, 86, 91].forEach((m, k) => bell(ctx, d, t + 0.12 + k * 0.08, hz(m), 0.07, 0.7));
      },
      demo: 1,
    },
    lost: {
      name: 'The fish got away', icon: ['icons', 1],
      play(ctx, d, t) {
        tone(ctx, d, t, { f: 500, f2: 200, glide: 0.25, gain: 0.14, a: 0.01, d: 0.3 });
        bubble(ctx, d, t + 0.05, 0.05); bubble(ctx, d, t + 0.12, 0.04);
      },
    },
    chicken: {
      name: 'Chicken', icon: ['chicken', 0, 0, 16],
      play(ctx, d, t, s) {
        const type = s === 'retro' ? 'square' : 'sawtooth', f = s === 'retro' ? null : [[1100, 4, 0.9], [2600, 6, 0.4]];
        [0, 0.12, 0.21].forEach((at) => voice(ctx, d, t + at, { type, points: [[0, 520], [0.05, 380]], gain: 0.14, a: 0.005, r: 0.02, formants: f, lp: 1800, cute: s === 'soft' }));
        voice(ctx, d, t + 0.42, { type, points: [[0, 640], [0.08, 700], [0.28, 480]], gain: 0.14, a: 0.01, r: 0.06, formants: f, lp: 1800, cute: s === 'soft' });
      },
    },
    cow: {
      name: 'Cow', icon: ['cow', 0, 0, 24, 20],
      play(ctx, d, t, s) {
        voice(ctx, d, t, {
          type: s === 'retro' ? 'square' : 'sawtooth', points: [[0, 105], [0.3, 128], [0.9, 118], [1.3, 92]], gain: s === 'retro' ? 0.15 : 0.3, a: 0.15, r: 0.3,
          formants: s === 'retro' ? null : [[350, 3, 1, 750], [1100, 5, 0.25, 900]], lp: 700, cute: s === 'soft',
        });
      },
    },
    sheep: {
      name: 'Sheep', icon: ['sheep', 0, 0, 20],
      play(ctx, d, t, s) {
        voice(ctx, d, t, {
          type: s === 'retro' ? 'square' : 'sawtooth', points: [[0, 290], [0.1, 320], [0.7, 280]], gain: s === 'retro' ? 0.12 : 0.18, a: 0.04, r: 0.2,
          vib: 20, vibRate: 8, formants: s === 'retro' ? null : [[850, 4, 1, 1200], [2400, 6, 0.3]], lp: 1500, cute: s === 'soft',
        });
      },
    },
    pig: {
      name: 'Pig', icon: ['pig', 0, 0, 20],
      play(ctx, d, t, s) {
        [0, 0.26].forEach((at, k) => {
          voice(ctx, d, t + at, {
            type: s === 'retro' ? 'square' : 'sawtooth', points: [[0, 190 - k * 20], [0.16, 140 - k * 20]], gain: s === 'retro' ? 0.15 : 0.2, a: 0.01, r: 0.05,
            formants: s === 'retro' ? null : [[700, 5, 1], [1600, 6, 0.4]], lp: 1000, cute: s === 'soft',
          });
          if (s !== 'retro') hiss(ctx, d, t + at, { kind: 'brown', f: 500, q: 2, gain: 0.12, a: 0.01, d: 0.14 });
        });
      },
    },
  };

  const FarmSound = { mixer, music, weather, sfx: SFX, tracks: TRACKS, weathers: WEATHER, hz };
  if (typeof module !== 'undefined' && module.exports) module.exports = FarmSound;
  else root.FarmSound = FarmSound;
})(typeof self !== 'undefined' ? self : this);
