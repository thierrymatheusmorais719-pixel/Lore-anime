"""A espada reta de saque (Espada.luau, poderes com Saque): lâmina com vinco, fio e linha de têmpera; cabo trançado em losangos sobre couro claro; bainha
laqueada com ponteira, boca de metal e cordão. Desenho original do jogo. Medidas em studs; a ponta fica na frente (-Y) e o fio para baixo (-Z).

Uso: python sabre.py pasta_saida [foto.png]
"""
import sys
from sculpt import *
from lobby import loft
TAU = 2 * math.pi
INK = {"costas": (112, 120, 138), "chapa": (170, 180, 198), "tempera": (236, 242, 250), "fio": (255, 255, 255), "metal": (196, 202, 214), "sombra": (92, 98, 114), "pano": (34, 33, 48), "dobra": (18, 17, 28), "couro": (222, 214, 196),
       "laca": (26, 26, 36), "reflexo": (74, 78, 104), "corda": (104, 70, 168), "nocorda": (66, 40, 116), "ouro": (206, 168, 92)}
LONG = 4.4
def lamina(): # da guarda (y = 0) à ponta (y = -LONG)
    m = Mesh(); rings = []; us = list(np.linspace(0, .9, 72)) + [.925, .95, .97, .985, .996, 1]
    for u in us:
        k = 1 - .1 * u; tip = max(0, (u - .9) / .1); top = .165 * k; low = -.175 * k + (.33 * k) * tip ** 1.5; mid = min(top - .004, .045 * k + .1 * k * tip ** 1.3); t = .05 * (1 - .25 * u) * max(.06, 1 - tip ** 2.2)
        wave = low + (mid - low) * (.46 + .13 * math.sin(u * 43) + .06 * math.sin(u * 97)); y = -LONG * u
        rings.append([(-t * .55, y, top), (0, y, top + .012), (t * .55, y, top), (t, y, mid), (t * .52, y, wave), (0, y, low), (-t * .52, y, wave), (-t, y, mid)])
    loft(m, rings, lambda i, j: ("costas", "costas", "chapa", "chapa", "tempera", "tempera", "chapa", "chapa")[j]); return m
ring = lambda y, a, b, n=20, p=.8: [(a * abs(math.cos(t)) ** p * np.sign(math.cos(t)), y, b * abs(math.sin(t)) ** p * np.sign(math.sin(t))) for t in np.arange(n) / n * TAU]
def cabo(): # da boca (y = 0) ao pomo (y = +1.5)
    m = Mesh(); loft(m, [ring(-.16, .062, .185), ring(-.13, .072, .2), ring(.0, .072, .2)], lambda i, j: "ouro") # colar da lâmina
    loft(m, [ring(-.02, .1, .2), ring(0, .125, .225), ring(.05, .125, .225), ring(.07, .11, .205)], lambda i, j: "metal" if i else "sombra")
    n, rows = 24, 66; rings = []; gap = np.zeros((rows, n), bool)
    for i, u in enumerate(np.linspace(0, 1, rows)):
        w = 1 + .06 * math.cos(u * TAU) ; q = ring(.07 + 1.33 * u, .098 * w, .168 * w, n)
        for j in range(n):
            a = (j + .5) / n * 2 + .5 # duas voltas do losango por lado
            d = abs((a % 1) - .5) * 2 + abs((u * 7.5) % 1 - .5) * 2; gap[i, j] = False
        q = [V(*p) * V(1.0 if not gap[i, j] else .9, 1, 1.0 if not gap[i, j] else .94) for j, p in enumerate(q)]; rings.append(q)
    def paint(i, j):
        if gap[i, j]: return "couro"
        u = i / rows * 7.5; return "dobra" if abs(((j + .5) / n * 2 + .5 + u) % .25 - .125) < .035 else "pano"
    loft(m, rings, paint, smooth_=True)
    for k in range(8): # os losangos de couro que a trança deixa ver, um por volta em cada lado, com uma moldura de sombra em baixo
        for s in (-1, 1):
            y, x = .16 + k * .165, s * .098 * (1 + .06 * math.cos((k * .165 + .09) / 1.33 * TAU))
            for grow, far, tone in ((1.35, .004, "dobra"), (1, .011, "couro")):
                q = [(0, .062 * grow), (.086 * grow, 0), (0, -.062 * grow), (-.086 * grow, 0)]; loft(m, [[(x + s * d, y + a * f, b * f) for a, b in q][::s] for d, f in ((-.03, 1), (far, 1), (far + .005, .8))], lambda i, j, c=tone: c)
    loft(m, [ring(1.38, .1, .17), ring(1.41, .122, .2), ring(1.5, .124, .2), ring(1.55, .09, .15)], lambda i, j: "metal" if i < 2 else "sombra"); return m
