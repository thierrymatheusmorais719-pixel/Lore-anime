"""As peças 3D do Modo Rikudou para o corpo R6: a calça folgada (uma perna de cada lado e o cós), a sandália aberta e a pele acesa (rosto, mãos e pés).
Medidas em studs, no espaço de cada membro (perna e braço: 1 x 2 x 1; frente = -Z). Uso: python tools/fauna/rikudou.py [malhas.json]"""
import math, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sculpt import export
HERE = os.path.dirname(os.path.abspath(__file__))
FOLDER = os.path.join(HERE, "..", "..", "src", "ReplicatedStorage", "Modules", "SeaMeshes")
CREAM, SUN, EMBER, INK = [np.array(c, float) for c in ((255, 248, 178), (255, 206, 78), (255, 138, 34), (24, 22, 28))]
SKIN, WARM = np.array((255, 222, 108), float), np.array((255, 160, 44), float)
mix = lambda a, b, k: a + (b - a) * np.clip(k, 0, 1)
step = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))

class Mesh:
    def __init__(s): s.P, s.C, s.T = [], [], []
    def add(s, p, c): s.P.append(np.array(p, float)); s.C.append(np.array(c, float)); return len(s.P) - 1
    def grid(s, rows, close=True, cap=(False, False)):  # rows: linhas de (ponto, cor), de baixo para cima; a volta corre no sentido que deixa a face para fora
        ids = [[s.add(*v) for v in row] for row in rows]; n = len(ids[0])
        for a, b in zip(ids, ids[1:]):
            for i in range(n if close else n - 1):
                j = (i + 1) % n; s.T += [(a[i], a[j], b[i]), (a[j], b[j], b[i])]
        for end, row, flip in ((cap[0], ids[0], False), (cap[1], ids[-1], True)):
            if end:
                m = s.add(np.mean([s.P[i] for i in row], 0), np.mean([s.C[i] for i in row], 0))
                s.T += [((m, row[i], row[(i + 1) % n]) if flip else (m, row[(i + 1) % n], row[i])) for i in range(n)]
        return s
    def join(s, o):
        k = len(s.P); s.P += o.P; s.C += o.C; s.T += [tuple(i + k for i in t) for t in o.T]; return s
    def mirror(s):
        o = Mesh(); o.P = [p * (-1, 1, 1) for p in s.P]; o.C = list(s.C); o.T = [(a, c, b) for a, b, c in s.T]; return o
    def done(s):  # vira o formato do sculpt.export, com a normal macia
        P, T = np.array(s.P), np.array(s.T); a, b, c = P[T[:, 0]], P[T[:, 1]], P[T[:, 2]]
        T = T[np.linalg.norm(np.cross(b - a, c - a), axis=1) > 1e-9]; a, b, c = P[T[:, 0]], P[T[:, 1]], P[T[:, 2]]
        N = np.zeros_like(P); f = np.cross(b - a, c - a)
        for k in range(3): np.add.at(N, T[:, k], f)
        N /= np.maximum(1e-9, np.linalg.norm(N, axis=1))[:, None]
        assert np.einsum('ij,ij->i', a, np.cross(b, c)).sum() > 0, "malha do avesso"  # volume positivo = faces para fora
        m = type("M", (), {})(); m.P = P[:, [0, 2, 1]] * (-1, 1, 1); m.N = N[:, [0, 2, 1]] * (-1, 1, 1); m.T = T; m.G = range(len(T)); m.C = np.array(s.C)
        return m

def squ(x, e): return math.copysign(abs(x) ** e, x)
def around(n, e, rx, rz, y, cx=0., cz=0.):  # volta de cantos redondos; o ângulo 0 é o lado de fora (+X) e 90 graus é a frente (-Z)
    return [(np.array((cx + rx * squ(math.cos(a), e), y, cz - rz * squ(math.sin(a), e))), a) for a in (i / n * math.tau for i in range(n))]

