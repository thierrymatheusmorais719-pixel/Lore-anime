"""Peças dos golpes dos lutadores: folha de jade, pétala, pena, espada, punho e braço de barro, lanterna, estrela, respingo, gota, carpa e
bobina. Desenhos originais do jogo. Tamanho perto de 1 (comprimento 2, de -1 a 1); a ponta fica na frente (-Y). Claras: o golpe dá a cor.

Uso: python lutas.py pasta_saida [foto.png]
"""
import sys
from sculpt import *
from lobby import loft, flat

TAU = 2 * math.pi
INK = {"base": (255, 255, 255), "sombra": (168, 168, 168), "nervo": (120, 120, 120), "escuro": (46, 42, 46), "claro": (255, 255, 255), "ouro": (236, 190, 104)}
def blade(m, w, h, long=1., rise=lambda u: 0., drift=lambda u: 0., n=26, g="base", vein=None, both=True):
    """Lâmina ao longo de Y, da base (u=0, y=+long) à ponta (u=1, y=-long): w(u) = meia largura, h(u) = meia altura, rise/drift = curva."""
    rings = []
    for u in np.linspace(0, 1, n):
        a, b, y, z, x = max(w(u), 1e-3), max(h(u), 1e-3), long * (1 - 2 * u), rise(u), drift(u); k = .16 if vein else .5
        rings.append([(x - a, y, z), (x - a * k, y, z + b * (.75 if vein else .5)), (x, y, z + b), (x + a * k, y, z + b * (.75 if vein else .5)), (x + a, y, z), (x, y, z - b * (1 if both else .3))])
    loft(m, rings, lambda i, j: vein if vein and j in (1, 2) else g if j in (0, 1) else ("sombra" if j in (4, 5) else g)); return m
def folha():
    m = Mesh(); return blade(m, lambda u: .36 * math.sin(math.pi * u ** .72) ** 1.15 * (1 + .05 * math.sin(u * 40)), lambda u: .07 * math.sin(math.pi * min(1, u * .9 + .1)) ** .5, 1, lambda u: .2 * (u - .5) ** 2 * 4 - .1, lambda u: .07 * math.sin(u * 3), 30, "base", "nervo")
def petala(): # em pé: base na origem, altura 1, abre para a frente
    m = Mesh(); rings = []
    for u in np.linspace(0, 1, 18):
        w = .34 * math.sin(math.pi * u ** .62) ** .8 + .01; q = []
        for t in list(np.linspace(-1, 1, 9)) + list(np.linspace(1, -1, 9)[1:-1]): q.append((t * w, .5 * w * (t * t) - .34 * u ** 1.8 + .12 * u, u - .06 * t * t * u))
        k = len(q); rings.append([V(*p) + V(0, .02 if i < 9 else -.012, 0) for i, p in enumerate(q)])
    loft(m, rings, lambda i, j: "base" if j < 9 else "sombra", smooth_=True); return m
def pena():
    m = Mesh()
    def w(u): # as barbas se abrem em alguns pontos
        b = .2 * math.sin(math.pi * min(1, max(0, (u - .16) / .84)) ** .8) ** .7; cut = max(max(0, 1 - abs(u - c) / .025) for c in (.36, .55, .78)); return b * 1.5 * (1 - .55 * cut) + .012
    blade(m, w, lambda u: .035, 1, lambda u: .16 * (u * 2 - 1) ** 2, lambda u: .12 * math.sin(u * 2.2), 54)
    loft(m, [[(.12 * math.sin(u * 2.2) + r * math.cos(a), 1.12 - 2.05 * u, .16 * (u * 2 - 1) ** 2 + .02 + r * math.sin(a)) for a in np.arange(5) / 5 * TAU] for u, r in ((0, .012), (.15, .032), (.6, .028), (1, .006))], lambda i, j: "nervo"); return m
