"""Animais do mar: tubarão, polvo, baleia, peixe-palhaço, peixe-cirurgião e tartaruga.

Uso: python bichos.py pasta_saida Nome [foto.png]     Frente em -Y; cada peça móvel nasce com a junta na origem.
"""
import sys
from sculpt import *
FIN = lambda p, n: 1

def part(f, lo, hi, step, target): return sculpt(f, lo, hi, step, target)
def cut(m, f, g, of=None):
    vals = iter(f(np.array(m.P))); m.cut(lambda p, n: float(next(vals)), g, of)
def stripe(m, f, w, g, of): # faixa |f| < w com as duas bordas retas
    cut(m, lambda P: f(P) - w, "_", of); cut(m, lambda P: f(P) + w, of, "_"); m.G = [g if x == "_" else x for x in m.G]
def scales(m, seeds, w, g, of, flat=1): # cada semente vira uma placa; o que sobra é a divisa
    Q = np.array(seeds)
    for i in range(len(Q)):
        def f(P):
            d = np.linalg.norm(P[:, None] * V(1, 1, flat) - Q[None], axis=2); own = d[:, i].copy(); d[:, i] = 1e9; return (own - d.min(1)) / 2 + w
        cut(m, f, g, of)
def move(m, at): m.P = [p - np.array(at, float) for p in m.P]; return m
def balls(m, spots, group):
    for c, r in spots: m.merge(pill(c, (r * 2,) * 3, group, 2, (8, 5)))
def light(k=.86, up=.24): return lambda p, n, g: k + up * max(0, n[2]) - .06 * max(0, -n[2])

