"""Navio pirata do jogo (modelo próprio, inspirado na imagem que o dono do jogo mandou): casco redondo de tábuas com
cintas de ferro, três mastros, velas de linho, cesto de vigia, canhões, escadas de corda e castelo de popa.

Uso: python navio.py pasta_saida [foto.png]     Linha d'água em Z = 0; proa em -Y.
"""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from common import *
from shapes import Mesh, surface, curve, pill
from veleiro import oriented, tube

_WIDE = curve([(-22.5, 6.0), (-16, 6.2), (-13, 6.5), (-5, 7.1), (5, 7.1), (15, 6.5), (22.5, 5.5)], .7)
def HALF(y):
    k = max(0., min(1., (-13.5 - y) / 9.)) # proa redonda, que fecha na roda de proa
    return _WIDE(y) * (1 - k ** 2.3) ** .62
TOP = curve([(-22.5, 7.7), (-15, 7.0), (-10.4, 6.7), (-9, 5.7), (6.4, 5.7), (9.8, 10.2), (22.5, 11.2)], .55)
LOW = curve([(-22.5, 4.4), (-21.6, .8), (-19.6, -1.9), (-15, -3.7), (-6, -4.4), (10, -4.3), (18, -3), (22.5, -.7)], .7)
YS = np.concatenate([-13.5 - 9 * np.sin(np.linspace(math.pi / 2, .28, 16)), np.linspace(-10.2, 22.5, 38)])
FORE, MAIN, AFT = 4.7, 3.2, 9.3 # altura dos três conveses
N = 41

def section(y, inset=0., n=N):
    w, top, low = max(.05, HALF(y) - inset), TOP(y), LOW(y) + inset
    out = []
    for i in range(n):
        a = -math.pi / 2 + math.pi * i / (n - 1)
        s, c = math.sin(a), max(0, math.cos(a))
        z = top - (top - low) * c ** .78
        x = w * math.copysign(abs(s) ** .6, s) * (1 - .1 * max(0, min(1, (z - 3) / 8)) ** 1.5) # em cima fecha um pouco
        out.append((x, y, z))
    return out

def half_at(y, z, inset=0.):
    pts = [p for p in section(y, inset, 121) if p[0] >= 0]
    return float(np.interp(z, [p[2] for p in pts], [p[0] for p in pts]))

def box(center, size, group, turn=(0, 0, 0)):
    """Caixa de quinas vivas."""
    from mathutils import Euler
    rot = np.array(Euler([math.radians(a) for a in turn]).to_matrix()); c = np.array(center, float); h = np.array(size, float) / 2
    m = Mesh()
    for ax in range(3):
        for s in (-1, 1):
            n = np.zeros(3); n[ax] = s; u = np.zeros(3); u[(ax + 1) % 3] = 1; v = np.zeros(3); v[(ax + 2) % 3] = s
            q = [c + rot @ (h * (n + a * u + b * v)) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            m.add(q, [rot @ n] * 4, [(0, 1, 2), (0, 2, 3)], group)
    return m

def turned(profile, center, group, seg=10, axis="z"):
    """Peça torneada: profile = [(altura, raio)]."""
    c = np.array(center, float); g = []
    for h, r in profile:
        ring = []
        for k in range(seg):
            a = 2 * math.pi * k / seg; p = (r * math.cos(a), r * math.sin(a), h)
            ring.append(c + np.array(p if axis == "z" else (p[2], p[0], p[1])))
        g.append(ring)
    return surface(g, group)

def strip(center, normal, width, thick, group):
    """Cinta em relevo que acompanha uma linha de pontos. normal(i) = para fora."""
    pts = [np.array(p, float) for p in center]; m = Mesh(); rows = []
    for i, p in enumerate(pts):
        t = pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]; t /= np.linalg.norm(t) or 1
        n = np.array(normal(i), float); n -= t * np.dot(n, t); n /= np.linalg.norm(n) or 1
        b = np.cross(t, n)
        rows.append((p, n, b))
    faces = [((-1, 1), (1, 1), lambda n, b: n)]
    if thick > .06: faces += [((-1, 0), (-1, 1), lambda n, b: -b), ((1, 1), (1, 0), lambda n, b: b)]
    for (a0, h0), (a1, h1), nf in faces:
        P, Ns, T = [], [], []
        for p, n, b in rows:
            for a, h in ((a0, h0), (a1, h1)):
                P.append(p + b * a * width / 2 + n * (h * thick - (0 if h else .05))); Ns.append(nf(n, b))
        for i in range(len(rows) - 1):
            k = 2 * i; q = (k, k + 1, k + 3, k + 2)
            want = Ns[k]; got = np.cross(P[q[1]] - P[q[0]], P[q[2]] - P[q[0]])
            if np.dot(got, want) < 0: q = q[::-1]
            T += [(q[0], q[1], q[2]), (q[0], q[2], q[3])]
        m.add(P, Ns, T, group)
    return m