ROUND, BOX = 48, .2  # BOX: canto quase reto, para a quina da perna e do braço do R6 não atravessar a peça
def leg():
    """Perna direita: o lado de fora é +X."""
    m = Mesh(); rows = []
    ys = np.linspace(-.66, 1.0, 46)
    for y in ys:
        t = (y + .66) / 1.66
        r = np.interp(t, [0, .035, .10, .22, .45, .62, .8, 1], [.545, .625, .672, .662, .615, .595, .575, .562])  # estufa perto do tornozelo e afina até o cós
        row = []
        for p, a in around(ROUND, BOX, 1, 1, y):
            # dobras: sulcos em diagonal que saem do joelho e do tornozelo; mais fundos embaixo
            u = a + .55 * math.sin(a * 2 + 1)
            crease = 0.
            for k, (at, lean, wide, deep) in enumerate(((.86, .16, .050, .35), (.66, -.20, .055, .8), (.47, .22, .060, 1.), (.30, -.17, .055, 1.), (.17, .10, .045, .9))):
                line = at + lean * math.sin(u + k * 1.7) + .03 * math.sin(3 * a + k)
                crease = max(crease, deep * math.exp(-((t - line) / wide) ** 2) * (.35 + .65 * step(-.5, .7, math.sin(a * 1.5 + k * 2.1))))
            soft = .012 * math.sin(5 * a + 9 * t) * (1 - t)
            q = r - .034 * crease * min(1, t * 9) + soft
            # tinta: creme; laranja no fundo das dobras, nos lados de trás e em chamas subindo da barra
            flame = .13 + .075 * abs(math.sin(a * 4 + .6)) ** .6 + .05 * math.sin(a * 7)
            back = step(.1, .95, -math.sin(a)) * .35
            c = mix(CREAM, SUN, 1.15 * step(.38, .8, crease) + back)
            c = mix(c, SUN, 1 - step(flame * .9, flame * 1.45, t)); c = mix(c, EMBER, 1 - step(flame * .45, flame * .8, t))
            c = mix(c, EMBER, .8 * step(.93, 1., t))
            c = c * (1 - .12 * step(.3, 1, crease))
            row.append((np.array((p[0] * q, y, p[2] * q)), c))
        rows.append(row)
    m.grid(rows, cap=(True, True))
    girth = lambda y: np.interp((y + .66) / 1.66, [.45, .62, .8], [.615, .595, .575]) + .008
    # faixa preta em volta da coxa, um pouco saltada, com o anel do lado de fora
    lift = [(.27, .0), (.275, .022), (.30, .030), (.40, .030), (.425, .022), (.43, .0)]
    m.grid([[(p, INK) for p, _ in around(ROUND, BOX, girth(y) + d, girth(y) + d, y)] for y, d in lift])
    def disc(r0, r1, x0, x1, col, n=28):  # aro deitado no lado de fora da perna
        prof = [(r0, x0), (r0, x1), (r1, x1), (r1, x0)] if r0 > 0 else [(1e-4, x1), (r1, x1), (r1 + .012, x0)]
        return [[(np.array((x, .35 + r * math.cos(b), -r * math.sin(b))), col) for b in (i / n * math.tau for i in range(n))] for r, x in prof]
    for r0, r1, x1, col in ((0, .215, .645, INK), (.105, .165, .660, CREAM)):
        g = Mesh().grid(disc(r0, r1, .60, x1, col))
        # vira as faces para fora se precisar
        a, b, c = (np.array([g.P[t[k]] for t in g.T]) for k in range(3)); f = np.cross(b - a, c - a); top = np.abs(a[:, 0] - x1) + np.abs(b[:, 0] - x1) + np.abs(c[:, 0] - x1) < 1e-6
        if f[top][:, 0].sum() < 0: g.T = [(x, z, y) for x, y, z in g.T]
        m.join(g)
    # ataduras pretas no tornozelo
    m.grid([[(p, INK * (1.0 + .5 * (k % 2))) for p, _ in around(ROUND, BOX, .545 + .014 * (k % 2), .545 + .014 * (k % 2), y)] for k, y in enumerate(np.linspace(-.80, -.60, 9))])
    # sandália: sola, e o couro que cobre o calcanhar e os lados e abre na frente
    m.grid([[(p, INK) for p, _ in around(ROUND, BOX, rx, rz, y, 0, -.02)] for y, rx, rz in ((-1.02, .555, .595), (-.94, .565, .605), (-.915, .55, .59))], cap=(True, True))
    rows = []
    for k in np.linspace(0, 1, 7):
        row = []
        for p, a in around(ROUND, BOX, .553 + .008 * math.sin(k * math.pi), .553 + .008 * math.sin(k * math.pi), 0):
            front = step(.71, .79, math.sin(a)); top = -.76 - .16 * front
            row.append((np.array((p[0], -.92 + (top + .92) * k, p[2])), INK * 1.25))
        rows.append(row)
    m.grid(rows)
    return m

