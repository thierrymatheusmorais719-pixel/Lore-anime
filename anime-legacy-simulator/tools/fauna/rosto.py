"""O rosto da página APARÊNCIA em relevo de verdade, cada parte separada: olhos, sobrancelhas e bocas. Modelos originais do jogo.
Cada peça é desenhada numa folha plana e dobrada em volta da cabeça clássica (raio 0,6). Os olhos usam as mesmas curvas e a mesma íris do olhar que
acende (OlharTempestade: `lids` e `IRIS`): quando ele entra, o contorno não muda de lugar, só o desenho de dentro.
Uso: python tools/fauna/rosto.py [foto.png]"""
import math, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sculpt import export, photo, reset
HERE = os.path.dirname(os.path.abspath(__file__))
FOLDER = os.path.join(HERE, "..", "..", "src", "ReplicatedStorage", "Modules", "SeaMeshes")
V = lambda *a: np.array(a, float)
ease = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
R, LEVEL = .6, -.27  # raio da cabeça e altura da boca
INK, DEEP, WINE, TOOTH, GAP, TONGUE, LIP, BLOOD = [V(*c) for c in ((34, 20, 24), (52, 12, 20), (110, 26, 36), (252, 250, 242), (188, 176, 172), (226, 104, 112), (206, 92, 98), (150, 12, 18))]
WOOD = V(226, 190, 128)

