// Som procedural da cena (Web Audio): vento uivante no topo da torre, vidro
// estilhaçando, metal, estalo de dedos, choques cinéticos e o impacto final.
import { AudioEngine } from '../../js/audio.js';

export class SFX extends AudioEngine {
  _startDrone() {
    const c = this.ctx;
    // vento: ruído com dois filtros passa-banda varrendo devagar
    const n = this._noiseSrc();
    const f1 = c.createBiquadFilter(); f1.type = 'bandpass'; f1.frequency.value = 500; f1.Q.value = 2.5;
    const f2 = c.createBiquadFilter(); f2.type = 'bandpass'; f2.frequency.value = 1100; f2.Q.value = 8;
    const g = c.createGain(); g.gain.value = 0;
    const g2 = c.createGain(); g2.gain.value = 0.35;
    n.connect(f1).connect(g);
    n.connect(f2).connect(g2).connect(g);
    for (const [f, rate, depth] of [[f1, 0.13, 260], [f2, 0.21, 500]]) {
      const lfo = c.createOscillator(); lfo.frequency.value = rate;
      const lg = c.createGain(); lg.gain.value = depth;
      lfo.connect(lg).connect(f.frequency); lfo.start();
    }
    g.connect(this.master);
    n.start();
    g.gain.setTargetAtTime(0.32, c.currentTime, 1.5);
    this.windGain = g;
    // drone grave e tenso
    const dg = c.createGain(); dg.gain.value = 0;
    const lp = c.createBiquadFilter(); lp.type = 'lowpass'; lp.frequency.value = 260; lp.Q.value = 3;
    for (const fr of [43.65, 43.9, 65.4, 87.3]) {
      const o = c.createOscillator(); o.type = 'sawtooth'; o.frequency.value = fr;
      const og = c.createGain(); og.gain.value = 0.07;
      o.connect(og).connect(lp); o.start();
    }
    lp.connect(dg).connect(this.master);
    this.droneGain = dg;
    this.droneFilter = lp;
    dg.gain.setTargetAtTime(0.25, c.currentTime, 2);
  }

  /** Intensidade do vento (0..3). */
  windLevel(level, time = 0.8) {
    if (!this.ctx) return;
    this.windGain.gain.setTargetAtTime(0.32 * level, this.ctx.currentTime, time / 3);
  }

  snap() {
    if (!this.ok) return;
    const c = this.ctx, t = c.currentTime;
    const n = this._noiseSrc();
    const f = c.createBiquadFilter(); f.type = 'bandpass'; f.frequency.value = 2600; f.Q.value = 1.5;
    const g = c.createGain();
    g.gain.setValueAtTime(1.2, t); g.gain.exponentialRampToValueAtTime(0.0001, t + 0.06);
    n.connect(f).connect(g).connect(this.master);
    n.start(t); n.stop(t + 0.08);
    // ressonância metálica ameaçadora logo depois
    [220, 331, 497].forEach((fr, i) => {
      const o = c.createOscillator(); o.type = 'triangle'; o.frequency.value = fr;
      const og = c.createGain();
      og.gain.setValueAtTime(0.0001, t + 0.05);
      og.gain.exponentialRampToValueAtTime(0.06, t + 0.1 + i * 0.02);
      og.gain.exponentialRampToValueAtTime(0.0001, t + 1.4);
      o.connect(og).connect(this.master); o.start(t); o.stop(t + 1.5);
    });
  }

  clang(level = 1) {
    if (!this.ok) return;
    const c = this.ctx, t = c.currentTime;
    const base = 900 + Math.random() * 1400;
    for (const m of [1, 2.76, 5.4]) {
      const o = c.createOscillator(); o.type = 'sine'; o.frequency.value = base * m;
      const g = c.createGain();
      g.gain.setValueAtTime(0.09 * level / m, t);
      g.gain.exponentialRampToValueAtTime(0.0001, t + 0.35 + Math.random() * 0.3);
      o.connect(g).connect(this.master); o.start(t); o.stop(t + 0.7);
    }
    const n = this._noiseSrc();
    const f = c.createBiquadFilter(); f.type = 'highpass'; f.frequency.value = 3000;
    const g = c.createGain();
    g.gain.setValueAtTime(0.3 * level, t); g.gain.exponentialRampToValueAtTime(0.0001, t + 0.05);
    n.connect(f).connect(g).connect(this.master); n.start(t); n.stop(t + 0.06);
  }

