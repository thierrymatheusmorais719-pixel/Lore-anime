"""Boss Enko, a Raposa das Nove Chamas (criatura original do jogo): corpo forte de raposa, pelo laranja em mechas, pontas
escuras, focinho comprido com presas, garras e gomos de cauda (cada cauda é uma fila de gomos com pelo).

Uso: python raposa.py pasta_saida [foto.png]      Frente em -Y, patas em Z = 0.
"""
import sys
from sculpt import *
from bichos import link, mirror, cut

FUR, DARK, CREAM, SKIN, CLAW, TOOTH, NOSE, MOUTH, RED = (232, 104, 26), (52, 22, 24), (255, 178, 92), (90, 34, 34), (34, 26, 32), (250, 238, 210), (24, 16, 20), (120, 26, 34), (255, 40, 30)
C = {"base": FUR, "dark": DARK, "cream": CREAM, "skin": SKIN, "claw": CLAW, "tooth": TOOTH, "nose": NOSE, "mouth": MOUTH, "red": RED}
rng = np.random.default_rng(9)

def tufts(d, p, list_, k=.7): # mechas: cones finos que saem da pele
    for base, tip, w in list_:
        b, t = np.array(base, float), np.array(tip, float); lo, hi = np.minimum(b, t) - w - 1.5, np.maximum(b, t) + w + 1.5
        near = ((p > lo) & (p < hi)).all(1)
        if near.any(): d[near] = smin(d[near], cone(p[near], b, t, w, .07), k)
    return d
def both(list_): return list_ + [((-b[0], b[1], b[2]), (-t[0], t[1], t[2]), w) for b, t, w in list_ if abs(b[0]) > .01 or abs(t[0]) > .01]

def shade(p, n, g): # fios: riscos finos ao longo do pelo, luz por cima e sombra por baixo
    if g in ("tooth", "red", "claw", "nose", "mouth"): return .9 + .15 * max(0, n[2])
    strand = math.sin(p[0] * 5.1 + 2.2 * math.sin(p[1] * .9) + p[2] * 1.7) * .5 + math.sin(p[1] * 1.9 + p[2] * 4.3) * .5
    return (.80 + .26 * max(0, n[2]) - .16 * max(0, -n[2]) + .09 * strand + .08 * noise(p, .5)) * np.array([1, 1 - .05 * strand, 1])

# ---------------------------------------------------------------- tronco (juba no pescoço e no peito, crista nas costas)
MANE = []
for i in range(11): # crista da nuca até a garupa
    y = -10 + i * 2.3; z = 27.2 - .19 * (i ** 1.25); MANE.append(((0, y, z - 1.2), (0, y + 3.6, z + 2.6 - i * .13), 1.25))
for i in range(8): # colar de pelo em volta do pescoço
    a = math.radians(20 + i * 21); MANE += both([((4.6 * math.sin(a), -11.5, 24 + 5.2 * math.cos(a)), (7.8 * math.sin(a), -5.6, 23 + 8 * math.cos(a)), 1.7)])
    MANE += both([((5.4 * math.sin(a + .15), -7.5, 22.6 + 5.6 * math.cos(a + .15)), (8.2 * math.sin(a + .15), -1.6, 21.6 + 7.4 * math.cos(a + .15)), 1.6)])
for i in range(5): # peito
    MANE += both([((1.2 + i * .5, -13.4 + i * .5, 21.5 - i * 1.8), (1.6 + i * .7, -15.4 + i * .8, 16.6 - i * 1.7), 1.35)])
for i in range(6): # flancos e barriga
    MANE += both([((5.2, -3 + i * 2.6, 17.4 + .3 * i), (6.2, 1.4 + i * 2.7, 14.6 + .5 * i), 1.2), ((2.4, -4 + i * 2.6, 13.4 + .5 * i), (2.7, -.6 + i * 2.7, 11 + .8 * i), 1.1)])
