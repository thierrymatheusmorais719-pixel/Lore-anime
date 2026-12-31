"""Ícones coloridos dos golpes, em estilo de desenho: cor chapada, contorno de tinta e brilho. Quem lê é o módulo HudArte (HudArt/Cores1..N).
Os retratos dos gigantes saem de fotos dos modelos DESTE jogo (tools/hud/retratos), achatadas e contornadas; o resto é desenhado aqui.
Uso: python tools/hud/icones_cor.py [folha.png]"""
import base64, math, pathlib, sys
import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage as nd
from scipy.cluster.vq import kmeans2
ROOT = pathlib.Path(__file__).resolve().parents[2]; sys.path[:0] = [str(ROOT / "tools/hud"), str(ROOT / "tools/barras")]
import desenhar as D
from icones import Pen, R
SIDE, COLORS = 80, 64
rad = math.radians; P = lambda a, r, x=0, y=0: (x + r * math.cos(rad(a)), y + r * math.sin(rad(a)))
Y, X = np.mgrid[0:R, 0:R]; X = (X + .5) / R * 2 - 1; Y = 1 - (Y + .5) / R * 2; RR = np.hypot(X, Y); AA = np.arctan2(Y, X)
C = lambda *c: np.array(c, float); INK = C(12, 8, 18); WHITE = C(255, 255, 255)
RED, ORANGE, YEL, GOLD = C(224, 40, 34), C(250, 120, 26), C(255, 224, 90), C(255, 190, 70)
BLUE, SKY, CYAN, NAVY = C(52, 96, 240), C(90, 190, 255), C(120, 236, 255), C(16, 26, 78)
PUR, VIO, LILAC, NIGHT = C(140, 60, 236), C(92, 32, 176), C(206, 160, 255), C(30, 14, 58)
GREEN, TEAL, WINE, STEEL, SKIN, BROWN = C(60, 190, 90), C(30, 170, 170), C(96, 8, 24), C(214, 224, 240), C(244, 190, 146), C(120, 78, 50)

def mask(draw):
    p = Pen(); draw(p); return np.asarray(p.im, float)
class Art:
    def __init__(s, inner, outer, rays=0, seed=0): # fundo redondo: claro no meio, escuro na beira, com riscos de ação
        k = np.clip(RR * 1.02, 0, 1)[..., None] ** 1.3; s.im = inner * (1 - k) + outer * k
        if rays:
            g = np.random.default_rng(seed); a = (AA / (2 * math.pi) % 1 * rays * 3).astype(int); w = g.random(rays * 3 + 1)[a]; on = (w > .62) * np.clip((RR - .34 - w * .3) * 3, 0, 1); s.im += (inner - s.im) * (on * .55)[..., None]
    def over(s, a, c): s.im = s.im * (1 - a[..., None]) + c * a[..., None]; return s
    def glow(s, draw, c, size=.16, k=1.): return s.over(np.clip(nd.gaussian_filter((mask(draw) > 0).astype(float), size * R / 2) * 1.9 * k, 0, 1), c)
    def cel(s, draw, light, dark, ink=.055, line=INK, edge=True): # desenho com contorno grosso, dois tons e um fio de luz em cima
        m = mask(draw); on = m > 8; s.over(nd.gaussian_filter((nd.distance_transform_edt(~on) < ink * R / 2).astype(float), 1), line)
        tone = np.clip(m / 255 * (1.05 + .3 * Y + .12 * -X), 0, 1); q = np.where(tone > .8, 1., np.where(tone > .5, .55, .12)); q = nd.gaussian_filter(q, 1.2)[..., None]
        s.im = np.where(on[..., None], dark * (1 - q) + light * q, s.im)
        if edge: rim = on & ~nd.shift(on, (R * .016, R * .012), order=0); s.im = np.where(rim[..., None], light * .3 + WHITE * .7, s.im)
        return s
    def fire(s, draw, c, core=WHITE, size=.13): # energia: brilho, corpo na cor e miolo branco
        s.glow(draw, c, size); on = mask(draw) > 8; d = nd.distance_transform_edt(on) / R * 2; s.over(nd.gaussian_filter(on.astype(float), 1.5), c); return s.over(np.clip(nd.gaussian_filter(np.clip(d / max(d.max(), .01) * 1.9 - .55, 0, 1), 2), 0, 1), core)

# ------------------------------------------------------------------ peças
def katana(x, y, a, s=1., w=.13):
    c, z = math.cos(rad(a)), math.sin(rad(a)); t = lambda u, v: (x + (u * c - v * z) * s, y + (u * z + v * c) * s)
    def blade(p):
        up = [t(u, w * .5 + .1 * u * u) for u in np.linspace(0, 1.05, 12)]; low = [t(u, -w * .5 + .1 * u * u) for u in np.linspace(1.0, 0, 12)]; mid = [t(u, -w * .06 + .1 * u * u) for u in np.linspace(1.04, 0, 12)]
        p.poly(*up, t(1.22, .16), *low); p.poly(*[t(u, w * .5 + .1 * u * u) for u in np.linspace(0, 1.1, 12)], *mid, fill=150)
    def guard(p): p.poly(t(-.05, .17), t(.04, .17), t(.04, -.17), t(-.05, -.17))
    def grip(p):
        p.poly(t(-.46, .06), t(-.04, .06), t(-.04, -.06), t(-.46, -.06))
        for i in range(3): p.poly(t(-.4 + i * .12, .06), t(-.34 + i * .12, .06), t(-.38 + i * .12, -.06), t(-.44 + i * .12, -.06), fill=90)
    return blade, guard, grip
def sword(art, x, y, a, s=1., light=WHITE, dark=C(128, 146, 184), grip=NAVY, guard=GOLD, w=.13):
    b, g, h = katana(x, y, a, s, w); return art.cel(h, grip * .5 + WHITE * .2, grip).cel(b, light, dark).cel(g, guard, guard * .55)
crescent = lambda r=.72, a0=20, a1=200, w=.34, x=0, y=0: lambda p: p.arc(x, y, r, a0, a1, w)
ball = lambda r=.4, x=0, y=0: lambda p: p.disc(x, y, r)
bolt = lambda x, y, s, tilt=0: lambda p: D.bolt(p, x, y, s, tilt)
many = lambda *f: lambda p: [g(p) for g in f]
flames = lambda *f: lambda p: [p.flame(*q) for q in f]
def zig(pts, w=.09): return lambda p: p.stroke(pts, w, .015)
def sparks(n=6, r0=.3, r1=.86, seed=1, w=.07):
    g = np.random.default_rng(seed)
    def f(p):
        for i in range(n):
            a = i * 360 / n + g.uniform(-12, 12); q = [P(a, r0)]; 
            for k in range(1, 5): q.append(P(a + g.uniform(-15, 15), r0 + (r1 - r0) * k / 4))
            p.stroke(q, w, .012)
    return f
def fist(x=0, y=0, s=1., a=0): # punho visto de frente, girado
    def f(p):
        q = Pen(); D.fist(q, 0, 0, s); im = q.im.rotate(a, resample=Image.BICUBIC, translate=(int(x * R / 2), int(-y * R / 2))); p.im.paste(im, (0, 0), im.point(lambda v: 255 if v > 60 else 0))
    return f
def swirl(n=3, r=.5, w=.1, turns=200, x=0, y=0, start=.06): return lambda p: D.swirl(p, n, r, w, turns, x, y, start)
def burst(n=11, r0=.86, r1=.46, x=0, y=0, turn=80): return lambda p: D.star(p, x, y, n, r0, r1, turn)
def man(x, y, s): return lambda p: D.body(p, x, y, s)
def ninja(art, x, y, s, hair, cloth, band=BLUE, spikes=7, eyes=C(30, 30, 50)): # retrato pequeno: cabelo espetado, testeira e roupa
    art.cel(lambda p: p.poly((x - .62 * s, y - 1 * s), (x - .4 * s, y - .5 * s), (x + .4 * s, y - .5 * s), (x + .62 * s, y - 1 * s)), cloth, cloth * .6)
    art.cel(lambda p: [p.poly(P(a - 17, .38 * s, x, y), P(a, .8 * s, x, y + .06), P(a + 17, .38 * s, x, y)) for a in np.linspace(-8, 188, spikes)] and p.disc(x, y + .06 * s, .46 * s), hair, hair * .62)
    art.cel(lambda p: p.poly((x - .36 * s, y + .14 * s), (x + .36 * s, y + .14 * s), (x + .32 * s, y - .22 * s), (x, y - .5 * s), (x - .32 * s, y - .22 * s)), SKIN, SKIN * .8, ink=.03)
    art.cel(lambda p: p.poly((x - .4 * s, y + .2 * s), (x + .4 * s, y + .2 * s), (x + .39 * s, y + .06 * s), (x - .39 * s, y + .06 * s)), band, band * .6, ink=.03)
    for k in (-1, 1): art.cel(lambda p: p.poly((x + k * .08 * s, y - .06 * s), (x + k * .27 * s, y + .0 * s), (x + k * .25 * s, y - .12 * s), (x + k * .1 * s, y - .14 * s)), eyes, eyes, ink=.012, edge=False)
    return art
def hand(x, y, s): # mão aberta para a frente
    def f(p):
        q = lambda a, b: (x + a * s, y + b * s)
        for a, l, bx in ((112, .5, -.2), (98, .6, -.06), (84, .58, .08), (70, .48, .21)): p.stroke([q(bx, .05), q(bx + l * math.cos(rad(a)), .05 + l * math.sin(rad(a)))], .15 * s, .1 * s)
        p.stroke([q(-.2, -.2), q(-.5, .14)], .17 * s, .11 * s); p.poly(q(-.28, .1), q(.29, .1), q(.24, -.36), q(-.18, -.36)); p.poly(q(-.16, -.32), q(.2, -.32), q(.22, -.9), q(-.18, -.9))
    return f
def boot(art, x, y, s, a=0, shoe=RED): # perna de calça escura e tênis de sola branca; `a` = para onde a perna aponta
    c, z = math.cos(rad(a)), math.sin(rad(a)); t = lambda u, v: (x + (u * c - v * z) * s, y + (u * z + v * c) * s)
    art.cel(lambda p: p.poly(t(-1.5, .34), t(-.1, .22), t(-.1, -.22), t(-1.5, -.34)), C(92, 96, 128), C(30, 32, 52))
    art.cel(lambda p: p.poly(t(-.2, .26), t(.02, .3), t(.12, .56), t(.2, .86), t(.34, .98), t(.44, .9), t(.44, -.24), t(.34, -.32), t(-.2, -.28)), shoe * .6 + WHITE * .4, shoe * .8)
    return art.cel(lambda p: p.poly(t(.34, 1.0), t(.52, .92), t(.54, -.26), t(.36, -.34)), WHITE, C(190, 196, 214), .04)
