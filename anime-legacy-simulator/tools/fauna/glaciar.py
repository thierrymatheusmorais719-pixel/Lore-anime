"""Gelo esculpido para os poderes: cachos de cristal, lança e placa de gelo do chão. Desenho original.

Uso: python glaciar.py pasta_saida [foto.png]. Cristais com altura 1 e base na origem; lança com comprimento 1 (ponta em -Y); placa com raio 1.
"""
import sys
from sculpt import *

unit = lambda v: v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
glow = {} # brilho de cada vértice: fundo na base, quase branco nas quinas e na ponta
def facet(m, pts, light, away):
    """Um plano liso do cristal (vértices próprios, para a quina ficar viva). `light` = brilho por vértice; `away` = ponto do miolo."""
    P = np.array(pts, float); n = np.cross(P[1] - P[0], P[2] - P[0]); L = np.linalg.norm(n)
    if L < 1e-9: return
    n = n / L; order = list(range(len(P)))
    if (P.mean(0) - away) @ n < 0: n, order = -n, order[::-1]
    base = len(P); m.add(P, np.tile(n, (base, 1)), [(order[0], order[i], order[i + 1]) for i in range(1, base - 1)], "base")
    for p, l in zip(P, light): glow[tuple(p), tuple(np.round(n, 4))] = l
def crystal(m, g, foot, axis, length, r, sides=6, cut=.62):
    """Prisma de lados desiguais que afina de leve, com uma ponta cortada torta e uma nervura clara em cada quina."""
    axis = unit(np.array(axis, float)); a = unit(np.cross(axis, V(.3, 1, .2))); b = np.cross(axis, a); t = (np.arange(sides) + g.uniform(-.25, .25, sides)) / sides * 2 * math.pi; k = g.uniform(.75, 1.15, sides)
    ring = lambda h, s: [foot + axis * length * (h if np.isscalar(h) else h[i]) + (a * math.cos(t[i]) + b * math.sin(t[i])) * r * k[i] * s for i in range(sides)]
    low, waist, high = ring(0, .82), ring(.3, 1), ring(cut + g.uniform(-.12, .1, sides), .82); tip = foot + axis * length + (a * g.uniform(-1, 1) + b * g.uniform(-1, 1)) * r * .3
    for i in range(sides):
        j = (i + 1) % sides; s = g.uniform(.72, 1.05) # cada face pega a luz de um jeito
        for A, B, la, lb in ((low, waist, .3, .52), (waist, high, .52, .82)):
            mid0, mid1 = [(X[i] + X[j]) / 2 for X in (A, B)]; e = .22
            f0, g0, f1, g1 = [X[i] + (X[j] - X[i]) * q for X in (A, B) for q in (e, 1 - e)]; core = foot + axis * length * .4
            facet(m, [A[i], f0, f1, B[i]], [min(1, la + .2), la * s, lb * s, min(1, lb + .2)], core); facet(m, [f0, g0, g1, f1], [la * s, la * s * .9, lb * s * .9, lb * s], core); facet(m, [g0, A[j], B[j], g1], [la * s, min(1, la + .2), min(1, lb + .2), lb * s], core)
        facet(m, [high[i], high[j], tip], [.95 * s, .9 * s, 1], foot + axis * length * .4)
def cluster(seed, kids, spread):
    g = np.random.default_rng(seed); m = Mesh(); lean = V(g.uniform(-.1, .1), g.uniform(-.1, .1), 1); crystal(m, g, V(0, 0, -.12), lean, 1.1, .135)
    for i in range(kids): # os menores nascem em volta e abrem para fora
        t = (i + g.uniform(-.3, .3)) / kids * 2 * math.pi; d = V(math.cos(t), math.sin(t), 0); L = g.uniform(.34, .78); crystal(m, g, d * g.uniform(.08, .17) + V(0, 0, -.1), V(0, 0, 1) + d * spread * g.uniform(.6, 1.3), L, .05 + L * .075, int(g.integers(5, 7)))
    for i in range(7): # lascas no pé
        t = g.uniform(0, 6.28); d = V(math.cos(t), math.sin(t), 0); crystal(m, g, d * g.uniform(.13, .24) + V(0, 0, -.05), V(0, 0, .8) + d * 1.1, g.uniform(.1, .22), .035, 5, .4)
    return m
