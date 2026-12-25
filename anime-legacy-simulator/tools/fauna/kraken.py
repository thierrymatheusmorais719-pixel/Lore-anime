"""Boss Kraken: lula gigante de pele molhada, com manto comprido e nadadeiras em seta, olhos fundos com pálpebras, boca larga com
dentes de agulha, mandíbula solta (peça Jaw), barba de tentáculos (gomo Barb) e o gomo dos oito braços (Arm; Tip é o simples).

Uso: python kraken.py pasta_saida [foto.png]      Linha d'água em Z = 0; rosto para -Y.
Foto: BOCA=graus de boca aberta (padrão 24), PISCA=0 a 1, OLHAR=perto (só o rosto), PASSO=1.6 (rascunho rápido).
"""
import sys
from sculpt import *
from bichos import cut, move
from olhos import olhos

SKIN, DARK, PALE = (112, 24, 28), (28, 8, 22), (206, 138, 118) # costas, sombra e barriga
GUM, MOUTH, TOOTH, RING, CUP, GLOW = (112, 26, 40), (34, 6, 14), (232, 218, 186), (226, 178, 156), (96, 34, 44), (255, 168, 70)
SEG = 11.5; R0 = 7.4; Q = .89 # gomo: comprimento, raio e quanto encolhe
JOINT = V(0, 2, 27) # dobradiça da mandíbula
EYE, ER, OUT = V(11.8, -13.4, 45.4), 4.5, V(.36, -.93, -.05) # olho esquerdo (o direito é espelhado)
OUT = OUT / np.linalg.norm(OUT); STEP = float(os.environ.get("PASSO", .8))

def path(p, pts): # tubo por uma lista de (ponto, raio)
    d = None
    for (a, ra), (b, rb) in zip(pts, pts[1:]): c = cone(p, a, b, ra, rb); d = c if d is None else smin(d, c, min(ra, rb) * .5 + .05)
    return d
def around(s, ang, k, push=0.): # ponto na borda do olho: ang 0 = para fora, 90 = em cima
    o = OUT * V(s, 1, 1); u = V(0, 0, 1) - o * o[2]; u /= np.linalg.norm(u); a = V(s, 0, 0) - o * (o[0] * s); a /= np.linalg.norm(a)
    return EYE * V(s, 1, 1) + (a * math.cos(math.radians(ang)) + u * math.sin(math.radians(ang))) * ER * k + o * ER * push

FIN_ = smooth_poly([(-2, -10), (6, -9), (17, 1), (25, 13), (23, 19), (13, 23), (5, 29), (-2, 31)], 3)
def folds(p): # ondulação solta da pele
    return np.sin(p[:, 0] * .31 + 1.7 * np.sin(p[:, 2] * .17)) * np.sin(p[:, 2] * .27 + 1.3 * np.sin(p[:, 1] * .21 + p[:, 0] * .12))
def line(x): return 25.4 + .017 * x * x # a boca: um arco que sobe nos cantos
def gap(p, g=0.): # o oco da boca e da garganta
    q = p.copy(); q[:, 2] -= .017 * p[:, 0] ** 2
    return ellipsoid(q, (0, -7, 24), (16.6 + g, 13.4 + g, 8.4 + g))

RNG = np.random.default_rng(11)
BUMPS = []
def bumps(f): # verrugas de polvo: grudadas na pele, maiores em cima
    for _ in range(9000):
        if len(BUMPS) >= 78: break
        q = V(RNG.uniform(-24, 24), RNG.uniform(-26, 36), RNG.uniform(6, 104)); d = f(q[None])[0]
        if abs(d) > .8 or np.linalg.norm(q * V(1, 1, 1) - EYE * V(np.sign(q[0]), 1, 1)) < 9 or (q[1] < -4 and 10 < q[2] < 40): continue
        r = RNG.choice([.8, 1.15, 1.7], p=[.5, .35, .15])
        if all(np.linalg.norm(q - c) > 3.4 for c, _ in BUMPS): BUMPS.append((q, r))

