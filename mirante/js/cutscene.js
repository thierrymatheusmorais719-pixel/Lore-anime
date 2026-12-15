// ============================================================================
//  ROTEIRO — "Colapso no Mirante de Vidro" (≈34 s)
// ============================================================================
//  0.0  Abertura: a câmera sobe pela fachada de vidro até o topo da torre
//  4.4  Os dois se encaram; Vex ergue as lâminas e estala os dedos
//  8.8  1. CHOQUE INICIAL — chuva de lâminas, Kael desvia em zigue-zague
// 11.0  2. ESCALADA — blocos suspensos, salto, golpe carregado, vidro → ouro
// 16.9  3. CLÍMAX — esfera de destroços × punho direito: clarão e explosão
// 25.6  4. RESCALDO — plataforma inclinada, faíscas, vento nas ferragens
import * as THREE from 'three';
import { CFG } from './config.js';
import { ease, rand, lerp, clamp } from '../../js/utils.js';

const V = (x, y, z) => new THREE.Vector3(x, y, z);
const PI = Math.PI;

export function buildCutscene(ctx) {
  const { tl, kael, vex, world, sky, fx, tk, trails, director, audio, ui, floorY } = ctx;
  const KP = kael.params, VP = vex.params;
  const _a = new THREE.Vector3(), _b = new THREE.Vector3();

  // ------------------------------------------------------------------ helpers
  /** Move a raiz de um lutador por uma curva entre t0 e t1 (coords do deck). */
  const path = (f, pts, t0, t1, warp = (k) => k, o = {}) => {
    const curve = new THREE.CatmullRomCurve3(pts.map((p) => V(...p)), false, 'catmullrom', 0.4);
    tl.during(t0, t1 + 0.05, (k) => {
      const kk = warp(clamp(k * (t1 + 0.05 - t0) / (t1 - t0)));
      const p = curve.getPoint(kk);
      f.root.position.copy(p);
      if (o.face) {
        const tan = curve.getTangent(Math.min(0.999, kk + 0.01));
        const target = Math.atan2(tan.x, tan.z);
        f.params.yaw = lerp(f.params.yaw, target, o.face);
      }
    });
    return curve;
  };
  const hangWarp = (k) => k + (0.75 / (2 * PI)) * Math.sin(2 * PI * k);  // rápido-lento-rápido
  const kaelPos = () => kael.root.getWorldPosition(new THREE.Vector3());
  const head = (f, dy = 0) => () => f.focus('head', 0.11 + dy);
  const chest = (f) => () => f.world('chest');
  const rel = (fn, dx, dy, dz) => () => fn().add(_a.set(dx, dy, dz));
  const deckPt = (x, y, z) => world.deck.localToWorld(V(x, y, z));

  // ------------------------------------------------------------------ início
  ctx.onReset = () => {
    kael.place(0, 0, 6.2); KP.yaw = PI; kael.snapPose('stance');
    vex.place(0, 0, -5.2); VP.yaw = 0; vex.snapPose('vstance');
    KP.wind = 0.6; VP.wind = 0.6;
    KP.power = 0.12; KP.powerL = 0.12;
    ui.fade(0, 1.4);
    audio.windLevel?.(1.2);
    audio.swell(0.9, 2);
  };

  // ==========================================================================
  //  PLANOS DE CÂMERA
  // ==========================================================================
  director.setShots([
    // 0 — abertura: subida pela fachada até o topo, céu do pôr do sol
    { start: 0, end: 4.4, ease: ease.inOutSine,
      from: { pos: V(19, -30, 25), target: V(0, -14, 0), fov: 44 },
      to: { pos: V(14.5, 4.2, 17.5), target: V(0, 1.6, 0), fov: 36 } },
    // 1 — plano geral baixo: os dois se encaram
    { start: 4.4, end: 6.2, ease: ease.outCubic,
      from: { pos: V(-9.3, 0.7, 1.2), target: V(0, 1.5, 0.4), fov: 52 },
      to: { pos: V(-8.8, 0.9, 0.6), target: V(0, 1.55, 0.4), fov: 50 } },
    // 2 — Vex em primeiro plano, as lâminas se erguem atrás
    { start: 6.2, end: 7.4, ease: ease.outQuad,
      from: { pos: V(1.25, 1.55, -2.4), target: V(0, 1.75, -5.6), fov: 34 },
      to: { pos: V(0.95, 1.62, -2.95), target: V(0, 1.85, -5.6), fov: 31 } },
    // 3 — close extremo: a mão estala os dedos
    { start: 7.4, end: 8.3, ease: ease.outCubic,
      from: { pos: rel(() => vex.world('wristR'), 0.55, 0.05, 0.62), target: () => vex.world('wristR'), fov: 26 },
      to: { pos: rel(() => vex.world('wristR'), 0.4, 0.03, 0.46), target: () => vex.world('wristR'), fov: 24 } },
    // 4 — os olhos de Kael se acendem
    { start: 8.3, end: 8.8, ease: ease.outCubic,
      from: { pos: rel(head(kael), 0.1, 0.02, -0.75), target: head(kael), fov: 24 },
      to: { pos: rel(head(kael), 0.07, 0.01, -0.62), target: head(kael), fov: 22 } },
    // 5 — 1. CHOQUE INICIAL: travelling lateral acompanhando o zigue-zague
    { start: 8.8, end: 10.42, ease: ease.linear,
      from: { pos: rel(kaelPos, 3.6, 0.75, 0.9), target: rel(kaelPos, 0, 1.0, -1.4), fov: 48 },
      to: { pos: rel(kaelPos, 3.2, 0.65, 0.6), target: rel(kaelPos, 0, 1.0, -1.4), fov: 46 } },
    // 6 — por um triz: a lâmina passa a centímetros do rosto (câmera lenta)
    { start: 10.42, end: 10.62, ease: ease.linear,
      from: { pos: rel(head(kael, 0), -1.45, 0.12, -0.35), target: rel(head(kael, 0), 0, -0.02, -0.3), fov: 34 },
      to: { pos: rel(head(kael, 0), -1.3, 0.1, -0.15), target: rel(head(kael, 0), 0, -0.02, -0.25), fov: 32 } },
    // 7 — plano alto: o piso cravejado de lâminas e rachaduras
    { start: 10.62, end: 12.2, ease: ease.outCubic,
      from: { pos: V(6.2, 7.2, 8.2), target: V(0, 0.2, 0.0), fov: 42 },
      to: { pos: V(5.0, 6.2, 6.8), target: V(0, 0.6, -0.8), fov: 40 } },
    // 8 — 2. ESCALADA: contra-plongée, Kael salta para o bloco
    { start: 12.2, end: 13.35, ease: ease.inOutSine,
      from: { pos: V(3.4, 0.35, 3.2), target: rel(chest(kael), 0, 0.2, 0), fov: 42 },
      to: { pos: V(3.6, 0.45, 2.2), target: rel(chest(kael), 0, 0.4, 0), fov: 40 } },
    // 9 — no ar contra o pôr do sol, carregando o punho
    { start: 13.35, end: 14.45, ease: ease.inOutSine,
      orbit: { center: chest(kael), radius: [3.4, 2.5], angle: [2.1, 0.95], height: [-0.9, -0.35] },
      from: { fov: 38 }, to: { fov: 34 } },
    // 10 — o impacto em câmera lenta: janelas explodem em cacos dourados
    { start: 14.45, end: 14.78, ease: ease.outQuad,
      orbit: { center: V(0, 2.0, -3.9), radius: [4.8, 4.2], angle: [2.05, 1.75], height: [0.5, 0.15] },
      from: { fov: 46 }, to: { fov: 42 } },
    // 11 — Kael recua num mortal; Vex derrapa
    { start: 14.78, end: 16.9, ease: ease.outCubic,
      from: { pos: V(-7.8, 1.5, -0.4), target: V(0, 1.6, -1.8), fov: 42 },
      to: { pos: V(-7.0, 1.3, 0.2), target: V(0, 1.2, -1.4), fov: 40 } },
    // 12 — 3. CLÍMAX: por cima do ombro de Kael, a esfera se forma
    { start: 16.9, end: 19.4, ease: ease.inOutSine,
      from: { pos: V(1.15, 1.45, 4.6), target: V(0, 3.0, -6), fov: 42 },
      to: { pos: V(0.85, 1.2, 4.0), target: V(0, 4.3, -7), fov: 35 } },
    // 13 — close no punho direito carregando
    { start: 19.4, end: 20.15, ease: ease.outCubic,
      from: { pos: rel(() => kael.world('fistR'), 0.75, 0.18, -0.25), target: () => kael.world('fistR'), fov: 30 },
      to: { pos: rel(() => kael.world('fistR'), 0.55, 0.12, -0.35), target: () => kael.world('fistR'), fov: 28 } },
    // 14 — rosto de Kael, olhos em brasa azul
    { start: 20.15, end: 20.9, ease: ease.outCubic,
      from: { pos: rel(head(kael, 0), 0.4, -0.25, -0.95), target: head(kael, 0.02), fov: 30 },
      to: { pos: rel(head(kael, 0), 0.3, -0.2, -0.75), target: head(kael, 0.02), fov: 28 } },
    // 15 — Vex arremessa a esfera (de trás dela)
    { start: 20.9, end: 21.55, ease: ease.outQuad,
      from: { pos: V(-1.3, 0.55, -9.0), target: () => tk.sphere.center.clone(), fov: 44 },
      to: { pos: V(-1.1, 0.7, -8.6), target: () => tk.sphere.center.clone(), fov: 42 } },
    // 16 — perfil: Kael avança em linha reta
    { start: 21.55, end: 21.95, ease: ease.linear,
      from: { pos: rel(kaelPos, 3.6, 1.0, -1.0), target: rel(kaelPos, 0, 1.4, -1.4), fov: 38 },
      to: { pos: rel(kaelPos, 3.4, 1.0, -1.2), target: rel(kaelPos, 0, 1.4, -1.6), fov: 34 } },
    // 17 — o instante do choque (impact frames)
    { start: 21.95, end: 22.02, ease: ease.linear,
      from: { pos: V(1.6, 0.55, 2.4), target: V(0, 1.5, 0.3), fov: 30 },
      to: { pos: V(1.5, 0.55, 2.3), target: V(0, 1.5, 0.3), fov: 29 } },
    // 18 — plano externo gigantesco: a onda de pressão empurra as nuvens
    { start: 22.02, end: 24.6, ease: ease.outCubic,
      from: { pos: V(40, 9, 52), target: V(0, 6, 0), fov: 42 },
      to: { pos: V(37, 8, 48), target: V(0, 7, 0), fov: 40 } },
    // 19 — dentro da fumaça
    { start: 24.6, end: 25.6, ease: ease.inOutSine,
      from: { pos: V(3.0, 0.55, 1.6), target: V(0, 0.9, -2.2), fov: 44 },
      to: { pos: V(2.6, 0.65, 0.6), target: V(0, 1.0, -2.2), fov: 42 } },
    // 20 — 4. RESCALDO: os dois ainda de pé, plataforma inclinada
    { start: 25.6, end: 29.8, ease: ease.inOutSine,
      from: { pos: () => deckPt(6.4, 0.75, -1.0), target: () => deckPt(0, 1.2, -1.6), fov: 44 },
      to: { pos: () => deckPt(4.6, 1.0, -1.2), target: () => deckPt(0, 1.3, -1.6), fov: 38 } },
    // 21 — plano final aberto: pôr do sol, tempestade e o buraco nas nuvens
    { start: 29.8, end: 34.2, ease: ease.outQuad,
      from: { pos: V(-14.5, 5.8, 14.5), target: V(0, 2.0, -1.5), fov: 42 },
      to: { pos: V(-12.8, 5.0, 12.4), target: V(0, 2.4, -1.5), fov: 40 } },
  ]);

  // ==========================================================================
  //  ABERTURA
  // ==========================================================================
  tl.at(0.9, () => ui.title(true));
  tl.at(3.9, () => ui.title(false));
  tl.at(1.2, () => { sky.bolt(1.2); audio.thunder(0.7); });
  tl.at(4.5, () => { KP.eyeGlow = 0.15; audio.swell(1.2, 1.5); });

  // ==========================================================================
  //  Vex ergue as lâminas e estala os dedos
  // ==========================================================================
  tl.at(6.25, () => { vex.setPose('snap', 0.7, ease.outCubic); VP.eyeGlow = 0; });
  tl.during(6.25, 7.0, (k) => { VP.eyeGlow = k * 0.9; VP.power = k * 0.6; });
  tl.at(6.35, () => {
    tk.raiseShards(V(0, 1.0, -5.8), V(0, 1.0, 5.5), 40);
    audio.rumble(1.6);
  });
  tl.at(7.95, () => {
    audio.snap();
    const h = vex.world('fistR');
    fx.glow.burst(h, 40, { speed: [1, 4], life: [0.2, 0.6], size: [0.06, 0.0], color: [CFG.vex.energyCore, CFG.vex.energy], intensity: 2.6 });
    ui.flash(0.25); ui.aberration(0.5);
    vex.kick(0.15);
  });
  tl.at(8.3, () => { KP.eyeGlow = 1.0; KP.power = 0.55; KP.powerL = 0.55; audio.zap(0.6); ui.aberration(0.3); });

  // ==========================================================================
  //  1. CHOQUE INICIAL — chuva de lâminas e zigue-zague
  // ==========================================================================
  const zig = [[0, 0, 6.2], [-1.7, 0, 5.2], [1.5, 0, 4.0], [-1.3, 0, 2.95], [1.4, 0, 1.85], [0.35, 0, 0.95], [0.4, 0, 0.9]];
  const zigCurve = path(kael, zig, 8.85, 11.0, (k) => ease.outQuad(k), { face: 0.0 });
  const zigAt = (t) => zigCurve.getPoint(ease.outQuad(clamp((t - 8.85) / (11.0 - 8.85))));
  tl.at(8.85, () => {
    kael.setPose('dash', 0.12);
    ui.speedLines(0.55); ctx.speedCenter(0.35, 0.5);
    trails.body.intensity = 1; trails.fistR.intensity = 0.8; trails.fistL.intensity = 0.8;
    audio.whoosh(0.5);
  });
  // passadas alternadas + inclinação para o lado da curva
  let lastX = 0;
  tl.during(8.85, 10.95, (k, dt, t) => {
    const ph = Math.floor((t - 8.85) / 0.16);
    const want = ph % 2 ? 'dash2' : 'dash';
    if (kael._gait !== want) { kael._gait = want; kael.setPose(want, 0.12); fx.dashStep(kael.root.getWorldPosition(new THREE.Vector3()), null); }
    const x = kael.root.position.x;
    const vx = (x - lastX) / Math.max(1e-4, dt);
    lastX = x;
    KP.lean = lerp(KP.lean, clamp(-vx * 0.09, -0.45, 0.45), 0.25);
    KP.yaw = PI + clamp(vx * 0.05, -0.4, 0.4);
  });
  // disparos em leque, mirando onde Kael vai estar — erram por centímetros
  for (let k = 0; k < 40; k++) {
    const t = 8.88 + k * 0.034;
    tl.at(t, () => {
      const p = zigAt(t + 0.36 + rand(-0.05, 0.08));
      const side = rand(0.35, 1.1) * (Math.random() < 0.5 ? -1 : 1);
      const target = V(p.x + side, 0, p.z + rand(-0.6, 0.6));
      tk.fireShard(k, target, rand(24, 30));
      if (k % 4 === 0) audio.whoosh(0.25);
    });
  }
  tl.at(9.0, () => vex.setPose('command', 0.4));
  // a lâmina que passa rente ao rosto (mirada para onde a cabeça estará)
  tl.at(10.2, () => {
    const it = tk.shards.get(40);
    const hp = zigAt(10.52);
    const target = V(hp.x - 0.15, 1.64, hp.z);
    it.on = true; it.mode = 'fly'; it.t = 0; it.grow = 1; it.s.set(1.1, 1.1, 1.4);
    it.p.set(target.x - 0.45, target.y + 0.1, -4.4);
    it.v.subVectors(target, it.p).divideScalar(0.32);
  });
  tl.at(10.44, () => { ctx.slowmo(0.11, 1.3); ui.speedLines(0.0); audio.whoosh(1.0); KP.eyeGlow = 1.3; });
  tl.at(10.62, () => { ui.speedLines(0.0); });
  tl.at(10.95, () => {
    kael.setPose('skid', 0.15); KP.lean = 0; KP.yaw = PI;
    fx.dashStep(kaelPos(), null);
    fx.smoke.puff(kaelPos(), 6, { speed: [1, 3], size0: [0.4, 0.7], size1: [1.5, 2.5], life: [1, 2], heat: 0, alpha: 0.45 });
    trails.body.intensity = 0;
  });
  tl.at(11.45, () => { kael.setPose('stance', 0.5); trails.fistR.intensity = 0; trails.fistL.intensity = 0; });

  // ==========================================================================
  //  2. ESCALADA — blocos, salto, golpe carregado
  // ==========================================================================
  const blockDefs = [
    { pos: [1.6, 1.9, -0.4], size: [1.25, 0.6, 1.25] },   // degrau de Kael
    { pos: [-1.8, 2.6, -1.7], size: [1.0, 0.9, 0.8] },
    { pos: [0.4, 3.6, -2.6], size: [0.7, 0.7, 0.9] },
    { pos: [-2.6, 1.4, 0.8], size: [0.8, 0.8, 0.8] },
    { pos: [2.8, 3.0, -3.2], size: [0.9, 0.6, 0.7] },
  ];
  const shieldDefs = [
    { pos: [-0.55, 1.25, -4.2], size: [0.95, 0.95, 0.4] },
    { pos: [0.55, 1.35, -4.2], size: [0.95, 0.95, 0.4] },
    { pos: [0.0, 2.15, -4.3], size: [1.1, 0.75, 0.4] },
  ];
  let step0 = null;
  const shields = [];
  tl.at(11.6, () => {
    vex.setPose('command', 0.5);
    VP.power = 0.9; VP.powerL = 0.9;
    for (const d of blockDefs) {
      const it = tk.spawnBlock(V(...d.pos), d.size, V(d.pos[0], 0.2, d.pos[2]));
      if (!step0) step0 = it;
      fx.smoke.puff(V(d.pos[0], 0.1, d.pos[2]), 4, { speed: [0.5, 2], size0: [0.4, 0.7], size1: [1.4, 2.2], life: [1, 2], heat: 0, alpha: 0.4 });
      fx.debris.burst(V(d.pos[0], 0.1, d.pos[2]), 6, { speed: [2, 5] });
      world.crack(V(d.pos[0], 0, d.pos[2]), 0.9, CFG.vex.energy);
    }
    for (const d of shieldDefs) shields.push(tk.spawnBlock(V(...d.pos), d.size, V(d.pos[0], 0.1, d.pos[2] - 0.5)));
    tk.blockMat.emissiveIntensity = 0.05;
    audio.rumble(1.2);
    director.shake(0.25);
  });
  ctx.onReset = ((prev) => () => { prev(); step0 = null; shields.length = 0; })(ctx.onReset);

  tl.at(12.25, () => { kael.setPose('crouch', 0.22, ease.outCubic); KP.power = 0.7; });
  // salto até o bloco suspenso (coords do deck = mundo antes da inclinação)
  path(kael, [[0.4, 0, 0.9], [0.9, 1.9, 0.6], [1.4, 2.65, 0.0], [1.6, 2.2, -0.4]], 12.55, 12.95, (k) => ease.outQuad(k));
  tl.at(12.55, () => {
    kael.setPose('tuck', 0.15);
    fx.dashStep(V(0.4, 0.02, 0.9), null);
    world.crack(V(0.4, 0, 0.9), 0.8);
    audio.whoosh(0.4);
    trails.body.intensity = 0.8;
  });
  tl.at(12.95, () => {
    kael.setPose('land', 0.1);
    if (step0) { step0.home.y -= 0.25; ctx.later(0.2, () => { step0.home.y += 0.25; }); }
    fx.glow.burst(V(1.6, 2.2, -0.4), 30, { speed: [1, 4], life: [0.2, 0.5], size: [0.07, 0.0], color: [CFG.kael.energyCore, CFG.kael.energy], intensity: 2.4 });
    audio.clang(0.6);
    director.shake(0.15);
    trails.body.intensity = 0;
  });
  tl.at(13.15, () => kael.setPose('crouch', 0.12));
  // segundo salto: arco alto, suspensão no ápice e mergulho sobre Vex
  path(kael, [[1.6, 2.2, -0.4], [1.3, 4.6, -1.2], [0.7, 5.6, -2.2], [0.25, 4.2, -3.0], [0.0, 1.95, -3.25]], 13.3, 14.45, hangWarp);
  tl.at(13.3, () => {
    KP.groundLock = 0;
    kael.setPose('tuck', 0.2);
    if (step0) { step0.home.y -= 0.5; step0.w.set(1.5, 0.5, 2); }
    audio.whoosh(0.6);
    trails.body.intensity = 0.9;
  });
  tl.at(13.55, () => {
    kael.setPose('charge', 0.35, ease.outCubic);
    audio.charge(0.9);
    trails.fistR.intensity = 1;
    trails.body.intensity = 0.35;
    vex.setPose('brace', 0.4);
    shieldDefs.forEach((d, i) => shields[i] && shields[i].home.set(d.pos[0] * 0.9, d.pos[1] + 0.1, -4.5));
  });
  tl.during(13.55, 14.42, (k, dt, t) => {
    KP.power = 0.7 + k * 1.1;
    KP.wind = 0.6 + k * 1.2;
    KP.pitch = lerp(KP.pitch, k > 0.55 ? 0.75 : 0.0, 0.1);
    const f = kael.world('fistR');
    fx.converge(f, 3, 1.6);
    if (Math.random() < 0.35) fx.arcs(f, 1, 0.5);
  });
  tl.at(14.1, () => { kael.setPose('punch', 0.28, ease.inCubic); });

  // IMPACTO — câmera lenta, janelas estilhaçam e viram faíscas douradas
  const P1 = V(0, 2.0, -3.9);
  tl.at(14.45, () => {
    ctx.slowmo(0.1, 2.9);
    ui.impact(0.12);
    trails.body.intensity = 0;
    fx.kineticBlast(P1, 1.15);
    tk.blast(P1, 4, 16);
    shields.length = 0;
    world.crack(V(0, 0, -4.4), 2.2);
    world.shake = 0.6;
    world.gust = 1.5;
    vex.setPose('vskid', 0.12); vex.kick(1.2);
    KP.power = 0.6;
    audio.glass(1.4);
    for (const p of world.panesNear(P1, 13.5)) {
      const d = p.mesh.getWorldPosition(new THREE.Vector3()).distanceTo(P1);
      ctx.later(d * 0.006, () => fx.shatter(p, P1, 5 + 9 / Math.max(1, d * 0.3), 0.1 + d * 0.012));
    }
    for (const c of world.cables) c.impulse(V(rand(-6, 6), 4, rand(-6, 6)));
  });
  path(vex, [[0, 0, -5.2], [0, 0, -6.2], [0, 0, -6.6]], 14.5, 15.5, (k) => ease.outCubic(k));
  tl.during(14.5, 15.5, (k, dt, t) => { if (Math.random() < 0.4) fx.dashStep(vex.root.getWorldPosition(new THREE.Vector3()), null); });

  // mortal para trás até o chão
  path(kael, [[0.0, 1.95, -3.25], [0.0, 4.0, -1.4], [0.0, 2.6, 1.0], [0.0, 0.0, 2.6]], 14.78, 15.6, (k) => ease.inOutQuad(k));
  tl.at(14.78, () => { kael.setPose('tuck', 0.15); KP.pitch = 0; trails.fistR.intensity = 0; });
  tl.during(14.78, 15.55, (k) => { KP.pitch = -2 * PI * ease.inOutQuad(k); });
  tl.at(15.6, () => {
    KP.pitch = 0; KP.groundLock = 1;
    kael.setPose('land', 0.08);
    fx.dashStep(V(0, 0.02, 2.6), null);
    fx.explosions?.ring?.(V(0, 0, 2.6));
    world.crack(V(0, 0, 2.6), 1.2);
    director.shake(0.3);
    audio.boom(0.4);
    trails.body.intensity = 0;
  });
  tl.at(16.0, () => { vex.setPose('vstance', 0.6); });
  tl.at(16.15, () => { kael.setPose('stance', 0.6); KP.power = 0.3; });

  // ==========================================================================
  //  3. CLÍMAX — a esfera de destroços contra o punho direito
  // ==========================================================================
  const SPH0 = V(0, 4.7, -7.4);
  tl.at(17.0, () => {
    vex.setPose('gather', 0.8, ease.outCubic);
    VP.eyeGlow = 1.2; VP.power = 1.4; VP.powerL = 1.4; VP.wind = 1.4;
    const list = tk.formSphere(SPH0, 72, 1.6);
    tk.shardsToSphere();
    for (const it of list) {
      const from = it.p.clone();
      ctx.later(it.data.delay, () => {
        fx.smoke.puff(from, 1, { speed: [0.5, 1.5], size0: [0.3, 0.6], size1: [1.2, 2], life: [1, 2], heat: 0, alpha: 0.35 });
        fx.debris.burst(from, 2, { speed: [2, 5] });
        world.crack(from.clone().setY(0), 0.6, CFG.vex.energy);
      });
    }
    tk.blockMat.emissiveIntensity = 0.1;
    audio.rumble(3.0);
    audio.swell(1.6, 2);
    sky.uniforms.uDark.value = 0;
    world.gust = 1.2;
  });
  tl.during(17.0, 21.0, (k) => {
    tk.sphere.power = Math.min(1.2, k * 2);
    tk.sphere.radius = lerp(1.6, 2.4, ease.outCubic(Math.min(1, k * 1.4)));
    sky.uniforms.uDark.value = k * 0.5;
    world.shake = Math.max(world.shake, 0.25 * k);
  });
  tl.at(18.1, () => { sky.bolt(1.6); audio.thunder(0.9); });
  tl.at(18.8, () => { sky.bolt(1.3); });

  // Kael concentra toda a energia no punho direito
  tl.at(19.4, () => {
    kael.setPose('charge', 0.5, ease.outCubic);
    KP.eyeGlow = 1.3;
    audio.charge(2.4);
    trails.fistR.intensity = 0.6;
  });
  tl.during(19.4, 21.55, (k, dt, t) => {
    KP.power = 0.4 + k * 2.6;
    KP.wind = 0.8 + k * 1.6;
    const f = kael.world('fistR');
    fx.converge(f, 5, 2.6);
    fx.aura(kael.world('chest'), 3, 0.55);
    if (Math.random() < 0.5) fx.arcs(f, 1, 0.6 + k * 0.5);
    world.gust = Math.max(world.gust, k * 1.5);
  });

  // Vex arremessa
  const SPH1 = V(0, 2.1, -1.6);
  tl.at(20.95, () => { vex.setPose('throw', 0.22, ease.outBack); audio.whoosh(1.0); });
  tl.during(21.0, 21.95, (k) => {
    const kk = ease.inQuad(k);
    tk.sphere.center.lerpVectors(SPH0, SPH1, kk);
    tk.sphere.radius = lerp(2.4, 2.0, k);
  });

  // Kael avança em linha reta
  tl.at(21.5, () => {
    kael.setPose('punch', 0.2, ease.outCubic);
    trails.body.intensity = 1.2; trails.fistR.intensity = 1.4;
    ui.speedLines(1.0); ctx.speedCenter(0.62, 0.48);
    audio.whoosh(0.45);
  });
  path(kael, [[0, 0, 2.6], [0, 0, 1.8], [0, 0, 1.0]], 21.6, 21.95, (k) => ease.inQuad(k));
  tl.during(21.6, 21.95, () => { if (Math.random() < 0.6) fx.dashStep(kaelPos(), null); });

  // O CHOQUE
  tl.at(21.95, () => {
    ctx.slowmo(0.03, 0.34);
    ui.impact(0.3);
    ui.speedLines(0);
    audio.hush(0.3);
    world.flashLevel = 1;
  });
  tl.at(21.995, () => {
    const C = kael.world('fistR');
    ui.whiteout(1.0, 0.75);
    ui.flash(1); ui.aberration(1.2);
    director.shake(1.25);
    world.shake = 1.4; world.gust = 3.5;
    sky.uniforms.uFlash.value = 0.9;
    fx.colossalClash(C);
    tk.burstSphere(1.1);
    tk.blast(C, 12, 18);
    world.twist(1);
    for (const p of world.panesNear(C, 40)) {
      const d = p.mesh.getWorldPosition(new THREE.Vector3()).distanceTo(C);
      ctx.later(0.02 + d * 0.012, () => fx.shatter(p, C, 14, Math.random() < 0.5 ? 0.3 + d * 0.03 : -1));
    }
    for (const c of world.cables) c.impulse(V(rand(-12, 12), 10, rand(-12, 12)));
    kael.kick(1.5); vex.kick(1.5);
    kael.setPose('skid', 0.15); vex.setPose('vskid', 0.15);
    trails.body.intensity = 0; trails.fistR.intensity = 0;
    KP.power = 0.5; VP.power = 0.2; VP.powerL = 0.2;
    audio.boom(3.2); audio.rumble(4);
    audio.glass(2);
  });
  tl.during(22.0, 26.5, (k) => {
    sky.uniforms.uPush.value = ease.outCubic(k);
    sky.uniforms.uFlash.value = Math.max(0, 0.9 - k * 6);
    sky.uniforms.uDark.value = 0.5 * (1 - k);
  });
  tl.during(22.0, 23.4, (k) => { world.setTilt(ease.outBack(k)); });
  tl.at(22.3, () => { director.shake(0.8); audio.rumble(2.5); });
  path(kael, [[0, 0, 1.0], [0, 0, 3.0], [0, 0, 4.2]], 22.0, 23.0, (k) => ease.outCubic(k));
  path(vex, [[0, 0, -6.6], [0, 0, -7.3], [0, 0, -7.6]], 22.0, 23.0, (k) => ease.outCubic(k));
  tl.during(22.0, 23.0, () => {
    if (Math.random() < 0.5) fx.dashStep(kaelPos(), null);
    if (Math.random() < 0.5) fx.dashStep(vex.root.getWorldPosition(new THREE.Vector3()), null);
  });
  tl.at(23.2, () => { kael.setPose('land', 0.4); vex.setPose('brace', 0.4); });

  // ==========================================================================
  //  4. RESCALDO
  // ==========================================================================
  tl.at(24.4, () => {
    fx.fallingSparks = 55;
    audio.windLevel?.(2.6);
    audio.swell(0.7, 3);
    for (let i = 0; i < 14; i++) {
      fx.smoke.puff(deckPt(rand(-7, 7), 0.4, rand(-8, 7)), 2, { speed: [0.2, 0.8], size0: [2, 3], size1: [4, 7], life: [4, 7], heat: 0, alpha: 0.38, rise: 0.25 });
    }
  });
  tl.at(25.4, () => { kael.setPose('kaelFinal', 1.2, ease.inOutSine); KP.eyeGlow = 0.7; KP.power = 0.45; KP.powerL = 0.2; KP.wind = 1.5; });
  tl.at(25.7, () => { vex.setPose('vexFinal', 1.2, ease.inOutSine); VP.eyeGlow = 0.6; VP.power = 0.35; VP.wind = 1.5; });
  tl.during(25.6, 34, (k, dt, t) => {
    world.gust = Math.max(world.gust, 1.2 + Math.sin(t * 0.9) * 0.6);
    if (Math.random() < dt * 2.5) fx.arcs(kael.world('fistR'), 1, 0.35);
    if (Math.random() < dt * 1.5) fx.cableSpark(deckPt(rand(-9, 9), rand(0.2, 5), -9.8));
    if (Math.random() < dt * 2) fx.smoke.puff(deckPt(rand(-8, 8), 0.3, rand(-8, 8)), 1, { speed: [0.2, 0.6], size0: [1.5, 2.5], size1: [4, 6], life: [4, 6], heat: 0, alpha: 0.25, rise: 0.3 });
  });
  tl.at(27.5, () => { sky.bolt(1.4); audio.thunder(0.6); });
  tl.at(31.0, () => { sky.bolt(1.0); audio.thunder(0.5); });
  tl.at(30.4, () => ui.title(true, 'end-card'));
  tl.at(32.7, () => { ui.title(false, 'end-card'); ui.fade(1, 1.2); audio.swell(0.3, 1.5); });
}