for i in range(5): MANE += both([((5.4, 11 + i * .7, 22 - i * 2.4), (7, 15.6 + i * .5, 20 - i * 2.6), 1.35)]) # garupa
def body(p):
    d = ellipsoid(p, (0, -7, 20.5), (6.7, 8.4, 8.2)); d = smin(d, ellipsoid(p, (0, 3, 19.8), (5.1, 9, 6)), 4.5); d = smin(d, ellipsoid(p, (0, 11.5, 20), (6.2, 6.6, 6.8)), 4)
    d = smin(d, cone(p, (0, -10, 24), (0, -14.5, 29.5), 5.4, 3.9), 3.5)
    for s in (-1, 1): d = smin(d, ellipsoid(p, (s * 5, -8, 19.5), (3.1, 4.6, 6.6), (12, 0, 0)), 2); d = smin(d, ellipsoid(p, (s * 4.8, 12, 18.4), (3.2, 5.2, 6.4), (-14, 0, 0)), 2)
    return tufts(d, p, MANE)
# ---------------------------------------------------------------- cabeça
HJ = V(0, -14.5, 30)
CHEEK = both([((4, -15.5, 30 - i * 1.3), (8.6 - i * .75, -10.6 + i * .3, 30.2 - i * 2.5), 1.25) for i in range(5)] + [((1.2 + i, -13, 34.2 - i * .4), (1.8 + i * 1.5, -8.4, 36 - i * .7), 1.05) for i in range(3)])
def skull(p):
    d = ellipsoid(p, (0, -17, 31.6), (4.9, 5, 4.3)); d = smin(d, cone(p, (0, -19.5, 31), (0, -28, 29.2), 2.9, 1.35), 2.2)
    d = smin(d, ellipsoid(p, (0, -23.5, 31.6), (1.3, 5.2, 1.2), (-9, 0, 0)), 1.2)
    for s in (-1, 1):
        d = smin(d, cone(p, (s * 1.3, -22.9, 33.1), (s * 4.5, -18.6, 34.6), .55, .6), 1) # sobrancelha brava
        d = smin(d, ellipsoid(p, (s * 1.5, -25.2, 28.8), (1, 3, 1.1)), .8) # beiço
        d = smax(d, -ellipsoid(p, (s * 3.3, -21.6, 32.6), (1.5, 1.2, .85), (0, s * -24, s * 28)), .4) # órbita
        ear = smax(fin(p, smooth_poly([(-1, -2.1), (3, -1.9), (8.8, .5), (9, .9), (4, 2), (-1, 2.2)], 2), (s * 3.2, -15, 34), (s * .42, .24, 1), (s * 1, -.1, 0), 1.0, 1.6, 0, rim=.25), -ellipsoid(p, (s * 5, -15.9, 38), (1.15, .9, 3.6), (0, s * 22, 0)), .3)
        d = smin(d, ear, 1)
    d = tufts(d, p, CHEEK)
    return smax(d, -(p[:, 2] - 28.1 + .05 * (p[:, 1] + 20)) * np.where(p[:, 1] < -17.5, 1, 0) - np.where(p[:, 1] < -17.5, 0, 9), .25) # reta da boca
def teeth(m, list_):
    for a, b, w in list_:
        for s in (-1, 1):
            r, t = V(s * a[0], a[1], a[2]), V(s * b[0], b[1], b[2]); lo, hi = np.minimum(r, t) - w - .5, np.maximum(r, t) + w + .5
            q = sculpt(lambda p: cone(p, r, t, w, .06), lo, hi, w * .4, 70); q.G = ["tooth"] * len(q.G); m.merge(q)
