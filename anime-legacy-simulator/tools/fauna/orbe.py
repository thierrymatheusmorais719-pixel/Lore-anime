"""Esfera do sopro da Enko e da Bijudama, desenho próprio do jogo: bola preta com um núcleo roxo aceso no meio, sem rachadura. A parede e os fios são virados
para dentro, então de qualquer lado se vê o fundo preto de líquido grosso (80% preto, 20% branco) e, na frente dele, o núcleo. Mais as línguas de fogo roxo do voo.
Raio 1 (a parede); chama com 1 de altura.

Uso: python orbe.py pasta_saida
"""
import sys
from scipy.spatial import ConvexHull
from sculpt import *

rng = np.random.default_rng(11)
W3 = {"base": (255, 255, 255)}
unit = lambda v: np.asarray(v, float) / max(1e-9, np.linalg.norm(v))
def bola(n, r=1.): # pontos espalhados por igual na esfera e os triângulos virados PARA DENTRO: de fora só se vê o fundo dela, nunca a parte da frente
    i = np.arange(n) + .5; z = 1 - 2 * i / n; a = i * 2.39996; q = np.sqrt(1 - z * z); P = np.column_stack([q * np.cos(a), q * np.sin(a), z]); T = []
    for t in ConvexHull(P).simplices:
        s = np.cross(P[t[1]] - P[t[0]], P[t[2]] - P[t[0]]) @ P[t[0]]; T.append(tuple(int(k) for k in (t if s < 0 else t[::-1])))
    return P * r, T
def lento(P): # onda larga e lisa: serve para entortar tudo como um líquido grosso
    x, y, z = P.T; return np.column_stack([np.sin(2.1 * y + 1.3 * np.sin(1.7 * z)), np.sin(2.4 * z + 1.1 * np.sin(1.9 * x) + 1), np.sin(1.9 * x + 1.4 * np.sin(2.2 * y) + 2)])
def torto(P): # a mesma correnteza entorta tudo junto: os veios dobram lado a lado e nunca se cruzam
    Q = P + .17 * lento(P * .9 + .6); Q = Q + .06 * lento(Q * 2.2 + 1.7); return Q / np.linalg.norm(Q, axis=1, keepdims=True)
def parede(): # a massa: preta, ondulada como líquido pesado, quase sem cor nas dobras
    P, T = bola(5200); lump = 1 + .034 * (lento(P * 1.25)[:, 0] + .6 * lento(P * 2 + 2)[:, 1]); H = P * lump[:, None]; k = np.clip((lump - lump.min()) / (lump.max() - lump.min()), 0, 1) ** 2.4
    m = Mesh(); m.add(H, -P, T, "base"); table = {tuple(np.round(p, 6)): (np.array((4, 3, 8.)) * (1 - q) + np.array((17, 8, 38.)) * q) / 255 for p, q in zip(m.P, k)}
    return m, lambda p, n, g: table[tuple(np.round(p, 6))]
BRANCO = .2 # a medida pedida: 80% preto, 20% branco (somando as duas camadas de veios que o jogo desenha: uma inteira e uma a 0,82)
def fios(n=34): # os veios brancos: fitas lisas que nascem e morrem em ponta, engrossam e afinam; beirada roxa, meio branco
    r = np.random.default_rng(12); todos = []; N = 44; PALE, EDGE = np.array((226, 220, 242.)), np.array((66, 26, 150.))
    for k in range(n):
        z0 = -.93 + 1.86 * (k + .5) / n; a0 = k * 2.4 + r.uniform(-.4, .4); span = r.uniform(1.3, 3.4); s = r.uniform(0, 6); wide = r.choice((.008, .016, .03, .046), p=(.3, .32, .24, .14)); lean = r.uniform(-.05, .05); A = a0 + span * np.linspace(0, 1, N + 1); z = np.clip(z0 + lean * np.linspace(-1, 1, N + 1), -.97, .97); q = np.sqrt(1 - z * z)
        todos.append((torto(np.column_stack([q * np.cos(A), q * np.sin(A), z])), wide, s))
    def monta(grow):
        m = Mesh(); tone = []; area = 0
        for line, wide, s in todos:
            V_, T, rows = [], [], []
            for i, p in enumerate(line):
                way = unit(line[min(N, i + 1)] - line[max(0, i - 1)]); side = np.cross(p, way); w = grow * wide * math.sin(math.pi * (i / N) ** .75) ** .7 * (1 + .45 * math.sin(i * .21 + s)) + .0006
                for e, c in ((1, EDGE), (.66, PALE), (-.66, PALE), (-1, EDGE)): V_.append(unit(p + side * w * e) * .93); tone.append(c / 255)
                if i: area += 2 * .66 * w * np.linalg.norm(line[i] - line[i - 1])
            for i in range(N):
                for e in range(3): x = 4 * i + e; T += [(x, x + 4, x + 1), (x + 1, x + 4, x + 5)]
            V_ = np.array(V_); mid = T[3 * N]; g = np.cross(V_[mid[1]] - V_[mid[0]], V_[mid[2]] - V_[mid[0]])
            if g @ V_[mid[0]] > 0: T = [(x, z, y) for x, y, z in T]
            m.add(V_, -V_, T, "base")
        return m, tone, area / (4 * math.pi) * (1 + .82 ** 2)
    grow = 1.
    for _ in range(4): m, tone, white = monta(grow); grow *= BRANCO / white
    print("branco no total: %.1f%% (largura x%.2f)" % (100 * white, grow)); table = {tuple(np.round(p, 6)): c for p, c in zip(m.P, tone)}
    return m, lambda p, n, g: table[tuple(np.round(p, 6))]
