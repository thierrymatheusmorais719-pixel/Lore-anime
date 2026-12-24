"""Bichos do mar no estilo anime: silhueta exagerada, pintura em degradê, sombra nas dobras e desenhos vivos.
Uso: python mar.py pasta_saida Nome [foto.png]     CAM, OLHA, LENTE e BOCA mudam a foto. Frente em -Y, cima em +Z."""
from pintura import *
import bichos
import marinhos
from olhos import aplica, fechado

EYE = {"rim": (12, 12, 22), "pupil": (8, 8, 14), "glint": (255, 255, 255)}
body_only = lambda n: n == "Body" or re.fullmatch(r"S\d+", n)
def both(*fs):
    def f(P):
        for q in fs: P = q(P)
        return P
    return f
def side_zone(f, x=.5): return lambda P: np.maximum(f(P), x - np.abs(P[:, 0]))

# ================================================================ TUBARÕES
def tubarao(): # tubarão-tigre do abismo: azul-petróleo com listras de onda e olho âmbar
    pieces, _ = bichos.tubarao(dorsal=[(-3.6, -1), (3.0, -1), (1.9, 1.1), (2.0, 2.7), (3.0, 4.4), (4.6, 6.2), (4.0, 7.0), (1.3, 5.4), (-1.2, 2.6)], tail=[(-1.4, 0), (.6, 2.3), (3.8, 7.4), (6.2, 9.6), (5.6, 7.6), (4.3, 6.2), (3.6, 4.9), (2.3, 2), (1.6, -.1), (2.6, -3.0), (4.4, -5.9), (2.6, -5.2), (.2, -2.3)])
    pieces = warp(pieces, both(girth([-16, -13, -10, -6, -1, 4, 9, 13, 16], [1.08, 1.2, 1.26, 1.2, 1.12, .98, .84, .86, 1], lambda y: .2), grow((6, -1.5, -4), 7.5, 1.22)))
    top = lambda y: np.interp(y, [-10, 0, 8, 13], [2.6, 3.4, 1.9, 1.1])
    for i, (y, w) in enumerate(((-3.2, .42), (-.6, .4), (1.9, .36), (4.2, .3), (6.3, .26), (8.2, .22), (9.9, .18))): # listras em gancho descendo das costas
        s = ribbon([(y - .5, top(y) + .7), (y + .25, top(y) * .55 + .1), (y - .1, .1), (y - .9, -.55)], w); mark(pieces, side_zone(s, .1), "stripe", ("base",), .45, body_only)
    mark(pieces, side_zone(ribbon([(-13.6, 1.35), (-11.6, 1.95), (-9.2, 1.7), (-7.6, 2.1)], .16), .4), "stripe", ("base",), .4, lambda n: n == "Body")
    base = [(-1, rgb(88, 190, 190)), (-.35, rgb(40, 134, 160)), (.25, rgb(20, 84, 126)), (1, rgb(12, 40, 78))]
    tip = lambda p, g: .9 * max(0, abs(p[0]) - 7) * .16 if g == "base" else 0
    return paint(pieces, {"base": (base, rgb(8, 30, 66)), "white": ([(-1, rgb(252, 246, 226)), (1, rgb(226, 238, 236))], rgb(88, 128, 162)), "stripe": ([(-1, rgb(24, 92, 128)), (1, rgb(8, 24, 58))], rgb(6, 18, 44)), "scar": ([(-1, rgb(150, 222, 216)), (1, rgb(120, 190, 204))], rgb(40, 90, 120)), "gum": ([(-1, rgb(196, 52, 74)), (1, rgb(150, 30, 60))], rgb(64, 8, 30)), "tongue": ([(-1, rgb(232, 120, 128)), (1, rgb(240, 140, 140))], rgb(140, 50, 70))},
        lambda p, n, g: np.clip((p[2] - .3) / 3.2, -1, 1) if abs(p[0]) < 4.2 or g != "base" else .5 - .2 * (abs(p[0]) - 4), {**EYE, "slit": (8, 28, 58), "tooth": (255, 250, 232), "lid": (10, 34, 66), "iris": (255, 178, 40)}, 1.3, 1.), (-23, -33, -1)

