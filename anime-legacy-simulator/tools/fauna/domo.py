"""O corpo de energia de uma explosão em cúpula: línguas de luz que lambem uma esfera de raio 1 (origem no meio dela).
Luz1 = línguas largas que sobem girando e passam da borda · Luz2 = fios compridos no sentido contrário · Luz3 = franja rente ao chão, para fora.
Brancas: quem usa dá a cor. Desenho original do jogo.

Uso: python domo.py pasta_saida [foto.png]
"""
import sys
from sculpt import *

def tongue(m, pts, wide, thick):
    """fita grossa e achatada: larga no meio, ponta fina nas duas pontas; o lado chato acompanha a esfera"""
    P = [np.array(p, float) for p in pts]; n = len(P) - 1; rings = []
    for i, p in enumerate(P):
        d = P[min(n, i + 1)] - P[max(0, i - 1)]; d /= max(1e-9, np.linalg.norm(d)); up = p / max(1e-9, np.linalg.norm(p)); x = np.cross(d, up); x /= max(1e-6, np.linalg.norm(x)); y = np.cross(x, d)
        t = i / n; w = max(.02, math.sin(math.pi * t ** .62) ** .8); at = len(m.P)
        for a, b in ((1, 0), (0, 1), (-1, 0), (0, -1)): m.P.append(p + x * a * wide * w + y * b * thick * w); m.N.append(x * a + y * b)
        rings.append(at)
    for a, b in zip(rings, rings[1:]):
        for k in range(4):
            q = (k + 1) % 4
            for t in ((a + k, a + q, b + q), (a + k, b + q, b + k)):
                f = np.cross(m.P[t[1]] - m.P[t[0]], m.P[t[2]] - m.P[t[0]])
                if np.linalg.norm(f) < 1e-12: continue
                m.T.append(t if f @ (m.N[t[0]] + m.N[t[1]] + m.N[t[2]]) > 0 else (t[0], t[2], t[1])); m.G.append("base")

def ball(az, el, r): return V(math.cos(el) * math.cos(az), math.cos(el) * math.sin(az), math.sin(el)) * r

def main():
    reset(); out = []
    g = np.random.default_rng(12); m = Mesh()
    for i in range(38):
        az = i * 2.39996 + g.uniform(-.2, .2); el = math.radians(-22 + 74 * (i / 38) + g.uniform(-6, 6)); climb, turn, lift = math.radians(g.uniform(26, 48)), g.uniform(.35, .8) / max(.45, math.cos(el)), g.uniform(.05, .17)
        tongue(m, [ball(az + turn * t, el + climb * t, .985 + lift * t ** 2.4) for t in np.linspace(0, 1, 10)], g.uniform(.05, .105), .022)
    out.append(("Luz1", m))
    g = np.random.default_rng(31); m = Mesh()
    for i in range(30):
        az = i * 2.39996 + g.uniform(-.2, .2); el = math.radians(-20 + 60 * (i / 30) + g.uniform(-8, 8)); climb, turn = math.radians(g.uniform(16, 40)), -g.uniform(.8, 1.7) / max(.5, math.cos(el))
        tongue(m, [ball(az + turn * t, el + climb * t, 1.0 + .03 * math.sin(math.pi * t)) for t in np.linspace(0, 1, 14)], g.uniform(.014, .034), .012)
    out.append(("Luz2", m))
    g = np.random.default_rng(7); m = Mesh()
    for i in range(44):
        az = i / 44 * math.tau + g.uniform(-.05, .05); far, curl, turn = g.uniform(.28, .75), g.uniform(.04, .2), g.uniform(-.1, .22)
        tongue(m, [V(math.cos(az + turn * t), math.sin(az + turn * t), 0) * (.93 + far * t) + V(0, 0, .03 + curl * t ** 2.2) for t in np.linspace(0, 1, 9)], g.uniform(.045, .1), .03)
    out.append(("Luz3", m))
    export("EstouroLuz", [(n, k, {"base": (255, 255, 255)}, None, V(0, 0, 0), None) for n, k in out], sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2: photo([(k, {"base": (170, 90, 255)}, None, np.array([[1, 0, 0, i * 2.9 - 2.9], [0, 1, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1]])) for i, (_, k) in enumerate(out)], sys.argv[2], (0, -10, 3), (0, 0, .2), 40, (1300, 480), glow=range(3))
if __name__ == "__main__": main()
