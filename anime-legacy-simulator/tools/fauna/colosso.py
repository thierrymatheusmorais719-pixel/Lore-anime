"""Colosso Índigo: guerreiro gigante de energia com armadura, elmo de chifres, asas de lâminas e espada. Desenho original.

Uso: python colosso.py pasta_saida [foto.png]
Em pé, braços soltos, frente = -Y, pés no chão, 10 unidades até o elmo (o jogo aumenta). O peito é aberto: é ali que o dono flutua.
"""
import sys
from sculpt import *

def box(p, c, half, r, turn=None):
    q = p - np.array(c, float)
    if turn is not None: q = q @ rot(*turn)
    q = np.abs(q) - (np.array(half, float) - r); return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(1), 0) - r
def chain(p, pts, k=.03):
    d = None
    for (a, ra), (b, rb) in zip(pts, pts[1:]):
        c = cone(p, a, b, ra, rb); d = c if d is None else smin(d, c, k)
    return d
def curve(pts, n=9): # curva lisa por pontos com raio
    q = spline([(*a, r) for a, r in pts], n); return [(tuple(v[:3]), float(v[3])) for v in q]
def gem(p, c, r): # losango de pontas curvas (abertura do peito)
    q = np.abs(p - np.array(c, float)) / np.array(r, float); return ((q[:, 0] ** 1.25 + q[:, 2] ** 1.25) ** .8 - 1) * min(r[0], r[2]) * .8
def saw(z, step): return 1 - np.mod(z, step) / step # 1 na barra de baixo de cada placa, 0 em cima: escama de armadura
def union(*d): return np.minimum.reduce(d)
def side(p): q = p.copy(); q[:, 0] = np.abs(q[:, 0]); return q # espelha: esculpe um lado só

CORE = V(0, -.62, 7.02)
def torso(p):
    q = side(p); z = p[:, 2]
    d = smin(box(p, (0, .04, 7.05), (1.08, .74, .95), .5), cone(p, (0, 0, 5.05), (0, 0, 6.2), .74, .8), .3)
    d = smin(d, ellipsoid(q, (.62, -.42, 7.35), (.62, .5, .55)), .16) # peitoral
    d = smin(d, cone(q, (.2, .1, 8.15), (1.15, .1, 7.85), .34, .3), .2) # trapézio
    d = smin(d, cone(p, (0, .08, 7.9), (0, .05, 8.55), .4, .33), .12)
    d = d - .055 * saw(z - 4.95, .34) * (z < 6.45) # barriga em lamelas
    d = smax(d, -smax(gem(p, CORE, (.66, 1, .98)), box(p, (0, -.75, 7.02), (2, .85, 2), .1), .1), .06) # peito aberto
    rim = np.abs(gem(p, CORE, (.76, 1, 1.12))) # aro da abertura
    front = ellipsoid(p, (0, .05, 7.05), (1.34, 1.02, 1.5)); d = np.minimum(d, smax(smax(rim - .09, np.abs(front) - .1, .05), p[:, 1] + .3, .05)) # moldura acompanha o peito
    for k in (0, 1): # duas placas de peito, em V
        v = z - 7.55 + k * .42 - (q[:, 0] - .8) * .7; d = np.minimum(d, smax(smax(np.abs(v) - .035, np.abs(front + .06) - .1, .03), np.maximum(.62 - q[:, 0], p[:, 1] + .2), .03))
    for w in ((0, -.1, .5, .16), (.0, .1, .34, .1)): # gola em duas abas
        d = np.minimum(d, smax(np.abs(np.hypot(p[:, 0], p[:, 1] - .06) - (w[2] + (z - 8.05) * .55)) - .06, np.abs(z - 8.15 - w[1]) - .22, .05))
    d = np.minimum(d, smax(np.abs(np.hypot(p[:, 0], p[:, 1] * 1.05) - .86) - .1, np.abs(z - 5.02) - .13, .08)) # cinto
    for s in (0, 1): # laço do cinto, na frente
        d = smin(d, ellipsoid(q, (.3, -1., 5.02), (.32, .13, .2), (0, 24, 0)), .05); d = smin(d, chain(q, [((.08, -1., 4.95), .1), ((.2, -1.1, 4.4), .09), ((.3, -1.08, 3.8), .05)]), .04)
    for a, w, long in ((0, .42, 1.55), (52, .42, 1.75), (106, .44, 1.75), (156, .42, 1.6), (180, .3, 1.7)): # saia de placas
        for sgn in ((1,) if a in (0, 180) else (1, -1)):
            R = rot(0, 0, sgn * a); b = p @ R; h = 4.95 - z # placa no referencial dela, abrindo para baixo
            c = b[:, 1] + .86 + h * .3; plate = smax(np.abs(c) - .07 - .05 * saw(z, .38), np.abs(b[:, 0]) - w - h * .1, .06); d = np.minimum(d, smax(smax(plate, h - long, .06), -h - .05, .05))
    for s in (1,): d = np.minimum(d, box(q, (.45, .74, 7.25), (.2, .22, .5), .12, (14, 0, 0))) # encaixe das asas
    return d

