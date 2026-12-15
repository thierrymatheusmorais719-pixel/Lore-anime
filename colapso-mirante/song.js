// THE SONG — trilha de ação em Ré menor, 150 BPM, gerada a partir de score.js → out/music.wav
//   node song.js   (STEMS=1 grava out/stem-*.wav · LUFS=-14 masteriza para a loudness alvo)
const path = require('path');
const { SR, Bus, reverb, pingpong } = require('./engine/audio/dsp');
const I = require('./engine/audio/instruments');
const MIX = require('./engine/audio/mix');
const U = require('./engine/util');
const sc = require('./score');
const { T, BEAT, BAR, E8, DURATION, m, ev, clock } = sc;
const mtof = (n) => 440 * Math.pow(2, (n - 69) / 12);
// golpe metálico: sino inarmônico + ruído agudo (lâminas, estalo)
function metal(len, decay, { hpHz = 3000, seed = 1, gain = 1 } = {}) {
  const r = U.mulberry32(seed);
  const f = hpHz * (0.55 + r() * 0.5);
  const a = I.bell(f, decay * 2.2, 3.5 + r() * 2, 1.41 + r() * 0.3);
  const b = I.bell(f * 2.76, decay * 1.2, 2, 1.17);
  const h = I.hat(false, seed);
  const n = Math.max(a.length, b.length, h.length);
  const out = new Float32Array(n);
  for (let i = 0; i < n; i++) out[i] = ((a[i] || 0) * 0.6 + (b[i] || 0) * 0.3 + (h[i] || 0) * 0.8) * gain;
  return out;
}

const N = Math.ceil(DURATION * SR);
const bus = () => new Bus(N);
const drums = bus(), perc = bus(), bass = bus(), strings = bus(), pad = bus(), brass = bus(), keys = bus(), choir = bus(), fx = bus(), wind = bus();
const verb = bus(), hall = bus(), dly = bus();
const inR = (t, a, b) => t >= a && t < b;
const muted = (t) => inR(t, ev.nearMiss, ev.skid) || inR(t, ev.hush, ev.clash);

// ================================================================ vento (cama contínua)
{
  const len = DURATION;
  const w1 = I.noiseSweep(len, 380, 520, { q: 2.2, shape: () => 1, pink: true, seed: 41 });
  const w2 = I.noiseSweep(len, 900, 1300, { q: 6, shape: () => 1, pink: true, seed: 42 });
  for (let i = 0; i < w1.length; i++) {
    const t = i / SR;
    const gust = 0.55 + 0.45 * Math.sin(t * 0.9) * Math.sin(t * 0.37 + 1) + 0.25 * Math.sin(t * 2.3);
    const lvl = t > ev.after ? 1.9 : t > ev.clash ? 0.6 : 1;
    w1[i] *= gust * lvl; w2[i] *= gust * gust * lvl * 0.7;
  }
  wind.addMono(w1, 0, 0.5, -0.25); wind.addMono(w2, 0, 0.35, 0.3);
}

// ================================================================ abertura: drone, cordas graves, tímpanos
for (const c of sc.chords) {
  if (c.t0 >= ev.snap) break;
  const s = I.strings(c.bass + 12, c.t1 - c.t0 + 0.6, { attack: 0.9, release: 1.2, bright: 0.5 });
  strings.addStereo(s.L, s.R, c.t0, 0.32);
  for (const n of c.notes.slice(0, 3)) { const p = I.padNote(n, c.t1 - c.t0, { cutoff: 900, attack: 0.8, release: 1.4 }); pad.addStereo(p.L, p.R, c.t0, 0.06); }
}
for (let k = 0; k < 6; k++) { const tp = I.timpani(m('D2'), { decay: 1.4 }); perc.addMono(tp, T(k * 0.5 + 0.5) , 0.35 + k * 0.05); hall.addMono(tp, T(k * 0.5 + 0.5), 0.15); }
// golpe de título
{ const b = I.brassNote(m('D3'), 1.4, { stab: true }); brass.addStereo(b.L, b.R, ev.title, 0.45); hall.addStereo(b.L, b.R, ev.title, 0.25); perc.addMono(I.timpani(m('D2'), { decay: 2 }), ev.title, 0.8); }
// subida antes do estalo
fx.addMono(I.noiseSweep(T(4) - T(3) - E8, 300, 6000, { q: 1.4, shape: (x) => x * x * x, pink: true, seed: 3 }), T(3), 0.4);
{ const v = I.voice(m('A3'), BAR - 0.1, { syl: 'a', type: 'alto', vib: 0.1 }); choir.addMono(v, T(3), 0.35); hall.addMono(v, T(3), 0.25); }

