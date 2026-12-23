"""Desenha a arte original das barras de VIDA e STAMINA e grava em src/ReplicatedStorage/Modules/BarArt.
Uso: python tools/barras/desenhar.py [pasta_para_png]
Tudo é desenhado por conta (formas + relevo iluminado); não usa nenhuma imagem de fora."""
import base64, math, pathlib, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

W, H, K = 640, 164, 4  # tamanho final e quantas vezes maior se desenha
ROOT = pathlib.Path(__file__).resolve().parents[2]
rng = np.random.default_rng(7)
CY = 82
GOLD, IRON, DARK = (206, 154, 62), (92, 84, 88), (44, 38, 42)


def grain(shape, *sizes):
    out = np.zeros(shape)
    for s in sizes:
        n = nd.gaussian_filter(rng.standard_normal(shape), s)
        out += n / n.std()
    return out / len(sizes)


NOISE = grain((H * K, W * K), 1.5, 6, 20)


class Art:
    def __init__(self, w=W, h=H):
        self.w, self.h = w, h
        self.rgb = np.zeros((h * K, w * K, 3))
        self.a = np.zeros((h * K, w * K))

    def mask(self, draw):
        im = Image.new("L", (self.w * K, self.h * K), 0)
        draw(ImageDraw.Draw(im))
        return np.asarray(im) > 127

    def over(self, rgb, alpha):
        alpha = np.clip(alpha, 0, 1)
        total = alpha + self.a * (1 - alpha)
        safe = np.maximum(total, 1e-6)[..., None]
        self.rgb = (np.asarray(rgb) * alpha[..., None] + self.rgb * (self.a * (1 - alpha))[..., None]) / safe
        self.a = total

    def glow(self, mask, color, radius, power):
        self.over(np.array(color, float), np.clip(nd.gaussian_filter(mask.astype(float), radius * K) * power, 0, 1))

    def plate(self, mask, color, bevel=2.0, rough=0.10, spec=0.7, shadow=2.0, dome=False, flat=0.0):
        """peça de metal em relevo: a altura vem da distância até a borda; luz de cima e da esquerda"""
        if shadow:
            s = nd.gaussian_filter(np.roll(mask, int(shadow * K * 0.6), 0).astype(float), shadow * K * 0.6)
            self.over((8, 5, 8), s * 0.75)
        d = nd.distance_transform_edt(mask) / K
        t = np.clip(d / bevel, 0, 1)
        height = (np.sqrt(np.clip(1 - (1 - t) ** 2, 0, 1)) if dome else t * t * (3 - 2 * t)) * bevel
        height = nd.gaussian_filter(height, 0.35 * K) + NOISE[: self.h * K, : self.w * K] * rough * 0.35
        gy, gx = np.gradient(height * K)
        nz = 1 / np.sqrt(gx ** 2 + gy ** 2 + 1)
        nx, ny = -gx * nz, -gy * nz
        lx, ly, lz = -0.42, -0.68, 0.6
        diff = np.clip(nx * lx + ny * ly + nz * lz, 0, 1) ** 1.25
        half = np.array([lx, ly, lz + 1]) / np.linalg.norm([lx, ly, lz + 1])
        sp = np.clip(nx * half[0] + ny * half[1] + nz * half[2], 0, 1) ** 26
        shade = 0.26 + 1.22 * diff + NOISE[: self.h * K, : self.w * K] * rough * 0.5 + flat
        c = np.array(color, float)
        out = c * shade[..., None] + np.array([255, 240, 214]) * (sp * spec)[..., None]
        edge = np.clip(d / 0.55, 0, 1)[..., None]  # contorno escuro bem fino
        self.over(np.clip(out * (0.3 + 0.7 * edge), 0, 255), nd.gaussian_filter(mask.astype(float), 0.4))

    def gem(self, cx, cy, rx, ry, color, sides=4, shine=1.0):
        """pedra lapidada: cada face com um tom"""
        pts = [(cx + rx * math.sin(i / sides * math.tau), cy - ry * math.cos(i / sides * math.tau)) for i in range(sides)]
        c = np.array(color, float)
        m = self.mask(lambda d: d.polygon([(x * K, y * K) for x, y in pts], fill=255))
        self.glow(m, color, 2.4, 0.9 * shine)
        for i in range(sides):
            a, b = pts[i], pts[(i + 1) % sides]
            light = 0.62 + 0.5 * max(0, -math.sin((i + 0.5) / sides * math.tau) * -0.3 + math.cos((i + 0.5) / sides * math.tau))
            face = self.mask(lambda d: d.polygon([(x * K, y * K) for x, y in (a, b, (cx, cy))], fill=255))
            self.over(np.clip(c * light + 26 * light, 0, 255), nd.gaussian_filter(face.astype(float), 0.7))
        inner = self.mask(lambda d: d.polygon([((cx + (x - cx) * 0.45) * K, (cy + (y - cy) * 0.45) * K) for x, y in pts], fill=255))
        self.over(np.clip(c * 0.55 + 130, 0, 255), nd.gaussian_filter(inner.astype(float), 0.7 * K) * 0.9 * shine)

    def small(self):
        """reduz com média (sem serrilhado), respeitando a transparência"""
        a = self.a.reshape(self.h, K, self.w, K).mean((1, 3))
        rgb = (self.rgb * self.a[..., None]).reshape(self.h, K, self.w, K, 3).mean((1, 3)) / np.maximum(a, 1e-6)[..., None]
        return np.dstack([np.clip(rgb, 0, 255), np.clip(a * 255, 0, 255)]).round().astype(np.uint8)


