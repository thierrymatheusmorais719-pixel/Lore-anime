// ============================================================================
//  Corda/fita com física Verlet
// ============================================================================
// Usada para o cachecol de Kael, o rabo de cavalo e as abas do sobretudo de
// Vex e os cabos de energia soltos no topo da torre. Simulada em espaço de
// mundo: reage naturalmente a deslocamentos rápidos, vento e explosões.
import * as THREE from 'three';

const _a = new THREE.Vector3();
const _b = new THREE.Vector3();
const _d = new THREE.Vector3();
const _w = new THREE.Vector3();
const _cam = new THREE.Vector3();

export class Rope {
  /**
   * o: {
   *   segments, length, width:[raiz, ponta], material,
   *   gravity, damping, widthAxis: 'camera' | () => Vector3,
   *   anchor: () => Vector3        // posição do primeiro ponto
   *   anchorEnd: () => Vector3     // opcional: prende também a ponta
   *   stiffness: 0..1 (rigidez de curvatura)
   * }
   */
  constructor(scene, o) {
    this.o = o;
    this.n = o.segments + 1;
    this.segLen = o.length / o.segments;
    this.p = Array.from({ length: this.n }, () => new THREE.Vector3());
    this.q = Array.from({ length: this.n }, () => new THREE.Vector3()); // posição anterior
    this.force = new THREE.Vector3();       // vento / empurrões externos
    this.gravity = o.gravity ?? 9.8;
    this.damping = o.damping ?? 0.985;
    this.restDir = o.restDir || new THREE.Vector3(0, -1, 0);

    const verts = this.n * 2;
    this.pos = new Float32Array(verts * 3);
    const uv = new Float32Array(verts * 2);
    const idx = [];
    for (let i = 0; i < this.n; i++) {
      uv[i * 4] = 0; uv[i * 4 + 1] = i / (this.n - 1);
      uv[i * 4 + 2] = 1; uv[i * 4 + 3] = i / (this.n - 1);
      if (i < this.n - 1) {
        const a = i * 2, b = a + 1, c = a + 2, d = a + 3;
        idx.push(a, b, c, b, d, c);
      }
    }
    const geo = new THREE.BufferGeometry();
    geo.setAttribute('position', new THREE.BufferAttribute(this.pos, 3).setUsage(THREE.DynamicDrawUsage));
    geo.setAttribute('uv', new THREE.BufferAttribute(uv, 2));
    geo.setIndex(idx);
    this.geo = geo;
    this.mesh = new THREE.Mesh(geo, o.material);
    this.mesh.frustumCulled = false;
    this.mesh.castShadow = !!o.castShadow;
    scene.add(this.mesh);
    if (o.outlineMaterial) {
      this.outline = new THREE.Mesh(geo, o.outlineMaterial);
      this.outline.frustumCulled = false;
      scene.add(this.outline);
    }
    this.reset();
  }

  /** Recoloca a corda pendurada a partir da âncora. */
  reset() {
    const a = this.o.anchor();
    for (let i = 0; i < this.n; i++) {
      this.p[i].copy(a).addScaledVector(this.restDir, i * this.segLen);
      this.q[i].copy(this.p[i]);
    }
    this.hPrev = 0;
  }

  /** Impulso instantâneo (ex.: onda de choque). */
  impulse(v, from = 1) {
    for (let i = from; i < this.n; i++) {
      const k = i / (this.n - 1);
      this.q[i].addScaledVector(v, -k * 0.016);
    }
  }

  update(dt, camera) {
    if (dt <= 0) { this._build(camera); return; }
    const steps = Math.min(4, Math.ceil(dt / (1 / 120)));
    const h = dt / steps;
    for (let s = 0; s < steps; s++) this._step(h);
    this._build(camera);
  }

  _step(h) {
    const P = this.p, Q = this.q;
    const g = this.gravity;
    // Verlet com correção de passo variável (câmera lenta não distorce o movimento)
    const ratio = this.hPrev ? Math.min(2, h / this.hPrev) : 1;
    this.hPrev = h;
    for (let i = 1; i < this.n; i++) {
      const k = i / (this.n - 1);
      _d.subVectors(P[i], Q[i]).multiplyScalar(this.damping * ratio);
      Q[i].copy(P[i]);
      P[i].add(_d);
      P[i].y -= g * h * h;
      P[i].addScaledVector(this.force, h * h * (0.4 + 0.6 * k));
    }
    // âncoras
    P[0].copy(this.o.anchor()); Q[0].copy(P[0]);
    const end = this.o.anchorEnd ? this.o.anchorEnd() : null;
    // restrições de distância
    for (let it = 0; it < 6; it++) {
      for (let i = 0; i < this.n - 1; i++) {
        const a = P[i], b = P[i + 1];
        _d.subVectors(b, a);
        const len = _d.length() || 1e-6;
        const diff = (len - this.segLen) / len;
        if (i === 0) b.addScaledVector(_d, -diff);
        else { a.addScaledVector(_d, diff * 0.5); b.addScaledVector(_d, -diff * 0.5); }
      }
      if (end) P[this.n - 1].copy(end);
      // rigidez: puxa cada ponto em direção ao prolongamento do segmento anterior
      const st = this.o.stiffness || 0;
      if (st > 0) {
        for (let i = 2; i < this.n; i++) {
          _a.subVectors(P[i - 1], P[i - 2]).add(P[i - 1]);
          P[i].lerp(_a, st * 0.25);
        }
      }
    }
    // chão do terraço (y = 0) — opcional
    if (this.o.floor !== undefined) {
      for (let i = 1; i < this.n; i++) if (P[i].y < this.o.floor) P[i].y = this.o.floor;
    }
  }

  _build(camera) {
    const P = this.p;
    const [w0, w1] = this.o.width;
    camera.getWorldPosition(_cam);
    for (let i = 0; i < this.n; i++) {
      const k = i / (this.n - 1);
      const a = P[Math.max(0, i - 1)], b = P[Math.min(this.n - 1, i + 1)];
      _d.subVectors(b, a).normalize();
      if (this.o.widthAxis === 'camera' || !this.o.widthAxis) {
        _w.subVectors(_cam, P[i]);
        _w.crossVectors(_d, _w).normalize();
      } else {
        _w.copy(this.o.widthAxis());
        // remove componente paralela ao segmento
        _w.addScaledVector(_d, -_w.dot(_d)).normalize();
      }
      const hw = (w0 + (w1 - w0) * (this.o.taper ? this.o.taper(k) : k)) * 0.5;
      const j = i * 6;
      this.pos[j] = P[i].x - _w.x * hw; this.pos[j + 1] = P[i].y - _w.y * hw; this.pos[j + 2] = P[i].z - _w.z * hw;
      this.pos[j + 3] = P[i].x + _w.x * hw; this.pos[j + 4] = P[i].y + _w.y * hw; this.pos[j + 5] = P[i].z + _w.z * hw;
    }
    this.geo.attributes.position.needsUpdate = true;
    this.geo.computeVertexNormals();
  }

  tip(out = new THREE.Vector3()) { return out.copy(this.p[this.n - 1]); }

  set visible(v) { this.mesh.visible = v; if (this.outline) this.outline.visible = v; }
}
