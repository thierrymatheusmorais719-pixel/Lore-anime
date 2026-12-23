"""Carros desenhados por nós: lataria por seções (superelipses) e recortes exatos para vidros, faróis e caixas de roda.

Uso: python shapes.py Brisa|Bigorna pasta_saida [pasta das fotos]
"""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import bpy
from common import *

class Mesh:
    """Triângulos com normal por vértice, separados por grupo."""
    def __init__(self):
        self.P, self.N, self.T, self.G = [], [], [], []

    def add(self, P, N, T, group):
        base = len(self.P)
        self.P += [np.array(p, float) for p in P]
        self.N += [np.array(n, float) for n in N]
        self.T += [tuple(i + base for i in t) for t in T]
        self.G += [group] * len(T)

    def merge(self, other):
        base = len(self.P)
        self.P += other.P; self.N += other.N; self.G += other.G
        self.T += [tuple(i + base for i in t) for t in other.T]

    def cut(self, f, group, of=None):
        """Passa para `group` tudo onde f(p, n) < 0, cortando os triângulos na linha exata. group=None apaga."""
        val = [f(p, n) for p, n in zip(self.P, self.N)]
        T, G, cache = [], [], {}
        def cross(a, b):
            key = (min(a, b), max(a, b))
            if key not in cache:
                k = val[a] / (val[a] - val[b])
                n = self.N[a] * (1 - k) + self.N[b] * k
                cache[key] = len(self.P)
                self.P.append(self.P[a] * (1 - k) + self.P[b] * k)
                self.N.append(n / (np.linalg.norm(n) or 1))
            return cache[key]
        for t, g in zip(self.T, self.G):
            if (of and g not in of) or all(val[i] >= 0 for i in t):
                T.append(t); G.append(g); continue
            if all(val[i] < 0 for i in t):
                T.append(t); G.append(group); continue
            for i in range(3): # gira até a ponta sozinha ficar em primeiro
                a, b, c = t[i], t[(i + 1) % 3], t[(i + 2) % 3]
                if (val[a] < 0) != (val[b] < 0) and (val[a] < 0) != (val[c] < 0):
                    break
            ab, ac = cross(a, b), cross(a, c)
            one, two = (group, g) if val[a] < 0 else (g, group)
            T += [(a, ab, ac), (ab, b, c), (ab, c, ac)]; G += [one, two, two]
        keep = [i for i, g in enumerate(G) if g is not None]
        self.T, self.G = [T[i] for i in keep], [G[i] for i in keep]

    def inner(self, inset, group, of):
        """Forro: cópia virada para dentro (o Roblox não desenha o avesso das faces)."""
        m = Mesh()
        m.P = [p - n * inset for p, n in zip(self.P, self.N)]
        m.N = [-n for n in self.N]
        m.T = [(a, c, b) for (a, b, c), g in zip(self.T, self.G) if g in of]
        m.G = [group] * len(m.T)
        return m

    def objects(self):
        out = {}
        for name in sorted(set(self.G)):
            tri = [t for t, g in zip(self.T, self.G) if g == name]
            used = sorted({i for t in tri for i in t}); where = {v: i for i, v in enumerate(used)}
            me = bpy.data.meshes.new(name)
            me.from_pydata([tuple(self.P[i]) for i in used], [], [tuple(where[i] for i in t) for t in tri])
            me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
            me.normals_split_custom_set_from_vertices([tuple(self.N[i]) for i in used])
            o = bpy.data.objects.new(name, me)
            bpy.context.collection.objects.link(o)
            out[name] = o
        return out

def surface(grid, group, close=True):
    """Malha a partir de anéis de pontos [estação][ponto]; normais suaves calculadas na grade."""
    g = np.array(grid); R, C, _ = g.shape
    idx = lambda r, c: r * C + (c % C)
    T = []
    for r in range(R - 1):
        for c in range(C if close else C - 1):
            a, b, d, e = idx(r, c), idx(r, c + 1), idx(r + 1, c), idx(r + 1, c + 1)
            T += [(a, b, e), (a, e, d)]
    P = g.reshape(-1, 3)
    if close: # tampas
        for r, flip in ((0, True), (R - 1, False)):
            mid = len(P); P = np.vstack([P, g[r].mean(0)])
            T += [((mid, idx(r, c + 1), idx(r, c)) if flip else (mid, idx(r, c), idx(r, c + 1))) for c in range(C)]
    N = np.zeros_like(P)
    for a, b, c in T:
        n = np.cross(P[b] - P[a], P[c] - P[a])
        for i in (a, b, c):
            N[i] += n
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
    # vira tudo para fora
    mid = P.mean(0)
    if close and ((P - mid) * N).sum() < 0:
        T = [(a, c, b) for a, b, c in T]; N = -N
    m = Mesh(); m.add(P, N, T, group)
    return m

