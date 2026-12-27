"""Colosso samurai: o corpo do gigante azul da Madaro Utchira, esculpido pela folha azul do dono do jogo: quimono cruzado, corda trançada na
cintura, saia de pregas com placas dos lados, ombreiras em lâminas, braços enfaixados com pulseira de corda, mãos abertas de cinco dedos, calça fofa,
asas em manto de penas retangulares com uma mão que segura a bainha, e quatro katanas na cintura. A cabeça é a do corpo inteiro da folha (cabelo em pontas, nariz
comprido, sem chifre): as duas cabeças do quadro de detalhe ficaram de fora, como ele pediu.

Uso: python samurai.py pasta_saida [foto.png] [frente|costas|lado|tres|rosto|perfil|mao]      SAMURAI_CACHE=pasta guarda as peças prontas
Mesmas juntas do colosso.py: frente = -Y, pés no chão, 12,45 unidades até a ponta do cabelo. Esculpe o lado esquerdo (x > 0); o direito é espelho.
"""
import os, sys, pickle
from multiprocessing import Pool
from sculpt import *
import vigia
from colosso import box, chain, curve, side, mirror, rope
from vigia import plume, join, solid, plate, folds, manga, noise, key, unit, soft

TAU = 2 * math.pi
vigia.DEEP, vigia.BODY, vigia.LILAC, vigia.PALE = V(8, 28, 74), V(38, 112, 204), V(78, 162, 240), V(150, 212, 255) # a tinta azul da folha
SH, EL, WR = V(1.5, .04, 7.95), V(1.84, .1, 6.2), V(1.94, 0, 4.86)
HP, KN, AN = V(.62, 0, 4.75), V(.92, -.14, 2.68), V(1.02, 0, .6)
GRIP = V(1.97, -.02, 4.36)
W1 = V(.5, .72, 7.6)

def ring(p, c, r, thick, n, turns=0, sq=(1., 1.)): # argola de corda trançada em volta do eixo Z
    x, y, z = (p[:, 0] - c[0]) / sq[0], (p[:, 1] - c[1]) / sq[1], p[:, 2] - c[2]; a = np.arctan2(x, y); q = np.hypot(x, y) - r; b = np.arctan2(z, q)
    return np.hypot(q, z) - thick * (1 + .2 * np.cos(2 * b + n * a + turns))

def tronco():
    def body(p):
        q = side(p); d = smin(ellipsoid(q, (.42, 0, 7.45), (1.06, .82, 1.0)), ellipsoid(p, (0, 0, 6.3), (1.14, .82, 1.0)), .4); d = smin(d, ellipsoid(p, (0, .02, 5.2), (1.08, .8, .75)), .3)
        d = smin(d, cone(q, (.25, .1, 8.25), (1.36, .06, 8.0), .4, .46), .25); return smin(d, cone(p, (0, .06, 8.1), (0, .02, 8.9), .4, .36), .14)
    line = lambda z: -.52 + np.interp(z, [6.1, 7.2, 8.2, 8.8], [0, .62, .98, 1.0])
    def f(p):
        x, y, z = p[:, 0], p[:, 1], p[:, 2]; d = body(p); front = np.clip((-y - .05) / .2, 0, 1) * (z > 5.95); over = x - line(z)
        neck = np.maximum(np.maximum(line(z) - x, x + line(z)), 7.5 - z); d = smax(d, -np.maximum(np.maximum(neck, y + .3), z - 8.7), .03) # decote em V
        d = np.minimum(d, np.maximum(cone(p, (0, .06, 7.4), (0, .04, 9.0), .46, .36), 7.3 - z) + .01 * np.cos(np.arctan2(x, -y) * 14))
        fall = np.clip(1 - np.abs(np.sin(x * 4.6 + .5 * np.sin(z * 1.4))) / .22, 0, 1) ** 1.5; d = d + .03 * front * fall * np.clip((7.4 - z) / 1.2, 0, 1) * (np.abs(over - .2) > .3) # pregas do pano descendo para a faixa
        d = d + .035 * np.clip((y - .1) / .2, 0, 1) * (z > 5.95) * np.clip(1 - np.abs(np.sin(np.arctan2(x, y) * 6)) / .25, 0, 1)
        arm = np.maximum(np.abs(np.hypot(x, z - 7.95) * 0 + np.abs(x) - 1.12 - .12 * np.sin((z - 6.2) * 1.4)) - .035, np.maximum(np.abs(y) - .7, np.maximum(z - 8.3, 6.1 - z))); d = np.minimum(d, np.maximum(arm, d - .06)) # costura do colete na cava
        for h, t in ((6.02, .0), (5.76, 1.6)): d = smin(d, ring(p, (0, .02, h), .95, .15, 15, t, (1.24, 1.0)), .02) # corda trançada em duas voltas
        q = side(p)
        for k, (cx, cy, cz) in enumerate(((1.1, -.62, 5.9), (1.26, -.4, 5.72), (1.0, -.74, 5.66))): d = np.minimum(d, ring(p=np.stack([q[:, 0], p[:, 2], p[:, 1]], 1), c=(cx, cz, cy), r=.17, thick=.075, n=6, turns=k)) # nós da corda dos dois lados
        for x0 in (.98, 1.2): d = np.minimum(d, rope(q, [(x0, -.76, 5.62), (x0 + .08, -.9, 5.2), (x0 + .06, -.96, 4.72)], .065, 18)) # pontas soltas
        return smin(d, cone(q, W1 - V(.15, .35, 0), W1 + V(.0, .1, .04), .5, .4), .08)
    parts = [solid(f, (-2.0, -1.4, 4.4), (2.0, 1.35, 9.0), .036, 9200)]
    def front(x, z):
        lo, hi = -1.7, .2
        for _ in range(24): mid = (lo + hi) / 2; lo, hi = (lo, mid) if body(V(x, mid, z)[None])[0] < 0 else (mid, hi)
        return lo
    for s, end, lift in ((-1, 6.95, .06), (1, 6.12, .11)): # golas do quimono, uma por cima da outra
        G, K = [], []
        for z in np.linspace(8.78, end, 18): x = float(line(z)); G.append([(s * (x + u * .33), front(x + u * .33, z) - lift, z) for u in (0, .08, .45, .55, .92, 1)]); K.append([.05, .55, .52, .08, .5, .05])
        parts.append(plate(G, K, (0, .6, 7), .09, back=False))
    return join(*parts)

