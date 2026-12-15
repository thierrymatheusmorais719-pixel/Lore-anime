// THE SCORE — "Colapso no Mirante de Vidro"
// Fonte única de verdade para a música E a imagem: cada golpe, lâmina, caco de vidro e o choque final
// estão aqui; song.js toca exatamente estes eventos e film.js desenha exatamente estes eventos.
(function () {
  const node = typeof require !== 'undefined';
  const U = node ? require('./engine/util') : globalThis.U;
  const MU = node ? require('./engine/music') : globalThis.MUSIC;
  const { m, makeClock, placeBar, makeChords } = MU;

  const FPS = 30;
  const FORMAT = U.pickFormat('16:9');
  const [W, H] = U.formatSize(FORMAT);
  const SAFE = U.safeArea(W, H);
  const WIDE = W / H > 1.2;
  const STYLE = 'flat';
  const clock = makeClock({ bpm: 150, offset: 0.3 }); // 1 tempo = 0.4 s, 1 compasso = 1.6 s
  const { T, BEAT, BAR } = clock;
  const E8 = BEAT / 2;
  const DURATION = T(21) + 0.7; // ≈ 34.6 s

  // ---------------------------------------------------------------- eventos
  const ev = {
    title: T(1),
    snap: T(4),              // Vex estala os dedos
    kaelEye: T(4, 1),        // os olhos de Kael acendem
    launch: T(4, 3),         // a chuva de lâminas parte
    burst: T(5),             // Kael arranca
    topdown: T(5, 2),
    nearMiss: T(7),          // a lâmina passa a centímetros (câmera lenta)
    skid: T(7, 3),
    blocks: T(8),            // blocos brotam do piso
    jump: T(9),
    landBlock: T(9, 1.5),
    leap: T(9, 2),
    strike: T(10),           // golpe carregado → janelas explodem
    gather: T(11, 2),        // Vex reúne a esfera
    charge: T(12, 2),        // Kael concentra a energia
    chargeFace: T(13),
    throw: T(13, 2),
    dash: T(14),
    hush: T(14, 3.5),        // um oitavo de silêncio antes do choque
    clash: T(15),            // O CHOQUE
    exterior: T(15, 0.75),
    after: T(17),
    final: T(19),
    endCard: T(19, 2),
    end: T(21),
  };

  const S = {
    intro: [0, ev.snap],
    chase: [ev.snap, ev.nearMiss],
    slow1: [ev.nearMiss, ev.skid],
    escalate: [ev.skid, ev.strike],
    glass: [ev.strike, ev.gather],
    build: [ev.gather, ev.hush],
    hush: [ev.hush, ev.clash],
    clash: [ev.clash, ev.after],
    after: [ev.after, DURATION],
  };

  // ---------------------------------------------------------------- harmonia (Ré menor)
  const { chords, chordAt } = makeChords(clock, {
    Dm: { notes: ['D3', 'F3', 'A3', 'D4'], bass: 'D2' },
    Bb: { notes: ['D3', 'F3', 'Bb3', 'D4'], bass: 'Bb1' },
    Gm: { notes: ['D3', 'G3', 'Bb3', 'D4'], bass: 'G1' },
    A: { notes: ['C#3', 'E3', 'A3', 'C#4'], bass: 'A1' },
    C: { notes: ['C3', 'E3', 'G3', 'C4'], bass: 'C2' },
    F: { notes: ['C3', 'F3', 'A3', 'C4'], bass: 'F1' },
    Dsus: { notes: ['D3', 'G3', 'A3', 'D4'], bass: 'D2' },
  }, [
    [0, 0, 8, 'Dm'], [2, 0, 4, 'Bb'], [3, 0, 4, 'A'],
    [4, 0, 4, 'Dm'], [5, 0, 4, 'Bb'], [6, 0, 4, 'Gm'], [7, 0, 4, 'A'],
    [8, 0, 4, 'Dm'], [9, 0, 4, 'Bb'],
    [10, 0, 4, 'F'], [11, 0, 2, 'C'], [11, 2, 2, 'Dm'],
    [12, 0, 4, 'Bb'], [13, 0, 4, 'Gm'], [14, 0, 4, 'A'],
    [15, 0, 4, 'Dm'], [16, 0, 4, 'Bb'],
    [17, 0, 4, 'Dm'], [18, 0, 4, 'Bb'], [19, 0, 4, 'Gm'], [20, 0, 4, 'Dsus'],
  ]);

  // ---------------------------------------------------------------- a perseguição (vista de cima)
  // Kael percorre o terraço em zigue-zague; cada lâmina crava num oitavo de tempo, a centímetros dele.
  // Coordenadas do terraço: x ∈ [-1, 1] (esquerda → direita), y ∈ [-1, 1] (topo → base).
  const zig = [[-0.92, 0.1], [-0.6, -0.35], [-0.28, 0.32], [0.02, -0.3], [0.32, 0.28], [0.62, -0.18], [0.8, 0.05]];
  const zigT0 = ev.topdown, zigT1 = ev.nearMiss;
  function kaelTop(t) {
    const u = U.clamp((t - zigT0) / (zigT1 - zigT0)) * (zig.length - 1);
    const i = Math.min(zig.length - 2, Math.floor(u));
    const f = u - i;
    const s = f * f * (3 - 2 * f); // pausa nas viradas do zigue-zague
    return [U.lerp(zig[i][0], zig[i + 1][0], s), U.lerp(zig[i][1], zig[i + 1][1], s)];
  }
  const rnd = U.mulberry32(707);
  const blades = [];
  for (let k = 0; k * E8 < zigT1 - zigT0 - 0.05; k++) {
    const t = zigT0 + k * E8;
    const [kx, ky] = kaelTop(t);
    const side = k % 2 ? 1 : -1;
    const near = 0.09 + rnd() * 0.07;
    blades.push({ t, x: kx + (rnd() - 0.5) * 0.12, y: ky + side * near, ang: -0.5 + rnd() * 0.35, big: k % 4 === 0 });
    if (k % 3 === 1) { // lâminas extras em semicolcheias (rajada)
      const t2 = t + E8 / 2;
      const [qx, qy] = kaelTop(t2);
      blades.push({ t: t2, x: qx - 0.1 - rnd() * 0.08, y: qy - side * (0.12 + rnd() * 0.08), ang: -0.4 + rnd() * 0.3, big: false });
    }
  }

  // ---------------------------------------------------------------- os cacos viram notas
  // Na câmera lenta após o golpe, cada faísca dourada que nasce de um caco é uma nota da caixinha de música.
  const GLASS = {
    1: [['A5', 0, 1], ['D6', 1, 1], ['F6', 2, 1], ['E6', 3, 1], ['C6', 4, 1], ['A5', 5, 1], ['G5', 6, 1], ['E5', 7, 1]],
    2: [['F5', 0, 1], ['A5', 1, 1], ['D6', 2, 2], ['C6', 4, 1], ['A5', 5, 1], ['D6', 6, 2]],
  };
  const sparkNotes = [...placeBar(clock, GLASS[1], 10), ...placeBar(clock, GLASS[2], 11)]
    .filter((n) => n.t > ev.strike + 0.05 && n.t < ev.gather - 0.05)
    .map((n, i) => {
      const r = U.mulberry32(900 + i);
      return { ...n, i, x: 0.12 + (i * 0.618 % 1) * 0.76, y: 0.12 + r() * 0.42 + (m('D6') - n.midi) * 0.012 };
    });

  // ---------------------------------------------------------------- a esfera de destroços
  const gatherHits = [];
  for (let k = 0; k < 8; k++) gatherHits.push({ t: ev.gather + k * BEAT, i: k });

  // ---------------------------------------------------------------- tema (metais) e motivo das cordas
  const THEME = {
    a: [['D4', 0, 3], ['F4', 3, 1], ['E4', 4, 2], ['C4', 6, 2]],
    b: [['D4', 0, 2], ['A4', 2, 2], ['G4', 4, 3], ['F4', 7, 1]],
    c: [['E4', 0, 4], ['C#4', 4, 4]],
    end: [['D4', 0, 4], ['A3', 4, 4]],
  };
  const brass = [
    ...placeBar(clock, THEME.a, 8), ...placeBar(clock, THEME.b, 9),
    ...placeBar(clock, THEME.a, 15), ...placeBar(clock, THEME.b, 16),
  ];
  const outroMelody = [...placeBar(clock, THEME.a, 18, 12), ...placeBar(clock, THEME.c, 19, 12), ...placeBar(clock, THEME.end, 20, 12)];

  // ---------------------------------------------------------------- marcadores
  const markers = {
    title: ev.title,
    snap: { t: ev.snap, sync: 'av' },
    burst: { t: ev.burst, sync: 'av' },
    blade1: { t: blades[2].t, sync: 'av' },
    nearMiss: { t: ev.nearMiss, sync: 'av' },
    blocks: { t: ev.blocks, sync: 'av' },
    land: { t: ev.landBlock, sync: 'a' },
    strike: { t: ev.strike, sync: 'av' },
    gather: { t: ev.gather, sync: 'av' },
    throw: { t: ev.throw, sync: 'av' },
    dash: { t: ev.dash, sync: 'av' },
    clash: { t: ev.clash, sync: 'av' },
    exterior: ev.exterior,
    after: { t: ev.after, sync: 'av' },
    final: ev.final,
  };

  const SCORE = {
    FPS, FORMAT, W, H, SAFE, WIDE, STYLE, DURATION, clock, T, BEAT, BAR, E8, S, m,
    chords, chordAt, ev, markers, zig, kaelTop, blades, sparkNotes, gatherHits, brass, outroMelody, THEME,
  };
  if (node) module.exports = SCORE; else globalThis.SCORE = SCORE;
})();