def spear():
    g = np.random.default_rng(9); m = Mesh(); crystal(m, g, V(0, .42, 0), V(0, -1, 0), .92, .05, 6, .5)
    for i in range(5): t = i / 5 * 2 * math.pi + g.uniform(-.2, .2); d = V(math.cos(t), 0, math.sin(t)); crystal(m, g, V(0, .3, 0) + d * .025, V(0, .85, 0) + d * g.uniform(.35, .7), g.uniform(.2, .34), .022, 5, .35)
    return m
def plate():
    """Gelo no chão: placas quebradas que se encaixam, com vãos entre elas, e dedos de geada avançando na borda."""
    from scipy.spatial import Voronoi
    g = np.random.default_rng(12); P = [np.zeros(2)]
    for _ in range(4000): # pontos soltos, com distâncias bem diferentes: cacos grandes e pequenos misturados, nada de favo
        q = g.uniform(-.95, .95, 2)
        if np.hypot(*q) < .95 and min(np.hypot(*(q - o)) for o in P) > .07 + .16 * abs(math.sin(q[0] * 3.1 + 1) * math.cos(q[1] * 2.7)): P.append(q)
    P = np.array(P); out = np.array([[math.cos(t) * q, math.sin(t) * q] for t, q in zip(np.arange(26) / 26 * 2 * math.pi, g.uniform(1.02, 1.3, 26))]); v = Voronoi(np.concatenate([P, out])); m = Mesh()
    for i, c in enumerate(P):
        reg = v.regions[v.point_region[i]]
        if -1 in reg or not reg: continue
        q = v.vertices[reg]; q = q[np.argsort(np.arctan2(*(q - c).T[::-1]))]; q = c + (q - c) * .988; q = np.array([x if np.hypot(*x) < 1 else x / np.hypot(*x) for x in q]); h = g.uniform(.012, .04); tilt = g.normal(0, .06, 2); s = g.uniform(.62, 1)
        lift = lambda x, z: V(x[0], x[1], z + (x - c) @ tilt); top = [lift(c + (x - c) * .965, h) for x in q]; mid = lift(c, h + .006); n = len(q)
        for k in range(n):
            j = (k + 1) % n; facet(m, [mid, top[k], top[j]], [s * .7, s * .9, s * .9], V(c[0], c[1], -1)); facet(m, [top[k], top[j], lift(q[j], -.01), lift(q[k], -.01)], [1, 1, .5, .5], V(c[0], c[1], -.2))
    for i in range(34):
        t = g.uniform(0, 6.28); d = V(math.cos(t), math.sin(t), 0); crystal(m, g, d * g.uniform(.86, .96) + V(0, 0, .004), d + V(0, 0, .05), g.uniform(.1, .24), .018, 4, .3)
    return m
ICE = {"base": (255, 255, 255)}
def main():
    reset(); out = [("Cristal1", cluster(3, 5, .55)), ("Cristal2", cluster(8, 6, .8)), ("Cristal3", cluster(21, 4, .4)), ("Lanca", spear()), ("Placa", plate())]
    shade = lambda p, n, g: .3 + .7 * glow.get((tuple(p), tuple(np.round(n, 4))), .8)
    export("Glaciar", [(n, m, ICE, shade, V(0, 0, 0), None) for n, m in out], sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2:
        shots = [(m, {"base": (170, 220, 255)}, shade, np.array([[s, 0, 0, x], [0, s, 0, y], [0, 0, s, 0], [0, 0, 0, 1]])) for (n, m), s, x, y in zip(out, (3, 3, 3, 3, 2), (-3.6, -.8, 1.9, 4.2, -.6), (1, 1, 1, 0, -2.6))]
        photo(shots, sys.argv[2], (0, -9, 6.5), (0, -.4, .8), 40, (1400, 800))
if __name__ == "__main__": main()