def cintura(u): g = math.radians(u); return V(math.sin(g) * 1.18, -math.cos(g) * .95, 5.7)
def aba(a, b, armour=False):
    def make():
        n = round((b - a) / 15.2); us = np.radians([a + (b - a) * (i + w) / n for i in range(n) for w in (0, .07, .2, .6, .97)] + [b]); ws = np.array([0, .07, .2, .6, .97] * n + [1.]); G, K = [], []
        for v in np.linspace(0, 1, 6): # pregas largas e passadas a ferro
            w = ws; fold = np.clip(w * 14, 0, 1); rad = .97 + .42 * v ** .9 + .11 * (.25 + v) * (1 - w) * fold; mid = math.radians((a + b) / 2); turn = mid + (us - mid) * (1 + .1 * v)
            G.append([(math.sin(u) * k * 1.22, -math.cos(u) * k, 5.72 - 2.36 * v) for u, k in zip(turn, rad)]); K.append(.0 + .62 * fold - .34 * w ** 2 + .04 * v - (.12 if v > .95 else 0))
        parts = [plate(G, K, (0, 0, 4.6), .06)]
        if armour: # placas do lado: três fileiras com rebites
            mid = math.radians((a + b) / 2)
            for r, (z0, z1, k) in enumerate(((5.5, 4.95, 1.3), (5.0, 4.42, 1.4), (4.47, 3.86, 1.5))):
                wide = .62 + .05 * r; G = [[(math.sin(mid + u) * kk * 1.2, -math.cos(mid + u) * kk, z) for u in np.linspace(-wide, wide, 9)] for z, kk in ((z0, k), (z0 - .06, k + .035), (z1 + .1, k + .07), (z1 + .07, k + .1), (z1, k + .1))]
                parts.append(plate(G, [[.1] * 9, [.08] + [.5] * 7 + [.08], [.08] + [.54] * 7 + [.08], [.05] * 9, [.7] * 9], (0, 0, 4.6), .07))
                for u in np.linspace(-wide * .78, wide * .78, 4): c = V(math.sin(mid + u) * (k + .05) * 1.2, -math.cos(mid + u) * (k + .05), (z0 + z1) / 2 + .05); parts.append(solid(lambda p: ellipsoid(p, c, (.05, .05, .05)), tuple(c - .09), tuple(c + .09), .025, 28))
        return join(*parts)
    return make

def braco():
    axis = unit(EL - SH); L = np.linalg.norm(EL - SH); out = unit(V(1, 0, 0) - axis * axis[0])
    sleeve = manga(SH, EL, .5)
    parts, Y = [sleeve], V(0, 1, 0); at = lambda t, a, r: SH + axis * t + out * (math.cos(a) * r - .25) + Y * math.sin(a) * r; core = SH + axis * .5
    angs = np.linspace(-.98, .98, 11)
    for k in range(5): # ombreira: cinco lâminas curvas em volta do braço, cada uma por cima da de baixo, com quatro rebites
        t0, r = -.36 + .34 * k, .95 + .012 * k; rows = [(t0, r), (t0 + .05, r + .035), (t0 + .3, r + .07), (t0 + .37, r + .1), (t0 + .39, r + .07)]
        parts.append(plate([[at(t, a, rr) for a in angs] for t, rr in rows], [[.12] * 11, [.1] + [.52] * 9 + [.1], [.1] + [.56] * 9 + [.1], [.8] * 11, [.05] * 11], core, .07))
        for a in (-.72, -.24, .24, .72): c = at(t0 + .2, a, r + .065); parts.append(solid(lambda p: ellipsoid(p, c, (.05, .05, .05)), tuple(c - .09), tuple(c + .09), .025, 28))
    O = SH + V(-.12, 0, -.12); ys = np.linspace(-1, 1, 9)
    for k in range(4): # as lâminas de cima, do pescoço até a ponta do ombro
        e0 = 118 - 25 * k; G = []
        for e, r in ((e0, .93), (e0 - 3, .97), (e0 - 21, .99), (e0 - 27, 1.02), (e0 - 28, .97)): g = math.radians(e); G.append([O + V(math.cos(g) * r * 1.04, y * .86, math.sin(g) * r * (1 - .13 * y * y) - .1 * abs(y) ** 3) for y in ys])
        parts.append(plate(G, [[.12] * 9, [.1] + [.5] * 7 + [.1], [.1] + [.55] * 7 + [.1], [.8] * 9, [.05] * 9], O - V(0, 0, .5), .07))
    return join(*parts)
def fore():
    axis = unit(WR - EL); L = np.linalg.norm(WR - EL)
    def f(p):
        t = (p - EL) @ axis / L; c = p - EL - np.outer(np.clip(t, 0, 1) * L, axis); a = np.arctan2(c[:, 1], c[:, 0]); d = cone(p, EL, WR, .37, .24)
        d = d - .025 * (np.mod(t * 5.5 + a / TAU, 1)) ** 2 * (t > .12) # faixas enroladas, cada volta por cima da de baixo
        d = np.minimum(d, np.maximum(np.abs(np.linalg.norm(c, axis=1) - .4) - .07, np.abs(t - .04) * L - .1) - .02) # punho da manga
        for h, k in ((.9, 0.), (1.0, 2.)): d = np.minimum(d, ring(p, tuple(EL + axis * L * h), .27, .065, 9, k)) # pulseira de corda em duas voltas
        return d
    return solid(f, (1.2, -.7, 4.5), (2.5, .8, 6.8), .028, 1700)
def costas(p, turn=0.): # placa arredondada nas costas da mão
    q = p - (WR + V(.17, -.02, -.34)); return smax(box(q, (0, 0, 0), (.09, .3, .29), .08), -np.maximum(np.maximum(np.abs(np.abs(q[:, 1]) - .27) - .012, 0), .09 - q[:, 0]) - 0, .005)