def head(p):
    q = side(p); z = p[:, 2]; y = p[:, 1]
    d = ellipsoid(p, (0, .06, 9.1), (.5, .57, .56)); r = np.hypot(p[:, 0], y - .1); ang = np.arctan2(p[:, 0], -(y - .1))
    d = d - .03 * (np.cos(ang * 14) > .55) * (z > 9.15) # nervuras do elmo
    d = smin(d, smax(ellipsoid(p, (0, -.02, 8.82), (.43, .5, .5)), z - 9.2, .06), .06) # rosto
    d = smax(d, -box(q, (.21, -.52, 8.93), (.155, .16, .055), .03, (0, -20, 0)), .03) # fenda dos olhos
    d = smin(d, cone(q, (.03, -.56, 9.0), (.37, -.42, 9.17), .06, .055), .03) # sobrancelha brava
    d = smin(d, chain(p, [((0, -.5, 9.0), .05), ((0, -.62, 8.76), .075)]), .04)
    d = smin(d, smax(ellipsoid(p, (0, -.1, 8.55), (.38, .52, .3)), z - 8.68, .05), .04) # máscara de guerra
    d = smax(d, -box(p, (0, -.64, 8.555), (.24, .14, .035), .03), .03) # boca
    for x, l in ((.17, .17), (.06, .08)): d = np.minimum(d, cone(q, (x, -.565, 8.6), (x + .01, -.63, 8.6 - l), .035, .006)) # presas
    for k in range(3): d = smin(d, cone(q, (.26, -.46, 8.6 - k * .07), (.42, -.28, 8.7 - k * .08), .022, .012), .02) # riscos da bochecha
    for k in range(4): # proteção da nuca: abas que se sobrepõem
        z0 = 8.98 - k * .2; lap = smax(np.abs(r - (.56 + k * .1 + (z0 - z) * .5)) - .045, np.abs(z - z0 + .08) - .13, .04); d = np.minimum(d, smax(lap, np.cos(ang) - (.55 - k * .05), .05))
    brim = smax(np.abs(z - 9.17 - (r - .5) * -.3) - .045, r - .74, .04); d = np.minimum(d, smax(brim, .42 - r, .05)) # aba
    d = np.minimum(d, chain(q, curve([((.3, -.38, 9.3), .15), ((.78, -.58, 9.42), .14), ((1.22, -.55, 9.85), .11), ((1.3, -.38, 10.45), .07), ((1.05, -.25, 11.05), .01)], 11), .05)) # chifres
    d = np.minimum(d, chain(q, curve([((.12, -.5, 9.32), .06), ((.3, -.68, 9.72), .05), ((.32, -.66, 10.1), .008)], 6), .03)) # chifres menores
    d = np.minimum(d, ellipsoid(p, (0, -.56, 9.33), (.13, .08, .15))) # joia da testa
    for i in range(7): # crina
        x = (i - 3) / 3; s = math.sin(i * 2.1) * .12
        d = smin(d, chain(p, curve([((x * .12, .3, 9.62), .13), ((x * .45, .85, 9.55 + s), .17), ((x * .75, 1.3, 8.8 + s), .15), ((x * .95, 1.4, 7.9 + s), .11), ((x * 1.05, 1.75, 7.0 - s * 2), .012)], 8), .06), .05)
    return d
def eyes(p): q = side(p); return box(q, (.21, -.46, 8.93), (.17, .06, .06), .03, (0, -20, 0))

