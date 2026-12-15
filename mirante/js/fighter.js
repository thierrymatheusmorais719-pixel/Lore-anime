// ============================================================================
//  Lutadores: Kael e Vex — rig hierárquico com visual de anime
// ============================================================================
// Primitivas do Three.js + sombreamento toon + contorno. Cachecol, rabo de
// cavalo e abas do sobretudo são cordas Verlet (rope.js) em espaço de mundo.
import * as THREE from 'three';
import { CFG } from './config.js';
import { BASE, resolvePose } from './poses.js';
import { toon, mesh, outlineMat } from './toon.js';
import { Rope } from './rope.js';
import { lerp, clamp, ease, makeGlowTexture, wobble } from '../../js/utils.js';

const glowTex = makeGlowTexture(128, 'rgba(255,255,255,1)', 'rgba(255,255,255,0.35)');
const V = (x, y, z) => new THREE.Vector3(x, y, z);

export class Fighter {
  /** kind: 'kael' | 'vex' */
  constructor(scene, kind) {
    this.scene = scene;
    this.kind = kind;
    this.C = CFG[kind];
    this.root = new THREE.Group();
    this.rig = new THREE.Group();
    this.root.add(this.rig);
    scene.add(this.root);
    this.joints = {};
    this.ropes = [];
    this.params = {
      groundLock: 1, yaw: 0, pitch: 0, lean: 0, lift: 0,
      eyeGlow: 0, power: 0, powerL: 0, wind: 0.4, breath: 1,
    };
    this.recoil = 0;
    this.time = 0;
    this._tmp = new THREE.Vector3();
    this._tmp2 = new THREE.Vector3();
    this._vel = new THREE.Vector3();
    this._lastPos = new THREE.Vector3();

    const C = this.C;
    this.mats = {
      skin: toon(C.skin),
      dark: new THREE.MeshBasicMaterial({ color: 0x150c14 }),
      eyeWhite: new THREE.MeshBasicMaterial({ color: 0xfbf8ff, polygonOffset: true, polygonOffsetFactor: -1, polygonOffsetUnits: -1 }),
      iris: new THREE.MeshBasicMaterial({ color: new THREE.Color(C.eyes), polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -2 }),
      pupil: new THREE.MeshBasicMaterial({ color: 0x0c0614, polygonOffset: true, polygonOffsetFactor: -3, polygonOffsetUnits: -3 }),
      shine: new THREE.MeshBasicMaterial({ color: 0xffffff, polygonOffset: true, polygonOffsetFactor: -4, polygonOffsetUnits: -4 }),
      energy: new THREE.MeshBasicMaterial({ color: new THREE.Color(C.energy) }),
    };

    if (kind === 'kael') this._buildKael(); else this._buildVex();

    this.cur = resolvePose('idle');
    this.from = resolvePose('idle');
    this.to = resolvePose('idle');
    this.tT = 1; this.tDur = 1; this.tEase = ease.inOutCubic;
  }

  // --------------------------------------------------------------------------
  //  Construção — partes comuns
  // --------------------------------------------------------------------------
  _joint(name, parent, pos) {
    const j = new THREE.Group();
    j.name = name; j.position.set(...pos);
    parent.add(j);
    this.joints[name] = j;
    return j;
  }