# ================================================================ TUBARÃO-BRANCO (30 studs)
def tubarao():
    CUT = 6.2 # onde o rabo dobra
    def torso(p):
        q = p.copy(); y = q[:, 1]
        r = np.interp(y, [-15, -13.6, -11, -7.5, -3, 1, 5, 9, 12.2, 14], [.12, .85, 1.85, 2.7, 3.1, 2.95, 2.25, 1.25, .66, .5]); cz = np.interp(y, [-15, -10, -3, 6, 14], [.55, .25, 0, .25, .55])
        d = (np.hypot(q[:, 0] / .92, (q[:, 2] - cz) / 1.06) - r) * .85
        return smax(d, np.abs(y + .5) - 14.4, .6)
    def body(p):
        d = torso(p)
        d = smin(d, fin(p, smooth_poly([(-3.2, -1), (2.9, -1), (1.3, 2.2), (2.6, 6.4), (1.7, 6.8), (-.2, 4.6)], 2), (0, -1.4, 2.6), (0, 1, 0), (0, 0, 1), .32, 1.3), .55)
        d = smin(d, fin(p, smooth_poly([(-.8, -.4), (.8, -.4), (.9, 1.1), (.3, 1.1)], 2), (0, 8.4, 1.6), (0, 1, 0), (0, 0, 1), .16, .5), .3)
        for s in (-1, 1):
            d = smin(d, fin(p, smooth_poly([(-.4, -1.5), (3.2, -.9), (7.8, 2.6), (8.6, 4.4), (7.6, 4.3), (3, 1.7), (-.4, 1.7)], 2), (s * 1.9, -4.6, -1.5), (s * .9, .16, -.42), (0, 1, 0), .46, 1.5), .5)
            d = smin(d, fin(p, smooth_poly([(-.3, -.8), (1.6, .2), (1.7, 1.3), (-.3, .9)], 2), (s * .9, 5.2, -1.2), (s * .72, .2, -.7), (0, 1, 0), .18, .6), .3)
        d = smax(d, -(np.sqrt((np.abs(p[:, 0]) - 1.35) ** 2 * .8 + (p[:, 1] + 13.4) ** 2 + (p[:, 2] + .15) ** 2) - .16), .1)
        d = smax(d, -np.maximum(ellipsoid(p, (0, -11.1, -1.3), (2.7, 2.5, .62), (-7, 0, 0)), -9), .2) # boca
        return smax(d, p[:, 1] - CUT - .5, .1)
    m = part(body, (-9, -15.6, -6), (9, 7.2, 10), .24, 3400)
    line = lambda P: P[:, 2] + .55 + .1 * np.sin(P[:, 1] * 2.3) + .16 * np.sin(P[:, 1] * 5.1 + 1) - np.interp(P[:, 1], [-15, -12, -8, 0, 7], [.75, .65, -.1, -.65, -.55])
    cut(m, lambda P: np.where((np.abs(P[:, 0]) < 3.1) | (P[:, 1] > 3.6), line(P), 9), "white")
    cut(m, lambda P: ellipsoid(P, (0, -11.1, -1.3), (2.8, 2.6, .74), (-7, 0, 0)), "gum")
    for i in range(5): # guelras
        y = -7.3 + i * .55
        cut(m, lambda P, y=y: np.where(np.abs(P[:, 0]) > 1.8, np.maximum(np.abs(P[:, 1] - y - .1 * (P[:, 2])) - .055, np.abs(P[:, 2] - .1) - 1.25), 9), "slit")
    rng = np.random.default_rng(2)
    for up in (1, -1): # dentes triangulares
        for a in np.linspace(-1.25, 1.25, 13 if up > 0 else 8):
            o = V(math.sin(a), -math.cos(a), 0); side = V(math.cos(a), math.sin(a), 0); z = -1.3 + (.5 if up > 0 else -.36); c = V(0, -10.4, z)
            t = next(t for t in np.arange(0, 5, .04) if torso((c + o * t)[None])[0] > -.2); z += up * .06 - (c + o * t + V(0, 11.1, 0))[1] * .12; at = V(*(c + o * t)[:2], z); h = (.5 if up > 0 else .34) * rng.uniform(.8, 1.15); w = .17
            P = [at - side * w, at + side * w, at - o * .16, at - o * .04 - V(0, 0, up * h)]; T = [(0, 1, 3), (1, 2, 3), (2, 0, 3)]
            if np.cross(P[1] - P[0], P[3] - P[0]) @ o < 0: T = [(x, z_, y) for x, y, z_ in T]
            m.add(P, [o] * 4, T, "tooth")
    for s in (-1, 1): m.merge(pill((s * 1.52, -11.8, .75), (.34, .62, .62), "eye", 2, (12, 8)))
    def tail(p):
        d = smax(torso(p), -(p[:, 1] - CUT + .5), .1)
        d = smin(d, ellipsoid(p, (0, 12.6, .55), (1.05, 1.6, .28)), .4)
        return smin(d, fin(p, smooth_poly([(-1.4, 0), (.4, 2.1), (3.2, 7), (4.2, 7.3), (3.1, 4), (1.7, .9), (1.3, -.2), (2.1, -2.9), (2.7, -4.9), (1.7, -4.7), (0, -2.1)], 2), (0, 13.4, .55), (0, 1, 0), (0, 0, 1), .38, 1.1), .5)
    t = part(tail, (-2.6, CUT - 1.4, -5.6), (2.6, 18.6, 9.2), .24, 1000); cut(t, lambda P: line(P) + np.where(P[:, 1] > 11.5, 9, .35), "white")
    c = {"base": (92, 112, 130), "white": (226, 230, 234), "gum": (164, 36, 52), "slit": (42, 54, 66), "tooth": (250, 248, 238), "eye": (20, 22, 26)}
    return [("Body", m, c, light(.84, .3)), ("Tail", move(t, (0, CUT, .3)), c, light(.84, .3))], {"Tail": (0, CUT, .3)}, (-26, -36, 0), 14