def mao():
    def f(p):
        d = smin(cone(p, WR, WR + V(.02, 0, -.2), .2, .22), box(p, WR + V(.03, -.02, -.42), (.12, .3, .3), .1), .1); d = np.minimum(d, costas(p))
        for k in range(4): # quatro dedos compridos com as três dobras
            y0 = WR[1] - .245 + k * .155; long = (.66, .76, .72, .56)[k]; o = WR + V(.05, 0, -.68); way = unit(V(-.05, (k - 1.45) * .13, -1)); at = lambda s: V(o[0] - .1 * s * s, y0, o[2]) + V(0, way[1], way[2]) * long * s
            one = chain(p, [(tuple(at(0)), .088), (tuple(at(.38)), .084), (tuple(at(.7)), .076), (tuple(at(1)), .058)], .015); s = (p - at(0)) @ way / long; one = one + .012 * np.exp(-((s - .38) / .035) ** 2) + .012 * np.exp(-((s - .7) / .035) ** 2); d = smin(d, one, .022)
        thumb = [((WR[0] + .02, WR[1] - .22, WR[2] - .22), .11), ((WR[0], WR[1] - .46, WR[2] - .46), .1), ((WR[0] - .03, WR[1] - .58, WR[2] - .72), .082), ((WR[0] - .05, WR[1] - .62, WR[2] - .93), .055)]
        return smin(d, chain(p, thumb, .02), .05)
    return solid(f, (1.5, -.85, 3.2), (2.4, .55, 5.1), .02, 2100)
def punho():
    def f(p):
        g = GRIP; d = smin(cone(p, WR, WR + V(.02, 0, -.2), .2, .22), box(p, g + V(.05, 0, .1), (.16, .3, .24), .1), .1); d = np.minimum(d, costas(p))
        for k in range(4): y = g[1] - .25 + k * .165; d = np.minimum(d, chain(p, [((g[0] + .16, y, g[2] + .1), .092), ((g[0] + .1, y, g[2] - .18), .088), ((g[0] - .15, y, g[2] - .18), .08), ((g[0] - .2, y, g[2] + .03), .062)], .03))
        return np.minimum(d, chain(p, [((g[0] - .1, g[1] - .24, g[2] + .24), .1), ((g[0] - .25, g[1] - .32, g[2] + .06), .078), ((g[0] - .22, g[1] - .3, g[2] - .12), .06)], .03))
    return solid(f, (1.5, -.75, 3.85), (2.45, .55, 5.1), .024, 1200)

FIXA = 400. # cor marcada (soma 400): vai para o jogo do jeito que está, sem a sombra pintada
ESCURO = V(5, 16, 92) # a mancha funda
def malha(G, out, cor): m = vigia.tela(G, out); m.G = ["risco"] * len(m.T); return m, np.broadcast_to(np.asarray(cor, float) + FIXA, (len(m.P), 3)).copy()
CLARO = V(196, 240, 255) # o contorno do desenho
def fio(Q, r=.014, cor=ESCURO, n=0): m = vigia.vinco(spline([V(*q) for q in Q], n) if n else Q, r); m.G = ["risco"] * len(m.T); return m, np.tile(np.asarray(cor, float) + FIXA, (len(m.P), 1))

def coxa(): # calça fofa: estufa até o joelho e é presa embaixo dele
    return solid(lambda p: smin(cone(p, HP, KN + V(0, .02, .25), .72, .8), ellipsoid(p, KN + V(0, .03, .08), (.88, .86, .72)), .14) + folds(p, 2.6, -.045) + folds(p, 4.6, -.02, -1.4), (-.35, -1.15, 1.8), (2.05, 1.15, 5.6), .042, 1500)
def canela():
    X, Y0 = .98, .02
    def f(p):
        x, y, z = p[:, 0] - X, p[:, 1] - Y0, p[:, 2]; a = np.arctan2(x, -y); r = np.hypot(x, y); d = smin(ellipsoid(p, KN + V(0, .03, 0), (.68, .66, .4)), cone(p, KN - V(0, 0, .2), (X, Y0, 2.24), .5, .5), .1)
        d = np.minimum(d, np.maximum(np.abs(r - .52) - .07, np.abs(z - 2.2) - .1) - .03) # faixa que prende a calça embaixo do joelho
        k = np.clip((2.14 - z) / 1.02, 0, 1); wall = r - (.5 + .27 * k ** .8) - (.03 * np.sin(a * 6 + 1) + .02 * np.sin(a * 3)) * k # daqui para baixo o pano abre em sino
        d = np.minimum(d, np.maximum(np.maximum(wall, .5 - r + .0 - .5 * (1 - k)) * .85, np.maximum(z - 2.14, 1.12 + .03 * np.sin(a * 4) - z)))
        return np.minimum(d, cone(p, (X, .04, 2.1), tuple(AN), .4, .27)) # perna fina, lisa
    return solid(f, (.05, -1.0, .25), (1.95, 1.05, 3.5), .034, 2300)
def pe(): # sapato de bico fino e virado para cima, com a beira do cano em V
    toe = curve([((1.02, -.62, .25), .27), ((1.03, -1.08, .2), .2), ((1.04, -1.4, .27), .125), ((1.04, -1.62, .46), .06), ((1.04, -1.7, .62), .012)], 11)
    def f(p):
        d = smin(cone(p, AN + V(0, .02, .12), (1.02, .06, .36), .29, .31), ellipsoid(p, (1.02, -.36, .27), (.35, .66, .27)), .12); d = smin(d, chain(p, toe, .05), .09); d = smin(d, ellipsoid(p, (1.02, .26, .28), (.31, .3, .28)), .08)
        top = .74 - .34 * np.clip((-p[:, 1] - .1) / .42, 0, 1); d = d - .035 * np.clip((top - p[:, 2]) / .03, 0, 1) * (p[:, 2] < 1) # o cano é mais grosso que a perna
        yy = np.clip(p[:, 1], -1.0, .28); sole = np.hypot(p[:, 0] - 1.02, p[:, 1] - yy) - .37 + .1 * np.clip((-p[:, 1] - .5) / .5, 0, 1); return np.maximum(np.minimum(d, np.maximum(sole, np.abs(p[:, 2] - .06) - .06) - .02), -p[:, 2])
    return solid(f, (.45, -1.9, -.05), (1.6, .85, 1.0), .026, 1700)

