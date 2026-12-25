"""Legião do Crepúsculo: cinco guerreiros originais do poder Regente do Crepúsculo.
Tema: guardas de um relógio de sol. Corpo escuro como a noite, armadura preta com frisos roxos e luz violeta.
  Sentinela sabre curvo, capuz e máscara com o ponteiro do relógio   Punho manoplas redondas enormes, sem pescoço
  Baluarte  elmo de topo chato, escudo de sol e lança                 Augure manto comprido, gola alta e lâmina dupla
  Vesper    comandante: placas pretas, disco solar atrás do elmo, capa de um lado só e montante com anel na lâmina
Uso: python legiao.py pasta_saida [foto.png]      Frente = -Y, pés no chão, cerca de 6,6 studs (o jogo aumenta alguns)."""
import sys
PYTHON = sys.executable
from sculpt import *

def box(p, c, half, r, turn=None):
    q = p - np.array(c, float)
    if turn is not None: q = q @ rot(*turn)
    q = np.abs(q) - (np.array(half, float) - r); return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(1), 0) - r
def chain(p, pts, k=.03):
    d = None
    for (a, ra), (b, rb) in zip(pts, pts[1:]):
        c = cone(p, a, b, ra, rb); d = c if d is None else smin(d, c, k)
    return d
def side(p): q = p.copy(); q[:, 0] = np.abs(q[:, 0]); return q
def mn(*d): return np.minimum.reduce(d)
def plate(p, c, w, h, turn=(0, 0, 0), bend=0., t=.05, point=0., rim=.05):
    """placa olhando para -Y, com borda alta; bend enrola no corpo, point faz a ponta de baixo"""
    q = (p - np.array(c, float)) @ rot(*turn); y = q[:, 1] - bend * q[:, 0] ** 2; low = -h + point * np.abs(q[:, 0]) / max(w, .01)
    out = smax(np.abs(q[:, 0]) - w, np.maximum(q[:, 2] - h, low - q[:, 2]), .05); d = smax(out, np.abs(y) - t, .025); return smax(d, -smax(out + rim, y + t * .35, .015), .015)
def torus(p, c, R, r, axis=1, flat=1.):
    q = p - np.array(c, float); o = [i for i in range(3) if i != axis]; return np.hypot(np.hypot(q[:, o[0]], q[:, o[1]]) - R, q[:, axis] * flat) - r
def rays(p, c, r0, r1, n, w, t, axis=1, start=0.): # pontas de sol em volta de um centro
    q = p - np.array(c, float); u, v = (q[:, 0], q[:, 2]) if axis == 1 else (q[:, 1], q[:, 2]); r = np.hypot(u, v); a = np.arctan2(v, u) - start; s = 2 * math.pi / n; a = np.mod(a + s / 2, s) - s / 2
    k = np.clip((r - r0) / (r1 - r0), 0, 1); return smax(smax(np.abs(np.sin(a)) * r - w * (1 - k), np.maximum(r0 - r, r - r1), .02), np.abs(q[:, axis]) - t * (1 - .6 * k), .02)

NIGHT, IRON, TRIM, PLATE, CLOTH, STEEL = (20, 18, 28), (42, 36, 56), (126, 58, 216), (56, 46, 80), (62, 22, 100), (50, 48, 66)
GLOW = (196, 118, 255)
SH, EL, WR = V(.92, .02, 5.12), V(1.12, .06, 4.05), V(1.2, -.02, 3.05)
HP, KN, AN = V(.4, 0, 3.12), V(.5, -.05, 1.72), V(.52, .04, .36)
NK, WA = V(0, .02, 5.46), V(0, 0, 3.55)

def spike(p, a, b, w, c=None): # chifre ou espinho: `c` é a curva do meio
    a, b = np.array(a, float), np.array(b, float); m = (a + b) / 2 if c is None else np.array(c, float); return chain(p, [(tuple(a), w), (tuple(m), w * .68), (tuple(b), .008)], .04)
def path(u, v, pts, w): # risco quebrado desenhado de frente
    d = None
    for a, b in zip(pts, pts[1:]):
        a, b = np.array(a, float), np.array(b, float); e = b - a; k = np.clip(((u - a[0]) * e[0] + (v - a[1]) * e[1]) / (e @ e), 0, 1); x = np.hypot(u - a[0] - k * e[0], v - a[1] - k * e[1]) - w; d = x if d is None else np.minimum(d, x)
    return d
def tri(t): return np.abs((t % 1.) * 2 - 1) # zigue-zague de 0 a 1
def coil(p, cx, cy, twist, w, z0, z1, n=2): # rachadura que dá a volta no braço ou na perna
    x, y, z = p[:, 0] - cx, p[:, 1] - cy, p[:, 2]; a = np.arctan2(y, x) - z * twist - 1.1 * tri(z * 2.6); s = 2 * math.pi / n; a = np.mod(a + s / 2, s) - s / 2; return smax(np.abs(a) * np.hypot(x, y) * .6 - w * np.clip((z1 - z) * 4, 0, 1), np.maximum(z0 - z, z - z1), .01)
def seam(f, line, t=.024): return lambda p: [(smax(np.abs(mn(*[d for d, _ in f(p)])) - t, line(p), .006), GLOW)] # luz colada na superfície da peça

