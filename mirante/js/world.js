// ============================================================================
//  O Mirante de Vidro: topo da torre, cidade, painéis de vidro, cabos soltos
// ============================================================================
import * as THREE from 'three';
import { CFG } from './config.js';
import { toon, mesh, outlineMat } from './toon.js';
import { Rope } from './rope.js';
import { rand, clamp, ease, wobble } from '../../js/utils.js';

const HALF = 10;           // meia largura do terraço (20 × 20 m)

// ---------------------------------------------------------------------------
//  Texturas procedurais
// ---------------------------------------------------------------------------
function floorTexture() {
  const S = 1024;
  const c = document.createElement('canvas'); c.width = c.height = S;
  const g = c.getContext('2d');
  g.fillStyle = '#8d8590'; g.fillRect(0, 0, S, S);
  // placas de concreto
  const N = 10, step = S / N;
  for (let i = 0; i < N; i++) for (let j = 0; j < N; j++) {
    const v = 128 + Math.random() * 22;
    g.fillStyle = `rgb(${v + 6},${v},${v + 10})`;
    g.fillRect(i * step + 2, j * step + 2, step - 4, step - 4);
    for (let k = 0; k < 40; k++) {
      g.fillStyle = `rgba(40,30,50,${Math.random() * 0.06})`;
      g.beginPath(); g.arc(i * step + Math.random() * step, j * step + Math.random() * step, Math.random() * 14, 0, 7); g.fill();
    }
  }
  g.strokeStyle = 'rgba(30,24,36,0.55)'; g.lineWidth = 3;
  for (let i = 0; i <= N; i++) { g.beginPath(); g.moveTo(i * step, 0); g.lineTo(i * step, S); g.stroke(); g.beginPath(); g.moveTo(0, i * step); g.lineTo(S, i * step); g.stroke(); }
  // faixa de segurança na borda
  const b = 30;
  for (let i = 0; i < S; i += 40) {
    for (const [x, y, w, h] of [[i, 0, 20, b], [i, S - b, 20, b], [0, i, b, 20], [S - b, i, b, 20]]) {
      g.fillStyle = '#e8b21c'; g.fillRect(x, y, w, h);
    }
  }
  // grande círculo do heliponto
  g.strokeStyle = 'rgba(240,236,230,0.8)'; g.lineWidth = 16;
  g.beginPath(); g.arc(S / 2, S / 2, S * 0.27, 0, Math.PI * 2); g.stroke();
  g.lineWidth = 5; g.beginPath(); g.arc(S / 2, S / 2, S * 0.3, 0, Math.PI * 2); g.stroke();
  g.fillStyle = 'rgba(240,236,230,0.78)';
  g.fillRect(S / 2 - 70, S / 2 - 110, 32, 220); g.fillRect(S / 2 + 38, S / 2 - 110, 32, 220); g.fillRect(S / 2 - 40, S / 2 - 16, 80, 32);
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.SRGBColorSpace;
  t.anisotropy = 8;
  return t;
}