def lamina():
    m = Mesh(); blade(m, lambda u: .17 * (1 if u < .82 else max(0, (1 - u) / .18) ** .7) + .004, lambda u: .035, .78, n=16); m.P = [p + V(0, -.22, 0) for p in m.P]
    ring8 = lambda y, a, b: [(a * math.cos(t), y, b * math.sin(t)) for t in np.arange(8) / 8 * TAU + TAU / 16]
    loft(m, [ring8(.54, .3, .05), ring8(.58, .34, .075), ring8(.63, .28, .05)], lambda i, j: "ouro")
    loft(m, [ring8(.62, .055, .05), ring8(.7, .06, .055), ring8(.95, .05, .045)], lambda i, j: "escuro"); loft(m, [ring8(.94, .05, .05), ring8(.98, .085, .085), ring8(1.03, .05, .05)], lambda i, j: "ouro"); return m
def punho():
    def f(p): # punho fechado: palma, quatro dedos dobrados e o polegar por cima
        d = smax(ellipsoid(p, (0, .2, 0), (.74, .72, .62)), p[:, 1] - .8, .12)
        for i in range(4):
            x = -.51 + i * .34; r = .205 - abs(i - 1.4) * .012; d = smin(d, cone(p, (x, -.42, .34), (x, -.62, -.06), r, r), .045); d = smin(d, cone(p, (x, -.62, -.06), (x, -.3, -.42), r, r * .9), .05); d = smin(d, cone(p, (x, .2, .42), (x, -.42, .34), r * .9, r), .07)
        return smin(d, smin(cone(p, (.72, .2, -.1), (.52, -.5, -.42), .21, .2), cone(p, (.52, -.5, -.42), (-.02, -.6, -.46), .2, .17), .05), .05)
    return sculpt(f, (-1.1,) * 3, (1.1,) * 3, .05, 1500), lambda p, n, g: .55 + .45 * float(np.clip(f((p + n * .14)[None])[0] / .14, 0, 1)) + .06 * noise(p, 7)
def braco(): # um gomo do braço: comprimento 1 em Y, raio perto de 0,5, com as marcas do torno de oleiro
    m = Mesh(); rings = []
    for u in np.linspace(0, 1, 13): r = .46 + .05 * math.cos(u * TAU * 3) - .02 * math.sin(u * TAU); rings.append([(r * math.cos(a), .5 - u, r * math.sin(a)) for a in np.arange(14) / 14 * TAU])
    loft(m, rings, lambda i, j: "base" if i % 4 < 2 else "sombra", smooth_=True); return m
def lanterna(): # altura 2, centro na origem
    m = Mesh(); rings = []; n = 20
    for v in np.linspace(-.72, .72, 29): r = .74 * (1 - (v / .95) ** 2) ** .5 * (1 + .035 * abs(math.sin(v * 21))); rings.append([(r * math.cos(a), r * math.sin(a), v) for a in np.arange(n) / n * TAU])
    loft(m, rings, lambda i, j: "base" if i % 4 else "sombra", smooth_=True)
    for z0, z1 in ((.68, .84), (-.84, -.68)): loft(m, [[(r * math.cos(a), r * math.sin(a), z) for a in np.arange(n) / n * TAU] for z, r in ((z0, .5), (z0 + .03, .54), (z1 - .03, .54), (z1, .5))], lambda i, j: "escuro")
    loft(m, [[(r * math.cos(a), r * math.sin(a), z) for a in np.arange(8) / 8 * TAU] for z, r in ((-.84, .05), (-.92, .09), (-1, .05), (-1.05, .1), (-1.5, .13))], lambda i, j: "ouro" if i < 3 else "base")
    loft(m, [[(.24 * math.cos(t) + .035 * math.cos(a) * math.cos(t), .035 * math.sin(a), .84 + .24 * math.sin(t) + .035 * math.cos(a) * math.sin(t)) for a in np.arange(5) / 5 * TAU] for t in np.linspace(0, math.pi, 9)], lambda i, j: "ouro"); return m
