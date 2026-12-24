"""Meteoro das artes da Guerra Índigo: rocha partida em placas, com lava acesa no fundo das rachaduras. Desenho original.

Uso: python meteoro.py pasta_saida [foto.png]. Raio 10; o jogo aumenta.
"""
import sys
from sculpt import *

rng = np.random.default_rng(11); SEEDS = rng.normal(size=(26, 3)); SEEDS = SEEDS / np.linalg.norm(SEEDS, axis=1, keepdims=True) * rng.uniform(8.2, 9.8, (26, 1))
PITS = rng.normal(size=(15, 3)); PITS = PITS / np.linalg.norm(PITS, axis=1, keepdims=True); SIZE = rng.uniform(1.2, 2.9, 15)
def wave(p, s): return np.sin(p[:, 0] * s + 1.3 * np.sin(p[:, 1] * s * .7)) * np.sin(p[:, 1] * s * 1.1 + 2) * np.sin(p[:, 2] * s * .9 + 1.7 * np.sin(p[:, 0] * s * .5))
def shell(p):
    r = np.linalg.norm(p / V(1.05, .94, 1.), axis=1); return r - 9.3 - .75 * wave(p, .34) - .3 * wave(p, .9)
def crack(p): return cells(p + .5 * np.column_stack([wave(p, 1.1), wave(p + 3, 1.1), wave(p + 7, 1.1)]), SEEDS)
def rock(p):
    d = shell(p)
    for c, r in zip(PITS, SIZE): d = smax(d, r - np.linalg.norm(p - c * (9.6 + r * .45), axis=1), .35) # crateras
    return smax(d, -np.maximum(crack(p) - .3, -(d + 1.7)), .25) - .09 * wave(p, 2.3) # rachaduras de 1,7 de fundura
def lava(p): return np.linalg.norm(p, axis=1) - 8.35 - .5 * wave(p, .34)
DARK, STONE, HOT = np.array((34, 27, 30.)), np.array((104, 86, 82.)), np.array((255, 104, 24.))
PAINT = {"base": tuple(STONE), "glow": (255, 96, 20)}
def main():
    reset(); m = sculpt(rock, (-12,) * 3, (12,) * 3, .3, 9000); P = np.array(m.P); near = np.clip(1 - (crack(P) - .3) / .7, 0, 1); deep = np.clip(-(shell(P) + .3) / 1.3, 0, 1); table = {}
    for p, n, d in zip(P, near, deep):
        col = DARK + (STONE - DARK) * np.clip(1 - d * 1.4 + .18 * math.sin(p[0] * 1.7 + p[2]), .1, 1); col = col + (HOT - col) * min(1, n ** 2 * (.35 + d)); table[tuple(p)] = col / STONE
    look = lambda p, n, g: table.get(tuple(p), 1); g = sculpt(lava, (-10,) * 3, (10,) * 3, .6, 900); g.G = ["glow"] * len(g.G)
    export("Meteoro", [("Rock", m, PAINT, look, V(0, 0, 0), None), ("Glow", g, PAINT, None, V(0, 0, 0), None)], sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2: photo([(m, PAINT, look, None), (g, PAINT, None, None)], sys.argv[2], (14, -30, 9), (0, 0, 0), 45, (800, 700), glow=(1,))
if __name__ == "__main__": main()