def tubarao_branco(): # o maior: aço azulado, barriga de neve com borda em dentes, cicatrizes e olho vermelho
    pieces, _ = bichos.tubarao(dorsal=[(-3.9, -1), (3.4, -1), (2.0, .9), (1.6, 1.8), (2.4, 2.4), (1.8, 3.1), (2.2, 4.6), (3.4, 6.9), (2.6, 7.4), (-.3, 5.2), (-2.4, 1.6)], tail=[(-1.6, 0), (.3, 2.3), (3.2, 7.2), (4.8, 8.8), (4.6, 7.2), (3.9, 5.8), (3.4, 4.6), (2.3, 1.8), (1.7, -.1), (2.4, -2.9), (3.9, -6.6), (2.2, -5.9), (-.1, -2.3)])
    pieces = warp(pieces, both(girth([-16, -13, -10, -6, -1, 4, 9, 13, 16], [1.2, 1.34, 1.42, 1.38, 1.3, 1.1, .92, .95, 1.05], lambda y: .1), grow((6, -1.5, -4), 7.5, 1.3)))
    for i, (y0, z0, a, n) in enumerate(((-4.6, 1.9, .55, 1.9), (-3.9, 1.7, .55, 2.2), (-3.2, 1.6, .6, 1.7), (3.4, 1.0, -.4, 1.4), (4.1, .8, -.4, 1.1), (-11.2, 2.0, .9, 1.0))): # arranhões
        d = V(math.sin(a), math.cos(a)); mark(pieces, side_zone(ribbon([(y0 - d[0] * n / 2, z0 + d[1] * n / 2), (y0 + .12, z0), (y0 + d[0] * n / 2, z0 - d[1] * n / 2)], .1), .6), "scar", ("base",), .2, body_only)
    base = [(-1, rgb(150, 178, 204)), (-.3, rgb(108, 138, 172)), (.3, rgb(66, 92, 130)), (1, rgb(34, 50, 84))]
    return paint(pieces, {"base": (base, rgb(26, 34, 66)), "white": ([(-1, rgb(255, 252, 244)), (1, rgb(236, 243, 250))], rgb(112, 136, 180)), "scar": ([(-1, rgb(226, 236, 246)), (1, rgb(206, 220, 236))], rgb(96, 120, 158)), "gum": ([(-1, rgb(200, 48, 66)), (1, rgb(146, 26, 50))], rgb(60, 8, 26)), "tongue": ([(-1, rgb(232, 120, 128)), (1, rgb(240, 140, 140))], rgb(140, 50, 70))},
        lambda p, n, g: np.clip((p[2] - .3) / 3.6, -1, 1) if abs(p[0]) < 4.8 or g != "base" else .4 - .16 * (abs(p[0]) - 4.6), {**EYE, "slit": (30, 40, 74), "tooth": (255, 251, 238), "lid": (30, 42, 74), "iris": (232, 48, 44)}, 1.4, 1.1), (-24, -35, 0)

def tubarao_martelo(): # violeta com pontas de coral e runas douradas no martelo
    pieces, _ = marinhos.tubarao_martelo()
    def reach(P): k = smooth(np.abs(P[:, 0]), [0, 2, 7], [0, 0, 1]) * smooth(P[:, 1], [-15, -11, -9.6], [1, 1, 0]); return P + np.column_stack([np.sign(P[:, 0]) * k * 1.5, k * -.9, k * .5]) # martelo mais largo, com as pontas para a frente
    pieces = warp(pieces, both(reach, girth([-16, -12, -9, -5, -1, 4, 9, 13, 16], [1, 1.02, 1.16, 1.2, 1.14, .98, .84, .88, 1], lambda y: .2), grow((0, -1, 7), 6.5, 1.15, False), grow((5, -2, -3.4), 6, 1.25)))
    head = lambda n: n == "Body"
    for r in (ribbon([(.5, -15.3), (2.4, -14.8), (4.4, -14.7), (6.6, -14.4)], .2, axes=(0, 1)), ribbon([(.5, -13.6), (1.9, -13.3), (3.6, -13.4), (5.2, -13.6)], .16, axes=(0, 1)), ribbon([(.4, -12.0), (1.5, -12.3), (2.6, -12.8)], .14, axes=(0, 1))):
        mark(pieces, lambda P: np.maximum(r(np.column_stack([np.abs(P[:, 0]), P[:, 1:]])), .35 - P[:, 2]), "mark", ("base",), .22, head)
    for r in (ribbon([(-8, 1.6), (-4, 1.9), (0, 1.3), (5, 1.0), (10, .9)], .2), ribbon([(-2, .5), (2, .3), (6, .35)], .14)): mark(pieces, side_zone(r), "mark", ("base",), .26, body_only)
    base = [(-1, rgb(214, 120, 170)), (-.35, rgb(150, 92, 178)), (.25, rgb(92, 62, 150)), (1, rgb(48, 34, 98))]
    def level(p, n, g):
        if g != "base": return np.clip(p[2] / 3, -1, 1)
        if abs(p[0]) > 3 and p[1] > -9: return .4 - .24 * (abs(p[0]) - 3)
        if p[2] > 5: return .5 - .34 * (p[2] - 5)
        return np.clip((p[2] - .2) / 2.8, -1, 1) - (.12 * max(0, abs(p[0]) - 3) if p[1] < -9 else 0)
    return paint(pieces, {"base": (base, rgb(40, 20, 78)), "white": ([(-1, rgb(255, 240, 226)), (1, rgb(240, 228, 238))], rgb(150, 110, 164)), "mark": ([(-1, rgb(255, 222, 130)), (1, rgb(255, 196, 86))], rgb(196, 110, 60)), "gum": ([(-1, rgb(200, 48, 82)), (1, rgb(150, 26, 60))], rgb(60, 8, 36)), "tongue": ([(-1, rgb(236, 124, 136)), (1, rgb(240, 140, 150))], rgb(140, 50, 76))},
        level, {**EYE, "slit": (44, 24, 80), "tooth": (255, 250, 236), "lid": (54, 34, 100), "iris": (255, 206, 60)}, 1.2, 1.), (-23, -30, 7)