# cada peça devolve [(forma, tinta), ...]; a malha é a união e cada ponto recebe a tinta da forma mais próxima
def torso(k):
    def f(p):
        q = side(p); z = p[:, 2]; w = {"Punho": 1.24, "Baluarte": 1.1, "Augure": .9}.get(k, 1.)
        d = smin(box(p, (0, .02, 4.86), (.78 * w, .43 * w, .52), .32), cone(p, (0, 0, 3.6), (0, 0, 4.3), .37 * w, .4 * w), .22); d = smin(d, ellipsoid(q, (.56 * w, .14, 4.78), (.28, .3, .5)), .1); d = smin(d, ellipsoid(q, (.32 * w, -.34 * w, 4.98), (.31, .17, .22)), .04); d = smin(d, cone(q, (.12, .04, 5.36), (.84 * w, .04, 5.14), .2, .24), .14); d = smin(d, cone(p, (0, .03, 5.2), (0, .02, 5.6), .22, .19), .1)
        for i in range(3): d = smin(d, ellipsoid(q, (.15, -.38 * w, 4.22 - i * .2), (.15, .1, .11)), .05)
        L = [(d, NIGHT)]
        if k == "Sentinela":
            L += [(plate(q, (.34, -.44, 4.88), .34, .34, (-8, 0, 24), .35, .05, .16), IRON), (torus(p, (0, 0, 3.72), .47, .07, 2), TRIM)]
            sash = smax(np.abs((p[:, 0] * .72 + (z - 4.55) * .7)) - .13, np.abs(box(p, (0, .02, 4.6), (.8, .52, 1.0), .36)) - .045, .03); L.append((sash, CLOTH))
            for i in range(3): L.append((cone(p, (.1 - i * .12, .3, 5.45 - i * .04), (.5 - i * .3, .95 + i * .06, 4.2 - i * .28), .17, .05), CLOTH)) # pontas do cachecol
            L.append((torus(p, (0, .02, 5.42), .33, .17, 2, .8), CLOTH))
            for i in range(3): L.append((plate(q, (.2 + i * .1, -.44 + i * .03, 4.5 - i * .24), .2, .13, (-6, 0, 20 + i * 12), .5, .04, .1), IRON)) # costelas de ferro
        elif k == "Punho":
            for i in range(4): L.append((smax(np.abs(box(p, (0, .02, 4.7), (.95, .62, .9), .4)) - .05, np.abs(z - 4.95 + i * .32) - .1, .03), IRON if i % 2 else TRIM)) # cintas
            L.append((ellipsoid(q, (.62, .3, 5.25), (.55, .5, .5)), NIGHT))
            for x, z0, h in ((.0, 5.5, .95), (.34, 5.55, .75), (.66, 5.4, .55), (.2, 4.95, .7), (.52, 4.8, .5)): L.append((spike(q, (x, .5, z0), (x * 1.35, .72 + h, z0 + h * .62), .17), IRON)) # cristas nas costas; L.append((torus(p, (0, -.62, 4.62), .27, .07), TRIM)); L.append((smax(np.abs(np.hypot(p[:, 0], p[:, 1]) - .62) - .06, np.abs(z - 5.52) - .16, .04), IRON))
        elif k == "Baluarte":
            L += [(smax(np.abs(box(p, (0, 0, 4.72), (.9, .6, .82), .42)) - .055, 4.28 - z - .25 * np.abs(p[:, 0]), .03), STEEL), (smax(np.abs(np.hypot(p[:, 0], p[:, 1]) - .46) - .06, np.abs(z - 5.46) - .16, .04), TRIM)]
            for i in range(3): L.append((smax(np.hypot(p[:, 0], p[:, 1] * 1.05) - .58 + i * .02, np.abs(z - 4.1 + i * .19) - .075, .04), STEEL if i % 2 else TRIM))
            L += [(rays(p, (0, -.64, 4.9), .12, .5, 8, .09, .07), TRIM), (smax(np.abs(box(p, (0, 0, 4.72), (.93, .63, .85), .42)) - .05, np.abs(4.36 - z - .25 * np.abs(p[:, 0])) - .05, .03), TRIM)]
            L += [(smax(np.abs(box(p, (0, 0, 4.72), (.92, .62, .84), .42)) - .05, np.abs(np.abs(p[:, 0]) - .5) - .035, .03), TRIM), (cone(q, (.2, -.6, 5.24), (.62, -.5, 5.16), .035, .035), TRIM)]
        elif k == "Augure":
            r = np.hypot(p[:, 0], p[:, 1] - .05); a = np.arctan2(p[:, 0], -p[:, 1]); t = np.clip((z - 5.2) / 1.0, 0, 1)
            collar = smax(np.abs(r - .42 - .3 * t) - .04, np.maximum(5.1 - z, z - 5.75 - .5 * np.abs(np.sin(a * .5)) - .05 * np.cos(a * 10)), .03); L.append((smax(collar, np.cos(a) - .55, .04), CLOTH)) # gola alta aberta na frente
            for i in range(3): L.append((plate(q, (.42 + i * .16, .1, 5.2 - i * .13), .22, .26, (0, 0, 55), .5, .045, .2), IRON))
            L.append((smax(np.abs(box(p, (0, .02, 4.3), (.62, .48, .8), .36)) - .04, .035 * np.cos(a * 16) - .02, .02), CLOTH)); L.append((torus(p, (0, 0, 3.75), .46, .08, 2), TRIM)); L.append((torus(p, (0, -.5, 4.85), .16, .04), TRIM))
        else: # Vesper: couraça preta com o sol se pondo
            shell = np.abs(box(p, (0, .01, 4.78), (.84, .54, .72), .4)) - .055; L.append((smax(shell, 4.34 - z - .3 * np.abs(p[:, 0]), .03), PLATE))
            for i in range(4): L.append((smax(np.abs(np.hypot(p[:, 0], p[:, 1] * 1.05) - .5 - i * .02) - .045, np.abs(z - 4.24 + i * .17) - .1, .03), PLATE if i % 2 == 0 else TRIM))
            c = (0, -.56, 4.72); L += [(smax(torus(p, c, .24, .045), 4.7 - z, .02), TRIM), (smax(rays(p, c, .3, .56, 14, .05, .05), 4.7 - z, .02), TRIM), (box(p, (0, -.56, 4.69), (.56, .05, .03), .02), TRIM)]
            L.append((smax(np.abs(np.hypot(p[:, 0], p[:, 1]) - .38 - .1 * np.clip(z - 5.4, 0, 1)) - .05, np.abs(z - 5.5) - .17, .03), PLATE)); L.append((torus(p, (0, 0, 5.68), .42, .04, 2), TRIM))
            L += [(torus(p, (0, .72, 5.35), .13, .06), TRIM), (cone(p, (0, .4, 5.0), (0, .72, 5.25), .09, .07), IRON)]
        return L
    return f
