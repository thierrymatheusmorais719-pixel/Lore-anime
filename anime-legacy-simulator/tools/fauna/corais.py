"""Fundo do mar: corais, esponjas, anêmona, algas (também as gigantes, o capim, a vermelha e a que brilha), pedra, estrela-do-mar e monte de areia.

Uso: python corais.py pasta_saida [foto.png]     Cada peça nasce com a base na origem; cima = +Z, em studs.
"""
import sys
from sculpt import *

def cut(m, f, g, of=None):
    vals = iter(f(np.array(m.P))); m.cut(lambda p, n: float(next(vals)), g, of)
def many(p, items, k): # soma suave de cones (a, b, raio a, raio b)
    d = cone(p, *items[0])
    for it in items[1:]: d = smin(d, cone(p, *it), k)
    return d
def grow(rng, at, way, length, r, depth, flat, spread, shrink, out, tips):
    end = at + way * length; out.append((at, end, r, r * .8))
    if depth == 0: tips.append(end); return
    for _ in range(rng.choice([2, 3]) if depth > 1 else 2):
        w = way + V(rng.uniform(-1, 1), 0 if flat else rng.uniform(-1, 1), rng.uniform(-.1, .5)) * spread; w[2] = max(w[2], .12); w /= np.linalg.norm(w)
        grow(rng, end, w, length * rng.uniform(shrink - .1, shrink + .08), r * .78, depth - 1, flat, spread, shrink, out, tips)
def branch(seed, stems, length, r, depth, spread, shrink, step, target, flat=False):
    rng = np.random.default_rng(seed); segs, tips = [], []
    for i in range(stems):
        a = 2 * math.pi * i / stems + rng.uniform(-.3, .3); w = V(math.cos(a) * .8, 0 if flat else math.sin(a) * .8, 1); w /= np.linalg.norm(w); grow(rng, V(math.cos(a) * .3, 0 if flat else math.sin(a) * .3, -.4), w, length, r, depth, flat, spread, shrink, segs, tips)
    pts = np.array([q for s in segs for q in s[:2]]); lo, hi = pts.min(0) - r * 1.6, pts.max(0) + r * 1.6
    m = sculpt(lambda p: many(p, segs, r * .22) + .05 * r * np.sin(p[:, 2] * 9 / r), lo, hi, step, target); T = np.array(tips)
    cut(m, lambda P: np.linalg.norm(P[:, None] - T[None], axis=2).min(1) - r * 1.35, "tip"); return m

def brain():
    warp = lambda p: np.sin(p[:, 0] * 2.1 + 1.6 * np.sin(p[:, 1] * 1.3)) + np.sin(p[:, 1] * 2.3 + 1.7 * np.sin(p[:, 0] * 1.2 + p[:, 2])) + np.sin(p[:, 2] * 2.2 + p[:, 0])
    m = sculpt(lambda p: ellipsoid(p, (0, 0, .4), (3.4, 3.1, 2.7)) + .16 * np.exp(-(warp(p) / .32) ** 2), (-3.8, -3.6, -1), (3.8, 3.6, 3.6), .16, 520)
    cut(m, lambda P: warp(P) - .3, "_g"); cut(m, lambda P: warp(P) + .3, "base", ("_g",)); m.G = ["groove" if g == "_g" else g for g in m.G]; return m
def tubes():
    rng = np.random.default_rng(4); T = []
    for i in range(6):
        a = i * 1.05; T.append((V(math.cos(a) * .8, math.sin(a) * .8, -.4), V(math.cos(a) * rng.uniform(1.3, 2.1), math.sin(a) * rng.uniform(1.3, 2.1), rng.uniform(2.6, 5.4)), .5, .78))
    def f(p):
        d = many(p, T, .35)
        for a, b, _, r in T: u = (b - a) / np.linalg.norm(b - a); d = smax(d, (b - .15 * u - p) @ u * -1 - r * .3, .12); d = smax(d, -cone(p, b - u * 1.1, b + u * 1.5, r * .45, r * .85), .12)
        return d
    m = sculpt(f, (-3.4, -3.4, -.9), (3.4, 3.4, 6.6), .14, 800)
    for a, b, _, r in T: u = (b - a) / np.linalg.norm(b - a); cut(m, lambda P: cone(P, b - u * 1.1, b + u * 1.5, r * .45 + .06, r * .85 + .06), "hole")
    return m