  _skeleton(m) {
    // m: materiais { pants, boots, shirt, upperArm, forearm, hand }
    const hips = this._joint('hips', this.rig, [0, 0.98, 0]);
    this.feet = {};
    for (const [S, s] of [['L', 1], ['R', -1]]) {
      const thigh = this._joint('thigh' + S, hips, [s * 0.1, -0.04, 0]);
      mesh(new THREE.CylinderGeometry(0.082, 0.064, 0.46, 12), m.pants, thigh, [0, -0.23, 0]);
      const knee = this._joint('knee' + S, thigh, [0, -0.46, 0]);
      mesh(new THREE.CylinderGeometry(0.062, 0.05, 0.44, 12), m.pants, knee, [0, -0.2, 0]);
      mesh(new THREE.CylinderGeometry(0.066, 0.058, 0.22, 12), m.boots, knee, [0, -0.33, 0]);
      const ankle = this._joint('ankle' + S, knee, [0, -0.45, 0]);
      mesh(new THREE.BoxGeometry(0.1, 0.075, 0.24), m.boots, ankle, [0, -0.04, 0.05]);
      const toe = new THREE.Object3D(); toe.position.set(0, -0.078, 0.17); ankle.add(toe);
      const heel = new THREE.Object3D(); heel.position.set(0, -0.078, -0.06); ankle.add(heel);
      this.feet[S] = [toe, heel];
    }
    const spine = this._joint('spine', hips, [0, 0.08, 0]);
    const chest = this._joint('chest', spine, [0, 0.22, 0]);
    const neck = this._joint('neck', chest, [0, 0.43, 0]);
    mesh(new THREE.CylinderGeometry(0.052, 0.06, 0.12, 10), this.mats.skin, neck, [0, 0.04, 0]);
    const head = this._joint('head', neck, [0, 0.1, 0]);

    this.hands = {};
    for (const [S, s] of [['L', 1], ['R', -1]]) {
      const sh = this._joint('shoulder' + S, chest, [s * 0.23, 0.33, 0]);
      mesh(new THREE.SphereGeometry(0.075, 14, 10), m.upperArm, sh, [0, -0.01, 0]);
      mesh(new THREE.CylinderGeometry(0.06, 0.052, 0.3, 12), m.upperArm, sh, [0, -0.15, 0]);
      const el = this._joint('elbow' + S, sh, [0, -0.3, 0]);
      mesh(new THREE.CylinderGeometry(0.05, 0.042, 0.27, 12), m.forearm, el, [0, -0.135, 0]);
      const wr = this._joint('wrist' + S, el, [0, -0.27, 0]);
      const tip = new THREE.Object3D(); tip.position.set(0, -0.07, 0.01); wr.add(tip);
      this.hands[S] = { wr, tip };
    }
    return { hips, spine, chest, neck, head };
  }

  /** Rosto de anime: olhos grandes, sobrancelhas, nariz e boca. */
  _face(head, o) {
    const M = this.mats;
    const R = 0.118;
    mesh(new THREE.SphereGeometry(R, 24, 18), M.skin, head, [0, 0.11, 0], [0, 0, 0], [0.92, 1.08, 1.0]);
    // queixo afinado
    mesh(new THREE.ConeGeometry(0.075, 0.09, 14), M.skin, head, [0, 0.015, 0.035], [Math.PI + 0.35, 0, 0], [1.05, 1, 0.8]);
    for (const e of [-1, 1]) mesh(new THREE.SphereGeometry(0.022, 8, 6), M.skin, head, [e * 0.108, 0.1, -0.005], [0, 0, 0], [0.5, 1, 0.8]); // orelhas
    this.eyes = [];
    this.eyeGlows = [];
    for (const s of [1, -1]) {
      const g = new THREE.Group();
      g.position.set(s * 0.044, 0.105, 0.102);
      g.rotation.set(0, s * 0.32, 0);
      head.add(g);
      const white = new THREE.Mesh(new THREE.CircleGeometry(0.028, 20), M.eyeWhite);
      white.scale.set(o.eyeW ?? 1.0, o.eyeH ?? 1.15, 1); g.add(white);
      const iris = new THREE.Mesh(new THREE.CircleGeometry(0.02, 20), M.iris);
      iris.position.set(-s * 0.002, -0.002, 0.0005); iris.scale.set(0.95, 1.25, 1); g.add(iris);
      const pupil = new THREE.Mesh(new THREE.CircleGeometry(0.0095, 14), M.pupil);
      pupil.position.set(-s * 0.002, -0.001, 0.001); pupil.scale.set(0.8, 1.3, 1); g.add(pupil);
      const shine = new THREE.Mesh(new THREE.CircleGeometry(0.006, 10), M.shine);
      shine.position.set(s * 0.007, 0.011, 0.0015); g.add(shine);
      // linha superior (cílios) grossa
      const lash = new THREE.Mesh(new THREE.BoxGeometry(0.066, 0.009, 0.006), M.dark);
      lash.position.set(0, 0.031, 0.002); lash.rotation.z = s * (o.lashTilt ?? 0.18); g.add(lash);
      const lashEnd = new THREE.Mesh(new THREE.BoxGeometry(0.018, 0.007, 0.006), M.dark);
      lashEnd.position.set(s * 0.034, 0.022, 0.002); lashEnd.rotation.z = s * -0.6; g.add(lashEnd);
      // sobrancelha
      const brow = new THREE.Mesh(new THREE.BoxGeometry(0.05, 0.008, 0.006), new THREE.MeshBasicMaterial({ color: o.browColor }));
      brow.position.set(-s * 0.002, 0.058, 0.0); brow.rotation.z = s * (o.browTilt ?? -0.22); g.add(brow);
      this.eyes.push(g);
      const glow = new THREE.Sprite(new THREE.SpriteMaterial({
        map: glowTex, color: new THREE.Color(this.C.eyes), blending: THREE.AdditiveBlending, depthWrite: false, transparent: true, opacity: 0,
      }));
      glow.position.set(0, 0, 0.01); glow.scale.setScalar(0.03); g.add(glow);
      this.eyeGlows.push(glow);
    }
    // nariz e boca
    mesh(new THREE.ConeGeometry(0.008, 0.022, 6), M.skin, head, [0, 0.07, 0.118], [-0.3, 0, 0], [1, 1, 1], false);
    this.mouth = new THREE.Mesh(new THREE.BoxGeometry(o.mouthW ?? 0.028, 0.0045, 0.004), M.dark);
    this.mouth.position.set(0, 0.035, 0.11);
    head.add(this.mouth);
  }

