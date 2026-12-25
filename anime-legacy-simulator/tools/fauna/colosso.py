"""Colosso Índigo: guerreiro gigante de energia com armadura, elmo de chifres, asas de lâminas e espada. Desenho original,
desenhado direto aqui: máscara fechada, chifres grandes, couraça em volta do peito aberto, ombreiras de espinhos, manoplas e grevas.

Uso: python colosso.py pasta_saida [foto.png]
Em pé, braços soltos, frente = -Y, pés no chão, 10 unidades até o elmo (o jogo aumenta). O peito é aberto: é ali que o dono flutua.
"""
import sys
PYTHON = sys.executable # o bpy troca este valor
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
def curve(pts, n=9): # curva lisa por pontos com raio
    q = spline([(*a, r) for a, r in pts], n); return [(tuple(v[:3]), float(v[3])) for v in q]
def gem(p, c, r): # losango de pontas curvas (abertura do peito)
    q = np.abs(p - np.array(c, float)) / np.array(r, float); return ((q[:, 0] ** 1.25 + q[:, 2] ** 1.25) ** .8 - 1) * min(r[0], r[2]) * .8
def saw(z, step): return 1 - np.mod(z, step) / step # 1 na barra de baixo de cada placa, 0 em cima: escama de armadura
def union(*d): return np.minimum.reduce(d)
def side(p): q = p.copy(); q[:, 0] = np.abs(q[:, 0]); return q # espelha: esculpe um lado só

def panel(p, c, w, h, turn=(0, 0, 0), bend=0., t=.09, rim=.085):
    """Placa de armadura olhando para -Y, com borda alta e miolo rebaixado; bend enrola a placa no corpo."""
    q = (p - np.array(c, float)) @ rot(*turn); y = q[:, 1] - bend * q[:, 0] ** 2
    out = smax(np.abs(q[:, 0]) - w, np.abs(q[:, 2]) - h, .07); d = smax(out, np.abs(y) - t, .035)
    return smax(d, -smax(out + rim, y + t * .35, .02), .02)
def rope(p, pts, r, turns): # corda trançada por uma linha de pontos
    d = np.full(len(p), 1e9); run = 0.
    for a, b in zip(pts, pts[1:]):
        a, b = np.array(a, float), np.array(b, float); v = b - a; L = np.linalg.norm(v); v /= L; q = p - a; t = np.clip(q @ v, 0, L); w = q - t[:, None] * v
        e = np.cross(v, V(0, 1, 0)); e /= np.linalg.norm(e); f = np.cross(v, e); ang = np.arctan2(w @ f, w @ e); d = np.minimum(d, np.linalg.norm(w, axis=1) - r * (1 + .16 * np.cos(3 * ang + turns * (run + t)))); run += L
    return d
def cuts(p, d, marks): # riscos de batalha
    for a, b in marks: d = smax(d, -cone(p, a, b, .05, .02), .04)
    return d

TRIM = [None] # distância até a borda dourada mais próxima, anotada enquanto a forma é calculada
def scute(p, c, pts, turn=(0, 0, 0), bend=0., keel=0., t=.08, rim=.07, lift=0.):
    """Placa de armadura de contorno livre: enrolada no corpo (bend), com vinco no meio (keel), borda alta e miolo rebaixado."""
    q = (p - np.array(c, float)) @ rot(*turn); y = q[:, 1] - bend * q[:, 0] ** 2 - keel * np.abs(q[:, 0]) - lift * q[:, 2] ** 2
    out = np.full(len(p), 9.); box = np.abs(np.array(pts)).max(0) + .5; near = (np.abs(q[:, 0]) < box[0]) & (np.abs(q[:, 2]) < box[1]); far = np.hypot(np.maximum(np.abs(q[:, 0]) - box[0] + .4, 0), np.maximum(np.abs(q[:, 2]) - box[1] + .4, 0)); out = np.maximum(far, .1)
    if near.any(): out[near] = poly2(q[near, 0], q[near, 2], pts)
    if TRIM[0] is not None: TRIM[0] = np.minimum(TRIM[0], np.maximum(np.abs(out + rim * .5) - rim * .5, np.abs(y) - t))
    d = smax(out, np.abs(y) - t, .03) * .82; return smax(d, -smax(out + rim, y + t * .3, .02), .02)
def both(pts): return list(pts) + [(-x, z) for x, z in reversed(pts) if x > 1e-6] # contorno simétrico a partir da metade direita
def horn(p, pts, twist=0.): # chifre com anéis entalhados na base
    c = curve(pts, 15); d = chain(p, c, .03); base = np.array(c[0][0]); r = np.linalg.norm(p - base, axis=1); L = np.linalg.norm(np.array(c[-1][0]) - base)
    return d - .022 * np.sin(r * 15) * np.clip(1 - r / L * 1.5, 0, 1)