def curve(points, soft=0.35):
    """Perfil suave que passa perto dos pontos (y, valor)."""
    ys = np.linspace(points[0][0] - 2, points[-1][0] + 2, 600)
    v = np.interp(ys, [p[0] for p in points], [p[1] for p in points])
    step = ys[1] - ys[0]; k = np.exp(-0.5 * (np.arange(-60, 61) * step / soft) ** 2); k /= k.sum()
    v = np.convolve(np.pad(v, 60, "edge"), k, "valid")
    return lambda y: float(np.interp(y, ys, v))

def ring(half, bottom, top, n, count, y, bend=None):
    out = []
    for i in range(count):
        a = 2 * math.pi * (i + .5) / count
        c, s = math.cos(a), math.sin(a)
        x = half * math.copysign(abs(c) ** (2 / n), c)
        z = (top + bottom) / 2 + (top - bottom) / 2 * math.copysign(abs(s) ** (2 / n), s)
        out.append((bend(x, y, z) if bend else x, y, z))
    return out

def pill(center, size, group, n=3.2, seg=(14, 9), turn=(0, 0, 0)):
    """Caixa bem arredondada (superelipsoide): bancos, retrovisores, maçanetas..."""
    from mathutils import Euler
    rot = np.array(Euler([math.radians(a) for a in turn]).to_matrix())
    p = lambda v: math.copysign(abs(v) ** (2 / n), v)
    grid = []
    for r in range(seg[1]):
        b = -math.pi / 2 + math.pi * (r + .25) / (seg[1] - .5)
        grid.append([rot @ np.array([size[0] / 2 * p(math.cos(b)) * p(math.cos(2 * math.pi * c / seg[0])), size[1] / 2 * p(math.cos(b)) * p(math.sin(2 * math.pi * c / seg[0])), size[2] / 2 * p(math.sin(b))]) + center for c in range(seg[0])])
    return surface(grid, group)

def lathe(profile, seg, group, crisp=()):
    """Gira o perfil (x, raio) em volta do eixo X. crisp: índices com quina viva."""
    m = Mesh(); start = 0
    for end in [*crisp, len(profile) - 1]:
        part = profile[start:end + 1]; start = end
        if len(part) < 2: continue
        grid = [[(x, r * math.cos(2 * math.pi * c / seg), r * math.sin(2 * math.pi * c / seg)) for c in range(seg)] for x, r in part]
        g = np.array(grid); P = g.reshape(-1, 3); N = []
        for i, (x, r) in enumerate(part):
            a, b = part[max(0, i - 1)], part[min(len(part) - 1, i + 1)]
            nx, nr = -(b[1] - a[1]), b[0] - a[0]; l = math.hypot(nx, nr) or 1
            N += [(nx / l, nr / l * math.cos(2 * math.pi * c / seg), nr / l * math.sin(2 * math.pi * c / seg)) for c in range(seg)]
        T = []
        for r in range(len(part) - 1):
            for c in range(seg):
                a, b, d, e = r * seg + c, r * seg + (c + 1) % seg, (r + 1) * seg + c, (r + 1) * seg + (c + 1) % seg
                T += [(a, b, e), (a, e, d)]
        a, b, c = T[0]
        if np.dot(np.cross(P[b] - P[a], P[c] - P[a]), N[a]) < 0:
            T = [(a, c, b) for a, b, c in T]
        m.add(P, N, T, group)
    return m

