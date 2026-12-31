"""Desenhos 2D da cena do Shinra Banshoman (desenho próprio): o sorriso aceso, os quadros de tinta e a divisa da tela dividida.
Os três rostos NÃO são desenho: são os modelos do Roblox filmados de perto (TelaBansho).
Uso: python tools/shinra/desenhos.py [folha.png]   -> escreve src/ReplicatedStorage/Modules/ArteBansho/*.luau (paleta + corridas de cor)"""
import base64, math, pathlib, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
ROOT = pathlib.Path(__file__).resolve().parents[2]
Z = 4 # desenha 4x maior e reduz
INK = (14, 10, 16)

def curve(pts, closed=False, n=14): # curva suave que passa por todos os pontos
    p = [np.array(q[:2], float) for q in pts]; out = []
    m = len(p); rng = range(m if closed else m - 1)
    g = (lambda i: p[i % m]) if closed else (lambda i: p[min(max(i, 0), m - 1)])
    for i in rng:
        a, b, c, d = g(i - 1), g(i), g(i + 1), g(i + 2)
        for t in np.linspace(0, 1, n, endpoint=False):
            out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    if not closed: out.append(p[-1])
    return out

class Tela:
    def __init__(s, w, h, bg=(0, 0, 0, 0)): s.w, s.h = w, h; s.im = Image.new("RGBA", (w * Z, h * Z), bg)
    def poly(s, pts, c, smooth=False, blur=0, clip=None, alpha=255):
        q = curve(pts, True) if smooth else pts
        m = Image.new("L", s.im.size, 0); ImageDraw.Draw(m).polygon([(x * Z, y * Z) for x, y in q], fill=alpha)
        return s.put(m, c, blur, clip)
    def put(s, m, c, blur=0, clip=None):
        if blur: m = m.filter(ImageFilter.GaussianBlur(blur * Z))
        if clip is not None: m = Image.fromarray((np.asarray(m, float) * np.asarray(clip, float) / 255).astype(np.uint8))
        lay = Image.new("RGBA", s.im.size, tuple(c) + (255,)); lay.putalpha(m); s.im = Image.alpha_composite(s.im, lay); return m
    def ell(s, x, y, rx, ry, c, blur=0, clip=None, alpha=255):
        return s.poly([(x + rx * math.cos(a), y + ry * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 60, endpoint=False)], c, blur=blur, clip=clip, alpha=alpha)
    def ink(s, pts, w=5, a=.1, b=.1, c=INK, clip=None): # traço de pincel: grosso no meio, fino nas pontas (a, b = largura das pontas)
        q = curve(pts); n = len(q); L, R = [], []
        for i, p in enumerate(q):
            t = i / (n - 1); d = q[min(i + 1, n - 1)] - q[max(i - 1, 0)]; d = d / (np.hypot(*d) + 1e-6)
            k = w / 2 * (min(1, a + (1 - a) * t / .35) if t < .35 else min(1, b + (1 - b) * (1 - t) / .45)); o = np.array([-d[1], d[0]]) * k; L.append(p + o); R.append(p - o)
        return s.poly(L + R[::-1], c, clip=clip)
    def done(s): return s.im.resize((s.w, s.h), Image.LANCZOS)

