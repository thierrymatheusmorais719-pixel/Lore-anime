"""Feras da floresta esculpidas: urso, lobo, tigre e raposa. Corpo com músculo e mechas de pelo, olhos com íris, pupila e
pálpebra, patas com garras. A pelagem é pintada por uma função (cor em cada ponto), então as cores se misturam sem emenda.

Uso: python feras.py pasta_saida Nome [foto.png]     Frente em -Y, cima em +Z, chão em z = 0. CAM=x,y,z e OLHA=x,y,z mudam a foto.
Peças: Body, Neck, Head, Jaw, FrontUL/DL.., BackUL/DL.. (coxa e canela com pata), T1..T3 (rabo).
"""
from sculpt import *
from bichos import link, mirror, cut

def mix(a, b, t): return np.array(a, float) + (np.array(b, float) - np.array(a, float)) * min(1, max(0, t))
def ss(a, b, x): t = min(1, max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t)
def both(L): return L + [((-b[0], b[1], b[2]), (-t[0], t[1], t[2]), w) for b, t, w in L if abs(b[0]) > .01 or abs(t[0]) > .01]
def tufts(d, p, L, k=.25):
    for b, t, w in L:
        b, t = np.array(b, float), np.array(t, float); lo, hi = np.minimum(b, t) - w - .5, np.maximum(b, t) + w + .5; near = ((p > lo) & (p < hi)).all(1)
        if near.any(): d[near] = smin(d[near], cone(p[near], b, t, w, .03), k)
    return d
def blobs(p, L, k): # soma suave; cada forma com x != 0 aparece dos dois lados
    d = None
    for c, r, *turn in L:
        for s in ((1, -1) if c[0] else (1,)):
            t = turn[0] if turn else None; e = ellipsoid(p, (c[0] * s, c[1], c[2]), r, None if t is None else (t[0], t[1] * s, t[2] * s)); d = e if d is None else smin(d, e, k)
    return d
FIX = {"tooth": (244, 234, 210), "claw": (48, 42, 42), "nose": (30, 26, 28), "mouth": (132, 52, 58), "tongue": (196, 98, 100), "lid": (34, 26, 26), "rim": (24, 18, 18), "pupil": (8, 8, 10), "glint": (255, 255, 255)}

class Fera:
    def __init__(s, name, coat, iris): s.name, s.coat, s.P, s.F = name, coat, [], []; s.C = {"base": (255, 255, 255), "web": (255, 255, 255), "iris": iris, **FIX}
    def paint(s): # cor da pelagem no ponto do bicho inteiro, com fios e luz
        def sh(p, n, g):
            if g == "web": return s.web(p, n) / 255
            if g == "horn": return .8 + .35 * max(0, n[2]) + .08 * math.sin(p[1] * 9 + p[2] * 7)
            if g == "nose": return .9 + .5 * max(0, n[2])
            if g != "base": return 1 if g in ("rim", "iris", "pupil", "glint") else .86 + .2 * max(0, n[2])
            q = p; m = V(abs(q[0]), q[1], q[2]); strand = .5 * math.sin(m[0] * 13 + 2.2 * math.sin(m[1] * 2.6) + m[2] * 6) + .5 * math.sin(m[1] * 7 + m[2] * 12)
            return s.coat(m, n) / 255 * (.86 + .2 * max(0, n[2]) - .16 * max(0, -n[2]) + .1 * strand + .06 * noise(q, 1.4))
        return sh
    def field(s, f): s.F += [f, lambda p: f(p * V(-1, 1, 1))]; return f # forma que se funde com as vizinhas
    def fuse(s, k=.55): # a luz das emendas vem do corpo inteiro somado: o ombro e o pescoço parecem uma pele só
        for i, (n, m, c, sh, j, up) in enumerate(s.P if s.F else []):
            if n not in ("Body", "Neck") and n[:-1] not in ("FrontU", "BackU", "FrontD", "BackD") and n != "T1": continue
            ids = np.array(sorted({v for t, g in zip(m.T, m.G) if g in ("base", "stripe") for v in t})); P = np.array(m.P)[ids] + j; e = .09
            def G(p):
                d = None
                for f in s.F: q = f(p); d = q if d is None else smin(d, q, k)
                return d
            N = np.column_stack([G(P + e * np.eye(3)[a]) - G(P - e * np.eye(3)[a]) for a in range(3)]); L = np.linalg.norm(N, axis=1, keepdims=True); N /= np.maximum(L, 1e-9); O = np.array(m.N)[ids]
            for q, v, o in zip(ids, N, O): m.N[q] = v if v @ o > .1 else o
    def add(s, name, m, at, parent): s.P.append(link(name, m, s.C, s.paint(), V(*at), parent))
    def limb(s, name, f, lo, hi, n, at, up, claws=None, k=1., step=.13):
        m = sculpt(f, lo, hi, step, n)
        if claws is not None:
            for i in (-1.5, -.5, .5, 1.5):
                a = V(claws[0] + i * .37 * k, claws[1] - .92 * k - .1 * k * (1 - abs(i) / 1.5), .32 * k); b = a + V(i * .05, -.5 * k, -.22 * k); q = sculpt(lambda p: cone(p, a, b, .1 * k, .015), np.minimum(a, b) - .25 * k, np.maximum(a, b) + .25 * k, .055 * k, 40); q.G = ["claw"] * len(q.G); m.merge(q)
        for side, mesh, x in (("L", m, 1), ("R", mirror(m), -1)): s.add(name + side, mesh, at * V(x, 1, 1), up + side if up != "Body" else up)
    def legs(s, F, B, rf, rb, k, hair=()): # F e B: ombro/cotovelo/pulso/pata e quadril/joelho/calcanhar/pata
        for part, J, r in (("Front", F, rf), ("Back", B, rb)):
            a, b, c, q = [V(*j) for j in J]; box = lambda *Q: (np.min(Q, 0) - r[0] - .7 * k, np.max(Q, 0) + r[0] + .7 * k)
            def upper(p, a=a, b=b, r=r): d = cone(p, a, b, r[0], r[1]); d = smin(d, ellipsoid(p, a + (b - a) * .3 + V(.1, .1, 0), (r[0] * 1.02, r[0] * 1.25, np.linalg.norm(b - a) * .55)), .3); return tufts(d, p, [(a + (b - a) * t + V(r[1] * .5, r[1] * .6, 0), a + (b - a) * (t + .28) + V(r[1] * .75, r[1] * 1.35, -.2), r[1] * .38) for t in (.45, .7, .95)])
            def lower(p, b=b, c=c, q=q, r=r):
                d = smin(cone(p, b, c, r[1] * 1.03, r[2]), cone(p, c, (q[0], q[1] + .25 * k, .5 * k), r[2], r[2] * 1.05), .3); d = smin(d, ellipsoid(p, (q[0], q[1] - .1 * k, .4 * k), (.72 * k, .85 * k, .42 * k)), .22)
                for i in (-1.5, -.5, .5, 1.5): d = smin(d, ellipsoid(p, (q[0] + i * .36 * k, q[1] - .78 * k - .12 * k * (1 - abs(i) / 1.5), .3 * k), (.23 * k, .4 * k, .3 * k)), .07)
                return smax(tufts(d, p, [(b + (c - b) * t + V(0, r[2] * .6, 0), b + (c - b) * (t + .3) + V(0, r[2] * 1.5, -.1), r[2] * .42) for t in hair]), -p[:, 2], .06)
            s.field(upper); s.field(lower); lo, hi = box(a, b); s.limb(part + "U", upper, lo, hi, 620, a, "Body", step=.17); lo, hi = box(b, c, V(q[0], q[1], .5)); lo[2] = -.2; s.limb(part + "D", lower, lo, hi, 1000, b, part + "U", q, k, .13)
    def eyes(s, m, f, at, out, r, tilt=0., lid=.3, sink=.42, slit=1., iris=.8, low=.55): # globo, pálpebra de cima e de baixo; `out` = para onde olha
        for x in (-1, 1):
            c, o = V(at[0] * x, at[1], at[2]), V(out[0] * x, out[1], out[2]); o /= np.linalg.norm(o); T = np.linspace(-.8, .8, 161); D = f(c + T[:, None] * o); c = c + o * (T[np.where(D < 0)[0].max()] - r * sink); eyeball(m, c, o, r, iris, .5, slit, (18, 12))
            up = V(-math.sin(math.radians(tilt)) * x, 0, math.cos(math.radians(tilt))); up -= o * (up @ o); up /= np.linalg.norm(up)
            def shell(p, w): q = p - c; return smax(smax(np.linalg.norm(q, axis=1) - r * 1.13, r * .98 - np.linalg.norm(q, axis=1), .01), -(q @ up * w - r * (lid if w > 0 else low) - np.abs(q @ np.cross(o, up)) * -.18), .02)
            for w, n in ((1, 200), (-1, 130)):
                q = sculpt(lambda p: shell(p, w), c - r * 1.5, c + r * 1.5, r * .16, n); q.G = ["lid"] * len(q.G); m.merge(q)
    def teeth(s, m, L):
        for a, b, w in L:
            for x in (1, -1):
                r, t = V(a[0] * x, a[1], a[2]), V(b[0] * x, b[1], b[2]); q = sculpt(lambda p: cone(p, r, t, w, .015), np.minimum(r, t) - w - .1, np.maximum(r, t) + w + .1, w * .45, 50); q.G = ["tooth"] * len(q.G); m.merge(q)
    def nose(s, m, c, r): # focinho: almofada com duas narinas
        f = lambda p: smax(smax(ellipsoid(p, c, r), -ellipsoid(p, (c[0] + r[0] * .5, c[1] - r[1] * .85, c[2] - r[2] * .1), (r[0] * .24, r[1] * .5, r[2] * .3)), .03), -ellipsoid(p, (c[0] - r[0] * .5, c[1] - r[1] * .85, c[2] - r[2] * .1), (r[0] * .24, r[1] * .5, r[2] * .3)), .03)
        q = sculpt(f, V(*c) - V(*r) * 1.3, V(*c) + V(*r) * 1.3, r[2] * .16, 420); q.G = ["nose"] * len(q.G); m.merge(q)
    def jaw(s, a, b, ra, rb, joint, teeth, chin=()): # queixo, língua e dentes de baixo
        z = lambda y: a[2] + (b[2] - a[2]) * (y - a[1]) / (b[1] - a[1]); top = min(ra, rb) * .35
        m = sculpt(lambda p: tufts(smax(cone(p, a, b, ra, rb), p[:, 2] - z(p[:, 1]) - top, .06), p, both(list(chin))), np.minimum(a, b) - ra - .5, np.maximum(a, b) + ra + .5, .1, 520); cut(m, lambda P: z(P[:, 1]) + top - .05 - P[:, 2], "mouth", ("base",))
        mid = (V(*a) + V(*b)) / 2; L = abs(b[1] - a[1]); q = sculpt(lambda p: ellipsoid(p, mid + V(0, 0, top + .02), (rb * .75, L * .5, .09)), mid - V(1, L, .4), mid + V(1, L, .6), .07, 120); q.G = ["tongue"] * len(q.G); m.merge(q); s.teeth(m, teeth); s.add("Jaw", m, joint, "Head")
    def tail(s, pts, rad, cuts, fur, n=1100, step=.14): # rabo ao longo de uma curva, em 3 gomos
        Q = spline(pts, 13); R = PchipInterpolator(np.linspace(0, 1, len(rad)), rad)(np.linspace(0, 1, 13)); rng = np.random.default_rng(4); L = []
        for i in range(1, 12):
            t = Q[i + 1] - Q[i - 1]; t /= np.linalg.norm(t); u = np.cross(t, (1, 0, 0)); u /= np.linalg.norm(u)
            for j in range(4 if fur else 0): a = j * 1.57 + i * .8; o = V(1, 0, 0) * math.cos(a) + u * math.sin(a); L.append((Q[i] + o * R[i] * .5, Q[i] + o * R[i] * (1.12 + rng.uniform(0, .25)) + t * R[i] * fur, R[i] * .42))
        def f(p):
            d = cone(p, Q[0], Q[1], R[0], R[1])
            for i in range(1, 12): d = smin(d, cone(p, Q[i], Q[i + 1], R[i], R[i + 1]), .05)
            return tufts(d, p, L, .12)
        s.field(f); m = sculpt(f, Q.min(0) - max(rad) - .6, Q.max(0) + max(rad) + .6 + V(0, fur * max(rad), 0), step, n); up = "Body"; at = Q[0]
        for i, q in enumerate(slices(m, cuts, .12)): s.add("T%d" % (i + 1), q, at, up); up = "T%d" % (i + 1); at = Q[int(np.argmin(abs(Q[:, 1] - cuts[i])))] if i < len(cuts) else at
    def head(s, f, lo, hi, n, step=.11): return sculpt(f, lo, hi, step, n)

