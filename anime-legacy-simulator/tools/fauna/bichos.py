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
def thin(m, f, w, zone, g, of): # risco fino |f| < w dentro da zona, inteiro mesmo onde os triângulos são grandes
    cut(m, lambda P: np.maximum(f(P) - w, zone(P)), "_t", (of,)); cut(m, lambda P: f(P) + w, of, ("_t",)); m.G = [g if x == "_t" else x for x in m.G]
def scales(m, seeds, w, g, of, flat=1): # cada semente vira uma placa; o que sobra é a divisa
    Q = np.array(seeds)
    for i in range(len(Q)):
        def f(P):
            d = np.linalg.norm(P[:, None] * V(1, 1, flat) - Q[None], axis=2); own = d[:, i].copy(); d[:, i] = 1e9; return (own - d.min(1)) / 2 + w
        cut(m, f, g, of)
def move(m, at): m.P = [p - np.array(at, float) for p in m.P]; return m
def balls(m, spots, group):
    for c, r in spots: m.merge(pill(c, (r * 2,) * 3, group, 2, (8, 5)))
def grad(f, q, e=.05): g = V(*[f((q + e * d)[None])[0] - f((q - e * d)[None])[0] for d in np.eye(3)]); return g / (np.linalg.norm(g) or 1)
def snap(f, q): # leva o ponto q até a pele
    for _ in range(14): q = q - grad(f, q) * f(q[None])[0] * .9
    return q
def mirror(f): g = Mesh(); g.P = [p * V(-1, 1, 1) for p in f.P]; g.N = [n * V(-1, 1, 1) for n in f.N]; g.T = [(a, c, b) for a, b, c in f.T]; g.G = list(f.G); return g
def light(k=.86, up=.24): return lambda p, n, g: k + up * max(0, n[2]) - .06 * max(0, -n[2])