def poly(d, pts, fill=255):
    d.polygon([(x * K, y * K) for x, y in pts], fill=fill)


def curve(points, n=14):
    """curva suave passando pelos pontos"""
    p = [points[0]] + list(points) + [points[-1]]
    out = []
    for i in range(1, len(p) - 2):
        a, b, c, e = map(np.array, (p[i - 1], p[i], p[i + 1], p[i + 2]))
        for t in np.linspace(0, 1, n, endpoint=False):
            out.append(tuple(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - e) * t * t + (3 * b - a - 3 * c + e) * t ** 3)))
    return out + [tuple(points[-1])]


def stroke(d, points, widths, fill=255):
    """traço que engrossa e afina"""
    pts = curve(points)
    ws = np.interp(np.linspace(0, 1, len(pts)), np.linspace(0, 1, len(widths)), widths)
    for (x0, y0), (x1, y1), r0, r1 in zip(pts, pts[1:], ws, ws[1:]):
        for t in np.linspace(0, 1, 7):
            x, y, r = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, (r0 + (r1 - r0) * t) / 2
            d.ellipse([(x - r) * K, (y - r) * K, (x + r) * K, (y + r) * K], fill=fill)


def disc(d, x, y, r, fill=255):
    d.ellipse([(x - r) * K, (y - r) * K, (x + r) * K, (y + r) * K], fill=fill)


def mirror(pts):
    return [(x, 2 * CY - y) for x, y in pts]