def table():
    D = [((0, 0, 3.1), 4.2), ((1.9, 1.2, 1.9), 2.5), ((-2, -.9, 2.2), 2.2)]
    def f(p):
        d = cone(p, (0, 0, -.5), (0, 0, 3), 1.0, .6)
        for c, r in D:
            q = p - V(*c); a = np.arctan2(q[:, 1], q[:, 0]); R = r * (1 + .07 * np.sin(a * 5 + r) + .04 * np.sin(a * 11)); h = np.hypot(q[:, 0], q[:, 1]); d = smin(d, smax(h - R, np.abs(q[:, 2] - .05 * h) - .22, .15), .5)
        return d - .05 * np.sin(p[:, 0] * 5) * np.sin(p[:, 1] * 5) * (p[:, 2] > 1.8)
    m = sculpt(f, (-5, -5, -.9), (5.4, 5, 4.2), .15, 620)
    cut(m, lambda P: np.maximum(np.min([np.abs(np.hypot(P[:, 0] - c[0], P[:, 1] - c[1]) - r) - .3 for c, r in D], 0), 1.5 - P[:, 2]), "tip"); return m
def anemone():
    rng = np.random.default_rng(7); T, tips = [], []
    for i in range(24):
        a = i * 2.4; r = .28 * math.sqrt(i + 1); b = V(math.cos(a) * r, math.sin(a) * r, 1.1); k = .4 + r * .55; mid = b + V(math.cos(a) * k * .7, math.sin(a) * k * .7, rng.uniform(1, 1.5)); e = mid + V(math.cos(a + .5) * k * .5, math.sin(a + .5) * k * .5, rng.uniform(.4, .9)); T += [(b, mid, .2, .16), (mid, e, .16, .13)]; tips.append(e)
    m = sculpt(lambda p: smin(cone(p, (0, 0, -.3), (0, 0, .7), 1.5, 1.7), many(p, T, .06), .2), (-3.6, -3.6, -1.9), (3.6, 3.6, 4), .11, 900)
    for e in tips: m.merge(pill(e, (.42, .42, .42), "tip", 2, (6, 4)))
    return m
def kelp():
    m = Mesh(); rng = np.random.default_rng(2)
    for k in range(6): # fitas onduladas, dos dois lados
        a = k * 1.05; h = rng.uniform(7, 13); c = V(math.cos(a), math.sin(a), 0); s = V(-c[1], c[0], 0); rows = []
        for i in range(12):
            t = i / 11; w = .62 * (math.sin(math.pi * (.12 + .88 * t)) ** .6 if t < 1 else 0) + .02; mid = c * (.4 + 1.3 * t * t + .3 * math.sin(t * 9 + k)) + V(0, 0, -.3 + h * t); rows.append([mid + s * w * j + c * .22 * abs(j) for j in (-1, 0, 1)])
        for side in (1, -1):
            for i in range(11):
                for j in range(2):
                    q = [rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j]]; n = np.cross(q[1] - q[0], q[3] - q[0]); n /= np.linalg.norm(n) or 1
                    ts = [(0, 1, 2), (0, 2, 3)] if side > 0 else [(0, 2, 1), (0, 3, 2)]; m.add(q, [n * side] * 4, ts, "base" if (i + k) % 2 else "tip")
    return m
