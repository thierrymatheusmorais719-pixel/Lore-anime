"""O rosto da página APARÊNCIA, cada parte separada: olhos, pálpebras, sobrancelhas e bocas, tudo DESENHADO: liso e colado na cabeça. Modelos originais do jogo.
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
    drawn = False
    face = False  # True = medidas do olhar (x e y de -1 a 1, y = 0 no meio dos olhos)
    def bend(s, x, y, z):
        if s.face: x *= R; a = math.asin(np.clip(x / R, -1, 1)); r = R + z; return V(-math.sin(a) * r, R * (y + .08), -math.cos(a) * r)
        a = x / R; r = R + z; return V(-math.sin(a) * r, LEVEL + y, -math.cos(a) * r)  # quem olha de frente vê o +X do corpo à esquerda
    def grid(s, rows, close=False):
        """rows: linhas de (x, y, distância da cabeça, cor)."""
        k = len(s.P); n = len(rows[0])
        for row in rows:
            for x, y, z, c in row: s.P.append(s.bend(x, y, z)); s.C.append(np.array(c, float))
        for i in range(len(rows) - 1):
            for j in range(n if close else n - 1):
                a, b, c, d = k + i * n + j, k + i * n + (j + 1) % n, k + (i + 1) * n + j, k + (i + 1) * n + (j + 1) % n; s.T += [(a, b, c), (b, d, c)]
        return s
    def done(s):
        P, T = np.array(s.P), np.array(s.T); f = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); ok = np.linalg.norm(f, axis=1) > 1e-10; T, f = T[ok], f[ok]
        c = P[T].mean(1) * (1, 0, 1); flip = np.einsum("ij,ij->i", f, c) < 0  # tudo olha para fora da cabeça
        T[flip] = T[flip][:, [0, 2, 1]]; f[flip] *= -1; N = np.zeros_like(P)
        for j in range(3): np.add.at(N, T[:, j], f)
        N /= np.maximum(1e-9, np.linalg.norm(N, axis=1))[:, None]; bad = np.linalg.norm(N, axis=1) < .5; N[bad] = (P[bad] * (1, 0, 1)) / R
        if s.drawn: N = P * (1, 0, 1); N /= np.linalg.norm(N, axis=1)[:, None]  # desenho: pega a mesma luz da pele, sem volume
        m = type("M", (), {})(); m.drawn = s.drawn; m.P = [V(-p[0], p[2], p[1]) for p in P]; m.N = [V(-n[0], n[2], n[1]) for n in N]; m.T = [tuple(int(i) for i in t) for t in T]; m.G = [0] * len(m.T); m.C = {id(p): np.clip(c / 255, 0, 1) for p, c in zip(m.P, s.C)}; return m

class Drawn(Relief):
    """DESENHO: tudo liso e colado na cabeça, em cores chapadas, como traço de anime. As camadas só se separam o bastante para não piscarem."""
    drawn = True
    def __init__(s, face=False, level=0): super().__init__(); s.face, s.level = face, level
    def flat(s, rows, color):
        s.level += 1; z = .003 + .0018 * s.level; return s.grid([[(x, y, z, color) for x, y in row] for row in rows])
    def between(s, up, low, w, color, x0=-1., x1=1., n=48): return s.flat([[(x * w, a(x)) for x in np.linspace(x0, x1, n + 1)] for a in (up, low)], color)
    def stroke(s, pts, w=.016, color=INK, taper=.3, n=44, wide=None):
        """Traço liso com as pontas finas."""
        from scipy.interpolate import PchipInterpolator, CubicSpline
        q = np.array(pts, float); at = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]); ts = np.linspace(0, at[-1], n); L = (CubicSpline if len(q) > 2 else PchipInterpolator)(at, q)(ts); D = np.gradient(L, axis=0); D /= np.maximum(1e-9, np.linalg.norm(D, axis=1))[:, None]
        k = [w * (1 if not taper else min(1, .1 + (min(t, 1 - t) / taper) ** .8)) * (wide(t) if wide else 1) for t in ts / at[-1]]
        return s.flat([[(L[i][0] - D[i][1] * k[i] * u, L[i][1] + D[i][0] * k[i] * u) for u in (-1, 1)] for i in range(n)], color)
    def open(s, up, low, w, teeth=0., under=0., tongue=0., rim=.0125, clench=0, fangs=(), jag=0, fill=WINE):
        """Boca aberta entre up(x) e low(x), x de -1 a 1. teeth/under = altura da faixa de dentes; clench = dentes fechados, em quantos."""
        s.between(up, low, w, fill)
        if tongue: top = lambda x: min(up(x), low(x) + tongue * math.sqrt(max(0, 1 - (x / .66) ** 2))); s.between(top, low, w, TONGUE, -.66, .66); m = low(0) + tongue; s.stroke([(0, m - .02), (0, m - tongue * .55)], .005, TONGUE * .78, .5, 8)
        if clench:
            s.between(lambda x: up(x), low, w, TOOTH, -.985, .985); mid = lambda x: (up(x) + low(x)) / 2
            if jag:
                saw = lambda x: mid(x) + (up(x) - low(x)) * .26 * (abs((x + 1) / 2 * jag % 1 * 2 - 1) * 2 - 1); xs = np.linspace(-1, 1, jag * 2 + 1); s.flat([[(x * w, saw(x) + sd * .0085) for x in xs] for sd in (-1, 1)], INK)
            else:
                for x in np.linspace(-1, 1, clench + 1)[1:-1]: s.flat([[(x * w - .0032, y), (x * w + .0032, y)] for y in (up(x), low(x))], ASH); s.level -= 1
                s.level += 1
                s.stroke([(x * w, mid(x)) for x in np.linspace(-1, 1, 9)], .006, INK, .1)
        if teeth: s.between(up, lambda x: max(low(x), up(x) - teeth), w, TOOTH)
        if under: s.between(lambda x: min(up(x), low(x) + under), low, w, TOOTH)
        for x, size in fangs: s.fang(x * w, up(x) - max(0, teeth) + .004 if size > 0 else low(x), -size)
        c = lambda f: [(x * w, f(x)) for x in -np.cos(np.linspace(0, math.pi, 21))]
        s.stroke(c(up), rim, INK, .1, 60); s.stroke(c(low), rim * .8, INK, .1, 60); return s
    def fang(s, x, y, long, wide=.024, edge=False):
        tri = lambda k, z=0: [[(x - wide * (1 - f) * k, y + long * f * k), (x + wide * (1 - f) * k, y + long * f * k)] for f in (0, .5, 1)]
        if edge: s.flat(tri(1.42), INK)
        return s.flat(tri(1), TOOTH)

ASH = V(150, 136, 140)
arch = lambda x: max(0., 1 - x * x)
STYLES = {}
def style(name):
    def keep(f): STYLES[name] = f; return f
    return keep
@style("Sorrisao")
def _(m): m.open(lambda x: .045 * x * x + .02, lambda x: .065 - .19 * arch(x) ** .62, .25, teeth=.045, tongue=.062)
@style("DentesFechados")
def _(m): m.open(lambda x: .05 * x * x + .035, lambda x: .085 - .145 * arch(x) ** .5, .27, clench=8)
@style("Confiante")
def _(m): m.stroke([(-.17, -.02), (-.05, -.03), (.08, -.005), (.19, .07)], .016); m.stroke([(.2, .045), (.225, .085), (.215, .12)], .01); m.stroke([(-.05, -.095), (.03, -.092)], .008)
@style("Grito")
def _(m): m.open(lambda x: .115 - .05 * x * x, lambda x: .065 - .3 * arch(x) ** .42, .19, teeth=.05, under=.03, tongue=.12, fangs=((-.6, .05), (.6, .05)))
@style("Rangendo")
def _(m):
    m.open(lambda x: .06 - .02 * x * x + .012 * math.cos(x * 9), lambda x: -.075 + .02 * x * x - .008 * math.cos(x * 7), .21, clench=6)
    for sd in (-1, 1): m.stroke([(sd * .207, .058), (sd * .216, -.005), (sd * .207, -.066)], .015, taper=.2)
@style("Presas")
def _(m): m.open(lambda x: .05 * x * x + .01, lambda x: .062 - .16 * arch(x) ** .6, .23, tongue=.05, fangs=((-.58, .075), (.58, .075), (-.4, -.04), (.4, -.04)))
@style("Canino")
def _(m): m.fang(.1, -.012, -.07, .026, True); m.stroke([(-.17, .03), (-.06, -.025), (.06, -.025), (.18, .045)], .015)
@style("Lingua")
def _(m):
    m.open(lambda x: .05 * x * x + .01, lambda x: .062 - .13 * arch(x) ** .6, .2, teeth=.034)
    for grow, color in ((.0125, INK), (0, TONGUE)): m.flat([[(.045 + (.06 + grow) * k * u, -.03 - (.165 + grow) * f) for u in (-1, 1)] for f, k in ((f, 1 if f < .6 else math.sqrt(max(0, 1 - ((f - .6) / .4) ** 2))) for f in np.concatenate([[0], np.linspace(.6, 1, 14)]))], color)
    m.stroke([(.045, -.045), (.047, -.13)], .006, TONGUE * .78, .5, 10)
@style("Serio")
def _(m): m.stroke([(-.15, 0), (-.05, .008), (.05, .008), (.15, 0)], .015); m.stroke([(-.045, -.07), (.045, -.07)], .008)
@style("Bravo")
def _(m): m.stroke([(-.17, -.05), (-.08, .005), (0, .018), (.08, .005), (.17, -.05)], .016); m.stroke([(-.05, -.06), (0, -.05), (.05, -.06)], .008)
@style("Espanto")
def _(m): m.open(lambda x: .075 * arch(x) ** .5, lambda x: -.095 * arch(x) ** .5, .08, tongue=.055)
@style("Gato")
def _(m): m.stroke([(-.17, .035), (-.13, -.02), (-.07, -.03), (0, .03)], .015); m.stroke([(0, .03), (.07, -.03), (.13, -.02), (.17, .035)], .015)
@style("Tubarao")
def _(m): m.open(lambda x: .06 * x * x + .04, lambda x: .1 - .2 * arch(x) ** .55, .29, clench=9, jag=9)
@style("Perverso")
def _(m):
    m.open(lambda x: .16 * x * x - .005, lambda x: .155 - .235 * arch(x) ** .48, .35, clench=11)
    for sd in (-1, 1): m.stroke([(sd * .345, .12), (sd * .375, .17), (sd * .365, .215)], .012)
@style("Nervoso")
def _(m): m.stroke([(x, .024 * (-1) ** i) for i, x in enumerate(np.linspace(-.18, .18, 8))], .014, taper=.1, n=90)
@style("Bico")
def _(m):
    a = lambda x: math.sqrt(arch(x)); m.between(lambda x: .05 * a(x) * (1 - .25 * math.exp(-(x / .22) ** 2)), lambda x: 0, .075, LIP * .88); m.between(lambda x: 0, lambda x: -.055 * a(x), .075, LIP); m.stroke([(-.085, 0), (0, .004), (.085, 0)], .011)
@style("Labios")
def _(m):
    s = lambda x: .022 * x * x; m.between(lambda x: s(x) + .05 * arch(x) ** .8 * (1 - .32 * math.exp(-(x / .14) ** 2)), s, .16, LIP * .86); m.between(s, lambda x: s(x) - .07 * arch(x) ** .6, .16, LIP); m.stroke([(-.03, -.036), (.04, -.036)], .007, LIP * 1.25, .5, 12); m.stroke([(-.17, .024), (-.06, .0), (0, -.005), (.06, .0), (.17, .024)], .009)
@style("Gargalhada")
def _(m): m.open(lambda x: .1 + .015 * x * x, lambda x: .115 - .29 * arch(x) ** .5, .23, teeth=.052, tongue=.12)
@style("Palito")
def _(m): m.stroke([(.05, .002), (.316, -.077)], .0165, INK, 0, 8); m.stroke([(.055, .0), (.308, -.0745)], .0095, WOOD, 0, 8); m.stroke([(-.15, .005), (-.03, -.01), (.07, .0), (.16, .03)], .016)
@style("Sangue")
def _(m):
    m.stroke([(.145, -.02), (.151, -.09), (.144, -.17), (.147, -.235)], .012, BLOOD, .12); m.stroke([(.147, -.2), (.147, -.25)], .017, BLOOD, .5, 14); m.stroke([(.11, -.015), (.108, -.07), (.111, -.115)], .008, BLOOD, .2); m.stroke([(-.16, -.015), (-.04, .01), (.06, .005), (.17, -.02)], .016)
@style("Costurada")
def _(m):
    m.stroke([(-.23, .05), (-.1, -.01), (.1, -.01), (.23, .05)], .013)
    for x in np.linspace(-.2, .2, 8): y = -.018 + 1.3 * x * x; m.stroke([(x - .012, y + .05), (x + .012, y - .05)], .0085, INK, .3, 8); m.level -= 1
@style("CantoDentes")
def _(m): f = lambda x: .1 * ((x + 1) / 2) ** 1.7; m.open(lambda x: f(x) + .012, lambda x: f(x) + .008 - .095 * arch(x) ** .6 * (.25 + .75 * (x + 1) / 2), .21, clench=6); m.stroke([(.215, .085), (.24, .125), (.228, .165)], .01)

MOUTHS = STYLES
# ================================================================ olhos
STYLES = EYES = {}
IRIS = (.405, .04, .178)  # OlharTempestade.IRIS
WHITE, SHADE = V(250, 248, 246), V(198, 200, 214)
def lids(low0=-.135, slope=.2, up=.222, low=.105, pu=.72, pl=.8, cut=9.):
    """As duas pálpebras, na conta de OlharTempestade.lids. cut = teto reto (olho de sono)."""
    def f(t): t = np.clip(t, 0, 1); b = low0 + slope * t; return min(b + up * math.sin(math.pi * t ** .86) ** pu, cut + slope * .5 * t), b - low * math.sin(math.pi * t ** .92) ** pl
    return f
def disc(m, sd, f, r, color, cx=IRIS[0], cy=IRIS[1], sx=1., sy=1., floor=-9., hole=0., n=44, pad=.004):
    """Disco chapado, recortado pelas pálpebras. floor = corta por baixo; hole = vira anel."""
    rows = []
    for q in (hole, (1 + hole) / 2, 1):
        row = []
        for a in np.linspace(0, math.tau, n + 1): x, y = cx + math.cos(a) * r * q * sx, max(floor, cy + math.sin(a) * r * q * sy); u, l = f((x - .085) / .655); row.append((sd * x, min(max(y, l + pad), max(l + pad, u - pad))))
        rows.append(row)
    m.flat(rows, color)
def eye(f, pupil="redonda", lash=1., tail=1., under=1., lashes=0, pattern=None, glint=True, size=1.):
    """(folha de baixo: branco, pupila, brilho e traço; folha da íris, em cinza para o jogo pintar). As duas se encaixam pelas camadas."""
    base, iris = Drawn(True), Drawn(True); base.lids = f; base.tail, base.lashes = tail, lashes; ts = np.linspace(0, 1, 41); X = lambda t: .085 + .655 * t; r = IRIS[2] * size; G = lambda k: V(255, 255, 255) * k
    for sd in (-1, 1):
        base.level = 0; base.flat([[(sd * X(t), f(t)[i]) for t in ts] for i in (0, 1)], WHITE); base.flat([[(sd * X(t), max(f(t)[1], f(t)[0] - d)) for t in ts] for d in (0, .05)], SHADE)  # sombra da pálpebra, de borda dura
        if pupil != "sem":
            iris.level = 2; pale = pattern or pupil == "nenhuma"; disc(iris, sd, f, r, G(.5 if pale else .3)); disc(iris, sd, f, r * .87, G(.95 if pale else .8))
            if not pale: disc(iris, sd, f, r * .87, G(.52), floor=IRIS[1] + r * .2); disc(iris, sd, f, r * .52, G(1.), cy=IRIS[1] - r * .52, sy=.5)
            base.level = 6
            if pupil == "redonda": disc(base, sd, f, r * (.26 if pattern else .42), INK * .6)
            if pupil == "fenda": disc(base, sd, f, r * .84, INK * .6, sx=.24)
            if pupil == "deitada": disc(base, sd, f, r * .7, INK * .6, sy=.34)
            if pattern == "anel": base.level -= 1; disc(base, sd, f, r * .7, INK, hole=.84)
            if glint: disc(base, sd, f, .04, WHITE, IRIS[0] - .064 * sd, IRIS[1] + .064, n=20); base.level -= 1; disc(base, sd, f, .02, WHITE, IRIS[0] + .068 * sd, IRIS[1] - .062, n=14)  # o brilho cai do mesmo lado nos dois olhos
        base.level = 8; base.stroke([(sd * X(t), f(t)[1]) for t in np.linspace(0, 1, 15)], .011 * under, INK, .2, 40)
        up = [(sd * X(t), f(t)[0]) for t in np.linspace(0, 1, 15)] + ([(sd * X(1.09), f(1)[0] + .045 * tail)] if tail else [])
        base.stroke(up, .03 * lash, INK, .3, 48, wide=lambda t: .45 + .75 * ease(0, .75, t))
        for k in range(lashes): t = .62 + .4 * k / max(1, lashes - 1); u = f(min(t, 1))[0]; base.level = 9; base.stroke([(sd * X(t), u), (sd * (X(t) + .035 + .03 * k), u + .05), (sd * (X(t) + .06 + .05 * k), u + .11 - .012 * k)], .014, INK, .5, 14)
    return base, iris
def lid(f, tail=1., lashes=0):
    """Os dois olhos fechados: só o traço, com os cílios. O jogo achata o olho aberto e troca por este desenho (Palpebra), como em desenho animado."""
    m = Drawn(True); X = lambda t: .085 + .655 * t; shut = lambda t: f(t)[1] + (f(t)[0] - f(t)[1]) * .1
    for sd in (-1, 1):
        m.level = 1; m.stroke([(sd * X(t), shut(t)) for t in np.linspace(.0, 1, 13)] + ([(sd * X(1.08), shut(1) + .03 * tail)] if tail else []), .026, INK, .3, 44, wide=lambda t: .5 + .7 * ease(0, .7, t))
        for k in range(lashes): t = .6 + .36 * k / max(1, lashes - 1); m.level = 0; m.stroke([(sd * X(t), shut(t)), (sd * (X(t) + .03 + .02 * k), shut(t) - .055 + .012 * k)], .013, INK, .5, 8)
    return m
def plain_lid():
    """A pálpebra dos olhos que são imagem: um lado só, no meio da frente, com 0,4 x 0,2 stud. Palpebra.flat ajusta ao tamanho de cada olho."""
    m = Drawn(level=4); y0 = -LEVEL; a = np.linspace(0, math.pi, 37); m.flat([[(-math.cos(q) * .2, y0 + s * math.sin(q) * .1) for q in a] for s in (1, 0, -1)], V(255, 255, 255)); m.stroke([(-math.cos(q) * .196, y0 - math.sin(q) * .09) for q in np.linspace(0, math.pi, 17)], .0105, INK, .25, 40); return m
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
GRAY = V(212, 212, 212)
def brow(pts, w=.036, wide=None, other=None, taper=.4):
    m = Drawn(True)
    for sd in (-1, 1): m.stroke([(sd * x, y) for x, y in (other if other and sd > 0 else pts)], w, GRAY, taper, 36, wide)
    return m
fat = lambda t: .5 + .6 * math.sin(math.pi * min(1, t * .9 + .12))
FIRM = [(.1, .285), (.26, .345), (.45, .42), (.6, .455), (.72, .44)]  # a mesma do olhar
style("Firme")(lambda: brow(FIRM, wide=fat))
style("Reta")(lambda: brow([(.13, .35), (.4, .365), (.7, .36)], .034, wide=fat))
style("Grossa")(lambda: brow([(.12, .33), (.3, .385), (.52, .42), (.72, .37)], .062, wide=fat, taper=.22))
style("Fina")(lambda: brow([(.14, .33), (.4, .43), (.7, .37)], .015))
style("Brava")(lambda: brow([(.07, .225), (.3, .335), (.52, .44), (.74, .53)], .042, wide=fat))
style("Triste")(lambda: brow([(.13, .46), (.35, .43), (.56, .36), (.72, .27)], .032, wide=fat))
style("Arqueada")(lambda: brow([(.13, .34), (.32, .46), (.52, .49), (.74, .35)], .026, wide=fat))
style("Desafio")(lambda: brow([(.1, .275), (.3, .33), (.52, .38), (.72, .38)], .036, wide=fat, other=[(.12, .39), (.3, .5), (.52, .56), (.74, .47)]))
style("Curta")(lambda: brow([(.24, .42), (.34, .45), (.45, .44)], .05, taper=.45))
@style("Riscada")
def _(): m = Drawn(True); m.stroke([(-x, y) for x, y in FIRM], .036, GRAY, .4, 36, fat); m.stroke(FIRM[:2] + [(.4, .4)], .034, GRAY, .3, 24); m.stroke([(.47, .427), (.6, .455), (.72, .44)], .03, GRAY, .4, 22); return m
@style("Relampago")
def _():
    m = Drawn(True)
    for sd in (-1, 1):
        m.level = 0
        for pts in (((.08, .27), (.36, .40), (.62, .60)), ((.3, .355), (.52, .43), (.78, .515)), ((.2, .31), (.46, .365), (.72, .40))): m.stroke([(sd * x, y) for x, y in pts], .036, GRAY, .5, 28)
    return m
@style("Dupla")
def _():
    m = Drawn(True)
    for sd in (-1, 1): m.stroke([(sd * x, y + .03) for x, y in FIRM], .02, GRAY, .35, 36); m.stroke([(sd * x, y - .035) for x, y in FIRM[1:]], .015, GRAY, .4, 30)
    return m

def head_mesh():
    ys = [(-.6, .3), (-.58, .42), (-.52, .54), (-.42, .595), (-.3, .6), (.3, .6), (.42, .595), (.52, .54), (.58, .42), (.6, .3)]; q = Relief(); az = np.linspace(0, math.tau, 49); k = len(ys); q.P = [V(math.sin(a) * r, y, -math.cos(a) * r) for y, r in ys for a in az]; q.C = [V(255, 255, 255)] * len(q.P)
    q.T = [t for j in range(k - 1) for i in range(48) for a, b, c, d in [(j * 49 + i, j * 49 + i + 1, (j + 1) * 49 + i, (j + 1) * 49 + i + 1)] for t in ((a, b, c), (b, d, c))]; return q.done()
SKIN, HAIR = (237, 194, 158), (40, 32, 36)
# a cor da íris de cada olho quando o jogador não escolhe outra: a mesma lista de AparenciaConfig (Tones)
HUE = dict(zip(EYES, [(150, 30, 34), (92, 58, 36), (52, 128, 220), (60, 150, 90), (120, 70, 190), (70, 170, 225), (214, 92, 140), (236, 150, 30), (240, 186, 40), (255, 255, 255), (205, 208, 230), (150, 160, 190)]))
def main():
    reset(); made = {}
    for n, f in MOUTHS.items(): m = Drawn(); f(m); made["Boca" + n] = m.done()
    for n, f in EYES.items():
        b, i = f(); made["Olhos" + n] = b.done()
        if i.P: made["Olhos" + n + "Iris"] = i.done()
        made["Olhos" + n + "Palpebra"] = lid(b.lids, b.tail, b.lashes).done()
    for n, f in BROWS.items(): made["Sobrancelha" + n] = f().done()
    made["PalpebraLisa"] = plain_lid().done()
    if len(sys.argv) < 2: export("Rosto", [(n, m, {0: V(255, 255, 255)}, lambda p, q, g, C=m.C: C[id(p)]) for n, m in made.items()], FOLDER, "Modelo original do jogo"); return
    head = head_mesh()
    def place(names, T): return [(made[n], {0: V(*c)}, lambda p, q, g, C=made[n].C: C[id(p)], T) for n, c in names if n in made] + [(head, {0: V(*SKIN)}, None, T)]
    def at(k, cols, a=0, dx=1.35, dz=1.32, rows=4): a = math.radians(a); return np.array([[math.cos(a), -math.sin(a), 0, (k % cols - (cols - 1) / 2) * dx], [math.sin(a), math.cos(a), 0, 0], [0, 0, 1, ((rows - 1) / 2 - k // cols) * dz], [0, 0, 0, 1]])
    eyes = lambda e, shut=False: [("Olhos" + e + "Palpebra", (255, 255, 255))] if shut else [("Olhos" + e, (255, 255, 255)), ("Olhos" + e + "Iris", HUE[e])]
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
