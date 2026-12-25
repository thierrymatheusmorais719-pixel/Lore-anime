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

# ---- AURA DO DESPERTAR: 8 quadros de 256 pontos que se repetem sem emenda; oca no meio, para não tapar o personagem
AC, AN = 256, 8
def curve(a, c, b, m=9): # arco de a até b, puxado por c
    t = np.linspace(0, 1, m)[:, None]; return (1 - t) ** 2 * a + 2 * t * (1 - t) * c + t * t * b

def aura_shape(p, inset, reach): # contorno em labaredas: em cada lado elas sobem do pé ao alto, e três pontas maiores fecham em cima
    P = lambda q, s: np.array([s * (np.interp(q, [0, .12, .4, .7, 1], [.2, .3, .37, .31, .13]) - inset), -.97 + inset * .3 + (1.27 - inset * .9) * q])
    sides = []
    for s in (-1, 1):
        pts, n = [], 6; qs = sorted(((i + 2 * p + (.5 if s > 0 else 0)) / n % 1, i) for i in range(n)); half = .5 / n
        for q, i in qs:
            lo, hi = P(max(0, q - half), s), P(min(1, q + half), s); big = (1.25 if i % 2 else .72) * np.sin(np.pi * min(1, q * .8 + .14)) ** .7 * (1 - smooth(.8, 1, q) * .8)
            out = np.array([s * (.13 - .12 * q), .30 + .2 * q]) * big * reach; tip = P(q, s) + out
            pts += [*curve(lo, lo * .35 + tip * .65 + np.array([s * .055 * reach, -.07]), tip), *curve(tip, hi * .6 + tip * .4 + np.array([-s * .03, -.03]), hi)]
        sides.append(pts)
    L, Rr = sides; wob = 2 * np.pi * p; top = []; a, b = P(1, -1), P(1, 1)
    tips = [(-.13, .44 + .07 * np.sin(wob + 1)), (.015 + .02 * np.sin(wob), .66 + .05 * np.cos(wob)), (.14, .38 + .08 * np.sin(wob + 3.6))]; knots = [a, a * .66 + b * .34 + [0, .05], a * .34 + b * .66 + [0, .05], b]
    for (x, h), l, r in zip(tips, knots, knots[1:]):
        tip = (l + r) / 2 + np.array([x * .55, h]) * reach; top += [*curve(l, l * .5 + tip * .5 + [-.035 * reach, 0], tip), *curve(tip, r * .5 + tip * .5 + [.035 * reach, 0], r)]
    return np.array(L + top + Rr[::-1])

def aura_f(k):
    from PIL import ImageDraw
    n = AC * K; v = 1 - (np.arange(n)[:, None] + .5) / n * 2; p = k / AN
    def fill(pts):
        im = Image.new("L", (n, n)); ImageDraw.Draw(im).polygon([((x / .78 + 1) * n / 2, (1 - y) * n / 2) for x, y in pts], fill=1); return np.asarray(im) > 0
    A, M, B, H, I = (fill(aura_shape(p, i, r)) for i, r in ((0, 1.), (.014, .95), (.045, .74), (.088, .62), (.15, .5)))
    tone = np.select([H, B, M], [.56, 1., .56], .2).astype(float); alpha = np.select([I, H, A], [.07, .4, 1.], 0.).astype(float)
    rng = np.random.default_rng(5); u = ((np.arange(n)[None] + .5) / n * 2 - 1) * .78
    for i in range(8): # fios de luz que sobem por dentro
        q = (p + rng.random()) % 1; x = (rng.random() - .5) * .44; h = (v + .85 - q * 1.1) / (.14 + .16 * rng.random())
        m = (h > 0) & (h < 1) & (np.abs(u - x) < .008 * np.sin(np.clip(h, 0, 1) * np.pi)) & I; tone[m] = 1.; alpha[m] = .85
    return tone, alpha * smooth(-.97, -.72, v) # o pé se desfaz, sem linha reta no chão

def aura_sheet():
    out = np.zeros((AC * 2, AC * 4), np.uint8)
    for k in range(AN):
        t, a = aura_f(k); box = lambda m: m.reshape(AC, K, AC, K).mean((1, 3)); al = box(a); t = box(t * a) / np.maximum(al, 1e-3)
        al[[0, -1]] = 0; al[:, [0, -1]] = 0; y, x = k // 4 * AC, k % 4 * AC
        out[y:y + AC, x:x + AC] = ((t.clip(0, 1) * 15).round().astype(np.uint8) << 4) | (al * 15).round().astype(np.uint8)
    return out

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
    for name, draw in [*SHEETS.items(), ("Aura", None)]:
        s = sheet(draw) if draw else aura_sheet(); t, a = (s >> 4) / 15., (s & 15) * 17.; gray = np.minimum(1, t / .62) * 255; white = np.full_like(a, 255)
        for tag, tone, alpha in (("corpo", gray, a), ("miolo", white, np.clip((t - .66) / .28, 0, 1) * a)):
            Image.fromarray(np.dstack([tone, tone, tone, alpha]).astype(np.uint8), "RGBA").save(pathlib.Path(folder) / ("%s_%s.png" % (name, tag)))

def main():
    out = ROOT / "src/ReplicatedStorage/Modules/VfxFolhas"; out.mkdir(exist_ok=True); shown = []
    for name, draw in [*SHEETS.items(), ("Aura", None)]:
        page = sheet(draw) if draw else aura_sheet(); flat = page.ravel(); cut = np.flatnonzero(np.diff(flat)) + 1; runs = []
        for a, b in zip(np.r_[0, cut], np.r_[cut, flat.size]):
            while a < b: n = min(256, b - a); runs += [flat[a], n - 1]; a += n
        raw = np.array(runs, np.uint8); data = base64.b64encode(raw.tobytes() + b"\0" * (-raw.size % 3)).decode()
        (out / (name + ".luau")).write_text("--!strict\n-- %s (ModuleScript) — ReplicatedStorage > Modules > VfxFolhas\n-- %d quadros de desenho animado, gerados por tools/vfx/flipbook.py. Não edite à mão: quem lê é o VfxFlip.\n\nreturn { Side = %d,%s Size = %d, Data = \"%s\" }\n" % (name, N if draw else AN, page.shape[1], "" if draw else " High = %d," % page.shape[0], raw.size, data), encoding="utf-8")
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
