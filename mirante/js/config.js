// ============================================================================
//  CONFIGURAÇÃO — "Colapso no Mirante de Vidro"
// ============================================================================
// Cores em hexadecimal, tempos em segundos. Altere aqui para ajustar o visual.

export const CFG = {
  // Kael — lutador veloz, energia cinética azul-elétrica nos punhos
  kael: {
    skin: 0xf0c9a8,
    hair: 0x1b1d33,
    hairTip: 0x3a63c9,
    eyes: 0x8ff3ff,
    jacket: 0xf2efe9,        // jaqueta curta branca
    jacketTrim: 0xff7a1a,    // detalhes laranja
    shirt: 0x15161f,
    pants: 0x2b2f3d,
    boots: 0x14151c,
    gauntlet: 0x2c3448,
    scarf: 0xd42a2a,         // cachecol vermelho longo
    energy: 0x7fe8ff,        // cor da energia cinética
    energyCore: 0xf2feff,
  },

  // Vex — estrategista que manipula blocos de pedra e metal
  vex: {
    skin: 0xf3d6c4,
    hair: 0xa995e0,          // cabelo lavanda (rabo de cavalo)
    hairShadow: 0x6c5aa8,
    eyes: 0xc76bff,
    coat: 0x1c1626,          // sobretudo escuro
    coatInner: 0x47234f,
    trim: 0xb58cff,
    pants: 0x17131f,
    boots: 0x0e0b13,
    gloves: 0x2a2236,
    energy: 0xb066ff,        // brilho violeta das pedras
    energyCore: 0xf3e6ff,
  },

  outline: 0x0b0710,
  outlineWidth: 0.011,

  // Céu de pôr do sol + tempestade
  sky: {
    zenith: 0x23164a,
    mid: 0x8a2f5c,
    horizon: 0xff8a2a,
    sun: 0xfff0c0,
    storm: 0x2a2640,
    stormRim: 0xff9a4a,
    fog: 0x8c4a5a,
  },

  // Direções (normalizadas no código)
  sunDir: [-1.0, 0.075, -0.42],
  stormDir: [0.95, 0.0, 0.35],

  post: {
    bloomStrength: 0.8,
    bloomRadius: 0.5,
    bloomThreshold: 0.86,
    vignette: 0.85,
    exposure: 1.0,
  },

  cutscene: {
    duration: 34,
    loop: true,
  },

  quality: {
    pixelRatioCap: 2,
    shadows: true,
  },
};
