"""Vigia da Tempestade: o guardião de ossos do ArcoVoltaico de corpo completo, pelo desenho do dono do jogo: quimono com faixa e saia de
pregas, ombreiras de quadrados, duas asas de demônio com escamas, espadas em forma de chama e botas de ponta virada. A cabeça é própria deste
jogo: testeira com raio, orelhas pontudas, dentes à mostra e cabeleira de energia. Quem usa o golpe flutua no vão do peito.

Uso: python vigia.py pasta_saida [foto.png]
Em pé, frente = -Y, pés no chão, 9,9 unidades até o alto do crânio (o jogo aumenta). Esculpe só o lado esquerdo (x > 0); o direito é espelho.
"""
import sys, pickle
from multiprocessing import Pool
from sculpt import *
from colosso import box, chain, curve, side, mirror

TAU = 2 * math.pi
DEEP, BODY, LILAC, PALE = V(44, 18, 96), V(104, 52, 190), V(164, 108, 240), V(222, 190, 255)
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
def plate(G, K, core, thick=.06, closed=False, back=True, shade=.3):
    """Placa de armadura: G = grade de pontos do lado de fora, K = brilho de cada ponto, core = um ponto do lado de dentro. Borda acesa."""
    G, K = np.array(G, float), np.array(K, float); r, c = G.shape[:2]; m = Mesh(); C = []
    H = np.concatenate([G[:, -2:-1], G, G[:, 1:2]], 1) if closed else G; N = np.cross(np.gradient(H, axis=0), np.gradient(H, axis=1)); N = N[:, 1:-1] if closed else N
    N /= np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-9); N *= np.sign((N * (G - np.array(core, float))).sum(2, keepdims=True) + 1e-9); I = G - N * thick
    for Q, W, dark in ((G, N, 0), (I, -N, shade)) if back else ((G, N, 0),):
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
def spike(root, way, face, long, wide, bow=-.1, tone=.04): return plume(root, way, face, long, wide, bow, .09, (.75, 1, .86, .56, .24), ridge=.5, tone=tone, rows=8, barbs=False) # mecha em lâmina
def folds(p, n, deep, turn=1.): a = np.arctan2(p[:, 1], p[:, 0] - .8); w = np.sin(p[:, 2] * n + turn * 2.6 * np.sin(a + p[:, 2] * .7)); return deep * (1 - np.abs(w)) ** 2 * (.6 + .4 * np.sin(a * 3 + 1)) # dobras de tecido