def core(k): # luz do peito e as rachaduras que saem dela
    gem = {"Punho": ((0, -.6, 4.62), (.21, .1, .21)), "Augure": ((0, -.49, 4.85), (.13, .08, .15)), "Vesper": ((0, -.55, 4.72), (.2, .09, .2)), "Baluarte": ((0, -.63, 4.9), (.12, .08, .12)), "Sentinela": ((0, -.46, 4.72), (.05, .06, .2))}[k]
    draw = { # cada um rachou de um jeito; (pontos, largura no começo)
        "Sentinela": [[(.05, 4.9), (.2, 5.08), (.3, 4.96), (.5, 5.12)], [(.03, 4.5), (.14, 4.32), (.08, 4.16), (.2, 3.98), (.16, 3.86)]],
        "Punho": [[(.2, 4.75), (.36, 4.98), (.46, 4.86), (.7, 5.1), (.8, 5.02)], [(.2, 4.5), (.38, 4.34), (.32, 4.16), (.5, 3.98)], [(.02, 4.34), (.08, 4.14), (.0, 3.96), (.06, 3.84)], [(.46, 4.86), (.62, 4.7), (.6, 4.5)]],
        "Baluarte": [[(.04, 4.6), (.1, 4.42), (.02, 4.28), (.12, 4.1), (.06, 3.9)]],
        "Augure": [[(.12, 4.7), (.16, 4.45), (.1, 4.25), (.18, 4.0), (.12, 3.86)], [(.14, 4.95), (.26, 5.08), (.4, 5.0)], [(.16, 4.45), (.32, 4.3), (.3, 4.1)]],
        "Vesper": [[(.24, 4.62), (.34, 4.48), (.3, 4.3), (.42, 4.12), (.36, 3.92)], [(.06, 4.6), (.1, 4.4), (.03, 4.2), (.08, 3.95)], [(.56, 4.85), (.66, 5.02), (.6, 5.16)]]}[k]
    lines = lambda p: mn(*[path(np.abs(p[:, 0]), p[:, 2], pts, .019) for pts in draw])
    crack = seam(torso(k), lines)
    return lambda p: [(mn(smax(ellipsoid(p, *gem), 4.72 - p[:, 2], .02) if k == "Vesper" else ellipsoid(p, *gem), crack(p)[0][0]), GLOW)]

def hips(k):
    def f(p):
        q = side(p); z = p[:, 2]; L = [(smin(box(p, (0, 0, 3.4), (.5, .34, .3), .22), ellipsoid(q, (.34, 0, 3.18), (.3, .32, .3)), .12), NIGHT)]; a = np.arctan2(p[:, 0], -p[:, 1]); r = np.hypot(p[:, 0], p[:, 1])
        metal = {"Baluarte": STEEL, "Vesper": PLATE}.get(k, IRON); L.append((smax(np.abs(r - .52) - .05, np.abs(z - 3.5) - .09, .03), TRIM))
        if k == "Augure": # manto até o chão, em pregas
            t = np.clip((3.5 - z) / 3.2, 0, 1); wall = .5 + .62 * t ** .8 + (.03 + .07 * t) * np.cos(a * 13); L.append((smax(np.abs(r - wall) - .035, np.maximum(z - 3.52, .28 + .16 * np.cos(a * 13) - z), .03), CLOTH))
            L.append((plate(p, (0, -.75, 2.5), .2, .95, (-10, 0, 0), .2, .045, .2), IRON)); L.append((smax(np.abs(r - wall - .03) - .035, np.abs(z - .72 - .12 * np.cos(a * 13)) - .05, .02), TRIM)); return L
        n = {"Baluarte": 3, "Vesper": 4, "Punho": 2}.get(k, 2)
        for ang in ((40, 82, 126) if k != "Punho" else (55, 100)):
            R = V(math.sin(math.radians(ang)), -math.cos(math.radians(ang)), 0)
            for i in range(n): L.append((plate(q, tuple(R * (.53 + i * .075) + V(0, 0, 3.32 - i * .22)), .23 + i * .015, .16, (-16, 0, ang), .5, .04, .08 if i == n - 1 else 0), metal if i % 2 == 0 or k != "Vesper" else TRIM))
        for s in (0, 180): # panos da frente e de trás
            R = V(math.sin(math.radians(s)), -math.cos(math.radians(s)), 0); x = (p - R * .55) @ rot(0, 0, s); L.append((smax(smax(np.abs(p[:, 0]) - .2 - .05 * (3.4 - z), np.maximum(z - 3.45, 2.1 + .5 * np.abs(p[:, 0]) - z), .03), np.abs(x[:, 1] + .12 * (3.4 - z) + .03 * np.sin(z * 5 + p[:, 0] * 9)) - .035, .02), CLOTH))
        return L
    return f