def torii(s=1., y=0): return lambda p: (p.poly((-.8 * s, y + .62 * s), (.8 * s, y + .62 * s), (.68 * s, y + .42 * s), (-.68 * s, y + .42 * s)), p.poly((-.56 * s, y + .26 * s), (.56 * s, y + .26 * s), (.56 * s, y + .14 * s), (-.56 * s, y + .14 * s)), [p.poly((k * .5 * s, y + .5 * s), (k * .36 * s, y + .5 * s), (k * .4 * s, y - .74 * s), (k * .56 * s, y - .74 * s)) for k in (-1, 1)])
def eye(art, star, x=0, y=0, r=.62):
    d = np.hypot(X - x, Y - y) / r; u, v = (X - x) / r, (Y - y) / r; on = d < 1
    if star == "rinne":
        ring = np.min([np.abs(d - k) for k in (.3, .52, .74, .95)], 0) < .035; c = np.where((ring | (d < .13))[..., None], C(44, 26, 74), C(196, 176, 236) * (1.05 - .22 * d[..., None]))
    else:
        dark = np.zeros_like(on)
        if star == "estrela":
            count = np.zeros(d.shape); edge = np.zeros_like(on)
            for i in range(3):
                a = i * math.pi / 3; al, ac = np.abs(u * math.sin(a) + v * math.cos(a)), np.abs(u * math.cos(a) - v * math.sin(a)); w = np.where(al < .92, .345 * (1 - (np.clip(al, 0, .92) / .92) ** 1.65), -1); edge |= np.abs(ac - w) < .022; count += ac < w
            dark = np.where(d < .31, (d < .135) | (d > .27), (count == 0) | edge)
        elif star == "madara": dark = madara(u, v)
        else:
            dark = (d > .92) | (d < .2) | (np.abs(d - .56) < .025)
            for i in range(3): q = math.pi / 2 + i * 2 * math.pi / 3; dark |= np.hypot(u - .56 * math.cos(q), v - .56 * math.sin(q)) < .17
        c = np.where(dark[..., None], C(14, 6, 12), C(232, 26, 36) * (1.05 - .2 * d[..., None]))
    art.over(nd.gaussian_filter((d < 1.09).astype(float), 1.5), INK); a = nd.gaussian_filter(on.astype(float), 1.5); art.im = art.im * (1 - a[..., None]) + nd.gaussian_filter(c, (1.3, 1.3, 0)) * a[..., None]
    return art.over(np.clip(1 - np.hypot((X - x + .36 * r) / (.17 * r), (Y - y - .42 * r) / (.12 * r)), 0, 1) ** .4 * .85, WHITE)
def madara(u, v): # a mesma conta de OlharTempestade.ink (5)
    r = np.hypot(u, v); a = np.arctan2(v, u); dark = (r > .93) | (r < .15)
    dark |= (r > .28) & (r < .66)
    for i in range(3):
        q = math.pi / 2 + i * 2 * math.pi / 3; dark &= ~(np.hypot(u - .47 * math.cos(q), v - .47 * math.sin(q)) < .135)
        along, across = u * math.cos(q + math.pi / 3) + v * math.sin(q + math.pi / 3), -u * math.sin(q + math.pi / 3) + v * math.cos(q + math.pi / 3); dark |= (along > .6) & (np.abs(across) < .07)
    return dark
def photo(name, box, punch=1.35): # foto do modelo do jogo -> desenho: poucas cores, borda de tinta
    im = Image.open(ROOT / "tools/hud/retratos" / name).convert("RGB").crop(box).resize((R, R), Image.LANCZOS)
    for _ in range(4): im = im.filter(ImageFilter.MedianFilter(7))
    a = np.asarray(im, float); lum = a.mean(2); g = nd.gaussian_filter(lum, 2.2); e = np.hypot(nd.sobel(g, 0), nd.sobel(g, 1))
    small = np.asarray(im.resize((96, 96)), float).reshape(-1, 3); pal, _ = kmeans2(small, 9, minit="++", seed=3); lab = np.argmin(((a[:, :, None] - pal[None, None]) ** 2).sum(-1), -1); flat = nd.gaussian_filter(pal[lab], (1, 1, 0)); m = flat.mean(2, keepdims=True)
    flat = np.clip((flat - m) * punch + m, 0, 255); flat = np.clip((flat - 110) * 1.2 + 118, 0, 255); k = np.clip((nd.gaussian_filter(e, 1) - 34) / 40, 0, .92)[..., None]
    art = Art(WHITE, WHITE); art.im = flat * (1 - k) + INK * k; return art
def cut(name, bg, seed=1, blue=False): # retrato roxo recortado do fundo (chão e céu são cinza) e posto num fundo de ação
    a = np.asarray(Image.open(ROOT / "tools/hud/retratos" / name).convert("RGB").resize((R, R), Image.LANCZOS), float); k = nd.gaussian_filter(a[..., 2] - a[..., 0 if blue else 1], 2) > (74 if blue else 34)
    k = nd.binary_fill_holes(nd.binary_closing(nd.binary_opening(k, iterations=3), iterations=9)); lab, n = nd.label(k)
    if n > 1: sz = nd.sum(k, lab, range(1, n + 1)); k = np.isin(lab, [i + 1 for i in range(n) if sz[i] > sz.max() * .06])
    art = Art(*bg, 16, seed); art.over(np.clip(nd.gaussian_filter(k.astype(float), 14) * 1.5, 0, 1), LILAC); art.over(nd.gaussian_filter(nd.binary_dilation(k, iterations=13).astype(float), 1), INK)
    pic = photo(name, None).im; return art.over(nd.gaussian_filter(k.astype(float), 1), pic)

# ------------------------------------------------------------------ fundos
F = dict(fogo=(C(255, 150, 50), C(110, 14, 10)), sangue=(C(190, 26, 34), C(34, 2, 10)), azul=(C(60, 120, 235), C(8, 14, 52)), raio=(C(70, 110, 220), C(8, 8, 36)), roxo=(C(124, 66, 210), C(22, 8, 46)), noite=(C(66, 40, 120), C(8, 5, 20)),
         ceu=(C(130, 205, 255), C(24, 82, 168)), vento=(C(150, 230, 214), C(16, 92, 104)), verde=(C(90, 180, 104), C(10, 52, 34)), ouro=(C(255, 212, 110), C(136, 66, 10)), terra=(C(206, 160, 108), C(66, 38, 22)), agua=(C(80, 190, 235), C(8, 44, 110)), rosa=(C(250, 140, 170), C(110, 20, 60)), prata=(C(170, 184, 206), C(38, 44, 66)))
A = lambda f, rays=16, seed=1: Art(*F[f], rays, seed)
ICONS = {}
def icon(*ids):
    def put(f): ICONS.update({i: f for i in ids}); return f
    return put
def slash(art, c, *arcs, core=WHITE):
    for r, a0, a1, w, x, y in arcs: art.fire(crescent(r, a0, a1, w, x, y), c, core, .1)
    return art
def simple(ids, f): ICONS.update({i: f for i in ids.split()})
def moon(art, x=.34, y=.36, r=.4, c=C(250, 240, 220)): return art.glow(ball(r, x, y), c, .2, .6).over(nd.gaussian_filter((np.hypot(X - x, Y - y) < r).astype(float), 1.5), c)
def fire_man(art, y=-.55, h=1.5): return art.fire(flames((0, y, h, .36), (-.42, y, h * .62, .2, -.08), (.42, y, h * .62, .2, .08)), ORANGE, YEL)
def rasen(art, x, y, r, c=SKY):
    art.glow(ball(r, x, y), c, .26).over(nd.gaussian_filter((np.hypot(X - x, Y - y) < r * 1.08).astype(float), 1.5), NAVY).over(nd.gaussian_filter((np.hypot(X - x, Y - y) < r).astype(float), 1.5), c)
    art.over(nd.gaussian_filter((mask(swirl(3, r * .92, r * .3, 230, x, y)) > 0).astype(float), 2) * .9, WHITE); return art.over(np.clip(1 - np.hypot(X - x, Y - y) / (r * .42), 0, 1), WHITE)
def dome(art, c, hexes=True):
    d = np.hypot(X, Y + .1) / .8; art.over(np.clip(1 - np.abs(d - 1) / .06, 0, 1), WHITE); art.over((d < 1) * (.2 + .5 * d ** 3), c)
    if hexes: art.over(((np.abs(X * 3.2 % 1 - .5) > .46) | (np.abs((X * .5 + Y * .87) * 3.6 % 1 - .5) > .46)) * (d < .98) * .3 * np.clip(d, 0, 1), WHITE)
    return art
def flying(art, c, body=INK): # corredor: rastros e uma figura inclinada
    art.fire(lambda p: [p.stroke([(-.95, y - .1), (x, y)], .02, .13) for y, x in ((.42, .1), (.1, -.1), (-.2, -.02), (-.5, -.2))], c, WHITE, .07)
    return art.cel(lambda p: (p.disc(.44, .38, .17), p.stroke([(.3, .2), (-.06, -.14)], .3, .22), p.stroke([(-.04, -.14), (.32, -.34), (.2, -.68)], .17, .1), p.stroke([(-.06, -.12), (-.42, -.32), (-.76, -.24)], .17, .09), p.stroke([(.24, .16), (-.2, .3), (-.52, .22)], .12, .08)), body * .4 + c * .35, body)

# ------------------------------------------------------------------ Madara
simple("GuerraIndigo.Colosso", lambda: photo("madara.png", None, 1.02))
simple("GuerraIndigo.Skill", lambda: A("fogo", 20).fire(flames((.1, -.75, 1.5, .5, .1), (-.42, -.75, 1.05, .28), (.6, -.75, .95, .26, .08)), RED, YEL).fire(flames((.1, -.72, .9, .28)), ORANGE, WHITE, .05))
simple("GuerraIndigo.Ultimate", lambda: sword(slash(A("azul", 22, 3), SKY, (.74, 196, 330, .3, .06, .12)), -.34, -.36, 50, 1.02, C(196, 232, 255), BLUE, NAVY, SKY))
def rock(p, x, y, r, seed=1): g = np.random.default_rng(seed); p.poly(*[P(a, r * g.uniform(.84, 1.08), x, y) for a in range(0, 360, 24)]); [p.disc(x + a * r, y + b * r, q * r, 90) for a, b, q in ((-.3, .3, .2), (.32, -.1, .26), (-.25, -.42, .15), (.22, .5, .11))]
def meteor(art, *rs):
    for i, (x, y, r) in enumerate(rs): art.fire(lambda p: [p.stroke([(x + q * r, y + (.4 - q * .5) * r), (x + 1.2 * r + .5 + q * .3, y + 1.2 * r + .6)], r * 1.1, .02) for q in (-.5, 0, .5)], ORANGE, YEL, .1).cel(lambda p: rock(p, x, y, r, i + 1), C(196, 128, 92), C(74, 38, 36))
    return art