def body(p):
    d = path(p, [((0, 5, 50), 17.6), ((0, 13, 66), 17.4), ((0, 26, 81), 13.6), ((0, 41, 93), 7.6), ((0, 57, 101), .9)]) # manto
    d = smin(d, ellipsoid(p, (0, 0, 43), (18.4, 15.6, 14)), 8)
    a = np.arctan2(p[:, 0], p[:, 1] - 6 - .75 * (p[:, 2] - 50)); up = np.clip((p[:, 2] - 58) / 14, 0, 1)
    d = d + up * .55 * np.abs(np.sin(a * 5)) ** .6 - up * .5 # sulcos compridos no manto
    for s in (-1, 1):
        d = smin(d, fin(p, FIN_, (s * 7, 31, 80), (s, .2, .25), (0, .62, .78), 1.7, 5, .008), 2.6) # nadadeira
        e = EYE * V(s, 1, 1)
        d = smin(d, ellipsoid(p, e + V(s * 1.4, 4.4, 1.4), (9.4, 8, 8.4)), 5) # o volume do olho
        d = smin(d, cone(p, (s * 15.6, -5, 40), (s * 17, 2, 27), 4.4, 5.4), 5) # músculo da mandíbula
    d = smin(d, cone(p, (0, 5, 32), (0, 5, -14), 15, 26), 9) # pescoço
    for s in (-1, 1): d = smin(d, ellipsoid(p, (s * 13, -12, 1), (12, 11, 11), (18, 0, 0)), 6)
    return d + .5 * folds(p)

def skull(p):
    d = body(p)
    lip = path(p, [((-17.4, -3, line(17.4) + 3.6), 2.2), ((-13.4, -12.6, line(13) + 3.4), 2.3), ((-6, -18.6, line(6) + 3.4), 2.6), ((0, -19.8, line(0) + 3.6), 2.8), ((6, -18.6, line(6) + 3.4), 2.6), ((13.4, -12.6, line(13) + 3.4), 2.3), ((17.4, -3, line(17.4) + 3.6), 2.2)])
    face = smin(lip, ellipsoid(p, (0, -9, 35), (14.6, 11, 9)), 5) # face curta, sem focinho
    d = smin(d, face, 5)
    w = np.exp(-((p[:, 2] - 35.5) / 5) ** 2) * (p[:, 1] < -6)
    d = d + .4 * np.sin((p[:, 2] - .02 * p[:, 0] ** 2) * 1.1) * w * np.exp(-(p[:, 0] / 9) ** 2) # rugas acima do lábio
    for s in (-1, 1):
        e = EYE * V(s, 1, 1); o = OUT * V(s, 1, 1)
        d = smax(d, -cone(p, e + o * .6, e + o * 9, ER * 1.1, ER * 1.35), 1.1) # cova
        brow = [((s * 1.6, -17.6, 41.6), 1.5), ((s * 5.6, -20, 45.4), 2.5), ((s * 11.4, -19.6, 50.4), 3), ((s * 17.6, -13.6, 54.6), 3), ((s * 21.6, -4, 59), 2.4), ((s * 24.6, 7, 65.4), .5)]
        d = smin(d, path(p, brow), 2) # crista de osso: desce entre os olhos e termina em chifre para trás
        d = smin(d, path(p, [((s * 4.4, -18.4, 40.6), .9), ((s * 10.6, -18.6, 38.6), 1.5), ((s * 17.4, -12.4, 41), 1.5), ((s * 20, -6, 45), .8)]), 1.8) # bolsa de baixo
        for a, b in (((18.6, -5.4, 41), (26, 1.6, 43.6)), ((19, -1, 34), (27.4, 6, 35.4)), ((18.6, 1.4, 27.4), (26, 8.6, 26.4))): a, b = V(*a) * V(s, 1, 1), V(*b) * V(s, 1, 1); d = smin(d, path(p, [(a, 2.6), ((a + b) / 2 + V(0, -.8, .8), 1.5), (b, .25)]), 1.8) # espinhos da bochecha
        d = smax(d, -ellipsoid(p, (s * 19.5, 7, 36), (4, 3, 4.6)), 1.5) # sifão
        d = smin(d, np.sqrt((np.hypot(p[:, 1] - 7, p[:, 2] - 36) - 4.4) ** 2 + (p[:, 0] - s * 17.6) ** 2) - 1.2, 1.6)
        d = smax(d, -ellipsoid(p, (s * 2.2, -20.6, 35.6), (.7, 2, 1.2), (0, s * 20, 0)), .7)
    d = smax(d, -gap(p), 1)
    for i in range(7): # duas fileiras de espinhos deitados no manto
        t = i / 6; h = 8.5 - 3.4 * t
        for s in (-1, 1): a = V(s * (6.6 - 2.4 * t), -10.6 + 41 * t ** 1.35, 60.4 + 34 * t ** .72); d = smin(d, path(p, [(a - V(0, -1.4, 1.6), 2.5 - .8 * t), (a + V(s * .8, .6, h * .5), 1.4 - .4 * t), (a + V(s * 1.8, h * .75, h * .95), .2)]), 1.8)
    for c, r in BUMPS: d = smin(d, np.linalg.norm(p - c, axis=1) - r, r * .9)
    for k in range(8): # raiz dos oito braços
        b = math.radians(22.5 + 45 * k); out = V(math.sin(b), -math.cos(b), 0)
        d = smin(d, cone(p, out * 13 + V(0, 4, 11), out * 30 + V(0, 4, -4), 10, 8.2), 5)
    return smax(d, -(p[:, 2] + 12), 1)

