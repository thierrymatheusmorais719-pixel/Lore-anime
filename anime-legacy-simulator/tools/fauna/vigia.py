"""Vigia da Tempestade: o guardião de ossos do ArcoVoltaico de armadura completa. Desenho original deste jogo: guerreiro de couraça de
lâminas, elmo de gomos com chifres em forma de raio, máscara cerrada, juba de energia, piloto aceso no vão do peito, quatro asas, duas espadas e escudo.

Uso: python vigia.py pasta_saida [foto.png]
Em pé, frente = -Y, pés no chão, 9,9 unidades até o alto do crânio (o jogo aumenta). Esculpe só o lado esquerdo (x > 0); o direito é espelho.
"""
import sys, pickle
from multiprocessing import Pool
from sculpt import *
from colosso import box, chain, curve, side, mirror

TAU = 2 * math.pi
DEEP, BODY, LILAC, PALE = V(66, 40, 142), V(134, 100, 232), V(200, 172, 255), V(242, 232, 255)
unit = lambda v: np.array(v, float) / max(1e-9, np.linalg.norm(v))
key = lambda p: tuple(np.round(p, 4))
def ramp(k): # 0 = fundo escuro, 1 = borda acesa
    k = np.clip(k, 0, 1)[:, None]; return np.where(k < .45, DEEP + (BODY - DEEP) * k / .45, np.where(k < .8, BODY + (LILAC - BODY) * (k - .45) / .35, LILAC + (PALE - LILAC) * (k - .8) / .2))
def spectral(f, m, low, high): # dobras escuras, quinas claras e mais luz no alto: energia presa numa armadura
    P, N = np.array(m.P), np.array(m.N); e = .09; hollow = np.clip(f(P + N * e) / e, -.2, 1); edge = np.clip((e + f(P - N * e)) / e, 0, 1.4)
    k = .02 + .36 * hollow + .62 * np.clip(edge, 0, 1) ** .8 + .1 * (P[:, 2] - low) / (high - low) + .06 * N[:, 2]; return ramp(k)

# ---------------------------------------------------------------- penas e placas (malha direta, fio limpo)
def plume(root, way, face, long, wide, bow=0., thick=.05, shape=(.5, .92, 1, .86, .52), ridge=.6, tone=0., rows=9, barbs=True):
    """Pena: nasce em root, vai na direção way, com o lado de fora virado para face. bow = quanto a ponta cai para face."""
    t = np.linspace(0, 1, rows); way = unit(way); face = np.array(face, float); face = unit(face - way * (face @ way)); across = np.cross(way, face)
    w = np.interp(t, np.linspace(0, .86, len(shape)), shape); w = np.where(t > .86, shape[-1] * np.sqrt(np.clip((1 - t) / .14, 0, 1)), w) * wide / 2; w[-1] = .004
    mid = np.array(root, float) + np.outer(t * long, way) + np.outer(bow * t * t * long, face); U = np.array([-1, -.55, 0, .55, 1]); m = Mesh(); C = []
    for s in (1, -1):
        h = np.array([.12, .62, 1, .62, .12]) * thick * s; G = mid[:, None] + across * (U[None, :] * w[:, None])[..., None] + face * (h[None, :] * (1 - .6 * t[:, None]) + (ridge * thick * (np.abs(U) < .1)) * (s > 0))[..., None]
        N = np.cross(np.gradient(G, axis=0), np.gradient(G, axis=1)); N /= np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-9); N *= np.sign((N * face * s).sum(2, keepdims=True) + 1e-9); T = []
        for i in range(rows - 1):
            for j in range(4):
                a, b, c, d = i * 5 + j, i * 5 + j + 1, i * 5 + j + 6, i * 5 + j + 5; Q = G.reshape(-1, 3); n = N.reshape(-1, 3)[a]
                T += [q if np.cross(Q[q[1]] - Q[q[0]], Q[q[2]] - Q[q[0]]) @ n > 0 else (q[0], q[2], q[1]) for q in ((a, b, c), (a, c, d))]
        m.add(G.reshape(-1, 3), N.reshape(-1, 3), T, "base")
        k = np.array([.92, .3, .74, .36, .92])[None] * np.ones((rows, 1)) + (t[:, None] - .6) * .34 + tone
        if barbs: k += np.where(np.arange(rows) % 2 == 0, .05, -.05)[:, None] * (np.abs(U) > .3) * (np.abs(U) < .9)
        C.append(ramp((k - (.12 if s < 0 else 0)).ravel()))
    return m, np.concatenate(C)
def join(*parts):
    m = Mesh(); C = []
    for a, c in parts: m.merge(a); C.append(c)
    return m, np.concatenate(C)