simple("GuerraIndigo.Estrela", lambda: meteor(A("sangue", 18), (-.16, -.2, .5)))
simple("GuerraIndigo.Queda", lambda: meteor(A("sangue", 18, 4), (.3, .16, .3), (-.34, -.34, .4)))
simple("GuerraIndigo.Muralha", lambda: A("sangue").fire(flames(*[(x, -.6, h, .26) for x, h in ((-.66, 1.0), (-.32, 1.35), (.04, 1.5), (.38, 1.3), (.7, .95))]), RED, YEL).cel(lambda p: p.poly((-1, -.58), (1, -.58), (1, -1), (-1, -1)), C(96, 60, 56), C(40, 20, 26)))
def wave(p, dy=0.): p.poly(*[(x, -.35 + dy + .5 * math.sin((x + .9) * 1.7) ** 2) for x in np.linspace(-1, .1, 16)], *[P(a, .42, .3, .12 + dy) for a in range(130, -60, -12)], *[P(a, .24, .28, .06 + dy) for a in range(-60, 170, 14)], (.1, -.4 + dy), (.6, -.7), (1, -.8), (1, -1), (-1, -1))
simple("GuerraIndigo.Mare", lambda: A("fogo").glow(wave, YEL, .1).cel(wave, YEL, RED).fire(lambda p: [p.flame(x, y, .4, .1, .1) for x, y in ((-.5, .02), (-.1, .16), (.34, .5))], ORANGE, YEL, .06))
def fan(p, k=1.): p.disc(0, .42, .36 * k); p.disc(-.3, .16, .34 * k); p.disc(.3, .16, .34 * k); p.poly((-.5, .1), (.5, .1), (.1, -.34), (-.1, -.34))
simple("GuerraIndigo.Espelho", lambda: A("roxo", 20).fire(crescent(.86, 110, 250, .16), CYAN, WHITE).fire(crescent(.86, -70, 70, .16), LILAC, WHITE).cel(lambda p: p.stroke([(0, -.2), (0, -.9)], .13), C(150, 60, 50), WINE).cel(fan, C(246, 226, 196), C(196, 140, 100)).cel(lambda p: [p.arc(k * .24, .16, .13, 0, 359, .09) for k in (-1, 1)] and p.disc(0, .46, .1), C(200, 40, 40), WINE, .012, edge=False))
def shade(art, x, y, s, c, eyes=RED): return art.cel(lambda p: (D.body(p, x, y, s), [p.poly((x + k * .1 * s, y + .5 * s), (x + k * .34 * s, y + .95 * s), (x + k * .3 * s, y + .3 * s)) for k in (-1, 1)]), c, c * .35).fire(lambda p: [p.disc(x + k * .1 * s, y + .36 * s, .045 * s) for k in (-1, 1)], eyes, WHITE, .05)
simple("GuerraIndigo.Sombras", lambda: shade(shade(shade(A("noite"), -.46, 0, .78, C(110, 90, 190)), .46, 0, .78, C(110, 90, 190)), 0, -.12, 1.05, C(70, 60, 140)))
simple("GuerraIndigo.Olhar", lambda: eye(moon(A("sangue", 0), 0, .1, .74, C(236, 60, 50)).cel(lambda p: p.poly((-1, -.62), (-.3, -.5), (.4, -.66), (1, -.52), (1, -1), (-1, -1)), C(70, 14, 30), C(24, 4, 14)), "tomoe", 0, .1, .4))
simple("GuerraIndigo.Dreno", lambda: A("roxo", 0).fire(swirl(3, .94, .2, -260, 0, 0, .2), CYAN, WHITE, .08).cel(hand(.02, -.02, .92), C(150, 130, 200), C(56, 40, 100)))
def two(art): # os dois olhos: Mangekyou de um lado e Rinnegan do outro
    r = eye(A("noite", 0), "rinne", .05, 0, .8).im; l = eye(A("sangue", 0), "madara", -.05, 0, .8).im; cutx = X - .12 * Y; art.im = np.where((cutx > 0)[..., None], r, l); return art.over(np.clip(1.6 - np.abs(cutx) / .025, 0, 1), WHITE)
simple("GuerraIndigo.OlhoEterno", lambda: two(A("noite", 0)))
def wings(p, s=1.):
    for k in (-1, 1):
        for a, l in ((66, 1.0), (46, 1.02), (26, .92), (4, .74), (-20, .54)): p.stroke([(k * .1, -.12), (k * (.1 + l * .5 * math.cos(rad(a - 14))), -.12 + l * .56 * math.sin(rad(a - 14))), (k * (.1 + l * .92 * math.cos(rad(a))), -.12 + l * .92 * math.sin(rad(a)))], .24, .03)
simple("GuerraIndigo.VooIndigo", lambda: A("ceu").glow(wings, SKY, .12).cel(wings, C(120, 190, 255), BLUE).cel(man(0, -.3, .7), C(60, 80, 170), NAVY))
# ------------------------------------------------------------------ Sasuke
def chidori(art, seed=2, x=0, y=0): return art.fire(lambda p: sparks(9, .2, .95, seed, .1)(p), SKY, WHITE, .1).fire(ball(.27, x, y), CYAN, WHITE, .2)
simple("ArcoVoltaicoBaseZ", lambda: chidori(A("raio", 0)).cel(hand(0, -.34, .8), C(150, 200, 255), C(40, 60, 150)).fire(sparks(7, .1, .7, 5, .08), CYAN, WHITE, .06))
simple("ArcoVoltaicoBaseX", lambda: A("fogo", 20).fire(lambda p: [p.stroke([(-.1, y), (.95, y * 1.6 + .1)], .5, .02) for y in (-.26, 0, .26)], RED, ORANGE).fire(ball(.5, -.24, -.04), ORANGE, YEL, .12).over(nd.gaussian_filter((mask(swirl(3, .42, .12, 200, -.24, -.04)) > 0).astype(float), 2) * .7, WHITE))
simple("ArcoVoltaicoBaseC", lambda: chidori(A("raio", 0), 7).cel(fist(0, -.02, .82), C(190, 214, 255), C(60, 74, 160)))
simple("ArcoVoltaicoBaseV", lambda: flying(A("noite"), LILAC))
simple("ArcoVoltaicoBaseF", lambda: A("roxo", 0).fire(lambda p: (p.arc(0, 0, .7, 40, 330, .2), p.poly((.36, .74), (.84, .5), (.4, .2))), LILAC, WHITE).cel(man(0, -.1, .62), C(80, 80, 150), NIGHT))
simple("ArcoVoltaicoAltaZ", lambda: A("raio", 22).fire(zig([(-.9, -.8), (-.5, -.52), (-.42, -.3), (-.05, -.08), (.05, .16), (.34, .32)], .2), SKY, WHITE).fire(lambda p: p.poly((.94, .94), (.62, .22), (.44, .34), (.4, .5), (.22, .62)), CYAN, WHITE, .12).fire(sparks(8, .3, .85, 3, .05), SKY, WHITE, .04))
def black_fire(art): return art.glow(flames((0, -.74, 1.6, .46), (-.48, -.74, 1.05, .24, -.06), (.48, -.74, 1.05, .24, .06)), VIO + C(60, 0, 30), .14).over(nd.gaussian_filter((mask(flames((0, -.74, 1.6, .46), (-.48, -.74, 1.05, .24, -.06), (.48, -.74, 1.05, .24, .06))) > 0).astype(float), 1.5), C(14, 6, 20)).fire(flames((0, -.7, .9, .2), (-.42, -.7, .5, .1), (.42, -.7, .5, .1)), PUR, LILAC, .05)
simple("ArcoVoltaicoAltaX", lambda: black_fire(A("sangue", 18)))
simple("ArcoVoltaicoAltaC", lambda: photo("sasuke.png", None))
def dragon(art): # cabeça da fera de raio
    art.fire(zig([(.9, .95), (.5, .7), (.6, .5), (.1, .34)], .24), SKY, WHITE).fire(lambda p: [p.stroke([(.2, .36), (.5 + i * .12, .52 - i * .34), (.9, .5 - i * .5)], .14, .01) for i in range(4)], SKY, WHITE, .08)
    art.fire(lambda p: p.poly((.5, .32), (.2, .54), (-.2, .4), (-.72, .1), (-.9, -.12), (-.62, -.14), (-.48, -.28), (-.36, -.12), (-.18, -.26), (-.06, -.1), (-.3, -.5), (-.62, -.66), (-.2, -.76), (.2, -.5), (.5, -.1)), SKY, C(224, 246, 255), .14)
    return art.cel(lambda p: p.poly((-.18, .24), (.16, .32), (.06, .12)), RED, WINE, ink=.04, line=NAVY)
simple("ArcoVoltaicoAltaV", lambda: dragon(A("raio", 0)))
simple("ArcoVoltaicoAltaF", lambda: dome(A("raio", 0), SKY, False).fire(lambda p: [p.stroke([(x, -.8), (x * 1.15 + q, -.2), (x * 1.0 - q, .2), (x * .3, .66)], .09, .06) for x, q in ((-.66, .06), (-.24, -.05), (.24, .06), (.66, -.06))], CYAN, WHITE, .07))
simple("OlharTempestade", lambda: eye(A("sangue", 24), "estrela", 0, 0, .78))
simple("GuardiaoImperfeito", lambda: cut("ossos.png", F["roxo"]))
# golpes dos gigantes: a mesma cena na cor de cada um
def giants(bg, main, pale, deep):
    kat = lambda art, x, y, a, s=.95: sword(art, x, y, a, s, WHITE * .5 + pale * .5, main, deep, pale)
    simple("CorteColossal", lambda: kat(slash(A(bg, 22, 3), main, (.76, 190, 335, .34, .06, .14)), -.34, -.36, 50, 1.02))
    simple("CorteHorizontal", lambda: kat(slash(A(bg, 18, 5), main, (.95, 225, 315, .34, 0, .5)), -.46, .2, 2, .92))
    simple("CorteVertical", lambda: kat(slash(A(bg, 18, 6), main, (.95, 135, 225, .34, .6, 0)), .1, .44, -88, .92))
    simple("Investida", lambda: cut("golpe.png", F["azul"], 7, True))
    simple("ImpactoTerrestre", lambda: kat(A(bg, 18, 2).fire(burst(9, .62, .26, 0, -.5, 90), main, WHITE, .1).cel(lambda p: [p.poly(P(a - 6, .3, 0, -.6), P(a, l, 0, -.6), P(a + 7, .34, 0, -.6)) for a, l in ((150, .9), (124, .8), (58, .8), (30, .9))], C(150, 130, 130), C(60, 46, 56)), 0, .5, -90, .9))
    simple("GolpeSupremo", lambda: kat(kat(A("ouro", 26, 4).fire(burst(12, .9, .5), main, WHITE, .1), -.44, -.5, 48, 1.02), .44, -.5, 132, 1.02))
giants("azul", BLUE, C(190, 226, 255), NAVY)
vk = lambda art, x, y, a, s=1.: sword(art, x, y, a, s, C(250, 236, 255), PUR, NIGHT, LILAC)
simple("CruzTormenta", lambda: A("roxo", 22).fire(lambda p: [p.poly((-.86 * k, .86), (.1 * k, .14), (.86 * k, -.86), (-.1 * k, -.14)) for k in (1, -1)], LILAC, WHITE, .16).fire(ball(.16), WHITE, WHITE))
simple("PisadaTrovao", lambda: A("roxo", 0).fire(burst(11, .8, .3, 0, -.52, 90), LILAC, WHITE, .1).fire(sparks(8, .1, .9, 4, .05), PUR, WHITE, .04).cel(lambda p: (p.poly((-.3, 1), (.3, 1), (.22, .02), (.62, -.24), (.66, -.46), (-.34, -.46), (-.3, .1)), p.poly((-.3, .3), (.27, .3), (.25, .18), (-.3, .18), fill=110)), C(200, 150, 255), C(84, 30, 160)))
simple("VendavalAsas", lambda: A("roxo", 0).fire(swirl(3, .95, .16, 210, 0, 0, .2), LILAC, WHITE, .07).cel(wings, C(214, 170, 255), C(104, 40, 200)).cel(man(0, -.3, .7), C(120, 60, 200), NIGHT))
simple("LancaRelampago", lambda: A("roxo", 20).fire(lambda p: (p.stroke([(-.9, -.9), (.4, .4)], .1, .1), p.poly((.92, .92), (.62, .24), (.36, .36), (.24, .62)), p.poly((.3, .3), (.5, -.02), (.2, .16)), p.poly((.3, .3), (-.02, .5), (.16, .2))), LILAC, WHITE, .12).fire(sparks(8, .34, .9, 9, .06), PUR, WHITE, .05))
simple("MergulhoAlado", lambda: cut("espada.png", F["roxo"], 7))
simple("JuizoTempestade", lambda: vk(vk(A("raio", 26, 4).fire(lambda p: D.bolt(p, 0, .1, .98), LILAC, WHITE, .16), -.44, -.5, 48, 1.02), .44, -.5, 132, 1.02))
simple("LaminasTormenta", lambda: vk(vk(A("roxo", 18), -.3, -.3, 70, .98), .3, -.3, 110, .98))
simple("ArmaduraDesperta", lambda: cut("armadura.png", F["roxo"], 3))
# ------------------------------------------------------------------ outros lutadores (Base e Alta, teclas Z X C V F)
def hero(tag, *fs): ICONS.update({tag + k: f for k, f in zip(["Base" + c for c in "ZXCVF"] + ["Alta" + c for c in "ZXCVF"], fs)})
NARU = lambda art, x, y, s: ninja(art, x, y, s, YEL, ORANGE)
def speed(art, c, n=5): return art.fire(lambda p: [p.stroke([(-1, y), (-.1 + .5 * math.cos(y * 2), y)], .02, .12) for y in np.linspace(-.62, .62, n)], c, WHITE, .06)
def punch(art, c, x=.18, y=0, s=.86): return speed(art, c).cel(fist(x, y, s), SKIN, C(190, 110, 80))
def fists(art, *at, light=SKIN, dark=C(190, 110, 80)):
    for x, y, s in at: art.cel(fist(x, y, s), light, dark)
    return art
