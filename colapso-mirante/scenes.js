// SCENES — cada plano do filme. Todos leem os eventos de SCORE (o mesmo que a música toca).
(function () {
  const U = globalThis.U, G = globalThis.G, S = globalThis.SCORE, A = globalThis.ART, PUP = globalThis.PUP;
  const { clamp, lerp } = U;
  const { ev, BEAT, E8 } = S;
  const { C, TAU, h, hs, cel, path, smoothPath, capsule, ribbon, glow, lightStroke, arc, radialLines, streaks, crack, blade, rock, shard, sparkle, puff, dustRing, cable, sparkBurst, embers } = A;
  const { P, keyed, fighter, trail, rig } = PUP;
  const W = G.W, H = G.H;
  const sm = (k) => { k = clamp(k); return k * k * (3 - 2 * k); };
  const eo = (k, p = 3) => 1 - Math.pow(1 - clamp(k), p);
  const ei = (k, p = 3) => Math.pow(clamp(k), p);
  const back = (k, s = 1.7) => { k = clamp(k) - 1; return k * k * ((s + 1) * k + s) + 1; };
  const win = (t, a, b) => clamp((t - a) / (b - a));
  const fr = (t) => Math.floor(t * 30);
  const pulseAt = (t, t0, d = 0.25) => (t >= t0 && t < t0 + d * 4) ? Math.exp(-(t - t0) / d) : 0;

  // ================================================================ POSES
  const K = {
    stance: P({ hip: [0, -0.45], lean: 0.2, footF: [0.21, 0], footB: [-0.23, 0], handF: [0.25, -0.66], handB: [0.12, -0.6], head: -0.1 }),
    ready: P({ hip: [0, -0.4], lean: 0.32, footF: [0.24, 0], footB: [-0.26, 0], handF: [0.22, -0.58], handB: [0.06, -0.52], head: -0.25, squint: 0.4 }),
    crouch: P({ hip: [-0.02, -0.28], lean: 0.6, footF: [0.2, 0], footB: [-0.2, 0], handF: [-0.05, -0.33], handB: [-0.2, -0.36], head: -0.5, squint: 0.5 }),
    air: P({ hip: [0, -0.62], lean: 0.25, footF: [0.18, -0.25], footB: [-0.12, -0.12], handF: [0.3, -0.85], handB: [-0.15, -0.6], head: -0.2 }),
    windup: P({ hip: [0, -0.58], lean: -0.1, footF: [0.15, -0.18], footB: [-0.15, -0.05], handF: [-0.28, -0.72], handB: [0.25, -0.75], fistB: 1, head: 0.1, squint: 0.6, mouth: 1 }),
    punch: P({ hip: [0, -0.5], lean: 0.45, footF: [0.12, -0.1], footB: [-0.35, -0.08], handF: [0.6, -0.72], handB: [-0.18, -0.55], head: -0.3, squint: 0.7, mouth: 1 }),
    punchLow: P({ hip: [0, -0.52], lean: 0.75, footF: [0.05, -0.2], footB: [-0.35, -0.3], handF: [0.62, -0.42], handB: [-0.2, -0.7], head: -0.5, squint: 0.7, mouth: 1 }),
    skid: P({ hip: [0.05, -0.27], lean: -0.15, footF: [0.38, 0], footB: [-0.2, 0], handF: [-0.25, -0.04], handB: [0.3, -0.5], head: 0.1, squint: 0.5 }),
    dodge: P({ hip: [-0.05, -0.43], lean: -0.45, footF: [0.25, 0], footB: [-0.22, 0], handF: [0.15, -0.55], handB: [-0.2, -0.45], head: -0.35, squint: 0.2 }),
    charge: P({ hip: [0, -0.38], lean: 0.25, footF: [0.26, 0], footB: [-0.3, 0], handF: [-0.18, -0.48], handB: [0.25, -0.62], head: -0.2, squint: 0.5, mouth: 1 }),
  };
  const V = {
    stance: P({ hip: [0, -0.5], lean: 0.06, footF: [0.14, 0], footB: [-0.17, 0], handF: [0.22, -0.7], handB: [-0.06, -0.52], fistF: 0, fistB: 0, head: 0.05 }),
    snap: P({ hip: [0, -0.5], lean: 0.02, footF: [0.14, 0], footB: [-0.17, 0], handF: [0.16, -0.98], handB: [-0.06, -0.52], fistF: 0, fistB: 0, head: 0.1 }),
    command: P({ hip: [0, -0.49], lean: 0.12, footF: [0.18, 0], footB: [-0.2, 0], handF: [0.48, -0.8], handB: [-0.1, -0.55], fistF: 0, fistB: 0, head: -0.05, squint: 0.4 }),
    raise: P({ hip: [0, -0.47], lean: -0.05, footF: [0.18, 0], footB: [-0.2, 0], handF: [0.3, -1.02], handB: [-0.25, -0.95], fistF: 0, fistB: 0, head: -0.15, squint: 0.3 }),
    gather: P({ hip: [0, -0.48], lean: -0.12, footF: [0.2, 0], footB: [-0.2, 0], handF: [0.12, -1.16], handB: [-0.1, -1.14], fistF: 0, fistB: 0, head: -0.4, squint: 0.4, mouth: 1 }),
    throw: P({ hip: [0, -0.44], lean: 0.4, footF: [0.3, 0], footB: [-0.25, 0], handF: [0.52, -0.82], handB: [-0.3, -0.7], fistF: 0, fistB: 0, head: -0.2, squint: 0.7, mouth: 1 }),
    guard: P({ hip: [-0.03, -0.46], lean: -0.15, footF: [0.18, 0], footB: [-0.25, 0], handF: [0.25, -0.8], handB: [0.2, -0.7], fistF: 0, fistB: 0, head: -0.1, squint: 0.7 }),
  };
  function runPose(ph, lean = 0.55, arm = null) {
    const a = ph * TAU;
    return P({
      hip: [0, -0.47 + 0.03 * Math.abs(Math.sin(a))], lean,
      footF: [0.24 * Math.cos(a) + 0.04, -Math.max(0, Math.sin(a)) * 0.2],
      footB: [0.24 * Math.cos(a + Math.PI) + 0.04, -Math.max(0, Math.sin(a + Math.PI)) * 0.2],
      handF: arm || [0.2 - 0.14 * Math.cos(a), -0.62], handB: [0.06 + 0.14 * Math.cos(a), -0.58], head: -0.35, squint: 0.5,
    });
  }

  // ================================================================ CÂMERA
  function shakeOf(t, list) {
    let x = 0, y = 0, r = 0;
    for (const [t0, amp, dec = 6] of list) {
      if (t < t0) continue;
      const k = amp * Math.exp(-(t - t0) * dec);
      if (k < 0.2) continue;
      const n = fr(t);
      x += hs(n, 1, t0 * 100) * k; y += hs(n, 2, t0 * 100) * k; r += hs(n, 3, t0 * 100) * k * 0.0006;
    }
    return { x, y, r };
  }
  function cam(ctx, { cx = W / 2, cy = H / 2, zoom = 1, rot = 0, shake = null }) {
    const sx = shake ? shake.x : 0, sy = shake ? shake.y : 0, sr = shake ? shake.r : 0;
    ctx.translate(W / 2 + sx, H / 2 + sy);
    ctx.rotate(rot + sr);
    ctx.scale(zoom, zoom);
    ctx.translate(-cx, -cy);
  }

  // ================================================================ CENÁRIO: TERRAÇO DE LADO
  const PANE = 150;
  /** Céu + cidade abaixo + parapeito de vidro + piso em perspectiva. */
  function roof(ctx, t, o = {}) {
    const { horizonY = H * 0.5, floorY = H * 0.64, dark = 0, push = 0, lightning = 0, storm = 1, shatter = null, broken = 0, sunX = W * 0.2, frameDark = 0, vpX = W * 0.5, noRail = false } = o;
    A.sky(ctx, t, { horizonY, sunX, dark, push, lightning, storm, zoom: 1 });
    // cidade lá embaixo: só os topos aparecem abaixo do horizonte
    cityBelow(ctx, t, horizonY, floorY);
    // escurecimento (o céu escuro da tempestade toma o pôr do sol)
    if (dark > 0) {
      const g = ctx.createLinearGradient(0, 0, 0, floorY);
      g.addColorStop(0, `rgba(14,8,30,${0.85 * dark})`); g.addColorStop(1, `rgba(40,16,50,${0.55 * dark})`);
      ctx.fillStyle = g; ctx.fillRect(-W, -H, W * 3, floorY + H);
      if (lightning > 0) A.stormBank(ctx, t, horizonY, { dark: 0, lightning, push, pushX: W / 2, pushY: H * 0.3, zoom: 1, storm: 0.001 });
    }
    // estrutura de aço ao fundo (pórtico da antena)
    truss(ctx, t, W * 0.88, floorY, H * 0.62, dark);
    // parapeito de vidro
    if (!noRail) rail(ctx, t, floorY, { shatter, broken, dark });
    // piso
    floor(ctx, t, floorY, vpX, horizonY, dark);
    if (frameDark > 0) { ctx.fillStyle = `rgba(10,6,20,${frameDark})`; ctx.fillRect(-W, -H, W * 3, H * 3); }
  }
  function cityBelow(ctx, t, horizonY, floorY) {
    const g = ctx.createLinearGradient(0, horizonY, 0, floorY);
    g.addColorStop(0, '#ff9a5c'); g.addColorStop(0.2, '#b3506a'); g.addColorStop(1, '#4a2246');
    ctx.fillStyle = g; ctx.fillRect(-W, horizonY - 1, W * 3, floorY - horizonY + 2);
    for (let layer = 0; layer < 2; layer++) {
      for (let i = 0; i < 26; i++) {
        const x = -W * 0.2 + h(80 + layer, i) * W * 1.4;
        const w = 30 + h(81 + layer, i) * 60 + layer * 30;
        const top = horizonY + 10 + layer * 30 + h(82 + layer, i) * 50;
        ctx.fillStyle = layer ? '#5a2850' : '#86405e';
        ctx.fillRect(x, top, w, floorY - top + 2);
        ctx.fillStyle = 'rgba(255,170,110,0.45)'; ctx.fillRect(x, top, 4, floorY - top);
        if (layer) { ctx.fillStyle = '#ffb25e'; for (let k = 0; k < 5; k++) if (h(83, i, k) > 0.6) ctx.fillRect(x + w * h(84, i, k), top + 8 + k * 14, 4, 5); }
      }
    }
    // névoa no horizonte
    const g2 = ctx.createLinearGradient(0, horizonY - 20, 0, horizonY + 60);
    g2.addColorStop(0, 'rgba(255,170,110,0)'); g2.addColorStop(0.5, 'rgba(255,170,110,0.5)'); g2.addColorStop(1, 'rgba(255,170,110,0)');
    ctx.fillStyle = g2; ctx.fillRect(-W, horizonY - 20, W * 3, 80);
  }
  function truss(ctx, t, x, floorY, hgt, dark) {
    ctx.save();
    ctx.strokeStyle = '#2a2038'; ctx.lineWidth = 7; ctx.lineCap = 'round';
    const x0 = x - 40, x1 = x + 40, y0 = floorY, y1 = floorY - hgt;
    ctx.beginPath(); ctx.moveTo(x0, y0); ctx.lineTo(x0 + 18, y1); ctx.moveTo(x1, y0); ctx.lineTo(x1 - 18, y1); ctx.stroke();
    ctx.lineWidth = 3.5;
    const n = 9;
    for (let i = 0; i < n; i++) {
      const ya = lerp(y0, y1, i / n), yb = lerp(y0, y1, (i + 1) / n);
      const xa0 = lerp(x0, x0 + 18, i / n), xa1 = lerp(x1, x1 - 18, i / n), xb0 = lerp(x0, x0 + 18, (i + 1) / n), xb1 = lerp(x1, x1 - 18, (i + 1) / n);
      ctx.beginPath(); ctx.moveTo(xa0, ya); ctx.lineTo(xb1, yb); ctx.moveTo(xa1, ya); ctx.lineTo(xb0, yb); ctx.moveTo(xb0, yb); ctx.lineTo(xb1, yb); ctx.stroke();
    }
    // braço do pórtico até a esquerda (de onde pendem os cabos)
    ctx.lineWidth = 8;
    ctx.beginPath(); ctx.moveTo(x0 + 18, y1 + 10); ctx.lineTo(-W * 0.2, y1 + 40); ctx.stroke();
    ctx.lineWidth = 3;
    for (let i = 0; i < 26; i++) { const xa = lerp(x0, -W * 0.2, i / 26), xb = lerp(x0, -W * 0.2, (i + 1) / 26); ctx.beginPath(); ctx.moveTo(xa, y1 + 10 + i * 1.15); ctx.lineTo(xb, y1 + 40 + (i + 1) * 1.15 - 30); ctx.stroke(); }
    // luz vermelha de aviso
    const bl = (Math.sin(t * 4) + 1) / 2;
    glow(ctx, x, y1 - 6, 30 + bl * 20, 'rgba(255,40,40,0.9)', 0.5 + bl * 0.5);
    ctx.restore();
    // cabos soltos
    for (let i = 0; i < 4; i++) {
      const cx = W * (0.08 + i * 0.22) + hs(90, i) * 40;
      const cy = y1 + 40 - (cx / W) * 0 + 30 * (1 - (cx + W * 0.2) / (x0 + W * 0.2));
      cable(ctx, cx, cy, 160 + h(91, i) * 200, t, 3 + i * 7, { lw: 4, wind: 1 });
    }
    // dois cabos tensos em catenária
    cable(ctx, -W * 0.1, y1 + 60, 120, t, 50, { loose: false, x1: W * 0.45, y1: y1 + 100, lw: 3 });
    void dark;
  }
  /** Parapeito de vidro: shatter(x) devolve o tempo de quebra do painel na posição x (ou null). */
  function rail(ctx, t, floorY, { shatter, broken, dark }) {
    const top = floorY - H * 0.12;
    for (let x = -PANE * 2; x < W + PANE * 2; x += PANE) {
      const tb = shatter ? shatter(x + PANE / 2) : null;
      const gone = (tb !== null && t >= tb) || (broken > 0 && h(95, x) < broken);
      // montante de aço
      ctx.fillStyle = '#2a2038'; ctx.fillRect(x - 4, top - 6, 8, floorY - top + 6);
      if (gone) {
        // cacos remanescentes na moldura
        ctx.fillStyle = 'rgba(200,230,255,0.35)';
        path(ctx, [[x + 4, floorY], [x + 4, floorY - 40 - h(96, x) * 40], [x + 30 + h(97, x) * 30, floorY]]); ctx.fill();
        ctx.strokeStyle = 'rgba(255,255,255,0.8)'; ctx.lineWidth = 2; ctx.stroke();
        continue;
      }
      const g = ctx.createLinearGradient(x, top, x + PANE, floorY);
      g.addColorStop(0, 'rgba(255,200,160,0.28)'); g.addColorStop(1, 'rgba(160,190,255,0.18)');
      ctx.fillStyle = g; ctx.fillRect(x + 4, top, PANE - 8, floorY - top);
      // reflexos diagonais
      ctx.save(); ctx.beginPath(); ctx.rect(x + 4, top, PANE - 8, floorY - top); ctx.clip();
      ctx.fillStyle = 'rgba(255,240,220,0.35)';
      const off = ((x * 0.7) % 90) - 40;
      path(ctx, [[x + off, floorY], [x + off + 26, floorY], [x + off + 26 + 90, top], [x + off + 90, top]]); ctx.fill();
      ctx.restore();
      // aviso de rachadura instantes antes de quebrar
      if (tb !== null && t > tb - 0.25) crack(ctx, x + PANE / 2, (top + floorY) / 2, 50, (t - tb + 0.25) / 0.25, x, { a: 0.8 });
    }
    // corrimão
    ctx.fillStyle = '#3a3148'; ctx.fillRect(-W, top - 10, W * 3, 9);
    ctx.fillStyle = 'rgba(255,170,110,0.7)'; ctx.fillRect(-W, top - 10, W * 3, 3);
    void dark;
  }
  function floor(ctx, t, floorY, vpX, horizonY, dark) {
    const g = ctx.createLinearGradient(0, floorY, 0, H * 1.3);
    g.addColorStop(0, '#d7a594'); g.addColorStop(0.35, '#9d7f8c'); g.addColorStop(1, '#4c3a52');
    ctx.fillStyle = g; ctx.fillRect(-W, floorY, W * 3, H * 2);
    // reflexo do sol no piso polido
    ctx.save(); ctx.globalCompositeOperation = 'lighter'; ctx.globalAlpha = 0.35 * (1 - dark);
    const g2 = ctx.createRadialGradient(W * 0.22, floorY + 30, 0, W * 0.22, floorY + 30, 500);
    g2.addColorStop(0, '#ffb07a'); g2.addColorStop(1, 'rgba(255,150,90,0)');
    ctx.fillStyle = g2; ctx.fillRect(-W, floorY, W * 3, 600);
    ctx.restore();
    // linhas de junta em perspectiva
    ctx.save();
    ctx.strokeStyle = 'rgba(60,40,70,0.45)'; ctx.lineWidth = 2;
    const k = (H * 1.3 - horizonY) / (floorY - horizonY);
    for (let i = -24; i <= 24; i++) {
      const xa = vpX + i * 110;
      ctx.beginPath(); ctx.moveTo(xa, floorY); ctx.lineTo(vpX + (xa - vpX) * k, H * 1.3); ctx.stroke();
    }
    for (let j = 1; j < 9; j++) {
      const y = horizonY + (floorY - horizonY) * Math.pow(1.38, j);
      if (y > H * 1.3) break;
      ctx.beginPath(); ctx.moveTo(-W, y); ctx.lineTo(W * 2, y); ctx.stroke();
    }
    ctx.restore();
    // borda iluminada
    ctx.fillStyle = 'rgba(255,200,150,0.55)'; ctx.fillRect(-W, floorY, W * 3, 3);
  }

  // ================================================================ EXTERIOR DA TORRE
  function tower(ctx, t, cx, topY, { w = 300, shake = 0, shatterT = null, dome = 0, crown = true, dark = 0 } = {}) {
    const sx = Math.sin(t * 40) * shake;
    ctx.save(); ctx.translate(sx, 0);
    const bot = H * 3;
    const wTop = w * 0.82;
    const shape = (c) => path(c, [[cx - wTop / 2, topY], [cx + wTop / 2, topY], [cx + w / 2, bot], [cx - w / 2, bot]]);
    // corpo de vidro refletindo o pôr do sol
    const g = ctx.createLinearGradient(cx - w / 2, 0, cx + w / 2, 0);
    g.addColorStop(0, '#ffb27a'); g.addColorStop(0.3, '#c45a7a'); g.addColorStop(0.55, '#5a3a78'); g.addColorStop(1, '#2a2044');
    ctx.save(); shape(ctx); ctx.fillStyle = g; ctx.fill(); ctx.clip();
    // reflexo do céu (faixa vertical clara)
    const g2 = ctx.createLinearGradient(0, topY, 0, topY + H * 1.5);
    g2.addColorStop(0, 'rgba(255,220,170,0.5)'); g2.addColorStop(1, 'rgba(255,220,170,0)');
    ctx.fillStyle = g2; ctx.fillRect(cx - w * 0.35, topY, w * 0.18, H * 3);
    // grade de janelas
    ctx.strokeStyle = 'rgba(30,20,45,0.75)'; ctx.lineWidth = 2;
    for (let i = -6; i <= 6; i++) { const xx = cx + i * (w / 13); ctx.beginPath(); ctx.moveTo(xx * 0.82 + cx * 0.18, topY); ctx.lineTo(xx, bot); ctx.stroke(); }
    for (let y = topY + 18; y < H * 1.6; y += 22) { ctx.beginPath(); ctx.moveTo(cx - w, y); ctx.lineTo(cx + w, y); ctx.stroke(); }
    // janelas estilhaçando em onda descendente
    if (shatterT !== null && t > shatterT) {
      const front = topY + (t - shatterT) * 900;
      for (let k = 0; k < 140; k++) {
        const yy = topY + h(301, k) * (front - topY);
        if (yy > H * 1.2) continue;
        const xx = cx + hs(302, k) * w * 0.45;
        const age = (front - yy) / 900;
        sparkle(ctx, xx + hs(303, k) * age * 120, yy + age * age * 200, 10 * Math.max(0, 1 - age * 0.8), Math.max(0, 1 - age), k % 3 ? '#ffd27a' : '#ffffff', k);
      }
    }
    ctx.restore();
    // contorno + aresta iluminada
    shape(ctx); ctx.lineWidth = 4; ctx.strokeStyle = C.ink; ctx.stroke();
    ctx.strokeStyle = 'rgba(255,190,130,0.9)'; ctx.lineWidth = 3;
    ctx.beginPath(); ctx.moveTo(cx - wTop / 2 + 2, topY); ctx.lineTo(cx - w / 2 + 2, bot); ctx.stroke();
    if (crown) {
      // coroa de vidro do mirante + antena
      ctx.fillStyle = 'rgba(255,220,190,0.35)';
      path(ctx, [[cx - wTop / 2, topY], [cx - wTop * 0.42, topY - 40], [cx + wTop * 0.42, topY - 40], [cx + wTop / 2, topY]]); ctx.fill();
      ctx.strokeStyle = C.ink; ctx.lineWidth = 3; ctx.stroke();
      ctx.fillStyle = '#2a2038'; ctx.fillRect(cx + wTop * 0.3, topY - 40 - 160, 8, 160);
      glow(ctx, cx + wTop * 0.3 + 4, topY - 205, 26, 'rgba(255,40,40,0.9)', 0.6 + 0.4 * Math.sin(t * 4));
    }
    ctx.restore();
    if (dome > 0) {
      const r = dome * w * 1.4;
      glow(ctx, cx, topY - 20, r * 1.3, 'rgba(200,240,255,0.9)', clamp(dome) * 0.7);
      ctx.save(); ctx.globalAlpha = clamp(1.4 - dome) * 0.9; ctx.fillStyle = '#f2feff';
      ctx.beginPath(); ctx.arc(cx, topY - 20, r, Math.PI, 0); ctx.fill(); ctx.restore();
    }
    void dark;
  }

  // ================================================================ CLOSE-UPS
  /** Olho de anime de frente, enorme. who: 'kael'|'vex'. k: ignição 0..1. */
  function eyeCU(ctx, who, t, { cx = W / 2, cy = H / 2, sc = 1, ign = 0, refl = null, look = 0, wind = 1, lid = 0 } = {}) {
    const pal = PUP.PAL[who];
    ctx.save(); ctx.translate(cx, cy); ctx.scale(sc, sc);
    // pele + sombra
    const g = ctx.createLinearGradient(0, -400, 0, 400);
    g.addColorStop(0, pal.skin); g.addColorStop(1, pal.skinS);
    ctx.fillStyle = g; ctx.fillRect(-1400, -800, 2800, 1600);
    // luz de borda quente da esquerda
    const gl = ctx.createLinearGradient(-1000, 0, -200, 0);
    gl.addColorStop(0, 'rgba(255,170,110,0.65)'); gl.addColorStop(1, 'rgba(255,170,110,0)');
    ctx.fillStyle = gl; ctx.fillRect(-1400, -800, 1200, 1600);
    // sombra do cabelo/franja
    ctx.fillStyle = 'rgba(80,40,80,0.25)';
    path(ctx, [[-1400, -800], [1400, -800], [1400, -330], [400, -260], [-300, -360], [-1400, -280]]); ctx.fill();
    // sobrancelha
    const brow = who === 'kael' ? pal.hair : pal.hairS;
    cel(ctx, (c) => { c.beginPath(); c.moveTo(-470, -250); c.quadraticCurveTo(-60, who === 'kael' ? -360 : -330, 420, who === 'kael' ? -250 : -300); c.lineTo(430, -225); c.quadraticCurveTo(-60, -300, -460, -205); c.closePath(); }, { fill: brow, lw: 10 });
    // formato do olho (amêndoa afiada) — lid fecha
    const top = -170 + lid * 120, bot = 150 - lid * 40;
    const eye = (c) => { c.beginPath(); c.moveTo(-430, 20); c.quadraticCurveTo(-200, top - 30, 150, top); c.quadraticCurveTo(360, top + 20, 440, -20); c.quadraticCurveTo(300, bot, 0, bot); c.quadraticCurveTo(-260, bot - 10, -430, 20); c.closePath(); };
    ctx.save(); eye(ctx); ctx.fillStyle = '#fbf6ff'; ctx.fill(); ctx.clip();
    ctx.fillStyle = 'rgba(120,100,170,0.35)'; ctx.fillRect(-500, top - 60, 1000, 90); // sombra da pálpebra
    // íris
    const ix = look * 60, iy = -5, ir = 175;
    const gi = ctx.createRadialGradient(ix, iy + 40, 10, ix, iy, ir);
    if (who === 'kael') { gi.addColorStop(0, '#d8fbff'); gi.addColorStop(0.45, '#2fc6f0'); gi.addColorStop(1, '#123a7a'); }
    else { gi.addColorStop(0, '#f3dbff'); gi.addColorStop(0.45, '#b45cff'); gi.addColorStop(1, '#3a0e6a'); }
    ctx.fillStyle = gi; ctx.beginPath(); ctx.arc(ix, iy, ir, 0, TAU); ctx.fill();
    // raios da íris
    ctx.strokeStyle = who === 'kael' ? 'rgba(10,40,90,0.5)' : 'rgba(40,0,70,0.5)'; ctx.lineWidth = 4;
    for (let i = 0; i < 28; i++) { const a = (i / 28) * TAU; ctx.beginPath(); ctx.moveTo(ix + Math.cos(a) * 70, iy + Math.sin(a) * 70); ctx.lineTo(ix + Math.cos(a) * (ir - 12), iy + Math.sin(a) * (ir - 12)); ctx.stroke(); }
    // pupila (Vex: fenda; Kael: redonda, contrai na ignição)
    ctx.fillStyle = '#0d0618';
    ctx.beginPath();
    if (who === 'vex') ctx.ellipse(ix, iy, lerp(38, 16, ign), 120, 0, 0, TAU); else ctx.arc(ix, iy, lerp(72, 34, ign), 0, TAU);
    ctx.fill();
    // anel brilhante de ignição
    if (ign > 0) {
      ctx.save(); ctx.globalCompositeOperation = 'lighter'; ctx.globalAlpha = ign;
      ctx.strokeStyle = who === 'kael' ? '#9ff4ff' : '#e2b5ff'; ctx.lineWidth = 14;
      ctx.beginPath(); ctx.arc(ix, iy, lerp(80, 110, ign), 0, TAU); ctx.stroke();
      for (let i = 0; i < 16; i++) { const a = (i / 16) * TAU + t * 2; lightStroke(ctx, [[ix + Math.cos(a) * 95, iy + Math.sin(a) * 95], [ix + Math.cos(a) * (150 + 25 * Math.sin(t * 20 + i)), iy + Math.sin(a) * (150 + 25 * Math.sin(t * 20 + i))]], who === 'kael' ? C.kE : C.vE, 5, ign * 0.8); }
      ctx.restore();
    }
    // reflexo (lâminas, esfera…)
    if (refl) refl(ctx, ix, iy, ir);
    // brilhos
    ctx.fillStyle = '#ffffff';
    ctx.beginPath(); ctx.ellipse(ix + 70, iy - 70, 42, 30, -0.5, 0, TAU); ctx.fill();
    ctx.beginPath(); ctx.arc(ix - 60, iy + 75, 16, 0, TAU); ctx.fill();
    ctx.restore();
    // cílios superiores grossos + traço inferior
    ctx.save();
    ctx.lineCap = 'round'; ctx.strokeStyle = C.ink;
    ctx.lineWidth = 34;
    ctx.beginPath(); ctx.moveTo(-440, 30); ctx.quadraticCurveTo(-200, top - 34, 150, top - 4); ctx.quadraticCurveTo(370, top + 16, 470, -40); ctx.stroke();
    ctx.lineWidth = 16; ctx.beginPath(); ctx.moveTo(440, -30); ctx.lineTo(520, -90); ctx.stroke();
    ctx.lineWidth = 10; ctx.beginPath(); ctx.moveTo(-200, bot - 10); ctx.quadraticCurveTo(100, bot + 6, 330, bot - 50); ctx.stroke();
    ctx.lineWidth = 6; ctx.beginPath(); ctx.moveTo(-300, top - 110 + lid * 60); ctx.quadraticCurveTo(0, top - 150 + lid * 60, 300, top - 90 + lid * 60); ctx.stroke(); // dobra da pálpebra
    ctx.restore();
    // mechas de cabelo cruzando o quadro (balançando no vento)
    const STR = [[-900, 7, 1.2], [-420, 3, 0.8], [80, 3, 0.7], [520, 4, 0.9], [820, 7, 1.3]];
    for (const [i, [x0, n, wd]] of STR.entries()) {
      const pts = [];
      for (let k = 0; k <= n; k++) pts.push([x0 + Math.sin(k * 0.7 + i) * 90 + k * 30 + Math.sin(t * 5 + i + k * 0.6) * 26 * wind * k / n, -760 + k * 115]);
      cel(ctx, (c) => ribbon(c, pts, 110 * wd, 6, (k) => k * k), { fill: pal.hair, shade: pal.hairS, off: [20, -14], lit: pal.hairL, litOff: [-8, 8], lw: 9 });
    }
    // brilho geral de energia
    if (ign > 0) glow(ctx, 0, 0, 900, who === 'kael' ? 'rgba(127,232,255,0.5)' : 'rgba(176,102,255,0.5)', ign * 0.4);
    ctx.restore();
  }

  /** Mão de Vex em close, de lado: k = 0 (dedos prontos) → 1 (estalou). */
  function handCU(ctx, t, k, { cx = W * 0.52, cy = H * 0.55, sc = 1 } = {}) {
    const pal = PUP.PAL.vex;
    ctx.save(); ctx.translate(cx, cy); ctx.scale(sc, sc); ctx.rotate(-0.25);
    // manga do casaco
    cel(ctx, (c) => path(c, [[-1300, 180], [-260, 120], [-200, 340], [-1300, 520]]), { fill: pal.coat, shade: pal.coatS, off: [0, -40], lit: '#ff9e6a', litOff: [0, 10], lw: 10 });
    cel(ctx, (c) => path(c, [[-300, 110], [-210, 100], [-150, 330], [-240, 350]]), { fill: pal.trim, shade: '#7a50c0', off: [-15, -15], lw: 10 });
    const glove = '#3a2c4c', gloveS = '#1d1428', gloveL = '#ff9e6a';
    const finger = (pts, w) => cel(ctx, (c) => { const L = pts.length; for (let i = 0; i < L - 1; i++) {} ribbonFinger(c, pts, w); }, { fill: glove, shade: gloveS, off: [-w * 0.3, -w * 0.4], lit: gloveL, litOff: [w * 0.12, w * 0.12], lw: 9 });
    // palma
    cel(ctx, (c) => smoothPath(c, [[-220, 120], [60, 40], [190, 90], [200, 230], [80, 330], [-210, 330]], true), { fill: glove, shade: gloveS, off: [-40, -50], lit: gloveL, litOff: [12, 12], lw: 10 });
    // dedos de trás (anelar, mínimo) — dobrados
    finger([[170, 200], [260, 230], [250, 300], [190, 310]], 38);
    finger([[150, 260], [220, 290], [205, 340], [160, 345]], 32);
    // indicador
    finger(k < 0.5 ? [[180, 70], [330, 20], [440, -10]] : [[180, 70], [340, 40], [480, 40]], 44);
    // médio: antes encostado no polegar, depois desce batendo na palma
    if (k < 0.5) finger([[185, 120], [330, 60], [380, -40]], 44);
    else finger([[185, 130], [300, 170], [250, 250], [200, 230]], 44);
    // polegar
    finger(k < 0.5 ? [[-60, 70], [150, -60], [360, -55]] : [[-60, 70], [170, -40], [360, -40]], 50);
    // marcas de energia (linhas no dorso da luva)
    ctx.save(); ctx.globalCompositeOperation = 'lighter'; ctx.strokeStyle = C.vE; ctx.lineWidth = 6; ctx.globalAlpha = 0.6 + 0.4 * k;
    ctx.beginPath(); ctx.moveTo(-150, 220); ctx.lineTo(0, 180); ctx.lineTo(120, 200); ctx.stroke(); ctx.restore();
    ctx.restore();
    return [cx + 290 * sc, cy - 110 * sc];
  }
  function ribbonFinger(c, pts, w) { ribbon(c, pts, w * 0.5, w * 0.42); }

  /** Punho de Kael de frente, carregando. */
  function fistCU(ctx, t, k, { cx = W * 0.5, cy = H * 0.56, sc = 1 } = {}) {
    const pal = PUP.PAL.kael;
    ctx.save(); ctx.translate(cx, cy); ctx.scale(sc, sc);
    // manga
    cel(ctx, (c) => path(c, [[-320, 260], [320, 260], [460, 800], [-460, 800]]), { fill: pal.top, shade: pal.topS, off: [-50, -30], lit: '#ffd0a0', litOff: [14, 10], lw: 12 });
    cel(ctx, (c) => { c.beginPath(); c.roundRect(-300, 190, 600, 110, 30); }, { fill: pal.trim, shade: '#b0480a', off: [-30, -20], lw: 12 });
    // costas da mão / dedos dobrados vistos de frente
    const glove = pal.glove, gloveS = '#161925', gloveL = '#7a90c0';
    cel(ctx, (c) => { c.beginPath(); c.roundRect(-280, -120, 560, 330, 90); }, { fill: glove, shade: gloveS, off: [-40, -50], lit: gloveL, litOff: [14, 14], lw: 12 });
    for (let i = 0; i < 4; i++) {
      const x = -210 + i * 140;
      cel(ctx, (c) => { c.beginPath(); c.roundRect(x - 66, -240 + Math.abs(i - 1.5) * 18, 132, 200, 60); }, { fill: glove, shade: gloveS, off: [-24, -30], lit: gloveL, litOff: [10, 10], lw: 12 });
    }
    // polegar
    cel(ctx, (c) => { c.beginPath(); c.roundRect(-300, -20, 330, 120, 60); }, { fill: glove, shade: gloveS, off: [-20, -30], lit: gloveL, litOff: [10, 10], lw: 12 });
    // placa metálica com linha de energia
    cel(ctx, (c) => { c.beginPath(); c.roundRect(-230, -230, 460, 60, 20); }, { fill: '#8a93b8', shade: '#4a5070', off: [0, -15], lit: '#ffffff', litOff: [0, 6], lw: 10 });
    ctx.save(); ctx.globalCompositeOperation = 'lighter'; ctx.strokeStyle = C.kE; ctx.lineWidth = 10; ctx.globalAlpha = 0.5 + 0.5 * k;
    ctx.beginPath(); ctx.moveTo(-200, -200); ctx.lineTo(200, -200); ctx.stroke(); ctx.restore();
    ctx.restore();
    // energia: arcos, partículas sugadas, núcleo
    const R = 380 * sc;
    for (let i = 0; i < 10; i++) {
      const a = (i / 10) * TAU + Math.floor(t * 15) * 0.7;
      const r0 = R * (0.55 + h(700, i, fr(t)) * 0.3), r1 = R * (1.1 + h(701, i, fr(t)) * 0.6);
      if (h(702, i, fr(t)) < 0.6 * k + 0.1) arc(ctx, [cx + Math.cos(a) * r0, cy - 60 * sc + Math.sin(a) * r0], [cx + Math.cos(a + 0.3) * r1, cy - 60 * sc + Math.sin(a + 0.3) * r1], C.kE, 5 * sc, 700 + i, t, k);
    }
    // partículas convergindo
    ctx.save(); ctx.globalCompositeOperation = 'lighter';
    for (let i = 0; i < 70; i++) {
      const ph = ((t * (0.9 + h(710, i)) + h(711, i)) % 1);
      const a = h(712, i) * TAU;
      const r = R * 2.6 * (1 - ph);
      const x = cx + Math.cos(a) * r, y = cy - 60 * sc + Math.sin(a) * r;
      ctx.globalAlpha = k * ph; ctx.strokeStyle = '#bff6ff'; ctx.lineWidth = 3 * sc;
      ctx.beginPath(); ctx.moveTo(x, y); ctx.lineTo(x + Math.cos(a) * 40 * sc, y + Math.sin(a) * 40 * sc); ctx.stroke();
    }
    ctx.restore();
    glow(ctx, cx, cy - 60 * sc, R * (0.9 + k * 1.3), 'rgba(127,232,255,0.9)', 0.3 + k * 0.7);
  }

  // ================================================================ ESFERA DE DESTROÇOS
  function sphere(ctx, x, y, R, t, { n = 1, spin = 0, glowA = 1 } = {}) {
    if (R <= 2) return;
    glow(ctx, x, y, R * 1.9, 'rgba(176,102,255,0.7)', 0.6 * glowA);
    // núcleo escuro
    cel(ctx, (c) => { c.beginPath(); c.arc(x, y, R, 0, TAU); }, { fill: '#3b3046', shade: '#1d1626', off: [-R * 0.25, -R * 0.25], lit: '#c88a7a', litOff: [R * 0.05, R * 0.05], lw: Math.max(3, R * 0.02) });
    // destroços cobrindo a superfície (ordem por "profundidade")
    const N = Math.floor(18 + n * 26);
    const items = [];
    for (let i = 0; i < N; i++) {
      const lat = Math.acos(1 - 2 * h(800, i)), lon = h(801, i) * TAU + spin;
      const z = Math.sin(lat) * Math.cos(lon);
      if (z < -0.1) continue;
      items.push([x + Math.sin(lat) * Math.sin(lon) * R * 0.92, y + Math.cos(lat) * R * 0.92, z, i]);
    }
    items.sort((a, b) => a[2] - b[2]);
    for (const [px, py, z, i] of items) rock(ctx, px, py, R * (0.18 + h(802, i) * 0.14) * (0.6 + z * 0.4), h(803, i) * 6 + spin * 0.5, 820 + i, { aura: 0, metal: h(804, i) > 0.6, lw: Math.max(2, R * 0.012) });
    // veios violeta incandescentes
    ctx.save(); ctx.beginPath(); ctx.arc(x, y, R * 1.02, 0, TAU); ctx.clip();
    ctx.globalCompositeOperation = 'lighter';
    for (let i = 0; i < 7; i++) {
      const pts = []; let a = h(830, i) * TAU, rr = 0.1;
      for (let k = 0; k < 6; k++) { pts.push([x + Math.cos(a) * rr * R, y + Math.sin(a) * rr * R]); a += hs(831, i, k) * 0.6; rr += 0.17; }
      lightStroke(ctx, pts, C.vE, Math.max(2, R * 0.015), 0.7 * glowA);
    }
    ctx.restore();
    // borda iluminada pelo pôr do sol
    ctx.save(); ctx.strokeStyle = 'rgba(255,170,110,0.8)'; ctx.lineWidth = Math.max(3, R * 0.035);
    ctx.beginPath(); ctx.arc(x, y, R * 0.98, Math.PI * 0.9, Math.PI * 1.45); ctx.stroke(); ctx.restore();
  }

  // ================================================================ TEXTO
  function stamp(ctx, str, x, y, size, k, { fam = 'Bungee', color = '#fff4e0', stroke = C.ink, sw = 0.12, weight = '400', track = 0 } = {}) {
    if (k <= 0) return;
    const s = 1 + 0.6 * Math.pow(1 - clamp(k * 3), 3);
    ctx.save(); ctx.translate(x, y); ctx.scale(s, s);
    ctx.globalAlpha = clamp(k * 4);
    ctx.font = `${weight} ${size}px "${fam}"`;
    ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
    if ('letterSpacing' in ctx) ctx.letterSpacing = `${track}px`;
    ctx.lineJoin = 'round';
    if (stroke) { ctx.lineWidth = size * sw; ctx.strokeStyle = stroke; ctx.strokeText(str, 0, 0); }
    ctx.fillStyle = color; ctx.fillText(str, 0, 0);
    ctx.restore();
  }

  // ================================================================ PLANOS
  const shots = [];
  const shot = (t0, t1, o) => shots.push(Object.assign({ t0, t1 }, o));

  // ---------------------------------------------------------------- S0 · exterior, tilt-up + título
  shot(0, 3.5, {
    draw(ctx, t) {
      const k = sm(t / 3.3);
      const camY = lerp(H * 0.3, 0, k);
      ctx.translate(W / 2, H / 2); ctx.scale(lerp(1.0, 1.12, k), lerp(1.0, 1.12, k)); ctx.translate(-W / 2, -H / 2);
      ctx.save();
      A.sky(ctx, t, { horizonY: H * 0.92 + camY * 0.25, sunX: W * 0.16, lightning: pulseAt(t, 1.2, 0.08) + pulseAt(t, 2.6, 0.06), storm: 1 });
      ctx.translate(0, camY);
      A.city(ctx, t, H * 0.95 + camY * 0.4, { shift: 0 });
      tower(ctx, t, W * 0.58, H * 0.36, { w: 330 });
      // silhuetas minúsculas no topo
      ctx.fillStyle = C.ink;
      ctx.fillRect(W * 0.58 - 60, H * 0.36 - 22, 6, 22); ctx.fillRect(W * 0.58 + 50, H * 0.36 - 23, 6, 23);
      ctx.restore();
      embers(ctx, t, { n: 30, seed: 9, vy: -30, vx: -40, col: '#ffcf8a', size: 2, a: 0.5 });
      // título
      const tk = (t - ev.title);
      if (tk > 0) {
        const out = 1 - win(t, 3.1, 3.45);
        ctx.save(); ctx.globalAlpha = out;
        const yb = H * 0.42;
        ctx.fillStyle = `rgba(20,10,30,${0.35 * clamp(tk * 3)})`; ctx.fillRect(0, yb - 120, W, 230);
        stamp(ctx, 'COLAPSO', W * 0.5, yb - 20, 150, tk, { color: '#fff1d6', sw: 0.14, track: 6 });
        stamp(ctx, 'NO MIRANTE DE VIDRO', W * 0.5, yb + 75, 44, tk - 0.25, { fam: 'Inter', weight: '800', color: '#ffb36a', stroke: null, track: 14 });
        // risco de luz que atravessa no carimbo
        const sw = win(tk, 0, 0.35);
        if (sw > 0 && sw < 1) lightStroke(ctx, [[W * lerp(0.1, 0.9, sw) - 200, yb - 20], [W * lerp(0.1, 0.9, sw), yb - 20]], '#ffd27a', 6, 1);
        ctx.restore();
      }
    },
  });

  // ---------------------------------------------------------------- S1 · plano geral dos dois no terraço
  const KX = W * 0.27, VX = W * 0.74, GY = H * 0.86;
  shot(3.5, 5.1, {
    cam: (t) => ({ zoom: lerp(1.0, 1.07, sm((t - 3.5) / 1.6)), cx: W / 2, cy: H * 0.55 }),
    draw(ctx, t) {
      roof(ctx, t, {});
      const vr = sm(win(t, 4.6, 5.0));
      fighter(ctx, 'kael', K.stance, KX, GY, 470, 1, { t, wind: 0.8, windDir: -1 });
      fighter(ctx, 'vex', PUP.lerpPose(V.stance, V.snap, vr), VX, GY, 480, -1, { t, wind: 0.7, windDir: -1, power: vr * 0.4 });
      embers(ctx, t, { n: 40, seed: 3, vy: -20, vx: -70, col: '#ffd59a', size: 2, a: 0.6 });
    },
  });

  // ---------------------------------------------------------------- S2 · olho de Vex
  shot(5.1, 5.9, {
    draw(ctx, t) {
      const lt = t - 5.1;
      const ign = sm(win(lt, 0.25, 0.55));
      eyeCU(ctx, 'vex', t, {
        cx: W * 0.5, cy: H * 0.52, sc: lerp(1.05, 1.15, lt / 0.8), ign, lid: 0.15 - ign * 0.1,
        refl: (c, ix, iy) => { // lâminas refletidas na íris
          if (ign <= 0) return;
          c.save(); c.globalAlpha = ign * 0.9;
          for (let i = 0; i < 7; i++) blade(c, ix - 100 + i * 32, iy + 60 - (i % 3) * 22, -0.3 + i * 0.12, 70, { a: ign });
          c.restore();
        },
      });
      radialLines(ctx, W / 2, H / 2, ign * 0.6, { color: '#1a0f1f', t, inner: 0.55, seed: 21, dark: true });
    },
  });

  // ---------------------------------------------------------------- S3 · o estalo
  shot(5.9, 7.1, {
    draw(ctx, t) {
      const k = t >= ev.snap ? 1 : 0;
      const pre = win(t, 5.9, ev.snap);
      // fundo: céu violeta escuro com linhas radiais
      const g = ctx.createRadialGradient(W * 0.6, H * 0.4, 0, W * 0.6, H * 0.4, W);
      g.addColorStop(0, k ? '#f1e4ff' : '#8a3d7a'); g.addColorStop(0.3, k ? '#b066ff' : '#4a2a5e'); g.addColorStop(1, '#170c24');
      ctx.fillStyle = g; ctx.fillRect(0, 0, W, H);
      radialLines(ctx, W * 0.66, H * 0.38, 0.3 + pre * 0.4 + k * 0.4, { color: k ? '#ffffff' : '#ffb27a', t, inner: 0.2, seed: 33 });
      const tip = handCU(ctx, t, k, { cx: W * 0.42 + (k ? -8 : 0), cy: H * 0.62 + (k ? 10 : 0), sc: lerp(1.0, 1.08, pre) + k * 0.04 });
      const a = t - ev.snap;
      if (a >= 0) {
        // flash + anel de choque + faíscas + lâminas materializando
        const ring = eo(a / 0.35);
        ctx.save(); ctx.strokeStyle = '#ffffff'; ctx.lineWidth = 30 * (1 - ring); ctx.globalAlpha = 1 - ring;
        ctx.beginPath(); ctx.arc(tip[0], tip[1], 40 + ring * 700, 0, TAU); ctx.stroke(); ctx.restore();
        glow(ctx, tip[0], tip[1], 380, 'rgba(240,200,255,1)', Math.exp(-a * 6));
        sparkBurst(ctx, tip[0], tip[1], a, { n: 40, seed: 34, speed: 1600, life: 0.45, col: '#e9c8ff', grav: 600 });
        for (let i = 0; i < 18; i++) {
          const app = a - 0.05 - i * 0.015;
          if (app < 0) continue;
          const ang = -2.6 + (i / 18) * 2.2;
          const d = 260 + h(35, i) * 380 + app * 120;
          blade(ctx, tip[0] + Math.cos(ang) * d, tip[1] + Math.sin(ang) * d * 0.8, ang + Math.PI, 90 + h(36, i) * 60, { a: clamp(app * 8), trail: 60 });
        }
        if (a < 0.07) { ctx.fillStyle = 'rgba(255,255,255,0.85)'; ctx.fillRect(0, 0, W, H); }
      }
    },
  });

  // ---------------------------------------------------------------- S4 · olho de Kael
  shot(7.1, 7.9, {
    draw(ctx, t) {
      const lt = t - 7.1;
      const ign = sm(win(lt, 0.05, 0.3));
      eyeCU(ctx, 'kael', t, {
        cx: W * 0.5, cy: H * 0.5, sc: lerp(1.15, 1.05, lt / 0.8), ign, lid: 0.25,
        refl: (c, ix, iy) => { for (let i = 0; i < 9; i++) { const k = clamp((lt - 0.5) * 3); blade(c, ix + 60 - i * 18 * (1 + k), iy - 30 + (i % 3) * 30, Math.PI - 0.3, 40 + k * 30, { a: 0.85 }); } },
      });
      // arcos elétricos ao redor
      if (ign > 0) for (let i = 0; i < 4; i++) if (h(41, i, fr(t)) < 0.6) arc(ctx, [W * (0.2 + i * 0.2), H * 0.15], [W * (0.25 + i * 0.2), H * 0.45], C.kE, 4, 41 + i, t, ign * 0.8);
      streaks(ctx, clamp((lt - 0.55) * 4) * 0.5, { dir: -1, color: 'rgba(230,220,255,0.9)', t, seed: 42 });
    },
  });

  // ---------------------------------------------------------------- S5 · a chuva de lâminas parte; Kael arranca
  const S5blades = [];
  for (let i = 0; i < 30; i++) {
    const t0 = ev.launch + i * 0.012;
    const arrive = ev.burst + 0.02 + (i % 10) * 0.045 + h(51, i) * 0.03;
    const tx = KX - 160 + h(52, i) * 420, ty = GY - 4 + hs(53, i) * 14;
    const ang = -2.2 + h(54, i) * 1.4;
    const sx = VX - 40 + Math.cos(ang) * (120 + h(55, i) * 160), sy = GY - 420 + Math.sin(ang) * (140 + h(56, i) * 140);
    S5blades.push({ t0, arrive, tx, ty, sx, sy, L: 80 + h(57, i) * 50 });
  }
  shot(7.9, 9.1, {
    cam: (t) => ({ zoom: 1.05, cx: W / 2, cy: H * 0.56, shake: shakeOf(t, [[ev.burst, 16, 7], ...S5blades.filter((_, i) => i % 6 === 0).map((b) => [b.arrive, 6, 10])]) }),
    draw(ctx, t) {
      roof(ctx, t, {});
      // rachaduras e lâminas cravadas
      for (const [i, b] of S5blades.entries()) if (t >= b.arrive) crack(ctx, b.tx, b.ty + 4, 70 + h(58, i) * 50, (t - b.arrive) / 0.15, 60 + i, { persp: 0.3, glowCol: C.vE });
      fighter(ctx, 'vex', V.command, VX, GY, 480, -1, { t, wind: 0.7, windDir: -1, power: 0.8 });
      // Kael: parado → arranque (some no alto à direita com rastro)
      const a = t - ev.burst;
      if (a < 0) {
        fighter(ctx, 'kael', K.ready, KX, GY, 470, 1, { t, wind: 0.8, windDir: -1, power: 0.4 });
      } else {
        const kp = (tt) => { const u = clamp((tt - ev.burst) / 0.28); return [lerp(KX, W * 0.7, eo(u, 2)), GY - Math.sin(u * Math.PI * 0.8) * 420 * eo(u)]; };
        const p = kp(t);
        // pós-imagens
        for (let j = 3; j >= 1; j--) { const q = kp(t - j * 0.035); ctx.save(); ctx.globalAlpha = 0.25; fighter(ctx, 'kael', K.air, q[0], q[1], 470, 1, { t, wind: 1, windDir: -1 }); ctx.restore(); }
        trail(ctx, (tt) => { const q = kp(tt); return [q[0] + 120, q[1] - 300]; }, t, { span: 0.25, color: C.kE, w: 24 });
        if (a < 0.35) fighter(ctx, 'kael', K.air, p[0], p[1], 470, 1, { t, wind: 1, windDir: -1, power: 0.8 });
        dustRing(ctx, KX, GY, a / 0.6, 320, 59);
        crack(ctx, KX, GY, 140, a / 0.12, 77, { persp: 0.3, glowCol: C.kE });
        sparkBurst(ctx, KX, GY - 10, a, { n: 26, seed: 60, speed: 900, life: 0.5, col: C.kE });
      }
      // lâminas
      for (const [i, b] of S5blades.entries()) {
        if (t < b.t0) continue;
        const u = clamp((t - b.t0) / (b.arrive - b.t0));
        const uu = ei(u, 1.6);
        const x = lerp(b.sx, b.tx, uu), y = lerp(b.sy, b.ty, uu);
        const ang = Math.atan2(b.ty - b.sy, b.tx - b.sx);
        const appear = clamp((t - b.t0) * 12);
        if (u < 1) {
          // carregando (tremendo) antes de disparar
          const hold = t < ev.launch + 0.2 ? 1 : 0;
          blade(ctx, x + (hold ? hs(61, i, fr(t)) * 3 : 0), y, ang, b.L, { a: appear, trail: u > 0 ? 260 * (1 - hold) : 0 });
        } else {
          blade(ctx, b.tx, b.ty - b.L * 0.3, ang, b.L, { a: 1 });
          sparkBurst(ctx, b.tx, b.ty, t - b.arrive, { n: 10, seed: 70 + i, speed: 600, life: 0.35, col: '#ffd9a0' });
        }
      }
      radialLines(ctx, W * 0.6, H * 0.4, a > 0 && a < 0.4 ? 0.8 : 0, { color: '#ffffff', t, inner: 0.45, seed: 62 });
    },
  });

  // ---------------------------------------------------------------- S6 · vista de cima: zigue-zague
  const TD = (p) => [W / 2 + p[0] * W * 0.44, H / 2 + p[1] * H * 0.4];
  function kaelTopFigure(ctx, x, y, dir, t, sc = 1, alpha = 1, hist = null) {
    ctx.save(); ctx.globalAlpha *= alpha;
    // sombra
    ctx.fillStyle = 'rgba(40,20,50,0.35)'; ctx.beginPath(); ctx.ellipse(x - 20 * sc, y + 26 * sc, 46 * sc, 30 * sc, dir, 0, TAU); ctx.fill();
    // cachecol pelo histórico
    if (hist) cel(ctx, (c) => ribbon(c, hist, 12 * sc, 6 * sc), { fill: '#d92b2b', shade: '#8e1520', off: [0, -4], lw: 4 });
    ctx.translate(x, y); ctx.rotate(dir);
    const sw = Math.sin(t * 22);
    // braços (balanço da corrida)
    cel(ctx, (c) => capsule(c, [0, -34 * sc], [26 * sc + sw * 16 * sc, -46 * sc], 11 * sc, 9 * sc), { fill: '#f4f1ec', shade: '#b3a9c6', off: [-3, -3], lw: 4 });
    cel(ctx, (c) => capsule(c, [0, 34 * sc], [26 * sc - sw * 16 * sc, 46 * sc], 11 * sc, 9 * sc), { fill: '#f4f1ec', shade: '#b3a9c6', off: [-3, -3], lw: 4 });
    // ombros / jaqueta
    cel(ctx, (c) => { c.beginPath(); c.ellipse(0, 0, 24 * sc, 44 * sc, 0, 0, TAU); }, { fill: '#f4f1ec', shade: '#b3a9c6', off: [-6, -8], lit: '#ffb37a', litOff: [4, 4], lw: 4 });
    // cabeça (espetos)
    const sp = [];
    for (let i = 0; i < 14; i++) { const a = (i / 14) * TAU; const r = (i % 2 ? 17 : 27) * sc * (Math.cos(a) < 0 ? 1.25 : 1); sp.push([Math.cos(a) * r - 4 * sc, Math.sin(a) * r]); }
    cel(ctx, (c) => path(c, sp), { fill: '#1f2448', shade: '#121530', off: [-3, -3], lit: '#4d78e0', litOff: [3, 3], lw: 4 });
    ctx.restore();
  }
  shot(9.1, 11.5, {
    cam: (t) => {
      const p = TD(S.kaelTop(t));
      return { zoom: 1.12, cx: lerp(W / 2, p[0], 0.35), cy: lerp(H / 2, p[1], 0.3), rot: -0.06 + (t - 9.1) * 0.03, shake: shakeOf(t, S.blades.filter((b) => b.big).map((b) => [b.t, 9, 12])) };
    },
    draw(ctx, t) {
      // piso de cima: lajotas + faixa de vidro mostrando a cidade lá embaixo
      ctx.fillStyle = '#b89a9e'; ctx.fillRect(-W * 0.5, -H * 0.5, W * 2, H * 2);
      const T = 120;
      for (let gx = -8; gx < 26; gx++) for (let gy = -6; gy < 16; gy++) {
        const x = gx * T - 200, y = gy * T - 200;
        const glassTile = gy === 4 || gy === 5;
        if (glassTile) {
          ctx.fillStyle = '#3d2346'; ctx.fillRect(x, y, T, T);
          for (let k = 0; k < 4; k++) { ctx.fillStyle = h(120, gx, gy, k) > 0.5 ? '#ffb25e' : '#7a3c6a'; ctx.fillRect(x + h(121, gx, gy, k) * T, y + h(122, gx, gy, k) * T, 6, 6); }
          ctx.fillStyle = 'rgba(200,230,255,0.18)'; ctx.fillRect(x, y, T, T);
          ctx.fillStyle = 'rgba(255,255,255,0.25)'; path(ctx, [[x + 10, y + T], [x + 30, y + T], [x + 70, y], [x + 50, y]]); ctx.fill();
        } else {
          ctx.fillStyle = (gx + gy) % 2 ? '#c4a7a7' : '#b59799'; ctx.fillRect(x, y, T, T);
        }
        ctx.strokeStyle = 'rgba(70,45,70,0.5)'; ctx.lineWidth = 3; ctx.strokeRect(x, y, T, T);
      }
      // luz quente rasante + sombra do pórtico
      const g = ctx.createLinearGradient(0, 0, W, H);
      g.addColorStop(0, 'rgba(255,150,80,0.35)'); g.addColorStop(1, 'rgba(60,20,80,0.35)');
      ctx.fillStyle = g; ctx.fillRect(-W * 0.5, -H * 0.5, W * 2, H * 2);
      // rachaduras e lâminas cravadas
      for (const [i, b] of S.blades.entries()) {
        const [x, y] = TD([b.x, b.y]);
        const a = t - b.t;
        if (a >= 0) {
          crack(ctx, x, y, b.big ? 110 : 70, a / 0.12, 130 + i, { glowCol: C.vE });
          dustRing(ctx, x, y, a / 0.45, b.big ? 160 : 100, 140 + i, { persp: 1, lw: 2 });
        }
      }
      // Kael
      const hist = [];
      for (let j = 0; j <= 10; j++) hist.push(TD(S.kaelTop(t - j * 0.028)));
      const p = hist[0], q = TD(S.kaelTop(t - 0.02));
      const dir = Math.atan2(p[1] - q[1], p[0] - q[0] + 1e-6);
      for (let j = 3; j >= 1; j--) { const pp = TD(S.kaelTop(t - j * 0.05)); kaelTopFigure(ctx, pp[0], pp[1], dir, t, 1.5, 0.2); }
      // rastros dos punhos
      trail(ctx, (tt) => { const a = TD(S.kaelTop(tt)), b = TD(S.kaelTop(tt - 0.02)); const d = Math.atan2(a[1] - b[1], a[0] - b[0] + 1e-6); return [a[0] + Math.cos(d - 1.3) * 46, a[1] + Math.sin(d - 1.3) * 46]; }, t, { span: 0.3, color: C.kE, w: 12 });
      trail(ctx, (tt) => { const a = TD(S.kaelTop(tt)), b = TD(S.kaelTop(tt - 0.02)); const d = Math.atan2(a[1] - b[1], a[0] - b[0] + 1e-6); return [a[0] + Math.cos(d + 1.3) * 46, a[1] + Math.sin(d + 1.3) * 46]; }, t, { span: 0.3, color: C.kE, w: 12 });
      kaelTopFigure(ctx, p[0], p[1], dir, t, 1.5, 1, hist.slice(1).map((pt, j) => [pt[0] + hs(150, j, fr(t)) * 3, pt[1] + hs(151, j, fr(t)) * 3]));
      // lâminas caindo / cravadas
      for (const [i, b] of S.blades.entries()) {
        const [x, y] = TD([b.x, b.y]);
        const a = t - b.t;
        const L = b.big ? 120 : 80;
        if (a < -0.14) continue;
        if (a < 0) {
          const u = 1 + a / 0.14; // 0→1
          const sx = x + 520 * (1 - u), sy = y - 380 * (1 - u);
          ctx.fillStyle = 'rgba(30,10,40,0.35)'; ctx.beginPath(); ctx.ellipse(x, y, L * 0.4 * u, 10 * u, b.ang, 0, TAU); ctx.fill();
          blade(ctx, sx, sy, Math.atan2(y - sy, x - sx), L * (1.5 - u * 0.5), { trail: 200 });
        } else {
          ctx.fillStyle = 'rgba(30,10,40,0.35)'; ctx.beginPath(); ctx.ellipse(x - 20, y + 8, L * 0.45, 9, b.ang, 0, TAU); ctx.fill();
          blade(ctx, x + Math.cos(b.ang + Math.PI) * L * 0.1, y - L * 0.05, b.ang - 0.6, L * 0.62, { a: 1 });
          sparkBurst(ctx, x, y, a, { n: 12, seed: 160 + i, speed: 700, life: 0.3, col: '#ffe0b0', grav: 0 });
          if (a < 0.05) glow(ctx, x, y, 120, 'rgba(220,170,255,0.9)', 1 - a / 0.05);
        }
      }
      // brilho violeta de Vex na borda direita
      glow(ctx, W * 1.05, H * 0.35, 500, 'rgba(176,102,255,0.6)', 0.5);
    },
    over(ctx, t) { streaks(ctx, 0.35, { dir: -1, t, seed: 170, n: 24, color: 'rgba(255,240,230,0.7)' }); },
  });

  // ---------------------------------------------------------------- S7 · quase acerta (câmera lenta)
  shot(11.5, 12.7, {
    draw(ctx, t) {
      const lt = t - 11.5;
      const slow = lt / 1.2;
      // fundo: céu borrado, dessaturado
      const g = ctx.createLinearGradient(0, 0, W, 0);
      g.addColorStop(0, '#ff9a5c'); g.addColorStop(0.5, '#a24a72'); g.addColorStop(1, '#3a2856');
      ctx.fillStyle = g; ctx.fillRect(0, 0, W, H);
      streaks(ctx, 0.25, { dir: -1, t: Math.floor(lt * 4) / 4, seed: 180, color: 'rgba(255,220,200,0.6)' });
      // Kael enorme: só a cabeça e o ombro no quadro, inclinando para trás
      const pose = PUP.lerpPose(K.dodge, P({ ...K.dodge, lean: -0.6, head: -0.5 }), slow);
      const s = 2600;
      const R0 = rig(pose, 0, 0, s, 1);
      const ox = W * 0.42 - R0.headC[0] - slow * 30, oy = H * 0.66 - R0.headC[1];
      fighter(ctx, 'kael', pose, ox, oy, s, 1, { t: 11.5 + lt * 0.12, wind: 0.5, windDir: -1, power: 0.3 });
      // a lâmina passa diante do olho
      const bx = lerp(W * 1.25, -W * 0.25, eo(slow, 1.3) * 0.5 + slow * 0.5);
      blade(ctx, bx, H * 0.64, Math.PI + 0.04, 560, { trail: 700 });
      // mechas cortadas flutuando
      if (bx < W * 0.6) for (let i = 0; i < 6; i++) {
        const a = (W * 0.6 - bx) / W;
        const x = W * 0.4 + i * 24 + a * 80 * (1 + i * 0.2), y = H * 0.5 + i * 6 + a * a * 160;
        ctx.save(); ctx.translate(x, y); ctx.rotate(a * (2 + i)); ctx.fillStyle = '#1f2448'; ctx.beginPath(); ctx.moveTo(0, 0); ctx.lineTo(40, 4); ctx.lineTo(0, 9); ctx.fill(); ctx.restore();
      }
      sparkle(ctx, bx - 300, H * 0.6, 80, 0.9, '#ffffff', 0.3);
      // vinheta de "tempo parado"
      const vg = ctx.createRadialGradient(W / 2, H / 2, H * 0.3, W / 2, H / 2, H * 0.95);
      vg.addColorStop(0, 'rgba(0,0,0,0)'); vg.addColorStop(1, 'rgba(10,5,20,0.65)');
      ctx.fillStyle = vg; ctx.fillRect(0, 0, W, H);
    },
  });

  // ---------------------------------------------------------------- S8 · derrapagem
  shot(12.7, 13.1, {
    cam: (t) => ({ zoom: 1.25, cx: W * 0.45, cy: H * 0.66, shake: shakeOf(t, [[12.7, 10, 9]]) }),
    draw(ctx, t) {
      const lt = t - 12.7;
      roof(ctx, t, { vpX: W * 0.4 });
      const x = lerp(W * 0.7, W * 0.42, eo(lt / 0.4, 3));
      // risco no piso + faíscas dos pés
      ctx.strokeStyle = 'rgba(40,20,40,0.6)'; ctx.lineWidth = 6; ctx.beginPath(); ctx.moveTo(W * 0.72, GY + 2); ctx.lineTo(x + 60, GY + 2); ctx.stroke();
      ctx.strokeStyle = 'rgba(127,232,255,0.8)'; ctx.lineWidth = 2; ctx.stroke();
      for (let j = 0; j < 6; j++) puff(ctx, x + 120 + j * 70, GY - 20 - j * 6, 40 + j * 10, 190 + j, { a: 0.7 - j * 0.1 });
      fighter(ctx, 'kael', K.skid, x, GY, 520, -1, { t, wind: 1, windDir: 1, power: 0.5 });
      sparkBurst(ctx, x - 160, GY, (lt % 0.2), { n: 16, seed: 191 + Math.floor(lt / 0.2), speed: 800, life: 0.25, col: '#ffd27a' });
      streaks(ctx, 0.5, { dir: 1, t, seed: 192, y0: H * 0.5, y1: H });
    },
  });

  // ---------------------------------------------------------------- blocos (compartilhado S9/S11)
  const BLK = [];
  for (let i = 0; i < 11; i++) {
    const side = i % 2 ? 1 : -1;
    BLK.push({ x: VX + side * (90 + (i >> 1) * 95) + hs(200, i) * 30 - 60, y: GY - 120 - h(201, i) * 330 - (i === 0 ? 120 : 0), r: 34 + h(202, i) * 38, delay: i * 0.035, metal: h(203, i) > 0.55, seed: 210 + i });
  }
  BLK.push({ x: W * 0.47, y: H * 0.52, r: 70, delay: 0.12, metal: false, seed: 299 }); // o bloco onde Kael vai pisar
  function blocks(ctx, t, { list = BLK, t0 = ev.blocks, bob = 1, dx = 0 } = {}) {
    for (const [i, b] of list.entries()) {
      const a = t - t0 - b.delay;
      if (a < 0) continue;
      const u = back(a / 0.35, 2.2);
      const y = lerp(GY + 20, b.y, u) + Math.sin(t * 2 + i) * 8 * bob;
      if (a < 0.6) { dustRing(ctx, b.x + dx, GY, a / 0.6, 160, 220 + i); crack(ctx, b.x + dx, GY, 90, a / 0.15, 230 + i, { persp: 0.3, glowCol: C.vE }); }
      rock(ctx, b.x + dx, y, b.r, a * 0.6 + i, b.seed, { aura: 0.6, metal: b.metal });
      if (a < 0.5) for (let k = 0; k < 4; k++) { const ka = a / 0.5; rock(ctx, b.x + dx + hs(240, i, k) * 150 * ka, GY - 200 * ka + 400 * ka * ka * h(241, i, k), 8 + h(242, i, k) * 8, k + a * 8, 250 + i * 4 + k, { aura: 0, lw: 2 }); }
    }
  }
  shot(13.1, 14.7, {
    cam: (t) => ({ zoom: lerp(1.08, 1.0, sm((t - 13.1) / 1.6)), cx: W * 0.55, cy: H * 0.52, shake: shakeOf(t, [[ev.blocks, 22, 5]]) }),
    draw(ctx, t) {
      roof(ctx, t, { lightning: pulseAt(t, 13.9, 0.07) });
      fighter(ctx, 'kael', K.ready, KX - 40, GY, 470, 1, { t, wind: 0.9, windDir: -1, power: 0.5 });
      const r = sm(win(t, 13.0, 13.2));
      fighter(ctx, 'vex', PUP.lerpPose(V.command, V.raise, r), VX, GY, 480, -1, { t, wind: 0.8, windDir: -1, power: 0.9 });
      blocks(ctx, t);
      glow(ctx, VX, GY - 300, 500, 'rgba(176,102,255,0.6)', 0.4 * pulseAt(t, ev.blocks, 0.3));
    },
  });

  // ---------------------------------------------------------------- S10 · salto no bloco (contra-plongée)
  shot(14.7, 16.3, {
    cam: (t) => {
      const lt = t - 14.7;
      void lt;
      return { zoom: 1.06, cx: W / 2, cy: H / 2, rot: -0.05, shake: shakeOf(t, [[ev.landBlock, 14, 8], [ev.leap, 18, 6]]) };
    },
    draw(ctx, t) {
      const lt = t - 14.7;
      const hz = H * 0.92;
      ctx.save(); ctx.translate(-W * 0.1, -H * 0.1); ctx.scale(1.2, 1.2);
      A.sky(ctx, t, { horizonY: hz, sunX: W * 0.15, storm: 0 });
      ctx.restore();
      // cabos de cima em primeiro plano
      cable(ctx, W * 0.15, -H * 0.5, 600, t, 300, { lw: 7 });
      cable(ctx, W * 0.9, -H * 0.5, 500, t, 301, { lw: 6 });
      // bloco suspenso
      const bX = W * 0.56, bY0 = H * 0.62;
      const land = t - ev.landBlock, leap = t - ev.leap;
      let bY = bY0 + Math.sin(t * 2) * 8;
      if (land > 0) bY += 40 * Math.exp(-land * 8) * Math.cos(land * 30) + (leap > 0 ? leap * 260 : 0);
      const bR = 150;
      // piso lá embaixo (borda do terraço em contra-plongée)
      ctx.fillStyle = '#4c3a52'; path(ctx, [[-W, H * 1.05], [W * 2, H * 0.95], [W * 2, H * 2], [-W, H * 2]]); ctx.fill();
      ctx.fillStyle = 'rgba(255,190,140,0.7)'; path(ctx, [[-W, H * 1.05], [W * 2, H * 0.95], [W * 2, H * 0.955], [-W, H * 1.055]]); ctx.fill();
      rock(ctx, bX, bY, bR, 0.2 + (leap > 0 ? leap * 1.5 : 0), 299, { aura: 0.7 });
      if (leap > 0) { crack(ctx, bX, bY - bR * 0.6, 160, leap / 0.12, 310, { glowCol: C.kE }); sparkBurst(ctx, bX, bY - bR * 0.7, leap, { n: 30, seed: 311, speed: 900, life: 0.6, col: C.kE }); }
      // Kael: salto → pouso → impulso
      const S0 = [W * 0.12, H * 1.05], top = [bX - 10, bY - bR * 0.82];
      let pos, pose, pw = 0.4;
      if (t < ev.jump) { pos = S0; pose = K.crouch; }
      else if (t < ev.landBlock) {
        const u = (t - ev.jump) / (ev.landBlock - ev.jump);
        pos = [lerp(S0[0], top[0], u), lerp(S0[1], top[1], u) - Math.sin(u * Math.PI) * 260];
        pose = PUP.lerpPose(K.air, K.crouch, ei(u, 4));
      } else if (t < ev.leap) { pos = top; pose = K.crouch; pw = 0.6 + land * 1.5; }
      else {
        const u = leap;
        pos = [top[0] + u * 380, top[1] - u * 420];
        pose = PUP.lerpPose(K.windup, K.windup, 0);
        pw = 1;
      }
      if (t >= ev.jump) trail(ctx, (tt) => {
        if (tt < ev.jump) return S0;
        if (tt < ev.landBlock) { const u = (tt - ev.jump) / (ev.landBlock - ev.jump); return [lerp(S0[0], top[0], u), lerp(S0[1], top[1], u) - Math.sin(u * Math.PI) * 260 - 200]; }
        if (tt < ev.leap) return [top[0], top[1] - 200];
        const u = tt - ev.leap; return [top[0] + u * 380, top[1] - u * 420 - 200];
      }, t, { span: 0.3, w: 26 });
      fighter(ctx, 'kael', pose, pos[0], pos[1], 500, 1, { t, wind: 1, windDir: -1, power: pw });
      if (leap > 0) {
        const R0 = rig(pose, pos[0], pos[1], 500, 1);
        for (let i = 0; i < 5; i++) arc(ctx, R0.handF, [R0.handF[0] + hs(320, i, fr(t)) * 260, R0.handF[1] + hs(321, i, fr(t)) * 260], C.kE, 5, 320 + i, t, 1);
        radialLines(ctx, R0.handF[0], R0.handF[1], 0.6, { color: '#ffffff', t, inner: 0.3, seed: 322 });
      }
      if (land > 0 && land < 0.4) { ctx.save(); ctx.strokeStyle = '#fff'; ctx.globalAlpha = 1 - land / 0.4; ctx.lineWidth = 8; ctx.beginPath(); ctx.ellipse(top[0], top[1] + 10, 60 + land * 800, 14 + land * 120, 0, 0, TAU); ctx.stroke(); ctx.restore(); }
    },
  });

  // ---------------------------------------------------------------- S11 · o golpe → janelas estilhaçam em câmera lenta
  const IMP = [W * 0.6, H * 0.6];
  const SH = [];
  for (let i = 0; i < 90; i++) {
    const px = -PANE + Math.floor(h(400, i) * 15) * PANE + PANE / 2;
    const t0 = ev.strike + Math.abs(px - IMP[0]) / 2600 + 0.04;
    SH.push({ px, py: H * 0.6 - h(401, i) * H * 0.11, t0, vx: (px - IMP[0]) * 0.25 + hs(402, i) * 90, vy: -120 - h(403, i) * 160, s: 10 + h(404, i) * 26, rot: h(405, i) * 6, spin: hs(406, i) * 1.5, seed: 410 + i, gold: ev.strike + 0.6 + h(407, i) * 1.6 });
  }
  const railShatter = (x) => ev.strike + Math.abs(x - IMP[0]) / 2600;
  shot(16.3, 18.7, {
    cam: (t) => {
      const lt = t - ev.strike;
      return { zoom: lerp(1.25, 1.0, eo(lt / 2.4, 2)), cx: lerp(IMP[0], W / 2, eo(lt / 2.4, 2)), cy: lerp(IMP[1] - 60, H * 0.5, eo(lt / 2.4, 2)), rot: lerp(0.06, 0, eo(lt / 2.4)), shake: shakeOf(t, [[ev.strike, 30, 5]]) };
    },
    draw(ctx, t) {
      const lt = t - ev.strike;
      const slow = 0.12; // velocidade do tempo durante a câmera lenta
      const st = lt * slow; // tempo "da cena"
      const dark = sm(win(lt, 0.15, 1.2)) * 0.8;
      roof(ctx, t, { dark, shatter: railShatter, lightning: pulseAt(t, 17.6, 0.08) * 0.8 });
      // onda de choque: elipse que se expande pelo piso + anel no ar
      const wr = 40 + lt * 2600;
      ctx.save();
      ctx.strokeStyle = 'rgba(200,250,255,0.85)'; ctx.lineWidth = 14 * Math.max(0, 1 - lt);
      ctx.beginPath(); ctx.ellipse(IMP[0], GY, wr, wr * 0.12, 0, 0, TAU); ctx.stroke();
      ctx.globalAlpha = Math.max(0, 1 - lt * 0.9); ctx.lineWidth = 30 * Math.max(0, 1 - lt * 0.8); ctx.strokeStyle = 'rgba(160,240,255,0.5)';
      ctx.beginPath(); ctx.arc(IMP[0], IMP[1], wr * 0.6, 0, TAU); ctx.stroke();
      ctx.restore();
      crack(ctx, IMP[0] + 60, GY, 380, lt / 0.2, 430, { persp: 0.25, glowCol: C.kE });
      // Vex atrás do escudo de blocos, empurrada
      fighter(ctx, 'vex', V.guard, VX + 120 + st * 120, GY, 480, -1, { t: 16.3 + st, wind: 1, windDir: 1, power: 0.6 });
      const shield = [[0, -260, 95], [-30, -120, 85], [30, -400, 80]];
      for (const [i, [dx, dy, r]] of shield.entries()) rock(ctx, IMP[0] + 120 + dx + st * (200 + i * 60), GY + dy - st * (80 + i * 40), r, 0.3 + st * (1 + i), 440 + i, { aura: 0.8 });
      // Kael congelado no impacto
      fighter(ctx, 'kael', K.punch, IMP[0] - 330 - st * 40, GY - 230 + st * 30, 480, 1, { t: 16.3 + st, wind: 1, windDir: -1, power: 1 });
      glow(ctx, IMP[0], IMP[1] - 40, 420, 'rgba(160,240,255,0.95)', Math.exp(-lt * 2.5) + 0.25);
      // cacos de vidro voando em câmera lenta
      for (const s of SH) {
        const a = t - s.t0;
        if (a < 0) continue;
        const aa = 0.15 + a * slow * 2.2; // explode rápido, depois flutua
        const x = s.px + s.vx * aa, y = s.py + s.vy * aa + 60 * aa * aa;
        const gold = clamp((t - s.gold) / 0.25);
        shard(ctx, x, y, s.s * (1 - gold * 0.4), s.rot + s.spin * aa * 3, s.seed, gold, 1);
      }
      // as faíscas-nota: cada uma acende na hora da nota da caixinha de música
      for (const n of S.sparkNotes) {
        const a = t - n.t;
        const x = W * n.x, y = H * n.y;
        if (a < -0.35) continue;
        if (a < 0) { shard(ctx, x + a * 160, y - a * 120, 26, n.i + a * 4, 500 + n.i, 0, 1); continue; }
        const k = Math.exp(-a * 2.2);
        glow(ctx, x, y, 90 + 120 * k, 'rgba(255,200,80,0.95)', 0.5 + k * 0.5);
        sparkle(ctx, x, y + a * 30, 70 * (0.5 + k), 1, '#fff0b0', a * 0.6);
        sparkBurst(ctx, x, y, a * 0.6, { n: 14, seed: 520 + n.i, speed: 500, life: 0.5, col: C.gold, grav: 300 });
      }
      embers(ctx, t, { n: 60, seed: 540, vy: 25, vx: 10, col: '#ffc45a', size: 2.5, a: clamp(lt * 1.5) });
    },
  });

  // ---------------------------------------------------------------- S12 · Vex reúne a esfera
  const SPH = [W * 0.5, H * 0.26];
  const sphereR = (t) => { const n = S.gatherHits.filter((g) => t >= g.t).length; const last = S.gatherHits[Math.max(0, n - 1)]; const p = n ? Math.exp(-(t - last.t) * 10) : 0; return 40 + n * 34 + p * 18; };
  shot(18.7, 20.3, {
    cam: (t) => ({ zoom: lerp(1.0, 1.08, (t - 18.7) / 1.6), cx: W / 2, cy: H * 0.5, rot: 0.04, shake: shakeOf(t, S.gatherHits.map((g) => [g.t, 10, 9])) }),
    draw(ctx, t) {
      // céu escuro de tempestade, contra-plongée
      A.sky(ctx, t, { horizonY: H * 1.15, sunX: W * 0.08, dark: 0.75, lightning: (h(600, Math.floor(t * 5)) > 0.7 ? 1 : 0) * 0.9, storm: 1 });
      ctx.fillStyle = 'rgba(25,10,40,0.55)'; ctx.fillRect(0, 0, W, H);
      // destroços convergindo
      for (let i = 0; i < 60; i++) {
        const t0 = ev.gather + (i % 8) * BEAT - 0.35 + h(601, i) * 0.1;
        const u = (t - t0) / 0.38;
        if (u < 0 || u >= 1) continue;
        const a = h(602, i) * TAU;
        const d = (1 - ei(u, 2)) * (W * 0.7);
        rock(ctx, SPH[0] + Math.cos(a) * d, SPH[1] + Math.sin(a) * d * 0.6, 14 + h(603, i) * 26, u * 6, 610 + i, { aura: 0.5, metal: i % 3 === 0 });
        lightStroke(ctx, [[SPH[0] + Math.cos(a) * (d + 160), SPH[1] + Math.sin(a) * (d + 160) * 0.6], [SPH[0] + Math.cos(a) * d, SPH[1] + Math.sin(a) * d * 0.6]], C.vE, 3, 0.6);
      }
      const R = sphereR(t);
      sphere(ctx, SPH[0], SPH[1], R, t, { n: R / 300, spin: t * 0.3 });
      // relâmpagos da esfera ao céu
      for (let i = 0; i < 3; i++) if (h(620, i, fr(t)) > 0.55) arc(ctx, [SPH[0] + hs(621, i) * R, SPH[1] - R * 0.8], [SPH[0] + hs(622, i, fr(t)) * 700, -50], C.vE, 4, 620 + i, t, 0.9);
      // anel em cada batida
      for (const g of S.gatherHits) { const a = t - g.t; if (a >= 0 && a < 0.3) { ctx.save(); ctx.strokeStyle = '#e2b5ff'; ctx.globalAlpha = 1 - a / 0.3; ctx.lineWidth = 10; ctx.beginPath(); ctx.arc(SPH[0], SPH[1], R + a * 900, 0, TAU); ctx.stroke(); ctx.restore(); } }
      fighter(ctx, 'vex', V.gather, W * 0.5, H * 1.22, 760, -1, { t, wind: 1, windDir: 1, power: 1 });
      embers(ctx, t, { n: 50, seed: 630, vy: -160, vx: 0, col: '#d9a8ff', size: 3, a: 0.8 });
    },
  });

  // ---------------------------------------------------------------- S13 · punho carregando → olhar
  shot(20.3, 21.9, {
    cam: (t) => ({ zoom: 1, shake: shakeOf(t, [[20.3, 6, 3], [ev.chargeFace, 8, 5]]) }),
    draw(ctx, t) {
      if (t < ev.chargeFace) {
        const k = sm(win(t, 20.3, 21.0));
        const g = ctx.createRadialGradient(W / 2, H / 2, 0, W / 2, H / 2, W * 0.7);
        g.addColorStop(0, '#2a5a8a'); g.addColorStop(1, '#0a0a1e');
        ctx.fillStyle = g; ctx.fillRect(0, 0, W, H);
        radialLines(ctx, W / 2, H * 0.48, 0.5 + k * 0.5, { color: '#9ff4ff', t, inner: 0.25, seed: 640 });
        fistCU(ctx, t, k, { sc: lerp(0.95, 1.12, k) });
      } else {
        eyeCU(ctx, 'kael', t, {
          cx: W * 0.52, cy: H * 0.5, sc: lerp(1.2, 1.3, win(t, ev.chargeFace, 21.9)), ign: 1, lid: 0.35,
          refl: (c, ix, iy) => { c.save(); c.globalAlpha = 0.9; sphere(c, ix + 20, iy - 20, 60, t, { n: 0.6, glowA: 0.6 }); c.restore(); },
        });
        for (let i = 0; i < 6; i++) if (h(650, i, fr(t)) < 0.5) arc(ctx, [W * h(651, i), 0], [W * h(652, i, fr(t)), H * 0.4], C.kE, 5, 650 + i, t, 0.9);
      }
    },
  });

  // ---------------------------------------------------------------- S14 · o arremesso
  shot(21.9, 22.7, {
    cam: (t) => ({ zoom: 1.0, cx: W / 2, cy: H * 0.5, shake: shakeOf(t, [[ev.throw, 20, 5]]) }),
    draw(ctx, t) {
      const a = t - ev.throw;
      roof(ctx, t, { dark: 0.7, broken: 0.75, lightning: pulseAt(t, ev.throw, 0.06) });
      fighter(ctx, 'vex', a < 0.12 ? V.gather : V.throw, VX + 80, GY, 480, -1, { t, wind: 1, windDir: -1, power: 1 });
      const x = lerp(VX + 40, W * 0.48, eo(a / 0.8, 2)), y = lerp(H * 0.2, H * 0.4, eo(a / 0.8));
      streaks(ctx, 0.6, { dir: 1, t, seed: 660, y0: y - 300, y1: y + 300, color: 'rgba(220,180,255,0.7)' });
      sphere(ctx, x, y, 290, t, { n: 1, spin: t * 2 });
      fighter(ctx, 'kael', K.charge, KX - 60, GY, 470, 1, { t, wind: 1, windDir: -1, power: 1 });
      glow(ctx, KX - 60, GY - 200, 400, 'rgba(127,232,255,0.6)', 0.5);
    },
  });

  // ---------------------------------------------------------------- S15 · a investida em linha reta
  shot(22.7, ev.clash, {
    cam: (t) => ({ zoom: lerp(1.0, 1.15, win(t, 22.7, ev.hush)), cx: W * 0.5, cy: H * 0.55, shake: t < ev.hush ? shakeOf(t, [[ev.dash, 16, 2]]) : null }),
    draw(ctx, t) {
      const tf = Math.min(t, ev.hush); // o hush congela a imagem
      const a = tf - ev.dash;
      // fundo correndo: céu escuro + parapeito + piso deslizando
      A.sky(ctx, tf, { horizonY: H * 0.5, dark: 0.75, scroll: -a * 3000 });
      ctx.fillStyle = 'rgba(25,10,40,0.5)'; ctx.fillRect(0, 0, W, H);
      ctx.save(); ctx.translate(-((a * 2600) % PANE), 0); rail(ctx, tf, H * 0.64, { broken: 0.6 }); ctx.restore();
      floor(ctx, tf, H * 0.64, W * 0.5 - ((a * 2600) % 110), H * 0.5, 0.7);
      streaks(ctx, 0.9, { dir: -1, t: tf, seed: 670, n: 60, color: 'rgba(200,240,255,0.85)' });
      // esfera vindo
      const u = clamp((tf - ev.dash) / (ev.clash - ev.dash));
      const sR = lerp(220, 420, u), sx = lerp(W * 1.15, W * 0.78, u), sy = H * 0.45;
      sphere(ctx, sx, sy, sR, tf, { n: 1, spin: tf * 2.5 });
      // Kael correndo em linha reta, punho direito à frente
      const kx = W * 0.32, ky = GY + 30;
      const pose = runPose(a * 3.2, 0.62, [0.62, -0.62]);
      fighter(ctx, 'kael', pose, kx, ky, 500, 1, { t: tf, wind: 1, windDir: -1, power: 1 });
      const R0 = rig(pose, kx, ky, 500, 1);
      // rastro enorme do punho
      lightStroke(ctx, [[-100, R0.handF[1] + 10], [R0.handF[0] - 60, R0.handF[1]]], C.kE, 50, 0.9);
      glow(ctx, R0.handF[0], R0.handF[1], 280, 'rgba(127,232,255,1)', 1);
      for (let i = 0; i < 4; i++) arc(ctx, R0.handF, [R0.handF[0] + 80 + h(680, i, fr(tf)) * 220, R0.handF[1] + hs(681, i, fr(tf)) * 240], C.kE, 5, 680 + i, tf, 1);
    },
    // hush: a imagem congela e perde a cor
    post: (t) => (t >= ev.hush ? 'hush' : null),
  });

  // ---------------------------------------------------------------- CHOQUE (quadros de impacto)
  function clashComp(ctx, t) {
    const g = ctx.createLinearGradient(0, 0, W, 0);
    g.addColorStop(0, '#20305a'); g.addColorStop(1, '#3a1458');
    ctx.fillStyle = g; ctx.fillRect(0, 0, W, H);
    radialLines(ctx, W * 0.52, H * 0.46, 1, { color: '#ffffff', t, inner: 0.1, seed: 700, n: 140 });
    sphere(ctx, W * 0.78, H * 0.46, 470, t, { n: 1, spin: 0.4 });
    const pose = K.punch;
    fighter(ctx, 'kael', pose, W * 0.18, H * 0.86, 640, 1, { t, wind: 1, windDir: -1, power: 1 });
    glow(ctx, W * 0.52, H * 0.46, 700, 'rgba(230,250,255,1)', 1);
    for (let i = 0; i < 10; i++) { const a = (i / 10) * TAU + fr(t); arc(ctx, [W * 0.52, H * 0.46], [W * 0.52 + Math.cos(a) * 700, H * 0.46 + Math.sin(a) * 500], i % 2 ? C.kE : C.vE, 8, 710 + i, t, 1); }
  }
  shot(ev.clash, ev.exterior, {
    cam: (t) => ({ zoom: 1.05, shake: shakeOf(t, [[ev.clash, 40, 3]]) }),
    draw(ctx, t) { clashComp(ctx, t); },
    post: (t) => {
      const a = t - ev.clash;
      if (a < 1 / 30) return 'white';
      if (a < 2 / 30) return 'invert';
      if (a < 3 / 30) return 'red';
      if (a < 4 / 30) return 'invert';
      if (a < 5 / 30) return 'red';
      if (a < 6 / 30) return 'invert';
      return 'white';
    },
  });

  // ---------------------------------------------------------------- S16 · a explosão de pressão vista de fora
  shot(ev.exterior, ev.after, {
    cam: (t) => ({ zoom: lerp(0.9, 0.98, win(t, ev.exterior, ev.after)), cx: W / 2, cy: H * 0.5, shake: shakeOf(t, [[ev.exterior, 26, 1.6]]) }),
    draw(ctx, t) {
      const a = t - ev.exterior;
      const push = eo(a / 2.2, 2);
      A.sky(ctx, t, { horizonY: H * 0.95, sunX: W * 0.12, push, pushX: W * 0.5, pushY: H * 0.3, dark: 0.35, lightning: pulseAt(t, ev.exterior + 1.1, 0.08) });
      A.city(ctx, t, H * 0.97, {});
      tower(ctx, t, W * 0.5, H * 0.42, { w: 340, shake: 9 * Math.exp(-a * 1.2), shatterT: ev.exterior + 0.1, dome: a < 1.6 ? eo(a / 0.6) * (1 - win(a, 0.8, 1.6) * 0.8) : 0.2 * Math.exp(-(a - 1.6)) });
      // anel de pressão achatado empurrando tudo
      const rr = 60 + eo(a / 1.8, 2) * W * 1.1;
      ctx.save();
      ctx.strokeStyle = 'rgba(240,250,255,0.9)'; ctx.globalAlpha = Math.max(0, 1 - a / 1.8); ctx.lineWidth = 26;
      ctx.beginPath(); ctx.ellipse(W * 0.5, H * 0.4, rr, rr * 0.22, 0, 0, TAU); ctx.stroke();
      ctx.lineWidth = 8; ctx.beginPath(); ctx.ellipse(W * 0.5, H * 0.4, rr * 0.8, rr * 0.8, 0, Math.PI, TAU); ctx.stroke();
      ctx.restore();
      // destroços e faíscas lançados
      for (let i = 0; i < 40; i++) {
        const ang = -Math.PI + h(750, i) * Math.PI, sp = 300 + h(751, i) * 700;
        const x = W * 0.5 + Math.cos(ang) * sp * a, y = H * 0.4 + Math.sin(ang) * sp * a * 0.6 + 250 * a * a;
        if (i % 2) rock(ctx, x, y, 6 + h(752, i) * 12, a * 4 + i, 760 + i, { aura: 0, lw: 2 }); else sparkle(ctx, x, y, 14, Math.max(0, 1 - a * 0.4), '#ffd27a', a * 3);
      }
      // o branco do clarão se dissolvendo
      const f = Math.exp(-a * 7);
      if (f > 0.01) { ctx.fillStyle = `rgba(255,255,252,${f})`; ctx.fillRect(-W, -H, W * 3, H * 3); }
    },
  });

  // ---------------------------------------------------------------- S17/S18 · rescaldo e plano final
  function twisted(ctx, x, y, s, seed, flip = 1) {
    // viga retorcida em primeiro plano
    const pts = [];
    for (let i = 0; i <= 7; i++) pts.push([x + flip * (i * 40 * s + Math.sin(i * 0.9 + seed) * 30 * s), y - i * 60 * s + (i > 4 ? (i - 4) * (i - 4) * 18 * s : 0)]);
    cel(ctx, (c) => ribbon(c, pts, 20 * s, 9 * s), { fill: '#2e2438', shade: '#17111f', off: [6 * s * flip, -6 * s], lit: '#ff9a62', litOff: [-3 * s * flip, 3 * s], lw: 5 });
    sparkle(ctx, pts[7][0], pts[7][1], 22, 0.5 + 0.5 * Math.sin(seed + fr(pts[0][0]) * 0), '#ffd27a');
  }
  function aftermath(ctx, t, { zoom = 1 } = {}) {
    const a = t - ev.after;
    roof(ctx, t, { dark: 0.55, broken: 0.85, lightning: pulseAt(t, 28.6, 0.07) + pulseAt(t, 31.9, 0.07), noRail: false });
    void zoom;
    // plataforma inclinada: o piso todo gira (os lutadores também)
    ctx.save();
    ctx.translate(W / 2, GY); ctx.rotate(-0.07); ctx.translate(-W / 2, -GY);
    // laje rachada
    ctx.fillStyle = '#6f5468'; path(ctx, [[-200, GY - 6], [W + 200, GY - 6], [W + 200, H * 1.4], [-200, H * 1.4]]); ctx.fill();
    ctx.fillStyle = 'rgba(255,190,140,0.5)'; ctx.fillRect(-200, GY - 6, W + 400, 4);
    crack(ctx, W * 0.5, GY + 30, 420, 1, 800, { persp: 0.25 });
    crack(ctx, W * 0.2, GY + 60, 220, 1, 801, { persp: 0.25 });
    const brk = Math.sin(t * 1.3) * 0.02;
    fighter(ctx, 'kael', P({ ...K.stance, lean: 0.24 + brk, hip: [0, -0.44 + brk * 0.5] }), W * 0.3, GY, 470, 1, { t, wind: 0.9, windDir: -1, power: 0.35 + 0.25 * (h(810, Math.floor(t * 8)) > 0.6 ? 1 : 0) });
    fighter(ctx, 'vex', P({ ...V.stance, handF: [0.28, -0.74], lean: 0.08 - brk }), W * 0.72, GY, 480, -1, { t, wind: 0.9, windDir: -1, power: 0.4 });
    rock(ctx, W * 0.82, GY - 380 + Math.sin(t * 1.8) * 12, 34, t * 0.3, 820, { aura: 0.6 });
    rock(ctx, W * 0.62, GY - 470 + Math.sin(t * 1.5 + 1) * 10, 24, t * 0.4, 821, { aura: 0.6, metal: true });
    ctx.restore();
    // ferragens retorcidas em primeiro plano
    twisted(ctx, -20, H * 1.05, 1.4, 1, 1);
    twisted(ctx, W + 20, H * 1.08, 1.6, 2, -1);
    // faíscas caindo + vento
    embers(ctx, t, { n: 70, seed: 830, vy: 90, vx: -60, col: '#ffc45a', size: 2.6, a: 1 });
    streaks(ctx, 0.12, { dir: -1, t, seed: 831, n: 14, color: 'rgba(255,230,210,0.6)' });
    // fumaça se dissipando
    const k = clamp(a / 2.6);
    for (let i = 0; i < 16; i++) {
      const side = i % 2 ? 1 : -1;
      const x = W * 0.5 + hs(840, i) * W * 0.35 + side * eo(k, 2) * W * (0.5 + h(841, i) * 0.4);
      const y = H * (0.25 + h(842, i) * 0.65) - k * 120;
      puff(ctx, x, y, 220 + h(843, i) * 220, 850 + i, { col: '#9a8496', shade: '#5e4a62', lit: '#d9a08e', a: (1 - k) * 0.95, lw: 0 });
    }
  }
  shot(ev.after, ev.final, {
    cam: (t) => ({ zoom: lerp(1.0, 1.08, sm(win(t, ev.after, ev.final))), cx: W / 2, cy: H * 0.55 }),
    draw(ctx, t) { aftermath(ctx, t); },
  });
  shot(ev.final, S.DURATION + 1, {
    cam: (t) => ({ zoom: lerp(1.18, 0.98, eo(win(t, ev.final, ev.end), 2)), cx: W / 2, cy: H * 0.5 }),
    draw(ctx, t) { aftermath(ctx, t); },
    over(ctx, t) {
      const k = t - ev.endCard;
      if (k <= 0) return;
      ctx.fillStyle = `rgba(10,5,20,${0.4 * clamp(k * 2)})`; ctx.fillRect(0, H * 0.06, W, H * 0.22);
      stamp(ctx, 'KAEL', W * 0.36, H * 0.17, 110, k, { color: '#bff6ff', sw: 0.12 });
      stamp(ctx, '×', W * 0.5, H * 0.17, 90, k - 0.15, { color: '#ffd27a', sw: 0.12 });
      stamp(ctx, 'VEX', W * 0.63, H * 0.17, 110, k - 0.3, { color: '#e2b5ff', sw: 0.12 });
      stamp(ctx, 'COLAPSO NO MIRANTE DE VIDRO', W * 0.5, H * 0.255, 30, k - 0.7, { fam: 'Inter', weight: '800', color: '#ffb36a', stroke: null, track: 10 });
    },
  });

  globalThis.SCN = { shots, cam, K, V, sm, win, runPose };
})();
