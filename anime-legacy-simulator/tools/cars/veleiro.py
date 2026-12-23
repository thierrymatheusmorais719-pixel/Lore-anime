"""Barco do jogo (desenho próprio): casco curvo de madeira, vela cheia de vento e lanterna na popa.

Uso: python veleiro.py pasta_saida [foto.png]     Linha d'água em Z = 0; proa em -Y.
"""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from common import *
from shapes import Mesh, surface, curve, pill, lathe

HALF = curve([(-12.4, .12), (-10.5, 1.5), (-8, 2.9), (-4, 3.95), (1, 4.2), (6, 3.9), (10.6, 3.1)], .6)
RAIL = curve([(-12.4, 4.9), (-10, 3.7), (-6, 2.8), (0, 2.4), (6, 2.75), (10.6, 3.7)], .8)
KEEL = curve([(-12.4, 2.4), (-11.4, .2), (-9.6, -1.1), (-6, -1.8), (2, -2), (8, -1.7), (10.6, -1.1)], .5)
YS = np.linspace(-12.4, 10.6, 34)

def oriented(grid, group, outward):
    """Folha aberta com a normal apontando para onde outward(p) manda."""
    m = surface(grid, group, close=False)
    if sum(np.dot(n, outward(p)) for p, n in zip(m.P, m.N)) < 0:
        m.T = [(a, c, b) for a, b, c in m.T]; m.N = [-n for n in m.N]
    return m

def tube(points, radius, group, seg=8):
    pts = [np.array(p, float) for p in points]; grid = []
    for i, p in enumerate(pts):
        t = pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]; t /= np.linalg.norm(t)
        a = np.cross(t, (0, 0, 1) if abs(t[2]) < .9 else (0, 1, 0)); a /= np.linalg.norm(a); b = np.cross(t, a)
        r = radius(i / (len(pts) - 1)) if callable(radius) else radius
        grid.append([p + r * (math.cos(2 * math.pi * k / seg) * a + math.sin(2 * math.pi * k / seg) * b) for k in range(seg)])
    return surface(grid, group)

def section(y, inset=0., n=45):
    w, top, low = max(.05, HALF(y) - inset), RAIL(y), KEEL(y) + inset
    out = []
    for i in range(n):
        a = -math.pi / 2 + math.pi * i / (n - 1)
        s, c = math.sin(a), max(0, math.cos(a))
        out.append((w * math.copysign(abs(s) ** .62, s), y, top - (top - low) * c ** .8))
    return out