def kick(art, c): return boot(art.fire(crescent(.8, 230, 390, .4, -.06, .06), c, YEL), .3, .02, .66, 24)
def slashes(art, c, n=3, core=WHITE): return art.fire(lambda p: [p.stroke([(-.86 + i * .3, .4 + i * .22), (-.1 + i * .16, -.02 + i * .16), (.5 + i * .3 - .3, -.86 + i * .3)], .02, .16) or p.arc(-.3 + i * .22, -.3 + i * .22, .78, 10, 80, .2) for i in range(n)], c, core, .08)
def foices(art, c, core, r=.92, n=3): # o disco de vento: foices em volta de uma esfera
    return art.fire(lambda p: [p.poly(*[P(k * 360 / n + a, r * (.42 + .58 * a / 95)) for a in range(0, 96, 8)], *[P(k * 360 / n + a, r * (.36 + .3 * a / 95)) for a in range(88, -1, -8)]) for k in range(n)], c, core, .08)
hero("Vendaval",
    lambda: rasen(A("azul", 22).cel(hand(0, -.52, .8), SKIN, C(200, 130, 90)), 0, .18, .46),
    lambda: NARU(NARU(NARU(A("ceu", 18), -.52, .02, .62), .52, .02, .62), 0, -.2, .86),
    lambda: rasen(foices(A("azul", 0), SKY, WHITE), 0, 0, .34),
    lambda: NARU(NARU(NARU(NARU(NARU(NARU(A("ouro", 22, 3), -.62, .42, .4), .62, .42, .4), 0, .5, .4), -.4, .02, .54), .4, .02, .54), 0, -.36, .72),
    lambda: A("verde", 0).fire(swirl(3, .95, .14, 220, 0, 0, .3), WHITE, WHITE, .05).cel(lambda p: p.poly((-.34, .66), (.34, .66), (.34, -.7), (-.34, -.7)), C(196, 140, 88), C(110, 70, 40)).cel(lambda p: p.poly((-.38, .16), (.38, .16), (.38, -.1), (-.38, -.1)), ORANGE, C(190, 70, 10), .03).cel(lambda p: p.arc(0, .64, .2, 0, 360, .1), C(230, 186, 130), C(150, 100, 60), .02),
    lambda: rasen(A("fogo", 26, 3).fire(crescent(.88, 20, 160, .12), YEL).cel(hand(0, -.86, .5), SKIN, C(200, 130, 90)), 0, .12, .68, C(255, 170, 60)),
    lambda: NARU(NARU(kick(A("fogo", 20), ORANGE), -.56, .46, .44), -.5, -.42, .44),
    lambda: rasen(rasen(speed(A("ouro", 0), ORANGE), -.4, -.1, .42), .42, .14, .42, C(255, 170, 60)),
    lambda: rasen(rasen(rasen(A("noite", 24, 2).fire(lambda p: [p.stroke([(x + .2, 1), (x, y)], .02, .1) for x, y in ((-.46, .2), (.08, -.3), (.5, .3))], SKY, WHITE, .06), -.46, .2, .3), .5, .3, .3, C(255, 170, 60)), .04, -.34, .44),
    lambda: NARU(A("sangue", 0).fire(burst(12, .94, .6), ORANGE, YEL), 0, -.1, .8))
BONE, BLACKB = C(240, 236, 224), C(58, 60, 78)
moonsword = lambda art, x=-.34, y=-.36, a=50, s=1.: sword(art, x, y, a, s, C(110, 112, 136), C(22, 20, 32), WINE, C(150, 24, 40))
def grito(art, c, n=3): return art.fire(lambda p: [p.arc(0, 0, .3 + i * .27, k + 18, k + 72, .1 + i * .05) for i in range(n) for k in (0, 90, 180, 270)], c, WHITE, .08).cel(man(0, -.1, .56), C(70, 20, 34), INK)
def raio(art, c, w=.34): return art.fire(lambda p: [p.stroke([(-.42, -.42), (.98, .98)], w, w * 1.7)], c, WHITE, .16).fire(ball(.46, -.42, -.42), c, C(20, 4, 10), .1).fire(ball(.2, -.42, -.42), WHITE, WHITE)
LUA, FUNDO = C(60, 150, 255), C(8, 18, 70)
def giro(art): return art.fire(lambda p: [p.arc(0, 0, r, k + r * 90, k + 110 + r * 90, w) for r, w in ((.86, .16), (.6, .12)) for k in (0, 180)], LUA, WHITE, .12)
def p_disco(r): return lambda p: p.disc(0, 0, r)
hero("Umbral",
    lambda: moonsword(A("noite", 24, 3).fire(crescent(.9, -56, 146, .56, -.12, -.12), LUA, WHITE, .08), -.62, -.62, 45, .74), lambda: moonsword(giro(A("noite", 0)), -.5, -.5, 45, .8), lambda: flying(speed(A("noite", 0), LUA), C(90, 170, 255)), lambda: moonsword(A("ceu", 24).fire(crescent(1., -80, 170, .8, -.04, -.04), C(20, 80, 230), WHITE, .07), -.62, -.62, 45, .86), lambda: moonsword(A("noite", 20).cel(p_disco(.8), C(30, 90, 210), FUNDO).fire(lambda p: [p.arc(0, 0, .8, 0, 360, .1)], LUA, WHITE, .1), 0, -.86, 90, 1.02),
    lambda: moonsword(A("noite", 24, 3).fire(crescent(.9, -56, 146, .66, -.1, -.1), RED, C(20, 6, 14)), -.62, -.62, 45, .8), lambda: grito(A("noite", 22), RED, 3), lambda: flying(A("sangue"), RED), lambda: raio(A("noite", 24, 3), RED, .4), lambda: moon(A("noite", 0), 0, .2, .52, C(214, 226, 255)).cel(lambda p: (p.poly((0, .4), (.3, .1), (.74, -.94), (-.74, -.94), (-.3, .1)), p.disc(0, .2, .24)), C(74, 78, 120), NIGHT).fire(lambda p: [p.disc(k * .09, .22, .045) for k in (-1, 1)], RED, WHITE, .05))
trio = lambda art, s=.95: sword(sword(sword(art, -.42, -.46, 48, s, grip=C(30, 120, 60)), .42, -.46, 132, s, grip=C(140, 30, 40)), 0, -.66, 90, s, grip=C(236, 236, 240) * .8)
def tornado(art, c): return art.fire(lambda p: [p.stroke([(-w, y), (0, y - .1), (w, y + .04)], .16, .05) for y, w in ((.7, .74), (.44, .58), (.18, .44), (-.08, .32), (-.34, .22), (-.6, .13))], c, WHITE, .1)
hero("Moncao",
    lambda: slashes(A("verde", 20), C(120, 240, 150), 3), lambda: sword(tornado(A("vento", 0), C(120, 240, 200)), -.2, -.5, 62, .8), lambda: A("vento", 20).fire(crescent(.8, -60, 60, .4, -.3, 0), C(120, 240, 180), WHITE).fire(crescent(.5, -60, 60, .24, -.5, 0), C(120, 240, 180), WHITE), lambda: sword(speed(A("verde"), C(150, 250, 170)), -.42, 0, 0, .98), lambda: sword(sword(dome(A("prata", 0), C(130, 230, 160), False), -.4, -.44, 48, .9), .4, -.44, 132, .9),
    lambda: shade(slashes(A("noite"), GREEN, 3), .1, -.3, .7, C(70, 130, 90)), lambda: tornado(A("noite", 0).fire(swirl(3, .95, .12, 200, 0, 0, .3), GREEN, WHITE), PUR), lambda: trio(speed(A("noite"), PUR), .9), lambda: trio(A("verde", 24, 3).fire(burst(11, .9, .5), C(120, 240, 150), WHITE)), lambda: sword(A("verde", 0).fire(lambda p: (p.arc(0, 0, .74, 30, 320, .2), p.poly((.3, .8), (.82, .56), (.36, .24))), C(120, 240, 170), WHITE), -.3, -.34, 48, .8))
def arm(art, x0, y0, x1, y1, w=.24): return art.cel(lambda p: p.stroke([(x0, y0), (x1, y1)], w, w), C(230, 60, 60), C(150, 24, 34))
def puffs(art, *at): return art.cel(lambda p: [p.disc(x, y, r) for x, y, r in at], WHITE, C(188, 200, 228))
hero("MolaRubra",
    lambda: arm(speed(A("ceu", 0), WHITE), -.95, -.1, .1, 0, .28).cel(fist(.34, .02, .72), SKIN, C(200, 120, 84)), lambda: fists(A("sangue", 24), (-.5, .46, .42), (.5, .5, .42), (-.44, -.36, .48), (.5, -.3, .5), (0, .04, .66)), lambda: flying(A("ceu", 0), RED, WINE), lambda: A("terra", 0).fire(burst(9, .7, .3, 0, -.5, 90), YEL, WHITE).cel(fist(0, .1, .84, 180), SKIN, C(190, 110, 80)), lambda: A("rosa", 0).fire(lambda p: [p.arc(-.1, 0, r, -60, 60, .12) for r in (.5, .74, .96)], WHITE, WHITE).cel(ball(.36, -.3, 0), C(255, 190, 150), C(214, 110, 90)),
    lambda: punch(A("ceu", 24).fire(swirl(3, .95, .13, 210, 0, 0, .3), WHITE, WHITE), WHITE, .04, 0, 1.02), lambda: fists(puffs(A("ceu", 0), (0, 0, .5), (-.55, .3, .34), (.55, .3, .34), (-.5, -.4, .36), (.5, -.4, .36), (0, .6, .34), (0, -.62, .34)), (-.44, .4, .4), (.46, .42, .4), (-.4, -.36, .44), (.44, -.3, .44), (0, .04, .66)), lambda: puffs(flying(speed(A("ceu", 0), WHITE), WHITE, C(150, 160, 190)), (-.62, -.5, .3), (-.3, -.72, .26), (-.8, -.16, .2)), lambda: fists(puffs(A("noite", 26, 4), (-.6, .72, .36), (0, .82, .4), (.6, .72, .36)).fire(bolt(.1, -.1, 1.02, 14), GOLD, YEL, .14), (-.22, .08, .74)), lambda: puffs(A("ceu", 0).cel(man(0, -.06, .82), WHITE, C(170, 178, 206)), (-.66, .1, .28), (-.56, -.36, .3), (-.16, -.6, .3), (.28, -.6, .3), (.62, -.3, .3), (.68, .14, .27)))
