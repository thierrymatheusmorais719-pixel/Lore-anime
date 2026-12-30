"""O raio de verdade: canal finíssimo que quebra em todas as escalas (metade, metade da metade...), em 3D, com galhos que saem dele e afinam até
sumir. Fio1..3 vai de 0 a 1 na direção do olhar (raio 1 de abertura nos lados); Estalo1..3 são descargas saindo de um ponto para todos os lados,
raio 1. Brancos: quem usa dá a cor. Modelo original.

Uso: python faisca.py pasta_saida [foto.png]
"""
import sys
from sculpt import *

def tube(m, pts, rad, sides=3):
    P = [np.array(p, float) for p in pts]; rings = []; up = V(.3, .9, .2)
    for i, p in enumerate(P):
        d = P[min(len(P) - 1, i + 1)] - P[max(0, i - 1)]; d = d / max(1e-9, np.linalg.norm(d)); x = np.cross(d, up); x = x / max(1e-6, np.linalg.norm(x)); y = np.cross(d, x); up = y if np.linalg.norm(y) > .1 else up; at = len(m.P)
        for k in range(sides):
            a = k / sides * math.tau; n = x * math.cos(a) + y * math.sin(a); m.P.append(p + n * rad[i]); m.N.append(n)
        rings.append(at)
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            q = (k + 1) % sides
            for t in ((a + k, a + q, b + q), (a + k, b + q, b + k)):
                f = np.cross(m.P[t[1]] - m.P[t[0]], m.P[t[2]] - m.P[t[0]])
                if np.linalg.norm(f) < 1e-13: continue
                m.T.append(t if f @ (m.N[t[0]] + m.N[t[1]] + m.N[t[2]]) > 0 else (t[0], t[2], t[1])); m.G.append("base")

def fractal(rng, a, b, steps, sway):
    """divide ao meio e desloca: cada divisão desloca cerca da metade da anterior, como a descarga procura caminho no ar"""
    pts = [np.array(a, float), np.array(b, float)]
    for _ in range(steps):
        out = [pts[0]]
        for p, q in zip(pts, pts[1:]):
            d = (q - p) / max(1e-9, np.linalg.norm(q - p)); v = rng.normal(size=3); v = v - d * (v @ d); v = v / max(1e-6, np.linalg.norm(v)); out += [(p + q) * .5 + v * sway * rng.uniform(.35, 1.15), q]
        pts = out; sway *= .54
    return pts

def strike(core, rng, a, b, steps, sway, thick, forks, tip=.1):
    pts = fractal(rng, a, b, steps, sway); n = len(pts) - 1; w = [thick * (1 - (1 - tip) * (i / n) ** 1.3) for i in range(n + 1)]
    tube(core, pts, w)
    long = np.linalg.norm(np.array(b, float) - np.array(a, float))
    for i in sorted(rng.choice(range(max(1, n // 10), int(n * .85)), forks, replace=False)) if forks else ():
        d = np.array(b, float) - np.array(a, float); d = d / np.linalg.norm(d); v = rng.normal(size=3); v = v - d * (v @ d); v /= np.linalg.norm(v); far = long * rng.uniform(.14, .38) * (1 - .4 * i / n)
        strike(core, rng, pts[i], pts[i] + (d * rng.uniform(.5, 1) + v * rng.uniform(.5, .95)) * far, max(2, steps - 2), far * .16, w[i] * .5, 1 if steps > 4 and rng.random() < .6 else 0, .15)

def main():
    reset(); out = []; shots = []
    for v in range(3):
        rng = np.random.default_rng((5, 21, 8)[v]); core = Mesh(); strike(core, rng, (0, 0, 0), (0, -1, 0), 5, .085, .0085, 6); out.append(("Fio%d" % (v + 1), core))
    for v in range(3):
        rng = np.random.default_rng((3, 14, 40)[v]); core = Mesh(); n = 13
        for i in range(n): # direções bem espalhadas na esfera, comprimentos muito diferentes
            z = 1 - 2 * (i + .5) / n; a = i * 2.39996 + rng.uniform(-.5, .5); q = math.sqrt(1 - z * z); far = 1 if i % 4 == 0 else rng.uniform(.35, .75); d = V(q * math.cos(a), q * math.sin(a), z); strike(core, rng, d * .03, d * far, 4, far * .15, .015 if far == 1 else .011, 2 if far > .6 else 1)
        out.append(("Estalo%d" % (v + 1), core))
    for k, (n, m) in enumerate(out):
        i = k; x, y, s = ((i - 1) * .7 - 2.6, 1, 2) if i < 3 else ((i - 4) * 2.1 + 1.2, 0, 1); shots.append((m, {"base": (235, 245, 255)}, None, np.array([[s, 0, 0, x], [0, s, 0, y], [0, 0, s, 0], [0, 0, 0, 1]])))
    export("Faisca", [(n, m, {"base": (255, 255, 255)}, None, V(0, 0, 0), None) for n, m in out], sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2: photo(shots, sys.argv[2], (0, -.01, 9), (0, 0, 0), 45, (1400, 560), glow=range(6))
if __name__ == "__main__": main()