def ear(d, p, at, u, v, w, pts, thick, hollow, k=.15): # orelha: folha grossa com concavidade
    for x in (1, -1):
        X = V(x, 1, 1); e = fin(p, smooth_poly(pts, 2), V(*at) * X, V(*u) * X, V(*v) * X, thick, .35, 0, rim=.3); c, r, t = hollow; e = smax(e, -ellipsoid(p, V(*c) * X, r, (t[0], t[1] * x, t[2] * x)), .06); d = smin(d, e, k)
    return d

def spikes(m, L, group="horn"): # chifres e cristas: cones curvos, cada um com a sua malha
    for pts, w in L:
        Q = spline(pts, 5); R = np.linspace(w, .02, 5); f = lambda p: np.min([cone(p, Q[i], Q[i + 1], R[i], R[i + 1]) for i in range(4)], 0)
        q = sculpt(f, Q.min(0) - w - .1, Q.max(0) + w + .1, max(.05, w * .3), 90 if w < .3 else 220); q.G = [group] * len(q.G); m.merge(q)
def sheet(m, fingers, out, thick=.05, scallop=.24, cols=7, rows=9): # asa: pele fina esticada entre os dedos, com a borda recortada entre eles
    for A, B in zip(fingers, fingers[1:]):
        A, B = spline(A, rows), spline(B, rows); U = np.linspace(0, 1, cols); G = np.empty((rows, cols, 3))
        for j, u in enumerate(U):
            cut_ = 1 - scallop * math.sin(math.pi * u) * np.linspace(0, 1, rows) ** 2; L = np.linspace(0, 1, rows) * cut_
            G[:, j] = np.column_stack([np.interp(L, np.linspace(0, 1, rows), (A * (1 - u) + B * u)[:, k]) for k in range(3)])
            G[:, j] -= np.array(out) * (.45 * math.sin(math.pi * u) * np.linspace(0, 1, rows))[:, None]
        N = np.cross(np.gradient(G, axis=0), np.gradient(G, axis=1)); N /= np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-9); N *= np.sign((N * np.array(out)).sum(2, keepdims=True))
        for w in (1, -1):
            q = (G + N * thick * w).reshape(-1, 3); T = []
            for i in range(rows - 1):
                for j in range(cols - 1):
                    a, b, c, d = i * cols + j, i * cols + j + 1, (i + 1) * cols + j + 1, (i + 1) * cols + j
                    for t in ((a, b, c), (a, c, d)): T.append(t if np.cross(q[t[1]] - q[t[0]], q[t[2]] - q[t[0]]) @ (N.reshape(-1, 3)[t[0]] * w) > 0 else (t[0], t[2], t[1]))
            m.add(q, (N * w).reshape(-1, 3), T, "web")