def build_head():
    m = sculpt(skull, (-11, -31, 23), (11, -6, 45), .34, 8200)
    cut(m, lambda P: np.maximum(np.abs(np.hypot((P[:, 0] - np.sign(P[:, 0]) * 3.1) / 1.0, (P[:, 2] - 32.5) / .62 ) ) - 1.75, P[:, 1] + 18.6), "dark", ("base",)) # máscara em volta dos olhos
    cut(m, lambda P: np.maximum(np.abs(np.abs(P[:, 0]) - 2.1 - .12 * (P[:, 1] + 21) ** 1) - .24, np.maximum(np.maximum(P[:, 2] - 32, P[:, 1] + 19.5), -26 - P[:, 1])), "dark", ("base",)) # lágrimas escuras
    cut(m, lambda P: 39.2 - P[:, 2] + .5 * np.sin(P[:, 0] * 5), "dark", ("base",)) # ponta das orelhas
    cut(m, lambda P: np.maximum(P[:, 2] - 29.7 - .05 * np.sin(P[:, 1] * 6), P[:, 1] + 17), "cream", ("base",))
    nose = sculpt(lambda p: ellipsoid(p, (0, -29, 30.1), (1.15, .9, .8)), (-2, -31, 28.5), (2, -27, 32), .16, 260); nose.G = ["nose"] * len(nose.G); m.merge(nose)
    teeth(m, [((1.15, -27.3, 28.4), (1.35, -27.6, 25.3), .5), ((.45, -28.3, 28.3), (.45, -28.5, 27.1), .25), ((1.7, -24.8, 28.4), (1.8, -24.8, 27), .33), ((1.95, -22.9, 28.4), (2.05, -22.9, 26.9), .36), ((2.2, -21, 28.4), (2.3, -21, 27), .36)])
    glow = Mesh()
    for s in (-1, 1):
        e = pill((0, 0, 0), (2.2, .9, 1.15), "iris", 2, (16, 10)); e.cut(lambda p, n: math.hypot(p[0] / .2, p[2] / .62) - 1 if p[1] < 0 else 1, "pupil"); R = rot(0, s * -24, s * 28); e.P = [R @ q + V(s * 3.15, -21.25, 32.55) for q in e.P]; e.N = [R @ q for q in e.N]; glow.merge(e)
    return m, glow
JJ = V(0, -17.6, 27.9)
def jaw(p):
    d = cone(p, (0, -17.2, 27.2), (0, -26.8, 26.9), 2.3, 1.0); d = smin(d, ellipsoid(p, (0, -19, 27), (3, 3.4, 1.7)), 1)
    d = smax(d, p[:, 2] - 27.7, .25); return tufts(d, p, both([((.7 + i * .6, -21 + i * 1.6, 26), (.9 + i * .8, -19.6 + i * 2, 22.8 + i * .3), .85) for i in range(3)]))
def build_jaw():
    m = sculpt(jaw, (-5, -30, 20), (5, -12, 30), .3, 1700); cut(m, lambda P: 27.45 - P[:, 2], "mouth", ("base",)); cut(m, lambda P: P[:, 1] + 21, "cream", ("base",))
    teeth(m, [((1.05, -26.2, 27.3), (1.2, -26.6, 30), .44), ((1.6, -23.6, 27.3), (1.7, -23.6, 28.8), .32), ((1.9, -21.6, 27.3), (2, -21.6, 28.7), .33)])
    t = sculpt(lambda p: ellipsoid(p, (0, -21.8, 27.7), (1.05, 4, .42)), (-2, -27, 26.5), (2, -17, 29), .25, 200); t.G = ["mouth"] * len(t.G); m.merge(t); return m
# ---------------------------------------------------------------- patas (lado direito; o esquerdo é espelhado)
SF, EF, WF = V(5.4, -8.5, 19.5), V(5.7, -6.2, 10.6), V(5.7, -9, 3.2) # ombro, cotovelo, pulso
SB, EB, WB = V(5.2, 12, 18.6), V(5.8, 8.4, 10.6), V(5.7, 14.6, 5.2) # quadril, joelho, calcanhar
def paw(p, c, long):
    d = ellipsoid(p, (c[0], c[1] - .9, 1.35), (2.25, 2.7 + long, 1.45))
    for i in (-1.5, -.5, .5, 1.5): d = smin(d, ellipsoid(p, (c[0] + i * 1.05, c[1] - 3 - long - .35 * (1 - abs(i) / 1.5), 1), (.72, 1.25, .92)), .3)
    return d
