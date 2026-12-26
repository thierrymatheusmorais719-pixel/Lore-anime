"""Poente: o céu vermelho da cena do golpe final, uma casca de raio 1 pintada por dentro com faixas de nuvem. Modelo original deste jogo.
Funil: um trecho de tubo liso que afina, para o braço engrossar sem degrau. Raio 1 na frente (-Y) e FINO atrás, comprimento 2.

Uso: python borracha.py pasta_saida [foto.png]
"""
import sys
from sculpt import *

TAU = 2 * math.pi
def smoothstep(x, a, b): t = min(1, max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t)
def poente(): # casca virada para dentro; a tinta vem do ruído esticado na horizontal, em camadas
    m = Mesh(); P, T = [], []; n, k = 72, 44
    for j in range(k + 1):
        e = -.5 + (math.pi / 2 + .5) * j / k
        for i in range(n): a = i / n * TAU; P.append((math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e)))
    for j in range(k):
        for i in range(n):
            a, b = j * n + i, j * n + (i + 1) % n; T += [(a, a + n, b), (b, a + n, b + n)]
    P = np.array(P); m.add(P, -P, T, "ceu"); return m, None
def tinta(p): # cor do céu num ponto: escuro no alto, brasa perto do horizonte, faixas claras no meio
    x, y, z = p; a = math.atan2(y, x); g = np.random.default_rng(3); v = 0
    for o in range(1, 6):
        for _ in range(3): v += math.sin(round(g.uniform(1, 2.4) * o) * a + z * g.uniform(4, 9) * o + g.uniform(0, TAU) + 1.5 * math.sin(2 * a + z * 5) + .8 * math.sin(5 * a - z * 9)) / o / 3
    low = smoothstep(1 - abs(z - .05), .45, 1.); v = smoothstep(v, -.8, .62)
    dark, red, ember, gold = (np.array(c, float) for c in ((74, 10, 24), (206, 30, 28), (250, 92, 40), (255, 184, 96)))
    c = dark + (red - dark) * (v * .9 + low * .25); c = c + (ember - c) * smoothstep(v + low * .3, .78, 1.35); return c + (gold - c) * smoothstep(v + low * .4, 1.2, 1.7) * .7
FINO = .84 # o mesmo número de Borracha.luau
def funil():
    m = Mesh(); a = np.arange(28) / 28 * TAU; n = np.stack([np.cos(a), np.full(28, (1 - FINO) / 2), np.sin(a)], 1); n /= np.linalg.norm(n, axis=1, keepdims=True)
    P = np.vstack([np.stack([r * np.cos(a), np.full(28, y), r * np.sin(a)], 1) for y, r in ((-1, 1), (1, FINO))])
    m.add(P, np.vstack([n, n]), [t if np.cross(P[t[1]] - P[t[0]], P[t[2]] - P[t[0]]) @ n[t[0] % 28] > 0 else (t[0], t[2], t[1]) for i in range(28) for t in ((i, (i + 1) % 28, 28 + i), ((i + 1) % 28, 28 + (i + 1) % 28, 28 + i))], "ceu"); return m
class Ceu(dict):
    def __missing__(self, key): return (255, 255, 255)
def main():
    reset(); ceu, _ = poente(); tons = {tuple(np.round(p, 5)): tinta(p) / 255 for p in ceu.P}; cor = lambda p, n, g: tons[tuple(np.round(p, 5))]
    export("Borracha", [("Poente", ceu, Ceu(), cor, V(0, 0, 0), None), ("Funil", funil(), Ceu(), None, V(0, 0, 0), None)], sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2: T = np.eye(4); T[:3, :3] *= 60; photo([(ceu, Ceu(), cor, T)], sys.argv[2], (0, -7, 1.6), (0, 0, 3), 30, (1100, 600))
if __name__ == "__main__": main()
