"""Traje da Soberania (Regente do Crepúsculo): coroa de ponteiros, meio mostrador nas costas, ombreiras e manto em tiras.
Cada peça é desenhada em volta do MEIO da parte do avatar em que é presa. Uso: python regente.py pasta [foto.png]"""
from legiao import *
def crown(p):
    r = np.hypot(p[:, 0], p[:, 1]); L = [(np.hypot(r - .78, p[:, 2] - .55) - .05, GOLD), (np.hypot(r - .7, (p[:, 2] - .5) * .7) - .035, BRONZE)]
    for i in range(12): a = i * math.pi / 6 - math.pi / 2; c, s = math.cos(a), math.sin(a); h = 1.0 if i == 0 else .62 if i % 3 == 0 else .3; L.append((cone(p, (c * .78, s * .78, .55), (c * (.84 + h * .12), s * (.84 + h * .12), .6 + h), .075, .012), GOLD if i % 3 == 0 else BRONZE))
    return L
def dial(p): # meio mostrador atrás dos ombros, com horas e o ponteiro
    c = (0, 1.25, .55); r = np.hypot(p[:, 0], p[:, 2] - c[2]); up = c[2] - .35 - p[:, 2]; L = [(smax(torus(p, c, 1.9, .075), up, .03), GOLD), (smax(torus(p, c, 1.62, .035), up, .03), BRONZE)]
    for i in range(9): a = math.radians(-8 + i * 24.5); q = V(math.cos(a), 0, math.sin(a)); C = np.array(c); L.append((cone(p, C + q * 1.95, C + q * (2.75 if i % 2 == 0 else 2.3), .11, .012), GOLD if i % 2 == 0 else BRONZE)); L.append((cone(p, C + q * 1.62, C + q * 1.9, .035, .05), GOLD))
    L.append((cone(p, c, (.0, 1.25, 1.95), .07, .02), GOLD)); L.append((ellipsoid(p, c, (.2, .14, .2)), GOLD)); L.append((cone(p, c, (0, .45, .35), .08, .1), BRONZE)); return L
def pad(p):
    L = []
    for i in range(3): L.append((smax(np.abs(ellipsoid(p, (.12 + i * .07, 0, .2 - i * .2), (.72 + i * .04, .72 + i * .03, .55))) - .05, np.maximum(.12 - i * .26 - p[:, 2], p[:, 2] - .9 + i * .3), .04), BRONZE if i % 2 == 0 else CLOTH))
    L.append((chain(p, [((.35, 0, .62), .13), ((.8, .1, .95), .09), ((1.02, .16, 1.5), .012)], .03), GOLD)); L.append((ellipsoid(p, (.3, -.66, .15), (.14, .08, .14)), GOLD)); return L
def strip(p): # uma tira do manto, presa em cima, desfiada embaixo
    z = -p[:, 2]; t = np.clip(z / 3.6, 0, 1); d = smax(smax(np.abs(p[:, 0]) - .42 - .16 * t, np.maximum(-z, z - 3.6 + .5 * np.abs(np.sin(p[:, 0] * 7))), .05), np.abs(p[:, 1] - .5 * t ** 1.5 - .06 * np.sin(p[:, 0] * 8 + z)) - .035, .02)
    return [(d, CLOTH), (smax(d - .02, 3.05 + .1 * np.sin(p[:, 0] * 14) - z, .02), GOLD)]
def hand(p): # ponteiro de relógio: fica com o meio na origem e a ponta para a frente (-Y no Blender = -Z no jogo)
    L = [(cone(p, (0, 1.1, 0), (0, -1.6, 0), .1, .012), GOLD), (torus(p, (0, 1.2, 0), .2, .045), GOLD), (torus(p, (0, -.35, 0), .24, .05), BRONZE)]
    for s in (-1, 1): L.append((chain(p, [((0, -.75, 0), .06), ((s * .28, -.95, 0), .05), ((0, -1.5, 0), .01)], .02), GOLD))
    return [(np.minimum(d, 9), c) for d, c in L]
