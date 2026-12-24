"""Traços originais (caneta e formas) dos golpes do Colosso e das artes. Quem usa: tools/hud/desenhar.py."""
import base64, math, pathlib, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.cluster.vq import kmeans2
from scipy.spatial import cKDTree

N, K = 72, 8
R = N * K
ROOT = pathlib.Path(__file__).resolve().parents[2]
LIGHT, GOLD = (255, 246, 214), (255, 196, 92)


def pt(x, y):  # -1..1, y para cima
    return ((x * .5 + .5) * R, (.5 - y * .5) * R)


class Pen:
    def __init__(self):
        self.im = Image.new("L", (R, R), 0)
        self.d = ImageDraw.Draw(self.im)

    def poly(self, *p, fill=255): self.d.polygon([pt(*q) for q in p], fill=fill)
    def disc(self, x, y, r, fill=255): a, b = pt(x - r, y + r), pt(x + r, y - r); self.d.ellipse([a, b], fill=fill)
    def ring(self, x, y, r, w): self.disc(x, y, r); self.disc(x, y, r - w, 0)

    def stroke(self, pts, w0, w1=None):  # traço de pincel: largura muda de w0 a w1
        w1 = w0 if w1 is None else w1
        for i in range(len(pts) - 1):
            (x0, y0), (x1, y1) = pts[i], pts[i + 1]
            for s in range(24):
                t = s / 24; k = (i + t) / (len(pts) - 1); self.disc(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, (w0 + (w1 - w0) * k) / 2)

    def arc(self, x, y, r, a0, a1, w):  # lua crescente: grossa no meio, ponta nas duas pontas
        for i in range(121):
            t = i / 120; a = math.radians(a0 + (a1 - a0) * t); self.disc(x + r * math.cos(a), y + r * math.sin(a), max(.004, w / 2 * math.sin(math.pi * t) ** .7))

    def flame(self, x, y, h, w, lean=0):
        left = [(x + lean * t * t - w * math.sin(math.pi * min(1, t * .9 + .12)) ** 1.1 * (1 - t) ** .55 + .06 * h * math.sin(t * 7), y + h * t) for t in np.linspace(0, 1, 24)]
        right = [(x + lean * t * t + w * math.sin(math.pi * min(1, t * .9 + .12)) ** 1.1 * (1 - t) ** .55 + .06 * h * math.sin(t * 7), y + h * t) for t in np.linspace(1, 0, 24)]
        self.poly(*left, *right)

    def sword(self, x, y, a, size=1.):  # ponta para o ângulo `a`; x, y = guarda
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a)); t = lambda u, v: (x + (u * c - v * s) * size, y + (u * s + v * c) * size)
        self.poly(t(.06, .075), t(.95, .06), t(1.14, -.05), t(.95, -.07), t(.06, -.075)); self.poly(t(-.02, .2), t(.06, .2), t(.06, -.2), t(-.02, -.2)); self.poly(t(-.4, .05), t(-.02, .05), t(-.02, -.05), t(-.4, -.05))


def muralha(p):
    for x, h in ((-.5, .85), (0, 1.15), (.5, .85)): p.flame(x, -.42, h, .27)
    p.poly((-.78, -.44), (.78, -.44), (.7, -.58), (-.7, -.58))
def mare(p):
    p.arc(0, -.62, .42, 15, 165, .16); p.arc(0, -.62, .74, 18, 162, .18)
    for a in (40, 90, 140): p.flame(.74 * math.cos(math.radians(a)), -.62 + .8 * math.sin(math.radians(a)), .5, .14, .3 * math.cos(math.radians(a)))
def queda(p):
    for x, y, r in ((-.3, -.32, .2), (.24, -.1, .31)):
        p.stroke([(x + r * .5, y + r * .5), (x + r * .5 + .42, y + r * .5 + .62)], r * 1.4, .01); p.disc(x, y, r); p.disc(x + r * .3, y - r * .2, r * .22, 60); p.disc(x - r * .35, y + r * .25, r * .16, 60)
