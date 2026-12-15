// ============================================================================
//  Telecinese de Vex: blocos de pedra/metal, lâminas metálicas e a esfera
// ============================================================================
import * as THREE from 'three';
import { CFG } from './config.js';
import { gradient, makeOutline } from './toon.js';
import { rand, randomDir, clamp, ease } from '../../js/utils.js';

const _v = new THREE.Vector3();
const _v2 = new THREE.Vector3();
const _q = new THREE.Quaternion();
const _m = new THREE.Matrix4();
const _s = new THREE.Vector3();
const _e = new THREE.Euler();
const Z = new THREE.Vector3(0, 0, 1);

/** Conjunto de corpos instanciados controláveis um a um. */
class Bodies {
  constructor(scene, geo, mat, max, outline = null) {
    this.max = max;
    this.mesh = new THREE.InstancedMesh(geo, mat, max);
    this.mesh.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    this.mesh.castShadow = true;
    this.mesh.frustumCulled = false;
    scene.add(this.mesh);
    if (outline) {
      this.outline = new THREE.InstancedMesh(outline, makeOutline(0.0), max);
      this.outline.instanceMatrix = this.mesh.instanceMatrix;
      this.outline.frustumCulled = false;
      scene.add(this.outline);
    }
    this.items = Array.from({ length: max }, (_, i) => ({
      i, on: false, mode: 'off', p: new THREE.Vector3(), v: new THREE.Vector3(), q: new THREE.Quaternion(),
      w: new THREE.Vector3(), s: new THREE.Vector3(1, 1, 1), target: new THREE.Vector3(), t: 0, grow: 1,
      home: new THREE.Vector3(), seed: Math.random() * 100, data: {},
    }));
  }

  get(i) { return this.items[i]; }

  clear() { for (const it of this.items) { it.on = false; it.mode = 'off'; } this.write(); }

  write() {
    for (const it of this.items) {
      if (!it.on) { _m.makeScale(0, 0, 0); this.mesh.setMatrixAt(it.i, _m); continue; }
      _s.copy(it.s).multiplyScalar(it.grow);
      _m.compose(it.p, it.q, _s);
      this.mesh.setMatrixAt(it.i, _m);
    }
    this.mesh.instanceMatrix.needsUpdate = true;
  }
}

export class Telekinesis {
  constructor(scene, hooks) {
    this.scene = scene;
    this.hooks = hooks; // { onShardHit(pos, dir), onBlockLand(pos), floorY(x,z) }
    const C = CFG.vex;
    this.energy = new THREE.Color(C.energy);

    // ---- blocos de pedra e metal ------------------------------------------
    const bgeo = new THREE.BoxGeometry(1, 1, 1);
    this.blockMat = new THREE.MeshToonMaterial({ color: 0xffffff, gradientMap: gradient, emissive: C.energy, emissiveIntensity: 0.0 });
    this.blocks = new Bodies(scene, bgeo, this.blockMat, 150, new THREE.BoxGeometry(1.07, 1.07, 1.07));
    const stone = new THREE.Color(0x5b5560), stone2 = new THREE.Color(0x433d4c), metal = new THREE.Color(0x6c7a92), rust = new THREE.Color(0x7a4a3a);
    for (const it of this.blocks.items) {
      const r = Math.random();
      this.blocks.mesh.setColorAt(it.i, r < 0.4 ? stone : r < 0.65 ? stone2 : r < 0.9 ? metal : rust);
    }
    this.blocks.mesh.instanceColor.needsUpdate = true;

    // ---- lâminas metálicas --------------------------------------------------
    const sgeo = new THREE.OctahedronGeometry(1, 0);
    sgeo.scale(0.05, 0.022, 0.5);
    sgeo.translate(0, 0, 0.0);
    this.shardMat = new THREE.MeshToonMaterial({ color: 0xd8dcf0, gradientMap: gradient, emissive: 0x6a3a9a, emissiveIntensity: 0.35 });
    this.shards = new Bodies(scene, sgeo, this.shardMat, 70);

    // ---- núcleo da esfera ---------------------------------------------------
    this.coreUniforms = { uTime: { value: 0 }, uPower: { value: 0 }, uColor: { value: this.energy.clone() } };
    this.core = new THREE.Mesh(
      new THREE.IcosahedronGeometry(1, 4),
      new THREE.ShaderMaterial({
        uniforms: this.coreUniforms,
        vertexShader: /* glsl */`
          varying vec3 vN; varying vec3 vV; varying vec3 vP;
          void main(){ vec4 mv = modelViewMatrix * vec4(position,1.0); vN = normalize(normalMatrix*normal); vV = normalize(-mv.xyz); vP = position; gl_Position = projectionMatrix*mv; }`,
        fragmentShader: /* glsl */`
          uniform float uTime, uPower; uniform vec3 uColor;
          varying vec3 vN; varying vec3 vV; varying vec3 vP;
          void main(){
            float f = pow(1.0 - abs(dot(vN, vV)), 2.0);
            float veins = smoothstep(0.75, 1.0, sin(vP.x * 9.0 + uTime * 3.0) * sin(vP.y * 8.0 - uTime * 2.0) * sin(vP.z * 7.0 + uTime));
            vec3 c = uColor * (f * 2.2 + veins * 1.5 + 0.25) + vec3(1.0) * pow(f, 4.0) * 0.8;
            gl_FragColor = vec4(c * uPower, 1.0);
          }`,
        blending: THREE.AdditiveBlending, depthWrite: false, transparent: true,
      }),
    );
    this.core.visible = false;
    scene.add(this.core);
    this.sphere = { center: new THREE.Vector3(), radius: 2.4, spin: 0, power: 0, active: false };

    this.glowRate = 0;
  }

