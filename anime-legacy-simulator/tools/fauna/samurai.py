"""Colosso samurai: o corpo do gigante azul da Madaro Utchira, esculpido pela folha azul do dono do jogo: quimono cruzado, corda trançada na
cintura, saia de pregas com placas dos lados, ombreiras em lâminas, braços enfaixados com pulseira de corda, mãos abertas de cinco dedos, calça
larga, sandálias de palha, asas de penas compridas e quatro katanas na cintura. A cabeça é a do corpo inteiro da folha (cabelo em pontas, nariz
comprido, sem chifre): as duas cabeças do quadro de detalhe ficaram de fora, como ele pediu.

Uso: python samurai.py pasta_saida [foto.png] [frente|costas|lado|tres|rosto|mao]      SAMURAI_CACHE=pasta guarda as peças prontas
Mesmas juntas do colosso.py: frente = -Y, pés no chão, 11 unidades até a ponta do cabelo. Esculpe o lado esquerdo (x > 0); o direito é espelho.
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

def coxa(): return solid(lambda p: smin(cone(p, HP, KN + V(0, .02, .15), .7, .7), ellipsoid(p, KN + V(0, .04, .2), (.76, .74, .56)), .1) + folds(p, 3.0, -.05) + folds(p, 5.2, -.02, -1.4), (-.3, -1.05, 1.9), (1.95, 1.05, 5.6), .042, 1500)
def canela():
    def f(p):
        x, y, z = p[:, 0] - .98, p[:, 1], p[:, 2]; a = np.arctan2(x, -y); r = np.hypot(x, y)
        d = ellipsoid(p, KN + V(.02, .06, -.02), (.72, .72, .72)) + folds(p, 4.2, -.04); d = np.minimum(d, ring(p, (.98, .02, 2.05), .5, .07, 10)) # a calça estufa e é amarrada embaixo do joelho
        k = np.clip((2.0 - z) / .86, 0, 1); slit = np.abs(a - .25) * r; d = np.minimum(d, np.maximum(np.maximum(np.abs(r - (.5 + .13 * k) - .01 * np.sin(a * 5) * k) - .05, np.maximum(z - 2.0, 1.14 + .03 * np.sin(a * 3) - z)), .05 * k - slit)) # barra solta, com a fenda na frente
        t = (z - .5) / 1.6; leg = cone(p, (.98, .04, 2.1), tuple(AN), .42, .31); return np.minimum(d, leg - .03 * np.mod(z * 4.2 + a / TAU, 1) ** 2) # perna enfaixada
    return solid(f, (.1, -.95, .25), (1.85, 1.0, 3.5), .034, 2300)
def pe():
    def f(p):
        x = p[:, 0] - 1.02; d = smin(cone(p, AN + V(0, .02, .1), (1.02, .06, .36), .31, .3), ellipsoid(p, (1.03, -.36, .3), (.35, .66, .24)), .12); d = smin(d, ellipsoid(p, (1.02, .24, .3), (.29, .3, .27)), .08)
        d = d - .02 * np.mod(p[:, 2] * 4.2 + np.arctan2(x, -p[:, 1]) / TAU, 1) ** 2 * (p[:, 2] > .55)
        for k in range(5): d = smin(d, ellipsoid(p, (1.02 + (k - 2) * .13 + .02, -.98 + abs(k - 1.2) * .045, .22), (.082 if k != 0 else .1, .15, .1)), .02) # dedos do pé
        yy = np.clip(p[:, 1], -.86, .28); sole = np.hypot(x - .01, p[:, 1] - yy) - .4 + .05 * np.clip(p[:, 1] + .2, 0, 1); weave = .012 * np.sin(p[:, 1] * 40); d = np.minimum(d, np.maximum(sole, np.abs(p[:, 2] - .08) - .08) - .015 + weave) # sola de palha
        for s in (-1, 1): d = np.minimum(d, rope(p, [(1.02, -.78, .4), (1.02 + s * .2, -.42, .56), (1.02 + s * .37, .02, .22)], .055, 16)) # tiras
        return np.maximum(np.minimum(d, ring(p, (1.02, .04, .62), .34, .05, 9)), -p[:, 2])
    return solid(f, (.45, -1.35, -.05), (1.6, .8, 1.0), .026, 1900)

BONE = [V(.5, .85, 7.5), V(1.05, 1.1, 8.4), V(1.75, 1.32, 9.7), V(2.55, 1.45, 11.0), V(3.9, 1.6, 10.25), V(4.95, 1.75, 8.75), V(5.9, 1.85, 7.0), V(6.55, 1.9, 5.0), V(6.8, 1.9, 3.2)]
def asa():
    """Asa de pássaro fechada em arco: osso com garra no alto e três fileiras de penas que caem quase retas, as de fora mais compridas."""
    B = spline(BONE, 121); wide = np.interp(np.linspace(0, 1, 121), [0, .2, .42, .7, 1], [.34, .24, .27, .19, .06]); parts = []
    def f(p):
        d = chain(p, [(tuple(B[i]), wide[i]) for i in range(0, 121, 6)], .04); k = V(2.55, 1.42, 11.05); return smin(d, chain(p, curve([(tuple(k + V(.1, 0, -.1)), .27), (tuple(k + V(-.08, -.03, .22)), .2), (tuple(k + V(-.36, -.07, .34)), .12), (tuple(k + V(-.62, -.1, .22)), .01)], 9), .04), .05) # garra
    parts.append(solid(f, (.05, .35, 2.9), (7.2, 2.35, 11.8), .055, 1500)); rng = np.random.RandomState(4); face = V(0, -1, 0)
    def row(count, a, b, tips, w, depth, tone, shrink=1., tris=9):
        T = spline([V(*t) for t in tips], 101)
        for i in range(count):
            u = i / (count - 1); r = B[int((a + (b - a) * u) * 120)] + V(0, depth + .03 * (i % 2), 0); tip = T[int(u * 100)] + V(rng.uniform(-.05, .05), depth + .1, rng.uniform(-.08, .08)); way = tip - r
            parts.append(plume(r, way, face, np.linalg.norm(way), w * (.85 + .3 * u), -.05, .055, (.55, .86, 1, 1, .84), ridge=.9, tone=tone - .22 + rng.uniform(-.05, .05), rows=tris, barbs=False))
    row(13, .3, .985, [(1.35, 1.2, 6.9), (2.1, 1.4, 6.1), (3.1, 1.6, 5.2), (4.0, 1.7, 4.4), (4.9, 1.8, 3.2), (5.8, 1.9, 1.9), (6.5, 1.9, .7)], .82, .1, -.1)
    row(13, .26, .93, [(1.35, 1.2, 7.7), (2.2, 1.35, 7.5), (3.2, 1.5, 7.2), (4.2, 1.6, 6.6), (5.1, 1.75, 5.8), (5.9, 1.85, 4.9), (6.45, 1.9, 3.9)], .74, -.02, .02, tris=8)
    row(12, .24, .86, [(1.5, 1.2, 8.5), (2.2, 1.35, 8.9), (3.0, 1.45, 9.0), (3.9, 1.55, 8.6), (4.7, 1.7, 7.7), (5.5, 1.8, 6.7), (6.1, 1.85, 5.6)], .62, -.13, .12, tris=7)
    return join(*parts)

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

NECK = V(0, .05, 8.45)
EYE = V(.225, -.5, 9.5)
def fenda(q): return ellipsoid(q, EYE, (.17, .22, .05), (0, -24, 0))
def cabeca():
    S = V(0, .08, 9.66); hair = []
    way = lambda a: V(math.sin(math.radians(a)), 0, math.cos(math.radians(a)))
    def tuft(root, mid, tip, fat): hair.append(curve([(tuple(root), fat * .8), (tuple(root * .55 + mid * .45), fat), (tuple(mid), fat * .72), (tuple(tip), .016)], 9)) # mecha em lâmina: grossa na raiz, ponta fina
    for a, reach, y in [(-68, .98, -.2), (-50, 1.2, -.28), (-33, 1.12, -.34), (-20, 1.4, -.3), (-7, 1.24, -.36), (6, 1.5, -.28), (19, 1.2, -.36), (32, 1.36, -.3), (48, 1.14, -.3), (66, 1.0, -.2)]: tuft(S + way(a) * .42 + V(0, y, 0), S + way(a) * (.42 + reach) / 2 + V(0, y + .02, 0), S + way(a + 5) * reach + V(0, y + .22, 0), .125) # coroa da frente
    for a, reach in [(-60, 1.12), (-38, 1.34), (-14, 1.46), (9, 1.5), (30, 1.4), (55, 1.2)]: tuft(S + way(a) * .4 + V(0, .05, 0), S + way(a) * .82 + V(0, .32, 0), S + way(a) * reach * .84 + V(0, .95, 0), .15)
    for z0, long, out, xs in ((10.05, .45, 1.55, (-.42, -.14, .16, .44)), (9.75, .7, 1.75, (-.6, -.3, 0, .3, .6)), (9.35, 1.1, 1.85, (-.62, -.36, -.12, .14, .38, .62)), (8.95, 1.6, 1.8, (-.58, -.3, 0, .3, .58)), (8.6, 2.1, 1.66, (-.5, -.24, .02, .26, .5)), (8.4, 2.7, 1.45, (-.3, -.1, .12, .3))): # juba arrepiada descendo pelas costas
        for i, x in enumerate(xs): k = .12 * (i % 2); tuft(V(x * .8, .3, z0), V(x * 1.15, .55 + .28 * out + k, z0 - .3 * long), V(x * 1.4, out + k, z0 - long - k), .165)
    def near(p, one):
        Q = np.array([c for c, _ in one], float); R = max(r for _, r in one); out = np.linalg.norm(np.maximum(np.maximum(Q.min(0) - R - p, p - Q.max(0) - R), 0), axis=1) + .02; k = out < .16
        if k.any(): out[k] = chain(p[k], one, .03)
        return out
    def lines(p): # riscos de tinta: boca fechada e séria, rugas da bochecha
        x, z = np.abs(p[:, 0]), p[:, 2]; a = np.maximum(np.abs(z - 9.05 + .28 * np.clip(x - .02, 0, 1) ** 1.2), x - .24); b = np.maximum(np.abs(z - 9.32 - .3 * (x - .14) + .9 * np.clip(x - .24, 0, 1) ** 1.3 * 2), np.abs(x - .27) - .13); return np.maximum(np.minimum(a, b), p[:, 1] + .22)
    def f(p):
        q = side(p); y, z = p[:, 1], p[:, 2]; d = ellipsoid(p, S, (.52, .6, .6)); d = smin(d, ellipsoid(p, (0, -.34, 9.8), (.44, .26, .2)), .06); d = smin(d, cone(p, (0, .08, 8.35), (0, .06, 9.2), .36, .36), .08)
        d = smin(d, cone(p, (0, -.12, 9.35), (0, -.32, 8.86), .43, .22), .12); d = smin(d, chain(q, [((.42, 0, 9.3), .1), ((.37, -.14, 8.98), .1), ((.17, -.4, 8.76), .1), ((0, -.5, 8.7), .13)], .03), .06)
        d = smin(d, chain(q, [((.1, -.54, 9.36), .05), ((.27, -.5, 9.37), .07), ((.43, -.22, 9.45), .07)], .05), .08); d = smin(d, chain(q, [((.04, -.58, 9.6), .06), ((.22, -.56, 9.67), .075), ((.46, -.36, 9.86), .06)], .04), .06) # maçã e sobrancelha brava
        d = smax(d, -fenda(q), .012); d = smin(d, chain(p, curve([((0, -.46, 9.58), .1), ((0, -.7, 9.48), .115), ((0, -1.05, 9.4), .085), ((0, -1.42, 9.44), .03)], 9), .03), .06) # nariz comprido, com a ponta para cima
        d = smin(d, ellipsoid(p, (0, -.42, 9.1), (.24, .18, .2)), .06); d = d + .024 * np.clip(1 - lines(p) / .016, 0, 1)
        band = np.hypot(p[:, 0] / .56, (y - .06) / .62) - 1; d = np.minimum(d, np.maximum(np.abs(band) * .56 - .05, np.abs(z - 9.95 - .2 * np.abs(p[:, 0])) - .05) - .01); d = np.minimum(d, ellipsoid(p, (0, -.63, 9.93), (.12, .12, .12))) # faixa da testa com a pedra redonda
        c, s_ = math.cos(.5), math.sin(.5)
        for cx, cz, w, h, t in ((.7, 10.12, .17, .1, .7), (.6, 9.7, .16, .09, .35)): u, v = (q[:, 0] - cx) * math.cos(t) + (z - cz) * math.sin(t), -(q[:, 0] - cx) * math.sin(t) + (z - cz) * math.cos(t); d = np.minimum(d, np.maximum(np.maximum(np.abs(u) - w, np.abs(v) - h * (1 + .5 * (u / w))), np.abs(y + .2 + .35 * (q[:, 0] - .5)) - .035) - .012) # abas retas nas têmporas
        for k in range(3): d = np.minimum(d, np.maximum(np.abs(np.hypot(q[:, 0], y - .1) - .6 - .05 * k - .15 * (9.2 - .2 * k - z)) - .03, np.maximum(np.abs(z - 9.2 + .2 * k) - .12, np.abs(np.arctan2(q[:, 0], -(y - .1)) - 1.55) - .55)) - .008) # lâminas que protegem as orelhas
        for one in hair: d = smin(d, near(p, one), .02)
        return d
    m, C = solid(f, (-1.35, -1.6, 5.7), (1.35, 2.25, 11.35), .025, 13000); P = np.array(m.P); q = side(P)
    C *= (1 - .75 * np.clip(1.5 - lines(P) / .014, 0, 1) * (P[:, 1] < -.3))[:, None]; n = np.sort(np.stack([near(P, o) for o in hair]), 0); C *= (1 - .7 * np.clip(1.5 - (n[1] - n[0]) / .025, 0, 1) * (n[0] < .03))[:, None]; C[fenda(q) < .01] = V(3, 8, 26)
    return m, C
def olhos(): m = sculpt(lambda p: ellipsoid(side(p), EYE + V(0, .06, 0), (.125, .08, .034), (0, -24, 0)), (-.5, -.7, 9.3), (.5, -.25, 9.7), .013, 260); return m, np.tile(V(196, 234, 255), (len(m.P), 1))

CHEST = V(0, 0, 4.9)
PARTS = [("Torso", tronco, CHEST, None), ("Head", cabeca, NECK, "Torso"), ("Glow", olhos, NECK, "Head"), ("Upper", braco, SH, "Torso"), ("Fore", fore, EL, "Upper"), ("Mao", mao, WR, "Fore"), ("Punho", punho, WR, "Fore"),
    ("Aba", aba(1, 62), cintura(31), "Torso"), ("Lado", aba(54, 126, True), cintura(90), "Torso"), ("Rabo", aba(118, 179), cintura(149), "Torso"), ("Thigh", coxa, HP, "Torso"), ("Shin", canela, KN, "Thigh"), ("Foot", pe, AN, "Shin"),
    ("Wing", asa, W1, "Torso"), ("Bainha", presa("bainha"), CHEST, "Torso"), ("Cabo", presa("cabo"), CHEST, "Torso"), ("Sword", lamina, V(0, 0, 0), None)]
SINGLE = {"Torso", "Head", "Glow", "Sword"}
def make(i):
    name = PARTS[i][0]; reset(); m, C = PARTS[i][1]()
    if name != "Glow":
        P, N = np.array(m.P, float), np.array(m.N, float); C = C * (1.12 + .1 * noise(P * 1.2 + 5) + .06 * noise(P * 3.1 + 19) + .1 * N[:, 2])[:, None]
        if name == "Sword": k = np.clip((-P[:, 1] - 1.5) / 3, 0, 1)[:, None] * (P[:, 1] < -.8)[:, None]; C = C * (1 - .45 * k) + V(150, 214, 255) * .45 * k # a lâmina clareia até a ponta
    return [tuple(v) for v in m.P], [tuple(v) for v in m.N], m.T, m.G, np.clip(C, 0, 255)
def cached(i):
    folder = os.environ.get("SAMURAI_CACHE"); path = folder and os.path.join(folder, PARTS[i][0] + ".pk")
    if path and os.path.exists(path): return pickle.load(open(path, "rb"))
    got = make(i)
    if path: pickle.dump(got, open(path, "wb"))
    return got
def main():
    order = sorted(range(len(PARTS)), key=lambda i: -(PARTS[i][0] in ("Torso", "Head", "Wing", "Bainha", "Upper")))
    with Pool(4) as pool: got = pool.map(cached, order, 1)
    out, paint = [], {"base": (255, 255, 255)}; dim = [1.]
    for i in range(len(PARTS)):
        name, _, joint, parent = PARTS[i]; P, N, T, G, C = got[order.index(i)]; m = Mesh(); m.P, m.N, m.T, m.G = [np.array(v) for v in P], [np.array(v) for v in N], T, G; table = {key(p): c / 255 for p, c in zip(P, C)}
        look = lambda s, t=table: lambda p, n, g: t[key(V(p[0] * s, p[1], p[2]))] * dim[0]
        if name in SINGLE: out.append((name, m, paint, look(1), joint, parent)); continue
        for mark, mesh, s in (("L", m, 1), ("R", mirror(m), -1)): out.append((mark + name, mesh, paint, look(s), joint * V(s, 1, 1), parent if parent in SINGLE else mark + parent))
    export("Colosso", out, sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2:
        dim[0] = .7; reset(); names = {o[0]: o for o in out}; world = {}; view = sys.argv[3] if len(sys.argv) > 3 else "frente"
        turn = {} if view == "lado" else {"LUpper": (0, -48, 0), "RUpper": (0, 48, 0), "LFore": (0, 0, -70), "RFore": (0, 0, 70)}
        def place(n):
            if n not in world: o = names[n]; M = np.eye(4); M[:3, :3] = rot(*turn.get(n, (0, 0, 0))); M[:3, 3] = o[4] - M[:3, :3] @ o[4]; world[n] = (place(o[5]) if o[5] else np.eye(4)) @ M
            return world[n]
        put = [(o[1], o[2], o[3], place(o[0])) for o in out if o[0] != "Sword" and "Punho" not in o[0]]
        cam = {"frente": ((0, -31, 6.4), (0, 0, 5.9), 58), "costas": ((-5, 31, 8), (0, 0, 5.9), 58), "lado": ((-31, -2, 6), (0, 0, 5.8), 58), "tres": ((14, -24, 10), (0, 0, 5.8), 58), "rosto": ((2.2, -7.2, 10), (0, 0, 9.4), 52), "mao": ((6, -9, 7.5), (2.2, -.2, 5.6), 50)}[view]
        if view == "mao": M = np.eye(4); M[:3, 3] = V(3.6, -1, 4.2); s = names["Sword"]; put.append((s[1], s[2], s[3], M))
        photo(put, sys.argv[2], *cam, (1200, 960))
if __name__ == "__main__": main()