# ================================================================ POLVO (manto + gomo dos braços)
def polvo():
    def head(p):
        d = ellipsoid(p, (0, 1.5, 7.2), (3.1, 3.5, 4.1), (-16, 0, 0)); d = smin(d, cone(p, (0, .1, 4.4), (0, 0, .6), 2.2, 2.7), 1.2)
        for s in (-1, 1): d = smin(d, ellipsoid(p, (s * 1.75, -1.35, 4.3), (1.05, 1.15, 1.15)), .5)
        for k in range(8):
            b = math.radians(22.5 + 45 * k); o = V(math.sin(b), -math.cos(b), 0); d = smin(d, cone(p, o * 1.2 + V(0, 0, 1.4), o * 3.3 + V(0, 0, .1), 1.15, .95), .8)
        return smax(d, -(p[:, 2] + 1.2), .3)
    m = part(head, (-5, -5, -1.8), (5, 6, 12.4), .24, 2200); cut(m, lambda P: P[:, 2] - 2.4 + .12 * np.sin(np.arctan2(P[:, 1], P[:, 0]) * 8), "arm")
    for s in (-1, 1):
        at = V(s * 2.12, -1.95, 4.4); e = pill((0, 0, 0), (1.25,) * 3, "yellow", 2, (16, 12)); R = rot(0, 0, s * 38)
        e.cut(lambda p, n: math.hypot(p[0] * .75, p[2] * 2.1 - .5 * p[0] * s) - .27 if p[1] < 0 else 1, "pupil"); e.P = [R @ p + at for p in e.P]; e.N = [R @ n for n in e.N]; m.merge(e)
    L = 1.5; R0 = .95
    seg = part(lambda p: cone(p, (0, 0, 0), (0, -L, 0), R0, R0 * .87), (-1.2, -2.7, -1.2), (1.2, 1.2, 1.2), .14, 190); cut(seg, lambda P: P[:, 2] + .3, "under")
    for s in (-1, 1): seg.merge(pill((s * .36, -L * .5, -.84), (.5, .5, .34), "sucker", 2, (8, 5)))
    c = {"base": (222, 100, 42), "arm": (126, 32, 52), "yellow": (250, 190, 52), "pupil": (26, 14, 18), "under": (250, 178, 104), "sucker": (255, 204, 146)}
    pose = []
    for k in range(8):
        b = 22.5 + 45 * k; M = np.eye(4); M[:3, :3] = rot(0, 0, b); M[:3, 3] = (math.sin(math.radians(b)) * 2.7, -math.cos(math.radians(b)) * 2.7, .3)
        turn = [-16, -8, 8, 22, 26, 22, 14, 0, -20, -36, -42, -42] if k % 2 else [-8, 0, 8, 12, 14, 18, 22, 28, 32, 34, 36, 36]
        for i in range(12):
            J = np.eye(4); J[:3, :3] = rot(-turn[i], 0, 0); M = M @ J; Z = np.eye(4) * .87 ** i; Z[3, 3] = 1; pose.append(M @ Z); T = np.eye(4); T[1, 3] = -L * .87 ** i; M = M @ T
    return [("Body", m, c, light(.82, .32)), ("Arm", seg, {**c, "base": c["arm"]}, light(.82, .32))], {"Arm": pose}, (-17, -37, 15), 3.4