NICHE = lambda p: np.hypot(p[:, 0], p[:, 2] - np.clip(p[:, 2], 6.44, 7.28)) # vão do peito, onde flutua quem usou o golpe
def tronco():
    def body(p):
        q = side(p); d = smin(ellipsoid(q, (.46, -.02, 7.45), (1.2, .86, 1.0)), ellipsoid(p, (0, 0, 6.1), (.98, .7, .95)), .4); d = smin(d, ellipsoid(p, (0, .02, 5.05), (.98, .74, .6)), .25)
        d = smin(d, cone(q, (.3, .12, 8.35), (1.5, .08, 8.05), .4, .42), .25); return smin(d, cone(p, (0, .06, 8.2), (0, .0, 9.1), .36, .33), .12)
    def f(p):
        y, z = p[:, 1], p[:, 2]; q = side(p); d = body(p); a = np.arctan2(p[:, 0], -y); up = np.clip((7.9 - z) / 2, 0, 1)
        d = d - .035 * up * (1 - np.abs(np.sin(a * 6.5 + .5 * np.sin(z * 2)))) ** 2 # pregas do quimono, que saem da faixa
        n = NICHE(p); d = smax(d, -np.maximum(n - .68, y + .2), .04)
        d = d - .03 * np.clip((n - .95) / .3, 0, 1) * (z > 5.8) * (y < .3) * (1 - np.abs(np.sin(n * 6.2 + .3 * z))) ** 3 # dobras que acompanham a gola
        d = np.minimum(d, np.maximum(np.abs(np.hypot(p[:, 0], (y - .1) * 1.15) - .5) - .07, np.abs(z - 8.6 + .25 * (y + .3)) - .22) - .03) # gola em volta do pescoço
        for h, w in ((5.62, .1), (5.4, .1), (5.18, .1)): d = np.minimum(d, np.maximum(np.abs(np.hypot(p[:, 0] / 1.32, y) - .82) - .07, np.abs(z - h) - w * .62) - .035) # faixa em três voltas
        c = q - V(1.12, -.7, 4.78); u, v = c @ unit((.62, .78, 0)), c[:, 2] + .02; t = c @ unit((.78, -.62, .12)); oval = np.hypot(u / .5, v / .72) - 1 # placas ovais dos quadris
        d = np.minimum(d, np.maximum(oval * .5, np.abs(t) - .06 - .03 * scales(u, v, .2, .26))); d = np.minimum(d, np.maximum(np.abs(oval * .5 + .02) - .05, np.abs(t) - .11) - .015)
        return smin(d, cone(q, W1 - V(.2, .4, 0), W1 + V(.02, .06, .04), .5, .38), .08) # encaixe das asas
    parts = [solid(f, (-2.1, -1.3, 4.0), (2.1, 1.25, 9.35), .038, 11500)]
    def front(x, z): # pele do peito vista de frente
        lo, hi = -1.7, .2
        for _ in range(24): mid = (lo + hi) / 2; lo, hi = (lo, mid) if body(V(x, mid, z)[None])[0] < 0 else (mid, hi)
        return min(lo, -.66)
    for s, lift in ((1, .13), (-1, .2)): # golas do quimono: saem do pescoço, abraçam o vão e se cruzam na faixa, a direita por cima
        way = [(.36, 8.92), (.5, 8.5), (.72, 8.0)] + [(.86 * math.cos(a), 7.3 + .86 * math.sin(a) * .5) for a in (.5, 0)] + [(.86, 6.9), (.85, 6.5)] + [(.84 * math.cos(a), 6.42 - .84 * math.sin(a)) for a in (.35, .75, 1.15)] + [(-.05, 5.5)]; line = [V(*p) for p, _ in curve([((x, 0, z), .1) for x, z in way], 30)]; G = []
        for k, c in enumerate(line):
            t = unit(line[min(29, k + 1)] - line[max(0, k - 1)]); n = V(-t[2], 0, t[0]); G.append([(s * q[0], front(abs(q[0]), q[2]) - lift - .05 * (1 - u * u), q[2]) for u in (-1, -.8, 0, .8, 1) for q in (c + n * u * .17,)])
        parts.append(plate(G, [[.92, .5, .56, .5, .92]] * 30, (0, .4, 7), .12))
    n = 72; us = np.linspace(0, TAU, n + 1); G, K = [], []
    for v in np.linspace(0, 1, 6): # saia de pregas
        fold = np.abs(((us / TAU * 18) % 1) * 2 - 1); rad = .94 + .56 * v ** .85 + (.03 + .1 * v) * (fold - .5); G.append([(math.sin(u) * k * 1.12, -math.cos(u) * k * (.93 - .16 * v), 5.3 - 2.3 * v) for u, k in zip(us, rad)]); K.append(.22 + .52 * fold + .12 * v)
    parts.append(plate(G, K, (0, 0, 4.3), .05, closed=True)); return join(*parts)
