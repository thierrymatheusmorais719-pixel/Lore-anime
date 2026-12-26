"""Traje Vento Livre: roupa original do lutador que estica. Cabelo cor de cobre jogado pelo vento, testeira com placa, jaqueta verde-água
cruzada com três rajadas de vento nas costas, faixa de pano na cintura e nos punhos, calça bufante cor de ameixa e bota de sola lisa.
Medidas em studs, no centro de cada peça do corpo R6. Frente = -Y, para cima = +Z.

Uso: python vento.py pasta_saida [foto.png]
"""
import sys, time
from multiprocessing import Pool
from sculpt import *

TAU = 2 * math.pi
c3 = lambda *c: np.array(c, float) / 255
AGUA, AGUA2, AMBAR, CREME, AMEIXA, AMEIXA2, CORDA, CORAL, BRONZE, COBRE, MEL, NOITE = (c3(*c) for c in ((34, 158, 154), (18, 104, 112), (255, 186, 74), (244, 232, 208), (104, 68, 140), (52, 32, 74), (222, 188, 132), (226, 96, 70), (214, 150, 74), (196, 88, 44), (255, 178, 92), (36, 34, 58)))
COR = dict(agua=AGUA, agua2=AGUA2, ambar=AMBAR, creme=CREME, ameixa=AMEIXA, corda=CORDA, coral=CORAL, bronze=BRONZE, cobre=COBRE, noite=NOITE * 1.25)
INK = {"base": (255, 255, 255), **{k: (255, 255, 255) for k in COR}}
def box(p, c, h, r):
    q = np.abs(p - np.array(c, float)) - (np.array(h, float) - r); return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(1), 0) - r
def rim2(p, hx, hy, r, c=(0, 0)): # contorno de um retângulo redondo visto de cima
    q = np.abs(p[:, :2] - np.array(c)) - np.array([hx - r, hy - r]); return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(1), 0) - r
def hoop(p, z, hx, hy, r, th, c=(0, 0), tall=1.): return (np.hypot(rim2(p, hx, hy, r, c), (p[:, 2] - z) / tall) - th) * min(1, tall ** -.5 if tall > 1 else 1)
GUST = [[(-.62, -.3), (-.2, -.12), (.2, .1), (.5, .42), (.56, .62)], [(-.6, .02), (-.24, .14), (.06, .32), (.24, .56), (.26, .7)], [(-.5, .34), (-.28, .42), (-.1, .56), (-.04, .7)]]
def gust2(u, v, size, wide): # distância até o emblema no plano: três rajadas que nascem finas, engrossam e afinam
    d = np.full(len(u), 9.); p = np.stack([u, np.zeros(len(u)), v], 1)
    for line in GUST:
        q = spline([(x * size, 0, (z - .2) * size) for x, z in line], 13); t = np.linspace(0, 1, 13); w = wide * (.3 + np.sin(math.pi * t ** .8) * .9)
        for i in range(12): d = np.minimum(d, cone(p, q[i], q[i + 1], w[i], w[i + 1]))
    return d
def step(x, a, b): t = min(1., max(0., (x - a) / (b - a))); return t * t * (3 - 2 * t)
def one(f, p): return float(f(np.array(p, float)[None])[0])
def ao(f, p, n, k=.14): return .62 + .38 * min(1, max(0, one(f, p + n * k) / k)) # escurece as dobras
def cut(m, names): # corta cada aresta exatamente onde a tinta muda: a divisa sai reta
    L = names(m.P); mid = {}
    for t in m.T:
        for i in range(3):
            a, b = t[i], t[(i + 1) % 3]; k = (min(a, b), max(a, b))
            if L[a] == L[b] or k in mid: continue
            lo, hi = m.P[k[0]], m.P[k[1]]
            for _ in range(9):
                c = (lo + hi) / 2
                if names([c])[0] == L[k[0]]: lo = c
                else: hi = c
            n = m.N[a] + m.N[b]; mid[k] = len(m.P); m.P.append((lo + hi) / 2); m.N.append(n / (np.linalg.norm(n) or 1))
    out = []
    for t in m.T:
        k = [mid.get((min(t[i], t[(i + 1) % 3]), max(t[i], t[(i + 1) % 3]))) for i in range(3)]; n = sum(q is not None for q in k)
        if n == 0: out.append(t)
        elif n == 3: out += [(t[0], k[0], k[2]), (k[0], t[1], k[1]), (k[2], k[1], t[2]), tuple(k)]
        else:
            i = next(i for i in range(3) if k[i] is not None and (n == 1 or k[(i + 1) % 3] is not None)); a, b, c = t[i], t[(i + 1) % 3], t[(i + 2) % 3]; x, y = k[i], k[(i + 1) % 3]
            out += [(a, x, c), (x, b, c)] if n == 1 else [(x, b, y), (a, x, y), (a, y, c)]
    m.T = out; m.G = ["base"] * len(out)