# ================================================================ ORCA (30 studs)
def orca():
    Y = [-14.8, -14.5, -13.6, -11.8, -8.6, -4.4, 0, 4, 7.6, 10.6, 12.8, 14.2]
    def core(p):
        y = p[:, 1]; w = smooth(y, Y, [.7, 1.2, 2.1, 3.1, 4.1, 4.55, 4.2, 3.2, 2.0, 1.05, .6, .42]); top = smooth(y, Y, [.6, 1.1, 2.0, 3.1, 4.1, 4.6, 4.2, 3.3, 2.35, 1.7, 1.3, 1.1]); bot = smooth(y, Y, [-.7, -1.1, -1.8, -2.7, -3.7, -4.3, -3.9, -2.7, -1.4, -.4, .2, .45])
        c, h = (top + bot) / 2, (top - bot) / 2; return smax((np.hypot(p[:, 0] / w, (p[:, 2] - c) / h) - 1) * np.minimum(w, h) * .8, np.abs(y + .4) - 14.5, .7)
    lip = lambda y: np.interp(y, [-15, -13.4, -11.4, -10, -9.3], [-.25, -.45, -.6, -.35, .15])
    DORSAL = [(-3.4, -1), (3.2, -1), (2.2, .8), (2.3, 3.2), (3.3, 5.6), (5.2, 8.2), (4.5, 9.0), (1.6, 7), (-.8, 3.8), (-2.2, 1)]
    TAIL = [(-1.2, -1.3), (1.2, -1.5), (3.4, -.6), (5.6, 1), (7.4, 3.2), (8.2, 5.4), (7.2, 5), (5.2, 3.6), (3.4, 3.4), (1.6, 3.5), (.2, 2.2), (-.8, 2.2)]
    def body(p):
        d = core(p); x = np.abs(p[:, 0]); y, z = p[:, 1], p[:, 2]
        d = smin(d, fin(p, smooth_poly(DORSAL, 3), (0, -.6, 3.7), (0, 1, 0), (0, 0, 1), .5, 1.7, rim=.28), .9)
        d = smin(d, ellipsoid(p, (0, 11.6, 1.0), (.4, 3.4, 1.1)), .5)
        for s in (-1, 1):
            d = smin(d, fin(p, smooth_poly(TAIL, 3), (0, 13.3, .8), (s, 0, .1), (0, 1, 0), .42, 1.4, .02, rim=.28), .7)
            d = smin(d, ellipsoid(p, (s * 2.75, -11.4, 1.0), (.55, 1.4, .4), (0, 0, s * 22)), .45); d = smax(d, -ellipsoid(p, (s * 3.6, -11.3, .38), (.55, .85, .6)), .18)
        d = d + .3 * np.exp(-((z - lip(y)) / .13) ** 2) * np.clip((-9.2 - y) / .8, 0, 1) - .2 * np.exp(-((z - lip(y) + .46) / .34) ** 2) * np.clip((-9.4 - y) / 1.4, 0, 1) # boca e lábio
        return smax(d, -ellipsoid(p, (0, -9.4, 3.9), (.42, .3, .5)), .12)
    m = part(body, (-9, -15.4, -5), (9, 20, 13.6), .125, 8200, .5)
    line = lambda P: P[:, 2] - np.interp(P[:, 1], [-15, -12, -9.4, -7, -4.6, -1, 2.4, 4.4, 6.4, 9], [-.35, -.6, -.3, -1.6, -3.1, -3.3, -2.6, -1.9, -1.8, -2.4]) - .14 * np.sin(P[:, 1] * 1.4)
    cut(m, line, "white"); mirrorx = lambda P: np.column_stack([np.abs(P[:, 0]), P[:, 1:]])
    cut(m, lambda P: np.maximum(ribbon([(-10.4, 1.05), (-8.8, 1.9), (-7, 1.9), (-5.2, 1.2)], .95)(P), 1.4 - np.abs(P[:, 0])), "white", ("base",)) # mancha do olho em gota
    draw(m, side_zone(ribbon([(1.4, -2.4), (3.6, -1.2), (5.8, .4), (8.6, 1.3), (11, 1.0)], .62), .3), "white", ("base",), .4) # chama do flanco
    draw(m, side_zone(ribbon([(3.0, 3.4), (4.4, 2.2), (6.6, 2.0), (8.6, 2.1)], .5), .3), "saddle", ("base",), .4)
    for r in (ribbon([(-4.4, 2.6), (-1.6, 1.9), (1.4, 1.6), (4, .9)], .17), ribbon(swirl((-3.2, .5), 1.2, 1.1, 2.2, -1), .19)): draw(m, side_zone(r), "mark", ("base",), .26)
    thin(m, lambda P: P[:, 2] - lip(P[:, 1]), .05, lambda P: P[:, 1] + 9.5, "mouth", "white"); thin(m, lambda P: P[:, 2] - lip(P[:, 1]), .05, lambda P: P[:, 1] + 9.5, "mouth", "base")
    for s in (-1, 1): big_eye(m, body, (s * 3.2, -11.35, .35), (s, -.3, .04), .46, pupil=.55)
    root = V(3.3, -6.0, -2.3); U, W = V(.8, .3, -.52), V(-.2, 1, .05); PF = [(-1, -1.7), (1.6, -2.2), (4.6, -2.3), (7.2, -1.2), (8.6, .8), (8.2, 2.6), (6.6, 3.2), (4, 3.1), (1.6, 2.6), (-1, 1.9)]
    a = part(lambda p: fin(p, smooth_poly(PF, 3), root, U, W, .5, 1.7, .01, rim=.3), (1.4, -9.6, -8.6), (11.6, 1.6, .2), .11, 900)
    out = chain(m, [-2, .6, 3, 5.2, 7.2, 9, 10.6, 12.2, 13.8], .45, {}, FIN, lambda y: (0, y, float(np.interp(y, [-3, 4, 14], [0, .3, .85]))), whole=2) + [link("FinL", a, {}, FIN, root, "Body"), link("FinR", mirror(a), {}, FIN, root * V(-1, 1, 1), "Body")]
    base = [(-1, rgb(54, 78, 132)), (-.2, rgb(32, 44, 84)), (.5, rgb(18, 22, 50)), (1, rgb(12, 14, 34))]
    return paint(out, {"base": (base, rgb(8, 8, 26)), "white": ([(-1, rgb(255, 250, 240)), (1, rgb(238, 244, 252))], rgb(116, 132, 184)), "saddle": ([(-1, rgb(150, 168, 214)), (1, rgb(112, 130, 184))], rgb(60, 70, 120)), "mark": ([(-1, rgb(120, 226, 255)), (1, rgb(80, 180, 246))], rgb(40, 100, 180))},
        lambda p, n, g: np.clip(p[2] / 4, -1, 1) if abs(p[0]) < 4.6 and p[2] < 5 else (.8 - .25 * (p[2] - 5) if p[2] >= 5 else .5 - .22 * (abs(p[0]) - 4.6)), {**EYE, "lid": (14, 16, 38), "iris": (86, 200, 246), "mouth": (16, 18, 40)}, 1.4, 1.1), (-27, -34, 9)