def espada(p, blade=True, handle=True, long=6.35): # cabo na origem, ponta para -Y, curva leve para cima; a mesma medida na mão e na bainha
    t = -p[:, 1]; mid = .02 * np.maximum(t - .5, 0) ** 2; z = p[:, 2] - mid; x = np.abs(p[:, 0]); a = np.arctan2(p[:, 2], p[:, 0]); r = np.hypot(p[:, 0], p[:, 2]); d = np.full(len(p), 9.)
    if handle:
        dia = np.abs(np.abs(np.mod(p[:, 1] * 3.6 + a / TAU * 2, 1) - .5) - np.abs(np.mod(p[:, 1] * 3.6 - a / TAU * 2, 1) - .5)); d = np.maximum(np.hypot(p[:, 0] * 1.25, p[:, 2]) - .15 - .03 * np.clip(1 - dia * 4, 0, 1), np.abs(p[:, 1] - .48) - .98) * .8 # cabo com losangos
        d = np.minimum(d, np.maximum(np.hypot(p[:, 0] * 1.2, p[:, 2]) - .185, np.abs(p[:, 1] - 1.44) - .09)); d = np.minimum(d, np.maximum(r - .44, np.abs(t - .54) - .05) - .015) # ponta do cabo e guarda redonda
        d = np.minimum(d, box(p, (0, -.7, 0), (.12, .13, .22), .04))
    if blade:
        tip = np.clip((long - t) / .75, 0, 1); top, low = .2 * np.minimum(1, .3 + tip), -.2 + .36 * (1 - tip) ** 1.7; h = np.clip((z - low) / .22, 0, 1); d = np.minimum(d, smax(smax(x - (.015 + .075 * h), np.maximum(z - top, low - z), .02), np.maximum(.6 - t, t - long), .015))
        for s in (-1, 1): d = np.minimum(d, np.maximum(np.abs((t - 1.32) - s * z * .75) * .8, np.abs(z) - .24) - .035 + np.maximum(x - .13, 0)) # cordão em X no começo da lâmina
    return d
def lamina(): return solid(espada, (-.55, -6.6, -.6), (.55, 1.7, 1.0), .026, 2100)
SHEATH = [(V(1.22, -1.12, 6.28), (24, 0, 150)), (V(1.5, -.72, 6.1), (46, 0, 142))] # onde o cabo fica e para onde a bainha aponta (para trás, para fora e para baixo)
def presa(kind):
    def f(p):
        d = np.full(len(p), 9.)
        for i, (at, turn) in enumerate(SHEATH):
            q = (p - at) @ rot(*turn); t = -q[:, 1]; z = q[:, 2] + .02 * np.maximum(t - .5, 0) ** 2 * -1
            if kind == "bainha":
                s = np.maximum(np.hypot(q[:, 0] * 1.45, z) - .2, np.maximum(.66 - t, t - 5.7)) * .8; s = np.minimum(s, np.maximum(np.hypot(q[:, 0] * 1.4, z) - .235, np.minimum(np.abs(t - .78) - .1, np.abs(t - 5.6) - .12)) * .8)
                for c in (1.5, 1.68): s = np.minimum(s, np.hypot(np.hypot(q[:, 0] * 1.3, z) - .21, t - c) - .055) # cordão enrolado na bainha
                d = np.minimum(d, s)
            if (kind == "bainha") == (i == 0): d = np.minimum(d, espada(q, blade=False)) # a espada de dentro fica sempre na bainha; o cabo da outra some quando ela vai para a mão
        return d
    return (lambda: solid(f, (.3, -2.6, 1.5), (4.4, 5.4, 7.6), .034, 2300)) if kind == "bainha" else (lambda: solid(f, (.6, -2.7, 5.2), (2.6, .4, 7.6), .026, 750))

def pena(o, e, d, q, long, wide, tom): # pena retangular: presa na raiz (o), solta e levantada na ponta reta; e = para onde aponta, d = para o lado, q = para fora
    G, N, K = [], [], []; cs = (-1, -.86, 0, .86, 1)
    for t, lift, k in ((0, .02, .04), (.45, .1, .26), (.93, .19, .52), (1., .2, .7), (1.02, .02, .1)):
        G.append([o + e * long * (t - .04 * abs(c) ** 3) + d * c * wide / 2 + q * (lift if abs(c) < 1 else min(lift, .02)) for c in cs]); N.append([unit(q + d * c * .9 * (abs(c) == 1) + e * (.9 if t > 1 else 0)) for c in cs]); K.append([k * .25, k + .06, k, k + .06, k * .25])
    m, _ = malha(G, N, (0, 0, 0)); L = lambda t, c: o + e * long * (t - .04 * abs(c) ** 3) + d * c * wide / 2 + q * (float(np.interp(t, (0, .45, .93, 1), (.02, .1, .19, .2))) + .014); w, h = .07 / wide, .034 / long # o risco claro em volta: dois lados e a ponta
    fita = [[L(t, s * c), L(t - g, s * (c - w))] for s, t, c, g in ((-1, .12, .87, 0), (-1, .45, .87, 0), (-1, 1, .87, h), (1, 1, .87, h), (1, .45, .87, 0), (1, .12, .87, 0))]
    return join((m, vigia.ramp(np.clip(np.array(K).ravel() + tom, 0, 1))), malha(fita, [[q, q]] * 6, CLARO))
