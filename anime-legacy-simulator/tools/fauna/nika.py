"""Peças do Gear 5: os gomos da nuvem que fica em volta do Luffy, a ponta enrolada, as mechas do cabelo, a nuvem grande da cena e o raio de desenho animado.
Desenhos originais do jogo, todos claros (o golpe dá a cor). Gomos e ponta: comprimento 2 no eixo Y. Mecha: raiz na origem, altura 1. Nuvem grande: 2 de largura. Raio: 2 de comprimento, a ponta em -Y.

Uso: python nika.py pasta_saida [foto.png]
"""
import sys
from sculpt import *
from rastro import chain

INK = {"base": (255, 255, 255)}
def espiral(o, u, v, r, turns, w0, n=22): # caracol achatado: sai da beirada e fecha no meio
    o, u, v = map(np.array, (o, u, v)); out = []
    for k in np.linspace(0, 1, n):
        a = k * turns * 2 * math.pi; q = r * (1 - .88 * k); c = o + u * q * math.cos(a) + v * q * math.sin(a); out.append((*c, w0 * (1 - .55 * k)))
    return out
def gomo(seed): # um pedaço da nuvem: bolas fundidas, um caracol de cada lado e um biquinho soprado para trás
    g = np.random.default_rng(seed); balls = [((0, -.55, 0), .5), ((0, 0, .03), .58), ((0, .55, 0), .5)]
    for i in range(7):
        a = i * 2.399 + g.uniform(0, 1); y = -.75 + i * .25; balls.append(((.3 * math.cos(a), y, .3 * math.sin(a)), g.uniform(.26, .38)))
    curls = [] # os caracóis ficam deitados na superfície, em quatro lados, para aparecerem de qualquer ângulo
    for i in range(4):
        q = i * math.pi / 2 + .5 * (seed % 3); y = (-.42, .4, .05, -.1)[i]; c, d = math.cos(q), math.sin(q); s = 1 if i % 2 else -1
        curls.append(espiral((.6 * c, y, .6 * d), (0, s, 0), (-d * s, 0, c * s), (.36, .3, .33, .28)[i], 1.6, .1))
    a = g.uniform(0, 6.28); beak = [(.42 * math.cos(a), .2, .42 * math.sin(a), .16), (.62 * math.cos(a), .5, .62 * math.sin(a), .1), (.68 * math.cos(a), .82, .7 * math.sin(a), .045), (.6 * math.cos(a), 1.02, .66 * math.sin(a), .008)]
    def f(p):
        d = None
        for c, r in balls: e = ellipsoid(p, c, (r, r * 1.05, r)); d = e if d is None else smin(d, e, .13)
        for c in curls: d = smin(d, chain(p, c, .01), .015)
        return smin(d, chain(p, beak, .03), .1)
    return sculpt(f, (-1, -1.25, -1), (1, 1.25, 1), .04, 1100)
def ponta(): # o fim da nuvem: afina e enrola num caracol
    pts = [(0, -1, 0, .46), (.02, -.6, 0, .44), (.08, -.2, 0, .37), (.1, .2, 0, .29), (.0, .55, 0, .22)] + [(x, y, z, w) for x, y, z, w in espiral((-.3, .62, 0), (1, 0, 0), (0, 1, 0), .32, 1.35, .17, 18)]
    bumps = [((.3, -.55, .1), .27), ((-.3, -.35, .12), .25), ((.05, -.7, -.32), .26), ((.26, -.05, -.1), .2)]
    def f(p):
        d = chain(p, pts, .06)
        for c, r in bumps: d = smin(d, ellipsoid(p, c, (r, r, r)), .12)
        return d
    return sculpt(f, (-.95, -1.5, -.75), (.75, 1.25, .75), .038, 900)
def mecha(seed): # mecha de cabelo em labareda: raiz larga, curva em S e a ponta virada, com uma ponta menor do lado
    g = np.random.default_rng(seed); s = 1 if seed % 2 else -1
    main = [(s * (.16 * math.sin(u * 3.6) + .1 * u ** 3), .24 * u ** 1.6, u, .24 * (1 - u) ** .8 * min(1, .75 + u) + .006) for u in np.linspace(0, 1, 12)]
    sub = [(-s * (.05 + .2 * u + .1 * u * u), .1 * u, .12 + .5 * u, .14 * (1 - u) ** .85 + .006) for u in np.linspace(0, 1, 9)]
    f = lambda p: smin(chain(p * np.array([1, 1.25, 1]), main, .04), chain(p, sub, .03), .06)
    return sculpt(f, (-.6, -.4, -.3), (.6, .6, 1.1), .026, 420)
