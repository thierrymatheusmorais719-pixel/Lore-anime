// ============================================================================
//  Biblioteca de poses de Kael e Vex
// ============================================================================
// Cada pose: rotação [x, y, z] (radianos) por articulação. O personagem olha
// para +Z. Convenções (iguais às de Lore):
//   ombro/coxa  x < 0 → membro para frente      cotovelo x < 0 → antebraço dobra para frente
//   joelho      x > 0 → canela dobra para trás   ombro L z > 0 / ombro R z < 0 → braço abre para o lado
//   quadril     y < 0 → lado esquerdo (+X) à frente
// Articulações ausentes usam BASE.

export const BASE = {
  hips: [0, 0, 0], spine: [0, 0, 0], chest: [0, 0, 0], neck: [0, 0, 0], head: [0, 0, 0],
  shoulderL: [0.05, 0, 0.12], elbowL: [-0.15, 0, 0], wristL: [0, 0, 0],
  shoulderR: [0.05, 0, -0.12], elbowR: [-0.15, 0, 0], wristR: [0, 0, 0],
  thighL: [0, 0, 0.04], kneeL: [0, 0, 0], ankleL: [0, 0, 0],
  thighR: [0, 0, -0.04], kneeR: [0, 0, 0], ankleR: [0, 0, 0],
};