def dye(m, f, pick, tone=None, size=.12): # pick(p) = nome da tinta; tone(p) = variação da cor
    names = lambda P: np.array([pick(p) for p in P])
    for k in sorted(set(names(m.P))): refine(m, lambda P: np.where(names(P) == k, -1., 1.), size)
    cut(m, names); m.G = list(names([sum(m.P[i] for i in t) / 3 for t in m.T]))
    return m, lambda p, n, g: (COR[g] if tone is None else tone(p, COR[g])) * ao(f, p, n) * (.9 + .1 * max(0., n[2]))

def jaqueta(): # tronco e cinto: a lapela cruza do ombro esquerdo até o lado direito da cintura
    lap = lambda p: p[:, 2] - .95 + (p[:, 0] + .5) * 1.25 # linha da lapela na frente
    def f(p):
        flare = .05 * smooth(p[:, 2], [-.7, -.5, .4, 1], [1, .3, 0, .2]); q = p.copy(); q[:, :2] /= (1 + flare)[:, None]
        d = box(q, (0, 0, .13), (1.06, .575, .93), .2)
        d = smin(d, np.maximum(np.abs(lap(q)) / 1.6 - .055, np.maximum(np.abs(q[:, 1] + .56) - .075, np.maximum(-.62 - q[:, 2], q[:, 2] - 1.0))), .03) # lapela
        neck = np.hypot(p[:, 0] / 1.05, (p[:, 1] - .05)); wall = np.maximum(np.abs(neck - .6 - .12 * (p[:, 2] - 1)) - .06, np.maximum(.85 - p[:, 2], p[:, 2] - 1.2 - .16 * np.clip(p[:, 1], -.3, .6))); gap = .3 - np.hypot(p[:, 0], p[:, 1] + .7)
        d = smin(d, smax(wall, gap, .05), .05) # gola alta, aberta na frente
        d = np.minimum(d, hoop(p, -.6, 1.03, .56, .2, .05)) # barra
        back = np.maximum(gust2(-p[:, 0], p[:, 2] - .24, .8, .075), np.abs(p[:, 1] - .57) - .07); d = smin(d, back, .025) # emblema nas costas
        sash = box(p, (0, 0, -.82), (1.1 , .61, .19), .16) - .012 * np.sin(p[:, 2] * 34 + p[:, 0] * 3.2); d = np.minimum(d, sash * .85)
        knot = smin(ellipsoid(p, (.5, -.66, -.8), (.17, .13, .17)), ellipsoid(p, (.68, -.66, -.86), (.13, .1, .13)), .05); d = np.minimum(d, knot)
        for a, b, r in (((.52, -.7, -.86), (.42, -.78, -1.35), .06), ((.62, -.7, -.88), (.78, -.8, -1.22), .055)): d = np.minimum(d, box(p @ rot(0, 0, 0), ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2), (.1, .035, .27), .03))
        return d
    def pick(p):
        x, y, z = p; side = float(lap(p[None])[0])
        if z < -.652: return "ambar" if y < -.68 and z < -1.24 else "coral"
        if z < -.545: return "ambar"
        if y > .597 and z < .82: return "ambar"
        if z > 1.1 + .14 * min(.6, max(-.3, y)): return "ambar"
        if y < -.45 and abs(side) / 1.6 < .068 and z < 1.0: return "ambar"
        if y < -.5 and side > 0 and x < .62 and z < 1.02: return "creme"
        return "agua"
    def tone(p, c):
        if p[2] < -.652: return c * (.9 + .1 * math.sin(p[2] * 34 + p[0] * 3.2))
        return c * (1 - .2 * step(-p[2], -.3, .7))
    return dye(sculpt(f, (-1.35, -1.0, -1.55), (1.35, .95, 1.5), .042, 2400), f, pick, tone)
