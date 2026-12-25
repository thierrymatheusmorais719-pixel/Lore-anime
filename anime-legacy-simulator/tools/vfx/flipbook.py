#!/usr/bin/env python3
"""Desenha as folhas de quadros dos efeitos (flipbook) no estilo de desenho animado: tons chapados, borda de tinta e pontas.
Tudo é calculado aqui, sem imagem de ninguém. Cada folha tem 4 x 4 quadros de 128 pontos; cada ponto = tom (4 bits) + opacidade (4 bits),
guardados em pares (valor, repetições - 1).
Uso: python3 tools/vfx/flipbook.py [previa.png]   ->   src/ReplicatedStorage/Modules/VfxFolhas/*.luau"""
import base64, pathlib, sys
import numpy as np
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parents[2]
CELL, K, N = 128, 2, 16
S = CELL * K
yy, xx = np.mgrid[0:S, 0:S] / S * 2 - 1 + 1 / S
yy = -yy
R, A = np.hypot(xx, yy), np.arctan2(yy, xx)

def noise(rng, cells, octaves=3):
    out, amp, tot = np.zeros((S, S)), 1., 0.
    for o in range(octaves):
        n = cells * 2 ** o + 1
        g = Image.fromarray(rng.random((n, n)).astype(np.float32)).resize((S, S), Image.BICUBIC)
        out += np.asarray(g) * amp; tot += amp; amp *= .5
    out /= tot
    return (out - out.min()) / (out.max() - out.min())

def smooth(a, b, v): v = np.clip((v - a) / (b - a), 0, 1); return v * v * (3 - 2 * v)

def edge(alpha, width): # distância aproximada até a borda: a tinta do contorno
    im = Image.fromarray((alpha * 255).astype(np.uint8))
    from PIL import ImageFilter
    return np.asarray(im.filter(ImageFilter.MinFilter(width * 2 + 1)), float) / 255

def balls(rng, count, spread, t, warp):
    """bolas de fumaça que nascem juntas e se abrem; devolve altura e luz"""
    height, light = np.full((S, S), -1.), np.zeros((S, S))
    for i in range(count):
        a, far = i * 2.399 + rng.random() * .6, spread * (.25 + .75 * ((i + .5) / count) ** .5)
        go = 1 - (1 - t) ** 3
        x, y = np.cos(a) * far * go, np.sin(a) * far * go * .92 + t * .06
        r = (.2 + rng.random() * .15) * (.55 + .75 * go) * (1 - .35 * smooth(.6, 1, t))
        dx, dy = (xx - x + warp[0]) / r, (yy - y + warp[1]) / r
        d2 = dx * dx + dy * dy
        z = np.sqrt(np.clip(1 - d2, 0, 1))
        h = np.where(d2 < 1, z * r + .02 * i / count, -1)
        lit = dx * -.42 + dy * .62 + z * .66
        m = h > height; height[m] = h[m]; light[m] = lit[m]
    return height, light

def fumaca(k):
    t = k / (N - 1); rng = np.random.default_rng(7); w = (noise(rng, 5, 1) - .5) * .05, (noise(rng, 5, 1) - .5) * .05
    h, lit = balls(rng, 19, .6, .12 + .88 * t, w); hole = noise(np.random.default_rng(3), 5, 2)
    alpha = ((h > 0) & (hole > smooth(.35, 1, t) * 1.02 - .02)).astype(float)
    tone = np.select([lit > .62, lit > .18], [1., .62], .3)
    ink = alpha - edge(alpha, 2) > .5; tone[ink] = .12
    return tone, alpha

def fogo(k):
    t = k / (N - 1); rng = np.random.default_rng(21); w = (noise(rng, 5) - .5) * .3, (noise(rng, 5) - .5) * .3
    h, lit = balls(rng, 12, .46, .1 + .9 * t ** .8, w); hole = noise(np.random.default_rng(9), 6)
    alpha = ((h > 0) & (hole > smooth(.3, 1, t) * 1.02 - .02)).astype(float)
    heat = h * 2.6 + lit * .38 + .42 - t * 1.5 + (hole - .5) * .7
    tone = np.select([heat > 1.0, heat > .68, heat > .36], [1., .62, .4], .14)
    return tone, alpha

def estouro(k):
    t = k / (N - 1); rng = np.random.default_rng(4); n = 17
    ang = (np.arange(n) + rng.random(n) * .7) / n * 2 * np.pi; size = .5 + rng.random(n) * .5; size[::4] = 1; wide = .1 + rng.random(n) * .1
    go = 1 - (1 - min(1, .16 + t * 2.4)) ** 3; r = np.zeros((S, S))
    for a, z, q in zip(ang, size, wide): # cada ponta é um triângulo fino a partir do meio
        d = np.abs((A - a + np.pi) % (2 * np.pi) - np.pi)
        r = np.maximum(r, .3 * go + z * .68 * go * np.clip(1 - d / q, 0, 1) ** 1.5)
    inner = smooth(.22, 1, t) # o meio abre e sobram só as lascas
    hole = inner * r * 1.02 * (.82 + .18 * noise(np.random.default_rng(5), 7))
    alpha = ((R < r) & (R >= hole)).astype(float)
    u = (R - hole) / np.maximum(r - hole, 1e-3)
    tone = np.select([u < .58, u < .82], [1., .6], .16)
    return tone, alpha

