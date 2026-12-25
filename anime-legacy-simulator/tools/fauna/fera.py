"""A fera da tempestade: um qilin (bicho da mitologia chinesa, meio cervo e meio dragão) feito de raio. Desenho original deste jogo: focinho de
cervo com presas, galhada em ziguezague, crina de lâminas para trás e um corpo de gomos cortantes. O golpe dá a cor; aqui só há luz e sombra.
Peças: Cabeca, Mandibula (gira na origem), Galhada, Crina, Gomo (comprimento 2), Rabo e Pata. A frente é -Y.

Uso: python fera.py pasta_saida [foto.png]
"""
import sys
from sculpt import *
from lobby import loft

TAU = 2 * math.pi
INK = {"base": (255, 255, 255), "sombra": (150, 150, 150)}
def smoothstep(x, a, b): t = min(1, max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t)
def many(p, first, parts, k=.05):
    d = first
    for a, b, r0, r1 in parts: d = smin(d, cone(p, a, b, r0, r1), k)
    return d
def both(parts): return [q for a, b, r0, r1 in parts for q in ((a, b, r0, r1), ((-a[0], *a[1:]), (-b[0], *b[1:]), r0, r1))]

def cabeca():
    def f(p):
        d = smin(ellipsoid(p, (0, .28, .08), (.46, .62, .44)), cone(p, (0, .1, .06), (0, -1.02, -.12), .34, .19), .2) # crânio e focinho
        d = smin(d, ellipsoid(p, (0, -1.0, -.05), (.25, .24, .17)), .1) # nariz
        d = many(p, d, both([((.44, .02, .36), (.09, -.6, .19), .13, .085), ((.36, .16, -.02), (.3, -.5, -.12), .2, .1), # sobrancelha e maçã do rosto
            ((.4, .3, .1), (.74, 1.0, .3), .12, .024), ((.36, .34, -.16), (.64, 1.02, -.24), .11, .024), ((.3, .3, .3), (.5, 1.2, .62), .1, .024)]), .07) # orelha e pontas da bochecha
        for x, y, h in ((.17, -.98, .3), (.2, -.76, .2), (.22, -.56, .17), (.24, -.36, .14)): # presas de cima
            for s in (-1, 1): d = smin(d, cone(p, (s * x, y, -.18), (s * x * 1.02, y - .03, -.2 - h), .07, .008), .02)
        d = smin(d, cone(p, (0, -.2, .34), (0, -.86, .2), .09, .05), .06)
        for s in (-1, 1): # olhos fundos e narinas
            d = smax(d, -ellipsoid(p, (s * .33, -.3, .13), (.12, .17, .07)), .03); d = smax(d, -ellipsoid(p, (s * .12, -1.17, .02), (.05, .07, .04)), .02)
        return d
    def tone(p, n, g):
        if abs(abs(p[0]) - .27) < .13 and abs(p[1] + .3) < .17 and abs(p[2] - .13) < .09: return .05 # olho apagado: a luz do olho é outra peça
        return .5 + .5 * smoothstep(n[2] + .5 * abs(n[0]), -.6, .9)
    return sculpt(f, (-.95, -1.5, -.75), (.95, 1.4, .85), .038, 2600), tone
def mandibula(): # gira na origem (fica embaixo da orelha)
    def f(p):
        d = many(p, cone(p, (0, 0, 0), (0, -1.0, -.02), .24, .13), both([((.18, .05, 0), (.17, -.95, .0), .13, .09), ((.2, .1, -.06), (.46, .74, -.32), .11, .012)]), .07)
        for x, y, h in ((.15, -.98, .26), (.18, -.72, .16), (.2, -.5, .13)):
            for s in (-1, 1): d = smin(d, cone(p, (s * x, y, .04), (s * x, y - .03, .1 + h), .06, .008), .02)
        return smin(d, cone(p, (0, -.86, -.1), (0, -.72, -.62), .1, .01), .06) # barbicha
    return sculpt(f, (-.6, -1.3, -.75), (.6, .85, .5), .036, 1000), lambda p, n, g: .5 + .5 * smoothstep(n[2] + .4 * abs(n[0]), -.6, .9)
def zig(f, pts, r0, r1): # haste de cantos retos que afina: raio parado no ar
    k = len(pts) - 1
    return [(pts[i], pts[i + 1], r0 + (r1 - r0) * i / k, r0 + (r1 - r0) * (i + 1) / k) for i in range(k)]
def galhada():
    trunk = zig(None, [(.14, .2, .3), (.34, .5, .78), (.62, .42, 1.12), (.6, .86, 1.62), (.98, .8, 2.02), (.94, 1.22, 2.6)], .14, .034)
    side = zig(None, [(.34, .5, .78), (.3, .1, 1.14), (.46, -.02, 1.52), (.4, -.22, 1.9)], .09, .032) + zig(None, [(.62, .42, 1.12), (1.06, .3, 1.3), (1.2, .44, 1.74)], .085, .032) + zig(None, [(.6, .86, 1.62), (.42, 1.2, 1.86), (.5, 1.42, 2.3)], .08, .032)
    f = lambda p: many(p, np.full(len(p), 9.), both(trunk + side), .02)
    return sculpt(f, (-1.4, -.45, .1), (1.4, 1.7, 2.75), .042, 2200), lambda p, n, g: .55 + .45 * smoothstep(p[2], .4, 1.9)