# ================================================================ TUBARÃO-BRANCO (30 studs)
def tubarao():
    CUT = 6.2; ZM = -.75; HINGE = (0, -8.1, -1.15) # onde o rabo dobra, altura da boca, dobradiça da mandíbula
    def torso(p):
        y = p[:, 1]
        r = np.interp(y, [-15.2, -14.6, -13.4, -11, -7.5, -3, 1, 5, 9, 12.2, 14], [.1, .38, .92, 1.88, 2.72, 3.1, 2.95, 2.25, 1.25, .66, .5]); cz = np.interp(y, [-15, -10, -3, 6, 14], [.5, .25, 0, .25, .55])
        d = (np.hypot(p[:, 0] / .92, (p[:, 2] - cz) / 1.06) - r) * .85
        return smax(d, np.abs(y + .5) - 14.5, .6)
    bowl = lambda p, g=0: ellipsoid(p, (0, -8.6, ZM), (1.98 + g, 4.3 + g, 1.62 + g))
    under = lambda p: np.maximum(p[:, 1] + 7.9, p[:, 2] - ZM) # parte da cabeça que virou mandíbula
    roof = lambda p, g=0: ellipsoid(p, (0, -8.3, ZM), (1.46 + g, 3.95 + g, 1.0 + g)) # céu da boca
    pit = lambda p, g=0: ellipsoid(p, (0, -8.3, ZM + .12), (1.4 + g, 3.74 + g, 1.12 + g)) # fundo da mandíbula
    GILLS = [(-7.15 + i * .5, 1.45 - i * .06) for i in range(5)]
    def body(p):
        d = torso(p); x = np.abs(p[:, 0]); d = d - .1 * np.exp(-((x - 1.35) / .55) ** 2 - ((p[:, 1] + 12) / 1.1) ** 2 - ((p[:, 2] - 1.15) / .3) ** 2) # sobrancelha
        d = smin(d, fin(p, smooth_poly([(-3.4, -1), (2.9, -1), (1.5, 1.2), (1.15, 2.6), (1.6, 4.3), (2.7, 6.3), (1.9, 6.9), (-.1, 4.7)], 2), (0, -1.4, 2.6), (0, 1, 0), (0, 0, 1), .34, 1.3, rim=.15), .6)
        d = smin(d, fin(p, smooth_poly([(-.8, -.4), (.8, -.4), (.55, .4), (1.1, 1.15), (.4, 1.15)], 2), (0, 8.4, 1.6), (0, 1, 0), (0, 0, 1), .16, .5, rim=.35), .3)
        for s in (-1, 1):
            d = smin(d, fin(p, smooth_poly([(-.4, -1.5), (3.2, -.9), (7.8, 2.6), (8.7, 4.5), (7.6, 4.3), (5.2, 2.5), (3, 1.7), (1.6, 1.9), (-.4, 1.7)], 2), (s * 1.9, -4.2, -1.5), (s * .9, .16, -.42), (0, 1, 0), .46, 1.5, rim=.15), .5)
            d = smin(d, fin(p, smooth_poly([(-.3, -.8), (1.6, .2), (1.9, 1.5), (1, .95), (-.3, .9)], 2), (s * .9, 5.2, -1.2), (s * .72, .2, -.7), (0, 1, 0), .18, .6, rim=.35), .3)
        for y, h in GILLS: # guelras escavadas
            d = d + .15 * np.exp(-((p[:, 1] - y - .1 * (p[:, 2] - .3) ** 2) / .12) ** 2) * np.clip((h - np.abs(p[:, 2] - .1)) / .3, 0, 1) * (x > 1.4) * (x < 3.4)
        d = d + .035 * np.exp(-((p[:, 2] - .75) / .1) ** 2) * (x > 1.2) * (p[:, 1] > -5) # linha lateral
        d = smax(d, -(np.sqrt((x - .78) ** 2 * .6 + (p[:, 1] + 13.75) ** 2 + (p[:, 2] + .12) ** 2) - .15), .08) # narinas
        d = smax(d, -under(p), .14); d = smax(d, -roof(p), .1)
        return smax(d, p[:, 1] - CUT - .5, .1)
    m = part(body, (-10.2, -15.8, -6), (10.2, 7.2, 10), .17, 6600)
    line = lambda P: P[:, 2] + .55 + (.1 * np.sin(P[:, 1] * 2.3) + .16 * np.sin(P[:, 1] * 5.1 + 1) + .05 * np.sin(P[:, 1] * 13)) * np.clip((P[:, 1] + 12.8) / 1.5, 0, 1) - np.interp(P[:, 1], [-15.2, -14.4, -12.6, -11, -8, 0, 7], [.5, .5, .45, .45, .1, -.6, -.55])
    cut(m, lambda P: line(P) + np.where(P[:, 1] < 3.6, 1.6 * np.maximum(np.abs(P[:, 0]) - 2.5, 0), 0), "white")
    cut(m, lambda P: np.minimum(roof(P, .05), np.maximum(np.maximum(np.abs(P[:, 1] + 7.95) - .3, P[:, 2] - ZM + .06), torso(P) + .12)), "gum")
    for y, h in GILLS: [thin(m, lambda P: P[:, 1] - y - .1 * (P[:, 2] - .3) ** 2, .055, lambda P: np.maximum(np.abs(P[:, 2] - .1) - h + .1, 1.5 - np.abs(P[:, 0])), "slit", g) for g in ("base", "white")]
    for y0, z0, a, n in ((-1.2, 1.2, .5, 1.1), (-.7, 1.05, .5, .9), (-.3, 1.0, .55, .6), (2.6, .5, -.35, .8), (-10.2, 1.5, .8, .45)): # cicatrizes finas
        ca, sa = math.cos(a), math.sin(a); thin(m, lambda P: (P[:, 2] - z0) * ca - (P[:, 1] - y0) * sa, .035, lambda P: np.maximum(np.abs((P[:, 1] - y0) * ca + (P[:, 2] - z0) * sa) - n, .5 - P[:, 0]), "scar", "base")
    rng = np.random.default_rng(2)
    def teeth(mesh, up, rx, ry, z, count, big, lean): # fileira de lâminas triangulares em volta da boca
        for a in np.linspace(-1.42, 1.42, count):
            o = V(math.sin(a) * ry, -math.cos(a) * rx, 0); o /= np.linalg.norm(o); side = V(-o[1], o[0], 0); c = V(rx * math.sin(a), -8.6 - ry * math.cos(a), z); h = big * (1 - .42 * abs(a) / 1.42) * rng.uniform(.88, 1.1); w = h * .36; k = V(0, 0, -up * h)
            P = [c - side * w + k * -.3, c + side * w + k * -.3, c - o * .17 + k * -.3, c + o * .09 + k * .25, c + k + o * lean + side * rng.uniform(-.05, .05)]
            for t in ((0, 1, 3), (1, 4, 3), (4, 0, 3), (1, 2, 4), (2, 0, 4)):
                q = [P[i] for i in t]; f = np.cross(q[1] - q[0], q[2] - q[0]); f /= np.linalg.norm(f) or 1
                if f @ (sum(q) / 3 - (c + k * .2 - o * .03)) < 0: q = [q[0], q[2], q[1]]; f = -f
                mesh.add(q, [f] * 3, [(0, 1, 2)], "tooth")
    teeth(m, 1, 1.66, 4.02, ZM + .1, 21, .66, .02); teeth(m, 1, 1.42, 3.66, ZM + .22, 15, .5, -.1)
    for s in (-1, 1):
        at = V(s * 1.5, -11.75, .72); out = V(s * .93, -.32, .12)
        ring(m, at, out, [(-.1, .5, "lid"), (.16, .43, "lid"), (.17, .36, "lid"), (.02, .33, "lid")], 16); eyeball(m, at - out * .06, out, .33, .82, .62)
    # mandíbula: peça própria, com gengiva, língua e dentes
    def jaw(p):
        d = smax(bowl(p), p[:, 2] - ZM + .02, .16); d = smax(d, -pit(p), .12)
        d = smin(d, np.maximum(ellipsoid(p, (0, -9.1, -1.75), (.86, 2.5, .42)), bowl(p, -.1)), .16) # língua
        d = d + .05 * np.exp(-((ellipsoid(p, (0, -8.6, ZM), (1.98, 4.3, 1.2)) ) / .1) ** 2) * (p[:, 2] < -1) # dobra do lábio
        return smax(d, p[:, 1] + 7.2, .1)
    j = part(jaw, (-2.4, -13.4, -2.8), (2.4, -6.9, -.4), .1, 2600); j.G = ["white"] * len(j.G); cut(j, lambda P: pit(P, .07), "gum"); cut(j, lambda P: np.maximum(ellipsoid(P, (0, -9.1, -1.75), (.8, 2.42, .5)), -1.7 - P[:, 2]), "tongue", ("gum",))
    teeth(j, -1, 1.56, 3.9, ZM - .1, 19, .52, .1); teeth(j, -1, 1.36, 3.58, ZM - .26, 13, .4, 0)
    def tail(p):
        d = smax(torso(p), -(p[:, 1] - CUT + .5), .1)
        d = smin(d, ellipsoid(p, (0, 12.4, .55), (1.12, 2, .24)), .4) # quilha
        return smin(d, fin(p, smooth_poly([(-1.4, 0), (.4, 2.1), (3.2, 7), (4.2, 7.5), (4, 6.6), (3.55, 6.1), (3.3, 5), (2.2, 2), (1.5, -.1), (2.1, -2.9), (2.8, -5.1), (1.7, -4.7), (0, -2.1)], 2), (0, 13.4, .55), (0, 1, 0), (0, 0, 1), .38, 1.1, rim=.15), .5)
    t = part(tail, (-2.6, CUT - 1.4, -5.8), (2.6, 18.6, 9.4), .17, 2200); cut(t, lambda P: line(P) + np.where(P[:, 1] > 11.5, 9, .35), "white")
    c = {"base": (92, 112, 130), "white": (232, 235, 238), "gum": (150, 34, 50), "tongue": (206, 104, 112), "slit": (34, 44, 56), "scar": (148, 164, 178), "tooth": (252, 250, 240), "lid": (62, 78, 94), "rim": (18, 20, 26), "iris": (44, 50, 62), "pupil": (8, 9, 12), "glint": (255, 255, 255)}
    def shade(p, n, g):
        if g in ("base", "scar"):
            tip = max(0, abs(p[0]) - 6.4) * .1 + max(0, p[2] - 7) * .08 # pontas das nadadeiras mais escuras
            return .88 + .26 * max(0, n[2]) + .07 * noise(p, .8) + .05 * noise(p, 2.7) - .14 * max(0, min(1, (p[2] - .6) / 2.4)) - min(.3, tip)
        if g == "white": return .9 + .1 * max(0, n[2]) + .035 * noise(p, 1.7) - .1 * max(0, min(1, (p[2] + 1.2) / 1.4))
        if g == "gum": return .5 + .6 * max(0, min(1, (-p[1] - 8) / 4)) # garganta escura
        return 1
    return [("Body", m, c, shade), ("Jaw", move(j, HINGE), c, lambda p, n, g: shade(p + V(*HINGE), n, g)), ("Tail", move(t, (0, CUT, .3)), c, lambda p, n, g: shade(p + V(0, CUT, .3), n, g))], {"Tail": (0, CUT, .3), "Jaw": HINGE}, (-20, -31, -2), 14

