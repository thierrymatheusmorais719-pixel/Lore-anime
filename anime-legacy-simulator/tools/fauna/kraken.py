"""Boss Kraken: cabeça alta de lula com cristas, sobrancelhas pesadas, boca aberta com dentes tortos e o gomo dos
tentáculos (cada tentáculo é o mesmo gomo repetido, cada vez menor).

Uso: python kraken.py pasta_saida [foto.png]      Linha d'água em Z = 0; rosto para -Y.
"""
import sys
from sculpt import *

TEAL, PURPLE, BELLY = (46, 118, 120), (84, 66, 122), (158, 92, 78)
ORANGE, GUM, MOUTH, TOOTH, RING, CUP = (255, 158, 62), (176, 86, 92), (64, 20, 34), (238, 222, 180), (240, 164, 66), (206, 82, 56)
TILT = 13 # o manto cai um pouco para trás
SEG = 11.5; R0 = 7.4; Q = .89 # gomo: comprimento, raio e quanto encolhe

def mantle(p):
    d = ellipsoid(p, (0, 9, 63), (17.5, 19, 27), (-TILT, 0, 0))
    d = smin(d, ellipsoid(p, (0, 16, 82), (10.5, 12, 17), (-TILT - 10, 0, 0)), 9)
    for i, (y, z, s) in enumerate([(-9, 68, 1.6), (-7, 76, 3.2), (-1, 85, 3.8), (6.5, 93, 3.4), (15, 98, 2.6)]): # crista no meio
        d = smin(d, cone(p, (0, y + 2, z - 3), (0, y - 3.5, z + 3.4 + s), 4.4, 1.1), 2.6)
    for s in (-1, 1):
        for y, z, x in ((-3, 66, 9.5), (2, 75, 11.5), (9, 85, 9.5)): # calombos dos lados
            d = smin(d, ellipsoid(p, (s * x, y, z), (2.4, 2.4, 3)), 2)
    return d

def mouth2(p): # contorno da boca, larga e meio quadrada
    return (np.abs(p[:, 0] / 14.6) ** 3 + np.abs((p[:, 2] - 27) / 10.4) ** 3) ** (1 / 3) - 1
def cave(p, grow): # o oco da boca
    return np.maximum(mouth2(p) * 10 - grow, ellipsoid(p, (0, -17, 27), (17 + grow, 15 + grow, 12 + grow)))