DEEP = C(16, 60, 190)
def jato(art, c, hot, x=.24, y=.06, s=.62, a=20): return boot(art.fire(lambda p: [p.stroke([(-1, y + d * 1.5 - .2), (x - .3, y + d - .06), (x + .2, y + d)], .03, w) for d, w in ((-.2, .2), (.04, .3), (.27, .18))], c, hot, .1), x, y, s, a)
def comet_down(art, c, hot): return boot(art.fire(lambda p: [p.poly((x - w, -.2), (x + w, -.2), (x + s, 1)) for x, w, s in ((0, .34, .1), (-.36, .2, -.1), (.34, .2, .3))], c, hot, .1).glow(crescent(.7, 180, 360, .2, 0, .1), c, .1).fire(crescent(.7, 180, 360, .2, 0, .1), c, hot), 0, -.1, .7, -90)
def spirals(art, c, hot): return art.fire(lambda p: [p.stroke([(s * .62 * math.sin(k * .8), -.9 + k * .22) for k in range(9)], .26, .06) for s in (-1, 1)], c, hot, .09).cel(man(0, .0, .62), C(48, 52, 78), INK)
def flower(art, x, y, r, c, dark): return art.cel(lambda p: [p.disc(*P(90 + i * 72, r * .56, x, y), r * .46) for i in range(5)], c, dark).cel(ball(r * .3, x, y), C(255, 246, 200), GOLD)
hero("RastroSolar",
    lambda: jato(A("fogo", 20), ORANGE, YEL), lambda: boot(A("sangue", 22).fire(crescent(.86, 200, 380, .4, 0, 0), ORANGE, YEL).fire(crescent(.5, 20, 200, .26, 0, .04), RED, YEL), .16, .1, .6, 50), lambda: spirals(A("fogo", 0), ORANGE, YEL), lambda: comet_down(A("sangue", 26, 3), ORANGE, YEL), lambda: boot(A("ceu").fire(flames((-.1, -.98, .9, .2), (.3, -.98, .8, .16)), ORANGE, YEL), -.1, -.06, .66, -84),
    lambda: jato(A("noite", 24, 3), SKY, WHITE), lambda: boot(A("noite", 22).fire(crescent(.86, 200, 380, .4, 0, 0), SKY, WHITE).fire(crescent(.5, 20, 200, .26, 0, .04), DEEP, CYAN), .16, .1, .6, 50), lambda: spirals(A("noite", 0), SKY, WHITE), lambda: A("noite", 28, 5).fire(burst(13, .98, .56), SKY, WHITE).fire(lambda p: [p.arc(0, -.1, r, 0, 360, .07) for r in (.86, .6)], CYAN, WHITE, .05).cel(man(0, -.06, .8), INK, C(6, 10, 30)), lambda: A("ceu", 0).glow(wings, SKY).fire(wings, SKY, WHITE, .06).cel(man(0, -.3, .7), C(60, 64, 90), INK))
simple("RastroSolarBanshoZ", lambda: A("ouro", 0).glow(wave, SKY, .12).cel(wave, C(60, 176, 236), DEEP, .04, NAVY).cel(lambda p: [p.disc(x, y, r) for x, y, r in ((-.16, .5, .15), (.1, .62, .17), (.36, .56, .17), (.58, .36, .14), (.66, .12, .1))], WHITE, C(170, 214, 244)))
simple("RastroSolarBanshoX", lambda: A("noite", 22, 3).fire(lambda p: [p.poly((x - w, -.95), (x - w * .7, h), (x, h + .2), (x + w * .7, h - .06), (x + w, -.95)) for x, w, h in ((-.56, .17, .1), (0, .22, .56), (.54, .18, -.06))], DEEP, CYAN, .07).cel(lambda p: (rock(p, -.5, .62, .16, 2), rock(p, .56, .5, .2, 4)), C(120, 124, 150), INK))
simple("RastroSolarBanshoC", lambda: comet_down(A("noite", 24, 5), C(255, 190, 60), WHITE))
simple("RastroSolarBanshoV", lambda: A("ouro", 26, 3).fire(lambda p: p.poly((-1, -.3), (-.3, .16), (.1, .24), (1, .34), (.3, -.1), (-.1, -.24)), WHITE, WHITE, .05).cel(lambda p: p.poly((-.84, -.24), (-.26, .08), (.1, .15), (.84, .28), (.26, -.05), (-.08, -.15)), INK, INK).cel(man(0, -.5, .5), C(70, 80, 84), INK))
simple("RastroSolarBanshoF", lambda: flower(flower(flower(A("verde", 0).fire(lambda p: p.arc(0, 0, .86, 0, 360, .1), GOLD, WHITE), -.4, .24, .42, C(255, 214, 110), ORANGE), .44, .2, .4, WHITE, C(180, 190, 220)), 0, -.3, .52, C(255, 130, 170), C(200, 50, 100)))
sun = lambda art, x=0, y=0, r=.42: art.fire(burst(12, r * 1.95, r * 1.2, x, y), ORANGE, YEL).fire(ball(r, x, y), YEL, WHITE, .1)
hero("Fornalha",
    lambda: sword(slash(A("sangue", 20), RED, (.76, 196, 336, .34, .04, .14), core=YEL), -.34, -.36, 50, 1.0), lambda: A("fogo", 0).fire(lambda p: [p.arc(0, 0, .66, a, a + 130, .34) for a in (0, 120, 240)], ORANGE, YEL).cel(ball(.2), WINE, INK), lambda: A("sangue", 20).fire(burst(10, .9, .54, 0, .1), ORANGE, YEL).cel(hand(0, -.14, .86), C(255, 200, 150), C(190, 80, 50)), lambda: A("fogo", 20).fire(burst(11, .92, .44), RED, YEL), lambda: A("sangue", 0).fire(flames(*[(x, -.7, h, .24) for x, h in ((-.6, 1.2), (-.2, 1.4), (.2, 1.4), (.6, 1.2))]), ORANGE, YEL).cel(D.shield and (lambda p: D.shield(p, .5)), C(250, 210, 170), WINE),
    lambda: moon(A("noite", 0), 0, .08, .66, C(236, 40, 44)).fire(crescent(.66, 210, 330, .2, 0, .08), ORANGE, YEL), lambda: A("sangue", 24, 4).fire(lambda p: [D.star(p, x, y, 8, .3, .14, i * 20) for i, (x, y) in enumerate(((-.5, .46), (.46, .5), (0, 0), (-.46, -.5), (.5, -.44)))], ORANGE, YEL, .09), lambda: fire_man(A("sangue", 0), -.8, 1.7).cel(lambda p: p.poly((-.4, -.3), (.4, -.3), (.5, .2), (.24, 0), (0, .34), (-.24, 0), (-.5, .2)), YEL, C(200, 100, 20)), lambda: sun(A("sangue", 28, 3)), lambda: A("fogo", 26, 6).fire(burst(9, .96, .3, turn=20), YEL, WHITE))
def beam(art, c, r=.34): return art.fire(lambda p: (p.stroke([(-.3, -.3), (1, 1)], .34, .62), p.disc(-.34, -.34, r)), c, WHITE, .16)
hero("Zenite",
    lambda: A("ouro", 20).fire(ball(.44, .16, .1), YEL, WHITE, .2).fire(lambda p: [p.stroke([(0, y), (-.95, y - .3)], .3, .01) for y in (-.12, .2)], YEL, WHITE), lambda: fists(A("ouro", 24), (-.36, .24, .66), (.38, -.2, .74)), lambda: A("ceu", 0).fire(lambda p: [p.stroke([(x, -.9), (x, .9)], .02, .1) for x in (-.6, -.36, .36, .6)], WHITE, WHITE, .05).cel(man(0, -.06, .84), ORANGE, C(180, 60, 10)), lambda: beam(A("azul", 20), SKY).cel(hand(-.56, -.66, .46), SKIN, C(200, 120, 80)), lambda: A("ceu", 0).fire(lambda p: [p.disc(x, y, r) for x, y, r in ((-.5, -.62, .16), (0, -.72, .22), (.5, -.62, .16))], YEL, WHITE).cel(man(0, .1, .8), ORANGE, C(180, 60, 10)),
    lambda: beam(A("azul", 28, 3).fire(sparks(9, .2, .98, 6, .06), CYAN, WHITE), CYAN, .44), lambda: fists(speed(A("prata", 0), WHITE), (-.46, .4, .5), (.46, .42, .5), (0, -.2, .78), light=WHITE, dark=C(140, 160, 210)), lambda: meteor(A("ouro", 20), (.3, .3, .28), (-.42, .1, .24), (.02, -.44, .3)), lambda: A("ouro", 28, 5).fire(ball(.6), YEL, WHITE, .22).fire(crescent(.86, 200, 340, .1), WHITE).fire(crescent(.86, 20, 160, .1), WHITE), lambda: A("noite", 0).fire(lambda p: (p.arc(0, 0, .82, 200, 350, .12), p.arc(0, 0, .82, 20, 170, .12), [D.star(p, x, y, 4, .13, .03) for x, y in ((-.6, .5), (.64, -.4), (.4, .7), (-.6, -.56))]), SKY, WHITE).cel(man(0, -.04, .8), C(230, 230, 250), C(110, 120, 190)))
def water(art, *arcs): 
    for q in arcs: art.glow(crescent(*q), SKY, .1).cel(crescent(*q), C(150, 226, 255), BLUE, .04, NAVY).over(nd.gaussian_filter((mask(crescent(q[0], q[1], q[2], q[3] * .3, q[4], q[5])) > 0).astype(float), 1.5) * .9, WHITE)
    return art
hero("Estuario",
    lambda: sword(water(A("agua", 0), (.76, 196, 336, .4, .04, .14)), -.34, -.36, 50, 1.0), lambda: water(A("agua", 0), (.8, 100, 220, .28, .1, 0), (.62, -60, 80, .28, -.1, 0), (.4, 160, 330, .24, 0, 0)), lambda: water(A("agua", 0), (.66, 0, 130, .36, 0, 0), (.66, 120, 250, .36, 0, 0), (.66, 240, 370, .36, 0, 0)), lambda: sword(water(speed(A("agua", 0), SKY), (.9, 240, 300, .3, 0, .8)), -.42, .06, 0, .98), lambda: water(dome(A("agua", 0), SKY, False), (.5, 200, 340, .2, 0, .1)),
    lambda: sword(sun(A("fogo", 0), .1, .2, .3), -.34, -.36, 50, 1.0, YEL, ORANGE), lambda: A("sangue", 0).fire(swirl(3, .9, .34, 220, 0, 0, .1), ORANGE, YEL), lambda: sword(speed(A("sangue", 0), ORANGE), -.42, 0, 0, .98, YEL, RED), lambda: sword(sun(A("sangue", 26, 3), 0, 0, .46), 0, .56, -90, 1.0, YEL, RED), lambda: A("agua", 0).cel(lambda p: [p.disc(x, y, r) for x, y, r in ((-.4, -.2, .34), (.06, .06, .44), (.46, -.18, .32), (0, -.34, .4))], WHITE, C(150, 200, 230)).cel(lambda p: [p.disc(x, y, r) for x, y, r in ((-.3, .52, .1), (.36, .6, .13))], WHITE, C(150, 200, 230)))
def orb(art, c, r=.44, x=0, y=0, dark=None): art.glow(ball(r, x, y), c, .28).over(nd.gaussian_filter((np.hypot(X - x, Y - y) < r).astype(float), 1.5), (c * .5 if dark is None else dark)); return art.over(np.clip(1.15 - np.hypot(X - x + .1 * r, Y - y - .1 * r) / (r * .8), 0, 1), c).over(np.clip(1 - np.hypot(X - x + .2 * r, Y - y - .2 * r) / (r * .5), 0, 1), WHITE)
hero("Paralaxe",
    lambda: orb(A("azul", 0).fire(swirl(3, .95, .16, 240, 0, 0, .3), SKY, WHITE, .06), BLUE), lambda: orb(A("sangue", 24).fire(burst(12, .94, .5), RED, C(255, 180, 160)), RED, .4), lambda: dome(A("azul", 0), CYAN).cel(man(0, -.12, .74), C(236, 240, 255), C(60, 70, 130)), lambda: flying(A("azul", 0), CYAN, NAVY), lambda: A("noite", 0).fire(lambda p: (p.stroke([(-.9, .7), (.1, 0)], .04, .16), p.stroke([(.1, 0), (-.9, -.7)], .16, .02)), SKY, WHITE).fire(lambda p: p.stroke([(.24, .86), (.24, -.86)], .1, .1), CYAN, WHITE),
    lambda: orb(A("azul", 28, 3).fire(sparks(10, .4, .98, 7, .07), CYAN, WHITE), BLUE, .6), lambda: orb(A("sangue", 28, 5).fire(sparks(10, .4, .98, 3, .07), RED, WHITE), RED, .6), lambda: orb(orb(orb(A("noite", 0).fire(lambda p: p.stroke([(-.1, 0), (1, .2)], .5, .8), PUR, LILAC), BLUE, .24, -.6, .5), RED, .24, -.6, -.5), PUR, .5, 0, 0, NIGHT), lambda: eye(A("noite", 30, 8).fire(lambda p: [D.star(p, x, y, 4, .12, .02) for x, y in ((-.7, .5), (.7, .4), (-.5, -.7), (.6, -.6), (.1, .82))], CYAN, WHITE), "rinne", 0, 0, .46), lambda: dome(A("roxo", 0), LILAC).fire(crescent(.5, 60, 200, .16, 0, -.1), WHITE).fire(crescent(.5, 240, 380, .16, 0, -.1), WHITE))
