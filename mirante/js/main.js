// ============================================================================
//  Colapso no Mirante de Vidro — renderer, pós-processamento, loop e controles
// ============================================================================
import * as THREE from 'three';
import { EffectComposer } from 'three/addons/postprocessing/EffectComposer.js';
import { RenderPass } from 'three/addons/postprocessing/RenderPass.js';
import { UnrealBloomPass } from 'three/addons/postprocessing/UnrealBloomPass.js';
import { ShaderPass } from 'three/addons/postprocessing/ShaderPass.js';
import { OutputPass } from 'three/addons/postprocessing/OutputPass.js';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';

import { CFG } from './config.js';
import { Fighter } from './fighter.js';
import { World } from './world.js';
import { Sky } from './sky.js';
import { VFX } from './vfx.js';
import { Telekinesis } from './blocks.js';
import { Trail } from './trail.js';
import { SFX } from './sfx.js';
import { CameraDirector } from '../../js/camera.js';
import { Timeline } from '../../js/timeline.js';
import { buildCutscene } from './cutscene.js';

const $ = (id) => document.getElementById(id);
const params = new URLSearchParams(location.search);

function showError(err) {
  console.error(err);
  const el = $('error');
  el.textContent = 'Erro ao iniciar a cena:\n' + (err && err.stack ? err.stack : err);
  el.hidden = false;
}

// ---------------------------------------------------------------------------
//  Renderer
// ---------------------------------------------------------------------------
const canvas = $('scene');
const renderer = new THREE.WebGLRenderer({ canvas, antialias: true, powerPreference: 'high-performance' });
renderer.setPixelRatio(Math.min(window.devicePixelRatio, CFG.quality.pixelRatioCap));
renderer.setSize(window.innerWidth, window.innerHeight);
renderer.toneMapping = THREE.ACESFilmicToneMapping;
renderer.toneMappingExposure = CFG.post.exposure;
renderer.outputColorSpace = THREE.SRGBColorSpace;
renderer.shadowMap.enabled = CFG.quality.shadows;
renderer.shadowMap.type = THREE.PCFSoftShadowMap;

const scene = new THREE.Scene();
const camera = new THREE.PerspectiveCamera(40, window.innerWidth / window.innerHeight, 0.03, 1200);
camera.position.set(12, 3, 14);

// ---------------------------------------------------------------------------
//  Pós-processamento: bloom + passe de anime (linhas de velocidade,
//  "impact frames", clarão branco, aberração, vinheta, grão, gradação)
// ---------------------------------------------------------------------------
const composer = new EffectComposer(renderer);
composer.addPass(new RenderPass(scene, camera));
const bloom = new UnrealBloomPass(new THREE.Vector2(window.innerWidth, window.innerHeight),
  CFG.post.bloomStrength, CFG.post.bloomRadius, CFG.post.bloomThreshold);