# ================================================================ POLVO (manto + gomo dos braços)
def polvo():
    rng = np.random.default_rng(9); bumps = []
    def head0(p):
        d = ellipsoid(p, (0, 1.6, 7.4), (3.1, 3.5, 4.2), (-18, 0, 0)); d = smin(d, cone(p, (0, .1, 4.4), (0, 0, .8), 2.1, 2.5), 1.2)
        d = smin(d, ellipsoid(p, (0, 0, .9), (3.7, 3.7, 1.25)), 1.1) # membrana entre os braços
        for s in (-1, 1):
            d = smin(d, ellipsoid(p, (s * 1.75, -1.35, 4.35), (1.05, 1.15, 1.15)), .5)
            d = smin(d, cone(p, (s * 1.75, -1.0, 5.1), (s * 2.05, -1.05, 5.85), .42, .13), .35) # chifrinho em cima do olho
        for k in range(8):
            b = math.radians(22.5 + 45 * k); o = V(math.sin(b), -math.cos(b), 0); d = smin(d, cone(p, o * 1.2 + V(0, 0, 1.4), o * 3.35 + V(0, 0, .22), 1.2, .8), .9)
        return smax(d, -(p[:, 2] + 1.1), .3)
    while len(bumps) < 70: # verruguinhas da pele
        q = V(rng.uniform(-3.4, 3.4), rng.uniform(-3, 5.4), rng.uniform(4.6, 11.8)); q = snap(head0, q)
        if (q[1] < -.6 and q[2] < 6.2) or any(np.linalg.norm(q - c) < .62 for c, _ in bumps): continue
        bumps.append((q, rng.uniform(.1, .24)))
    C = np.array([c for c, _ in bumps]); K = np.array([k for _, k in bumps])
    def head(p):
        d = head0(p)
        for i in range(0, len(C), 10): d = d - (K[i:i + 10] * np.exp(-((p[:, None] - C[i:i + 10]) ** 2).sum(2) / (K[i:i + 10] * 1.5) ** 2)).sum(1) * .8
        for s in (-1, 1): d = smin(d, np.maximum(cone(p, (s * 1.9, .9, 3.1), (s * 2.9, .1, 2.7), .62, .46), -cone(p, (s * 2.5, .4, 2.85), (s * 3.6, -.4, 2.4), .2, .36)), .3) # sifão
        return d + .045 * np.sin(p[:, 2] * 7 + 1.2 * np.sin(p[:, 0] * 2)) * np.exp(-((p[:, 2] - 3.3) / .6) ** 2) # rugas do pescoço
    m = part(head, (-5.4, -5.4, -1.8), (5.4, 6.4, 12.8), .16, 6400)
    edge = lambda P: P[:, 2] - 2.35 + .22 * np.sin(np.arctan2(P[:, 1], P[:, 0]) * 8) + .08 * np.sin(np.arctan2(P[:, 1], P[:, 0]) * 21)
    cut(m, lambda P: edge(P) - .32, "neck"); cut(m, edge, "arm")
    spots = []
    while len(spots) < 40: # manchas claras e escuras do manto
        q = snap(head0, V(rng.uniform(-3.4, 3.4), rng.uniform(-3, 5.4), rng.uniform(5.6, 11.8)))
        if all(np.linalg.norm(q - c) > r + .5 for c, r in spots): spots.append((q, rng.uniform(.28, .62)))
    for i, (q, r) in enumerate(spots): # manchas redondas, um pouco altas
        r *= .72; ring(m, q, grad(head0, q), [(-.12, r * 1.06, x := "pale" if i % 3 == 0 else "dark"), (.07, r, x), (.13, r * .6, x), (.15, .001, x)], 11)
    for s in (-1, 1):
        at = V(s * 2.18, -2.0, 4.42); out = V(s * .72, -.68, .1); ring(m, at, out, [(-.1, .86, "lid"), (.3, .74, "lid"), (.4, .62, "lid"), (.24, .55, "lid")], 18)
        eyeball(m, at - out * .06, out, .62, .84, .74, .36, (20, 14))
    L = 1.095; R0 = .95; Q = .905
    def seg(sides, tip=False):
        r1 = .16 if tip else R0 * Q; g = part(lambda p: cone(p, (0, 0, 0), (0, -L * (2.6 if tip else 1), 0), R0, r1), (-1.2, -3.6, -1.2), (1.2, 1.2, 1.2), .12, 150)
        g.N = [n if tip and p[1] < -L * 2.5 else (lambda q: q / (np.linalg.norm(q) or 1))(p * V(1, 0, 1)) for p, n in zip(g.P, g.N)] # brilho contínuo de um gomo para o outro
        cut(g, lambda P: P[:, 2] + .34, "under");
        for k in range(3 if tip else 1):
            y = L * (.5 + k * .8); r = R0 + (r1 - R0) * y / (L * (2.6 if tip else 1)); q = .3 * r / R0
            for s in (-1, 1):
                n = V(s * .42, 0, -.91); c = V(0, -y, 0) + n * r * .97; ring(g, c, n, [(-.06, q * 1.05, "sucker"), (.1, q, "sucker"), (.05, .001, "cup")], sides)
        return g
    c = {"base": (222, 98, 40), "dark": (182, 66, 34), "pale": (246, 146, 74), "neck": (168, 54, 42), "arm": (126, 32, 52), "edge": (160, 58, 58), "under": (250, 178, 104), "sucker": (255, 214, 162), "cup": (214, 128, 84), "lid": (196, 78, 36), "rim": (70, 26, 22), "iris": (252, 194, 48), "pupil": (22, 12, 16), "glint": (255, 255, 255)}
    pose = []; tips = []
    for k in range(8):
        b = 22.5 + 45 * k; M = np.eye(4); M[:3, :3] = rot(0, 0, b); M[:3, 3] = (math.sin(math.radians(b)) * 2.7, -math.cos(math.radians(b)) * 2.7, .3)
        turn = np.interp(np.arange(14) * 10 / 14, range(12), [-16, -8, 8, 22, 26, 22, 14, 0, -20, -36, -42, -42] if k % 2 else [-8, 0, 8, 12, 14, 18, 22, 28, 32, 34, 36, 36]) * 10 / 14
        for i in range(14):
            J = np.eye(4); J[:3, :3] = rot(-turn[i], 0, 0); M = M @ J; Z = np.eye(4) * Q ** i; Z[3, 3] = 1; (tips if i == 13 else pose).append(M @ Z); T = np.eye(4); T[1, 3] = -L * Q ** i; M = M @ T
    def shade(p, n, g):
        if g in ("edge", "under", "sucker", "cup", "arm"): return .84 + .28 * max(0, n[2]) + (.05 * noise(p, 1.6) if g == "arm" and p[2] > .8 else 0)
        if g in ("base", "dark", "pale"): return .8 + .3 * max(0, n[2]) + .1 * math.sin(math.atan2(p[0], p[1] - 1.5) * 9) * max(0, 1 - n[2]) * .6 + .06 * noise(p, 1.9) + .012 * (p[2] - 7)
        return 1
    ac = {**c, "base": c["arm"]}; top = lambda p, n, g: .84 + .26 * max(0, n[2]) if g != "cup" else 1
    return [("Body", m, c, shade), ("Arm", seg(7), ac, top), ("Tip", seg(6, True), ac, top)], {"Arm": pose, "Tip": tips}, (-17, -37, 15), 3.4

