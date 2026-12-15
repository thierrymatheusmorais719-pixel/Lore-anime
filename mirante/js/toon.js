// Materiais compartilhados no estilo anime: toon em 3 faixas + contorno
// "inverted hull" (compatível com InstancedMesh).
import * as THREE from 'three';
import { makeToonGradient } from '../../js/utils.js';
import { CFG } from './config.js';

export const gradient = makeToonGradient([0.36, 0.66, 1.0]);

export function toon(color, extra = {}) {
  return new THREE.MeshToonMaterial({ color, gradientMap: gradient, ...extra });
}

export function makeOutline(width = CFG.outlineWidth, color = CFG.outline) {
  return new THREE.ShaderMaterial({
    uniforms: THREE.UniformsUtils.merge([THREE.UniformsLib.fog, { uWidth: { value: width }, uColor: { value: new THREE.Color(color) } }]),
    vertexShader: /* glsl */`
      uniform float uWidth;
      #include <common>
      #include <fog_pars_vertex>
      void main(){
        vec4 p = vec4(position + normalize(normal) * uWidth, 1.0);
        #ifdef USE_INSTANCING
          p = instanceMatrix * p;
        #endif
        vec4 mvPosition = modelViewMatrix * p;
        gl_Position = projectionMatrix * mvPosition;
        #include <fog_vertex>
      }`,
    fragmentShader: /* glsl */`
      uniform vec3 uColor;
      #include <common>
      #include <fog_pars_fragment>
      void main(){
        gl_FragColor = vec4(uColor, 1.0);
        #include <fog_fragment>
      }`,
    side: THREE.BackSide,
    fog: true,
  });
}

export const outlineMat = makeOutline();

/** Malha com contorno opcional, já posicionada e com sombra. */
export function mesh(geo, mat, parent, pos = [0, 0, 0], rot = [0, 0, 0], scale = [1, 1, 1], outline = true) {
  const m = new THREE.Mesh(geo, mat);
  m.position.set(...pos);
  m.rotation.set(...rot);
  m.scale.set(...scale);
  m.castShadow = true;
  parent.add(m);
  if (outline) m.add(new THREE.Mesh(geo, outlineMat));
  return m;
}