composer.addPass(bloom);
const anime = new ShaderPass({
  uniforms: {
    tDiffuse: { value: null },
    uTime: { value: 0 },
    uAberration: { value: 0 },
    uVignette: { value: CFG.post.vignette },
    uSpeed: { value: 0 },
    uSpeedCenter: { value: new THREE.Vector2(0.5, 0.5) },
    uImpact: { value: 0 },
    uImpactMode: { value: 0 },
    uWhite: { value: 0 },
    uAspect: { value: window.innerWidth / window.innerHeight },
  },
  vertexShader: /* glsl */`
    varying vec2 vUv;
    void main(){ vUv = uv; gl_Position = projectionMatrix * modelViewMatrix * vec4(position,1.0); }`,
  fragmentShader: /* glsl */`
    uniform sampler2D tDiffuse;
    uniform float uTime, uAberration, uVignette, uSpeed, uImpact, uImpactMode, uWhite, uAspect;
    uniform vec2 uSpeedCenter;
    varying vec2 vUv;
    float hash(vec2 p){ return fract(sin(dot(p, vec2(12.9898,78.233))) * 43758.5453); }
    float hash1(float p){ return fract(sin(p * 91.345) * 47453.5453); }
    void main(){
      vec2 d = vUv - 0.5;
      vec2 off = d * (0.0015 + uAberration * 0.008);
      vec3 col;
      col.r = texture2D(tDiffuse, vUv + off).r;
      col.g = texture2D(tDiffuse, vUv).g;
      col.b = texture2D(tDiffuse, vUv - off).b;

      // gradação: sombras puxando para o violeta, altas luzes quentes
      float l = dot(col, vec3(0.299, 0.587, 0.114));
      col = mix(col * vec3(0.92, 0.88, 1.08) + vec3(0.012, 0.0, 0.03), col * vec3(1.05, 1.0, 0.94), smoothstep(0.1, 0.7, l));

      // linhas de velocidade (animadas "em 12 quadros" como no anime)
      if (uSpeed > 0.001) {
        vec2 sd = (vUv - uSpeedCenter) * vec2(uAspect, 1.0);
        float ang = atan(sd.y, sd.x);
        float frame = floor(uTime * 12.0);
        float id = floor(ang * 70.0);
        float n = hash1(id + frame * 13.1);
        float w = fract(ang * 70.0);
        float line = step(0.78, n) * smoothstep(0.0, 0.25, w) * smoothstep(1.0, 0.6, w);
        float r = length(sd);
        float reach = mix(0.95, 0.32, hash1(id * 3.7 + frame));
        line *= smoothstep(reach, reach + 0.25, r);
        col = mix(col, vec3(1.0, 0.98, 0.95), line * uSpeed * 0.75);
      }

      col = mix(col, vec3(1.0, 0.99, 0.97), uWhite);
      float r2 = length(d * vec2(1.0, 0.8));
      col *= mix(1.0, smoothstep(0.88, 0.25, r2), uVignette * (1.0 - uWhite));
      col += (hash(vUv * 900.0 + uTime) - 0.5) * 0.03;

      // impact frame: silhuetas em alto contraste, invertidas/vermelhas
      if (uImpact > 0.001) {
        float lum = dot(col, vec3(0.299, 0.587, 0.114));
        float bw = smoothstep(0.42, 0.5, lum);
        vec3 a = mix(vec3(0.02, 0.0, 0.03), vec3(1.0, 0.98, 0.94), 1.0 - bw);   // invertido
        vec3 b = mix(vec3(0.0), vec3(1.0, 0.16, 0.08), bw);                    // vermelho e preto
        vec3 imp = mix(a, b, uImpactMode);
        col = mix(col, imp, uImpact);
      }
      gl_FragColor = vec4(col, 1.0);
    }`,
});
composer.addPass(anime);
composer.addPass(new OutputPass());

// ---------------------------------------------------------------------------
//  Interface
// ---------------------------------------------------------------------------
const ui = {
  flashLevel: 0, aberrationLevel: 0, white: 0, whiteDecay: 1,
  speed: 0, speedTarget: 0,
  impactLeft: 0, impactTimer: 0,
  fadeVal: 1, fadeTarget: 1, fadeSpeed: 1,
  flash(a) { this.flashLevel = Math.min(1, Math.max(this.flashLevel, a)); },
  aberration(a) { this.aberrationLevel = Math.max(this.aberrationLevel, a); },
  whiteout(a, decay = 1) { this.white = Math.max(this.white, a); this.whiteDecay = decay; },
  speedLines(a) { this.speedTarget = a; },
  /** Sequência de impact frames por `dur` segundos reais. */
  impact(dur = 0.25) { this.impactLeft = dur; this.impactTimer = 0; },
  fade(target, dur = 1) { this.fadeTarget = target; this.fadeSpeed = 1 / Math.max(0.01, dur); },
  title(show, el = 'title-card') { $(el).classList.toggle('show', show); },
  reset() {
    this.flashLevel = 0; this.aberrationLevel = 0; this.white = 0; this.speed = 0; this.speedTarget = 0;
    this.impactLeft = 0; this.fadeVal = 1; this.fadeTarget = 1;
    this.title(false); this.title(false, 'end-card');
  },
  update(dt) {
    this.flashLevel = Math.max(0, this.flashLevel - dt * 2.8);
    this.aberrationLevel = Math.max(0, this.aberrationLevel - dt * 2.5);
    this.white = Math.max(0, this.white - dt * this.whiteDecay);
    this.speed += (this.speedTarget - this.speed) * Math.min(1, dt * 10);
    const d = this.fadeTarget - this.fadeVal;
    this.fadeVal += Math.sign(d) * Math.min(Math.abs(d), dt * this.fadeSpeed);
    let imp = 0, mode = 0;
    if (this.impactLeft > 0) {
      this.impactLeft -= dt; this.impactTimer += dt;
      const f = Math.floor(this.impactTimer * 24);   // troca a cada 2 quadros de 48 fps
      imp = 1; mode = f % 2;
    }
    $('flash').style.opacity = (this.flashLevel * this.flashLevel * 0.7).toFixed(3);
    $('fade').style.opacity = this.fadeVal.toFixed(3);
    const u = anime.uniforms;
    u.uAberration.value = this.aberrationLevel;
    u.uWhite.value = Math.min(1, this.white);
    u.uSpeed.value = this.speed;
    u.uImpact.value = imp;
    u.uImpactMode.value = mode;
    bloom.strength = CFG.post.bloomStrength + this.flashLevel * 0.4;
  },
};