def ribbon(m, rows, g, both=True): # tira de folha: linhas de 3 pontos, dos dois lados
    for side in (1, -1) if both else (1,):
        for i in range(len(rows) - 1):
            for j in range(2):
                q = [rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j]]; n = np.cross(q[1] - q[0], q[3] - q[0]); n /= np.linalg.norm(n) or 1
                m.add(q, [n * side] * 4, [(0, 1, 2), (0, 2, 3)] if side > 0 else [(0, 2, 1), (0, 3, 2)], g(i, j))
def giant_kelp(): # floresta de algas: caules altos com folhas compridas e bolhas de ar na base de cada folha
    m = Mesh(); rng = np.random.default_rng(12)
    for k in range(4):
        a = k * 1.7; h = rng.uniform(34, 50); lean = rng.uniform(1.5, 4); ph = rng.uniform(0, 6)
        at = lambda t: V(math.cos(a) * (.9 + lean * t * t) + .9 * math.sin(t * 7 + ph), math.sin(a) * (.9 + lean * t * t) + .9 * math.cos(t * 6 + ph), -.4 + h * t)
        for i in range(12): # caule: dois planos cruzados
            for w in (V(.17, 0, 0), V(0, .17, 0)):
                p0, p1 = at(i / 12), at((i + 1) / 12); n = np.cross(w, p1 - p0); n /= np.linalg.norm(n)
                for sd in (1, -1): m.add([p0 - w, p0 + w, p1 + w * .8, p1 - w * .8], [n * sd] * 4, [(0, 1, 2), (0, 2, 3)] if sd > 0 else [(0, 2, 1), (0, 3, 2)], "stem")
        for i in range(17):
            t = .1 + .9 * i / 16; b = at(t); d = i * 2.4 + k; out = V(math.cos(d), math.sin(d), 0); side = V(-out[1], out[0], 0); L = rng.uniform(4.2, 6.4) * (1.1 - .4 * t); rows = []
            for r in range(5):
                u = r / 4; w = .78 * math.sin(math.pi * (.1 + .9 * u)) ** .7 + .02; mid = b + out * L * u * (1 - .25 * u) + V(0, 0, L * (.62 * u - .75 * u * u)) + side * .3 * math.sin(u * 6 + i); rows.append([mid + side * w * j + V(0, 0, .16 * abs(j)) for j in (-1, 0, 1)])
            ribbon(m, rows, lambda i_, j: "tip" if i_ > 1 else "base")
            if i % 3 == 0: m.merge(pill(b + out * .35, (.3, .3, .42), "bulb", 2, (5, 3)))
    return m
def grass(): # capim-marinho: tufo largo de folhas finas
    m = Mesh(); rng = np.random.default_rng(21)
    for k in range(34):
        a, d = k * 2.4, .55 * math.sqrt(k); b = V(math.cos(a) * d, math.sin(a) * d, -.2); f = rng.uniform(0, 6.28); out = V(math.cos(f), math.sin(f), 0); side = V(-out[1], out[0], 0) * .15; h = rng.uniform(2.6, 5.4); bend = rng.uniform(.5, 1.8); rows = []
        for r in range(4):
            u = r / 3; mid = b + out * bend * u * u + V(0, 0, h * u); w = 1 - .85 * u; rows.append([mid - side * w, mid + out * .03, mid + side * w])
        ribbon(m, rows, lambda i, j: "tip" if i > 1 else "base")
    return m
