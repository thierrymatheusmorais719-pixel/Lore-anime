// ============================================================================
//  Efeitos da cena: receitas sincronizadas com câmera, clarão e som
// ============================================================================
import * as THREE from 'three';
import { CFG } from './config.js';
import { GlowParticles, SparkLines, Smoke, Debris } from '../../js/effects/particles.js';
import { LightningSystem } from '../../js/effects/lightning.js';
import { rand, randomDir, clamp, ease } from '../../js/utils.js';

const K = CFG.kael, VX = CFG.vex;
const GOLD = 0xffc94a, GOLD_DEEP = 0xff7a1a, WHITE = 0xfffbf0;
const _v = new THREE.Vector3();
const _v2 = new THREE.Vector3();
const _m = new THREE.Matrix4();
const _q = new THREE.Quaternion();
const _s = new THREE.Vector3();
const _c = new THREE.Color();

// ---------------------------------------------------------------------------
//  Cacos de vidro que viram faíscas douradas
// ---------------------------------------------------------------------------
class GlassShards {
  constructor(scene, max = 1400) {
    this.max = max;
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.Float32BufferAttribute([0, 0.6, 0, -0.4, -0.5, 0, 0.5, -0.3, 0], 3));
    g.computeVertexNormals();
    this.mat = new THREE.MeshBasicMaterial({ color: 0xffffff, side: THREE.DoubleSide, transparent: true, opacity: 0.75, depthWrite: false });
    this.mesh = new THREE.InstancedMesh(g, this.mat, max);
    this.mesh.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    this.mesh.frustumCulled = false;
    this.mesh.renderOrder = 5;
    scene.add(this.mesh);
    this.mesh.setColorAt(0, _c.set(0));
    this.items = Array.from({ length: max }, () => ({
      p: new THREE.Vector3(), v: new THREE.Vector3(), r: new THREE.Euler(), w: new THREE.Vector3(),
      s: 0, life: 0, gold: -1, goldT: 0, seed: Math.random() * 10,
    }));
    this.cursor = 0;
    this.glassCol = new THREE.Color(0.55, 0.72, 0.9);
    this.goldCol = new THREE.Color(GOLD).multiplyScalar(3.2);
    this.clear();
  }

  spawn(pos, vel, size, goldAfter) {
    const it = this.items[this.cursor]; this.cursor = (this.cursor + 1) % this.max;
    it.p.copy(pos); it.v.copy(vel);
    it.r.set(rand(0, 6), rand(0, 6), rand(0, 6));
    it.w.set(rand(-6, 6), rand(-6, 6), rand(-6, 6));
    it.s = size; it.life = rand(2.5, 4); it.gold = goldAfter; it.goldT = 0;
  }

  clear() {
    for (const it of this.items) it.life = 0;
    for (let i = 0; i < this.max; i++) { _m.makeScale(0, 0, 0); this.mesh.setMatrixAt(i, _m); }
    this.mesh.instanceMatrix.needsUpdate = true;
  }

  update(dt, time, glow) {
    for (let i = 0; i < this.max; i++) {
      const it = this.items[i];
      if (it.life <= 0) { _m.makeScale(0, 0, 0); this.mesh.setMatrixAt(i, _m); continue; }
      it.life -= dt;
      it.v.y -= 6 * dt;
      it.v.multiplyScalar(Math.exp(-0.8 * dt));
      it.p.addScaledVector(it.v, dt);
      it.r.x += it.w.x * dt; it.r.y += it.w.y * dt; it.r.z += it.w.z * dt;
      let size = it.s;
      // brilho: cintila quando a face "pega" a luz do pôr do sol
      const glint = Math.pow(Math.max(0, Math.sin(it.r.x * 2 + it.r.y + it.seed)), 8);
      _c.copy(this.glassCol).multiplyScalar(0.55 + glint * 2.2);
      if (it.gold >= 0) {
        it.gold -= dt;
        if (it.gold < 0) {
          it.goldT += dt;
          const g = clamp(it.goldT / 0.5);
          _c.lerp(this.goldCol, g);
          size *= 1 - ease.inQuad(clamp((it.goldT - 0.35) / 0.5));
          if (glow && Math.random() < dt * 14) {
            glow.spawn({ pos: it.p.clone(), vel: it.v.clone().multiplyScalar(0.5).add(randomDir(_v2).multiplyScalar(0.6)), life: rand(0.8, 1.8), size: [0.07, 0.0], color: [WHITE, GOLD_DEEP], drag: 1.2, gravity: -0.4, intensity: 2.4 });
          }
          if (it.goldT > 0.85) it.life = 0;
        }
      }
      if (it.p.y < 0.02 && it.v.y < 0 && Math.abs(it.p.x) < 10 && Math.abs(it.p.z) < 10) { it.p.y = 0.02; it.v.y *= -0.2; it.v.x *= 0.5; it.v.z *= 0.5; it.w.multiplyScalar(0.3); }
      _q.setFromEuler(it.r);
      _s.setScalar(size * Math.min(1, it.life * 2));
      _m.compose(it.p, _q, _s);
      this.mesh.setMatrixAt(i, _m);
      this.mesh.setColorAt(i, _c);
    }
    this.mesh.instanceMatrix.needsUpdate = true;
    this.mesh.instanceColor.needsUpdate = true;
  }
}

