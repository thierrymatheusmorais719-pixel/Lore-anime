"""Acabamento das thumbnails: neblina pela distância, brilho, cor, letras e logo por cima da imagem do Blender."""
import os, sys, math
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from scipy.ndimage import gaussian_filter, zoom
HERE = os.path.dirname(os.path.abspath(__file__))
def read(path):
    import OpenEXR
    ch = {p.name() + k: c for p in OpenEXR.File(path).parts for k, c in p.channels.items()}; rgb = next(np.asarray(v.pixels) for k, v in ch.items() if "Combined" in k); z = next(np.asarray(v.pixels) for k, v in ch.items() if "Depth" in k); return rgb[..., :3].astype(float), (z[..., 0] if z.ndim == 3 else z).astype(float)
def blur(x, s): # desfoque barato: reduz antes quando é grande
    k = max(1, int(s / 4)); h, w = x.shape[:2]
    if k == 1: return gaussian_filter(x, (s, s, 0))
    H, W = h // k * k, w // k * k; y = x[:H, :W].reshape(H // k, k, W // k, k, 3).mean((1, 3)); y = gaussian_filter(y, (s / k, s / k, 0)); im = [np.asarray(Image.fromarray(y[..., c].astype(np.float32), "F").resize((w, h), Image.BICUBIC)) for c in range(3)]; return np.stack(im, -1)
def grade(rgb, z, fog=None, exposure=1., bloom=.5, limit=1., sat=1.12, contrast=1.08, vignette=.35, tint_dark=(0, 0, 0), tint_light=(0, 0, 0), extra=None):
    x = rgb * exposure; k = x.shape[1] / 1920
    if fog: c, a, b, m = fog; f = np.clip((z - a) / (b - a), 0, 1) ** .8 * m; f = f * (z < 7000); x = x * (1 - f[..., None]) + np.array(c) * f[..., None]
    if extra is not None: x = extra(x)
    hot = np.maximum(x - limit, 0); hot = np.minimum(hot, 6); g = sum(blur(hot, s * k) * w for s, w in ((5, .5), (18, .32), (60, .22), (150, .12))); x = x + g * bloom
    x = x * (1 + x / 9) / (1 + x * .72) * 1.28 # curva de filme: segura o branco sem lavar
    x = np.clip(x, 0, 1); x = np.where(x <= .0031308, x * 12.92, 1.055 * x ** (1 / 2.4) - .055); l = x @ np.array([.3, .59, .11]); x = l[..., None] + (x - l[..., None]) * sat; x = (x - .5) * contrast + .5
    d = np.clip(1 - l * 2, 0, 1)[..., None]; h = np.clip(l * 2 - 1, 0, 1)[..., None]; x = x + d * np.array(tint_dark) + h * np.array(tint_light)
    H, W = x.shape[:2]; yy, xx = np.mgrid[0:H, 0:W]; r = np.hypot((xx / W - .5) * 1.15, yy / H - .5) / .76; x = x * (1 - vignette * np.clip(r - .45, 0, 1)[..., None] ** 1.5 * 1.8)
    im = Image.fromarray((np.clip(x, 0, 1) * 255).astype(np.uint8)); return im.filter(ImageFilter.UnsharpMask(1.6 * k, 45, 2)).convert("RGBA")
def speed(im, center, color=(255, 255, 255), n=90, inner=.52, seed=3, alpha=120): # linhas de velocidade de mangá, só na borda
    r = np.random.default_rng(seed); W, H = im.size; lay = Image.new("RGBA", im.size, (0, 0, 0, 0)); d = ImageDraw.Draw(lay); cx, cy = center[0] * W, center[1] * H
    for _ in range(n):
        a = r.uniform(0, 2 * math.pi); q = r.uniform(inner, inner + .3) * W * .62; w = r.uniform(.0015, .007); f = lambda an, q: (cx + math.cos(an) * q, cy + math.sin(an) * q * .8); d.polygon([f(a, q), f(a - w, W * 1.3), f(a + w, W * 1.3)], fill=(*color, int(r.uniform(.3, 1) * alpha)))
    return Image.alpha_composite(im, lay.filter(ImageFilter.GaussianBlur(W / 1920)))