def hull_out(p):
    return np.array((p[0], 0, .35 * (p[2] - 4)))

def cloth(corners, group_seams, bulge, rows=18, cols=14, square=False):
    """Vela: corners = 4 cantos (sup. esq., sup. dir., inf. esq., inf. dir.); bulge(u, v) = vetor da barriga."""
    a, b, c, d = [np.array(p, float) for p in corners]; m = Mesh()
    def at(u, v):
        return (a * (1 - u) + b * u) * (1 - v) + (c * (1 - u) + d * u) * v + np.array(bulge(u, v), float)
    grid = [[at(u, v) for u in np.linspace(0, 1, cols)] for v in np.linspace(0, 1, rows)]
    face = surface(grid, "Linen", close=False)
    k = np.mean(face.N, axis=0); k = k / (np.linalg.norm(k) or 1)
    for s in (1, -1):
        side = Mesh(); side.P = [p + k * s * .05 for p in face.P]; side.N = [n * s for n in face.N]
        side.T = face.T if s > 0 else [(x, z, y) for x, y, z in face.T]; side.G = list(face.G); m.merge(side)
        for u in group_seams: # costuras do pano
            pts = [at(u, v) + k * s * .06 for v in np.linspace(.01, .99, 14)]
            m.merge(strip(pts, lambda i, s=s: k * s, .09, .03, "Seam"))
    return m

def cannon(m, x, y, z, side, k=1.0):
    out = np.array((side, 0, 0))
    barrel = [(-2.0, .06), (-1.95, .2), (-1.7, .24), (-1.62, .5), (-1.4, .52), (-.6, .44), (-.55, .5), (-.4, .5), (-.35, .42), (1.0, .33), (1.05, .4), (1.3, .43), (1.32, .26), (.9, .22)]
    b = turned([(h * k, r * k) for h, r in barrel], (0, 0, 0), "Iron", 12, "x")
    tilt = math.radians(4)
    for i, p in enumerate(b.P):
        h, u = p[0], p[2]
        b.P[i] = np.array((x + side * (h * math.cos(tilt) - u * math.sin(tilt)), y + p[1], z + 1.25 * k + h * math.sin(tilt) + u * math.cos(tilt)))
        n = b.N[i]; b.N[i] = np.array((side * n[0], n[1], n[2]))
    if side < 0: b.T = [(a, c, d) for a, d, c in b.T]
    m.merge(b)
    for s in (-1, 1):
        m.merge(box((x - side * .5 * k, y + s * .48 * k, z + .72 * k), (2.3 * k, .24 * k, .62 * k), "Hull"))
        m.merge(box((x + side * .25 * k, y + s * .48 * k, z + 1.15 * k), (.8 * k, .24 * k, .4 * k), "Hull"))
        for f in (-1.25, .3):
            m.merge(turned([(-.13 * k, .02), (-.13 * k, .34 * k), (.13 * k, .34 * k), (.13 * k, .02)], (0, 0, 0), "Timber", 10))
            w = m.P[-42:]
            for i in range(len(m.P) - 42, len(m.P)): # roda deitada -> em pé
                p, n = m.P[i], m.N[i]
                m.P[i] = np.array((x + side * f * k + p[0], y + s * .7 * k + p[2], z + .36 * k + p[1])); m.N[i] = np.array((n[0], n[2], n[1]))
            for i in range(len(m.T) - 80, len(m.T)):
                a, c, d = m.T[i]; m.T[i] = (a, d, c)
    m.merge(box((x - side * .5 * k, y, z + .55 * k), (1.9 * k, .8 * k, .2 * k), "Hull"))