// ---------------------------------------------------------------------------
//  Onda de pressão: cúpula translúcida + anel horizontal + distorção
// ---------------------------------------------------------------------------
class PressureWave {
  constructor(scene) {
    this.items = [];
    this.scene = scene;
    this.geo = new THREE.IcosahedronGeometry(1, 5);
    this.ringGeo = new THREE.RingGeometry(0.85, 1, 96, 1);
  }

  spawn(pos, size, dur, color = WHITE) {
    const mat = new THREE.ShaderMaterial({
      uniforms: { uP: { value: 0 }, uColor: { value: new THREE.Color(color) } },
      vertexShader: /* glsl */`
        varying vec3 vN; varying vec3 vV;
        void main(){ vec4 mv = modelViewMatrix * vec4(position,1.0); vN = normalize(normalMatrix*normal); vV = normalize(-mv.xyz); gl_Position = projectionMatrix*mv; }`,
      fragmentShader: /* glsl */`
        uniform float uP; uniform vec3 uColor;
        varying vec3 vN; varying vec3 vV;
        void main(){
          float f = pow(1.0 - abs(dot(vN, vV)), 2.5);
          float a = (f * 1.4 + 0.06) * pow(1.0 - uP, 1.5);
          gl_FragColor = vec4(uColor * a, 1.0);
        }`,
      blending: THREE.AdditiveBlending, depthWrite: false, transparent: true, side: THREE.DoubleSide,
    });
    const m = new THREE.Mesh(this.geo, mat);
    m.position.copy(pos);
    m.frustumCulled = false;
    this.scene.add(m);
    const rmat = new THREE.MeshBasicMaterial({ color: new THREE.Color(color).multiplyScalar(2), transparent: true, blending: THREE.AdditiveBlending, depthWrite: false, side: THREE.DoubleSide });
    const ring = new THREE.Mesh(this.ringGeo, rmat);
    ring.rotation.x = -Math.PI / 2;
    ring.position.copy(pos);
    this.scene.add(ring);
    this.items.push({ m, ring, t: 0, dur, size });
  }

  clear() {
    for (const it of this.items) { this.scene.remove(it.m, it.ring); it.m.material.dispose(); it.ring.material.dispose(); }
    this.items.length = 0;
  }