CORE = V(0, -.62, 7.02)
def frame(p, k): return gem(p, CORE, (.66 + k, 1, .98 + k * 1.5))
def torso(p):
    q = side(p); z = p[:, 2]
    # corpo por baixo da armadura: tronco em V, cintura fina, costas largas
    d = smin(box(p, (0, .12, 7.2), (1.2, .72, .92), .5), cone(p, (0, .04, 5.05), (0, .06, 6.3), .74, .86), .35)
    d = smin(d, ellipsoid(q, (1.12, .3, 6.95), (.42, .6, 1.0), (0, 14, 0)), .14); d = smin(d, cone(q, (.2, .16, 8.3), (1.3, .12, 8.0), .42, .38), .16); d = smin(d, cone(p, (0, .1, 7.9), (0, .06, 8.6), .46, .38), .12)
    for k in range(5): d = smin(d, chain(q, [((.1, -.8 + k * .02, 6.28 - k * .24), .1), ((.56, -.68 + k * .02, 6.36 - k * .24), .1), ((.95, -.2, 6.5 - k * .23), .07)], .04), .05) # fibras do abdome
    for k in (0, 1): d = smin(d, ellipsoid(q, (.52, .78, 7.65 - k * .75), (.46, .24, .42)), .1)
    # couraça: duas placas de peito que abraçam a abertura, com uma segunda camada por baixo
    chest = [(.02, 1.42), (.62, 1.3), (1.28, 1.02), (1.42, .45), (1.22, -.35), (.78, -.86), (.2, -1.5), (.02, -1.62), (.02, -1.16), (.46, -.52), (.8, 0), (.46, .52), (.02, 1.16)]
    d = np.minimum(d, scute(q, (0, -.98, 7.02), chest, (0, 0, 0), .34, 0, .1, .08, -.05))
    d = np.minimum(d, scute(q, (0, -.8, 6.62), [(.5, .1), (1.4, .5), (1.46, -.2), (1.1, -.72), (.42, -1.12), (.1, -1.24)], (0, 0, 0), .32, 0, .08, .06))
    ring = smax(frame(p, .17), -frame(p, 0), .03); d = smin(d, smax(ring, np.abs(p[:, 1] + 1.06 - .3 * p[:, 0] ** 2) - .16, .05), .02) # moldura da abertura
    for sx, sz in ((.86, 7.02), (0, 8.42), (0, 5.62)): d = np.minimum(d, gem(q, (sx, -1.1 + .3 * sx * sx, sz), (.1, 1, .2)) + 0 * z + np.maximum(np.abs(q[:, 1] + 1.12 - .3 * sx * sx) - .14, 0)) # cravos
    d = smax(d, -smax(gem(p, CORE, (.66, 1, .98)), box(p, (0, -.75, 7.02), (2, .85, 2), .1), .1), .05) # peito aberto
    # lâminas da barriga, em V, uma por cima da outra
    for k in range(3): d = np.minimum(d, scute(p, (0, -.96 + k * .02, 5.92 - k * .26), both([(0, -.3), (.42, -.14), (.92, .16), (.92, .4), (.42, .16), (0, .02)]), (-7, 0, 0), .4, 0, .06, .05))
    # gola alta, aberta na frente
    a = np.arctan2(p[:, 0], -(p[:, 1] - .1)); r = np.hypot(p[:, 0], p[:, 1] - .1); top = 8.4 + .3 * np.abs(np.sin(a / 2)) + .1 * np.abs(np.sin(a * 3)); collar = smax(np.abs(r - .74 - .3 * (z - 8.2)) - .06, np.maximum(z - top, 8.02 - z), .04); d = np.minimum(d, smax(collar, .8 - np.abs(a), .05))
    # costas: espinhos de placa descendo a coluna
    for k in range(5): d = np.minimum(d, scute(p, (0, .98 - k * .035, 7.95 - k * .55), both([(0, -.42), (.3, -.1), (.42, .26), (0, .36)]), (-16, 0, 180), .3, .25, .08, .06)); d = smin(d, chain(p, curve([((0, 1.05 - k * .03, 7.98 - k * .55), .12), ((0, 1.36 - k * .05, 7.98 - k * .55), .08), ((0, 1.6 - k * .06, 8.2 - k * .55), .01)], 6), .03), .04)
    d = np.minimum(d, scute(q, (.72, 1.0, 7.35), [(-.3, .7), (.42, .62), (.62, .1), (.3, -.8), (-.12, -1.2), (-.3, -.3)], (0, 0, 168), .3, 0, .07, .06)) # omoplatas
    # cinturão com emblema de sol partido
    d = np.minimum(d, smax(np.abs(np.hypot(p[:, 0], p[:, 1] * 1.05) - .96) - .1, np.abs(z - 5.02) - .19, .05)); 
    for h in (5.2, 4.84): d = np.minimum(d, np.hypot(np.hypot(p[:, 0], p[:, 1] * 1.05) - 1.05, z - h) - .06)
    e = p - V(0, -1.2, 5.02); er = np.hypot(e[:, 0], e[:, 2]); ea = np.arctan2(e[:, 0], e[:, 2]); sun = smax(er - .3 - .17 * np.clip(np.cos(ea * 8), -.2, 1), np.abs(e[:, 1]) - .13, .04); d = np.minimum(d, smax(sun, -smax(np.abs(er - .24) - .035, e[:, 1] + .06, .02), .02)); d = np.minimum(d, ellipsoid(p, (0, -1.32, 5.02), (.13, .1, .13)))
    # saia: lança comprida na frente, abas em camadas dos lados e cauda de casaco atrás
    d = np.minimum(d, scute(p, (0, -1.2, 4.1), both([(0, -1.5), (.3, -1.05), (.4, .2), (.34, .72), (0, .8)]), (-8, 0, 0), .2, .12, .07, .07))
    for ang, n, w in ((38, 3, .42), (78, 4, .5), (118, 4, .5)):
        R = V(math.sin(math.radians(ang)), -math.cos(math.radians(ang)), 0)
        for k in reversed(range(n)): d = np.minimum(d, scute(q, tuple(R * (1.12 + k * .15) + V(0, 0, 4.62 - k * .42)), both([(0, -.46), (w * .62, -.3), (w + k * .03, .02), (w, .32), (0, .34)]), (-20, 0, ang), .28, .1, .06, .055))
    for x, ang, h in ((.42, 158, 1.95), (0, 180, 1.6)): d = np.minimum(d, scute(q if x else p, (x, 1.22, 4.0), both([(0, -h), (.3, -h * .62), (.46, .1), (.4, .84), (0, .9)]), (-13, 0, ang), .2, .12, .06, .07))
    return np.minimum(d, box(q, (.45, .8, 7.3), (.24, .26, .5), .12, (14, 0, 0))) # encaixe das asas

