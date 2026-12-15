// Rastros luminosos (fita voltada para a câmera) que seguem um ponto:
// usados nos punhos de Kael e no corpo durante as arrancadas.
import * as THREE from 'three';

const _d = new THREE.Vector3();
const _w = new THREE.Vector3();
const _c = new THREE.Vector3();

export class Trail {
  constructor(scene, o) {
    this.o = o;            // { get: () => Vector3, max, life, width, color, core }
    this.max = o.max ?? 48;
    this.pts = [];         // { p: Vector3, t }
    this.intensity = 0;    // 0 = desligado
    const n = this.max;
    this.pos = new Float32Array(n * 2 * 3);
    this.a = new Float32Array(n * 2);
    this.side = new Float32Array(n * 2);
    const idx = [];
    for (let i = 0; i < n - 1; i++) { const a = i * 2; idx.push(a, a + 1, a + 2, a + 1, a + 3, a + 2); }
    for (let i = 0; i < n; i++) { this.side[i * 2] = -1; this.side[i * 2 + 1] = 1; }
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.BufferAttribute(this.pos, 3).setUsage(THREE.DynamicDrawUsage));
    g.setAttribute('alpha', new THREE.BufferAttribute(this.a, 1).setUsage(THREE.DynamicDrawUsage));
    g.setAttribute('side', new THREE.BufferAttribute(this.side, 1));
    g.setIndex(idx);
    this.geo = g;
    this.mat = new THREE.ShaderMaterial({
      uniforms: { uColor: { value: new THREE.Color(o.color) }, uCore: { value: new THREE.Color(o.core ?? 0xffffff) }, uI: { value: 0 } },
      vertexShader: /* glsl */`
        attribute float alpha; attribute float side;
        varying float vA; varying float vS;
        void main(){ vA = alpha; vS = side; gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0); }`,
      fragmentShader: /* glsl */`
        uniform vec3 uColor, uCore; uniform float uI;
        varying float vA; varying float vS;
        void main(){
          float d = abs(vS);
          float core = smoothstep(0.45, 0.0, d) * vA * vA;
          float halo = (1.0 - d) * vA;
          vec3 c = uColor * halo * 1.6 + uCore * core * 2.2;
          gl_FragColor = vec4(c * uI, 1.0);
        }`,
      blending: THREE.AdditiveBlending, depthWrite: false, transparent: true, side: THREE.DoubleSide,
    });
    this.mesh = new THREE.Mesh(g, this.mat);
    this.mesh.frustumCulled = false;
    this.mesh.renderOrder = 4;
    scene.add(this.mesh);
  }

  clear() { this.pts.length = 0; this.intensity = 0; }

  update(time, camera) {
    const o = this.o;
    if (this.intensity > 0.001) {
      const p = o.get();
      const last = this.pts[this.pts.length - 1];
      if (!last || last.p.distanceToSquared(p) > 0.0004) this.pts.push({ p: p.clone(), t: time });
      else last.t = time;
    }
    while (this.pts.length && (time - this.pts[0].t > o.life || this.pts.length > this.max)) this.pts.shift();
    if (this.pts.length && time < this.pts[this.pts.length - 1].t) this.pts.length = 0; // reinício
    const n = this.pts.length;
    this.mat.uniforms.uI.value = Math.max(this.intensity, n ? 0.6 : 0);
    camera.getWorldPosition(_c);
    for (let i = 0; i < this.max; i++) {
      const j = i * 6;
      if (i >= n) { this.a[i * 2] = this.a[i * 2 + 1] = 0; this.pos.fill(0, j, j + 6); continue; }
      const P = this.pts[i].p;
      const age = (time - this.pts[i].t) / o.life;
      const k = Math.max(0, 1 - age) * (i / Math.max(1, n - 1));
      const A = this.pts[Math.max(0, i - 1)].p, B = this.pts[Math.min(n - 1, i + 1)].p;
      _d.subVectors(B, A);
      if (_d.lengthSq() < 1e-8) _d.set(0, 1, 0);
      _w.subVectors(_c, P).cross(_d).normalize();
      const hw = o.width * (0.25 + 0.75 * k) * 0.5;
      this.pos[j] = P.x - _w.x * hw; this.pos[j + 1] = P.y - _w.y * hw; this.pos[j + 2] = P.z - _w.z * hw;
      this.pos[j + 3] = P.x + _w.x * hw; this.pos[j + 4] = P.y + _w.y * hw; this.pos[j + 5] = P.z + _w.z * hw;
      this.a[i * 2] = this.a[i * 2 + 1] = k;
    }
    this.geo.attributes.position.needsUpdate = true;
    this.geo.attributes.alpha.needsUpdate = true;
  }
}