class Relief:
    def __init__(s): s.P, s.C, s.T = [], [], []
    face = False  # True = medidas do olhar (x e y de -1 a 1, y = 0 no meio dos olhos)
    def bend(s, x, y, z):
        if s.face: x *= R; a = math.asin(np.clip(x / R, -1, 1)); r = R + z; return V(-math.sin(a) * r, R * (y + .08), -math.cos(a) * r)
        a = x / R; r = R + z; return V(-math.sin(a) * r, LEVEL + y, -math.cos(a) * r)  # quem olha de frente vê o +X do corpo à esquerda
    def grid(s, rows, close=False):
        """rows: linhas de (x, y, relevo, cor)."""
        k = len(s.P); n = len(rows[0])
        for row in rows:
            for x, y, z, c in row: s.P.append(s.bend(x, y, z)); s.C.append(np.array(c, float))
        for i in range(len(rows) - 1):
            for j in range(n if close else n - 1):
                a, b, c, d = k + i * n + j, k + i * n + (j + 1) % n, k + (i + 1) * n + j, k + (i + 1) * n + (j + 1) % n; s.T += [(a, b, c), (b, d, c)]
        return s
    def line(s, pts, w=.018, h=.016, color=INK, taper=.25, n=30, wide=None):
        """Traço em relevo, redondo, com as pontas finas."""
        pts = [np.array(p, float) for p in pts]; at = np.concatenate([[0], np.cumsum([np.linalg.norm(b - a) for a, b in zip(pts, pts[1:])])]); ts = np.linspace(0, at[-1], n)
        from scipy.interpolate import PchipInterpolator, CubicSpline
        q = np.array(pts); f = (CubicSpline if len(pts) > 2 else PchipInterpolator)(at, q); L = f(ts); D = np.gradient(L, axis=0); rows = []
        for i, t in enumerate(ts / at[-1]):
            d = D[i] / max(1e-9, np.linalg.norm(D[i])); m = V(-d[1], d[0]); k = (1 if not taper else min(1, .16 + min(t, 1 - t) / taper)) * (wide(t) if wide else 1); rows.append([(*(L[i] + m * w * k * u), h * k * v, color * (1.25 if v > .9 else 1)) for u, v in ((-1, -.3), (-.75, .65), (0, 1), (.75, .65), (1, -.3))])
        return s.grid(rows)
    def open(s, up, low, w, teeth=0., under=0., n_teeth=8, tongue=0., rim=.017, fangs=(), jag=False, n=28, clench=False, lip=INK, out=0., hot=WINE):
        """Boca aberta entre as curvas up(x) e low(x), x de -1 a 1. teeth/under = quanto da abertura os dentes de cima e de baixo cobrem."""
        xs = np.linspace(-1, 1, n + 1); U, L = np.array([up(x) for x in xs]), np.array([low(x) for x in xs]); rows = []
        for j in range(9): f = j / 8; rows.append([(x * w, u + (l - u) * f, .003, DEEP + (hot - DEEP) * ease(.35, 1, f)) for x, u, l in zip(xs, U, L)])
        s.grid(rows)
        if tongue: # língua: um monte arredondado que sobe do fundo
            rows = []; big = max(U - L)
            for j in range(9):
                f = j / 8; row = []
                for i in range(21):
                    x = -1 + i / 10; e = tongue * math.sqrt(max(0, 1 - x * x)); xx = x * .62; l, u = low(xx), up(xx); y = l + min(e * big, (u - l) * .8) * f; hump = math.sqrt(max(0, 1 - (2 * f - 1) ** 2 * .92)) * math.sqrt(max(0, 1 - x * x)); row.append((xx * w, y, .004 + .03 * hump, TONGUE * (.8 + .22 * hump) * (.86 if i == 10 else 1)))
                rows.append(row)
            s.grid(rows)
        for top, size in ((True, teeth), (False, under)):
            if not size: continue
            m = n_teeth * 4; xs2 = np.linspace(-.97, .97, m + 1); rows = []
            for j in range(5):
                f = j / 4; row = []
                for i, x in enumerate(xs2):
                    u, l = up(x), low(x); gap = u - l; c = (i % 4) / 4; edge = min(c, 1 - c) * 2 # 0 na divisa entre dentes
                    long = size * gap if clench else min(size * max(U - L), gap * .96)
                    if jag: long *= .35 + .75 * edge
                    else: long *= .93 + .07 * ease(0, .5, edge)
                    y = u - long * f if top else l + long * f; bulge = .019 * (.55 + .45 * ease(0, .45, edge)) * (1 - .5 * f * f)
                    row.append((x * w, y, .004 + bulge, GAP + (TOOTH - GAP) * ease(0, .34, edge) * (1 - .12 * (1 - f))))
                rows.append(row)
            rows.append([(x, y, .003, GAP) for x, y, z, c in rows[-1]]); s.grid(rows)
        for x, size, top in fangs: s.fang(x * w, (up if top else low)(x), size * (-1 if top else 1))
        s.line([(x * w, u) for x, u in zip(xs[::4], U[::4])], rim, rim, lip, .12, n + 1); s.line([(x * w, l) for x, l in zip(xs[::4], L[::4])], rim * .92, rim, lip, .12, n + 1)
        return s
    def fang(s, x, y, long, wide=.026):
        rows = []
        for f in (0, .3, .6, .85, 1): k = (1 - f) ** .8; rows.append([(x + wide * k * u, y + long * f, .006 + .03 * k * v + .006, TOOTH * (1 if v > .4 else .86)) for u, v in ((-1, 0), (-.6, .7), (0, 1), (.6, .7), (1, 0))])
        return s.grid(rows)
    def done(s):
        P, T = np.array(s.P), np.array(s.T); f = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); ok = np.linalg.norm(f, axis=1) > 1e-10; T, f = T[ok], f[ok]
        c = P[T].mean(1) * (1, 0, 1); flip = np.einsum("ij,ij->i", f, c) < 0  # tudo olha para fora da cabeça
        T[flip] = T[flip][:, [0, 2, 1]]; f[flip] *= -1; N = np.zeros_like(P)
        for j in range(3): np.add.at(N, T[:, j], f)
        N /= np.maximum(1e-9, np.linalg.norm(N, axis=1))[:, None]; bad = np.linalg.norm(N, axis=1) < .5; N[bad] = (P[bad] * (1, 0, 1)) / R
        m = type("M", (), {})(); m.P = [V(-p[0], p[2], p[1]) for p in P]; m.N = [V(-n[0], n[2], n[1]) for n in N]; m.T = [tuple(int(i) for i in t) for t in T]; m.G = [0] * len(m.T); m.C = {id(p): np.clip(c / 255, 0, 1) for p, c in zip(m.P, s.C)}; return m