export const POSES = {
  idle: {},

  // ------------------------------------------------------------------ KAEL
  // Guarda de luta: pé esquerdo à frente, punhos erguidos
  stance: {
    hips: [0, -0.5, 0], spine: [0.1, 0, 0], chest: [0.08, 0.12, 0],
    neck: [0, 0.15, 0], head: [0.06, 0.22, 0],
    shoulderL: [-0.85, 0.1, 0.32], elbowL: [-1.75, 0, 0], wristL: [0.2, 0, 0],
    shoulderR: [-0.55, 0, -0.42], elbowR: [-2.05, 0, 0], wristR: [0.2, 0, 0],
    thighL: [-0.5, 0, 0.16], kneeL: [0.5, 0, 0], ankleL: [0.0, 0, 0],
    thighR: [0.28, 0, -0.16], kneeR: [0.62, 0, 0], ankleR: [-0.35, 0, 0],
  },

  // Corrida explosiva, braços para trás (estilo anime)
  dash: {
    spine: [0.42, 0, 0], chest: [0.22, 0, 0], neck: [-0.2, 0, 0], head: [-0.38, 0, 0],
    shoulderL: [1.05, 0, 0.32], elbowL: [-0.25, 0, 0],
    shoulderR: [1.05, 0, -0.32], elbowR: [-0.25, 0, 0],
    thighL: [-1.15, 0, 0.06], kneeL: [1.45, 0, 0], ankleL: [0.35, 0, 0],
    thighR: [0.55, 0, -0.06], kneeR: [0.95, 0, 0], ankleR: [0.35, 0, 0],
  },
  dash2: {
    spine: [0.42, 0, 0], chest: [0.22, 0, 0], neck: [-0.2, 0, 0], head: [-0.38, 0, 0],
    shoulderL: [1.0, 0, 0.3], elbowL: [-0.3, 0, 0],
    shoulderR: [1.0, 0, -0.3], elbowR: [-0.3, 0, 0],
    thighL: [0.55, 0, 0.06], kneeL: [0.95, 0, 0], ankleL: [0.35, 0, 0],
    thighR: [-1.15, 0, -0.06], kneeR: [1.45, 0, 0], ankleR: [0.35, 0, 0],
  },

  // Derrapagem lateral (desvio)
  skid: {
    hips: [0, -0.3, 0], spine: [0.35, 0, 0], chest: [0.15, 0.1, 0], head: [-0.2, 0.25, 0],
    shoulderL: [-0.3, 0, 1.1], elbowL: [-0.4, 0, 0],
    shoulderR: [0.6, 0, -0.7], elbowR: [-0.9, 0, 0],
    thighL: [-1.0, 0, 0.55], kneeL: [1.5, 0, 0], ankleL: [-0.4, 0, 0],
    thighR: [0.2, 0, -0.75], kneeR: [0.3, 0, 0], ankleR: [0.1, 0, 0],
  },

  // Agachamento antes do salto
  crouch: {
    spine: [0.55, 0, 0], chest: [0.25, 0, 0], head: [-0.55, 0, 0],
    shoulderL: [0.95, 0, 0.35], elbowL: [-0.35, 0, 0],
    shoulderR: [0.95, 0, -0.35], elbowR: [-0.35, 0, 0],
    thighL: [-1.35, 0, 0.18], kneeL: [2.1, 0, 0], ankleL: [-0.7, 0, 0],
    thighR: [-1.2, 0, -0.18], kneeR: [2.05, 0, 0], ankleR: [-0.8, 0, 0],
  },

  // No ar, encolhido
  tuck: {
    spine: [0.3, 0, 0], chest: [0.2, 0, 0], head: [-0.2, 0, 0],
    shoulderL: [-0.8, 0, 0.5], elbowL: [-1.6, 0, 0],
    shoulderR: [0.3, 0, -0.6], elbowR: [-1.9, 0, 0],
    thighL: [-1.7, 0, 0.15], kneeL: [2.2, 0, 0], ankleL: [0.3, 0, 0],
    thighR: [-1.2, 0, -0.15], kneeR: [2.3, 0, 0], ankleR: [0.3, 0, 0],
  },

  // Carregando: punho direito recolhido, braço esquerdo mirando
  charge: {
    hips: [0, -0.65, 0], spine: [0.12, -0.15, 0], chest: [0.06, -0.3, 0],
    neck: [0, 0.4, 0], head: [0.05, 0.55, 0],
    shoulderL: [-1.35, 0, 0.12], elbowL: [-0.25, 0, 0], wristL: [0, 0, 0],
    shoulderR: [0.55, 0, -0.6], elbowR: [-2.1, 0, 0], wristR: [0.3, 0, 0],
    thighL: [-0.75, 0, 0.24], kneeL: [0.95, 0, 0], ankleL: [-0.2, 0, 0],
    thighR: [0.4, 0, -0.3], kneeR: [0.5, 0, 0], ankleR: [-0.45, 0, 0],
  },

  // Soco direto com o punho direito totalmente estendido
  punch: {
    hips: [0, 0.45, 0], spine: [0.22, 0.1, 0], chest: [0.12, 0.35, 0],
    neck: [0, -0.4, 0], head: [-0.05, -0.45, 0],
    shoulderR: [-1.58, 0, 0.05], elbowR: [-0.04, 0, 0], wristR: [0, 0, 0],
    shoulderL: [0.55, 0, 0.5], elbowL: [-1.7, 0, 0],
    thighL: [-0.95, 0, 0.12], kneeL: [0.85, 0, 0], ankleL: [-0.1, 0, 0],
    thighR: [0.75, 0, -0.12], kneeR: [0.35, 0, 0], ankleR: [0.4, 0, 0],
  },

  // Aterrissagem de três apoios
  land: {
    hips: [0, -0.2, 0], spine: [0.6, 0, 0], chest: [0.32, 0.1, 0], neck: [-0.2, 0, 0], head: [-0.45, 0.2, 0],
    shoulderR: [-0.75, 0, -0.18], elbowR: [-0.15, 0, 0],
    shoulderL: [0.7, 0, 0.75], elbowL: [-0.4, 0, 0],
    thighL: [-1.45, 0, 0.25], kneeL: [2.3, 0, 0], ankleL: [-0.75, 0, 0],
    thighR: [-0.15, 0, -0.35], kneeR: [2.25, 0, 0], ankleR: [0.5, 0, 0],
  },

  // Pose final de Kael: guarda baixa, respiração pesada
  kaelFinal: {
    hips: [0, -0.45, 0], spine: [0.18, 0, 0], chest: [0.1, 0.1, 0],
    neck: [0, 0.15, 0], head: [0.1, 0.25, 0],
    shoulderL: [-0.7, 0.1, 0.35], elbowL: [-1.55, 0, 0],
    shoulderR: [-0.25, 0, -0.35], elbowR: [-1.5, 0, 0], wristR: [0.2, 0, 0],
    thighL: [-0.62, 0, 0.2], kneeL: [0.7, 0, 0], ankleL: [-0.05, 0, 0],
    thighR: [0.32, 0, -0.2], kneeR: [0.75, 0, 0], ankleR: [-0.4, 0, 0],
  },

  // ------------------------------------------------------------------- VEX
  // Postura altiva, mão direita erguida com a palma para cima
  vstance: {
    hips: [0, 0.22, 0], spine: [-0.05, 0, 0], chest: [-0.06, 0.12, 0],
    neck: [0, -0.1, 0], head: [0.06, -0.18, 0.05],
    shoulderL: [0.12, 0, 0.18], elbowL: [-0.35, 0, 0], wristL: [0, 0, 0.2],
    shoulderR: [-0.45, 0, -0.38], elbowR: [-1.25, 0, 0], wristR: [-0.4, 0, 0],
    thighL: [-0.18, 0, 0.08], kneeL: [0.18, 0, 0],
    thighR: [0.16, 0, -0.12], kneeR: [0.12, 0, 0],
  },

  // Estalo de dedos com a mão ao lado do rosto
  snap: {
    hips: [0, 0.25, 0], spine: [-0.04, 0, 0], chest: [-0.06, 0.18, 0],
    neck: [0, -0.15, 0], head: [0.1, -0.2, 0.08],
    shoulderL: [0.1, 0, 0.2], elbowL: [-0.3, 0, 0],
    shoulderR: [-1.05, 0, -1.0], elbowR: [-1.55, 0, 0], wristR: [-0.3, 0, 0],
    thighL: [-0.18, 0, 0.08], kneeL: [0.18, 0, 0],
    thighR: [0.16, 0, -0.12], kneeR: [0.12, 0, 0],
  },

  // Braços abertos comandando os blocos
  command: {
    spine: [-0.04, 0, 0], chest: [-0.12, 0, 0], neck: [0, 0, 0], head: [-0.06, 0, 0],
    shoulderL: [-0.55, 0, 1.15], elbowL: [-0.35, 0, 0], wristL: [-0.4, 0, 0],
    shoulderR: [-0.55, 0, -1.15], elbowR: [-0.35, 0, 0], wristR: [-0.4, 0, 0],
    thighL: [-0.1, 0, 0.18], kneeL: [0.1, 0, 0],
    thighR: [0.1, 0, -0.18], kneeR: [0.1, 0, 0],
  },

  // Defesa com os braços cruzados (escudo de blocos)
  brace: {
    spine: [0.25, 0, 0], chest: [0.15, 0, 0], neck: [-0.1, 0, 0], head: [-0.15, 0, 0],
    shoulderL: [-1.3, 0, -0.05], elbowL: [-1.4, 0.3, 0],
    shoulderR: [-1.25, 0, 0.05], elbowR: [-1.5, -0.3, 0],
    thighL: [-0.55, 0, 0.3], kneeL: [0.85, 0, 0], ankleL: [-0.3, 0, 0],
    thighR: [0.35, 0, -0.3], kneeR: [0.65, 0, 0], ankleR: [-0.4, 0, 0],
  },

  // Empurrada para trás após o golpe
  vskid: {
    spine: [0.4, 0, 0], chest: [0.2, 0, 0], head: [-0.25, 0, 0],
    shoulderL: [-0.5, 0, 0.9], elbowL: [-0.5, 0, 0],
    shoulderR: [-0.9, 0, -0.5], elbowR: [-0.3, 0, 0],
    thighL: [-0.95, 0, 0.3], kneeL: [1.3, 0, 0], ankleL: [-0.3, 0, 0],
    thighR: [0.55, 0, -0.35], kneeR: [0.9, 0, 0], ankleR: [-0.3, 0, 0],
  },

  // Braços erguidos reunindo destroços
  gather: {
    spine: [-0.12, 0, 0], chest: [-0.2, 0, 0], neck: [-0.15, 0, 0], head: [-0.3, 0, 0],
    shoulderL: [-2.75, 0, 0.45], elbowL: [-0.35, 0, 0], wristL: [-0.3, 0, 0],
    shoulderR: [-2.75, 0, -0.45], elbowR: [-0.35, 0, 0], wristR: [-0.3, 0, 0],
    thighL: [-0.12, 0, 0.22], kneeL: [0.15, 0, 0],
    thighR: [0.12, 0, -0.22], kneeR: [0.15, 0, 0],
  },

  // Arremesso: braços projetados para frente
  throw: {
    spine: [0.32, 0, 0], chest: [0.22, 0, 0], neck: [-0.15, 0, 0], head: [-0.2, 0, 0],
    shoulderL: [-1.45, 0, 0.12], elbowL: [-0.05, 0, 0], wristL: [-0.5, 0, 0],
    shoulderR: [-1.45, 0, -0.12], elbowR: [-0.05, 0, 0], wristR: [-0.5, 0, 0],
    thighL: [-0.75, 0, 0.12], kneeL: [0.65, 0, 0], ankleL: [0.1, 0, 0],
    thighR: [0.45, 0, -0.12], kneeR: [0.45, 0, 0], ankleR: [-0.25, 0, 0],
  },

  // Pose final de Vex: guarda firme, uma mão erguida
  vexFinal: {
    hips: [0, 0.35, 0], spine: [0.1, 0, 0], chest: [0.02, 0.12, 0],
    neck: [0, -0.15, 0], head: [0.04, -0.25, 0],
    shoulderL: [-0.2, 0, 0.55], elbowL: [-0.5, 0, 0], wristL: [-0.3, 0, 0],
    shoulderR: [-1.05, 0, -0.25], elbowR: [-0.8, 0, 0], wristR: [-0.5, 0, 0],
    thighL: [-0.45, 0, 0.2], kneeL: [0.55, 0, 0], ankleL: [-0.1, 0, 0],
    thighR: [0.3, 0, -0.22], kneeR: [0.5, 0, 0], ankleR: [-0.3, 0, 0],
  },
};

export function resolvePose(name) {
  const src = typeof name === 'string' ? POSES[name] : name;
  if (!src) throw new Error(`Pose desconhecida: ${name}`);
  const out = {};
  for (const k in BASE) out[k] = (src[k] || BASE[k]).slice();
  return out;
}
