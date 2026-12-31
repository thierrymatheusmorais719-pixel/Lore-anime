"""Peças dos golpes do Shinra e o Getsuga azul do Ichigo: línguas de fogo (e o miolo claro de cada uma), o cometa de fogo com caudas, a onda gigante com a crista de espuma e o rasgo no ar.
Desenhos originais do jogo. Claras: o golpe dá a cor. Fogo e onda ficam em pé com a base na origem (altura 1); o cometa tem comprimento 2, com a ponta na frente (-Y).

Uso: python rastro.py pasta_saida [foto.png]
"""
import sys
from sculpt import *

TAU = 2 * math.pi
INK = {"base": (255, 255, 255)}
def chain(p, pts, k=.03): # cones encadeados: pts = (x, y, z, raio)
    d = None
    for a, b in zip(pts, pts[1:]): c = cone(p, a[:3], b[:3], a[3], b[3]); d = c if d is None else smin(d, c, k)
    return d
def lingua(seed, thin=1., tall=1.): # chama em gota: gorda embaixo, a ponta comprida em S, e línguas menores coladas nela que se abrem no alto
    g = np.random.default_rng(seed); ph = g.uniform(0, TAU)
    def tongue(x0, y0, a, high, fat, lean, amp, ph):
        c, s = math.cos(a), math.sin(a); out = []
        for u in np.linspace(0, 1, 13):
            o = lean * u ** 1.7 + amp * math.sin(u * 5.2 + ph) * u ** .7; out.append((x0 + c * o, y0 + s * o, (.03 + u * high) * tall, thin * fat * (min(1, .45 + u / .2) * (1 - u) ** 1.15) + .003))
        return out
    parts = [tongue(0, 0, ph, .95, .2, .05, .085, ph)]
    for i in range(4 if thin == 1 else 1):
        a = ph + .7 + i * TAU / 4 + g.uniform(-.3, .3); parts.append(tongue(.1 * thin * math.cos(a), .1 * thin * math.sin(a), a, g.uniform(.42, .74), g.uniform(.1, .135), g.uniform(.12, .24), .04, g.uniform(0, TAU)))
    def f(p):
        d = None
        for q in parts: e = chain(p, q, .02); d = e if d is None else smin(d, e, .035)
        return d
    return sculpt(f, (-.55, -.55, -.12), (.55, .55, 1.08), .02, 1000 if thin == 1 else 380)
def cometa(thin=1.): # cabeça lisa e caudas em espiral, bem separadas atrás
    tails = []
    for i in range(8):
        a0 = i * TAU / 8; far = .6 + .4 * ((i * 3) % 8) / 7; R = lambda r: .13 + .2 * math.sin(math.pi * min(1, r * 1.15) ** .8) * (.8 + .4 * (i % 2)) - .05 * r
        tails.append([(R(r) * math.cos(a0 + r * 2.1), -.55 + 1.6 * far * r, R(r) * math.sin(a0 + r * 2.1), .12 * min(1, .5 + r * 3) * (1 - r) ** .9 + .004) for r in np.linspace(0, 1, 13)])
    core = [(0, -1., 0, .012), (0, -.84, 0, .12 * thin), (0, -.58, 0, .24 * thin), (0, -.2, 0, .19 * thin), (0, .4, 0, .08 * thin), (0, 1., 0, .008)]
    def f(p):
        d = chain(p, core, .1)
        if thin == 1:
            for q in tails: d = smin(d, chain(p, q, .02), .04)
        return d
    return sculpt(f, (-.62, -1.05, -.62), (.62, 1.12, .62), .026, 2000 if thin == 1 else 380)