// Fachada de vidro (reflete o céu, grade de montantes, janelas acesas)
function facadeMaterial(seed = 0) {
  const S = CFG.sky;
  return new THREE.ShaderMaterial({
    uniforms: {
      uHorizon: { value: new THREE.Color(S.horizon) }, uMid: { value: new THREE.Color(S.mid) }, uZenith: { value: new THREE.Color(S.zenith) },
      uSeed: { value: seed }, uSunDir: { value: new THREE.Vector3(...CFG.sunDir).normalize() },
      fogColor: { value: new THREE.Color() }, fogNear: { value: 1 }, fogFar: { value: 1000 },
    },
    vertexShader: /* glsl */`
      varying vec3 vW; varying vec3 vN;
      #include <fog_pars_vertex>
      void main(){
        vec4 w = modelMatrix * vec4(position, 1.0);
        vW = w.xyz; vN = normalize(mat3(modelMatrix) * normal);
        vec4 mvPosition = viewMatrix * w;
        gl_Position = projectionMatrix * mvPosition;
        #include <fog_vertex>
      }`,
    fragmentShader: /* glsl */`
      uniform vec3 uHorizon, uMid, uZenith, uSunDir; uniform float uSeed;
      varying vec3 vW; varying vec3 vN;
      #include <fog_pars_fragment>
      float hash(vec2 p){ return fract(sin(dot(p, vec2(41.3, 289.1)) + uSeed) * 43758.5); }
      void main(){
        vec3 v = normalize(vW - cameraPosition);
        vec3 r = reflect(v, normalize(vN));
        float ry = r.y;
        vec3 sky = mix(uHorizon, uMid, smoothstep(0.0, 0.3, ry));
        sky = mix(sky, uZenith, smoothstep(0.25, 0.9, ry));
        sky = mix(sky, vec3(0.18, 0.09, 0.14), smoothstep(0.0, -0.3, ry));
        float sun = pow(max(dot(r, uSunDir), 0.0), 60.0);
        float fres = pow(1.0 - abs(dot(-v, normalize(vN))), 3.0);
        vec3 col = mix(vec3(0.07, 0.05, 0.11), sky, 0.45 + fres * 0.5) + vec3(1.0, 0.6, 0.3) * sun * 1.4;
        // grade de montantes
        vec2 g = vec2(dot(vW.xz, normalize(vec2(-vN.z, vN.x))), vW.y);
        vec2 cell = g / vec2(1.6, 3.4);
        vec2 f = abs(fract(cell) - 0.5);
        float mull = smoothstep(0.47, 0.49, max(f.x, f.y * 1.02));
        col = mix(col, vec3(0.05, 0.035, 0.06), mull * 0.85);
        // janelas acesas ao acaso
        float lit = step(0.93, hash(floor(cell)));
        col += vec3(1.0, 0.72, 0.4) * lit * 0.35 * (1.0 - mull);
        gl_FragColor = vec4(col, 1.0);
        #include <fog_fragment>
      }`,
    fog: true,
  });
}

// Vidro estilo anime: reflexo do céu + faixas diagonais de brilho
const glassMat = new THREE.ShaderMaterial({
  uniforms: {
    uHorizon: { value: new THREE.Color(CFG.sky.horizon) }, uMid: { value: new THREE.Color(CFG.sky.mid) },
    uFlash: { value: 0 },
  },
  vertexShader: /* glsl */`
    varying vec3 vW; varying vec3 vN;
    void main(){
      vec4 w = modelMatrix * vec4(position, 1.0);
      vW = w.xyz; vN = normalize(mat3(modelMatrix) * normal);
      gl_Position = projectionMatrix * viewMatrix * w;
    }`,
  fragmentShader: /* glsl */`
    uniform vec3 uHorizon, uMid; uniform float uFlash;
    varying vec3 vW; varying vec3 vN;
    void main(){
      vec3 v = normalize(vW - cameraPosition);
      vec3 n = normalize(vN);
      float fres = pow(1.0 - abs(dot(v, n)), 2.0);
      vec3 r = reflect(v, n);
      vec3 sky = mix(uHorizon * 1.1, uMid, smoothstep(0.0, 0.5, r.y));
      float s = vW.x * 0.6 + vW.y * 1.1 + vW.z * 0.6;
      float streak = smoothstep(0.92, 1.0, sin(s * 2.3)) * 0.7 + smoothstep(0.985, 1.0, sin(s * 5.1 + 1.3)) * 0.5;
      vec3 col = mix(vec3(0.55, 0.75, 0.95) * 0.35, sky, 0.6) + vec3(1.0, 0.95, 0.85) * streak * 0.55;
      float a = 0.16 + fres * 0.45 + streak * 0.25;
      gl_FragColor = vec4(col * (1.0 + uFlash), a);
    }`,
  transparent: true,
  depthWrite: false,
  side: THREE.DoubleSide,
});

