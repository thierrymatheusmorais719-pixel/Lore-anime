"""Pedras lascadas e rachaduras do chão, usadas por todos os golpes. Desenho original.

Uso: python rochas.py pasta_saida [foto.png]. Pedra com ~2 de lado e rachadura com raio 1: o jogo estica para o tamanho pedido.
"""
import sys
from sculpt import *

def rock(seed, size):
    """Bloco partido: vários planos cortam a pedra (faces lisas, quinas gastas) e um ruído fino dá a aspereza."""
    g = np.random.default_rng(seed); n = g.normal(size=(13, 3)); n /= np.linalg.norm(n, axis=1, keepdims=True); d = g.uniform(.55, .95, 13); s = V(*size); o = g.uniform(0, 9, 3)
    ledge = g.normal(size=3); ledge /= np.linalg.norm(ledge)
    def f(p):
        q = p / s; r = np.linalg.norm(q, axis=1) - 1.12
        for a, b in zip(n, d): r = np.maximum(r, q @ a - b)
        t = q @ ledge * 3.2 + .35 * np.sin(q[:, 0] * 3 + o[0]); step = .016 * np.sign(np.sin(t * math.pi)) # camadas da rocha
        return (r + step - .012 * np.sin(q[:, 0] * 11 + o[0]) * np.sin(q[:, 1] * 9 + o[1]) * np.sin(q[:, 2] * 12 + o[2])) * s.min()
    return f

def crack(seed, arms, wide, start=0.):
    """Estrela de fendas: cada braço é um caminho torto que afina até sumir e solta galhos. `wide` engorda a fenda inteira."""
    g = np.random.default_rng(seed); m = Mesh(); up = V(0, 0, 1)
    def branch(at, a, length, w, depth):
        k = max(3, int(length * 13)); pts = [at]; turns = []; home = a
        for i in range(k):
            a += g.normal(0, .5) + (home - a) * .45; pts.append(pts[-1] + V(math.cos(a), math.sin(a), 0) * length / k * g.uniform(.65, 1.35)); turns.append(a)
        pts = np.array(pts); P = []
        for i, p in enumerate(pts):
            d = pts[min(i + 1, k)] - pts[max(i - 1, 0)]; d = d / np.linalg.norm(d); side = V(-d[1], d[0], 0); u = i / k
            h = w * (1 - u) ** .8 * (1 + .45 * g.uniform(-1, 1) * (0 < i)); P += [p + side * h * g.uniform(.6, 1.2), p + up * .006, p - side * h * g.uniform(.6, 1.2)]
        T = []
        for i in range(k):
            b = i * 3
            for x in (0, 1): T += [(b + x, b + x + 1, b + x + 4), (b + x, b + x + 4, b + x + 3)]
        P = np.array(P); q = P[np.array(T)]; flip = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0])[:, 2] < 0
        T = [(t[0], t[2], t[1]) if z else t for t, z in zip(T, flip)]
        m.add(P, np.tile(up, (len(P), 1)), T, "base")
        if depth:
            for i in sorted(g.choice(np.arange(1, k), size=min(k - 1, 3 if depth > 1 else 1), replace=False)):
                branch(pts[i], turns[i] + g.choice([-1, 1]) * g.uniform(.5, 1.1), length * (1 - i / k) * g.uniform(.45, .8) + .06, w * (1 - i / k) * .7, depth - 1)
    for i in range(arms): # start: raio de onde os braços saem (em volta de um buraco)
        t = (i + g.uniform(-.22, .22)) / arms * 2 * math.pi; branch(V(math.cos(t), math.sin(t), 0) * start, t, g.uniform(.6, 1) * (1 - start), wide, 2 if start == 0 else 1)
    return m

def tear(seed, wide):
    """Um pedaço de sulco: fenda comprida e torta (comprimento 1, no eixo Y), com as pontas finas para um pedaço emendar no outro."""
    g = np.random.default_rng(seed); m = Mesh(); u = np.linspace(-.62, .62, 27); drift = .09 * np.sin(u * 9 + seed) * (1 - (u / .62) ** 2); fall = np.sqrt(np.clip(1 - (u / .62) ** 2, 0, 1)); L, R = [drift + s * wide * fall * (g.uniform(.55, 1.25, 27)) for s in (-1, 1)]
    P = np.concatenate([np.stack([L, u, 0 * u], 1), np.stack([drift, u, 0 * u + .006], 1), np.stack([R, u, 0 * u], 1)]); T = []
    for i in range(26):
        for r in (0, 27): T += [(r + i, r + i + 27, r + i + 28), (r + i, r + i + 28, r + i + 1)]
    m.add(P, np.tile(V(0, 0, 1), (len(P), 1)), T, "base"); return m