def head(p):
    q = side(p); z = p[:, 2]; y = p[:, 1]; r = np.hypot(p[:, 0], y - .1); ang = np.arctan2(p[:, 0], -(y - .1))
    d = ellipsoid(p, (0, .1, 9.12), (.5, .6, .6)); d = smin(d, ellipsoid(p, (0, -.04, 8.7), (.42, .5, .46)), .08)
    # calota em gomos, com quilha no alto
    d = d - .035 * np.abs(np.cos(ang * 5)) * np.clip((z - 9.15) * 4, 0, 1)
    d = np.minimum(d, smax(np.abs(p[:, 0]) - .05 - .04 * np.clip(9.9 - z, 0, 1), np.maximum(np.hypot(y - .15, z - 9.1) - .86, .5 - np.hypot(y - .15, z - 9.1)) + 9 * (z < 9.05), .03))
    # máscara fechada: testa em V, faces de placa e queixo em ponta
    d = np.minimum(d, scute(p, (0, -.52, 9.2), both([(0, -.3), (.13, -.18), (.5, .1), (.56, .32), (.2, .3), (0, .62)]), (10, 0, 0), .62, .1, .06, .05)) # testa
    d = np.minimum(d, scute(q, (0, -.6, 8.62), [(.05, .14), (.2, .1), (.46, .24), (.55, -.02), (.36, -.4), (.1, -.62), (.05, -.3)], (4, 0, 0), .7, .12, .06, .04)) # faces
    d = smin(d, chain(p, [((0, -.6, 9.02), .05), ((0, -.76, 8.72), .075), ((0, -.7, 8.5), .05)], .03), .03) # nariz de lâmina
    for k in range(3): d = smax(d, -cone(q, (.13 + k * .1, -.86, 8.46 + k * .035), (.12 + k * .085, -.72, 8.16 + k * .06), .024, .018), .015) # respiros da boca
    d = smax(d, -box(q, (.23, -.6, 8.94), (.21, .24, .075), .03, (0, -24, 0)), .02) # fenda dos olhos
    d = np.minimum(d, chain(q, curve([((.03, -.72, 9.02), .05), ((.24, -.68, 9.15), .055), ((.5, -.44, 9.32), .05), ((.74, -.12, 9.52), .012)], 8), .02)) # sobrancelha que vira lâmina
    d = np.minimum(d, horn(q, [((.36, -.42, 8.4), .09), ((.52, -.62, 8.22), .08), ((.56, -.86, 8.34), .05), ((.52, -.98, 8.58), .006)])) # presas do queixo
    # chifres: grandes, para fora e para cima, com uma ponta menor na frente
    d = smin(d, horn(q, [((.38, .02, 9.4), .2), ((.86, .1, 9.62), .19), ((1.26, .16, 10.1), .15), ((1.3, .06, 10.75), .1), ((1.02, -.12, 11.3), .008)]), .04)
    d = smin(d, horn(q, [((.92, .08, 9.66), .11), ((1.32, -.12, 9.72), .08), ((1.66, -.3, 10.02), .006)]), .04)
    d = smin(d, horn(p, [((0, -.42, 9.72), .1), ((0, -.62, 10.1), .085), ((0, -.5, 10.62), .008)]), .03) # chifre da testa
    for k in range(4): # proteção da nuca: abas que se sobrepõem e abrem em pontas
        z0 = 9.02 - k * .2; lap = smax(np.abs(r - (.62 + k * .13 + (z0 - z) * .55)) - .042, np.abs(z - z0 + .08) - .13 - .05 * np.abs(np.cos(ang * 4)), .04); d = np.minimum(d, smax(lap, np.cos(ang) - (.2 - k * .06), .05))
    for i in range(9): # crina comprida
        x = (i - 4) / 4; w = math.sin(i * 2.1) * .14
        d = smin(d, chain(p, curve([((x * .2, .45, 9.6), .13), ((x * .5, .95, 9.4 + w), .15), ((x * .78, 1.35, 8.7 + w), .13), ((x * .98, 1.5, 7.8 + w), .1), ((x * 1.15, 1.9, 6.7 - w * 2), .012)], 8), .04), .03)
    return d