def asa():
    """Asa da foto de corpo inteiro: um manto que sobe numa ponta alta de chama, penas retangulares em fileiras com a ponta solta para cima, beira em
    labaredas, e que afina até um pulso com uma mão fechada na bainha da espada de baixo."""
    at0, turn = SHEATH[0]; R = rot(*turn); H = at0 + R @ V(0, -4.7, .02 * 4.2 ** 2); axis = unit(R @ V(0, -1, .04 * 4.2)); up = V(-.12, 0, 1); up = unit(up - axis * (up @ axis)); W = H + up * .95
    outer = spline([V(1.55, 1.25, 11.7), V(2.3, 1.45, 10.7), V(3.1, 1.6, 9.7), V(3.75, 1.7, 8.8), V(4.05, 1.85, 7.9), V(4.05, 2.0, 7.1) * .6 + (W + V(.6, 0, 1.5)) * .4, W + V(.42, 0, .55), W + V(.3, 0, -.1)], 61)
    inner = spline([V(1.5, 1.22, 11.65), V(.95, 1.1, 10.5), V(.7, .98, 9.3), V(.95, .98, 8.3), V(1.5, 1.15, 7.6), V(2.0, 1.5, 7.0) * .6 + (W + V(-.7, 0, 1.3)) * .4, W + V(-.42, 0, .5), W - V(.3, 0, .1)], 61)
    def at(u, v): i = min(max(v, 0), 1) * 60; k = min(int(i), 59); w = i - k; a, b = inner[k] * (1 - w) + inner[k + 1] * w, outer[k] * (1 - w) + outer[k + 1] * w; return a + (b - a) * u + V(0, -.3 * math.sin(math.pi * u) * max(0., math.sin(math.pi * min(1, max(0, v)))) ** .6, 0)
    us, vs = np.linspace(0, 1, 9), np.linspace(0, 1, 30); parts = [plate([[at(u, v) for u in us] for v in vs], [[.34 + .1 * v + .05 * math.sin(v * 25 + u * 7) for u in us] for v in vs], (2.4, 8, 8), .1, shade=.04)]
    rng = np.random.RandomState(5); rows = 12
    for face in (-1, 1): # as duas faces têm penas: o jogador vê mais as costas
        for j in range(rows):
            v = 1.0 - .75 * j / (rows - 1); wide = np.linalg.norm(at(1, v) - at(0, v)); n = max(2, round(wide / .56)) # do pulso para cima, cada fileira por cima da raiz da de cima
            for i in range(n):
                u = (i + .5 + .22 * (j % 2 - .5)) / n + rng.uniform(-.02, .02); o = at(u, v); d, e = at(min(1, u + .03), v) - at(max(0, u - .03), v), at(u, v - .03) - at(u, v + .03); q = np.cross(d, e); q = unit(q if q[1] * face > 0 else -q)
                long = rng.uniform(.95, 1.3) * (.72 + .4 * math.sin(math.pi * min(1, v))); w = wide / n * rng.uniform(.98, 1.1); parts.append(pena(o + q * (.15 if face > 0 else .03), unit(unit(e) + unit(d) * rng.uniform(-.07, .07)), unit(d), q, long, w, .02 + .14 * v + rng.uniform(-.05, .05)))
    flame = lambda root, way, wide, bow, tone=-.25: parts.append(plume(V(*root), V(*way), V(0, -1, 0), np.linalg.norm(way), wide, bow, .1, (.95, .8, .5, .24, .1), ridge=.6, tone=tone, rows=8, barbs=False))
    flame((1.5, 1.2, 10.1), (.05, .05, 3.0), 1.75, .22, -.2); flame((1.5, 1.34, 10.1), (.05, .05, 2.9), 1.7, .22, -.2); flame((1.0, 1.1, 10.0), (-.16, 0, 1.7), .7, -.14, -.22); flame((2.0, 1.36, 10.4), (.4, .03, 1.5), .75, .16, -.2) # a ponta alta e as duas menores
    for v, long, wide in ((.28, .85, .5), (.36, .7, .42), (.45, .95, .5), (.55, .7, .42), (.62, 1.0, .5), (.72, .75, .4), (.8, .95, .42), (.89, 1.05, .36)): o = at(.93, v); flame(o, unit(at(1, v - .06) - at(1, v + .02)) * long * 1.45 + V(.4, 0, .15) * long, wide * 1.35, .18, -.2)
    for v, long, wide in ((.7, .6, .34), (.78, .75, .36), (.86, .6, .3)): o = at(.08, v); flame(o, unit(at(0, v - .06) - at(0, v + .02)) * long * .7 + V(-.3, .1, -.6) * long, wide * 1.2, -.14, -.2)
    side_ = unit(np.cross(axis, up)); spin = lambda g, r, t: H + axis * t + (up * math.cos(math.radians(g)) + side_ * math.sin(math.radians(g))) * r
    def f(p): # raiz nas costas, antebraço e a mão fechada em volta da bainha
        d = chain(p, [(tuple(at(.5, .84)), .06), (tuple(at(.5, .93)), .16), (tuple(W), .27), (tuple(H + up * .55), .3)], .06); d = smin(d, chain(p, [(tuple(spin(0, .42, t)), .19) for t in (-.3, 0, .3)], .02), .1)
        for k in range(4): d = smin(d, chain(p, [(tuple(spin(g, .36, -.36 + .24 * k)), r) for g, r in ((15, .13), (62, .15), (115, .135), (165, .125), (205, .1))], .02), .03)
        d = smin(d, chain(p, [(tuple(spin(g, .37, t)), r) for g, r, t in ((-10, .16, -.36), (-60, .15, -.4), (-115, .13, -.32), (-155, .1, -.22))], .02), .05); return np.minimum(d, cone(p, W1, (1.7, 1.18, 8.6), .44, .2))
    lo, hi = np.minimum(W1, H) - .95, np.maximum(V(1.9, 1.3, 9.0), np.maximum(H, at(.5, .7))) + .95; parts.append(solid(f, tuple(lo), tuple(hi), .036, 2100)); return join(*parts)

NECK = V(0, .05, 8.45)
EYE = V(.24, -.53, 9.49)
def fenda(q): return ellipsoid(q, EYE, (.185, .22, .058), (0, -27, 0))
def cabelo(): # juba de fogo azul-marinho: uma massa só, com as pontas acesas virando para os lados
    L = vigia.juba(1., 8.0, 1.15)
    def f(p):
        d = np.maximum(vigia.massa(p), -.3 - p[:, 1] - .9 * np.maximum(0, 9.95 - p[:, 2]))
        for one in L: d = smin(d, one(p), .04)
        return d
    m = sculpt(f, (-1.8, -1.0, 6.9), (1.8, 2.6, 11.6), .03, 9800); P, N = np.array(m.P), np.array(m.N); luz = .5 + .5 * N[:, 2] * .7 + .12 * np.abs(N[:, 0])
    def cor(t, e, gap): k = np.clip(.1 + .5 * t ** 1.4 + .3 * e ** 3 * (.3 + t) + .3 * (luz - .5) - .22 * gap, 0, 1); return np.stack([np.interp(k, (0, .3, .62, 1), c) for c in ((3, 8, 34, 116), (8, 34, 92, 186), (58, 134, 214, 246))], 1)
    return [(m, vigia.pinta(P, L, cor, np.tile(V(4, 12, 74), (len(P), 1))) + FIXA)]
