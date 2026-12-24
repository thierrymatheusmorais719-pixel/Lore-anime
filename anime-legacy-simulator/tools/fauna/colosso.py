"""Colosso Índigo: guerreiro gigante de energia com armadura, elmo de chifres, asas de lâminas e espada. Desenho original,
esculpido a partir das artes geradas no ForgeGUI (corpo e asa); a espada foi desenhada direto aqui.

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

CORE = V(0, -.62, 7.02)
def frame(p, k): # contorno do losango com pontas lobadas
    a = np.arctan2((p[:, 2] - CORE[2]) / 1.4, p[:, 0]); return gem(p, CORE, (.66 + k, 1, .98 + k * 1.4)) - .035 * np.cos(8 * a) * (k > .1)
def torso(p):
    q = side(p); z = p[:, 2]
    d = smin(box(p, (0, .1, 7.05), (1.02, .66, .95), .5), cone(p, (0, .02, 5.05), (0, .02, 6.2), .76, .8), .3)
    d = smin(d, ellipsoid(q, (.66, -.36, 7.42), (.66, .5, .5), (0, -14, 0)), .07) # peitoral
    d = smin(d, ellipsoid(q, (1.0, .25, 6.75), (.36, .55, .95), (0, 12, 0)), .12) # dorsal
    for k in range(3): d = smin(d, ellipsoid(q, (.27, -.68 + k * .03, 6.2 - k * .36), (.27, .16, .19)), .07) # abdome
    for k in range(4): d = smin(d, ellipsoid(q, (.74, -.4, 6.42 - k * .3), (.27, .17, .13), (0, 34, 0)), .1) # costelas
    d = smin(d, cone(q, (.2, .1, 8.2), (1.18, .1, 7.9), .36, .34), .16) # trapézio
    d = smin(d, cone(p, (0, .08, 7.9), (0, .05, 8.55), .42, .36), .12)
    d = smin(d, cone(q, (.12, -.36, 8.02), (1.0, -.26, 8.06), .09, .07), .16) # clavícula
    for k in (0, 1): d = smin(d, ellipsoid(q, (.5, .72, 7.6 - k * .75), (.42, .2, .4)), .1) # costas
    d = cuts(p, d, [((.72, -.95, 7.75), (.95, -.84, 7.3)), ((-.9, -.9, 7.72), (-.62, -.98, 7.55)), ((-.75, -.98, 7.6), (-.78, -.95, 7.25)), ((.55, -.85, 6.25), (.85, -.62, 6.0)), ((-.95, -.6, 6.7), (-.6, -.8, 6.45))])
    ring = smax(frame(p, .26), -frame(p, 0), .03); body = box(p, (0, .04, 7.02), (1.12, .98, 1.5), .5) # moldura talhada
    f = smax(smax(ring, np.abs(body) - .12, .05), p[:, 1] + .3, .05); d = smin(d, f, .03)
    d = smax(d, -smax(gem(p, CORE, (.66, 1, .98)), box(p, (0, -.75, 7.02), (2, .85, 2), .1), .1), .05) # peito aberto
    d = np.minimum(d, smax(np.abs(np.hypot(p[:, 0], p[:, 1] * 1.05) - .92) - .07, np.abs(z - 5.3 - .08 * np.abs(np.sin(np.arctan2(p[:, 0], p[:, 1]) * 3))) - .2, .05)) # faixa da cintura
    a = np.arctan2(p[:, 1] * 1.05, p[:, 0]); u, w = np.hypot(p[:, 0], p[:, 1] * 1.05) - 1.0, z - 4.98 # corda em volta da cintura
    d = np.minimum(d, np.hypot(u, w) - .17 * (1 + .16 * np.cos(3 * np.arctan2(w, u) + 27 * a)))
    knot = curve([((-.34, -1.12, 5.0), .1), ((-.1, -1.3, 5.2), .1), ((.2, -1.32, 5.02), .1), ((.02, -1.36, 4.78), .1), ((-.22, -1.34, 5.02), .1), ((.08, -1.4, 5.16), .1), ((.34, -1.14, 4.96), .1)], 15)
    d = np.minimum(d, rope(p, [k for k, _ in knot], .125, 9)); d = np.minimum(d, rope(q, [k for k, _ in curve([((.08, -1.28, 4.9), 1), ((.3, -1.42, 4.5), 1), ((.34, -1.5, 4.0), 1), ((.32, -1.5, 3.72), 1)], 7)], .125, 9))
    d = np.minimum(d, ellipsoid(q, (.32, -1.5, 3.62), (.17, .15, .13))) # ponta da corda
    # saia: avental na frente e atrás, placas empilhadas dos lados
    for sgn in (0, 180):
        R = V(math.sin(math.radians(sgn)), -math.cos(math.radians(sgn)), 0)
        for k, (h, r) in enumerate(((.42, 1.0), (.3, 1.13), (.34, 1.24))): d = np.minimum(d, panel(p, tuple(R * r + V(0, 0, 4.5 - k * .52)), .56 + k * .05, h, (-12, 0, sgn), .3))
    for ang, n in ((52, 4), (92, 4), (134, 4)):
        R = V(math.sin(math.radians(ang)), -math.cos(math.radians(ang)), 0)
        for k in range(n): d = np.minimum(d, panel(q, tuple(R * (1.02 + k * .13) + V(0, 0, 4.56 - k * .4)), .38 + k * .02, .27, (-20, 0, ang), .3))
    return np.minimum(d, box(q, (.45, .74, 7.25), (.2, .22, .5), .12, (14, 0, 0))) # encaixe das asas

def head(p):
    q = side(p); z = p[:, 2]; y = p[:, 1]
    d = ellipsoid(p, (0, .08, 9.12), (.52, .58, .56)); r = np.hypot(p[:, 0], y - .1); ang = np.arctan2(p[:, 0], -(y - .1))
    d = d - .03 * (np.cos(ang * 14) > .55) * (z > 9.2) # nervuras do elmo
    d = smin(d, ellipsoid(p, (0, -.04, 8.74), (.46, .5, .5)), .06) # rosto
    d = smin(d, ellipsoid(q, (.27, -.4, 8.72), (.16, .15, .13)), .05) # maçã do rosto
    d = smax(d, -box(q, (.21, -.54, 8.93), (.165, .16, .06), .03, (0, -20, 0)), .03) # fenda dos olhos
    d = smin(d, chain(q, [((.03, -.6, 8.98), .07), ((.2, -.56, 9.08), .07), ((.42, -.38, 9.2), .05)], .03), .03) # sobrancelha brava
    d = smin(d, chain(p, [((0, -.52, 9.0), .06), ((0, -.66, 8.78), .085)]), .04); d = smin(d, ellipsoid(q, (.09, -.6, 8.76), (.075, .08, .06)), .03) # nariz largo
    d = smin(d, box(p, (0, -.28, 8.42), (.34, .3, .2), .16), .08) # queixo
    d = smax(d, -box(p, (0, -.62, 8.56), (.27, .2, .095), .06), .03) # boca aberta
    lips = np.abs(box(p, (0, -.56, 8.56), (.31, .07, .135), .1)) - .038; d = smin(d, smax(lips, y + .4, .03), .025)
    for x, l in ((.05, .06), (.13, .06)): d = np.minimum(d, box(q, (x, -.5, 8.62), (.035, .05, l), .02)); d = np.minimum(d, box(q, (x, -.5, 8.5), (.035, .05, l * .8), .02)) # dentes
    d = np.minimum(d, cone(q, (.21, -.56, 8.63), (.2, -.63, 8.44), .04, .006)) # presa de cima
    d = np.minimum(d, chain(q, curve([((.25, -.54, 8.46), .055), ((.35, -.66, 8.52), .05), ((.37, -.68, 8.72), .008)], 7), .02)) # presa curva de baixo
    for k in range(3): d = smin(d, cone(q, (.3, -.42, 8.5 - k * .08), (.45, -.26, 8.62 - k * .09), .025, .014), .02) # rugas da bochecha
    for k in range(4): # proteção da nuca: abas que se sobrepõem
        z0 = 8.98 - k * .2; lap = smax(np.abs(r - (.58 + k * .1 + (z0 - z) * .5)) - .045, np.abs(z - z0 + .08) - .13, .04); d = np.minimum(d, smax(lap, np.cos(ang) - (.3 - k * .05), .05))
    brim = smax(np.abs(z - 9.2 - (r - .5) * -.3) - .05, r - .76, .04); d = np.minimum(d, smax(brim, .42 - r, .05)) # aba
    d = np.minimum(d, panel(q, (.62, -.32, 9.13), .17, .19, (0, 0, 38), 0, .06, .05)) # orelhas do elmo e plaquinhas penduradas
    for k in range(2): d = np.minimum(d, panel(q, (.63 + k * .02, -.3, 8.78 - k * .29), .11, .15, (0, 0, 42), 0, .05, .045))
    # lua crescente na testa
    x, h = p[:, 0], z - 10.12; moon = smax(np.hypot(x, h) - 1.08, .9 - np.hypot(x, h - .24), .03); t = .085 - .02 * np.clip(h + .4, 0, 1.4); face = np.abs(y + .6 - .1 * np.clip(h + 1, 0, 2) ** 1.5 * .5)
    d = np.minimum(d, smax(moon, face - t - .05 * np.clip(-moon / .12, 0, 1), .03))
    d = np.minimum(d, ellipsoid(p, (0, -.68, 9.3), (.15, .1, .13))) # joia da testa
    for i in range(7): # crista aberta em leque, por trás da lua
        a = (i - 3) * .3; d = smin(d, chain(p, curve([((math.sin(a) * .2, .1, 9.55), .12), ((math.sin(a) * .5, .16, 9.55 + math.cos(a) * .42), .13), ((math.sin(a) * .78, .42, 9.55 + math.cos(a) * .72), .02)], 6), .04), .03)
    for i in range(9): # crina comprida
        x = (i - 4) / 4; s = math.sin(i * 2.1) * .14
        d = smin(d, chain(p, curve([((x * .2, .35, 9.6), .13), ((x * .5, .85, 9.45 + s), .15), ((x * .78, 1.25, 8.7 + s), .13), ((x * .98, 1.35, 7.8 + s), .1), ((x * 1.15, 1.75, 6.9 - s * 2), .012)], 8), .04), .03)
    return d
def eyes(p): q = side(p); return box(q, (.21, -.47, 8.93), (.17, .06, .06), .03, (0, -20, 0))

SH, EL, WR = V(1.42, .05, 7.6), V(1.72, .1, 5.95), V(1.82, 0, 4.5)
def upper(p): # braço musculoso e ombreira de quatro placas
    d = chain(p, [(tuple(SH), .4), ((1.55, .08, 6.9), .34), (tuple(EL), .29)], .1)
    d = smin(d, ellipsoid(p, (1.55, .02, 7.6), (.46, .5, .52)), .06); d = smin(d, ellipsoid(p, (1.58, -.17, 6.72), (.31, .3, .6), (0, -6, 0)), .14); d = smin(d, ellipsoid(p, (1.62, .3, 6.8), (.29, .28, .62), (0, -6, 0)), .14) # ombro, bíceps, tríceps
    for c, tilt, w in (((1.6, .05, 8.28), -64, .62), ((1.98, .05, 8.02), -42, .66), ((2.2, .05, 7.62), -27, .68), ((2.33, .05, 7.18), -18, .68)): d = np.minimum(d, panel(p, c, w, .33, (tilt, 0, 90), .42, .1, .095))
    return d
def fore(p): # antebraço, braçadeira e punho fechado (segura a espada no eixo Y)
    z = p[:, 2]; d = chain(p, [(tuple(EL), .29), ((1.78, .06, 5.4), .36), ((1.82, 0, 4.72), .23)], .08); r = np.hypot(p[:, 0] - 1.79, p[:, 1] - .03); t = (z - 4.8) / 1.0
    guard = smax(np.abs(r - (.34 + .1 * t)) - .05, np.abs(z - 5.32) - .46, .04); d = np.minimum(d, guard)
    for h, k in ((5.78, .47), (4.98, .37), (4.84, .35)): d = np.minimum(d, np.hypot(r - k, z - h) - .065) # aros
    d = np.minimum(d, panel(p, (2.25, .03, 5.45), .3, .5, (-6, 0, 90), .5, .07, .07)); d = np.minimum(d, panel(p, (2.1, 0, 4.45), .3, .24, (4, 0, 90), .3, .06, .06)) # placas de fora
    d = smin(d, box(p, (1.84, 0, 4.47), (.17, .34, .2), .1), .06)
    for i in range(4): # dedos enrolados no cabo
        y = -.27 + i * .18; ring = np.hypot(np.hypot(p[:, 0] - 1.84, p[:, 2] - 4.2) - .185, p[:, 1] - y) - .1; d = smin(d, ring, .02)
    return smin(d, chain(p, [((1.72, -.3, 4.45), .1), ((1.6, -.34, 4.25), .095), ((1.66, -.32, 4.03), .08)], .04), .03)
GRIP = V(1.84, 0, 4.2)

HP, KN = V(.55, 0, 4.75), V(.74, -.1, 2.65)
def thigh(p): # calça larga com dobras
    d = chain(p, [(tuple(HP), .58), ((.7, -.04, 3.75), .62), ((.73, -.06, 3.1), .53), (tuple(KN), .42)], .12); z = p[:, 2]
    a = np.arctan2(p[:, 0] - .7, -p[:, 1]); return d - .045 * np.sin(z * 9 + 2.2 * np.sin(a * 2 + 1)) * np.clip((3.7 - z) * 1.2, 0, 1) - .02 * np.sin(a * 6 + z * 2)
AN = V(.8, 0, .6) # tornozelo: a canela e o pé são peças separadas, para o pé ficar plano no chão
def shin(p): return np.minimum(smax(lower(p), .56 - p[:, 2], .05), ellipsoid(p, tuple(AN), (.27, .27, .22)))
def foot(p): return smax(lower(p), p[:, 2] - .7, .06)
def lower(p):
    z = p[:, 2]; r = np.hypot(p[:, 0] - .79, p[:, 1] - .02); a = np.arctan2(p[:, 0] - .79, -p[:, 1]); d = chain(p, [(tuple(KN), .42), ((.78, .04, 1.8), .46), ((.8, .02, .6), .33)], .08)
    planks = np.abs(np.mod(a, math.pi / 5) - math.pi / 10) * r; tube = smax(r - (.5 + .05 * (z - 1.4)), np.abs(z - 1.5) - .72, .05); d = np.minimum(d, smax(tube, .03 - planks, .02)) # caneleira de ripas
    for h, k in ((2.2, .56), (.86, .5)): d = np.minimum(d, np.hypot(r - k, z - h) - .085) # aros
    d = np.minimum(d, panel(p, (.74, -.52, 2.68), .33, .42, (-4, 0, 0), .5, .09, .09)) # joelheira
    d = smin(d, box(p, (.82, -.2, .34), (.36, .66, .2), .17), .15) # pé
    d = np.minimum(d, box(p, (.82, -.27, .06), (.5, .9, .1), .06)) # sola
    for x, w in ((-.2, .2), (.12, .15), (.34, .13)): d = smin(d, ellipsoid(p, (.82 + x, -.86, .3), (w, .27, .17)), .03) # dedos
    return np.minimum(np.minimum(d, chain(p, curve([((.36, -.1, .2), .06), ((.5, -.42, .53), .065), ((.76, -.78, .48), .06)], 7), .02)), chain(p, curve([((1.28, -.1, .2), .06), ((1.12, -.42, .53), .065), ((.76, -.78, .48), .06)], 7), .02)) # tiras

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
        table = {}
        for p, n, b, c in zip(P, N, bend, crack):
            col = BASE + (DEEP - BASE) * min(1, max(0, -b * 3.2) + max(0, -c * 1.3)); col = col + (EDGE - col) * min(1, max(0, (b - .11) * 4.2)); table[tuple(p)] = col / BASE * (.8 + .24 * max(0, n[2]) + .12 * max(0, -n[1]))
        return table
    return prepare

def mirror(m):
    o = Mesh(); o.P = [p * V(-1, 1, 1) for p in m.P]; o.N = [n * V(-1, 1, 1) for n in m.N]; o.T = [(a, c, b) for a, b, c in m.T]; o.G = list(m.G); return o

PARTS = [ # nome, forma, caixa, passo, triângulos, junta, em que peça está presa
    ("Torso", torso, (-1.95, -1.75, 2.7), (1.95, 1.75, 8.75), .042, 18500, V(0, 0, 4.9), None),
    ("Head", head, (-1.5, -.95, 6.7), (1.5, 1.95, 11.3), .036, 15000, V(0, .05, 8.45), "Torso"),
    ("Upper", upper, (.85, -1, 5.5), (2.75, 1.1, 8.9), .034, 6400, SH, "Torso"),
    ("Fore", fore, (1.2, -.7, 3.75), (2.6, 1.1, 6.5), .036, 4600, EL, "Upper"),
    ("Thigh", thigh, (-.1, -.85, 2.2), (1.45, .7, 5.35), .055, 1600, HP, "Torso"),
    ("Shin", shin, (.2, -1.3, .3), (1.45, .7, 3.4), .042, 3400, KN, "Thigh"),
    ("Foot", foot, (.2, -1.3, -.1), (1.45, .7, .85), .036, 1500, AN, "Shin"),
    ("Wing", wing, (0, .4, 6.8), (6.6, 2.3, 11.6), .055, 1500, V(.45, .75, 7.25), "Torso"),
    ("Sword", sword, (-.6, -7.4, -.6), (.6, 1.3, 1.25), .024, 3200, V(0, 0, 0), None),
]
def make(i): # uma peça por processo
    name, f, lo, hi, step, target, joint, parent = PARTS[i]; reset(); m = sculpt(f, lo, hi, step, target)
    if name == "Sword": refine(m, lambda P: np.where(P[:, 1] > -.95, 9., hamon(P)), .12); m.cut(lambda p, n: hamon(p[None])[0] if p[1] < -.9 else 1, "edge")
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
    e = sculpt(eyes, (-.5, -.65, 8.7), (.5, -.3, 9.15), .025, 260); e.G = ["glow"] * len(e.G); out.append(("Glow", e, PAINT, None, V(0, .05, 8.45), "Head"))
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