def flip(part): a, c = part; return mirror(a), c # as cores seguem a ordem dos pontos
def solid(f, lo, hi, step, target): m = sculpt(f, lo, hi, step, target); return m, spectral(f, m, lo[2], hi[2])
def scales(u, v, w, h): # penas em losango: a ponta de baixo de cada uma fica alta
    a, b = np.mod(u / w + v / h, 1), np.mod(v / h - u / w, 1); return 1 - (a + b) / 2

# ---------------------------------------------------------------- corpo
def skin(f, ang, z, c=(0, 0)): # ponto da pele na direção ang (0 = frente) e na altura z
    d = V(math.sin(ang), -math.cos(ang), 0); o = V(c[0], c[1], z); lo, hi = 0., 2.6
    for _ in range(26): mid = (lo + hi) / 2; lo, hi = (mid, hi) if f((o + d * mid)[None])[0] < 0 else (lo, mid)
    return o + d * lo
def plate(G, K, core, thick=.06, closed=False, back=True):
    """Placa de armadura: G = grade de pontos do lado de fora, K = brilho de cada ponto, core = um ponto do lado de dentro. Borda acesa."""
    G, K = np.array(G, float), np.array(K, float); r, c = G.shape[:2]; m = Mesh(); C = []
    H = np.concatenate([G[:, -2:-1], G, G[:, 1:2]], 1) if closed else G; N = np.cross(np.gradient(H, axis=0), np.gradient(H, axis=1)); N = N[:, 1:-1] if closed else N
    N /= np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-9); N *= np.sign((N * (G - np.array(core, float))).sum(2, keepdims=True) + 1e-9); I = G - N * thick
    for Q, W, dark in ((G, N, 0), (I, -N, .3)) if back else ((G, N, 0),):
        q, n, T = Q.reshape(-1, 3), W.reshape(-1, 3), []
        for i in range(r - 1):
            for j in range(c - 1): p = i * c + j; T += [t if np.cross(q[t[1]] - q[t[0]], q[t[2]] - q[t[0]]) @ n[p] > 0 else (t[0], t[2], t[1]) for t in ((p, p + 1, p + c + 1), (p, p + c + 1, p + c))]
        m.add(q, n, T, "base"); C.append(ramp(K.ravel() - dark))
    edge = [((i, 0), (i + 1, 0)) for i in range(r - 1)] + [((i, c - 1), (i + 1, c - 1)) for i in range(r - 1)] if not closed else []
    mid = G.reshape(-1, 3).mean(0)
    for (i, j), (k, l) in edge + [((i, j), (i, j + 1)) for i in (0, r - 1) for j in range(c - 1)]:
        q = [G[i, j], G[k, l], I[k, l], I[i, j]]; n = unit(np.cross(q[1] - q[0], q[3] - q[0])); far = V(0, 0, 1 if i == 0 else -1) if i == k else q[0] - mid; n = n if n @ far > 0 else -n
        m.add(q, [n] * 4, [t if np.cross(q[t[1]] - q[t[0]], q[t[2]] - q[t[0]]) @ n > 0 else (t[0], t[2], t[1]) for t in ((0, 1, 2), (0, 2, 3))], "base"); C.append(ramp(np.full(4, .96)))
    return m, np.concatenate(C)
def lame(at, us, core, tone=0., lift=.09, lace=.1, **kw): # uma lâmina da armadura: at(u, v) dá o ponto; a barra de baixo abre e brilha
    us = np.array(us); vs = (0, .3, .8, 1); G = [[at(u, v) for u in us] for v in vs]; core = np.array(core, float)
    G = [[p + unit((p - core) * V(1, 1, 0)) * lift * (.25 + .75 * v) for p in row] for v, row in zip(vs, G)]
    K = [[k + tone + lace * (j % 2 - .5) for j in range(len(us))] for k in (.2, .42, .56, .86)]; return plate(G, K, core, **kw)
def spike(root, way, face, long, wide, bow=-.1, tone=.04): return plume(root, way, face, long, wide, bow, .09, (.75, 1, .86, .56, .24), ridge=.5, tone=tone, rows=8, barbs=False) # mecha ou chifre em lâmina
def folds(p, n, deep, turn=1.): a = np.arctan2(p[:, 1], p[:, 0] - .8); w = np.sin(p[:, 2] * n + turn * 2.6 * np.sin(a + p[:, 2] * .7)); return deep * (1 - np.abs(w)) ** 2 * (.6 + .4 * np.sin(a * 3 + 1)) # dobras de tecido

