"""Nuvens de explosão em estilo de desenho: corpo de bolas fundidas, com sombra marcada por baixo e nas dobras, e as manchas claras (Miolo) que
saltam por cima dele. Raio 1; brancas: quem usa dá a cor. Desenho original do jogo.

Uso: python nuvem.py pasta_saida [foto.png]
"""
import sys
from sculpt import *

def lobes(seed, n):
    g = np.random.default_rng(seed); out = [(V(0, 0, 0), .62)]
    for i in range(n):
        z = 1 - 1.75 * (i + .5) / n; a = i * 2.39996 + g.uniform(-.35, .35); d = V(math.cos(a) * math.sqrt(max(0, 1 - z * z)), math.sin(a) * math.sqrt(max(0, 1 - z * z)), z); r = g.uniform(.27, .47); out.append((d * (.98 - r) * g.uniform(.9, 1.06), r))
    return out
def body(L):
    def f(p):
        d = None
        for c, r in L: e = np.linalg.norm(p - c, axis=1) - r; d = e if d is None else smin(d, e, .03)
        return d
    return f
def shine(L): # só a parte de cima e de fora de cada bola
    hot = [(c + c / np.linalg.norm(c) * r * .2 + V(0, 0, r * .16), r * .8) for c, r in L[1:] if c[2] > -.42]
    def f(p):
        d = None
        for c, r in hot: e = np.linalg.norm(p - c, axis=1) - r; d = e if d is None else np.minimum(d, e)
        return d
    return f
def outside(m, f, keep):
    P = np.array(m.P); v = f(P); T = [(t, g) for t, g in zip(m.T, m.G) if max(v[list(t)]) > keep]; used = sorted({i for t, _ in T for i in t}); at = {i: k for k, i in enumerate(used)}
    s = Mesh(); s.P = [m.P[i] for i in used]; s.N = [m.N[i] for i in used]; s.T = [tuple(at[i] for i in t) for t, _ in T]; s.G = [g for _, g in T]; return s
def main():
    reset(); out = []; shots = []
    for k, (seed, n) in enumerate(((3, 17), (11, 14), (27, 20))):
        L = lobes(seed, n); f, h = body(L), shine(L); a = sculpt(f, (-1.15,) * 3, (1.15,) * 3, .05, 1300); b = outside(sculpt(h, (-1.3,) * 3, (1.3,) * 3, .05, 1500), f, -.05)
        def tone(p, nn, g, f=f):
            crease = float(np.clip(f((p + nn * .16)[None])[0] / .16, 0, 1)); return .46 + .54 * (smoothstep(crease, .45, .75) * smoothstep(nn[2], -.55, -.15))
        out += [("Nuvem%d" % (k + 1), a, tone), ("Miolo%d" % (k + 1), b, lambda p, n, g: .9 + .1 * max(0, n[2]))]
        for m, c, t in ((a, (235, 30, 45), tone), (b, (255, 232, 220), None)): shots.append((m, {"base": c}, t, np.array([[1, 0, 0, k * 2.5 - 2.5], [0, 1, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1]])))
    export("Nuvem", [(n, m, {"base": (255, 255, 255)}, t, V(0, 0, 0), None) for n, m, t in out], sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2: photo(shots, sys.argv[2], (0, -9, 1.5), (0, 0, 0), 40, (1000, 420), glow=range(6))
def smoothstep(x, a, b): t = min(1, max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t)
if __name__ == "__main__": main()