def lion(art, cx, cy, s, light):
    """leão de pé (original), montado com membros de grossura variável"""
    def P(*q):
        return [(cx + x * s, cy + y * s) for x, y in q]

    def body(d):
        stroke(d, P((3, -10), (4, 0), (5, 9), (3, 15)), [15 * s, 14 * s, 11 * s, 12 * s])  # tronco
        stroke(d, P((5, 14), (9, 20), (6, 26), (9, 31), (6, 33)), [11 * s, 9 * s, 5 * s, 4 * s, 4.4 * s])  # perna de trás
        stroke(d, P((1, 14), (-6, 18), (-4, 25), (-9, 27), (-12, 28)), [11 * s, 8 * s, 5 * s, 4 * s, 4 * s])  # perna da frente
        stroke(d, P((0, -5), (-8, -6), (-14, -12), (-17, -13)), [8 * s, 6 * s, 4.4 * s, 4.6 * s])  # braço de cima
        stroke(d, P((0, 2), (-8, 5), (-14, 1), (-18, 2)), [8 * s, 6 * s, 4.4 * s, 4.6 * s])  # braço de baixo
        for x, y, a in ((-17, -13, 205), (-18, 2, 180), (-12, 28, 175), (6, 33, 175)):  # garras
            for k in (-34, 0, 34):
                t = math.radians(a + k)
                stroke(d, P((x, y), (x + 5.2 * math.cos(t), y - 5.2 * math.sin(t) * 0.9)), [2.6 * s, 0.7 * s])
        stroke(d, P((8, 12), (17, 14), (20, 5), (15, -3), (18, -11), (24, -13)), [4 * s, 3 * s, 2.6 * s, 2.6 * s, 3 * s, 1 * s])  # cauda
        for q in ((24, -20), (27, -9), (19, -19)):
            stroke(d, P((17.5, -9), ((17.5 + q[0]) / 2 + 1, (-9 + q[1]) / 2), q), [2.2 * s, 4.2 * s, 0.6 * s])

    def mane(d):
        for i in range(15):  # juba em mechas
            t = math.radians(-118 + i * 19.5)
            r = 13 + (i % 3) * 1.8
            x0, y0 = 1, -18
            stroke(d, P((x0 + 4 * math.cos(t), y0 + 4 * math.sin(t)), (x0 + 9 * math.cos(t + .12), y0 + 9 * math.sin(t + .12)), (x0 + r * math.cos(t + .42), y0 + r * math.sin(t + .42))), [6 * s, 5 * s, 0.8 * s])

    def head(d):
        disc(d, cx - 1 * s, cy - 20 * s, 6.6 * s)
        stroke(d, P((-3, -21), (-8, -20), (-12, -19)), [9 * s, 7 * s, 5 * s])  # focinho
        stroke(d, P((-3, -15), (-7, -13), (-10, -13)), [5 * s, 3.4 * s, 2.4 * s])  # queixo: a boca fica aberta
        stroke(d, P((2, -25), (4, -29)), [4.6 * s, 2 * s])  # orelha

    art.plate(art.mask(body), light, 3.2 * s, 0.08, 0.5, 1.6, dome=True)
    art.plate(art.mask(mane), tuple(c * 0.86 for c in light), 1.9 * s, 0.1, 0.4, 1.0, dome=True)
    art.plate(art.mask(head), light, 2.6 * s, 0.08, 0.5, 1.0, dome=True)
    eye = art.mask(lambda d: disc(d, cx - 5.2 * s, cy - 22 * s, 1.35 * s))
    art.glow(eye, (255, 40, 40), 1.6 * s, 2.2)
    art.over((255, 150, 130), eye.astype(float))


def boot(art, cx, cy, s, light):
    """bota com asas (original)"""
    def P(*q):
        return [(cx + x * s, cy + y * s) for x, y in q]

    shaft = curve(P((-9, -21), (-7, -10), (-9, 0), (-14, 9), (-24, 17), (-29, 21), (-29, 24), (-15, 25), (-8, 22), (2, 20), (11, 18), (12, 8), (7, -2), (7, -12), (9, -24)), 8)
    sole = curve(P((-30, 24), (-15, 26.5), (-7, 23.6), (1, 21.6), (12, 19.5), (13, 23), (3, 26), (0, 26), (-8, 28), (-16, 30.5), (-28, 28.5)), 6)
    cuff = curve(P((-11.5, -21), (0, -21.5), (10.5, -26), (10, -20.5), (0, -16), (-10, -15.6)), 6)
    art.plate(art.mask(lambda d: poly(d, shaft)), light, 5 * s, 0.1, 0.55, 1.8, dome=True)
    art.plate(art.mask(lambda d: poly(d, sole)), tuple(c * 0.75 for c in light), 1.6 * s, 0.1, 0.5, 1)
    art.plate(art.mask(lambda d: poly(d, cuff)), light, 1.8 * s, 0.08, 0.6, 1)
    for x0, y0, x1, y1 in ((-14, 9, -6, 15), (-9, 4, -1, 10), (-7, -2, 1, 3)):  # vincos do couro
        m = art.mask(lambda d: stroke(d, P((x0, y0), ((x0 + x1) / 2, (y0 + y1) / 2 - 1.5), (x1, y1)), [0.3 * s, 1 * s, 0.3 * s]))
        art.over((20, 40, 28), nd.gaussian_filter(m.astype(float), 0.3 * K) * 0.7)
    for i, (tx, ty) in enumerate(((33, -44), (33, -33), (30, -23), (25, -14), (19, -6))):  # penas, de cima para baixo
        root = (2 + i * 0.9, -1 + i * 1.5)
        mid = (root[0] * 0.5 + tx * 0.5 + 1.5, root[1] * 0.45 + ty * 0.55 + 6 - i * 0.6)
        art.plate(art.mask(lambda d: stroke(d, P(root, mid, (tx, ty)), [5 * s, 7.4 * s, 0.8 * s])), tuple(min(255, c * 1.12) for c in light), 2 * s, 0.06, 0.8, 1.1, dome=True)
    art.plate(art.mask(lambda d: stroke(d, P((-1, -6), (3, 1), (9, 6)), [3 * s, 6 * s, 3 * s])), light, 2 * s, 0.06, 0.7, 1, dome=True)