NICHE = lambda p: np.hypot(p[:, 0], p[:, 2] - np.clip(p[:, 2], 6.3, 7.76)) # vão do peito, alto e de pontas redondas
def tronco():
    def body(p):
        q = side(p); d = smin(ellipsoid(q, (.46, -.02, 7.45), (1.2, .86, 1.0)), ellipsoid(p, (0, 0, 6.1), (.9, .66, .95)), .4); d = smin(d, ellipsoid(p, (0, .02, 5.05), (.98, .74, .6)), .25)
        d = smin(d, cone(q, (.3, .12, 8.35), (1.5, .08, 8.05), .4, .42), .25); return smin(d, cone(p, (0, .06, 8.2), (0, .0, 9.1), .38, .33), .12)
    def f(p):
        y = p[:, 1]; q = side(p); d = body(p); n = NICHE(p); d = smax(d, -np.maximum(n - .4, y + .22), .04) # vão onde fica o piloto
        for z, r in ((5.56, .1), (5.34, .11)): d = np.minimum(d, np.maximum(np.abs(np.hypot(p[:, 0] / 1.3, y) - .8) - .08, np.abs(p[:, 2] - z) - r * .8) - .03) # faixa da cintura em duas voltas
        d = np.minimum(d, box(p, (0, -.92, 5.45), (.24, .12, .2), .06)); d = smin(d, chain(q, [((.1, -.95, 5.4), .1), ((.34, -1.0, 5.05), .1), ((.42, -1.02, 4.6), .06)], .04), .04) # nó da faixa
        d = smin(d, cone(p, (0, .72, 8.3), (0, .66, 5.9), .16, .12), .08) # espinha de placas nas costas
        for w, r in ((W1, .4), (W2, .33)): d = smin(d, cone(q, w - V(.2, .32, 0), w + V(.02, .06, .04), r + .06, r), .06); d = np.minimum(d, np.maximum(np.abs(np.linalg.norm((q - w) * V(1, .0, 1), axis=1) - r) - .07, np.abs(q[:, 1] - w[1]) - .08) - .02) # encaixe das asas
        return d
    parts = [solid(f, (-2.1, -1.25, 4.3), (2.1, 1.25, 9.35), .042, 5400)]
    parts.append(solid(lambda p: np.maximum(np.abs(NICHE(p) - .46) - .05, np.abs(p[:, 1] + .7 + .1 * np.clip(p[:, 2] - 6.9, -.6, 1)) - .24) - .03, (-.62, -1.15, 5.7), (.62, -.3, 8.36), .024, 1500)) # moldura do vão
    for i, (z, h, tone) in enumerate(((8.2, .6, .12), (7.72, .6, .06), (7.24, .58, .02), (6.78, .54, -.03), (6.34, .5, -.06), (5.98, .42, -.09))): # couraça: lâminas que se cobrem
        r = next(u for u in np.linspace(.1, 1.4, 60) if skin(body, u, z - h / 2)[0] > .5)
        for s in (1, -1): # meia volta de cada lado, do vão do peito até a espinha
            us = np.linspace(r, math.pi - .16, 15); one = lame(lambda u, v: skin(body, u, z - h * v), us, (0, 0, z - h / 2), tone, .1 + .015 * i, back=False); parts.append(one if s > 0 else flip(one))
    for i in range(3): # gola alta
        one = lame(lambda u, v: V(math.sin(u) * (.6 + .1 * i + .12 * (1 - v)), -math.cos(u) * (.55 + .1 * i + .12 * (1 - v)) + .05, 8.98 - i * .24 - .3 * v - .1 * math.cos(u)), np.linspace(.35, TAU - .35, 19), (0, .05, 8.7 - i * .24), .08 - i * .05, .02); parts.append(one)
    for i in range(7): # saiote: sete abas de lâminas, com fresta para as pernas
        a = (i / 7) * TAU; w = .4; long = 2.1 if i in (0, 3, 4) else 1.85
        for k in range(4):
            top = 5.28 - k * long / 4.4; h = long / 3.6; rad = lambda v: 1 + .1 * k + .1 * v
            parts.append(lame(lambda u, v: V(math.sin(a + u) * 1.1 * rad(v), -math.cos(a + u) * .86 * rad(v), top - h * v), np.linspace(-w, w, 7), (0, 0, top - h / 2), .04 - .05 * k, .02, thick=.05))
    return join(*parts)
