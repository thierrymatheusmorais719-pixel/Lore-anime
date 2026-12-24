"""Peças da mão com dedos: a palma e o pedaço de dedo, quadrados e com a quina de leve arredondada, no jeito do avatar de blocos.
O HandSign monta 1 palma e 15 pedaços por mão e dobra as juntas. Brancas: recebem a cor da pele do jogador.

Uso: python dedos.py pasta_saida
"""
import itertools, sys
from sculpt import *

def block(size, cut):
    """Caixa com quinas chanfradas em dois passos; as faces continuam planas."""
    m = Mesh(); h = V(*size) / 2; k = [math.radians(a) for a in (0, 45, 90)]
    def put(p, n): m.P.append(V(*p)); m.N.append(V(*n) / np.linalg.norm(n)); return len(m.P) - 1
    def face(ids, out):
        for t in ((0, 1, 2), (0, 2, 3))[:len(ids) - 2]:
            a, b, c = (ids[i] for i in t); f = np.cross(m.P[b] - m.P[a], m.P[c] - m.P[a]); m.T.append((a, b, c) if f @ out > 0 else (a, c, b)); m.G.append("base")
    for ax in range(3): # seis faces planas
        u, v = [i for i in range(3) if i != ax]
        for s in (1, -1):
            n = V(0, 0, 0); n[ax] = s; ids = []
            for a, b in ((1, 1), (-1, 1), (-1, -1), (1, -1)): p = V(0, 0, 0); p[ax] = s * h[ax]; p[u] = a * (h[u] - cut); p[v] = b * (h[v] - cut); ids.append(put(p, n))
            face(ids, n)
    for ax in range(3): # doze arestas
        u, v = [i for i in range(3) if i != ax]
        for a, b in itertools.product((1, -1), repeat=2):
            row = []
            for t in k:
                n = V(0, 0, 0); n[u] = a * math.cos(t); n[v] = b * math.sin(t); c = V(0, 0, 0); c[u] = a * (h[u] - cut); c[v] = b * (h[v] - cut); pair = []
                for e in (1, -1): p = c + n * cut; p[ax] = e * (h[ax] - cut); pair.append(put(p, n))
                row.append(pair)
            for i in range(2): face([row[i][0], row[i][1], row[i + 1][1], row[i + 1][0]], m.N[row[i][0]] + m.N[row[i + 1][0]])
    for sx, sy, sz in itertools.product((1, -1), repeat=3): # oito cantos
        s = V(sx, sy, sz); c = s * (h - cut); mid = s / math.sqrt(3); tip = put(c + mid * cut, mid); ring = []
        for a, b in ((0, 1), (1, 2), (2, 0)):
            for t in k[:2]: n = V(0, 0, 0); n[a] = s[a] * math.cos(t); n[b] = s[b] * math.sin(t); ring.append(put(c + n * cut, n))
        for i in range(6): face([tip, ring[i], ring[(i + 1) % 6]], s)
    return m

if __name__ == "__main__":
    reset(); SKIN = {"base": (250, 250, 250)}
    export("Dedos", [("Palma", block((.36, .86, .64), .035), SKIN, lambda p, n, g: 1.), ("Falange", block((.19, .19, .34), .024), SKIN, lambda p, n, g: 1.)], sys.argv[1], "Modelo original do jogo")