def blob(c, r, col, n=14, k=9):
    m = Mesh(); rows = []
    for j in range(k):
        v = -math.pi / 2 + math.pi * (j + .02) / (k - 1 + .04)
        rows.append([(np.array((c[0] + r[0] * math.cos(v) * math.cos(a), c[1] + r[1] * math.sin(v), c[2] - r[2] * math.cos(v) * math.sin(a))), col(math.sin(v))) for a in (i / n * math.tau for i in range(n))])
    return m.grid(rows, cap=(True, True))
def lit(k): return mix(WARM, SKIN, .55 + .6 * k)
def foot():
    m = Mesh()
    m.grid([[(p, lit((y + .9) * 5)) for p, _ in around(48, BOX * .8, .535, .535, y)] for y in np.linspace(-.93, -.76, 5)], cap=(True, True))
    for i, (x, w) in enumerate(((-.36, .125), (-.155, .098), (.035, .094), (.21, .09), (.37, .085))):  # dedão para dentro
        m.join(blob((x, -.865, -.515 + .035 * i ** 1.1), (w, .075, .115), lit))
    return m
def hand():
    """A ponta do braço: a mão acesa."""
    m = Mesh(); rows = []
    for y, r in ((-1.03, .44), (-1.028, .49), (-1.015, .522), (-.96, .532), (-.9, .533), (-.82, .533), (-.74, .533), (-.66, .531), (-.60, .526)):
        row = []
        for p, a in around(64, BOX * .7, r, r, y):
            row.append((np.array((p[0], y, p[2])), lit(.55 + (y + .8) * 1.6)))
        rows.append(row)
    return m.grid(rows, cap=(True, True))
def head():
    """A cabeça clássica (cilindro de 1,2 de lado a lado e 1,2 de altura, cantos redondos), um fio maior."""
    m = Mesh(); prof = []
    R, H, B = .604, .604, .17
    for a in np.linspace(0, math.pi / 2, 7): prof.append((R - B + B * math.sin(a), -H + B - B * math.cos(a)))
    prof += [(R, y) for y in np.linspace(-.38, .38, 9)]
    for a in np.linspace(0, math.pi / 2, 7): prof.append((R - B + B * math.cos(a), H - B + B * math.sin(a)))
    rows = []
    for r, y in prof:
        row = []
        for a in (i / 64 * math.tau for i in range(64)):
            face = step(-.2, .9, math.sin(a))
            row.append((np.array((r * math.cos(a), y, -r * math.sin(a))), mix(WARM, SKIN, .45 + .55 * face + .35 * y)))
        rows.append(row)
    return m.grid(rows, cap=(True, True))
def waist():
    """O cós: fecha a calça na barra do tronco (2 x 2 x 1), com a faixa preta amarrada."""
    m = Mesh(); W = 88
    m.grid([[(p, mix(CREAM, SUN, .5 + .5 * math.sin(a * 5))) for p, a in around(W, .12, 1.0 + d, .5 + d, y)] for y, d in ((-1.02, .02), (-1.0, .036), (-.92, .038), (-.90, .024))], cap=(True, False))
    m.grid([[(p, INK) for p, _ in around(W, .12, 1.0 + d, .5 + d, y)] for y, d in ((-.93, .02), (-.925, .046), (-.90, .052), (-.76, .052), (-.735, .046), (-.73, .02))])
    return m

pieces = []
r = leg(); f = foot(); h = hand()
for name, mesh in (("CalcaD", r), ("CalcaE", r.mirror()), ("Cintura", waist()), ("PeD", f), ("PeE", f.mirror()), ("Mao", h), ("Cabeca", head())):
    pieces.append((name, mesh.done()))
if __name__ == "__main__":
    # a cor é de cada ponto: guarda qual ponto é qual pela posição na lista
    import sculpt
    def pack(m, paint, shade):
        return [((-p[0], p[2], p[1]), (-n[0], n[2], n[1]), np.clip(c, 0, 255)) for p, n, c in zip(m.P, m.N, m.C)], [list(map(int, t)) for t in m.T]
    sculpt.pack = pack
    export("Rikudou", [(name, m, None, None) for name, m in pieces], FOLDER, "Calça, sandália e pele acesa do Modo Rikudou (R6).")
    if len(sys.argv) > 1:
        import json
        json.dump({n: {"P": (m.P[:, [0, 2, 1]] * (-1, 1, 1)).tolist(), "C": m.C.tolist(), "T": np.array(m.T).tolist()} for n, m in pieces}, open(sys.argv[1], "w"))