// ---------------------------------------------------------------------------
export class World {
  constructor(scene) {
    this.scene = scene;
    this.deck = new THREE.Group();        // tudo que inclina no final
    scene.add(this.deck);
    this.panes = [];
    this.cracks = [];
    this.cables = [];
    this.bendables = [];
    this.wind = new THREE.Vector3(1.5, 0, 0.6);
    this.windBase = new THREE.Vector3(1.5, 0, 0.6);
    this.gust = 0;
    this.tilt = 0;
    this.shake = 0;

    scene.fog = new THREE.Fog(CFG.sky.fog, 90, 520);

    this._lights(scene);
    this._city(scene);
    this._tower(scene);
    this._deckProps();
    this._glass();
    this._mast();
  }

  // ---------------------------------------------------------------- luzes
  _lights(scene) {
    this.hemi = new THREE.HemisphereLight(0xffa877, 0x3a2140, 1.15);
    scene.add(this.hemi);
    const sd = new THREE.Vector3(...CFG.sunDir).normalize();
    this.sun = new THREE.DirectionalLight(0xffa25a, 2.6);
    this.sun.position.set(sd.x * 30, 13, sd.z * 30);
    this.sun.target.position.set(0, 0, 0);
    this.sun.castShadow = CFG.quality.shadows;
    this.sun.shadow.mapSize.set(2048, 2048);
    const sc = this.sun.shadow.camera;
    sc.left = -15; sc.right = 15; sc.top = 15; sc.bottom = -15; sc.near = 1; sc.far = 80;
    this.sun.shadow.bias = -0.0012;
    this.sun.shadow.normalBias = 0.06;
    scene.add(this.sun, this.sun.target);
    const st = new THREE.Vector3(...CFG.stormDir).normalize();
    this.rim = new THREE.DirectionalLight(0x6d7dff, 0.75);
    this.rim.position.set(st.x * 30, 10, st.z * 30);
    scene.add(this.rim);
    // relâmpago / clarão global
    this.flashLight = new THREE.PointLight(0xe8f0ff, 0, 80, 1.2);
    this.flashLight.position.set(0, 8, 0);
    scene.add(this.flashLight);
    this.flashLevel = 0;
  }