def cabeca():
    def f(p):
        q = side(p); y, z = p[:, 1], p[:, 2]; d = ellipsoid(p, (0, .06, 9.56), (.52, .62, .62)); d = smin(d, cone(p, (0, .06, 8.7), (0, .06, 9.3), .34, .36), .1)
        d = smin(d, ellipsoid(p, (0, -.3, 9.1), (.42, .38, .32)), .12); d = smin(d, ellipsoid(q, (.32, -.4, 9.36), (.17, .17, .12)), .06); d = smin(d, cone(p, (0, -.5, 8.92), (0, -.68, 8.72), .16, .05), .08) # maxilar, maçã do rosto e queixo pontudo
        d = smin(d, chain(p, [((0, -.5, 9.6), .1), ((0, -.86, 9.46), .1), ((0, -1.2, 9.22), .02)], .03), .05) # nariz pontudo, virado para baixo
        d = smin(d, chain(q, [((.05, -.68, 9.62), .07), ((.3, -.62, 9.76), .09), ((.6, -.34, 10.06), .025)], .03), .03) # sobrancelha zangada
        d = smax(d, -ellipsoid(q, (.25, -.64, 9.56), (.2, .18, .08), (0, 28, 0)), .02) # olhos
        w = np.clip(q[:, 0] / .42, 0, 1); d = smax(d, -np.maximum(np.maximum(np.abs(z - 9.08 - .16 * w * w) - .1 * (1 - .5 * w), y + .42), q[:, 0] - .42), .015) # boca aberta num riso
        d = smin(d, chain(q, [((.5, -.02, 9.5), .13), ((.74, .02, 9.72), .1), ((.98, .1, 10.16), .012)], .03), .05) # orelha pontuda
        band = np.maximum(np.maximum(np.abs(np.hypot(p[:, 0] / .92, (y - .06) / 1.1) - .6) - .07, np.abs(z - 9.96 - .1 * np.clip(-y, 0, 1)) - .12), y - .35) - .015; d = np.minimum(d, band) # testeira com o raio do jogo
        P = np.stack([p[:, 0], z - 10.03, y * 0], 1); bolt = np.minimum(np.minimum(cone(P, (.09, .13, 0), (-.05, .01, 0), .035, .045), cone(P, (-.06, .015, 0), (.06, .0, 0), .03, .03)), cone(P, (.055, .0, 0), (-.09, -.14, 0), .045, .008)); return np.minimum(d, np.maximum(bolt, np.abs(y + .7) - .06) - .008)
    parts = [solid(f, (-1.1, -1.4, 8.35), (1.1, .95, 10.4), .024, 8200)]
    for k in range(-4, 5): # dentes pontudos, em cima e embaixo
        x = k * .085; lift = .16 * (x / .42) ** 2; y = -.69 + .55 * x * x
        for s, z in ((-1, 9.17), (1, 8.99)): parts.append(plume(V(x + .02 * s, y + .06, z + lift), V(0, -.05, s), V(x, -1, 0), .16 if k % 3 else .21, .09, .0, .03, (1, .8, .5, .2), tone=.35, rows=4, barbs=False))
    for row, (z, y, n, half, long, w, up) in enumerate(((10.16, -.34, 5, .42, .95, .34, 1.5), (10.3, -.04, 5, .46, 1.15, .4, 1.2), (10.24, .3, 5, .5, 1.3, .42, .75), (9.98, .56, 5, .46, 1.3, .42, .3), (9.62, .62, 5, .44, 1.2, .4, -.1), (9.26, .54, 5, .42, 1.0, .36, -.45))): # cabeleira de energia, jogada para trás
        for i in range(n):
            x = (i / (n - 1) - .5) * 2 * half; one = spike((x, y + .3 * abs(x), z - .5 * x * x), V(x * 1.3, .85, up - abs(x) * .5), V(x * 1.4, -.6 * max(up, .2), 1), long * (1.12 - .3 * abs(x) + .12 * ((i + row) % 2)), w, -.16, .02 + .03 * (row < 3)); parts.append(one)
    m, C = join(*parts); m.P = [tuple(q) for q in NECK + (np.array(m.P) - NECK) * BIG]; return m, C
NECK, BIG = V(0, .06, 8.8), 1.22 # a cabeça é esculpida menor e cresce a partir do pescoço
def olhos(p): return ellipsoid(side(NECK + (p - NECK) / BIG), (.25, -.57, 9.56), (.17, .09, .05), (0, 28, 0)) * BIG
SH, EL, WR = V(1.78, .02, 8.02), V(2.3, .1, 6.25), V(2.5, -.12, 4.72)
def braco():
    axis = unit(EL - SH); L = np.linalg.norm(EL - SH)
    def f(p): # manga larga do quimono, aberta no cotovelo
        t = (p - SH) @ axis / L; near = np.linalg.norm(p - SH - np.outer(np.clip(t, 0, 1.06) * L, axis), axis=1); a = np.arctan2(p[:, 1], p[:, 0] - 2.05)
        d = near - (.53 + .13 * np.clip(t, 0, 1.1)) + .045 * np.clip(t + .2, 0, 1) * (1 - np.abs(np.sin(a * 3 + 1.2 * np.sin(t * 5)))) ** 2; d = np.maximum(d, (t - 1.03) * L); d = smin(d, ellipsoid(p, SH, (.58, .58, .55)), .1); d = smin(d, ellipsoid(p, (1.72, 0, 8.3), (.8, .82, .42), (0, 24, 0)), .1)
        d = smax(d, -np.maximum(near - .5, (.9 - t) * L), .03); return np.minimum(d, cone(p, SH, EL, .36, .36))
    parts = [solid(f, (1.0, -.85, 5.6), (3.1, .9, 8.75), .036, 2600)]
    def top(u, v): # superfície da ombreira: sai do pescoço, passa por cima do ombro e desce
        g = u * 1.62; return V(1.02 + 1.55 * math.sin(g) + .12 * u, (v - .5) * 1.72, 7.1 + 1.64 * math.cos(g) ** .8 - .1 * (2 * v - 1) ** 2 if g < math.pi / 2 else 7.1 - 1.55 * (g - math.pi / 2))
    for i in range(5):
        for j in range(3): # quadrados acolchoados
            G = [[top((i + .04 + .92 * a) / 5, (j + .04 + .92 * b) / 3) for b in (0, .15, .5, .85, 1)] for a in (0, .15, .5, .85, 1)]; core = V(1.5, 0, 6.9); m = V(*np.mean(np.array(G).reshape(-1, 3), 0)); out_ = unit((m - core) * V(1, .2, 1))
            G = [[p + out_ * (.1 + .05 * (0 < a < 4 and 0 < b < 4) + .02 * (a == b == 2)) for b, p in enumerate(row)] for a, row in enumerate(G)]; K = [[.88 if a in (0, 4) or b in (0, 4) else .4 + .05 * ((i + j) % 2) for b in range(5)] for a in range(5)]; parts.append(plate(G, K, core, .12))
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
HP, KN, AN = V(.58, 0, 4.95), V(.86, -.1, 2.8), V(.95, .06, .62)
def coxa():
    f = lambda p: smin(cone(p, HP, KN, .68, .66), ellipsoid(p, KN + V(0, .02, .1), (.7, .68, .52)), .1) + folds(p, 4.5, -.07) # calça larga
    return solid(f, (-.3, -1.0, 2.1), (1.8, 1.0, 5.8), .042, 1900)