def cabeca():
    def f(p):
        q = side(p); y, z = p[:, 1], p[:, 2]; d = ellipsoid(p, (0, .04, 9.5), (.52, .6, .62)); d = smin(d, cone(p, (0, .06, 8.7), (0, .06, 9.3), .34, .36), .1)
        d = smin(d, ellipsoid(p, (0, -.3, 9.12), (.36, .34, .3)), .12); d = smin(d, ellipsoid(q, (.3, -.38, 9.3), (.17, .16, .11)), .06); d = smin(d, box(p, (0, -.56, 8.92), (.17, .1, .1), .07), .06) # máscara: maxilar, maçã do rosto e queixo
        nose = np.maximum(np.maximum(q[:, 0] * .9 + (-y - .7) * .55 - .05 - .1 * np.clip(9.62 - z, 0, .4), -y - .6 - .52 * (9.64 - z)), np.maximum(9.33 - z - .25 * (y + .7), z - 9.7)); d = smin(d, nose, .03) # nariz em quina
        d = smin(d, chain(q, [((.05, -.66, 9.6), .07), ((.3, -.6, 9.72), .08), ((.56, -.36, 9.98), .03)], .03), .03) # sobrancelha zangada
        d = smax(d, -ellipsoid(q, (.24, -.62, 9.53), (.2, .18, .08), (0, 28, 0)), .02) # olhos
        d = smax(d, -ellipsoid(p, (0, -.68, 9.1), (.27, .16, .075)), .02) # boca cerrada
        for x in (.045, .135, .22): d = np.minimum(d, box(q, (x, -.585 + x * .28, 9.1), (.034, .03, .09), .02)) # dentes
        for a, b in (((.4, -.5, 9.28), (.16, -.62, 8.98)), ((.44, -.36, 9.14), (.2, -.56, 8.82))): d = smin(d, cone(q, a, b, .03, .02), .03) # vincos da máscara
        ang = np.arctan2(p[:, 0], y - .08); cap = np.maximum(ellipsoid(p, (0, .08, 9.72), (.68, .76, .68)) - .018 * np.cos(ang * 14), 9.78 - z - .16 * np.clip(y, -1, .5)); d = np.minimum(d, cap) # elmo com gomos
        d = np.minimum(d, np.maximum(np.abs(np.hypot(p[:, 0] / .98, (y - .06) / 1.12) - .67) - .06, np.abs(z - 9.84 + .1 * np.clip(y, -1, .5)) - .06) - .02) # aro do elmo
        d = np.minimum(d, box(p, (0, -.82, 9.86), (.4, .16, .03), .04, (-18, 0, 0))); return np.minimum(d, ellipsoid(p, (0, -.8, 10.08), (.15, .1, .2))) # aba e joia
    parts = [solid(f, (-1.0, -1.15, 8.35), (1.0, .95, 10.6), .026, 6400)]
    for i in range(4): # guarda da nuca, que abre como um sino
        parts.append(lame(lambda u, v: V(math.sin(u) * (.7 + .13 * (i + v)), -math.cos(u) * (.76 + .12 * (i + v)) + .06, 9.8 - .24 * i - .32 * v), np.linspace(1.12, TAU - 1.12, 17), (0, .06, 9.6 - .24 * i), .1 - i * .05, .02))
    for x in (1,): # abas dobradas ao lado do rosto
        one = plate([[(.66 + .02 * j, -.36 - .02 * i, 9.84 - .2 * i), (.86 + .02 * i, -.5 + .02 * i, 9.9 - .2 * i), (1.0 + .04 * i, -.34 + .03 * i, 9.94 - .2 * i)] for i in range(3) for j in (0,)], [[.3, .55, .9], [.3, .5, .9], [.6, .8, 1]], (.7, .4, 9.6)); parts += [one, flip(one)]
    parts.append(solid(lambda p: np.maximum(chain(side(p) * V(1, 0, 1), [((.06, 0, 10.02), .12), ((.7, 0, 10.42), .17), ((.6, 0, 10.62), .16), ((1.04, 0, 11.5), .012)], .01), np.abs(p[:, 1] + .88 - .1 * (p[:, 2] - 10)) - .05), (-1.3, -1.05, 9.8), (1.3, -.55, 11.6), .024, 900)) # chifres dobrados como um raio
    for x, y, z, w, l, k in ((0, .1, 10.32, (0, .55, 1), 1.35, .5), (.2, .2, 10.28, (.4, .6, 1), 1.2, .46), (0, .42, 10.22, (0, 1, .8), 1.5, .5), (.4, .3, 10.12, (.8, .7, .75), 1.05, .42), (.28, .56, 10.02, (.4, 1, .45), 1.35, .46), (.5, .56, 9.86, (.8, 1, .25), 1.05, .4), (0, .74, 9.95, (0, 1, .2), 1.4, .46), (.3, .72, 9.72, (.35, 1, -.15), 1.1, .4)): # juba de energia que sobe do elmo
        one = spike((x, y, z), V(*w), V(x * 1.5, -.7, 1), l, k); parts += [one] if x == 0 else [one, flip(one)]
    m, C = join(*parts); m.P = [tuple(q) for q in NECK + (np.array(m.P) - NECK) * BIG]; return m, C
