"""Santuário da Ceifa: o altar que surge no domínio do Rei das Maldições. Desenho original do jogo: telhados feitos de lâminas de foice, quatro
colunas curvas, uma fornalha em forma de lanterna presa no meio e um leque de foices atrás. Também o céu de sangue, a lua e os juncos.

Uso: python santuario.py pasta_saida [foto.png]
"""
import sys
from sculpt import *
from lobby import loft, flat
from energia import globe, wave, unit

TAU = 2 * math.pi
INK = {"pedra": (38, 32, 38), "claro": (62, 52, 58), "laca": (46, 10, 16), "preto": (17, 14, 19), "aco": (70, 66, 78), "fio": (150, 34, 40), "ouro": (150, 104, 54), "pano": (112, 12, 22), "pano2": (62, 6, 14)}
def ngon(r, n, z, turn=0, sq=0.): # sq puxa para quadrado
    a = np.arange(n) / n * TAU + turn; k = 1 / np.maximum(np.abs(np.cos(a)), np.abs(np.sin(a))) if sq else 1; rr = r * ((1 - sq) + sq * k); return np.stack([np.cos(a) * rr, np.sin(a) * rr, np.full(n, z)], 1)
def blade(m, root, out, up, long, wide, curl, thick=.22, g="aco", edge="fio", n=11):
    """Lâmina de foice: nasce em root, segue `out` e se curva para `up`; o fio fica do lado de fora da curva."""
    out, up = unit(np.array(out, float)), np.array(up, float); up = unit(up - out * (up @ out)); side = np.cross(out, up); u = np.linspace(0, 1, n); a = curl * u ** 1.25
    d = np.outer(np.cos(a), out) + np.outer(np.sin(a), up); P = np.array(root, float) + np.vstack([[0, 0, 0], np.cumsum((d[1:] + d[:-1]) / 2, 0) * long / (n - 1)]); nrm = -np.outer(np.sin(a), out) + np.outer(np.cos(a), up)
    w = wide * np.sin(np.clip(u * .85 + .2, 0, 1) * math.pi) ** .8 + .02; rings = [[p + q * k * .45, p + side * thick * (1 - v * .8), p - q * k * .3, p - q * k * .62, p - q * k * .3 - side * thick * (1 - v * .8) * .35, p - side * thick * (1 - v * .8)] for p, q, k, v in zip(P, nrm, w, u)]
    loft(m, rings, lambda i, j: edge if j in (2, 3) else g)
def column(m, x, y):
    s = V(np.sign(x), np.sign(y), 0); u = np.linspace(0, 1, 13); rings = []; bulge = np.sin(u * math.pi) ** 1.1
    for v, b in zip(u, bulge):
        c = V(x, y, 3.5 + 12.2 * v) + s * (1.9 * b - .9 * v); r = .95 - .38 * b * .6 + .25 * (1 - v) ** 4 + .3 * v ** 6; rings.append(ngon(r, 8, 0, TAU / 16) + c)
    loft(m, rings, lambda i, j: "ouro" if i in (2, 9) else "laca" if j % 2 else "preto")
    loft(m, [ngon(r, 8, z, TAU / 16) + V(x, y, 0) for z, r in ((3.2, 1.7), (3.7, 1.7), (4.1, 1.25))], lambda i, j: "claro")
def roof(m, z, r, h, blades, long, wide, seed, corner):
    g = np.random.default_rng(seed); n = 32; rings = []
    for t in np.linspace(0, 1, 7): # telhado côncavo de base quadrada, com as pontas levantadas
        q = ngon(1, n, 0, 0, .75 * (1 - t * .6)); rr = r * (1 - t) ** 1.35 + r * .2 * t + .1; a = np.arange(n) / n * TAU; lift = np.abs(np.sin(2 * a)) ** 3 * corner * (1 - t) ** 3; q = q * rr; q[:, 2] = z + h * t ** .8 + lift; rings.append(q)
    under = rings[0] * V(.93, .93, 1) - V(0, 0, .55); loft(m, [under] + rings, lambda i, j: "ouro" if i == 0 else "pedra" if j % 4 == 0 else "preto")
    for i in range(blades): # beiral de foices, sobrepostas como penas
        a = (i + .5) / blades * TAU; k = 1 / max(abs(math.cos(a)), abs(math.sin(a))); rr = r * (.25 + .75 * k) * .8; big = 1.35 if abs(math.sin(2 * a)) > .85 else g.uniform(.8, 1)
        d = V(math.cos(a), math.sin(a), -.1); blade(m, V(math.cos(a) * rr, math.sin(a) * rr, z + .25 + abs(math.sin(2 * a)) ** 3 * corner), d, (0, 0, 1), long * big, wide * big, .95)
