// PAINT — fundos "pintados": céu com nuvens feitas de milhares de pinceladas, textura de pintura,
// piso pintado. Tudo é gerado UMA vez (determinístico, com sementes) em canvases fora da tela.
(function () {
  const U = globalThis.U, G = globalThis.G;
  const { clamp, lerp } = U;
  const W = G.W, H = G.H;
  const TAU = Math.PI * 2;
  const PAINT = { ready: false };

  function hex(c) { const n = parseInt(c.slice(1), 16); return [n >> 16, (n >> 8) & 255, n & 255]; }
  function ramp(stops, k) {
    k = clamp(k);
    for (let i = 0; i < stops.length - 1; i++) {
      const [k0, c0] = stops[i], [k1, c1] = stops[i + 1];
      if (k <= k1) { const u = (k - k0) / (k1 - k0 || 1); const a = hex(c0), b = hex(c1); return `rgb(${Math.round(lerp(a[0], b[0], u))},${Math.round(lerp(a[1], b[1], u))},${Math.round(lerp(a[2], b[2], u))})`; }
    }
    return stops[stops.length - 1][1];
  }
  function dab(c, x, y, w, h, ang, col, a) {
    c.globalAlpha = a; c.fillStyle = col;
    c.beginPath(); c.ellipse(x, y, w, h, ang, 0, TAU); c.fill();
  }

  // ------------------------------------------------------------ nuvens pintadas
  const CLOUD_RAMP = [[0, '#2e2850'], [0.3, '#5d4472'], [0.52, '#a35a78'], [0.72, '#ef8a62'], [0.88, '#ffc48c'], [1, '#fff0d0']];
  const CLOUD_RAMP_DARK = [[0, '#14122a'], [0.35, '#2d2748'], [0.6, '#4d3a63'], [0.85, '#8a4f6a'], [1, '#d77a5a']];
  function cloud(c, r, cx, cy, cw, ch, { n = 1400, sunX = -1, rampS = CLOUD_RAMP, flat = 0.35, dabK = 1 } = {}) {
    // forma: puffs ao longo da largura, base achatada
    const puffs = [];
    const P = 5 + Math.floor(r() * 5);
    for (let i = 0; i < P; i++) {
      const k = (i + 0.5) / P;
      const hh = Math.sin(k * Math.PI) * (0.6 + r() * 0.5);
      puffs.push([cx + (k - 0.5) * cw * 0.9 + (r() - 0.5) * cw * 0.08, cy - hh * ch * 0.45, (0.25 + hh * 0.35 + r() * 0.12) * ch]);
    }
    const pts = [];
    let guard = 0;
    while (pts.length < n && guard++ < n * 6) {
      const p = puffs[Math.floor(r() * P)];
      const a = r() * TAU, d = Math.sqrt(r()) * p[2];
      const x = p[0] + Math.cos(a) * d * 1.25, y = p[1] + Math.sin(a) * d;
      if (y > cy + ch * flat) continue;
      // luz: mais alto + virado para o sol = mais claro; borda externa mais clara (contraluz)
      const top = (cy + ch * flat - y) / (ch * 1.1);
      const side = (x - cx) / cw * sunX;
      const edge = d / p[2];
      const l = clamp(0.18 + top * 0.55 + side * 0.25 + edge * edge * 0.28 + (r() - 0.5) * 0.12);
      pts.push([x, y, l]);
    }
    pts.sort((a, b) => a[2] - b[2]);
    for (const [x, y, l] of pts) {
      const s = (6 + r() * 16) * (ch / 220) * dabK;
      dab(c, x, y, s * (1.6 + r()), s * (0.7 + r() * 0.4), (r() - 0.5) * 0.5, ramp(rampS, l), 0.55 + r() * 0.4);
    }
    c.globalAlpha = 1;
  }

  function buildSky(dark) {
    const cw = Math.round(W * 1.6), chh = Math.round(H * 1.25);
    const cv = G.makeCanvas(cw, chh), c = cv.getContext('2d');
    const r = U.mulberry32(dark ? 4242 : 1717);
    const g = c.createLinearGradient(0, 0, 0, chh);
    if (!dark) { g.addColorStop(0, '#26254f'); g.addColorStop(0.35, '#5a3f72'); g.addColorStop(0.62, '#c75e6a'); g.addColorStop(0.82, '#f6965a'); g.addColorStop(1, '#ffd08a'); }
    else { g.addColorStop(0, '#0d0c1e'); g.addColorStop(0.4, '#221d3e'); g.addColorStop(0.75, '#4a2c50'); g.addColorStop(1, '#8a4a55'); }
    c.fillStyle = g; c.fillRect(0, 0, cw, chh);
    // textura do céu: pinceladas horizontais suaves
    for (let i = 0; i < 2600; i++) {
      const y = r() * chh, x = r() * cw;
      const k = y / chh;
      dab(c, x, y, 30 + r() * 90, 3 + r() * 6, (r() - 0.5) * 0.08, ramp(dark ? CLOUD_RAMP_DARK : [[0, '#2a2858'], [0.4, '#6a4478'], [0.7, '#e2785e'], [1, '#ffd696']], clamp(k + (r() - 0.5) * 0.12)), 0.18);
    }
    // estratos finos perto do horizonte
    for (let i = 0; i < 60; i++) {
      const y = chh * (0.55 + r() * 0.38), x = r() * cw, w = 120 + r() * 380;
      for (let k = 0; k < 40; k++) dab(c, x + (r() - 0.5) * w, y + (r() - 0.5) * 8, 20 + r() * 40, 2 + r() * 3, (r() - 0.5) * 0.04, ramp(dark ? CLOUD_RAMP_DARK : CLOUD_RAMP, 0.55 + r() * 0.4), 0.35);
    }
    // cúmulos (os grandes no fundo primeiro)
    const N = 11;
    for (let i = 0; i < N; i++) {
      const cx = r() * cw, cy = chh * (0.2 + r() * 0.55);
      const sz = 0.5 + (cy / chh) * 0.8;
      cloud(c, r, cx, cy, (300 + r() * 500) * sz, (130 + r() * 160) * sz, { n: 1200, rampS: dark ? CLOUD_RAMP_DARK : CLOUD_RAMP });
    }
    // banco de tempestade (direita)
    for (let i = 0; i < 6; i++) cloud(c, r, cw * (0.62 + i * 0.07), chh * (0.6 - Math.sin(i / 5 * Math.PI) * 0.18), 520, 420, { n: 2200, rampS: CLOUD_RAMP_DARK, flat: 0.45, sunX: -1.4 });
    return cv;
  }

  /** Textura de pintura (grão de pincel) para multiplicar por cima de tudo. */
  function buildGrain() {
    const cv = G.makeCanvas(W, H), c = cv.getContext('2d');
    const r = U.mulberry32(99);
    c.fillStyle = '#808080'; c.fillRect(0, 0, W, H);
    for (let i = 0; i < 26000; i++) {
      const v = Math.floor(100 + r() * 60);
      dab(c, r() * W, r() * H, 4 + r() * 14, 1 + r() * 2.5, (r() - 0.5) * 0.6 + 0.2, `rgb(${v},${v},${v})`, 0.35);
    }
    return cv;
  }

  PAINT.init = () => {
    if (PAINT.ready) return;
    PAINT.skyLit = buildSky(false);
    PAINT.skyDark = buildSky(true);
    PAINT.grain = buildGrain();
    PAINT.ready = true;
  };

  /** Desenha o céu pintado. scroll em px; dark 0..1 mistura com o céu de tempestade. */
  PAINT.sky = (ctx, t, { scroll = 0, dark = 0, y = 0, zoom = 1, push = 0 } = {}) => {
    PAINT.init();
    const cw = PAINT.skyLit.width, ch = PAINT.skyLit.height;
    const x = -(((scroll + t * 12) % (cw - W)) + (cw - W)) % (cw - W);
    const draw = (img, a) => {
      if (a <= 0) return;
      ctx.save(); ctx.globalAlpha = a;
      if (push > 0) {
        // empurrão: o céu inteiro "estica" para fora do centro
        const s = 1 + push * 0.35;
        ctx.translate(W / 2, H * 0.35); ctx.scale(s, s); ctx.translate(-W / 2, -H * 0.35);
      }
      ctx.translate(W / 2, H / 2); ctx.scale(zoom, zoom); ctx.translate(-W / 2, -H / 2);
      ctx.drawImage(img, x, y - (ch - H) * 0.5, cw, ch);
      ctx.restore();
    };
    draw(PAINT.skyLit, 1);
    draw(PAINT.skyDark, dark);
  };

  PAINT.texture = (ctx, a = 0.22) => {
    PAINT.init();
    ctx.save(); ctx.globalCompositeOperation = 'overlay'; ctx.globalAlpha = a;
    ctx.drawImage(PAINT.grain, 0, 0, W, H);
    ctx.restore();
  };

  PAINT.ramp = ramp;
  PAINT.dab = dab;
  globalThis.PAINT = PAINT;
})();