NECK, BIG = V(0, .06, 8.8), 1.22 # a cabeça é esculpida menor e cresce a partir do pescoço
def olhos(p): return ellipsoid(side(NECK + (p - NECK) / BIG), (.24, -.55, 9.53), (.16, .09, .045), (0, 28, 0)) * BIG
SH, EL, WR = V(1.78, .02, 8.02), V(2.3, .1, 6.25), V(2.5, -.12, 4.72)
def braco():
    f = lambda p: smin(ellipsoid(p, SH, (.56, .56, .54)), cone(p, SH + V(.08, 0, -.4), EL, .47, .38), .15) - .04 * (1 - np.abs(np.sin(p[:, 2] * 5.5 + 1.8 * np.sin(np.arctan2(p[:, 1], p[:, 0] - 2.05) + p[:, 2])))) ** 3 # manga com dobras
    parts = [solid(f, (1.1, -.8, 5.7), (2.95, .85, 8.75), .036, 1500)]
    for k in range(5): # ombreira retangular de cinco lâminas
        top = 8.74 - k * .42; h = .54; lean = lambda v: .075 * (k + v)
        parts.append(lame(lambda u, v: V(SH[0] + .1 + lean(v) + .52 * math.cos(u * 1.2), u * .8, top - h * v + .06 * math.cos(u * 1.5)), np.linspace(-1, 1, 9), (SH[0] - .3, 0, top - h / 2), .1 - .04 * k, .03, thick=.08))
    parts.append(solid(lambda p: np.minimum(box(p, (SH[0] + .3, 0, 8.76), (.36, .7, .05), .06, (0, 14, 0)), np.minimum(chain(p, [((SH[0] + .56, -.45, 8.76), .09), ((SH[0] + .56, .45, 8.76), .09)], .02), chain(p, [((1.5, 0, 8.6), .16), ((2.1, 0, 8.86), .12)], .03))), (1.2, -1, 8.3), (2.95, 1, 9.1), .036, 600)) # tampo e cordão
    return join(*parts)
def antebraco():
    grip = WR + V(.02, -.06, -.42); axis = unit(WR - EL)
    def f(p):
        t = (p - EL) @ axis / np.linalg.norm(WR - EL); d = cone(p, EL, WR, .39, .29); d = np.where((t > .1) & (t < .95), d - .022 * np.cos(np.arctan2(p[:, 1] - .0, p[:, 0] - 2.4) * 8), d) # manopla de talas
        for k in (.16, .5, .86): d = np.minimum(d, np.maximum(cone(p, EL, WR, .46, .35), np.abs(t - k) * 1.5 - .06) - .015) # cintas
        d = smin(d, ellipsoid(p, EL + V(.12, .22, .05), (.32, .3, .34)), .05); d = np.minimum(d, cone(p, EL + V(.2, .4, .05), EL + V(.34, .78, .2), .13, .015)) # cotoveleira
        d = np.minimum(d, box(p, WR + V(0, 0, .06), (.3, .31, .07), .06)); d = smin(d, box(p, grip + V(.04, 0, .1), (.17, .27, .24), .1), .06)
        for k in range(4): # dedos fechados no cabo, que corre em Y
            y = grip[1] - .24 + k * .16; d = np.minimum(d, chain(p, [((grip[0] + .16, y, grip[2] + .12), .088), ((grip[0] + .1, y, grip[2] - .17), .084), ((grip[0] - .15, y, grip[2] - .17), .076), ((grip[0] - .19, y, grip[2] + .03), .06)], .03))
        d = np.minimum(d, box(p, grip + V(.24, 0, .12), (.05, .26, .2), .05)) # placa das costas da mão
        return np.minimum(d, chain(p, [((grip[0] - .1, grip[1] - .22, grip[2] + .22), .1), ((grip[0] - .24, grip[1] - .3, grip[2] + .06), .075)], .03))
    return solid(f, (1.7, -.8, 3.85), (3.1, 1.1, 7.0), .03, 3600)
def escudo(): # escudo comprido de seis lados preso no antebraço esquerdo, com o raio do jogo
    c = V(3.08, -.05, 5.35)
    def f(p):
        a, b, x = p[:, 1] - c[1], p[:, 2] - c[2], p[:, 0] - c[0]; s = np.abs(a); rim = np.maximum(s - 1.12, (s * .62 + np.abs(b + .1)) * .85 - 1.62); x = x + .1 * (a * a + b * b * .5) # abaulado
        d = np.maximum(rim, np.abs(x) - .07); d = np.minimum(d, np.maximum(np.abs(rim + .09) - .09, np.abs(x - .03) - .1) - .02); d = np.minimum(d, np.maximum(np.abs(rim + .38) - .03, np.abs(x - .05) - .06) - .01)
        P = np.stack([a, b, x * 0], 1); bolt = np.minimum(np.minimum(cone(P, (.34, .92, 0), (-.16, .02, 0), .13, .16), cone(P, (-.2, .06, 0), (.22, .0, 0), .1, .1)), cone(P, (.2, .02, 0), (-.3, -1.02, 0), .16, .01)); d = np.minimum(d, np.maximum(bolt, np.abs(x - .08) - .08) - .01)
        return np.minimum(d, box(p, c + V(-.24, 0, -.1), (.16, .3, .12), .05)) # presilha
    return solid(f, (2.4, -1.35, 3.3), (3.45, 1.25, 7.4), .032, 3000)