def camadas(radii, inner, outer, n=520): # luz macia: bolas quase transparentes uma dentro da outra (de fora para dentro), só o fundo de cada uma
    m = Mesh(); a, b = radii[-1], radii[0]
    for r in radii: P, T = bola(n, r); m.add(P, -P / r, T, "base")
    def look(p, n, g): k = (np.linalg.norm(p) - a) / (b - a); return (np.array(inner, float) * (1 - k) + np.array(outer, float) * k) / 255
    return m, look
def chama(seed): # labareda: corpo cheio que torce para cima e solta duas pontas
    r = np.random.default_rng(seed); s = r.uniform(0, 6)
    def line(k): return V(math.sin(k * 3.1 + s) * .1 * k + .1 * k * k, math.cos(k * 2.6 + s) * .08 * k, k)
    K = np.linspace(0, 1, 13); R = [.128 * (math.sin(math.pi * min(1, k * .62 + .26)) ** 1.2) * (1 - k) ** .55 + .004 for k in K]; fork = [(.3, V(.2, .05, .38), .062), (.5, V(-.18, -.07, .32), .05)]
    def f(p):
        d = np.full(len(p), 9.)
        for a, b, ra, rb in zip(K, K[1:], R, R[1:]): d = smin(d, cone(p, line(a), line(b), ra, rb), .04)
        for k, way, w in fork: a = line(k); m_ = a + way * .5 + V(0, 0, -.04); d = smin(smin(d, cone(p, a, m_, w * 1.25, w * .75), .05), cone(p, m_, a + way, w * .75, .004), .03)
        return d + .012 * np.sin(p[:, 2] * 17 + 4 * np.arctan2(p[:, 1], p[:, 0]) + s)
    m = sculpt(f, (-.5, -.5, -.3), (.6, .5, 1.1), .024, 900); LOW, MID, TOP = np.array((206, 120, 255.)), np.array((132, 34, 240.)), np.array((52, 8, 120.))
    def look(p, n, g): k = float(np.clip(p[2] * 1.15 + .1 * math.sin(p[0] * 14 + s), 0, 1)); return (LOW + (MID - LOW) * min(1, k * 2.4) if k < .42 else MID + (TOP - MID) * (k - .42) / .58) / 255
    return m, look
def main():
    reset()
    todos = (("Parede", parede()), ("Fios", fios()), ("Brilho", camadas(.13 + .42 * np.linspace(1, .05, 17) ** 1.9, (176, 96, 255), (58, 14, 150))), ("Halo", camadas(1.16 + .4 * np.linspace(1, 0, 14) ** 1.8, (140, 60, 255), (100, 30, 230))),
             ("Chama1", chama(1)), ("Chama2", chama(5)), ("Chama3", chama(9)))
    export("Orbe", [(name, m, W3, look, V(0, 0, 0), None) for name, (m, look) in todos], sys.argv[1], "Modelo original do jogo")
if __name__ == "__main__": main()