  _glowSprite(parent, color, pos) {
    const s = new THREE.Sprite(new THREE.SpriteMaterial({
      map: glowTex, color: new THREE.Color(color), blending: THREE.AdditiveBlending, depthWrite: false, transparent: true, opacity: 0,
    }));
    s.position.set(...pos);
    s.scale.setScalar(0.01);
    parent.add(s);
    return s;
  }

  // --------------------------------------------------------------------------
  //  KAEL
  // --------------------------------------------------------------------------
  _buildKael() {
    const C = this.C, M = this.mats;
    M.hair = toon(C.hair);
    M.hairTip = toon(C.hairTip);
    M.jacket = toon(C.jacket);
    M.jacketDS = toon(C.jacket, { side: THREE.DoubleSide });
    M.trim = toon(C.jacketTrim, { emissive: C.jacketTrim, emissiveIntensity: 0.15 });
    M.trimDS = toon(C.jacketTrim, { side: THREE.DoubleSide, emissive: C.jacketTrim, emissiveIntensity: 0.15 });
    M.shirt = toon(C.shirt);
    M.pants = toon(C.pants);
    M.boots = toon(C.boots);
    M.gaunt = toon(C.gauntlet);
    M.scarf = toon(C.scarf, { side: THREE.DoubleSide });
    M.lines = new THREE.MeshBasicMaterial({ color: new THREE.Color(C.energy) });

    const J = this._skeleton({ pants: M.pants, boots: M.boots, upperArm: M.jacket, forearm: M.skin });
    // quadril e cinto
    mesh(new THREE.CylinderGeometry(0.16, 0.155, 0.2, 18), M.pants, J.hips, [0, 0, 0], [0, 0, 0], [1, 1, 0.85]);
    mesh(new THREE.TorusGeometry(0.16, 0.022, 8, 26), M.trim, J.hips, [0, 0.07, 0], [Math.PI / 2, 0, 0], [1, 0.85, 1]);
    mesh(new THREE.BoxGeometry(0.07, 0.05, 0.03), M.gaunt, J.hips, [0, 0.07, 0.135]);
    // tronco: camiseta escura + jaqueta aberta curta
    mesh(new THREE.CylinderGeometry(0.14, 0.152, 0.26, 16), M.shirt, J.spine, [0, 0.1, 0], [0, 0, 0], [1, 1, 0.8]);
    mesh(new THREE.CylinderGeometry(0.2, 0.145, 0.4, 18), M.shirt, J.chest, [0, 0.17, 0], [0, 0, 0], [1, 1, 0.72]);
    // jaqueta: cobre costas e laterais, aberta na frente
    mesh(new THREE.CylinderGeometry(0.215, 0.18, 0.42, 20, 1, true, 0.55, Math.PI * 2 - 1.1), M.jacketDS, J.chest, [0, 0.15, 0], [0, 0, 0], [1, 1, 0.78], false);
    mesh(new THREE.CylinderGeometry(0.183, 0.183, 0.035, 20, 1, true, 0.55, Math.PI * 2 - 1.1), M.trimDS, J.chest, [0, -0.06, 0], [0, 0, 0], [1, 1, 0.78], false);
    // gola alta da jaqueta
    mesh(new THREE.CylinderGeometry(0.15, 0.13, 0.12, 18, 1, true, 0.9, Math.PI * 2 - 1.8), M.jacketDS, J.chest, [0, 0.42, -0.01], [0.1, 0, 0], [1, 1, 0.9], false);
    // número/símbolo nas costas
    mesh(new THREE.BoxGeometry(0.1, 0.1, 0.01), M.trim, J.chest, [0, 0.2, -0.165], [0, 0, Math.PI / 4], [1, 1, 1], false);
    // cachecol enrolado no pescoço
    mesh(new THREE.TorusGeometry(0.085, 0.04, 10, 20), M.scarf, J.neck, [0, 0.01, 0], [Math.PI / 2 + 0.15, 0, 0], [1, 1, 0.8]);
    // ombros/mangas dobradas e manoplas
    for (const S of ['L', 'R']) {
      const sh = this.joints['shoulder' + S], el = this.joints['elbow' + S], wr = this.joints['wrist' + S];
      mesh(new THREE.TorusGeometry(0.058, 0.02, 8, 16), M.jacket, sh, [0, -0.29, 0], [Math.PI / 2, 0, 0]);
      mesh(new THREE.CylinderGeometry(0.058, 0.05, 0.17, 12), M.gaunt, el, [0, -0.19, 0]);
      for (const y of [-0.14, -0.2, -0.24]) mesh(new THREE.TorusGeometry(0.056, 0.006, 6, 16), M.lines, el, [0, y, 0], [Math.PI / 2, 0, 0], [1, 1, 1], false);
      // punho fechado
      mesh(new THREE.BoxGeometry(0.085, 0.09, 0.09), M.gaunt, wr, [0, -0.055, 0.008], [0, 0, 0], [1, 1, 1]);
      mesh(new THREE.BoxGeometry(0.09, 0.022, 0.07), M.lines, wr, [0, -0.096, 0.02], [0, 0, 0], [1, 1, 1], false);
    }
    // cabeça
    this._face(J.head, { browColor: C.hair, browTilt: -0.3, lashTilt: 0.22, eyeH: 1.0, mouthW: 0.026 });
    this._kaelHair(J.head);

    // energia nos punhos
    this.fistGlow = {
      L: this._glowSprite(this.hands.L.tip, C.energy, [0, -0.01, 0]),
      R: this._glowSprite(this.hands.R.tip, C.energy, [0, -0.01, 0]),
    };
    this.fistLight = new THREE.PointLight(C.energy, 0, 4, 2);
    this.fistLight.position.set(0, -0.35, 0.1);
    this.hands.R.tip.add(this.fistLight);

    // cachecol: duas pontas longas
    const neckBack = (dx) => () => this.joints.neck.localToWorld(this._tmp.set(dx, 0.0, -0.07)).clone();
    const side = () => this._sideAxis();
    for (const [dx, len] of [[0.03, 1.15], [-0.04, 0.85]]) {
      const r = new Rope(this.scene, {
        segments: 12, length: len, width: [0.11, 0.07], material: M.scarf, outlineMaterial: null,
        anchor: neckBack(dx), widthAxis: side, damping: 0.975, gravity: 5, stiffness: 0.15,
        restDir: V(0, -0.4, -1).normalize(), floor: 0.02, castShadow: true,
      });
      r.windGain = 1.0;
      this.ropes.push(r);
    }
  }