def spike(cx, cy, r0, r1, half, ang):
    """ponta em forma de seta na borda do escudo"""
    out = []
    for a, r in ((-half, r0), (-half * 0.32, r0 + (r1 - r0) * 0.42), (0, r1), (half * 0.32, r0 + (r1 - r0) * 0.42), (half, r0), (0, r0 - 7)):
        t = ang + a
        out.append((cx + r * math.cos(t), cy + r * math.sin(t)))
    return out


def ornate(kind):
    red = kind == "Vida"
    hot = (255, 40, 58) if red else (48, 226, 108)
    art = Art()
    ex, ey, er = 77, CY, 60
    x0, x1, half = 132, 566, 21.5  # janela da barra
    # luz colorida em volta de tudo
    body = art.mask(lambda d: (disc(d, ex, ey, er + 3), poly(d, [(110, CY - 34), (330, CY - 34), (600, CY - 26), (600, CY + 26), (330, CY + 34), (110, CY + 34)])))
    art.glow(body, hot, 6.5, 0.62)

    window = art.mask(lambda d: poly(d, [(x0 - 24, CY - half), (x1 - 14, CY - half), (x1, CY), (x1 - 14, CY + half), (x0 - 24, CY + half)]))
    rail = art.mask(lambda d: poly(d, [(100, CY - 31.5), (x1 + 2, CY - 31.5), (x1 + 18, CY - 14), (x1 + 18, CY + 14), (x1 + 2, CY + 31.5), (100, CY + 31.5)])) & ~window
    art.plate(rail, IRON, 3.2, 0.26, 0.35)
    inner = nd.binary_dilation(window, iterations=int(1.6 * K)) & ~window
    art.plate(inner, (120, 112, 116), 1.4, 0.2, 0.5, 0)

    # faixas de cima (runas) e de baixo (texto)
    for flip in (False, True):
        tall = lambda p: [(x, CY - (28 + (CY - y - 30) * 1.3 if CY - y > 28 else CY - y)) for x, y in p]  # faixa mais alta, para o texto caber
        side = (lambda p: mirror(tall(p))) if flip else tall
        band = curve(side([(112, CY - 27), (142, CY - 27), (152, CY - 30)]), 4) + side([(334, CY - 30), (372, CY - 30.5)]) + curve(side([(372, CY - 32), (352, CY - 40), (340, CY - 58), (335, CY - 66), (330, CY - 58), (322, CY - 52), (312, CY - 50.5)]), 8) + curve(side([(200, CY - 50.5), (150, CY - 51), (124, CY - 60), (108, CY - 62)]), 8)
        outer = art.mask(lambda d: poly(d, band))
        art.plate(outer, GOLD, 2.6, 0.16, 0.95)
        slab = curve(side([(148, CY - 47), (156, CY - 44.5), (164, CY - 34), (170, CY - 32.5)]), 6) + side([(318, CY - 32.5), (324, CY - 40), (318, CY - 47.5)])
        art.plate(art.mask(lambda d: poly(d, slab)), DARK, 1.6, 0.2, 0.2, 0, flat=0.1)
        gy = (CY - 45) if not flip else CY + 45
        art.plate(art.mask(lambda d: poly(d, [(335 + 11 * math.sin(i * math.tau / 6), gy - 12 * math.cos(i * math.tau / 6)) for i in range(6)])), GOLD, 2.4, 0.12, 0.9, 1.2)
        art.gem(335, gy, 6.6, 7.6, (40, 110, 255), 6)
    # runas inventadas, gravadas em ouro
    x = 176
    rr = np.random.default_rng(3 if red else 5)
    for i in range(11):
        if i in (2, 6, 9):
            x += 7
        marks = [[(0, 0), (0, 10)]] + [[(0, a), (5, a + b)] for a, b in zip(rr.choice([0, 2.5, 5, 7.5], 2, False), rr.choice([-2.5, 2.5, 3.5], 2))]
        if rr.random() < 0.4:
            marks.append([(5, 0), (5, 10)])
        m = art.mask(lambda d: [stroke(d, [(x + a[0], CY - 47 + 1.25 * min(10, max(0, a[1]))), (x + b[0], CY - 47 + 1.25 * min(10, max(0, b[1])))], [1.5, 1.2]) for a, b in marks])
        art.over((255, 206, 112), nd.gaussian_filter(m.astype(float), 0.3 * K))
        art.glow(m, (255, 170, 60), 1.2, 0.5)
        x += 9.6

    # ponta direita: asas de ferro, filete de ouro, pedra e cristal
    ce = 594
    crystal = [(ce + 5, CY - 8), (ce + 24, CY - 9), (ce + 40, CY), (ce + 24, CY + 9), (ce + 5, CY + 8)]
    m = art.mask(lambda d: poly(d, crystal))
    art.glow(m, hot, 5, 1.1)
    for tri, k in (([crystal[0], crystal[1], (ce + 20, CY - 1), (ce + 5, CY - 1)], 1.0), ([crystal[1], crystal[2], (ce + 20, CY - 1)], 0.82), ([crystal[2], crystal[3], (ce + 20, CY - 1)], 0.55), ([crystal[3], crystal[4], (ce + 5, CY - 1), (ce + 20, CY - 1)], 0.7)):
        f = art.mask(lambda d: poly(d, tri))
        art.over(np.clip(np.array(hot) * 0.5 + 170 * k, 0, 255), nd.gaussian_filter(f.astype(float), 0.8))
    for flip in (False, True):
        side = mirror if flip else (lambda p: p)
        wing = curve(side([(x1 - 40, CY - 30), (x1 - 26, CY - 35), (x1 - 12, CY - 37), (x1 + 3, CY - 42), (x1 + 8, CY - 58)]), 7) + curve(side([(x1 + 8, CY - 58), (x1 + 19, CY - 44), (x1 + 21, CY - 29)]), 7) + \
            curve(side([(x1 + 21, CY - 29), (x1 + 30, CY - 30), (x1 + 35, CY - 37)]), 5) + curve(side([(x1 + 35, CY - 37), (x1 + 45, CY - 25), (x1 + 44, CY - 12), (x1 + 34, CY - 4)]), 7) + side([(x1 + 10, CY), (x1 + 2, CY - 16), (x1 - 10, CY - 26)])
        art.plate(art.mask(lambda d: poly(d, wing)) & ~window, (84, 78, 84), 4, 0.2, 0.45)
        trim = art.mask(lambda d: (stroke(d, side([(x1 - 40, CY - 34), (x1 - 22, CY - 30), (x1 - 2, CY - 31), (x1 + 6, CY - 40)]), [1.5, 4.4, 3.6, 1]), stroke(d, side([(x1 + 2, CY - 34), (x1 + 10, CY - 18), (x1 + 24, CY - 9)]), [2, 4, 3.4]), poly(d, side([(x1 - 46, CY - 33), (x1 - 26, CY - 45), (x1 - 30, CY - 31)]))))
        art.plate(trim & ~window, GOLD, 1.9, 0.12, 0.9, 1.2)
    art.plate(art.mask(lambda d: poly(d, [(ce - 26, CY), (ce - 13, CY - 7), (ce - 7, CY - 21), (ce - 1, CY - 7), (ce + 12, CY), (ce - 1, CY + 7), (ce - 7, CY + 21), (ce - 13, CY + 7)])), GOLD, 3, 0.1, 0.95)
    art.gem(ce - 7, CY, 8.5, 10.5, (255, 150, 110) if red else (70, 235, 130))

    # escudo redondo
    ring = art.mask(lambda d: (disc(d, ex, ey, er), disc(d, ex, ey, er - 13, 0)))
    art.plate(ring, IRON, 5, 0.26, 0.4)
    back = art.mask(lambda d: disc(d, ex, ey, er - 12))
    art.plate(back, (52, 42, 46) if red else (34, 46, 40), 7, 0.2, 0.15, 0, flat=-0.1)
    lit = nd.gaussian_filter((back & ~art.mask(lambda d: disc(d, ex, ey, er - 20))).astype(float), 3 * K) * back
    art.over(hot, lit * (0.75 if red else 0.35))
    art.plate(art.mask(lambda d: (disc(d, ex, ey, er - 9.5), disc(d, ex, ey, er - 14, 0))), GOLD, 2, 0.1, 0.95, 1.4)
    points = art.mask(lambda d: [poly(d, spike(ex, ey, er - 9, er + 17, 0.34, a * math.pi / 2)) for a in range(4)])
    art.plate(points, GOLD, 3, 0.12, 0.95)
    if red:
        shield = curve([(ex, ey - 47), (ex + 16, ey - 39), (ex + 37, ey - 37)], 8) + curve([(ex + 37, ey - 37), (ex + 35, ey - 6), (ex + 24, ey + 24), (ex, ey + 48)], 8) + curve([(ex, ey + 48), (ex - 24, ey + 24), (ex - 35, ey - 6), (ex - 37, ey - 37)], 8) + curve([(ex - 37, ey - 37), (ex - 16, ey - 39), (ex, ey - 47)], 8)
        art.plate(art.mask(lambda d: poly(d, shield)), (128, 116, 120), 5, 0.2, 0.55, 3)
        field = [(ex + (x - ex) * 0.83, ey + (y - ey) * 0.83) for x, y in shield]
        art.plate(art.mask(lambda d: poly(d, field)), (58, 46, 50), 2, 0.2, 0.2, 0)
        lion(art, ex - 1, ey - 3, 1.0, (206, 176, 160))
        gems = ((0, 1), (2, 1), (1, 0))
    else:
        art.plate(art.mask(lambda d: (disc(d, ex, ey, 38), disc(d, ex, ey, 35, 0))), (120, 176, 140), 1.5, 0.1, 0.5, 1)
        b = art.mask(lambda d: disc(d, ex, ey, 24))
        art.glow(b, hot, 9, 0.35)
        boot(art, ex + 1, ey + 5, 0.98, (150, 206, 168))
        gems = ((0, 1), (1, 1), (2, 1), (3, 1))
    for a, on in gems:
        t = a * math.pi / 2
        r = er + 1.5 if on else 42
        art.gem(ex + r * math.cos(t), ey + r * math.sin(t), 4.6 if a % 2 else 7, 7 if a % 2 else 4.6, hot)
    hole = window & ~art.mask(lambda d: (disc(d, ex, ey, er), poly(d, spike(ex, ey, er - 9, er + 17, 0.34, 0))))
    art.rgb[hole], art.a[hole] = 0, 0
    return art.small()


