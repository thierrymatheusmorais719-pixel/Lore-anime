"""Desenha o líquido original das barras de VIDA e ENERGIA e grava em src/ReplicatedStorage/Modules/BarArt.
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


if __name__ == "__main__":
    for kind in ("Vida", "Stamina"):
        im = save("Energia" + kind, liquid(kind))
        if len(sys.argv) > 1:
            im.save(pathlib.Path(sys.argv[1]) / f"energia{kind}.png")