  update(dt) {
    for (let i = this.items.length - 1; i >= 0; i--) {
      const it = this.items[i];
      it.t += dt;
      const p = clamp(it.t / it.dur);
      const r = it.size * ease.outExpo(p) + 0.01;
      it.m.scale.setScalar(r);
      it.m.material.uniforms.uP.value = p;
      it.ring.scale.setScalar(r * 1.25);
      it.ring.material.opacity = (1 - p) * 0.9;
      if (p >= 1) { this.scene.remove(it.m, it.ring); it.m.material.dispose(); it.ring.material.dispose(); this.items.splice(i, 1); }
    }
  }
}

// ---------------------------------------------------------------------------
export class VFX {
  constructor(scene, hooks) {
    this.scene = scene;
    this.hooks = hooks; // { shake, flash, aberration, impact, audio, world }
    this.glow = new GlowParticles(scene, 12000);
    this.sparks = new SparkLines(scene, 2000);
    this.sparks.color.set(GOLD);
    this.smoke = new Smoke(scene, 1100);
    this.debris = new Debris(scene, 260);
    this.lightning = new LightningSystem(scene);
    // o material dos raios é compartilhado: recolore para a energia azul de Kael
    const probe = this.lightning.bolt(new THREE.Vector3(), new THREE.Vector3(0, 1, 0));
    probe.mesh.material.uniforms.uColor.value.set(0x8fdcff);
    this.lightning.clear();
    this.glass = new GlassShards(scene);
    this.wave = new PressureWave(scene);
    this.light = new THREE.PointLight(K.energy, 0, 30, 1.4);
    scene.add(this.light);
    this.lightLevel = 0;
    this.fallingSparks = 0;    // faíscas caindo do alto (rescaldo)
    this._acc = 0;
  }

  get audio() { return this.hooks.audio; }

  // ------------------------------------------------------------- pequenas
  vexMote(p) {
    this.glow.spawn({ pos: p.clone().add(randomDir(_v).multiplyScalar(0.3)), vel: new THREE.Vector3(0, rand(0.2, 0.6), 0), life: rand(0.6, 1.2), size: [0.06, 0.0], color: [VX.energyCore, VX.energy], drag: 1, intensity: 2 });
  }

  shardTrail(p, v) {
    this.glow.spawn({ pos: p.clone(), vel: v.clone().multiplyScalar(-0.04), life: 0.25, size: [0.07, 0.01], color: [VX.energyCore, VX.energy], drag: 3, intensity: 2.2 });
  }

  cableSpark(p) {
    this.sparks.burst(p, 14, { speed: [1.5, 5], life: [0.2, 0.6], length: 0.03 });
    this.glow.burst(p, 6, { speed: [0.5, 2], life: [0.15, 0.4], size: [0.08, 0.0], color: [0xe8f4ff, 0x6fa8ff], intensity: 2.5 });
    if (Math.random() < 0.5) this.lightning.bolt(p, p.clone().add(randomDir(_v).multiplyScalar(0.4)), { width: 0.04, life: 0.1, branches: 0, depth: 3, rough: 0.35 });
    this.audio?.zap(0.15);
  }

  /** Lâmina cravando no piso. */
  shardImpact(p, dir) {
    this.sparks.burst(p, 26, { speed: [3, 9], hemisphere: true, life: [0.2, 0.6], length: 0.035 });
    this.glow.burst(p, 10, { speed: [0.5, 3], life: [0.2, 0.5], size: [0.09, 0.0], color: [VX.energyCore, VX.energy], hemisphere: true, intensity: 2.2 });
    this.smoke.puff(p, 2, { speed: [0.3, 1], size0: [0.3, 0.5], size1: [0.8, 1.4], life: [0.8, 1.6], heat: 0, alpha: 0.35 });
    this.debris.burst(p, 3, { speed: [2, 5], size: [0.03, 0.07] });
    this.hooks.world?.crack(p, rand(0.5, 1.0), VX.energy);
    this.hooks.shake(0.1);
    this.audio?.clang(0.5);
  }

