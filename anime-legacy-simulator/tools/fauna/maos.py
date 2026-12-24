"""Mãos com dedos de verdade para o sinal das expansões de domínio (a mão do avatar R15 é um bloco sem dedos).

Uso: python maos.py pasta_saida [foto.png]     Punho na origem, dedos para +Z, palma para -Y, polegar em +X (mão direita).
Cruzados = indicador e médio cruzados. Selo = as duas mãos juntas, indicadores e polegares em pé e o resto entrelaçado.
A malha sai quase branca: no jogo ela recebe a cor da pele do avatar.
"""
import sys
from sculpt import *

R = (.12, .125, .118, .104) # grossura na base: indicador, médio, anelar, mindinho
LEN = ((.4, .27, .22), (.44, .3, .23), (.4, .28, .22), (.31, .21, .19))
BASE = ((.31, 0, .86), (.1, 0, .9), (-.11, 0, .87), (-.3, 0, .8))

def finger(i, curl, lean=0., out=0., base=None):
    """Três ossos. curl = quanto cada junta fecha para a palma; lean = inclina para o lado; out = para trás. Devolve cones e a ponta."""
    at = V(*(base or BASE[i])); pitch, bones = -out, []; r = R[i]
    for k, (l, c) in enumerate(zip(LEN[i], curl)):
        pitch += c; way = rot(0, lean, 0) @ rot(pitch, 0, 0) @ V(0, 0, 1); end = at + way * l; bones.append((at, end, r * (1 - .1 * k), r * (.92 - .1 * k))); at = end
    return bones, way

def field(p, bones, k=.035):
    d = None
    for a, b, ra, rb in bones:
        c = cone(p, a, b, ra, rb); d = c if d is None else smin(d, c, k)
    for a, b, ra, rb in bones[1:]: d = smin(d, np.linalg.norm(p - a, axis=1) - ra * 1.06, .03) # nós dos dedos
    return d

def palm(p):
    x, y, z = p[:, 0], p[:, 1], p[:, 2]; w = np.interp(z, (0, .35, .8, 1), (.2, .3, .3, .24)); arch = .05 * (1 - np.clip(x / .4, -1, 1) ** 2) # costas da mão arqueadas
    q = np.column_stack([np.abs(x) - w, np.abs(y - arch) - .02, np.abs(z - .48) - .33]); d = np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(1), 0) - .15
    d = smin(d, ellipsoid(p, (.25, -.09, .33), (.17, .15, .3), (0, 16, 0)), .12) # monte do polegar
    d = smin(d, ellipsoid(p, (-.26, -.07, .34), (.13, .12, .28)), .12)
    d = smax(d, .32 - np.linalg.norm(p - V(-.02, -.42, .55), axis=1), .1) # concha da palma
    for (kx, _, kz), r in zip(BASE, R): d = smin(d, np.linalg.norm(p - V(kx, .06, kz - .02), axis=1) - r * 1.12, .07) # nós na raiz dos dedos
    return smin(d, cone(p, (0, .01, -.32), (0, .01, .18), .235, .225), .16) # punho

def hand(fingers, thumb):
    """fingers: lista de ossos de cada dedo. Cada dedo gruda na palma, mas não derrete no vizinho."""
    def f(p):
        body = palm(p); d = body
        for b in fingers: d = np.minimum(d, smin(field(p, b), body, .07))
        return np.minimum(d, smin(field(p, thumb), body, .09))
    return f

def nail(m, tip, way, back, r): # unha: mancha oval nas costas da ponta do dedo
    side = np.cross(way, back); side /= np.linalg.norm(side); c = tip - way * r * .15 + back * r * .8
    q = lambda P: np.sqrt(((P - c) @ side / (r * .62)) ** 2 + ((P - c) @ way / (r * .95)) ** 2 + ((P - c) @ back / (r * .75)) ** 2) - 1
    refine(m, q, .035); vals = iter(q(np.array(m.P))); m.cut(lambda p, n: float(next(vals)), "nail")

