"""Esfera do sopro da Enko e da Bijudama, malha própria do jogo: bola lisa e redonda, roxo quase preto, com manchas macias de fumaça roxa e um contorno fino de luz.
Sem veios e sem núcleo. O jogo desenha a mesma massa duas vezes, a de cima meio transparente e girando para outro lado: as manchas se misturam e correm. Raio 1.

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
def grao(P, s): # ruído macio em 3D: sorteia um valor em cada canto do cubo e mistura
    I = np.floor(P).astype(int); f = P - I; f = f * f * (3 - 2 * f); out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                h = np.sin((I[:, 0] + dx) * 127.1 + (I[:, 1] + dy) * 311.7 + (I[:, 2] + dz) * 74.7 + s * 19.3) * 43758.5453
                out = out + (h - np.floor(h)) * np.where(dx, f[:, 0], 1 - f[:, 0]) * np.where(dy, f[:, 1], 1 - f[:, 1]) * np.where(dz, f[:, 2], 1 - f[:, 2])
    return out
def nuvem(P, s): return sum(grao(P * 2 ** k + 7 * k, s + k) * .5 ** (k + 1) for k in range(4)) / .9375
def massa(n=5600): # a bola: lisa e redonda, roxo quase preto, com manchas macias de fumaça roxa que se dobram umas nas outras
    P, T = bola(n); T = [(x, z, y) for x, y, z in T] # esta é virada para fora
    dobra = np.column_stack([nuvem(P * 2.1 + 3, k) for k in (1, 5, 9)]) - .5; c = nuvem(P * 2.9 + 5 + dobra * 3, 20); c = (np.argsort(np.argsort(c)) + .5) / n # de 0 (mais escuro) a 1, por igual
    FUNDO, MEIO, CLARO = np.array((9, 5, 20.)), np.array((34, 17, 74.)), np.array((98, 38, 168.)); k = np.clip((c - .25) / .75, 0, 1)[:, None]; k = k * k * (3 - 2 * k)
    cor = (FUNDO + (MEIO - FUNDO) * np.minimum(1, k * 1.7) + (CLARO - MEIO) * np.clip((k - .58) / .42, 0, 1) ** 1.3) / 255
    m = Mesh(); m.add(P, P, T, "base"); table = {tuple(np.round(p, 6)): q for p, q in zip(m.P, cor)}
    return m, lambda p, n, g: table[tuple(np.round(p, 6))]
def borda(): # virada para dentro e um tico maior: só aparece em volta da bola, como um contorno de luz
    P, T = bola(1600, 1.016); m = Mesh(); m.add(P, -P, T, "base"); return m, lambda p, n, g: np.array((132, 66, 224.)) / 255
def camadas(radii, inner, outer, n=520): # luz macia: bolas quase transparentes uma dentro da outra (de fora para dentro), só o fundo de cada uma
    m = Mesh(); a, b = radii[-1], radii[0]
    for r in radii: P, T = bola(n, r); m.add(P, -P / r, T, "base")
    def look(p, n, g): k = (np.linalg.norm(p) - a) / (b - a); return (np.array(inner, float) * (1 - k) + np.array(outer, float) * k) / 255
    return m, look
def main():
    reset()
    todos = (("Massa", massa()), ("Borda", borda()), ("Halo", camadas(1.05 + .34 * np.linspace(1, 0, 13) ** 2, (132, 60, 235), (92, 32, 200))))
    export("Orbe", [(name, m, W3, look, V(0, 0, 0), None) for name, (m, look) in todos], sys.argv[1], "Modelo original do jogo")
if __name__ == "__main__": main()