# ================================================================ GOLFINHO
def golfinho():
    pieces, _ = marinhos.golfinho()
    short = lambda P: np.column_stack([P[:, 0], np.where(P[:, 1] < -4.7, -4.7 + (P[:, 1] + 4.7) * .56, P[:, 1]), P[:, 2]])
    pieces = warp(pieces, both(short, grow((1.12, -3.75, -.02), .62, 1.7), girth([-7.4, -5, -3.6, -1.6, 1, 3.4, 5.4, 7], [1, 1.12, 1.16, 1.14, 1.04, .9, .9, 1], lambda y: .1), grow((0, .8, 3), 2.4, 1.3, False), grow((2.6, -1.2, -1.8), 2.6, 1.25), grow((2, 7.2, .3), 2.6, 1.2)))
    for r in (ribbon([(-3.2, .95), (-1.4, 1.25), (.6, .95), (2.6, .75), (4.6, .5)], .11), ribbon(swirl((-.6, .15), .52, 1.1, 2.2, -1), .085), ribbon([(.4, .0), (1.8, .3), (3.4, .35)], .075)): mark(pieces, side_zone(r, .25), "wave", ("base", "side"), .13, body_only)
    return paint(pieces, {"base": ([(-1, rgb(90, 206, 236)), (0, rgb(40, 142, 220)), (.6, rgb(28, 92, 188)), (1, rgb(24, 60, 146))], rgb(16, 44, 116)), "side": ([(-1, rgb(176, 236, 246)), (.4, rgb(110, 200, 238)), (1, rgb(80, 168, 226))], rgb(50, 104, 176)), "white": ([(-1, rgb(255, 250, 236)), (1, rgb(240, 248, 252))], rgb(140, 170, 214)), "wave": ([(-1, rgb(232, 255, 250)), (1, rgb(176, 246, 255))], rgb(90, 170, 220))},
        lambda p, n, g: np.clip((p[2] - .1) / 1.7, -1, 1) if abs(p[0]) < 1.6 else .5 - .55 * (abs(p[0]) - 1.6), {**EYE, "mark": (24, 74, 160), "mouth": (30, 60, 120), "iris": (60, 120, 220)}, .55, .45, ), (-12.5, -14, 3)