  _kaelHair(head) {
    const M = this.mats;
    // calota
    mesh(new THREE.SphereGeometry(0.128, 20, 14, 0, Math.PI * 2, 0, Math.PI * 0.58), M.hair, head, [0, 0.125, -0.008], [-0.15, 0, 0], [1.0, 1.08, 1.08]);
    this.hairSpikes = [];
    const spikes = [
      // [x, y, z, rotX, rotZ, comprimento, raio]
      [0, 0.22, -0.02, -0.9, 0, 0.2, 0.05],
      [0.06, 0.21, -0.03, -1.0, -0.5, 0.18, 0.045],
      [-0.06, 0.21, -0.03, -1.0, 0.5, 0.18, 0.045],
      [0.0, 0.19, -0.1, -1.7, 0, 0.22, 0.05],
      [0.07, 0.17, -0.09, -1.6, -0.6, 0.18, 0.045],
      [-0.07, 0.17, -0.09, -1.6, 0.6, 0.18, 0.045],
      [0.1, 0.12, -0.06, -1.9, -1.0, 0.15, 0.04],
      [-0.1, 0.12, -0.06, -1.9, 1.0, 0.15, 0.04],
      [0.03, 0.1, -0.12, -2.3, -0.2, 0.16, 0.045],
      [-0.03, 0.1, -0.12, -2.3, 0.2, 0.16, 0.045],
      [0.11, 0.17, 0.02, -0.5, -1.0, 0.13, 0.035],
      [-0.11, 0.17, 0.02, -0.5, 1.0, 0.13, 0.035],
    ];
    for (const [x, y, z, rx, rz, l, r] of spikes) {
      const pivot = new THREE.Group();
      pivot.position.set(x, y, z);
      pivot.rotation.set(rx, 0, rz);
      head.add(pivot);
      const geo = new THREE.ConeGeometry(r, l, 7);
      geo.translate(0, l / 2, 0);
      mesh(geo, M.hair, pivot);
      const tipGeo = new THREE.ConeGeometry(r * 0.45, l * 0.35, 7);
      tipGeo.translate(0, l * 0.83, 0);
      mesh(tipGeo, M.hairTip, pivot, [0, 0, 0], [0, 0, 0], [1, 1, 1], false);
      this.hairSpikes.push({ pivot, q0: pivot.quaternion.clone(), seed: Math.random() * 10 });
    }
    // franja caindo sobre a testa
    for (const [x, rz, l] of [[0.05, -0.35, 0.11], [0.0, 0.05, 0.12], [-0.05, 0.4, 0.1], [0.085, -0.7, 0.09], [-0.085, 0.75, 0.09]]) {
      const geo = new THREE.ConeGeometry(0.028, l, 6);
      geo.translate(0, -l / 2, 0);
      mesh(geo, M.hair, head, [x, 0.2, 0.09], [0.35, 0, rz], [1, 1, 0.6]);
    }
  }