def cabeca():
    """Rosto de máscara, medido no quadro de perto: rosto largo com maxilar em V e queixo reto, sobrancelha pesada que tampa o alto dos olhos, nariz curto, olheiras e bochechas
    fundas, boca larga em V com o focinho baixo e os dois dentes só marcados, dois pares de chamas em pé na testa e a pedra de cinco lados. Tudo em relevo, com o risco claro e fino do desenho em volta de cada parte."""
    flat_ = V(1, 1.7, 1) # chama achatada, em lâmina
    def chama(q, pts): c = np.array([p for p, _ in pts], float); return chain(q * flat_, curve([(tuple(np.array(p) * flat_), r) for p, r in pts], 13), .015) / 1.25
    def f(p):
        q = side(p); d = ellipsoid(p, (0, .1, 9.7), (.56, .62, .56)); d = smin(d, ellipsoid(p, (0, -.26, 9.76), (.5, .29, .27)), .06); d = smin(d, cone(p, (0, .12, 8.35), (0, .1, 9.2), .34, .36), .06)
        d = smin(d, chain(q, [((.47, -.1, 9.5), .085), ((.44, -.22, 9.2), .085), ((.33, -.38, 8.93), .085), ((.17, -.5, 8.76), .08), ((0, -.52, 8.75), .08)], .02), .05); d = smin(d, cone(p, (0, -.16, 9.4), (0, -.36, 8.84), .42, .2), .1) # maxilar em V, com o queixo reto
        d = smin(d, chain(p, [((-.16, -.5, 8.94), .12), ((.16, -.5, 8.94), .12)], .03), .06); d = smin(d, ellipsoid(p, (0, -.5, 9.0), (.24, .17, .13)), .05) # focinho largo e baixo
        d = smin(d, chain(q, curve([((.1, -.55, 9.3), .04), ((.28, -.5, 9.33), .06), ((.42, -.32, 9.42), .06), ((.5, -.12, 9.52), .05)], 9), .03), .05) # maçã do rosto
        d = smax(d, -ellipsoid(q, (.27, -.56, 9.15), (.085, .1, .16), (0, 38, 0)), .04) # bochecha funda
        d = smax(d, -fenda(q), .01); d = smin(d, chain(p, curve([((0, -.52, 9.6), .05), ((0, -.61, 9.42), .055), ((0, -.68, 9.24), .062), ((0, -.65, 9.15), .05)], 9), .02), .05); d = smin(d, ellipsoid(q, (.055, -.6, 9.18), (.05, .06, .035)), .03) # nariz curto e reto
        d = smin(d, chain(q, curve([((.035, -.62, 9.515), .045), ((.13, -.66, 9.6), .075), ((.29, -.58, 9.7), .085), ((.44, -.4, 9.76), .06), ((.53, -.24, 9.8), .02)], 13), .015), .02) # sobrancelha pesada em V
        d = smin(d, chama(q, [((.2, -.56, 9.72), .1), ((.29, -.6, 9.9), .115), ((.36, -.6, 10.14), .085), ((.45, -.54, 10.42), .045), ((.53, -.46, 10.66), .004)]), .03) # as chamas em pé
        return smin(d, chama(q, [((.47, -.34, 9.74), .09), ((.56, -.38, 9.92), .105), ((.65, -.38, 10.14), .075), ((.75, -.32, 10.36), .038), ((.84, -.24, 10.56), .004)]), .03)
    m, C = solid(f, (-1.0, -1.1, 7.6), (1.0, 1.0, 10.8), .02, 6600); P = np.array(m.P); C = np.minimum(C * 1.06, 255) * (1 - .55 * np.clip((8.66 - P[:, 2]) / .12, 0, 1))[:, None]; C[fenda(side(P)) < .012] = V(2, 3, 9); parts = [(m, C)]
    ys = np.linspace(-1.05, .2, 301)
    def skin(x, z, lift): # a pele do rosto vista de frente
        d = f(np.stack([np.full(301, x), ys, np.full(301, z)], 1)); hit = np.argmax(d < 0) if (d < 0).any() else 300; return V(x, ys[hit] - lift, z)
    def line(pts, r=.012, n=14, both=True, cor=ESCURO): Q = spline([V(x, 0, z) for x, z in pts], n) if len(pts) > 2 else np.linspace(V(pts[0][0], 0, pts[0][1]), V(pts[1][0], 0, pts[1][1]), n); [parts.append(fio([skin(s * q[0], q[2], .002) for q in Q], r, cor)) for s in ((1, -1) if both else (1,))]
    def stain(A, B, n=17, k=7, both=True): # mancha escura de beira macia: o miolo é azul-marinho e a beira se mistura com a pele
        A, B = [spline([V(x, 0, z) for x, z in c], n) for c in (A, B)]; w = np.minimum(1, 2.6 * np.minimum(np.linspace(0, 1, k), np.linspace(1, 0, k)))[None] * np.minimum(1, 5 * np.minimum(np.linspace(0, 1, n), np.linspace(1, 0, n)) + .25)[:, None]
        for s in ((1, -1) if both else (1,)): G = [[skin(s * q[0], q[2], .006) for q in np.linspace(a, b, k)] for a, b in zip(A, B)]; mm, _ = malha(G, [[(0, -1, 0)] * k] * n, ESCURO); parts.append((mm, V(14, 52, 156) + (ESCURO - V(14, 52, 156)) * w.reshape(-1, 1) + FIXA))
    stain([(-.04, 9.5), (-.055, 9.4), (-.03, 9.27)], [(.04, 9.5), (.055, 9.4), (.03, 9.27)], both=False) # ponte do nariz
    stain([(.13, 9.375), (.26, 9.4), (.4, 9.47)], [(.13, 9.365), (.27, 9.325), (.4, 9.46)]) # olheira
    stain([(.15, 9.09), (.27, 9.22), (.42, 9.36)], [(.15, 9.08), (.29, 9.02), (.42, 9.345)]) # bochecha funda
    line([(.475, 9.46), (.425, 9.2), (.325, 8.97), (.2, 8.83)], .009, cor=CLARO); line([(-.2, 8.83), (-.1, 8.805), (.1, 8.805), (.2, 8.83)], .009, both=False, cor=CLARO) # a boca larga em V, que sobe até a orelha
    line([(.3, 8.99), (.2, 9.065), (.09, 9.095), (0, 9.1)], .008, cor=CLARO) # dobra de cima do focinho
    line([(.15, 9.09), (.27, 9.22), (.42, 9.36)], .008, cor=CLARO); line([(.15, 9.08), (.29, 9.02), (.42, 9.345)], .008, cor=CLARO); line([(.07, 9.17), (.1, 9.24), (.16, 9.31)], .007, cor=CLARO) # bochecha e asa do nariz
    line([(.24 + a * math.cos(t) * .89 - b * math.sin(t) * .45, 9.485 + a * math.cos(t) * .45 + b * math.sin(t) * .89) for a, b in ((.185, .07),) for t in np.linspace(math.pi, TAU, 9)], .008, n=20, cor=CLARO) # beira de baixo do olho
    line([(.02, 9.62), (.045, 9.5), (.12, 9.47), (.28, 9.56), (.44, 9.68), (.5, 9.76)], .009, n=20, cor=CLARO) # beira de baixo da sobrancelha
    for s in (1, -1): # os dois dentes: quadradinhos na cor da pele, só com o risco em volta
        x0, x1, z0, z1 = .05, .135, 8.885, 8.975; Q = [skin(s * x, z, .006) for x, z in [(x0, z1), (x0, z0), (x1, z0), (x1, z1), (x0, z1)]]
        for a, b in zip(Q, Q[1:]): parts.append(fio(np.linspace(a, b, 3), .007, CLARO))
    gem = [(-.115, 9.74), (.115, 9.74), (.19, 9.95), (0, 10.12), (-.19, 9.95)]; mid = 9.915; core = [V(x * .6, -.77, mid + (z - mid) * .6) for x, z in gem]; edge = [V(x, -.68, z) for x, z in gem]; back = [V(x * 1.02, -.42, z) for x, z in gem]
    for i in range(5): # pedra de cinco lados, lapidada
        j = (i + 1) % 5; a = unit(np.cross(edge[j] - edge[i], core[i] - edge[i])); a = a if a[1] < 0 else -a; parts.append(malha([[edge[i], edge[j]], [core[i], core[j]]], [[a, a]] * 2, (V(28, 84, 190), V(44, 112, 212), V(84, 160, 236), V(96, 172, 240), V(40, 104, 206))[i])); b = unit(edge[i] + edge[j] - 2 * V(0, -.68, mid)); parts.append(malha([[back[i], back[j]], [edge[i], edge[j]]], [[b, b]] * 2, V(12, 40, 130)))
    for i in range(5): parts += [fio(np.linspace(a, b, 3), .01, CLARO) for a, b in ((edge[i], edge[(i + 1) % 5]), (core[i], core[(i + 1) % 5]), (edge[i], core[i]))] # arestas da pedra
    front = V(0, -1, 0); parts.append(malha([[core[0], core[1]], [core[4], core[2]], [core[3], core[3]]], [[front, front]] * 3, V(72, 150, 226)))
    for s in (1, -1): # placas ao lado do rosto, com a tira no meio, e a peça redonda escura embaixo
        G = [[(s * math.sin(a) * (r + .06), -math.cos(a) * (r + .06) + .1, z) for a in np.linspace(.95, 1.75, 6)] for z, r in ((9.74, .55), (9.72, .59), (9.42, .61), (9.38, .57))]; parts.append(plate(G, [[.3] * 6, [.62] * 6, [.62] * 6, [.3] * 6], (0, .1, 9.5), .06))
        parts.append(solid(lambda p: ellipsoid(p, (s * .6, -.08, 9.2), (.09, .15, .24), (0, -10 * s, 0)), tuple(np.sort([s * .44, s * .8])[[0]]) + (-.35, 8.9), tuple(np.sort([s * .44, s * .8])[[1]]) + (.1, 9.5), .03, 160)); mm, cc = parts[-1]; cc[:] = ESCURO + FIXA
    return join(*parts, *cabelo())