HP, KN, AN = V(.58, 0, 4.95), V(.86, -.1, 2.8), V(.95, .06, .62)
def coxa():
    f = lambda p: smin(cone(p, HP, KN, .68, .62), ellipsoid(p, KN + V(0, .02, .1), (.62, .6, .5)), .1) + folds(p, 4.5, -.07) # calça larga
    return solid(f, (-.3, -1.0, 2.1), (1.8, 1.0, 5.8), .042, 2000)
def canela():
    def f(p):
        d = smin(cone(p, KN + V(0, .02, 0), (.9, .02, 2.2), .56, .6), cone(p, (.9, .02, 2.2), (.93, .03, 1.75), .6, .42), .1) + folds(p, 6, -.06) # a calça amarrada embaixo do joelho
        d = np.minimum(d, cone(p, (.92, .02, 1.95), AN, .38, .3)); d = np.minimum(d, np.maximum(cone(p, (.93, -.04, 1.75), (.95, -.0, .8), .46, .37) - .02 * np.cos(np.arctan2(p[:, 0] - .94, -p[:, 1]) * 7), np.maximum(p[:, 1] - .12, np.maximum(p[:, 2] - 1.86, .74 - p[:, 2]))) - .015) # caneleira de talas
        for z in (1.7, .82): d = np.minimum(d, np.maximum(np.abs(np.hypot(p[:, 0] - .94, p[:, 1] - .01) - (.45 + (z - 1.2) * .1)) - .05, np.abs(p[:, 2] - z) - .05) - .02)
        return smin(d, np.maximum(ellipsoid(p, KN + V(0, -.42, -.02), (.4, .26, .5)), -ellipsoid(p, KN + V(0, -.1, 0), (.5, .4, .7)) - 9), .03) # joelheira
    return solid(f, (.15, -.95, .3), (1.75, .95, 3.5), .034, 3000)
def pe():
    def f(p): # bota de sola grossa
        d = smin(cone(p, AN + V(0, 0, .12), (.95, .02, .34), .35, .33), ellipsoid(p, (.96, -.42, .26), (.36, .62, .28)), .12); d = smin(d, ellipsoid(p, (.97, -.92, .2), (.36, .36, .2)), .08); d = smin(d, ellipsoid(p, (.95, .26, .28), (.3, .26, .26)), .06)
        P = p.copy(); P[:, 1] = np.clip(p[:, 1], -.88, .22); sole = np.hypot(p[:, 0] - .96, p[:, 1] - P[:, 1]) - .37; d = np.minimum(d, np.maximum(sole, np.abs(p[:, 2] - .07) - .07) - .02)
        for y, z in ((-.62, .5), (-.28, .62)): d = np.minimum(d, np.maximum(np.abs(np.hypot((p[:, 0] - .96) / 1.15, p[:, 2] - .1) - (z - .1)) - .035, np.abs(p[:, 1] - y) - .07) - .015) # tiras
        return np.maximum(d, -p[:, 2])
    return solid(f, (.4, -1.45, -.08), (1.5, .75, 1.1), .03, 1500)

# ---------------------------------------------------------------- asas e lâmina
def asa(bone, count, long, ang, wide, covers, target):
    """bone = ossos com raio; ang = direção da pena no plano da asa (graus, 0 = para fora, -90 = para baixo), da raiz à ponta."""
    line = curve(bone, 21); pts = np.array([a for a, _ in line]); at = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]); at /= at[-1]; spot = lambda s: np.array([np.interp(s, at, pts[:, k]) for k in range(3)]); parts = []
    def f(p):
        d = chain(p, line, .06); tip = pts[-1]; return np.minimum(d, chain(p, [(tip, bone[-1][1]), (tip + V(.22, -.08, .32), .1), (tip + V(.2, -.2, .66), .01)], .03)) # garra na dobra
    lo, hi = pts.min(0) - .6, pts.max(0) + V(.7, .6, .85); parts.append(solid(f, lo, hi, .05, target))
    def fan(s, table): a = math.radians(np.interp(s, np.linspace(0, 1, len(table)), table)); return V(math.cos(a), .1, math.sin(a))
    for i in range(count):
        s = i / (count - 1); L = np.interp(s, np.linspace(0, 1, len(long)), long); parts.append(plume(spot(.12 + .88 * s) + V(0, .1 + .012 * (i % 2) + .1 * s, 0), fan(s, ang), V(0, -1, 0), L, wide * (1 - .15 * s), .035 if i % 2 else .05, .045, (.5, .9, 1, .94, .66), tone=-.1 + .1 * s, rows=9))
    for row, (n, k, w, tone) in enumerate(covers): # coberteiras: fileiras curtas por cima, na frente e atrás
        for i in range(n):
            s = i / (n - 1); L = np.interp(s, np.linspace(0, 1, len(long)), long) * k; way = fan(s, np.array(ang) + 4)
            for face in (-1, 1): parts.append(plume(spot(.08 + .92 * s) + V(0, face * (.07 + .05 * row), .04), way, V(0, face, 0), L, w, .02, .04, (.6, .95, 1, .92, .62), tone=tone, rows=6, barbs=False))
    return join(*parts)
