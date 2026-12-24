"""Baleia-jubarte no estilo anime: silhueta exagerada, garganta de pregas fundas, pintura em degradê e ondas claras nos flancos.
Uso: python baleia.py pasta_saida [foto.png]     Mesmas juntas da versão antiga (sela, montaria e nado continuam servindo)."""
from pintura import *

YS = [-28, -27.4, -26, -21, -13, -5, 3, 10, 17, 22, 25]
def frame(y):
    w = smooth(y, YS, [.9, 2.0, 3.3, 5.0, 5.95, 5.75, 4.7, 3.1, 1.75, 1.05, .85]); top = smooth(y, [-28, -25, -18, -6, 4, 14, 24], [.5, 1.5, 3.1, 4.35, 3.9, 2.8, 1.5]); bot = smooth(y, [-28, -26, -20, -13, -5, 4, 13, 24], [-1.4, -3.5, -6.3, -7.3, -5.9, -3.1, -.7, .2]); return w, top, bot
def build():
    def body0(p):
        w, top, bot = frame(p[:, 1]); c, h = (top + bot) / 2, (top - bot) / 2
        return smax((np.hypot(p[:, 0] / w, (p[:, 2] - c) / h) - 1) * np.minimum(w, h) * .8, np.abs(p[:, 1] + 1.4) - 26.4, 1.1)
    lip = lambda P: np.interp(P[:, 1], [-28, -24, -19, -15.4, -13.2, -11.6], [.35, .75, 1.5, 1.15, -.7, -1.9])
    low = lambda P: -2.0 + .06 * (P[:, 1] + 12) # até onde sobem
    def body(p):
        d = body0(p); x = np.abs(p[:, 0]); y, z = p[:, 1], p[:, 2]
        d = smin(d, fin(p, smooth_poly([(-3.4, -.7), (2, -.7), (2.1, .5), (3.2, 2.35), (2.5, 2.75), (.6, 2.0), (-1.4, .7)], 3), (0, 7.2, 3.3), (0, 1, 0), (0, 0, 1), .5, 1.2, rim=.3), 1.0) # barbatana em gancho
        k = np.clip((z - lip(p) + .1) / -.6, 0, 1) * np.clip((low(p) + 2.2 - z) / 1.2, 0, 1) * np.clip((-1 - y + 3) / 5, 0, 1) * np.clip((y + 27.4) / 2, 0, 1)
        w, top, bot = frame(y); turn = np.arctan2(p[:, 0] / w, -(z - (top + bot) / 2) / ((top - bot) / 2)) # volta em torno do corpo: 0 = barriga
        d = d - .17 * k * (np.abs(np.cos(11.5 * turn)) ** .7 - .66) # pregas redondas com fundo estreito
        d = d + .4 * np.exp(-((z - lip(p)) / .2) ** 2) * np.clip((-11.8 - y) / 1.4, 0, 1) - .34 * np.exp(-((z - lip(p) + .62) / .42) ** 2) * np.clip((-12 - y) / 2, 0, 1) - .16 * np.exp(-((z - lip(p) - .5) / .36) ** 2) * np.clip((-12 - y) / 2, 0, 1) # boca com lábios grossos
        for s in (-1, 1):
            d = smin(d, ellipsoid(p, (s * 5.35, -12.9, .55), (.85, 2.3, .6), (0, 0, s * 4)), .6) # sobrancelha pesada
            d = smin(d, ellipsoid(p, (s * 5.3, -12.7, -.75), (.75, 1.6, .7)), .55); d = smax(d, -ellipsoid(p, (s * 6.45, -13, -.2), (.62, .98, .66)), .22)
            d = smin(d, cone(p, (s * .5, -15.4, 3.4), (s * .72, -13.2, 3.95), .34, .5), .5); d = smax(d, -ellipsoid(p, (s * .4, -14.0, 4.4), (.15, .8, .4), (0, 0, -s * 12)), .12) # respiro
        d = d - .3 * np.exp(-(x / .36) ** 2) * (z > 1) * np.clip((-15.6 - y) / 2, 0, 1)
        for q, r in ((10.6, .42), (12.4, .36), (14.1, .3), (15.6, .24), (17, .2)): d = smin(d, ellipsoid(p, (0, q, np.interp(q, [4, 14, 24], [3.9, 2.8, 1.5]) + .02), (.4, .7, r + .1)), .5) # nós das costas
        tail = [(-1.6, -1.5), (1.6, -1.7), (5, -.6), (8.6, 1.4), (11.6, 4.2), (13.4, 7.6), (12.6, 7.4), (11.2, 6), (10, 6.1), (8.8, 5.1), (7.5, 5.7), (6.1, 5), (4.7, 5.6), (3.3, 5), (2, 5.5), (.9, 4.3), (.15, 2.7), (-1, 2.8)]
        for s in (-1, 1): d = smin(d, fin(p, smooth_poly(tail, 3), (0, 22.9, .85), (s, 0, .06), (0, 1, 0), .56, 1.9, .011, rim=.26), .9)
        return d
    m = part(body, (-14.6, -28.8, -8.4), (14.6, 31.4, 7.4), .17, 11500, .8)
    line = lambda P: np.where(P[:, 1] < -13, P[:, 2] - lip(P), P[:, 2] + 1.9 + .55 * np.sin(P[:, 1] * .8 + .6) + .2 * np.sin(P[:, 1] * 2.3) - .085 * (P[:, 1] + 13) * (P[:, 1] < 6) - 1.6 * (P[:, 1] >= 6))
    cut(m, lambda P: line(P) + 9 * np.clip((P[:, 1] - 17) / 3, 0, 1), "belly")
    cut(m, lambda P: np.where(P[:, 1] > 21, np.maximum(P[:, 2] - .8 - .011 * P[:, 0] ** 2 - .06 * np.abs(P[:, 0]), np.maximum(1.4 + .5 * np.sin(P[:, 1] * 2) - np.abs(P[:, 0]), P[:, 1] - 26.6 - .3 * np.abs(P[:, 0]) + .6 * np.sin(P[:, 0] * 1.4))), 9), "belly", ("base",))
    # ondas claras: correm do ombro até a cauda e enrolam em dois caracóis
    marks = [ribbon([(-8.6, 1.2), (-4, 2.3), (1, 1.9), (6, .9), (11, 1.25), (16, 1.3), (20, .9)], .3), ribbon([(-6, -.1), (-1.5, .8), (3.5, .35), (8, -.05), (12.6, .4)], .22),
        ribbon(swirl((-8.4, -.05), 2.0, 1.1, 2.2, -1), .36), ribbon(swirl((13.6, .1), 1.15, 1.05, 1.2, 1), .24), ribbon([(-17.6, 2.35), (-14.6, 2.9), (-11, 2.7), (-7.6, 3.2)], .2)]
    zone = lambda P: .9 - np.abs(P[:, 0]) + .25 * np.clip(P[:, 1] - 8, 0, 9) * 0
    for f in marks: draw(m, lambda P: np.maximum(f(P), zone(P)), "mark", ("base",), .3)
    rng = np.random.default_rng(4)
    for x0, n in ((0, 7), (1.15, 8), (2.35, 8), (3.5, 6)): # calombos em fileiras na cabeça, maiores no focinho
        for s in ((-1, 1) if x0 else (1,)):
            for y in np.linspace(-26.6, -16.8, n):
                t = (y + 28) / 12; q = snap(body, V(s * x0 * (.5 + .62 * t) + rng.uniform(-.1, .1), y + rng.uniform(-.35, .35), 3.6)); r = rng.uniform(.3, .46) * (1.15 - .3 * t)
                if q[2] > lip(q[None])[0] + .6: ring(m, q, grad(body, q), [(-.2, r * 1.7, "bump"), (r * .12, r * 1.3, "bump"), (r * .46, r * .9, "bump"), (r * .7, r * .45, "tip"), (r * .76, .001, "tip")], 14)
    for i in range(26): # queixo com cracas em cachos
        s = 1 if i % 2 else -1; y = rng.uniform(-27.4, -17) if i > 14 else rng.uniform(-27.6, -25); q = V(s * 5.4, y, 0); q[2] = lip(q[None])[0] - rng.uniform(.8, 2.1); q = snap(body, q); n = grad(body, q); r = rng.uniform(.22, .42)
        if i % 5 < 3: ring(m, q, n, [(-.14, r * 1.4, "shell"), (r * .45, r * 1.15, "shell"), (r * .95, r * .8, "shell"), (r, r * .5, "hole"), (r * .35, r * .3, "hole"), (r * .35, .001, "hole")], 10)
        else: ring(m, q, n, [(-.14, r * 1.4, "bumpw"), (r * .3, r, "bumpw"), (r * .6, .001, "bumpw")], 10)
    for s in (-1, 1): big_eye(m, body, (s * 6.0, -13, -.2), (s, -.2, .06), .6, pupil=.56)
    def flip(p):
        edge = [(-.8, -1.9), (1.4, -2.3), (2.6, -2.0), (3.9, -2.7), (5.2, -2.1), (6.6, -2.55), (7.9, -1.85), (9.4, -2.25), (10.8, -1.55), (12.3, -1.65), (13.6, -.75), (15.2, -.4), (16.5, 1), (18, 2.4), (18.8, 4.6), (17.6, 4.3), (15.2, 3.5), (12.6, 3.5), (10, 2.95), (6, 3), (-.8, 2.2)]
        d = fin(p, smooth_poly(edge, 2), (0, 0, 0), (1, 0, 0), (0, 1, 0), .62, 1.7, -.007, rim=.28)
        return d - .07 * np.cos(p[:, 1] * 3.1 + p[:, 0] * .25) * np.clip((p[:, 0] - 4) / 6, 0, 1) * np.clip((16.5 - p[:, 0]) / 3, 0, 1) # raios sob a pele
    fl = part(flip, (-1.6, -3.4, -4.2), (19.6, 5.6, 1.4), .15, 3000, .5); under = lambda P: P[:, 2] + .1 + .007 * P[:, 0] ** 2; front = lambda P: P[:, 1] + 1.55 - .0125 * np.maximum(P[:, 0] - 5, 0) ** 2 + .24 * np.sin(P[:, 0] * 1.9) + .1 * np.sin(P[:, 0] * 4.3)
    cut(fl, lambda P: np.minimum(under(P), front(P)), "belly")
    for f in (ribbon([(2, .4), (5.5, .9), (9.5, .5), (13.5, 1.5), (16.6, 2.9)], .2, axes=(0, 1)), ribbon(swirl((3.4, 1.5), .75, 1.05, .4, 1), .13, axes=(0, 1)), ribbon([(6, 2.1), (9, 2), (12, 2.5)], .13, axes=(0, 1))): draw(fl, lambda P: np.maximum(f(P), -under(P)), "mark", ("base",), .4)
    for x in (3.9, 6.6, 9.4, 12.3):
        y = min((y for y in np.arange(-3.4, 1, .05) if flip(V(x, y, -.007 * x * x)[None])[0] < 0), default=0); ring(fl, (x, y, -.007 * x * x), (0, -1, .1), [(-.14, .36, "shell"), (.2, .25, "shell"), (.21, .13, "hole"), (.06, .001, "hole")], 9)
    c = {k: WHITE for k in ("base", "belly", "mark", "bump", "tip", "bumpw")} | {"shell": (236, 222, 188), "hole": (92, 78, 86), "lid": (14, 34, 82), "rim": (10, 12, 24), "iris": (94, 190, 214), "pupil": (12, 10, 20), "glint": (255, 255, 255)}
    at = (4.6, -9.6, -2.6)
    BACK = [(-1, rgb(96, 196, 214)), (-.45, rgb(48, 142, 204)), (.1, rgb(26, 86, 172)), (.6, rgb(17, 52, 126)), (1, rgb(12, 32, 90))]
    LY = np.linspace(-28, 25, 300); _, LT, LB = frame(LY)
    def shader(f, wing=False):
        relief = Relief(f, .55, .34)
        def shade(p, n, g):
            if g not in c or c[g] is not WHITE: return 1 if g != "shell" else .82 + .2 * max(0, n[2])
            ao, edge = relief.at(p); stroke = brush(p, 1.5); sun = max(0, n[2])
            if wing: t = np.clip(1 - 1.5 * abs(p[1]) / 3 + .2 * n[2], -1, 1) * .5 + .35 - .05 * p[0]
            else:
                top, bot = np.interp(p[1], LY, LT), np.interp(p[1], LY, LB); t = (p[2] - (top + bot) / 2) / ((top - bot) / 2); t = np.clip(t, -1, 1)
                if p[1] > 20: k = min(1, (p[1] - 20) / 5); t = t * (1 - k) + k * (.75 - .1 * abs(p[0]))
            if g in ("base", "bump", "tip"):
                col = ramp(t + .13 * stroke, BACK)
                if g == "bump": col = col * .92 + rgb(20, 60, 120) * .16
                if g == "tip": col = col * .78 + rgb(108, 184, 226) * .24
                col = col * (.62 + .4 * min(1, ao)) + rgb(70, 130, 170) * max(0, edge) * .55 + rgb(24, 46, 62) * sun * .45
            elif g == "mark": col = ramp(t, [(-1, rgb(206, 250, 244)), (.2, rgb(136, 232, 244)), (1, rgb(92, 196, 236))]) * (.86 + .14 * min(1, ao))
            else: # barriga: creme quente em cima, sombra azulada nas pregas
                deep = np.clip((1 - ao) * 1.15 - .1, 0, 1); col = rgb(250, 243, 226) * (.93 + .05 * stroke) * (1 - deep) + rgb(104, 128, 176) * deep; col = col * (.84 + .16 * max(0, min(1, n[2] + .9))) + rgb(10, 10, 6) * max(0, edge)
            return col / 255
        shade.relief = relief; return shade
    whole = shader(body); arm = shader(flip, True)
    CUTS = [-11.5, -7.5, -3.5, .5, 4.2, 7.8, 11.2, 14.4, 17.4, 20.2, 22.6, 24.8]; out = chain(m, CUTS, .75, c, whole, lambda y: (0, y, float(np.interp(y, [-12, 0, 14, 24], [-.9, 0, .9, .85]))), whole=3.2)
    for side, k in (("L", 1), ("R", -1)): # nadadeira em cinco gomos
        cuts = [3.2, 6.2, 9.2, 12.2]; last = "Body"; paint = arm if k > 0 else (lambda p, n, g: arm(p * V(-1, 1, 1), n * V(-1, 1, 1), g))
        g0 = Mesh(); g0.merge(fl)
        for i, g in enumerate(slices(g0, cuts, .5, 0, 1)):
            x = ([0] + cuts)[i]; g = g if k > 0 else mirror(g); g = move(g, (k * x, 0, 0)); n = "Fin%s%d" % (side, i + 1)
            out.append((n, g, c, (lambda x: lambda p, q, h: paint(p + V(k * x, 0, 0), q, h))(x), V(k * (at[0] + x), at[1], at[2]), last)); last = n
    for n, g, _, _, j, *_ in out:
        fin_ = n.startswith("Fin"); (arm if fin_ else whole).relief.prime(g, V(*j) - V(*at) * (V(-1, 1, 1) if n[:4] == "FinR" else 1) if fin_ else j, n[:4] == "FinR")
    return out

if __name__ == "__main__":
    from olhos import aplica, fechado
    reset(); pieces = aplica("Baleia", build()); export("Baleia", pieces, sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2:
        env = lambda key, base: tuple(float(v) for v in os.environ[key].split(",")) if key in os.environ else base; items = []; place = {}
        for n, m, c, sh, M in fechado(pieces, env("PISCA", (0,))[0]): items.append((m, c, sh, M))
        import time; photo(items, sys.argv[2], env("CAM", (-46, -58, 14)), env("OLHA", (0, -1, -1)), env("LENTE", (50,))[0], (1200, 760))