# ================================================================ URSO-PARDO
def urso():
    BROWN, DEEP, GOLD, SNOUT = (128, 82, 52), (70, 44, 34), (172, 122, 78), (178, 136, 100)
    def coat(q, n):
        c = mix(BROWN, DEEP, ss(3.2, .8, q[2]) * .85); c = mix(c, GOLD, .55 * ss(6.4, 8.2, q[2]) * ss(-7, -1, q[1]) + .25 * max(0, n[2]) * ss(5, 7, q[2])); c = mix(c, DEEP, .45 * ss(4, 2.6, q[2]) * (abs(q[1]) < 3))
        c = mix(c, SNOUT, ss(-8.7, -9.4, q[1]) * ss(7.4, 6.8, q[2])); c = mix(c, DEEP, .8 * ss(.62, .3, math.dist(q, (.8, -8.75, 7.22)))); return mix(c, (96, 58, 46), .7 * ss(.5, .25, math.dist(q, (1.38, -7.12, 8.28))))
    A = Fera("Urso", coat, (112, 62, 26)); rng = np.random.default_rng(3); L = []
    for i in range(22): y = -5 + i * .47; L.append(((rng.uniform(-.5, .5), y, 7.1 - .004 * y * y), (rng.uniform(-.7, .7), y + .8, 7.75 - .02 * abs(y + 2) ** 2 + (.35 if -4.5 < y < -1.5 else 0)), .42))
    for i in range(40): y, a = rng.uniform(-4.6, 4.6), rng.uniform(.9, 2.9); o = V(math.sin(a), 0, math.cos(a)); L += both([(tuple(V(0, y, 5) + o * V(1.9, 0, 2.1)), tuple(V(0, y + .75, 4.7) + o * V(2.62, 0, 2.55)), .4)])
    f = lambda p: tufts(blobs(p, [((0, -2.7, 5.4), (2.35, 2.9, 2.4)), ((0, -2.9, 6.8), (1.5, 1.9, 1.3)), ((0, 1, 4.95), (2.45, 3.7, 2.3)), ((0, 3.6, 5.25), (2.25, 2.3, 2.3)), ((1.7, -3, 5), (1.2, 1.7, 2.1)), ((1.6, 3.5, 4.8), (1.2, 1.9, 2.05))], 1.1), p, L, .35)
    A.add("Body", sculpt(A.field(f), (-4, -7, 1.5), (4, 7.5, 9.5), .24, 3300), (0, 0, 5), None)
    NL = both([((1.1 * math.sin(a), -5.1, 6.4 + 1.4 * math.cos(a)), (2.15 * math.sin(a), -4.0, 6.0 + 2.1 * math.cos(a)), .5) for a in np.linspace(.2, 3, 8)])
    A.add("Neck", sculpt(A.field(lambda p: tufts(smin(cone(p, (0, -3.7, 6.0), (0, -6.4, 6.6), 1.95, 1.5), ellipsoid(p, (0, -5, 5.5), (1.3, 1.6, 1.3)), .8), p, NL)), (-3, -8.5, 3), (3, -1.4, 9), .2, 900), (0, -4.3, 6.1), "Body")
    CH = both([((.95, -7.5, 6.5 - i * .3), (1.75 - i * .13, -6.4 + i * .1, 6.7 - i * .62), .42) for i in range(4)])
    def skull(p):
        d = blobs(p, [((0, -7.5, 6.95), (1.42, 1.5, 1.3)), ((.75, -7.4, 6.4), (.95, 1.1, 1.0)), ((0, -8.35, 7.35), (.75, .8, .62))], .5); d = smin(d, cone(p, (0, -8.5, 6.6), (0, -10.05, 6.36), .84, .56), .45); d = smin(d, ellipsoid(p, (0, -9.1, 6.9), (.42, 1.2, .3), (9, 0, 0)), .3)
        for x in (1, -1): d = smin(d, ellipsoid(p, (x * .3, -9.75, 6.1), (.36, .62, .32)), .14); d = smin(d, cone(p, (x * .42, -8.98, 7.42), (x * 1.0, -8.5, 7.62), .16, .18), .25); d = smax(d, -ellipsoid(p, (x * .8, -8.86, 7.2), (.27, .3, .2)), .08)
        d = ear(d, p, (1.05, -6.95, 7.75), (.55, -.05, 1), (1, -.12, -.5), 0, [(-.3, -.6), (.55, -.62), (1.02, -.3), (1.1, 0), (1.02, .3), (.55, .62), (-.3, .6)], .26, ((1.42, -7.32, 8.3), (.34, .22, .4), (0, 26, 0)), .2)
        return smax(tufts(d, p, CH), np.where(p[:, 1] < -8.1, 5.98 - p[:, 2], -9), .08)
    h = A.head(skull, (-2.8, -11, 4), (2.8, -5, 9.6), 3000); A.nose(h, (0, -10.52, 6.62), (.4, .27, .28)); A.eyes(h, skull, (.78, -8.72, 7.2), (.72, -.72, .08), .2, -8, .5, .3)
    A.teeth(h, [((.34, -10.1, 6.05), (.36, -10.12, 5.62), .1), ((.5, -9.5, 6.02), (.52, -9.5, 5.85), .09), ((.56, -9.15, 6.02), (.58, -9.15, 5.85), .09)]); A.add("Head", h, (0, -6.3, 6.6), "Neck")
    A.jaw(V(0, -8.1, 5.72), V(0, -9.85, 5.64), .6, .4, (0, -8, 5.95), [((.3, -10.02, 5.75), (.31, -10.06, 6.16), .085)], [((.3, -8.4, 5.4), (.4, -7.7, 4.85), .3)])
    A.legs([(1.75, -3.1, 4.8), (1.9, -2.55, 2.8), (1.9, -3.0, 1.1), (1.9, -3.35, 0)], [(1.65, 3.4, 4.8), (1.85, 2.5, 2.7), (1.85, 3.6, 1.15), (1.85, 3.1, 0)], (1.2, .86, .72), (1.35, .9, .68), 1.12, (.1, .4))
    A.tail([(0, 5.3, 6), (0, 5.8, 6.05), (0, 6.35, 5.8)], [.45, .5, .2], [], .6, 260); A.gear = lambda: arreio_urso(A, f, skull); return A, (-13, -17, 9.5), (0, -1.6, 4.4)

# ================================================================ LOBO
def lobo():
    GRAY, DARK, PALE, TAN = (104, 104, 112), (42, 42, 50), (206, 202, 198), (150, 134, 118)
    def coat(q, n):
        up = ss(5.6, 7, q[2] + .12 * q[1]) if q[1] > -4 else ss(-.3, .8, n[2]); c = mix(GRAY, DARK, .85 * up); c = mix(c, PALE, .8 * ss(5.4, 4.3, q[2]) * ss(1, .1, q[0]) * (q[1] > -5)); c = mix(c, TAN, .5 * ss(4, 2.6, q[2]))
        if q[1] < -5.6: c = mix(c, PALE, max(ss(8.25, 7.9, q[2]), .75 * ss(.35, .1, math.dist(q, (.62, -7.2, 9.12))))); c = mix(c, DARK, .8 * ss(.3, .08, q[0]) * ss(8.3, 8.6, q[2])); c = mix(c, (20, 18, 22), .9 * ss(.4, .22, math.dist(q, (.55, -7.32, 8.76))))
        if q[1] > 6.8: c = mix(c, DARK, ss(6.8, 8, q[1]))
        return c
    A = Fera("Lobo", coat, (240, 178, 36)); rng = np.random.default_rng(5); L = []
    for i in range(20): y = -4.2 + i * .45; L.append(((rng.uniform(-.25, .25), y, 6.9 - .03 * abs(y)), (rng.uniform(-.4, .4), y + 1.0, 7.75 - .045 * i), .3))
    for i in range(36): y, a = rng.uniform(-3.8, 3.6), rng.uniform(.6, 2.9); o = V(math.sin(a), 0, math.cos(a)); g = 1 if y < 0 else .82; L += both([(tuple(V(0, y, 5.75) + o * V(.95, 0, 1.1) * g), tuple(V(0, y + .95, 5.55) + o * V(1.42, 0, 1.62) * g), .28)])
    f = lambda p: tufts(blobs(p, [((0, -2.5, 5.55), (1.25, 2.1, 1.75)), ((0, -.2, 5.8), (1.15, 2.9, 1.4)), ((0, 2.2, 6.05), (.95, 2, 1.02)), ((0, 3.4, 5.95), (1.1, 1.5, 1.2)), ((.85, -2.9, 5.6), (.6, 1.1, 1.5)), ((.8, 3.2, 5.6), (.68, 1.3, 1.4))], .8), p, L, .25)
    A.add("Body", sculpt(A.field(f), (-2.6, -5.5, 3), (2.6, 6.5, 9), .18, 3000), (0, 0, 5.8), None)
    NL = []
    for i in range(4):
        for a in np.linspace(.15, 3, 7): y, z = -5.3 + i * .55, 7.8 - i * .4; NL += both([((.75 * math.sin(a + i * .2), y, z + .75 * math.cos(a + i * .2)), (1.55 * math.sin(a + i * .2), y + 1.15, z - .35 + 1.5 * math.cos(a + i * .2)), .32)])
    A.add("Neck", sculpt(A.field(lambda p: tufts(cone(p, (0, -3.1, 6.4), (0, -5.5, 8.1), 1.3, .85), p, NL, .2)), (-2.6, -7.2, 4), (2.6, -1.4, 10.2), .16, 2100), (0, -3.6, 6.7), "Body")
    CH = both([((.62, -6.6, 8.6 - i * .24), (1.42 - i * .1, -5.55 + i * .06, 8.75 - i * .5), .26) for i in range(5)])
    def skull(p):
        d = blobs(p, [((0, -6.4, 8.55), (.92, 1.1, .86)), ((.45, -6.7, 8.25), (.55, .8, .55))], .35); d = smin(d, cone(p, (0, -7.1, 8.3), (0, -9.1, 8.07), .56, .32), .35); d = smin(d, ellipsoid(p, (0, -7.8, 8.55), (.25, 1.2, .2), (9, 0, 0)), .2)
        for x in (1, -1): d = smin(d, ellipsoid(p, (x * .2, -8.5, 7.98), (.2, .7, .2)), .1); d = smin(d, cone(p, (x * .26, -7.6, 8.84), (x * .8, -7.02, 9.12), .1, .12), .16); d = smax(d, -ellipsoid(p, (x * .57, -7.42, 8.72), (.22, .2, .15), (0, 0, x * 20)), .06)
        d = ear(d, p, (.58, -6.15, 9.15), (.2, .1, 1), (1, -.25, -.2), 0, [(-.3, -.46), (.5, -.46), (1.25, -.12), (1.42, 0), (1.25, .12), (.5, .46), (-.3, .46)], .2, ((.78, -6.42, 9.72), (.24, .2, .55), (0, 10, 0)), .15)
        return smax(tufts(d, p, CH, .15), np.where(p[:, 1] < -7.2, 7.8 - p[:, 2], -9), .06)
    h = A.head(skull, (-2, -10, 6.4), (2, -4.8, 11), 3400, .085); A.nose(h, (0, -9.4, 8.22), (.24, .19, .18)); A.eyes(h, skull, (.53, -7.3, 8.73), (.68, -.74, .12), .165, -20, .3)
    A.teeth(h, [((.2, -9.05, 7.86), (.22, -9.1, 7.4), .07), ((.3, -8.6, 7.86), (.31, -8.6, 7.68), .055), ((.34, -8.3, 7.86), (.35, -8.3, 7.66), .06), ((.38, -8, 7.86), (.39, -8, 7.66), .06)]); A.add("Head", h, (0, -5.6, 8.1), "Neck")
    A.jaw(V(0, -7.1, 7.62), V(0, -8.9, 7.58), .38, .24, (0, -7, 7.8), [((.17, -8.98, 7.66), (.19, -9.02, 8.0), .06), ((.25, -8.5, 7.66), (.26, -8.5, 7.8), .05)], [((.2, -7.4, 7.4), (.3, -6.7, 6.9), .22)])
    A.legs([(.95, -2.9, 5.2), (1.05, -2.3, 3.35), (1.05, -2.75, 1.2), (1.05, -2.95, 0)], [(.9, 3.2, 5.6), (1.05, 2.4, 3.5), (1.05, 4.05, 1.9), (1.05, 3.5, 0)], (.72, .42, .3), (.88, .46, .28), .68, (.1, .35, .6))
    A.tail([(0, 4.6, 6.4), (0, 5.8, 6.2), (0, 7.2, 5.3), (0, 8.3, 4.2)], [.32, .55, .72, .5, .12], [6, 7.2], 1.3, 1300); A.gear = lambda: arreio_lobo(A, f, skull); return A, (-12, -14.5, 9), (0, -1.2, 5.2)