def eyes(p): q = side(p); return box(q, (.24, -.55, 8.94), (.2, .08, .06), .03, (0, -24, 0))

SH, EL, WR = V(1.42, .05, 7.6), V(1.72, .1, 5.95), V(1.82, 0, 4.5)
def upper(p): # braço musculoso com fibras e ombreira enorme em camadas
    d = chain(p, [(tuple(SH), .46), ((1.56, .08, 6.9), .37), (tuple(EL), .32)], .1); d = smin(d, ellipsoid(p, (1.58, .02, 7.55), (.5, .54, .56)), .06)
    for y, w in ((-.2, .32), (.3, .3)): d = smin(d, ellipsoid(p, (1.6, y, 6.76), (w, .3, .62), (0, -6, 0)), .1)
    a = np.arctan2(p[:, 0] - 1.6, -(p[:, 1] - .05)); d = d - .012 * np.sin(a * 9 + p[:, 2] * 1.5) * (p[:, 2] < 7.3)
    d = np.minimum(d, np.hypot(np.hypot(p[:, 0] - 1.63, p[:, 1] - .08) - .4, p[:, 2] - 6.62) - .07) # bracelete
    for k, (c, tilt, w, h) in enumerate((((2.12, .05, 6.98), -12, .74, .54), ((2.2, .05, 7.42), -20, .86, .54), ((2.12, .05, 7.92), -36, .98, .6))): d = np.minimum(d, scute(p, c, both([(0, -h * 1.25), (w * .5, -h * .82), (w, -h * .2), (w * .94, h * .6), (0, h * .8)]), (tilt, 0, 90), .62, .08, .095, .09))
    d = np.minimum(d, scute(p, (1.62, .05, 8.4), both([(0, -.62), (.5, -.5), (.84, .05), (.6, .5), (0, .62)]), (-68, 0, 90), .34, .1, .09, .08)) # tampa de cima
    for y, h in ((-.42, .82), (.12, 1.12), (.62, .7)): d = smin(d, horn(p, [((2.0, y, 8.2), .16), ((2.36, y * 1.1, 8.34 + h * .2), .13), ((2.58, y * 1.2, 8.3 + h * .62), .08), ((2.56, y * 1.3, 8.3 + h), .006)]), .04)
    return d