def faisca(k):
    rng = np.random.default_rng(100 + k // 2 * 7); t = k / (N - 1); d = np.full((S, S), 9.)
    for arm in range(6 if t < .7 else 4):
        a = arm / 6 * 2 * np.pi + rng.random() * .9; p = np.array([np.cos(a), np.sin(a)]) * (.06 + .5 * smooth(.4, 1, t)); reach = .45 + .45 * rng.random()
        while np.hypot(*p) < reach + .1:
            a2 = a + (rng.random() - .5) * 2.1; q = p + np.array([np.cos(a2), np.sin(a2)]) * (.1 + rng.random() * .12)
            for s, e, thin in ((p, q, 1.), (q, q + np.array([np.cos(a2 + 1), np.sin(a2 + 1)]) * .12, 1.9)):
                v = e - s; u = np.clip(((xx - s[0]) * v[0] + (yy - s[1]) * v[1]) / (v @ v), 0, 1)
                d = np.minimum(d, np.hypot(xx - s[0] - v[0] * u, yy - s[1] - v[1] * u) * thin * (1 + np.hypot(*p) * .8))
            p = q
    w = .062 * (1 - .7 * t) * (1. if k % 2 == 0 else .72)
    return np.select([d < w * .45, d < w * .78], [1., .62], .2), (d < w).astype(float)

SHEETS = {"Fumaca": fumaca, "Fogo": fogo, "Estouro": estouro, "Faisca": faisca}

def cell(draw, k):
    tone, alpha = draw(k)
    fit = np.clip((1 - np.maximum(np.abs(xx), np.abs(yy))) * 14, 0, 1); alpha = alpha * fit # nada encosta na borda do quadro
    box = lambda m: m.reshape(CELL, K, CELL, K).mean((1, 3))
    a = box(alpha); return box(tone * alpha) / np.maximum(a, 1e-3), a

def sheet(draw):
    out = np.zeros((CELL * 4, CELL * 4), np.uint8)
    for k in range(N):
        tone, a = cell(draw, k); y, x = k // 4 * CELL, k % 4 * CELL
        out[y:y + CELL, x:x + CELL] = ((tone.clip(0, 1) * 15).round().astype(np.uint8) << 4) | (a * 15).round().astype(np.uint8)
    return out

def layers(folder): # as duas camadas que o VfxFlip monta, em PNG, só para a prévia
    for name, draw in SHEETS.items():
        s = sheet(draw); t, a = (s >> 4) / 15., (s & 15) * 17.; gray = np.minimum(1, t / .62) * 255; white = np.full_like(a, 255)
        for tag, tone, alpha in (("corpo", gray, a), ("miolo", white, np.clip((t - .66) / .28, 0, 1) * a)):
            Image.fromarray(np.dstack([tone, tone, tone, alpha]).astype(np.uint8), "RGBA").save(pathlib.Path(folder) / ("%s_%s.png" % (name, tag)))

def main():
    out = ROOT / "src/ReplicatedStorage/Modules/VfxFolhas"; out.mkdir(exist_ok=True); shown = []
    for name, draw in SHEETS.items():
        page = sheet(draw); flat = page.ravel(); cut = np.flatnonzero(np.diff(flat)) + 1; runs = []
        for a, b in zip(np.r_[0, cut], np.r_[cut, flat.size]):
            while a < b: n = min(256, b - a); runs += [flat[a], n - 1]; a += n
        raw = np.array(runs, np.uint8); data = base64.b64encode(raw.tobytes() + b"\0" * (-raw.size % 3)).decode()
        (out / (name + ".luau")).write_text("--!strict\n-- %s (ModuleScript) — ReplicatedStorage > Modules > VfxFolhas\n-- 16 quadros de desenho animado, gerados por tools/vfx/flipbook.py. Não edite à mão: quem lê é o VfxFlip.\n\nreturn { Side = %d, Size = %d, Data = \"%s\" }\n" % (name, CELL * 4, raw.size, data), encoding="utf-8")
        shown.append(page)
    if len(sys.argv) > 1:
        ramps = {"Fumaca": ((60, 52, 60), (150, 140, 146), (236, 230, 226)), "Fogo": ((70, 10, 8), (255, 96, 20), (255, 244, 190)), "Estouro": ((30, 20, 90), (80, 150, 255), (255, 255, 255)), "Faisca": ((60, 40, 200), (120, 180, 255), (255, 255, 255))}
        big = Image.new("RGB", (CELL * 8 + 10, CELL * 8 + 10), (92, 104, 96))
        for i, (n, s) in enumerate(zip(SHEETS, shown)):
            t = (s >> 4)[..., None] / 15.; d, m, l = (np.array(c, float) for c in ramps[n])
            rgb = np.where(t < .5, d + (m - d) * t * 2, m + (l - m) * (t * 2 - 1)); im = Image.fromarray(np.dstack([rgb, (s & 15) * 17]).astype(np.uint8), "RGBA")
            big.paste(im, (i % 2 * (CELL * 4 + 10), i // 2 * (CELL * 4 + 10)), im)
        big.save(sys.argv[1])
if __name__ == "__main__": main()