  // --------------------------------------------------------------------------
  //  VEX
  // --------------------------------------------------------------------------
  _buildVex() {
    const C = this.C, M = this.mats;
    M.hair = toon(C.hair);
    M.hairDS = toon(C.hair, { side: THREE.DoubleSide });
    M.hairShadow = toon(C.hairShadow);
    M.coat = toon(C.coat);
    M.coatDS = toon(C.coat, { side: THREE.DoubleSide });
    M.coatIn = toon(C.coatInner, { side: THREE.DoubleSide });
    M.trim = toon(C.trim, { emissive: C.trim, emissiveIntensity: 0.25 });
    M.trimDS = toon(C.trim, { side: THREE.DoubleSide, emissive: C.trim, emissiveIntensity: 0.25 });
    M.pants = toon(C.pants);
    M.boots = toon(C.boots);
    M.gloves = toon(C.gloves);

    const J = this._skeleton({ pants: M.pants, boots: M.boots, upperArm: M.coat, forearm: M.coat });
    mesh(new THREE.CylinderGeometry(0.15, 0.158, 0.2, 18), M.coat, J.hips, [0, 0, 0], [0, 0, 0], [1, 1, 0.82]);
    mesh(new THREE.TorusGeometry(0.155, 0.018, 8, 26), M.trim, J.hips, [0, 0.07, 0], [Math.PI / 2, 0, 0], [1, 0.82, 1]);
    // botas altas
    for (const S of ['L', 'R']) {
      mesh(new THREE.CylinderGeometry(0.068, 0.058, 0.36, 12), M.boots, this.joints['knee' + S], [0, -0.26, 0]);
      mesh(new THREE.TorusGeometry(0.068, 0.01, 6, 16), M.trim, this.joints['knee' + S], [0, -0.08, 0], [Math.PI / 2, 0, 0], [1, 1, 1], false);
      mesh(new THREE.BoxGeometry(0.03, 0.07, 0.03), M.boots, this.joints['ankle' + S], [0, -0.06, -0.05]); // salto
    }
    // tronco e sobretudo
    mesh(new THREE.CylinderGeometry(0.13, 0.148, 0.26, 16), M.coat, J.spine, [0, 0.1, 0], [0, 0, 0], [1, 1, 0.8]);
    mesh(new THREE.CylinderGeometry(0.19, 0.135, 0.4, 18), M.coat, J.chest, [0, 0.17, 0], [0, 0, 0], [1, 1, 0.72]);
    // lapela em V e faixa violeta
    mesh(new THREE.CylinderGeometry(0.196, 0.142, 0.36, 18, 1, true, -0.38, 0.76), M.coatIn, J.chest, [0, 0.19, 0.004], [0, 0, 0], [1, 1, 0.74], false);
    mesh(new THREE.BoxGeometry(0.012, 0.36, 0.012), M.trim, J.chest, [0.03, 0.18, 0.142], [0, 0, 0.12], [1, 1, 1], false);
    mesh(new THREE.BoxGeometry(0.012, 0.36, 0.012), M.trim, J.chest, [-0.03, 0.18, 0.142], [0, 0, -0.12], [1, 1, 1], false);
    // gola alta assimétrica
    mesh(new THREE.CylinderGeometry(0.15, 0.115, 0.22, 18, 1, true, Math.PI - 1.6, 3.2), M.coatDS, J.chest, [0, 0.44, -0.01], [0.12, 0, 0], [1, 1, 1], false);
    mesh(new THREE.CylinderGeometry(0.152, 0.152, 0.02, 18, 1, true, Math.PI - 1.6, 3.2), M.trimDS, J.chest, [0, 0.55, -0.024], [0.12, 0, 0], [1, 1, 1], false);
    // ombreiras angulares
    for (const [S, s] of [['L', 1], ['R', -1]]) {
      const sh = this.joints['shoulder' + S];
      mesh(new THREE.BoxGeometry(0.17, 0.05, 0.16), M.coat, sh, [s * 0.03, 0.06, 0], [0, 0, -s * 0.38]);
      mesh(new THREE.BoxGeometry(0.175, 0.012, 0.165), M.trim, sh, [s * 0.04, 0.035, 0], [0, 0, -s * 0.38], [1, 1, 1], false);
      // punho do casaco e luva
      const el = this.joints['elbow' + S], wr = this.joints['wrist' + S];
      mesh(new THREE.CylinderGeometry(0.066, 0.075, 0.08, 12, 1, true), M.coatDS, el, [0, -0.22, 0], [0, 0, 0], [1, 1, 1], false);
      mesh(new THREE.TorusGeometry(0.073, 0.008, 6, 16), M.trim, el, [0, -0.26, 0], [Math.PI / 2, 0, 0], [1, 1, 1], false);
      // mão aberta: palma + dedos + polegar
      mesh(new THREE.BoxGeometry(0.075, 0.075, 0.03), M.gloves, wr, [0, -0.045, 0]);
      mesh(new THREE.BoxGeometry(0.07, 0.06, 0.022), M.gloves, wr, [0, -0.11, 0.004], [0.15, 0, 0]);
      mesh(new THREE.BoxGeometry(0.022, 0.05, 0.022), M.gloves, wr, [s * 0.045, -0.04, 0.02], [0, 0, s * 0.5]);
      mesh(new THREE.CircleGeometry(0.018, 10), this.mats.energy, wr, [0, -0.05, -0.0165], [0, Math.PI, 0], [1, 1, 1], false);
    }
    this._face(J.head, { browColor: C.hairShadow, browTilt: -0.12, lashTilt: 0.28, eyeW: 1.08, eyeH: 0.95, mouthW: 0.024 });
    this._vexHair(J.head);

    this.palmGlow = {
      L: this._glowSprite(this.hands.L.tip, C.energy, [0, 0, 0]),
      R: this._glowSprite(this.hands.R.tip, C.energy, [0, 0, 0]),
    };
    this.fistLight = new THREE.PointLight(C.energy, 0, 4, 2);
    this.fistLight.position.set(0, -0.35, 0.1);
    this.hands.R.tip.add(this.fistLight);

    const side = () => this._sideAxis();
    // abas do sobretudo (três tiras longas)
    const hipPt = (x, z) => () => this.joints.hips.localToWorld(this._tmp.set(x, 0.02, z)).clone();
    for (const [x, z, w, len] of [[0.11, -0.04, 0.2, 0.95], [-0.11, -0.04, 0.2, 0.95], [0.0, -0.13, 0.22, 1.0], [0.14, 0.06, 0.12, 0.8], [-0.14, 0.06, 0.12, 0.8]]) {
      const r = new Rope(this.scene, {
        segments: 8, length: len, width: [w, w * 1.25], material: M.coatDS,
        anchor: hipPt(x, z), widthAxis: side, damping: 0.97, gravity: 7, stiffness: 0.35,
        restDir: V(0, -1, -0.15).normalize(), floor: 0.03, castShadow: true,
      });
      r.windGain = 0.7;
      this.ropes.push(r);
    }
    // rabo de cavalo
    const tail = () => this.joints.head.localToWorld(this._tmp.set(0, 0.2, -0.1)).clone();
    const pt = new Rope(this.scene, {
      segments: 10, length: 0.85, width: [0.11, 0.015], material: M.hairDS,
      anchor: tail, widthAxis: 'camera', damping: 0.975, gravity: 6, stiffness: 0.3,
      restDir: V(0, -0.6, -1).normalize(), taper: (k) => k * k,
    });
    pt.windGain = 1.1;
    this.ropes.push(pt);
  }