W1, W2 = V(.55, .72, 7.75), V(.5, .74, 6.55)
asa_alta = lambda: asa([(W1, .3), ((1.5, 1.35, 8.9), .27), ((2.7, 1.5, 10.6), .22), ((3.9, 1.42, 11.75), .19), ((4.7, 1.3, 11.95), .16)], 17, (2.0, 3.0, 4.1, 5.2, 6.1, 6.0), (-86, -70, -53, -36, -17, 3), .86, ((15, .66, .7, -.02), (15, .44, .6, .04), (14, .24, .5, .11)), 1300)
asa_baixa = lambda: asa([(W2, .24), ((1.3, 1.3, 6.75), .2), ((2.3, 1.45, 6.9), .17), ((3.2, 1.4, 6.6), .13)], 11, (1.7, 2.3, 3.1, 4.3, 4.6), (-96, -80, -64, -46, -30), .76, ((10, .62, .62, -.02), (10, .4, .54, .04), (9, .22, .44, .11)), 800)
def lamina():
    """Espada comprida de um fio só, levemente curva: o cabo passa pela origem e a ponta corre para -Y."""
    n = 9; t = np.linspace(0, 1, n); y = -.52 - 6.9 * t; rise = .3 * t * t; w = .21 - .03 * t; top = np.stack([rise + w, rise + w], 0); stations = []
    for i in range(n): stations.append((y[i], rise[i] + w[i], rise[i] + w[i] * .1, rise[i] - w[i] * .5, rise[i] - w[i] * 1.0))
    stations.append((y[-1] - .62, rise[-1] + .22, rise[-1] + .2, rise[-1] + .18, rise[-1] + .17)) # ponta em bisel
    m = Mesh(); C = []; H = (.07, .1, .075, 0)
    for s in (1, -1):
        for i in range(n):
            for j in range(3):
                a, b, c, d = (V(s * H[j + v] * (1 if i + u < n else .1), stations[i + u][0], stations[i + u][1 + j + v]) for u, v in ((0, 0), (0, 1), (1, 1), (1, 0))); q = [a, b, c, d]; o = np.cross(b - a, d - a); o = unit(o if np.linalg.norm(o) > 1e-9 else np.cross(c - b, d - b)); o = o if o[0] * s > 0 else -o
                m.add(q, [o] * 4, [t if np.cross(q[t[1]] - a, q[t[2]] - a) @ o > 0 else (t[0], t[2], t[1]) for t in ((0, 1, 2), (0, 2, 3))], "base"); e = {0: (.5, .34, .34, .5), 1: (.36, .62, .62, .36), 2: (.74, 1, 1, .74)}[j]; C.append(ramp(np.array(e)))
    for i in range(n): # dorso da lâmina
        q = [V(s * .07 * (1 if i + u < n else .1), stations[i + u][0], stations[i + u][1]) for u, s in ((0, 1), (0, -1), (1, -1), (1, 1))]; m.add(q, [V(0, 0, 1)] * 4, [t if np.cross(q[t[1]] - q[0], q[t[2]] - q[0])[2] > 0 else (t[0], t[2], t[1]) for t in ((0, 1, 2), (0, 2, 3))], "base"); C.append(ramp(np.full(4, .8)))
    def f(p):
        r = np.hypot(p[:, 0], p[:, 2]); a = np.arctan2(p[:, 0], p[:, 2]); d = np.maximum(r - .105 - .016 * np.sin(p[:, 1] * 30 + a * 2) * np.sin(p[:, 1] * 30 - a * 2), np.maximum(-.5 - p[:, 1], p[:, 1] - 1.1)); d = np.minimum(d, np.maximum(r - .13, np.abs(p[:, 1] - 1.12) - .08))
        guard = np.maximum(r - .42 - .04 * np.cos(a * 6), np.abs(p[:, 1] + .5) - .05) - .015; return np.minimum(d, np.minimum(guard, np.maximum(np.maximum(np.abs(p[:, 0]) - .11, np.abs(p[:, 2] - .0) - .32), np.abs(p[:, 1] + .64) - .12))) # guarda redonda e colar
    return join((m, np.concatenate(C)), solid(f, (-.6, -.95, -.6), (.6, 1.35, .6), .024, 1300))