SH, EL, WR = V(1.42, .05, 7.6), V(1.72, .1, 5.95), V(1.82, 0, 4.5)
def upper(p): # braço de cima e ombreira de placas
    z = p[:, 2]; d = chain(p, [(tuple(SH), .42), ((1.55, .08, 6.9), .4), (tuple(EL), .29)], .1)
    for k in range(4):
        c = (1.5 + k * .1, .05, 7.85 - k * .36); shell = ellipsoid(p, c, (.74 + k * .06, .78 + k * .03, .56), (0, 16, 0)); s = smax(np.abs(shell) - .06, (c[2] - .1) - z, .05); s = smax(s, 1.12 + k * .06 - p[:, 0], .05); d = np.minimum(d, s)
    d = np.minimum(d, chain(p, curve([((1.75, .05, 8.3), .17), ((2.2, .05, 8.65), .11), ((2.45, .1, 9.2), .01)], 6), .04)) # espigão
    return d
def fore(p): # antebraço, manopla e punho fechado (segura a espada no eixo Y)
    z = p[:, 2]; d = chain(p, [(tuple(EL), .29), ((1.78, .06, 5.4), .36), ((1.82, 0, 4.72), .23)], .08); t = (z - 4.8) / 1.0
    guard = smax(np.abs(np.hypot(p[:, 0] - 1.79, p[:, 1] - .03) - (.33 + .1 * t)) - .05 - .04 * saw(z, .27), np.abs(z - 5.3) - .5, .05); d = np.minimum(d, guard)
    d = np.minimum(d, chain(p, [((1.8, .35, 5.75), .13), ((1.85, .7, 6.0), .08), ((1.88, .85, 6.35), .01)], .04)) # espigão do cotovelo
    d = smin(d, box(p, (1.84, 0, 4.47), (.17, .34, .2), .1), .06)
    for i in range(4): # dedos enrolados no cabo
        y = -.27 + i * .18; ring = np.hypot(np.hypot(p[:, 0] - 1.84, p[:, 2] - 4.2) - .185, p[:, 1] - y) - .1; d = smin(d, ring, .025)
    return smin(d, chain(p, [((1.72, -.3, 4.45), .1), ((1.6, -.34, 4.25), .095), ((1.66, -.32, 4.03), .08)], .04), .03)
GRIP = V(1.84, 0, 4.2)

HP, KN = V(.55, 0, 4.75), V(.74, -.1, 2.65)
def thigh(p):
    d = chain(p, [(tuple(HP), .58), ((.68, -.05, 3.7), .58), (tuple(KN), .42)], .1); z = p[:, 2]
    s = smax(ellipsoid(p, (.72, -.12, 3.5), (.66, .68, 1.1)) - .05 * saw(z, .35), p[:, 1] - .12, .06); return np.minimum(d, s)
def shin(p):
    z = p[:, 2]; d = chain(p, [(tuple(KN), .42), ((.78, .04, 1.8), .48), ((.8, .02, .6), .31)], .08)
    d = np.minimum(d, smax(ellipsoid(p, (.79, -.06, 1.55), (.54, .56, 1.2)) - .035 * (np.abs(np.mod(p[:, 0] - .79 + .09, .18) - .09) < .035), p[:, 1] - .1, .05)) # caneleira
    d = np.minimum(d, ellipsoid(p, (.74, -.38, 2.68), (.44, .27, .44))); d = np.minimum(d, chain(p, [((.74, -.5, 2.75), .14), ((.74, -.78, 2.95), .08), ((.74, -.86, 3.25), .01)], .04)) # joelheira
    d = smin(d, box(p, (.82, -.25, .2), (.42, .74, .22), .17), .15)
    for i in range(4): d = smin(d, ellipsoid(p, (.56 + i * .175, -1. + abs(i - 1) * .05, .15), (.1, .18, .15)), .03)
    return d

