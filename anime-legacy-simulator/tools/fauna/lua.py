"""Lua do golpe Noite da Lua Rubra: uma esfera lisa e duas cascas finas com as manchas (mares e crateras) recortadas em curva.
Cada peça é de uma cor só: quem pinta é o jogo (VfxArtes.moon). Raio 1, face virada para -Y.

Uso: python lua.py pasta_saida [foto.png]
"""
import sys
from sculpt import *

def globe(n):
    """Icosfera: triângulos quase iguais, sem polo."""
    t = (1 + 5 ** .5) / 2; P = [(-1, t, 0), (1, t, 0), (-1, -t, 0), (1, -t, 0), (0, -1, t), (0, 1, t), (0, -1, -t), (0, 1, -t), (t, 0, -1), (t, 0, 1), (-t, 0, -1), (-t, 0, 1)]
    P = [np.array(p, float) / np.linalg.norm(p) for p in P]
    T = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    for _ in range(n):
        seen, out = {}, []
        def mid(a, b):
            k = (min(a, b), max(a, b))
            if k not in seen: q = P[a] + P[b]; P.append(q / np.linalg.norm(q)); seen[k] = len(P) - 1
            return seen[k]
        for a, b, c in T: x, y, z = mid(a, b), mid(b, c), mid(c, a); out += [(a, x, z), (b, y, x), (c, z, y), (x, y, z)]
        T = out
    return P, T
def mesh(P, T, r):
    m = Mesh(); m.P = [p * r for p in P]; m.N = [p / np.linalg.norm(p) for p in P]; m.T = list(T); m.G = ["base"] * len(T); return m
def cut(P, T, f, r):
    """Fica só a parte da esfera em que f > 0, cortando os triângulos bem na linha."""
    v = [f(p) for p in P]; Q, seen, out = [], {}, []
    def old(i):
        if i not in seen: seen[i] = len(Q); Q.append(P[i])
        return seen[i]
    def edge(a, b):
        k = (min(a, b), max(a, b))
        if k not in seen: u = v[a] / (v[a] - v[b]); q = P[a] + (P[b] - P[a]) * u; seen[k] = len(Q); Q.append(q / np.linalg.norm(q))
        return seen[k]
    for t in T:
        ring = []
        for i in range(3):
            a, b = t[i], t[(i + 1) % 3]
            if v[a] > 0: ring.append(old(a))
            if (v[a] > 0) != (v[b] > 0): ring.append(edge(a, b))
        out += [(ring[0], ring[i], ring[i + 1]) for i in range(1, len(ring) - 1)]
    return mesh(Q, out, r)
R = np.random.default_rng(11); WAVES = [(R.normal(size=3) * k, R.uniform(0, 6.28), 1 / k) for k in (1.6, 1.9, 2.4, 3.3, 4.6, 7, 11) for _ in range(3)]
rough = lambda p: sum(math.sin(p @ k + o) * w for k, o, w in WAVES)
def spots(n, lo, hi, seed):
    r = np.random.default_rng(seed); out = []
    while len(out) < n:
        d = r.normal(size=3); d /= np.linalg.norm(d); s = lo + (hi - lo) * r.random() ** 2.4
        if d[1] < .1 and all(np.linalg.norm(d - e) > (s + q) * 1.15 for e, q in out): out.append((d, s))
    return out
PITS = spots(60, .018, .085, 5)
pit = lambda p: max(s * (1 + .08 * rough(p * 3)) - np.linalg.norm(p - d) for d, s in PITS)
sea = lambda p: rough(p) - .02 + .5 * min(0, -p[1])
WHITE = {"base": (255, 255, 255)}; one = lambda p, n, g: 1
if __name__ == "__main__":
    reset(); P, T = globe(4); P5, T5 = globe(5)
    front = [t for t in T5 if min(P5[i][1] for i in t) < .15]
    items = [("Disco", mesh(P, T, 1.)), ("Mares", cut(P5, front, sea, 1.003)), ("Crateras", cut(P5, front, pit, 1.006))]
    export("Lua", [(n, m, WHITE, one, V(0, 0, 0), None) for n, m in items], sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2: photo([(m, {"base": c}, one, None) for (n, m), c in zip(items, ((214, 16, 20), (128, 2, 12), (84, 0, 8)))], sys.argv[2], (0, -5, .6), (0, 0, 0), 30, (700, 700))