  // -------------------------------------------------------------------------
  //  Lâminas
  // -------------------------------------------------------------------------
  /** Ergue `n` lâminas num leque atrás de `origin`, apontadas para `aim`. */
  raiseShards(origin, aim, n = 40) {
    for (let k = 0; k < n; k++) {
      const it = this.shards.get(k);
      const row = Math.floor(k / 10), col = k % 10;
      const ang = (col / 9 - 0.5) * 2.6;
      const r = 1.3 + row * 0.55;
      it.home.set(origin.x + Math.sin(ang) * r, origin.y + 0.8 + row * 0.55 + Math.cos(ang * 1.4) * 0.5, origin.z - Math.cos(ang) * 0.6 - row * 0.3);
      it.p.copy(origin).add(_v.set(rand(-0.5, 0.5), -0.6, rand(-0.5, 0.5)));
      it.v.set(0, 0, 0);
      it.on = true; it.mode = 'hover'; it.t = 0; it.grow = 0;
      it.s.set(1, 1, rand(0.8, 1.3));
      it.aim = aim.clone();
      it.delay = k * 0.012;
    }
  }

  /** Dispara uma lâmina contra um alvo (com velocidade). */
  fireShard(k, target, speed = 26) {
    const it = this.shards.get(k);
    if (!it.on) return;
    it.mode = 'fly';
    it.v.subVectors(target, it.p).normalize().multiplyScalar(speed);
    it.t = 0;
  }

  // -------------------------------------------------------------------------
  //  Blocos
  // -------------------------------------------------------------------------
  /** Cria um bloco flutuando em `pos`. */
  spawnBlock(pos, size = [0.8, 0.8, 0.8], from = null) {
    const it = this.blocks.items.find((b) => !b.on);
    if (!it) return null;
    it.on = true; it.mode = 'hover'; it.t = 0; it.grow = from ? 1 : 0;
    it.home.copy(pos);
    it.p.copy(from || pos);
    it.v.set(0, 0, 0);
    it.s.set(...size);
    it.q.setFromEuler(_e.set(rand(-0.3, 0.3), rand(0, 6), rand(-0.3, 0.3)));
    it.w.set(rand(-0.3, 0.3), rand(-0.3, 0.3), rand(-0.3, 0.3));
    it.data = {};
    return it;
  }

