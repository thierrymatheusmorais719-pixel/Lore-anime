"""Legião do Crepúsculo: cinco guerreiros originais do poder Regente do Crepúsculo.
Tema: guardas de um relógio de sol. Corpo escuro como a noite, armadura de bronze queimado (marfim no comandante) e luz âmbar.
  Sentinela sabre curvo, capuz e máscara com o ponteiro do relógio   Punho manoplas redondas enormes, sem pescoço
  Baluarte  elmo de topo chato, escudo de sol e lança                 Augure manto comprido, gola alta e lâmina dupla
  Vesper    comandante: placas de marfim, disco solar atrás do elmo, capa de um lado só e montante com anel na lâmina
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

NIGHT, BRONZE, GOLD, IVORY, CLOTH, STEEL = (26, 28, 44), (104, 72, 52), (214, 160, 76), (206, 192, 164), (74, 30, 44), (126, 128, 142)
GLOW = (255, 196, 96)
SH, EL, WR = V(.92, .02, 5.12), V(1.12, .06, 4.05), V(1.2, -.02, 3.05)
HP, KN, AN = V(.4, 0, 3.12), V(.5, -.05, 1.72), V(.52, .04, .36)
NK, WA = V(0, .02, 5.46), V(0, 0, 3.55)

# cada peça devolve [(forma, tinta), ...]; a malha é a união e cada ponto recebe a tinta da forma mais próxima
def torso(k):
    def f(p):
        q = side(p); z = p[:, 2]; w = {"Punho": 1.24, "Baluarte": 1.1, "Augure": .9}.get(k, 1.)
        d = smin(box(p, (0, .02, 4.78), (.72 * w, .42 * w, .58), .34), cone(p, (0, 0, 3.6), (0, 0, 4.3), .42 * w, .46 * w), .25); d = smin(d, cone(q, (.12, .04, 5.36), (.84 * w, .04, 5.14), .2, .24), .14); d = smin(d, cone(p, (0, .03, 5.2), (0, .02, 5.6), .22, .19), .1)
        for i in range(3): d = smin(d, ellipsoid(q, (.15, -.38 * w, 4.22 - i * .2), (.15, .1, .11)), .05)
        L = [(d, NIGHT)]
        if k == "Sentinela":
            L += [(plate(q, (.34, -.44, 4.88), .34, .34, (-8, 0, 24), .35, .05, .16), BRONZE), (torus(p, (0, 0, 3.72), .47, .07, 2), GOLD)]
            sash = smax(np.abs((p[:, 0] * .72 + (z - 4.55) * .7)) - .13, np.abs(box(p, (0, .02, 4.6), (.8, .52, 1.0), .36)) - .045, .03); L.append((sash, CLOTH))
            for i in range(3): L.append((cone(p, (.1 - i * .12, .3, 5.45 - i * .04), (.5 - i * .3, .95 + i * .06, 4.2 - i * .28), .17, .05), CLOTH)) # pontas do cachecol
            L.append((torus(p, (0, .02, 5.42), .33, .17, 2, .8), CLOTH))
        elif k == "Punho":
            for i in range(4): L.append((smax(np.abs(box(p, (0, .02, 4.7), (.95, .62, .9), .4)) - .05, np.abs(z - 4.95 + i * .32) - .1, .03), BRONZE if i % 2 else GOLD)) # cintas de bronze
            L.append((ellipsoid(q, (.62, .3, 5.25), (.55, .5, .5)), NIGHT)); L.append((torus(p, (0, -.62, 4.62), .27, .07), GOLD)); L.append((smax(np.abs(np.hypot(p[:, 0], p[:, 1]) - .62) - .06, np.abs(z - 5.52) - .16, .04), BRONZE))
        elif k == "Baluarte":
            L += [(smax(np.abs(box(p, (0, 0, 4.72), (.9, .6, .82), .42)) - .055, 4.28 - z - .25 * np.abs(p[:, 0]), .03), STEEL), (smax(np.abs(np.hypot(p[:, 0], p[:, 1]) - .46) - .06, np.abs(z - 5.46) - .16, .04), GOLD)]
            for i in range(3): L.append((smax(np.hypot(p[:, 0], p[:, 1] * 1.05) - .58 + i * .02, np.abs(z - 4.1 + i * .19) - .075, .04), STEEL if i % 2 else GOLD))
            L += [(rays(p, (0, -.64, 4.9), .12, .5, 8, .09, .07), GOLD), (smax(np.abs(box(p, (0, 0, 4.72), (.93, .63, .85), .42)) - .05, np.abs(4.36 - z - .25 * np.abs(p[:, 0])) - .05, .03), GOLD)]
            L += [(smax(np.abs(box(p, (0, 0, 4.72), (.92, .62, .84), .42)) - .05, np.abs(np.abs(p[:, 0]) - .5) - .035, .03), GOLD), (cone(q, (.2, -.6, 5.24), (.62, -.5, 5.16), .035, .035), GOLD)]
        elif k == "Augure":
            r = np.hypot(p[:, 0], p[:, 1] - .05); a = np.arctan2(p[:, 0], -p[:, 1]); t = np.clip((z - 5.2) / 1.0, 0, 1)
            collar = smax(np.abs(r - .42 - .3 * t) - .04, np.maximum(5.1 - z, z - 5.75 - .5 * np.abs(np.sin(a * .5)) - .05 * np.cos(a * 10)), .03); L.append((smax(collar, np.cos(a) - .55, .04), CLOTH)) # gola alta aberta na frente
            for i in range(3): L.append((plate(q, (.42 + i * .16, .1, 5.2 - i * .13), .22, .26, (0, 0, 55), .5, .045, .2), BRONZE))
            L.append((smax(np.abs(box(p, (0, .02, 4.3), (.62, .48, .8), .36)) - .04, .035 * np.cos(a * 16) - .02, .02), CLOTH)); L.append((torus(p, (0, 0, 3.75), .46, .08, 2), GOLD)); L.append((torus(p, (0, -.5, 4.85), .16, .04), GOLD))
        else: # Vesper: couraça de marfim com o sol se pondo
            shell = np.abs(box(p, (0, .01, 4.78), (.84, .54, .72), .4)) - .055; L.append((smax(shell, 4.34 - z - .3 * np.abs(p[:, 0]), .03), IVORY))
            for i in range(4): L.append((smax(np.abs(np.hypot(p[:, 0], p[:, 1] * 1.05) - .5 - i * .02) - .045, np.abs(z - 4.24 + i * .17) - .1, .03), IVORY if i % 2 == 0 else GOLD))
            c = (0, -.56, 4.72); L += [(smax(torus(p, c, .24, .045), 4.7 - z, .02), GOLD), (smax(rays(p, c, .3, .56, 14, .05, .05), 4.7 - z, .02), GOLD), (box(p, (0, -.56, 4.69), (.56, .05, .03), .02), GOLD)]
            L.append((smax(np.abs(np.hypot(p[:, 0], p[:, 1]) - .38 - .1 * np.clip(z - 5.4, 0, 1)) - .05, np.abs(z - 5.5) - .17, .03), IVORY)); L.append((torus(p, (0, 0, 5.68), .42, .04, 2), GOLD))
            L += [(torus(p, (0, .72, 5.35), .13, .06), GOLD), (cone(p, (0, .4, 5.0), (0, .72, 5.25), .09, .07), BRONZE)]
        return L
    return f
def core(k): # luz do peito
    def f(p):
        if k == "Punho": return [(ellipsoid(p, (0, -.6, 4.62), (.21, .09, .21)), GLOW)]
        if k == "Augure": return [(ellipsoid(p, (0, -.49, 4.85), (.12, .07, .12)), GLOW)]
        if k == "Vesper": return [(smax(ellipsoid(p, (0, -.55, 4.72), (.2, .08, .2)), 4.72 - p[:, 2], .02), GLOW)]
        if k == "Baluarte": return [(ellipsoid(p, (0, -.63, 4.9), (.1, .07, .1)), GLOW)]
        return [(box(p, (0, -.47, 4.5), (.03, .05, .3), .025), GLOW)]
    return f

def hips(k):
    def f(p):
        q = side(p); z = p[:, 2]; L = [(smin(box(p, (0, 0, 3.4), (.5, .34, .3), .22), ellipsoid(q, (.34, 0, 3.18), (.3, .32, .3)), .12), NIGHT)]; a = np.arctan2(p[:, 0], -p[:, 1]); r = np.hypot(p[:, 0], p[:, 1])
        metal = {"Baluarte": STEEL, "Vesper": IVORY}.get(k, BRONZE); L.append((smax(np.abs(r - .52) - .05, np.abs(z - 3.5) - .09, .03), GOLD))
        if k == "Augure": # manto até o chão, em pregas
            t = np.clip((3.5 - z) / 3.2, 0, 1); wall = .5 + .62 * t ** .8 + (.03 + .07 * t) * np.cos(a * 13); L.append((smax(np.abs(r - wall) - .035, np.maximum(z - 3.52, .28 + .16 * np.cos(a * 13) - z), .03), CLOTH))
            L.append((plate(p, (0, -.75, 2.5), .2, .95, (-10, 0, 0), .2, .045, .2), BRONZE)); L.append((smax(np.abs(r - wall - .03) - .035, np.abs(z - .72 - .12 * np.cos(a * 13)) - .05, .02), GOLD)); return L
        n = {"Baluarte": 3, "Vesper": 4, "Punho": 2}.get(k, 2)
        for ang in ((40, 82, 126) if k != "Punho" else (55, 100)):
            R = V(math.sin(math.radians(ang)), -math.cos(math.radians(ang)), 0)
            for i in range(n): L.append((plate(q, tuple(R * (.53 + i * .075) + V(0, 0, 3.32 - i * .22)), .23 + i * .015, .16, (-16, 0, ang), .5, .04, .08 if i == n - 1 else 0), metal if i % 2 == 0 or k != "Vesper" else GOLD))
        for s in (0, 180): # panos da frente e de trás
            R = V(math.sin(math.radians(s)), -math.cos(math.radians(s)), 0); x = (p - R * .55) @ rot(0, 0, s); L.append((smax(smax(np.abs(p[:, 0]) - .2 - .05 * (3.4 - z), np.maximum(z - 3.45, 2.1 + .5 * np.abs(p[:, 0]) - z), .03), np.abs(x[:, 1] + .12 * (3.4 - z) + .03 * np.sin(z * 5 + p[:, 0] * 9)) - .035, .02), CLOTH))
        return L
    return f

def head(k):
    def f(p):
        q = side(p); z = p[:, 2]; r = np.hypot(p[:, 0], p[:, 1]); a = np.arctan2(p[:, 0], -p[:, 1])
        L = [(smin(ellipsoid(p, (0, 0, 6.02), (.33, .38, .42)), cone(p, (0, .03, 5.45), (0, .02, 5.7), .18, .18), .06), NIGHT)]
        if k == "Sentinela":
            hood = smax(np.abs(smin(ellipsoid(p, (0, .06, 6.08), (.47, .54, .56)), cone(p, (0, .3, 6.4), (0, .72, 6.2), .3, .03), .15)) - .04, -ellipsoid(p, (0, -.5, 5.98), (.33, .45, .46)), .04); L.append((smax(hood, 5.5 - z, .05), CLOTH))
            L.append((smax(np.abs(ellipsoid(p, (0, -.04, 5.98), (.33, .42, .45))) - .03, p[:, 1] + .12, .03), BRONZE)); L.append((torus(p, (0, -.46, 6.03), .2, .028), GOLD)); L.append((cone(p, (0, -.47, 6.03), (.0, -.47, 5.6), .03, .012), GOLD)) # mostrador com o ponteiro
        elif k == "Punho":
            helm = ellipsoid(p, (0, -.04, 5.86), (.43, .46, .4)); L = [(helm, BRONZE), (smax(torus(p, (0, -.04, 5.86), .44, .05, 0), 5.75 - z, .03), GOLD)]
            for s in range(4): L.append((cone(q, (.05 + s * .1, -.48 + s * .035, 5.98), (.05 + s * .1, -.46 + s * .035, 5.62), .028, .028), NIGHT))
            L.append((cone(q, (.36, 0, 6.06), (.62, .02, 6.28), .12, .03), GOLD))
        elif k == "Baluarte":
            wall = np.abs(r - .43 - .04 * (z - 6) - .03 * np.cos(a * 2)) - .05; tube = smax(wall, np.maximum(5.52 + .12 * np.cos(a) * 1. - z, z - 6.52), .03); L.append((tube, STEEL)); L.append((smax(r - .46, np.abs(z - 6.52) - .06, .04), STEEL))
            L += [(torus(p, (0, 0, 6.46), .48, .045, 2), GOLD), (plate(p, (0, -.49, 5.92), .055, .4, (0, 0, 0), 0, .045, 0, .02), GOLD), (smax(rays(p, (0, .0, 6.5), .1, .62, 10, .09, .05, 1), 6.5 - z, .02), GOLD)]
            for i in range(3): L.append((box(q, (.22, -.42, 5.74 - i * .1), (.07, .06, .018), .015, (0, 0, 28)), NIGHT))
        elif k == "Augure":
            mask = smax(np.abs(ellipsoid(p, (0, -.03, 5.95), (.3, .42, .56))) - .035, p[:, 1] + .02, .03); L.append((mask, IVORY)); L.append((cone(p, (0, -.36, 5.7), (0, -.42, 5.38), .09, .012), IVORY))
            for i in range(5): t = (i - 2) * .42; L.append((chain(p, [((math.sin(t) * .22, .0, 6.35), .06), ((math.sin(t) * .45, .06, 6.5 + .28 * math.cos(t)), .045), ((math.sin(t) * .55, -.05, 6.6 + .62 * math.cos(t)), .008)], .02), GOLD)) # coroa de pontas
            L.append((smax(np.abs(ellipsoid(p, (0, .1, 6.0), (.42, .46, .5))) - .035, -p[:, 1] - .02, .03), CLOTH))
        else: # Vesper
            L.append((smax(np.abs(ellipsoid(p, (0, 0, 6.04), (.4, .46, .52))) - .045, 5.6 - z + .35 * np.clip(-p[:, 1], 0, 1), .03), IVORY))
            L.append((smax(ellipsoid(p, (0, -.05, 5.98), (.41, .52, .48)), np.maximum(p[:, 1] + .3, smax(np.abs(z - 5.72) - .2, np.abs(p[:, 0]) - .26, .04)), .03), IVORY)) # queixeira
            L.append((smax(np.abs(np.hypot(p[:, 0], z - 6.62) - .5) - .035 - .05 * np.clip(6.4 - z, 0, .3), np.maximum(np.abs(p[:, 1] + .36 - .12 * np.abs(p[:, 0])) - .04, z - 6.72), .02), GOLD)) # crescente deitado na testa
            c = (0, .5, 6.12); L += [(torus(p, c, .74, .05), GOLD), (torus(p, c, .6, .025), GOLD), (rays(p, c, .78, 1.12, 8, .1, .05, 1, math.pi / 8), GOLD), (rays(p, c, .78, .95, 24, .035, .035), GOLD)] # disco solar
            for i in range(4): t = math.radians(45 + i * 90); L.append((cone(p, (0, .4, 6.12), (math.cos(t) * .72, .5, 6.12 + math.sin(t) * .72), .035, .025), BRONZE))
            for i in range(3): L.append((smax(np.abs(r - .4 - i * .05) - .035, np.maximum(np.abs(z - 5.74 + i * .1) - .08, .1 - p[:, 1]), .02), IVORY if i % 2 == 0 else GOLD))
        return L
    return f
def eyes(k):
    def f(p):
        q = side(p)
        if k == "Sentinela": return [(box(q, (.14, -.43, 6.06), (.07, .05, .022), .02, (0, 14, 18)), GLOW)]
        if k == "Punho": return [(box(p, (0, -.44, 5.86), (.27, .035, .045), .03), GLOW)]
        if k == "Baluarte": return [(box(q, (.2, -.44, 6.08), (.13, .05, .03), .02, (0, 0, 26)), GLOW)]
        if k == "Augure": return [(mn(ellipsoid(q, (.13, -.4, 6.02), (.055, .05, .03), (0, 24, 0)), ellipsoid(p, (0, -.42, 6.2), (.03, .05, .06))), GLOW)]
        return [(box(q, (.17, -.42, 6.03), (.12, .06, .028), .02, (0, -10, 24)), GLOW)]
    return f

def upper(k):
    def f(p):
        b = {"Punho": 1.4, "Baluarte": 1.1, "Augure": .85}.get(k, 1.); d = chain(p, [(tuple(SH), .24 * b), ((1.0, .04, 4.6), .22 * b), (tuple(EL), .165 * b)], .08); d = smin(d, ellipsoid(p, (1.02, -.08, 4.62), (.18 * b, .17 * b, .34)), .08); L = [(d, NIGHT)]
        if k in ("Baluarte", "Vesper"):
            m = STEEL if k == "Baluarte" else IVORY; s = 1.15 if k == "Baluarte" else 1.
            for i in range(4): L.append((smax(np.abs(ellipsoid(p, (.96 + i * .035, .02, 5.1 - i * .16), ((.38 + i * .035) * s, (.38 + i * .03) * s, .36 * s))) - .045, np.maximum(5.02 - i * .2 - p[:, 2], p[:, 2] - 5.62 + i * .24), .03), m)) # quatro lâminas, cada uma por fora da de cima
            L.append((np.hypot(np.hypot((p[:, 0] - 1.065) / (.49 * s), (p[:, 1] - .02) / (.48 * s)) * .48 * s - .48 * s, p[:, 2] - 4.44) - .04, GOLD))
            if k == "Vesper": L.append((chain(p, [((1.2, .0, 5.4), .1), ((1.5, .06, 5.68), .06), ((1.62, .06, 6.02), .01)], .03), GOLD))
        elif k == "Punho": L.append((smax(np.abs(ellipsoid(p, (1.08, .02, 5.12), (.5, .5, .5))) - .05, 5.0 - p[:, 2], .03), BRONZE)); L.append((torus(p, (1.08, .02, 5.02), .5, .055, 2), GOLD))
        elif k == "Sentinela":
            for i in range(2): L.append((plate(p, (1.24 + i * .04, .02, 5.14 - i * .24), .27, .17, (-22 + i * 8, 0, 90), .8, .04, .06), BRONZE if i else GOLD))
        else: L.append((smax(np.abs(chain(p, [(tuple(SH), .32), ((1.06, .05, 4.3), .3), ((1.12, .06, 4.0), .34)], .1)) - .03, 3.95 - p[:, 2], .02), CLOTH))
        return L
    return f
def fore(k):
    def f(p):
        b = {"Punho": 1.35, "Augure": .85}.get(k, 1.); d = chain(p, [(tuple(EL), .165 * b), ((1.15, .03, 3.75), .185 * b), (tuple(WR), .12 * b)], .06); L = []; z = p[:, 2]; r = np.hypot(p[:, 0] - 1.16, p[:, 1])
        hand = box(p, (1.22, -.02, 2.86), (.1, .17, .16), .07)
        for i in range(4): hand = smin(hand, np.hypot(np.hypot(p[:, 0] - 1.2, z - 2.72) - .115, p[:, 1] + .15 - i * .09) - .05, .015)
        hand = smin(hand, chain(p, [((1.14, -.17, 2.9), .05), ((1.06, -.2, 2.76), .048), ((1.1, -.18, 2.64), .04)], .02), .02)
        if k == "Punho": # manopla de sino, com nós de ouro
            L += [(smin(ellipsoid(p, (1.24, -.04, 2.9), (.52, .56, .56)), box(p, (1.24, -.1, 2.6), (.4, .44, .28), .18), .1), BRONZE), (torus(p, (1.2, 0, 3.32), .42, .08, 2), GOLD), (torus(p, (1.2, 0, 3.52), .33, .06, 2), GOLD)]
            for i in range(4): L.append((ellipsoid(p, (.92 + i * .21, -.4, 2.42), (.1, .13, .1)), GOLD))
            for i in range(3): L.append((cone(p, (1.02 + i * .21, -.62, 2.98), (1.02 + i * .21, -.52, 2.6), .045, .04), NIGHT))
        else:
            d = smin(d, hand, .05); m = {"Baluarte": STEEL, "Vesper": IVORY}.get(k, BRONZE); t = z - 3.3
            if k == "Augure": L.append((smax(np.abs(np.hypot(p[:, 0] - 1.14, p[:, 1] - .12 * np.clip(3.7 - z, 0, 1)) - .24 - .32 * np.clip(3.9 - z, 0, 1)) - .03, np.maximum(z - 4.1, 3.0 - .3 * np.clip(p[:, 1], 0, 1) - z), .02), CLOTH))
            else: L += [(smax(np.abs(r - .2 - .1 * np.clip(t, 0, 1)) - .035, np.abs(z - 3.5) - .33, .02), m), (torus(p, (1.16, 0, 3.8), .27, .035, 2), GOLD), (torus(p, (1.16, 0, 3.2), .2, .03, 2), GOLD)]
            if k in ("Vesper", "Baluarte"): L.append((plate(p, (1.33, .04, 4.02), .15, .2, (-6, 0, 90), .6, .04, .1), m))
        return [(d, NIGHT)] + L
    return f
def thigh(k):
    def f(p):
        b = {"Punho": 1.25, "Baluarte": 1.1}.get(k, 1.); L = [(chain(p, [(tuple(HP), .29 * b), ((.46, -.03, 2.5), .27 * b), (tuple(KN), .19 * b)], .08), NIGHT)]
        if k in ("Baluarte", "Vesper", "Punho"): L.append((smax(np.abs(np.hypot(p[:, 0] - .47, p[:, 1]) - .31 * b) - .035, np.maximum(np.abs(p[:, 2] - 2.4) - .34, p[:, 1] - .12), .02), {"Baluarte": STEEL, "Vesper": IVORY}.get(k, BRONZE)))
        return L
    return f
def shin(k):
    def f(p):
        b = {"Punho": 1.25, "Baluarte": 1.12}.get(k, 1.); m = {"Baluarte": STEEL, "Vesper": IVORY}.get(k, BRONZE); r = np.hypot(p[:, 0] - .51, p[:, 1] - .02); z = p[:, 2]
        L = [(chain(p, [(tuple(KN), .19 * b), ((.51, .04, 1.25), .2 * b), (tuple(AN), .13 * b)], .06), NIGHT)]
        L += [(smax(np.abs(r - (.17 + .09 * np.clip(z - .5, 0, 1)) * b) - .035, np.abs(z - .95) - .5, .02), m), (plate(p, (.5, -.24 * b, 1.74), .17 * b, .22, (-4, 0, 0), .9, .045, .12), GOLD if k == "Vesper" else m), (torus(p, (.51, .02, 1.42), .26 * b, .03, 2), GOLD)]
        return L
    return f
def foot(k):
    def f(p):
        b = {"Punho": 1.25, "Baluarte": 1.12}.get(k, 1.); m = {"Baluarte": STEEL, "Vesper": IVORY}.get(k, BRONZE); z = p[:, 2]
        body = smin(ellipsoid(p, tuple(AN + V(0, .02, -.06)), (.17 * b, .2 * b, .19)), smax(ellipsoid(p, (.53, -.2, .12), (.2 * b, .46, .26)), -z, .03), .06); L = [(body, NIGHT)]
        for i in range(3): L.append((smax(np.abs(ellipsoid(p, (.53, -.2, .12), (.215 * b, .48, .28))) - .025, np.maximum(np.abs(p[:, 1] + .54 - i * .18) - .07, .05 - z), .02), m))
        return L
    return f

# armas: cabo na origem, ponta para -Y (a mão segura no eixo Y)
def weapon(k):
    def f(p):
        t = -p[:, 1]; x, z = p[:, 0], p[:, 2]; r = np.hypot(x, z)
        def blade(t0, t1, up, low, thick): # gume embaixo e em cima; up/low são alturas ao longo da lâmina
            mid = (up + low) / 2; half = np.maximum((up - low) / 2, .004); k2 = np.clip(1 - np.abs(z - mid) / half, 0, 1); return smax(smax(np.abs(x) - .01 - thick * k2, np.abs(z - mid) - half, .01), np.maximum(t0 - t, t - t1), .01)
        grip = lambda a, b, w=.055: smax(r - w - .012 * np.sin(t * 40 + np.arctan2(z, x) * 2), np.maximum(a - t, t - b), .02)
        if k == "Sentinela": # sabre que alarga antes da ponta
            c = .055 * np.clip(t, 0, 9) ** 2; w = np.interp(t, [.3, 1.4, 2.5, 3.0, 3.55], [.13, .1, .2, .17, .002]); return [(blade(.28, 3.55, c + w, c - w * .8, .045), STEEL), (grip(-.42, .26), NIGHT), (torus(p, (0, -.28, 0), .15, .04), GOLD), (ellipsoid(p, (0, .46, 0), (.08, .08, .08)), GOLD)]
        if k == "Baluarte": # lança com meio sol na base da ponta
            w = np.interp(t, [3.0, 3.3, 4.6], [.06, .2, .002]); return [(smax(r - .055, np.maximum(-2.2 - t, t - 3.1), .02), NIGHT), (blade(3.0, 4.6, w, -w, .06), STEEL), (smax(rays(p[:, [0, 1, 2]] - V(0, -3.0, 0), (0, 0, 0), .05, .42, 10, .07, .05, 0), -(t - 2.95), .02), GOLD), (ellipsoid(p, (0, 2.25, 0), (.08, .2, .08)), GOLD), (torus(p, (0, -.5, 0), .06, .03), GOLD), (torus(p, (0, .5, 0), .06, .03), GOLD)]
        if k == "Augure": # haste com uma lâmina curva em cada ponta, uma virada para cada lado
            s = np.sign(t); u = np.abs(t); c = .16 * np.clip(u - 1.5, 0, 9) ** 2 * s; w = np.interp(u, [1.5, 2.1, 3.2], [.08, .19, .002]); z2 = z - c; k2 = np.clip(1 - np.abs(z2) / np.maximum(w, .004), 0, 1)
            return [(smax(smax(np.abs(x) - .01 - .05 * k2, np.abs(z2) - w, .01), np.maximum(1.45 - u, u - 3.2), .01), STEEL), (smax(r - .05, u - 1.55, .02), NIGHT), (np.hypot(np.hypot(x, z) - .1, u - 1.45) - .04, GOLD), (np.hypot(np.hypot(x, z) - .07, u - .5) - .025, GOLD)]
        # Vesper: montante com um anel aberto no meio da lâmina
        w = np.interp(t, [.4, .9, 1.35, 1.9, 4.6, 5.3], [.17, .2, .34, .24, .2, .002]); hole = np.hypot(z, t - 1.35) - .17; b = smax(blade(.38, 5.3, w, -w, .06), -hole, .02)
        guard = smax(np.abs(np.hypot(z, t - .02) - .52) - .05, np.maximum(np.abs(x) - .06, .3 - t), .02)
        return [(b, IVORY), (np.hypot(np.hypot(z, t - 1.35) - .2, x) - .045, GOLD), (guard, GOLD), (box(p, (0, -.36, 0), (.09, .08, .42), .04), GOLD), (grip(-.95, .3, .06), NIGHT), (np.hypot(np.hypot(z, t + 1.1) - .13, x) - .045, GOLD)]
    return f
def edge(k): # luz que corre na arma
    def f(p):
        t = -p[:, 1]; x, z = p[:, 0], p[:, 2]
        if k == "Vesper": return [(smax(np.hypot(x * .8, z) - .035, np.abs(t - 3.1) - 1.35, .02), GLOW), (ellipsoid(p, (0, -1.35, 0), (.05, .1, .1)), GLOW)]
        if k == "Sentinela": return [(smax(np.hypot(x * .7, z - .055 * np.clip(t, 0, 9) ** 2 - .02) - .034, np.abs(t - 1.55) - 1.1, .02), GLOW)]
        if k == "Augure": return [(ellipsoid(p, (0, 0, 0), (.09, .16, .09)), GLOW)]
        return [(ellipsoid(p, (0, -3.0, 0), (.1, .1, .1)), GLOW)]
    return f
def shield(p): # escudo do Baluarte, frente em -Y, centro na origem
    x, z = p[:, 0], p[:, 2]; y = p[:, 1] - .22 * x * x; low = -1.5 + .9 * (np.abs(x) / .95) ** 2; out = smax(np.abs(x) - .9 + .06 * np.clip(-z, 0, 2), np.maximum(z - 1.35 - .15 * np.cos(x * 2), low - z), .1)
    c = V(0, -.03, .15); q = p.copy(); q[:, 1] = y
    return [(smax(out, np.abs(y) - .05, .03), BRONZE), (smax(np.abs(out + .05) - .06, np.abs(y) - .1, .03), GOLD), (rays(q, tuple(c), .36, .78, 12, .1, .1), GOLD), (torus(q, tuple(c), .33, .06), GOLD), (box(p, (0, .16, .1), (.05, .1, .3), .03), NIGHT)]
def boss(p): return [(ellipsoid(p, (0, -.06, .15), (.25, .1, .25)), GLOW)]
def cape(p): # capa de um lado só, do ombro esquerdo até a canela
    z = p[:, 2]; t = np.clip((5.4 - z) / 4.4, 0, 1); x = p[:, 0] - .28 + .1 * t; y = p[:, 1] - .5 - .55 * t - (.03 + .1 * t) * np.sin(x * 9 + 1); half = .5 + .34 * t
    d = smax(smax(np.abs(x) - half, np.maximum(z - 5.42, .85 + .22 * np.sin(x * 11) * t + .3 * x - z), .05), np.abs(y) - .035, .02); hem = smax(d - .02, z - 1.12 - .22 * np.sin(x * 11) * t - .3 * x, .02)
    return [(d, CLOTH), (hem, GOLD), (cone(p, (-.2, .44, 5.4), (.82, .42, 5.38), .07, .09), GOLD)]

KINDS = ("Sentinela", "Punho", "Baluarte", "Augure", "Vesper"); LEFT = V(-1, 1, 1)
def parts(k):
    big = 1.25 if k == "Vesper" else 1.; n = lambda t: int(t * big)
    out = [("Hips", hips(k), (-1.4, -1.4, .1) if k == "Augure" else (-1.05, -1.05, 1.6), (1.4, 1.4, 3.9) if k == "Augure" else (1.05, 1.05, 3.9), .03, n(1700), V(0, 0, 3.4), None), ("Torso", torso(k), (-1.45, -1, 3.2), (1.45, 1.3, 6.45), .026, n(2600), WA, "Hips"),
        ("Head", head(k), (-1.3, -.75, 5.2), (1.3, 1., 7.4), .022, n(2300), NK, "Torso"), ("Upper", upper(k), (.35, -.65, 3.75), (1.75, .7, 6.15), .024, n(1300), SH, "Torso"), ("Fore", fore(k), (.55, -.75, 2.1), (1.85, .85, 4.4), .022, n(1050), EL, "Upper"),
        ("Thigh", thigh(k), (0, -.5, 1.45), (.95, .5, 3.5), .03, 420, HP, "Hips"), ("Shin", shin(k), (.1, -.5, .2), (.95, .45, 2.05), .024, 700, KN, "Thigh"), ("Foot", foot(k), (.2, -.75, -.05), (.9, .35, .65), .022, 700, AN, "Shin"),
        ("CoreGlow", core(k), (-.35, -.75, 4.1), (.35, -.35, 5.1), .025, 120, WA, "Torso"), ("EyesGlow", eyes(k), (-.4, -.6, 5.6), (.4, -.3, 6.35), .014, 160, NK, "Head")]
    if k != "Punho": out += [("Weapon", weapon(k), (-.65, -5.5, -1.9), (.65, 3.5, 1.9), .022, n(1300), V(0, 0, 0), None), ("WeaponGlow", edge(k), (-.2, -4.7, -.3), (.2, .3, .9), .02, 240, V(0, 0, 0), None)]
    if k == "Baluarte": out += [("Shield", shield, (-1.1, -.3, -1.7), (1.1, .5, 1.7), .028, 1500, V(0, 0, 0), None), ("ShieldGlow", boss, (-.35, -.25, -.2), (.35, .15, .5), .025, 140, V(0, 0, 0), None)]
    if k == "Vesper": out.append(("Cape", cape, (-1., .3, .4), (1.4, 1.5, 5.6), .03, 1500, V(.3, .44, 5.4), "Torso"))
    return out

def make(k, i):
    name, f, lo, hi, step, target, joint, parent = parts(k)[i]; reset(); g = lambda p: np.minimum.reduce([d for d, _ in f(p)]); m = sculpt(g, lo, hi, step, target); m.G = ["base"] * len(m.G)
    P, N = np.array(m.P), np.array(m.N); L = f(P); pick = np.argmin([d for d, _ in L], 0); ink = np.array([c for _, c in L], float)[pick]
    if "Glow" not in name: # claro nas quinas, escuro nas frestas, e um desgaste leve no metal
        u = np.cross(N, V(.31, .52, .79)); u /= np.linalg.norm(u, axis=1, keepdims=True); w = np.cross(N, u); s = .045
        bend = sum(g(P + (u * math.cos(t) + w * math.sin(t)) * s) for t in np.arange(8) * math.pi / 4) / 8 / s; crack = np.minimum(0, g(P + N * s * 3) / (s * 3) - .85); wear = np.array([noise(q, 7) for q in P]) * .06
        ink = ink * (1 - np.clip(-bend * 1.6, 0, .5) - np.clip(-crack * .75, 0, .45))[:, None] * (.86 + .2 * np.clip(N[:, 2:], 0, 1)) * (1 + wear)[:, None]; hot = np.clip((bend - .12) * 1.8, 0, .5)[:, None]; ink = ink + (np.array((236, 196, 132.)) - ink) * hot
    return m, {tuple(p): c for p, c in zip(m.P, np.clip(ink, 0, 255) / 255)}

def mirror(m): o = Mesh(); o.P = [p * LEFT for p in m.P]; o.N = [n * LEFT for n in m.N]; o.T = [(a, c, b) for a, b, c in m.T]; o.G = list(m.G); return o
PAIR = ("Upper", "Fore", "Thigh", "Shin", "Foot"); WHITE = {"base": (255, 255, 255)}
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