def manga(): # manga curta e faixa no punho
    def f(p):
        z = p[:, 2]; b = .57 + .05 * smooth(z, [.05, .35, .7, 1], [0, 1, .7, 0]) + .012 * np.sin(np.arctan2(p[:, 1], p[:, 0]) * 9) * smooth(z, [.1, .3, .9], [1, .8, 0]); q = p.copy(); q[:, :2] /= (b / .57)[:, None]
        d = box(q, (0, 0, .56), (.57, .57, .46), .15); d = np.minimum(d, hoop(p, .12, .555, .555, .16, .062, tall=1.5))
        d = np.minimum(d, box(p, (0, 0, -.52), (.535, .535, .3), .12)); return np.minimum(d, box(p, (0, 0, -.5), (.55, .55, .27), .1) - .014 * np.sin(z * 40 + np.arctan2(p[:, 1], p[:, 0]) * 2))
    def pick(p):
        if p[2] > .215: return "agua"
        if p[2] > -.1: return "ambar"
        return "creme" if p[2] > -.72 else "coral"
    return dye(sculpt(f, (-.8, -.8, -.95), (.8, .8, 1.15), .036, 1500), f, pick, None, .16)
def perna(): # calça bufante, faixa na canela e bota
    def f(p):
        z = p[:, 2]; a = np.arctan2(p[:, 1], p[:, 0]); k = smooth(z, [-.36, -.22, .1, .5, 1], [.5, .6, .64, .57, .52]); fold = .02 * np.sin(a * 7 + 1.5 * np.sin(z * 3)) * smooth(z, [-.36, -.1, .9], [1, .8, .1])
        q = p.copy(); q[:, 0] /= np.minimum(k + fold, .565) / .5; q[:, 1] /= (k + fold) / .5; d = box(q, (0, 0, .32), (.5, .5, .68), .16)
        for y in (-.4, -.49, -.58): d = np.minimum(d, hoop(p, y, .485, .485, .15, .06))
        boot = smin(box(p, (0, .0, -.76), (.53, .55, .17), .12), ellipsoid(p, (0, -.42, -.79), (.5, .5, .2)), .1); d = np.minimum(d, boot); d = np.minimum(d, hoop(p, -.63, .5, .5, .16, .055))
        d = np.minimum(d, np.maximum(rim2(p, .56, .76, .34, (0, -.17)), np.abs(z + .93) - .07) - .02)
        return np.maximum(d, -1.0 - z)
    def pick(p):
        x, y, z = p
        if z > -.335: return "ameixa"
        if z > -.6: return "creme"
        if z > -.665: return "ambar"
        return "coral" if z > -.845 else "noite"
    return dye(sculpt(f, (-.75, -1.1, -1.08), (.75, .8, 1.1), .036, 1900), f, pick, lambda p, c: c * (1 - .22 * step(-p[2], -.3, .4) if p[2] > -.335 else 1))
# ---- cabelo: touca presa e cachos soltos (cada cacho é uma malha que balança)
def strand(p, pts, rs):
    d = np.full(len(p), 9.)
    for a, b, r0, r1 in zip(pts[:-1], pts[1:], rs[:-1], rs[1:]):
        if np.linalg.norm(np.array(b) - np.array(a)) > abs(r0 - r1) + 1e-3: d = smin(d, cone(p, a, b, r0, r1), .02)
    return d
def curl(yaw, lift, long, size, r, turn=1, sweep=0., root=.38, tip=.3, base=(0, .1, .1)):
    """Mecha de vento: sai da cabeça na direção (yaw, lift), afina e termina em gancho. sweep = o quanto deita para o lado."""
    d = V(math.sin(yaw) * math.cos(lift), -math.cos(yaw) * math.cos(lift), math.sin(lift)); up = V(0, 0, 1) - d * d[2]; up /= np.linalg.norm(up); side = np.cross(d, up); b = V(*base); pts = []
    for u in np.linspace(0, 1, 8): pts.append(b + d * (root + long * u) + up * .3 * long * math.sin(u * 2.1) * turn + side * sweep * u * u)
    go = pts[-1] - pts[-2]; go /= np.linalg.norm(go); n = up - go * (go @ up); n /= np.linalg.norm(n); c = pts[-1] + n * size * turn
    for u in np.linspace(0, 1, 9)[1:]:
        a = u * tip * TAU; k = size * (1 - .5 * u); pts.append(c + go * math.sin(a) * k - n * turn * math.cos(a) * k)
    t = np.linspace(0, 1, len(pts)); return pts, list(r * np.minimum(1, (t + .3) / .5) * (1 - t) ** 1.05 + .01)
