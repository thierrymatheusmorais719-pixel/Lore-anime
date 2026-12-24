"""Folhagem do jogo: três copas de árvore irregulares, uma moita e uma cortina de folhas pendentes. São cinza-claras: o jogo
pinta cada uma com a cor da árvore. Cada peça ocupa uma caixa de 10 x 10 x 10 (o jogo estica para o tamanho da copa).

Uso: python copas.py pasta_saida [foto.png]
"""
import sys
from sculpt import *

C = {"base": (178, 178, 172), "f1": (206, 206, 198), "f2": (226, 226, 214), "f3": (246, 246, 226)}
def shade(p, n, g): # escuro embaixo e no miolo, claro em cima
    return min(1.03, .60 + .034 * (p[2] + 5) + .16 * max(0, n[2]) - .10 * max(0, -n[2]))

def crown(seed, lobes, leaves, core, big=1.):
    """Miolo de poucas faces coberto de folhas pontudas dobradas ao meio, viradas para fora e um pouco para baixo."""
    r = np.random.default_rng(seed); L = []
    for i in range(lobes):
        a = i * 2.4 + r.uniform(-.4, .4); z = r.uniform(-1.6, 1.9) if i else 1.7; d = r.uniform(1.7, 2.9) if i else .3; s = r.uniform(1.35, 2.1)
        L.append(((math.cos(a) * d, math.sin(a) * d, z), (s * r.uniform(1, 1.3), s * r.uniform(1, 1.3), s * r.uniform(.6, .8)), (r.uniform(-14, 14), r.uniform(-14, 14), r.uniform(0, 90))))
    def f(p):
        d = ellipsoid(p, (0, 0, .2), (2.5, 2.5, 1.7))
        for c, s, e in L: d = smin(d, ellipsoid(p, c, s, e), .3)
        return d
    m = sculpt(f, (-6.5, -6.5, -5), (6.5, 6.5, 6), .4, core); base = [np.array(x) for x in m.P]; nor = [np.array(x) for x in m.N]
    tri = np.array(m.T); area = np.array([np.linalg.norm(np.cross(base[b] - base[a], base[c] - base[a])) for a, b, c in tri]); pick = r.choice(len(tri), leaves, p=area / area.sum())
    for k in pick:
        w = r.dirichlet((1, 1, 1)); at = sum(w[i] * base[tri[k][i]] for i in range(3)); n = sum(w[i] * nor[tri[k][i]] for i in range(3)); n /= np.linalg.norm(n)
        out = n + np.array([0, 0, -.55]) + r.normal(size=3) * .38; out /= np.linalg.norm(out); side = np.cross(out, n + r.normal(size=3) * .25); side /= max(1e-6, np.linalg.norm(side)); up = np.cross(side, out); up = up if up @ n > 0 else -up
        l, h = r.uniform(1.25, 2.0) * big, r.uniform(.42, .62) * big; root = at - n * .18
        q = [root, root + out * l * .45 + side * h + up * .05, root + out * l - up * .16 * l, root + out * l * .45 - side * h + up * .05, root + out * l * .45 + up * .26] # nervura levantada
        g = ("f1", "f2", "f2", "f3")[r.integers(4)]; j = len(m.P)
        for v in q: m.P.append(V(*v)); z = n * .8 + up * .45 + (v - at) * .12; m.N.append(V(*(z / np.linalg.norm(z))))
        for t in ((0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)):
            a, b, c = (np.array(q[i]) for i in t); t = t if np.cross(b - a, c - a) @ up > 0 else t[::-1]; m.T.append(tuple(j + i for i in t)); m.G.append(g)
        for t in ((0, 1, 2), (0, 2, 3)): # costas da folha
            a, b, c = (np.array(q[i]) for i in t); t = t if np.cross(b - a, c - a) @ up < 0 else t[::-1]; m.T.append(tuple(j + i for i in t)); m.G.append("base")
    return m