  /** Blocos caindo pesados. */
  blockLand(p, speed) {
    this.smoke.puff(p, 3, { speed: [0.5, 2], size0: [0.5, 0.8], size1: [1.5, 2.5], life: [1.2, 2.2], heat: 0, alpha: 0.4 });
    this.debris.burst(p, 4, { speed: [1.5, 4], size: [0.04, 0.1] });
    this.hooks.shake(Math.min(0.2, speed * 0.015));
  }

  /** Passo de arrancada (rastro no chão). */
  dashStep(p, dir) {
    this.smoke.puff(p, 3, { speed: [0.5, 1.8], size0: [0.3, 0.5], size1: [1.0, 1.8], life: [0.6, 1.2], heat: 0, alpha: 0.4, rise: 0.2 });
    this.glow.burst(p, 10, { speed: [1, 4], life: [0.2, 0.5], size: [0.07, 0.0], color: [K.energyCore, K.energy], hemisphere: true, intensity: 2.5 });
    this.sparks.burst(p, 8, { speed: [2, 6], hemisphere: true, life: [0.2, 0.4], length: 0.02 });
  }

  /** Energia sendo sugada para o punho (carga). */
  converge(target, count = 8, radius = 2.2) {
    for (let i = 0; i < count; i++) {
      const p = target.clone().add(randomDir().multiplyScalar(rand(radius * 0.5, radius)));
      this.glow.spawn({ pos: p, vel: randomDir().multiplyScalar(0.4), life: 1.4, size: [0.05, 0.1], color: [K.energy, K.energyCore], drag: 2.5, attract: 10, target, intensity: 2.2 });
    }
  }

  /** Arcos elétricos ao redor de um ponto. */
  arcs(from, count = 2, reach = 0.7) {
    for (let i = 0; i < count; i++) {
      const to = from.clone().add(randomDir().multiplyScalar(rand(reach * 0.4, reach)));
      this.lightning.bolt(from, to, { width: 0.05, life: rand(0.06, 0.14), branches: 1, depth: 4, rough: 0.35 });
    }
  }

  /** Aura ascendente em volta do corpo. */
  aura(center, count = 4, radius = 0.6) {
    for (let i = 0; i < count; i++) {
      const a = Math.random() * Math.PI * 2;
      const p = new THREE.Vector3(center.x + Math.cos(a) * radius, center.y + rand(-0.9, 0.3), center.z + Math.sin(a) * radius);
      this.glow.spawn({ pos: p, vel: new THREE.Vector3(0, rand(2, 4), 0), life: rand(0.4, 0.8), size: [0.06, 0.0], color: [K.energyCore, K.energy], drag: 1, intensity: 2 });
    }
  }

  // ------------------------------------------------------------- grandes
  /** Golpe carregado: onda de choque cinética. */
  kineticBlast(p, power = 1) {
    this.wave.spawn(p, 4.5 * power, 1.1, K.energy);
    this.glow.burst(p, Math.floor(200 * power), { speed: [3, 14], life: [0.4, 1.4], size: [0.08, 0.0], color: [K.energyCore, K.energy], drag: 2.2, gravity: -2, intensity: 2.6 });
    this.sparks.burst(p, Math.floor(160 * power), { speed: [8, 20], life: [0.3, 1.0], length: 0.04 });
    this.smoke.puff(p, 12, { speed: [2, 6], radius: 0.8, size0: [0.6, 1.0], size1: [2, 3.5], life: [1.5, 3], heat: 0.0, alpha: 0.4, delay: 0.1 });
    for (let i = 0; i < 6; i++) this.arcs(p, 1, 2.5);
    this.lightLevel = 18 * power;
    this.light.color.set(K.energy);
    this.light.position.copy(p);
    this.hooks.shake(0.6 * power);
    this.hooks.flash(0.3);
    this.hooks.aberration(0.8);
    this.audio?.boom(1.4 * power);
  }