def rail(m, pts, z, height, every=1.15):
    """Balaustrada: corrimão, base e pés torneados."""
    line = [np.array((p[0], p[1], z(p) if callable(z) else z), float) for p in pts]
    up = np.array((0, 0, 1.))
    m.merge(strip([p + up * height for p in line], lambda i: up, .55, .2, "Hull"))
    m.merge(strip([p + up * (height - .02) for p in line], lambda i: -up, .55, .02, "Hull"))
    m.merge(strip([p + up * .02 for p in line], lambda i: up, .5, .22, "Hull"))
    seg = [np.linalg.norm(line[i + 1] - line[i]) for i in range(len(line) - 1)]; total = sum(seg); n = max(1, round(total / every))
    for k in range(n + 1):
        d = total * k / n; i = 0
        while i < len(seg) - 1 and d > seg[i]: d -= seg[i]; i += 1
        p = line[i] + (line[i + 1] - line[i]) * min(1, d / seg[i])
        if k % 5 == 0: m.merge(box(p + up * height * .55, (.42, .42, height * 1.1), "Hull"))
        else: m.merge(turned([(.18, .12), (.34, .17), (height * .4, .19), (height * .62, .1), (height, .13)], p, "Timber", 6))

def shroud(m, mast, foot, y0, y1, zfoot, lines, rungs):
    """Escada de corda de um lado: do alto do mastro até a borda."""
    lo = [np.array((foot(y), y, zfoot(y)), float) for y in np.linspace(y0, y1, lines)]
    hi = np.array(mast, float)
    for p in lo:
        m.merge(tube([p, p * .5 + hi * .5, hi], .075, "Rope", 5))
        m.merge(pill(p + np.array((0, 0, .15)), (.4, .4, .62), "Timber", 2.4, (6, 4)))
    for r in range(1, rungs + 1):
        t = r / (rungs + 1) * .86
        m.merge(tube([lo[0] * (1 - t) + hi * t, lo[-1] * (1 - t) + hi * t], .05, "Rope", 4))

def wrap(m, p, r, h=.5):
    m.merge(turned([(-h / 2, r * .9), (-h / 2, r * 1.14), (h / 2, r * 1.14), (h / 2, r * .9)], p, "Rope", 10))

