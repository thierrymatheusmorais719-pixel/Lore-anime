"""Orbe do sopro da Enko, desenho próprio do jogo: placas pretas de casca, separadas por rachaduras tortas (a luz roxa é uma bola acesa por baixo,
que aparece só onde a casca abriu), e as línguas de fogo roxo que saem dela, esculpidas em volume. Raio 1 (a casca); chama com 1 de altura.

Uso: python orbe.py pasta_saida [foto.png]
"""
import sys
from scipy.spatial import SphericalVoronoi
from sculpt import *

rng = np.random.default_rng(11)
W3 = {"base": (255, 255, 255)}
unit = lambda v: np.asarray(v, float) / max(1e-9, np.linalg.norm(v))
def wob(p, s): return math.sin(p[0] * s + 1.7 * math.sin(p[1] * s * .8)) * math.sin(p[1] * s * 1.1 + 2) + math.sin(p[2] * s * 1.3 + 1.2 * math.sin(p[0] * s * .6)) * .6
def crack(a, b, n=3): # beirada quebrada entre dois cantos: igual para as duas placas vizinhas
    r = np.random.default_rng(int(abs(a @ (3.1, 5.7, 9.3) + b @ (3.1, 5.7, 9.3)) * 1e6) % 2 ** 32); flip = tuple(a) > tuple(b); pts = [b, a] if flip else [a, b]; amp = .2 * np.linalg.norm(a - b)
    for _ in range(n):
        out = [pts[0]]
        for p, q in zip(pts, pts[1:]): side = unit(np.cross(p, q)); out += [unit((p + q) / 2 + side * amp * r.uniform(-1, 1)), q]
        pts, amp = out, amp * .5
    return pts[::-1] if flip else pts
def casca(count=38):
    i = np.arange(count) + .5; z = 1 - 2 * i / count; a = i * 2.39996; r = np.sqrt(1 - z * z); P = np.column_stack([r * np.cos(a), r * np.sin(a), z]) + rng.normal(0, .13, (count, 3)); P /= np.linalg.norm(P, axis=1, keepdims=True)
    sv = SphericalVoronoi(P); sv.sort_vertices_of_regions(); m = Mesh(); C = []
    for c, reg in zip(P, sv.regions):
        rim = []
        for k in range(len(reg)): rim += crack(sv.vertices[reg[k]], sv.vertices[reg[(k + 1) % len(reg)]], 2)[:-1]
        mid = unit(np.mean(rim, 0)); high = 1 + rng.uniform(-.015, .03); edge = []
        for p in rim: # a rachadura é larga em uns lugares e um fio em outros
            wide = .012 + .05 * max(0, .5 + .5 * wob(p, 2.6)) ** 1.6; way = mid - p; edge.append(unit(p + unit(way) * min(wide, np.linalg.norm(way) * .6)))
        n = len(edge); rows, tone = [], []
        for t, h, s in ((.42, 1.0, .5), (.8, .996, .62), (.96, .982, 1.0), (1, .955, 1.6), (1, .8, 2.6)): rows.append([unit(mid + (p - mid) * t) * (h * high + .012 * wob(p * t + mid, 9) * (t < .95)) for p in edge]); tone.append(s)
        V_ = [mid * high] + [p for row in rows for p in row]; T = [(0, 1 + k, 1 + (k + 1) % n) for k in range(n)]
        for q in range(4):
            for k in range(n): a, b = 1 + q * n + k, 1 + q * n + (k + 1) % n; T += [(a, a + n, b + n), (a, b + n, b)]
        V_ = np.array(V_); N = np.zeros_like(V_); T2 = []
        for t in T:
            g = np.cross(V_[t[1]] - V_[t[0]], V_[t[2]] - V_[t[0]]); w = np.mean(V_[list(t)], 0); s = 1 if g @ (w - mid * .6) > 0 else -1; T2.append(t if s > 0 else (t[0], t[2], t[1]))
            for q in t: N[q] += g * s
        N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9); m.add(V_, N, T2, "base"); C += [.42] + [s for s in tone for _ in range(n)]
    table = {tuple(np.round(p, 4)): c for p, c in zip(m.P, C)}
    def look(p, n, g): c = table[tuple(np.round(p, 4))]; return np.clip(np.array((20, 14, 28)) * c + max(0, c - 1) * np.array((44, 6, 78)), 0, 255) / 255
    return m, look
def chama(seed): # labareda: corpo cheio que torce para cima e solta duas pontas
    r = np.random.default_rng(seed); s = r.uniform(0, 6)
    def line(k): return V(math.sin(k * 3.1 + s) * .1 * k + .1 * k * k, math.cos(k * 2.6 + s) * .08 * k, k)
    K = np.linspace(0, 1, 13); R = [.128 * (math.sin(math.pi * min(1, k * .62 + .26)) ** 1.2) * (1 - k) ** .55 + .004 for k in K]; fork = [(.3, V(.2, .05, .38), .062), (.5, V(-.18, -.07, .32), .05)]
    def f(p):
        d = np.full(len(p), 9.)
        for a, b, ra, rb in zip(K, K[1:], R, R[1:]): d = smin(d, cone(p, line(a), line(b), ra, rb), .04)
        for k, way, w in fork: a = line(k); m_ = a + way * .5 + V(0, 0, -.04); d = smin(smin(d, cone(p, a, m_, w * 1.25, w * .75), .05), cone(p, m_, a + way, w * .75, .004), .03)
        return d + .012 * np.sin(p[:, 2] * 17 + 4 * np.arctan2(p[:, 1], p[:, 0]) + s)
    m = sculpt(f, (-.5, -.5, -.3), (.6, .5, 1.1), .024, 900); LOW, MID, TOP = np.array((206, 120, 255.)), np.array((132, 34, 240.)), np.array((52, 8, 120.))
    def look(p, n, g): k = float(np.clip(p[2] * 1.15 + .1 * math.sin(p[0] * 14 + s), 0, 1)); return (LOW + (MID - LOW) * min(1, k * 2.4) if k < .42 else MID + (TOP - MID) * (k - .42) / .58) / 255
    return m, look
def main():
    reset(); items = []; shots = []
    for name, (m, look) in (("Casca", casca()), ("Chama1", chama(1)), ("Chama2", chama(5)), ("Chama3", chama(9))): items.append((name, m, W3, look, V(0, 0, 0), None))
    export("Orbe", items, sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2:
        ball = sculpt(lambda p: np.linalg.norm(p, axis=1) - .9, (-1,) * 3, (1,) * 3, .06, 3000); shots = [(items[0][1], W3, items[0][3], None), (ball, {"base": (176, 70, 255)}, None, None)]
        for k in range(3): M = np.eye(4); M[:3, 3] = V(1.7 + k * .9, 0, -.4); shots.append((items[1 + k][1], W3, items[1 + k][3], M))
        photo(shots, sys.argv[2], (1.2, -7, 1.2), (1.2, 0, 0), 50, (1300, 700), (1, 2, 3, 4))
if __name__ == "__main__": main()