FRILL = smooth_poly([(0, -13), (6, -15), (15.5, -10), (11.5, -5), (18.5, 2), (13, 7), (19, 15), (12, 18), (13, 25), (4, 25), (-3, 20), (-4, 0)], 2)
def head(p):
    d = mantle(p)
    d = smin(d, ellipsoid(p, (0, 0, 40), (20, 16.5, 19)), 9)
    d = smin(d, cone(p, (0, 3, 30), (0, 4, -14), 17, 27), 9)
    for s in (-1, 1): d = smin(d, ellipsoid(p, (s * 13, -15, 6), (12, 11, 14), (18, 0, 0)), 6) # ombros
    for s in (-1, 1):
        d = smin(d, fin(p, FRILL, (s * 11, 15, 66), (s, .62, 0), (0, -.2, 1), 2.6, 9, .012), 3) # barbatanas da nuca
        d = smin(d, cone(p, (s * 14.5, -6, 47), (s * 13.6, -8, 33), 5.2, 6.4), 5) # bochecha
        d = smin(d, cone(p, (s * 4, -15.2, 31), (s * 16, -7, 24), 4.2, 5), 4) # canto da boca
    # dobras do focinho e lábio
    d = smin(d, ellipsoid(p, (0, -13.5, 42.5), (10.5, 6.4, 5.4)), 4)
    lip = np.sqrt((mouth2(p) * 11) ** 2 + (p[:, 1] + 16.5 - .032 * p[:, 0] ** 2) ** 2) - 2.9 - .35 * np.cos(np.arctan2(p[:, 2] - 27, p[:, 0]) * 24)
    d = smin(d, lip, 2.6)
    d = smax(d, -cave(p, 0), 1.2) # boca
    # olhos fundos e sobrancelha pesada, caída para o meio
    for s in (-1, 1):
        d = smin(d, ellipsoid(p, (s * 14.2, -9.5, 53.5), (7.4, 8, 8.4), (0, s * 22, 0)), 2.6) # calombo em cima do olho
        d = smax(d, -ellipsoid(p, (s * 12.2, -16.5, 48.8), (5, 6, 4.2)), 1.2)
        d = smin(d, cone(p, (s * 4.6, -18.2, 48.6), (s * 17.6, -13.5, 55), 1.9, 2.6), 1.4)
        d = smin(d, cone(p, (s * 7.4, -17.2, 44.4), (s * 16.4, -13, 45), 1.3, 1.6), 1.4)
        d = smax(d, -ellipsoid(p, (s * 2.7, -20.2, 44.6), (1, 2.2, .9)), .8) # narinas
        d = smax(d, -ellipsoid(p, (s * 21, 4, 33), (4.4, 3.4, 4.6)), 1.6) # sifão
        d = smin(d, np.sqrt((np.hypot(p[:, 1] - 4, p[:, 2] - 33) - 4.6) ** 2 + (p[:, 0] - s * 18.8) ** 2) - 1.5, 1.6)
    # rugas
    d = d + .28 * np.sin(p[:, 2] * 1.25 + .04 * p[:, 0] ** 2) * np.exp(-((p[:, 2] - 56) / 9) ** 2) * (np.abs(p[:, 0]) < 9) * (p[:, 1] < 0)
    # base: raiz dos oito tentáculos
    for k in range(8):
        b = math.radians(22.5 + 45 * k); out = V(math.sin(b), -math.cos(b), 0)
        d = smin(d, cone(p, out * 14 + V(0, 4, 12), out * 30 + V(0, 4, -4), 10, 8.4), 6)
    return smax(d, -(p[:, 2] + 12), 1)

SPOTS = []
def spots(rng):
    """Manchas que brilham: (centro, raio) jogadas na pele."""
    for _ in range(16000):
        q = V(rng.uniform(-24, 24), rng.uniform(-28, 34), rng.uniform(2, 98))
        if len(SPOTS) >= 95: break
        d = head(q[None])[0]
        if abs(d) > 1 or (q[1] < -8 and 16 < q[2] < 58 and abs(q[0]) < 20): continue
        if cave(q[None], 3)[0] < 0: continue
        r = rng.choice([.55, .8, 1.1, 1.9], p=[.35, .3, .25, .1])
        if all(np.linalg.norm(q - c) > (r + k) * 1.5 + rng.uniform(0, 5) for c, k in SPOTS): SPOTS.append((q, r))

def grid_f(m, f): # valores de f nos vértices, na ordem em que o cut pergunta
    vals = iter(f(np.array(m.P))); return lambda p, n: float(next(vals))