# ================================================================ BALEIA-JUBARTE (58 studs)
def baleia():
    CUT = 9
    def body0(p):
        y = p[:, 1]; w = np.interp(y, [-28, -27.4, -26, -21, -13, -5, 3, 10, 17, 22, 25], [.7, 1.6, 2.7, 4.4, 5.4, 5.6, 4.8, 3.3, 1.9, 1.15, .9]); top = np.interp(y, [-28, -25, -18, -6, 4, 14, 24], [.4, 1.3, 2.9, 4.3, 3.9, 2.8, 1.5]); bot = np.interp(y, [-28, -26, -20, -12, -4, 5, 14, 24], [-1, -2.5, -4.9, -6, -5.2, -3, -.9, .15])
        c, h = (top + bot) / 2, (top - bot) / 2; return smax((np.hypot(p[:, 0] / w, (p[:, 2] - c) / h) - 1) * np.minimum(w, h) * .8, np.abs(y + 1.4) - 26.2, 1)
    lip = lambda P: np.interp(P[:, 1], [-28, -24, -18, -14.5, -12.4, -11], [.3, .55, 1.15, .7, -.7, -1.5])
    GR = np.linspace(-3.8, 3.8, 11); spread = lambda P: np.interp(P[:, 1], [-27, -20, -8, 2], [.42, .85, 1, .75])
    def body(p):
        d = body0(p); x = np.abs(p[:, 0]); d = smin(d, fin(p, smooth_poly([(-2.6, -.6), (1.9, -.6), (2.2, 1.8), (1.3, 1.9)], 2), (0, 7.4, 3.4), (0, 1, 0), (0, 0, 1), .45, 1), .8)
        d = d + .24 * np.exp(-((p[:, 2] - lip(p)) / .17) ** 2) * np.clip((-11.2 - p[:, 1]) / 1.4, 0, 1) - .16 * np.exp(-((p[:, 2] - lip(p) + .55) / .3) ** 2) * np.clip((-11.5 - p[:, 1]) / 2, 0, 1) # boca e lábio de baixo
        for s in (-1, 1):
            d = smin(d, ellipsoid(p, (s * 4.95, -12.6, -.35), (.8, 1.25, .95)), .5); d = smax(d, -ellipsoid(p, (s * 5.95, -12.8, -.35), (.5, .62, .42)), .16)
            d = smin(d, cone(p, (s * .42, -15.2, 3.35), (s * .62, -13.4, 3.7), .3, .42), .4) # respiro
            d = smax(d, -ellipsoid(p, (s * .34, -14.1, 4.02), (.12, .62, .3), (0, 0, -s * 12)), .1)
        d = d - .22 * np.exp(-(x / .3) ** 2) * (p[:, 2] > 1) * np.clip((-15.5 - p[:, 1]) / 2, 0, 1) # quilha da cabeça
        for y, k in ((10.2, .3), (11.8, .26), (13.4, .2)): d = smin(d, ellipsoid(p, (0, y, np.interp(y, [4, 14], [3.9, 2.8]) + .05), (.35, .62, k + .1)), .5) # nós depois da barbatana
        return smax(d, p[:, 1] - CUT - .8, .2)
    m = part(body, (-7, -28.6, -7.4), (7, CUT + 1.8, 7), .25, 4600)
    line = lambda P: np.where(P[:, 1] < -11.8, P[:, 2] - lip(P), P[:, 2] + 1.6 + .5 * np.sin(P[:, 1] * 1.1) + .18 * np.sin(P[:, 1] * 3.1) + .15 * (P[:, 1] + 11.8))
    cut(m, line, "white")
    cut(m, lambda P: np.maximum(np.maximum(P[:, 2] + 1.95 + .3 * np.sin(P[:, 1] * .9), -25.8 - P[:, 1]), P[:, 1] - 1.6 + .25 * np.abs(P[:, 0])), "_z", ("white",))
    for x in GR: # sulcos da garganta: fundo escuro com a borda clara
        stripe(m, lambda P: P[:, 0] - x * spread(P), .1, "groove", "_z")
    m.G = ["white" if g == "_z" else g for g in m.G]
    rng = np.random.default_rng(4)
    for x0, zs, n in ((0, 1, 7), (1.1, 1, 8), (2.3, 1, 8), (3.3, 1, 6)): # calombos em fileiras na cabeça
        for s in ((-1, 1) if x0 else (1,)):
            for y in np.linspace(-26.4, -16.6, n):
                t = (y + 28) / 12; q = snap(body, V(s * x0 * (.45 + .6 * t) + rng.uniform(-.1, .1), y + rng.uniform(-.35, .35), 3.4)); r = rng.uniform(.24, .4)
                if q[2] > lip(q[None])[0] + .5: m.merge(pill(q, (r * 2.1, r * 2.1, r * 1.7), "bump", 2, (9, 6)))
    for i in range(34): # queixo e lábio com calombos e cracas
        s = 1 if i % 2 else -1; y = rng.uniform(-27.4, -17) if i > 11 else rng.uniform(-27.6, -25.4); q = V(s * 5, y, 0); q[2] = lip(q[None])[0] - rng.uniform(.6, 1.7); q = snap(body, q); n = grad(body, q); r = rng.uniform(.2, .36)
        if i % 3 == 0: ring(m, q, n, [(-.1, r * 1.35, "shell"), (r * .8, r * .85, "shell"), (r * .85, r * .5, "hole"), (r * .3, r * .3, "hole"), (r * .3, .001, "hole")], 9)
        else: m.merge(pill(q, (r * 2,) * 3, "white", 2, (9, 6)))
    for s in (-1, 1):
        eyeball(m, (s * 5.5, -12.8, -.38), (s, -.12, 0), .36, .8, .55, .8); ring(m, (s * 5.42, -12.8, -.38), (s, -.12, 0), [(0, .66, "lid"), (.2, .5, "lid"), (.24, .4, "lid"), (.1, .34, "lid")], 16)
    def scars(mesh, spots):
        for y, z, a, n in spots:
            ca, sa = math.cos(a), math.sin(a); thin(mesh, lambda P: (P[:, 2] - z) * ca - (P[:, 1] - y) * sa, .06, lambda P: np.maximum(np.abs((P[:, 1] - y) * ca + (P[:, 2] - z) * sa) - n, 1.2 - np.abs(P[:, 0])), "scar", "base")
    scars(m, [(-6, 1.6, .3, 1.8), (-5, 1.1, .3, 1.4), (1.5, 1.7, -.4, 1.5), (5, .9, .2, 1.2), (-9, 2.6, -.2, 1)])
    def flip(p): # nadadeira peitoral comprida, com calombos na borda da frente
        edge = [(-.8, -1.7), (1.4, -2.1), (2.4, -1.8), (3.6, -2.35), (4.8, -1.9), (6, -2.2), (7.2, -1.65), (8.6, -2.0), (9.8, -1.45), (11.2, -1.55), (12.4, -.75), (13.8, -.5), (14.8, .7), (16, 1.6), (16.6, 3.1), (15, 3.25), (13, 2.75), (11, 2.85), (9, 2.45), (6, 2.6), (-.8, 2)]
        return fin(p, smooth_poly(edge, 1), (0, 0, 0), (1, 0, 0), (0, 1, 0), .55, 1.6, -.004)
    fl = part(flip, (-1.6, -3, -2.4), (17.6, 4.2, 1.2), .19, 1300); front = lambda P: P[:, 1] + 1.3 - .0125 * np.maximum(P[:, 0] - 5, 0) ** 2 + .22 * np.sin(P[:, 0] * 2.1) + .1 * np.sin(P[:, 0] * 4.7)
    cut(fl, lambda P: np.minimum(P[:, 2] + .1 + .004 * P[:, 0] ** 2, front(P)), "white"); rng2 = np.random.default_rng(8)
    for q in ((4.1, .6), (7.6, 1.4), (9.2, .2), (12, 1.6)): cut(fl, lambda P: np.maximum(np.hypot(P[:, 0] - q[0], (P[:, 1] - q[1]) * 1.6) - .34, -.2 - P[:, 2] - .004 * P[:, 0] ** 2), "scar", ("base",))
    for x in (3.6, 6, 8.6, 11.2, 13.6): # cracas na borda
        y = min((y for y in np.arange(-3, 1, .05) if flip(V(x, y, -.004 * x * x)[None])[0] < 0), default=0); ring(fl, (x, y, -.004 * x * x), (0, -1, .1), [(-.12, .3, "shell"), (.16, .2, "shell"), (.17, .11, "hole"), (.06, .001, "hole")], 8)
    fr = mirror(fl)
    def tail(p):
        d = smax(body0(p), -(p[:, 1] - CUT + .8), .2)
        for s in (-1, 1): d = smin(d, fin(p, smooth_poly([(-1, -1.6), (3, -.9), (7.4, 1.2), (10.8, 4.7), (9.9, 5.4), (8.4, 4.5), (7.2, 4.7), (6, 4.2), (4.8, 4.8), (3.4, 4.5), (2.2, 5), (.9, 4.1), (.1, 2.9), (-.8, 3)], 2), (0, 23.2, .85), (s, 0, .06), (0, 1, 0), .5, 1.6, .006), .7)
        return d - .14 * np.exp(-(p[:, 0] / .3) ** 2) * (p[:, 2] > .5) * (p[:, 1] < 22)
    t = part(tail, (-12, CUT - 2, -4), (12, 30, 4.6), .27, 2300); cut(t, lambda P: np.where(P[:, 1] < 17, line(P) + .3, 9), "white")
    cut(t, lambda P: np.where(P[:, 1] > 22, np.maximum(P[:, 2] - .8 - .006 * P[:, 0] ** 2 - .06 * np.abs(P[:, 0]), np.maximum(1.5 + .5 * np.sin(P[:, 1] * 2) - np.abs(P[:, 0]), P[:, 1] - 26.9 + .5 * np.sin(P[:, 0] * 1.6) - .14 * np.abs(P[:, 0]))), 9), "white", ("base",)) # manchas brancas por baixo da cauda
    scars(t, [(13, 1.6, .2, 1.1), (15, 1.2, -.3, .8)])
    c = {"base": (36, 62, 112), "bump": (46, 74, 126), "scar": (84, 110, 156), "white": (226, 231, 236), "groove": (132, 146, 166), "shell": (214, 206, 186), "hole": (104, 98, 94), "lid": (28, 46, 84), "rim": (24, 22, 26), "iris": (104, 70, 44), "pupil": (10, 9, 12), "glint": (255, 255, 255)}; at = (4.6, -9.6, -2.6)
    def shade(p, n, g):
        if g in ("base", "bump", "scar"): return .8 + .34 * max(0, n[2]) + .07 * noise(p, .5) + .05 * noise(p, 1.7)
        if g == "white": return .86 + .16 * max(0, n[2] + .3) + .05 * noise(p, .9)
        return 1
    return [("Body", m, c, shade), ("Tail", move(t, (0, CUT, .6)), c, shade), ("FinL", fl, c, shade), ("FinR", fr, c, shade)], {"Tail": (0, CUT, .6), "FinL": at, "FinR": (-at[0], at[1], at[2])}, (-46, -64, -14), 27