// ================================================================ o estalo
fx.addMono(I.clap({ decay: 0.08, spread: 0.002 }), ev.snap, 1.0, 0.25);
fx.addMono(metal(0.04, 0.012, { hpHz: 5000, seed: 77 }), ev.snap, 0.8, 0.25);
fx.addMono(I.subBoom(0.9, 70, 34), ev.snap, 0.5);
verb.addMono(I.clap({ decay: 0.08 }), ev.snap, 0.6);
for (let i = 0; i < 4; i++) { const g = I.bell(mtof(m('D6') + [0, 3, 7, 10][i]), 0.6, 1.6, 1.41); keys.addMono(g, ev.snap + 0.06 + i * 0.05, 0.08, -0.4 + i * 0.25); dly.addMono(g, ev.snap + 0.06 + i * 0.05, 0.05); }
// olhos de Kael: estalo elétrico
fx.addMono(I.noiseSweep(0.25, 6000, 2500, { q: 3, seed: 9 }), ev.kaelEye, 0.35, -0.2);
fx.addMono(I.bell(mtof(m('A6')), 0.3, 3, 2.01), ev.kaelEye, 0.12);
// a chuva parte: whoosh em leque
for (let i = 0; i < 6; i++) fx.addMono(I.noiseSweep(0.35, 800 + i * 300, 4000, { q: 1.6, seed: 50 + i }), ev.launch + i * 0.05, 0.16, 0.6 - i * 0.2);

// ================================================================ percussão de ação (compassos 4–14)
const K = I.kick({ punch: 1.2 }), SN = I.snare({ snap: 1.3 }), HC = [I.hat(false, 11), I.hat(false, 12)], HO = I.hat(true, 14);
const kicks = [];
const taiko = (t, g = 0.5, f = 90) => { const x = I.tom(f, 0.4, Math.round(t * 10)); perc.addMono(x, t, g); hall.addMono(x, t, g * 0.25); };
clock.eachStep(4, 15, 16, (t, b, s) => {
  if (t < ev.burst - 1e-6 || muted(t)) return;
  const glass = inR(t, ev.strike, ev.gather);
  const build = inR(t, ev.gather, ev.hush);
  if (glass) { // meio-tempo, flutuando
    if (s === 0) { drums.addMono(K, t, 0.5); kicks.push(t); }
    if (s === 8) taiko(t, 0.35, 70);
    return;
  }
  const kickPat = build ? s % 4 === 0 : [0, 3, 6, 10, 12].includes(s);
  if (kickPat) { drums.addMono(K, t, 0.85); kicks.push(t); }
  if (s === 4 || s === 12) { drums.addMono(SN, t, 0.55); verb.addMono(SN, t, 0.2); }
  if (s % 2 === 0) drums.addMono(HC[(s / 2) % 2], t, s % 4 === 2 ? 0.2 : 0.11, -0.3);
  if (s === 14) drums.addMono(HO, t, 0.12, 0.35);
  if (s === 7 || s === 15) taiko(t, 0.4, s === 7 ? 120 : 95);
  if (build && s % 2 === 1) drums.addMono(SN, t, 0.08 + (t - ev.gather) / (ev.hush - ev.gather) * 0.3, 0.1); // rufo crescente
});

