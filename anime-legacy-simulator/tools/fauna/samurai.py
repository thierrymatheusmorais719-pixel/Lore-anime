"""Colosso samurai: o corpo do gigante azul da Madaro Utchira, esculpido pela folha azul do dono do jogo: quimono cruzado, corda trançada na
cintura, saia de pregas com placas dos lados, ombreiras em lâminas, braços enfaixados com pulseira de corda, mãos abertas de cinco dedos, calça
larga, sandálias de palha, asas de penas compridas e quatro katanas na cintura. A cabeça é a do corpo inteiro da folha (cabelo em pontas, nariz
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
def mecha(root, mid, tip, wide, thick=.11, tone=0., rows=8):
    """Mecha de cabelo em lâmina larga: nasce em root, passa por mid e afina até a ponta em tip; a quina do meio fica para fora da cabeça."""
    G = spline([V(*root), V(*mid), V(*tip)], rows); t = np.linspace(0, 1, rows); w = np.interp(t, [0, .3, .62, .86, 1], [.62, 1, .84, .42, .01]) * wide / 2; W = np.gradient(G, axis=0); m = Mesh(); C = []; U = np.array([-1, -.5, 0, .5, 1.])
    W /= np.linalg.norm(W, axis=1, keepdims=True); O = G - V(0, .15, 9.6); O[:, 1] *= .6; O -= W * (O * W).sum(1, keepdims=True); O /= np.maximum(np.linalg.norm(O, axis=1, keepdims=True), 1e-6); A = np.cross(W, O)
    for s in (1, -1):
        h = np.array([0, .5, 1, .5, 0]) * thick * s * (1 if s > 0 else .5); Q = G[:, None] + A[:, None] * (U[None] * w[:, None])[..., None] + O[:, None] * (h[None] * np.minimum(1, w / wide * 2.4)[:, None])[..., None]
        N = O[:, None] * s * .8 + A[:, None] * U[None, :, None] * .75; N /= np.linalg.norm(N, axis=2, keepdims=True); q, n, T = Q.reshape(-1, 3), N.reshape(-1, 3), []
        for i in range(rows - 1):
            for j in range(4): p = i * 5 + j; T += [k if np.cross(q[k[1]] - q[k[0]], q[k[2]] - q[k[0]]) @ n[p] > 0 else (k[0], k[2], k[1]) for k in ((p, p + 1, p + 6), (p, p + 6, p + 5))]
        m.add(q, n, T, "base"); K = np.array([.02, .5, .78, .4, .02])[None] + (t[:, None] - .45) * .42 + tone - (.25 if s < 0 else 0); C.append(vigia.ramp(np.clip(K, 0, 1).ravel()))
    return m, np.concatenate(C)
def cabelo(): # as pontas foram medidas na folha, de frente e de lado
    L = []; both_ = lambda r, m, t, w, **k: [L.append(mecha(V(*r) * V(s, 1, 1), V(*m) * V(s, 1, 1), V(*t) * V(s, 1, 1), w, **k)) for s in (1, -1)]
    for x0, xm, xt, zt, w in ((-.3, -.4, -.5, 10.86, .36), (-.14, -.24, -.24, 10.98, .4), (.02, .06, .12, 11.1, .44), (.17, .27, .36, 10.92, .38), (.32, .46, .58, 10.98, .36)): L.append(mecha((x0, -.55, 9.86), (xm, -.44, 10.42), (xt * 1.12, -.04, zt + .1), w * 1.05, tone=.08))
    for x, y, z in ((-.42, .8, 10.96), (-.14, 1.0, 11.08), (.18, .96, 11.02), (.46, .84, 10.94)): L.append(mecha((x * .7, -.3, 10.2), (x * 1.05, .1, 10.72), (x * 1.3, y, z), .46))
    both_((.42, -.34, 9.95), (.6, -.24, 10.28), (.76, -.06, 10.8), .3); both_((.5, -.2, 9.85), (.74, -.08, 10.14), (.96, .1, 10.62), .3); both_((.5, -.05, 9.8), (.8, .3, 10.2), (.96, .95, 10.62), .36, tone=-.06)
    for x, y, z in ((-.62, 1.3, 10.72), (-.2, 1.56, 10.72), (.24, 1.6, 10.66), (.64, 1.36, 10.74)): L.append(mecha((x * .7, .1, 10.25), (x * 1.1, .7, 10.55), (x * 1.3, y, z), .5, tone=-.04))
    for x, y, z in ((-.84, 1.6, 10.2), (-.42, 1.88, 10.36), (0, 1.98, 10.3), (.42, 1.9, 10.34), (.84, 1.62, 10.22)): L.append(mecha((x * .6, .35, 10.05), (x, 1.05, 10.3), (x * 1.15, y, z), .52, tone=-.02))
    for x, y, z in ((-.7, 1.82, 9.5), (-.24, 2.06, 9.56), (.24, 2.08, 9.48), (.7, 1.8, 9.52)): L.append(mecha((x * .7, .45, 9.85), (x * 1.1, 1.25, 9.98), (x * 1.3, y, z), .52))
    for x, y, z in ((-.8, 1.7, 8.86), (-.4, 1.98, 8.98), (.02, 2.06, 8.92), (.42, 1.96, 9.0), (.8, 1.72, 8.84)): L.append(mecha((x * .65, .5, 9.55), (x * 1.05, 1.25, 9.5), (x * 1.2, y, z), .5, tone=-.05))
    for x, y, z in ((-.62, 1.5, 8.3), (-.22, 1.76, 8.42), (.2, 1.8, 8.36), (.6, 1.52, 8.32)): L.append(mecha((x * .7, .45, 9.25), (x * 1.1, 1.05, 9.05), (x * 1.2, y, z), .48, tone=-.1))
    for x, y, z in ((-.4, 1.2, 7.9), (0, 1.4, 7.95), (.4, 1.22, 7.88)): L.append(mecha((x * .8, .4, 8.95), (x * 1.1, .85, 8.6), (x * 1.2, y, z), .42, tone=-.14))
    both_((.54, .1, 9.65), (.78, .3, 9.5), (1.02, .5, 9.12), .34, tone=-.1); both_((.52, .2, 9.4), (.76, .5, 9.15), (.94, .85, 8.72), .36, tone=-.14)
    return L
def cabeca():
    S = V(0, .08, 9.62)
    def lines(p): # riscos fundos do rosto: boca fechada e séria, o vinco que desce do nariz e as rugas da bochecha
        x, z = np.abs(p[:, 0]), p[:, 2]; a = np.maximum(np.abs(z - 9.04 + .3 * np.clip(x - .04, 0, 1) ** 1.2), x - .23); b = np.maximum(np.abs(x - .13 - .62 * (9.32 - z) + .5 * np.clip(9.1 - z, 0, 1)), np.abs(z - 9.12) - .2); c = np.maximum(np.abs(x - .27 - .5 * (9.3 - z)), np.abs(z - 9.17) - .12)
        return np.maximum(np.minimum(np.minimum(a, b), c), p[:, 1] + .16)
    def f(p):
        q = side(p); z = p[:, 2]; d = ellipsoid(p, S, (.52, .6, .6)); d = smin(d, ellipsoid(p, (0, -.32, 9.78), (.44, .26, .2)), .06); d = smin(d, cone(p, (0, .1, 8.35), (0, .08, 9.2), .33, .33), .06)
        d = smin(d, cone(p, (0, -.12, 9.36), (0, -.36, 8.84), .43, .17), .1); d = smin(d, chain(q, [((.43, -.02, 9.34), .09), ((.33, -.2, 9.0), .085), ((.15, -.44, 8.78), .085), ((0, -.52, 8.74), .115)], .03), .05) # queixo que afina
        d = smin(d, chain(q, [((.12, -.53, 9.35), .05), ((.29, -.47, 9.33), .07), ((.45, -.2, 9.42), .07)], .05), .07) # maçãs do rosto
        d = smax(d, -fenda(q), .012)
        d = smin(d, chain(p, curve([((0, -.46, 9.6), .1), ((0, -.72, 9.42), .12), ((0, -1.0, 9.36), .085), ((0, -1.26, 9.42), .03)], 9), .03), .06) # nariz comprido
        d = smin(d, ellipsoid(p, (0, -.44, 9.1), (.21, .17, .2)), .06); d = d + .03 * np.clip(1 - lines(p) / .02, 0, 1)
        d = np.minimum(d, chain(q, curve([((.07, -.63, 9.66), .075), ((.24, -.62, 9.73), .105), ((.45, -.47, 9.94), .115), ((.62, -.33, 10.24), .085), ((.75, -.2, 10.6), .012)], 11), .015)) # sobrancelhas bravas que sobem pela testa e terminam em ponta
        d = np.minimum(d, ellipsoid(p, (0, -.64, 9.97), (.13, .13, .13))); d = np.minimum(d, ellipsoid(p, (0, -.64, 9.76), (.06, .06, .07))) # pedra redonda
        return d
    m, C = solid(f, (-1.0, -1.5, 7.6), (1.0, 1.0, 10.8), .023, 6200); P = np.array(m.P)
    C *= (1 - .8 * np.clip(1.5 - lines(P) / .017, 0, 1) * (P[:, 1] < -.3))[:, None]; C[fenda(side(P)) < .014] = V(2, 3, 9)
    C *= (1 - .55 * np.clip((8.66 - P[:, 2]) / .15, 0, 1))[:, None]; parts = [(m, C)] # pescoço na sombra do queixo
    for s in (1, -1):
        G = [[(s * (.5 + .56 * u), -.3 + .22 * u - .05 * abs(v - .5), 9.6 + .06 * u + (.3 + .1 * u) * v + .13 * u * u) for v in np.linspace(0, 1, 5)] for u in (0, .1, .5, .84)]; G.append([(s * (.5 + .56 * (1.0 if v in (0, 1) else .86)), -.09, 9.79 + .4 * v) for v in np.linspace(0, 1, 5)])
        parts.append(plate(G, [[.1] * 5, [.1, .5, .56, .5, .7], [.12, .54, .6, .54, .75], [.14, .58, .64, .58, .8], [.2, .3, .3, .3, .5]], (0, .6, 9.8), .07)) # abas das têmporas, com o corte na ponta
        for k in range(3): # protetores de orelha: três lâminas que descem ao lado do queixo
            z1, r = 9.58 - .27 * k, .58 + .05 * k; G = [[(s * math.sin(a) * (r + dr), -math.cos(a) * (r + dr) + .1, z) for a in np.linspace(.95, 2.1, 7)] for z, dr in ((z1, 0), (z1 - .04, .03), (z1 - .27, .07), (z1 - .33, .06))]
            parts.append(plate(G, [[.1] * 7, [.08] + [.46] * 5 + [.08], [.1] + [.52] * 5 + [.1], [.72] * 7], (0, .1, 9.2), .06))
    return join(*parts, *cabelo())
def olhos(): # vermelhos e acesos, no fundo preto
    m = sculpt(lambda p: ellipsoid(side(p), EYE + V(0, .03, 0), (.15, .1, .052), (0, -24, 0)), (-.5, -.75, 9.3), (.5, -.25, 9.75), .013, 260); P = np.array(m.P); hot = np.clip(1.3 - np.hypot((np.abs(P[:, 0]) - EYE[0]) / .07, (P[:, 2] - EYE[2]) / .05), 0, 1)[:, None]
    return m, V(255, 16, 20) * (1 - .45 * hot) + V(255, 140, 110) * .45 * hot

LONGA = 1.35 # quanto a perna cresce; o corpo inteiro sobe junto
PERNA = vigia.Perna(HP, KN, AN, LONGA, .8, .94)
CHEST = V(0, 0, 4.9)
PARTS = [("Torso", tronco, CHEST, None), ("Head", cabeca, NECK, "Torso"), ("Glow", olhos, NECK, "Head"), ("Upper", braco, SH, "Torso"), ("Fore", fore, EL, "Upper"), ("Mao", mao, WR, "Fore"), ("Punho", punho, WR, "Fore"),
    ("Aba", aba(1, 62), cintura(31), "Torso"), ("Lado", aba(54, 126, True), cintura(90), "Torso"), ("Rabo", aba(118, 179), cintura(149), "Torso"), ("Thigh", coxa, HP, "Torso"), ("Shin", canela, KN, "Thigh"), ("Foot", pe, AN, "Shin"),
    ("Wing", asa, W1, "Torso"), ("Bainha", presa("bainha"), CHEST, "Torso"), ("Cabo", presa("cabo"), CHEST, "Torso"), ("Sword", lamina, V(0, 0, 0), None)]
SINGLE = {"Torso", "Head", "Glow", "Sword"}
def make(i):
    name = PARTS[i][0]; reset(); m, C = PARTS[i][1]()
    if name != "Glow":
        P, N = np.array(m.P, float), np.array(m.N, float); luz = N[:, 0] * .21 + np.where(N[:, 1] < 0, .585, .5) * np.abs(N[:, 1]) + N[:, 2] * .78 # as costas são o que o jogador mais vê: claras como a frente; no jogo ele é aceso (Neon), que não recebe luz: o volume fica pintado aqui
        eye = C.max(1) < 12; C = C * (.74 + .42 * luz + .08 * noise(P * 1.2 + 5) + .05 * noise(P * 3.1 + 19))[:, None] + V(26, 40, 34) * np.clip(luz - .72, 0, 1)[:, None] * 2; C = 255 * (np.clip(C, 0, 255) / 255) ** V(1.4, 1.5, 1.95); C[eye] = V(2, 3, 9) # aceso clareia muito: a tinta vai mais funda para sobrar o azul da folha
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
        name, _, joint, parent = PARTS[i]; P, N, T, G, C = got[order.index(i)]; m = Mesh(); P, N, joint = np.array(P, float), np.array(N, float), PERNA.junta(joint, {'Shin': 'canela', 'Foot': 'pe', 'Sword': 'pe'}.get(name))
        if name in ("Thigh", "Shin"): P, N = PERNA.estica(P, N, name == "Shin")
        elif name not in ("Foot", "Sword"): P = P + V(0, 0, LONGA)
        m.P, m.N, m.T, m.G = [np.array(v) for v in P], [np.array(v) for v in N], T, G; table = {key(p): c / 255 for p, c in zip(P, C)}
        look = lambda s, t=table: lambda p, n, g: t[key(V(p[0] * s, p[1], p[2]))] * dim[0]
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