def paint_stripes(m, f, size, of=("base",)): # as bordas são cortadas na malha: ficam nítidas de perto
    refine(m, f, size, of, True)
    cut(m, f, "stripe", of)

# ================================================================ TIGRE
def tigre():
    ORANGE, DEEP, WHITE = (226, 128, 40), (186, 88, 28), (246, 240, 226)
    def coat(q, n):
        c = mix(ORANGE, DEEP, .6 * ss(5.6, 6.9, q[2]) * (q[1] > -5)); c = mix(c, WHITE, max(ss(4.4, 3.6, q[2]) * ss(1.25, .5, q[0]) * (abs(q[1]) < 6), .55 * ss(-.2, -.75, n[2]) * (q[1] > -5)))
        if q[1] < -5: c = mix(c, WHITE, max(ss(6.75, 6.35, q[2]), ss(1.1, 1.45, q[0]) * ss(7.7, 7.1, q[2]), .95 * ss(.36, .16, math.hypot(q[0] - .72, (q[2] - 7.86) * 1.3)))); c = mix(c, (24, 18, 18), .9 * ss(.34, .2, math.dist(q, (.66, -8.42, 7.33))))
        return c
    A = Fera("Tigre", coat, (244, 200, 60)); A.C["stripe"] = (28, 22, 22); A.C["nose"] = (206, 118, 112); rng = np.random.default_rng(7); K = ("base",)
    f = lambda p: blobs(p, [((0, -3, 5), (1.6, 2.5, 1.85)), ((0, .4, 5.05), (1.45, 3.5, 1.6)), ((0, 3.9, 5.15), (1.45, 2, 1.65)), ((1.15, -3.4, 5.3), (.82, 1.4, 1.75)), ((1.05, 3.8, 5), (.88, 1.7, 1.75))], .9)
    b = sculpt(A.field(f), (-2.8, -7, 2.3), (2.8, 7, 8.2), .16, 3200)
    def stripes(P): # riscas que nascem nas costas, afinam e às vezes se dividem
        x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]; g = y * 1.02 + .5 * np.sin(z * 1.5 + y * .7) + .2 * np.sin(z * 3.4 + y * 2); w = np.abs((g % 1.25) - .625); t = np.clip((z - 3.3 - .7 * np.sin(np.floor(g / 1.25) * 2.4)) / 2.2, 0, 1); return w - .19 * np.sqrt(t) + .02 + (t <= 0) * 1
    paint_stripes(b, stripes, .5); A.add("Body", b, (0, 0, 5), None)
    NL = both([((1.1 * math.sin(a), -5.6, 6.1 + 1.1 * math.cos(a)), (1.75 * math.sin(a), -4.9, 5.7 + 1.65 * math.cos(a)), .42) for a in np.linspace(.9, 3, 6)])
    n = sculpt(A.field(lambda p: tufts(cone(p, (0, -4.3, 5.5), (0, -6.3, 6.6), 1.55, 1.2), p, NL)), (-2.6, -8, 3), (2.6, -2.4, 8.8), .17, 1000); cut(n, lambda P: np.maximum(np.abs(((P[:, 1] + .3 * np.abs(P[:, 0])) % .95) - .47) - .13, 6.0 - P[:, 2]), "stripe", K); A.add("Neck", n, (0, -4.6, 5.8), "Body")
    CH = both([((1.0, -7.4, 6.9 - i * .28), (1.95 - i * .16, -6.5 + i * .04, 6.85 - i * .52), .36) for i in range(4)])
    def skull(p):
        d = blobs(p, [((0, -7.1, 7.05), (1.32, 1.35, 1.2)), ((.7, -7.4, 6.6), (.78, 1.0, .85)), ((0, -8.2, 6.95), (.5, .95, .55)), ((.36, -8.85, 6.55), (.46, .5, .42))], .32)
        for x in (1, -1): d = smin(d, cone(p, (x * .34, -8.42, 7.55), (x * .95, -7.95, 7.72), .13, .13), .3); d = smax(d, -ellipsoid(p, (x * .68, -8.5, 7.32), (.3, .24, .22), (0, 0, x * 12)), .07)
        d = ear(d, p, (.88, -6.75, 7.85), (.5, .05, 1), (1, -.15, -.5), 0, [(-.3, -.5), (.5, -.52), (.9, -.28), (.98, 0), (.9, .28), (.5, .52), (-.3, .5)], .22, ((1.2, -7.05, 8.36), (.3, .2, .36), (0, 24, 0)), .18)
        return smax(tufts(d, p, CH, .2), np.where(p[:, 1] < -7.9, 6.2 - p[:, 2], -9), .07)
    h = A.head(skull, (-2.5, -10, 4.8), (2.5, -5.2, 9.6), 3400, .1)
    ax = lambda P: np.abs(P[:, 0]); cheek = lambda P: np.maximum(np.abs(((P[:, 2] * 1.05 + .55 * ax(P) + .1 * np.sin(ax(P) * 6)) % .62) - .31) - .085, np.maximum(1.04 - ax(P), np.maximum(P[:, 2] - 7.75, P[:, 1] + 6.6))) # faces
    brow = lambda P: np.maximum(np.abs(((P[:, 2] - .55 * np.minimum(ax(P), .9) + .25 * P[:, 1]) % .42) - .21) - .075, np.maximum(np.maximum(7.88 - P[:, 2], ax(P) - .8 + .1 * np.sin(P[:, 2] * 9)), P[:, 1] + 6.2)) # testa
    for g in (cheek, brow): paint_stripes(h, g, .3)
    cut(h, lambda P: np.maximum(np.maximum(7.75 - P[:, 2], .8 - ax(P)), -(P[:, 1] + 6.72)), "stripe", K) # costas da orelha
    A.nose(h, (0, -9.16, 7.0), (.32, .2, .2)); A.eyes(h, skull, (.64, -8.36, 7.32), (.55, -.83, .1), .2, -16, .42); cut(h, lambda P: np.maximum(np.abs(P[:, 0]) - .035, np.maximum(P[:, 2] - 6.85, P[:, 1] + 8.9)), "lid", K)
    A.teeth(h, [((.32, -9.0, 6.28), (.34, -9.05, 5.72), .1), ((.52, -8.5, 6.25), (.54, -8.5, 6.06), .07)]); A.add("Head", h, (0, -6.2, 6.6), "Neck")
    A.jaw(V(0, -7.7, 5.98), V(0, -8.75, 5.92), .56, .4, (0, -7.6, 6.2), [((.27, -8.95, 6.05), (.28, -9.0, 6.42), .08)], [((.3, -7.6, 5.6), (.42, -7.0, 5.15), .3)])
    A.legs([(1.25, -3.3, 4.7), (1.35, -2.7, 2.9), (1.35, -3.15, 1.1), (1.35, -3.4, 0)], [(1.15, 3.8, 4.8), (1.35, 3.0, 2.9), (1.35, 4.2, 1.4), (1.35, 3.7, 0)], (.92, .62, .52), (1.08, .66, .48), .92, ())
    for i, (nm, m, c, sh, j, up) in enumerate(A.P): # riscas nas pernas
        if nm[:5] in ("Front", "BackU", "BackD"): z0 = j[2]; g = lambda P: np.maximum(np.abs(((P[:, 2] + z0 + .22 * np.sin(P[:, 0] * 3)) % .78) - .39) - .12 * np.clip((np.sign(j[0]) * P[:, 0] + .35) * 1.6, 0, 1), np.maximum(.95 - z0 - P[:, 2], P[:, 2] + z0 - 4.6)) + .01; paint_stripes(m, g, .4)
    A.tail([(0, 5.4, 5.9), (0, 6.9, 5.2), (0, 8.4, 4.6), (0, 9.8, 5.3), (0, 10.6, 6.4)], [.36, .32, .3, .3, .22], [7.2, 9], 0, 900, .1)
    for nm, m, c, sh, j, up in A.P:
        if nm[0] == "T": g = lambda P: np.minimum(np.abs(((P[:, 1] + j[1]) % .85) - .42) - .16, 9.95 - P[:, 1] - j[1]); paint_stripes(m, g, .4)
    return A, (-12, -15.5, 8.5), (0, -1, 4.6)