// ================================================================ baixo e ostinato de cordas
clock.eachStep(4, 15, 16, (t, b, s) => {
  if (t < ev.burst - 1e-6 || muted(t)) return;
  const c = sc.chordAt(t); if (!c) return;
  if (inR(t, ev.strike, ev.gather)) {
    if (s === 0) { const x = I.bass(c.bass + 12, BAR * 0.9, { bright: 0.3, sub: 1 }); bass.addMono(x, t, 0.5); }
    return;
  }
  if (s % 2 === 0) bass.addMono(I.bass(c.bass + 12 + (s % 8 === 6 ? 12 : 0), E8 * 0.85, { bright: 0.8, sub: 0.7 }), t, 0.5);
  // ostinato em semicolcheias (pizzicato) — o "relógio" da perseguição
  const arp = [c.notes[0] + 12, c.notes[2] + 12, c.notes[1] + 12, c.notes[2] + 12];
  strings.addMono(I.pizz(arp[s % 4], { seed: s }), t, 0.32, (s % 2 ? 0.35 : -0.35));
});

// pads sustentados nas seções de ação
for (const c of sc.chords) {
  if (c.t0 < ev.snap || c.t0 >= ev.clash) continue;
  if (inR(c.t0, ev.nearMiss, ev.skid)) continue;
  for (const n of c.notes) { const p = I.strings(n + 12, c.t1 - c.t0, { attack: 0.3, release: 0.5, bright: 0.7, seed: n }); strings.addStereo(p.L, p.R, c.t0, 0.07); }
}

// ================================================================ as lâminas cravam (cada uma é um golpe metálico)
for (const bl of sc.blades) {
  const pan = U.clamp(bl.x * 0.9, -0.9, 0.9);
  const hit = metal(bl.big ? 0.5 : 0.28, bl.big ? 0.12 : 0.06, { hpHz: 2600, seed: Math.round(bl.t * 100), noiseMix: 0.25, gain: 1 });
  fx.addMono(hit, bl.t, bl.big ? 0.42 : 0.26, pan);
  fx.addMono(I.thud(140, 0.05, Math.round(bl.t * 31)), bl.t, bl.big ? 0.35 : 0.18, pan);
  fx.addMono(I.noiseSweep(0.12, 1500, 6000, { q: 2, seed: Math.round(bl.t * 17) }), bl.t - 0.12, 0.08, pan);
}
// arrancada
fx.addMono(I.noiseSweep(0.45, 500, 5000, { q: 1.2, pink: true, seed: 5 }), ev.burst - 0.08, 0.35);
fx.addMono(I.thud(70, 0.12), ev.burst, 0.6);

// ================================================================ por um triz: câmera lenta
{
  const d = ev.skid - ev.nearMiss;
  const low = I.strings(m('A1'), d + 0.6, { attack: 0.02, release: 0.6, bright: 0.4 });
  strings.addStereo(low.L, low.R, ev.nearMiss, 0.5);
  const hi = I.strings(m('A5'), d + 0.4, { attack: 0.3, release: 0.5, bright: 0.9 });
  strings.addStereo(hi.L, hi.R, ev.nearMiss, 0.12);
  fx.addMono(I.heartbeat(), ev.nearMiss + 0.1, 0.7);
  fx.addMono(I.noiseSweep(d, 4000, 300, { q: 2.5, seed: 8 }), ev.nearMiss, 0.4, -0.5); // a lâmina passando, esticada
  fx.addMono(metal(0.4, 0.2, { hpHz: 3000, seed: 66 }), ev.nearMiss, 0.35, 0.4);
  fx.addMono(I.subBoom(0.8, 55, 30), ev.nearMiss, 0.45);
}
// derrapagem
fx.addMono(I.noiseSweep(0.5, 2500, 900, { q: 0.8, seed: 12 }), ev.skid, 0.4);

