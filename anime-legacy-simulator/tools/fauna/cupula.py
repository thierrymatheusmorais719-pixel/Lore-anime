"""A casca dos domínios: cacos que se encaixam numa meia esfera (raio 1) e a rede de rachaduras nas emendas deles.

Uso: python cupula.py pasta_saida [foto.png]. Por fora o caco é quase preto; por dentro e na quina ele é claro, e quem usa dá a cor.
"""
import sys
from sculpt import *
from energia import ribbon, unit, swell, glow
from scipy.spatial import SphericalVoronoi

def cells(n=58, seed=5):
    g = np.random.default_rng(seed); i = np.arange(n) + .5; z = 1 - 2 * i / n; a = i * 2.39996
    P = unit(np.stack([np.cos(a) * np.sqrt(1 - z * z), np.sin(a) * np.sqrt(1 - z * z), z], 1) + g.normal(size=(n, 3)) * .085)
    v = SphericalVoronoi(P); v.sort_vertices_of_regions(); return P, v
def arc(a, b, k):
    w = math.acos(np.clip(a @ b, -1, 1)); t = np.linspace(0, 1, k + 1)[:, None]; return (np.sin((1 - t) * w) * a + np.sin(t * w) * b) / math.sin(w) if w > 1e-6 else np.repeat(a[None], k + 1, 0)
def shard(c, loop, thick=.035):
    m = Mesh(); L = len(loop); mid = unit(c * .5 + loop * .5)
    for r, s, g in ((1., 1, "fora"), (1 - thick, -1, "dentro")):
        P = np.vstack([c[None], mid, loop]) * r; T = []
        for i in range(L):
            j = (i + 1) % L; T += [(0, 1 + i, 1 + j), (1 + i, 1 + L + i, 1 + L + j), (1 + i, 1 + L + j, 1 + j)]
        T = [t if np.cross(P[t[1]] - P[t[0]], P[t[2]] - P[t[0]]) @ P[t[0]] * s > 0 else (t[0], t[2], t[1]) for t in T]; m.add(P, P / r * s, T, g)
    for i in range(L): # quina
        a, b = loop[i], loop[(i + 1) % L]; n = unit(np.cross(a, b)); n = n if n @ (a - c) > 0 else -n; Q = np.array([a, b, b * (1 - thick), a * (1 - thick)]); t = [(0, 1, 2), (0, 2, 3)]
        m.add(Q, np.repeat(n[None], 4, 0), t if np.cross(Q[1] - Q[0], Q[2] - Q[0]) @ n > 0 else [(0, 2, 1), (0, 3, 2)], "quina")
    return m
PAINT = {"fora": (16, 15, 20), "dentro": (120, 120, 120), "quina": (255, 255, 255), "base": (255, 255, 255)}
def main():
    reset(); P, v = cells(); out = []; web = Mesh(); seen = set(); g = np.random.default_rng(8)
    for c, reg in zip(P, v.regions):
        if c[2] < -.12: continue
        q = v.vertices[reg]; loop = np.vstack([arc(q[i], q[(i + 1) % len(q)], 2)[:-1] for i in range(len(q))]); out.append(("Caco%d" % (len(out) + 1), shard(c, loop)))
        for i in range(len(reg)):
            k = tuple(sorted((reg[i], reg[(i + 1) % len(reg)])))
            if k in seen: continue
            seen.add(k); a = arc(q[i], q[(i + 1) % len(q)], 5); w = .006 + .006 * g.random(); a = a * 1.004; ribbon(web, a, a, w, .006)
            if g.random() < .6: # trinca que se perde no meio do caco
                s = a[int(g.integers(1, 5))]; e = unit(s + (c - s) * g.uniform(.4, .8) + g.normal(size=3) * .05); b = arc(unit(s), e, 4) * 1.004; b[1:-1] += g.normal(size=b[1:-1].shape) * .008; ribbon(web, b, b, .006 * (1 - np.linspace(0, 1, 5)) + .0008, .004)
    shade = lambda p, n, k: 1
    export("Cupula", [(n, m, PAINT, shade, V(0, 0, 0), None) for n, m in out] + [("Trinca", web, PAINT, lambda p, n, g: .6 + .4 * glow.get(tuple(p), 1), V(0, 0, 0), None)], sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2:
        shots = []
        for i, (n, m) in enumerate(out):
            c = np.mean(m.P, 0); d = unit(c) * (.12 + .3 * (i % 3) / 3) * (1 if c[0] > 0 else 0); shots.append((m, dict(PAINT, dentro=(120, 12, 24), quina=(255, 60, 70)), shade, np.array([[1, 0, 0, d[0]], [0, 1, 0, d[1]], [0, 0, 1, d[2]], [0, 0, 0, 1]])))
        photo(shots + [(web, {"base": (255, 60, 70)}, None, None)], sys.argv[2], (.6, -4.2, 1.6), (.2, 0, .4), 50, (1000, 700), glow=[len(shots)])
if __name__ == "__main__": main()