// ---------------------------------------------------------------------------
//  Montagem
// ---------------------------------------------------------------------------
const sky = new Sky(scene);
const world = new World(scene);
const audio = new SFX();
const director = new CameraDirector(camera);
const fx = new VFX(scene, {
  shake: (a) => director.shake(a), flash: (a) => ui.flash(a), aberration: (a) => ui.aberration(a), audio, world,
});
const kael = new Fighter(scene, 'kael');
const vex = new Fighter(scene, 'vex');
world.deck.add(kael.root, vex.root);

// altura do piso (inclinado ou não) em um ponto do mundo
const _n = new THREE.Vector3(), _o = new THREE.Vector3();
function floorY(p) {
  _n.set(0, 1, 0).applyQuaternion(world.deck.quaternion);
  _o.copy(world.deck.position);
  return _o.y - (_n.x * (p.x - _o.x) + _n.z * (p.z - _o.z)) / _n.y;
}

const tk = new Telekinesis(scene, {
  onShardHit: (p, v) => fx.shardImpact(p, v),
  onBlockLand: (p, s) => fx.blockLand(p, s),
});

const trails = {
  fistR: new Trail(scene, { get: () => kael.world('fistR'), life: 0.35, width: 0.16, color: CFG.kael.energy, max: 40 }),
  fistL: new Trail(scene, { get: () => kael.world('fistL'), life: 0.3, width: 0.12, color: CFG.kael.energy, max: 40 }),
  body: new Trail(scene, { get: () => kael.world('chest'), life: 0.22, width: 0.55, color: CFG.kael.energy, max: 30 }),
  vex: new Trail(scene, { get: () => vex.world('fistR'), life: 0.3, width: 0.1, color: CFG.vex.energy, max: 30 }),
};

const tl = new Timeline();
const state = { time: 0, playing: false, started: false, timeScale: 1, slowmoLeft: 0, freeCam: false };
const queue = [];

const ctx = {
  tl, kael, vex, world, sky, fx, tk, trails, director, audio, ui, camera, scene, floorY,
  slowmo(scale, dur) { state.timeScale = scale; state.slowmoLeft = dur; },
  /** Agenda uma função para daqui a `dt` segundos de cena (limpa ao reiniciar). */
  later(dt, fn) { queue.push({ t: state.time + dt, fn }); },
  get time() { return state.time; },
  speedCenter(x, y) { anime.uniforms.uSpeedCenter.value.set(x, y); },
};
buildCutscene(ctx);

const controls = new OrbitControls(camera, canvas);
controls.enabled = false;
controls.enableDamping = true;