def touca():
    def f(p):
        d = ellipsoid(p, (0, .07, .1), (.74, .76, .76)); d = d + .03 * np.sin(np.arctan2(p[:, 0], p[:, 1]) * 13) * np.clip(p[:, 2] + .6, 0, .7)
        face = smax(p[:, 1] + .28, p[:, 2] - .2, .1); d = smax(d, -face, .08); return smax(d, -.42 + .12 * np.cos(np.arctan2(p[:, 0], p[:, 1]) * 9) * .5 - p[:, 2], .06)
    def g(p):
        band = np.maximum(np.abs(np.hypot(p[:, 0], p[:, 1] - .04) - .745) - .035, np.abs(p[:, 2] - .33 - .1 * p[:, 1]) - .1)
        plate = np.maximum(np.hypot(p[:, 0], (p[:, 2] - .27)) - .2, np.abs(p[:, 1] + .74) - .07); swirl = np.maximum((np.abs(p[:, 0]) / .075 + np.abs(p[:, 2] - .27) / .13 - 1) * .06, np.abs(p[:, 1] + .8) - .04)
        return np.minimum(np.minimum(band, smax(plate, plate - 1, .02)), swirl)
    h = lambda p: np.minimum(np.minimum(f(p), g(p)), smin(ellipsoid(p, (.12, .78, .4), (.15, .1, .12)), ellipsoid(p, (-.12, .78, .4), (.15, .1, .12)), .03))
    def pick(p):
        q = p[None]; x, y, z = p
        if g(q)[0] < f(q)[0] - .004 or y > .8:
            return "ambar" if y < -.755 and math.hypot(x, z - .27) < .23 and not (y > -.822 and math.hypot(x, z - .27) < .165) else "noite"
        return "cobre"
    return dye(sculpt(h, (-.95, -.95, -.75), (.95, 1.05, .95), .034, 1900), h, pick, lambda p, c: c * (.78 + .27 * step(p[2], -.4, .8)), .05)
LOCKS = { # nome: mechas (yaw em graus a partir da frente, altura, comprimento, gancho, grossura, lado do gancho, deitar)
    "VentoCacho1": [(-14, 40, .58, .24, .25, -1, .34), (-40, 30, .56, .2, .22, -1, .26), (-30, 58, .7, .26, .27, -1, .2)], "VentoCacho2": [(16, 46, .66, .26, .27, -1, .36), (44, 34, .54, .2, .22, -1, .24)],
    "VentoCacho3": [(-80, 30, .66, .22, .25, 1, -.1), (-98, 4, .56, .18, .22, -1, 0)], "VentoCacho4": [(80, 30, .66, .22, .25, 1, .1), (98, 4, .56, .18, .22, -1, 0)],
    "VentoCacho5": [(-62, 62, .8, .28, .29, 1, -.2), (-122, 42, .84, .26, .29, 1, 0)], "VentoCacho6": [(58, 64, .86, .3, .3, 1, .2), (124, 40, .84, .26, .29, 1, 0)],
    "VentoCacho7": [(180, 22, .84, .26, .3, 1, 0), (150, -8, .66, .2, .25, -1, 0), (-150, -10, .66, .2, .25, -1, 0)], "VentoCacho8": [(178, 66, .95, .32, .32, 1, 0), (0, 80, .74, .3, .28, -1, .2)]}