// ================================================================ escalada: blocos, salto, golpe
fx.addMono(I.subBoom(1.4, 60, 30), ev.blocks, 0.7);
for (let i = 0; i < 5; i++) { fx.addMono(I.thud(60 + i * 10, 0.15, 80 + i), ev.blocks + i * 0.07, 0.5, -0.6 + i * 0.3); }
fx.addMono(I.noiseSweep(0.9, 200, 900, { q: 1, pink: true, seed: 81 }), ev.blocks, 0.35);
fx.addMono(I.noiseSweep(0.35, 600, 4000, { q: 1.3, seed: 82 }), ev.jump - 0.05, 0.3, -0.3);
fx.addMono(I.thud(110, 0.08), ev.landBlock, 0.6); fx.addMono(metal(0.2, 0.05, { hpHz: 2000, seed: 83 }), ev.landBlock, 0.2);
fx.addMono(I.noiseSweep(0.5, 500, 5000, { q: 1.3, seed: 84 }), ev.leap - 0.05, 0.3, 0.2);
// carga no ar (riser elétrico)
{ const len = ev.strike - ev.leap; const r = I.supersaw(m('D4'), len, { detune: 30, cutoff: 2500, attack: len * 0.9 }); brass.addStereo(r.L, r.R, ev.leap, 0.08); fx.addMono(I.noiseSweep(len, 1000, 9000, { q: 4, shape: (x) => x * x, seed: 85 }), ev.leap, 0.25); }
for (const n of sc.brass) {
  if (n.t >= ev.strike && n.t < ev.clash) continue;
  const a = I.brassNote(n.midi, n.dur * 0.92), b = I.brassNote(n.midi - 12, n.dur * 0.92, { bright: 0.8, seed: 99 });
  brass.addStereo(a.L, a.R, n.t, 0.26); brass.addStereo(b.L, b.R, n.t, 0.16); hall.addStereo(a.L, a.R, n.t, 0.12);
}
// O GOLPE: estouro de vidro
fx.addMono(I.subBoom(2.0, 65, 28), ev.strike, 0.85);
drums.addMono(I.crash(18), ev.strike, 0.45);
drums.addMono(K, ev.strike, 1.0);
for (let i = 0; i < 9; i++) { const g = I.glass(200 + i, { size: 0.7 + (i % 3) * 0.4 }); fx.addMono(g, ev.strike + i * 0.035, 0.28, -0.8 + i * 0.2); verb.addMono(g, ev.strike + i * 0.035, 0.2); }
fx.addMono(I.noiseSweep(1.4, 8000, 2000, { q: 0.7, seed: 86 }), ev.strike, 0.25);
// os cacos viram notas douradas
for (const n of sc.sparkNotes) {
  const mb = I.musicBox(n.midi, { decay: 1.8 }); const bl = I.bell(mtof(n.midi + 12), 0.5, 1.2, 3.01);
  const pan = (n.x - 0.5) * 1.4;
  keys.addMono(mb, n.t, 0.24, pan); keys.addMono(bl, n.t, 0.05, pan);
  hall.addMono(mb, n.t, 0.22); dly.addMono(mb, n.t, 0.1);
}
for (const c of sc.chords) if (inR(c.t0, ev.strike, ev.gather)) for (const n of c.notes) { const p = I.padNote(n + 12, c.t1 - c.t0 + 0.3, { cutoff: 1800, attack: 0.4, release: 1 }); pad.addStereo(p.L, p.R, c.t0, 0.07); }