def head(k):
    def f(p):
        q = side(p); z = p[:, 2]; r = np.hypot(p[:, 0], p[:, 1]); a = np.arctan2(p[:, 0], -p[:, 1])
        L = [(smin(ellipsoid(p, (0, 0, 6.02), (.33, .38, .42)), cone(p, (0, .03, 5.45), (0, .02, 5.7), .18, .18), .06), NIGHT)]
        if k == "Sentinela":
            hood = smax(np.abs(smin(ellipsoid(p, (0, .06, 6.08), (.47, .54, .56)), chain(p, [((0, .3, 6.42), .3), ((0, .72, 6.5), .16), ((0, 1.12, 6.28), .02)], .05), .15)) - .04, -ellipsoid(p, (0, -.5, 5.98), (.33, .45, .46)), .04); L.append((smax(hood, 5.5 - z, .05), CLOTH))
            L.append((smax(np.abs(ellipsoid(p, (0, -.04, 5.98), (.33, .42, .45))) - .03, p[:, 1] + .12, .03), IRON)); L.append((torus(p, (0, -.46, 6.03), .2, .028), TRIM)); L.append((cone(p, (0, -.47, 6.03), (.0, -.47, 5.6), .03, .012), TRIM)) # mostrador com o ponteiro
        elif k == "Punho":
            helm = ellipsoid(p, (0, -.04, 5.86), (.43, .46, .4)); L = [(helm, IRON), (smax(torus(p, (0, -.04, 5.86), .44, .05, 0), 5.75 - z, .03), TRIM)]
            for s in range(4): L.append((cone(q, (.05 + s * .1, -.48 + s * .035, 5.98), (.05 + s * .1, -.46 + s * .035, 5.62), .028, .028), NIGHT))
            L.append((chain(q, [((.32, .02, 6.02), .15), ((.74, .04, 6.08), .135), ((1.04, -.12, 6.4), .09), ((1.0, -.42, 6.92), .008)], .05), PLATE))
            for i in range(3): L.append((np.hypot(np.hypot(q[:, 1] - .03, q[:, 2] - 6.05) - .135, q[:, 0] - .48 - i * .12) - .028, TRIM)) # anéis do chifre
            for x, h in ((.1, .2), (.24, .3)): L.append((spike(q, (x, -.42, 5.56), (x * 1.1, -.56, 5.56 + h), .045), TRIM)) # presas
        elif k == "Baluarte":
            wall = np.abs(r - .43 - .04 * (z - 6) - .03 * np.cos(a * 2)) - .05; tube = smax(wall, np.maximum(5.52 + .12 * np.cos(a) * 1. - z, z - 6.52), .03); L.append((tube, STEEL)); L.append((smax(r - .46, np.abs(z - 6.52) - .06, .04), STEEL))
            L += [(torus(p, (0, 0, 6.46), .48, .045, 2), TRIM), (plate(p, (0, -.49, 5.92), .055, .4, (0, 0, 0), 0, .045, 0, .02), TRIM), (smax(rays(p, (0, .0, 6.5), .1, .62, 10, .09, .05, 1), 6.5 - z, .02), TRIM)]
            L.append((chain(q, [((.4, .04, 6.24), .12), ((.78, .16, 6.34), .1), ((1.04, .3, 6.72), .065), ((1.02, .42, 7.3), .008)], .05), PLATE)); L.append((np.hypot(np.hypot(q[:, 1] - .1, q[:, 2] - 6.29) - .11, q[:, 0] - .6) - .03, TRIM))
            for i in range(3): L.append((box(q, (.22, -.42, 5.74 - i * .1), (.07, .06, .018), .015, (0, 0, 28)), NIGHT))
        elif k == "Augure":
            mask = smax(np.abs(ellipsoid(p, (0, -.03, 5.95), (.3, .42, .56))) - .035, p[:, 1] + .02, .03); L.append((mask, PLATE)); L.append((cone(p, (0, -.36, 5.7), (0, -.42, 5.38), .09, .012), PLATE))
            for i in range(5): t = (i - 2) * .42; L.append((chain(p, [((math.sin(t) * .22, .0, 6.35), .06), ((math.sin(t) * .45, .06, 6.55 + .4 * math.cos(t)), .055), ((math.sin(t) * .95, -.02, 6.5 + 1.35 * math.cos(t)), .008)], .02), TRIM)) # coroa de pontas
            L.append((smax(np.abs(ellipsoid(p, (0, .1, 6.0), (.42, .46, .5))) - .035, -p[:, 1] - .02, .03), CLOTH))
        else: # Vesper
            L.append((smax(np.abs(ellipsoid(p, (0, 0, 6.04), (.4, .46, .52))) - .045, 5.6 - z + .35 * np.clip(-p[:, 1], 0, 1), .03), PLATE))
            L.append((smax(ellipsoid(p, (0, -.05, 5.98), (.41, .52, .48)), np.maximum(p[:, 1] + .3, smax(np.abs(z - 5.72) - .2, np.abs(p[:, 0]) - .26, .04)), .03), PLATE)) # queixeira
            L.append((smax(np.abs(np.hypot(p[:, 0], z - 6.62) - .5) - .035 - .05 * np.clip(6.4 - z, 0, .3), np.maximum(np.abs(p[:, 1] + .36 - .12 * np.abs(p[:, 0])) - .04, z - 6.72), .02), TRIM)) # crescente deitado na testa
            L.append((chain(q, [((.34, .02, 6.3), .12), ((.66, .06, 6.5), .1), ((.82, .16, 6.92), .06), ((.7, .3, 7.5), .008)], .05), IRON)); L.append((chain(q, [((.36, .1, 6.14), .09), ((.7, .24, 6.2), .06), ((.98, .36, 6.5), .008)], .04), TRIM)) # galhada de quatro pontas
            L.append((spike(p, (0, -.36, 6.44), (0, -.3, 7.1), .075, (0, -.46, 6.72)), TRIM))
            for i in range(3): L.append((smax(np.abs(r - .4 - i * .05) - .035, np.maximum(np.abs(z - 5.74 + i * .1) - .08, .1 - p[:, 1]), .02), PLATE if i % 2 == 0 else TRIM))
        return L
    return f
def eyes(k):
    def f(p):
        q = side(p)
        if k == "Sentinela": return [(box(q, (.15, -.43, 6.05), (.1, .06, .034), .03, (0, 18, 18)), GLOW)]
        if k == "Punho": return [(box(p, (0, -.45, 5.86), (.3, .045, .06), .04), GLOW)]
        if k == "Baluarte": return [(box(q, (.2, -.45, 6.08), (.15, .06, .042), .03, (0, 12, 26)), GLOW)]
        if k == "Augure": return [(mn(ellipsoid(q, (.13, -.4, 6.0), (.085, .06, .042), (0, 26, 0)), ellipsoid(p, (0, -.42, 6.2), (.03, .05, .06))), GLOW)]
        return [(box(q, (.17, -.43, 6.03), (.14, .07, .042), .03, (0, 14, 24)), GLOW)]
    return f

def upper(k):
    def f(p):
        b = {"Punho": 1.4, "Baluarte": 1.1, "Augure": .85}.get(k, 1.); d = chain(p, [(tuple(SH), .24 * b), ((1.0, .04, 4.6), .22 * b), (tuple(EL), .165 * b)], .08); d = smin(d, ellipsoid(p, (1.02, -.08, 4.62), (.18 * b, .17 * b, .34)), .08); L = [(d, NIGHT)]
        if k in ("Baluarte", "Vesper"):
            m = STEEL if k == "Baluarte" else PLATE; s = 1.15 if k == "Baluarte" else 1.
            for i in range(4): L.append((smax(np.abs(ellipsoid(p, (.96 + i * .035, .02, 5.1 - i * .16), ((.38 + i * .035) * s, (.38 + i * .03) * s, .36 * s))) - .045, np.maximum(5.02 - i * .2 - p[:, 2], p[:, 2] - 5.62 + i * .24), .03), m)) # quatro lâminas, cada uma por fora da de cima
            L.append((np.hypot(np.hypot((p[:, 0] - 1.065) / (.49 * s), (p[:, 1] - .02) / (.48 * s)) * .48 * s - .48 * s, p[:, 2] - 4.44) - .04, TRIM))
            for i in range(3): L.append((spike(p, (1.02 + i * .19, (i - 1) * .06, 5.5 - i * .14), (1.24 + i * .4, (i - 1) * .2 + .1, 6.34 - i * .3), .12, (1.2 + i * .27, (i - 1) * .1, 5.86 - i * .2)), TRIM if i == 1 else m)) # coroa de espinhos no ombro
        elif k == "Punho": L.append((smax(np.abs(ellipsoid(p, (1.08, .02, 5.12), (.5, .5, .5))) - .05, 5.0 - p[:, 2], .03), IRON)); L.append((torus(p, (1.08, .02, 5.02), .5, .055, 2), TRIM))
        if k == "Punho":
            for x, y, X, Y, Z in ((1.05, -.2, 1.15, -.45, 6.25), (1.3, .05, 1.85, .05, 6.1), (1.05, .3, 1.15, .62, 6.2), (1.45, -.1, 2.05, -.2, 5.45)): L.append((spike(p, (x, y, 5.42 if Z > 5.6 else 5.15), (X, Y, Z), .14), PLATE))
        elif k == "Sentinela":
            for i in range(2): L.append((plate(p, (1.24 + i * .04, .02, 5.14 - i * .24), .27, .17, (-22 + i * 8, 0, 90), .8, .04, .06), IRON if i else TRIM))
            L.append((spike(p, (1.2, .04, 5.3), (1.78, .22, 5.98), .11, (1.46, .06, 5.44)), PLATE)); L.append((spike(p, (1.28, .06, 5.08), (1.8, .26, 5.4), .08), IRON))
        else: L.append((smax(np.abs(chain(p, [(tuple(SH), .32), ((1.06, .05, 4.3), .3), ((1.12, .06, 4.0), .34)], .1)) - .03, 3.95 - p[:, 2], .02), CLOTH))
        return L
    return f