def jaw(p): # comprida e larga, passa um pouco para a frente do lábio de cima
    q = p.copy(); q[:, 2] -= .017 * p[:, 0] ** 2
    d = smin(ellipsoid(q, (0, -8, 21), (18, 16, 8.6)), ellipsoid(q, (0, -17, 17.6), (9, 7.4, 5)), 5)
    d = smin(d, path(p, [((-18, 0, line(18) + .4), 2.6), ((-14.8, -13.4, line(14.4) - .8), 2), ((-6.6, -21.2, line(6) - .8), 2.1), ((0, -22.8, line(0) - .8), 2.2), ((6.6, -21.2, line(6) - .8), 2.1), ((14.8, -13.4, line(14.4) - .8), 2), ((18, 0, line(18) + .4), 2.6)]), 2)
    d = smax(d, q[:, 2] - 25.2, 1.1) + .35 * folds(p)
    d = d + .3 * np.sin(p[:, 0] * 1.5) * np.exp(-((p[:, 2] - 17) / 4) ** 2)
    return smax(d, -ellipsoid(q, (0, -7.6, 25.4), (15.4, 13, 7.6)), .9)

def teeth(m, up, n, seed): # agulhas tortas, umas compridas e outras curtas
    r = np.random.default_rng(seed)
    for i in range(n):
        t = math.radians(-80 + 160 * (i + .5) / n + r.uniform(-2.5, 2.5)); W, L, y0 = (15.2, 16.2, -3.) if up else (16, 18.8, -3.4)
        x, y = W * math.sin(t), y0 - L * math.cos(t); z = line(x) + (2.6 if up else -1.4); k = -1 if up else 1
        h = r.choice([4, 6, 8.6, 11], p=[.26, .34, .26, .14]) * (1 - .3 * abs(t) / 1.4); w = .62 + h * .075
        A = V(x, y, z - k * .8); lean = V(math.sin(t), -math.cos(t), 0)
        B = A + lean * h * .16 + V(r.uniform(-.3, .3), 0, k * h * .5); D = A - lean * h * .05 + V(r.uniform(-.7, .7), 0, k * h)
        lo, hi = np.minimum(np.minimum(A, B), D) - w - .6, np.maximum(np.maximum(A, B), D) + w + .6
        q = sculpt(lambda p: path(p, [(A, w), (B, w * .62), (D, .1)]), lo, hi, max(.2, w * .36), 74); q.G = ["tooth"] * len(q.G); m.merge(q)