def build_head():
    m = sculpt(head, (-36, -34, -13), (36, 40, 106), .85, 15000)
    m.cut(grid_f(m, lambda P: cave(P, .35)), "mouth")
    m.cut(grid_f(m, lambda P: np.where(P[:, 1] < -8, mouth2(P) * 10 - 1.1, 9)), "gum", ("base",))
    spots(np.random.default_rng(5)); C = np.array([c for c, _ in SPOTS]); K = np.array([k for _, k in SPOTS])
    glow = Mesh()
    for q, k in zip(C, K): # discos abaulados, colados na pele
        e = .4; n = V(*[head(q[None] + e * np.eye(3)[i])[0] - head(q[None] - e * np.eye(3)[i])[0] for i in range(3)]); n /= np.linalg.norm(n)
        u = np.cross(n, V(0, 0, 1) if abs(n[2]) < .9 else V(1, 0, 0)); u /= np.linalg.norm(u); v = np.cross(n, u); at = len(glow.P); c = q - n * head(q[None])[0]
        P = [c + n * (.16 + .12 * k)] + [c - n * .1 + (u * math.cos(t) + v * math.sin(t) * 1.35) * k for t in np.linspace(0, 2 * math.pi, 8, endpoint=False)]
        glow.add(P, [n] * 9, [(0, 1 + i, 1 + (i + 1) % 8) for i in range(8)], "glow")
    # dentes tortos
    rng = np.random.default_rng(3)
    for up in (1, -1):
        n = 7 if up > 0 else 8
        for i in range(n):
            t = (i + .5) / n * 2 - 1; x = t * 12.6; z0 = 27 + up * 9.6 * (1 - abs(x / 14.6) ** 3) ** (1 / 3); y = -17.2 + .032 * x * x
            h = 5.2 * (1.1 - .3 * abs(t)) * rng.uniform(.75, 1.2); w = rng.uniform(1.55, 2.0)
            tip = V(x + rng.uniform(-.7, .7), y - .5, z0 - up * h); root = V(x, y + .6, z0 + up * .9)
            tooth = lambda p, r=root, q=tip, w=w: cone(p, r, q, w, w * .62)
            lo, hi = np.minimum(root, tip) - 2.6, np.maximum(root, tip) + 2.6; t3 = sculpt(tooth, lo, hi, .5, 90); t3.G = ["tooth"] * len(t3.G); m.merge(t3)
    tongue = sculpt(lambda p: smin(ellipsoid(p, (0, -8, 19.5), (8.4, 8, 2.6)), ellipsoid(p, (0, -13, 19.6), (6, 4.5, 2)), 2), (-11, -21, 14), (11, 2, 25), .7, 500); tongue.G = ["gum"] * len(tongue.G); m.merge(tongue)
    return m, glow

def build_eye():
    e = Mesh(); e.merge(pill((0, 0, 0), (8.6, 8.6, 8.6), "white", 2, (22, 16)))
    e.cut(lambda p, n: math.hypot(p[0], p[2] * 1.02) - 3.1 if p[1] < 0 else 1, "iris"); e.cut(lambda p, n: math.hypot(p[0] * .6, p[2] * 1.35) - 1.5 if p[1] < 0 else 1, "pupil")
    return e

def segment(p):
    """Gomo apontando para -Y; barriga (ventosas) para baixo."""
    d = cone(p, (0, 0, 0), (0, -SEG, 0), R0, R0 * Q)
    t = np.clip(-p[:, 1] / SEG, 0, 1); d = d - .42 * np.sin(math.pi * t) ** 2 * np.clip(p[:, 2] / R0 + .5, 0, 1) # dobrinha em cima
    return d

def build_segment(fine=True):
    m = sculpt(segment, (-9, -20, -9), (9, 9, 9), .75, 330 if fine else 170); sides = 10 if fine else 6
    m.cut(lambda p, n: p[2] + R0 * .42 + .5 * math.sin(p[1] * 1.6), "belly"); m.cut(lambda p, n: abs(p[2] + R0 * .3 + .4 * math.sin(p[1] * 1.6)) - .8, "side", ("base",))
    for k in range(2):
        for s in (-1, 1):
            y = -SEG * (.25 + .5 * k); r = R0 * (1 - (1 - Q) * -y / SEG); a = math.radians(30) * s; n = V(math.sin(a), 0, -math.cos(a)); c = V(0, y, 0) + n * (r + .1); big = 2.75 * (1 - .06 * k)
            u, v = V(math.cos(a), 0, math.sin(a)), V(0, 1, 0); g = []
            for h, rad in ((-.6, 1.12), (.5, 1.1), (1.05, .86), (.95, .62), (.2, .5)):
                g.append([c + n * h + (u * math.cos(q) + v * math.sin(q)) * rad * big for q in np.linspace(0, 2 * math.pi, sides, endpoint=False)])
            if not fine: g = [g[0], g[2], g[3]]
            ring = surface(g[:-1] if fine else g[:2], "ring", close=True); keep = (len(g) - (2 if fine else 2)) * 2 * sides; ring.T = ring.T[:keep]; ring.G = ring.G[:keep]
            cup = surface([g[-2], g[-1]], "cup", close=True); side = 2 * sides; cup.T = cup.T[:side] + cup.T[side + sides:]; cup.G = cup.G[:len(cup.T)]
            for piece in (ring, cup):
                for t in piece.T[:1]: # confere o lado de fora
                    f = np.cross(piece.P[t[1]] - piece.P[t[0]], piece.P[t[2]] - piece.P[t[0]]); o = sum(piece.P[i] for i in t) / 3 - c; o = o - n * (o @ n) if piece is ring else n
                    if f @ o < 0: piece.T = [(a, d, b) for a, b, d in piece.T]
                    if sum(piece.N[i] @ o for i in t) < 0: piece.N = [-q for q in piece.N]
                m.merge(piece)
    return m