def pit(seed):
    """Fundo de cratera: mancha de borda quebrada, mais escura no meio."""
    g = np.random.default_rng(seed); n = 46; a = np.arange(n) / n * 2 * math.pi; rim = 1 - .16 * g.random(n) - .1 * (np.arange(n) % 3 == 0); m = Mesh(); P = [V(0, 0, 0)]; T = []
    for k in (.55, .8, 1): P += [V(math.cos(t) * r * k, math.sin(t) * r * k, .01 * k) for t, r in zip(a, rim)]
    for i in range(n):
        j = (i + 1) % n; T.append((0, 1 + i, 1 + j))
        for r in (0, n): T += [(1 + r + i, 1 + r + n + i, 1 + r + n + j), (1 + r + i, 1 + r + n + j, 1 + r + j)]
    m.add(np.array(P), np.tile(V(0, 0, 1), (len(P), 1)), T, "base"); return m

STONE = {"base": (255, 255, 255)}
def grit(p, n, g): # um pouco mais escuro embaixo e nas quinas fundas; a cor de verdade é a do chão de cada ilha
    return .8 + .16 * max(0, n[2]) + .05 * math.sin(p[0] * 7 + p[2] * 5) * math.sin(p[1] * 8)
def main():
    reset(); sizes = [(1, .8, .75), (.9, 1, .6), (.7, .75, 1.1), (1.1, .6, .7), (.8, .9, .9), (1, .7, .5)]; out, shots = [], []
    for i, s in enumerate(sizes):
        m = sculpt(rock(40 + i, s), (-1.5,) * 3, (1.5,) * 3, .035, 640); out.append(("Pedra%d" % (i + 1), m, STONE, grit, V(0, 0, 0), None))
        shots.append((m, {"base": (150, 138, 124)}, grit, np.array([[1, 0, 0, (i % 3 - 1) * 2.6], [0, 1, 0, 1 - (i // 3) * 2.6], [0, 0, 1, .7], [0, 0, 0, 1]])))
    for i, seed in enumerate((3, 8)):
        dark, hot = crack(seed, 7, .042), crack(seed, 7, .017)
        out += [("Fenda%d" % (i + 1), dark, STONE, None, V(0, 0, 0), None), ("Brasa%d" % (i + 1), hot, STONE, None, V(0, 0, 0), None)]
        for k, (m, c) in enumerate(((dark, (24, 20, 20)), (hot, (120, 190, 255)))): shots.append((m, {"base": c}, None, np.array([[2.6, 0, 0, i * 6 - 3], [0, 2.6, 0, -5.5], [0, 0, 1, .02 + k * .02], [0, 0, 0, 1]])))
    out += [("Fenda3", crack(5, 15, .034, .42), STONE, None, V(0, 0, 0), None), ("Brasa3", crack(5, 15, .014, .42), STONE, None, V(0, 0, 0), None)] # aro em volta das crateras
    for i, seed in enumerate((2, 6)): out += [("Rasgo%d" % (i + 1), tear(seed, .5), STONE, None, V(0, 0, 0), None), ("Veio%d" % (i + 1), tear(seed, .17), STONE, None, V(0, 0, 0), None)]
    out.append(("Cova", pit(4), STONE, lambda p, n, g: .35 + .65 * min(1, math.hypot(p[0], p[1])) ** 2, V(0, 0, 0), None))
    export("Rochas", out, sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2:
        f = Mesh(); f.add(np.array([(-30, -30, 0), (30, -30, 0), (30, 30, 0), (-30, 30, 0)], float), np.tile(V(0, 0, 1), (4, 1)), [(0, 1, 2), (0, 2, 3)], "base"); shots.append((f, {"base": (110, 104, 92)}, None, None))
        photo(shots, sys.argv[2], (0, -14, 11), (0, -2, 0), 40, (1100, 750))
if __name__ == "__main__": main()