def shadows(m, fs, reach=(1.4, 3.5, 8, 15)): # sombra assada: escurece dobras, covas e onde a pele se encosta
    P, N = np.array(m.P), np.array(m.N); f = lambda q: np.minimum.reduce([g(q) for g in fs]); k = np.ones(len(P))
    for h, w in zip(reach, (.34, .3, .24, .16)): k -= w * np.clip(1 - f(P + N * h) / h, 0, 1.2)
    return {tuple(np.round(p, 4)): float(v) for p, v in zip(P, np.clip(k, .16, 1))}

SPOTS = []
def lights(f): # fileiras de luz: do olho para trás e pelo manto
    lines = [[V(s * x, y, z) for x, y, z in L] for s in (-1, 1) for L in ([(19, 2, 56), (19, 11, 62), (17, 20, 69), (14, 29, 77), (10, 39, 86)], [(20, 4, 47), (20.4, 12, 52), (19, 20, 58)])]
    for L in lines:
        for a, b in zip(L, L[1:]):
            for t in (0, .34, .67):
                q = a + (b - a) * t
                for _ in range(14): e = .3; g = V(*[f(q[None] + e * np.eye(3)[i])[0] - f(q[None] - e * np.eye(3)[i])[0] for i in range(3)]); n = g / (np.linalg.norm(g) or 1); q = q - n * f(q[None])[0]
                SPOTS.append((q, n, .34 + .42 * (1 - abs(((len(SPOTS) * .37) % 1) * 2 - 1))))

def build_head():
    bumps(body); f = skull
    m = sculpt(f, (-38, -34, -13), (38, 48, 118), STEP, 15800)
    cut(m, lambda P: gap(P, .75), "mouth", ("base",))
    cut(m, lambda P: np.maximum(np.maximum(P[:, 2] - line(P[:, 0]) - 3.7 - .35 * np.cos(P[:, 0] * 1.7), 22 - P[:, 2]), np.maximum(np.hypot(P[:, 0] / 1.02, P[:, 1] + 3) - 16.9, P[:, 1] + 3)), "gum", ("base",))
    for s in (-1, 1): cut(m, lambda P: np.linalg.norm(P - EYE * V(s, 1, 1), axis=1) - ER * 1.28, "socket", ("base",))
    ao = shadows(m, [f, jaw]); lights(f); glow = Mesh()
    for q, n, k in SPOTS:
        u = np.cross(n, V(0, 0, 1) if abs(n[2]) < .9 else V(1, 0, 0)); u /= np.linalg.norm(u); v = np.cross(n, u)
        P = [q + n * (.2 + .2 * k)] + [q - n * .1 + (u * math.cos(t) + v * math.sin(t)) * k for t in np.linspace(0, 2 * math.pi, 7, endpoint=False)]
        glow.add(P, [n] * 8, [(0, 1 + i, 1 + (i + 1) % 7) for i in range(7)], "glow")
    teeth(m, True, 21, 3)
    return m, glow, ao