# ================================================================ ARRAIA-MANTA (28 studs de ponta a ponta)
def arraia_manta():
    XS = [0, 2.4, 4.6, 7, 9.6, 12, 14.2]
    fore = lambda x: smooth(x, XS, [-5.6, -5.0, -3.9, -2.2, .1, 2.9, 6.3]); aft = lambda x: smooth(x, XS, [5.6, 5.0, 3.4, 2.7, 3.4, 5.0, 6.7]); lift = lambda x: smooth(x, XS, [0, .05, .3, .95, 2.0, 3.3, 4.9]); fat = lambda x: smooth(x, XS, [1.95, 1.5, .95, .62, .42, .28, .16])
    def body(p):
        x = np.minimum(np.abs(p[:, 0]), 14.2); y = p[:, 1]; a, b = fore(x), aft(x); t = np.clip((y - a) / np.maximum(b - a, .2), 0, 1); h = fat(x) * (np.sin(math.pi * t ** .62) * .95 + .02) + .07
        z = p[:, 2] - lift(x); d = smax(np.where(z > 0, z - h * 1.05, -z - h * .72) * .8, np.maximum(a - y, y - b) * .8, .22); d = np.maximum(d, np.abs(p[:, 0]) - 14.2)
        ax = np.abs(p[:, 0]); d = smax(d, -np.maximum(ellipsoid(p, (0, -5.9, -.15), (2.1, 2.5, .62)), -9), .25) # boca larga
        for s in (-1, 1): d = smin(d, cone(p, (s * 2.5, -4.4, .1), (s * 3.2, -6.8, -.35), .72, .5), .5); d = smin(d, cone(p, (s * 3.2, -6.8, -.35), (s * 2.55, -8.9, -1.3), .5, .2), .3); d = smin(d, ellipsoid(p, (s * 3.05, -4.4, .35), (.62, .8, .56)), .3)
        d = smin(d, fin(p, smooth_poly([(-1.3, -.3), (1.4, -.3), (1.7, 1.1), (2.6, 2.4), (1.2, 2.0)], 3), (0, 4.2, .55), (0, 1, 0), (0, 0, 1), .24, .7, rim=.3), .3)
        for y0 in (-1.9, -1.1, -.3, .5): d = d + .12 * np.exp(-((y - y0 - .12 * ax) / .1) ** 2) * (p[:, 2] < -.2) * np.clip((ax - 1) / .3, 0, 1) * np.clip((2.8 - ax) / .3, 0, 1) # guelras
        return d - .1 * np.exp(-((ax - 1.0 - .1 * (y + 5)) / .5) ** 2) * (p[:, 2] > .3) * np.clip((3 - y) / 3, 0, 1)
    m = part(body, (-14.6, -9.6, -2.8), (14.6, 7.6, 5.8), .14, 8200, .6)
    rimx = lambda P: np.minimum(np.abs(P[:, 0]), 14.2)
    cut(m, lambda P: np.maximum(P[:, 2] - lift(rimx(P)) + .04 + .06 * np.sin(P[:, 0] * 1.7), np.abs(P[:, 0]) - 12.6 + .5 * np.sin(P[:, 1] * 2)), "white")
    cut(m, lambda P: ellipsoid(P, (0, -5.9, -.15), (2.12, 2.52, .64)), "mouth"); flat2 = lambda r: (lambda P: np.maximum(r(np.column_stack([np.abs(P[:, 0]), P[:, 1:]])), lift(rimx(P)) + .1 - P[:, 2]))
    draw(m, flat2(ribbon([(.9, -4.4), (3.0, -3.0), (4.4, -.9), (4.1, 1.7)], .85, axes=(0, 1))), "pale", ("base",), .4) # ombreiras claras
    for r in (ribbon([(4.8, -2.6), (7.4, -.9), (9.8, 1.4), (12.2, 4)], .22, axes=(0, 1)), ribbon([(5.6, .2), (7.4, 1.1), (9.6, 2.7)], .18, axes=(0, 1)), ribbon(swirl((1.7, 1.7), 1.0, 1.1, .2, 1), .18, axes=(0, 1)), ribbon([(.5, -3.6), (.7, -1.6), (.5, .2)], .14, axes=(0, 1))): draw(m, flat2(r), "mark", ("base", "pale"), .28)
    for s in (-1, 1): big_eye(m, body, (s * 3.7, -4.55, .4), (s, -.42, .12), .3, pupil=.55)
    CUTS = [3.7, 5.9, 8.2, 10.6]; parts = slices(m, [-x for x in CUTS[::-1]] + CUTS, .3, 0, 1.4); out = [link("Body", parts[4], {}, FIN)]
    for name, seq, s in (("FinL", parts[5:], 1), ("FinR", parts[3::-1], -1)):
        last = "Body"
        for i, g in enumerate(seq): q = V(CUTS[i]); n = name + str(i + 1); out.append(link(n, g, {}, FIN, (s * CUTS[i], float(fore(q)[0] + aft(q)[0]) / 2, float(lift(q)[0])), last)); last = n
    tail = part(lambda p: cone(p, (0, 4.6, .1), (0, 18.5, 0), .42, .05), (-.8, 3.9, -.7), (.8, 19, .9), .1, 600); last = "Body"
    for i, g in enumerate(slices(tail, [7.4, 10.6, 14], .2)): n = "S" + str(i + 2); out.append(link(n, g, {}, FIN, (0, [4.8, 7.4, 10.6, 14][i], 0), last)); last = n
    base = [(-1, rgb(70, 214, 220)), (-.35, rgb(34, 130, 188)), (.25, rgb(24, 70, 140)), (1, rgb(20, 34, 92))]
    return paint(out, {"base": (base, rgb(12, 20, 66)), "white": ([(-1, rgb(255, 248, 232)), (1, rgb(232, 244, 250))], rgb(120, 146, 196)), "pale": ([(-1, rgb(206, 246, 250)), (1, rgb(170, 220, 244))], rgb(84, 130, 190)), "mark": ([(-1, rgb(150, 255, 236)), (1, rgb(96, 228, 240))], rgb(40, 130, 180)), "mouth": ([(-1, rgb(38, 34, 84)), (1, rgb(24, 22, 60))], rgb(10, 8, 30))},
        lambda p, n, g: .95 - .14 * abs(p[0]) - .06 * max(0, p[1] - 6), {**EYE, "lid": (16, 28, 78), "iris": (120, 240, 230)}, 1.1, 1.), (-17, -28, 17)

