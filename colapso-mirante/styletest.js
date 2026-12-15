// Teste de estilo (planos em t = 100..103, fora do filme): contraluz, céu pintado, câmera baixa.
(function () {
  const U = globalThis.U, G = globalThis.G, A = globalThis.ART, PUP = globalThis.PUP, PAINT = globalThis.PAINT, SCN = globalThis.SCN;
  const { clamp, lerp } = U;
  const W = G.W, H = G.H;
  const { K, V } = SCN;
  const { C, glow, lightStroke, cable, blade, shard, embers, streaks, h, hs } = A;
  const TAU = Math.PI * 2;

  function slab(ctx, y, { tilt = 0, col = '#2a1d2e', glint = 1 } = {}) {
    // laje do terraço vista de baixo/rasante, pintada
    ctx.save();
    ctx.translate(W / 2, y); ctx.rotate(tilt); ctx.translate(-W / 2, -y);
    const g = ctx.createLinearGradient(0, y, 0, y + H * 0.5);
    g.addColorStop(0, '#6b4458'); g.addColorStop(0.08, '#3b2838'); g.addColorStop(1, '#160f1a');
    ctx.fillStyle = g; ctx.fillRect(-W, y, W * 3, H);
    // reflexo do sol no piso polido (pinceladas horizontais)
    const r = U.mulberry32(5);
    for (let i = 0; i < 500; i++) {
      const x = W * 0.12 + (r() - 0.5) * W * 0.5 * (1 + r()), yy = y + 4 + r() * r() * H * 0.25;
      PAINT.dab(ctx, x, yy, 20 + r() * 70, 1.5 + r() * 2.5, 0, r() > 0.5 ? '#ffb070' : '#ff8a5a', 0.25 * glint * (1 - (yy - y) / (H * 0.25)));
    }
    ctx.globalAlpha = 1;
    // parapeito de vidro: montantes escuros + vidro com reflexo
    for (let x = -300; x < W + 300; x += 210) {
      ctx.fillStyle = 'rgba(255,200,170,0.10)'; ctx.fillRect(x, y - 120, 210, 120);
      ctx.fillStyle = 'rgba(255,230,210,0.22)'; ctx.beginPath(); ctx.moveTo(x + 40, y); ctx.lineTo(x + 70, y); ctx.lineTo(x + 140, y - 120); ctx.lineTo(x + 110, y - 120); ctx.fill();
      ctx.fillStyle = col; ctx.fillRect(x - 3, y - 126, 6, 126);
    }
    ctx.fillStyle = col; ctx.fillRect(-W, y - 130, W * 3, 7);
    ctx.fillStyle = 'rgba(255,170,110,0.9)'; ctx.fillRect(-W, y - 130, W * 3, 2);
    ctx.fillStyle = 'rgba(255,190,140,0.8)'; ctx.fillRect(-W, y, W * 3, 2);
    ctx.restore();
  }
  function blurDraw(ctx, px, fn) { ctx.save(); ctx.filter = `blur(${px}px)`; fn(); ctx.restore(); }

  const shots = SCN.shots;
  // A · plano geral extremo: céu pintado enorme, os dois minúsculos
  shots.unshift({
    t0: 0, t1: 1,
    cam: () => ({ rot: -0.035, zoom: 1.04 }),
    draw(ctx, t) {
      PAINT.sky(ctx, t, { y: -H * 0.12 });
      A.city(ctx, t, H * 0.86, { zoom: 0.5 });
      // névoa quente no horizonte
      const g = ctx.createLinearGradient(0, H * 0.7, 0, H * 0.9);
      g.addColorStop(0, 'rgba(255,170,110,0)'); g.addColorStop(1, 'rgba(255,150,100,0.55)');
      ctx.fillStyle = g; ctx.fillRect(-W, H * 0.7, W * 3, H * 0.2);
      slab(ctx, H * 0.86, { tilt: 0 });
      // cabos e pórtico em silhueta
      ctx.strokeStyle = '#1b1220'; ctx.lineWidth = 6;
      ctx.beginPath(); ctx.moveTo(W * 0.9, H * 0.86); ctx.lineTo(W * 0.93, H * 0.1); ctx.moveTo(W * 0.96, H * 0.86); ctx.lineTo(W * 0.94, H * 0.1); ctx.stroke();
      cable(ctx, W * 0.3, -20, 380, t, 3, { lw: 3 });
      cable(ctx, W * 0.55, -20, 260, t, 8, { lw: 3 });
      PUP.fighter(ctx, 'kael', K.stance, W * 0.31, H * 0.86, 190, 1, { t, wind: 1, windDir: -1, tone: 0.8, power: 0.3 });
      PUP.fighter(ctx, 'vex', V.stance, W * 0.66, H * 0.86, 195, -1, { t, wind: 0.9, windDir: -1, tone: 0.8, power: 0.3 });
      embers(ctx, t, { n: 50, seed: 3, vy: -15, vx: -60, col: '#ffd59a', size: 1.8, a: 0.7 });
      // primeiro plano desfocado: cacos e destroços flutuando
      blurDraw(ctx, 6, () => { for (let i = 0; i < 6; i++) A.rock(ctx, W * (0.05 + i * 0.19), H * (0.92 + hs(4, i) * 0.06), 30 + h(5, i) * 40, i, 30 + i, { aura: 0, lw: 3 }); });
    },
  });
  // B · contra-plongée: Kael corre, cachecol gigante, contraluz
  function bComp(ctx, t) {
    PAINT.sky(ctx, t, { y: H * 0.1, scroll: 300 });
    slab(ctx, H * 0.97, { tilt: 0.06 });
    const pose = PUP.P({ hip: [0, -0.5], lean: 0.5, footF: [0.3, -0.12], footB: [-0.34, -0.02], handF: [0.62, -0.7], handB: [-0.25, -0.52], head: -0.3, squint: 0.7, mouth: 1 });
    const R = PUP.rig(pose, W * 0.36, H * 1.3, 1250, 1);
    lightStroke(ctx, [[-50, R.handF[1] + 60], [W * 0.15, R.handF[1] + 30], [R.handF[0] - 40, R.handF[1]]], C.kE, 18, 0.85, true);
    PUP.fighter(ctx, 'kael', pose, W * 0.36, H * 1.3, 1250, 1, { t, wind: 1, windDir: -1, tone: 0.75, power: 0.5 });
    glow(ctx, R.handF[0], R.handF[1], 170, 'rgba(127,232,255,1)', 0.9);
    for (let i = 0; i < 4; i++) A.arc(ctx, R.handF, [R.handF[0] + 60 + h(6, i) * 240, R.handF[1] + hs(7, i) * 260], C.kE, 4, 60 + i, t, 1);
    // lâminas passando em primeiro plano, desfocadas
    blurDraw(ctx, 5, () => { blade(ctx, W * 0.82, H * 0.3, Math.PI + 0.1, 520, { trail: 500 }); blade(ctx, W * 0.95, H * 0.75, Math.PI - 0.05, 420, { trail: 400 }); });
    streaks(ctx, 0.35, { dir: -1, t, seed: 9, n: 30, color: 'rgba(255,235,220,0.6)' });
    embers(ctx, t, { n: 40, seed: 11, vy: -40, vx: -300, col: '#ffd59a', size: 2.2, a: 0.8 });
  }
  shots.unshift({ t0: 1, t1: 2, cam: () => ({ rot: 0.08, zoom: 1.05 }), draw: bComp });
  // C · quadro de impacto vermelho/preto em pincelada
  shots.unshift({ t0: 2, t1: 3, cam: () => ({ rot: 0.08, zoom: 1.05 }), draw: bComp, post: () => 'redbrush' });
})();