# ================================================================ RAPOSA-VERMELHA (mansa)
def raposa():
    RED, DEEP, WHITE, SOCK = (222, 104, 42), (176, 70, 32), (250, 240, 222), (52, 34, 34)
    def coat(q, n):
        c = mix(RED, DEEP, .5 * ss(3.8, 4.6, q[2]) * (q[1] > -2.5)); c = mix(c, WHITE, max(ss(.75, .3, q[0]) * ss(3.3, 2.8, q[2]) * (abs(q[1]) < 4), ss(.7, .35, q[0]) * ss(-1.9, -2.5, q[1]) * ss(4.1, 3.6, q[2]))); c = mix(c, SOCK, ss(1.75, 1.2, q[2]) * (q[1] < 3.6))
        if q[1] < -3: c = mix(c, WHITE, max(ss(4.75, 4.5, q[2]), ss(.75, 1.05, q[0]) * ss(5.1, 4.8, q[2]))); c = mix(c, SOCK, max(ss(6.6, 7.1, q[2]) * (n[1] > -.2), .85 * ss(.3, .17, math.dist(q, (.45, -5.02, 5.12)))))
        if q[1] > 6: c = mix(c, WHITE, ss(6.2, 6.6, q[1]))
        return c
    A = Fera("Raposinha", coat, (150, 84, 26)); rng = np.random.default_rng(2); L = both([((.45, y, 3.3), (.72, y + .6, 2.75), .2) for y in np.linspace(-2.2, 1.8, 7)] + [((.25, -2.6 - i * .05, 3.6 - i * .3), (.4, -2.7 + i * .1, 2.9 - i * .3), .22) for i in range(3)])
    f = lambda p: tufts(blobs(p, [((0, -1.6, 3.4), (.82, 1.3, 1.02)), ((0, .2, 3.45), (.74, 1.9, .85)), ((0, 2.0, 3.5), (.78, 1.1, .88)), ((.5, -1.8, 3.3), (.42, .7, .9)), ((.5, 1.9, 3.3), (.48, .9, .9))], .5), p, L, .15)
    A.add("Body", sculpt(A.field(f), (-1.7, -3.8, 1.8), (1.7, 3.8, 5), .12, 1700), (0, 0, 3.5), None)
    NL = both([((.5 * math.sin(a), -2.9, 4.1 + .5 * math.cos(a)), (.95 * math.sin(a), -2.35, 3.7 + .92 * math.cos(a)), .2) for a in np.linspace(.3, 3, 6)])
    A.add("Neck", sculpt(A.field(lambda p: tufts(cone(p, (0, -2, 3.7), (0, -3.4, 4.7), .78, .6), p, NL, .12)), (-1.5, -4.6, 2.2), (1.5, -.9, 5.8), .11, 700), (0, -2.3, 3.9), "Body")
    CH = both([((.55, -4.2, 4.85 - i * .16), (1.14 - i * .1, -3.6 + i * .04, 4.85 - i * .34), .2) for i in range(4)])
    def skull(p):
        d = blobs(p, [((0, -4.1, 4.95), (.82, .9, .74)), ((.38, -4.35, 4.7), (.46, .6, .46))], .28); d = smin(d, cone(p, (0, -4.75, 4.75), (0, -5.75, 4.55), .46, .2), .3)
        for x in (1, -1): d = smax(d, -ellipsoid(p, (x * .46, -5.06, 5.1), (.18, .17, .15)), .05)
        d = ear(d, p, (.5, -3.85, 5.45), (.24, .05, 1), (1, -.25, -.24), 0, [(-.25, -.42), (.5, -.42), (1.02, -.16), (1.16, 0), (1.02, .16), (.5, .42), (-.25, .42)], .16, ((.66, -4.08, 5.98), (.24, .16, .44), (0, 13, 0)), .12)
        return smax(tufts(d, p, CH, .12), np.where(p[:, 1] < -4.9, 4.44 - p[:, 2], -9), .04)
    h = A.head(skull, (-1.7, -6.7, 3.5), (1.7, -2.8, 7.3), 2600, .07); A.nose(h, (0, -5.9, 4.66), (.17, .14, .13)); A.eyes(h, skull, (.44, -4.98, 5.1), (.68, -.73, .12), .165, -10, .62); A.add("Head", h, (0, -3.5, 4.7), "Neck")
    A.jaw(V(0, -4.8, 4.34), V(0, -5.55, 4.32), .28, .15, (0, -4.7, 4.44), [])
    A.legs([(.6, -1.9, 3.1), (.66, -1.5, 1.95), (.66, -1.75, .7), (.66, -1.9, 0)], [(.56, 1.95, 3.2), (.66, 1.45, 2.0), (.66, 2.35, 1.05), (.66, 2.0, 0)], (.46, .27, .2), (.55, .3, .19), .44, (.2, .5))
    A.tail([(0, 2.7, 3.7), (0, 3.6, 3.5), (0, 5, 3.3), (0, 6.3, 3.6), (0, 7.1, 4.1)], [.22, .5, .68, .58, .1], [4, 5.4], 1.1, 1100, .11); return A, (-8, -9.5, 6), (0, -.2, 3.3)

def pele(f, y0, y1, top=9.5, low=1.): # perfil do corpo esculpido, para a sela assentar nele (sem as mechas)
    from montarias import Hide
    rows = []
    for y in np.arange(y0, y1 + .01, .35):
        z = np.arange(low, top, .04); d = f(np.column_stack([0 * z, 0 * z + y, z])); q = z[d < 0]; x = np.arange(0, 5, .04); mid = (q.max() + q.min()) / 2; e = x[f(np.column_stack([x, 0 * x + y, 0 * x + mid])) < 0]; rows.append((y, e.max(), q.max(), q.min(), mid))
    R = np.array(rows); K = np.ones(3) / 3
    for c in range(1, 5): R[1:-1, c] = np.convolve(R[:, c], K, "valid")
    return Hide([tuple(r) for r in R], 2.1)
