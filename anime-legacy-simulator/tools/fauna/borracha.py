"""Partes do braço de borracha: o inchaço que cresce até a mão e as veias de brasa que acendem nele no golpe final. Modelo original deste jogo.
Bulbo: comprimento 2 (de -1 a 1 em Y; a mão fica em -Y), raio maior perto de 0,6; a ponta de trás é fina e nasce de dentro do braço.
Veias: riscos em ziguezague um pouco acima da pele do Bulbo.

Poente: o céu vermelho da cena, uma casca de raio 1 pintada por dentro com faixas de nuvem.

Uso: python borracha.py pasta_saida [foto.png]
"""
import sys
from sculpt import *

TAU = 2 * math.pi
INK = {"base": (255, 255, 255), "sombra": (178, 172, 170)}
def smoothstep(x, a, b): t = min(1, max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t)
def body(p):
    d = smin(ellipsoid(p, (0, -.34, 0), (.6, .56, .6)), cone(p, (0, 1.0, 0), (0, -.1, 0), .05, .42), .3)
    return smin(d, cone(p, (0, -.5, 0), (0, -1.02, 0), .44, .27), .16)
def bulbo():
    return sculpt(body, (-.9, -1.4, -.9), (.9, 1.2, .9), .045, 1500), lambda p, n, g: .6 + .4 * smoothstep(n[2], -.9, .3)
def skin(a, y): # raio da pele no ângulo `a`
    r = np.linspace(.02, .9, 200); pts = np.stack([np.cos(a) * r, np.full(200, y), np.sin(a) * r], 1)
    out = np.where(body(pts) > 0)[0]
    return r[out[0]] if len(out) else .05
def veias():
    g = np.random.default_rng(11); parts = []
    def line(a, y, end, wide, turn):
        last = None
        while y > end:
            r = skin(a, y) + .012; q = (math.cos(a) * r, y, math.sin(a) * r)
            if last: parts.append((last, q, wide, wide * .8)); wide *= .94
            last = q; y -= g.uniform(.09, .17); a += turn * g.uniform(.16, .42); turn = -turn
            if g.random() < .3 and wide > .011 and y > end + .3: line(a, y + .02, y - .34, wide * .6, turn)
    for i in range(9): line(i / 9 * TAU + g.uniform(-.2, .2), .5 - g.uniform(0, .3), -.98, .017, 1 if i % 2 else -1)
    def f(p):
        d = np.full(len(p), 9.)
        for a, b, r0, r1 in parts: d = smin(d, cone(p, a, b, r0, r1), .012)
        return d
    return sculpt(f, (-.8, -1.2, -.8), (.8, .7, .8), .015, 3600), lambda p, n, g: 1.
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
class Ceu(dict):
    def __missing__(self, key): return (255, 255, 255)
def main():
    reset(); out = [(n, *f()) for n, f in (("Bulbo", bulbo), ("Veias", veias))]
    ceu, _ = poente(); tons = {tuple(np.round(p, 5)): tinta(p) / 255 for p in ceu.P}
    export("Borracha", [(n, m, INK, t, V(0, 0, 0), None) for n, m, t in out] + [("Poente", ceu, Ceu(), lambda p, n, g: tons[tuple(np.round(p, 5))], V(0, 0, 0), None)], sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2:
        m = {n: (a, b) for n, a, b in out}; shots = []
        pele = {"base": (246, 240, 230), "sombra": (206, 194, 190)}; ferro = {"base": (62, 34, 40), "sombra": (34, 18, 24)}; brasa = {"base": (255, 176, 70), "sombra": (255, 90, 40)}
        for n, c, x in (("Bulbo", pele, -1.2), ("Bulbo", ferro, 1.2), ("Veias", brasa, 1.2)):
            T = np.eye(4); T[:3, :3] = rot(0, 0, -50); T[:3, 3] = (x, 0, 0); shots.append((m[n][0], c, m[n][1], T))
        T = np.eye(4); T[:3, :3] *= 60; shots.append((ceu, Ceu(), lambda p, n, g: tons[tuple(np.round(p, 5))], T))
        photo(shots, sys.argv[2], (0, -7, 1.6), (0, 0, 0), 50, (1100, 600))
if __name__ == "__main__": main()
