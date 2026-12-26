"""Árvores vistas de longe: as mesmas copas, moita e troncos de copas.py e mata.py com cerca de um quarto dos triângulos.
O jogo troca uma pela outra conforme a distância da câmera (Foliage.distant). Mesmos nomes e mesmas medidas das originais.

Uso: python longe.py pasta_saida [foto.png]
"""
import sys
from sculpt import *
import copas, mata

def simple(m, tris, points):
    """Cada folha vira um losango de dois triângulos; o jogo mostra os dois lados (DoubleSided)."""
    leaf = next(i for i, g in enumerate(m.G) if g != "base"); core = [t for t in m.T[:leaf]]; out = Mesh(); first = min(m.T[leaf]); out.P, out.N = list(m.P), list(m.N); out.T, out.G = core, ["base"] * len(core)
    for j in range(first, len(m.P), points):
        g = m.G[leaf + (j - first) // points * tris]; up = m.N[j]
        for t in ((0, 1, 2), (0, 2, 3)):
            a, b, c = (np.array(m.P[j + i]) for i in t); t = t if np.cross(b - a, c - a) @ np.array(up) > 0 else t[::-1]; out.T.append(tuple(j + i for i in t)); out.G.append(g)
    return out

def main():
    reset(); items, full = [], []
    for name, big, small in (("Pinho", lambda: copas.pine(4), lambda: simple(copas.pine(4), 6, 7)), ("Copa1", lambda: copas.crown(3, 9, 230, 260), lambda: simple(copas.crown(3, 9, 105, 130, 1.42), 6, 5)),
                             ("Copa2", lambda: copas.crown(8, 7, 210, 240), lambda: simple(copas.crown(8, 7, 95, 120, 1.42), 6, 5)), ("Copa3", lambda: copas.crown(21, 11, 250, 280), lambda: simple(copas.crown(21, 11, 115, 140, 1.42), 6, 5)),
                             ("Moita", lambda: copas.crown(30, 5, 120, 110, 1.5), lambda: simple(copas.crown(30, 5, 52, 60, 2.0), 6, 5))):
        one, m = big(), small(); q = np.array(one.P); lo, hi = q.min(0), q.max(0); size = hi - lo; mid = (lo + hi) / 2 # a mesma caixa da original
        for x in (one, m): x.P = [V(*np.clip((np.array(v) - mid) / size * 10, -5, 5)) for v in x.P]; x.N = [V(*(np.array(n) * size / np.linalg.norm(np.array(n) * size))) for n in x.N]
        for x in range(3): # encosta nos seis lados da caixa: o jogo estica pela caixa
            k = np.array(m.P)[:, x]; i, j = int(k.argmin()), int(k.argmax()); m.P[i][x], m.P[j][x] = -5, 5
        items.append((name, m, copas.C, copas.shade)); full.append(one)
    oak = lambda s: [(h, a + s, u, l, w) for h, a, u, l, w in ((5.0, .2, 4.2, 4.6, .42), (7.2, 2.4, 3.6, 4.3, .38), (8.0, 4.4, 3.4, 4.2, .36), (8.8, 1.3, 3.6, 2.4, .32), (8.9, 3.4, 4.2, 2., .3))]
    for name, args in (("Tronco1", dict(seed=1, height=9.4, r=1., tris=260, branches=oak(0))), ("Tronco2", dict(seed=12, height=9.6, r=.98, tris=260, roots=4, bend=.9, plates=9, branches=oak(1.1)[1:])),
                       ("Tronco3", dict(seed=23, height=9.2, r=1.06, tris=260, roots=6, bend=.7, plates=7, branches=oak(2.3))), ("TroncoPinho", dict(seed=31, height=15, r=.82, tris=180, roots=4, bend=.12, plates=8, top=.2, flare=1.25, branches=[(3.2 + i * .55, i * 2.4, -.15, 1.5, .11) for i in range(3)]))):
        m, info = mata.trunk(**args); items.append((name, m, mata.WOOD, mata.tint(info)))
    export("Longe", items, sys.argv[1], "Modelo original do jogo")
    for n, m, _, _ in items: print(n, len(m.T))
    if len(sys.argv) > 2:
        put = []
        col = {k: tuple(np.array(v) * np.array([.42, .70, .33])) for k, v in copas.C.items()}
        for row, group in enumerate((full, [i[1] for i in items[:5]])):
            for i, m in enumerate(group): M = np.eye(4); M[0, 3] = i * 12 - 24; M[2, 3] = 7 - row * 13; put.append((m, col, copas.shade, M))
        photo(put, sys.argv[2], (0, -110, 8), (0, 0, 0), 36, (1500, 700))
if __name__ == "__main__": main()