arch = lambda x: 1 - x * x
STYLES = {}
def style(name):
    def keep(f): STYLES[name] = f; return f
    return keep
@style("Sorrisao")
def _(m): m.open(lambda x: .045 * x * x + .02, lambda x: .065 - .19 * arch(x) ** .62 if abs(x) < 1 else .065, .25, teeth=.32, tongue=.42)
@style("DentesFechados")
def _(m): m.open(lambda x: .05 * x * x + .035, lambda x: .085 - .145 * arch(x) ** .5 if abs(x) < 1 else .085, .27, teeth=.5, under=.5, n_teeth=9, clench=True); m.line([(-.255, .025), (0, -.012), (.255, .025)], .006, .024, INK * 1.3)
@style("Confiante")
def _(m): m.line([(-.17, -.02), (-.05, -.03), (.08, -.005), (.19, .07)], .017, .018); m.line([(.2, .045), (.225, .085), (.215, .12)], .011, .012); m.line([(-.05, -.095), (.03, -.092)], .009, .009)
@style("Grito")
def _(m): m.open(lambda x: .115 - .05 * x * x, lambda x: .065 - .3 * arch(x) ** .42 if abs(x) < 1 else .065, .19, teeth=.2, under=.13, tongue=.4, n_teeth=6, fangs=((-.62, .085, True), (.62, .085, True)))
@style("Rangendo")
def _(m):
    m.open(lambda x: .06 - .02 * x * x + .012 * math.cos(x * 9), lambda x: -.075 + .02 * x * x - .008 * math.cos(x * 7), .21, teeth=.5, under=.5, n_teeth=7, clench=True); m.line([(-.2, -.006), (-.07, .008), (.07, -.004), (.2, -.006)], .007, .025, INK * 1.3)
    for sd in (-1, 1): m.line([(sd * .21, .062), (sd * .222, -.005), (sd * .21, -.07)], .015, .017)
@style("Presas")
def _(m): m.open(lambda x: .05 * x * x + .01, lambda x: .062 - .15 * arch(x) ** .6 if abs(x) < 1 else .062, .23, teeth=.24, tongue=.3, fangs=((-.6, .1, True), (.6, .1, True), (-.42, .05, False), (.42, .05, False)))
@style("Canino")
def _(m): m.line([(-.17, .03), (-.06, -.025), (.06, -.025), (.18, .045)], .016, .017); m.fang(.1, -.018, -.075, .03)
@style("Lingua")
def _(m):
    m.open(lambda x: .05 * x * x + .01, lambda x: .062 - .13 * arch(x) ** .6 if abs(x) < 1 else .062, .2, teeth=.34); rows = []
    for j in range(13):
        f = j / 12; k = 1 if f < .5 else math.sqrt(max(0, 1 - ((f - .5) / .5) ** 2)); rows.append([(.045 + .066 * k * u, -.005 - .2 * f, .008 + .05 * math.sqrt(max(0, 1 - u * u)) * max(.15, k) * (.6 + .4 * math.sin(f * 2.6)), TONGUE * (.8 if u == 0 else 1.05 if abs(u) < .7 else .9)) for u in np.linspace(-1, 1, 11)])
    m.grid(rows)