def canela():
    def f(p):
        a = np.arctan2(p[:, 1], p[:, 0] - .92); z = p[:, 2]; r = np.hypot(p[:, 0] - .92, p[:, 1] - .0); wave = .03 * np.sin(a * 9)
        d = cone(p, KN + V(0, .02, 0), (.9, .02, 2.3), .62, .6) + folds(p, 6, -.05); d = np.minimum(d, cone(p, (.92, .02, 2.1), AN, .4, .32))
        for hi, lo, w0, w1 in ((2.42, 1.62, .46, .68), (1.62, .84, .42, .6)): # duas barras de tecido, uma saindo de dentro da outra
            k = np.clip((hi - z) / (hi - lo), 0, 1); d = np.minimum(d, np.maximum((r - (w0 + (w1 - w0) * k) - wave * k) * .9, np.maximum(z - hi, lo + .05 * np.sin(a * 9 + 1) - z)))
        for h, w in ((2.4, .56), (1.62, .5)): d = np.minimum(d, np.maximum(np.abs(r - w) - .05, np.abs(z - h) - .055) - .02)
        return d
    return solid(f, (.1, -.95, .3), (1.75, .95, 3.5), .034, 3000)
def pe():
    def f(p): # bota de ponta virada
        d = smin(cone(p, AN + V(0, 0, .16), (.95, .02, .34), .34, .33), ellipsoid(p, (.96, -.42, .26), (.36, .62, .28)), .12); d = smin(d, chain(p, curve([((.96, -.7, .24), .28), ((.96, -1.2, .2), .2), ((.96, -1.56, .34), .12), ((.96, -1.62, .66), .06), ((.96, -1.46, .84), .015)], 11), .04), .08); d = smin(d, ellipsoid(p, (.95, .26, .28), (.3, .26, .26)), .06)
        P = np.clip(p[:, 1], -.95, .22); sole = np.hypot(p[:, 0] - .96, p[:, 1] - P) - .34; d = np.minimum(d, np.maximum(sole, np.abs(p[:, 2] - .06) - .06) - .02)
        d = np.minimum(d, np.maximum(np.abs(np.hypot((p[:, 0] - .96) / 1.1, p[:, 2] - .1) - .44) - .04, np.abs(p[:, 1] + .4) - .09) - .015); return np.maximum(d, -p[:, 2])
    return solid(f, (.4, -1.85, -.08), (1.5, .75, 1.1), .03, 1500)