def build_jaw():
    m = sculpt(jaw, (-24, -30, 6), (24, 11, 38), min(STEP, .7), 3400)
    q = lambda P: np.column_stack([P[:, 0], P[:, 1], P[:, 2] - .017 * P[:, 0] ** 2])
    cut(m, lambda P: ellipsoid(q(P), (0, -7.6, 25.4), (15.9, 13.5, 8.2)), "mouth", ("base",)); cut(m, lambda P: np.maximum(line(P[:, 0]) - 1.7 + .35 * np.cos(P[:, 0] * 1.7) - P[:, 2], np.hypot(P[:, 0] / .96, P[:, 1] + 3) - 17.9), "gum", ("base",))
    ao = shadows(m, [jaw]); teeth(m, False, 19, 8)
    t = sculpt(lambda p: smax(path(p, [((0, 0, 20), 6.4), ((0, -8, 21), 5.6), ((0, -15, 20.6), 2.6)]), -path(p, [((0, 1, 27.6), 1.2), ((0, -16, 24), .8)]), .8), (-8, -20, 12), (8, 8, 29), .6, 420)
    t.P = [V(a, b, 20 + (c - 20) * .5) for a, b, c in t.P]; t.N = [(lambda n: n / np.linalg.norm(n))(n * V(1, 1, 2)) for n in t.N]; t.G = ["tongue"] * len(t.G); m.merge(t)
    return m, ao

def build_eyes():
    """Cada olho é uma peça com o centro na origem, para girar no lugar; as pálpebras ficam presas na cabeça."""
    out = []
    for s in (1, -1):
        raw = Mesh(); eyeball(raw, EYE * V(s, 1, 1), OUT * V(s, 1, 1), ER, .7)
        ball, *lids = olhos([("Eye", raw, {k: (0, 0, 0) for k in ("rim", "iris", "pupil", "glint")}, lambda p, n, g: 1, V(0, 0, 0), None)], ((255, 214, 84), (232, 70, 8)), pupil=(.13, .86), up=7, low=26, tilt=26, wide=52,
            white=(26, 8, 14), tint=(70, 16, 24), seg=28, ring=(30, 6, 8))
        at = lids[0][4]; assert np.linalg.norm(at - EYE * V(s, 1, 1)) < .6, at
        name, m, c, sh, _, _ = ball
        out.append(("Eye" + ("L" if s > 0 else "R"), move(m, at), c, lambda p, n, g, sh=sh, at=at: sh(p + at, n, g), at, "Head"))
        out += [(n2, *rest[:3], rest[3], "Head", rest[5]) for n2, *rest in lids]
    return out

def segment(p):
    """Gomo apontando para -Y; barriga (ventosas) para baixo."""
    d = cone(p, (0, 0, 0), (0, -SEG, 0), R0, R0 * Q); t = np.clip(-p[:, 1] / SEG, 0, 1); up = np.clip(p[:, 2] / R0 + .4, 0, 1)
    d = d + .22 * up * np.sin(np.arctan2(p[:, 0], p[:, 2]) * 9) * np.sin(math.pi * t) # pele com nervuras compridas
    return smax(d, -(p[:, 2] + R0 * .84), 1.6) # barriga mais chata

def build_segment(fine=True):
    m = sculpt(segment, (-9, -20, -9), (9, 9, 9), .75, 330 if fine else 170); sides = 10 if fine else 6
    m.cut(lambda p, n: p[2] + R0 * .34 + .5 * math.sin(p[1] * 1.6), "belly")
    for k in range(2):
        for s in (-1, 1):
            y = -SEG * (.25 + .5 * k); a = math.radians(24) * s; n = V(math.sin(a) * .5, 0, -math.cos(a)); n /= np.linalg.norm(n); r = (R0 * (1 - (1 - Q) * -y / SEG)) * .87; big = 2.35 * (1 - .06 * k)
            c = V(s * 3.0 * (1 - .06 * k), y, -r + .3); u = np.cross(V(0, 1, 0), n); v = V(0, 1, 0); g = []
            for h, rad in ((-.8, 1.0), (.5, .92), (1.2, 1.02), (1.3, .84), (.5, .52)):
                g.append([c + n * h + (u * math.cos(q) + v * math.sin(q)) * rad * big for q in np.linspace(0, 2 * math.pi, sides, endpoint=False)])
            if not fine: g = [g[0], g[2], g[3]]
            ring = surface(g[:-1] if fine else g[:2], "ring", close=True); keep = (len(g) - 2) * 2 * sides; ring.T = ring.T[:keep]; ring.G = ring.G[:keep]
            cup = surface([g[-2], g[-1]], "cup", close=True); side = 2 * sides; cup.T = cup.T[:side] + cup.T[side + sides:]; cup.G = cup.G[:len(cup.T)]
            for piece in (ring, cup):
                for t in piece.T[:1]: # confere o lado de fora
                    f = np.cross(piece.P[t[1]] - piece.P[t[0]], piece.P[t[2]] - piece.P[t[0]]); o = sum(piece.P[i] for i in t) / 3 - c; o = o - n * (o @ n) if piece is ring else n
                    if f @ o < 0: piece.T = [(a, d, b) for a, b, d in piece.T]
                    if sum(piece.N[i] @ o for i in t) < 0: piece.N = [-q for q in piece.N]
                m.merge(piece)
    return m