hero("Ruptura",
    lambda: slashes(A("sangue", 0), RED, 2), lambda: A("sangue", 20).fire(lambda p: [p.stroke([(x, .9), (x - .1, 0), (x + .05, -.9)], .03, .06) for x in (-.5, -.17, .17, .5)] + [p.stroke([(-.9, y), (.9, y - .06)], .05, .03) for y in (.4, 0, -.4)], RED, WHITE, .07), lambda: fists(slashes(A("sangue"), RED, 2), (0, -.1, .84), light=C(240, 190, 170), dark=C(130, 40, 50)), lambda: A("sangue", 20).fire(lambda p: (p.stroke([(-.9, -.9), (.5, .5)], .3, .14), p.poly((.94, .94), (.76, .06), (.4, .4), (.06, .76))), ORANGE, YEL).fire(flames((-.5, -.8, .7, .16), (0, -.4, .6, .14)), ORANGE, YEL, .05), lambda: A("sangue", 0).cel(lambda p: D.shield(p, 1), C(220, 70, 70), WINE).fire(lambda p: [p.stroke([(-.4 + i * .3, .4), (-.2 + i * .3, -.5)], .03, .07) for i in range(3)], INK, INK, .03),
    lambda: slashes(A("sangue", 26, 3).fire(sparks(9, .3, .95, 5, .05), RED, WHITE), RED, 3, INK), lambda: fists(A("sangue", 28), (-.48, .42, .48), (.48, .42, .48), (-.42, -.4, .5), (.46, -.36, .5), (0, .02, .66), light=C(240, 180, 160), dark=C(120, 30, 44)), lambda: A("fogo", 26, 3).fire(flames((0, -.98, 1.9, .5)), RED, ORANGE).fire(lambda p: (p.stroke([(0, -.9), (0, .5)], .16, .14), p.poly((0, .96), (.34, .36), (.08, .42), (-.08, .42), (-.34, .36))), YEL, WHITE), lambda: moon(A("sangue", 0), 0, .2, .7, C(200, 30, 40)).cel(torii(.98, .08), C(130, 40, 46), C(34, 8, 18)), lambda: dome(A("sangue", 0), RED).cel(torii(.6, -.1), C(230, 80, 80), WINE))
dagger = lambda art, x, y, a, s=.8: sword(art, x, y, a, s, C(230, 220, 255), C(96, 60, 180), NIGHT, C(90, 80, 130), .17)
hero("Penumbra",
    lambda: dagger(slash(A("noite", 20), PUR, (.76, 196, 336, .34, .04, .14)), -.34, -.36, 50, 1.0), lambda: flying(A("roxo", 0), PUR, NIGHT), lambda: dagger(dagger(A("roxo", 20), -.4, -.44, 48, .94), .4, -.44, 132, .94), lambda: A("noite", 0).fire(burst(11, .9, .4, 0, -.1), PUR, INK), lambda: dagger(dome(A("noite", 0), PUR, False), 0, -.6, 90, .96),
    lambda: shade(shade(shade(A("roxo", 0), -.5, .1, .76, C(60, 44, 110), CYAN), .5, .1, .76, C(60, 44, 110), CYAN), 0, -.16, 1.0, C(40, 30, 80), CYAN), lambda: shade(speed(A("noite", 0), PUR), .2, -.16, 1.0, C(50, 36, 96), LILAC), lambda: A("noite", 0).fire(swirl(4, .95, .3, 200, 0, 0, .1), PUR, INK).fire(ball(.16), LILAC, WHITE), lambda: dagger(dagger(slashes(A("roxo", 26, 3), LILAC, 2), -.44, -.5, 48, 1.02), .44, -.5, 132, 1.02), lambda: shade(A("noite", 0).fire(lambda p: (p.arc(0, 0, .8, 30, 330, .2), p.poly((.42, .8), (.94, .5), (.46, .2))), PUR, LILAC), 0, -.14, .8, C(50, 36, 96), LILAC))

# Kakashi: lobos de raio · Shisui: jade, folhas e broca · Ituchi: corvos e fogo rubro (desenhos originais)
JADE, MINT, RUBRO = C(24, 196, 110), C(190, 255, 220), C(232, 50, 28)
def wolf(x=0, y=0, s=1., f=1): # cabeça de lobo de lado, boca aberta; f = -1 vira para o outro lado
    t = lambda *q: [(x + f * a * s, y + b * s) for a, b in q]
    return lambda p: (p.poly(*t((-.74, .3), (-.5, .34), (-.62, .62), (-.24, .46), (-.16, .84), (.08, .48), (.34, .34), (.86, .16), (.9, .02), (.3, -.02), (.12, -.1), (.06, -.2), (.56, -.42), (.5, -.52), (.02, -.44), (-.24, -.62), (-.3, -.4), (-.66, -.52), (-.54, -.22), (-.9, -.16), (-.6, .06), (-.96, .16))),)
def fangs(x=0, y=0, s=1., f=1): return lambda p: [p.poly((x + f * a * s, y + b * s), (x + f * (a + .09) * s, y + b * s), (x + f * (a + .05) * s, y + (b - h) * s)) for a, b, h in ((.7, .02, .17), (.52, .0, .12), (.36, -.01, .11), (.4, -.34, -.12))]
def lobo(art, x=0, y=0, s=1., f=1, c=C(96, 176, 255), dark=C(24, 60, 170)):
    art.glow(wolf(x, y, s, f), SKY, .14).cel(wolf(x, y, s, f), c, dark).cel(fangs(x, y, s, f), WHITE, C(180, 210, 255), .02)
    return art.fire(lambda p: p.poly((x + f * .1 * s, y + .2 * s), (x + f * .3 * s, y + .14 * s), (x + f * .12 * s, y + .1 * s)), CYAN, WHITE, .05)
def crow(x=0, y=0, s=1., a=0): # corvo de asas abertas, visto de cima, virado para `a`
    c, z = math.cos(rad(a)), math.sin(rad(a)); half = ((.62, .0), (.5, .07), (.34, .1), (.3, .34), (.42, .64), (.3, .98), (.18, .8), (.1, .92), (.04, .7), (-.06, .78), (-.08, .54), (-.2, .58), (-.16, .3), (-.3, .1), (-.62, .2), (-.56, .0))
    q = list(half) + [(u, -v) for u, v in reversed(half)]
    return lambda p: p.poly(*[(x + (u * c - v * z) * s, y + (u * z + v * c) * s) for u, v in q])
def corvos(art, *at, c=C(70, 40, 58), dark=C(14, 6, 14)):
    for q in at: art.glow(crow(*q), RUBRO, .07, .8).cel(crow(*q), c, dark, .045)
    return art
def leaf(x, y, s, a): c, z = math.cos(rad(a)), math.sin(rad(a)); return lambda p: p.poly(*[(x + (u * c - v * z) * s, y + (u * z + v * c) * s) for u, v in [(t, .2 * math.sin(math.pi * (t + 1) / 2) ** .8) for t in np.linspace(-1, 1, 12)] + [(t, -.2 * math.sin(math.pi * (t + 1) / 2) ** .8) for t in np.linspace(1, -1, 12)]])
def leaves(art, *at): 
    for q in at: art.glow(leaf(*q), JADE, .06, .7).cel(leaf(*q), MINT, JADE, .035)
    return art
def broca(art, x, y, s, a): # broca: cone com a espiral de luz
    c, z = math.cos(rad(a)), math.sin(rad(a)); t = lambda u, v: (x + (u * c - v * z) * s, y + (u * z + v * c) * s)
    art.glow(lambda p: p.poly(t(-.7, .4), t(1, 0), t(-.7, -.4)), JADE, .16).cel(lambda p: p.poly(t(-.7, .4), t(1, 0), t(-.7, -.4)), C(60, 220, 140), C(6, 80, 50))
    return art.fire(lambda p: [p.stroke([t(u, .4 * (1 - u) / 1.7), t(u + .2, -.4 * (.8 - u) / 1.7)], .06, .06) for u in (-.62, -.32, -.02, .28)], MINT, WHITE, .04)
def man_jade(art, x=.12, y=-.02, s=1.): return art.glow(man(x, y, s), JADE, .12).cel(man(x, y, s), C(90, 235, 160), C(8, 90, 56))
hero("Trovoada",
    lambda: lobo(speed(A("raio", 0), CYAN), .06, -.02, .92), lambda: lobo(lobo(lobo(A("azul", 22), -.36, .4, .5), -.36, -.42, .5), .22, 0, .72), lambda: lobo(A("raio", 0).fire(lambda p: D.bolt(p, -.46, .1, .9), SKY, WHITE), .2, -.06, .78),
    lambda: lobo(A("noite", 0).fire(lambda p: [D.bolt(p, x, .34, .62) for x in (-.6, .02, .62)], SKY, WHITE, .12), 0, -.36, .66), lambda: lobo(dome(A("raio", 0), SKY, False), 0, -.02, .62, -1),
    lambda: lobo(slash(A("azul", 0), CYAN, (.84, 190, 330, .3, 0, .1)), .02, 0, .8), lambda: lobo(lobo(lobo(lobo(A("raio", 26, 3), -.5, .5, .4), .42, .52, .4, -1), -.46, -.5, .42), .16, -.04, .74), lambda: speed(A("ceu", 0), WHITE).cel(lambda p: wings(p, 1.), C(150, 226, 255), C(30, 110, 200)),
    lambda: A("noite", 24, 4).cel(lambda p: wings(p, .86), C(110, 200, 255), C(20, 60, 160)).fire(lambda p: D.bolt(p, 0, -.06, 1.0), SKY, WHITE, .2), lambda: lobo(dome(A("azul", 24), CYAN, False).fire(sparks(9, .5, .95, 4, .06), CYAN, WHITE), 0, -.02, .66, -1))
hero("Miragem",
    lambda: man_jade(speed(A("verde", 0), MINT)), lambda: slash(A("verde", 0), JADE, (.8, 200, 330, .26, 0, .1), (.72, 20, 150, .24, 0, -.1), (.5, 110, 230, .18, .05, 0)), lambda: leaves(A("verde", 20), (-.4, .42, .46, 20), (.36, .46, .42, -10), (0, 0, .62, 12), (-.36, -.46, .42, 0), (.44, -.4, .42, 26)),
    lambda: broca(A("verde", 24), -.04, -.02, .92, 28), lambda: leaves(dome(A("verde", 0), JADE, False), (0, 0, .6, 60), (0, 0, .6, -60)),
    lambda: man_jade(man_jade(speed(A("vento", 0), WHITE), -.34, .1, .7), .22, -.02, 1.), lambda: slash(A("verde", 26, 3), MINT, (.86, 200, 330, .24, 0, .1), (.8, 20, 150, .24, 0, -.1), (.62, 100, 230, .2, .05, 0), (.44, 280, 420, .16, 0, 0)),
    lambda: A("verde", 0).fire(lambda p: [p.stroke([(.1 * math.cos(a), .1 * math.sin(a)), (.9 * math.cos(a), .9 * math.sin(a))], .16, .01) for a in np.arange(8) / 8 * 2 * math.pi + .2], JADE, WHITE, .1),
    lambda: broca(speed(A("noite", 0), JADE), -.02, 0, 1.06, 0), lambda: leaves(A("verde", 0).fire(ball(.3), JADE, WHITE, .2), *[(.58 * math.cos(a), .58 * math.sin(a), .42, math.degrees(a) + 80) for a in np.arange(6) / 6 * 2 * math.pi]))