# ---------------------------------------------------------------- asas e lâmina
W1 = V(.55, .72, 7.75)
def asa_alta():
    """Asa de demônio: uma pele só, com borda grossa, barra em ondas e escamas na frente."""
    line = lambda pts, v: np.array([np.interp(v, np.linspace(0, 1, len(pts)), [p[k] for p in pts]) for k in range(3)]); soft = lambda pts, n: [a for a, _ in curve([(p, .1) for p in pts], n)]
    outer = soft([(2.55, 1.35, 12.1), (3.75, 1.65, 11.0), (4.75, 1.95, 9.2), (5.35, 2.15, 7.0), (5.45, 2.2, 4.9), (5.1, 2.1, 3.0)], 25); inner = soft([(2.5, 1.33, 12.0), (2.1, 1.2, 10.6), (1.2, 1.0, 9.0), (.75, .85, 7.7), (1.5, 1.05, 6.6), (2.8, 1.4, 5.5), (4.1, 1.8, 4.2), (5.05, 2.08, 3.05)], 25)
    def at(u, v): # u = da borda de dentro à de fora, v = do alto à ponta
        a, b = line(inner, v), line(outer, v); low = np.clip((v - .5) / .12, 0, 1) * np.clip((1 - v) / .06, 0, 1); a = a + (b - a) * low * .2 * (1 - abs(math.sin((v - .5) * math.pi * 10))) ** 1.4 # pontas da barra
        return a + (b - a) * u + V(0, .34 * math.sin(math.pi * u) * math.sin(math.pi * min(1, v * 1.1)) ** .7, 0)
    us, vs = np.linspace(0, 1, 11), np.linspace(0, 1, 54); G = [[at(u, v) for u in us] for v in vs]; K = [[.3 + .5 * u ** 3 + .28 * (1 - u) ** 6 - .1 * math.sin(math.pi * u) for u in us] for v in vs]; parts = [plate(G, K, (2.4, 6, 7.5), .07, shade=.06)]
    tip = outer[0]; bones = [chainp for chainp in [[(V(*W1), .3), (V(1.5, 1.12, 9.3), .24), (V(2.25, 1.28, 11.0), .2), (V(*tip) + V(0, 0, .05), .16), (V(*tip) + V(-.22, -.1, .75), .015)]]] # braço da asa, com garra no alto
    bones.append([(p, .17 - .13 * i / 24) for i, p in enumerate(outer)])
    f = lambda p: reduce_min([chain(p, b, .03) for b in bones]); parts.append(solid(f, (.1, .3, 2.6), (5.9, 2.7, 13.1), .06, 4200))
    for j, v in enumerate(np.linspace(.13, .8, 12)): # escamas na face da frente
        for i in range(6):
            u = (i + .5 + .5 * (j % 2)) / 6.6; o = at(u, v); d = at(min(1, u + .02), v) - o; e = at(u, v + .02) - o; n = np.cross(d, e); n = unit(n if n[1] < 0 else -n); way = unit(at(u, min(1, v + .05)) - o) + V(0, 0, -.6); parts.append(plume(o + n * .07, way + n * .14, n, .62, .5, .0, .035, (.7, 1, .95, .6), tone=.02 + .05 * ((i + j) % 3 == 0), rows=4, barbs=False))
    return join(*parts)
def reduce_min(ds):
    d = ds[0]
    for e in ds[1:]: d = np.minimum(d, e)
    return d