# a onda: perfil de lado (y, z, raio), com a crista dobrando para a frente
PROFILE = [(.62, -.05, .34), (.42, .28, .27), (.24, .58, .2), (.02, .82, .145), (-.26, .93, .11), (-.5, .86, .085), (-.62, .7, .055), (-.6, .58, .02)]
lift = lambda x: 1 - .3 * np.abs(x) ** 2.2 + .035 * np.sin(x * 9 + 1) + .02 * np.sin(x * 21)
def onda():
    def f(p):
        q = p.copy(); q[:, 2] = p[:, 2] / lift(p[:, 0]); q[:, 1] = p[:, 1] - .3 * p[:, 0] ** 2 + .03 * np.sin(p[:, 0] * 7); x = q[:, 0].copy(); q[:, 0] = 0
        ribs = .012 * np.sin(x * 26 + p[:, 2] * 5) + .008 * np.sin(x * 47) # os veios da água subindo
        return smax(chain(q, [(0, *a) for a in PROFILE], .05) + ribs, np.abs(x) - 1, .12)
    return sculpt(f, (-1.05, -.8, -.08), (1.05, 1.5, 1.12), .034, 3200)
def espuma(): # garras de espuma penduradas na crista, bolas e pingos soltos na frente
    g = np.random.default_rng(7); arms, balls = [], []
    for i in range(21):
        x = -.95 + i * .095 + g.uniform(-.02, .02); h = float(lift(np.array(x))); b = .3 * x * x; L = g.uniform(.7, 1.25); s = g.uniform(-.07, .07)
        arms.append([(x, b - .3, .97 * h, .075), (x + s * .5, b - .55 - .04 * L, .93 * h, .066), (x + s, b - .7 - .07 * L, .8 * h, .042), (x + s * 1.4, b - .7 - .02 * L, (.8 - .13 * L) * h, .008)])
        for _ in range(2): balls.append((x + g.uniform(-.05, .05), b - g.uniform(.3, .62), g.uniform(.9, 1.03) * h, g.uniform(.04, .075)))
        for y, z, r in ((-.12, .95, .085), (.1, .84, .07), (.24, .7, .05)): balls.append((x + g.uniform(-.04, .04), b + y + g.uniform(-.03, .03), z * h * g.uniform(.98, 1.03), r * g.uniform(.6, 1.15))) # a espuma também escorre pelas costas
        if i % 2: balls.append((x + g.uniform(-.1, .1), b - g.uniform(.78, .98), g.uniform(.5, 1.05) * h, g.uniform(.016, .034)))
    def f(p):
        d = np.full(len(p), 9.)
        for q in arms: d = smin(d, chain(p, q), .035)
        for x, y, z, r in balls: d = smin(d, ellipsoid(p, (x, y, z), (r, r, r)), .02)
        return d
    return sculpt(f, (-1.1, -1.05, .3), (1.1, .15, 1.15), .024, 3600)
def flor(core=False): # flor aberta de cinco pétalas, com o miolo à parte; raio 1, olhando para cima
    if core:
        f = lambda p: smax(ellipsoid(p, (0, 0, .2), (.26, .26, .17)) - .03 * np.sin(p[:, 0] * 34) * np.sin(p[:, 1] * 34), -p[:, 2] - .1, .05)
        return sculpt(f, (-.4, -.4, -.15), (.4, .4, .5), .03, 260)
    def f(p):
        r = np.hypot(p[:, 0], p[:, 1]); a = np.arctan2(p[:, 1], p[:, 0]); w = np.abs((a * 5 / TAU) % 1 - .5) * 2 # 0 no meio da pétala, 1 na divisa
        edge = (1 - .62 * w ** 2.6) * (1 - .1 * np.exp(-(w / .12) ** 2)) # contorno redondo, com o biquinho partido na ponta
        high = .1 + .34 * r ** 1.7 - .1 * w ** 2 * r - .2 * np.clip(r - .8, 0, 1) # taça que se abre
        return smax((r - edge) * .7, (np.abs(p[:, 2] - high) - .045 * (1.15 - .6 * r)) * .7, .03)
    return sculpt(f, (-1.1, -1.1, -.15), (1.1, 1.1, .7), .034, 1300)