def liquid(kind):
    """energia que se repete sem emenda na horizontal: a barra a faz correr devagar"""
    w, h = 320, 48
    red = kind == "Vida"
    dark, mid, hot = ((70, 0, 18), (206, 0, 40), (255, 96, 122)) if red else ((0, 38, 18), (4, 150, 50), (120, 255, 150))
    y, x = np.mgrid[0:h, 0:w]
    u, v = x / w * math.tau, y / h
    flow = np.zeros((h, w))
    for k, amp, ph, y0, thin in ((1, .22, 0, .5, 13), (2, .16, 1.4, .62, 17), (1, .28, 3.1, .42, 20), (3, .1, 2.2, .3, 22)):
        line = y0 + amp * np.sin(u * k + ph) + 0.05 * np.sin(u * (k + 2) + ph * 2)
        flow += np.exp(-np.abs(v - line) * thin) * 0.55
    n = nd.gaussian_filter(np.random.default_rng(2).standard_normal((h, w)), (5, 11), mode="wrap")
    base = np.clip(0.36 + n / n.std() * 0.2 + flow * 0.45, 0, 1) ** 1.25
    rim = np.clip(np.exp(-v * h / 4.2) + np.exp(-(1 - v) * h / 4.2), 0, 1)
    c = np.array(dark) * (1 - base)[..., None] + np.array(mid) * base[..., None]
    k = np.clip(flow ** 1.6 * 0.38 + rim * 0.8, 0, 1)[..., None]
    c = c * (1 - k) + np.array(hot) * k
    gloss = np.exp(-((v - 0.2) / 0.075) ** 2)[..., None] * 0.13
    c = c * (1 - gloss) + 255 * gloss
    r = np.random.default_rng(11 if red else 12)
    for _ in range(22 if red else 34):
        bx, by, rad = r.uniform(0, w), r.uniform(7, h - 6), r.choice([1.2, 1.8, 2.6, 4.2], p=[.4, .3, .2, .1])
        dx = np.abs(x - bx)
        dx = np.minimum(dx, w - dx)
        d = np.hypot(dx, y - by)
        if red:  # bolha: anel fino e um brilho
            m = np.exp(-((d - rad) / 0.6) ** 2) * 0.8 + np.exp(-(np.hypot(dx - rad * .3, y - by + rad * .4) / 0.7) ** 2) * 0.7
        else:  # centelha: ponto forte com auréola
            m = np.exp(-(d / (0.55 * rad)) ** 2) + np.exp(-d / (1.3 * rad)) * 0.5
        m = np.clip(m, 0, 1)[..., None]
        c = c * (1 - m) + np.array((255, 214, 220) if red else (236, 255, 220)) * m
    return np.dstack([np.clip(c, 0, 255), np.full((h, w), 255)]).round().astype(np.uint8)