def bainha(): # da boca (y = 0) à ponteira (y = -LONG - .2)
    m = Mesh(); L = LONG + .16; n = 24
    loft(m, [ring(.02, .1, .21, n), ring(.02, .13, .245, n), ring(-.16, .13, .245, n), ring(-.18, .115, .225, n)], lambda i, j: "metal" if i < 2 else "sombra")
    loft(m, [ring(-.17 - (L - .55) * u, .112 * (1 - .08 * u), .222 * (1 - .1 * u), n) for u in np.linspace(0, 1, 30)], lambda i, j: "reflexo" if j in (4, 5, 17, 18) else "laca", smooth_=True)
    loft(m, [ring(-L + .4, .104, .202, n), ring(-L + .38, .12, .22, n), ring(-L + .08, .116, .212, n), ring(-L, .07, .14, n)], lambda i, j: "metal" if i < 2 else "sombra")
    for k in range(9): y = -.42 - k * .062; loft(m, [ring(y + .034, .11, .222, n), ring(y + .02, .134, .248, n), ring(y - .02, .134, .248, n), ring(y - .034, .11, .222, n)], lambda i, j: "nocorda" if i != 1 else "corda", caps=False) # cordão enrolado
    for s, far in ((1, .72), (-1, .55)): # as duas pontas soltas do cordão, caídas
        pts = [V(.13 * 1 + .02 * s, -.6 - .05 * s, -.1), V(.19 + .03 * s, -.62 - .1 * s, -.32), V(.17, -.66 - .16 * s, -.32 - far * .6), V(.2 + .02 * s, -.64 - .2 * s, -.3 - far)]
        q = [((1 - t) ** 3) * pts[0] + 3 * t * (1 - t) ** 2 * pts[1] + 3 * t * t * (1 - t) * pts[2] + t ** 3 * pts[3] for t in np.linspace(0, 1, 16)]
        loft(m, [[p + V((.034 + .03 * max(0, i - 12) / 3) * math.cos(a), (.034 + .03 * max(0, i - 12) / 3) * math.sin(a), 0) for a in np.arange(7) / 7 * TAU] for i, p in enumerate(q)], lambda i, j: "nocorda" if (i + j) % 3 == 0 else "corda")
    return m
def main():
    reset(); up = lambda p, n, g: .84 + .16 * max(0, n[2]); out = [("SabreLamina", lamina(), None), ("SabreCabo", cabo(), up), ("SabreBainha", bainha(), up)]
    export("Sabre", [(n, m, INK, t, V(0, 0, 0), None) for n, m, t in out], sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2:
        shots = []
        for (n, m, t), (x, z) in zip(out, ((.6, .75), (.6, .75), (.6, -.75))): M = np.eye(4); M[:3, :3] = rot(0, 0, -90); M[:3, 3] = (x + 1.2, 0, z); shots.append((m, INK, t, M))
        photo(shots, sys.argv[2], (0, -9, .6), (0, 0, 0), 50, (1500, 640))
if __name__ == "__main__": main()
