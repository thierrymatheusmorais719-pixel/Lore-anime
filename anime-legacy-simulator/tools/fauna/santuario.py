"""Domínio do Rei das Maldições: o céu de sangue, a lua crescente e os juncos. O templo é o modelo do dono do jogo (templo_dono.py).

Uso: python santuario.py pasta_saida [foto.png]
"""
import sys
from sculpt import *
from lobby import loft, flat
from energia import globe, wave, unit

TAU = 2 * math.pi
def ngon(r, n, z, turn=0, sq=0.): # sq puxa para quadrado
    a = np.arange(n) / n * TAU + turn; k = 1 / np.maximum(np.abs(np.cos(a)), np.abs(np.sin(a))) if sq else 1; rr = r * ((1 - sq) + sq * k); return np.stack([np.cos(a) * rr, np.sin(a) * rr, np.full(n, z)], 1)
def blade(m, root, out, up, long, wide, curl, thick=.22, g="aco", edge="fio", n=11):
    """Lâmina de foice: nasce em root, segue `out` e se curva para `up`; o fio fica do lado de fora da curva."""
    out, up = unit(np.array(out, float)), np.array(up, float); up = unit(up - out * (up @ out)); side = np.cross(out, up); u = np.linspace(0, 1, n); a = curl * u ** 1.25
    d = np.outer(np.cos(a), out) + np.outer(np.sin(a), up); P = np.array(root, float) + np.vstack([[0, 0, 0], np.cumsum((d[1:] + d[:-1]) / 2, 0) * long / (n - 1)]); nrm = -np.outer(np.sin(a), out) + np.outer(np.cos(a), up)
    w = wide * np.sin(np.clip(u * .85 + .2, 0, 1) * math.pi) ** .8 + .02; rings = [[p + q * k * .45, p + side * thick * (1 - v * .8), p - q * k * .3, p - q * k * .62, p - q * k * .3 - side * thick * (1 - v * .8) * .35, p - side * thick * (1 - v * .8)] for p, q, k, v in zip(P, nrm, w, u)]
    loft(m, rings, lambda i, j: edge if j in (2, 3) else g)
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
    reset(); W = {"base": (255, 255, 255)}; L, R = moon(); T, S = tuft()
    silver = lambda p, n, g: .72 + .28 * (1 - abs(math.atan2(p[2], -p[0])) / 2.1) * (1 + .3 * noise(p, 7)); sky = lambda p, n, g: tone[tuple(p)]; reed = lambda p, n, g: .45 + .55 * min(1, p[2])
    one = lambda p, n, g: 1
    export("Santuario", [("Ceu", heaven(), W, sky, V(0, 0, 0), None), ("Crescente", L, W, silver, V(0, 0, 0), None), ("Fio", R, W, one, V(0, 0, 0), None), ("Tufo", T, W, reed, V(0, 0, 0), None), ("Espiga", S, W, one, V(0, 0, 0), None)], sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2:
        big = np.diag([14, 14, 14, 1.]); big[:3, 3] = (0, 26, 24); shots = [(L, {"base": (200, 20, 26)}, silver, big), (R, {"base": (255, 180, 160)}, None, big)]
        photo(shots, sys.argv[2], (13, -42, 9), (0, 0, 14), 36, (1100, 900), glow=[0, 1])
if __name__ == "__main__": main()
