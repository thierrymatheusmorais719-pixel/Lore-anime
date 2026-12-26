"""O Kirin: um qilin (bicho da mitologia chinesa, meio cervo e meio dragão) feito de raio. Desenho original deste jogo.
O corpo é um feixe de fios de raio trançados em volta de um miolo azul-escuro; cabeça de ossos de luz, com veias brancas, galhada e crina de raios.
Peças: Cabeca, Mandibula (gira na origem), Galhada, Crina, Gomo e GomoB (comprimento 0,8), Rabo e Pata. A frente é -Y. A cor já vai pintada na malha.
Os seis fios do Gomo entram e saem no mesmo desenho: girar um gomo de 60 em 60 graus troca o caminho dos fios sem partir a emenda.

Uso: python fera.py pasta_saida [foto.png]
"""
import sys
from sculpt import *

TAU = 2 * math.pi
INK = {"base": (255, 255, 255)}
RAMP = ((0, .2, .45, .68, .86, 1), np.array(((4, 8, 40), (6, 24, 112), (10, 62, 205), (34, 122, 250), (120, 200, 255), (246, 252, 255)), float))
def many(p, first, parts, k=.05):
    d = first
    for a, b, r0, r1 in parts: d = smin(d, cone(p, a, b, r0, r1), k)
    return d
def nothing(p): return np.full(len(p), 9.)
def mirror(parts): return [q for a, b, r0, r1 in parts for q in ((a, b, r0, r1), ((-a[0], *a[1:]), (-b[0], *b[1:]), r0, r1))]
def fold(p): return np.column_stack([np.abs(p[:, 0]), p[:, 1:]])
def bolt(pts, r0, r1): # raio parado no ar: cantos retos, afinando
    k = len(pts) - 1
    return [(pts[i], pts[i + 1], r0 + (r1 - r0) * i / k, r0 + (r1 - r0) * (i + 1) / k) for i in range(k)]
def crooked(g, a, b, n, off, r0, r1, fork=0): # raio de a até b com quinas sorteadas e, se pedido, uma ponta que se solta
    a, b = V(*a), V(*b); P = [a + (b - a) * (i / n) + (g.uniform(-1, 1, 3) * off * (0 if i in (0, n) else 1)) for i in range(n + 1)]; out = bolt(P, r0, r1)
    for _ in range(fork):
        i = int(g.integers(1, n)); u = (P[i + 1] - P[i - 1]) + g.uniform(-1, 1, 3) * off * 3; w = r0 + (r1 - r0) * i / n; out += bolt([P[i], P[i] + u * .45 + g.uniform(-1, 1, 3) * off * .5, P[i] + u * .9], w * .7, .02)
    return out
def light(m, f, near, veins=0., boost=0., extra=None):
    """Pinta como raio: fundo das dobras escuro, quinas e pontas brancas, veias finas. `near` = tamanho das dobras."""
    P, N = np.array(m.P), np.array(m.N); open_ = np.clip(f(P + N * near) / near, 0, 1); inside = np.clip(-f(P - N * near) / near, 0, 1) # fora livre = quina; dentro raso = ponta fina
    k = .04 + .3 * open_ ** 3 + .46 * (1 - inside) ** 1.5 + boost
    if veins:
        n = np.array([noise(p, 3.4) for p in P]) + .35 * np.array([noise(p + 7, 8) for p in P]); k += veins * np.exp(-(n / .1) ** 2)
    if extra is not None: k = extra(P, k)
    k = np.clip(k, 0, 1); m.tint = {tuple(np.round(p, 4)): np.array([np.interp(x, RAMP[0], RAMP[1][:, j]) for j in range(3)]) / 255 for p, x in zip(P, k)}
    return m