def cacho(name):
    parts = [curl(math.radians(-y), math.radians(l), lo, s, r, t, w) for y, l, lo, s, r, t, w in LOCKS[name]]
    def f(p):
        d = np.full(len(p), 9.)
        for pts, rs in parts: d = np.minimum(d, strand(p, pts, rs))
        return d
    P = np.concatenate([np.array(pts) for pts, _ in parts]); lo, hi = P.min(0) - .32, P.max(0) + .32
    def along(p): return min((float(np.linalg.norm(np.array(q) - p, axis=1).min()), float(np.linalg.norm(np.array(q) - p, axis=1).argmin()) / (len(q) - 1)) for q, _ in parts)[1]
    m = sculpt(f, lo, hi, .036, 420 * len(parts)); m.G = ["cobre"] * len(m.T)
    return m, lambda p, n, g: (COBRE + (MEL - COBRE) * step(along(p), .4, .95)) * ao(f, p, n) * (.88 + .12 * max(0., n[2]))
def fita(): # duas pontas da testeira, soltas atrás
    def f(p):
        d = np.full(len(p), 9.)
        for s, long in ((-1, 1.15), (1, .95)):
            for i in range(10):
                g = lambda u: (s * (.06 + .3 * u + .05 * math.sin(u * 5)), .82 + .28 * u + .09 * math.sin(u * 7 + s), .4 - long * u); a, b = np.array(g(i / 10)), np.array(g((i + 1) / 10)); ba = b - a; h = np.clip((p - a) @ ba / (ba @ ba), 0, 1); q = p - a - h[:, None] * ba
                w = .075 + .05 * (i / 10); d = smin(d, box(q, (0, 0, 0), (w, .03, .03), .025), .02)
        return d
    return dye(sculpt(f, (-.65, .6, -.95), (.65, 1.35, .6), .03, 900), f, lambda p: "ambar" if p[2] < -.42 else "noite")

def make(name): # uma peça por processo; as cores já saem prontas, uma por vértice
    t = time.time(); reset(); m, shade = {"VentoJaqueta": jaqueta, "VentoManga": manga, "VentoPerna": perna, "VentoTouca": touca, "VentoFita": fita}.get(name, lambda: cacho(name))()
    tons = {}
    for tri, g in zip(m.T, m.G):
        for i in tri:
            k = (*np.round(m.P[i], 5), g)
            if k not in tons: tons[k] = shade(m.P[i], m.N[i], g)
    print("  %s: %.0f s" % (name, time.time() - t), flush=True); return m.P, m.N, m.T, m.G, tons
def look(tons): return lambda p, n, g: tons[(*np.round(p, 5), g)]
def main():
    names = ["VentoJaqueta", "VentoPerna", "VentoManga", "VentoTouca", *LOCKS, "VentoFita"]; out = []
    with Pool(4) as pool: made = pool.map(make, names, chunksize=1)
    for n, (P, N, T, G, tons) in zip(names, made): m = Mesh(); m.add(np.array(P), np.array(N), T, "base"); m.G = G; out.append((n, m, look(tons)))
    reset(); export("Vento", [(n, m, INK, t, V(0, 0, 0), None) for n, m, t in out], sys.argv[1], "Traje original do jogo")
    if len(sys.argv) > 2:
        m = {n: (a, b) for n, a, b in out}; skin = {"base": (234, 188, 152)}; limb = lambda h, r: sculpt(lambda p: box(p, (0, 0, 0), h, r), tuple(-np.array(h) - .1), tuple(np.array(h) + .1), .06, 900); arm, head = limb((.5, .5, 1), .12), limb((.6, .6, .6), .28); shots = []
        for turn, x in ((25, -2.6), (205, 2.6)):
            def put(name, at, mesh=None):
                T = np.eye(4); T[:3, :3] = rot(0, 0, turn); T[:3, 3] = T[:3, :3] @ np.array(at, float) + (x, 0, 0)
                shots.append((mesh, skin, None, T) if mesh is not None else (m[name][0], INK, m[name][1], T))
            put("VentoJaqueta", (0, 0, 0)); put("", (0, 0, 1.5), head)
            for s in (-1, 1): put("", (1.5 * s, 0, 0), arm); put("VentoManga", (1.5 * s, 0, 0)); put("VentoPerna", (.5 * s, 0, -2))
            for n in ["VentoTouca", "VentoFita", *LOCKS]: put(n, (0, 0, 1.5))
        photo(shots, sys.argv[2], (0, -15.5, 1.4), (0, 0, -.15), 50, (1500, 1000))
if __name__ == "__main__": main()