def font(size): return ImageFont.truetype(os.environ["THUMB_FONTE"], int(size))
def words(im, text, xy, size, top=(255, 255, 255), low=(255, 206, 60), edge=(24, 12, 34), glow=None, tilt=0, shear=.14, anchor="mm", skew_edge=.13):
    """letreiro grande: degradê, contorno grosso, sombra e inclinação. xy e size em fração da imagem."""
    W, H = im.size; s = size * H; f = font(s); probe = ImageDraw.Draw(im); b = probe.textbbox((0, 0), text, font=f); w, h = b[2] - b[0], b[3] - b[1]; pad = int(s * .55); box = (int(w + pad * 2 + h * shear), h + pad * 2); m = Image.new("L", box, 0); ImageDraw.Draw(m).text((pad - b[0], pad - b[1]), text, font=f, fill=255)
    m = m.transform(box, Image.AFFINE, (1, shear, -shear * (pad + h) , 0, 1, 0), Image.BICUBIC); e = Image.new("L", box, 0); r = max(1, int(s * skew_edge / 2)); a = np.asarray(m, float) / 255; dist = lambda k: np.clip(gaussian_filter((gaussian_filter(a, k * .5) > .04) * 1., .8), 0, 1)
    out = dist(r); lay = np.zeros((*a.shape, 4)); sh = np.roll(out, (int(s * .06), int(s * .03)), (0, 1)); put = lambda al, c: lay.__setitem__(slice(None), np.dstack([np.array(c)[None, None] * al[..., None] + lay[..., :3] * (1 - al[..., None]), al + lay[..., 3] * (1 - al)]))
    if glow: g = np.clip(gaussian_filter(out, s * .13) * 1.3, 0, 1); lay[..., :3] = glow; lay[..., 3] = g * .8
    put(sh, edge); put(out, edge); y = np.clip((np.mgrid[0:a.shape[0], 0:a.shape[1]][0] - pad) / h, 0, 1)[..., None]; c = np.array(top) * (1 - y) + np.array(low) * y; put(a, (0, 0, 0)); lay[..., :3] = c * a[..., None] + lay[..., :3] * (1 - a[..., None])
    lay[..., 3] *= 255; t = Image.fromarray(np.clip(lay, 0, 255).astype(np.uint8), "RGBA").rotate(tilt, Image.BICUBIC, expand=True); x, y = xy[0] * W, xy[1] * H; x -= {"l": 0, "m": .5, "r": 1}[anchor[0]] * t.width; y -= t.height / 2; over = Image.new("RGBA", im.size, (0, 0, 0, 0)); over.paste(t, (int(x), int(y))); return Image.alpha_composite(im, over)
_logo = None
def logo(im, x, y, w): # o logo do jogo, o mesmo da tela inicial, redesenhado em tamanho grande
    global _logo
    if _logo is None:
        path = os.path.join(os.environ.get("THUMB_TMP", "/tmp"), "logo.png")
        if not os.path.exists(path):
            sys.path.insert(0, os.path.join(HERE, "..", "lobby")); import desenhar as d; d.Tela.small = lambda s: np.dstack([s.px[..., :3], s.px[..., 3] * 255]).clip(0, 255); Image.fromarray(np.asarray(d.logo()).astype(np.uint8), "RGBA").save(path)
        _logo = Image.open(path); _logo = _logo.crop(_logo.getbbox())
    W, H = im.size; q = int(w * W); l = _logo.resize((q, int(q * _logo.height / _logo.width)), Image.LANCZOS); lay = Image.new("RGBA", im.size, (0, 0, 0, 0)); px, py = int(x * W), int(y * H)
    sh = Image.new("RGBA", im.size, (0, 0, 0, 0)); sh.paste(Image.new("RGBA", l.size, (8, 4, 20, 230)), (px, py + int(W * .004)), l.split()[3]); lay.paste(l, (px, py)); return Image.alpha_composite(Image.alpha_composite(im, sh.filter(ImageFilter.GaussianBlur(W * .006))), lay)
def fbm(H, W, scale, seed=1, oct=6): # ruído macio de nuvem, 0..1
    r = np.random.default_rng(seed); out = np.zeros((H, W)); a = .5; s = scale
    for _ in range(oct): h, w = max(2, int(3 * s)) + 2, max(2, int(5 * s)) + 2; out += a * np.asarray(Image.fromarray(r.random((h, w)).astype(np.float32), "F").resize((W, H), Image.BICUBIC)); a *= .5; s *= 2.1
    return np.clip((out - out.min()) / (out.max() - out.min()), 0, 1)
def clouds(rgb, z, dark, light, seed=1, scale=1.2, cover=.5, low=1.): # nuvens só onde é céu
    H, W = z.shape; n = fbm(H, W, scale, seed); n = np.clip((n - (1 - cover)) / .5, 0, 1); n = n * n * (3 - 2 * n); k = max(1, int(H * .03)); up = np.vstack([np.repeat(n[:1], k, 0), n[:-k]]); lit = np.clip((n - up) * 2.2 + .35, 0, 1)[..., None]; c = np.array(dark) * (1 - lit) + np.array(light) * lit; m = (sky_mask(z) * n * np.clip(low - np.mgrid[0:H, 0:W][0] / H, 0, .3) / .3)[..., None]; return rgb * (1 - m) + c * m
def sky_mask(z): return gaussian_filter((z > 7000) * 1., z.shape[1] / 1920 * .8)
def flash(rgb, z, pts, color, seed=2, width=2.2, power=5): # raio no céu, atrás de tudo
    H, W = z.shape; r = np.random.default_rng(seed); im = Image.new("L", (W, H)); d = ImageDraw.Draw(im)
    def go(a, b, w, depth):
        n = 14; p = [np.array(a) + (np.array(b) - a) * i / n + (r.normal(0, .012, 2) if 0 < i < n else 0) for i in range(n + 1)]; d.line([(x * W, y * H) for x, y in p], fill=255, width=max(1, int(w * W / 1920)), joint="curve")
        if depth: [go(p[i], p[i] + (np.array(b) - a) * r.uniform(.2, .45) + r.normal(0, .06, 2), w * .5, depth - 1) for i in r.choice(range(2, n - 3), 3, False)]
    go(*pts, width * 3, 2); a = np.asarray(im, float) / 255; k = W / 1920; g = gaussian_filter(a, 1.2 * k) * 1. + gaussian_filter(a, 14 * k) * 1.4 + gaussian_filter(a, 70 * k) * 2.2; return rgb + (g * sky_mask(z))[..., None] * np.array(color) * power