@style("Serio")
def _(m): m.line([(-.15, 0), (-.05, .008), (.05, .008), (.15, 0)], .017, .018); m.line([(-.045, -.07), (.045, -.07)], .009, .009)
@style("Bravo")
def _(m): m.line([(-.17, -.05), (-.08, .005), (0, .018), (.08, .005), (.17, -.05)], .018, .018); m.line([(-.05, -.06), (0, -.05), (.05, -.06)], .009, .009)
@style("Espanto")
def _(m): m.open(lambda x: .075 * arch(x) ** .5 if abs(x) < 1 else 0, lambda x: -.095 * arch(x) ** .5 if abs(x) < 1 else 0, .08, tongue=.35, n=28)
@style("Gato")
def _(m): m.line([(-.17, .035), (-.13, -.02), (-.07, -.03), (0, .03)], .016, .017, taper=.3); m.line([(0, .03), (.07, -.03), (.13, -.02), (.17, .035)], .016, .017, taper=.3)
@style("Tubarao")
def _(m): m.open(lambda x: .06 * x * x + .04, lambda x: .1 - .2 * arch(x) ** .55 if abs(x) < 1 else .1, .29, teeth=.62, under=.62, n_teeth=9, jag=True, clench=True)
@style("Perverso")
def _(m):
    m.open(lambda x: .16 * x * x - .005, lambda x: .155 - .235 * arch(x) ** .48 if abs(x) < 1 else .155, .35, teeth=.5, under=.5, n_teeth=12, clench=True, n=52); m.line([(-.335, .125), (-.17, .0), (0, -.043), (.17, .0), (.335, .125)], .006, .025, INK * 1.3)
    for sd in (-1, 1): m.line([(sd * .345, .12), (sd * .375, .17), (sd * .365, .215)], .012, .013)
@style("Nervoso")
def _(m): m.line([(x, .024 * math.sin(i * math.pi / 1 + math.pi / 2)) for i, x in enumerate(np.linspace(-.18, .18, 8))], .016, .017, n=56, taper=.12)
@style("Bico")
def _(m):
    for y0, y1, h in ((.012, .05, .036), (-.012, -.055, .042)):
        rows = []
        for j in range(7): f = j / 6; rows.append([(x * .075, y0 + (y1 - y0) * f * math.sqrt(max(0, 1 - x * x)) * (1 - .22 * math.exp(-(x / .22) ** 2) * (y1 > 0)), .004 + h * math.sin(math.pi * (.18 + .82 * f)) * math.sqrt(max(0, 1 - x * x)), LIP * (.86 + .2 * math.sin(math.pi * f))) for x in np.linspace(-1, 1, 21)])
        m.grid(rows)
    m.line([(-.08, 0), (0, .004), (.08, 0)], .012, .022)
@style("Labios")
def _(m):
    for y1, h, top in ((.05, .03, True), (-.07, .038, False)):
        rows = []
        for j in range(8):
            f = j / 7; row = []
            for x in np.linspace(-1, 1, 33): k = max(0, 1 - x * x) ** (.8 if top else .6); dip = 1 - .3 * math.exp(-(x / .14) ** 2) if top else 1; row.append((x * .16, .022 * x * x + y1 * f * k * dip, .004 + h * math.sin(math.pi * (.15 + .85 * f)) * k ** .6, LIP * (.84 + .26 * math.sin(math.pi * f) ** 2)))
            rows.append(row)
        m.grid(rows)
    m.line([(-.165, .024), (-.06, .0), (0, -.005), (.06, .0), (.165, .024)], .009, .02)
@style("Gargalhada")
def _(m): m.open(lambda x: .1 + .015 * x * x, lambda x: .115 - .29 * arch(x) ** .5 if abs(x) < 1 else .115, .23, teeth=.24, tongue=.5, n_teeth=8)
@style("Palito")
def _(m): m.line([(-.15, .005), (-.03, -.01), (.07, .0), (.16, .03)], .017, .018); m.line([(.05, .0), (.31, -.075)], .012, .05, WOOD, .1, 14)
@style("Sangue")
def _(m):
    m.line([(-.16, -.015), (-.04, .01), (.06, .005), (.17, -.02)], .017, .018); m.line([(.145, -.02), (.152, -.09), (.143, -.17), (.147, -.235)], .014, .014, BLOOD, .16); m.line([(.115, -.022), (.112, -.075), (.115, -.115)], .009, .01, BLOOD, .2)