def pine(seed, tiers=8):
    """Pinheiro: saias de galhos pontudos e caídos, maiores embaixo, em volta de um miolo fino."""
    r = np.random.default_rng(seed); m = sculpt(lambda p: cone(p, (0, 0, -4), (0, 0, 5), 1.5, .12), (-3, -3, -7), (3, 3, 7), .3, 70)
    for t in range(tiers):
        k = t / (tiers - 1); z = -3.6 + 8.0 * k ** .92; reach = 5.2 * (1 - k) ** .85 + .75; n = max(5, int(15 - 9 * k)); off = r.uniform(0, 6.28)
        for i in range(n):
            a = off + i / n * 2 * math.pi + r.uniform(-.13, .13); l = reach * r.uniform(.82, 1.12); out = np.array([math.cos(a), math.sin(a), 0]); side = np.array([-out[1], out[0], 0]); up = np.array([0, 0, 1.])
            h = l * r.uniform(.24, .32) + .18; drop = l * r.uniform(.34, .48); root = up * (z + r.uniform(-.12, .12)) + out * .1; g = ("f1", "f2", "f2", "f3")[r.integers(4)]
            q = [root + up * .35, root + out * l * .55 + side * h - up * drop * .62, root + out * l - up * drop, root + out * l * .55 - side * h - up * drop * .62, root + out * l * .55 - up * drop * .14,
                 root + out * l * .3 + side * h * .75 - up * drop * .55, root + out * l * .3 - side * h * .75 - up * drop * .55] # galho dobrado no meio, com pontas dos lados
            j = len(m.P)
            for v in q: w = out * .7 + up * .75 + side * ((v @ side) * .5); m.P.append(V(*v)); m.N.append(V(*(w / np.linalg.norm(w))))
            for tri in ((0, 5, 4), (5, 1, 4), (1, 2, 4), (2, 3, 4), (3, 6, 4), (6, 0, 4)):
                A, B, D = (np.array(q[x]) for x in tri); tri = tri if np.cross(B - A, D - A) @ up > 0 else tri[::-1]; m.T.append(tuple(j + x for x in tri)); m.G.append(g)
    return m
def vine(p): # tiras de folhas penduradas, de comprimentos diferentes
    d = np.full(len(p), 9.); r = np.random.default_rng(5)
    for i in range(7):
        x = -4 + i * 1.33; n = r.uniform(4.5, 9.4); d = np.minimum(d, cone(p, (x, 0, 5), (x + r.uniform(-.4, .4), .2, 5 - n), .3, .1))
        for k in range(int(n / 1.05)): s = 1 if k % 2 else -1; z = 4.6 - k * 1.05; d = smin(d, cone(p, (x, 0, z), (x + s * .75, -.25, z - .8), .42, .06), .12)
    return d

def main():
    reset(); P, items = [], []
    for i, (name, m) in enumerate((("Pinho", pine(4)), ("Copa1", crown(3, 9, 230, 260)), ("Copa2", crown(8, 7, 210, 240)), ("Copa3", crown(21, 11, 250, 280)), ("Moita", crown(30, 5, 120, 110, 1.5)), ("Cortina", sculpt(vine, (-7, -7, -7), (7, 7, 7), .2, 900)))):
        q = np.array(m.P); lo, hi = q.min(0), q.max(0); size = np.maximum(hi - lo, .1); size = size if name != "Cortina" else np.array([size[0], 10, size[2]]); mid = (lo + hi) / 2
        m.P = [V(*((v - mid) / size * 10)) for v in q]; m.N = [V(*(np.array(n) * size / np.linalg.norm(np.array(n) * size))) for n in m.N]
        P.append((name, m, C, shade)); M = np.eye(4); M[0, 3] = i * 12 - 30; items.append((m, {k: tuple(np.array(v) * np.array([.42, .70, .33])) for k, v in C.items()}, shade, M))
    export("Folhagem", P, sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2: photo(items, sys.argv[2], (-6, -80, 22), (0, 0, 0), 48, (1500, 420))
if __name__ == "__main__": main()