def claws(m, c, long):
    for i in (-1.5, -.5, .5, 1.5):
        a = V(c[0] + i * 1.08, c[1] - 3.9 - long, 1.05); b = a + V(i * .18, -1.95, -.85); q = sculpt(lambda p: cone(p, a, b, .4, .05), np.minimum(a, b) - .8, np.maximum(a, b) + .8, .17, 80); q.G = ["claw"] * len(q.G); m.merge(q)
def fu(p): d = cone(p, SF, EF, 3.6, 2.3); return tufts(d, p, [((6.4, -6 + i * .1, 15 - i * 2), (7, -2.6, 13.4 - i * 2.2), 1.1) for i in range(3)] + [((5, -4.6, 11.4), (5.2, -1.2, 9), 1.1)])
def fl(p):
    d = smin(cone(p, EF, WF, 2.35, 1.65), cone(p, WF, (5.7, -9.6, 1.6), 1.7, 1.9), .8); d = smin(d, paw(p, WF, 0), .7); return tufts(d, p, [((5.9, -5, 9.4 - i * 1.7), (6.1, -2.8 - i * .5, 7.6 - i * 1.7), .85) for i in range(3)])
def bu(p): d = smin(ellipsoid(p, (5.3, 11, 16), (3.5, 5.4, 6.2), (-20, 0, 0)), cone(p, (5.4, 10, 14), EB, 3.6, 2.3), 2); return tufts(d, p, [((6.6, 13.6 - i * 1.3, 16.5 - i * 2.2), (7.2, 17.4 - i * 1.3, 14.6 - i * 2.2), 1.2) for i in range(3)])
def bl(p):
    d = smin(cone(p, EB, WB, 2.2, 1.35), cone(p, WB, (5.7, 12.6, 1.5), 1.45, 1.55), .7); d = smin(d, paw(p, V(5.7, 11.6, 0), .3), .7); return tufts(d, p, [((5.7, 14.8, 6), (5.8, 17.6, 4.6), .8), ((5.8, 11.2, 8.4), (5.9, 14.2, 9.8), .9)])
def leg(f, lo, hi, n, socks, foot=None, long=0):
    m = sculpt(f, lo, hi, .36, n)
    if socks: cut(m, lambda P: P[:, 2] - socks - .7 * np.sin(P[:, 0] * 4) * np.cos(P[:, 1] * 3), "dark", ("base",)); claws(m, foot, long)
    return m
# ---------------------------------------------------------------- cauda: gomos ao longo de +Y (raiz na origem)
SEG = 5
def tail(p, big, seed):
    r = np.random.default_rng(seed); d = cone(p, (0, 0, 0), (0, SEG, 0), 1.9 * big, 2.15 * big); L = []
    for i in range(15): a = i * 2.4 + r.uniform(-.2, .2); y = -.6 + (i % 5) * 1.15; u = V(math.sin(a), 0, math.cos(a)); L.append((u * 1.3 * big + V(0, y, 0), u * (2.55 + r.uniform(-.1, .35)) * big + V(0, y + 3.5, 0), 1.0 * big))
    return tufts(d, p, L, .5)
def tip(p):
    d = cone(p, (0, 0, 0), (0, 5, 0), 2.1, 1.7); d = smin(d, cone(p, (0, 4, 0), (0, 13.5, 0), 1.8, .1), 1); L = []
    for i in range(16): a = i * 2.4; y = .2 + i * .38; u = V(math.sin(a), 0, math.cos(a)); L.append((u * 1.1 + V(0, y, 0), u * (2.5 - i * .09) + V(0, y + 4.4, 0), .95))
    return tufts(d, p, L, .5)