def build():
    m = oriented([section(y) for y in YS], "Wood", lambda p: np.array((p[0], 0, p[2] - 3)))
    m.cut(lambda p, n: abs(p[2] - (RAIL(p[1]) - .75)) - .5, "Paint", ("Wood",))
    m.cut(lambda p, n: abs(p[2] - (RAIL(p[1]) - 1.42)) - .1, "Trim", ("Wood",))
    m.cut(lambda p, n: p[2] - .15, "Trim", ("Wood",)) # fundo escuro, embaixo da linha d'água
    # por dentro: parede e piso
    m.merge(oriented([[p for p in section(y, .28)] for y in YS[2:]], "Wood", lambda p: np.array((-p[0], 0, 3 - p[2]))))
    deck = []
    for y in YS[3:]:
        w = max(.1, HALF(y) - .55)
        deck.append([(w * k, y, .95 + .02 * math.cos(k * 20)) for k in np.linspace(-1, 1, 12)])
    m.merge(oriented(deck, "Wood", lambda p: np.array((0, 0, 1))))
    for k in range(-3, 4): # frisos das tábuas do piso
        m.merge(tube([(k * 1.0 * min(1, HALF(y) / 4), y, .97) for y in YS[5:-1:4]], .045, "Trim", 4))
    # popa fechada
    back = section(10.6)
    P = [np.array(p) for p in back]; mid = np.array((0, 10.6, 1.4))
    for sign in (1, -1):
        T = [(len(P), i, i + 1) for i in range(len(P) - 1)]
        q = P + [mid]; nrm = np.array((0, sign, 0))
        a, b, c = T[len(T) // 2]
        if np.dot(np.cross(q[b] - q[a], q[c] - q[a]), nrm) < 0: T = [(a, c, b) for a, b, c in T]
        m.add([p + np.array((0, .02 * sign, 0)) for p in q], [nrm] * len(q), T, "Paint" if sign > 0 else "Wood")
    # borda, quilha e proa em voluta
    for s in (-1, 1):
        m.merge(tube([(s * (HALF(y) + .02), y, RAIL(y) + .06) for y in YS], .24, "Trim", 8))
    m.merge(tube([(x, 10.6, RAIL(10.6) + .06) for x in np.linspace(-3.1, 3.1, 8)], .24, "Trim", 8))
    m.merge(tube([(0, y, KEEL(y) - .08) for y in YS], .26, "Trim", 8))
    m.merge(tube([(0, -12.3 - 1.5 * math.sin(a) * (1 - a / 9), 5 + 1.6 * (1 - math.cos(a)) * (1 - a / 14)) for a in np.linspace(-.5, 5, 22)], lambda t: .42 - .2 * t, "Trim", 8))
    m.merge(pill(np.array((0, -12.5, 6.4)), (.8, .8, .8), "Metal", 2, (12, 8)))
    # bancos e timão
    for y, w in ((3.4, 6.6), (-6, 5.4), (8, 5)):
        m.merge(pill(np.array((0, y, 1.75)), (w, 1.7, .32), "Accent", 8, (16, 7)))
        for s in (-1, 1): m.merge(pill(np.array((s * w * .32, y, 1.3)), (.4, 1.2, .8), "Trim", 8, (8, 5)))
    m.merge(tube([(0, 6.3, .9), (0, 6.3, 3.1)], .2, "Trim"))
    ring = [(1.0 * math.cos(a), 6.1, 3.3 + 1.0 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 25)]
    m.merge(tube(ring, .1, "Trim", 6))
    for i in range(4):
        a = i * math.pi / 4; c, s = math.cos(a) * 1.35, math.sin(a) * 1.35
        m.merge(tube([(-c, 6.1, 3.3 - s), (c, 6.1, 3.3 + s)], .07, "Wood", 6))
    # mastro, vergas, vela cheia e cordas
    m.merge(tube([(0, -1.4, z) for z in np.linspace(.5, 21, 9)], lambda t: .36 - .16 * t, "Trim", 10))
    m.merge(tube([(x, -1.7 - .012 * x * x, 18.2) for x in np.linspace(-6.4, 6.4, 9)], .2, "Trim", 8))
    m.merge(tube([(x, -1.7 - .012 * x * x, 6.3) for x in np.linspace(-5.4, 5.4, 9)], .17, "Trim", 8))
    def sail(off):
        g = []
        for v in np.linspace(0, 1, 44):
            z = 18.1 - 11.7 * v; w = 6.1 - .9 * v - .55 * math.sin(math.pi * v)
            g.append([(w * u, -1.9 - .012 * (w * u) ** 2 - 2.5 * math.sin(math.pi * v) ** .8 * (1 - abs(u) ** 2.4) + off, z) for u in np.linspace(-1, 1, 31)])
        return g
    for sign, off in ((-1, -.05), (1, .05)):
        s = oriented(sail(off), "Sail", lambda p, k=sign: np.array((0, k, 0)))
        s.cut(lambda p, n: math.hypot(p[0], p[2] - 12.3) - 2.5, "Accent", ("Sail",)) # sol
        s.cut(lambda p, n: abs(p[2] - (8.6 + .35 * math.sin(p[0] * 1.3))) - .42, "Accent", ("Sail",)) # onda
        m.merge(s)
    for s in (-1, 1):
        m.merge(tube([(0, -1.4, 20), (s * 3.9, 2.5, 2.7)], .05, "Trim", 4))
        m.merge(tube([(s * 6.2, -2.1, 18.2), (s * 3.6, 7.5, 3)], .05, "Trim", 4))
    m.merge(tube([(0, -1.4, 20.4), (0, -12.2, 5.4)], .05, "Trim", 4))
    flag = lambda o: [[(o, -1.3 + 3.6 * t, 21.2 - .5 * t + .25 * math.sin(t * 6) + (k - .5) * 1.5 * (1 - .8 * t)) for k in (0, 1)] for t in np.linspace(0, 1, 9)]
    for k in (-1, 1): m.merge(oriented(flag(.03 * k), "Accent", lambda p, s=k: np.array((s, 0, 0))))
    # lanterna da popa
    m.merge(tube([(0, 10.4, 3.7), (0, 10.7, 6.2)], .12, "Metal"))
    m.merge(pill(np.array((0, 10.7, 6.8)), (.95, .95, 1.2), "HeadLight", 3, (12, 8)))
    for z in (6.15, 7.5): m.merge(pill(np.array((0, 10.7, z)), (1.25, 1.25, .28), "Metal", 4, (12, 5)))
    return m

def main():
    reset()
    objs = build().objects()
    for k, n in {"Wood": 4200, "Trim": 3400, "Sail": 2600, "Accent": 2200, "Paint": 1500}.items():
        simplify(objs[k], n)
    export("Veleiro", objs, sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2:
        photo({k: [v] for k, v in objs.items()}, sys.argv[2], (-24, -27, 15), (0, 0, 7.5), (.5, .04, .03), 38)

if __name__ == "__main__":
    main()