def sorriso(core, rim): # dois olhos e um sorriso acesos no preto
    w, h = 400, 224; t = Tela(w, h, (4, 3, 5, 255)); masks = []
    for k in (-1, 1):
        q = [(200 + k * x, y) for x, y in ((46, 78), (84, 74), (150, 40), (176, 14), (182, 44), (164, 80), (128, 98), (82, 100))]; m = Image.new("L", t.im.size, 0); ImageDraw.Draw(m).polygon([(x * Z, y * Z) for x, y in curve(q, True)], fill=255); masks.append(m)
    q = [(26, 112), (90, 150), (150, 166), (200, 169), (250, 166), (310, 150), (374, 112), (352, 152), (300, 194), (240, 212), (200, 215), (160, 212), (100, 194), (48, 152)]; m = Image.new("L", t.im.size, 0); ImageDraw.Draw(m).polygon([(x * Z, y * Z) for x, y in curve(q, True, 6)], fill=255); masks.append(m)
    a = np.max([np.asarray(m) for m in masks], 0); hh = a.shape[0] # serrilhado de fita velha: cada linha escorrega um pouco
    r = np.random.default_rng(8); cols = np.repeat(np.round(np.convolve(r.normal(0, 5, 101), [.5, .5], "same")).astype(int), Z * 4)[:a.shape[1]]
    a = np.stack([np.roll(a[:, i], cols[i] * Z // 2) for i in range(a.shape[1])], 1); m = Image.fromarray(a)
    t.put(m, rim, blur=9); t.put(m, rim, blur=4); t.put(m, tuple(int(v * .5 + 127) for v in rim), blur=1.4); t.put(m.filter(ImageFilter.MinFilter(9)), core, blur=.8)
    return t.done()

def tinta(k): # quadro de impacto: clarão rasgado em preto e branco
    w, h = 400, 224; t = Tela(w, h, ((8, 8, 10) if k == 1 else (246, 246, 248)) + (255,)); c = (246, 246, 248) if k == 1 else (8, 8, 10); r = np.random.default_rng(20 + k); cx, cy = (150, 96) if k == 1 else (252, 128)
    for i in range(46):
        a = i / 46 * 2 * math.pi + r.uniform(-.06, .06); b = r.uniform(.012, .06); d0, d1 = r.uniform(20, 90), 520; t.poly([(cx + math.cos(a) * d0, cy + math.sin(a) * d0)] + [(cx + math.cos(a + s * b) * d1, cy + math.sin(a + s * b) * d1) for s in (-1, 1)], c)
    t.poly([(cx + math.cos(a) * q, cy + math.sin(a) * q * .8) for a, q in zip(np.linspace(0, 2 * math.pi, 40, endpoint=False), np.tile([58, 24], 20) * r.uniform(.7, 1.3, 40))], c)
    for i in range(16): x, y = r.uniform(0, w), r.uniform(0, h); L = r.uniform(20, 90); t.ink([(x, y), (x + r.uniform(-4, 4), y + L)], r.uniform(2, 7), .05, .05, c)
    return t.done()
def risca(): # a divisa rasgada entre um rosto e outro
    t = Tela(40, 400); r = np.random.default_rng(4); t.poly([(16, -4), (24, -4), (24, 404), (16, 404)], (6, 5, 8))
    for _ in range(26): y, x = r.uniform(-20, 400), 20 + r.uniform(-9, 9); t.ink([(x, y), (x + r.uniform(-3, 3), y + r.uniform(30, 110))], r.uniform(3, 9), .05, .05, (6, 5, 8))
    return t.done()

ART = {"SorrisoRubro": lambda: sorriso((255, 252, 246), (230, 40, 24)), "SorrisoCiano": lambda: sorriso((248, 255, 252), (20, 170, 150)), "Tinta1": lambda: tinta(1), "Tinta2": lambda: tinta(2), "Risca": risca}
def pack(im, n=63): # paleta de 64 cores (com transparência) + corridas (cor, tamanho 1..255)
    a = np.asarray(im).astype(int); q = im.convert("RGB").quantize(n - 7, method=Image.MEDIANCUT, dither=Image.NONE); pal = np.array(q.getpalette()[:3 * (n - 7)]).reshape(-1, 3); pal = np.pad(pal, ((0, n - 7 - len(pal)), (0, 0)))
    ids = np.asarray(q).astype(int) + 1; al = a[..., 3]; ids[al < 24] = 0
    soft = (al >= 24) & (al < 232); lvl = np.clip(((al - 24) / 208 * 7).astype(int), 0, 6); ids[soft] = n - 6 + lvl[soft] # beirada: tinta com meia transparência
    colors = np.zeros((64, 4), np.uint8); colors[1:1 + n - 7, :3] = pal; colors[1:1 + n - 7, 3] = 255
    for i in range(7): colors[n - 6 + i] = (14, 10, 16, int(24 + (i + .5) / 7 * 208))
    out, f = [], ids.ravel(); i = 0; cut = np.flatnonzero(np.diff(f)) + 1; s = np.concatenate([[0], cut]); e = np.concatenate([cut, [len(f)]])
    for x, y in zip(s, e):
        L = y - x
        while L > 0: k = min(255, L); out += [f[x], k]; L -= k
    return colors, bytes(int(v) for v in out)
if __name__ == "__main__":
    dst = ROOT / "src/ReplicatedStorage/Modules/ArteBansho"; dst.mkdir(exist_ok=True); shots = []
    for name, f in ART.items():
        im = f(); shots.append((name, im)); colors, runs = pack(im); data = base64.b64encode(colors.tobytes() + runs).decode()
        (dst / (name + ".luau")).write_text('--!strict\n-- Desenho da cena do Shinra Banshoman, feito por tools/shinra/desenhos.py (não edite à mão)\nreturn { Wide = %d, High = %d, Data = "%s" }\n' % (*im.size, data)); print(name, im.size, len(data))
    if len(sys.argv) > 1:
        sh = Image.new("RGB", (860, 460), (250, 236, 60))
        for (n, im), p in zip(shots, [(0, 0), (405, 0), (0, 230), (405, 230), (815, 0)]): sh.paste(im, p, im)
        sh.save(sys.argv[1])