# ================================================================ PEIXES
def palhaco():
    ray = lambda n, a, b, k=.35: (n, k, a, b) # raios das nadadeiras
    def core(p): d = ellipsoid(p, (0, -.2, 0), (.62, 1.75, 1.02)); d = smin(d, ellipsoid(p, (0, -1.42, -.1), (.42, .5, .56)), .3); return smin(d, cone(p, (0, .9, 0), (0, 1.75, 0), .55, .3), .35)
    def body(p):
        d = core(p); x = np.abs(p[:, 0])
        d = d + .05 * np.exp(-((np.hypot(p[:, 1] + 1.35, p[:, 2] * .9) - .62) / .05) ** 2) * (p[:, 1] > -1.1) * (x > .15) # guelra
        d = d - .03 * np.exp(-((p[:, 1] + 1.9 + .1 * np.abs(p[:, 2] + .1)) / .14) ** 2) * (np.abs(p[:, 2] + .12) < .3) + .11 * np.exp(-((p[:, 2] + .14 - .7 * x * x) / .045) ** 2) * (p[:, 1] < -1.62) # lábios e boca
        for pts, o, v, r in (([(-1.1, -.2), (.1, -.2), (.16, .42), (-.1, .6), (-.35, .56), (-.6, .72), (-.85, .58), (-1.05, .36)], (0, .1, .85), 1, ray(26, -.5, -1.6)), ([(-.3, -.2), (.9, -.3), (1.05, .35), (.8, .68), (.3, .76), (-.12, .5)], (0, .5, .72), 1, ray(26, .1, -1.4)), ([(-.3, -.2), (.7, -.2), (.86, .45), (.5, .66), (.1, .6)], (0, .6, -.72), -1, ray(24, .1, -1.2)), ([(-.3, -.2), (.4, -.2), (.5, .55), (.3, .8), (-.05, .74)], (0, -.5, -.85), -1, ray(24, .05, -.9))):
            d = smin(d, fin(p, smooth_poly(pts, 2), o, (0, 1, 0), (0, 0, v), .12, .3, 0, r[:4], .3), .1)
        for s in (-1, 1): d = smin(d, fin(p, smooth_poly([(-.1, -.3), (.6, -.5), (1.05, -.2), (1.1, .2), (.7, .6), (-.1, .3)], 2), (s * .5, -.35, -.25), (s * .55, .75, -.2), (0, .2, 1), .09, .3, 0, ray(22, -.5, 0), .4), .06)
        return smax(d, p[:, 1] - 1.6, .05)
    m = part(body, (-1.6, -2.3, -1.9), (1.6, 1.8, 1.9), .05, 1700)
    on = lambda P: core(P) - .09 - 6 * np.maximum(.6 - np.abs(P[:, 0]), 0) # as faixas não pintam a nadadeira do lado
    for y, w in ((-.95, .19), (.15, .22), (1.3, .13)):
        f = lambda P, y=y: P[:, 1] - y - .16 * np.cos(P[:, 2] * 1.8) - .03 * np.sin(P[:, 2] * 7)
        thin(m, f, w + .055, on, "black", "base"); thin(m, f, w, on, "band", "black")
    edge = lambda P: np.minimum(1.42 - np.abs(P[:, 2]) - .1 * np.abs(P[:, 1]) - .05 * np.sin(P[:, 1] * 9), .88 - np.hypot(P[:, 0] * .8, P[:, 1] + .35) + 4 * np.maximum(.8 - np.abs(P[:, 0]), 0))
    cut(m, lambda P: edge(P) - .04, "pale"); cut(m, edge, "black")
    thin(m, lambda P: P[:, 2] + .14 - .7 * P[:, 0] ** 2, .024, lambda P: P[:, 1] + 1.68, "mouth", "base")
    for s in (-1, 1):
        at = snap(core, V(s * .43, -1.3, .2)); out = grad(core, at); ring(m, at, out, [(-.08, .22, "ring"), (.04, .19, "ring"), (.03, .148, "ring")], 14); eyeball(m, at - out * .06, out, .165, .86, .66, 1, (14, 10))
    t = part(lambda p: fin(p, smooth_poly([(-.3, -.26), (.35, -.62), (.95, -.7), (1.12, -.3), (1.05, 0), (1.12, .3), (.95, .7), (.35, .62), (-.3, .26)], 2), (0, 0, 0), (0, 1, 0), (0, 0, 1), .1, .4, 0, ray(30, -.6, 0), .35), (-.3, -.5, -.95), (.3, 1.35, .95), .05, 260)
    out = lambda P: .82 - np.hypot(P[:, 1], P[:, 2] * .5) - .03 * np.sin(P[:, 2] * 11); cut(t, lambda P: out(P) - .05, "pale"); cut(t, out, "black")
    c = {"base": (250, 116, 20), "band": (252, 250, 246), "black": (28, 26, 36), "pale": (255, 206, 128), "mouth": (132, 44, 14), "ring": (255, 158, 52), "rim": (40, 22, 18), "iris": (226, 92, 20), "pupil": (14, 12, 16), "glint": (255, 255, 255)}
    def shade(p, n, g):
        if g not in ("base", "band"): return 1
        k = .86 + .22 * max(0, n[2]) + .05 * noise(p, 4); return k * np.array([1, 1 + .12 * n[2] - .1 * max(0, -n[2]), 1]) if g == "base" else k + .04
    return [("Body", m, c, shade), ("Tail", t, c, shade)], {"Tail": (0, 1.5, 0)}, (-5, -5.4, 1.6), 0