def fore(p): # manopla em placas, com três lâminas atrás, e punho fechado (segura a espada no eixo Y)
    z = p[:, 2]; d = chain(p, [(tuple(EL), .31), ((1.78, .06, 5.4), .4), ((1.82, 0, 4.72), .26)], .08); r = np.hypot(p[:, 0] - 1.79, p[:, 1] - .03); t = (z - 4.8) / 1.0; a = np.arctan2(p[:, 0] - 1.79, -(p[:, 1] - .03))
    guard = smax(np.abs(r - (.36 + .14 * t + .03 * np.abs(np.cos(a * 3)))) - .055, np.maximum(4.86 - z, z - 5.72 - .16 * np.cos(a - 1.57)), .04); d = np.minimum(d, guard)
    for h, k in ((5.0, .43), (4.86, .4)): d = np.minimum(d, np.hypot(r - k, z - h) - .062)
    d = np.minimum(d, scute(p, (2.3, .03, 5.42), both([(0, -.62), (.2, -.4), (.36, .2), (.2, .62), (0, .95)]), (-9, 0, 90), .5, .16, .07, .06)) # placa de fora
    for k in range(3): d = smin(d, chain(p, curve([((1.95, .36, 5.62 - k * .24), .1), ((2.06, .66, 5.78 - k * .24), .075), ((2.12, .92, 6.1 - k * .26), .006)], 7), .02), .03) # lâminas
    d = np.minimum(d, scute(p, (2.13, 0, 4.5), both([(0, -.3), (.3, -.18), (.34, .16), (0, .26)]), (5, 0, 90), .3, .1, .06, .05)); d = smin(d, box(p, (1.84, 0, 4.47), (.18, .36, .21), .1), .06)
    for i in range(4): # dedos enrolados no cabo, com uma placa em cada nó
        y = -.27 + i * .18; ring = np.hypot(np.hypot(p[:, 0] - 1.84, p[:, 2] - 4.2) - .185, p[:, 1] - y) - .1; d = smin(d, ring, .02); d = np.minimum(d, ellipsoid(p, (2.08, y, 4.3), (.09, .085, .13)))
    return smin(d, chain(p, [((1.72, -.3, 4.45), .1), ((1.6, -.34, 4.25), .095), ((1.66, -.32, 4.03), .08)], .04), .03)
GRIP = V(1.84, 0, 4.2)

HP, KN = V(.62, 0, 4.75), V(.92, -.14, 2.68)
def thigh(p): # coxa forte com placa na frente e do lado
    d = chain(p, [(tuple(HP), .64), ((.8, -.04, 3.8), .62), ((.88, -.08, 3.1), .5), (tuple(KN), .42)], .12); z = p[:, 2]; a = np.arctan2(p[:, 0] - .82, -p[:, 1]); d = d - .02 * np.sin(a * 8 + z * 1.6)
    d = np.minimum(d, scute(p, (.86, -.62, 3.62), both([(0, -.62), (.3, -.42), (.44, .2), (.3, .72), (0, .82)]), (4, 0, 6), .45, .14, .08, .07)); return np.minimum(d, scute(p, (1.42, -.05, 3.62), both([(0, -.6), (.3, -.4), (.42, .2), (.3, .66), (0, .74)]), (2, 0, 88), .45, .1, .07, .06))
AN = V(1.02, 0, .6) # tornozelo: a canela e o pé são peças separadas, para o pé ficar plano no chão
def shin(p): return np.minimum(smax(lower(p), .56 - p[:, 2], .05), ellipsoid(p, tuple(AN), (.3, .3, .24)))
def foot(p): return smax(sabaton(p), p[:, 2] - .74, .06)
def lower(p): # greva com quilha, joelheira de espinho e panturrilha em placas
    z = p[:, 2]; d = chain(p, [(tuple(KN), .42), ((.97, .1, 1.95), .5), ((1.02, .02, .6), .34)], .1); r = np.hypot(p[:, 0] - .99, p[:, 1] - .03); a = np.arctan2(p[:, 0] - .99, -(p[:, 1] - .03))
    for k in range(3): d = np.minimum(d, smax(np.abs(r - (.52 + .03 * k - .12 * (z - 1.9 + k * .42))) - .05, np.abs(z - 2.0 + k * .44) - .24 - .07 * np.cos(a - math.pi), .04)) # anéis de placa
    d = np.minimum(d, scute(p, (.99, -.62, 1.5), both([(0, -.86), (.26, -.7), (.36, .1), (.4, .7), (0, 1.0)]), (3, 0, 0), .55, .22, .08, .07)); d = np.minimum(d, scute(p, (.93, -.66, 2.76), both([(0, -.5), (.34, -.18), (.42, .22), (0, .62)]), (-6, 0, 0), .5, .24, .09, .07)) # greva e joelheira
    d = smin(d, horn(p, [((.93, -.68, 2.86), .15), ((.94, -.98, 3.0), .11), ((.95, -1.12, 3.36), .006)]), .04); d = np.minimum(d, smax(r - .5, np.abs(z - .78) - .1, .05)); return d