def olhos(): # em fenda, vermelhos e acesos, com a íris clara e o aro escuro
    m = sculpt(lambda p: ellipsoid(side(p), EYE + V(0, .035, 0), (.145, .1, .042), (0, -27, 0)), (-.5, -.75, 9.3), (.5, -.25, 9.75), .009, 1500); P = np.array(m.P); r = np.hypot(np.abs(P[:, 0]) - EYE[0] + .012, P[:, 2] - EYE[2])[:, None]
    return m, np.where(r < .022, V(255, 170, 150), np.where(r < .04, V(150, 0, 10), V(255, 40, 56)))

LONGA = 1.35 # quanto a perna cresce; o corpo inteiro sobe junto
PERNA = vigia.Perna(HP, KN, AN, LONGA, .86, .94)
CHEST = V(0, 0, 4.9)
PARTS = [("Torso", tronco, CHEST, None), ("Head", cabeca, NECK, "Torso"), ("Glow", olhos, NECK, "Head"), ("Upper", braco, SH, "Torso"), ("Fore", fore, EL, "Upper"), ("Mao", mao, WR, "Fore"), ("Punho", punho, WR, "Fore"),
    ("Aba", aba(1, 62), cintura(31), "Torso"), ("Lado", aba(54, 126, True), cintura(90), "Torso"), ("Rabo", aba(118, 179), cintura(149), "Torso"), ("Thigh", coxa, HP, "Torso"), ("Shin", canela, KN, "Thigh"), ("Foot", pe, AN, "Shin"),
    ("Wing", asa, W1, "Torso"), ("Bainha", presa("bainha"), CHEST, "Torso"), ("Cabo", presa("cabo"), CHEST, "Torso"), ("Sword", lamina, V(0, 0, 0), None)]
SINGLE = {"Torso", "Head", "Glow", "Sword"}
def make(i):
    name = PARTS[i][0]; reset(); m, C = PARTS[i][1]()
    if name != "Glow":
        P, N = np.array(m.P, float), np.array(m.N, float); luz = N[:, 0] * .21 + np.where(N[:, 1] < 0, .585, .5) * np.abs(N[:, 1]) + N[:, 2] * .78 # as costas são o que o jogador mais vê: claras como a frente; no jogo ele é aceso (Neon), que não recebe luz: o volume fica pintado aqui
        eye, sure = C.max(1) < 12, C.max(1) >= FIXA; raw = C - FIXA; C = C * (.74 + .42 * luz + .13 * noise(P * 1.2 + 5) + .05 * noise(P * 3.1 + 19))[:, None] + V(26, 40, 34) * np.clip(luz - .72, 0, 1)[:, None] * 2; C = 255 * (np.clip(C, 0, 255) / 255) ** V(1.4, 1.5, 1.95); C[eye] = V(2, 3, 9); C[sure] = raw[sure] # aceso clareia muito: a tinta vai mais funda para sobrar o azul da folha
        if name in ("Thigh", "Shin"): # em volta do joelho as duas peças têm a mesma tinta: a emenda não aparece
            w = (np.clip((P[:, 2] - 2.34) / .1, 0, 1) if name == "Shin" else np.clip((KN[2] + 1.5 - P[:, 2]) / 1.1, 0, 1))[:, None] * .85 * ~sure[:, None]; C = C + ((V(34, 96, 200) + V(30, 50, 46) * (luz[:, None] - .5)) - C) * w
        if name == "Sword": k = np.clip((-P[:, 1] - 1.5) / 3, 0, 1)[:, None] * (P[:, 1] < -.8)[:, None]; C = C * (1 - .45 * k) + V(150, 214, 255) * .45 * k # a lâmina clareia até a ponta
    return [tuple(v) for v in m.P], [tuple(v) for v in m.N], m.T, m.G, np.clip(C, 0, 255)