def fore(k):
    def f(p):
        b = {"Punho": 1.35, "Augure": .85}.get(k, 1.); d = chain(p, [(tuple(EL), .165 * b), ((1.15, .03, 3.75), .185 * b), (tuple(WR), .12 * b)], .06); L = []; z = p[:, 2]; r = np.hypot(p[:, 0] - 1.16, p[:, 1])
        hand = box(p, (1.22, -.02, 2.86), (.1, .17, .16), .07)
        for i in range(4): hand = smin(hand, np.hypot(np.hypot(p[:, 0] - 1.2, z - 2.72) - .115, p[:, 1] + .15 - i * .09) - .05, .015)
        hand = smin(hand, chain(p, [((1.14, -.17, 2.9), .05), ((1.06, -.2, 2.76), .048), ((1.1, -.18, 2.64), .04)], .02), .02)
        if k == "Punho": # manopla de sino, com nós roxos
            L += [(smin(ellipsoid(p, (1.24, -.04, 2.9), (.52, .56, .56)), box(p, (1.24, -.1, 2.6), (.4, .44, .28), .18), .1), IRON), (torus(p, (1.2, 0, 3.32), .42, .08, 2), TRIM), (torus(p, (1.2, 0, 3.52), .33, .06, 2), TRIM)]
            for i in range(4): L.append((ellipsoid(p, (.92 + i * .21, -.4, 2.42), (.1, .13, .1)), TRIM))
            for i in range(3): L.append((cone(p, (1.02 + i * .21, -.62, 2.98), (1.02 + i * .21, -.52, 2.6), .045, .04), NIGHT))
            for i in range(4): L.append((spike(p, (.92 + i * .21, -.46, 2.44), (.9 + i * .23, -.98, 2.06), .1, (.91 + i * .22, -.76, 2.32)), TRIM)) # garras
            for i in range(3): L.append((spike(p, (1.3 + i * .05, .3, 3.0 + i * .22), (1.55 + i * .06, .95 - i * .1, 3.5 + i * .3), .12), PLATE)) # serra do cotovelo
        else:
            d = smin(d, hand, .05); m = {"Baluarte": STEEL, "Vesper": PLATE}.get(k, IRON); t = z - 3.3
            if k == "Augure":
                L.append((smax(np.abs(np.hypot(p[:, 0] - 1.14, p[:, 1] - .12 * np.clip(3.7 - z, 0, 1)) - .24 - .32 * np.clip(3.9 - z, 0, 1)) - .03, np.maximum(z - 4.1, 3.22 - .5 * np.clip(p[:, 1], 0, 1) + .1 * np.cos(np.arctan2(p[:, 1], p[:, 0] - 1.14) * 7) - z), .02), CLOTH))
                for i in range(4): L.append((spike(p, (1.2, -.15 + i * .09, 2.68), (1.02, -.26 + i * .17, 2.16), .045, (1.2, -.2 + i * .13, 2.42)), PLATE)) # dedos compridos
                L.append((smax(np.abs(r - .2) - .03, np.abs(z - 3.2) - .1, .02), TRIM))
            else: L += [(smax(np.abs(r - .2 - .1 * np.clip(t, 0, 1)) - .035, np.abs(z - 3.5) - .33, .02), m), (torus(p, (1.16, 0, 3.8), .27, .035, 2), TRIM), (torus(p, (1.16, 0, 3.2), .2, .03, 2), TRIM)]
            if k in ("Vesper", "Baluarte"): L.append((plate(p, (1.33, .04, 4.02), .15, .2, (-6, 0, 90), .6, .04, .1), m))
            if k != "Augure":
                for i in range(3): L.append((spike(p, (1.28, .1, 3.36 + i * .2), (1.52 + i * .05, .4 + i * .06, 3.62 + i * .3), .06), TRIM if i == 2 else m)) # lâminas do braço
        return [(d, NIGHT)] + L
    return f
def thigh(k):
    def f(p):
        b = {"Punho": 1.25, "Baluarte": 1.1}.get(k, 1.); L = [(chain(p, [(tuple(HP), .29 * b), ((.46, -.03, 2.5), .27 * b), (tuple(KN), .19 * b)], .08), NIGHT)]
        if k in ("Baluarte", "Vesper", "Punho"): L.append((smax(np.abs(np.hypot(p[:, 0] - .47, p[:, 1]) - .31 * b) - .035, np.maximum(np.abs(p[:, 2] - 2.4) - .34, p[:, 1] - .12), .02), {"Baluarte": STEEL, "Vesper": PLATE}.get(k, IRON)))
        return L
    return f
def shin(k):
    def f(p):
        b = {"Punho": 1.25, "Baluarte": 1.12}.get(k, 1.); m = {"Baluarte": STEEL, "Vesper": PLATE}.get(k, IRON); r = np.hypot(p[:, 0] - .51, p[:, 1] - .02); z = p[:, 2]
        L = [(chain(p, [(tuple(KN), .19 * b), ((.51, .04, 1.25), .2 * b), (tuple(AN), .13 * b)], .06), NIGHT)]
        L += [(smax(np.abs(r - (.17 + .09 * np.clip(z - .5, 0, 1)) * b) - .035, np.abs(z - .95) - .5, .02), m), (plate(p, (.5, -.24 * b, 1.74), .17 * b, .22, (-4, 0, 0), .9, .045, .12), TRIM if k == "Vesper" else m), (torus(p, (.51, .02, 1.42), .26 * b, .03, 2), TRIM)]
        L.append((spike(p, (.5, -.3 * b, 1.78), (.5, -.62 * b, 2.12), .09 * b), TRIM)); return L
    return f
