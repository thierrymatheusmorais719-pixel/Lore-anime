"""A onda de ar de um rugido ou de um impacto: casca fina em cone, com a frente em aro cheio e a parte de trás rasgada em línguas de tamanhos
diferentes, como o ar que condensa em volta de um estrondo. Aro de raio 1 na origem, virado para a frente (o olhar); as línguas vão para trás até 1.
Branca: quem usa dá a cor. Modelo original.   Uso: python sopro.py pasta_saida [foto.png]"""
import sys
from sculpt import *

def sopro(seed, count):
    m = Mesh(); rng = np.random.default_rng(seed); rows, n = 9, count * 8; tips = rng.uniform(.35, 1, count) * np.where(np.arange(count) % 3 == 0, 1, .7); grid = []
    for i in range(n):
        a = i / n * math.tau; u = i / 8; k = int(u) % count; f = u - int(u); peak = math.sin(math.pi * f) ** .7; long = .1 + tips[k] * peak; ripple = 1 + .035 * math.sin(a * 5 + seed) + .025 * math.sin(a * 11 + 2)
        line = []
        for j in range(rows):
            t = j / (rows - 1); r = (1 - .42 * (long * t) ** .8) * ripple; twist = a + .35 * long * t; line.append(V(r * math.cos(twist), long * t - .06 * (1 - t) ** 2, r * math.sin(twist)))
        grid.append(line)
    rim = .05 # a frente é grossa; atrás a casca acaba em fio
    for side in (1, -1):
        base = len(m.P)
        for i in range(n):
            for j in range(rows):
                p = grid[i][j]; out = V(p[0], 0, p[2]); out /= np.linalg.norm(out); w = rim * (1 - j / (rows - 1)) ** 1.5; m.P.append(p + out * w * side); q = out * side + V(0, -.5 if j == 0 else .35 * side, 0); m.N.append(q / np.linalg.norm(q))
        for i in range(n):
            for j in range(rows - 1):
                a, b, c, d = base + i * rows + j, base + (i + 1) % n * rows + j, base + (i + 1) % n * rows + j + 1, base + i * rows + j + 1
                for t in ((a, b, c), (a, c, d)):
                    g = np.cross(m.P[t[1]] - m.P[t[0]], m.P[t[2]] - m.P[t[0]])
                    if np.linalg.norm(g) < 1e-10: continue
                    m.T.append(t if g @ m.N[t[0]] > 0 else (t[0], t[2], t[1])); m.G.append("base")
    top = len(m.P) # fecha o aro da frente
    for i in range(n):
        for side in (1, -1): m.P.append(m.P[(0 if side == 1 else n * rows) + i * rows]); m.N.append(V(0, -1, 0))
    for i in range(n):
        a, b, c, d = top + i * 2, top + i * 2 + 1, top + (i + 1) % n * 2 + 1, top + (i + 1) % n * 2
        for t in ((a, b, c), (a, c, d)):
            g = np.cross(m.P[t[1]] - m.P[t[0]], m.P[t[2]] - m.P[t[0]]); m.T.append(t if g[1] < 0 else (t[0], t[2], t[1])); m.G.append("base")
    return m
def main():
    reset(); out = [("Sopro%d" % (i + 1), sopro(s, c)) for i, (s, c) in enumerate(((4, 15), (9, 19)))]
    export("Sopro", [(n, m, {"base": (255, 255, 255)}, None, V(0, 0, 0), None) for n, m in out], sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2: photo([(m, {"base": (255, 200, 110)}, None, np.array([[1, 0, 0, i * 2.6 - 1.3], [0, 1, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1]])) for i, (n, m) in enumerate(out)], sys.argv[2], (4, -5, 2), (0, 0, 0), 45, (1100, 560))
if __name__ == "__main__": main()