def crossed():
    idx, w1 = finger(0, (4, 6, 4), -11.5, 6); mid, w2 = finger(1, (13, 4, -9), 14, 0)
    ring, w3 = finger(2, (88, 100, 62), 3); pin, w4 = finger(3, (86, 100, 62), 1)
    th = [(V(.3, -.06, .25), V(.42, -.26, .5), .15, .13), (V(.42, -.26, .5), V(.2, -.42, .66), .13, .115), (V(.2, -.42, .66), V(-.04, -.46, .74), .112, .09)]
    m = sculpt(hand([idx, mid, ring, pin], th), (-.62, -.72, -.62), (.76, .45, 2.05), .028, 3800)
    for b, w, i in ((idx, w1, 0), (mid, w2, 1)): nail(m, b[-1][1], w, rot(0, 0, 0) @ np.cross(np.cross(w, V(0, 1, 0)), w), R[i] * .75)
    t = th[-1]; w = (t[1] - t[0]) / np.linalg.norm(t[1] - t[0]); b = V(0, -1, 0); b = b - w * (b @ w); nail(m, t[1], w, b / np.linalg.norm(b), .1)
    return m

UP, FOLD = (3, 2, 2), (60, 62, 30) # dedo em pé e dedo entrelaçado
SIGNS = { # indicador, médio, anelar, mindinho; distância entre as mãos; polegar em pé?
    "Cobra": ((58, 62, 30), (60, 62, 30), (62, 62, 30), (64, 62, 30), .19, False),
    "Carneiro": (UP, UP, (62, 62, 30), (64, 62, 30), .19, True),
    "Palmas": (UP, UP, UP, UP, .17, False),
    "Cavalo": ((24, 8, 4), (64, 62, 30), (66, 62, 30), (68, 62, 30), .36, True),
    "Passaro": ((56, 62, 30), (18, 6, 2), (18, 6, 2), (4, 2, 2), .27, True),
}
def seal(a=UP, b=(58, 62, 30), c=(62, 62, 30), e=(64, 62, 30), GAP=.19, stand=True):
    """Mão direita com a palma para +X... a esquerda é o espelho dela em X, encaixada palma com palma."""
    idx, w1 = finger(0, a, 0, 2 if a == UP else 0); mid, _ = finger(1, b, 0); ring, _ = finger(2, c, 0); pin, _ = finger(3, e, 0)
    th = [(V(.32, -.02, .22), V(.46, -.13, .5), .15, .125), (V(.46, -.13, .5), V(.47, -.16, .82), .125, .11), (V(.47, -.16, .82), V(.46, -.16, 1.06), .108, .09)]
    if not stand: th = [(V(.32, -.02, .22), V(.46, -.13, .5), .15, .125), (V(.46, -.13, .5), V(.4, -.24, .8), .125, .11), (V(.4, -.24, .8), V(.26, -.27, 1.0), .108, .09)]
    one = hand([idx, mid, ring, pin], th)
    turn = rot(0, 0, 90) # a palma, que olhava para -Y, passa a olhar para +X
    right = lambda p: one((p + V(GAP, 0, 0)) @ turn) # p em mundo -> mão
    def f(p):
        q = p * V(-1, 1, 1); q = q + V(0, 0, 0); return np.minimum(right(p), right(q - V(0, .1, 0))) # a esquerda um dedo para o lado: os dedos se alternam
    m = sculpt(f, (-1., -.8, -.62), (1., .8, 1.95), .032, 6800)
    for s in (1, -1):
        if a != UP: break
        tip = turn @ idx[-1][1] - V(GAP, 0, 0); back = V(-1, 0, 0); w = V(0, 0, 1)
        if s < 0: tip = tip * V(-1, 1, 1) + V(0, .1, 0); back = V(1, 0, 0)
        nail(m, tip, w, back, R[0] * .75)
    return m

SKIN = {"base": (246, 244, 242), "nail": (255, 236, 232)}
def shade(p, n, g): return 1.02 if g == "nail" else .93 + .07 * max(0, n[2] * .4 + .6)

if __name__ == "__main__":
    reset(); items = [("Cruzados", crossed(), SKIN, shade), ("Selo", seal(), SKIN, shade)] + [(name, seal(*how), SKIN, shade) for name, how in SIGNS.items()]
    export("Maos", items, sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2:
        TAN = {"base": (232, 178, 142), "nail": (250, 206, 186)}; put = []
        for i, (_, m, c, sh) in enumerate(items[1:]):
            for k, a in enumerate((0, 70)): M = np.eye(4); M[:3, :3] = rot(0, 0, a); M[:3, 3] = (i * 2.3 - 5.8, 0, 1.4 - k * 2.9); put.append((m, TAN, sh, M))
        photo(put, sys.argv[2], (0, -19, 1.2), (0, 0, .6), 40, (1500, 720))