def foot(k):
    def f(p):
        b = {"Punho": 1.25, "Baluarte": 1.12}.get(k, 1.); m = {"Baluarte": STEEL, "Vesper": PLATE}.get(k, IRON); z = p[:, 2]
        body = smin(ellipsoid(p, tuple(AN + V(0, .02, -.06)), (.17 * b, .2 * b, .19)), smax(ellipsoid(p, (.53, -.2, .12), (.2 * b, .46, .26)), -z, .03), .06); L = [(body, NIGHT)]
        for i in range(3): L.append((smax(np.abs(ellipsoid(p, (.53, -.2, .12), (.215 * b, .48, .28))) - .025, np.maximum(np.abs(p[:, 1] + .54 - i * .18) - .07, .05 - z), .02), m))
        return L
    return f

# armas: cabo na origem, ponta para -Y (a mão segura no eixo Y)
def blades(k, t): # meio da lâmina, meia largura, começo e fim, ao longo do cabo
    if k == "Sentinela": return .052 * np.clip(t, 0, 9) ** 2, np.interp(t, [.3, 1.2, 2.6, 3.3, 4.3], [.16, .14, .31, .27, .002]) + .035 * tri(t * 2.2) * np.clip((3.3 - t) * 2, 0, 1), .28, 4.3
    if k == "Baluarte": return 0 * t, np.interp(t, [3.0, 3.35, 3.9, 5.4], [.08, .34, .24, .002]), 3.0, 5.4
    if k == "Augure": u = np.abs(t); return .2 * np.clip(u - 1.5, 0, 9) ** 2 * np.sign(t), np.interp(u, [1.45, 2.2, 3.9], [.1, .32, .002]), 1.4, 3.9
    return 0 * t, np.interp(t, [.4, .8, 1.35, 1.95, 3.9, 4.35, 5.3], [.3, .28, .5, .33, .3, .4, .002]) + .05 * tri(t * 1.8) * np.clip((4.2 - t) * 2, 0, 1) * np.clip((t - 1.9) * 2, 0, 1), .38, 5.3
def weapon(k):
    def f(p):
        t = -p[:, 1]; x, z = p[:, 0], p[:, 2]; r = np.hypot(x, z); c, w, t0, t1 = blades(k, t); u = np.abs(t) if k == "Augure" else t
        k2 = np.clip(1 - np.abs(z - c) / np.maximum(w, .004), 0, 1); steel = smax(smax(np.abs(x) - .012 - (.075 if k == "Vesper" else .055) * np.minimum(k2 * 1.7, 1), np.abs(z - c) - w, .01), np.maximum(t0 - u, u - t1), .01)
        grip = lambda a, b, g=.055: smax(r - g - .012 * np.sin(t * 40 + np.arctan2(z, x) * 2), np.maximum(a - t, t - b), .02); q = p.copy(); q[:, 2] = np.abs(q[:, 2])
        if k == "Sentinela": return [(steel, STEEL), (grip(-.5, .26), NIGHT), (torus(p, (0, -.28, 0), .16, .045), TRIM), (spike(p, (0, -.2, -.1), (0, -.75, -.52), .06), TRIM), (spike(p, (0, -.25, .12), (0, .1, .5), .06), TRIM), (spike(p, (0, .4, 0), (0, .85, -.12), .08), TRIM)]
        if k == "Baluarte": return [(smax(r - .06, np.maximum(-2.2 - t, t - 3.1), .02), NIGHT), (steel, STEEL), (spike(q, (0, -2.95, .05), (0, -3.95, .62), .09, (0, -3.2, .52)), TRIM), (spike(q, (0, -2.9, .05), (0, -2.45, .5), .07), TRIM), (np.hypot(r - .09, t - 2.75) - .05, TRIM), (spike(p, (0, 2.1, 0), (0, 2.9, 0), .12), TRIM), (np.hypot(r - .06, t - .5) - .03, TRIM), (np.hypot(r - .06, t + .5) - .03, TRIM)]
        if k == "Augure":
            m = p.copy(); m[:, 2] = z * np.sign(t); m[:, 1] = -u
            return [(steel, STEEL), (smax(r - .052, u - 1.55, .02), NIGHT), (np.hypot(r - .1, u - 1.4) - .045, TRIM), (spike(m, (0, -1.4, -.05), (0, -2.0, -.55), .07, (0, -1.55, -.45)), TRIM), (np.hypot(r - .07, u - .5) - .025, TRIM)]
        # Vesper: montante quebrado e refeito, com um anel aberto no meio da lâmina
        b = smax(steel, .2 - np.hypot(z, t - 1.35), .02)
        return [(b, PLATE), (np.hypot(np.hypot(z, t - 1.35) - .24, x) - .05, TRIM), (chain(q, [((0, -.3, 0), .11), ((0, -.34, .5), .09), ((0, -.62, .92), .06), ((0, -1.2, 1.02), .008)], .04), TRIM), (chain(q, [((0, -.28, .2), .08), ((0, .02, .62), .06), ((0, .06, .95), .008)], .04), IRON), (grip(-.95, .3, .065), NIGHT), (np.hypot(np.hypot(z, t + 1.1) - .13, x) - .05, TRIM), (spike(p, (0, 1.2, 0), (0, 1.62, 0), .07), TRIM)]
    return f
def edge(k): # fio aceso e a rachadura no meio da lâmina
    def line(p):
        t = -p[:, 1]; c, w, t0, t1 = blades(k, t); u = np.abs(t) if k == "Augure" else t; z = p[:, 2] - c; zig = np.abs(z - .16 * w * (tri(t * 1.7) * 2 - 1)) - .026 * np.clip((t1 - u) * 2, .3, 1)
        rim = np.maximum(w * .84 - .012 - (z if k == "Sentinela" else np.abs(z)), np.maximum(t0 + .35 - u, u - t1 + .02)); start = {"Vesper": 1.75, "Baluarte": 3.2, "Augure": 1.7}.get(k, .7)
        return np.minimum(np.maximum(zig, np.maximum(start - u, u - t1 + .5)), rim)
    return seam(weapon(k), line, .018)