  /** Reúne blocos numa esfera de destroços em `center`. */
  formSphere(center, count = 70, radius = 2.4) {
    const S = this.sphere;
    S.center.copy(center); S.radius = radius; S.active = true; S.power = 0;
    const golden = Math.PI * (3 - Math.sqrt(5));
    const list = [];
    for (let k = 0; k < count; k++) {
      const y = 1 - (k / (count - 1)) * 2, r = Math.sqrt(1 - y * y), th = golden * k;
      const dir = new THREE.Vector3(Math.cos(th) * r, y, Math.sin(th) * r);
      // nasce do chão/ao redor, como se arrancado da estrutura
      const from = center.clone().add(_v.set(rand(-9, 9), 0, rand(-6, 6)));
      from.y = rand(0.1, 1.2);
      const sz = rand(0.55, 1.15);
      const it = this.spawnBlock(center.clone().addScaledVector(dir, radius), [sz * rand(0.8, 1.4), sz, sz * rand(0.8, 1.3)], from);
      if (!it) break;
      it.mode = 'sphere';
      it.data.dir = dir;
      it.data.delay = rand(0, 1.6);
      it.grow = 1;
      list.push(it);
    }
    this.core.visible = true;
    this.core.position.copy(center);
    return list;
  }

  /** Lâminas cravadas são arrancadas do piso e orbitam a esfera. */
  shardsToSphere() {
    const S = this.sphere;
    for (const it of this.shards.items) {
      if (!it.on) continue;
      it.mode = 'orbit'; it.t = 0;
      it.data.dir = randomDir(new THREE.Vector3());
      it.data.r = S.radius * rand(1.05, 1.35);
    }
  }

  /** Estilhaça a esfera: blocos voam para fora e caem. */
  burstSphere(power = 1) {
    const S = this.sphere;
    for (const it of this.blocks.items) {
      if (!it.on || it.mode !== 'sphere') continue;
      _v.subVectors(it.p, S.center).normalize();
      _v.y = Math.abs(_v.y) * 0.6 + 0.2;
      it.v.copy(_v).multiplyScalar(rand(8, 22) * power);
      it.w.set(rand(-6, 6), rand(-6, 6), rand(-6, 6));
      it.mode = 'fall';
    }
    for (const it of this.shards.items) {
      if (!it.on || it.mode !== 'orbit') continue;
      it.mode = 'fall'; it.v.copy(it.data.dir).multiplyScalar(rand(15, 30)); it.t = 0;
    }
    S.active = false;
    S.power = 0;
  }

  /** Empurra blocos próximos (onda de choque). */
  blast(pos, radius, strength) {
    for (const it of this.blocks.items) {
      if (!it.on || it.mode === 'sphere') continue;
      const d = it.p.distanceTo(pos);
      if (d > radius) continue;
      _v.subVectors(it.p, pos).normalize();
      _v.y = Math.abs(_v.y) + 0.3;
      it.v.addScaledVector(_v.normalize(), strength * (1 - d / radius));
      it.w.set(rand(-5, 5), rand(-5, 5), rand(-5, 5));
      it.mode = 'fall';
    }
  }

  clear() {
    this.blocks.clear(); this.shards.clear();
    this.core.visible = false;
    this.sphere.active = false; this.sphere.power = 0;
    this.blockMat.emissiveIntensity = 0;
  }