def crina(): # lâminas para trás em volta do pescoço
    g = np.random.default_rng(5); parts = []
    for ring, (y, n, r, long) in enumerate(((.1, 9, .34, 1.15), (.45, 10, .42, 1.6))):
        for i in range(n):
            a = (i + .5 * ring) / n * TAU; l = long * g.uniform(.75, 1.2); c, s = math.cos(a), math.sin(a); out = r + l * .42; mid = (c * (r + l * .3), y + l * .42, s * (r + l * .3) * .95)
            parts += [((c * r * .6, y - .1, s * r * .6), mid, .15, .085), (mid, (c * out, y + l * 1.15, s * out + .1), .095, .026)]
    f = lambda p: many(p, ellipsoid(p, (0, .35, 0), (.36, .5, .36)), parts, .03)
    return sculpt(f, (-1.5, -.4, -1.5), (1.5, 2.6, 1.6), .055, 2600), lambda p, n, g: .45 + .55 * smoothstep(np.hypot(p[0], p[2]), .3, 1.0)
def gomo(): # um pedaço do corpo: comprimento 2 (de -1 a 1); miolo fino em ziguezague e lâminas grandes para trás, que escondem a emenda
    parts = zig(None, [(0, -1.1, 0), (.12, -.55, .06), (-.1, 0, -.04), (.1, .55, .06), (0, 1.1, 0)], .33, .33)
    for i, y in enumerate((-.8, -.15, .5)):
        k = 1 - .12 * i; parts += [((0, y, .2), (0, y + .4, .68 * k), .2, .13), ((0, y + .4, .68 * k), (0, y + 1.15, 1.12 * k), .13, .026)]
        parts += both([((.2, y, .02), (.6, y + .42, .06), .2, .13), ((.6, y + .42, .06), (1.05 * k, y + 1.1, -.1), .13, .026), ((.16, y + .2, -.2), (.5, y + 1.05, -.62), .15, .026)])
    f = lambda p: many(p, np.full(len(p), 9.), parts, .04)
    return sculpt(f, (-1.25, -1.5, -.95), (1.25, 1.75, 1.3), .055, 1500), lambda p, n, g: .4 + .6 * smoothstep(np.hypot(p[0], p[2]) + .25 * n[2], .28, .9)
def rabo(): # três línguas de raio
    parts = zig(None, [(0, -.6, 0), (0, .2, .12), (.12, .7, .3), (0, 1.5, .5)], .28, .03)
    for s in (-1, 1): parts += zig(None, [(0, .1, .05), (s * .42, .5, .0), (s * .36, .95, .12), (s * .8, 1.5, .05)], .17, .03)
    return sculpt(lambda p: many(p, np.full(len(p), 9.), parts, .05), (-1, -1, -.5), (1, 1.7, .8), .045, 800), lambda p, n, g: .55 + .45 * smoothstep(p[1], -.4, 1.2)
def pata(): # perna dobrada com garras; o ombro fica na origem e as garras apontam para a frente e para baixo
    parts = zig(None, [(0, 0, 0), (.34, .5, -.3), (.4, -.12, -.86)], .3, .13) + [((.34, .5, -.3), (.5, 1.1, -.1), .14, .028)]
    for x, z in ((-.22, -.98), (0, -1.06), (.22, -.98)): parts += [((.4, -.12, -.86), (.4 + x, -.42, z), .12, .09), ((.4 + x, -.42, z), (.4 + x * 1.5, -.82, z - .26), .09, .026)]
    return sculpt(lambda p: many(p, ellipsoid(p, (0, 0, 0), (.32, .36, .34)), parts, .05), (-.5, -1.1, -1.6), (1.1, 1.3, .5), .045, 900), lambda p, n, g: .5 + .5 * smoothstep(n[2] + n[0], -.7, .9)

def main():
    reset(); out = [(n, *f()) for n, f in (("Cabeca", cabeca), ("Mandibula", mandibula), ("Galhada", galhada), ("Crina", crina), ("Gomo", gomo), ("Rabo", rabo), ("Pata", pata))]
    export("Fera", [(n, m, INK, t, V(0, 0, 0), None) for n, m, t in out], sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2:
        m = {n: (a, b) for n, a, b in out}; shots = []; c = {k: tuple(np.array(v) * np.array((120, 196, 255)) / 255) for k, v in INK.items()}
        def put(n, at, turn=(0, 0, 0), s=1.):
            M = np.eye(4); M[:3, :3] = rot(*turn) * s; M[:3, 3] = at; shots.append((m[n][0], c, m[n][1], M))
        for x, yaw in ((-3.4, 0), (3.2, -62)):
            R = rot(0, 0, yaw)
            def at(*q): return tuple(R @ V(*q) + V(x, 0, 0))
            for n in ("Cabeca", "Galhada"): put(n, at(0, 0, 0), (0, 0, yaw))
            put("Crina", at(0, .5, 0), (0, 0, yaw)); put("Mandibula", at(0, .1, -.3), (24, 0, yaw))
        for i, n in enumerate(("Gomo", "Rabo", "Pata")): put(n, (-3.4 + i * 3.2, 0, -3.1), (0, 0, -70))
        photo(shots, sys.argv[2], (0, -17, 1.0), (0, 0, -.5), 50, (1300, 900))
if __name__ == "__main__": main()