def cached(i):
    folder = os.environ.get("SAMURAI_CACHE"); path = folder and os.path.join(folder, PARTS[i][0] + ".pk")
    if path and os.path.exists(path): return pickle.load(open(path, "rb"))
    got = make(i)
    if path: pickle.dump(got, open(path, "wb"))
    return got
LINHA = {"Head": .017, "Mao": .02, "Punho": .02, "Sword": .03, "Cabo": .022, "Bainha": .022} # grossura do contorno
def casca(job): # contorno do desenho: a mesma forma, um tico maior e virada do avesso; só aparece como um risco claro em volta de cada placa, pena, dobra e mecha
    name, P, N, T, G = job; P, N = np.array(P, float), np.array(N, float); T = np.array([t for t, g in zip(T, G) if g != "risco"]); _, first, own = np.unique(np.round(P, 4), axis=0, return_index=True, return_inverse=True); own = own.reshape(-1)
    M = np.zeros((len(first), 3)); np.add.at(M, own, N); M /= np.maximum(np.linalg.norm(M, axis=1, keepdims=True), 1e-9); T = own[T]; T = T[(T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2])]; Q = P[first] + M * LINHA.get(name, .028)
    used = np.unique(T); to = np.zeros(len(Q), int); to[used] = np.arange(len(used)); Q, T = Q[used], to[T]; reset(); me = bpy.data.meshes.new("casca"); me.from_pydata(Q.tolist(), [], T.tolist()); me.update(); o = bpy.data.objects.new("casca", me); bpy.context.collection.objects.link(o)
    apply(o, "DECIMATE", ratio=.4 if len(T) > 1200 else .8, use_collapse_triangulate=True); me = o.data; me.calc_loop_triangles(); m = Mesh(); m.add(np.array([v.co[:] for v in me.vertices]), -np.array([v.normal[:] for v in me.vertices]), [tuple(t.vertices)[::-1] for t in me.loop_triangles], "linha"); return m
def main():
    order = sorted(range(len(PARTS)), key=lambda i: -(PARTS[i][0] in ("Torso", "Head", "Wing", "Bainha", "Upper")))
    with Pool(4) as pool: got = pool.map(cached, order, 1)
    with Pool(4) as pool: linhas = dict(zip([PARTS[i][0] for i in order], pool.map(casca, [(PARTS[i][0],) + got[k][:4] for k, i in enumerate(order)], 1)))
    out, paint = [], {"base": (255, 255, 255), "risco": (255, 255, 255), "linha": tuple(CLARO)}; dim = [1.]
    for i in range(len(PARTS)):
        name, _, joint, parent = PARTS[i]; P, N, T, G, C = got[order.index(i)]; L = linhas[name] if name != "Glow" else Mesh(); n = len(P); P, N = list(P) + [tuple(v) for v in L.P], list(N) + [tuple(v) for v in L.N]; extra = [tuple(i + n for i in t) for t in L.T]; m = Mesh(); P, N, joint = np.array(P, float), np.array(N, float), PERNA.junta(joint, {'Shin': 'canela', 'Foot': 'pe', 'Sword': 'pe'}.get(name))
        if name in ("Thigh", "Shin"): P, N = PERNA.estica(P, N, name == "Shin")
        elif name not in ("Foot", "Sword"): P = P + V(0, 0, LONGA)
        m.P, m.N, m.T, m.G = [np.array(v) for v in P], [np.array(v) for v in N], list(T) + extra, list(G) + ["linha"] * len(extra); table = {key(p): c / 255 for p, c in zip(P, C)}
        look = lambda s, t=table: lambda p, n, g: (1. if g == "linha" else t[key(V(p[0] * s, p[1], p[2]))]) * dim[0]
        if name == "Head": # malha grande demais para uma peça só: o contorno da cabeça vai numa peça própria
            a, b = Mesh(), Mesh()
            for q, take in ((a, lambda g: g == "base"), (b, lambda g: g != "base")): q.P, q.N, q.T, q.G = m.P, m.N, [t for t, g in zip(m.T, m.G) if take(g)], [g for g in m.G if take(g)]
            out += [(name, a, paint, look(1), joint, parent), ("Linha", b, paint, look(1), joint, "Head")]; continue
        if name in SINGLE: out.append((name, m, paint, look(1), joint, parent)); continue
        for mark, mesh, s in (("L", m, 1), ("R", mirror(m), -1)): out.append((mark + name, mesh, paint, look(s), joint * V(s, 1, 1), parent if parent in SINGLE else mark + parent))
    export("Colosso", out, sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2:
        dim[0] = .7; reset(); names = {o[0]: o for o in out}; world = {}; view = sys.argv[3] if len(sys.argv) > 3 else "frente"
        turn = {} if view in ("lado", "perfil") else {"LUpper": (0, -48, 0), "RUpper": (0, 48, 0), "LFore": (0, 0, -70), "RFore": (0, 0, 70)}
        def place(n):
            if n not in world: o = names[n]; M = np.eye(4); M[:3, :3] = rot(*turn.get(n, (0, 0, 0))); M[:3, 3] = o[4] - M[:3, :3] @ o[4]; world[n] = (place(o[5]) if o[5] else np.eye(4)) @ M
            return world[n]
        put = [(o[1], o[2], o[3], place(o[0])) for o in out if o[0] != "Sword" and "Punho" not in o[0]]
        cam = {"frente": ((0, -34, 7), (0, 0, 6.5), 58), "costas": ((-5, 34, 9), (0, 0, 6.5), 58), "lado": ((-34, -2, 7), (0, 0, 6.5), 58), "tres": ((14, -27, 11), (0, 0, 6.5), 58), "rosto": ((1.0, -6.6, 11.1), (0, 0, 10.95), 45), "perfil": ((-7.5, -.6, 11.1), (0, .5, 10.8), 45), "mao": ((6, -9, 8.8), (2.2, -.2, 6.9), 50)}[view]
        if view == "mao": M = np.eye(4); M[:3, 3] = V(3.6, -1, 5.5); s = names["Sword"]; put.append((s[1], s[2], s[3], M))
        photo(put, sys.argv[2], *cam, (1200, 960))
if __name__ == "__main__": main()