def fern(): # alga vermelha: penas abertas em leque
    m = Mesh(); rng = np.random.default_rng(31)
    for k in range(9):
        a = k * 2.4; out = V(math.cos(a), math.sin(a), 0); side = V(-out[1], out[0], 0); h = rng.uniform(4, 7); sp = rng.uniform(1, 2.6); at = lambda u: out * (.2 + sp * u * u) + V(0, 0, -.2 + h * u * (1 - .12 * u))
        for i in range(1, 11):
            u = i / 10; L = 1.55 * math.sin(math.pi * (.12 + .84 * u)) + .15; b = at(u); up = at(min(1, u + .05)) - at(u - .05); up /= np.linalg.norm(up)
            for sd in (-1, 1):
                tip = b + side * sd * L + up * L * .55; w = up * .2; n = np.cross(side, up); n /= np.linalg.norm(n)
                for f in (1, -1): m.add([b - w, tip, b + w], [n * f] * 3, [(0, 1, 2)] if f * sd > 0 else [(0, 2, 1)], "tip" if i % 2 else "base")
        for i in range(10):
            p0, p1 = at(i / 10), at((i + 1) / 10); w = side * .09; n = np.cross(side, p1 - p0); n /= np.linalg.norm(n)
            for f in (1, -1): m.add([p0 - w, p0 + w, p1 + w, p1 - w], [n * f] * 4, [(0, 1, 2), (0, 2, 3)] if f > 0 else [(0, 2, 1), (0, 3, 2)], "stem")
    return m
LAMPS = [(i * 2.4, 5.2 + 3.1 * math.sin(i * 1.9) + (i % 3) * 1.6, .7 + .34 * i) for i in range(7)]
def lamp_plant(): # planta que brilha: caules curvos; as lâmpadas são outra peça (Glow, em neon)
    segs = []
    for a, h, d in LAMPS:
        o = V(math.cos(a), math.sin(a), 0); segs += [(o * .25 + V(0, 0, -.3), o * d * .5 + V(0, 0, h * .6), .2, .13), (o * d * .5 + V(0, 0, h * .6), o * d + V(0, 0, h), .13, .09)]
    m = sculpt(lambda p: many(p, segs, .1), (-3.6, -3.6, -.7), (3.6, 3.6, 11), .15, 620)
    for i in range(8):
        a = i * .79; out = V(math.cos(a), math.sin(a), 0); side = V(-out[1], out[0], 0); ribbon(m, [[out * (.2 + 2.6 * u) + V(0, 0, 1.5 * math.sin(u * 2.6)) + side * j * (.5 * math.sin(math.pi * (.15 + .85 * u)) + .02) for j in (-1, 0, 1)] for u in (0, .33, .66, 1)], lambda i_, j: "leaf")
    return m
def lamp_glow():
    m = Mesh()
    for a, h, d in LAMPS: o = V(math.cos(a), math.sin(a), 0); m.merge(pill(o * d + V(0, 0, h + .35), (.5, .5, .68), "glow", 2, (8, 6)))
    return m
def rock():
    f = lambda p: smin(ellipsoid(p, (0, 0, .7), (3.2, 2.5, 2.3), (0, 0, 20)), ellipsoid(p, (2, 1, .1), (2, 1.8, 1.5)), .6) + .22 * np.sin(p[:, 0] * 1.9 + p[:, 2]) * np.sin(p[:, 1] * 2.2 + 1) + .1 * np.sin(p[:, 2] * 4 + p[:, 0] * 3)
    m = sculpt(f, (-4, -3.6, -1.4), (4.6, 3.6, 3.8), .2, 420)
    for c, r in (((-1, -1.8, 1.8), 1.1), ((1.6, -.6, 2.4), 1.2), ((-2.4, .8, 1.6), .9), ((2.8, 1.8, 1), 1)): cut(m, lambda P: np.linalg.norm(P - V(*c), axis=1) - r - .18 * np.sin(P[:, 0] * 7) * np.sin(P[:, 1] * 7), "moss" if r > 1 else "tip", ("base",))
    return m