def cabeca():
    def eye(q): return ellipsoid(q, (.33, -.36, .2), (.13, .21, .075), (0, 24, 0))
    def f(p):
        q = fold(p); d = smin(ellipsoid(q, (0, .3, .06), (.44, .66, .4)), cone(q, (0, -.1, .04), (0, -1.32, -.16), .33, .15), .16) # crânio e focinho comprido
        d = smin(d, ellipsoid(q, (.1, -1.36, -.1), (.13, .2, .13)), .08)
        d = np.maximum(d, (q @ V(.8, -.12, .58)) - .43) # quinas do focinho, talhadas
        d = many(q, d, [((.07, -1.3, .02), (.13, -.62, .24), .06, .1), ((.13, -.62, .24), (.46, .12, .5), .1, .13), ((.46, .12, .5), (.74, .92, .98), .12, .02), # crista do focinho que vira sobrancelha e chifre
            ((.2, -1.1, -.18), (.4, -.4, -.12), .06, .13), ((.4, -.4, -.12), (.56, .3, -.1), .13, .12), ((.56, .3, -.1), (.98, 1.3, -.02), .12, .02), # maçã do rosto que vira lâmina
            ((.48, .2, .2), (.96, 1.05, .46), .11, .02), ((.42, .3, -.26), (.72, 1.2, -.5), .1, .02), ((0, -.1, .4), (0, .6, .7), .07, .05), ((0, .6, .7), (0, 1.4, 1.0), .05, .02)], .045)
        for x, y, h, r in ((.13, -1.36, .5, .075), (.19, -1.08, .26, .055), (.24, -.86, .22, .05), (.28, -.64, .18, .045), (.31, -.44, .14, .04)): d = smin(d, cone(q, (x, y, -.16), (x * 1.04, y + .06, -.2 - h), r, .006), .02)
        d = smax(d, -eye(q), .02); d = smax(d, -ellipsoid(q, (.13, -1.52, -.02), (.05, .09, .045)), .02)
        return d
    m = sculpt(f, (-1.1, -1.75, -.85), (1.1, 1.6, 1.15), .034, 5200)
    def extra(P, k):
        q = fold(P); k = np.where(eye(q) < .03, 0, k); return np.where((q[:, 2] < -.24) & (q[:, 1] < -.38), 1, k) # órbita escura, presas brancas
    return light(m, f, .14, .55, 0, extra)
def mandibula(): # gira na origem (embaixo da orelha)
    def f(p):
        q = fold(p); d = many(q, cone(q, (0, -.35, -.1), (0, -1.12, -.08), .13, .1), [((.36, .05, 0), (.25, -.6, -.08), .14, .1), ((.25, -.6, -.08), (.09, -1.2, -.02), .1, .08), ((.36, .05, 0), (.72, .95, -.3), .12, .02), ((.27, -.5, -.12), (.42, .3, -.5), .07, .02)], .05)
        for x, y, h in ((.11, -1.18, .36), (.17, -.92, .2), (.22, -.7, .16), (.26, -.5, .12)): d = smin(d, cone(q, (x, y, .02), (x, y + .03, .06 + h), .05, .006), .02)
        return many(q, d, bolt([(0, -1.1, -.12), (.05, -.98, -.42), (-.04, -.9, -.56), (.02, -.66, -.95)], .08, .02), .05)
    m = sculpt(f, (-.85, -1.45, -1.05), (.85, 1.1, .6), .034, 2000); return light(m, f, .12, .5, 0, lambda P, k: np.where((P[:, 2] > .09) & (P[:, 1] < -.4), 1, k))