  zap(level = 0.3) {
    if (!this.ok) return;
    const c = this.ctx, t = c.currentTime;
    const o = c.createOscillator(); o.type = 'square';
    o.frequency.setValueAtTime(1800 + Math.random() * 1500, t);
    o.frequency.exponentialRampToValueAtTime(200, t + 0.08);
    const g = c.createGain();
    g.gain.setValueAtTime(0.05 * level * 3, t); g.gain.exponentialRampToValueAtTime(0.0001, t + 0.1);
    o.connect(g).connect(this.master); o.start(t); o.stop(t + 0.12);
  }

  glass(level = 1) {
    if (!this.ok) return;
    const c = this.ctx, t0 = c.currentTime;
    const n = this._noiseSrc();
    const f = c.createBiquadFilter(); f.type = 'highpass'; f.frequency.value = 2500;
    const g = c.createGain();
    g.gain.setValueAtTime(0.0001, t0); g.gain.exponentialRampToValueAtTime(0.5 * level, t0 + 0.01);
    g.gain.exponentialRampToValueAtTime(0.0001, t0 + 0.9);
    n.connect(f).connect(g).connect(this.master); n.start(t0); n.stop(t0 + 1);
    for (let i = 0; i < 26; i++) {
      const t = t0 + Math.random() * 1.2 * level;
      const o = c.createOscillator(); o.type = 'sine'; o.frequency.value = 2500 + Math.random() * 5500;
      const og = c.createGain();
      og.gain.setValueAtTime(0.0001, t); og.gain.exponentialRampToValueAtTime(0.05, t + 0.003);
      og.gain.exponentialRampToValueAtTime(0.0001, t + 0.15 + Math.random() * 0.3);
      o.connect(og).connect(this.master); o.start(t); o.stop(t + 0.5);
    }
  }

  rumble(duration = 2.5) {
    if (!this.ok) return;
    const c = this.ctx, t = c.currentTime;
    const n = this._noiseSrc();
    const f = c.createBiquadFilter(); f.type = 'lowpass'; f.frequency.value = 140;
    const g = c.createGain();
    g.gain.setValueAtTime(0.0001, t); g.gain.exponentialRampToValueAtTime(0.7, t + duration * 0.7);
    g.gain.exponentialRampToValueAtTime(0.0001, t + duration + 0.3);
    n.connect(f).connect(g).connect(this.master); n.start(t); n.stop(t + duration + 0.4);
  }

  thunder(level = 0.5) {
    if (!this.ok) return;
    const c = this.ctx, t = c.currentTime + 0.4 + Math.random() * 0.5;
    const n = this._noiseSrc();
    const f = c.createBiquadFilter(); f.type = 'lowpass'; f.frequency.value = 180;
    const g = c.createGain();
    g.gain.setValueAtTime(0.0001, t); g.gain.exponentialRampToValueAtTime(0.4 * level, t + 0.3);
    g.gain.exponentialRampToValueAtTime(0.0001, t + 2.5);
    n.connect(f).connect(g).connect(this.master); n.start(t); n.stop(t + 2.6);
  }

  /** Silêncio súbito antes do clarão (corta o vento) e depois o estrondo. */
  hush(dur = 0.25) {
    if (!this.ctx) return;
    const t = this.ctx.currentTime;
    this.master.gain.cancelScheduledValues(t);
    this.master.gain.setValueAtTime(this.muted ? 0 : 0.8, t);
    this.master.gain.linearRampToValueAtTime(this.muted ? 0 : 0.05, t + 0.03);
    this.master.gain.setValueAtTime(this.muted ? 0 : 0.05, t + dur);
    this.master.gain.linearRampToValueAtTime(this.muted ? 0 : 0.8, t + dur + 0.02);
  }
}