def shield(p): # escudo do Baluarte, frente em -Y, centro na origem
    x, z = p[:, 0], p[:, 2]; y = p[:, 1] - .22 * x * x; low = -1.5 + .9 * (np.abs(x) / .95) ** 2; out = smax(np.abs(x) - .9 + .06 * np.clip(-z, 0, 2), np.maximum(z - 1.35 - .15 * np.cos(x * 2), low - z), .1)
    c = V(0, -.03, .15); q = p.copy(); q[:, 1] = y
    horn = mn(*[spike(side(q), a, b, .13) for a, b in (((.8, 0, 1.15), (1.18, -.08, 1.75)), ((.86, 0, .1), (1.3, -.12, .3)), ((.62, 0, -.85), (.98, -.1, -1.1)), ((0, 0, 1.3), (0, -.1, 1.98)), ((0, 0, -1.35), (0, -.06, -2.05)))])
    return [(smax(out, np.abs(y) - .05, .03), IRON), (horn, PLATE), (smax(np.abs(out + .05) - .06, np.abs(y) - .1, .03), TRIM), (rays(q, tuple(c), .36, .78, 12, .1, .1), TRIM), (torus(q, tuple(c), .33, .06), TRIM), (box(p, (0, .16, .1), (.05, .1, .3), .03), NIGHT)]
def boss(p):
    crack = seam(shield, lambda p: mn(path(np.abs(p[:, 0]), p[:, 2], [(.24, .4), (.4, .72), (.34, .9), (.62, 1.2)], .026), path(np.abs(p[:, 0]), p[:, 2], [(.2, -.05), (.36, -.35), (.24, -.6), (.3, -.95)], .026), path(np.abs(p[:, 0]), p[:, 2], [(.3, .15), (.55, .02), (.62, .2), (.78, .1)], .024)))(p)[0][0]; return [(mn(ellipsoid(p, (0, -.06, .15), (.27, .12, .27)), smax(crack, p[:, 1] - .3 * p[:, 0] ** 2, .01)), GLOW)]
def cape(k): # capa larga e rasgada; a da Sentinela é partida em duas pontas
    top, wide, grow, back = {"Sentinela": (5.4, .42, .4, .44), "Baluarte": (5.4, .74, .42, .62), "Augure": (5.3, .5, .6, .5)}.get(k, (5.42, .72, .74, .56))
    def f(p):
        z = p[:, 2]; t = np.clip((top - z) / 4.8, 0, 1); x = p[:, 0]; y = p[:, 1] - back - .75 * t ** 1.3 - (.02 + .12 * t) * np.sin(x * 7 + 1); half = wide + grow * t
        rip = .62 + .55 * tri(x * 1.35 + .2) + .4 * tri(x * 3.1) * t + (.7 * np.clip(1 - np.abs(x) * 3.2, 0, 1) if k == "Sentinela" else 0) # barra em farrapos
        d = smax(np.maximum(np.abs(x) - half, np.maximum(z - top, rip - z)), np.abs(y) - .035, .02); hem = np.maximum(d - .016, z - rip - .16); return [(d, CLOTH), (hem, TRIM), (cone(side(p), (0, back, top - .02), (wide, back - .04, top - .04), .08, .1), TRIM)]
    return f
HALO = {"Augure": V(0, 1.0, 5.7), "Vesper": V(0, 1.02, 5.95)}
def halo(k): # anel de lâminas que gira nas costas
    def f(p):
        q = p - HALO[k]; r = np.hypot(q[:, 0], q[:, 2]); n = 8 if k == "Augure" else 12; s = 2 * math.pi / n; b = np.arctan2(q[:, 2], q[:, 0]); i = np.floor((b + s / 2) / s); a = np.mod(b + s / 2, s) - s / 2; v = r * np.sin(a)
        far = np.where(np.mod(i, 2) == 0, 2.05, 1.7); near = 1.0 if k == "Augure" else 1.2; u = (r - near) / (far - near); w = np.interp(u, [0, .28, 1], [.01, .15, .002]) if k == "Augure" else np.interp(u, [0, .2, 1], [.05, .12, .002])
        L = [(smax(np.abs(v - .1 * np.clip(u, 0, 1) ** 2) - w, np.maximum(np.maximum(near - r, r - far), np.abs(q[:, 1]) - .05), .01), PLATE if k == "Augure" else TRIM)]
        if k == "Vesper": L += [(np.hypot(r - 1.2, q[:, 1]) - .06, TRIM), (np.hypot(r - .98, q[:, 1]) - .035, IRON)]
        return L
    return f
def haloglow(k): return lambda p: [(np.hypot(np.hypot(p[:, 0], p[:, 2] - HALO[k][2]) - (.82 if k == "Augure" else 1.09), p[:, 1] - HALO[k][1]) - .032, GLOW)]

KINDS = ("Sentinela", "Punho", "Baluarte", "Augure", "Vesper"); LEFT = V(-1, 1, 1)
def parts(k):
    big = 1.25 if k == "Vesper" else 1.; n = lambda t: int(t * big)
    out = [("Hips", hips(k), (-1.4, -1.4, .1) if k == "Augure" else (-1.05, -1.05, 1.6), (1.4, 1.4, 3.9) if k == "Augure" else (1.05, 1.05, 3.9), .03, n(1700), V(0, 0, 3.4), None), ("Torso", torso(k), (-1.45, -1, 3.2), (1.45, 1.9, 6.6), .026, n(2600), WA, "Hips"),
        ("Head", head(k), (-1.3, -.85, 5.2), (1.3, 1.25, 8.), .022, n(2600), NK, "Torso"), ("Upper", upper(k), (.35, -.65, 3.75), (2.15, .8, 6.5), .026, n(1600), SH, "Torso"), ("Fore", fore(k), (.55, -1.1, 1.95), (1.85, 1.1, 4.4), .024, n(1300), EL, "Upper"),
        ("Thigh", thigh(k), (0, -.5, 1.45), (.95, .5, 3.5), .03, 420, HP, "Hips"), ("Shin", shin(k), (.1, -.85, .2), (.95, .45, 2.25), .024, 760, KN, "Thigh"), ("Foot", foot(k), (.2, -.75, -.05), (.9, .35, .65), .022, 700, AN, "Shin"),
        ("CoreGlow", core(k), (-.95, -.85, 3.75), (.95, .85, 5.15), .02, 1000, WA, "Torso"), ("EyesGlow", eyes(k), (-.4, -.6, 5.6), (.4, -.3, 6.35), .014, 200, NK, "Head"),
        ("UpperGlow", seam(upper(k), lambda p: coil(p, 1.03, .02, {"Sentinela": 1.6, "Punho": -2.2, "Augure": 2.6}.get(k, -1.3), .022, 3.98, {"Vesper": 4.36, "Baluarte": 4.3}.get(k, 4.95), 1 if k == "Sentinela" else 2)), (.45, -.65, 3.9), (1.65, .7, 5.), .02, 460, SH, "Upper"), ("ForeGlow", seam(fore(k), lambda p: coil(p, 1.17, 0, -1.8 if k != "Augure" else 1.1, .022, 2.95 if k == "Punho" else 3.18, 3.95)), (.5, -.75, 2.85), (1.85, .75, 4.), .02, 460, EL, "Fore"),
        ("ShinGlow", seam(shin(k), lambda p: coil(p, .51, .02, {"Sentinela": 1.7, "Vesper": -1.2}.get(k, 2.4), .02, .42, 1.5, 1 if k in ("Sentinela", "Baluarte") else 2)), (.05, -.5, .35), (1., .5, 1.55), .02, 380, KN, "Shin")]
    if k != "Punho": out += [("Weapon", weapon(k), (-.3, -5.6, -1.6), (.3, 4.1, 1.75), .022, n(1500), V(0, 0, 0), None), ("WeaponGlow", edge(k), (-.2, -5.6, -1.45), (.2, 4.1, 1.45), .018, 1100, V(0, 0, 0), None)]
    if k == "Baluarte": out += [("Shield", shield, (-1.4, -.35, -2.15), (1.4, .5, 2.1), .028, 1700, V(0, 0, 0), None), ("ShieldGlow", boss, (-.95, -.25, -1.2), (.95, .35, 1.35), .02, 600, V(0, 0, 0), None)]
    if k != "Punho": out.append(("Cape", cape(k), (-1.7, .3, .45), (1.7, 1.7, 5.6), .03, 1700, V(0, .44, 5.4), "Torso"))
    if k in HALO: out += [("Halo", halo(k), tuple(HALO[k] - V(2.15, .15, 2.15)), tuple(HALO[k] + V(2.15, .15, 2.15)), .024, 1100, HALO[k], "Torso"), ("HaloGlow", haloglow(k), tuple(HALO[k] - V(1.2, .1, 1.2)), tuple(HALO[k] + V(1.2, .1, 1.2)), .02, 420, HALO[k], "Torso")]
    return out