def arreio_urso(A, f, skull): # sela com manta, correias, estribos e cobertor; cabresto e rédeas de corda
    from montarias import saddle, tube, LEATHER, box
    from selas import soften, leather
    C = {**LEATHER}; H = pele(f, -3.6, 4.4); y0 = .5; m = saddle(H, y0, H.at(y0, 0)[2] - .02, 1.12, roll=True, stirrup=98, wide=60); G = [("Sela", soften(m), (0, 0, 5), "Body")]
    b = Mesh(); hd = pele(skull, -9.6, -7.4, 9, 5.9)
    hd.strap(-9.2, 0, 360, .24, .05, .07, "leather", b, 26)
    for x in (1, -1):
        pts = [hd.at(y, math.radians(a) * x, .1) for y, a in ((-9.2, 96), (-8.6, 92), (-8.0, 84), (-7.5, 66))]; tube(pts, [(.05, .11)] * 4, "leather", 6, (1, 0, 0), b); c = hd.at(-9.2, math.radians(100) * x, .14); box(c, (.12, .34, .34), "metal", b)
    G.append(("Cabresto", soften(b), (0, -6.3, 6.6), "Head")); w = Mesh(); a0 = hd.at(-9.2, math.radians(100), .2)
    for x in (1, -1):
        P = spline([(a0[0] * x, a0[1], a0[2]), (1.75 * x, -8.3, 5.1), (2.45 * x, -6.6, 4.7), (2.75 * x, -4.6, 5.6), (2.0 * x, -2.8, 7.6), (.3 * x, -1.5, 9.1)], 30)
        for j in (0, 1): tube([q + V(0, math.sin(i * .9 + j * math.pi) * .05, math.cos(i * .9 + j * math.pi) * .05) for i, q in enumerate(P)], .075, "rope", 6, (0, 1, .2), w)
    G.append(("Redea", w, (0, -4.3, 6.1), "Body")); return [link(n, g, C, leather, V(*j), None) for n, g, j, up in G]

# ================================================================ ESQUILO
def esquilo():
    RUST, DEEP, CREAM = (176, 92, 52), (122, 62, 40), (246, 226, 194)
    def coat(q, n):
        c = mix(RUST, DEEP, .5 * ss(1.7, 2.1, q[2]) * (q[1] > -1)); c = mix(c, CREAM, ss(.45, .2, q[0]) * ss(1.35, 1.0, q[2]) * (q[1] < 1.2)); c = mix(c, DEEP, .6 * ss(.45, .2, q[2]))
        if q[1] < -1.3: c = mix(c, CREAM, max(ss(2.0, 1.86, q[2]) * ss(-1.6, -1.9, q[1]), .9 * ss(.26, .15, math.dist(q, (.36, -2.02, 2.36)))))
        if q[1] > 1.5: c = mix(c, (214, 138, 84), .7 * ss(.2, 0, q[0]) * ss(4.4, 5.2, q[2]))
        return c
    A = Fera("Esquilo", coat, (54, 32, 24)); f = lambda p: blobs(p, [((0, -.7, 1.5), (.52, .75, .58)), ((0, .35, 1.5), (.66, .95, .72)), ((0, .85, 1.35), (.6, .6, .64))], .3)
    A.add("Body", sculpt(A.field(f), (-1.2, -2, .4), (1.2, 2, 2.6), .08, 800), (0, 0, 1.5), None)
    A.add("Neck", sculpt(A.field(lambda p: cone(p, (0, -.9, 1.6), (0, -1.5, 2.05), .5, .46)), (-.8, -2.2, .9), (.8, -.2, 2.8), .08, 260), (0, -1, 1.7), "Body")
    def skull(p):
        d = blobs(p, [((0, -1.75, 2.2), (.56, .62, .5)), ((.26, -1.95, 2.02), (.32, .4, .3)), ((0, -2.25, 2.0), (.24, .34, .2))], .16); d = ear(d, p, (.32, -1.6, 2.55), (.22, .05, 1), (1, -.25, -.22), 0, [(-.15, -.24), (.3, -.23), (.58, -.07), (.64, 0), (.58, .07), (.3, .23), (-.15, .24)], .09, ((.4, -1.74, 2.82), (.13, .09, .22), (0, 12, 0)), .06)
        return tufts(d, p, both([((.38, -1.6, 3.0), (.44, -1.55, 3.32), .07)]), .05)
    h = A.head(skull, (-1.1, -2.9, 1.4), (1.1, -.9, 3.5), 1500, .05); A.nose(h, (0, -2.57, 2.08), (.09, .07, .065)); A.eyes(h, skull, (.36, -2.02, 2.32), (.8, -.6, .12), .125, 0, .75, .5, 1., .8, .85); A.add("Head", h, (0, -1.4, 2.05), "Neck")
    A.legs([(.42, -.75, 1.35), (.45, -.6, .8), (.45, -.75, .3), (.45, -.85, 0)], [(.46, .7, 1.3), (.56, .35, .75), (.56, .85, .35), (.56, .55, 0)], (.27, .16, .11), (.42, .22, .12), .24, ())
    A.tail([(0, 1.2, 1.4), (0, 2.0, 1.7), (0, 2.35, 2.9), (0, 2.15, 4.1), (0, 2.7, 4.75), (0, 3.2, 4.3)], [.2, .5, .66, .7, .62, .3], [], .7, 900, .1); return A, (-5.5, -5.2, 4.2), (0, .4, 2.2)

# ================================================================ CORUJA (asas abertas; no jogo BirdPose fecha)
def coruja():
    BROWN, DARK, CREAM, WARM = (150, 96, 62), (96, 58, 40), (246, 230, 200), (196, 122, 72)
    def coat(q, n):
        c = mix(BROWN, DARK, .35 * ss(-.2, .5, n[1])); front = ss(-.05, -.45, n[1]); v = math.sin(q[2] * 8 + 2.4 * abs(math.sin(q[0] * 5.2))) # peito com penas em V
        if q[0] < 1.05 and q[2] < 2.9: c = mix(c, mix(CREAM, WARM, ss(.72, .95, v)), front * ss(.95, .7, q[0]))
        if q[2] > 2.7 and q[0] < 1: disc = ss(.56, .4, math.hypot(q[0] - .38, (q[2] - 3.22) * 1.05)); c = mix(c, CREAM, disc * front); c = mix(c, DARK, .8 * ss(.1, .02, abs(math.hypot(q[0] - .38, (q[2] - 3.22) * 1.05) - .56)) * front)
        if q[0] > 1.0: c = mix(c, DARK, .75 * ss(.2, .8, math.sin(q[0] * 6.5 + .8 * math.sin(q[2] * 5)))); c = mix(c, CREAM, .5 * ss(1.35, 1.1, q[2]) * (q[1] < .1))
        return c
    A = Fera("Coruja", coat, (250, 196, 40)); A.C["horn"] = (74, 62, 56); A.C["beak"] = (92, 78, 66)
    f = lambda p: blobs(p, [((0, .1, 1.75), (.86, .78, 1.15)), ((0, -.05, 2.3), (.78, .7, .7)), ((0, .4, .95), (.5, .5, .5))], .35); A.add("Body", sculpt(f, (-1.3, -1.3, .2), (1.3, 1.5, 3.3), .09, 1100), (0, 0, 1.7), None)
    HT = both([((.5, .0, 3.75), (.86, -.12, 4.3), .17), ((.42, -.1, 3.72), (.68, -.22, 4.08), .12)])
    def skull(p):
        d = blobs(p, [((0, 0, 3.2), (.86, .76, .72)), ((.38, -.42, 3.2), (.44, .3, .46))], .2)
        for x in (1, -1): d = smin(d, cone(p, (x * .08, -.72, 3.42), (x * .72, -.42, 3.86), .08, .1), .12)
        return tufts(d, p, HT, .1)
    h = A.head(skull, (-1.4, -1.3, 2.2), (1.4, 1.1, 4.6), 1700, .07); A.eyes(h, skull, (.36, -.6, 3.24), (.22, -.97, .02), .27, -14, .55, .5, 1., .86, .93)
    q = sculpt(lambda p: smin(cone(p, (0, -.68, 3.1), (0, -.98, 2.98), .14, .1), cone(p, (0, -.98, 2.98), (0, -.96, 2.72), .1, .02), .05), (-.3, -1.3, 2.5), (.3, -.4, 3.4), .045, 160); q.G = ["beak"] * len(q.G); h.merge(q); A.add("Head", h, (0, .05, 2.7), "Body")
    def wing(p, a, b, w0, w1, n, seed): # penas lado a lado, pontas soltas embaixo
        d = cone(p, a, b, .2, .14)
        for i in range(n):
            t = i / max(1, n - 1); top = a + (b - a) * t; long = w0 + (w1 - w0) * t; end = top + V(.16 + .5 * t * seed, .04 * (i % 2), -long); d = smin(d, fin(p, smooth_poly([(0, -.26), (long * .8, -.24), (long, 0), (long * .8, .24), (0, .26)], 1), top, end - top, (1, 0, 0), .075, .12, 0, rim=.4), .05)
        return d
    for x in (1, -1):
        a, b, c = V(.72, .12, 2.55), V(2.1, .16, 2.75), V(3.5, .2, 2.5); u = sculpt(lambda p: wing(p, a, b, 1.35, 1.6, 6, .1), (.3, -.4, .6), (2.9, .7, 3.2), .075, 700); w = sculpt(lambda p: wing(p, b, c, 1.6, 1.15, 7, 1.), (1.7, -.4, .5), (4.7, .8, 3.2), .075, 800); n = "L" if x > 0 else "R"
        A.add("WingU" + n, u if x > 0 else mirror(u), a * V(x, 1, 1), "Body"); A.add("WingD" + n, w if x > 0 else mirror(w), b * V(x, 1, 1), "WingU" + n)
        g = Mesh(); spikes(g, [([(x * .36, .1, .75), (x * .36, 0, .25), (x * .36, -.02, .1)], .16)] + [([(x * .36, 0, .14), (x * (.36 + k * .2), -.3, .16), (x * (.36 + k * .27), -.55, .02)], .1) for k in (-1, 0, 1)]); A.add("Foot" + n, g, (x * .36, .1, .8), "Body")
    A.add("T1", sculpt(lambda p: np.min([fin(p, smooth_poly([(0, -.2), (1.1, -.22), (1.3, 0), (1.1, .22), (0, .2)], 1), (k * .16, .55, 1.0), (k * .13, .55, -.8), (1, 0, 0), .06, .1, 0, rim=.4) for k in (-2, -1, 0, 1, 2)], 0), (-1.2, .1, -.4), (1.2, 1.9, 1.5), .06, 420), (0, .55, 1.0), "Body"); return A, (-4.2, -7.5, 3.8), (0, 0, 2.2)