def build_barb(): # gomo liso da barba: raio 1, comprimento 2
    m = sculpt(lambda p: cone(p, (0, 0, 0), (0, -2, 0), 1, .84), (-1.4, -3.4, -1.4), (1.4, 1.4, 1.4), .24, 84); m.cut(lambda p, n: p[2] + .35, "belly"); return m

HEAD = {"base": SKIN, "mouth": MOUTH, "gum": GUM, "tooth": TOOTH, "glow": GLOW, "socket": (30, 8, 16), "tongue": (134, 40, 52), "belly": PALE}
def mix(a, b, k): return np.array(a, float) * (1 - k) + np.array(b, float) * k
def pelt(p, n, k): # manchas de polvo: base, escuro nas costas e pintas claras
    spot = noise(p, .36) * .6 + noise(p, .83) * .4; c = mix(SKIN, DARK, min(1, max(0, .3 + .7 * spot) * .75 + .45 * k))
    return mix(c, (196, 92, 66), max(0, noise(p, .62) - .28) * .9)
def painter(ao, down=False):
    def shade(p, n, g):
        k = ao.get(tuple(np.round(p, 4)), 1.)
        if g == "tooth": return (.5 + .55 * min(1, abs(p[2] - line(p[0])) / 5)) * np.array([1, .97, .9])
        if g == "mouth": return .3 + .9 * k * max(0, min(1, (-p[1] + 2) / 20))
        if g in ("gum", "tongue"): return (.45 + .6 * k) * (.9 + .3 * max(0, n[2]) + .16 * noise(p, 1.3))
        if g != "base": return .5 + .5 * k
        c = pelt(p, n, max(0, min(1, (p[2] - 66) / 40)) + .3 * max(0, min(1, (6 - p[2]) / 12)))
        if down or (p[1] < 0 and p[2] < 22): c = mix(c, PALE, .85 * max(0, min(1, -n[2] * .9 + .4)) * (.8 + .3 * noise(p, .5))) # claro embaixo do queixo
        return c / np.array(SKIN) * (.36 + .78 * k) * (.84 + .3 * max(0, n[2]))
    return shade
SEGM = {"base": SKIN, "belly": PALE, "ring": RING, "cup": CUP}
def shade_seg(p, n, g):
    t = max(0, min(1, -p[1] / SEG)); edge = .88 + .12 * math.sin(math.pi * t) ** .5
    if g == "base": k = max(0, min(1, (p[2] / R0 + .5) / 1.2)); return pelt(p * 1.4, n, .15) / np.array(SKIN) * (.62 + .5 * k) * edge
    if g == "belly": return (.7 + .12 * noise(p, .9)) * edge * mix((1, 1, 1), np.array(SKIN) / np.array(PALE), max(0, min(1, (p[2] / R0 + .72) / .4)) * .8)
    return 1 if g == "ring" else .8
def shade_barb(p, n, g): return (.7 + .4 * max(0, n[2])) if g == "base" else .8