  /** Estilhaça um painel de vidro (opcionalmente viram ouro após `goldAfter`). */
  shatter(pane, origin, strength = 8, goldAfter = -1) {
    if (pane.broken) return;
    pane.broken = true;
    pane.mesh.visible = false;
    pane.mesh.updateMatrixWorld(true);
    const n = Math.floor(pane.w * pane.h * 22);
    const right = _v2.set(1, 0, 0).applyQuaternion(pane.mesh.getWorldQuaternion(_q)).clone();
    const up = new THREE.Vector3(0, 1, 0).applyQuaternion(_q);
    const center = pane.mesh.getWorldPosition(new THREE.Vector3());
    for (let i = 0; i < n; i++) {
      const p = center.clone().addScaledVector(right, rand(-0.5, 0.5) * pane.w).addScaledVector(up, rand(-0.5, 0.5) * pane.h);
      const v = p.clone().sub(origin).normalize().multiplyScalar(rand(0.4, 1) * strength).add(randomDir(_v).multiplyScalar(1.5));
      this.glass.spawn(p, v, rand(0.05, 0.16), goldAfter >= 0 ? goldAfter + rand(0, 0.6) : -1);
    }
  }

  /** O choque final: clarão branco + onda de pressão gigantesca. */
  colossalClash(p) {
    this.wave.spawn(p, 26, 2.4, WHITE);
    this.wave.spawn(p, 14, 1.4, K.energy);
    this.wave.spawn(p, 40, 4.0, 0xffd9a0);
    this.glow.burst(p, 900, { speed: [6, 30], life: [0.6, 2.2], size: [0.16, 0.0], color: [WHITE, K.energy], drag: 1.4, gravity: -2, intensity: 3 });
    this.glow.burst(p, 500, { speed: [4, 20], life: [1, 3], size: [0.12, 0.0], color: [VX.energyCore, VX.energy], drag: 1.2, gravity: -1, intensity: 2.5 });
    this.sparks.burst(p, 900, { speed: [12, 40], life: [0.5, 1.6], length: 0.05 });
    this.smoke.puff(p, 90, { speed: [4, 14], radius: 2, size0: [1.5, 3], size1: [6, 11], life: [4, 7.5], heat: 0.6, alpha: 0.7, rise: 0.4, delay: 0.3 });
    this.debris.burst(p, 90, { speed: [6, 20], size: [0.06, 0.25] });
    for (let i = 0; i < 14; i++) this.arcs(p, 1, 5);
    this.lightLevel = 160;
    this.light.color.set(0xffffff);
    this.light.position.copy(p);
  }

  clear() {
    this.glow.clear(); this.sparks.clear(); this.smoke.clear(); this.debris.clear();
    this.lightning.clear(); this.glass.clear(); this.wave.clear();
    this.lightLevel = 0; this.fallingSparks = 0;
  }

  update(dt, time, camera, viewportH) {
    // faíscas caindo do céu (rescaldo)
    this._acc += dt * this.fallingSparks;
    while (this._acc >= 1) {
      this._acc -= 1;
      const p = new THREE.Vector3(rand(-9, 9), rand(5, 9), rand(-8, 8));
      this.glow.spawn({ pos: p, vel: new THREE.Vector3(rand(-0.5, 0.5) + 0.8, rand(-2.5, -1), rand(-0.5, 0.5)), life: rand(2, 3.5), size: [0.06, 0.02], color: [WHITE, GOLD_DEEP], drag: 0.2, gravity: -0.8, intensity: 2.4 });
    }
    this.glow.update(dt, viewportH, camera.fov);
    this.smoke.update(dt, viewportH, camera.fov);
    this.sparks.update(dt);
    this.debris.update(dt);
    this.lightning.update(dt, camera);
    this.glass.update(dt, time, this.glow);
    this.wave.update(dt);
    this.lightLevel *= Math.exp(-dt * 3.5);
    this.light.intensity = this.lightLevel;
  }
}