def pillar(p): # obelisco do mostrador: pedra escura facetada, cintas de bronze, ponta de ouro e uma fenda acesa. 10 de altura
    z = p[:, 2]; r = .95 - .045 * z; a = np.arctan2(p[:, 1], p[:, 0]); q = np.hypot(p[:, 0], p[:, 1]); six = q * np.cos((a + math.pi / 6) % (math.pi / 3) - math.pi / 6)
    chips = .05 * np.sin(p[:, 0] * 5 + z * 1.7) * np.sin(p[:, 1] * 6 - z * 2.3)
    L = [(smax(six - r + chips, np.maximum(-z - .6, z - 8.6), .06), STONE), (smax(six - (10.1 - z) * .36, np.maximum(8.62 - z, z - 10.2), .04), GOLD), (smax(six - 1.3, np.abs(z - .1) - .3, .06), STONE)]
    for h in (.62, 5.6, 8.3): L.append((smax(six - (1.04 - .045 * h), np.abs(z - h) - .11, .03), BRONZE))
    slot = smax(np.abs(p[:, 0]) - .1, np.abs(z - 3.1) - 1.75, .03); cut = smax(slot, np.abs(p[:, 1] + .8) - .4, .03); return [(smax(L[0][0], -cut, .03), STONE)] + L[1:]
def slit(p): return [(smax(smax(np.abs(p[:, 0]) - .1, np.abs(p[:, 2] - 3.1) - 1.7, .02), np.abs(p[:, 1] + .62) - .06, .02), GLOW)]
STONE = (58, 48, 62)
def gem(p): return [(ellipsoid(p, (0, -.56, .25), (.2, .1, .28)), GLOW)]
if __name__ == "__main__":
    out = []; reset()
    for name, f, lo, hi, step, target in (("Crown", crown, (-1.1, -1.1, .3), (1.1, 1.1, 1.75), .026, 2600), ("Dial", dial, (-3, .2, -.3), (3, 1.6, 3.6), .036, 3400), ("LPad", pad, (-.8, -.95, -.6), (1.2, .95, 1.6), .032, 1900), ("Strip", strip, (-.75, -.3, -3.8), (.75, .9, .15), .036, 900), ("GemGlow", gem, (-.35, -.8, -.15), (.35, -.35, .65), .03, 160), ("Hand", hand, (-.6, -1.8, -.2), (.6, 1.6, .5), .026, 700), ("Pillar", pillar, (-1.7, -1.7, -.7), (1.7, 1.7, 10.3), .06, 1500), ("PillarGlow", slit, (-.25, -.8, 1.2), (.25, -.45, 5), .035, 120)):
        g = lambda p: np.minimum.reduce([d for d, _ in f(p)]); m = sculpt(g, lo, hi, step, target); P, N = np.array(m.P), np.array(m.N); L = f(P); ink = np.array([c for _, c in L], float)[np.argmin([d for d, _ in L], 0)] / 255
        if "Glow" not in name: ink *= (.8 + .25 * np.clip(N[:, 2:], 0, 1)) * (1 - .4 * np.clip(-np.minimum(0, g(P + N * .14) / .14 - .85), 0, 1))[:, None]
        table = {tuple(p): c for p, c in zip(m.P, ink)}; look = lambda t, s=1: lambda p, n, g: t.get((p[0] * s, p[1], p[2]), np.ones(3)); out.append((name, m, WHITE, look(table), V(0, 0, 0), None))
        if name == "LPad": out.append(("RPad", mirror(m), WHITE, look(table, -1), V(0, 0, 0), None))
    export("Regente", out, sys.argv[1], "Peça original do jogo")
    if len(sys.argv) > 2:
        put = {"Crown": (0, 0, 5.1), "Dial": (0, 0, 3.6), "LPad": (1.4, 0, 3.9), "RPad": (-1.4, 0, 3.9), "Strip": (0, .6, 4.2), "GemGlow": (0, 0, 3.4), "Hand": (-3.4, 0, 6), "Pillar": (4.6, 2, 0), "PillarGlow": (4.6, 2, 0)}; items = []
        for n, m, c, s, *_ in out: M = np.eye(4); M[:3, 3] = put[n]; items.append((m, c, s, M))
        photo(items, sys.argv[2], (3, -13, 5), (0, 0, 3.8), 50, (900, 800))