# ================================================================ BALEIA-JUBARTE (58 studs)
def baleia():
    CUT = 9
    def body0(p):
        y = p[:, 1]; w = np.interp(y, [-28, -26, -21, -13, -5, 3, 10, 17, 22, 25], [.6, 2.6, 4.4, 5.4, 5.6, 4.8, 3.3, 1.9, 1.15, .9]); top = np.interp(y, [-28, -25, -18, -6, 4, 14, 24], [.4, 1.3, 2.9, 4.3, 3.9, 2.8, 1.5]); bot = np.interp(y, [-28, -26, -20, -12, -4, 5, 14, 24], [-.8, -2.3, -4.9, -6, -5.2, -3, -.9, .15])
        c, h = (top + bot) / 2, (top - bot) / 2; return smax((np.hypot(p[:, 0] / w, (p[:, 2] - c) / h) - 1) * np.minimum(w, h) * .8, np.abs(y + 1.4) - 26.2, 1)
    lip = lambda P: np.interp(P[:, 1], [-28, -24, -18, -13.5, -11], [.2, .5, 1.1, .3, -1.2])
    def body(p):
        d = body0(p); d = smin(d, fin(p, smooth_poly([(-2.4, -.6), (1.9, -.6), (2.1, 1.7), (1.2, 2)], 2), (0, 7.6, 3.4), (0, 1, 0), (0, 0, 1), .45, 1), .8)
        d = d + .16 * np.exp(-((p[:, 2] - lip(p)) / .16) ** 2) * (p[:, 1] < -11.5) # risco da boca
        g = np.clip((-p[:, 2] - 1.6) / 1.2, 0, 1) * np.clip((1 - p[:, 1]) / 6, 0, 1) * np.clip((p[:, 1] + 27) / 3, 0, 1); d = d + .2 * g * (.5 + .5 * np.cos(p[:, 0] * 6.2))
        for s in (-1, 1): d = smin(d, ellipsoid(p, (s * 4.95, -12.6, -.5), (.75, 1.1, .8)), .5)
        return smax(d, p[:, 1] - CUT - .8, .2)
    m = part(body, (-7, -28.6, -7.4), (7, CUT + 1.8, 7), .42, 5200)
    line = lambda P: np.where(P[:, 1] < -12.5, P[:, 2] - lip(P), P[:, 2] + 2.2 + .35 * np.sin(P[:, 1] * 1.4) + .12 * (P[:, 1] + 12))
    cut(m, line, "white")
    cut(m, lambda P: np.maximum(P[:, 2] + 1.7, np.maximum(P[:, 1] - 1.5, -25.6 - P[:, 1])), "_z", "white")
    for x in np.linspace(-3.7, 3.7, 8): # sulcos da garganta
        stripe(m, lambda P, x=x: P[:, 0] - x * np.interp(P[:, 1], [-27, -20, -8, 2], [.45, .85, 1, .75]), .11, "groove", "_z")
    m.G = ["white" if g == "_z" else g for g in m.G]
    rng = np.random.default_rng(4); f = lambda q: body(q[None])[0]
    def bumps(group, zone, n, r0, r1):
        got = 0
        while got < n:
            q = V(rng.uniform(-4, 4), rng.uniform(-27, -15), rng.uniform(-5, 4.5))
            if abs(f(q)) < .06 and zone(q): m.merge(pill(q, (rng.uniform(r0, r1) * 2,) * 3, group, 2, (7, 4))); got += 1
    bumps("base", lambda q: q[2] > 1.5, 24, .24, .44); bumps("white", lambda q: -2.6 < q[2] < .1, 22, .22, .4)
    for s in (-1, 1): m.merge(pill((s * 5.5, -12.8, -.45), (.5, .75, .7), "eye", 2, (12, 8)))
    def flip(p): # nadadeira peitoral comprida, com a borda da frente ondulada
        edge = [(-.8, -1.7), (3, -2.1), (6, -1.7), (9, -1.9), (12, -1.1), (15.2, .9), (16.4, 3), (15, 3.2), (11, 2.7), (6, 2.5), (-.8, 2)]
        return fin(p, smooth_poly(edge, 2), (0, 0, 0), (1, 0, 0), (0, 1, 0), .55, 1.6, -.004)
    fl = part(flip, (-1.6, -3, -2.2), (17.4, 4.2, 1.2), .3, 640); cut(fl, lambda P: np.minimum(P[:, 2] + .1 + .004 * P[:, 0] ** 2, P[:, 1] + 1.25 - .012 * np.maximum(P[:, 0] - 6, 0) ** 2 + .16 * np.sin(P[:, 0] * 2.1)), "white")
    fr = Mesh(); fr.P = [p * V(-1, 1, 1) for p in fl.P]; fr.N = [n * V(-1, 1, 1) for n in fl.N]; fr.T = [(a, c, b) for a, b, c in fl.T]; fr.G = list(fl.G)
    def tail(p):
        d = smax(body0(p), -(p[:, 1] - CUT + .8), .2)
        for s in (-1, 1): d = smin(d, fin(p, smooth_poly([(-1, -1.6), (3, -.9), (7.4, 1.2), (10.6, 4.6), (9.6, 5.4), (6.4, 4.2), (2.6, 4.6), (-.8, 3.2)], 2), (0, 23.2, .85), (s, 0, .06), (0, 1, 0), .5, 1.6, .006), .9)
        return d
    t = part(tail, (-12, CUT - 2, -4), (12, 30, 4.6), .42, 1300); cut(t, lambda P: np.where(P[:, 1] < 17, line(P) + .6, 9), "white")
    c = {"base": (36, 62, 112), "white": (222, 228, 234), "groove": (140, 154, 172), "eye": (22, 20, 24)}; at = (4.6, -9.6, -2.6)
    return [("Body", m, c, light(.8, .34)), ("Tail", move(t, (0, CUT, .6)), c, light(.8, .34)), ("FinL", fl, c, light(.8, .34)), ("FinR", fr, c, light(.8, .34))], {"Tail": (0, CUT, .6), "FinL": at, "FinR": (-at[0], at[1], at[2])}, (-46, -64, -14), 27