def galhada():
    trunk = bolt([(.16, .16, .32), (.3, .5, .72), (.58, .4, 1.06), (.56, .9, 1.5), (.94, .84, 1.86), (.9, 1.34, 2.36), (1.2, 1.4, 2.95)], .12, .02)
    side = bolt([(.3, .5, .72), (.24, .1, 1.1), (.44, -.04, 1.44), (.36, -.3, 1.95)], .075, .02) + bolt([(.58, .4, 1.06), (1.04, .3, 1.24), (1.16, .5, 1.62), (1.52, .42, 1.9)], .07, .02) + bolt([(.56, .9, 1.5), (.36, 1.22, 1.74), (.5, 1.5, 2.2)], .065, .02) + bolt([(.94, .84, 1.86), (1.3, .7, 2.1), (1.34, .92, 2.5)], .055, .02)
    f = lambda p: many(p, nothing(p), mirror(trunk + side), .015)
    return light(sculpt(f, (-1.7, -.5, .1), (1.7, 1.75, 3.1), .04, 2600), f, .1, 0, .1, lambda P, k: k + .35 * np.clip(P[:, 2] / 2 - .3, 0, 1))
def crina(): # labaredas de raio que correm para trás em volta do pescoço
    g = np.random.default_rng(11); parts = []
    for ring, (y, n, r, long) in enumerate(((-.05, 9, .4, 1.5), (.3, 11, .42, 2.3))):
        for i in range(n):
            a = (i + .5 * ring + g.uniform(-.2, .2)) / n * TAU; l = long * g.uniform(.7, 1.2); c, s = math.cos(a), math.sin(a); parts += crooked(g, (c * r * .7, y - .1, s * r * .7), (c * (r + l * .34), y + l, s * (r + l * .34) + .12 * l), 5, .11, .085, .018, 1)
    f = lambda p: many(p, ellipsoid(p, (0, .25, 0), (.38, .5, .38)), parts, .02)
    return light(sculpt(f, (-1.7, -.5, -1.7), (1.7, 3.2, 1.9), .055, 5200), f, .13)
def gomo(seed): # comprimento 0,8 (de -0,4 a 0,4): seis fios que andam uma casa (60 graus) em volta do miolo, e faíscas que se soltam
    g = np.random.default_rng(seed); parts = []
    for i in range(6):
        P = []
        for y, h, wob in ((-.47, -.09, 0), (-.4, 0, 0), (-.22, .28, 1), (-.02, .45, 1), (.18, .75, 1), (.4, 1, 0), (.47, 1.09, 0)):
            a = (i + h + wob * g.uniform(-.42, .42)) / 6 * TAU; r = .36 + wob * g.uniform(-.07, .1); P.append((math.cos(a) * r, y, math.sin(a) * r))
        parts += bolt(P, .05, .05)
        if i % 2 == seed % 2: # a faísca nasce na quina e corre para trás
            j = V(*P[3]); o = j / np.hypot(j[0], j[2]); o[1] = 0; parts += crooked(g, j, j + o * g.uniform(.2, .5) + V(0, g.uniform(.4, .85), 0), 4, .08, .042, .016, 1)
    for i in range(6): a, b = g.uniform(0, TAU), g.uniform(0, TAU); parts += bolt([(math.cos(a) * .36, g.uniform(-.3, 0), math.sin(a) * .36), (math.cos(a + .5) * .4, .08, math.sin(a + .5) * .4), (math.cos(a + 1) * .36, g.uniform(.1, .3), math.sin(a + 1) * .36)], .024, .024)
    f = lambda p: many(p, cone(p, (0, -.46, 0), (0, .46, 0), .25, .25), parts, .02)
    return light(sculpt(f, (-1, -.78, -1), (1, 1.25, 1), .03, 3000), f, .1, 0, .2, lambda P, k: np.where(np.hypot(P[:, 0], P[:, 2]) < .29, .1, k))
def rabo(): # a trança se abre em cinco raios
    g = np.random.default_rng(4); parts = []
    for i in range(6): a = i / 6 * TAU; parts += bolt([(math.cos(a) * .36, -.4, math.sin(a) * .36), (math.cos(a + .5) * .26, -.05, math.sin(a + .5) * .26), (math.cos(a + 1) * .1, .35, math.sin(a + 1) * .1)], .05, .05)
    for x, z, l in ((0, .3, 2.7), (.6, .05, 2.1), (-.6, .1, 2.2), (.3, -.45, 1.7), (-.32, .7, 1.8)): parts += crooked(g, (0, .2, 0), (x * 1.3, l, z * 1.3), 6, .13, .1, .018, 2)
    f = lambda p: many(p, cone(p, (0, -.4, 0), (0, .3, 0), .2, .08), parts, .025); return light(sculpt(f, (-1.6, -.7, -1.3), (1.6, 3.1, 1.6), .05, 3000), f, .11)