def main():
    reset(); P = []
    m = sculpt(body, (-11, -20, 7), (11, 22, 34), .45, 9500); cut(m, lambda q: np.maximum(np.abs(q[:, 0]) - 3.4 - .5 * np.sin(q[:, 2] * 2.2), np.minimum(np.maximum(q[:, 1] + 10.6, q[:, 2] - 25), q[:, 2] - 14.2)), "cream", ("base",))
    cut(m, lambda q: np.maximum(np.abs(q[:, 0]) - .9 - .3 * np.sin(q[:, 1] * 2.6), 27 - .17 * np.maximum(0, q[:, 1] + 10) ** 1.1 - q[:, 2]), "dark", ("base",)); P.append(link("Body", m, C, shade, V(0, 0, 19), None))
    h, glow = build_head(); P.append(link("Head", h, C, shade, HJ, "Body")); P.append(link("Glow", glow, C, shade, HJ, "Head")); P.append(link("Jaw", build_jaw(), C, shade, JJ, "Head"))
    for name, f, lo, hi, n, at, up, socks, foot, long in (("FrontU", fu, (0, -14, 5), (11, 0, 25), 1500, SF, "Body", 0, None, 0), ("FrontD", fl, (1.5, -16, -.5), (10, 0, 14), 2300, EF, "FrontU", 6.2, WF, 0),
            ("BackU", bu, (0, 2, 5), (11, 21, 25), 1700, SB, "Body", 0, None, 0), ("BackD", bl, (1.5, 4, -.5), (10, 20, 14), 2300, EB, "BackU", 6.4, V(5.7, 11.6, 0), .3)):
        r = leg(f, lo, hi, n, socks, foot, long); l = mirror(r)
        for side, mesh, s in (("L", r, 1), ("R", l, -1)): P.append(link(name + side, mesh, C, shade, at * V(s, 1, 1), up + side if up != "Body" else up)) # +X do Blender = esquerda do bicho
    for n, big, seed in (("TailA", .8, 1), ("TailB", 1, 2)):
        P.append(link(n, sculpt(lambda p: tail(p, big, seed), (-4.5, -4, -4.5), (4.5, 11, 4.5), .34, 1000), C, shade, V(0, 0, 0), None))
    t = sculpt(tip, (-4, -4, -4), (4, 15, 4), .32, 1300); cut(t, lambda q: 5.2 + .9 * np.sin(np.arctan2(q[:, 0], q[:, 2]) * 5) - q[:, 1], "dark", ("base",)); P.append(link("TailC", t, C, shade, V(0, 0, 0), None))
    from olhos import aplica, fechado; P = aplica("Raposa", P)
    export("Raposa", P, sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2:
        items = []; at = {}
        for name, mesh, c, sh, M in fechado(P, float(os.environ.get("PISCA", 0))):
            if name[:4] != "Tail": items.append((mesh, c, sh, M)); at[name] = len(items) - 1
        T = {p[0]: p for p in P}
        for k in range(9):
            a = (k - 4) / 4; M = np.eye(4); M[:3, :3] = rot(38 - abs(a) * 14, 0, 0) ; Z = np.eye(4); Z[:3, :3] = rot(0, 0, -a * 58); M = Z @ M; M[:3, 3] = (a * 2.6, 15.5, 22)
            for i in range(9):
                J = np.eye(4); J[:3, :3] = rot([0, 8, 8, 6, 2, -6, -12, -14, -10][i], 0, a * -3); M = M @ J; s = [.8, .95, 1.1, 1.2, 1.25, 1.2, 1.12, 1, 1][i]; Q = np.diag([s, 1.15, s, 1]); _, mesh, c, sh, _, _ = T["TailA" if i < 2 else "TailC" if i == 8 else "TailB"]; items.append((mesh, c, sh, M @ Q)); D = np.eye(4); D[1, 3] = SEG * 1.15; M = M @ D
        env = lambda k, d: tuple(float(v) for v in os.environ.get(k, d).split(",")); photo(items, sys.argv[2], env("CAM", "-46,-86,34"), env("OLHA", "0,6,27"), 46, (1300, 900), (at["Glow"],))
if __name__ == "__main__": main()
