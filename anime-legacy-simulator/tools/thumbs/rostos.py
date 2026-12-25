"""Rostos desenhados para as thumbnails (o rosto no jogo é o do avatar de cada jogador). Imagem com transparência, enrolada na frente da cabeça."""
from PIL import Image, ImageDraw
import math
N = 1024; K = 2 # desenha no dobro e reduz
def arc(cx, cy, rx, ry, a0, a1, n=40): return [(cx + rx * math.cos(math.radians(a0 + (a1 - a0) * i / n)), cy + ry * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]
def bez(p, q, r, n=30): return [((1 - t) ** 2 * p[0] + 2 * t * (1 - t) * q[0] + t * t * r[0], (1 - t) ** 2 * p[1] + 2 * t * (1 - t) * q[1] + t * t * r[1]) for t in (i / n for i in range(n + 1))]
INK = (22, 16, 24, 255)

def eye(img, side, mood, iris):
    """side = -1 (esquerda da imagem) ou 1. Contorno do olho por pontos, íris recortada nele."""
    cx, cy = 512 + side * 185, 505
    w, h = {"bravo": (108, 78), "susto": (112, 128), "feliz": (104, 104), "confiante": (110, 74)}[mood]
    inner, outer = cx - side * w, cx + side * w
    tilt = {"bravo": 34, "susto": 0, "feliz": -8, "confiante": 22}[mood] # o canto de dentro desce
    top = bez((inner, cy + tilt), (cx - side * w * .1, cy - h * 1.75 + tilt * .5), (outer, cy - tilt)); low = bez((outer, cy - tilt), (cx + side * w * .15, cy + h * 1.5), (inner, cy + tilt))
    S = lambda pts: [(x * K, y * K) for x, y in pts]
    mask = Image.new("L", img.size, 0); ImageDraw.Draw(mask).polygon(S(top + low), fill=255)
    lay = Image.new("RGBA", img.size, (250, 250, 255, 255)); d = ImageDraw.Draw(lay)
    r = {"bravo": 62, "susto": 44, "feliz": 74, "confiante": 62}[mood]; ix, iy = cx - side * (10 if mood != "susto" else 0), cy + (2 if mood != "susto" else 4)
    dark = tuple(int(c * .32) for c in iris) + (255,); light = tuple(int(c + (255 - c) * .45) for c in iris) + (255,)
    el = lambda x, y, a, b, f: d.ellipse([(x - a) * K, (y - b) * K, (x + a) * K, (y + b) * K], fill=f)
    el(ix, iy, r + 7, r * 1.16 + 7, INK); el(ix, iy, r, r * 1.16, dark)
    for i in range(24): el(ix, iy + r * (.1 + .5 * i / 24), r * (.94 - .5 * i / 24), r * (.95 - .55 * i / 24), tuple(int(dark[j] + (([*iris, 255][j] if i < 14 else light[j]) - dark[j]) * min(1, i / 14)) for j in range(3)) + (255,))
    el(ix, iy, r * .42, r * .52, INK)
    d.polygon(S(top + [(outer, cy - tilt - 6), *[(x, y + 22) for x, y in reversed(top)]]), fill=(170, 175, 205, 90) if False else (188, 194, 222, 255)) if mood != "susto" else None # sombra da pálpebra
    el(ix, iy, r + 7, r * 1.16 + 7, INK) if False else None
    el(ix - r * .36, iy - r * .42, r * .3, r * .34, (255, 255, 255, 255)); el(ix + r * .4, iy + r * .46, r * .14, r * .16, (255, 255, 255, 255))
    img.paste(lay, (0, 0), mask); d = ImageDraw.Draw(img)
    thick = 20
    d.polygon(S(top + [(x + side * 4, y - thick * (.35 + .9 * i / len(top))) for i, (x, y) in reversed(list(enumerate(top)))]), fill=INK)
    d.polygon(S([(outer - side * 14, cy - tilt - 22), (outer + side * 34, cy - tilt - 34), (outer - side * 2, cy - tilt + 10)]), fill=INK) # cílio
    d.line(S(low), fill=INK, width=7 * K, joint="curve")

def brow(img, side, mood, color):
    cx = 512 + side * 190; d = ImageDraw.Draw(img); S = lambda pts: [(x * K, y * K) for x, y in pts]
    a, b, bend = {"bravo": (430, 318, -10), "susto": (268, 312, -46), "feliz": (346, 356, -44), "confiante": (398, 330, -26)}[mood] # altura dentro, fora, curva
    if mood == "confiante" and side > 0: a, b = 372, 290
    p, r = (cx - side * 120, a), (cx + side * 124, b); up = bez(p, (cx, (a + b) / 2 + bend - 22), r); dn = bez((r[0], r[1] + 8), (cx, (a + b) / 2 + bend + 28), (p[0], p[1] + 42))
    d.polygon(S(up + dn), fill=color + (255,))

def mouth(img, kind):
    d = ImageDraw.Draw(img); S = lambda pts: [(x * K, y * K) for x, y in pts]
    if kind in ("grito", "riso", "susto"):
        w, top, h, sag = {"grito": (118, 682, 158, 18), "riso": (140, 690, 150, 34), "susto": (74, 700, 170, -34)}[kind]
        up = bez((512 - w, top), (512, top + sag * 2), (512 + w, top)); lo = bez((512 + w, top), (512 + (w * .55 if kind != "susto" else w * .9), top + h * 1.5), (512, top + h)) + bez((512, top + h), (512 - (w * .55 if kind != "susto" else w * .9), top + h * 1.5), (512 - w, top))
        mask = Image.new("L", img.size, 0); ImageDraw.Draw(mask).polygon(S(up + lo), fill=255)
        lay = Image.new("RGBA", img.size, (92, 18, 30, 255)); e = ImageDraw.Draw(lay)
        e.ellipse([(512 - w * .7) * K, (top + h * .62) * K, (512 + w * .7) * K, (top + h * 1.5) * K], fill=(226, 92, 96, 255))
        e.polygon(S(up + [(512 + w, top + 40), (512, top + sag + 42), (512 - w, top + 40)]), fill=(255, 255, 255, 255))
        if kind == "grito": e.rectangle([(512 - w) * K, (top + h - 22) * K, (512 + w) * K, (top + h + 60) * K], fill=(255, 255, 255, 255))
        img.paste(lay, (0, 0), mask); d.line(S(up + lo + [up[0]]), fill=INK, width=12 * K, joint="curve")
    elif kind == "dentes": # sorriso cerrado de luta
        box = bez((392, 700), (512, 742), (640, 684)) + bez((640, 684), (636, 800), (512, 806)) + bez((512, 806), (404, 800), (392, 700)); d.polygon(S(box), fill=(255, 255, 255, 255))
        d.line(S(bez((400, 752), (512, 786), (636, 744))), fill=INK, width=6 * K)
        for x in (452, 512, 572): d.line(S([(x, 716), (x, 800)]), fill=INK, width=5 * K)
        d.line(S(box + [box[0]]), fill=INK, width=12 * K, joint="curve")
    else: # meio sorriso
        d.line(S(bez((430, 742), (540, 790), (630, 706))), fill=INK, width=16 * K, joint="curve"); d.line(S([(620, 690), (642, 722)]), fill=INK, width=12 * K)

def face(path, mood="bravo", mouth_kind="grito", iris=(60, 140, 255), hair=(30, 26, 34), eyes=True, brows=True, sweat=False):
    img = Image.new("RGBA", (N * K, N * K), (0, 0, 0, 0))
    for s in (-1, 1):
        if eyes: eye(img, s, mood, iris)
        if brows: brow(img, s, mood, hair)
    mouth(img, mouth_kind)
    d = ImageDraw.Draw(img)
    if sweat:
        for x, y, r in ((826, 420, 30), (196, 330, 24)):
            pts = [(x, y - r * 2.4)] + arc(x, y, r, r * 1.1, -20, 200); d.polygon([(a * K, b * K) for a, b in pts], fill=(150, 214, 255, 255), outline=(40, 90, 150, 255), width=6 * K)
    img.resize((N, N), Image.LANCZOS).save(path)