# onde a barba nasce (na mandíbula), grossura e comprimento em gomos; a mesma lista está em SeaPose
BARBS = [(s * x, y, z, w, n) for x, y, z, w, n in ((3.6, -22.4, 17.6, 2.1, 8), (9, -19.4, 18.4, 2.5, 9), (14.4, -13.4, 20.4, 2.3, 8), (17.8, -5, 23, 2, 7)) for s in (-1, 1)]
def main():
    reset(); head_m, glow, ao = build_head(); jaw_m, ao2 = build_jaw(); eyes, seg, tip, barb = build_eyes(), build_segment(), build_segment(False), build_barb()
    sh_head, sh_jaw = painter(ao), painter(ao2, True)
    pieces = [("Head", head_m, HEAD, sh_head, V(0, 0, 0), None), ("Glow", glow, HEAD, None, V(0, 0, 0), "Head"), ("Jaw", move(jaw_m, JOINT), HEAD, lambda p, n, g: sh_jaw(p + JOINT, n, g), JOINT, "Head")] + eyes
    export("Kraken", pieces + [("Arm", seg, SEGM, shade_seg), ("Tip", tip, SEGM, shade_seg), ("Barb", barb, SEGM, shade_barb)], sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) < 3: return
    turn_of = lambda ax, k: np.array(__import__("mathutils").Matrix.Rotation(float(np.linalg.norm(ax)) * k, 3, Vector(ax / np.linalg.norm(ax))))
    items = []; wide, shut = float(os.environ.get("BOCA", 24)), float(os.environ.get("PISCA", 0)); J0 = np.eye(4); J0[:3, 3] = JOINT; J0[:3, :3] = rot(wide, 0, 0)
    for name, m, c, sh, at, _, *turn in pieces:
        M = np.eye(4); M[:3, 3] = at
        if name == "Jaw": M = J0
        if turn: M[:3, :3] = turn_of(turn[0], shut)
        items.append((m, c, sh, M))
    for i, (x, y, z0, w, n) in enumerate(BARBS):
        M = J0 @ np.block([[np.eye(3), (V(x, y, z0) - JOINT)[:, None]], [np.zeros((1, 3)), np.ones((1, 1))]]); L = np.eye(4); L[:3, :3] = rot(0, 0, math.degrees(math.atan2(x, -y))) @ rot(-14, 0, 0); M = M @ L
        for k in range(n):
            z = w * .87 ** k; Z = np.eye(4) * z; Z[3, 3] = 1; items.append((barb, SEGM, shade_barb, M @ Z)); T = np.eye(4); T[1, 3] = -2 * z; T[:3, :3] = rot(11 if k < 5 else -16, 0, 8 * math.sin(i * 2 + k)); M = M @ T
    for k in range(8): # braços em pose de foto
        b = math.radians(22.5 + 45 * k); M = np.eye(4); M[:3, :3] = rot(0, 0, math.degrees(b)); M[:3, 3] = (math.sin(b) * 24, 4 - math.cos(b) * 24, 3)
        turn = [-4, 2, 9, 13, 15, 14, 10, 4, 0, -12, -26, -30, -32, -34, -34, -34] if k % 2 else [-6, -2, 4, 11, 18, 20, 18, 14, 10, 6, 14, 24, 30, 32, 32, 32]
        for i in range(16):
            J = np.eye(4); J[:3, :3] = rot(-turn[i], 0, 4 * math.sin(k * 2 + i * .5)); M = M @ J; Z = np.eye(4) * Q ** i; Z[3, 3] = 1; items.append((seg if i < 10 else tip, SEGM, shade_seg, M @ Z))
            T = np.eye(4); T[1, 3] = -SEG * Q ** i; M = M @ T
    if os.environ.get("OLHAR") == "perto": photo(items, sys.argv[2], (-46, -128, 40), (0, 0, 44), 48, (900, 760), (1,))
    else: photo(items, sys.argv[2], (-88, -205, 70), (0, 0, 50), 42, (900, 760), (1,))

if __name__ == "__main__": main()