BONE = [V(.45, .85, 7.3), V(1.5, 1.4, 8.9), V(3.1, 1.75, 10.2), V(4.9, 1.8, 10.35), V(6.3, 1.7, 9.6)]
def wing(p): return chain(p, curve(list(zip(map(tuple, BONE), (.27, .25, .21, .15, .04))), 13), .08) # osso da asa
def feathers(m):
    """Penas em forma de lâmina, em duas fileiras: losango fino com fio claro. Devolve as cores de cada ponto."""
    B = spline(BONE, 101); table = {}
    for row, (count, first, size, back) in enumerate(((13, .1, 1., 0.), (9, .06, .52, -.16))):
        for i in range(count):
            t = first + (1 - first) * i / (count - 1); b = B[int(t * 100)] + V(0, back, 0); long = size * (2.3 + 4.6 * math.sin(math.pi * (.12 + .62 * t))); tilt = math.radians(-12 + 74 * t ** 1.2); wide = .34 * (1 if row == 0 else .85)
            rows = []
            for k in range(9):
                s = k / 8; a = tilt + .34 * (1 - s) * (1 - t * .5) - .1; way = V(math.sin(a), .16 * (1 - t), -math.cos(a)); way /= np.linalg.norm(way)
                c = b.copy() if k == 0 else rows[-1][0] + way * long / 8; u = np.cross(V(0, 1, 0), way); u /= np.linalg.norm(u); w = np.cross(way, u); half = wide * (.45 + 1.3 * s) * (1 - s ** 2.2) ** .8 + .006
                rows.append((c, u * half, w * (.075 * (1 - s) + .006) * (1 if row == 0 else .8), s))
            for sx, sy in ((1, 1), (1, -1), (-1, -1), (-1, 1)): # quatro faces: do fio (claro) até a espinha
                P, N = [], []
                for c, u, w, s in rows:
                    n = np.cross(u * sx - w * sy, rows[-1][0] - rows[0][0]); n *= np.sign(n @ w) * sy or 1; n = n / (np.linalg.norm(n) or 1)
                    for q, bright in ((c + u * sx + w * sy * 1e-3 * (1 + sx * .5), .62 + .38 * s), (c + w * sy + u * sx * 1e-4, .05 + .5 * s)): P.append(q); N.append(n); table[tuple(q)] = (BASE + (EDGE - BASE) * bright) / BASE
                T = []
                for k in range(8):
                    for tri in ((2 * k, 2 * k + 1, 2 * k + 3), (2 * k, 2 * k + 3, 2 * k + 2)):
                        f = np.cross(P[tri[1]] - P[tri[0]], P[tri[2]] - P[tri[0]]); T.append(tri if f @ N[tri[0]] > 0 else (tri[0], tri[2], tri[1]))
                m.add(P, N, T, "base")
    return table

def sword(p): # cabo na origem, lâmina para -Y com leve curva
    t = -p[:, 1]; z = p[:, 2] - .016 * np.maximum(t, 0) ** 2; x = np.abs(p[:, 0]); tip = np.clip((7.3 - t) / 1.1, 0, 1)
    top = .24; low = -.24 + .48 * (1 - tip) ** 1.6; h = np.clip((z - low) / .3, 0, 1)
    d = smax(smax(x - (.012 + .075 * h), np.maximum(z - top, low - z), .015), np.maximum(.42 - t, t - 7.3), .02)
    d = np.minimum(d, smax(np.hypot(p[:, 0], p[:, 2]) - .13 - .02 * np.cos(p[:, 1] * 26), np.abs(p[:, 1] - .3) - .78, .04))
    a = np.arctan2(p[:, 2], p[:, 0]); return np.minimum(d, smax(np.hypot(p[:, 0], p[:, 2]) - .42 - .05 * np.cos(a * 6), np.abs(t - .46) - .05, .04))

# tinta: azul profundo nas dobras, ciano nas bordas das placas
DEEP, BASE, EDGE = np.array((26, 34, 150.)), np.array((62, 104, 246.)), np.array((178, 232, 255.))
PAINT = {"base": tuple(BASE), "edge": tuple(EDGE), "glow": (236, 250, 255)}
def tint(f, k=.09):
    """Clareia as quinas e escurece as frestas: compara a forma um pouco para fora e para dentro da superfície."""
    def prepare(m):
        P, N = np.array(m.P), np.array(m.N); c = f(P + N * k) - k # < 0 = fresta (outra peça por perto)
        e = -f(P - N * k * .8) / (k * .8) # < 1 = quina fina
        table = {}
        for p, a, b in zip(P, c / k, e):
            col = BASE + (DEEP - BASE) * min(1, max(0, -a * 1.6)); col = col + (EDGE - col) * min(1, max(0, (.93 - b) * 1.7)); table[tuple(p)] = col / BASE
        def shade(p, n, g):
            c = table.get(tuple(p)); return (1. if c is None else c) * (.84 + .2 * max(0, n[2]) + .1 * max(0, -n[1])) if g == "base" else 1
        return shade
    return prepare