def build():
    m = Mesh()
    # ---- casco: por fora, por dentro da borda e costuras das tábuas
    m.merge(oriented([section(y) for y in YS], "Hull", hull_out))
    grid = {round(float(y), 3): section(y) for y in YS}
    for i in [2, 4, 6, 8, 10, 12, 14, 16]:
        for s in (0, 1):
            idx = i if s == 0 else N - 1 - i
            m.merge(strip([grid[round(float(y), 3)][idx] for y in YS], lambda k, s=s: ((1 if s else -1), 0, -.12), .1, .035, "Timber"))
    for i in (0, 5, 9): # cintas de ferro deitadas
        for s in (0, 1):
            idx = i if s == 0 else N - 1 - i
            m.merge(strip([np.array(grid[round(float(y), 3)][idx]) - np.array((0, 0, .35 if i == 0 else 0)) for y in YS[1:]], lambda k, s=s: ((1 if s else -1), 0, 0), .55 if i else .7, .14, "Iron" if i else "Timber"))
    for y in (-17.2, -9, -2.5, 4.5, 11, 17.5): # cavernas de ferro em pé
        ring = section(y)
        for s in (0, 1):
            part = ring[:15] if s == 0 else ring[-15:]
            m.merge(strip(part, lambda k, s=s, r=part: ((1 if s else -1) * .8, 0, -.25), .5, .17, "Iron"))
    for y0, y1, deck in ((-21.6, -9.6, FORE), (-9.6, 8.6, MAIN), (8.6, 22.4, AFT)): # parte de dentro da borda
        ys = [y for y in YS if y0 - .5 <= y <= y1 + .5]
        for s in (-1, 1):
            g = [[(s * (half_at(y, z) - .3), y, z) for z in np.linspace(deck - .2, TOP(y), 5)] for y in ys]
            m.merge(oriented(g, "Hull", lambda p, s=s: np.array((-s, 0, 0))))
    for s in (-1, 1): # borda de cima
        line = [(s * (half_at(y, TOP(y)) - .12), y, TOP(y)) for y in YS]
        m.merge(strip(line, lambda i: (0, 0, 1), .85, .26, "Timber"))
    # ---- conveses, com frisos entre as tábuas
    for y0, y1, z in ((-21.4, -9.6, FORE), (-9.6, 9.2, MAIN), (8.8, 22.4, AFT)):
        ys = np.linspace(y0, y1, 14)
        m.merge(oriented([[(u * (half_at(y, z) - .25), y, z) for u in np.linspace(-1, 1, 9)] for y in ys], "Deck", lambda p: np.array((0, 0, 1))))
        for x in np.arange(-6, 6.1, .8):
            pts = [(x, y, z + .01) for y in np.linspace(y0, y1, 30) if abs(x) < half_at(y, z) - .3]
            if len(pts) > 1: m.merge(strip([pts[0], pts[-1]], lambda i: (0, 0, 1), .07, .02, "Timber"))
    # anteparas: degrau do castelo de proa e parede do castelo de popa com porta
    w = half_at(-9.6, FORE) - .2
    m.merge(box((0, -9.6, (FORE + MAIN) / 2), (w * 2, .3, FORE - MAIN), "Hull"))
    w = half_at(8.8, 8) - .1
    m.merge(box((0, 8.9, (AFT + MAIN) / 2), (w * 2, .3, AFT - MAIN), "Hull"))
    for x in np.arange(-5.6, 5.7, 1.4):
        m.merge(box((x, 8.72, (AFT + MAIN) / 2), (.12, .08, AFT - MAIN), "Timber"))
    m.merge(box((0, 8.7, AFT - .25), (w * 2, .4, .5), "Timber"))
    m.merge(box((.6, 8.66, MAIN + 2.6), (3.6, .3, 5.2), "Timber")); m.merge(box((.6, 8.52, MAIN + 2.45), (2.9, .25, 4.7), "Hull"))
    for x in (-.15, .6, 1.35): m.merge(box((x, 8.38, MAIN + 2.45), (.08, .06, 4.7), "Timber"))
    for z in (1.2, 3.9): m.merge(box((.6, 8.36, MAIN + z), (2.9, .08, .3), "Iron"))
    m.merge(pill(np.array((1.7, 8.3, MAIN + 2.4)), (.3, .3, .3), "Iron", 2, (8, 5)))
    # escada para o castelo de popa (lado esquerdo do navio) e degrau da proa
    for i in range(7):
        h = (AFT - MAIN) * (i + 1) / 7
        m.merge(box((-4.6, 3.3 + i * .82, MAIN + h - .13), (2.7, .95, .26), "Deck")); m.merge(box((-4.6, 3.75 + i * .82, MAIN + h - .5), (2.6, .1, .8), "Timber"))
    for x in (-3.2, -6.0):
        m.merge(strip([(x, 2.7, MAIN + .3), (x, 8.9, AFT + .2)], lambda i: (1 if x > -4.6 else -1, 0, 0), .7, .16, "Hull"))
        m.merge(strip([(x, 2.7, MAIN + .3), (x, 8.9, AFT + .2)], lambda i: (-1 if x > -4.6 else 1, 0, 0), .7, .16, "Hull"))
    m.merge(tube([(-3.2, 2.8, MAIN + 2.7), (-3.2, 8.7, AFT + 2.4)], .16, "Timber", 6))
    m.merge(box((-3.2, 2.8, MAIN + 1.4), (.3, .3, 2.9), "Timber"))
    m.merge(box((3.6, -9.1, MAIN + .4), (2.6, .9, .8), "Deck"))
    # ---- popa fechada, com janelas acesas e leme
    back = section(22.5); mid = np.array((0, 22.5, 5.))
    for sign, name in ((1, "Hull"), (-1, "Hull")):
        P = [np.array(p) + np.array((0, .03 * sign, 0)) for p in back] + [mid]; nrm = np.array((0, sign, 0))
        T = [(len(P) - 1, i, i + 1) for i in range(len(P) - 2)] + [(len(P) - 1, len(P) - 2, 0)]
        a, b, c = T[len(T) // 2]
        if np.dot(np.cross(P[b] - P[a], P[c] - P[a]), nrm) < 0: T = [(a, c, b) for a, b, c in T]
        m.add(P, [nrm] * len(P), T, name)
    for z in (10.6, 5.4, 2.2): m.merge(box((0, 22.6, z), (half_at(22.4, z) * 2, .3, .5), "Timber" if z > 9 else "Iron"))
    for x in (-3, 0, 3):
        m.merge(box((x, 22.62, 7.8), (2.2, .3, 2.7), "Timber")); m.merge(box((x, 22.74, 7.8), (1.7, .2, 2.2), "HeadLight"))
        m.merge(box((x, 22.86, 7.8), (.14, .1, 2.2), "Timber")); m.merge(box((x, 22.86, 7.8), (1.7, .1, .14), "Timber"))
    m.merge(box((0, 23.4, .4), (.5, 1.9, 7.2), "Hull")); m.merge(box((0, 23.6, 2.2), (.62, 2.2, .3), "Iron")); m.merge(box((0, 23.6, -.6), (.62, 2.2, .3), "Iron"))
    # ---- quilha, roda de proa e gurupés
    m.merge(tube([(0, y, LOW(y) - .12) for y in YS[6:]], .42, "Timber", 8))
    stem = [(0, -15.5, -3.9), (0, -18.6, -2.8), (0, -20.9, -.9), (0, -22.3, 1.6), (0, -22.9, 4.4), (0, -23.4, 6.6), (0, -23.7, 8.2)]
    m.merge(tube(stem, lambda t: .62 - .2 * t, "Hull", 10)); m.merge(tube([(0, y - .05, z + .75) for _, y, z in stem[2:]], .3, "Timber", 8))
    m.merge(tube([(0, -17, 6.2), (0, -28, 8.1), (0, -37.5, 9.7)], lambda t: .62 - .34 * t, "Timber", 10))
    for y, z in ((-23.4, 7.3), (-35.6, 9.4)): m.merge(pill(np.array((0, y, z)), (1.15, .8, 1.15), "Rope", 3, (10, 5)))
    # ---- balaustradas
    z = lambda p: TOP(p[1]) + .15
    for s in (-1, 1): rail(m, [(s * (half_at(y, TOP(y)) - .15), y) for y in np.linspace(11, 22.2, 7)], z, 1.9)
    rail(m, [(x, 22.3) for x in (-4.7, 0, 4.7)], TOP(22.3) + .1, 1.9); rail(m, [(-2.8, 9.0), (6.2, 9.0)], AFT, 2.5); rail(m, [(-6.1, -9.7), (2, -9.7)], FORE, 2.1)
    rail(m, [(5.2, -9.7), (6.2, -9.7)], FORE, 2.1)
    # ---- canhões, portinholas, cabrestante, grade e timão
    for s in (-1, 1):
        for y in ((-6.6, 0, 5.6) if s > 0 else (-6.6, -1.6)): cannon(m, s * 4.7, y, MAIN, s, 1.1)
        cannon(m, s * 3.3, -14.6, FORE, s, .9)
        for y in (-6.6, -1.6 if s < 0 else 0, 5.6, 11.4, 16):
            x = half_at(y, 2.2); m.merge(box((s * (x + .02), y, 2.3), (.5, 1.7, 1.5), "Timber")); m.merge(box((s * (x + .18), y, 2.3), (.35, 1.15, .95), "Iron"))
            m.merge(box((s * (x + .55), y, 3.3), (1.1, 1.8, .2), "Hull", (0, s * 22, 0)))
    for x, y, z in ((-2.4, -5.6, MAIN), (3.4, 18.6, AFT)):
        m.merge(turned([(0, .02), (0, .95), (.25, .95), (.3, .55), (1.3, .5), (1.35, .85), (1.75, .9), (1.8, .02)], (x, y, z), "Hull", 12))
        for k in range(6): m.merge(box((x + .56 * math.cos(k * 1.047), y + .56 * math.sin(k * 1.047), z + .8), (.16, .16, 1), "Timber", (0, 0, k * 60)))
    m.merge(box((1.2, 3.6, MAIN + .12), (4.2, 3.6, .24), "Timber")); m.merge(box((1.2, 3.6, MAIN + .15), (3.5, 2.9, .24), "Iron"))
    for k in range(-3, 4): m.merge(box((1.2, 3.6 + k * .42, MAIN + .3), (3.6, .2, .16), "Deck"))
    m.merge(box((0, 11.9, AFT + 1.1), (.7, .8, 2.2), "Hull"))
    m.merge(tube([(1.45 * math.cos(a), 11.35, AFT + 2.6 + 1.45 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 29)], .14, "Timber", 7))
    m.merge(tube([(.7 * math.cos(a), 11.35, AFT + 2.6 + .7 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 21)], .09, "Timber", 6))
    for k in range(4):
        a = k * math.pi / 4; c, s = 2 * math.cos(a), 2 * math.sin(a); m.merge(tube([(-c, 11.35, AFT + 2.6 - s), (c, 11.35, AFT + 2.6 + s)], .09, "Hull", 6))
    m.merge(tube([(0, 11.2, AFT + 2.6), (0, 11.95, AFT + 2.6)], .3, "Iron", 8))
    # ---- mastros
    def mast(y, z0, z1, r):
        m.merge(tube([(0, y, z) for z in np.linspace(z0, z1, 7)], lambda t: r * (1 - .5 * t), "Timber", 12))
        m.merge(turned([(0, r * 1.7), (.35, r * 1.7), (.5, r * 1.25), (1.2, r * 1.2)], (0, y, z0), "Iron", 12))
        for f in (.2, .74, .9): wrap(m, (0, y, z0 + (z1 - z0) * f), r * (1 - .5 * f))
    mast(-13, FORE, 29, .62); mast(-1.5, MAIN, 41, .85); mast(15.4, AFT, 34, .6)
    def yard(y, z, half, r):
        m.merge(tube([(x, y, z) for x in np.linspace(-half, half, 9)], lambda t: r * (1 - 1.1 * abs(t - .5)), "Timber", 8))
        for x in (-half * .93, 0, half * .93): m.merge(pill(np.array((x, y, z)), (.35, r * 2.5, r * 2.5), "Rope", 3, (8, 5)))
    for y, top, low, a, b, belly, seams in ((-13, 24.4, 11.2, 7.4, 8.2, 3.0, (.25, .5, .75)), (-1.5, 31.4, 12.6, 10.2, 11.2, 4.2, (.2, .4, .6, .8))):
        yard(y - .95, top + .3, a + 1.2, .38); yard(y - .95, low - .3, b + 1, .33)
        m.merge(cloth([(-a, y - 1.1, top), (a, y - 1.1, top), (-b, y - 1.1, low), (b, y - 1.1, low)], seams,
            lambda u, v, belly=belly: ((1 - 2 * u) * .9 * math.sin(math.pi * v), -belly * math.sin(math.pi * v) ** .75 * (1 - abs(2 * u - 1) ** 2.6), 0)))
        for s in (-1, 1): m.merge(tube([(s * (a + .9), y - .95, top + .3), (0, y - .2, top + 5)], .07, "Rope", 5)); m.merge(tube([(s * (b + .7), y - .95, low - .3), (s * 6.6, y + 7.5, 6.4)], .06, "Rope", 4))
    # vela latina da mezena, na verga inclinada
    lo, hi = np.array((.75, 5.6, 14.4)), np.array((.75, 26.6, 41.5)); clew = np.array((.75, 28.2, 18.6))
    m.merge(tube([lo - (hi - lo) * .03, (lo + hi) / 2, hi + (hi - lo) * .02], lambda t: .4 - .5 * abs(t - .45) * .5, "Timber", 8))
    for t in (.03, .34, .68, .97): m.merge(pill(lo + (hi - lo) * t, (.9, .7, .9), "Rope", 3, (8, 5)))
    m.merge(tube([(0.3, 15.6, 14.4), clew + np.array((0, .8, .1))], .24, "Timber", 8))
    m.merge(cloth([hi, hi + (clew - hi) * .02, lo, clew], (.33, .66), lambda u, v: (2.2 * math.sin(math.pi * min(1, v)) ** .8 * math.sin(math.pi * u) * v + .02, 0, 0), 18, 11))
    # bujarrona: do gurupés ao mastro da frente
    tip, head, foot = np.array((0, -35.6, 9.9)), np.array((0, -13.9, 26.2)), np.array((0, -15.6, 10.2))
    m.merge(cloth([head, head + (foot - head) * .02, tip, foot], (.35, .68), lambda u, v: (-1.7 * math.sin(math.pi * v) ** .8 * math.sin(math.pi * u) * v + .02, 0, .9 * math.sin(math.pi * u) * v ** 3), 18, 11))
    m.merge(tube([tip + np.array((0, -.6, -.3)), head + np.array((0, .3, .9))], .08, "Rope", 5))
    for a, b in (((0, -1.5, 38), (0, -13, 28)), ((0, 15.4, 33), (0, -1.5, 37)), ((0, -13, 28), (0, -37, 9.8))): m.merge(tube([a, b], .06, "Rope", 4))
    # ---- cesto de vigia
    y, z = -1.5, 34.2
    m.merge(turned([(0, .4), (0, 1.75), (.3, 1.9), (.32, .4)], (0, y, z), "Hull", 16))
    for k in range(12):
        a = k * math.pi / 6; c, s = math.cos(a), math.sin(a); m.merge(tube([(1.7 * c, y + 1.7 * s, z + .2), (2.35 * c, y + 2.35 * s, z + 2.6)], .13, "Timber", 5))
    for h, r in ((1.35, 2.02), (2.65, 2.4)): m.merge(tube([(r * math.cos(a), y + r * math.sin(a), z + h) for a in np.linspace(0, 2 * math.pi, 25)], .2 if h > 2 else .13, "Hull" if h > 2 else "Timber", 6))
    # ---- escadas de corda dos três mastros
    edge = lambda s: lambda y: s * (half_at(y, TOP(y)) + .15)
    for s in (-1, 1):
        shroud(m, (s * .5, -12.9, 25.6), edge(s), -12.6, -9.8, lambda y: TOP(y) + .1, 4, 10)
        shroud(m, (s * .6, -1.4, 34.2), edge(s), -1.2, 3.6, lambda y: TOP(y) + .1, 5, 14)
        shroud(m, (s * .5, 15.5, 30.6), edge(s), 15.6, 19.4, lambda y: TOP(y) + 2.1, 4, 10)
    # ---- bandeirola na cor do dono e lanternas da popa
    for k in (-1, 1):
        flag = [[(.04 * k + .35 * math.sin(t * 5), -1.3 + 6 * t, 40.6 - .7 * t + (j - .5) * 2.1 * (1 - .75 * t)) for j in (0, 1)] for t in np.linspace(0, 1, 12)]
        m.merge(oriented(flag, "Paint", lambda p, s=k: np.array((s, 0, 0))))
    for x in (-3.6, 3.6):
        m.merge(tube([(x, 22.4, 13), (x, 23.4, 14.6)], .13, "Iron", 6)); m.merge(pill(np.array((x, 23.4, 15.4)), (1.1, 1.1, 1.4), "HeadLight", 3, (10, 7)))
        for z in (14.6, 16.2): m.merge(pill(np.array((x, 23.4, z)), (1.5, 1.5, .3), "Iron", 4, (10, 4)))
    return m

def main():
    reset()
    objs = build().objects()
    for k, o in objs.items(): print("   ", k, tris(o))
    export("Navio", objs, sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2:
        photo({k: [v] for k, v in objs.items()}, sys.argv[2], (-66, -78, 52), (0, -3, 15), (.5, .04, .03), 36)
        if len(sys.argv) > 3: photo({k: [v] for k, v in objs.items()}, sys.argv[3], (-16, -46, 14), (0, -20, 6), (.5, .04, .03), 38)

if __name__ == "__main__":
    main()
