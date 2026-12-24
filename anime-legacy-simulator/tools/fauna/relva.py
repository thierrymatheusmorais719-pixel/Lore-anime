"""Relva: a moita leve que cobre a ilha inteira. Cada lâmina é um triângulo só (frente e verso), larga e dobrada pelo vento;
de perto o jogo soma as moitas detalhadas de mata.py. Cinza-clara: o jogo pinta com a cor do chão.

Uso: python relva.py pasta_saida [foto.png]
"""
import sys
from mata import *

def tufts(seed, blades, tall, spread=5.4, wide=.2):
    r = np.random.default_rng(seed); m = Mesh()
    for i in range(blades):
        k = (i + .5) / blades; a = i * 2.39996 + r.uniform(-.2, .2); d = math.sqrt(k) * spread; root = V(math.cos(a) * d, math.sin(a) * d, -.14); h = tall * r.uniform(.6, 1.25); t = r.uniform(0, 6.28)
        o = V(math.cos(t), math.sin(t), 0); s = V(-o[1], o[0], 0) * wide * r.uniform(.8, 1.35); g = ("a", "b", "c")[r.integers(3)]; n = V(0, 0, 1.) + o * .25; n /= np.linalg.norm(n)
        for back in (0, 1):
            j = len(m.P); m.P += [root - s, root + s, root + o * h * r.uniform(.25, .7) + V(0, 0, h)] if not back else m.P[j - 3:j]; m.N += [n] * 3; m.T.append((j, j + 2, j + 1) if back else (j, j + 1, j + 2)); m.G.append(g)
    return m
if __name__ == "__main__":
    reset(); items = [("Relva1", tufts(3, 58, 1.3), GRASS, blade(1.3)), ("Relva2", tufts(8, 52, 1.6), GRASS, blade(1.6))]
    export("Relva", items, sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2:
        c = {"a": (74, 112, 40), "b": (92, 134, 48), "c": (126, 164, 66)}; put = []
        for x in range(-3, 4):
            for y in range(-2, 5): M = np.eye(4); q = (x * 7 + y * 3) % 5; M[:2, :2] = [[math.cos(q), -math.sin(q)], [math.sin(q), math.cos(q)]]; M[0, 3] = x * 8.5; M[1, 3] = y * 8.5; n, m, _, sh = items[(x + y) % 2]; put.append((m, c, sh, M))
        photo(put, sys.argv[2], (0, -34, 9), (0, 4, 0), 40, (1200, 600))
