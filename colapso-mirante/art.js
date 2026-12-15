// ARTE — paleta, primitivas de tinta/cel, efeitos (brilho, linhas de velocidade, arcos, rachaduras,
// lâminas, blocos, cacos, fumaça, poeira) e os cenários (céu, torre, cidade, terraço).
// Tudo é função pura de t + sementes (sem Math.random), para que qualquer quadro saia igual.
(function () {
  const U = globalThis.U, G = globalThis.G;
  const { clamp, lerp } = U;
  const W = G.W, H = G.H;
  const TAU = Math.PI * 2;
  const h = (...a) => U.hash(...a);
  const hs = (...a) => U.hash(...a) * 2 - 1;

  const C = {
    ink: '#1a0f1f',
    skyTop: '#241845', skyMid: '#9a3567', skyLow: '#ff7b3a', horizon: '#ffcf7a', sun: '#fff4d6',
    storm: '#3a2d55', storm2: '#2a2142', stormRim: '#ff9d63',
    haze: '#8a3d5a', city: '#3b2440', cityLit: '#ffb15c',
    floor: '#a08a8e', floorShade: '#6f5a6f', floorLit: '#e0b39d', floorLine: '#5e4a5e',
    steel: '#3a3148', steelLit: '#ff9a62',
    glass: 'rgba(170,215,255,0.20)', glassEdge: 'rgba(255,230,200,0.7)',
    gold: '#ffcc4d', goldDeep: '#ff8a1c', white: '#fffdf6',
    kE: '#7fe8ff', kCore: '#f2feff',          // energia de Kael
    vE: '#b066ff', vCore: '#f1e4ff',          // energia de Vex
  };

  // ------------------------------------------------------------ primitivas
  function path(ctx, pts, close = true) {
    ctx.beginPath();
    ctx.moveTo(pts[0][0], pts[0][1]);
    for (let i = 1; i < pts.length; i++) ctx.lineTo(pts[i][0], pts[i][1]);
    if (close) ctx.closePath();
  }
  // curva suave por pontos (Catmull-Rom → Bézier)
  function smoothPath(ctx, pts, close = true) {
    const n = pts.length;
    ctx.beginPath();
    ctx.moveTo(pts[0][0], pts[0][1]);
    const P = (i) => pts[close ? (i + n) % n : clamp(i, 0, n - 1)];
    const last = close ? n : n - 1;
    for (let i = 0; i < last; i++) {
      const p0 = P(i - 1), p1 = P(i), p2 = P(i + 1), p3 = P(i + 2);
      ctx.bezierCurveTo(p1[0] + (p2[0] - p0[0]) / 6, p1[1] + (p2[1] - p0[1]) / 6, p2[0] - (p3[0] - p1[0]) / 6, p2[1] - (p3[1] - p1[1]) / 6, p2[0], p2[1]);
    }
    if (close) ctx.closePath();
  }
  function inked(ctx, fill, lw, ink = C.ink) {
    if (fill) { ctx.fillStyle = fill; ctx.fill(); }
    if (lw > 0) { ctx.lineJoin = 'round'; ctx.lineCap = 'round'; ctx.lineWidth = lw; ctx.strokeStyle = ink; ctx.stroke(); }
  }
  /** Constrói um Path2D com as mesmas funções de desenho (beginPath vira no-op). */
  function mk(build) {
    const p = new Path2D();
    p.beginPath = () => {};
    p.fill = p.stroke = () => {};
    build(p);
    return p;
  }
  /** Forma com sombreamento cel: base + sombra (área não coberta pela forma deslocada) + luz de borda + contorno. */
  function cel(ctx, shape, { fill, shade, lit, lw = 4, off = [0, 0], litOff = null, ink = C.ink, alpha = 1 }) {
    const p = typeof shape === 'function' ? mk(shape) : shape;
    ctx.save();
    ctx.globalAlpha *= alpha;
    ctx.fillStyle = fill; ctx.fill(p);
    if (shade || (lit && litOff)) {
      ctx.clip(p);
      const sh = (o) => { const q = new Path2D(); q.addPath(p, new DOMMatrix().translate(o[0], o[1])); return q; };
      if (lit && litOff) { ctx.fillStyle = lit; ctx.fillRect(-1e4, -1e4, 2e4, 2e4); ctx.fillStyle = shade || fill; ctx.fill(sh(litOff)); }
      else if (shade) { ctx.fillStyle = shade; ctx.fillRect(-1e4, -1e4, 2e4, 2e4); }
      if (shade) {
        ctx.save();
        if (lit && litOff) ctx.clip(sh(litOff));
        ctx.fillStyle = fill; ctx.fill(sh(off));
        ctx.restore();
      }
    }
    ctx.restore();
    if (lw > 0) {
      ctx.save(); ctx.globalAlpha *= alpha;
      ctx.lineJoin = 'round'; ctx.lineCap = 'round'; ctx.lineWidth = lw; ctx.strokeStyle = ink; ctx.stroke(p);
      ctx.restore();
    }
    return p;
  }
  /** Cápsula afunilada de a até b (membros). */
  function capsule(ctx, a, b, w1, w2) {
    const dx = b[0] - a[0], dy = b[1] - a[1], L = Math.hypot(dx, dy) || 1e-6;
    const nx = -dy / L, ny = dx / L;
    const ang = Math.atan2(dy, dx);
    ctx.beginPath();
    ctx.moveTo(a[0] + nx * w1, a[1] + ny * w1);
    ctx.lineTo(b[0] + nx * w2, b[1] + ny * w2);
    ctx.arc(b[0], b[1], w2, ang + Math.PI / 2, ang - Math.PI / 2, true);
    ctx.lineTo(a[0] - nx * w1, a[1] - ny * w1);
    ctx.arc(a[0], a[1], w1, ang - Math.PI / 2, ang + Math.PI / 2, true);
    ctx.closePath();
  }
  /** Fita afunilada por uma polilinha (cachecol, abas, rabo de cavalo). */
  function ribbon(ctx, pts, w0, w1, taper = (k) => k) {
    const L = [], R = [];
    for (let i = 0; i < pts.length; i++) {
      const a = pts[Math.max(0, i - 1)], b = pts[Math.min(pts.length - 1, i + 1)];
      const dx = b[0] - a[0], dy = b[1] - a[1], l = Math.hypot(dx, dy) || 1e-6;
      const w = lerp(w0, w1, taper(i / (pts.length - 1)));
      L.push([pts[i][0] - (dy / l) * w, pts[i][1] + (dx / l) * w]);
      R.push([pts[i][0] + (dy / l) * w, pts[i][1] - (dx / l) * w]);
    }
    smoothPath(ctx, [...L, ...R.reverse()], true);
  }

  // ------------------------------------------------------------ brilho
  function glow(ctx, x, y, r, color, a = 1) {
    if (r <= 0 || a <= 0) return;
    ctx.save();
    ctx.globalCompositeOperation = 'lighter';
    const g = ctx.createRadialGradient(x, y, 0, x, y, r);
    g.addColorStop(0, color); g.addColorStop(0.35, color); g.addColorStop(1, 'rgba(0,0,0,0)');
    ctx.globalAlpha = clamp(a) * 0.55;
    ctx.fillStyle = g;
    ctx.fillRect(x - r, y - r, 2 * r, 2 * r);
    ctx.globalAlpha = clamp(a);
    const g2 = ctx.createRadialGradient(x, y, 0, x, y, r * 0.3);
    g2.addColorStop(0, '#ffffff'); g2.addColorStop(1, 'rgba(255,255,255,0)');
    ctx.fillStyle = g2;
    ctx.fillRect(x - r * 0.3, y - r * 0.3, r * 0.6, r * 0.6);
    ctx.restore();
  }
  /** Traço luminoso (núcleo branco + halo colorido). */
  function lightStroke(ctx, pts, color, w, a = 1, smooth = false) {
    if (pts.length < 2 || a <= 0) return;
    ctx.save();
    ctx.globalCompositeOperation = 'lighter';
    ctx.lineCap = 'round'; ctx.lineJoin = 'round';
    for (const [ww, al, col] of [[w * 4, 0.16, color], [w * 2, 0.35, color], [w, 0.9, color], [w * 0.4, 1, '#ffffff']]) {
      ctx.globalAlpha = al * a; ctx.strokeStyle = col; ctx.lineWidth = ww;
      smooth ? smoothPath(ctx, pts, false) : path(ctx, pts, false);
      ctx.stroke();
    }
    ctx.restore();
  }
  /** Arco elétrico irregular entre a e b (forma muda a cada 2 quadros). */
  function arc(ctx, a, b, color, w, seed, t, a0 = 1) {
    const fr = Math.floor(t * 15);
    const pts = [];
    const n = 9;
    const dx = b[0] - a[0], dy = b[1] - a[1], L = Math.hypot(dx, dy);
    for (let i = 0; i <= n; i++) {
      const k = i / n, j = (i === 0 || i === n) ? 0 : hs(seed, i, fr) * L * 0.18;
      pts.push([a[0] + dx * k - (dy / L) * j, a[1] + dy * k + (dx / L) * j]);
    }
    lightStroke(ctx, pts, color, w, a0);
  }

  // ------------------------------------------------------------ linhas de velocidade
  /** Linhas radiais (foco no centro) — trocam a cada 2 quadros, como no anime. */
  function radialLines(ctx, cx, cy, amt, { color = '#ffffff', n = 90, inner = 0.35, seed = 1, t = 0, dark = false } = {}) {
    if (amt <= 0) return;
    const fr = Math.floor(t * 15);
    const R = Math.hypot(W, H);
    ctx.save();
    ctx.fillStyle = color;
    ctx.globalAlpha = clamp(amt) * (dark ? 0.85 : 0.6);
    for (let i = 0; i < n; i++) {
      if (h(seed, i, fr) > 0.62) continue;
      const a = (i / n) * TAU + hs(seed, i, fr + 7) * 0.03;
      const w = 0.004 + h(seed, i, fr, 3) * 0.012;
      const r0 = R * (inner + h(seed, i, fr, 5) * 0.25);
      ctx.beginPath();
      ctx.moveTo(cx + Math.cos(a) * r0, cy + Math.sin(a) * r0);
      ctx.lineTo(cx + Math.cos(a - w) * R, cy + Math.sin(a - w) * R);
      ctx.lineTo(cx + Math.cos(a + w) * R, cy + Math.sin(a + w) * R);
      ctx.closePath(); ctx.fill();
    }
    ctx.restore();
  }
  /** Linhas paralelas (travelling lateral). */
  function streaks(ctx, amt, { dir = 1, color = 'rgba(255,255,255,0.8)', n = 40, seed = 3, t = 0, y0 = 0, y1 = H } = {}) {
    if (amt <= 0) return;
    const fr = Math.floor(t * 15);
    ctx.save();
    ctx.fillStyle = color;
    ctx.globalAlpha = clamp(amt);
    for (let i = 0; i < n; i++) {
      const y = lerp(y0, y1, h(seed, i, fr));
      const len = W * (0.15 + h(seed, i, fr, 2) * 0.5);
      const x = (h(seed, i, fr, 3) * 1.4 - 0.2) * W;
      const th = 1 + h(seed, i, fr, 4) * 4;
      ctx.beginPath();
      ctx.moveTo(x, y - th); ctx.lineTo(x + len * dir, y); ctx.lineTo(x, y + th); ctx.closePath();
      ctx.fill();
    }
    ctx.restore();
  }

  // ------------------------------------------------------------ céu
  function sky(ctx, t, { dark = 0, push = 0, pushX = W / 2, pushY = H * 0.35, horizonY = H * 0.62, sunX = W * 0.18, storm = 1, lightning = 0, flash = 0, scroll = 0, zoom = 1 } = {}) {
    const g = ctx.createLinearGradient(0, horizonY - H * 1.1 * zoom, 0, horizonY + 40);
    g.addColorStop(0, C.skyTop); g.addColorStop(0.45, C.skyMid); g.addColorStop(0.82, C.skyLow); g.addColorStop(1, C.horizon);
    ctx.fillStyle = g; ctx.fillRect(0, 0, W, H);
    // sol
    const sy = horizonY - 34 * zoom;
    for (const [r, a] of [[600, 0.25], [300, 0.35], [140, 0.5]]) glow(ctx, sunX, sy, r * zoom, '#ffb35a', a);
    ctx.save(); ctx.fillStyle = C.sun; ctx.beginPath(); ctx.arc(sunX, sy, 46 * zoom, 0, TAU); ctx.fill(); ctx.restore();
    // raios de sol (god rays)
    ctx.save(); ctx.globalCompositeOperation = 'lighter'; ctx.globalAlpha = 0.06 * (1 - dark);
    for (let i = 0; i < 9; i++) {
      const a = -Math.PI / 2 + (i - 4) * 0.22 + Math.sin(t * 0.3 + i) * 0.02;
      ctx.fillStyle = '#ffc78a';
      ctx.beginPath(); ctx.moveTo(sunX, sy);
      ctx.lineTo(sunX + Math.cos(a - 0.04) * 2200, sy + Math.sin(a - 0.04) * 2200);
      ctx.lineTo(sunX + Math.cos(a + 0.04) * 2200, sy + Math.sin(a + 0.04) * 2200); ctx.fill();
    }
    ctx.restore();
    // nuvens finas pintadas (faixas horizontais), empurradas pela onda de pressão
    for (let i = 0; i < 26; i++) {
      const r1 = h(11, i), r2 = h(12, i), r3 = h(13, i);
      let x = ((r1 * 1.4 - 0.2) * W + t * (8 + r3 * 14) * zoom + scroll * (0.3 + r3)) % (W * 1.4) - W * 0.2;
      let y = horizonY - (0.08 + r2 * r2 * 0.85) * H * zoom;
      const w = (180 + r3 * 420) * zoom, hh = (10 + r3 * 26) * zoom;
      if (push > 0) {
        const dx = x - pushX, dy = y - pushY, d = Math.hypot(dx, dy) || 1;
        const k = push * 1400 / (1 + d / 600);
        x += (dx / d) * k; y += (dy / d) * k * 0.6;
      }
      const lit = 1 - clamp((horizonY - y) / (H * 0.9));
      cloudStreak(ctx, x, y, w, hh, i, lit, dark);
    }
    // tempestade no horizonte (direita)
    if (storm > 0) stormBank(ctx, t, horizonY, { dark, lightning, push, pushX, pushY, zoom, storm });
    if (flash > 0) { ctx.fillStyle = `rgba(255,252,245,${clamp(flash)})`; ctx.fillRect(0, 0, W, H); }
  }
  function cloudStreak(ctx, x, y, w, hh, seed, lit, dark) {
    const base = mix3('#6b2f63', '#ff9d6b', lit);
    const top = mix3('#b5487a', '#ffd9a3', lit);
    ctx.save();
    ctx.globalAlpha = 0.85 * (1 - dark * 0.5);
    ctx.fillStyle = base;
    blob(ctx, x, y, w, hh, seed);
    ctx.fill();
    ctx.fillStyle = top;
    blob(ctx, x + w * 0.04, y - hh * 0.35, w * 0.8, hh * 0.55, seed + 50);
    ctx.fill();
    ctx.restore();
  }
  function blob(ctx, x, y, w, hh, seed) {
    const pts = [];
    const n = 12;
    for (let i = 0; i < n; i++) {
      const a = (i / n) * TAU;
      const r = 1 + hs(seed, i) * 0.25;
      pts.push([x + Math.cos(a) * w * 0.5 * r, y + Math.sin(a) * hh * 0.5 * (a > 0 && a < Math.PI ? 0.6 : 1.2) * r]);
    }
    smoothPath(ctx, pts, true);
  }
  function stormBank(ctx, t, horizonY, { dark, lightning, push, pushX, pushY, zoom, storm }) {
    const x0 = W * 0.48;
    ctx.save();
    ctx.globalAlpha = storm;
    // corpo da tempestade: cúmulos empilhados
    const puffs = [];
    for (let i = 0; i < 34; i++) {
      const k = i / 33;
      let x = x0 + k * W * 0.62 + hs(21, i) * 40;
      let y = horizonY - (40 + Math.sin(k * Math.PI) * 300 * (0.6 + 0.4 * h(22, i)) + h(23, i) * 80) * zoom;
      const r = (70 + h(24, i) * 110) * zoom * (0.7 + Math.sin(k * Math.PI) * 0.6);
      if (push > 0) { const dx = x - pushX, dy = y - pushY, d = Math.hypot(dx, dy) || 1; const kk = push * 900 / (1 + d / 700); x += (dx / d) * kk; y += (dy / d) * kk * 0.5; }
      puffs.push([x, y + Math.sin(t * 0.4 + i) * 3, r]);
    }
    const body = new Path2D();
    for (const [x, y, r] of puffs) { body.moveTo(x + r, y); body.arc(x, y, r, 0, TAU); }
    body.rect(x0 - 50, horizonY - 60 * zoom, W, 400);
    ctx.fillStyle = C.storm2; ctx.fill(body);
    ctx.save(); ctx.clip(body);
    // borda iluminada (crescente estreita no alto/esquerda de cada volume)
    const shifted = new Path2D(); shifted.addPath(body, new DOMMatrix().translate(9 * zoom, 14 * zoom));
    ctx.globalAlpha = 0.85 * storm * (1 - dark * 0.6);
    ctx.fillStyle = C.stormRim; ctx.fillRect(x0 - 400, 0, W + 400, H);
    ctx.globalAlpha = 1;
    ctx.fillStyle = C.storm2; ctx.fill(shifted);
    ctx.fillStyle = '#4a3a68';
    ctx.beginPath();
    for (const [x, y, r] of puffs) { ctx.moveTo(x - r * 0.2 + 9 * zoom + r * 0.75, y - r * 0.25 + 14 * zoom); ctx.arc(x - r * 0.2 + 9 * zoom, y - r * 0.25 + 14 * zoom, r * 0.75, 0, TAU); }
    ctx.fill();
    // base escura (chuva ao longe)
    const gb = ctx.createLinearGradient(0, horizonY - 140 * zoom, 0, horizonY);
    gb.addColorStop(0, 'rgba(20,14,36,0)'); gb.addColorStop(1, 'rgba(20,14,36,0.75)');
    ctx.globalAlpha = 1; ctx.fillStyle = gb; ctx.fillRect(x0 - 60, horizonY - 140 * zoom, W, 140 * zoom);
    ctx.restore();
    ctx.restore();
    // relâmpago interno
    if (lightning > 0) {
      const i = Math.floor(h(31, Math.floor(t * 2)) * puffs.length);
      const [x, y, r] = puffs[i];
      glow(ctx, x, y, r * 3, '#b7c4ff', lightning * 0.8);
      const pts = [[x, y]];
      for (let k = 1; k < 8; k++) pts.push([x + hs(32, k, Math.floor(t * 8)) * 40 * zoom, y + k * 34 * zoom]);
      lightStroke(ctx, pts, '#c9d4ff', 3 * zoom, lightning);
    }
  }
  function mix3(a, b, k) {
    const A = parseInt(a.slice(1), 16), B = parseInt(b.slice(1), 16);
    const r = Math.round(lerp(A >> 16, B >> 16, k)), g = Math.round(lerp((A >> 8) & 255, (B >> 8) & 255, k)), bb = Math.round(lerp(A & 255, B & 255, k));
    return `rgb(${r},${g},${bb})`;
  }

  // ------------------------------------------------------------ cidade e torres ao longe
  function city(ctx, t, horizonY, { zoom = 1, shift = 0, dark = 0 } = {}) {
    // bruma
    const g = ctx.createLinearGradient(0, horizonY - 30, 0, H);
    g.addColorStop(0, '#ff9a5c'); g.addColorStop(0.25, C.haze); g.addColorStop(1, '#3a1d36');
    ctx.fillStyle = g; ctx.fillRect(-W, horizonY - 2, W * 3, H * 3);
    // torres distantes (silhuetas com borda de sol)
    for (let layer = 0; layer < 3; layer++) {
      const n = 22 - layer * 5;
      for (let i = 0; i < n; i++) {
        const r1 = h(40 + layer, i), r2 = h(50 + layer, i), r3 = h(60 + layer, i);
        const x = (((r1 * 1.3 - 0.15) * W + shift * (0.2 + layer * 0.25)) % (W * 1.3)) - W * 0.1;
        const w = (30 + r2 * 70) * zoom * (1 + layer * 0.5);
        const top = horizonY + (20 - layer * 60 - r3 * (60 + layer * 90)) * zoom;
        const col = layer === 0 ? '#9a4a68' : layer === 1 ? '#6a3258' : '#432447';
        ctx.fillStyle = col;
        ctx.fillRect(x, top, w, H * 3);
        ctx.fillStyle = 'rgba(255,170,100,0.55)';
        ctx.fillRect(x, top, Math.max(2, w * 0.12), H * 3); // borda iluminada pelo sol (esquerda)
        if (layer === 2) { // janelas acesas
          ctx.fillStyle = C.cityLit;
          for (let k = 0; k < 10; k++) if (h(70, i, k) > 0.65) ctx.fillRect(x + w * (0.2 + h(71, i, k) * 0.6), top + 14 + k * 18 * zoom, 4 * zoom, 6 * zoom);
          if (h(72, i) > 0.5) glow(ctx, x + w / 2, top - 4, 10, '#ff3030', 0.6 + 0.4 * Math.sin(t * 3 + i));
        }
      }
    }
  }

  // ------------------------------------------------------------ efeitos de matéria
  /** Rachadura ramificada (cresce com k). */
  function crack(ctx, x, y, size, k, seed, { glowCol = null, persp = 1, a = 1 } = {}) {
    if (k <= 0) return;
    const segs = [];
    const branch = (px, py, ang, len, w, depth, s) => {
      const n = 4;
      for (let i = 0; i < n; i++) {
        ang += hs(seed, s, i) * 0.7;
        const l = len / n;
        const nx = px + Math.cos(ang) * l, ny = py + Math.sin(ang) * l * persp;
        segs.push([px, py, nx, ny, w * (1 - i / n * 0.6), (s % 7 + i) / 12]);
        if (depth > 0 && h(seed, s, i, 9) < 0.4) branch(nx, ny, ang + hs(seed, s, i, 2) * 1.3, len * 0.5, w * 0.6, depth - 1, s * 3 + i + 1);
        px = nx; py = ny;
      }
    };
    const arms = 6;
    for (let i = 0; i < arms; i++) branch(x, y, (i / arms) * TAU + hs(seed, i, 77) * 0.5, size * (0.6 + h(seed, i, 78) * 0.6), Math.max(1.5, size * 0.035), 2, i + 1);
    ctx.save();
    ctx.lineCap = 'round';
    for (const [x0, y0, x1, y1, w, d] of segs) {
      const kk = clamp((k - d * 0.5) / 0.5);
      if (kk <= 0) continue;
      const ex = lerp(x0, x1, kk), ey = lerp(y0, y1, kk);
      ctx.globalAlpha = a;
      ctx.strokeStyle = C.ink; ctx.lineWidth = w;
      ctx.beginPath(); ctx.moveTo(x0, y0); ctx.lineTo(ex, ey); ctx.stroke();
      if (glowCol) { ctx.globalCompositeOperation = 'lighter'; ctx.globalAlpha = a * clamp(1.4 - k); ctx.strokeStyle = glowCol; ctx.lineWidth = w * 0.5; ctx.stroke(); ctx.globalCompositeOperation = 'source-over'; }
    }
    ctx.restore();
  }

  /** Lâmina metálica vista de lado (comprimento L, ângulo ang). */
  function blade(ctx, x, y, ang, L, { a = 1, trail = 0, col = C.vE } = {}) {
    ctx.save();
    ctx.translate(x, y); ctx.rotate(ang);
    if (trail > 0) {
      ctx.save(); ctx.globalCompositeOperation = 'lighter';
      const g = ctx.createLinearGradient(-L * 0.5 - trail, 0, -L * 0.3, 0);
      g.addColorStop(0, 'rgba(176,102,255,0)'); g.addColorStop(1, 'rgba(210,170,255,0.75)');
      ctx.fillStyle = g; ctx.globalAlpha = a;
      ctx.beginPath(); ctx.moveTo(-L * 0.5 - trail, 0); ctx.lineTo(-L * 0.3, -L * 0.06); ctx.lineTo(-L * 0.3, L * 0.06); ctx.fill();
      ctx.restore();
    }
    ctx.globalAlpha = a;
    const w = L * 0.075;
    const shape = (c) => { c.beginPath(); c.moveTo(L * 0.5, 0); c.lineTo(L * 0.05, -w); c.lineTo(-L * 0.5, -w * 0.5); c.lineTo(-L * 0.5, w * 0.5); c.lineTo(L * 0.05, w); c.closePath(); };
    shape(ctx); ctx.fillStyle = '#c9cde3'; ctx.fill();
    ctx.save(); shape(ctx); ctx.clip();
    ctx.fillStyle = '#7d7f9e'; ctx.fillRect(-L, 0, L * 2, w * 2);
    ctx.fillStyle = '#ffffff'; ctx.fillRect(-L * 0.4, -w * 0.45, L * 0.8, w * 0.22);
    ctx.restore();
    shape(ctx); inked(ctx, null, Math.max(1.5, L * 0.02));
    ctx.globalCompositeOperation = 'lighter';
    ctx.strokeStyle = col; ctx.globalAlpha = a * 0.6; ctx.lineWidth = Math.max(1, L * 0.012);
    ctx.beginPath(); ctx.moveTo(-L * 0.5, 0); ctx.lineTo(L * 0.45, 0); ctx.stroke();
    ctx.restore();
  }

  /** Bloco de pedra/metal flutuante com aura violeta. */
  function rock(ctx, x, y, r, rot, seed, { aura = 0.5, metal = false, lw = 4, dark = 0 } = {}) {
    const n = 7;
    const pts = [];
    for (let i = 0; i < n; i++) {
      const a = (i / n) * TAU + hs(seed, i) * 0.25 + rot;
      const rr = r * (0.78 + h(seed, i, 1) * 0.35);
      pts.push([x + Math.cos(a) * rr, y + Math.sin(a) * rr * 0.85]);
    }
    if (aura > 0) glow(ctx, x, y, r * 1.8, 'rgba(176,102,255,0.6)', aura * 0.5);
    const base = metal ? '#6f7c98' : '#6c6272', sh = metal ? '#3e4660' : '#3f3548', lit = metal ? '#d9c0b0' : '#d29a82';
    cel(ctx, (c) => path(c, pts), { fill: base, shade: sh, off: [-r * 0.28, -r * 0.3], lit, litOff: [r * 0.12, r * 0.14], lw });
    // faceta clara
    ctx.save(); ctx.globalAlpha = 0.35; ctx.fillStyle = '#ffffff';
    path(ctx, [pts[0], pts[1], [x, y]]); ctx.fill(); ctx.restore();
    // veios violeta
    if (aura > 0) {
      ctx.save(); ctx.globalCompositeOperation = 'lighter'; ctx.strokeStyle = C.vE; ctx.globalAlpha = aura * 0.8; ctx.lineWidth = Math.max(1, r * 0.04);
      ctx.beginPath(); ctx.moveTo(pts[2][0] * 0.5 + x * 0.5, pts[2][1] * 0.5 + y * 0.5); ctx.lineTo(x + hs(seed, 5) * r * 0.2, y); ctx.lineTo(pts[5][0] * 0.6 + x * 0.4, pts[5][1] * 0.6 + y * 0.4); ctx.stroke();
      ctx.restore();
    }
  }

  /** Caco de vidro triangular que reflete o céu; `gold` 0..1 o transforma em faísca dourada. */
  function shard(ctx, x, y, s, rot, seed, gold = 0, a = 1) {
    if (s <= 0.5 || a <= 0) return;
    const pts = [];
    for (let i = 0; i < 3; i++) {
      const ang = rot + (i / 3) * TAU + hs(seed, i) * 0.6;
      pts.push([x + Math.cos(ang) * s * (0.6 + h(seed, i, 2) * 0.6), y + Math.sin(ang) * s * (0.4 + h(seed, i, 3) * 0.8)]);
    }
    const glint = Math.pow(Math.max(0, Math.sin(rot * 2.3 + seed)), 6);
    ctx.save();
    ctx.globalAlpha = a * (1 - gold * 0.6);
    path(ctx, pts);
    ctx.fillStyle = glint > 0.3 ? '#fff2d8' : (seed % 3 ? 'rgba(190,225,255,0.55)' : 'rgba(255,170,120,0.55)');
    ctx.fill();
    ctx.lineWidth = Math.max(1, s * 0.06); ctx.strokeStyle = 'rgba(255,255,255,0.9)'; ctx.stroke();
    ctx.restore();
    if (gold > 0) {
      ctx.save(); ctx.globalCompositeOperation = 'lighter'; ctx.globalAlpha = a * gold;
      path(ctx, pts); ctx.fillStyle = C.gold; ctx.fill();
      ctx.restore();
      glow(ctx, x, y, s * (1.5 + gold * 2.5), 'rgba(255,190,60,0.9)', a * gold);
    }
  }

  /** Estrela de 4 pontas (faísca, brilho no olho). */
  function sparkle(ctx, x, y, r, a = 1, col = '#ffffff', rot = 0) {
    if (a <= 0 || r <= 0) return;
    ctx.save(); ctx.globalCompositeOperation = 'lighter'; ctx.globalAlpha = clamp(a);
    ctx.translate(x, y); ctx.rotate(rot); ctx.fillStyle = col;
    ctx.beginPath();
    for (let i = 0; i < 8; i++) { const ang = (i / 8) * TAU; const rr = i % 2 ? r * 0.18 : r; ctx.lineTo(Math.cos(ang) * rr, Math.sin(ang) * rr); }
    ctx.closePath(); ctx.fill();
    ctx.restore();
  }

  /** Nuvem de fumaça/poeira em cel (bolhas com sombra). */
  function puff(ctx, x, y, r, seed, { col = '#cdb7b8', shade = '#8f7884', a = 1, lw = 3, lit = null } = {}) {
    if (r <= 1 || a <= 0) return;
    const bubbles = [];
    for (let i = 0; i < 6; i++) {
      const ang = (i / 6) * TAU + hs(seed, i) * 0.5;
      const d = r * (0.35 + h(seed, i, 1) * 0.3);
      bubbles.push([x + Math.cos(ang) * d, y + Math.sin(ang) * d * 0.7, r * (0.45 + h(seed, i, 2) * 0.3)]);
    }
    bubbles.push([x, y, r * 0.6]);
    const build = (c) => { c.beginPath(); for (const [bx, by, br] of bubbles) { c.moveTo(bx + br, by); c.arc(bx, by, br, 0, TAU); } };
    ctx.save();
    ctx.globalAlpha = a;
    build(ctx); ctx.fillStyle = col; ctx.fill();
    ctx.save(); build(ctx); ctx.clip();
    ctx.fillStyle = shade; ctx.beginPath();
    for (const [bx, by, br] of bubbles) { ctx.moveTo(bx + br * 1.05 + r * 0.25, by + r * 0.3); ctx.arc(bx + r * 0.25, by + r * 0.3, br * 1.05, 0, TAU); }
    ctx.fill();
    if (lit) { ctx.fillStyle = lit; ctx.beginPath(); for (const [bx, by, br] of bubbles) { ctx.moveTo(bx - r * 0.2 + br * 0.5, by - r * 0.25); ctx.arc(bx - r * 0.2, by - r * 0.25, br * 0.5, 0, TAU); } ctx.fill(); }
    ctx.restore();
    if (lw > 0) { ctx.globalAlpha = a * 0.5; build(ctx); ctx.lineWidth = lw; ctx.strokeStyle = C.ink; ctx.stroke(); }
    ctx.restore();
  }

  /** Anel de poeira no chão (elipse de nuvens que se expande). */
  function dustRing(ctx, x, y, k, R, seed, { persp = 0.28, col = '#d8c1b8', shade = '#957d88', lw = 0 } = {}) {
    if (k <= 0 || k >= 1) return;
    const rr = R * (0.15 + 0.85 * (1 - Math.pow(1 - k, 3)));
    const a = 1 - k * k;
    const n = 18;
    for (let i = 0; i < n; i++) {
      const ang = (i / n) * TAU + hs(seed, i) * 0.1;
      const px = x + Math.cos(ang) * rr, py = y + Math.sin(ang) * rr * persp;
      puff(ctx, px, py, R * (0.09 + h(seed, i) * 0.05) * (0.6 + k), seed * 31 + i, { col, shade, a, lw });
    }
  }

  /** Cabo de energia balançando (catenária com balanço por vento). */
  function cable(ctx, x0, y0, len, t, seed, { lw = 4, wind = 1, loose = true, x1 = null, y1 = null, sparks = true } = {}) {
    const pts = [];
    const n = 14;
    for (let i = 0; i <= n; i++) {
      const k = i / n;
      if (!loose) {
        const x = lerp(x0, x1, k), y = lerp(y0, y1, k) + Math.sin(k * Math.PI) * len * 0.2 + Math.sin(t * 1.7 + seed) * 10 * Math.sin(k * Math.PI) * wind;
        pts.push([x, y]);
      } else {
        const sway = (Math.sin(t * 1.6 + seed + k * 2.2) * 0.35 + Math.sin(t * 3.1 + seed * 2 + k * 4) * 0.12) * k * k * wind;
        pts.push([x0 + Math.sin(sway) * len * k + k * k * 30 * wind, y0 + Math.cos(sway) * len * k]);
      }
    }
    smoothPath(ctx, pts, false);
    ctx.lineWidth = lw; ctx.strokeStyle = C.ink; ctx.lineCap = 'round'; ctx.stroke();
    if (loose && sparks) {
      const e = pts[pts.length - 1];
      const fl = h(seed, Math.floor(t * 10));
      if (fl > 0.55) {
        glow(ctx, e[0], e[1], 30 + fl * 30, 'rgba(140,200,255,0.9)', fl);
        for (let i = 0; i < 4; i++) {
          const a = hs(seed, i, Math.floor(t * 10)) * Math.PI;
          lightStroke(ctx, [e, [e[0] + Math.cos(a) * 25, e[1] + Math.abs(Math.sin(a)) * 25]], '#bfe2ff', 1.5, fl);
        }
      }
    }
    return pts;
  }

  // ------------------------------------------------------------ partículas (determinísticas)
  /** Rajada de faíscas: n linhas que saem de (x,y) e caem com gravidade. */
  function sparkBurst(ctx, x, y, age, { n = 30, seed = 1, speed = 900, life = 0.7, col = C.gold, grav = 1500, up = 0.4, len = 0.035, w = 3 } = {}) {
    if (age < 0 || age > life * 1.6) return;
    ctx.save(); ctx.globalCompositeOperation = 'lighter'; ctx.lineCap = 'round';
    for (let i = 0; i < n; i++) {
      const lf = life * (0.5 + h(seed, i, 1) * 0.8);
      if (age > lf) continue;
      const a = hs(seed, i) * Math.PI - Math.PI / 2 - up * 0.0;
      const ang = -Math.PI / 2 + hs(seed, i, 2) * Math.PI * (1 - up * 0.5);
      const sp = speed * (0.3 + h(seed, i, 3) * 0.9);
      const vx = Math.cos(ang) * sp, vy = Math.sin(ang) * sp;
      const px = x + vx * age, py = y + vy * age + 0.5 * grav * age * age;
      const tx = px - vx * len, ty = py - (vy + grav * age) * len;
      const k = 1 - age / lf;
      ctx.globalAlpha = k; ctx.strokeStyle = col; ctx.lineWidth = w * (0.5 + k);
      ctx.beginPath(); ctx.moveTo(tx, ty); ctx.lineTo(px, py); ctx.stroke();
      ctx.strokeStyle = '#ffffff'; ctx.lineWidth = w * 0.4;
      ctx.beginPath(); ctx.moveTo(lerp(tx, px, 0.5), lerp(ty, py, 0.5)); ctx.lineTo(px, py); ctx.stroke();
      void a;
    }
    ctx.restore();
  }
  /** Brasas/partículas subindo ou caindo continuamente numa área. */
  function embers(ctx, t, { n = 60, seed = 5, x0 = 0, x1 = W, y0 = 0, y1 = H, vy = -60, vx = 20, col = '#ffb347', size = 3, a = 1 } = {}) {
    if (a <= 0) return;
    ctx.save(); ctx.globalCompositeOperation = 'lighter';
    for (let i = 0; i < n; i++) {
      const span = y1 - y0;
      const ph = h(seed, i);
      const yy = y0 + (((ph * span + vy * t) % span) + span) % span;
      const xx = x0 + (((h(seed, i, 2) * (x1 - x0) + vx * t + Math.sin(t * 2 + i) * 14) % (x1 - x0)) + (x1 - x0)) % (x1 - x0);
      const tw = 0.5 + 0.5 * Math.sin(t * 6 + i * 1.7);
      const s = size * (0.5 + h(seed, i, 3));
      ctx.globalAlpha = a * (0.4 + 0.6 * tw);
      ctx.fillStyle = col;
      ctx.beginPath(); ctx.arc(xx, yy, s, 0, TAU); ctx.fill();
      ctx.globalAlpha = a * 0.25 * tw;
      ctx.beginPath(); ctx.arc(xx, yy, s * 3, 0, TAU); ctx.fill();
    }
    ctx.restore();
  }

  globalThis.ART = { C, TAU, h, hs, mk, path, smoothPath, inked, cel, capsule, ribbon, glow, lightStroke, arc, radialLines, streaks, sky, cloudStreak, stormBank, city, crack, blade, rock, shard, sparkle, puff, dustRing, cable, sparkBurst, embers, mix3, blob };
})();
