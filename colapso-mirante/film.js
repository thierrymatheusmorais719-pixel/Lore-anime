// O FILME — escolhe o plano do instante t, aplica a câmera e os quadros de impacto.
// Tudo é função pura de t: qualquer quadro pode ser renderizado em qualquer ordem.
(function () {
  const G = globalThis.G, S = globalThis.SCORE, SCN = globalThis.SCN, Studio = globalThis.Studio, U = globalThis.U;
  const { ev } = S;
  const W = G.W, H = G.H;
  let scratch = null;

  function shotAt(t) {
    for (const s of SCN.shots) if (t >= s.t0 && t < s.t1) return s;
    return SCN.shots[SCN.shots.length - 1];
  }

  /** Efeitos de quadro inteiro: impacto invertido, vermelho/preto, branco, congelado. */
  function frameFx(ctx, mode) {
    if (!mode) return;
    const cv = ctx.canvas;
    if (!scratch || scratch.width !== cv.width || scratch.height !== cv.height) { scratch = document.createElement('canvas'); scratch.width = cv.width; scratch.height = cv.height; }
    const sx = scratch.getContext('2d');
    sx.setTransform(1, 0, 0, 1, 0, 0);
    sx.globalCompositeOperation = 'copy';
    ctx.save();
    ctx.setTransform(1, 0, 0, 1, 0, 0);
    if (mode === 'invert') {
      sx.filter = 'grayscale(1) contrast(9) brightness(1.1) invert(1)'; sx.drawImage(cv, 0, 0); sx.filter = 'none';
      ctx.globalCompositeOperation = 'copy'; ctx.drawImage(scratch, 0, 0);
    } else if (mode === 'red') {
      sx.filter = 'grayscale(1) contrast(9) brightness(0.9)'; sx.drawImage(cv, 0, 0); sx.filter = 'none';
      ctx.globalCompositeOperation = 'copy'; ctx.drawImage(scratch, 0, 0);
      ctx.globalCompositeOperation = 'multiply'; ctx.fillStyle = '#ff1f2a'; ctx.fillRect(0, 0, cv.width, cv.height);
    } else if (mode === 'white') {
      sx.filter = 'grayscale(1) contrast(6) brightness(1.6)'; sx.drawImage(cv, 0, 0); sx.filter = 'none';
      ctx.globalCompositeOperation = 'copy'; ctx.drawImage(scratch, 0, 0);
      ctx.globalCompositeOperation = 'source-over'; ctx.fillStyle = 'rgba(255,255,250,0.55)'; ctx.fillRect(0, 0, cv.width, cv.height);
    } else if (mode === 'redbrush') {
      // silhueta em tinta preta sobre vermelho + pinceladas diagonais
      sx.filter = 'grayscale(1) contrast(12) brightness(1.15)'; sx.drawImage(cv, 0, 0); sx.filter = 'none';
      ctx.globalCompositeOperation = 'copy'; ctx.drawImage(scratch, 0, 0);
      ctx.globalCompositeOperation = 'multiply'; ctx.fillStyle = '#ff2a1f'; ctx.fillRect(0, 0, cv.width, cv.height);
      ctx.globalCompositeOperation = 'source-over';
      const k = cv.width / W, r = U.mulberry32(Math.floor(performance.now ? 7 : 7));
      for (let i = 0; i < 70; i++) {
        const x = r() * cv.width, y = r() * cv.height, L = (80 + r() * 420) * k, ang = -0.45 + (r() - 0.5) * 0.2;
        ctx.save(); ctx.translate(x, y); ctx.rotate(ang);
        ctx.fillStyle = r() > 0.25 ? 'rgba(20,4,8,0.85)' : 'rgba(255,120,100,0.7)';
        ctx.beginPath(); ctx.moveTo(-L / 2, 0); ctx.quadraticCurveTo(0, -(4 + r() * 10) * k, L / 2, 0); ctx.quadraticCurveTo(0, (2 + r() * 6) * k, -L / 2, 0); ctx.fill();
        ctx.restore();
      }
    } else if (mode === 'hush') {
      sx.filter = 'grayscale(1) contrast(2.2) brightness(0.45)'; sx.drawImage(cv, 0, 0); sx.filter = 'none';
      ctx.globalCompositeOperation = 'copy'; ctx.drawImage(scratch, 0, 0);
      ctx.globalCompositeOperation = 'source-over'; ctx.fillStyle = 'rgba(20,30,60,0.25)'; ctx.fillRect(0, 0, cv.width, cv.height);
    }
    ctx.restore();
  }

  /** Aberração cromática leve nos golpes. */
  function chroma(ctx, amt) {
    if (amt <= 0.02) return;
    const cv = ctx.canvas;
    if (!scratch || scratch.width !== cv.width) { scratch = document.createElement('canvas'); scratch.width = cv.width; scratch.height = cv.height; }
    const sx = scratch.getContext('2d');
    sx.setTransform(1, 0, 0, 1, 0, 0); sx.globalCompositeOperation = 'copy'; sx.drawImage(cv, 0, 0);
    ctx.save(); ctx.setTransform(1, 0, 0, 1, 0, 0);
    ctx.globalCompositeOperation = 'screen'; ctx.globalAlpha = 0.35 * amt;
    const d = 10 * amt * (cv.width / W);
    ctx.filter = 'sepia(1) saturate(8) hue-rotate(-50deg)'; ctx.drawImage(scratch, d, 0);
    ctx.filter = 'sepia(1) saturate(8) hue-rotate(160deg)'; ctx.drawImage(scratch, -d, 0);
    ctx.restore();
  }

  const hits = [ev.burst, ev.blocks, ev.strike, ev.throw, ev.dash, ev.exterior];

  Studio.film({
    fadeOut: 1.2,
    post: (t) => ({ paper: 0, grain: 0.035, vignette: 0.3, bloom: 0.45 }),
    draw(ctx, t) {
      const s = shotAt(t);
      const base = ctx.getTransform();
      ctx.save();
      if (s.cam) SCN.cam(ctx, s.cam(t));
      s.draw(ctx, t);
      ctx.restore();
      if (s.over) { ctx.save(); s.over(ctx, t); ctx.restore(); }
      ctx.setTransform(base);
      let ch = 0;
      for (const h of hits) if (t >= h && t < h + 0.3) ch = Math.max(ch, 1 - (t - h) / 0.3);
      chroma(ctx, ch);
      if (s.paint) globalThis.PAINT.texture(ctx, 0.2);
      frameFx(ctx, s.post ? s.post(t) : null);
      // letterbox cinematográfico
      ctx.fillStyle = '#050508';
      ctx.fillRect(0, 0, W, H * 0.045); ctx.fillRect(0, H * 0.955, W, H * 0.05);
      void U;
    },
  });
})();