# ================================================================ PEIXE-ESPADA (17 studs com o bico)
def peixe_espada():
    Y = [-5.6, -5.2, -4.4, -3, -1, 1.4, 4, 6, 7.2]
    def core(p):
        y = p[:, 1]; w = smooth(y, Y, [.24, .42, .68, .92, .98, .82, .48, .24, .2]); top = smooth(y, Y, [.24, .52, .95, 1.4, 1.5, 1.16, .66, .38, .32]); bot = smooth(y, Y, [-.24, -.42, -.72, -1.08, -1.2, -.9, -.44, -.2, -.14])
        c, h = (top + bot) / 2, (top - bot) / 2; return smax((np.hypot(p[:, 0] / w, (p[:, 2] - c) / h) - 1) * np.minimum(w, h) * .82, np.abs(y - .8) - 6.4, .25)
    blade = lambda p: cone(p * V(.72, 1, 1.25), (0, -4.7, 0), (0, -10.6, 0), .33, .045)
    def body(p):
        d = smin(core(p), blade(p), .3); x = np.abs(p[:, 0]); y, z = p[:, 1], p[:, 2]
        d = smin(d, fin(p, smooth_poly([(-2.0, -.6), (2.6, -.6), (1.4, .4), (.9, 1.5), (1.4, 3.0), (2.7, 4.6), (1.9, 4.8), (-.3, 3.3), (-1.5, 1.2)], 3), (0, -1.6, 1.25), (0, 1, 0), (0, 0, 1), .15, .6, rim=.3), .3)
        d = smin(d, fin(p, smooth_poly([(-.8, .4), (.8, .4), (.8, -.5), (1.7, -1.7), (.5, -1.4)], 3), (0, 2.6, -.75), (0, 1, 0), (0, 0, 1), .11, .4, rim=.3), .2)
        d = smin(d, fin(p, smooth_poly([(-.8, 0), (.2, 1.1), (1.6, 3.2), (3.2, 4.5), (2.5, 2.7), (1.6, 1.1), (1.15, 0), (1.5, -1.1), (2.4, -2.6), (3.0, -4.2), (1.5, -3.1), (.2, -1.1)], 3), (0, 6.8, .1), (0, 1, 0), (0, 0, 1), .15, .55, rim=.3), .25)
        for s in (-1, 1): d = smin(d, ellipsoid(p, (s * .2, 6.3, .1), (.2, .9, .08)), .12); d = smax(d, -ellipsoid(p, (s * .78, -4.25, .22), (.2, .32, .26)), .08)
        d = d + .06 * np.exp(-((y + 2.95 - .3 * (z - .1) ** 2) / .07) ** 2) * (x > .3) * np.clip((.85 - np.abs(z - .1)) / .2, 0, 1) # guelra
        return d + .07 * np.exp(-((z + .22) / .05) ** 2) * np.clip((-3.9 - y) / .2, 0, 1) * np.clip((y + 6.4) / .3, 0, 1)
    m = part(body, (-1.4, -10.9, -4.6), (1.4, 10.6, 6.6), .06, 4200, .3)
    cut(m, lambda P: np.maximum(P[:, 2] + .3 + .1 * np.sin(P[:, 1] * 1.6), P[:, 1] - 5.4), "white"); cut(m, lambda P: np.maximum(P[:, 1] + 5.5, -99), "bill"); cut(m, lambda P: 6.7 - .4 * np.cos(P[:, 2] * 1.2) - P[:, 1], "gold", ("base", "white"))
    cut(m, lambda P: np.maximum(np.maximum(2.6 - P[:, 2] + .5 * (P[:, 1] + 1), -3.3 - P[:, 1]), P[:, 1] - 5), "gold", ("base",))
    for r in (ribbon([(-3.9, .75), (-1.6, .7), (1.2, .35), (4.4, .3), (6, .15)], .11), ribbon(swirl((-1.7, .0), .42, 1.1, 2.2, -1), .07)): draw(m, side_zone(r, .15), "mark", ("base",), .14)
    for s in (-1, 1): big_eye(m, body, (s * .74, -4.25, .24), (s, -.22, .05), .24, pupil=.55)
    root = V(.66, -2.5, -.55); U, W = V(.62, .5, -.6), V(0, 1, .1); a = part(lambda p: fin(p, smooth_poly([(-.3, -.5), (1.4, -.5), (3.1, .4), (4.1, 1.5), (3.0, 1.2), (1.4, .7), (-.3, .6)], 3), root, U, W, .12, .5, rim=.3), (.1, -3.6, -4), (4.4, 2.6, .2), .05, 320); a.fine = .2; cut(a, lambda P: 2.1 - np.linalg.norm(P - root, axis=1), "gold")
    out = chain(m, [-1.2, .4, 1.9, 3.3, 4.6, 5.8, 6.9], .2, {}, FIN, lambda y: (0, y, .1), whole=.9) + [link("FinL", a, {}, FIN, root, "Body"), link("FinR", mirror(a), {}, FIN, root * V(-1, 1, 1), "Body")]
    return paint(out, {"base": ([(-1, rgb(72, 176, 232)), (-.1, rgb(36, 104, 196)), (.5, rgb(24, 65, 142)), (1, rgb(16, 36, 96))], rgb(10, 24, 74)), "white": ([(-1, rgb(255, 250, 238)), (1, rgb(226, 242, 252))], rgb(116, 150, 206)), "bill": ([(-1, rgb(214, 246, 255)), (1, rgb(150, 214, 240))], rgb(70, 120, 180)), "gold": ([(-1, rgb(255, 224, 120)), (.4, rgb(250, 176, 56)), (1, rgb(228, 128, 40))], rgb(150, 70, 30)), "mark": ([(-1, rgb(170, 248, 255)), (1, rgb(110, 226, 250))], rgb(50, 130, 200))},
        lambda p, n, g: np.clip((p[2] - .15) / 1.3, -1, 1) if g != "gold" else np.clip(1 - .3 * abs(p[2]), -1, 1), {**EYE, "lid": (14, 34, 92), "iris": (255, 204, 70)}, .6, .5), (-13, -14, 3)