@style("Costurada")
def _(m):
    m.line([(-.23, .05), (-.1, -.01), (.1, -.01), (.23, .05)], .015, .016)
    for x in np.linspace(-.2, .2, 8): y = -.018 + 1.3 * x * x; m.line([(x - .012, y + .05), (x + .012, y - .05)], .01, .026, INK * 1.4, .3, 10)
@style("CantoDentes")
def _(m): f = lambda x: .1 * ((x + 1) / 2) ** 1.7; m.open(lambda x: f(x) + .012, lambda x: f(x) + .008 - .095 * (max(0, arch(x)) ** .6) * (.25 + .75 * (x + 1) / 2), .21, teeth=.55, under=.0, n_teeth=7, clench=True); m.line([(.215, .085), (.24, .125), (.228, .165)], .011, .012)

MOUTHS = STYLES
# ================================================================ olhos
STYLES = EYES = {}
IRIS = (.405, .04, .178)  # OlharTempestade.IRIS
WHITE = V(250, 248, 246)
def lids(low0=-.135, slope=.2, up=.222, low=.105, pu=.72, pl=.8, cut=9.):
    """As duas pálpebras, na conta de OlharTempestade.lids. cut = teto reto (olho de sono)."""
    def f(t): t = np.clip(t, 0, 1); b = low0 + slope * t; return min(b + up * math.sin(math.pi * t ** .86) ** pu, cut + slope * .5 * t), b - low * math.sin(math.pi * t ** .92) ** pl
    return f
def disc(m, sd, f, r, z, color, cx=IRIS[0], cy=IRIS[1], sx=1., sy=1., rings=2, n=28, pad=.004):
    """Disco recortado pelas pálpebras. color(raio 0..1, ângulo)."""
    rows = []
    for j in range(rings + 1):
        row = []
        for i in range(n + 1):
            a = i / n * math.tau; q = j / rings; x, y = cx + math.cos(a) * r * q * sx, cy + math.sin(a) * r * q * sy; u, l = f((x - .085) / .655); row.append((sd * x, min(max(y, l + pad), max(l + pad, u - pad)), z, color(q, a)))
        rows.append(row)
    m.grid(rows)
def eye(f, pupil="redonda", lash=1., tail=1., under=1., lashes=0, pattern=None, glint=True, size=1.):
    """(peça de baixo: branco, pupila, brilho e traço; peça da íris, em cinza para o jogo pintar)."""
    base, iris = Relief(), Relief(); base.lids = f; base.face = iris.face = True; ts = np.linspace(.0, 1., 27); X = lambda t: .085 + .655 * t
    for sd in (-1, 1):
        rows = []
        for j in range(6): q = j / 5; rows.append([(sd * X(t), f(t)[1] + (f(t)[0] - f(t)[1]) * q, .003 + .006 * math.sin(math.pi * t), WHITE * (1 - .3 * ease(.55, 1, q)) * (1 - .1 * ease(.2, 0, t))) for t in ts])
        base.grid(rows)
        if pupil != "sem":
            lit = lambda q, a: V(255, 255, 255) * ((.34 if q > .88 else .62 + .38 * ease(.0, -.9, math.sin(a)) * q) * (1 + .1 * math.sin(a * 17) * q) if pattern is None else (.3 if q > .9 else .86 + .14 * ease(.2, -.9, math.sin(a))))
            disc(iris, sd, f, IRIS[2] * size, .0135, lit, rings=6, n=36)
            if pupil == "redonda": disc(base, sd, f, IRIS[2] * (.42 if pattern is None else .26) * size, .017, lambda q, a: INK * .6)
            if pupil == "fenda": disc(base, sd, f, IRIS[2] * .86, .017, lambda q, a: INK * .6, sx=.24)
            if pupil == "deitada": disc(base, sd, f, IRIS[2] * .72, .017, lambda q, a: INK * .6, sy=.34)
            if pattern == "anel": ring(base, sd, f, IRIS[2] * .66)
            if glint: disc(base, 1, f if sd > 0 else (lambda t: f(t)), .036, .021, lambda q, a: WHITE, IRIS[0] - .062 * 1, IRIS[1] + .062, n=12, rings=1) if sd > 0 else mirror_glint(base, f)
        up = [(sd * X(t), f(t)[0]) for t in np.linspace(0, 1, 15)]; lo = [(sd * X(t), f(t)[1]) for t in np.linspace(0, 1, 15)]
        if tail: up.append((sd * X(1.09), f(1)[0] + .045 * tail))
        base.line(up, .03 * lash, .02, INK, .3, 28, wide=lambda t: .45 + .75 * ease(0, .75, t)); base.line(lo, .013 * under, .012, INK * 1.2, .2, 22)
        for k in range(lashes): t = .62 + .4 * k / max(1, lashes - 1); u = f(min(t, 1))[0]; base.line([(sd * X(t), u), (sd * (X(t) + .035 + .03 * k), u + .05), (sd * (X(t) + .06 + .05 * k), u + .11 - .012 * k)], .014, .014, INK, .5, 9)
    return base, iris