  _vexHair(head) {
    const M = this.mats;
    mesh(new THREE.SphereGeometry(0.128, 20, 14, 0, Math.PI * 2, 0, Math.PI * 0.6), M.hair, head, [0, 0.122, -0.006], [-0.2, 0, 0], [1.02, 1.08, 1.1]);
    // presilha do rabo de cavalo
    mesh(new THREE.TorusGeometry(0.03, 0.012, 6, 14), M.trim, head, [0, 0.2, -0.1], [0.9, 0, 0]);
    this.hairSpikes = [];
    // franja longa e mechas laterais emoldurando o rosto
    const locks = [
      [0.06, 0.21, 0.07, 0.25, -0.25, 0.14, 0.03],
      [-0.03, 0.22, 0.08, 0.3, 0.2, 0.15, 0.032],
      [0.0, 0.215, 0.085, 0.2, -0.05, 0.12, 0.03],
      [0.115, 0.15, 0.03, 0.05, -0.08, 0.24, 0.03],
      [-0.115, 0.15, 0.03, 0.05, 0.08, 0.26, 0.03],
    ];
    for (const [x, y, z, rx, rz, l, r] of locks) {
      const pivot = new THREE.Group();
      pivot.position.set(x, y, z); pivot.rotation.set(rx, 0, rz);
      head.add(pivot);
      const geo = new THREE.ConeGeometry(r, l, 6);
      geo.rotateX(Math.PI); geo.translate(0, -l / 2, 0);
      mesh(geo, M.hair, pivot, [0, 0, 0], [0, 0, 0], [1, 1, 0.6]);
      this.hairSpikes.push({ pivot, q0: pivot.quaternion.clone(), seed: Math.random() * 10 });
    }
  }