// ================================================================ clímax: esfera, carga, arremesso
for (const g of sc.gatherHits) { const x = I.thud(55 + g.i * 6, 0.2, 300 + g.i); fx.addMono(x, g.t, 0.45, (g.i % 2 ? 0.5 : -0.5)); perc.addMono(I.timpani(m('D2') + (g.i % 2 ? 7 : 0), { decay: 0.8 }), g.t, 0.35); }
fx.addMono(I.subBoom(1.0, 50, 30), ev.gather, 0.5);
{
  const len = ev.hush - ev.gather;
  for (const [n, ty] of [['D3', 'tenor'], ['A3', 'alto'], ['F4', 'alto']]) { const v = I.voice(m(n), len, { syl: 'a', type: ty, vib: 0.22, seed: m(n) }); choir.addMono(v, ev.gather, 0.18); hall.addMono(v, ev.gather, 0.18); }
  const trem = I.strings(m('D5'), len, { attack: len * 0.8, release: 0.1, bright: 1.1 });
  strings.addStereo(trem.L, trem.R, ev.gather, 0.18);
  fx.addMono(I.noiseSweep(len, 150, 7000, { q: 1, shape: (x) => x * x * x, pink: true, seed: 87 }), ev.gather, 0.4);
  const sw = I.supersaw(m('A3'), ev.hush - ev.charge, { detune: 40, cutoff: 3000, attack: ev.hush - ev.charge });
  brass.addStereo(sw.L, sw.R, ev.charge, 0.1);
  // a carga elétrica do punho: zumbido subindo
  const buzz = I.noiseSweep(ev.hush - ev.charge, 300, 3000, { q: 9, shape: (x) => 0.3 + x, seed: 88 });
  fx.addMono(buzz, ev.charge, 0.25, -0.15);
}
for (let i = 0; i < 10; i++) fx.addMono(I.noiseSweep(0.08, 5000, 2000, { q: 3, seed: 400 + i }), ev.charge + 0.15 + i * 0.13, 0.12, (i % 2 ? 0.4 : -0.4)); // estalos de arco
{ const b = I.brassNote(m('A2'), 0.8, { stab: true }); brass.addStereo(b.L, b.R, ev.throw, 0.5); perc.addMono(I.timpani(m('A1'), { decay: 1 }), ev.throw, 0.7); fx.addMono(I.noiseSweep(0.8, 200, 1200, { q: 1, pink: true, seed: 89 }), ev.throw, 0.45); }
fx.addMono(I.thud(80, 0.1), ev.dash, 0.7); drums.addMono(K, ev.dash, 0.9);
fx.addMono(I.noiseSweep(ev.hush - ev.dash, 400, 8000, { q: 1.1, shape: (x) => x, pink: true, seed: 90 }), ev.dash, 0.5);

// ================================================================ O CHOQUE
{
  const t = ev.clash;
  drums.addMono(I.kick({ punch: 1.6, tail: 0.6 }), t, 1.0);
  drums.addMono(I.crash(19), t, 0.6); drums.addMono(I.crash(20), t + 0.02, 0.4);
  fx.addMono(I.subBoom(3.5, 70, 22), t, 1.0);
  fx.addMono(I.noiseSweep(2.5, 9000, 120, { q: 0.6, shape: (x) => Math.exp(-x * 3), pink: true, seed: 91 }), t, 0.9);
  fx.addMono(I.thwack(), t, 0.6);
  for (let i = 0; i < 12; i++) { const g = I.glass(300 + i, { size: 1.2 }); fx.addMono(g, ev.exterior + i * 0.05, 0.18, -0.9 + i * 0.15); }
  fx.addMono(I.subBoom(2.5, 45, 25), ev.exterior + 0.4, 0.6); // a torre treme
  for (const c of sc.chords) if (inR(c.t0, t, ev.after)) {
    for (const n of c.notes) { const s = I.supersaw(n + 12, c.t1 - c.t0, { detune: 26, cutoff: 4200, attack: 0.01, release: 0.4, seed: n }); brass.addStereo(s.L, s.R, c.t0, 0.05); }
    const s = I.strings(c.bass + 12, c.t1 - c.t0, { attack: 0.05, release: 0.8 }); strings.addStereo(s.L, s.R, c.t0, 0.4);
  }
  for (const n of sc.brass) if (n.t >= t && n.t < ev.after) { const a = I.brassNote(n.midi, n.dur * 0.92), b = I.brassNote(n.midi - 12, n.dur * 0.92, { seed: 98 }); brass.addStereo(a.L, a.R, n.t, 0.3); brass.addStereo(b.L, b.R, n.t, 0.2); hall.addStereo(a.L, a.R, n.t, 0.15); }
  clock.eachStep(15, 17, 8, (tt, b, s) => { if (s % 2 === 0) { taiko(tt, s === 0 ? 0.7 : 0.35, s === 0 ? 70 : 100); } if (s === 0) { drums.addMono(K, tt, 0.8); } });
}