def sabaton(p):
    d = smin(chain(p, [((1.02, .3, .32), .3), ((1.02, -.2, .42), .36), ((1.04, -.8, .26), .27)], .12), lower(p), .1); d = np.minimum(d, box(p, (1.03, -.28, .07), (.44, .98, .11), .06))
    for k in range(4): y = -.18 - k * .24; b = p - V(1.03, y, .1); arc = np.hypot(b[:, 0], b[:, 2] * 1.05); d = np.minimum(d, smax(np.abs(arc - (.47 - k * .035)) - .05, np.abs(b[:, 1] + .35 * (b[:, 2] - .3)) - .16, .03)) # escamas do peito do pé
    for x in (-.27, 0, .27): d = smin(d, chain(p, curve([((1.03 + x, -.92, .24), .16), ((1.03 + x * 1.2, -1.24, .27), .12), ((1.03 + x * 1.3, -1.52, .06), .012)], 7), .03), .03) # garras
    return smin(d, chain(p, curve([((1.02, .55, .3), .15), ((1.02, .82, .4), .09), ((1.02, 1.05, .66), .01)], 6), .02), .04) # esporão

BONE = [V(.45, .85, 7.3), V(1.5, 1.4, 8.9), V(3.1, 1.75, 10.2), V(4.9, 1.8, 10.35), V(6.3, 1.7, 9.6)]
def wing(p): # osso talhado em três partes, com garra na dobra
    B = spline(BONE, 101); at = lambda i: tuple(B[i]); d = chain(p, [(at(0), .36), (at(9), .3), (at(17), .25)], .06)
    d = np.minimum(d, chain(p, [(at(15), .36), (at(23), .25), (at(34), .22), (at(46), .27), (at(52), .36)], .08)); d = np.minimum(d, chain(p, [(at(51), .33), (at(60), .24), (at(76), .19), (at(90), .13), (at(100), .02)], .08))
    k = B[52]; d = np.minimum(d, chain(p, curve([(tuple(k + V(0, 0, .1)), .27), (tuple(k + V(.12, -.05, .62)), .19), (tuple(k + V(.62, -.12, 1.0)), .1), (tuple(k + V(1.15, -.15, .98)), .01)], 9), .04))
    return d
def feathers(m):
    """Penas em forma de lâmina de katana, em duas fileiras: costas retas, fio que curva até a ponta e um sulco no meio."""
    B = spline(BONE, 101); table = {}; deep, mid = np.array((.38, .42, .66)), np.array((.8, .84, .9)); light = EDGE / BASE
    # corte da lâmina: posição na largura (-1 = costas, 1 = fio), altura, cor
    CUT = [(-1, .35, mid), (-.72, 1, mid * 1.12), (-.3, 1, mid), (-.18, .35, deep), (-.06, 1, mid), (.52, .85, mid * 1.05), (.6, .8, light * .8), (1, .06, light)]
    for row, (count, first, size, back) in enumerate(((13, .04, 1., .06), (11, .03, .52, -.2))):
        for i in range(count):
            t = first + (1 - first) * i / (count - 1); b = B[int(t * 100)] + V(0, back + .035 * (i % 2), 0); long = size * (2.5 + 4.5 * math.sin(math.pi * (.12 + .6 * t))); tilt = math.radians(-6 + 60 * t ** 1.25); wide = (.4 if row == 0 else .33) * (.85 + .3 * t); rows = []
            for s in (0, .3, .6, .74, .84, .92, .97, 1):
                a = tilt + .2 * (1 - s) * (1 - t * .5) - .06; way = V(math.sin(a), .1 * (1 - t), -math.cos(a)); way /= np.linalg.norm(way)
                c = b.copy() if not rows else rows[-1][0] + way * long * (s - rows[-1][4]); u = np.cross(V(0, 1, 0), way); u /= np.linalg.norm(u); w = np.cross(way, u)
                rows.append((c, u * wide * min(1, .62 + s), w * .085 * (1 - .55 * s), 1 - 1.97 * max(0, (s - .7) / .3) ** 1.7, s))
            way = rows[-1][0] - rows[0][0]
            for sy in (1, -1):
                for (x0, h0, c0), (x1, h1, c1) in zip(CUT, CUT[1:]):
                    P, N, T = [], [], []
                    for c, u, w, lim, s in rows:
                        pts = [c + u * ((x + 1) / 2 * (lim + 1) - 1) + w * sy * h * (1 if s < 1 else .1) for x, h in ((x0, h0), (x1, h1))]; e = pts[1] - pts[0]; n = np.cross(e, way) if np.linalg.norm(e) > 1e-6 else w * sy; n = n * (np.sign(n @ (w * sy)) or 1); n = n / (np.linalg.norm(n) or 1)
                        for q, col in zip(pts, (c0, c1)):
                            q = q + n * 1e-5 * (1 + x0); P.append(q); N.append(n); k = max(0, (s - .45) / .55) ** 1.5 * .6; table[tuple(q)] = (col + (light - col) * k) * (.72 + .28 * min(1, s * 2.2))
                    for k in range(len(rows) - 1):
                        for tri in ((2 * k, 2 * k + 1, 2 * k + 3), (2 * k, 2 * k + 3, 2 * k + 2)):
                            f = np.cross(P[tri[1]] - P[tri[0]], P[tri[2]] - P[tri[0]])
                            if np.linalg.norm(f) > 1e-7: T.append(tri if f @ N[tri[0]] > 0 else (tri[0], tri[2], tri[1]))
                    m.add(P, N, T, "base")
    return table