def cap():
    """ponta curva e brilhante da energia (branca: a barra pinta)"""
    w, h = 24, 48
    y, x = np.mgrid[0:h, 0:w]
    edge = 12 + 5.5 * np.cos((y / (h - 1) - 0.5) * math.pi) - 3
    a = np.where(x <= edge, np.exp(-(edge - x) / 3.4), np.exp(-(x - edge) / 1.5))
    return np.dstack([np.full((h, w, 3), 255), np.clip(a * 255, 0, 255)]).round().astype(np.uint8)


def save(name, px):
    h, w = px.shape[:2]
    im = Image.fromarray(px, "RGBA").quantize(255, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.NONE)
    # paleta própria (k-médias) porque a do PIL perde os tons escuros
    flat = px.reshape(-1, 4).astype(float)
    flat[flat[:, 3] < 3] = 0
    from scipy.cluster.vq import kmeans2
    pick = flat[np.random.default_rng(1).choice(len(flat), min(len(flat), 26000), False)]
    pal, _ = kmeans2(pick, np.array(im.getpalette("RGBA"), float).reshape(-1, 4)[:255], iter=14, minit="matrix")
    pal = np.vstack([np.nan_to_num(pal), [0, 0, 0, 0]]).round().clip(0, 255)
    from scipy.spatial import cKDTree
    idx = cKDTree(pal).query(flat)[1].astype(np.uint8)
    data = np.array([w, h, len(pal)], "<u2").tobytes() + pal.astype(np.uint8).tobytes() + idx.tobytes()
    out = ROOT / "src/ReplicatedStorage/Modules/BarArt" / f"{name}.luau"
    out.parent.mkdir(exist_ok=True)
    out.write_text(f"--!strict\n-- {name} (ModuleScript) — ReplicatedStorage > Modules > BarArt\n-- Desenho original ({w}x{h}), gerado por tools/barras/desenhar.py. Não edite à mão: quem lê é o módulo StatusBars.\n\nreturn \"{base64.b64encode(data).decode()}\"\n")
    print(name, w, h, round(out.stat().st_size / 1024), "KB")
    return Image.fromarray(pal.astype(np.uint8)[idx].reshape(h, w, 4), "RGBA")


def make(kind):
    return save("Moldura" + kind, ornate(kind)), save("Energia" + kind, liquid(kind))


if __name__ == "__main__":
    from concurrent.futures import ProcessPoolExecutor
    kinds = ("Vida", "Stamina")
    with ProcessPoolExecutor(2) as pool:
        frames = list(pool.map(make, kinds))
    tip = save("Ponta", cap())
    sheet = Image.new("RGBA", (W * 2, H * 4), (70, 72, 76, 255))
    for row, (frame, fluid) in enumerate(frames):
        full = Image.new("RGBA", (W, H))
        full.paste((22, 4, 8, 255) if row == 0 else (4, 18, 9, 255), (112, CY - 24, 566, CY + 24))
        fill = 300 if row == 0 else 210
        for x in range(0, fill, 320):
            full.paste(fluid.crop((0, 0, min(320, fill - x), 48)), (124 + x, CY - 24))
        full.alpha_composite(tip, (124 + fill - 14, CY - 24))
        full.alpha_composite(frame)
        big = full.resize((W * 2, H * 2), Image.LANCZOS)
        sheet.alpha_composite(big, (0, row * H * 2))
    if len(sys.argv) > 1:
        sheet.save(pathlib.Path(sys.argv[1]) / "barras.png")