def wheel(r, w, spokes, chunky):
    """Roda no centro (0,0,0); o lado de fora é +X."""
    h = w / 2; rim = r * (.6 if chunky else .68)
    m = lathe([(-h * .9, rim), (-h, r * .86), (-h * .72, r), (h * .72, r), (h, r * .86), (h * .9, rim)], 36, "Tire", crisp=(2, 3))
    if chunky: # cravos
        for i in range(24):
            for s in (-1, 1):
                a = 2 * math.pi * (i + (.5 if s > 0 else 0)) / 24
                m.merge(pill(np.array([s * h * .52, r * .99 * math.cos(a), r * .99 * math.sin(a)]), (h * .8, .3, .22), "Tire", 6, (4, 3), (math.degrees(a) - 90, 0, 0)))
    m.merge(lathe([(-h * .9, rim), (h * .5, rim * .9), (h * .92, rim * .93), (h * .98, rim * 1.02), (h * .9, rim * 1.03)], 36, "Rim", crisp=(2,)))
    m.merge(lathe([(h * .1, rim * .92), (h * .1, 0.02)], 24, "Trim"))
    m.merge(pill(np.array([h * .62, 0, 0]), (h * .7, rim * .5, rim * .5), "Rim", 2.4, (14, 7)))
    for i in range(spokes):
        a = 2 * math.pi * i / spokes
        d = rim * .55
        m.merge(pill(np.array([h * .55, d * math.cos(a), d * math.sin(a)]), (h * .45, rim * .95, rim * (.42 if chunky else .26)), "Rim", 3.5, (8, 5), (math.degrees(a), 0, 0)))
    return m

oval = lambda a, b, ca, cb, ra, rb, n=2: ((abs(a - ca) / ra) ** n + (abs(b - cb) / rb) ** n) ** (1 / n) - 1