  // --------------------------------------------------------------------------
  //  API
  // --------------------------------------------------------------------------
  setPose(name, duration = 0.4, easing = ease.inOutCubic) {
    this.from = this._snapshot();
    this.to = resolvePose(name);
    this.tT = 0; this.tDur = Math.max(0.0001, duration); this.tEase = easing;
    if (duration <= 0) { this.tT = 1; this.cur = resolvePose(name); }
  }

  snapPose(name) { this.setPose(name, 0); }

  kick(a = 1) { this.recoil = Math.min(1.5, this.recoil + a); }

  _snapshot() { const s = {}; for (const k in this.cur) s[k] = this.cur[k].slice(); return s; }

  _sideAxis() {
    // eixo lateral do quadril em mundo (para a largura das fitas)
    return this._tmp2.set(1, 0, 0).applyQuaternion(this.joints.hips.getWorldQuaternion(this._q || (this._q = new THREE.Quaternion())));
  }

  world(name, out = new THREE.Vector3()) {
    const special = { fistL: this.hands.L.tip, fistR: this.hands.R.tip };
    return (special[name] || this.joints[name]).getWorldPosition(out);
  }

  focus(name = 'head', dy = 0.1, out = new THREE.Vector3()) {
    this.world(name, out); out.y += dy; return out;
  }

  /** Coloca a raiz numa posição (x, z no chão) */
  place(x, y, z) { this.root.position.set(x, y, z); }

  reset() {
    Object.assign(this.params, { groundLock: 1, yaw: 0, pitch: 0, lean: 0, lift: 0, eyeGlow: 0, power: 0, powerL: 0, wind: 0.4, breath: 1 });
    this.recoil = 0;
    this.snapPose('idle');
  }