# Modo Sábio do Naruto e o Gamabunta (desenhos originais)
def oval(p, x, y, a, b): p.poly(*[(x + a * math.cos(t), y + b * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 28, endpoint=False)])
WOOD, WOOD2, ROCK, ROCK2 = C(176, 116, 66), C(84, 48, 26), C(176, 168, 152), C(84, 78, 74)
def sage_eye(art):
    art.cel(lambda p: p.poly(*[(t, .5 * (1 - t * t)) for t in np.linspace(-.92, .92, 20)], *[(t, -.4 * (1 - t * t)) for t in np.linspace(.92, -.92, 20)]), WHITE, C(180, 220, 180))
    art.cel(ball(.42, 0, .04), C(150, 240, 110), C(30, 130, 60)).cel(lambda p: p.poly(*[(.13 * (1 - (t / .3) ** 2), t + .04) for t in np.linspace(-.3, .3, 12)], *[(-.13 * (1 - (t / .3) ** 2), t + .04) for t in np.linspace(.3, -.3, 12)]), C(14, 50, 26), C(6, 26, 12), .01)
    return leaves(art, (.6, -.56, .34, -40), (-.6, -.56, .34, 220))
def toad(art):
    art.cel(lambda p: (oval(p, 0, -.16, .82, .56), oval(p, -.44, .4, .26, .26), oval(p, .44, .4, .26, .26)), C(226, 120, 92), C(140, 48, 44))
    art.cel(lambda p: (oval(p, -.44, .4, .15, .13), oval(p, .44, .4, .15, .13)), C(255, 214, 80), C(220, 150, 30), .03).cel(lambda p: (oval(p, -.44, .4, .09, .04), oval(p, .44, .4, .09, .04)), C(30, 16, 16), C(20, 10, 10), .005)
    return art.cel(lambda p: p.poly((-.66, -.14), (0, -.02), (.66, -.14), (.6, -.27), (0, -.16), (-.6, -.27)), C(206, 44, 74), C(130, 20, 44), .03)
simple("ModoSabio", lambda: sage_eye(A("verde", 24)))
simple("Gamabunta", lambda: toad(A("agua", 24, 5)))
simple("VendavalSabioZ", lambda: speed(A("terra", 0), MINT).cel(lambda p: p.poly((-1, .24), (-.1, .3), (-.1, -.3), (-1, -.24)), WOOD, WOOD2).cel(lambda p: p.poly((-.14, .42), (.5, .46), (.72, .3), (.72, -.32), (.5, -.46), (-.14, -.42)), WOOD, WOOD2).cel(lambda p: [p.stroke([(.3, y), (.7, y)], .03, .03) for y in (.2, 0, -.2)], WOOD2, C(50, 28, 14), .005))
simple("VendavalSabioX", lambda: A("verde", 22, 2).cel(lambda p: [p.poly((x - w, -.86), (x + t, h), (x + w, -.86)) for x, t, h, w in ((-.62, -.12, .1, .16), (.62, .14, .16, .16), (-.3, .04, .5, .17), (.32, -.06, .44, .17), (0, .05, .84, .2))], WOOD, WOOD2))
simple("VendavalSabioC", lambda: A("terra", 24, 6).cel(lambda p: p.poly((-.5, -.36), (-.72, .1), (-.42, .62), (.12, .76), (.6, .44), (.68, -.08), (.3, -.48)), ROCK, ROCK2).cel(lambda p: (p.stroke([(-.4, .3), (-.06, .16), (.1, -.2)], .03, .01), p.stroke([(-.06, .16), (.3, .4)], .03, .01)), ROCK2, C(40, 36, 34), .005).cel(lambda p: [p.poly((x, -.6), (x + .12, -.5), (x + .2, -.66), (x + .08, -.78)) for x in (-.7, -.24, .3, .62)], ROCK, ROCK2, .03))
# os golpes do Modo Sábio (desenhos originais)
simple("VendavalSenninZ", lambda: orb(A("agua", 24, 4).fire(swirl(4, .92, .12, 220, 0, 0, .5), C(255, 150, 40), YEL, .06), C(60, 150, 255), .5))
simple("VendavalSenninX", lambda: speed(A("ouro", 0), C(255, 236, 170)).cel(lambda p: p.poly((-.3, .5), (.46, .5), (.7, .28), (.7, -.34), (.46, -.52), (-.3, -.5), (-.46, 0)), C(255, 190, 90), C(196, 96, 20)).cel(lambda p: [p.stroke([(.22, y), (.66, y)], .035, .03) for y in (.24, 0, -.24)], C(150, 70, 16), C(110, 46, 10), .005))
simple("VendavalSenninC", lambda: orb(foices(A("agua", 24, 5), C(70, 170, 255), C(255, 214, 110)), C(120, 200, 255), .3))
simple("VendavalSenninV", lambda: A("fogo", 22, 3).fire(flames((0, -.72, 1.5, 1.1)), ORANGE, YEL, .08).cel(lambda p: (p.disc(-.3, .34, .15), p.poly((-.43, .4), (-.3, .8), (-.17, .4)), p.disc(.34, .2, .12), p.poly((.23, .25), (.34, .58), (.45, .25))), C(236, 170, 60), C(130, 74, 16)))
simple("VendavalSenninF", lambda: toad(A("verde", 0).fire(lambda p: [p.arc(0, -.1, r, a, a + 70, .07) for r in (.76, .94) for a in (-35, 145)], C(255, 214, 110), WHITE, .05)))
# Modo Rikudou e a Kurama dourada (desenhos originais)
SUN, SUN2, INKY = C(255, 214, 70), C(236, 128, 20), C(70, 30, 20)
def caudas(art, n, w, r0=.1, r1=.92, y=-.3): # caudas em leque, com a faixa escura no meio de cada uma
    T = np.linspace(.12, .88, n) * math.pi
    def tail(p, a, wide):
        c, s = math.cos(a), math.sin(a); p.poly((r0 * c, y + r0 * s), ((r1 * .55) * c - wide * s, y + (r1 * .55) * 1.3 * s + wide * c), (r1 * c, y + r1 * 1.3 * s), ((r1 * .55) * c + wide * s, y + (r1 * .55) * 1.3 * s - wide * c))
    art.cel(lambda p: [tail(p, a, w) for a in T], SUN, SUN2)
    return art.cel(lambda p: [p.stroke([((r1 * .3) * math.cos(a), y + r1 * .39 * math.sin(a)), ((r1 * .8) * math.cos(a), y + r1 * 1.04 * math.sin(a))], .035, .01) for a in T], INKY, INKY, .004)
def raposa(art, s=1., y=0.):
    P = lambda *q: [(a * s, b * s + y) for a, b in q]
    art.cel(lambda p: (p.poly(*P((-.78, .9), (-.2, .4), (-.56, .06))), p.poly(*P((.78, .9), (.2, .4), (.56, .06))), p.poly(*P((-.56, .3), (-.2, .46), (.2, .46), (.56, .3), (.62, -.12), (.3, -.36), (.16, -.72), (-.16, -.72), (-.3, -.36), (-.62, -.12)))), SUN, SUN2)
    art.cel(lambda p: [p.poly(*P((k * .56, .3), (k * .1, -.08), (k * .34, -.14), (k * .54, .02))) for k in (-1, 1)], INKY, INKY, .01)
    art.cel(lambda p: [p.poly(*P((k * .46, .12), (k * .18, -.05), (k * .36, -.07))) for k in (-1, 1)], C(255, 50, 30), C(220, 10, 10), .004)
    return art.cel(lambda p: (p.poly(*P((-.1, -.34), (.1, -.34), (0, -.46))), p.poly(*P((-.16, -.54), (.16, -.54), (.1, -.64), (-.1, -.64)))), INKY, C(90, 10, 10), .006)
simple("ModoRikudou", lambda: caudas(A("fogo", 26, 3), 9, .1).cel(ball(.3, 0, -.34), SUN, SUN2).cel(ball(.17, 0, -.34), INKY, INKY, .01))
simple("Kurama", lambda: raposa(A("ouro", 24, 5)))
simple("VendavalRikudouZ", lambda: A("fogo", 24, 2).cel(lambda p: [p.poly((x - .1, .8 - d), (x + .3, .1), (x - .06, -.84 + d), (x + .06, .1)) for x, d in ((-.62, .16), (-.12, 0), (.38, .16))], C(255, 240, 150), SUN2))
simple("VendavalRikudouX", lambda: caudas(A("noite", 22, 2), 9, .12, .1, 1., -.62))
simple("VendavalRikudouC", lambda: A("noite", 24, 4).glow(ball(.56), C(170, 90, 255), .3).cel(ball(.56), C(60, 24, 90), C(10, 4, 18)).fire(lambda p: (D.bolt(p, -.16, .0, .8), D.bolt(p, .2, .1, .6)), RUBRO, WHITE, .06))
simple("VendavalRikudouV", lambda: foices(A("noite", 24, 5), C(176, 90, 255), YEL).cel(ball(.34), C(60, 24, 90), C(10, 4, 18)).fire(lambda p: D.bolt(p, 0, 0, .5), RUBRO, WHITE, .05))
simple("VendavalRikudouF", lambda: ninja(A("ouro", 0), 0, -.12, .56, SUN, SUN2).cel(lambda p: [p.disc(*P(90 + k * 40, .74), .17) for k in range(9)], C(70, 60, 90), C(8, 6, 12), .03))
# Quatro Caudas (desenhos originais)
BLOD, BLOD2 = C(226, 34, 34), C(104, 4, 14)
def fera(art, s=1., y=0.): # a cara preta de orelhas compridas, olhos redondos acesos e a fila de dentes
    P = lambda *q: [(a * s, b * s + y) for a, b in q]; dot = lambda p, x, h, r: p.disc(x * s, h * s + y, r * s)
    art.cel(lambda p: (p.poly(*P((-.5, .1), (-.14, .36), (-.62, .96))), p.poly(*P((.62, .96), (.14, .36), (.5, .1))), p.disc(0, -.1 * s + y, .56 * s)), C(56, 12, 18), C(14, 2, 6))
    return art.cel(lambda p: [dot(p, k * .23, .06, .13) for k in (-1, 1)], WHITE, C(255, 214, 200), .01).cel(lambda p: [p.poly(*P((-.32 + .16 * k, -.26), (-.2 + .16 * k, -.26), (-.26 + .16 * k, -.42))) for k in range(5)], WHITE, C(255, 214, 200), .008)
def rabos(art, r0, r1, y, w=.24): # quatro caudas grossas
    def tail(p, a): c, s = math.cos(a), math.sin(a); p.stroke([(r0 * c, y + r0 * s), (r1 * .62 * c, y + r1 * .8 * s), (r1 * c * .86, y + r1 * 1.3 * s)], w, .02)
    return art.cel(lambda p: [tail(p, a) for a in np.linspace(.1, .9, 4) * math.pi], BLOD, BLOD2)
