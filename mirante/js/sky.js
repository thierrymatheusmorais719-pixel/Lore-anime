// ============================================================================
//  Céu do pôr do sol com tempestade no horizonte
// ============================================================================
// Cúpula com shader: degradê alaranjado → magenta → índigo, sol baixo,
// nuvens finas iluminadas por baixo, parede de tempestade com relâmpagos e
// a "onda de pressão" que abre um buraco nas nuvens no clímax (uPush).
import * as THREE from 'three';
import { CFG } from './config.js';
import { GLSL_NOISE } from '../../js/utils.js';

export class Sky {
  constructor(scene) {
    const S = CFG.sky;
    this.sunDir = new THREE.Vector3(...CFG.sunDir).normalize();
    this.stormDir = new THREE.Vector3(...CFG.stormDir).normalize();
    this.uniforms = {
      uTime: { value: 0 },
      uZenith: { value: new THREE.Color(S.zenith) },
      uMid: { value: new THREE.Color(S.mid) },
      uHorizon: { value: new THREE.Color(S.horizon) },
      uSun: { value: new THREE.Color(S.sun) },
      uStorm: { value: new THREE.Color(S.storm) },
      uStormRim: { value: new THREE.Color(S.stormRim) },
      uSunDir: { value: this.sunDir },
      uStormDir: { value: this.stormDir },
      uLightning: { value: 0 },
      uLightningDir: { value: new THREE.Vector3(1, 0.15, 0.3).normalize() },
      uPush: { value: 0 },
      uPushDir: { value: new THREE.Vector3(0, 1, 0) },
      uFlash: { value: 0 },
      uDark: { value: 0 },
    };
    const mat = new THREE.ShaderMaterial({
      uniforms: this.uniforms,
      vertexShader: /* glsl */`
        varying vec3 vDir;
        void main(){
          vDir = normalize(position);
          vec4 p = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
          gl_Position = p.xyww;
        }`,
      fragmentShader: GLSL_NOISE + /* glsl */`
        uniform float uTime, uLightning, uPush, uFlash, uDark;
        uniform vec3 uZenith, uMid, uHorizon, uSun, uStorm, uStormRim, uSunDir, uStormDir, uLightningDir, uPushDir;
        varying vec3 vDir;
        void main(){
          vec3 d = normalize(vDir);
          float h = d.y;
          float sunAmt = max(dot(d, uSunDir), 0.0);
          vec2 az = normalize(d.xz + 1e-5);
          float towardSun = dot(az, normalize(uSunDir.xz)) * 0.5 + 0.5;

          // degradê
          vec3 horizon = mix(uHorizon * 0.75, uHorizon * 1.25 + vec3(0.1, 0.05, 0.0), towardSun);
          vec3 col = mix(horizon, uMid, smoothstep(0.0, 0.28, h));
          col = mix(col, uZenith, smoothstep(0.22, 0.85, h));
          // neblina abaixo do horizonte (cidade envolta em bruma)
          vec3 haze = mix(vec3(0.32, 0.15, 0.2), horizon * 0.8, towardSun * 0.6);
          col = mix(col, haze, smoothstep(0.0, -0.12, h));

          // sol
          float disc = smoothstep(0.99925, 0.9996, sunAmt);
          col += uSun * disc * 3.0;
          col += uHorizon * pow(sunAmt, 18.0) * 0.9 + uSun * pow(sunAmt, 220.0) * 1.2;
          col += uHorizon * pow(sunAmt, 4.0) * 0.25;

          // ---- nuvens finas (projeção num plano) --------------------------
          float pushA = acos(clamp(dot(d, uPushDir), -1.0, 1.0));
          float pushR = uPush * 1.9;
          float hole = smoothstep(pushR - 0.25, pushR + 0.05, pushA);
          float ringK = exp(-pow((pushA - pushR) * 7.0, 2.0)) * smoothstep(0.0, 0.08, uPush) * (1.0 - smoothstep(0.7, 1.0, uPush));
          if (h > -0.02) {
            vec2 p = d.xz / (h + 0.09);
            // deslocamento radial das nuvens pela onda de pressão
            p += normalize(p + 1e-4) * uPush * 0.6;
            float n = fbm(vec3(p.x * 0.55 + uTime * 0.012, p.y * 1.4, uTime * 0.01));
            float n2 = fbm(vec3(p * 2.2, 3.0 + uTime * 0.02));
            float cloud = smoothstep(0.05, 0.55, n * 0.85 + n2 * 0.35) * smoothstep(-0.02, 0.1, h) * (1.0 - smoothstep(0.55, 0.95, h));
            cloud *= hole;
            vec3 lit = mix(vec3(1.0, 0.55, 0.32), vec3(1.0, 0.82, 0.55), pow(sunAmt, 3.0));
            vec3 cCol = mix(uMid * 0.65, lit, smoothstep(-0.1, 0.4, n2) * (0.45 + towardSun * 0.55));
            col = mix(col, cCol, cloud * 0.85);
          }

          // ---- parede de tempestade no horizonte --------------------------
          float sAz = dot(az, normalize(uStormDir.xz));
          float ang = atan(d.z, d.x);
          float top = 0.06 + 0.22 * smoothstep(0.35, 0.95, sAz)
                    + 0.07 * fbm(vec3(ang * 3.0, 0.0, uTime * 0.03))
                    + 0.04 * snoise(vec3(ang * 9.0, 1.0, uTime * 0.05));
          float storm = smoothstep(top + 0.015, top - 0.03, h) * smoothstep(0.05, 0.5, sAz) * smoothstep(-0.05, 0.01, h);
          float billow = fbm(vec3(ang * 6.0, h * 14.0, uTime * 0.04));
          vec3 sCol = uStorm * (0.7 + billow * 0.5);
          // borda iluminada pelo sol poente
          float rim = smoothstep(top - 0.06, top, h) * storm;
          sCol = mix(sCol, uStormRim, rim * 0.7 * (0.4 + towardSun));
          // relâmpago interno
          float lAmt = pow(max(dot(d, uLightningDir), 0.0), 30.0);
          sCol += vec3(0.75, 0.8, 1.2) * uLightning * (lAmt * 3.0 + 0.25) * (0.6 + billow);
          storm *= mix(1.0, hole, 0.6);
          col = mix(col, sCol, storm);

          // anel de condensação da onda de pressão
          col += vec3(1.3, 1.2, 1.1) * ringK * 1.6 * smoothstep(-0.05, 0.1, h);
          col += vec3(1.0, 0.95, 0.9) * uFlash;
          col *= 1.0 - uDark * 0.35;
          gl_FragColor = vec4(col, 1.0);
        }`,
      side: THREE.BackSide,
      depthWrite: false,
      fog: false,
    });
    this.mesh = new THREE.Mesh(new THREE.SphereGeometry(500, 64, 32), mat);
    this.mesh.renderOrder = -10;
    this.mesh.frustumCulled = false;
    scene.add(this.mesh);
    this.nextBolt = 2.5;
  }

  /** Relâmpago distante dentro da tempestade. */
  bolt(strength = 1) {
    const a = Math.atan2(this.stormDir.z, this.stormDir.x) + (Math.random() - 0.5) * 0.9;
    this.uniforms.uLightningDir.value.set(Math.cos(a), 0.06 + Math.random() * 0.12, Math.sin(a)).normalize();
    this.uniforms.uLightning.value = strength;
  }

  reset() {
    this.uniforms.uPush.value = 0;
    this.uniforms.uLightning.value = 0;
    this.uniforms.uFlash.value = 0;
    this.uniforms.uDark.value = 0;
    this.nextBolt = 2.5;
  }

  update(dt, time, camera, onThunder) {
    const u = this.uniforms;
    u.uTime.value = time;
    this.mesh.position.copy(camera.position);
    u.uLightning.value *= Math.exp(-dt * 7);
    if (time > this.nextBolt) {
      this.nextBolt = time + 2.2 + Math.random() * 3.5;
      this.bolt(0.8 + Math.random() * 0.6);
      this._double = time + 0.12;
      onThunder?.();
    }
    if (this._double && time > this._double) { this._double = 0; u.uLightning.value = Math.max(u.uLightning.value, 0.7); }
  }
}