# ================================================================ PEIXES
def palhaco():
    def body(p):
        d = ellipsoid(p, (0, -.2, 0), (.62, 1.75, 1.02)); d = smin(d, cone(p, (0, .9, 0), (0, 1.7, 0), .55, .3), .35)
        for pts, o, v in (([(-1.1, -.2), (.1, -.2), (.1, .5), (-.5, .75), (-1, .4)], (0, .1, .85), 1), ([(-.3, -.2), (.9, -.3), (1, .35), (.5, .72), (-.1, .5)], (0, .5, .72), 1), ([(-.3, -.2), (.7, -.2), (.8, .5), (.2, .6)], (0, .6, -.72), -1), ([(-.3, -.2), (.4, -.2), (.4, .7), (-.1, .7)], (0, -.5, -.85), -1)):
            d = smin(d, fin(p, smooth_poly(pts, 2), o, (0, 1, 0), (0, 0, v), .13, .3), .12)
        for s in (-1, 1): d = smin(d, fin(p, smooth_poly([(-.1, -.3), (.6, -.45), (1, .1), (.6, .55), (-.1, .3)], 2), (s * .5, -.35, -.25), (s * .55, .75, -.2), (0, .2, 1), .07, .3), .08)
        return smax(d, p[:, 1] - 1.6, .05)
    m = part(body, (-1.4, -2.1, -1.9), (1.4, 1.8, 1.9), .07, 1000); edge = np.array(m.P)
    body_d = lambda P: ellipsoid(P, (0, -.2, 0), (.62, 1.75, 1.02))
    for y, w in ((-.95, .19), (.15, .22), (1.3, .13)):
        f = lambda P, y=y: P[:, 1] - y - .16 * np.cos(P[:, 2] * 1.8)
        stripe(m, f, w + .06, "black", "base"); stripe(m, f, w, "band", "black")
    cut(m, lambda P: 1.4 - np.abs(P[:, 2]) - .1 * np.abs(P[:, 1]), "black")
    for s in (-1, 1): m.merge(pill((s * .44, -1.34, .2), (.16, .3, .3), "eye", 2, (10, 6)))
    t = part(lambda p: fin(p, smooth_poly([(-.3, -.26), (.35, -.62), (.95, -.66), (1.1, 0), (.95, .66), (.35, .62), (-.3, .26)], 2), (0, 0, 0), (0, 1, 0), (0, 0, 1), .1, .4), (-.3, -.5, -.9), (.3, 1.3, .9), .085, 90)
    cut(t, lambda P: .78 - P[:, 1], "black"); c = {"base": (250, 118, 22), "band": (250, 248, 244), "black": (28, 26, 36), "eye": (24, 22, 28)}
    return [("Body", m, c, light(.88, .24)), ("Tail", t, c, light(.88, .24))], {"Tail": (0, 1.5, 0)}, (-5, -5.4, 1.6), 0