  // -------------------------------------------------------------------------
  update(dt, time, fx, deckToWorldY) {
    const S = this.sphere;
    // ---- lâminas ---------------------------------------------------------
    for (const it of this.shards.items) {
      if (!it.on) continue;
      it.t += dt;
      if (it.mode === 'hover') {
        if (it.t < it.delay) continue;
        it.grow = Math.min(1, it.grow + dt * 4);
        _v.copy(it.home);
        _v.y += Math.sin(time * 2 + it.seed) * 0.06;
        it.p.lerp(_v, 1 - Math.exp(-dt * 6));
        _v2.subVectors(it.aim, it.p).normalize();
        _q.setFromUnitVectors(Z, _v2);
        it.q.slerp(_q, 1 - Math.exp(-dt * 8));
        if (fx && Math.random() < dt * 3) fx.vexMote(it.p);
      } else if (it.mode === 'orbit') {
        _v.copy(it.data.dir).applyAxisAngle(_v2.set(0, 1, 0), time * 1.3).multiplyScalar(it.data.r).add(S.center);
        it.p.lerp(_v, 1 - Math.exp(-dt * 3));
        _q.setFromUnitVectors(Z, _v2.subVectors(S.center, it.p).normalize());
        it.q.slerp(_q, 1 - Math.exp(-dt * 6));
      } else if (it.mode === 'fall') {
        it.v.y -= 14 * dt;
        it.p.addScaledVector(it.v, dt);
        _q.setFromUnitVectors(Z, _v2.copy(it.v).normalize());
        it.q.copy(_q);
        if (it.t > 3) { it.on = false; it.mode = 'off'; }
      } else if (it.mode === 'fly') {
        it.p.addScaledVector(it.v, dt);
        _q.setFromUnitVectors(Z, _v2.copy(it.v).normalize());
        it.q.copy(_q);
        if (fx) fx.shardTrail(it.p, it.v);
        const floor = deckToWorldY ? deckToWorldY(it.p) : 0;
        if (it.t > 2.5 || it.p.y < -40) { it.on = false; it.mode = 'off'; continue; }
        if (it.p.y <= floor + 0.12 && Math.abs(it.p.x) < 10 && Math.abs(it.p.z) < 10) {
          it.mode = 'stuck'; it.t = 0;
          it.p.y = floor + 0.12;
          this.hooks.onShardHit?.(it.p.clone(), it.v.clone());
        }
      }
    }
    this.shards.write();

    // ---- blocos ----------------------------------------------------------
    S.spin += dt * (0.6 + S.power * 1.2);
    const qs = _q.setFromAxisAngle(_v2.set(0.3, 1, 0.1).normalize(), S.spin);
    for (const it of this.blocks.items) {
      if (!it.on) continue;
      it.t += dt;
      if (it.mode === 'hover') {
        it.grow = Math.min(1, it.grow + dt * 3);
        _v.copy(it.home);
        _v.y += Math.sin(time * 1.6 + it.seed) * 0.08;
        it.p.lerp(_v, 1 - Math.exp(-dt * 5));
        _e.set(it.w.x * dt, it.w.y * dt, it.w.z * dt);
        it.q.multiply(new THREE.Quaternion().setFromEuler(_e));
      } else if (it.mode === 'sphere') {
        if (it.t < it.data.delay) {
          // tremendo antes de ser arrancado
          it.p.x += Math.sin(time * 50 + it.seed) * 0.004;
          continue;
        }
        _v.copy(it.data.dir).applyQuaternion(qs).multiplyScalar(S.radius).add(S.center);
        const k = 1 - Math.exp(-dt * (2.5 + it.t * 1.5));
        it.p.lerp(_v, k);
        _e.set(dt * 2, dt * 1.5, dt);
        it.q.multiply(new THREE.Quaternion().setFromEuler(_e));
        if (fx && Math.random() < dt * 4) fx.vexMote(it.p);
      } else if (it.mode === 'fall') {
        it.v.y -= 14 * dt;
        it.v.multiplyScalar(Math.exp(-0.3 * dt));
        it.p.addScaledVector(it.v, dt);
        _e.set(it.w.x * dt, it.w.y * dt, it.w.z * dt);
        it.q.multiply(new THREE.Quaternion().setFromEuler(_e));
        const onDeck = Math.abs(it.p.x) < 10 && Math.abs(it.p.z) < 10;
        const floor = deckToWorldY ? deckToWorldY(it.p) : 0;
        const half = it.s.y * 0.5;
        if (onDeck && it.p.y < floor + half && it.v.y < 0) {
          it.p.y = floor + half;
          if (it.v.y < -4) this.hooks.onBlockLand?.(it.p.clone(), -it.v.y);
          it.v.y *= -0.25; it.v.x *= 0.55; it.v.z *= 0.55; it.w.multiplyScalar(0.5);
        }
        if (it.p.y < -80) { it.on = false; it.mode = 'off'; }
      }
    }
    this.blocks.write();

    // ---- núcleo ----------------------------------------------------------
    this.coreUniforms.uTime.value = time;
    this.coreUniforms.uPower.value = S.power;
    if (this.core.visible) {
      this.core.position.copy(S.center);
      this.core.scale.setScalar(S.radius * (0.75 + Math.sin(time * 9) * 0.02));
      if (!S.active && S.power <= 0.01) this.core.visible = false;
    }
  }
}