# ================================================================ ÁGUA-VIVA (sino de 5 studs; em pé)
def agua_viva():
    def dome(p, g=0): return ellipsoid(p, (0, 0, .3), (2.6 + g, 2.6 + g, 2.1 + g))
    def bell(p):
        a = np.arctan2(p[:, 1], p[:, 0]); d = dome(p); d = d - .07 * np.cos(a * 12) * np.clip((1.6 - p[:, 2]) / 1.6, 0, 1); r = np.hypot(p[:, 0], p[:, 1])
        d = smin(d, np.hypot(r - 2.55, p[:, 2] + .15) - .24 - .07 * np.cos(a * 12), .35); d = smax(d, -smin(dome(p, -.42), p[:, 2] * 1. + .35, .2), .15); return smax(d, -(p[:, 2] + .5 + .13 * np.cos(a * 12)), .12)
    m = part(bell, (-3.1, -3.1, -.9), (3.1, 3.1, 2.7), .075, 2600, .3)
    cut(m, lambda P: dome(P, -.2), "inner"); a_ = lambda P: np.arctan2(P[:, 1], P[:, 0])
    draw(m, lambda P: np.maximum(np.abs(np.hypot(P[:, 0], P[:, 1]) - 1.05 - .42 * np.cos(a_(P) * 4)) - .12, 1 - P[:, 2]), "glow", ("base",), .2) # flor de quatro pétalas no topo
    draw(m, lambda P: np.maximum(np.abs(P[:, 2] - .35 - .16 * np.cos(a_(P) * 12)) - .07, 1 - np.hypot(P[:, 0], P[:, 1])), "glow", ("base",), .2)
    out = [link("Body", m, {}, FIN)]
    for k in range(8): # tentáculos em gomos, finos e compridos
        b = math.radians(22.5 + 45 * k); o = V(math.sin(b), -math.cos(b), 0); last = "Body"; r = 2.3; z = -.25
        whole = part(lambda p: cone(p, (0, 0, .1), (0, 0, -6.6), .17, .04), (-.35, -.35, -6.9), (.35, .35, .5), .06, 420); whole.G = ["tent"] * len(whole.G); H = [0, 1.5, 3.1, 4.8]
        for i, g in enumerate(slices(whole, [-4.8, -3.1, -1.5], .12, 2)[::-1]):
            n = "T%d_%d" % (k + 1, i + 1); g = move(g, (0, 0, -H[i])); out.append((n, g, {}, FIN, V(*(o * r)) + V(0, 0, z - H[i]), last)); last = n
    for k in range(4): # braços de babado no meio
        b = math.radians(45 + 90 * k); last = "Body"; z = -.1
        for i in range(3):
            w = .5 - .1 * i
            def frill(p): t = p[:, 2] * 5; q = np.column_stack([p[:, 0] * math.cos(b) + p[:, 1] * math.sin(b), -p[:, 0] * math.sin(b) + p[:, 1] * math.cos(b), p[:, 2]]); return smax(np.abs(q[:, 1] - .16 * np.sin(t) * np.clip(np.abs(q[:, 0]) / .3, 0, 1)) - .07, smax(np.abs(q[:, 0]) - w - .08 * np.cos(t), np.maximum(p[:, 2] - .1, -1.6 - p[:, 2]), .08), .06) * .7
            g = part(frill, (-.8, -.8, -1.8), (.8, .8, .3), .055, 200); g.G = ["frill"] * len(g.G); n = "T%d_%d" % (k + 9, i + 1); o = V(math.sin(b), -math.cos(b), 0) * .5; out.append((n, g, {}, FIN, o + V(0, 0, z), last)); last = n; z -= 1.5
    return paint(out, {"base": ([(-1, rgb(70, 160, 246)), (0, rgb(105, 220, 255)), (1, rgb(214, 170, 255))], rgb(70, 60, 190)), "inner": ([(-1, rgb(150, 100, 240)), (1, rgb(190, 130, 255))], rgb(80, 50, 180)), "glow": ([(-1, rgb(255, 240, 255)), (1, rgb(250, 226, 255))], rgb(200, 170, 255)), "tent": ([(-1, rgb(224, 150, 255)), (1, rgb(120, 226, 255))], rgb(120, 90, 220)), "frill": ([(-1, rgb(255, 176, 236)), (1, rgb(236, 206, 255))], rgb(170, 100, 220))},
        lambda p, n, g: np.clip((p[2] - .8) / 1.5, -1, 1) if g in ("base", "inner", "glow") else np.clip(1 + p[2] / 3.2, -1, 1), {}, .7, .6), (-10, -13, 4)

# ================================================================ RECEITAS DE PINTURA para corpos que já eram bons
def repinta(module, name, skins, plain, level, reach, stroke, fix=None, **k):
    pieces, cam, *rest = module.ALL[name](); own = {g for q in pieces for g in q[2]}; old = {g: c for q in pieces for g, c in q[2].items()}
    solo = [(*q, V(0, 0, 0), None) for q in pieces if len(q) == 4]; pieces = [q for q in pieces if len(q) > 4] # solo = gomo repetido no jogo (braço do polvo)
    if fix: pieces = warp(pieces, fix)
    done = paint(pieces, skins, level, {**old, **plain}, reach, stroke, **k)
    if solo: done += [q[:4] for q in paint(solo, skins, level, {**old, **plain}, .3, stroke, loose=[q[0] for q in solo])]
    return (done, cam, *rest)
def tartaruga():
    return repinta(bichos, "Tartaruga", {"plate": ([(-1, rgb(36, 122, 108)), (.2, rgb(48, 166, 130)), (1, rgb(150, 224, 132))], rgb(14, 58, 72)), "ray": ([(-1, rgb(150, 220, 120)), (1, rgb(238, 246, 150))], rgb(60, 130, 90)), "line": ([(-1, rgb(16, 66, 80)), (1, rgb(28, 96, 96))], rgb(10, 40, 60)), "base": ([(-1, rgb(250, 226, 150)), (0, rgb(150, 210, 140)), (1, rgb(70, 170, 140))], rgb(24, 96, 100)), "brown": ([(-1, rgb(44, 138, 132)), (1, rgb(24, 98, 112))], rgb(12, 54, 76)), "belly": ([(-1, rgb(255, 240, 190)), (1, rgb(248, 224, 160))], rgb(190, 140, 90))},
        {"lid": (22, 84, 92), "iris": (255, 180, 60), "seam": (206, 170, 104), "mouth": (20, 70, 80)}, lambda p, n, g: np.clip((p[2] - .9) / 1.4, -1, 1) if g in ("plate", "ray", "line") else np.clip(p[2] / 1.2, -1, 1), .6, .6, both(grow((0, -6.2, .4), 1.7, 1.35, False), grow((.76, -6.45, .64), .7, 1.35)))