def piloto(p): # a figura acesa que comanda o gigante, de pé no vão do peito
    o = V(0, -.5, 6.02); q = side((p - o) / 1.02); d = ellipsoid(q, (0, -.02, 1.72), (.135, .15, .17)); d = smin(d, cone(q, (0, 0, 1.4), (0, 0, 1.6), .065, .06), .04)
    d = smin(d, smin(ellipsoid(q, (.07, 0, 1.24), (.2, .125, .2)), ellipsoid(q, (.04, 0, .95), (.155, .11, .2)), .1), .05); d = smin(d, cone(q, (.1, 0, .86), (.13, -.01, .44), .115, .105), .04); d = smin(d, cone(q, (.12, -.01, .44), (.14, .01, .06), .105, .09), .02); d = smin(d, cone(q, (.13, .0, .04), (.14, -.12, .02), .045, .035), .02)
    d = smin(d, cone(q, (.25, 0, 1.33), (.33, 0, 1.02), .068, .054), .04); d = smin(d, cone(q, (.33, 0, 1.02), (.36, -.05, .72), .052, .045), .02)
    for x, y, z in ((0, .0, 2.0), (.12, .04, 1.96), (.22, .06, 1.8), (.17, .14, 1.68), (0, .2, 1.88), (.1, -.12, 1.94)): d = smin(d, cone(q, (x * .5, .0, 1.76), (x, y, z), .125, .012), .02) # cabelo
    return d * 1.02
def luz(f, lo, hi, n): m = sculpt(f, lo, hi, .025, n); return m, np.tile(V(232, 216, 255), (len(m.P), 1))
PARTS = [("Tronco", tronco, V(0, 0, 5.4), None), ("Cabeca", cabeca, V(0, .08, 8.75), "Tronco"), ("Braco", braco, SH, "Tronco"), ("Mao", antebraco, EL, "Braco"), ("Coxa", coxa, HP, "Tronco"), ("Canela", canela, KN, "Coxa"), ("Garra", pe, AN, "Canela"),
    ("AsaAlta", asa_alta, W1, "Tronco"), ("AsaBaixa", asa_baixa, W2, "Tronco"), ("Raio", lamina, V(0, 0, 0), None), ("Escudo", escudo, EL, "EMao"),
    ("LuzOlhos", lambda: luz(olhos, (-.6, -.95, 9.4), (.6, -.4, 10.0), 220), V(0, .08, 8.75), "Cabeca"), ("LuzPeito", lambda: luz(piloto, (-.5, -.8, 5.95), (.5, -.15, 8.15), 1500), V(0, 0, 5.4), "Tronco")]
PAIRS = {"Braco", "Mao", "Coxa", "Canela", "Garra", "AsaAlta", "AsaBaixa"}
GRIP = WR + V(.02, -.06, -.42)
def make(i): reset(); m, C = PARTS[i][1](); return m.P, m.N, m.T, m.G, C
def main():
    out = []; order = sorted(range(len(PARTS)), key=lambda i: -(PARTS[i][0] in ("Tronco", "Cabeca", "AsaAlta", "Mao", "Escudo"))); done = Pool(4).map(make, order, 1); done = [done[order.index(i)] for i in range(len(PARTS))]; paint = {"base": (255, 255, 255)}
    for (name, _, joint, parent), (P, N, T, G, C) in zip(PARTS, done):
        m = Mesh(); m.P, m.N, m.T, m.G = P, N, T, G; table = {key(p): c / 255 for p, c in zip(P, C)}; white = lambda p, n, g, t=table, s=1: t[key(V(p[0] * s, p[1], p[2]))]
        if name in PAIRS:
            up = lambda s: s + parent if parent in PAIRS else parent
            out.append(("E" + name, m, paint, white, joint, up("E"))); out.append(("D" + name, mirror(m), paint, lambda p, n, g, t=table: t[key(V(-p[0], p[1], p[2]))], joint * V(-1, 1, 1), up("D")))
        else: out.append((name, m, paint, white, joint, parent))
    export("Vigia", out, sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2:
        reset(); put = [(m, c, s, None) for n, m, c, s, *_ in out if n != "Raio"]; b = next(o for o in out if o[0] == "Raio")
        for s in (1, -1): M = np.eye(4); M[:3, :3] = rot(12, 0, 22 * s); M[:3, 3] = GRIP * V(s, 1, 1); put.append((b[1], b[2], b[3], M))
        view = sys.argv[3] if len(sys.argv) > 3 else "frente"; cam = {"frente": ((3, -30, 7.5), (0, 0, 6.2), 42), "costas": ((-9, 28, 9), (0, 0, 6.2), 42), "perto": ((3, -9, 9.6), (0, 0, 8.1), 42), "lado": ((30, -4, 7), (0, 0, 6.2), 42), "rosto": ((2.2, -5.2, 9.9), (0, 0, 9.7), 42)}[view]
        photo(put, sys.argv[2], *cam, (1300, 1000))
if __name__ == "__main__": main()