def pata(): # perna dobrada: ossos de luz com fios em volta e garras; o ombro fica na origem, as garras para a frente e para baixo
    g = np.random.default_rng(9); A, B, C = (0, 0, 0), (.36, .52, -.34), (.42, -.14, -.92); parts = [(A, B, .24, .13), (B, C, .13, .1)]
    for a, b, r in ((A, B, .22), (B, C, .14)):
        for i in range(3): o = V(math.cos(i * 2.1) * r, 0, math.sin(i * 2.1) * r); o2 = V(math.cos(i * 2.1 + 1.6) * r, 0, math.sin(i * 2.1 + 1.6) * r) * .8; parts += crooked(g, V(*a) + o, V(*b) + o2, 4, .06, .055, .045)
    parts += crooked(g, B, (.6, 1.5, .1), 4, .1, .09, .018, 1) + crooked(g, B, (.42, 1.15, -.5), 3, .08, .06, .018)
    for x, z in ((-.24, -1.04), (0, -1.14), (.24, -1.04)): parts += [(C, (.42 + x, -.48, z), .1, .075), ((.42 + x, -.48, z), (.42 + x * 1.5, -.72, z - .06), .075, .06), ((.42 + x * 1.5, -.72, z - .06), (.42 + x * 1.7, -1.0, z - .42), .06, .006)]
    parts += [(C, (.42, .2, -1.3), .07, .006)]
    f = lambda p: many(p, ellipsoid(p, (0, .05, -.05), (.2, .3, .26)), parts, .03); return light(sculpt(f, (-.55, -1.2, -1.75), (1.2, 1.7, .6), .04, 2400), f, .11, .3, 0, lambda P, k: np.where(P[:, 1] < -.7, 1, k))

def main():
    out = []
    for n, f in (("Cabeca", cabeca), ("Mandibula", mandibula), ("Galhada", galhada), ("Crina", crina), ("Gomo", lambda: gomo(1)), ("GomoB", lambda: gomo(2)), ("Rabo", rabo), ("Pata", pata)): reset(); out.append((n, f()))
    tone = lambda m: (lambda p, n, g: m.tint[tuple(np.round(p, 4))])
    export("Fera", [(n, m, INK, tone(m), V(0, 0, 0), None) for n, m in out], sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2:
        reset(); m = dict(out); shots = []
        def put(n, at, turn=(0, 0, 0), s=1.): M = np.eye(4); M[:3, :3] = rot(*turn) * s; M[:3, 3] = at; shots.append((m[n], INK, tone(m[n]), M))
        for x, yaw in ((-3.6, 14), (2.4, -72)):
            R = rot(0, 0, yaw); at = lambda *q: tuple(R @ V(*q) + V(x, 0, 0))
            for n in ("Cabeca", "Galhada"): put(n, at(0, 0, 0), (0, 0, yaw))
            put("Crina", at(0, .5, 0), (0, 0, yaw)); put("Mandibula", at(0, .1, -.3), (28, 0, yaw))
        for i in range(5): put(("Gomo", "GomoB")[i % 2], (-6.2 + i * 1.6, 0, -3), (0, 0, -90), 2)
        put("Rabo", (1.9, 0, -3), (0, 0, -90), 1.4); put("Pata", (6.6, 0, -2.4), (0, 0, -60), 1.5)
        photo(shots, sys.argv[2], (0, -21, .6), (0, 0, -.4), 50, (1500, 900))
if __name__ == "__main__": main()