def mirror_glint(m, f): disc(m, -1, f, .036, .021, lambda q, a: WHITE, IRIS[0] + .062, IRIS[1] + .062, n=12, rings=1)  # o brilho cai do mesmo lado nos dois olhos
def lid(f):
    """Os dois olhos fechados: pele (branca aqui, o jogo pinta na cor do corpo) por cima do olho todo e o traço dos cílios na beira de baixo."""
    m = Relief(); m.face = True; ts = np.linspace(-.045, 1.05, 21); X = lambda t: .085 + .655 * t
    for sd in (-1, 1):
        rows = []
        for j in range(7): q = j / 6; rows.append([(sd * X(t), f(t)[1] - .03 + (f(t)[0] + .055 - f(t)[1] + .03) * q, .004 + .031 * min(1, math.sin(math.pi * q) * 1.9) * ease(-.045, .02, t) * ease(1.05, .98, t), V(255, 255, 255) * (1 - .12 * ease(.25, 0, q))) for t in ts])
        m.grid(rows); m.line([(sd * X(t), f(t)[1] + (f(t)[0] - f(t)[1]) * .1) for t in np.linspace(.01, .99, 13)], .03, .056, V(24, 18, 24), .3, 26, wide=lambda t: .5 + .7 * ease(0, .7, t))
    return m
def ring(m, sd, f, r, w=.011):
    rows = []
    for q in (r - w, r, r + w): rows.append([(lambda x, y: (sd * x, min(max(y, f((x - .085) / .655)[1] + .004), f((x - .085) / .655)[0] - .004), .0165, INK))(IRIS[0] + math.cos(a) * q, IRIS[1] + math.sin(a) * q) for a in np.linspace(0, math.tau, 41)])
    m.grid(rows)
STORM = lids()
style("Tempestade")(lambda: eye(STORM))
style("Calmo")(lambda: eye(lids(-.075, .06, .2, .105), lash=.9, tail=.5))
style("Decidido")(lambda: eye(lids(-.1, .1, .27, .1, .6, .8), lash=1.15))
style("Sonolento")(lambda: eye(lids(-.07, .06, .2, .1, cut=.075), lash=1.1, tail=.4))
style("Afiado")(lambda: eye(lids(-.13, .24, .17, .06), lash=1.1, tail=1.5))
style("Redondo")(lambda: eye(lids(-.04, .03, .25, .2, .56, .56), lash=.9, tail=0, size=1.06))
style("Cilios")(lambda: eye(lids(-.09, .08, .27, .13, .62, .7), lash=1.2, tail=.8, lashes=3, under=.8))
style("Fera")(lambda: eye(STORM, "fenda"))
style("Eremita")(lambda: eye(STORM, "deitada"))
style("Vazio")(lambda: eye(lids(-.1, .12, .23, .11), "sem", tail=.7))
style("Perolado")(lambda: eye(lids(-.085, .08, .23, .12), "nenhuma", tail=.6, glint=False))
style("Anel")(lambda: eye(STORM, pattern="anel"))
# ================================================================ sobrancelhas (em cinza: a cor é a do cabelo)
STYLES = BROWS = {}
def brow(pts, w=.036, h=.03, wide=None, other=None, taper=.4):
    m = Relief(); m.face = True
    for sd in (-1, 1): p = other if other and sd > 0 else pts; m.line([(sd * x, y) for x, y in p], w, h, V(212, 212, 212), taper, 24, wide)
    return m