# ================================================================ DRAGÃO AZUL (montaria do céu)
def dragao():
    BLUE, DEEP, TEAL, PALE = (38, 116, 178), (30, 58, 146), (44, 168, 184), (112, 206, 212); rng = np.random.default_rng(12)
    seeds = {}
    def coat(q, n):
        c = mix(BLUE, DEEP, ss(3.6, 1.2, q[2])); c = mix(c, TEAL, ss(5.4, 8.8, q[2]) * .85 + .25 * max(0, n[2])); c = mix(c, DEEP, .45 * ss(6.5, 9, q[1]))
        belly = ss(.95, .6, q[0]) * max(ss(-.05, -.5, n[1]) * (q[1] < -2.6), ss(-.3, -.75, n[2])) * (q[2] > 2.4) # placas do peito e da barriga
        if q[1] > -9.4 or q[2] < 9.6: k = q[2] * 1.0 - q[1] * .55; c = mix(c, mix(PALE, BLUE, .75 * ss(.16, .05, abs(k % .62 - .31) * -1 + .31)), belly * (q[1] > -7.2))
        s_ = math.sin(q[0] * 5 + q[1] * 4.3) * math.sin(q[1] * 5.2 - q[2] * 4.1) * math.sin(q[2] * 5.6 + q[0] * 3.3); return mix(c, DEEP, .35 * ss(.25, .6, abs(s_)) * (1 - belly)) # escamas
    A = Fera("Dragao", coat, (255, 214, 70)); A.C.update(horn=(84, 92, 112), claw=(40, 44, 62)); A.web = lambda p, n: mix(mix(TEAL, (30, 108, 160), ss(6, 17, p[0] if p[0] > 0 else -p[0])), PALE, .28 * abs(n[2])) * (.92 + .1 * noise(p, 1.1))
    f = lambda p: blobs(p, [((0, -2.3, 5.5), (1.75, 2.3, 1.95)), ((0, .4, 5.35), (1.6, 3.0, 1.7)), ((0, 2.9, 5.4), (1.55, 2.0, 1.6)), ((1.15, -2.5, 5.3), (.9, 1.5, 1.7)), ((1.1, 2.9, 5.1), (.95, 1.6, 1.6)), ((1.25, 2.3, 6.8), (.6, .9, .55))], .9)
    b = sculpt(A.field(f), (-2.9, -5.5, 2.6), (2.9, 5.8, 8.4), .16, 2800); spikes(b, [([(0, y, 6.75), (0, y + .2, 7.2), (0, y + .65, 7.5)], .3) for y in (2.7, 3.6, 4.4)]); A.add("Body", b, (0, 0, 5.4), None)
    NK = spline([(0, -3.0, 6.0), (0, -4.7, 7.3), (0, -5.5, 9.0), (0, -6.2, 10.4)], 9); NR = np.interp(np.linspace(0, 1, 9), [0, .35, 1], [1.55, 1.12, .86])
    def neck(p):
        d = cone(p, NK[0], NK[1], NR[0], NR[1])
        for i in range(1, 8): d = smin(d, cone(p, NK[i], NK[i + 1], NR[i], NR[i + 1]), .2)
        return d
    n = sculpt(A.field(neck), (-1.9, -7.6, 4.2), (1.9, -1.2, 11.6), .14, 1500); spikes(n, [([NK[i] + V(0, NR[i] * .75, NR[i] * .45), NK[i] + V(0, NR[i] + .35, NR[i] * .5 + .35), NK[i] + V(0, NR[i] + .9, NR[i] * .5 + .55)], .24) for i in (2, 3, 4, 5, 6, 7)]); A.add("Neck", n, (0, -3.4, 6.3), "Body")
    def skull(p):
        d = blobs(p, [((0, -6.9, 10.9), (1.08, 1.3, .92)), ((.6, -7.1, 10.5), (.66, .9, .62))], .35); d = smin(d, cone(p, (0, -7.8, 10.75), (0, -9.7, 10.35), .78, .66), .4); d = smin(d, ellipsoid(p, (0, -9.9, 10.5), (.72, .55, .5)), .25)
        for x in (1, -1): d = smin(d, cone(p, (x * .4, -8.45, 11.35), (x * 1.05, -7.2, 11.75), .17, .24), .22); d = smin(d, ellipsoid(p, (x * .36, -10.1, 10.86), (.26, .34, .2)), .15); d = smax(d, -ellipsoid(p, (x * .38, -10.42, 10.88), (.12, .16, .1)), .04); d = smax(d, -ellipsoid(p, (x * .86, -7.95, 11.05), (.3, .32, .24)), .08)
        return smax(d, np.where(p[:, 1] < -7.6, 9.98 - p[:, 2] + .06 * np.sin(p[:, 1] * 3), -9), .08)
    h = A.head(skull, (-2, -11.4, 9), (2, -5, 12.8), 2600, .1); H = []
    for x in (1, -1): H += [([(x * .62, -6.6, 11.55), (x * 1.0, -5.7, 12.3), (x * 1.15, -4.9, 13.5), (x * .95, -4.6, 14.2)], .34), ([(x * 1.05, -6.7, 11.0), (x * 1.75, -5.9, 11.25), (x * 2.3, -5.0, 11.9)], .24), ([(x * 1.05, -6.7, 10.4), (x * 1.65, -6.1, 10.3), (x * 2.05, -5.3, 10.6)], .2), ([(x * .75, -7.4, 11.8), (x * .95, -6.9, 12.3), (x * 1.0, -6.5, 12.7)], .15)]
    spikes(h, H + [([(0, -9.7, 11.0), (0, -9.75, 11.5), (0, -9.45, 11.95)], .25), ([(0, -8.0, 11.4), (0, -7.8, 11.75), (0, -7.4, 12.0)], .16), ([(0, -7.0, 11.75), (0, -6.7, 12.2), (0, -6.2, 12.5)], .2)])
    A.eyes(h, skull, (.86, -7.95, 11.05), (.82, -.56, .1), .25, -18, .42, .3, 2.6, .9); A.teeth(h, [((.5, -10.05, 10.05), (.54, -10.1, 9.62), .1), ((.62, -9.4, 10.02), (.64, -9.4, 9.78), .08), ((.66, -8.9, 10.0), (.68, -8.9, 9.78), .08)]); A.add("Head", h, (0, -6.3, 10.6), "Neck")
    A.jaw(V(0, -7.5, 9.72), V(0, -9.75, 9.72), .7, .56, (0, -7.3, 9.95), [((.42, -9.95, 9.85), (.44, -10.0, 10.25), .08)], [((.35, -8.6, 9.3), (.42, -8.1, 8.75), .22), ((0.01, -9.6, 9.3), (0, -9.7, 8.8), .2)])
    A.legs([(1.55, -2.6, 5.0), (1.75, -2.0, 3.1), (1.75, -2.5, 1.15), (1.75, -2.9, 0)], [(1.5, 2.9, 5.0), (1.75, 2.1, 3.0), (1.75, 3.35, 1.4), (1.75, 2.9, 0)], (1.02, .7, .56), (1.25, .78, .54), 1.05, ())
    T = [(0, 4.2, 5.5), (0, 6.2, 5.0), (0, 8.4, 4.1), (0, 10.8, 3.9), (0, 13, 4.7), (0, 14.4, 5.8)]; A.tail(T, [1.15, .95, .74, .54, .34, .08], [6.6, 9.2], 0, 1500, .15); Q = spline(T, 40)
    for nm, m, c, sh, j, up in A.P: # crista do rabo, cada espinho no seu gomo
        if nm[0] == "T": lo, hi = {"1": (5.2, 6.4), "2": (6.8, 9.0), "3": (9.4, 13.8)}[nm[1]]; g = Mesh(); R = np.interp(Q[:, 1], [4.2, 14.4], [1.1, .1]); spikes(g, [([q + V(0, 0, w * .7), q + V(0, .25, w + .25), q + V(0, .75, w + .45)], .22) for q, w in zip(Q[::3], R[::3]) if lo <= q[1] <= hi]); m.merge(type(m)() if not g.P else _shift(g, j))
    s_, e, w = V(1.45, 2.3, 6.9), V(4.6, 1.5, 9.6), V(7.6, .6, 12.4); out = V(-.15, -.35, .92); out /= np.linalg.norm(out)
    F = [[w, V(12, .4, 13.2), V(16.5, 1.6, 12.8), V(20.5, 4, 11)], [w, V(11, 3, 12.2), V(14.5, 6, 11), V(17, 9, 9)], [w, V(9.6, 4.2, 11.2), V(11.4, 7.6, 9.8), V(12.4, 10.6, 8)], [w, V(7.6, 3.6, 10.6), V(7.6, 6.8, 9.2), V(7.2, 9.6, 7.6)]]
    arm = lambda p: smin(smin(cone(p, s_, e, .62, .4), cone(p, e, w, .42, .32), .15), ellipsoid(p, w, (.46, .46, .46)), .1)
    U = sculpt(arm, (.4, -.8, 5.8), (8.6, 3.6, 13.4), .15, 700); sheet(U, [F[3], [e * .35 + s_ * .65 + V(0, 0, .1), V(3.4, 4, 8), V(3.6, 6, 7.2), V(3.2, 7.4, 6.4)][::1]], out, scallop=.2)
    sheet(U, [[s_ * .35 + e * .65, V(3.4, 4, 8), V(3.6, 6, 7.2), V(3.2, 7.4, 6.4)], [s_, V(1.7, 3.6, 6.6), V(1.6, 4.4, 6.2), V(1.5, 5, 5.8)]], out, scallop=.2); spikes(U, [([w, w + V(-.1, -.7, .9), w + V(-.3, -.6, 1.9)], .3)])
    D = Mesh()
    for Z, rr in zip(F, (.27, .2, .2, .18)):
        q = spline(Z, 7); rad = np.linspace(rr, .04, 7); D.merge(sculpt(lambda p: np.min([cone(p, q[i], q[i + 1], rad[i], rad[i + 1]) for i in range(6)], 0), q.min(0) - .5, q.max(0) + .5, .12, 260))
    sheet(D, F, out)
    U, D = {1: U, -1: mirror(U)}, {1: D, -1: mirror(D)}
    for x, k in ((1, "L"), (-1, "R")): A.add("WingU" + k, U[x], s_ * V(x, 1, 1), "Body"); A.add("WingD" + k, D[x], w * V(x, 1, 1), "WingU" + k)
    A.gear = lambda: arreio_dragao(A, f, skull); return A, (-24, -27, 16), (0, .5, 7)