def cirurgiao():
    def body(p):
        d = ellipsoid(p, (0, -.1, 0), (.5, 1.75, 1.18)); d = smin(d, cone(p, (0, 1.2, 0), (0, 1.75, 0), .4, .24), .3)
        for v in (1, -1): d = smin(d, fin(p, smooth_poly([(-1.3, -.4), (.2, -.2), (1.35, -.6), (1.5, .1), (.5, .5), (-.8, .4)], 2), (0, .15, v * 1.05), (0, 1, 0), (0, 0, v), .08, .3), .15)
        return smax(d, p[:, 1] - 1.68, .05)
    m = part(body, (-.9, -2.1, -1.8), (.9, 1.9, 1.8), .085, 560)
    cut(m, lambda P: np.maximum(ellipsoid(P, (0, .25, .32), (3, 1.45, .62)), -ellipsoid(P, (0, .35, .1), (3, .62, .3))), "black"); cut(m, lambda P: np.maximum(1.42 - np.abs(P[:, 2]), -P[:, 1] - 1.2), "black")
    for s in (-1, 1):
        m.merge(pill((s * .3, -1.36, .24), (.2, .28, .28), "black", 2, (10, 6))); f = part(lambda p, s=s: fin(p, smooth_poly([(-.1, -.2), (.7, -.35), (.95, .1), (.5, .35), (-.1, .2)], 2), (s * .44, -.25, -.1), (s * .5, .8, -.15), (0, .1, 1), .06, .25), (-1.2, -.7, -.8), (1.2, .9, .6), .045, 60); f.G = ["yellow"] * len(f.G); m.merge(f)
    t = part(lambda p: fin(p, smooth_poly([(-.3, -.2), (.5, -.75), (1.1, -.95), (.85, 0), (1.1, .95), (.5, .75), (-.3, .2)], 2), (0, 0, 0), (0, 1, 0), (0, 0, 1), .09, .4), (-.3, -.5, -1.1), (.3, 1.3, 1.1), .085, 90); t.G = ["yellow"] * len(t.G)
    cut(t, lambda P: .8 * P[:, 1] + .12 - np.abs(P[:, 2]), "yellow"); cut(t, lambda P: .8 * P[:, 1] - np.abs(P[:, 2]) + .02 + 9 * (P[:, 1] < .1), "yellow")
    c = {"base": (36, 72, 226), "black": (16, 18, 52), "yellow": (250, 222, 40)}
    return [("Body", m, c, light(.86, .28)), ("Tail", t, c, light(.86, .28))], {"Tail": (0, 1.6, 0)}, (-5, -5.4, 1.6), 0