// ================================================================ rescaldo
for (const c of sc.chords) if (c.t0 >= ev.after) {
  const len = c.t1 - c.t0 + (c.t0 >= T(20) ? 1.5 : 0.4);
  for (const n of c.notes) { const s = I.strings(n + 12, len, { attack: 0.7, release: 1.4, bright: 0.6, seed: n }); strings.addStereo(s.L, s.R, c.t0, 0.11); }
  const b = I.strings(c.bass + 12, len, { attack: 0.5, release: 1.4, bright: 0.4 }); strings.addStereo(b.L, b.R, c.t0, 0.25);
}
for (const n of sc.outroMelody) { const e = I.epiano(n.midi, n.dur * 1.1); keys.addMono(e, n.t, 0.22, 0.1); hall.addMono(e, n.t, 0.25); dly.addMono(e, n.t, 0.08); }
perc.addMono(I.timpani(m('D2'), { decay: 2.5 }), ev.after, 0.5);
perc.addMono(I.timpani(m('D2'), { decay: 3 }), ev.end, 0.45);
for (let i = 0; i < 14; i++) fx.addMono(I.bell(mtof(m('D7') - (i % 5) * 2), 0.25, 2.2, 1.41 + i * 0.01), ev.after + 0.4 + i * 0.37, 0.025, (i % 2 ? 0.6 : -0.6)); // faíscas caindo
{ const v = I.voice(m('D4'), T(21) - T(19), { syl: 'o', type: 'alto', vib: 0.15 }); choir.addMono(v, ev.final, 0.18); hall.addMono(v, ev.final, 0.2); }

// ================================================================ mix
MIX.sidechain([bass, pad, strings], kicks, { depth: 0.35 });
const stems = {
  drums, perc, bass, strings, pad, brass, keys, choir, fx, wind,
  verb: reverb(verb, { room: 0.8, damp: 0.3 }),
  hall: reverb(hall, { room: 0.93, damp: 0.2, predelay: 0.03 }),
  dly: pingpong(dly, BEAT * 0.75, 0.4, 4000),
};
const GAIN = { drums: 0.5, perc: 0.75, bass: 0.65, strings: 2.3, pad: 2.4, brass: 1.7, keys: 1.1, choir: 1.0, fx: 0.95, wind: 0.55, verb: 0.9, hall: 0.9, dly: 0.8 };
const out = path.join(__dirname, 'out');
const mix = MIX.mixdown(stems, GAIN, { stemDir: process.env.STEMS ? out : null });
MIX.highpass(mix, 24);
MIX.gate(mix, ev.hush, ev.clash - 0.004); // um oitavo de silêncio absoluto antes do choque
MIX.fadeOut(mix, DURATION - 1.4, DURATION);
const M = MIX.master(mix, parseFloat(process.env.DRIVE || '0.85'), undefined, { lufs: process.env.LUFS ? parseFloat(process.env.LUFS) : -14 });
MIX.writeWav(path.join(out, 'music.wav'), mix);
console.log(`wrote out/music.wav (${DURATION.toFixed(2)}s${M.lufs !== undefined ? `, ${M.lufs.toFixed(1)} LUFS` : ''})`);