def altar():
    m = Mesh(); g = np.random.default_rng(4)
    for z, r, h in ((-.6, 14.4, 1.7), (1.1, 12.2, 1.1), (2.2, 10.2, 1.1)): # degraus de pedra lascada
        n = 28; w = 1 + g.uniform(-.025, .025, n); rows = [ngon(r + k, n, zz, TAU / 56, .45) * np.column_stack([w, w, np.ones(n)]) for k, zz in ((0, z), (0, z + h - .25), (-.3, z + h))]; loft(m, rows, lambda i, j: "claro" if i == 1 or j % 7 == 0 else "pedra")
    for i in range(4): # escada da frente
        q = [V(x, -16 + i * 1.35 + d, zz) for x, d, zz in ((-3.6, 0, -.6), (3.6, 0, -.6), (3.6, 0, .2 + i * .8), (-3.6, 0, .2 + i * .8))]; e = [p + V(0, 6, 0) for p in q]; loft(m, [q, e], lambda *_: "claro")
    for x in (-6.4, 6.4):
        for y in (-4.8, 4.8): column(m, x, y)
    for y in (-4.3, 4.3): # vigas
        for z, l, w in ((15.2, 10.5, .62), (13.4, 8, .42)):
            rings = [[V(x, y + a * w, z + b * w + .9 * (abs(x) / l) ** 3) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for x in np.linspace(-l, l, 11)]; loft(m, rings, lambda i, j: "ouro" if i in (1, 8) else "laca")
    roof(m, 16.2, 9.6, 3.6, 28, 4.6, 1.25, 1, 1.5); roof(m, 20.6, 6.6, 3.2, 20, 3.6, 1., 2, 1.2); roof(m, 24.4, 4.2, 3.4, 14, 2.9, .8, 3, .9)
    for z, r0, r1, h in ((19, 4.8, 4.2, 2.2), (23, 3.2, 2.8, 1.9)): loft(m, [ngon(r, 8, zz, TAU / 16) for r, zz in ((r0, z), (r1, z + h))], lambda i, j: "laca" if j % 2 else "preto")
    for s in (-1, 1): blade(m, V(0, 0, 27.6), (s, 0, .15), (0, 0, 1), 6.6, 1.3, 2.1, .3) # chifres da lua no topo
    loft(m, [ngon(r, 6, z) for z, r in ((27, .9), (28.4, .5), (30.6, .06))], lambda i, j: "ouro")
    for i in range(9): # leque de foices de pé atrás
        a = (i - 4) / 4; x = a * 12.5; h = 21 - 8.5 * abs(a) ** 1.4; base = V(x, 9.5 - 2.4 * abs(a), 1); d = unit(V(a * .55, .12, 1)); rings = [ngon(.34 - .1 * t, 6, 0) + base + d * h * t for t in np.linspace(0, 1, 5)]; loft(m, rings, lambda i_, j: "laca" if i_ % 2 else "preto")
        s = 1 if a > 0 or i == 4 else -1; blade(m, base + d * h, (s, 0, .35), (0, 0, -1), 6.4 - 1.6 * abs(a), 1.5, 1.5, .24)
        if i == 4: blade(m, base + d * h, (-1, 0, .35), (0, 0, -1), 6.4, 1.5, 1.5, .24)
    for i in range(8): # costelas da fornalha: lâminas que abraçam a brasa
        a = i / 8 * TAU; rings = []
        for t in np.linspace(0, 1, 11):
            r = 3. * math.sin(math.pi * (.06 + .9 * t)) ** .75; c = V(math.cos(a) * r, math.sin(a) * r, 5.4 + 7.2 * t); w = .34 * math.sin(math.pi * (.1 + .8 * t)); o, s = V(math.cos(a), math.sin(a), 0), V(-math.sin(a), math.cos(a), 0); rings.append([c + o * w * 1.6, c + s * w * .5, c - o * w, c - s * w * .5])
        loft(m, rings, lambda i_, j: "ouro" if i_ in (0, 9) else "preto")
    for z, r, h in ((4.6, 1.7, 1.), (12.4, 1.2, .8), (13.2, .35, 2.6)): loft(m, [ngon(r * k, 10, zz) for k, zz in ((1, z), (.8, z + h * .5), (1, z + h))], lambda i, j: "ouro" if i else "laca")
    for x in (-9.6, 9.6): # lampiões de pedra na escada
        loft(m, [ngon(r, 6, z) + V(x, -10.6, 0) for z, r in ((.8, 1.5), (1.4, 1.5), (1.9, .55), (4.4, .5), (4.8, 1.3), (5.1, 1.3))], lambda i, j: "claro" if i in (0, 4) else "pedra"); loft(m, [ngon(r, 6, z) + V(x, -10.6, 0) for z, r in ((7.1, 1.9), (7.4, 1.6), (8.8, .1))], lambda i, j: "preto")
        for i in range(3): a = i / 3 * TAU; loft(m, [ngon(.14, 4, z) + V(x + math.cos(a) * .95, -10.6 + math.sin(a) * .95, 0) for z in (5, 7.2)], lambda *_: "ouro")
    return m
def ember():
    m = Mesh(); P, T = globe(26, 16); h = 1 - np.abs(wave(P, 3.1)) / 1.8; q = P * V(1.75, 1.75, 2.5) * (.8 + .28 * h)[:, None] + V(0, 0, 8.9); m.add(q, P, T, "base")
    for x in (-9.6, 9.6): P, T = globe(10, 7); m.add(P * V(.62, .62, .95) + V(x, -10.6, 6.1), P, T, "base")
    for z, r, count in ((1.1, 13.4, 7), (2.2, 11.4, 6), (3.3, 9.4, 4)): # velas nos degraus, dos dois lados da escada
        for i in range(count):
            for s in (-1, 1):
                a = -math.pi / 2 + s * (.42 + .2 * i + .07 * math.sin(i * 5 + z)); k = 1 / max(abs(math.cos(a)), abs(math.sin(a))); rr = r * (.55 + .45 * k) * .985; P, T = globe(6, 5); m.add(P * V(.17, .17, .4 + .1 * math.sin(i * 3)) + V(math.cos(a) * rr, math.sin(a) * rr, z + .4), P, T, "base")
    return m
def cloth():
    m = Mesh(); g = np.random.default_rng(7)
    for x, y, w, h in ((-3.9, -5.6, 1.15, 8.6), (3.9, -5.6, 1.15, 8.6), (-8.6, -5.2, .9, 6.4), (8.6, -5.2, .9, 6.4), (0, -5.7, 1.5, 3.2)):
        n = 12; k = 5; top = 14.6 if x else 15; P = []
        for i in range(n + 1):
            for j in range(k):
                u, v = i / n, j / (k - 1) * 2 - 1; frag = (.55 + .45 * g.random()) if i == n else 1; P.append(V(x + v * w * (1 + .12 * math.sin(u * 5 + x)), y + .32 * math.sin(u * 6 + v * 1.7 + x) * (.3 + u), top - h * min(u, (n - 1 + frag) / n)))
        P = np.array(P); T = [t for i in range(n) for j in range(k - 1) for t in ((i * k + j, i * k + j + 1, i * k + k + j + 1), (i * k + j, i * k + k + j + 1, i * k + k + j))]
        N = np.zeros_like(P); 
        for t in T: N[list(t)] += np.cross(P[t[1]] - P[t[0]], P[t[2]] - P[t[0]])
        N = unit(N); m.add(P, N, T, "pano"); m.add(P, -N, [(a, c, b) for a, b, c in T], "pano2")
    return m
tone = {}
def heaven(): # céu por dentro: horizonte em brasa, nuvens compridas rasgadas e preto no alto
    P, T = globe(100, 48, True); m = Mesh(); m.add(P, -P, T, "base"); q = P * V(1, 1, 3.4); q = q + .35 * np.stack([wave(q, 1.6, 1), wave(q, 1.8, 4), wave(q, 1.3, 7)], 1); a, b = np.clip(wave(q, 2.4, 2) * .5 + .42, 0, 1), np.clip(wave(q, 5.2, 5) * .5 + .5, 0, 1)
    for p, x, y in zip(P, a, b):
        e = max(0, p[2]); low = math.exp(-e / .16); mid = math.exp(-((e - .28) / .24) ** 2); c = V(7, 3, 7) + V(168, 24, 18) * low * (.55 + .45 * x) + V(118, 8, 18) * mid * x ** 1.5 * (.35 + .65 * y) + V(70, 34, 20) * low * y * x; tone[tuple(p)] = np.clip(c, 0, 255) / 255
    return m
def moon(): # crescente em pé no plano XZ, barriga para -X (que no Roblox é +X)
    m = Mesh(); rim = Mesh(); n = 44; H = math.radians(118); A, B = [], []
    for i in range(n + 1):
        t = i / n * 2 - 1; a = t * H; w = .46 * (1 - t * t) + .012; o = V(-math.cos(a), 0, math.sin(a)); d = .075 * (1 - t * t) ** .5 + .006; c = o * (1 - w / 2)
        A.append([c + o * w / 2, c + V(0, -d, 0) + o * w * .22, c - o * w / 2, c + V(0, d, 0) + o * w * .22]); e = .017 * (1 - t * t) ** .4 + .003; q = o * 1.004; B.append([q + o * e, q + V(0, -e * 2.2, 0), q - o * e, q + V(0, e * 2.2, 0)])
    loft(m, A, lambda i, j: "base", True, True); loft(rim, B, lambda i, j: "base", True, True); return m, rim
def tuft(): # touceira de juncos curvos, altura 1
    m, ear = Mesh(), Mesh(); g = np.random.default_rng(3)
    for i in range(9):
        a = i * 2.4; r = .16 * math.sqrt(i / 9); h = g.uniform(.62, 1); lean = V(math.cos(a), math.sin(a), 0) * g.uniform(.05, .26); u = np.linspace(0, 1, 6); P = np.array([V(math.cos(a) * r, math.sin(a) * r, h * v) + lean * v * v for v in u])
        loft(m, [ngon(.014 * (1 - v * .6), 3, 0) + p for p, v in zip(P, u)], lambda *_: "base"); top = P[-1]; d = unit(P[-1] - P[-2] + lean * .5); loft(ear, [ngon(w, 4, 0) + top + d * k for k, w in ((-.02, .006), (.05, .024), (.13, .021), (.24, .003))], lambda *_: "base")
        if i % 2: blade(m, V(*P[1]), V(math.cos(a + 1), math.sin(a + 1), 1.6), V(0, 0, -1), .5, .025, .9, .004, "base", "base", 5)
    return m, ear
def main():
    reset(); W = {"base": (255, 255, 255)}; PAINT = dict({k: tuple(min(255, c * 1.65) for c in v) for k, v in INK.items()}, base=(255, 255, 255)); A, E, C = altar(), ember(), cloth(); L, R = moon(); T, S = tuft()
    stone = lambda p, n, g: (.72 + .28 * max(0, n[2])) * (.82 + .18 * min(1, max(0, p[2]) / 6)) * (1 + .12 * noise(p, 1.3)) if g not in ("ouro", "fio") else 1
    hot = lambda p, n, g: np.array([1, .42 + .4 * (.5 + .5 * noise(p, 2.2)), .16]); fabric = lambda p, n, g: .7 + .3 * abs(n[0] + .4)
    silver = lambda p, n, g: .72 + .28 * (1 - abs(math.atan2(p[2], -p[0])) / 2.1) * (1 + .3 * noise(p, 7)); sky = lambda p, n, g: tone[tuple(p)]; reed = lambda p, n, g: .45 + .55 * min(1, p[2])
    one = lambda p, n, g: 1
    export("Santuario", [("Altar", A, PAINT, stone, V(0, 0, 0), None), ("Fogo", E, W, hot, V(0, 0, 0), None), ("Pano", C, PAINT, fabric, V(0, 0, 0), None), ("Ceu", heaven(), W, sky, V(0, 0, 0), None), ("Crescente", L, W, silver, V(0, 0, 0), None), ("Fio", R, W, one, V(0, 0, 0), None), ("Tufo", T, W, reed, V(0, 0, 0), None), ("Espiga", S, W, one, V(0, 0, 0), None)], sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2:
        big = np.diag([14, 14, 14, 1.]); big[:3, 3] = (0, 26, 24); shots = [(A, PAINT, stone, None), (E, W, hot, None), (C, PAINT, fabric, None), (L, {"base": (200, 20, 26)}, silver, big), (R, {"base": (255, 180, 160)}, None, big)]
        photo(shots, sys.argv[2], (13, -42, 9), (0, 0, 14), 36, (1100, 900), glow=[1, 3, 4])
if __name__ == "__main__": main()