HEAD = {"base": TEAL, "mouth": MOUTH, "gum": GUM, "tooth": TOOTH, "glow": ORANGE}
def shade_head(p, n, g):
    if g == "mouth": return .55 + .6 * max(0, min(1, (-p[1] - 6) / 10))
    if g != "base": return 1
    k = max(0, min(1, (p[2] - 4) / 90)); low = np.array(PURPLE) / np.array(TEAL)
    c = np.ones(3) * (.82 + .32 * max(0, n[2]) + .16 * noise(p, .33) + .08 * noise(p, 1.1))
    back = max(0, min(1, (p[1] - 2) / 20)) * .75 + max(0, 1 - k * 5) * .6 + max(0, noise(p, .21)) * .35 # roxo atrás e na base
    return c * (1 + (low - 1) * min(1, back))
SEGM = {"base": TEAL, "side": PURPLE, "belly": BELLY, "ring": RING, "cup": CUP}
def shade_seg(p, n, g):
    t = -p[1] / SEG; return (.86 + .3 * max(0, n[2]) + .1 * noise(p, .8)) * (.8 + .2 * math.sin(math.pi * max(0, min(1, t))) ** .5) if g in ("base", "side", "belly") else 1
EYE = {"white": (246, 214, 170), "iris": (236, 176, 112), "pupil": (24, 12, 20)}

def main():
    reset(); head_m, glow = build_head(); eye, seg, tip = build_eye(), build_segment(), build_segment(False)
    export("Kraken", [("Head", head_m, HEAD, shade_head), ("Glow", glow, HEAD, None), ("Eye", eye, EYE, None), ("Arm", seg, SEGM, shade_seg), ("Tip", tip, SEGM, shade_seg)], sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2:
        items = [(head_m, HEAD, shade_head, None), (glow, HEAD, None, None)]
        for s in (-1, 1): items.append((eye, EYE, None, np.array([[1, 0, 0, s * 11.8], [0, 1, 0, -14.4], [0, 0, 1, 48.8], [0, 0, 0, 1]], float) @ np.block([[rot(8, 0, s * 14), np.zeros((3, 1))], [np.zeros((1, 3)), np.ones((1, 1))]])))
        for k in range(8): # tentáculos em pose de foto
            b = math.radians(22.5 + 45 * k); M = np.eye(4); M[:3, :3] = rot(0, 0, math.degrees(b)); M[:3, 3] = (math.sin(b) * 24, 4 - math.cos(b) * 24, 3)
            turn = [-4, 2, 9, 13, 15, 14, 10, 4, 0, -12, -26, -30, -32, -34, -34, -34] if k % 2 else [-6, -2, 4, 11, 18, 20, 18, 14, 10, 6, 14, 24, 30, 32, 32, 32]
            for i in range(16):
                J = np.eye(4); J[:3, :3] = rot(-turn[i], 0, 4 * math.sin(k * 2 + i * .5)); M = M @ J; Z = np.eye(4) * Q ** i; Z[3, 3] = 1; items.append((seg if i < 10 else tip, SEGM, shade_seg, M @ Z))
                T = np.eye(4); T[1, 3] = -SEG * Q ** i; M = M @ T
        photo(items, sys.argv[2], (-88, -205, 82), (0, 0, 42), 42, (1200, 800), (1,))

if __name__ == "__main__": main()