def build(c):
    L, W, axle, r = c["L"], c["W"], c["axle"], c["r"]
    top, bottom, plan = curve(c["top"]), curve(c["bottom"]), curve(c["plan"], .3)
    arch = r + .32
    def bend(x, y, z): # para-lamas saltados e lateral levemente côncava
        s = math.copysign(1, x); side = min(1, abs(x) / (W / 2)) ** 3
        flare = sum(math.exp(-((y - a) / (arch * .85)) ** 2) for a in (-axle, axle)) * math.exp(-((z - r * 1.15) / 1.5) ** 2) * c["flare"]
        dent = .16 * math.exp(-((z - c["belt"] * .5) / .55) ** 2) * math.exp(-(y / (axle * .55)) ** 4)
        lean = .05 * max(0, z - c["belt"] * .62) * side
        return x + s * side * (flare - dent - lean)
    ys = [-L / 2 * math.cos(math.pi * i / c["stations"]) for i in range(1, c["stations"])]
    ys = sorted(ys + list(np.linspace(-L * .42, L * .42, c["stations"] // 2)))
    grid = []
    for y in ys:
        u = min(1, abs(y) / (L / 2)); end = (1 - u ** c["round"]) ** (1 / c["round"])
        mid = (top(y) + bottom(y)) / 2; hh = (top(y) - bottom(y)) / 2 * (.55 + .45 * end)
        grid.append(ring(plan(y) * (.62 + .38 * end), mid - hh, mid + hh, c["n"], 52, y, bend))
    body = surface(grid, "Paint")
    # cabine
    roof, floor, rp = curve(c["roof"], .28), c["belt"] - .7, curve(c["roofplan"], .4)
    y0, y1 = c["roof"][0][0], c["roof"][-1][0]
    lean = lambda x, y, z: x * (1 - c["lean"] * max(0, z - c["belt"]) / (c["H"] - c["belt"]))
    cab = surface([ring(rp(y), floor, max(floor + .1, roof(y)), 5.5, 52, y, lean) for y in np.linspace(y0, y1, 46)], "Paint")
    cab.cut(lambda p, n: p[2] - (c["belt"] - .35), None)
    # vidros: laterais com cantos redondos, para-brisa e traseiro
    for (ya, yb, za, zb, skew) in c["windows"]:
        f = lambda p, n, ya=ya, yb=yb, za=za, zb=zb, skew=skew: max(oval(p[1] - skew * (p[2] - za), p[2], (ya + yb) / 2, (za + zb) / 2, (yb - ya) / 2, (zb - za) / 2, 5), .35 - abs(n[0]))
        cab.cut(lambda p, n: f(p, n) - .07, "Trim", ["Paint"]); cab.cut(f, "Glass", ["Trim"])
    for sign, za, zb, half in c["screens"]:
        f = lambda p, n: max(oval(p[0], p[2], 0, (za + zb) / 2, half - .13 * (p[2] - za), (zb - za) / 2, 6), .22 - sign * n[1])
        cab.cut(lambda p, n: f(p, n) - .05, "Trim", ["Paint"]); cab.cut(f, "Glass", ["Trim"])
    lining = cab.inner(.1, "Interior", ("Paint", "Trim"))
    # a lataria abre dentro da cabine (e na caçamba)
    foot = lambda p: max(abs(p[0]) - rp(p[1]) + .25, y0 + .25 - p[1], p[1] - y1 + .25)
    tub = body.inner(.3, "Interior", ("Paint",))
    tub.cut(lambda p, n: min(p[1] - y0 - .5, y1 - .3 - p[1]), None) # só o trecho da cabine
    tub.cut(lambda p, n: -(p[2] - c["belt"] + .25), None)
    body.cut(lambda p, n: max(foot(p), c["belt"] * .8 - p[2]), None)
    out = Mesh()
    if "bed" in c:
        ba, bb, bw, bz = c["bed"]
        body.cut(lambda p, n: max(oval(p[0], p[1], 0, (ba + bb) / 2, bw, (bb - ba) / 2, 10), c["belt"] * .7 - p[2]), None)
        rim_ = [(bw * math.copysign(abs(math.cos(a)) ** .2, math.cos(a)), (ba + bb) / 2 + (bb - ba) / 2 * math.copysign(abs(math.sin(a)) ** .2, math.sin(a))) for a in np.linspace(0, 2 * math.pi, 41)[:-1]]
        lip = max(top(ba + .5), top(bb - .5))
        box = surface([[(x, y, z) for x, y in rim_] for z in (bz, bz + .01, lip - .02)], "Trim")
        box.T = [(a, d, b) for a, b, d in box.T]; box.N = [-n for n in box.N]
        # tira a tampa de cima do forro
        box.T, box.G = map(list, zip(*[(t, g) for t, g in zip(box.T, box.G) if not all(box.P[i][2] > lip - .1 for i in t)]))
        out.merge(box)
        for i in range(-3, 4):
            out.merge(pill(np.array([i * bw / 3.6, (ba + bb) / 2, bz + .05]), (.35, bb - ba - .5, .2), "Metal", 6, (4, 3)))
    # caixas de roda
    for a in (-axle, axle):
        hole = lambda p, n, a=a: max(math.hypot(p[1] - a, p[2] - r) - arch, W * .3 - abs(p[0]))
        body.cut(lambda p, n: hole(p, n) - .2, "Trim" if c["flare"] > .3 else "Paint", ["Paint"])
        body.cut(hole, None)
        for s in (-1, 1): # forro da caixa de roda
            liner = lathe([(0, arch + .02), (W * .24, arch + .02), (W * .24, .01)], 26, "Trim", crisp=(1,))
            liner.N = [-n for n in liner.N]; liner.T = [(x, z, y) for x, y, z in liner.T]
            liner.P = [np.array([s * (W * .5 - .42 - p[0]), p[1] + a, p[2] + r]) for p in liner.P]
            liner.N = [np.array([-s * n[0], n[1], n[2]]) for n in liner.N]
            if s > 0:
                liner.T = [(x, z, y) for x, y, z in liner.T]
            liner.cut(lambda p, n: p[2] - bottom(a) - .15, None)
            out.merge(liner)
    # portas, saia, para-choques, grade e luzes: recortes na lataria
    line = .035
    for ya, yb, za, zb in c["doors"]:
        f = lambda p: oval(p[1], p[2], (ya + yb) / 2, (za + zb) / 2, (yb - ya) / 2, (zb - za) / 2, 9)
        body.cut(lambda p, n: max(abs(f(p)) - line * .55, .5 - abs(n[0])), "Trim", ["Paint"])
    body.cut(lambda p, n: p[2] - c["sill"], "Trim", ["Paint"])
    for group, sign, x, z, rx, rz, n_, edge in c["marks"]:
        f = lambda p: oval(abs(p[0]) if x else p[0], p[2], x, z, rx, rz, n_)
        where = lambda p: L * .36 - sign * p[1]
        if edge:
            body.cut(lambda p, n: max(f(p) - edge, where(p)), "Metal" if edge > .12 else "Trim", ["Paint", "Trim"])
        body.cut(lambda p, n: max(f(p), where(p)), group, ["Paint", "Trim", "Metal"])
    def skin(x, z, sign): # ponto mais de fora da lataria em (x, z), na ponta do carro
        near = [p for p in body.P if abs(p[0] - x) < .45 and abs(p[2] - z) < .4 and p[1] * sign > 0]
        return max(p[1] * sign for p in near) * sign
    for group, ring_, sign, x, z, sx_, sz_, n_, yaw in c["lamps"]: # faróis e lanternas: lente curva dentro de um aro
        y = skin(x, z, sign)
        for s in (-1, 1):
            out.merge(pill(np.array([s * x, y - sign * .28, z]), (sx_ + .3, .8, sz_ + .3), ring_, n_, (24, 7), (0, 0, s * sign * -yaw)))
            out.merge(pill(np.array([s * x, y - sign * .16, z]), (sx_, .86, sz_), group, n_, (24, 9), (0, 0, s * sign * -yaw)))
    for m in (body, cab, lining, tub):
        out.merge(m)
    fl = c["floor"]
    out.merge(pill(np.array([0, (y0 + y1) / 2, fl - .2]), (W - 1.4, y1 - y0, .4), "Interior", 12, (8, 5)))
    out.merge(pill(np.array([0, y0 + 1.1, c["belt"] - .55]), (W - 1.5, 1.5, 1.1), "Interior", 4, (16, 7)))
    sx, sy = c["seat"]
    for s in (-1, 1): # bancos
        out.merge(pill(np.array([s * sx, sy, fl + .35]), (2.4, 2.4, .8), "Accent", 4))
        out.merge(pill(np.array([s * sx, sy + 1.35, fl + 1.9]), (2.3, .7, 3), "Accent", 4, turn=(-12, 0, 0)))
        out.merge(pill(np.array([s * sx, sy + 1.75, fl + 3.75]), (1.2, .5, .7), "Accent", 4, turn=(-12, 0, 0)))
        # retrovisor e maçaneta
        yy, zz, xx = c["mirror"]
        out.merge(pill(np.array([s * xx, yy, zz]), (.95, .55, .75), "Paint", 3.2))
        out.merge(pill(np.array([s * (xx - .5), yy + .05, zz - .25]), (.7, .25, .2), "Trim", 3, (6, 5)))
        out.merge(pill(np.array([s * xx, yy + .24, zz]), (.75, .12, .55), "Metal", 4, (10, 5)))
        for ya, yb, za, zb in c["doors"]:
            hy, hz = yb - .75, zb - .55
            near = min((q for q in range(len(body.P)) if body.P[q][0] * s > 0), key=lambda q: (body.P[q][1] - hy) ** 2 + (body.P[q][2] - hz) ** 2)
            out.merge(pill(np.array([body.P[near][0] + s * .05, hy, hz]), (.2, .9, .22), "Metal", 3, (8, 5)))
    # volante
    wheel_ = lathe([(math.cos(a) * .09, .72 + math.sin(a) * .09) for a in np.linspace(0, 2 * math.pi, 7)], 18, "Trim")
    t = math.radians(65); hub = np.array([sx, sy - 2.1, fl + 2.15])
    turn = lambda p: np.array([p[1], p[0] * math.sin(t) + p[2] * math.cos(t), p[2] * math.sin(t) - p[0] * math.cos(t)])
    wheel_.P = [turn(p) + hub for p in wheel_.P]; wheel_.N = [turn(n) for n in wheel_.N]
    a, b, d = wheel_.T[0]
    if np.dot(np.cross(wheel_.P[b] - wheel_.P[a], wheel_.P[d] - wheel_.P[a]), wheel_.N[a]) < 0:
        wheel_.T = [(x, z, y) for x, y, z in wheel_.T]
    out.merge(wheel_)
    for s in (-1, 1): # placas
        edge = c["plate"][2 + (s > 0)]
        out.merge(pill(np.array([0, s * (edge + .03), c["plate"][s > 0]]), (2, .12, .7), "Plate", 8, (8, 5)))
    for extra in c.get("extras", []):
        out.merge(pill(np.array(extra[0], float), extra[1], extra[2], *extra[3:]))
    return out

CARS = {
    "Brisa": dict(L=15.6, W=8, H=6.5, axle=4.75, r=1.5, belt=3.75, n=3.6, round=4.2, stations=44, flare=.28, sill=1.05, floor=1.15, lean=.2, spokes=8, chunky=False,
        top=[(-7.8, 3.1), (-5.5, 3.5), (-3.3, 3.85), (0, 3.95), (4, 4), (7.8, 3.7)], bottom=[(-7.8, .95), (-6, .75), (6, .75), (7.8, .95)],
        plan=[(-7.8, 3.6), (-4.5, 3.9), (0, 3.95), (5, 3.9), (7.8, 3.6)],
        roof=[(-3.9, 3.2), (-3.2, 3.9), (-1.2, 6.15), (0.6, 6.5), (3.4, 6.35), (5.6, 5.4), (6.7, 3.9), (7.1, 3.2)], roofplan=[(-3.9, 3.1), (-1, 3.55), (4, 3.5), (7.1, 3)],
        windows=[(-1.8, 1.3, 3.95, 5.85, .2), (2.15, 4.85, 3.95, 5.75, -.1)], screens=[(-1, 3.95, 6.05, 3.05), (1, 4.2, 5.85, 2.7)],
        doors=[(-2.5, 1.75, 1.2, 3.8)], seat=(1.75, .3), mirror=(-2.2, 4.25, 4.35), plate=(1.45, 2.35, 7.85, 7.62),
        marks=[("Trim", -1, 0, 2.05, 1.7, .28, 5, .15), ("Metal", 1, 0, 3.2, 1.2, .06, 6, 0)],
        lamps=[("HeadLight", "Metal", -1, 2.55, 2.55, 1.25, 1.25, 2, 24), ("TailLight", "Metal", 1, 2.75, 2.6, .7, 1.25, 2.6, 24)],
        extras=[((0, -7.6, 1.4), (6.4, .5, .5), "Metal", 4), ((0, 7.55, 1.45), (6.4, .5, .5), "Metal", 4)],
        paint=(.85, .5, .06), credit="Modelo original do jogo"),
    "Bigorna": dict(L=19.6, W=9, H=7.7, axle=6.05, r=2, belt=4.75, n=5, round=5, stations=48, flare=.42, sill=1.75, floor=1.95, lean=.16, spokes=6, chunky=True,
        top=[(-9.8, 4.15), (-7.5, 4.6), (-3.6, 4.85), (0, 4.95), (9.8, 4.95)], bottom=[(-9.8, 1.75), (-7, 1.45), (7, 1.45), (9.8, 1.75)],
        plan=[(-9.8, 4.2), (-6, 4.4), (6, 4.4), (9.8, 4.3)],
        roof=[(-4.1, 4.2), (-3.5, 4.8), (-1.9, 7.3), (-.6, 7.7), (1.9, 7.65), (2.75, 7.2), (3.05, 4.8), (3.15, 4.2)], roofplan=[(-4.1, 3.6), (-1.5, 3.95), (3.15, 3.85)],
        windows=[(-2.2, 2.05, 5, 7, .22)], screens=[(-1, 5, 7.2, 3.4), (1, 5.2, 7, 2.9)],
        doors=[(-2.9, 2.5, 1.95, 4.75)], seat=(1.9, -.3), mirror=(-2.5, 5.35, 4.85), plate=(2.3, 2.15, 10.24, 10.2), bed=(3.75, 9.35, 3.6, 2.6),
        marks=[("Trim", -1, 0, 3.4, 2.45, .75, 6, .1), ("Trim", 1, 0, 4.2, 1, .14, 5, 0)],
        lamps=[("HeadLight", "Trim", -1, 3.3, 3.45, 1.15, 1.05, 4, 10), ("TailLight", "Trim", 1, 3.75, 3.5, .55, 1.6, 5, 8)],
        extras=[((0, -9.85, 2.3), (8.6, .8, .95), "Trim", 5), ((0, 9.85, 2.1), (8.4, .7, .8), "Metal", 5), ((0, -9.9, 3.72), (4.4, .25, .16), "Metal", 5), ((0, -9.9, 3.1), (4.4, .25, .16), "Metal", 5),
            ((0, 3.55, 6.55), (7.2, .32, .32), "Trim", 3), ((-3.4, 3.55, 5.6), (.32, .32, 2), "Trim", 3), ((3.4, 3.55, 5.6), (.32, .32, 2), "Trim", 3),
            ((4.55, 0, 1.55), (.5, 6.6, .4), "Trim", 4), ((-4.55, 0, 1.55), (.5, 6.6, .4), "Trim", 4)],
        paint=(.06, .2, .14), credit="Modelo original do jogo"),
}

def main():
    name, out = sys.argv[1:3]
    c = CARS[name]
    reset()
    m = build(c)
    w = wheel(c["r"], 1.55 if c["chunky"] else 1.25, c["spokes"], c["chunky"])
    done = {k: v for k, v in m.objects().items()}
    for k, v in w.objects().items():
        if k in ("Rim", "Tire"):
            done[k] = v
    for k, n in {"Paint": 5200, "Trim": 2600, "Interior": 1500, "Glass": 800, "Metal": 700, "Accent": 800}.items():
        simplify(done[k], n)
    track = c["W"] / 2 - .55
    export(name, done, out, c["credit"])
    if len(sys.argv) > 3:
        from cometa import show
        show(done, sys.argv[3], name.lower(), track, c["axle"], c["r"], c["paint"])

if __name__ == "__main__":
    main()