def make(k, i):
    name, f, lo, hi, step, target, joint, parent = parts(k)[i]; reset(); g = lambda p: np.minimum.reduce([d for d, _ in f(p)]); m = sculpt(g, lo, hi, step, target); m.G = ["base"] * len(m.G)
    P, N = np.array(m.P), np.array(m.N); L = f(P); pick = np.argmin([d for d, _ in L], 0); ink = np.array([c for _, c in L], float)[pick]
    if "Glow" not in name: # claro nas quinas, escuro nas frestas, e um desgaste leve no metal
        u = np.cross(N, V(.31, .52, .79)); u /= np.linalg.norm(u, axis=1, keepdims=True); w = np.cross(N, u); s = .045
        bend = sum(g(P + (u * math.cos(t) + w * math.sin(t)) * s) for t in np.arange(8) * math.pi / 4) / 8 / s; crack = np.minimum(0, g(P + N * s * 3) / (s * 3) - .85); wear = np.array([noise(q, 7) for q in P]) * .06
        ink = ink * (1 - np.clip(-bend * 1.6, 0, .5) - np.clip(-crack * .75, 0, .45))[:, None] * (.86 + .2 * np.clip(N[:, 2:], 0, 1)) * (1 + wear)[:, None]; hot = np.clip((bend - .12) * 1.8, 0, .5)[:, None]; ink = ink + (np.array((158, 92, 246.)) - ink) * hot
    return m, {tuple(p): c for p, c in zip(m.P, np.clip(ink, 0, 255) / 255)}

def mirror(m): o = Mesh(); o.P = [p * LEFT for p in m.P]; o.N = [n * LEFT for n in m.N]; o.T = [(a, c, b) for a, b, c in m.T]; o.G = list(m.G); return o
PAIR = ("Upper", "Fore", "Thigh", "Shin", "Foot", "UpperGlow", "ForeGlow", "ShinGlow"); WHITE = {"base": (255, 255, 255)}
def main():
    import pickle, subprocess, tempfile
    from concurrent.futures import ThreadPoolExecutor
    want = [k for k in KINDS if k in os.environ.get("SO", ",".join(KINDS)).split(",")]
    with tempfile.TemporaryDirectory() as tmp:
        def job(a):
            path = os.path.join(tmp, "%s-%d" % a); subprocess.run([PYTHON, os.path.abspath(__file__), "--peca", a[0], str(a[1]), path], check=True, stdout=subprocess.DEVNULL)
            with open(path, "rb") as fh: P, N, T, G, table = pickle.load(fh)
            m = Mesh(); m.P, m.N, m.T, m.G = P, N, T, G; return m, table
        todo = [(k, i) for k in want for i in range(len(parts(k)))]
        with ThreadPoolExecutor(min(4, os.cpu_count() or 1)) as pool: done = dict(zip(todo, pool.map(job, todo)))
    reset(); show = []; look = lambda t, s=1: lambda p, n, g: t.get((p[0] * s, p[1], p[2]), np.ones(3)); glow = []
    for col, k in enumerate(want):
        out = []
        for i, (name, *_, joint, parent) in enumerate(parts(k)):
            m, t = done[k, i]
            if name in PAIR:
                up = parent if parent in ("Torso", "Hips") else "L" + parent; out.append(("L" + name, m, WHITE, look(t), joint, up)); out.append(("R" + name, mirror(m), WHITE, look(t, -1), joint * LEFT, up if up in ("Torso", "Hips") else "R" + parent))
            else: out.append((name, m, WHITE, look(t), joint, parent))
        export("Legiao" + k, out, sys.argv[1], "Guerreiro original do jogo")
        for n, m, c, s, *_ in out:
            M = np.eye(4); M[:3, 3] = V(col * 3.7, 0, 0)
            if n.startswith("Weapon"): M[:3, :3] = rot(52, 0, 0); M[:3, 3] += V(-1.2, -.02, 2.72)
            if n.startswith("Shield"): M[:3, 3] += V(1.25, -.42, 3.2)
            if "Glow" in n: glow.append(len(show))
            show.append((m, c, s, M))
    if len(sys.argv) > 2:
        mid = (len(want) - 1) * 3.7 / 2; photo(show, sys.argv[2], (mid + 4, -24, 6.4), (mid, 0, 3.5), 40 if len(want) > 1 else 90, (1700, 800) if len(want) > 1 else (900, 1000), glow)
if __name__ == "__main__":
    if sys.argv[1] == "--peca":
        import pickle
        m, table = make(sys.argv[2], int(sys.argv[3]))
        with open(sys.argv[4], "wb") as fh: pickle.dump((m.P, m.N, m.T, m.G, table), fh)
    else: main()