  // ------------------------------------------------------- cidade e torres
  _city(scene) {
    // torres vizinhas
    const rng = (i) => { const x = Math.sin(i * 91.7) * 43758.5; return x - Math.floor(x); };
    for (let i = 0; i < 26; i++) {
      const a = (i / 26) * Math.PI * 2 + rng(i) * 0.2;
      const d = 55 + rng(i + 3) * 170;
      const w = 10 + rng(i + 7) * 16, dd = 10 + rng(i + 11) * 16;
      const top = -35 + rng(i + 13) * 50 - d * 0.05;
      const h = top + 280;
      const m = new THREE.Mesh(new THREE.BoxGeometry(w, h, dd), facadeMaterial(i * 1.3));
      m.position.set(Math.cos(a) * d, top - h / 2, Math.sin(a) * d);
      m.rotation.y = rng(i + 17) * 1.5;
      scene.add(m);
      // luz vermelha de sinalização no topo
      if (rng(i + 19) > 0.5) {
        const l = new THREE.Mesh(new THREE.SphereGeometry(0.35, 8, 6), new THREE.MeshBasicMaterial({ color: 0xff3030 }));
        l.position.set(m.position.x, top + 0.5, m.position.z);
        scene.add(l);
      }
    }
    // luzes da cidade lá embaixo
    const N = 2600;
    const pos = new Float32Array(N * 3), col = new Float32Array(N * 3);
    const c = new THREE.Color();
    for (let i = 0; i < N; i++) {
      const a = Math.random() * Math.PI * 2, r = 40 + Math.pow(Math.random(), 0.6) * 430;
      pos.set([Math.cos(a) * r, -250 + Math.random() * 6, Math.sin(a) * r], i * 3);
      c.setHSL(0.08 + Math.random() * 0.06, 0.9, 0.55 + Math.random() * 0.3);
      col.set([c.r, c.g, c.b], i * 3);
    }
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.BufferAttribute(pos, 3));
    g.setAttribute('color', new THREE.BufferAttribute(col, 3));
    scene.add(new THREE.Points(g, new THREE.PointsMaterial({ size: 1.6, vertexColors: true, fog: true })));
    const ground = new THREE.Mesh(new THREE.CircleGeometry(600, 40), new THREE.MeshBasicMaterial({ color: 0x2a1626 }));
    ground.rotation.x = -Math.PI / 2; ground.position.y = -252;
    scene.add(ground);
  }

  _tower(scene) {
    // corpo da torre principal (fora do grupo que inclina)
    const body = new THREE.Mesh(new THREE.BoxGeometry(HALF * 2 + 0.6, 260, HALF * 2 + 0.6), facadeMaterial(7));
    body.position.y = -0.8 - 130;
    scene.add(body);
    this.body = body;
    // cornija escura no topo
    mesh(new THREE.BoxGeometry(HALF * 2 + 1.2, 0.9, HALF * 2 + 1.2), toon(0x2a2433), scene, [0, -0.45, 0], [0, 0, 0], [1, 1, 1], false);
  }

  // ------------------------------------------------- piso e objetos do terraço
  _deckProps() {
    const D = this.deck;
    const floorMat = new THREE.MeshToonMaterial({ map: floorTexture(), gradientMap: toon(0).gradientMap });
    const floor = new THREE.Mesh(new THREE.BoxGeometry(HALF * 2, 0.3, HALF * 2), floorMat);
    floor.position.y = -0.15;
    floor.receiveShadow = true;
    D.add(floor);
    this.floor = floor;
    const steel = toon(0x3b3546);
    const steelLight = toon(0x6a6474);
    this.steel = steel;
    // unidades de ar-condicionado
    for (const [x, z, w, h, d] of [[-7.2, 7.6, 2.6, 1.4, 1.6], [7.5, 2.4, 2.0, 1.1, 3.0], [-4.2, -8.4, 2.2, 1.2, 1.6]]) {
      mesh(new THREE.BoxGeometry(w, h, d), steelLight, D, [x, h / 2, z]);
      mesh(new THREE.CylinderGeometry(0.45, 0.45, 0.12, 18), steel, D, [x, h + 0.06, z]);
      mesh(new THREE.BoxGeometry(w * 0.9, 0.08, 0.1), steel, D, [x, h * 0.55, z + d / 2 + 0.02], [0, 0, 0], [1, 1, 1], false);
    }
    // vigas de aço da estrutura do mirante (fundo e lado esquerdo)
    const beamMat = toon(0x2b2633);
    this.frame = new THREE.Group();
    D.add(this.frame);
    const H = 5.2;
    const posts = [];
    for (let i = -HALF; i <= HALF; i += 4) posts.push([i, -HALF], [-HALF, i]);
    for (const [x, z] of posts) {
      const m = mesh(new THREE.BoxGeometry(0.22, H, 0.22), beamMat, this.frame, [x, H / 2, z]);
      this.bendables.push(m);
    }
    mesh(new THREE.BoxGeometry(HALF * 2, 0.26, 0.26), beamMat, this.frame, [0, H, -HALF]);
    mesh(new THREE.BoxGeometry(0.26, 0.26, HALF * 2), beamMat, this.frame, [-HALF, H, 0]);
    // vigas transversais (cobertura parcial)
    for (let i = -HALF; i <= HALF; i += 4) {
      const m = mesh(new THREE.BoxGeometry(0.18, 0.18, 4.5), beamMat, this.frame, [i, H + 0.05, -HALF + 2.2]);
      this.bendables.push(m);
    }
    // corrimão nas bordas abertas (frente e direita)
    this.rails = [];
    for (let i = -HALF; i <= HALF; i += 2) {
      for (const [x, z] of [[i, HALF], [HALF, i]]) {
        const m = mesh(new THREE.BoxGeometry(0.09, 1.25, 0.09), steel, D, [x, 0.62, z]);
        this.bendables.push(m);
        this.rails.push(m);
      }
    }
    mesh(new THREE.BoxGeometry(HALF * 2, 0.08, 0.1), steel, D, [0, 1.25, HALF]);
    mesh(new THREE.BoxGeometry(0.1, 0.08, HALF * 2), steel, D, [HALF, 1.25, 0]);
  }

  // ------------------------------------------------------- painéis de vidro
  _glass() {
    const add = (center, normal, w, h, tall) => {
      const g = new THREE.PlaneGeometry(w, h);
      const m = new THREE.Mesh(g, glassMat);
      m.position.copy(center);
      m.lookAt(center.clone().add(normal));
      m.renderOrder = 3;
      this.deck.add(m);
      this.panes.push({ mesh: m, center: center.clone(), normal: normal.clone(), w, h, broken: false, tall });
    };
    // paredes altas do mirante (fundo e esquerda): 2 fileiras de vidro
    for (let i = -HALF + 1; i < HALF; i += 2) {
      for (const [y, h] of [[1.3, 2.5], [3.9, 2.5]]) {
        add(new THREE.Vector3(i, y, -HALF), new THREE.Vector3(0, 0, 1), 1.96, h, true);
        add(new THREE.Vector3(-HALF, y, i), new THREE.Vector3(1, 0, 0), 1.96, h, true);
      }
    }
    // parapeito de vidro (frente e direita)
    for (let i = -HALF + 1; i < HALF; i += 2) {
      add(new THREE.Vector3(i, 0.62, HALF), new THREE.Vector3(0, 0, -1), 1.94, 1.1, false);
      add(new THREE.Vector3(HALF, 0.62, i), new THREE.Vector3(-1, 0, 0), 1.94, 1.1, false);
    }
    // travessas horizontais das paredes altas
    const beamMat = toon(0x2b2633);
    for (const y of [0.04, 2.6, 5.15]) {
      mesh(new THREE.BoxGeometry(HALF * 2, 0.1, 0.12), beamMat, this.frame, [0, y, -HALF]);
      mesh(new THREE.BoxGeometry(0.12, 0.1, HALF * 2), beamMat, this.frame, [-HALF, y, 0]);
    }
  }

  // ---------------------------------------------- mastro de antena + cabos
  _mast() {
    const D = this.deck;
    const red = toon(0xb3262e);
    const white = toon(0xe8e2e6);
    const base = new THREE.Vector3(6.5, 0, -6.5);
    this.mastBase = base;
    const H = 15;
    for (let k = 0; k < 6; k++) {
      mesh(new THREE.CylinderGeometry(0.14 - k * 0.012, 0.15 - k * 0.012, H / 6, 8), k % 2 ? white : red, D, [base.x, (k + 0.5) * H / 6, base.z]);
    }
    // braços transversais
    const arms = [[4, 2.8, 0], [8, 2.2, 1.2], [11.5, 1.6, 2.2]];
    this.cableAnchors = [];
    for (const [y, len, rot] of arms) {
      const a = new THREE.Group();
      a.position.set(base.x, y, base.z); a.rotation.y = rot;
      D.add(a);
      mesh(new THREE.BoxGeometry(len * 2, 0.1, 0.1), white, a, [0, 0, 0]);
      for (const s of [-1, 1]) {
        const o = new THREE.Object3D(); o.position.set(s * len, -0.05, 0); a.add(o);
        this.cableAnchors.push(o);
        mesh(new THREE.CylinderGeometry(0.06, 0.08, 0.18, 8), toon(0xd9d0c0), a, [s * len, -0.12, 0]);
      }
    }
    // lâmpada vermelha no topo
    this.beacon = new THREE.Mesh(new THREE.SphereGeometry(0.16, 10, 8), new THREE.MeshBasicMaterial({ color: 0xff2a2a }));
    this.beacon.position.set(base.x, H + 0.2, base.z);
    D.add(this.beacon);

    // cabos de energia soltos balançando ao vento
    const cableMat = new THREE.MeshToonMaterial({ color: 0x15121a, gradientMap: toon(0).gradientMap, side: THREE.DoubleSide });
    const lengths = [5.5, 7.5, 4.0, 9.5, 6.5, 8.0];
    this.cableAnchors.forEach((o, i) => {
      const r = new Rope(this.scene, {
        segments: 16, length: lengths[i % lengths.length], width: [0.06, 0.06], material: cableMat,
        anchor: () => o.getWorldPosition(new THREE.Vector3()), widthAxis: 'camera', damping: 0.992, gravity: 9.8, floor: 0.04,
      });
      r.windGain = 2.2;
      r.sparkTimer = rand(0.5, 2);
      this.cables.push(r);
    });
    // cabo esticado entre o mastro e a viga do mirante (com folga)
    const bridge = new Rope(this.scene, {
      segments: 18, length: 13, width: [0.07, 0.07], material: cableMat,
      anchor: () => this.cableAnchors[4].getWorldPosition(new THREE.Vector3()),
      anchorEnd: () => this.frame.localToWorld(new THREE.Vector3(-HALF + 2, 5.2, -HALF)),
      widthAxis: 'camera', damping: 0.99, gravity: 9.8,
    });
    bridge.windGain = 1.5;
    this.cables.push(bridge);
  }

  // -------------------------------------------------------------------------
  //  Fissuras no piso
  // -------------------------------------------------------------------------
  crack(pos, size = 1.5, color = CFG.kael.energy) {
    const segs = [];
    const branch = (x, z, a, len, w, depth) => {
      let px = x, pz = z;
      const n = 4 + ((Math.random() * 3) | 0);
      for (let i = 0; i < n; i++) {
        a += rand(-0.6, 0.6);
        const l = len / n;
        const nx = px + Math.cos(a) * l, nz = pz + Math.sin(a) * l;
        segs.push([px, pz, nx, nz, w * (1 - i / n * 0.7)]);
        if (depth > 0 && Math.random() < 0.35) branch(nx, nz, a + rand(-1.2, 1.2), len * 0.45, w * 0.6, depth - 1);
        px = nx; pz = nz;
      }
    };
    const arms = 5 + ((Math.random() * 4) | 0);
    for (let i = 0; i < arms; i++) branch(0, 0, (i / arms) * Math.PI * 2 + rand(-0.3, 0.3), size * rand(0.6, 1.2), 0.05 * Math.sqrt(size), 2);
    const verts = [];
    for (const [x0, z0, x1, z1, w] of segs) {
      const dx = x1 - x0, dz = z1 - z0, L = Math.hypot(dx, dz) || 1;
      const nx = -dz / L * w * 0.5, nz = dx / L * w * 0.5;
      verts.push(x0 - nx, 0, z0 - nz, x0 + nx, 0, z0 + nz, x1 + nx * 0.6, 0, z1 + nz * 0.6,
        x0 - nx, 0, z0 - nz, x1 + nx * 0.6, 0, z1 + nz * 0.6, x1 - nx * 0.6, 0, z1 - nz * 0.6);
    }
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.Float32BufferAttribute(verts, 3));
    const dark = new THREE.Mesh(g, new THREE.MeshBasicMaterial({ color: 0x120c16, polygonOffset: true, polygonOffsetFactor: -2, side: THREE.DoubleSide }));
    const local = this.deck.worldToLocal(pos.clone());
    dark.position.set(local.x, 0.005, local.z);
    const glow = new THREE.Mesh(g, new THREE.MeshBasicMaterial({ color: new THREE.Color(color).multiplyScalar(3), transparent: true, blending: THREE.AdditiveBlending, depthWrite: false, side: THREE.DoubleSide }));
    glow.scale.set(1.6, 1, 1.6);
    glow.position.y = 0.004;
    dark.add(glow);
    dark.userData.age = 0;
    dark.scale.setScalar(0.01);
    this.deck.add(dark);
    this.cracks.push(dark);
  }

  // -------------------------------------------------------------------------
  //  Quebra de vidro
  // -------------------------------------------------------------------------
  /** Lista de painéis inteiros dentro de um raio (ordenados pela distância). */
  panesNear(pos, radius) {
    const out = [];
    const _w = new THREE.Vector3();
    for (const p of this.panes) {
      if (p.broken) continue;
      p.mesh.getWorldPosition(_w);
      const d = _w.distanceTo(pos);
      if (d < radius) out.push({ p, d });
    }
    out.sort((a, b) => a.d - b.d);
    return out.map((o) => o.p);
  }

  /** Dobra montantes e corrimãos (ferragens retorcidas). */
  twist(amount = 1) {
    for (const m of this.bendables) {
      if (Math.random() > 0.45) continue;
      m.userData.bend = m.userData.bend || new THREE.Euler(rand(-0.5, 0.5) * amount, 0, rand(-0.6, 0.6) * amount);
      m.userData.bendT = 0;
      if (!m.userData.rest) m.userData.rest = m.rotation.clone();
    }
  }

  reset() {
    for (const p of this.panes) { p.broken = false; p.mesh.visible = true; }
    for (const c of this.cracks) { this.deck.remove(c); c.geometry.dispose(); }
    this.cracks.length = 0;
    for (const m of this.bendables) {
      if (m.userData.rest) m.rotation.copy(m.userData.rest);
      delete m.userData.bend; delete m.userData.bendT;
    }
    this.deck.rotation.set(0, 0, 0);
    this.deck.position.set(0, 0, 0);
    this.tilt = 0; this.gust = 0; this.shake = 0; this.flashLevel = 0;
    this.wind.copy(this.windBase);
    this.deck.updateMatrixWorld(true);
    for (const c of this.cables) c.reset();
    glassMat.uniforms.uFlash.value = 0;
  }

  /** Inclina a plataforma (0..1) */
  setTilt(k) { this.tilt = k; }

  update(dt, time, camera, fx) {
    // vento com rajadas
    const g = 1 + this.gust;
    this.wind.set(
      this.windBase.x * g * (1 + wobble(time * 0.8, 1) * 0.6),
      wobble(time * 1.3, 2) * 0.5 * g,
      this.windBase.z * g * (1 + wobble(time * 0.7, 3) * 0.6),
    );
    this.gust = Math.max(0, this.gust - dt * 0.6);

    // inclinação + tremor da torre
    this.shake = Math.max(0, this.shake - dt * 0.8);
    const sh = this.shake * this.shake;
    this.deck.rotation.set(
      this.tilt * 0.045 + wobble(time * 18, 4) * 0.01 * sh,
      0,
      -this.tilt * 0.11 + wobble(time * 16, 5) * 0.012 * sh,
    );
    this.deck.position.y = -this.tilt * 0.25;
    this.deck.updateMatrixWorld(true);

    for (const m of this.bendables) {
      if (!m.userData.bend) continue;
      m.userData.bendT = Math.min(1, m.userData.bendT + dt * 3);
      const k = ease.outBack(m.userData.bendT);
      const r = m.userData.rest, b = m.userData.bend;
      m.rotation.set(r.x + b.x * k, r.y, r.z + b.z * k);
    }

    for (const c of this.cracks) {
      c.userData.age += dt;
      const a = c.userData.age;
      c.scale.setScalar(Math.min(1, 0.05 + ease.outExpo(Math.min(1, a * 6))));
      c.children[0].material.opacity = Math.max(0, 1 - a * 0.7);
    }

    // cabos: vento + faíscas nas pontas soltas
    for (const c of this.cables) {
      c.force.copy(this.wind).multiplyScalar(c.windGain);
      c.update(dt, camera);
      if (c.sparkTimer !== undefined && fx) {
        c.sparkTimer -= dt;
        if (c.sparkTimer <= 0) {
          c.sparkTimer = rand(0.6, 2.4);
          const tip = c.tip();
          fx.cableSpark(tip);
        }
      }
    }

    this.flashLevel = Math.max(0, this.flashLevel - dt * 3);
    this.flashLight.intensity = this.flashLevel * 60;
    glassMat.uniforms.uFlash.value = this.flashLevel;
    this.beacon.material.color.setRGB(Math.sin(time * 3) > 0 ? 2.2 : 0.4, 0.15, 0.15);
  }
}

export { HALF };