def cirurgiao():
    def core(p): d = ellipsoid(p, (0, 0, 0), (.48, 1.6, 1.2)); d = smin(d, cone(p, (0, -1.35, -.12), (0, -1.86, -.3), .34, .15), .4); return smin(d, cone(p, (0, 1.2, 0), (0, 1.8, 0), .4, .2), .3)
    def body(p):
        d = core(p); x = np.abs(p[:, 0])
        for v in (1, -1): d = smin(d, fin(p, smooth_poly([(-1.3, -.5), (.2, -.3), (1.35, -.7), (1.62, .12), (1.1, .42), (.4, .5), (-.4, .44), (-1, .2)], 2), (0, .15, v * 1.08), (0, 1, 0), (0, 0, v), .085, .3, 0, (44, .35, .1, -2.4), .35), .12)
        d = d + .04 * np.exp(-((np.hypot(p[:, 1] + 1.5, p[:, 2] * .8) - .72) / .045) ** 2) * (p[:, 1] > -1.2) * (x > .12) # guelra
        d = d + .06 * np.exp(-((p[:, 2] + .3) / .035) ** 2) * (p[:, 1] < -1.7) # boca
        return smax(d, p[:, 1] - 1.68, .05)
    m = part(body, (-.9, -2.3, -1.9), (.9, 1.95, 1.9), .05, 1500)
    eye = V(.3, -1.12, .36)
    mark = lambda P: np.minimum(np.maximum(ellipsoid(P, (0, .3, .3), (3, 1.5, .7)), -ellipsoid(P, (0, .3, .06), (3, .66, .3), (8, 0, 0))), cone(P * V(0, 1, 1), (0, -.7, .55), (0, eye[1], eye[2]), .3, .2))
    cut(m, lambda P: mark(P) - .055, "glow"); cut(m, mark, "black")
    border = lambda P: np.maximum(1.46 + .03 * np.sin(P[:, 1] * 10) - np.abs(P[:, 2]), -P[:, 1] - 1.2); cut(m, lambda P: border(P) - .05, "glow"); cut(m, border, "black")
    thin(m, lambda P: P[:, 2] + .3, .02, lambda P: P[:, 1] + 1.74, "black", "base")
    cut(m, lambda P: np.maximum(np.maximum(np.abs(P[:, 2]) - .07 * (P[:, 1] - 1.05) / .4, P[:, 1] - 1.5), 1.05 - P[:, 1]), "yellow") # espinho da cauda
    for s in (-1, 1):
        at = snap(core, V(s * .38, eye[1], eye[2])); out = grad(core, at); ring(m, at, out, [(-.08, .205, "glow"), (.04, .17, "glow"), (.03, .145, "glow")], 14); eyeball(m, at - out * .06, out, .16, .84, .66, 1, (14, 10))
        f = part(lambda p, s=s: fin(p, smooth_poly([(-.1, -.2), (.7, -.42), (1.05, -.1), (1.02, .16), (.5, .38), (-.1, .2)], 2), (s * .42, -.35, -.2), (s * .5, .8, -.2), (0, .1, 1), .07, .25, 0, (22, .35, -.5, 0), .4), (-1.3, -.8, -.95), (1.3, 1, .6), .035, 110); f.G = ["yellow"] * len(f.G); m.merge(f)
    t = part(lambda p: fin(p, smooth_poly([(-.3, -.2), (.5, -.75), (1.2, -1.0), (1.0, -.5), (.86, 0), (1.0, .5), (1.2, 1.0), (.5, .75), (-.3, .2)], 2), (0, 0, 0), (0, 1, 0), (0, 0, 1), .09, .4, 0, (30, .35, -.7, 0), .35), (-.3, -.5, -1.15), (.3, 1.35, 1.15), .05, 260); t.G = ["yellow"] * len(t.G)
    cut(t, lambda P: .16 + .66 * np.maximum(P[:, 1], 0) - np.abs(P[:, 2]), "black")
    c = {"base": (34, 70, 228), "glow": (84, 130, 255), "black": (16, 18, 52), "yellow": (252, 220, 36), "rim": (10, 12, 30), "iris": (44, 40, 74), "pupil": (6, 6, 12), "glint": (255, 255, 255)}
    shade = lambda p, n, g: .86 + .28 * max(0, n[2]) + .06 * noise(p, 4) if g in ("base", "black") else .92 + .1 * max(0, n[2])
    return [("Body", m, c, shade), ("Tail", t, c, shade)], {"Tail": (0, 1.6, 0)}, (-5, -5.4, 1.6), 0