def espelho(p):
    p.poly((0, .74), (.56, .46), (.46, -.26), (0, -.74), (-.46, -.26), (-.56, .46)); p.poly((0, .52), (.36, .32), (.3, -.18), (0, -.5), (-.3, -.18), (-.36, .32), fill=0); p.poly((.1, .4), (-.2, -.02), (-.02, -.02), (-.1, -.38), (.2, .06), (.02, .06))
def sombras(p):
    for x, y, s, f in ((-.4, -.08, .72, 120), (.42, -.08, .72, 120), (0, 0, 1, 255)):
        p.disc(x, y + .34 * s, .19 * s + .04, 0); p.poly((x - .4 * s, y - .62 * s), (x - .27 * s, y + .14 * s), (x + .27 * s, y + .14 * s), (x + .4 * s, y - .62 * s), fill=0)
        p.disc(x, y + .34 * s, .19 * s, f); p.poly((x - .34 * s, y - .6 * s), (x - .22 * s, y + .1 * s), (x + .22 * s, y + .1 * s), (x + .34 * s, y - .6 * s), (x + .1 * s, y - .46 * s), (x, y - .6 * s), (x - .1 * s, y - .46 * s), fill=f)
def olhar(p):
    up = [(x, .5 * math.cos(x * math.pi / 1.62)) for x in np.linspace(-.8, .8, 40)]; p.poly(*up, *[(x, -y) for x, y in reversed(up)]); up = [(x * .86, y * .8) for x, y in up]; p.poly(*up, *[(x, -y) for x, y in reversed(up)], fill=0)
    p.disc(0, 0, .33); p.disc(.1, .06, .25, 0); p.disc(-.02, -.02, .07)
    for a in range(0, 360, 60): p.disc(.66 * math.cos(math.radians(a + 90)), .72 * math.sin(math.radians(a + 90)), .055)
def dreno(p):
    for k in range(3): p.stroke([((.12 + .62 * t) * math.cos(t * 3.6 + k * 2.094), (.12 + .62 * t) * math.sin(t * 3.6 + k * 2.094)) for t in np.linspace(0, 1, 16)], .2, .03)
    p.disc(0, 0, .17)
def colossal(p): p.arc(-.1, -.2, .72, -25, 150, .3); p.sword(-.55, -.5, 42, .95)
def terra(p):
    p.sword(0, .34, -90, .74)
    for s in (-1, 1): p.stroke([(0, -.42), (s * .3, -.36), (s * .46, -.52), (s * .8, -.44)], .12, .03); p.poly((s * .3, -.3), (s * .52, .1), (s * .6, -.34)); p.poly((s * .66, -.34), (s * .84, -.02), (s * .86, -.38))
def horizontal(p): p.arc(-.5, 0, 1.05, -42, 42, .26); [p.stroke([(-.75, y), (.2, y)], .02, .1) for y in (.32, 0, -.32)]
def vertical(p): p.arc(-.75, .05, 1.05, -44, 44, .24); p.sword(-.18, .5, -90, .95)
def investida(p):
    for x in (-.62, -.22): p.poly((x, .5), (x + .16, .5), (x + .5, 0), (x + .16, -.5), (x, -.5), (x + .3, 0))
    p.poly((.2, .56), (.8, 0), (.2, -.56), (.42, 0))
def supremo(p):
    p.sword(-.36, -.46, 56, .95); q = Pen(); q.sword(.36, -.46, 124, .95); p.im.paste(255, mask=q.im); p.poly((-.4, .5), (-.5, .86), (-.2, .68), (0, .94), (.2, .68), (.5, .86), (.4, .5))


ICONS = [("Muralha", muralha, (74, 60, 190)), ("Mare", mare, (110, 48, 170)), ("Queda", queda, (150, 66, 36)), ("Espelho", espelho, (36, 92, 170)), ("Sombras", sombras, (50, 40, 110)), ("Olhar", olhar, (126, 40, 150)), ("Dreno", dreno, (40, 100, 150)),
         ("CorteColossal", colossal, (46, 76, 180)), ("ImpactoTerrestre", terra, (130, 86, 40)), ("CorteHorizontal", horizontal, (30, 110, 160)), ("CorteVertical", vertical, (80, 64, 180)), ("Investida", investida, (160, 100, 30)), ("GolpeSupremo", supremo, (150, 116, 40))]