def nuvem(): # nuvem grande de desenho: base achatada, montes redondos e caracóis na frente
    g = np.random.default_rng(4); balls = []
    for x, z, r in ((-.72, .02, .24), (-.45, .14, .32), (-.1, .24, .4), (.28, .2, .36), (.6, .08, .28), (.85, 0, .17), (-.92, -.02, .15)): balls += [((x, 0, z), r), ((x + .05, .16, z - .06), r * .8), ((x - .04, -.18, z - .08), r * .78)]
    curls = [espiral((-.1, -.43, .3), (1, 0, 0), (0, -.2, 1), .24, 1.8, .05), espiral((.38, -.42, .16), (-1, 0, 0), (0, -.2, 1), .18, 1.7, .045), espiral((-.52, -.38, .1), (1, 0, 0), (0, -.2, 1), .16, 1.7, .04)]
    def f(p):
        d = None
        for c, r in balls: e = ellipsoid(p, c, (r, r, r)); d = e if d is None else smin(d, e, .05)
        d = smax(d, -p[:, 2] - .12, .12)
        for c in curls: d = smin(d, chain(p, c, .01), .02)
        return d
    return sculpt(f, (-1.2, -.7, -.25), (1.2, .6, .8), .034, 1500)
def raio(thin=1.): # raio de desenho animado, grosso, com a ponta de lança
    line = [(-.05, 1.), (.32, .98), (.12, .42), (.36, .44), (.06, -.18), (.26, -.16), (-.12, -1.), (-.1, -.36), (-.3, -.38), (-.06, .16), (-.28, .14)]
    f = lambda p: smax(poly2(p[:, 0], p[:, 1], [(x, y) for x, y in line]) + (0 if thin == 1 else .055), np.abs(p[:, 2]) - (.1 if thin == 1 else .14), .035)
    return sculpt(f, (-.5, -1.1, -.25), (.5, 1.1, .25), .024, 420)
def pe(): # pé descalço, a sola em -Z e os dedos em -Y; comprimento 2
    g = [((0, .72, .02), (.36, .34, .3)), ((0, .2, .0), (.36, .5, .24)), ((0, -.3, -.04), (.46, .46, .2)), ((0, .62, .5), (.3, .3, .5))]
    toes = [(.33, -.8, .17), (.1, -.88, .125), (-.09, -.86, .115), (-.26, -.79, .105), (-.41, -.69, .095)]
    def f(p):
        d = None
        for c, r in g: e = ellipsoid(p, c, r); d = e if d is None else smin(d, e, .14)
        for x, y, r in toes: d = smin(d, ellipsoid(p, (x, y, -.09), (r, r * 1.35, r)), .035)
        return smax(d, -p[:, 2] - .22, .05)
    return sculpt(f, (-.75, -1.3, -.35), (.75, 1.15, 1.05), .036, 900)
def sandalia(): # sola de palha e a tira em V entre os dedos
    edge = [(.0, 1.08), (.3, 1.0), (.42, .66), (.4, .2), (.55, -.3), (.56, -.72), (.36, -1.08), (0, -1.12), (-.34, -1.02), (-.55, -.7), (-.54, -.3), (-.38, .2), (-.4, .66), (-.28, 1.0)]
    sole = lambda p: smax(poly2(p[:, 0], p[:, 1], edge), np.abs(p[:, 2] + .29) - .085, .03)
    straps = [[(s * .47, .1, -.2, .05), (s * .4, -.12, .14, .055), (s * .2, -.42, .23, .055), (.2, -.66, .12, .05), (.21, -.76, -.2, .045)] for s in (-1, 1)]
    def f(p):
        d = sole(p)
        for q in straps: d = smin(d, chain(p, q, .02), .02)
        return d
    return sculpt(f, (-.75, -1.3, -.5), (.75, 1.25, .4), .032, 700)
def main():
    reset(); soft = lambda p, n, g: .8 + .2 * max(0, .5 + .5 * n[2]); hair = lambda p, n, g: .78 + .22 * min(1, max(0, p[2] * 1.3))
    out = [("Gomo%d" % (i + 1), gomo(s), soft) for i, s in enumerate((3, 6, 11))] + [("Ponta", ponta(), soft)] + [("Mecha%d" % (i + 1), mecha(s), hair) for i, s in enumerate((1, 2))]
    out += [("Nuvem", nuvem(), soft), ("Raio", raio(), soft), ("RaioLuz", raio(.6), soft), ("Pe", pe(), soft), ("Sandalia", sandalia(), soft)]
    export("Nika", [(n, m, INK, t, V(0, 0, 0), None) for n, m, t in out], sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2:
        shots = []
        for i, (n, m, t) in enumerate(out[4:8] + out[9:] + out[9:]):
            M = np.eye(4); M[:3, 3] = (i % 4 * 2.3 - 3.5, 0, 1.2 if i < 4 else -1.4); a = [0, 0, 0, 1.5708, 0, 0, -.9, -.9][i]
            M[:3, :3] = np.array([[1, 0, 0], [0, math.cos(a), -math.sin(a)], [0, math.sin(a), math.cos(a)]]); shots.append((m, {"base": (250, 250, 255)}, t, M))
        photo(shots, sys.argv[2], (0, -20, 1.6), (0, 0, -.1), 60, (1300, 800))
if __name__ == "__main__": main()
