"""Quatro rostos de pedra do paredão da Aldeia das Mil Folhas: a Anciã do Chá, o Lenhador, a Sentinela e o Aprendiz.
Personagens originais. Cada rosto olha para -Y, com o centro na origem e uns 26 studs de altura; a nuca entra na rocha.

Uso: python guardioes.py pasta_saida [foto.png]
"""
import sys
from sculpt import *

STONE = (172, 156, 134); C = {"base": STONE}
def shade(p, n, g): # camadas da rocha, sujeira nas frestas e luz de cima
    k = .80 + .28 * max(0, n[2]) - .22 * max(0, -n[2]) + .07 * math.sin(p[2] * 1.7 + .6 * math.sin(p[0] * .4)) + .09 * noise(p, .45) + .05 * noise(p, 1.6)
    moss = max(0, n[2] - .72) * 2.2 * max(0, .4 + noise(p, .3)); return k * (np.ones(3) * (1 - moss) + np.array([.62, .86, .5]) * moss)

def sym(d, f, k):
    for s in (-1, 1): d = smin(d, f(s), k)
    return d
def carve(d, f, k):
    for s in (-1, 1): d = smax(d, -f(s), k)
    return d

def face(p, jaw=1., brow=0., eyes=.55, smile=0., nose=1., cheek=1., mouth=True):
    """Rosto estilizado: jaw = largura do queixo; brow < 0 = bravo; eyes = abertura; smile > 0 = sorriso."""
    d = ellipsoid(p, (0, 1.5, 3), (8.6, 9, 9.6)); d = smin(d, ellipsoid(p, (0, -1.6, -4), (6.6 * jaw, 6.4, 7.4)), 4); d = smin(d, ellipsoid(p, (0, -4.6, -9.6), (3.1 * jaw, 2.9, 2.2)), 2.4)
    d = sym(d, lambda s: ellipsoid(p, (s * 4.9, -4.2, -2), (2.6 * cheek, 2.6, 2.6)), 2)
    d = sym(d, lambda s: cone(p, (s * 1.3, -7.6, 3.6), (s * 6.4, -5.4, 4.4 + brow * -1.6), 1.05, .8), 1.1) # sobrancelha
    d = carve(d, lambda s: ellipsoid(p, (s * 3.7, -7.8, 1.6), (2.5, 1.7, 1.55)), .7) # órbita
    d = sym(d, lambda s: ellipsoid(p, (s * 3.6, -5.6, 1.5), (2.05, 1.5, 1.45)), .35) # globo
    d = carve(d, lambda s: smax(np.abs(p[:, 2] - 1.35 + .07 * (np.abs(p[:, 0]) - 3.6) ** 2 - (.1 if eyes else 0)) - .16 - eyes * .3, ellipsoid(p, (s * 3.6, -7.2, 1.4), (1.9, 1.3, 1.6)), .1), .15) # fenda do olho
    d = smin(d, cone(p, (0, -7.4, 3), (0, -9.9 * nose, -2.2), .75, 1.25), .9); d = sym(d, lambda s: ellipsoid(p, (s * 1.1, -8.7 * nose, -2.5), (.85, 1, .75)), .5) # nariz
    if mouth:
        z = -5.7 + smile * .05 * p[:, 0] ** 2; d = smin(d, ellipsoid(p, (0, -6.9, -5.1), (2.6, 1.4, .8)), .7); d = smin(d, ellipsoid(p, (0, -6.7, -6.5), (2.2, 1.4, .8)), .7)
        d = smax(d, -np.maximum(np.abs(p[:, 2] - z) - .2 - smile * .35, np.maximum(np.abs(p[:, 0]) - 2.8 - smile, p[:, 1] + 4.6)), .3)
    d = sym(d, lambda s: smax(ellipsoid(p, (s * 8.2, 1.5, .6), (1.2, 2, 2.9), (0, s * 14, 0)), -ellipsoid(p, (s * 9.4, .7, .8), (.8, 1.1, 1.8)), .3), .5) # orelhas
    return smin(d, cone(p, (0, 3, -10), (0, 5, -19), 5, 6.4), 2.5) # pescoço

def locks(d, p, list_, k=.6):
    for a, b, w0, w1 in list_: d = smin(d, cone(p, a, b, w0, w1), k)
    return d
def both(list_): return list_ + [((-a[0], a[1], a[2]), (-b[0], b[1], b[2]), u, v) for a, b, u, v in list_]