def polvo():
    return repinta(bichos, "Polvo", {"arm": ([(-1, rgb(112, 26, 88)), (1, rgb(190, 48, 86))], rgb(70, 12, 64)), "base": ([(-1, rgb(126, 34, 92)), (0, rgb(214, 60, 88)), (.6, rgb(250, 116, 72)), (1, rgb(255, 176, 92))], rgb(82, 16, 74)), "dark": ([(-1, rgb(110, 24, 84)), (1, rgb(196, 48, 84))], rgb(70, 12, 64)), "pale": ([(-1, rgb(255, 160, 120)), (1, rgb(255, 224, 150))], rgb(190, 70, 90)), "under": ([(-1, rgb(255, 196, 170)), (1, rgb(255, 214, 180))], rgb(200, 96, 120)), "sucker": ([(-1, rgb(255, 232, 206)), (1, rgb(255, 240, 220))], rgb(220, 130, 140)), "cup": ([(-1, rgb(226, 120, 132)), (1, rgb(226, 120, 132))], rgb(140, 50, 90))},
        {"lid": (150, 34, 84), "iris": (255, 210, 60), "rim": (50, 10, 40)}, lambda p, n, g: np.clip((p[2] - 5) / 5.5, -1, 1) if p[2] > 1.4 else -.75 + .4 * max(0, n[2]), 1., .9)
def cavalo_marinho():
    return repinta(marinhos, "CavaloMarinho", {"base": ([(-1, rgb(58, 214, 196)), (0, rgb(34, 168, 190)), (.6, rgb(52, 108, 206)), (1, rgb(112, 74, 210))], rgb(26, 50, 130)), "belly": ([(-1, rgb(255, 170, 86)), (1, rgb(255, 222, 120))], rgb(210, 100, 60)), "fin": ([(-1, rgb(110, 236, 220)), (1, rgb(150, 180, 255))], rgb(60, 110, 200)), "tip": ([(-1, rgb(232, 255, 240)), (1, rgb(255, 226, 250))], rgb(130, 190, 230))},
        {"lid": (54, 40, 140), "seam": (222, 122, 54)}, lambda p, n, g: np.clip((p[2] - .4) / 2.6, -1, 1), .3, .3, both(grow((.44, -.3, 3.04), .4, 1.5), grow((0, -.3, 3.0), 1.3, 1.18, False)))
def palhaco():
    return repinta(bichos, "Palhaco", {"base": ([(-1, rgb(255, 196, 70)), (0, rgb(255, 128, 28)), (1, rgb(226, 62, 24))], rgb(150, 24, 30)), "band": ([(-1, rgb(255, 250, 240)), (1, rgb(222, 240, 255))], rgb(140, 160, 214)), "pale": ([(-1, rgb(255, 222, 130)), (1, rgb(255, 210, 110))], rgb(220, 120, 50))}, {"black": (32, 20, 48), "ring": (255, 170, 50)},
        lambda p, n, g: np.clip(p[2] / 1.0, -1, 1), .3, .3, both(grow((.5, -1.32, .2), .45, 1.45), girth([-2.2, -1, .4, 1.6, 2.8], [1.06, 1.1, 1.04, .96, 1.08])))
def cirurgiao():
    return repinta(bichos, "Cirurgiao", {"base": ([(-1, rgb(80, 190, 255)), (0, rgb(34, 104, 246)), (1, rgb(46, 46, 196))], rgb(20, 24, 120)), "black": ([(-1, rgb(28, 24, 84)), (1, rgb(14, 12, 50))], rgb(8, 8, 34)), "yellow": ([(-1, rgb(255, 176, 40)), (.4, rgb(255, 222, 60)), (1, rgb(255, 238, 130))], rgb(214, 110, 30)), "glow": ([(-1, rgb(130, 220, 255)), (1, rgb(150, 190, 255))], rgb(60, 90, 210))}, {"iris": (255, 180, 60)},
        lambda p, n, g: np.clip(p[2] / 1.2, -1, 1), .3, .3, both(grow((.4, -1.12, .34), .42, 1.45), girth([-2.2, -1, .4, 1.6, 2.8], [1, 1.04, 1.06, .96, 1.1])))

ALL = {"Tubarao": tubarao, "TubaraoBranco": tubarao_branco, "TubaraoMartelo": tubarao_martelo, "Orca": orca, "Golfinho": golfinho, "ArraiaManta": arraia_manta, "PeixeEspada": peixe_espada, "AguaViva": agua_viva,
    "Tartaruga": tartaruga, "Polvo": polvo, "CavaloMarinho": cavalo_marinho, "Palhaco": palhaco, "Cirurgiao": cirurgiao}
if __name__ == "__main__":
    reset(); name = sys.argv[2]; pieces, cam, *arms = ALL[name](); arms = arms[0] if arms else {}; pieces = aplica(name, pieces)
    export(name, pieces, sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 3:
        env = lambda key, base: tuple(float(v) for v in os.environ[key].split(",")) if key in os.environ else base; items = []; wide = env("BOCA", (16,))[0]
        for n, m, c, sh, M in fechado([q for q in pieces if q[0] not in arms], env("PISCA", (0,))[0]):
            if n == "Jaw" or n[:4] == "Gola": M[:3, :3] = rot(wide * (1 - int(n[4:] or 0) / (1 + sum(q[0][:4] == "Gola" for q in pieces))), 0, 0)
            items.append((m, c, sh, M))
        for n, m, c, sh, *_ in pieces: items += [(m, c, sh, M) for M in arms.get(n, [])]
        photo(items, sys.argv[3], env("CAM", cam), env("OLHA", (0, 1, 3.4 if name == "Polvo" else -2 if name == "AguaViva" else 0)), env("LENTE", (50,))[0])