// ---------------------------------------------------------------------------
//  Simulação
// ---------------------------------------------------------------------------
function step(dt) {
  if (state.slowmoLeft > 0) {
    state.slowmoLeft -= dt;
    if (state.slowmoLeft <= 0) state.timeScale = 1;
  }
  const sdt = dt * state.timeScale;
  state.time += sdt;
  const t = state.time;
  tl.update(sdt, t);
  for (let i = queue.length - 1; i >= 0; i--) if (t >= queue[i].t) { const q = queue[i]; queue.splice(i, 1); q.fn(t); }
  world.update(sdt, t, camera, fx);
  kael.update(sdt, t, camera, world.wind);
  vex.update(sdt, t, camera, world.wind);
  tk.update(sdt, t, fx, floorY);
  director.update(sdt, t);
  for (const k in trails) trails[k].update(t, camera);
  sky.update(sdt, t, camera, () => audio.thunder(0.5));
  fx.update(sdt, t, camera, renderer.domElement.height);
  ui.update(dt);
  if (t >= CFG.cutscene.duration) {
    if (CFG.cutscene.loop) restart(); else state.playing = false;
  }
}

function restart() {
  state.time = 0; state.timeScale = 1; state.slowmoLeft = 0;
  queue.length = 0;
  tl.reset();
  fx.clear();
  tk.clear();
  world.reset();
  sky.reset();
  kael.reset(); vex.reset();
  for (const k in trails) trails[k].clear();
  director.reset();
  ui.reset();
  ctx.onReset?.();
  world.deck.updateMatrixWorld(true);
  kael.settle(camera); vex.settle(camera);
}

function seek(t) {
  t = Math.max(0, Math.min(CFG.cutscene.duration - 0.05, t));
  const was = audio.enabled;
  audio.enabled = false;
  restart();
  const h = 1 / 30;
  while (state.time + h < t) step(h);
  audio.enabled = was;
}

// ---------------------------------------------------------------------------
//  Loop
// ---------------------------------------------------------------------------
const clock = new THREE.Clock();
const hudTime = $('hud-time');
function frame() {
  requestAnimationFrame(frame);
  const dt = Math.min(clock.getDelta(), 1 / 20);
  if (state.playing) step(dt);
  if (state.freeCam) controls.update();
  anime.uniforms.uTime.value = performance.now() * 0.001;
  composer.render();
  hudTime.textContent = state.time.toFixed(1).padStart(4, '0') + 's' + (state.playing ? '' : ' ⏸');
}

function onResize() {
  const w = window.innerWidth, h = window.innerHeight;
  camera.aspect = w / h; camera.updateProjectionMatrix();
  renderer.setSize(w, h); composer.setSize(w, h);
  bloom.resolution.set(w, h);
  anime.uniforms.uAspect.value = w / h;
}
window.addEventListener('resize', onResize);

function start() {
  if (state.started) return;
  state.started = true;
  if ($('opt-sound').checked && !params.has('nosound')) {
    try { audio.init(); } catch (e) { console.warn('Áudio indisponível:', e); }
  }
  $('start').classList.add('hidden');
  restart();
  const t0 = parseFloat(params.get('t'));
  if (t0 > 0) seek(t0);
  state.playing = true;
}

window.addEventListener('keydown', (e) => {
  if (!state.started) { if (e.code === 'Enter' || e.code === 'Space') start(); return; }
  switch (e.code) {
    case 'Space': state.playing = !state.playing; e.preventDefault(); break;
    case 'KeyR': restart(); state.playing = true; break;
    case 'KeyC':
      state.freeCam = !state.freeCam;
      director.enabled = !state.freeCam; controls.enabled = state.freeCam;
      if (state.freeCam) controls.target.copy(director.lookAt);
      break;
    case 'KeyM': audio.toggleMute(); break;
    case 'KeyH': document.body.classList.toggle('hide-hud'); break;
    case 'KeyL': document.body.classList.toggle('no-letterbox'); break;
    case 'ArrowRight': seek(state.time + 5); break;
    case 'ArrowLeft': seek(state.time - 5); break;
    case 'Period': if (!state.playing) step(1 / 30); break;
    default: break;
  }
});

$('start-btn').addEventListener('click', start);
$('start-btn').disabled = false;
$('loading').textContent = 'Pronto.';

restart();
director.update(0, 0);
try { composer.render(); } catch (e) { showError(e); }
window.__MIRANTE_READY__ = true;
frame();
if (params.has('autoplay')) start();

window.MIRANTE = { THREE, scene, camera, renderer, kael, vex, world, sky, fx, tk, director, tl, ui, audio, state, seek, restart, step, CFG };
window.addEventListener('error', (e) => showError(e.error || e.message));