def _shift(g, j): g.P = [p - j for p in g.P]; return g
def arreio_dragao(A, f, skull): # sela rebitada de fivelas douradas; rédea de gomos de couro
    from montarias import saddle, tube, LEATHER, box
    from selas import soften, leather
    C = {**LEATHER}; H = pele(f, -3.4, 2.6); m = saddle(H, -.3, H.at(-.3, 0)[2] - .02, 1., stirrup=100, wide=64, studs=True); G = [("Sela", soften(m), (0, 0, 5.4), "Body")]; hd = Mesh()
    for x in (1, -1):
        c = V(x * .86, -9.5, 10.25); a = np.linspace(0, 2 * math.pi, 13); tube([c + V(x * .06, math.cos(t) * .3, math.sin(t) * .3) for t in a], .075, "metal", 6, (1, 0, 0), hd)
    w = Mesh()
    for x in (1, -1):
        P = spline([(x * .92, -9.5, 9.95), (x * 1.5, -8.6, 7.6), (x * 2.2, -6.6, 6.2), (x * 2.5, -4.4, 6.6), (x * 1.7, -2.9, 8.2), (x * .3, -2.1, 9.1)], 27)
        for i, (a, b) in enumerate(zip(P, P[1:])): tube([a, a + (b - a) * .84], [.17, .17], "leather" if i % 2 else "edge", 6, (0, 1, .2), w)
    G += [("Cabresto", soften(hd), (0, -6.3, 10.6), "Head"), ("Redea", soften(w), (0, -3.4, 6.3), "Neck")]; return [link(n, g, C, leather, V(*j), None) for n, g, j, up in G]
def arreio_lobo(A, f, skull): # sela com cobertor e armadura de couro com friso azul e dourado (placas de ombro, quadril, peito e caneleiras)
    from montarias import saddle, tube, LEATHER, box
    from selas import soften, leather
    C = {**LEATHER, "plate": (106, 70, 54), "trim": (150, 152, 158), "blue": (58, 66, 156), "gold": (230, 190, 60)}; H = pele(f, -4, 4.4, 9, 3); m = saddle(H, .2, H.at(.2, 0)[2] + .12, .82, roll=True, wide=80)
    full = lambda p: np.min([g(p) for g in A.F[:6]], 0); W = pele(full, -4.2, 4.6, 9, 3.3); arm = Mesh()
    for s in (-1, 1):
        for y0, y1, a0, a1 in ((-4.0, -1.9, 26, 118), (2.2, 4.2, 26, 112)):
            span = sorted((s * a0, s * a1)); W.drape([y0, (y0 + y1) / 2, y1], *span, .3, .14, "plate", arm)
            for u, v, k, g in ((a1 - 9, a1, .2, "gold"), (a1 - 18, a1 - 9, .19, "blue"), (a0, a0 + 6, .21, "trim"), (a0 + 38, a0 + 44, .21, "trim")): W.drape([y0 - .02, y1 + .02], *sorted((s * u, s * v)), .3, k, g, arm, 4)
            for y in (y0, y1): W.drape([y - .07, y + .07], *span, .3, .22, "trim", arm)
            p = W.at((y0 + y1) / 2, math.radians(a0 + 25) * s, .42); tube([p - V(s * .1, 0, 0), p + V(s * .02, 0, 0)], [(.3, .42), (.24, .34)], "gold", 4, (0, 1, 1), arm)
    m.merge(arm); G = [("Sela", soften(m), (0, 0, 5.8), "Body")]
    for n, a, b, ra, rb in (("F", V(1.05, -2.36, 3.0), V(1.05, -2.72, 1.35), .5, .4), ("T", V(1.05, 3.72, 2.3), V(1.05, 3.6, 1.0), .42, .38)):
        for x, k in ((1, "L"), (-1, "R")):
            X = V(x, 1, 1); g = Mesh(); u, v = a * X, b * X; tube([u, (u + v) / 2, v], [ra, (ra + rb) / 2, rb], "plate", 10, m=g)
            for t, w, c in ((0, .05, "trim"), (.8, .05, "blue"), (.92, .06, "gold")): q = u + (v - u) * t; e = ra + (rb - ra) * t; tube([q, q + (v - u) * .09], [e + w, e + w], c, 10, m=g)
            G.append(("Greva" + n + k, soften(g), ((1.05, -2.3, 3.35) if n == "F" else (1.05, 2.4, 3.5)), "x")); G[-1] = (G[-1][0], G[-1][1], tuple(V(*G[-1][2]) * X), "x")
    return [link(n, g, C, leather, V(*j), None) for n, g, j, up in G]

ALL = {"Esquilo": esquilo, "Coruja": coruja, "Dragao": dragao, "Urso": urso, "Lobo": lobo, "Tigre": tigre, "Raposinha": raposa}
if __name__ == "__main__":
    reset(); A, cam, aim = ALL[sys.argv[2]](); A.fuse(); from olhos import aplica, fechado; A.P = aplica(A.name, A.P); export(A.name, A.P, sys.argv[1], "Modelo original do jogo"); G = A.gear() if hasattr(A, "gear") else []; G and export("Sela" + A.name, G, sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 3:
        if "PELADO" in os.environ: G = []
        cam = [float(v) for v in os.environ["CAM"].split(",")] if "CAM" in os.environ else cam; aim = [float(v) for v in os.environ["OLHA"].split(",")] if "OLHA" in os.environ else aim; items = []
        items = [(m, c, sh, M) for n, m, c, sh, M in fechado(A.P + G, float(os.environ.get("PISCA", 0)))]
        photo(items, sys.argv[3], cam, aim, float(os.environ.get("LENTE", 33)))