def mirror(m):
    o = Mesh(); o.P = [p * V(-1, 1, 1) for p in m.P]; o.N = [n * V(-1, 1, 1) for n in m.N]; o.T = [(a, c, b) for a, b, c in m.T]; o.G = list(m.G); return o

PARTS = [ # nome, forma, caixa, passo, triângulos, junta, em que peça está presa
    ("Torso", torso, (-1.95, -1.75, 2.9), (1.95, 1.75, 8.75), .055, 9500, V(0, 0, 4.9), None),
    ("Head", head, (-1.5, -.95, 6.7), (1.5, 1.95, 11.1), .042, 9500, V(0, .05, 8.45), "Torso"),
    ("Upper", upper, (.85, -1, 5.5), (2.75, 1.1, 9.3), .05, 2600, SH, "Torso"),
    ("Fore", fore, (1.2, -.7, 3.75), (2.4, 1.1, 6.5), .042, 2600, EL, "Upper"),
    ("Thigh", thigh, (-.1, -.85, 2.2), (1.45, .7, 5.35), .055, 1500, HP, "Torso"),
    ("Shin", shin, (.2, -1.2, -.1), (1.4, .6, 3.4), .05, 2200, KN, "Thigh"),
    ("Wing", wing, (0, .4, 6.8), (6.6, 2.2, 10.8), .06, 700, V(.45, .75, 7.25), "Torso"),
    ("Sword", sword, (-.55, -7.4, -.55), (.55, 1.2, 1.2), .032, 1500, V(0, 0, 0), None),
]
def main():
    reset(); out = []
    for name, f, lo, hi, step, target, joint, parent in PARTS:
        m = sculpt(f, lo, hi, step, target)
        if name == "Sword": refine(m, lambda P: P[:, 2] - .016 * np.maximum(-P[:, 1], 0) ** 2 + .1 + (P[:, 1] > -.6) * 9, .3); m.cut(lambda p, n: p[2] - .016 * max(-p[1], 0) ** 2 + .1 if p[1] < -.55 else 1, "edge")
        if name in ("Upper", "Fore", "Thigh", "Shin", "Wing"): # x > 0 aqui é a esquerda do guerreiro
            sh = tint(f)(m)
            if name == "Wing":
                old, table = sh, feathers(m); sh = lambda p, n, g, old=old, table=table: table[tuple(p)] if tuple(p) in table else old(p, n, g)
            up = parent if parent == "Torso" else "L" + parent; out.append(("L" + name, m, PAINT, sh, joint, up))
            r = mirror(m); out.append(("R" + name, r, PAINT, lambda p, n, g, sh=sh: sh(p * V(-1, 1, 1), n * V(-1, 1, 1), g), joint * V(-1, 1, 1), up.replace("L", "R", 1) if up[0] == "L" else up))
        else: out.append((name, m, PAINT, tint(f)(m), joint, parent))
    e = sculpt(eyes, (-.5, -.65, 8.7), (.5, -.3, 9.15), .025, 260); e.G = ["glow"] * len(e.G); out.append(("Glow", e, PAINT, None, V(0, .05, 8.45), "Head"))
    export("Colosso", out, sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2:
        put = [(m, c, s, None) for n, m, c, s, *_ in out if n != "Sword"]; sw = next(o for o in out if o[0] == "Sword")
        for s in (1, -1): M = np.eye(4); M[:3, 3] = GRIP * V(s, 1, 1); put.append((sw[1], sw[2], sw[3], M))
        photo(put, sys.argv[2], (7, -21, 8.5), (0, 0, 5.9), 40, (1300, 1100)); photo(put, sys.argv[2].replace(".png", "_perto.png"), (2.6, -7.5, 9.4), (0, 0, 8.2), 42, (1100, 900))
if __name__ == "__main__": main()