fat = lambda t: .5 + .6 * math.sin(math.pi * min(1, t * .9 + .12))
FIRM = [(.1, .285), (.26, .345), (.45, .42), (.6, .455), (.72, .44)]  # a mesma do olhar
style("Firme")(lambda: brow(FIRM, wide=fat))
style("Reta")(lambda: brow([(.13, .35), (.4, .365), (.7, .36)], .034, wide=fat))
style("Grossa")(lambda: brow([(.12, .33), (.3, .385), (.52, .42), (.72, .37)], .066, .042, wide=fat, taper=.22))
style("Fina")(lambda: brow([(.14, .33), (.4, .43), (.7, .37)], .016, .018))
style("Brava")(lambda: brow([(.07, .225), (.3, .335), (.52, .44), (.74, .53)], .043, .034, wide=fat))
style("Triste")(lambda: brow([(.13, .46), (.35, .43), (.56, .36), (.72, .27)], .032, wide=fat))
style("Arqueada")(lambda: brow([(.13, .34), (.32, .46), (.52, .49), (.74, .35)], .026, .024, wide=fat))
style("Desafio")(lambda: brow([(.1, .275), (.3, .33), (.52, .38), (.72, .38)], .036, wide=fat, other=[(.12, .39), (.3, .5), (.52, .56), (.74, .47)]))
style("Curta")(lambda: brow([(.24, .42), (.34, .45), (.45, .44)], .05, .036, taper=.45))
@style("Riscada")
def _():
    m = Relief(); m.face = True; G = V(212, 212, 212); m.line([(-x, y) for x, y in FIRM], .036, .03, G, .4, 34, fat); m.line([(x, y) for x, y in FIRM[:2]] + [(.4, .4)], .034, .03, G, .3, 20); m.line([(.47, .427), (.6, .455), (.72, .44)], .03, .03, G, .4, 18); return m
@style("Relampago")
def _():
    m = Relief(); m.face = True
    for sd in (-1, 1):
        for a, b, c in (((.08, .27), (.36, .40), (.62, .60)), ((.3, .355), (.52, .43), (.78, .515)), ((.2, .31), (.46, .365), (.72, .40))): m.line([(sd * p[0], p[1]) for p in (a, b, c)], .036, .034, V(212, 212, 212), .5, 22)
    return m
@style("Dupla")
def _():
    m = Relief(); m.face = True
    for sd in (-1, 1): m.line([(sd * x, y + .03) for x, y in FIRM], .02, .024, V(212, 212, 212), .35, 34); m.line([(sd * x, y - .035) for x, y in FIRM[1:]], .015, .022, V(212, 212, 212), .4, 28)
    return m

def head_mesh():
    ys = [(-.6, .3), (-.58, .42), (-.52, .54), (-.42, .595), (-.3, .6), (.3, .6), (.42, .595), (.52, .54), (.58, .42), (.6, .3)]; q = Relief(); az = np.linspace(0, math.tau, 49); k = len(ys); q.P = [V(math.sin(a) * r, y, -math.cos(a) * r) for y, r in ys for a in az]; q.C = [V(255, 255, 255)] * len(q.P)
    q.T = [t for j in range(k - 1) for i in range(48) for a, b, c, d in [(j * 49 + i, j * 49 + i + 1, (j + 1) * 49 + i, (j + 1) * 49 + i + 1)] for t in ((a, b, c), (b, d, c))]; return q.done()