def star():
    def f(p): a = np.arctan2(p[:, 1], p[:, 0]); h = np.hypot(p[:, 0], p[:, 1]); arm = np.cos(((a * 5 / (2 * math.pi) + .5) % 1 - .5) * 2 * math.pi / 5 * 1.0); return smax(h * (1.9 - .0 * arm) - 1.0 - 1.1 * np.maximum(0, np.cos(a * 5)) ** 1.4, np.abs(p[:, 2] - .1) - .34 + .12 * h, .2) * .5
    m = sculpt(f, (-1.6, -1.6, -.5), (1.6, 1.6, .8), .07, 240)
    for i in range(5):
        for r in (.3, .66): a = i * 2 * math.pi / 5; m.merge(pill((math.cos(a) * r, math.sin(a) * r, .41 - .1 * r), (.13, .13, .1), "tip", 2, (6, 4)))
    return m
def dune():
    f = lambda p: ellipsoid(p, (0, 0, -1.2), (17, 11, 3.6)) + .13 * np.sin(p[:, 0] * 1.7 + .8 * np.sin(p[:, 1] * .5)) * (p[:, 2] > -.5) # ondinhas na areia
    return sculpt(f, (-18, -12, -1.6), (18, 12, 3), .45, 700)

def tone(p, n, g): return .8 + .26 * max(0, n[2]) + .08 * noise(p, 1.3) + .02 * min(8, max(0, p[2]))
def flat(p, n, g): return .95 + .07 * max(0, n[2]) + .03 * noise(p, .7)
def pieces():
    pink = branch(3, 4, 2.4, .42, 3, 1.15, .78, .13, 950); purple = branch(8, 6, 1.6, .56, 2, .95, .86, .14, 800); fan = branch(5, 3, 2.3, .27, 4, 1.05, .84, .12, 1000, True)
    return [("GalhoRosa", pink, {"base": (238, 92, 128), "tip": (255, 214, 214)}, tone), ("GalhoAzul", pink, {"base": (62, 120, 224), "tip": (190, 232, 255)}, tone), ("Dedos", purple, {"base": (150, 76, 206), "tip": (236, 190, 255)}, tone),
        ("Leque", fan, {"base": (240, 112, 44), "tip": (255, 196, 92)}, tone), ("Cerebro", brain(), {"base": (150, 196, 84), "groove": (78, 116, 62)}, tone), ("Tubos", tubes(), {"base": (250, 200, 60), "hole": (160, 88, 30)}, tone),
        ("Mesa", table(), {"base": (52, 168, 160), "tip": (186, 246, 226)}, tone), ("Anemona", anemone(), {"base": (242, 126, 150), "tip": (255, 240, 170)}, tone), ("Alga", kelp(), {"base": (58, 138, 66), "tip": (92, 172, 72)}, tone),
        ("AlgaGigante", giant_kelp(), {"base": (54, 104, 44), "tip": (128, 142, 52), "stem": (96, 92, 40), "bulb": (190, 176, 84)}, tone), ("Capim", grass(), {"base": (30, 104, 66), "tip": (104, 190, 98)}, tone),
        ("Samambaia", fern(), {"base": (150, 34, 62), "tip": (214, 74, 92), "stem": (110, 26, 50)}, tone), ("Lampada", lamp_plant(), {"base": (38, 96, 116), "leaf": (28, 118, 122)}, tone), ("Glow", lamp_glow(), {"glow": (92, 246, 226)}, flat),
        ("Pedra", rock(), {"base": (120, 112, 116), "moss": (104, 136, 84), "tip": (196, 110, 140)}, tone), ("Estrela", star(), {"base": (240, 104, 50), "tip": (255, 220, 150)}, tone), ("Duna", dune(), {"base": (226, 204, 150)}, flat)]

if __name__ == "__main__":
    reset(); items = pieces(); export("Corais", items, sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2:
        put = []
        for i, (_, m, c, sh) in enumerate(items):
            M = np.eye(4); M[:3, 3] = ((i % 6) * 9.5 - 23, (i // 6) * -13, 0) if i < len(items) - 1 else (0, 40, 0); put.append((m, c, sh, M))
        photo(put, sys.argv[2], (0, -92, 34), (0, -6, 7), 40, (1500, 800))