  /** Reposiciona fitas/cordas (após teleporte). */
  settle(camera) {
    this.update(0, this.time, camera);
    for (const r of this.ropes) r.reset();
  }

  // --------------------------------------------------------------------------
  //  Atualização
  // --------------------------------------------------------------------------
  update(dt, time, camera, wind) {
    this.time = time;
    const P = this.params;
    if (this.tT < 1) {
      this.tT = Math.min(1, this.tT + dt / this.tDur);
      const k = this.tEase(this.tT);
      for (const key in BASE) {
        const a = this.from[key], b = this.to[key], c = this.cur[key];
        c[0] = lerp(a[0], b[0], k); c[1] = lerp(a[1], b[1], k); c[2] = lerp(a[2], b[2], k);
      }
    }
    this.recoil = Math.max(0, this.recoil - dt * 2.5);
    const J = this.joints;
    for (const key in BASE) { const v = this.cur[key]; J[key].rotation.set(v[0], v[1], v[2]); }
    const br = Math.sin(time * 2.1) * 0.03 * P.breath;
    const rc = ease.outCubic(Math.min(1, this.recoil));
    J.chest.rotation.x += br - rc * 0.4;
    J.spine.rotation.x -= rc * 0.3;
    J.head.rotation.x += -br * 0.4 + rc * 0.25;
    J.shoulderL.rotation.z += br * 0.5;
    J.shoulderR.rotation.z -= br * 0.5;

    // inclinação/giro do corpo inteiro em torno do quadril (saltos, mortais)
    J.hips.rotation.x += P.pitch;
    J.hips.rotation.z += P.lean;
    this.root.rotation.set(0, P.yaw, 0);
    this.rig.position.y = 0;
    this.rig.updateMatrixWorld(true);
    let minY = Infinity;
    for (const S of ['L', 'R']) for (const p of this.feet[S]) {
      p.getWorldPosition(this._tmp); this.root.worldToLocal(this._tmp);
      minY = Math.min(minY, this._tmp.y);
    }
    this.rig.position.y = -minY * P.groundLock + P.lift;
    this.root.updateMatrixWorld(true);

    // brilho dos olhos
    const eg = P.eyeGlow;
    const flick = 1 + Math.sin(time * 31) * 0.06 + Math.sin(time * 47) * 0.04;
    this.mats.iris.color.set(this.C.eyes).multiplyScalar(1 + eg * 2.4);
    for (const g of this.eyeGlows) { g.material.opacity = eg * 0.45; g.scale.setScalar(0.02 + eg * 0.028 * flick); }

    // energia nas mãos
    const pw = P.power, pl = P.powerL;
    const glows = this.fistGlow || this.palmGlow;
    glows.R.material.opacity = clamp(pw * 0.55);
    glows.R.scale.setScalar((0.05 + pw * 0.2) * flick);
    glows.L.material.opacity = clamp(pl * 0.55);
    glows.L.scale.setScalar((0.05 + pl * 0.2) * flick);
    this.fistLight.intensity = Math.max(0, pw - 0.5) * 1.6 * flick;
    if (this.mats.lines) this.mats.lines.color.set(this.C.energy).multiplyScalar(0.6 + Math.max(pw, pl) * 2.5);
    this.mats.energy.color.set(this.C.energy).multiplyScalar(0.7 + Math.max(pw, pl) * 2.5);

    // cabelo
    const w = P.wind;
    const e = this._e || (this._e = new THREE.Euler());
    const q = this._qq || (this._qq = new THREE.Quaternion());
    for (const h of this.hairSpikes) {
      e.set(Math.sin(time * 5 + h.seed) * 0.05 * w + wobble(time * 2.5, h.seed) * 0.05 * w, 0, Math.sin(time * 4.1 + h.seed * 2) * 0.05 * w);
      q.setFromEuler(e);
      h.pivot.quaternion.copy(h.q0).multiply(q);
    }

    // cordas (cachecol, sobretudo, rabo de cavalo) com vento global
    if (camera) {
      for (const r of this.ropes) {
        if (wind) r.force.copy(wind).multiplyScalar((r.windGain ?? 1) * (0.5 + w));
        r.update(dt, camera);
      }
    }
  }

  set visible(v) {
    this.root.visible = v;
    for (const r of this.ropes) r.visible = v;
  }
}