# ================================================================ TARTARUGA-VERDE (casco de 9 studs)
def tartaruga():
    shell = lambda p: smax(smin(ellipsoid(p, (0, .2, -.2), (3.75, 4.7, 2.5)), 9 + 0 * p[:, 0], .1), -(p[:, 2] + .35), .5)
    def body(p):
        d = smin(ellipsoid(p, (0, .1, -.35), (3.2, 4.2, .95)), cone(p, (0, -3.6, -.1), (0, -5.3, .35), 1.0, .8), .5)
        d = smin(d, ellipsoid(p, (0, -6.05, .55), (.92, 1.25, .98)), .4); d = smin(d, cone(p, (0, -6.7, .3), (0, -7.05, .15), .55, .35), .3)
        return smin(d, cone(p, (0, 4.2, -.3), (0, 5, -.45), .35, .12), .2)
    m = part(body, (-3.8, -7.8, -1.7), (3.8, 5.5, 2), .19, 1500)
    ang = [(0, y) for y in (-2.9, -1.1, .9, 2.9)]; seeds = [V(0, y, 2) for _, y in ang] + [V(s * 2.05, y, 1.3) for s in (-1, 1) for y in (-2.1, -.1, 1.9)] # placas do casco
    rim = [V(3.9 * math.sin(a), .2 + 4.85 * math.cos(a), -.2) for a in np.linspace(0, 2 * math.pi, 22, endpoint=False)]
    c = part(shell, (-4.2, -5, -.8), (4.2, 5.4, 2.8), .19, 3800); S = np.array(seeds + rim); c.G = ["line"] * len(c.G); scales(c, S, .075, "plate", "line"); m.merge(c)
    hs = [V(x, y, z) for x, y, z in ((0, -6.3, 1.5), (.6, -5.6, 1.3), (-.6, -5.6, 1.3), (0, -5.1, 1.4), (.85, -5.2, .8), (-.85, -5.2, .8), (.4, -6.8, 1.1), (-.4, -6.8, 1.1), (.9, -4.7, .4), (-.9, -4.7, .4))]
    cut(m, lambda P: np.maximum(P[:, 1] + 4.2, 1.15 + .25 * (P[:, 1] + 6) - P[:, 2]), "_h", "base"); scales(m, hs, .05, "brown", "_h"); m.G = ["base" if g == "_h" else g for g in m.G]
    for s in (-1, 1): m.merge(pill((s * .78, -6.35, .6), (.34, .52, .46), "eye", 2, (12, 8)))
    rng = np.random.default_rng(6)
    def flipper(pts, size, target, n):
        f = part(lambda p: fin(p, smooth_poly(pts, 2), (0, 0, 0), (1, 0, 0), (0, 1, 0), .3, .9, -.02), (-1, -2.4, -1.6), size, .15, target); Q = []
        while len(Q) < n:
            q = V(rng.uniform(.5, size[0] - .5), rng.uniform(-1.4, size[1] - .5), 0)
            if poly2(np.array([q[0]]), np.array([q[1]]), pts)[0] < -.05 and all(np.linalg.norm(q - k) > .52 for k in Q): Q.append(q)
        cut(f, lambda P: np.maximum(.5 - P[:, 0], -.02 * P[:, 0] ** 2 - P[:, 2]), "_h", "base"); scales(f, Q, .05, "brown", "_h", 0); f.G = ["base" if g == "_h" else g for g in f.G]; return f
    mir = lambda f: (lambda g: (setattr(g, "P", [p * V(-1, 1, 1) for p in f.P]), setattr(g, "N", [n * V(-1, 1, 1) for n in f.N]), setattr(g, "T", [(a, c, b) for a, b, c in f.T]), setattr(g, "G", list(f.G)), g)[-1])(Mesh())
    a = flipper([(-.4, -1), (1.6, -1.3), (3.6, -.4), (5.6, 1.6), (5.9, 2.6), (5, 2.7), (3, 1.4), (1.2, .9), (-.4, .8)], (6.6, 3.4, .8), 620, 24); b = flipper([(-.3, -.6), (1.2, -.6), (2.5, .4), (2.6, 1.3), (1.4, 1.2), (-.3, .6)], (3.2, 2, .8), 240, 7)
    col = {"base": (142, 178, 112), "brown": (112, 80, 56), "plate": (92, 104, 40), "line": (178, 208, 124), "eye": (24, 26, 48)}
    def shade(p, n, g):
        if g == "plate":
            d = np.linalg.norm(S - p, axis=1).min(); k = min(1, d / 1.5); q = math.sin(math.atan2(p[0], p[1]) * 26) * .08 # verde no meio, marrom perto da divisa
            return (np.array([.95, 1.2, .9]) * (1 - k) + np.array([1.12, .74, .82]) * k) * (.86 + .24 * max(0, n[2]) + q)
        return .84 + .26 * max(0, n[2])
    fa, fb = (3.0, -2.9, -.35), (2.5, 3.2, -.4)
    return [("Body", m, col, shade), ("FinL", a, col, shade), ("FinR", mir(a), col, shade), ("LegL", b, col, shade), ("LegR", mir(b), col, shade)], {"FinL": fa, "FinR": (-fa[0], fa[1], fa[2]), "LegL": fb, "LegR": (-fb[0], fb[1], fb[2])}, (-13, -17, 9), 0

ALL = {"Tubarao": tubarao, "Polvo": polvo, "Baleia": baleia, "Palhaco": palhaco, "Cirurgiao": cirurgiao, "Tartaruga": tartaruga}
if __name__ == "__main__":
    reset(); name = sys.argv[2]; pieces, joints, cam, mid = ALL[name]()
    export(name, pieces, sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 3:
        items = []
        for n, m, c, sh in pieces:
            at = joints.get(n)
            if isinstance(at, list): items += [(m, c, sh, M) for M in at]
            else:
                M = np.eye(4); M[:3, 3] = at or (0, 0, 0); items.append((m, c, sh, M))
        photo(items, sys.argv[3], cam, (0, 1 if name == "Tubarao" else 0, 3.4 if name == "Polvo" else 0), 50)