# ================================================================ TARTARUGA-VERDE (casco de 9 studs)
def tartaruga():
    seeds = [V(0, y, 2) for y in (-3.0, -1.25, .75, 2.75, 4.1)] + [V(s * 2.05, y, 1.3) for s in (-1, 1) for y in (-2.3, -.3, 1.75, 3.2)] # placas do casco
    rim = [V(3.9 * math.sin(a), .2 + 4.85 * math.cos(a), -.2) for a in np.linspace(0, 2 * math.pi, 24, endpoint=False)]; S = np.array(seeds + rim)
    def shell(p):
        a = np.arctan2(p[:, 0], p[:, 1] - .2); saw = .1 * np.abs(np.sin(a * 12)) * np.clip((p[:, 1] - .5) / 3, 0, 1) * np.clip((.9 - p[:, 2]) / .9, 0, 1) # borda recortada atrás
        d = ellipsoid(p, (0, .2, -.2), (3.75, 4.7, 2.5)); d = smin(d, ellipsoid(p, (0, .2, -.12), (4.0, 4.95, .42)), .35) - saw
        d = d - .1 * np.exp(-(p[:, 0] / .22) ** 2) * (p[:, 2] > 1) # quilha
        return smax(d + .07 * np.exp(-(cells(p, S) / .07) ** 2) * (p[:, 2] > -.3), -(p[:, 2] + .42), .3)
    def body(p):
        d = smin(ellipsoid(p, (0, .1, -.35), (3.2, 4.2, 1.0)), cone(p, (0, -3.6, -.1), (0, -5.3, .35), 1.0, .78), .5)
        d = d + .05 * np.sin(p[:, 1] * 8 + np.abs(p[:, 0]) * 2) * np.exp(-((p[:, 1] + 4.5) / .5) ** 2) # rugas do pescoço
        d = smin(d, ellipsoid(p, (0, -6.05, .55), (.94, 1.22, .98)), .35); d = smin(d, cone(p, (0, -6.7, .4), (0, -7.18, .18), .56, .24), .3); d = smin(d, ellipsoid(p, (0, -6.35, -.08), (.68, .95, .42)), .22)
        for s in (-1, 1):
            d = smin(d, cone(p, (s * .5, -6.85, 1.02), (s * .92, -6.0, 1.02), .16, .2), .25) # sobrancelha
            d = smax(d, -ellipsoid(p, (s * .92, -6.45, .66), (.24, .4, .3), (0, 0, -s * 16)), .08); d = smax(d, -ellipsoid(p, (s * .13, -7.3, .42), (.05, .12, .05)), .04)
        d = d + .07 * np.exp(-((p[:, 2] + .02 - .1 * (p[:, 1] + 7.1) ** 2 * .6) / .045) ** 2) * np.clip((-5.75 - p[:, 1]) / .3, 0, 1) # linha do bico
        return smin(d, cone(p, (0, 4.2, -.3), (0, 5.4, -.5), .36, .08), .2)
    m = part(body, (-3.8, -7.8, -1.8), (3.8, 5.8, 2), .1, 3600)
    top = [V(0, -6.5, 1.5), V(0, -5.75, 1.55), V(0, -5.05, 1.4)] + [V(s * x, y, z) for s in (-1, 1) for x, y, z in ((.3, -7.0, .95), (.5, -6.35, 1.42), (.62, -5.65, 1.3), (.5, -5.05, 1.2), (.95, -5.95, .95), (.98, -5.45, .8), (.9, -5.0, .75), (1.02, -5.75, .4), (.95, -5.3, .3), (.85, -4.85, .3), (.93, -6.0, -.02), (.85, -5.5, -.12))] # escamas da cabeça
    cut(m, lambda P: np.maximum(P[:, 1] + 4.75, np.maximum(-.2 - P[:, 2] + .5 * np.clip(-5.6 - P[:, 1], 0, 2), .72 * np.clip((-6.1 - P[:, 1]) * 3, 0, 1) + .25 - P[:, 2] - .3 * (P[:, 1] > -5.6))), "_h", ("base",)); scales(m, top, .045, "brown", "_h"); m.G = ["line" if g == "_h" else g for g in m.G]
    belly = lambda P: np.maximum(P[:, 2] + .62, np.hypot(P[:, 0] / 2.7, P[:, 1] / 3.9) - 1); cut(m, belly, "belly", ("base",))
    thin(m, lambda P: P[:, 0], .05, belly, "seam", "belly")
    for y in (-2.6, -1.3, 0, 1.3, 2.6): thin(m, lambda P: P[:, 1] - y - .15 * np.abs(P[:, 0]), .045, belly, "seam", "belly")
    thin(m, lambda P: P[:, 2] + .02 - .06 * (P[:, 1] + 7.1) ** 2, .03, lambda P: P[:, 1] + 5.85, "mouth", "base")
    for s in (-1, 1): eyeball(m, (s * .74, -6.45, .64), (s * .93, -.36, .06), .3, .92, .72, .8); ring(m, (s * .76, -6.46, .64), (s * .93, -.36, .06), [(0, .38, "lid"), (.13, .32, "lid"), (.14, .26, "lid"), (.04, .22, "lid")], 16)
    c = part(shell, (-4.5, -5.3, -.8), (4.5, 5.7, 2.8), .12, 2900); c.G = ["line"] * len(c.G); scales(c, S, .06, "plate", "line")
    rng = np.random.default_rng(3)
    for i, q in enumerate(seeds): # raios verdes que saem do centro de cada placa
        own = lambda P: (lambda D: D[:, i] - np.delete(D, i, 1).min(1))(np.linalg.norm(P[:, None] - S[None], axis=2)) / 2 + .1; n = 7 if i % 2 else 8; t0 = rng.uniform(0, 1)
        for k in range(n):
            a = 2 * math.pi * (k + t0 + rng.uniform(-.2, .2)) / n; ca, sa = math.cos(a), math.sin(a); L = rng.uniform(.9, 1.5); w = rng.uniform(.07, .13)
            along = lambda P: (P[:, 0] - q[0]) * ca + (P[:, 1] - q[1]) * sa; wide = lambda P: w * np.clip(1.15 - along(P) / L, -.2, 1)
            side = lambda P: (P[:, 1] - q[1]) * ca - (P[:, 0] - q[0]) * sa
            cut(c, lambda P: np.maximum(np.maximum(side(P) - wide(P), .12 - along(P)), own(P)), "_r", ("plate",)); cut(c, lambda P: side(P) + wide(P), "plate", ("_r",)); c.G = ["ray" if g == "_r" else g for g in c.G]
    m2 = c
    rng = np.random.default_rng(6)
    def flipper(pts, size, target, gap):
        poly = smooth_poly(pts, 2); Q = []
        for _ in range(6000):
            q = V(rng.uniform(.3, size[0]), rng.uniform(-1.6, size[1]), 0); e = poly2(q[:1], q[1:2], poly)[0]; big = gap * (1.25 if e > -.3 else 1)
            if e < -.03 and all(np.linalg.norm(q - k) > big for k in Q): Q.append(q)
        N = np.array(Q)
        def f0(p): return fin(p, poly, (0, 0, 0), (1, 0, 0), (0, 1, 0), .32, .9, -.02) + .035 * np.exp(-(cells(p * V(1, 1, 0), N) / .05) ** 2) * (p[:, 0] > .3)
        f = part(f0, (-1, -2.4, -1.6), size, .09, target)
        cut(f, lambda P: .32 - P[:, 0], "_h", ("base",)); scales(f, Q, .04, "brown", "_h", 0); cut(f, lambda P: P[:, 2] + .02 * P[:, 0] ** 2 + .05, "belly", ("brown", "_h")); f.G = ["line" if g == "_h" else g for g in f.G]
        return f
    a = flipper([(-.4, -1), (1.6, -1.35), (3.6, -.45), (5.6, 1.6), (6, 2.7), (5, 2.75), (3, 1.4), (1.2, .9), (-.4, .8)], (6.6, 3.4, .8), 1300, .46); b = flipper([(-.3, -.6), (1.2, -.6), (2.5, .4), (2.7, 1.3), (1.4, 1.2), (-.3, .6)], (3.2, 2, .8), 520, .46)
    col = {"base": (146, 178, 116), "brown": (116, 84, 58), "plate": (98, 88, 42), "ray": (96, 112, 44), "line": (184, 208, 132), "belly": (222, 214, 160), "seam": (176, 162, 108), "mouth": (70, 74, 48), "lid": (120, 146, 92), "rim": (22, 24, 34), "iris": (40, 48, 92), "pupil": (10, 10, 20), "glint": (255, 255, 255)}
    def shade(p, n, g):
        if g in ("plate", "ray"):
            k = min(1, np.linalg.norm(S - p, axis=1).min() / 1.35) # verde e claro no meio, marrom perto da divisa
            return (np.array([1.05, 1.3, 1]) * (1 - k) + (np.array([1.0, .78, .8]) if g == "plate" else np.array([1.05, .86, .82])) * k) * (.86 + .22 * max(0, n[2]) + .06 * noise(p, 2))
        if g in ("rim", "iris", "pupil", "glint"): return 1
        return .84 + .24 * max(0, n[2]) + .08 * noise(p, 1.9)
    fa, fb = (3.0, -2.9, -.35), (2.5, 3.2, -.4)
    return [("Body", m, col, shade), ("Shell", m2, col, shade), ("FinL", a, col, shade), ("FinR", mirror(a), col, shade), ("LegL", b, col, shade), ("LegR", mirror(b), col, shade)], {"FinL": fa, "FinR": (-fa[0], fa[1], fa[2]), "LegL": fb, "LegR": (-fb[0], fb[1], fb[2])}, (-13, -17, 9), 0

ALL = {"Tubarao": tubarao, "Polvo": polvo, "Baleia": baleia, "Palhaco": palhaco, "Cirurgiao": cirurgiao, "Tartaruga": tartaruga}
if __name__ == "__main__":
    reset(); name = sys.argv[2]; pieces, joints, cam, mid = ALL[name]()
    export(name, pieces, sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 3:
        items = []; wide = float(os.environ.get("BOCA", "14")); cam = [float(v) for v in os.environ["CAM"].split(",")] if "CAM" in os.environ else cam
        look = [float(v) for v in os.environ["OLHA"].split(",")] if "OLHA" in os.environ else (0, 1 if name == "Tubarao" else 0, 3.4 if name == "Polvo" else 0)
        for n, m, c, sh in pieces:
            at = joints.get(n)
            if isinstance(at, list): items += [(m, c, sh, M) for M in at]
            else:
                M = np.eye(4); M[:3, 3] = at or (0, 0, 0)
                if n == "Jaw": M[:3, :3] = rot(wide, 0, 0)
                items.append((m, c, sh, M))
        photo(items, sys.argv[3], cam, look, 50)