def hamon(P): t = np.maximum(-P[:, 1], 0); return P[:, 2] - .016 * t ** 2 + .1 - .035 * np.sin(t * 5) - .02 * np.sin(t * 11.3 + 1) # linha ondulada do fio
def sword(p): # cabo na origem, lâmina para -Y com leve curva, sulco perto das costas
    t = -p[:, 1]; z = p[:, 2] - .016 * np.maximum(t, 0) ** 2; x = np.abs(p[:, 0]); tip = np.clip((7.3 - t) / 1.1, 0, 1); a = np.arctan2(p[:, 2], p[:, 0]); r = np.hypot(p[:, 0], p[:, 2])
    top = .27; low = -.27 + .54 * (1 - tip) ** 1.6; h = np.clip((z - low) / .3, 0, 1)
    d = smax(smax(x - (.014 + .085 * h), np.maximum(z - top, low - z), .02), np.maximum(.42 - t, t - 7.3), .02)
    d = smax(d, -smax(np.hypot(x - .115, z - .14) - .05, np.abs(t - 3.2) - 2.5, .03), .015) # sulco
    d = np.minimum(d, box(p, (0, -.72, .012), (.13, .2, .31), .05)) # colar da lâmina
    braid = np.maximum(np.abs(np.sin(p[:, 1] * 9 + a)), np.abs(np.sin(p[:, 1] * 9 - a))); d = np.minimum(d, smax(r - .12 - .035 * braid, np.abs(p[:, 1] - .3) - .78, .04)) # cabo trançado
    d = np.minimum(d, ellipsoid(p, (0, 1.1, 0), (.19, .13, .19))) # ponta do cabo
    d = np.minimum(d, smax(r - .43 - .07 * np.cos(a * 4), np.abs(t - .46) - .055, .04)); return np.minimum(d, np.hypot(r - .4 - .07 * np.cos(a * 4), t - .46) - .075) # guarda em flor, com aro

# tinta: índigo quase preto nas dobras, ouro nas bordas das placas
DEEP, BASE, EDGE = np.array((12, 10, 44.)), np.array((52, 46, 128.)), np.array((255, 196, 96.))
PAINT = {"base": tuple(BASE), "edge": tuple(EDGE), "glow": (255, 238, 190)}
def tint(f, k=.07):
    """Clareia as quinas e escurece as frestas: mede se a superfície dobra para fora ou para dentro em volta de cada ponto."""
    def prepare(m):
        P, N = np.array(m.P), np.array(m.N); u = np.cross(N, V(.31, .52, .79)); u /= np.linalg.norm(u, axis=1, keepdims=True); w = np.cross(N, u)
        bend = sum(f(P + (u * math.cos(t) + w * math.sin(t)) * k) for t in np.arange(8) * math.pi / 4) / 8 / k; crack = np.minimum(0, f(P + N * k * 2) / (k * 2) - .85)
        TRIM[0] = np.full(len(P), 9.); f(P); gold = (TRIM[0] < .008) * 1.; TRIM[0] = None; table = {}
        for p, n, b, c, g in zip(P, N, bend, crack, gold):
            col = BASE + (DEEP - BASE) * min(1, max(0, -b * 3.2) + max(0, -c * 1.3)); col = col + (EDGE - col) * min(1, max(0, (b - .16) * 3) * (1 - g) * .8 + g); table[tuple(p)] = col / BASE * (.8 + .24 * max(0, n[2]) + .12 * max(0, -n[1]))
        return table
    return prepare

def mirror(m):
    o = Mesh(); o.P = [p * V(-1, 1, 1) for p in m.P]; o.N = [n * V(-1, 1, 1) for n in m.N]; o.T = [(a, c, b) for a, b, c in m.T]; o.G = list(m.G); return o

def rims(f): # borda dourada das placas: negativo em cima dela
    def g(P): TRIM[0] = np.full(len(P), 9.); f(P); d = TRIM[0]; TRIM[0] = None; return d - .008
    return g
