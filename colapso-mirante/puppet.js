// PUPPET — Kael e Vex como marionetes 2D de perfil: esqueleto com IK de 2 ossos, cel shading,
// luz de borda do pôr do sol, contorno de tinta, cachecol / rabo de cavalo / abas do casaco como fitas
// que reagem ao vento. Pose = posições em unidades da altura do corpo (x para frente, y para baixo).
(function () {
  const U = globalThis.U, A = globalThis.ART;
  const { clamp, lerp } = U;
  const { C, cel, capsule, ribbon, glow, smoothPath, path, mk } = A;

  const L = { thigh: 0.28, shin: 0.29, torso: 0.31, upper: 0.18, fore: 0.17, headR: 0.068 };

  const PAL = {
    kael: {
      skin: '#f6cfae', skinS: '#d4937f', hair: '#1f2448', hairS: '#121530', hairL: '#4d78e0',
      top: '#f4f1ec', topS: '#b3a9c6', trim: '#ff7a1a', pants: '#2c3042', pantsS: '#1a1c2a',
      boot: '#3a2a2a', bootS: '#211616', scarf: '#d92b2b', scarfS: '#8e1520', glove: '#2b2f40',
      eye: '#2fd3ff', energy: '#7fe8ff', rim: '#ffb37a',
    },
    vex: {
      skin: '#f5d9c8', skinS: '#cf9f9a', hair: '#b7a2ee', hairS: '#7b66b8', hairL: '#efe2ff',
      top: '#2a2036', topS: '#140e1c', trim: '#b58cff', pants: '#1c1626', pantsS: '#0e0a14',
      boot: '#1b1424', bootS: '#0b0810', coat: '#2a2036', coatS: '#150f1e', lining: '#6a2f7a',
      glove: '#3a2c4c', eye: '#c76bff', energy: '#b066ff', rim: '#ff9e6a',
    },
  };

  // ------------------------------------------------------------ poses
  const BASE = {
    hip: [0, -0.5], lean: 0.05, head: 0, footF: [0.14, 0], footB: [-0.14, 0],
    handF: [0.18, -0.72], handB: [0.05, -0.68], fistF: 1, fistB: 1, eyeGlow: 0, squint: 0, mouth: 0,
  };
  const P = (o) => Object.assign({}, BASE, o);
  function lerpPose(a, b, k) {
    const o = {};
    for (const key of Object.keys(BASE)) {
      const va = a[key] ?? BASE[key], vb = b[key] ?? BASE[key];
      o[key] = Array.isArray(va) ? [lerp(va[0], vb[0], k), lerp(va[1], vb[1], k)] : lerp(va, vb, k);
    }
    return o;
  }
  /** Interpola uma lista de chaves [[t, pose, easeName?], ...] em t (com segurar nas extremidades). */
  function keyed(keys, t) {
    if (t <= keys[0][0]) return keys[0][1];
    for (let i = 0; i < keys.length - 1; i++) {
      const [t0, p0] = keys[i], [t1, p1, e] = keys[i + 1];
      if (t <= t1) {
        let k = (t - t0) / (t1 - t0 || 1);
        k = e === 'snap' ? 1 - Math.pow(1 - k, 4) : e === 'in' ? k * k * k : e === 'lin' ? k : k * k * (3 - 2 * k);
        return lerpPose(p0, p1, k);
      }
    }
    return keys[keys.length - 1][1];
  }

  // ------------------------------------------------------------ IK
  function ik(a, tg, l1, l2, sign) {
    let dx = tg[0] - a[0], dy = tg[1] - a[1];
    let d = Math.hypot(dx, dy) || 1e-6;
    const dc = clamp(d, Math.abs(l1 - l2) + 1e-3, l1 + l2 - 1e-4);
    const base = Math.atan2(dy, dx);
    const ca = clamp((l1 * l1 + dc * dc - l2 * l2) / (2 * l1 * dc), -1, 1);
    const ang = base + sign * Math.acos(ca);
    const j = [a[0] + Math.cos(ang) * l1, a[1] + Math.sin(ang) * l1];
    const end = [a[0] + Math.cos(base) * dc, a[1] + Math.sin(base) * dc];
    return [j, end];
  }

  /** Esqueleto em coordenadas de tela. */
  function rig(pose, x, y, s, f = 1) {
    const toS = (p) => [x + p[0] * s * f, y + p[1] * s];
    const hip = pose.hip;
    const rot = (v, a) => [v[0] * Math.cos(a) - v[1] * Math.sin(a), v[0] * Math.sin(a) + v[1] * Math.cos(a)];
    const neck = [hip[0] + rot([0, -L.torso], pose.lean)[0], hip[1] + rot([0, -L.torso], pose.lean)[1]];
    const sh = [neck[0] + rot([0, 0.035], pose.lean)[0], neck[1] + rot([0, 0.035], pose.lean)[1]];
    const headA = pose.lean * 0.6 + pose.head;
    const headC = [neck[0] + rot([0.012, -0.085], headA)[0], neck[1] + rot([0.012, -0.085], headA)[1]];
    const hipF = [hip[0] + 0.015, hip[1]], hipB = [hip[0] - 0.015, hip[1]];
    const [kneeF, footF] = ik(hipF, pose.footF, L.thigh, L.shin, -1);
    const [kneeB, footB] = ik(hipB, pose.footB, L.thigh, L.shin, -1);
    const [elbF, handF] = ik(sh, pose.handF, L.upper, L.fore, 1);
    const [elbB, handB] = ik(sh, pose.handB, L.upper, L.fore, 1);
    const J = { hip, neck, sh, headC, hipF, hipB, kneeF, footF, kneeB, footB, elbF, handF, elbB, handB };
    const out = { s, f, x, y, headA: headA * f, lean: pose.lean * f };
    for (const k of Object.keys(J)) out[k] = toS(J[k]);
    return out;
  }

  // ------------------------------------------------------------ partes
  const lw0 = (s) => Math.max(1.6, s * 0.0055);
  /** Membro contínuo a→j→b (coxa+canela, braço+antebraço) com larguras w0,w1,w2. */
  function limbPath(c, a, j, b, w0, w1, w2) {
    const pts = [], ws = [];
    const N = 6;
    for (let i = 0; i <= N; i++) { const k = i / N; pts.push([lerp(a[0], j[0], k), lerp(a[1], j[1], k)]); ws.push(lerp(w0, w1, k)); }
    for (let i = 1; i <= N; i++) { const k = i / N; pts.push([lerp(j[0], b[0], k), lerp(j[1], b[1], k)]); ws.push(lerp(w1, w2, k)); }
    const Lf = [], Rt = [];
    for (let i = 0; i < pts.length; i++) {
      const p0 = pts[Math.max(0, i - 2)], p1 = pts[Math.min(pts.length - 1, i + 2)];
      const dx = p1[0] - p0[0], dy = p1[1] - p0[1], l = Math.hypot(dx, dy) || 1e-6;
      Lf.push([pts[i][0] - (dy / l) * ws[i], pts[i][1] + (dx / l) * ws[i]]);
      Rt.push([pts[i][0] + (dy / l) * ws[i], pts[i][1] - (dx / l) * ws[i]]);
    }
    smoothPath(c, [...Lf, ...Rt.reverse()], true);
  }
  function limb(ctx, a, j, b, w0, w1, w2, fill, shade, rim, s) {
    cel(ctx, (c) => limbPath(c, a, j, b, w0, w1, w2), { fill, shade, off: [-s * 0.014, -s * 0.018], lit: rim, litOff: [s * 0.008, s * 0.006], lw: lw0(s) });
  }
  function fist(ctx, p, dir, s, col, colS, rim, open = 0) {
    const r = s * 0.04;
    if (open > 0.5) {
      // mão aberta (dedos)
      ctx.save(); ctx.translate(p[0], p[1]); ctx.rotate(dir);
      cel(ctx, (c) => { c.beginPath(); c.ellipse(0, 0, r * 1.1, r * 0.8, 0, 0, Math.PI * 2); }, { fill: col, shade: colS, off: [-r * 0.3, -r * 0.3], lw: lw0(s) });
      for (let i = 0; i < 4; i++) {
        const a = -0.5 + i * 0.33;
        cel(ctx, (c) => capsule(c, [r * 0.6, (i - 1.5) * r * 0.35], [r * 1.9, (i - 1.5) * r * 0.55 + a * r * 0.3], r * 0.2, r * 0.16), { fill: col, shade: colS, off: [-r * 0.1, -r * 0.1], lw: lw0(s) * 0.8 });
      }
      ctx.restore();
      return;
    }
    ctx.save(); ctx.translate(p[0], p[1]); ctx.rotate(dir);
    cel(ctx, (c) => { c.beginPath(); c.roundRect(-r * 0.9, -r, r * 2.1, r * 2, r * 0.6); }, { fill: col, shade: colS, off: [-r * 0.35, -r * 0.4], lit: rim, litOff: [r * 0.2, r * 0.2], lw: lw0(s) });
    ctx.strokeStyle = C.ink; ctx.lineWidth = lw0(s) * 0.6;
    for (let i = 0; i < 3; i++) { ctx.beginPath(); ctx.moveTo(r * 0.7, -r * 0.5 + i * r * 0.5); ctx.lineTo(r * 1.15, -r * 0.5 + i * r * 0.5); ctx.stroke(); }
    ctx.restore();
  }
  function boot(ctx, knee, foot, s, f, col, colS, rim) {
    const ang = Math.atan2(foot[1] - knee[1], foot[0] - knee[0]);
    ctx.save(); ctx.translate(foot[0], foot[1]);
    const r = s * 0.035;
    const tip = f * s * 0.07;
    cel(ctx, (c) => { c.beginPath(); c.moveTo(-f * r, -r * 2.2); c.lineTo(f * r * 0.9, -r * 2.2); c.quadraticCurveTo(tip, -r * 1.2, tip, -r * 0.1); c.lineTo(tip, r * 0.35); c.lineTo(-f * r * 1.1, r * 0.35); c.closePath(); }, { fill: col, shade: colS, off: [-f * r * 0.3, -r * 0.5], lit: rim, litOff: [f * r * 0.2, r * 0.2], lw: lw0(s) });
    void ang;
    ctx.restore();
  }

  /** Cabeça de perfil (crânio + mandíbula + olho de anime + cabelo). */
  function head(ctx, R, who, pose, t, s, pal, wind) {
    const f = R.f, [hx, hy] = R.headC, r = s * L.headR;
    ctx.save();
    ctx.translate(hx, hy); ctx.rotate(R.headA); ctx.scale(f, 1);
    const hairBack = (c) => {
      if (who === 'kael') {
        // espetos varridos pelo vento para trás
        const pts = [];
        const sp = 7;
        for (let i = 0; i <= sp; i++) {
          const a = -0.4 - (i / sp) * 2.7;
          const fl = Math.sin(t * 9 + i * 1.7) * 0.08 * wind;
          const R1 = r * (1.06), R2 = r * (1.55 + ((i * 37) % 5) * 0.1 + (i === 3 ? 0.35 : 0));
          pts.push([Math.cos(a) * R1, Math.sin(a) * R1]);
          const am = a - 0.18 + fl;
          pts.push([Math.cos(am) * R2 - r * 0.5 * wind, Math.sin(am) * R2 * 0.85 - r * 0.15]);
        }
        pts.push([-r * 0.45, r * 0.75], [-r * 0.25, r * 0.1], [r * 0.25, -r * 0.55]);
        path(c, pts);
      } else {
        // capacete de cabelo liso (bob) até a nuca
        c.beginPath();
        c.moveTo(r * 0.75, -r * 0.7);
        c.quadraticCurveTo(r * 0.2, -r * 1.3, -r * 0.8, -r * 0.85);
        c.quadraticCurveTo(-r * 1.3, -r * 0.1, -r * 0.85, r * 0.9);
        c.lineTo(-r * 0.15, r * 0.75);
        c.quadraticCurveTo(-r * 0.05, r * 0.1, r * 0.2, -r * 0.35);
        c.closePath();
      }
    };
    // rabo de cavalo de Vex (atrás de tudo)
    if (who === 'vex') {
      const pts = [];
      let px = -r * 0.9, py = -r * 0.45;
      pts.push([px, py]);
      for (let i = 1; i <= 7; i++) {
        const a = Math.PI - (0.35 + i * 0.13 * (1.3 - wind)) + Math.sin(t * 5.5 - i * 0.8) * 0.22 * wind;
        px += Math.cos(a) * r * 0.5; py += Math.sin(a) * r * 0.5;
        pts.push([px, py]);
      }
      cel(ctx, (c) => ribbon(c, pts, r * 0.3, r * 0.08, (k) => k * k), { fill: pal.hair, shade: pal.hairS, off: [r * 0.05, -r * 0.12], lw: lw0(s) });
      // laço
      cel(ctx, (c) => { c.beginPath(); c.ellipse(-r * 0.9, -r * 0.45, r * 0.16, r * 0.22, 0.4, 0, Math.PI * 2); }, { fill: pal.trim, lw: lw0(s) });
    }
    // rosto
    const face = (c) => {
      c.beginPath();
      c.moveTo(-r * 0.6, -r * 0.75);
      c.quadraticCurveTo(r * 0.4, -r * 1.15, r * 0.88, -r * 0.35); // testa
      c.lineTo(r * 1.02, -r * 0.05);   // nariz
      c.lineTo(r * 0.9, r * 0.12);
      c.quadraticCurveTo(r * 0.9, r * 0.45, r * 0.62, r * 0.7); // queixo
      c.quadraticCurveTo(r * 0.1, r * 0.95, -r * 0.35, r * 0.6); // mandíbula
      c.quadraticCurveTo(-r * 0.9, r * 0.2, -r * 0.6, -r * 0.75);
      c.closePath();
    };
    cel(ctx, face, { fill: pal.skin, shade: pal.skinS, off: [r * 0.22, -r * 0.05], lit: pal.rim, litOff: [-r * 0.05, r * 0.05], lw: lw0(s) });
    cel(ctx, hairBack, { fill: pal.hair, shade: pal.hairS, off: [r * 0.12, -r * 0.2], lit: pal.hairL, litOff: [-r * 0.05, r * 0.06], lw: lw0(s) });
    // olho de perfil
    const ex = r * 0.52, ey = -r * 0.1, eh = r * (0.46 - pose.squint * 0.2);
    ctx.save();
    ctx.beginPath();
    ctx.moveTo(ex - r * 0.17, ey - eh * 0.5); ctx.lineTo(ex + r * 0.2, ey - eh * 0.42); ctx.lineTo(ex + r * 0.14, ey + eh * 0.5); ctx.lineTo(ex - r * 0.12, ey + eh * 0.4); ctx.closePath();
    ctx.fillStyle = '#ffffff'; ctx.fill(); ctx.clip();
    ctx.fillStyle = pal.eye; ctx.fillRect(ex - r * 0.1, ey - eh, r * 0.4, eh * 2);
    ctx.fillStyle = '#10081a'; ctx.fillRect(ex - r * 0.02, ey - eh * 0.3, r * 0.14, eh * 0.75);
    ctx.fillStyle = '#ffffff'; ctx.fillRect(ex + r * 0.02, ey - eh * 0.4, r * 0.07, r * 0.07);
    ctx.restore();
    // pálpebra/cílios
    ctx.strokeStyle = C.ink; ctx.lineCap = 'round'; ctx.lineWidth = lw0(s) * 1.4;
    ctx.beginPath(); ctx.moveTo(ex - r * 0.2, ey - eh * 0.55); ctx.lineTo(ex + r * 0.24, ey - eh * 0.45); ctx.stroke();
    // sobrancelha franzida
    ctx.lineWidth = lw0(s) * 1.1;
    ctx.beginPath(); ctx.moveTo(ex - r * 0.25, ey - eh * 0.95 - r * 0.05); ctx.lineTo(ex + r * 0.3, ey - eh * 0.6 - r * 0.02); ctx.stroke();
    // boca
    ctx.lineWidth = lw0(s) * 0.8;
    ctx.beginPath(); ctx.moveTo(r * 0.82, r * 0.42); ctx.lineTo(r * 0.6, r * 0.4 + pose.mouth * r * 0.15); ctx.stroke();
    if (pose.eyeGlow > 0) glow(ctx, ex + r * 0.1, ey, r * 1.4, who === 'kael' ? 'rgba(127,232,255,0.9)' : 'rgba(190,110,255,0.9)', pose.eyeGlow);
    // franja por cima
    if (who === 'kael') {
      const fr = (c) => path(c, [[-r * 0.5, -r * 0.95], [r * 0.75, -r * 0.95], [r * 1.05, -r * 0.55], [r * 0.6, -r * 0.6], [r * 0.7, -r * 0.2], [r * 0.35, -r * 0.55], [r * 0.25, -r * 0.1], [0, -r * 0.6], [-r * 0.35, -r * 0.2]]);
      cel(ctx, fr, { fill: pal.hair, shade: pal.hairS, off: [r * 0.1, -r * 0.15], lit: pal.hairL, litOff: [-r * 0.04, r * 0.05], lw: lw0(s) });
      // faixa na testa (laranja)
      ctx.save(); ctx.strokeStyle = pal.trim; ctx.lineWidth = r * 0.14; ctx.beginPath(); ctx.moveTo(-r * 0.6, -r * 0.62); ctx.quadraticCurveTo(r * 0.2, -r * 0.92, r * 0.7, -r * 0.62); ctx.stroke(); ctx.restore();
    } else {
      const fr = (c) => { c.beginPath(); c.moveTo(-r * 0.7, -r * 0.85); c.quadraticCurveTo(r * 0.3, -r * 1.3, r * 0.95, -r * 0.55); c.quadraticCurveTo(r * 1.0, -r * 0.1, r * 0.85, r * 0.35); c.quadraticCurveTo(r * 0.55, -r * 0.15, r * 0.4, -r * 0.5); c.quadraticCurveTo(0, -r * 0.4, -r * 0.4, -r * 0.3); c.closePath(); };
      cel(ctx, fr, { fill: pal.hair, shade: pal.hairS, off: [r * 0.1, -r * 0.15], lit: pal.hairL, litOff: [-r * 0.04, r * 0.05], lw: lw0(s) });
    }
    ctx.restore();
  }

  // ------------------------------------------------------------ figura completa
  /**
   * Desenha um lutador.
   * opts: wind (0..1 força do vento para trás), windDir (+1 o vento sopra para a direita da tela),
   * power (0..1 brilho de energia nas mãos), t (tempo para tecido/cabelo), dark (0..1 silhueta),
   */
  function fighter(ctx, who, pose, x, y, s, f, opts = {}) {
    const { t = 0, wind = 0.6, windDir = -f, power = 0, dark = 0, rimA = 1 } = opts;
    const pal = opts.tone ? toned(PAL[who], opts.tone) : PAL[who];
    const R = rig(pose, x, y, s, f);
    const rim = rimA > 0 ? pal.rim : null;
    const lw = lw0(s);
    const back = (c) => mixDark(c, 0.25);
    // ---------- tecidos atrás
    if (who === 'kael') scarf(ctx, R, t, wind, windDir, pal, s);
    if (who === 'vex') coatTails(ctx, R, t, wind, windDir, pal, s);
    // ---------- braço de trás
    const armCol = who === 'kael' ? pal.top : pal.coat;
    const armS = who === 'kael' ? pal.topS : pal.coatS;
    limb(ctx, R.sh, R.elbB, R.handB, s * 0.042, s * 0.034, s * 0.03, back(armCol), back(armS), null, s);
    fist(ctx, R.handB, Math.atan2(R.handB[1] - R.elbB[1], R.handB[0] - R.elbB[0]), s, back(pal.glove), back('#121018'), null, pose.fistB < 0.5 ? 1 : 0);
    // ---------- perna de trás
    limb(ctx, R.hipB, R.kneeB, R.footB, s * 0.06, s * 0.042, s * 0.032, back(pal.pants), back(pal.pantsS), null, s);
    boot(ctx, R.kneeB, R.footB, s, R.f, back(pal.boot), back(pal.bootS), null);
    // ---------- tronco
    torso(ctx, R, who, pal, s, rim);
    // ---------- perna da frente
    limb(ctx, R.hipF, R.kneeF, R.footF, s * 0.062, s * 0.044, s * 0.033, pal.pants, pal.pantsS, rim && '#6a5070', s);
    boot(ctx, R.kneeF, R.footF, s, R.f, pal.boot, pal.bootS, rim && '#7a4a3a');
    // ---------- cabeça
    head(ctx, R, who, pose, t, s, pal, wind);
    if (who === 'kael') scarfWrap(ctx, R, pal, s);
    if (who === 'vex') collar(ctx, R, pal, s);
    // ---------- braço da frente
    limb(ctx, R.sh, R.elbF, R.handF, s * 0.044, s * 0.036, s * 0.031, armCol, armS, rim, s);
    { // punho da manga
      const k = 0.8, cx = lerp(R.elbF[0], R.handF[0], k), cy = lerp(R.elbF[1], R.handF[1], k);
      cel(ctx, (c) => capsule(c, [cx, cy], R.handF, s * 0.034, s * 0.033), { fill: pal.trim, shade: PUPdark(pal.trim), off: [-s * 0.008, -s * 0.01], lw });
    }
    fist(ctx, R.handF, Math.atan2(R.handF[1] - R.elbF[1], R.handF[0] - R.elbF[0]), s, pal.glove, '#121018', '#6a6f8a', pose.fistF < 0.5 ? 1 : 0);
    // ---------- energia
    if (power > 0) {
      const col = who === 'kael' ? 'rgba(127,232,255,0.95)' : 'rgba(176,102,255,0.95)';
      glow(ctx, R.handF[0], R.handF[1], s * (0.12 + power * 0.25), col, power);
      glow(ctx, R.handB[0], R.handB[1], s * (0.08 + power * 0.12), col, power * 0.6);
    }
    if (dark > 0) {
      // silhueta contra o clarão
      ctx.save(); ctx.globalAlpha = dark; ctx.globalCompositeOperation = 'source-atop';
      ctx.restore();
    }
    return R;
  }
  const PUPdark = (c) => mixDark(c, 0.35);
  /** Contraluz: escurece a paleta inteira (menos a luz de borda, olhos e energia). */
  const toneCache = {};
  function toned(pal, k) {
    const key = pal.eye + k.toFixed(2);
    if (toneCache[key]) return toneCache[key];
    const o = {};
    for (const [n, c] of Object.entries(pal)) o[n] = ['rim', 'eye', 'energy'].includes(n) ? c : mixDark(c, k * (n === 'scarf' || n === 'scarfS' || n === 'trim' ? 0.5 : 0.85));
    o.rim = '#ffb070';
    return (toneCache[key] = o);
  }
  function mixDark(col, k) {
    if (!col || col[0] !== '#') return col;
    const n = parseInt(col.slice(1), 16);
    const r = Math.round((n >> 16) * (1 - k) + 40 * k), g = Math.round(((n >> 8) & 255) * (1 - k) + 25 * k), b = Math.round((n & 255) * (1 - k) + 60 * k);
    return `rgb(${r},${g},${b})`;
  }

  function torso(ctx, R, who, pal, s, rim) {
    const f = R.f;
    const a = R.lean;
    const ux = Math.sin(a), uy = -Math.cos(a); // para cima ao longo do tronco
    const nx = Math.cos(a), ny = Math.sin(a);  // para frente
    const [hx, hy] = R.hip, [sx, sy] = R.sh;
    const wS = s * 0.105, wH = s * 0.082;
    const pts = [
      [sx + nx * wS * f * 0.9, sy + ny * wS * f * 0.9],
      [lerp(sx, hx, 0.5) + nx * wS * 0.75 * f, lerp(sy, hy, 0.5) + ny * wS * 0.75 * f],
      [hx + nx * wH * f, hy + ny * wH * f],
      [hx + ux * -s * 0.04 + nx * wH * f * 0.9, hy + uy * -s * 0.04 + ny * wH * f * 0.9],
      [hx + ux * -s * 0.04 - nx * wH * f, hy + uy * -s * 0.04 - ny * wH * f],
      [hx - nx * wH * f, hy - ny * wH * f],
      [sx - nx * wS * f * 0.85, sy - ny * wS * f * 0.85],
      [sx + ux * s * 0.02, sy + uy * s * 0.02],
    ];
    const fill = who === 'kael' ? pal.top : pal.coat, shade = who === 'kael' ? pal.topS : pal.coatS;
    cel(ctx, (c) => smoothPath(c, pts, true), { fill, shade, off: [-f * s * 0.025, -s * 0.02], lit: rim, litOff: [f * s * 0.012, s * 0.008], lw: lw0(s) });
    // cinto / faixa
    ctx.save();
    ctx.strokeStyle = who === 'kael' ? pal.trim : pal.trim; ctx.lineWidth = s * 0.018; ctx.lineCap = 'round';
    const bx = hx + ux * s * 0.02, by = hy + uy * s * 0.02;
    ctx.beginPath(); ctx.moveTo(bx - nx * wH * f, by - ny * wH * f); ctx.lineTo(bx + nx * wH * f, by + ny * wH * f); ctx.stroke();
    // zíper / linha central
    ctx.strokeStyle = C.ink; ctx.lineWidth = lw0(s) * 0.7;
    ctx.beginPath(); ctx.moveTo(sx + nx * wS * f * 0.55, sy + ny * wS * f * 0.55); ctx.lineTo(hx + nx * wH * f * 0.6, hy + ny * wH * f * 0.6); ctx.stroke();
    ctx.restore();
  }

  function scarf(ctx, R, t, wind, windDir, pal, s) {
    const [nx, ny] = R.neck;
    const pts = [[nx - R.f * s * 0.02, ny + s * 0.02]];
    let px = pts[0][0], py = pts[0][1];
    const n = 16;
    for (let i = 1; i <= n; i++) {
      const k = i / n;
      const flap = Math.sin(t * 11 - i * 0.75) * (0.12 + k * 0.5) * wind;
      const droop = (1 - wind) * 1.2;
      const a = Math.atan2(Math.sin(flap) * 0.9 + droop + 0.08, windDir * Math.cos(flap));
      px += Math.cos(a) * s * 0.085; py += Math.sin(a) * s * 0.085;
      pts.push([px, py]);
    }
    cel(ctx, (c) => ribbon(c, pts, s * 0.03, s * 0.06), { fill: pal.scarf, shade: pal.scarfS, off: [s * 0.01, -s * 0.03], lit: '#ff7a5a', litOff: [-s * 0.006, s * 0.008], lw: lw0(s) });
    // segunda ponta, mais curta
    const pts2 = [pts[0]];
    px = pts[0][0]; py = pts[0][1];
    for (let i = 1; i <= 7; i++) {
      const k = i / 7;
      const flap = Math.sin(t * 13 - i * 0.9 + 1.3) * (0.15 + k * 0.5) * wind;
      const a = Math.atan2(Math.sin(flap) + (1 - wind) * 1.3 + 0.35, windDir * Math.cos(flap));
      px += Math.cos(a) * s * 0.06; py += Math.sin(a) * s * 0.06;
      pts2.push([px, py]);
    }
    cel(ctx, (c) => ribbon(c, pts2, s * 0.028, s * 0.018), { fill: mixDark(pal.scarf, 0.2), shade: pal.scarfS, off: [0, -s * 0.02], lw: lw0(s) });
  }
  function scarfWrap(ctx, R, pal, s) {
    const [nx, ny] = R.neck;
    cel(ctx, (c) => { c.beginPath(); c.ellipse(nx, ny + s * 0.005, s * 0.05, s * 0.03, R.lean, 0, Math.PI * 2); }, { fill: pal.scarf, shade: pal.scarfS, off: [-R.f * s * 0.015, -s * 0.012], lit: '#ff7a6a', litOff: [R.f * s * 0.008, s * 0.006], lw: lw0(s) });
  }
  function collar(ctx, R, pal, s) {
    const [nx, ny] = R.neck, f = R.f;
    cel(ctx, (c) => path(c, [[nx - f * s * 0.05, ny + s * 0.03], [nx - f * s * 0.06, ny - s * 0.05], [nx + f * s * 0.01, ny - s * 0.01], [nx + f * s * 0.05, ny + s * 0.03]]), { fill: pal.coat, shade: pal.lining, off: [-f * s * 0.02, 0], lw: lw0(s) });
    ctx.save(); ctx.strokeStyle = pal.trim; ctx.lineWidth = s * 0.008;
    ctx.beginPath(); ctx.moveTo(nx - f * s * 0.06, ny - s * 0.05); ctx.lineTo(nx + f * s * 0.01, ny - s * 0.01); ctx.stroke(); ctx.restore();
  }
  function coatTails(ctx, R, t, wind, windDir, pal, s) {
    const [hx, hy] = R.hip;
    for (let side = 0; side < 2; side++) {
      const pts = [[hx + R.f * s * (side ? 0.05 : -0.04), hy - s * 0.04]];
      let px = pts[0][0], py = pts[0][1];
      for (let i = 1; i <= 8; i++) {
        const k = i / 8;
        const flap = Math.sin(t * 7 - i * 0.6 + side * 1.4) * (0.1 + k * 0.4) * wind;
        const a = Math.atan2(1.1 - wind * 0.75 + Math.sin(flap) * 0.6, windDir * (0.35 + wind * 0.7) * Math.cos(flap) + (side ? 0.1 : -0.05) * R.f);
        px += Math.cos(a) * s * 0.045; py += Math.sin(a) * s * 0.045;
        pts.push([px, py]);
      }
      cel(ctx, (c) => ribbon(c, pts, s * 0.05, s * (0.075 + side * 0.01), (k) => k), { fill: side ? pal.coat : pal.lining, shade: side ? pal.coatS : '#3a1446', off: [0, -s * 0.03], lit: side ? pal.rim : null, litOff: [-R.f * s * 0.006, s * 0.006], lw: lw0(s) });
    }
  }

  // ------------------------------------------------------------ rastros luminosos
  /** Rastro luminoso de um ponto ao longo do tempo: fn(t) → [x,y]. */
  function trail(ctx, fn, t, { span = 0.18, n = 10, color = C.kE, w = 10, a = 1 } = {}) {
    const pts = [];
    for (let i = n; i >= 0; i--) pts.push(fn(t - (i / n) * span));
    // fita afunilada (larga na ponta)
    ctx.save();
    ctx.globalCompositeOperation = 'lighter';
    for (const [ww, al, col] of [[w * 3, 0.18, color], [w * 1.6, 0.45, color], [w * 0.7, 0.95, '#ffffff']]) {
      ctx.globalAlpha = al * a; ctx.fillStyle = col;
      ribbon(ctx, pts, 0.5, ww * 0.5, (k) => k * k);
      ctx.fill();
    }
    ctx.restore();
    return pts;
  }

  globalThis.PUP = { L, PAL, BASE, P, lerpPose, keyed, rig, fighter, trail, head, mixDark };
})();