def getsuga(thin=1.): # lua crescente em pé (altura 2), a barriga para a frente (-Y), com línguas de energia rasgadas para trás
    g = np.random.default_rng(11); licks = []
    if thin == 1:
        for i in range(13):
            a = -1.32 + i * 2.64 / 12; z = .97 * math.sin(a); y = .3 + .52 - 1.02 * math.sqrt(max(0, 1 - (z / 1.02) ** 2)) - .06 # nasce na beirada de dentro
            L = g.uniform(.45, .95) * (1.05 - .3 * abs(a)); w = .1 * (1.1 - .45 * abs(a)); s = g.uniform(-1, 1)
            licks.append([(.03 * s * r, y + L * r, z * (1 + .12 * r) + .09 * s * math.sin(r * 4.4), w * (1 - r) ** .8 + .004) for r in np.linspace(0, 1, 8)])
    def f(p):
        y, z = p[:, 1], p[:, 2]; out = np.hypot(y - .3, z) - 1.; inn = np.hypot(y - .3 - .5 * thin - .02, z) - (1.02 if thin == 1 else 1.0) # barriga: a sobra entre dois círculos
        flat = smax(out, -inn, .015); deep = np.clip(-out, 0, 1)
        d = smax(flat * .8, np.abs(p[:, 0]) - (.02 + .2 * np.sqrt(np.clip(deep, 0, .3))) * thin, .03)
        for q in licks: d = smin(d, chain(p, q, .02), .04)
        return d
    return sculpt(f, (-.35, -.8, -1.1), (.35, 1.75, 1.15), .026, 2400 if thin == 1 else 500)
def fenda(): # o rasgo no ar: comprido em X (de -1 a 1), alto em Z, com as beiradas em lascas
    g = np.random.default_rng(5); xs = np.linspace(-1, 1, 23); h = lambda x: (1 - abs(x) ** 1.5) * (1 + (.22 if g.random() < .5 else -.18) * g.random())
    pts = [(x, h(x) if 0 < i < 22 else 0.) for i, x in enumerate(xs)] + [(x, -h(x)) for x in xs[-2:0:-1]]
    f = lambda p: smax(poly2(p[:, 0], p[:, 2], pts), np.abs(p[:, 1]) - .5 * np.clip(1 - np.abs(p[:, 0]), .04, 1), .03)
    return sculpt(f, (-1.05, -.6, -1.25), (1.05, .6, 1.25), .035, 700)
up = lambda p, n, g: .82 + .18 * max(0, n[2])
def main():
    reset(); tone = lambda p, n, g: .74 + .26 * min(1, max(0, p[2])) # a onda clareia para o alto
    out = [("Fogo%d" % (i + 1), lingua(s), up) for i, s in enumerate((3, 8, 14))] + [("FogoLuz%d" % (i + 1), lingua(s, .5, .72), up) for i, s in enumerate((3, 8, 14))]
    out += [("Cometa", cometa(), up), ("CometaLuz", cometa(.62), up), ("Mare", onda(), tone), ("MareEspuma", espuma(), up), ("Flor", flor(), lambda p, n, g: .7 + .3 * min(1, math.hypot(p[0], p[1]) / .7)), ("FlorMiolo", flor(True), up), ("Getsuga", getsuga(), up), ("GetsugaLuz", getsuga(.55), up), ("Fenda", fenda(), lambda p, n, g: 1.)]
    export("Rastro", [(n, m, INK, t, V(0, 0, 0), None) for n, m, t in out], sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2:
        shots = []
        for i, ((n, m, t), c) in enumerate(zip(out[:8] + [o for o in out if o[0].startswith('Getsuga')], [(255, 98, 20)] * 3 + [(255, 224, 120)] * 3 + [(255, 98, 20), (255, 224, 120), (28, 120, 255), (222, 250, 255)])):
            M = np.eye(4); M[:3, 3] = (i * 1.2 - 4, 0, .4) if i < 6 else (-3 if i == 6 else -1.6, 0, -1.2) if i < 8 else (1.6, 0, -1.8); s = 1.3 if i < 6 else 1; a = -.9 if i in (6, 7) else -.35 if i > 7 else 0
            M[:3, :3] = np.array([[math.cos(a), -math.sin(a), 0], [math.sin(a), math.cos(a), 0], [0, 0, 1]]) * s; shots.append((m, {"base": c}, t, M))
        photo(shots, sys.argv[2], (0, -20, 1.6), (0, 0, -.2), 48, (1300, 800))
if __name__ == "__main__": main()