def estrela(): # de frente para -Y
    pts = smooth_poly([((1 if i % 2 == 0 else .5) * math.sin(i * math.pi / 5), (1 if i % 2 == 0 else .5) * math.cos(i * math.pi / 5)) for i in range(10)], 2)
    def f(p): d = poly2(p[:, 0], p[:, 2], pts); return smax(d, np.abs(p[:, 1]) - .3 * np.sqrt(np.clip(-d / .42, .02, 1)), .06)
    return sculpt(f, (-1.1, -.4, -1.1), (1.1, .4, 1.1), .045, 900), lambda p, n, g: .72 + .28 * max(0, -n[1]) + .1 * max(0, n[2])
def respingo(seed): # mancha deitada, raio 1, com dedos que saltam para fora e pingos soltos
    g = np.random.default_rng(seed); N = 11; a = np.arange(N) / N * TAU + g.uniform(-.2, .2, N); L = g.uniform(.5, .98, N); R0 = g.uniform(.05, .12, N)
    def f(p):
        q = p * V(1, 1, 3.4); d = ellipsoid(q, (0, 0, 0), (.46, .46, .3))
        for t, l, r in zip(a, L, R0): c, s = math.cos(t), math.sin(t); d = smin(d, cone(q, (.3 * c, .3 * s, 0), (l * .82 * c, l * .82 * s, .02), .13, r * .55), .1); d = smin(d, ellipsoid(q, (l * .86 * c, l * .86 * s, .03), (r, r, r)), .05); d = np.minimum(d, ellipsoid(q, ((l + .16) * c, (l + .16) * s, .02), (r * .45,) * 3))
        return d * .3
    return sculpt(f, (-1.25, -1.25, -.12), (1.25, 1.25, .12), .03, 1300)
def gota(): # bola na frente e cauda torcida atrás
    f = lambda p: smin(smin(ellipsoid(p, (0, -.5, 0), (.42, .48, .42)), cone(p, (0, -.35, 0), (.06, .35, .06), .34, .15), .12), cone(p, (.06, .35, .06), (-.03, 1, -.02), .15, .02), .1)
    return sculpt(f, (-.6, -1.1, -.6), (.6, 1.1, .6), .045, 500)
def carpa(): # carpa de tinta: corpo em arco, barbas, escamas e nadadeiras de pincel
    mid = lambda y: .16 * np.sin(y * 2.1 + .3)
    def corpo(p):
        y = p[:, 1]; r = smooth(y, [-1, -.86, -.5, -.05, .45, .8, 1.02], [.02, .15, .27, .31, .2, .085, .05]); return (np.hypot((p[:, 0] - mid(y)) / .8, p[:, 2]) - r) * .7 + np.maximum(np.abs(y) - 1.0, 0) * .5
    def f(p):
        d = corpo(p); q = p - np.column_stack([mid(p[:, 1]), 0 * p[:, 1], 0 * p[:, 1]])
        d = smin(d, fin(q, [(0, 0), (.3, .32), (.62, .56), (.5, .1), (.62, -.5), (.28, -.26)], (0, .92, 0), (0, 1, 0), (0, 0, 1), .05, .2, rays=(16, .4, 0, 0)), .06)
        d = smin(d, fin(q, [(-.36, 0), (-.24, .3), (.1, .26), (.42, .02)], (0, 0, .24), (0, 1, 0), (0, 0, 1), .045, .14, rays=(18, .4, -.4, -.5)), .05)
        for s in (-1, 1):
            d = smin(d, fin(q, [(0, -.08), (.3, -.2), (.56, .16), (.4, .34), (.06, .12)], (s * .16, -.42, -.12), (s, .35, -.35), (0, 1, 0), .045, .14, rays=(16, .4, 0, 0)), .05); d = smin(d, cone(q, (s * .09, -.94, -.03), (s * .3, -1.12, -.22), .028, .01), .03)
        return d
    seeds = np.array([(mid(np.array(y)), y, 0) for y in np.linspace(-.5, .8, 5)])
    def tone(p, n, g):
        if abs(p[1] + .74) < .06 and abs(p[2] - .07) < .06 and abs(n[0]) > .5: return .06 # olho
        u = p[1] * 9; a = math.atan2(p[2], p[0] - float(mid(np.array(p[1])))) * 5; edge = max(0, math.cos(u * TAU / 2) * math.cos(a)); body = -.52 < p[1] < .84 and corpo(p[None])[0] < .03
        return (.78 + .22 * edge if body else .92) * (.7 + .3 * smoothstep(n[2], -.8, .2))
    return sculpt(f, (-.9, -1.3, -.9), (.9, 1.75, .95), .035, 3200), tone