# folha própria: python3 icones_cor.py --folha 12 ModoQuatroCaudas VendavalCaudasZ VendavalCaudasX VendavalCaudasC VendavalCaudasV VendavalCaudasF
simple("ModoQuatroCaudas", lambda: fera(rabos(A("sangue", 26, 6), .1, .98, -.5), .78, -.26))
def garra(art, s=1., y=0.): # a mão de chakra aberta, vista por cima, com quatro garras e o polegar
    P = lambda *q: [(a * s, b * s + y) for a, b in q]
    dedos = [((-.36, -.02), (-.6, .32), (-.66, .54)), ((-.13, .1), (-.2, .5), (-.22, .72)), ((.13, .1), (.2, .5), (.22, .72)), ((.36, -.02), (.58, .32), (.64, .54)), ((.36, -.34), (.68, -.2), (.82, .0))]
    art.cel(lambda p: ([p.stroke(P(*d), .125 * s, .1 * s) for d in dedos], p.disc(0, -.2 * s + y, .42 * s), p.poly(*P((-.26, -.4), (.26, -.4), (.36, -1), (-.36, -1)))), BLOD, BLOD2)
    return art.cel(lambda p: [p.stroke(P(d[2], (d[2][0] * .98, d[2][1] + .14), (d[2][0] * .7, d[2][1] + .34)), .095 * s, .01) for d in dedos], C(255, 214, 130), C(255, 110, 50), .02)
simple("VendavalCaudasZ", lambda: garra(A("noite", 24, 6), .98, .02))
simple("VendavalCaudasX", lambda: rabos(A("noite", 22, 7), .1, .92, -.86, .22).cel(lambda p: [p.stroke([(x, .2), (x + .03, .98)], .035, .035) for x in (-.5, .02, .5)], C(150, 84, 52), C(96, 48, 30), .008)
    .cel(lambda p: p.poly((-.82, .16), (-.7, .74), (-.2, .82), (.3, .74), (.8, .8), (.86, .2), (.46, .04), (.1, .14), (-.36, .02)), C(206, 201, 190), C(120, 114, 106)).cel(lambda p: (p.stroke([(-.06, .78), (.06, .5), (-.1, .32), (.02, .12)], .035, .02), p.stroke([(.06, .5), (.4, .38)], .025, .008), p.stroke([(-.1, .32), (-.46, .44)], .025, .008)), C(62, 56, 52), C(40, 34, 32), .004))
simple("VendavalCaudasC", lambda: fera(A("noite", 24, 8), .72, .34).glow(ball(.36, 0, -.42), C(170, 90, 255), .3).cel(ball(.36, 0, -.42), C(60, 24, 90), C(10, 4, 18)).fire(lambda p: D.bolt(p, 0, -.42, .5), RUBRO, WHITE, .05))
def rasgos(art, k=1): # quatro garras no ar, uma dentro da outra
    def moon(p, r, w):
        T = np.linspace(-1.15, 1.15, 15); out = [(k * (r * math.cos(a) - .34), r * math.sin(a)) for a in T]; inn = [(k * ((r - w * math.cos(a / 1.15 * 1.57)) * math.cos(a) - .34), (r - w * math.cos(a / 1.15 * 1.57)) * math.sin(a)) for a in T[::-1]]; p.poly(*(out + inn))
    return art.cel(lambda p: [moon(p, r, w) for r, w in ((1.16, .2), (.9, .16), (.67, .13), (.46, .1))], C(255, 190, 80), C(236, 40, 24), .035)
simple("VendavalCaudasV", lambda: fera(rasgos(A("noite", 24, 9)), .5, -.02).cel(lambda p: [p.poly((-.98, y), (-.52, y + .035), (-.52, y - .035)) for y in (.42, .1, -.22, -.52)], WHITE, C(255, 214, 200), .01))
simple("VendavalCaudasF", lambda: A("noite", 22, 10).cel(lambda p: p.poly((-.62, .62), (.62, .62), (.0, -.94)), BLOD, BLOD2)
    .cel(lambda p: [p.poly((-w - .14, y + .1), (0, y - .1), (w + .14, y + .14), (w + .02, y - .04), (0, y - .24), (-w - .02, y - .06)) for y, w in ((.62, .66), (.28, .5), (-.06, .34), (-.38, .2))], C(255, 206, 96), C(240, 60, 28), .025))
hero("Corvos",
    lambda: corvos(A("sangue", 0), (-.44, .42, .42, 20), (-.4, -.46, .42, -14), (.2, 0, .78, 4)), lambda: corvos(A("noite", 0).fire(crescent(.8, 200, 330, .2, 0, .08), RUBRO, YEL), (0, -.02, .86, 60)), lambda: corvos(A("sangue", 0).fire(flames((0, -.8, 1.6, .42), (-.5, -.8, 1.1, .26, -.1), (.5, -.8, 1.1, .26, .1)), RUBRO, YEL), (0, .24, .5, 90)),
    lambda: corvos(A("sangue", 0).fire(swirl(3, .95, .16, 260, 0, 0, .2), RUBRO, YEL, .08), (-.4, .44, .36, 40), (.46, .34, .36, -60), (.36, -.46, .36, -150), (-.46, -.36, .36, 130)), lambda: corvos(dome(A("sangue", 0), RUBRO, False), (0, 0, .7, 90)),
    lambda: sword(slash(A("fogo", 0), RUBRO, (.78, 196, 336, .36, .04, .14), core=YEL), -.34, -.36, 50, 1.0, YEL, ORANGE), lambda: corvos(speed(A("sangue", 0), ORANGE), (.24, 0, .7, 0), (-.4, .46, .36, 8), (-.44, -.42, .36, -8)), lambda: A("noite", 0).fire(swirl(4, .95, .2, 220, 0, 0, .1), RUBRO, YEL, .1),
    lambda: corvos(moon(A("sangue", 0), 0, .1, .6, C(236, 60, 40)), (-.5, .4, .4, -40), (.5, .42, .4, 220), (0, -.34, .74, 90)), lambda: dome(A("fogo", 0), RUBRO, False).fire(swirl(2, .56, .12, 420, 0, 0, .06), ORANGE, YEL, .06))

# as duas artes de cada personagem da tripulação (J e U)
simple("Tripulacao1.Arte", lambda: orb(A("ouro", 0).fire(lambda p: (p.arc(0, 0, .8, 20, 200, .14), p.arc(0, 0, .8, 200, 380, .14)), YEL, WHITE), ORANGE, .36))
simple("Tripulacao1.Final", lambda: sun(A("ouro", 26, 3), 0, 0, .46))
simple("Tripulacao2.Arte", lambda: A("agua", 18).cel(lambda p: (D.shard(p, 0, .06, .9, 90, .34), D.shard(p, -.5, -.2, .56, 110, .3), D.shard(p, .5, -.2, .56, 70, .3)), C(226, 250, 255), SKY))
simple("Tripulacao2.Final", lambda: A("agua", 24, 4).fire(D.floco, CYAN, WHITE, .1))
simple("Tripulacao3.Arte", lambda: A("raio", 22).fire(lambda p: D.bolt(p, 0, 0, .96), SKY, WHITE, .2))
simple("Tripulacao3.Final", lambda: A("raio", 0).cel(lambda p: [p.disc(x, y, r) for x, y, r in ((-.4, .4, .3), (.05, .54, .38), (.48, .38, .28))], C(170, 180, 220), C(70, 76, 130)).fire(lambda p: [D.bolt(p, x, -.34, .5, a) for x, a in ((-.44, 8), (.02, -4), (.46, -10))], YEL, WHITE, .09))

def finish(art): # redondo, com beira macia, e só COLORS cores
    im = Image.fromarray(np.clip(art.im, 0, 255).astype(np.uint8)).resize((SIDE, SIDE), Image.LANCZOS).filter(ImageFilter.UnsharpMask(1, 60, 0)); q = im.quantize(COLORS - 1, method=Image.MEDIANCUT, dither=Image.NONE)
    pal = np.zeros((COLORS, 3), np.uint8); got = np.array(q.getpalette()[:3 * (COLORS - 1)], np.uint8).reshape(-1, 3); pal[1:1 + len(got)] = got; ids = np.asarray(q, np.uint8) + 1
    y, x = np.mgrid[0:SIDE, 0:SIDE]; d = np.hypot(x + .5 - SIDE / 2, y + .5 - SIDE / 2); a = np.clip(SIDE / 2 - .2 - d, 0, 1); lvl = np.round(a * 3).astype(np.uint8) # 2 bits de borda + 6 de cor
    return ids | (lvl << 6), pal
def render(name): return name, finish(ICONS[name]())
# ícone da Queda do Eclipse: fica numa folha só dele (python3 icones_cor.py --folha 11 GuerraIndigo.QuedaEclipse), sem refazer as outras
def eclipse(art, x, y, r): # o Eclipse: lua escura, coroa de luz e quatro pontas
    d, a = np.hypot(X - x, Y - y) / r, np.arctan2(Y - y, X - x); ray = np.clip(1 - np.abs(np.sin(2 * a + .8)) * 5 * d, 0, 1) * (d < 1.5) * np.clip(1.7 - d, 0, 1)
    art.over(np.clip(1.5 - d, 0, 1) * .8, VIO).over(ray, WHITE).over(np.clip(1 - np.abs(d - .84) / .13, 0, 1), C(255, 224, 170))
    return art.over(nd.gaussian_filter((d < .78).astype(float), 1.5), C(18, 8, 34))
simple("GuerraIndigo.QuedaEclipse", lambda: eclipse(A("roxo", 20), 0, .3, .5).fire(lambda p: [p.stroke([(k * .8, .1), (k * .16, -.72)], .05, .13) for k in (-1, 1)], LILAC, WHITE, .07).cel(lambda p: p.poly((-1, -.7), (-.4, -.62), (-.14, -.86), (.14, -.86), (.4, -.62), (1, -.7), (1, -1), (-1, -1)), C(104, 92, 126), C(40, 30, 66)))
def folha(part, k): # escreve uma folha
    data = b"".join(p.tobytes() + i.tobytes() for _, (i, p) in part)
    (ROOT / ("src/ReplicatedStorage/Modules/HudArt/Cores%d.luau" % k)).write_text("--!strict\n-- Ícones coloridos dos golpes, desenhados por tools/hud/icones_cor.py (não edite à mão)\nreturn {\n\tSize = %d,\n\tColors = %d,\n\tNames = { %s },\n\tData = \"%s\",\n}\n" % (SIDE, COLORS, ", ".join('"%s"' % n for n, _ in part), base64.b64encode(data).decode()))
def main():
    if len(sys.argv) > 3 and sys.argv[1] == "--folha": return folha([render(n) for n in sys.argv[3:]], int(sys.argv[2]))
    from multiprocessing import Pool
    names = list(ICONS); only = [a for a in sys.argv[1:] if not a.endswith(".png")]; names = [n for n in names if not only or any(o in n for o in only)]
    with Pool(4) as pool: got = pool.map(render, names, chunksize=4)
    if not only:
        out = ROOT / "src/ReplicatedStorage/Modules/HudArt"; per = 21
        for f in out.glob("Cores*.luau"): f.unlink()
        for k in range(0, len(got), per):
            part = got[k:k + per]; data = b"".join(p.tobytes() + i.tobytes() for _, (i, p) in part)
            (out / ("Cores%d.luau" % (k // per + 1))).write_text("--!strict\n-- Ícones coloridos dos golpes, desenhados por tools/hud/icones_cor.py (não edite à mão)\nreturn {\n\tSize = %d,\n\tColors = %d,\n\tNames = { %s },\n\tData = \"%s\",\n}\n" % (SIDE, COLORS, ", ".join('"%s"' % n for n, _ in part), base64.b64encode(data).decode()))
        print(len(got), "ícones em", -(-len(got) // per), "folhas")
    shot = [a for a in sys.argv[1:] if a.endswith(".png")]
    if shot:
        z, cols = 128, 15; sheet = Image.new("RGB", (cols * z, -(-len(got) // cols) * z), (52, 56, 66))
        for n, (_, (i, p)) in enumerate(got): rgb = p[i & 63]; al = (i >> 6).astype(np.uint8) * 85; sheet.paste(Image.fromarray(rgb).resize((z, z), Image.LANCZOS), (n % cols * z, n // cols * z), Image.fromarray(al).resize((z, z)))
        sheet.save(shot[0])
if __name__ == "__main__": main()