def ancia(p): # olhos fechados, cabelo repartido e coque com dois palitos
    d = face(p, .92, .3, 0, .35, .95); cap = smax(ellipsoid(p, (0, 3, 5), (10, 10, 10.6)), -(p[:, 1] + 3.2 - .10 * p[:, 0] ** 2 + .05 * (p[:, 2] - 9) * 2) , .4); d = smin(d, cap, .4)
    d = locks(d, p, both([((.4, -6.2, 11.6), (7.6, -4.6, 6.4), 1.5, 1.5), ((7.6, -4.6, 6.4), (9.6, -1, -1.6), 1.5, 1.6), ((9.6, -1, -1.6), (9, 0, -9), 1.6, 1), ((1, -4, 13), (8, -1, 10), 1.7, 1.7)])); d = smin(d, ellipsoid(p, (0, 4, 17.4), (5, 5, 3.7)), .6); d = smin(d, np.sqrt((np.hypot(p[:, 0], p[:, 1] - 4) - 4.2) ** 2 + (p[:, 2] - 14.6) ** 2) - .9, .4)
    return locks(d, p, both([((3, 1, 15.5), (10.6, -.4, 21), .42, .42), ((10.6, -.4, 21), (10.7, -.5, 21.2), 1, 1)]), .2)
def lenhador(p): # barba cheia, sobrancelha grossa, faixa na testa
    d = face(p, 1.16, -.35, .5, 0, 1.08); d = sym(d, lambda s: cone(p, (s * 1.2, -8.4, 3.8), (s * 6.8, -5.8, 4.9), 1.3, .7), .5)
    d = locks(d, p, both([((.8 + i * 1.35, -6.6 + i * .75, -7 + i * .7), (.5 + i * 1.15, -7.6 + i * .8, -17 + i * 1.6), 1.9, .5) for i in range(6)] + [((.5, -8.3, -3.9), (4.6, -6.6, -6.6), .95, .5), ((7.6, -1.5, 1), (7.4, -2.6, -7), 1.5, 1.5)]), .7)
    d = smin(d, np.maximum(np.abs(p[:, 2] - 7.6) - 1.3, ellipsoid(p, (0, 1.3, 4), (9.4, 9.8, 10))), .3); return locks(d, p, both([((i * 1.7, -4.6 + i * .4, 11), (1 + i * 2.6, -3.4 + i * .9, 16.4 - i * 1.3), 2, .3) for i in range(5)]) + [((0, 2, 11), (0, 6, 17), 5, 2.4)], .7)
def sentinela(p): # máscara de pano até o nariz, cicatriz, cabelo espetado para o lado
    d = face(p, .94, -.5, .45, 0, 1, mouth=False); mask = np.maximum(face(p, 1.0, -.5, 0, 0, 1.02, 1.1, False) - .45, p[:, 2] + 1.4 + .09 * np.abs(p[:, 0]) - .25 * np.cos(p[:, 0] * .5)); d = smin(d, mask, .15)
    for i in range(3): d = smin(d, np.maximum(np.abs(mask + .05) - .22, np.abs(p[:, 2] + 5 + i * 2.6 + .07 * p[:, 0] ** 2) - .28), .25) # dobras
    d = smax(d, -cone(p, (4.3, -8.4, 5.6), (3.2, -8, -1), .32, .22), .2)
    return locks(d, p, [((-7 + i * 1.9, -4.6 + abs(i - 3.5) * .5, 9.4 - abs(i - 3.5) * .5), (-9.4 + i * 3.0 + 2.4, -6 + i * .2, 16.8 + (i % 3) * 1.6 - abs(i - 4) * .7), 2.1, .15) for i in range(8)] + both([((8.4, 0, 6), (11.6, -1.4, 9.6), 1.8, .15), ((8.2, 0, 3), (10.4, -2.4, -1), 1.5, .15)]) + [((0, 3, 9), (0, 6, 14), 7, 4)], .6)
def aprendiz(p): # sorriso largo, óculos de proteção na testa, cabelo curto
    d = face(p, .9, .5, .75, .8, .9, 1.15); band = np.maximum(np.abs(p[:, 2] - 7.4) - .9, ellipsoid(p, (0, 1.4, 4), (9.3, 9.7, 10))); d = smin(d, band, .25)
    for s in (-1, 1): d = smin(d, np.sqrt((np.hypot(p[:, 0] - s * 2.9, p[:, 2] - 7.6) - 2) ** 2 + (p[:, 1] + 8) ** 2) - .65, .25)
    return locks(d, p, both([((.5 + i * 1.9, -5 + i * .7, 10.4 - i * .3), (1.6 + i * 2.7, -4.4 + i * .8, 14.6 - i * 1.2), 1.9, .25) for i in range(5)] + [((8.2, .5, 5), (10.2, -1.6, 2), 1.5, .2)]) + [((0, 3, 9), (1.5, 5, 13.5), 7.4, 4)], .7)

def main():
    reset(); P, items = [], []
    for i, f in enumerate((ancia, lenhador, sentinela, aprendiz)):
        g = lambda p: smax(f(p), p[:, 1] - 7, .5); m = sculpt(g, (-15, -13, -20), (15, 8.5, 24), .42, 5200); P.append(("Rosto%d" % (i + 1), m, C, shade)); M = np.eye(4); M[0, 3] = i * 27 - 40; items.append((m, C, shade, M))
    export("Guardioes", P, sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2: photo(items, sys.argv[2], (-30, -120, 6), (0, 0, 0), 40, (1500, 560))
if __name__ == "__main__": main()