def lamina():
    """Espada em forma de chama, de fio ondulado: o cabo passa pela origem e a ponta corre para -Y."""
    n = 22; t = np.linspace(0, 1, n); y = -.52 - 6.7 * t; rise = .25 * t * t + .1 * np.sin(t * 19) * (.3 + .7 * t); w = (.3 + .07 * np.sin(t * 19 + 1.9)) * (1 - .3 * t); top = np.stack([rise + w, rise + w], 0); stations = []
    for i in range(n): stations.append((y[i], rise[i] + w[i], rise[i] + w[i] * .1, rise[i] - w[i] * .5, rise[i] - w[i] * 1.0))
    stations.append((y[-1] - .62, rise[-1] + .22, rise[-1] + .2, rise[-1] + .18, rise[-1] + .17)) # ponta em bisel
    m = Mesh(); C = []; H = (.07, .1, .075, 0)
    for s in (1, -1):
        for i in range(n):
            for j in range(3):
                a, b, c, d = (V(s * H[j + v] * (1 if i + u < n else .1), stations[i + u][0], stations[i + u][1 + j + v]) for u, v in ((0, 0), (0, 1), (1, 1), (1, 0))); q = [a, b, c, d]; o = np.cross(b - a, d - a); o = unit(o if np.linalg.norm(o) > 1e-9 else np.cross(c - b, d - b)); o = o if o[0] * s > 0 else -o
                m.add(q, [o] * 4, [t if np.cross(q[t[1]] - a, q[t[2]] - a) @ o > 0 else (t[0], t[2], t[1]) for t in ((0, 1, 2), (0, 2, 3))], "base"); e = {0: (.5, .34, .34, .5), 1: (.36, .62, .62, .36), 2: (.74, 1, 1, .74)}[j]; C.append(ramp(np.array(e) * .75 + .3))
    for i in range(n): # dorso da lâmina
        q = [V(s * .07 * (1 if i + u < n else .1), stations[i + u][0], stations[i + u][1]) for u, s in ((0, 1), (0, -1), (1, -1), (1, 1))]; m.add(q, [V(0, 0, 1)] * 4, [t if np.cross(q[t[1]] - q[0], q[t[2]] - q[0])[2] > 0 else (t[0], t[2], t[1]) for t in ((0, 1, 2), (0, 2, 3))], "base"); C.append(ramp(np.full(4, .8)))
    def f(p):
        r = np.hypot(p[:, 0], p[:, 2]); a = np.arctan2(p[:, 0], p[:, 2]); d = np.maximum(r - .105 - .016 * np.sin(p[:, 1] * 30 + a * 2) * np.sin(p[:, 1] * 30 - a * 2), np.maximum(-.5 - p[:, 1], p[:, 1] - 1.1)); d = np.minimum(d, np.maximum(r - .13, np.abs(p[:, 1] - 1.12) - .08))
        guard = chain(p, curve([((0, -.95, -.95), .02), ((0, -.66, -.62), .1), ((0, -.5, 0), .15), ((0, -.66, .62), .1), ((0, -.95, .95), .02)], 13), .03); return np.minimum(d, np.minimum(guard, ellipsoid(p, (0, 1.22, 0), (.16, .2, .16)))) # guarda em arco e pomo
    return join((m, np.concatenate(C)), solid(f, (-.3, -1.1, -1.1), (.3, 1.5, 1.1), .024, 1300))

def aro(p): return np.hypot(NICHE(p) - .665, p[:, 1] + .36) - .035 # fio de luz em volta do vão
def luz(f, lo, hi, n, tint=(232, 216, 255)): m = sculpt(f, lo, hi, .025, n); return m, np.tile(V(*tint), (len(m.P), 1))
PARTS = [("Tronco", tronco, V(0, 0, 5.4), None), ("Cabeca", cabeca, V(0, .08, 8.75), "Tronco"), ("Braco", braco, SH, "Tronco"), ("Mao", antebraco, EL, "Braco"), ("Coxa", coxa, HP, "Tronco"), ("Canela", canela, KN, "Coxa"), ("Garra", pe, AN, "Canela"),
    ("AsaAlta", asa_alta, W1, "Tronco"), ("Raio", lamina, V(0, 0, 0), None),
    ("LuzOlhos", lambda: luz(olhos, (-.6, -.95, 9.4), (.6, -.4, 10.05), 220, (255, 58, 48)), V(0, .08, 8.75), "Cabeca"), ("LuzPeito", lambda: luz(aro, (-.8, -.5, 5.6), (.8, -.2, 8.1), 900), V(0, 0, 5.4), "Tronco")]
PAIRS = {"Braco", "Mao", "Coxa", "Canela", "Garra", "AsaAlta"}
GRIP = WR + V(.02, -.06, -.42)
def make(i): reset(); m, C = PARTS[i][1](); return m.P, m.N, m.T, m.G, C
def main():
    out = []; order = sorted(range(len(PARTS)), key=lambda i: -(PARTS[i][0] in ("Tronco", "Cabeca", "AsaAlta", "Mao"))); done = Pool(4).map(make, order, 1); done = [done[order.index(i)] for i in range(len(PARTS))]; paint = {"base": (255, 255, 255)}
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
        view = sys.argv[3] if len(sys.argv) > 3 else "frente"; cam = {"frente": ((3, -30, 7.5), (0, 0, 6.2), 42), "costas": ((-9, 28, 9), (0, 0, 6.2), 42), "perto": ((3, -9, 9.6), (0, 0, 8.1), 42), "lado": ((30, -4, 7), (0, 0, 6.2), 42), "corpo": ((4, -13, 7.4), (0, 0, 6.3), 42), "rosto": ((2.2, -5.2, 9.9), (0, 0, 9.7), 42)}[view]
        photo(put, sys.argv[2], *cam, (1300, 1000))
if __name__ == "__main__": main()