SKIN, HAIR = (237, 194, 158), (40, 32, 36)
# a cor da íris de cada olho quando o jogador não escolhe outra: a mesma lista de AparenciaConfig (Tones)
HUE = dict(zip(EYES, [(150, 30, 34), (92, 58, 36), (52, 128, 220), (60, 150, 90), (120, 70, 190), (70, 170, 225), (214, 92, 140), (236, 150, 30), (240, 186, 40), (255, 255, 255), (205, 208, 230), (150, 160, 190)]))
def main():
    reset(); made = {}
    for n, f in MOUTHS.items(): m = Relief(); f(m); made["Boca" + n] = m.done()
    for n, f in EYES.items():
        b, i = f(); made["Olhos" + n] = b.done()
        if i.P: made["Olhos" + n + "Iris"] = i.done()
        made["Olhos" + n + "Palpebra"] = lid(b.lids).done()
    for n, f in BROWS.items(): made["Sobrancelha" + n] = f().done()
    if len(sys.argv) < 2: export("Rosto", [(n, m, {0: V(255, 255, 255)}, lambda p, q, g, C=m.C: C[id(p)]) for n, m in made.items()], FOLDER, "Modelo original do jogo"); return
    head = head_mesh()
    def place(names, T): return [(made[n], {0: V(*c)}, lambda p, q, g, C=made[n].C: C[id(p)], T) for n, c in names if n in made] + [(head, {0: V(*SKIN)}, None, T)]
    def at(k, cols, a=0, dx=1.35, dz=1.32, rows=4): a = math.radians(a); return np.array([[math.cos(a), -math.sin(a), 0, (k % cols - (cols - 1) / 2) * dx], [math.sin(a), math.cos(a), 0, 0], [0, 0, 1, ((rows - 1) / 2 - k // cols) * dz], [0, 0, 0, 1]])
    eyes = lambda e, shut=False: [("Olhos" + e, (255, 255, 255)), ("Olhos" + e + "Iris", HUE[e])] + ([("Olhos" + e + "Palpebra", SKIN)] if shut else [])
    M_, E_, B_ = list(MOUTHS), list(EYES), list(BROWS)
    if os.path.isdir(sys.argv[1]):  # miniaturas para as fotos da página (tools/preview): uma por opção
        from PIL import Image
        jobs = [("Boca" + n, [("Boca" + n, (255, 255, 255))]) for n in M_] + [("Olhos" + n, eyes(n)) for n in E_] + [("Sobrancelha" + n, [("Sobrancelha" + n, HAIR)]) for n in B_]; items = []; big = os.path.join(sys.argv[1], "_folha.png")
        for k, (n, names) in enumerate(jobs): items += place(names, at(k, 8, 0, 1.3, 1.3, 6))
        photo(items, big, (0, -60, 0), (0, 0, 0), 36 * 60 / 10.4, (2496, 1872)); im = Image.open(big).convert("RGB"); u = 2496 / 10.4
        for k, (n, _) in enumerate(jobs): x, y, h = 1248 + (k % 8 - 3.5) * 1.3 * u, 936 - (2.5 - k // 8) * 1.3 * u, (.26 if n[:4] == "Boca" else .45) * u; y += {"B": .27, "O": -.06, "S": -.27}[n[0]] * u; im.crop((int(x - h), int(y - h), int(x + h), int(y + h))).resize((160, 160)).save(os.path.join(sys.argv[1], "id_rosto%s.png" % n))
        os.remove(big); return
    items = []
    for k in range(24): e = E_[k % 12]; items += place([("Boca" + M_[k % 22], (255, 255, 255)), ("Sobrancelha" + B_[(k + k // 12 * 5) % 12], HAIR)] + eyes(e, k in (3, 6, 12, 17, 22)), at(k, 6, (-13, 0, 13)[k % 3]))
    photo(items, sys.argv[1], (0, -30, .6), (0, 0, 0), 36 * 30 / 8.2, (2400, 1560))
if __name__ == "__main__": main()