PARTS = [ # nome, forma, caixa, passo, triângulos, junta, em que peça está presa
    ("Torso", torso, (-2.15, -2.0, 1.9), (2.15, 2.15, 9.15), .042, 9800, V(0, 0, 4.9), None),
    ("Head", head, (-1.85, -1.15, 6.5), (1.85, 2.1, 11.45), .036, 11500, V(0, .05, 8.45), "Torso"),
    ("Upper", upper, (.7, -1.4, 5.5), (2.95, 1.5, 9.6), .034, 5000, SH, "Torso"),
    ("Fore", fore, (1.2, -.75, 3.75), (2.8, 1.15, 6.5), .034, 4200, EL, "Upper"),
    ("Thigh", thigh, (-.1, -1.0, 2.2), (1.9, .85, 5.45), .045, 1500, HP, "Torso"),
    ("Shin", shin, (.25, -1.3, .3), (1.8, .85, 3.55), .038, 3200, KN, "Thigh"),
    ("Foot", foot, (.35, -1.7, -.1), (1.75, 1.2, .85), .034, 2600, AN, "Shin"),
    ("Wing", wing, (0, .4, 6.8), (6.6, 2.3, 11.6), .055, 1500, V(.45, .75, 7.25), "Torso"),
    ("Sword", sword, (-.6, -7.4, -.6), (.6, 1.3, 1.25), .024, 3200, V(0, 0, 0), None),
]
FINE = {"Torso": .14, "Head": .08, "Upper": .09, "Fore": .09, "Thigh": .1, "Shin": .1}
def make(i): # uma peça por processo
    name, f, lo, hi, step, target, joint, parent = PARTS[i]; reset(); m = sculpt(f, lo, hi, step, target)
    if name == "Sword": refine(m, lambda P: np.where(P[:, 1] > -.95, 9., hamon(P)), .12); m.cut(lambda p, n: hamon(p[None])[0] if p[1] < -.9 else 1, "edge")
    if name in FINE: refine(m, rims(f), FINE[name]) # a divisa entre ouro e índigo sai limpa
    table = tint(f)(m)
    if name == "Wing": table.update(feathers(m))
    return m, table
def main():
    import pickle, subprocess, tempfile # cada peça é esculpida num processo separado (o Blender não divide processo)
    from concurrent.futures import ThreadPoolExecutor
    with tempfile.TemporaryDirectory() as tmp:
        def job(i):
            path = os.path.join(tmp, str(i)); subprocess.run([PYTHON, os.path.abspath(__file__), "--peca", str(i), path], check=True, stdout=subprocess.DEVNULL)
            with open(path, "rb") as fh: P, N, T, G, table = pickle.load(fh)
            m = Mesh(); m.P, m.N, m.T, m.G = P, N, T, G; return m, table
        with ThreadPoolExecutor(min(4, os.cpu_count() or 1)) as pool: done = list(pool.map(job, range(len(PARTS))))
    reset(); out = []; look = lambda table, s=1: lambda p, n, g: table.get((p[0] * s, p[1], p[2]), 1) if g == "base" else 1
    for (name, *_, joint, parent), (m, table) in zip(PARTS, done):
        if name in ("Upper", "Fore", "Thigh", "Shin", "Foot", "Wing"): # x > 0 aqui é a esquerda do guerreiro
            up = parent if parent == "Torso" else "L" + parent; out.append(("L" + name, m, PAINT, look(table), joint, up))
            out.append(("R" + name, mirror(m), PAINT, look(table, -1), joint * V(-1, 1, 1), up.replace("L", "R", 1) if up[0] == "L" else up))
        else: out.append((name, m, PAINT, look(table), joint, parent))
    e = sculpt(eyes, (-.6, -.68, 8.7), (.6, -.3, 9.25), .025, 260); e.G = ["glow"] * len(e.G); out.append(("Glow", e, PAINT, None, V(0, .05, 8.45), "Head"))
    export("Colosso", out, sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2:
        put = [(m, c, s, None) for n, m, c, s, *_ in out if n != "Sword"]; sw = next(o for o in out if o[0] == "Sword")
        for s in (1, -1): M = np.eye(4); M[:3, 3] = GRIP * V(s, 1, 1); put.append((sw[1], sw[2], sw[3], M))
        photo(put, sys.argv[2], (5, -21, 7.5), (0, 0, 5.7), 46, (1300, 1000)); photo(put, sys.argv[2].replace(".png", "_perto.png"), (2.6, -7.5, 9.4), (0, 0, 8.2), 42, (1100, 900))
if __name__ == "__main__":
    if sys.argv[1] == "--peca":
        import pickle
        m, table = make(int(sys.argv[2]))
        with open(sys.argv[3], "wb") as fh: pickle.dump((m.P, m.N, m.T, m.G, table), fh)
    else: main()
