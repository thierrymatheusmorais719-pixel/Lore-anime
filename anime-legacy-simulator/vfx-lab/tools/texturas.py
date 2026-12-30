#!/usr/bin/env python3
"""Desenha as texturas próprias do laboratório em vfx-lab/texturas/*.png (fundo transparente, branco: a cor vem do efeito).
Uso: python3 vfx-lab/tools/texturas.py   (precisa de numpy e Pillow). Depois é o dono do jogo que envia ao Roblox."""
import os
import numpy as np
from PIL import Image
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "texturas"); os.makedirs(D, exist_ok=True); R = np.random.default_rng(7)
def salva(nome, a, cor=None):
    a = np.clip(a, 0, 1); rgb = np.ones(a.shape + (3,)) if cor is None else np.repeat(np.clip(cor, 0, 1)[..., None], 3, 2)
    Image.fromarray((np.dstack([rgb, a]) * 255 + .5).astype("uint8"), "RGBA").save(os.path.join(D, nome + ".png"), optimize=True)  # RGB fica branco também onde é transparente: sem borda preta
def grade(n): v = (np.arange(n) + .5) / n * 2 - 1; return np.meshgrid(v, v)
def suave(x, a, b): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def ruido(n, base, oitavas=5):  # emenda nas quatro bordas: a tabela de valores dá a volta
    out, peso = np.zeros((n, n)), 0
    for o in range(oitavas):
        f = base * 2 ** o; g = R.random((f, f)); p = np.arange(n) / n * f; i = p.astype(int); t = p - i; t = t * t * (3 - 2 * t); j = (i + 1) % f; i %= f
        a = g[np.ix_(i, i)] * (1 - t) + g[np.ix_(i, j)] * t; b = g[np.ix_(j, i)] * (1 - t) + g[np.ix_(j, j)] * t
        out += (a * (1 - t[:, None]) + b * t[:, None]) * .5 ** o; peso += .5 ** o
    return out / peso
x, y = grade(256)  # risco: deitado, porque VelocityParallel alinha o lado horizontal da imagem com o movimento
larg = .16 * np.clip(1 - np.abs(x) ** 1.6, 0, 1) ** 1.3 + 1e-4; salva("Risco", np.exp(-(y / larg) ** 2 * 1.6) * suave(1 - np.abs(x), .02, .5))
n = ruido(512, 4); salva("Nevoa", suave(n, .36, .72))
q = 256; folha, tom = np.zeros((1024, 1024)), np.zeros((1024, 1024)); gx, gy = grade(q); bolas = [(R.uniform(-.3, .3), R.uniform(-.26, .26), R.uniform(.36, .56)) for _ in range(11)]; nn = ruido(q, 4)
for k in range(16):
    t = k / 15; campo, luz = np.zeros((q, q)), np.zeros((q, q)); ab = .55 + .5 * t ** .6
    for bx, by, r in bolas:
        d = np.hypot(gx - bx * ab * 1.25, gy - by * ab * 1.25 + .1 * t); rr = r * (.75 + .5 * t); v = np.clip(1 - d / rr, 0, 1); campo = np.maximum(campo, v); luz = np.maximum(luz, v * (1.1 - .6 * (gy - by)))
    borda = suave(1 - np.hypot(gx, gy), .04, .16)  # respiro entre quadros: um não vaza no outro
    a = suave(campo - (nn - .25) * (.12 + 1.25 * t ** 1.5), .02, .3) * borda * (1 - t ** 4 * .8); r, c = divmod(k, 4); s = np.s_[r * q:(r + 1) * q, c * q:(c + 1) * q]; folha[s] = a; tom[s] = .62 + .38 * suave(luz, .1, .9)
tom[folha < .004] = .8; salva("Fumacinha", folha, tom)
def poli(gx, gy, pts):
    d = np.full(gx.shape, 9.)
    for (ax, ay), (bx, by) in zip(pts, pts[1:] + pts[:1]): d = np.minimum(d, ((bx - ax) * (gy - ay) - (by - ay) * (gx - ax)) / np.hypot(bx - ax, by - ay))
    return d
d = poli(x, y, [(-.12, -.9), (.34, -.2), (.2, .62), (-.02, .92), (-.36, .1)]); face = np.where((x + .12) * 1.8 + (y + .9) * -.06 > 0, .7, 1.); salva("Caco", suave(d, 0, .02), np.maximum(face, 1 - suave(d, .02, .07)))
folha, tom, h = np.zeros((512, 512)), np.ones((512, 512)), 256
gx, gy = grade(h); formas = [poli(gx, gy, [(-.62, -.3), (.6, -.42), (.66, .3), (-.56, .42)]), .5 - np.hypot(gx, gy), poli(gx, gy, [(0, -.66), (.62, .46), (-.62, .46)]), .13 - np.abs(gy - .3 * np.sin(gx * 5.2)) + np.minimum(0, .74 - np.abs(gx)) * 3]
for k, d in enumerate(formas): r, c = divmod(k, 2); s = np.s_[r * h:(r + 1) * h, c * h:(c + 1) * h]; folha[s] = suave(d, 0, .02); tom[s] = 1 - .25 * suave(gx + gy, -.5, .8)
salva("Confete", folha, tom); print("ok", sorted(os.listdir(D)))