def smoothstep(x, a, b): t = min(1, max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t)
def bobina(): # anel de cobre enrolado, deitado, raio 1
    m = Mesh(); n = 96; rings = []
    for a in np.arange(n + 1) / n * TAU: r = .15 + .045 * math.cos(a * 32); rings.append([((1 + r * math.cos(b)) * math.cos(a), (1 + r * math.cos(b)) * math.sin(a), r * math.sin(b)) for b in np.arange(8) / 8 * TAU])
    loft(m, rings, lambda i, j: "base" if i % 3 else "sombra", caps=False)
    for k in range(4):
        a = k * TAU / 4; c, s = math.cos(a), math.sin(a); R = np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]]); loft(m, [[R @ V(1 + x * q, y, z * q) for x, z in ((-.24, -.24), (.24, -.24), (.24, .24), (-.24, .24))] for y, q in ((-.1, .8), (-.07, 1), (.07, 1), (.1, .8))], lambda i, j: "escuro")
    return m
def main():
    reset(); P, fp = punho(); E, fe = estrela(); C, fc = carpa(); up = lambda p, n, g: .8 + .2 * max(0, n[2])
    out = [("Folha", folha(), up), ("Petala", petala(), lambda p, n, g: .62 + .38 * smoothstep(p[2], 0, .75)), ("Pena", pena(), up), ("Lamina", lamina(), up), ("Punho", P, fp), ("Braco", braco(), None), ("Lanterna", lanterna(), lambda p, n, g: 1 if g != "base" else .82 + .18 * (1 - abs(p[2]))), ("Estrela", E, fe),
        ("Respingo1", respingo(4), up), ("Respingo2", respingo(9), up), ("Gota", gota(), up), ("Carpa", C, fc), ("Bobina", bobina(), up)]
    export("Lutas", [(n, m, INK, t, V(0, 0, 0), None) for n, m, t in out], sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2:
        tint = [(70, 220, 150), (255, 150, 190), (214, 222, 255), (190, 204, 226), (206, 112, 70), (206, 112, 70), (255, 80, 50), (255, 214, 80), (60, 60, 90), (60, 60, 90), (60, 60, 90), (90, 90, 130), (232, 140, 70)]; shots = []
        turn = {"Folha": (50, 0, 60), "Pena": (50, 0, 60), "Lamina": (40, 0, 70), "Respingo1": (60, 0, 0), "Respingo2": (60, 0, 0), "Bobina": (50, 0, 0), "Carpa": (15, 0, -65), "Punho": (0, 0, 35), "Gota": (0, 0, 70), "Braco": (0, 0, 60), "Estrela": (0, 0, 15)}
        for i, ((n, m, t), c) in enumerate(zip(out, tint)):
            M = np.eye(4); M[:3, :3] = rot(*turn.get(n, (0, 0, 0))); M[:3, 3] = ((i % 5) * 2.7 - 5.4, 0, 2.6 - (i // 5) * 2.7 - (.5 if n == "Petala" else 0)); shots.append((m, {k: tuple(np.array(v) * np.array(c) / 255) for k, v in INK.items()}, t, M))
        photo(shots, sys.argv[2], (0, -22, 1.2), (0, 0, 0), 50, (1300, 800))
if __name__ == "__main__": main()
