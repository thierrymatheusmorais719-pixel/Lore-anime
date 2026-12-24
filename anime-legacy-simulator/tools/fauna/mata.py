"""Mata: troncos com casca rachada, raízes e galhos (um para cada tipo de árvore) e moitas de capim em lâminas curvas.
São cinza-claras: o jogo pinta cada uma com a cor da árvore ou do chão. Medidas em studs, com o pé da árvore na origem.

Uso: python mata.py pasta_saida [foto.png]
"""
import sys
from sculpt import *

def wave(p, seed, f): # ruído barato e suave: soma de senos cruzados
    r = np.random.default_rng(seed); d = np.zeros(len(p))
    for _ in range(5): k = r.normal(size=3); k *= f * r.uniform(.6, 1.5) / np.linalg.norm(k); d += np.sin(p @ k + r.uniform(0, 6.28))
    return d / 5
def bark(p, seed, r, plates):
    """Casca: placas altas e estreitas separadas por sulcos tortos. 0 = fundo do sulco, 1 = alto da placa."""
    th = np.arctan2(p[:, 1], p[:, 0]); warp = wave(p * V(1, 1, .45), seed, 1.7 / r); a = th * plates / 2 + warp * 2.1
    long = np.abs(np.sin(a)) ** .55; cross = np.abs(np.sin(p[:, 2] * 1.25 / r + np.floor(a / math.pi) * 2.1 + warp * 1.6)) ** .35 # sulcos compridos e cortes curtos
    return long * (.55 + .45 * cross)

def trunk(seed, height, r, tris, roots=5, branches=(), bend=.5, plates=8, top=.5, step=.13, flare=1.6):
    R = np.random.default_rng(seed); ph = R.uniform(0, 6.28)
    mid = lambda z: V(math.cos(ph) * bend * math.sin(z / height * 2.7), math.sin(ph) * bend * math.sin(z / height * 3.6), z)
    pts = [mid(height * i / 6) for i in range(7)]; pts[0] = V(0, 0, -.8 * r); rad = [r * (1 - (1 - top) * (i / 6) ** .8) for i in range(7)]
    toes = []
    for i in range(roots):
        a = ph + i / roots * 6.283 + R.uniform(-.25, .25); l = r * flare * R.uniform(1., 1.35); o = V(math.cos(a), math.sin(a), 0); knee = o * r * .95 + V(0, 0, r * R.uniform(.5, .8))
        toes.append(((o * r * .3 + V(0, 0, r * 1.9), knee, o * l * 1.3 + V(0, 0, -r * .35)), r * .42))
    arms = []
    for at, ang, up, l, w in branches:
        b = mid(at); o = V(math.cos(ang), math.sin(ang), 0); e = b + o * l * .55 + V(0, 0, up * .35); arms.append((b, e, b + o * l + V(0, 0, up), w))
    def f(p):
        d = np.full(len(p), 1e9)
        for i in range(6): d = smin(d, cone(p, pts[i], pts[i + 1], rad[i], rad[i + 1]), r * .12)
        for (a, b, c), w in toes: d = smin(d, smin(cone(p, a, b, w, w * .9), cone(p, b, c, w * .9, w * .35), w * .4), r * .5)
        for a, b, c, w in arms: d = smin(d, smin(cone(p, a, b, w, w * .72), cone(p, b, c, w * .72, w * .3), w * .3), w * .5)
        return d + r * .26 * (.62 - bark(p, seed, r, plates)) + r * .07 * wave(p, seed + 5, 2.2 / r)
    reach = max([l + w for _, _, _, l, w in branches] + [r * flare * 2]) + bend + .3; high = max([a + u + w for a, _, u, _, w in branches] + [height + r]) + .3
    m = sculpt(f, (-reach, -reach, -1.2 * r), (reach, reach, high), step, tris); return m, (seed, r, plates)
def tint(info): # sombra nos sulcos, pé úmido e com musgo claro de um lado
    seed, r, plates = info
    def shade(p, n, g):
        b = float(bark(np.array([p], float), seed, r, plates)[0]); up = max(0, n[2]); return (.3 + .75 * b ** 1.3) * (.8 + .2 * min(1, max(0, p[2]) / (r * 3))) + .1 * up
    return shade
def giant():
    """A árvore anciã, nos mesmos pontos do Kit.ancientTree (lá X = -x, Y = z, Z = y)."""
    at = lambda x, y, z: V(-x, z, y); P = [at(0, -2, 0), at(2.5, 13, 1), at(-1, 25, -1.5), at(1, 36, 0)]; R = (5.9, 4.5, 3.3, 1.8); limbs = []
    for i in range(6): a = i / 6 * 2 * math.pi + .3; d = V(-math.cos(a), math.sin(a), 0); tip = P[2] + d * 17 + V(0, 0, 8 + (i % 2) * 5); b = P[2] + V(0, 0, -3); limbs.append((b, (b + tip) / 2 + V(0, 0, -1.6) + d * 1.5, tip, 1.7))
    roots = []; r = np.random.default_rng(4)
    for i in range(9): a = i / 9 * 2 * math.pi; d = V(math.cos(a), math.sin(a), 0); roots.append((d * 2.5 + V(0, 0, 9), d * 6.6 + V(0, 0, 3.2), d * r.uniform(12, 16) + V(0, 0, -1.4)))
    def f(p):
        d = np.full(len(p), 1e9)
        for i in range(3): d = smin(d, cone(p, P[i], P[i + 1], R[i], R[i + 1]), 1.2)
        for a, b, c in roots: d = smin(d, smin(cone(p, a, b, 2.1, 1.7), cone(p, b, c, 1.7, .6), .8), 1.7)
        for a, b, c, w in limbs: d = smin(d, smin(cone(p, a, b, w, w * .8), cone(p, b, c, w * .8, w * .35), .6), 1.)
        return d + 1.1 * (.62 - bark(p * V(1, 1, .8), 9, 5.5, 13)) + .3 * wave(p, 3, .5)
    return sculpt(f, (-21, -21, -4), (21, 21, 41), .42, 7000), (9, 5.5, 13)

def grass(seed, blades, tall, spread=5., lean=.5, wide=.13):
    """Moita larga de lâminas dobradas em três; a normal olha para cima, para o gramado inteiro pegar a mesma luz."""
    r = np.random.default_rng(seed); m = Mesh()
    for i in range(blades):
        k = (i + .5) / blades; a = i * 2.39996; d = math.sqrt(k) * spread; root = V(math.cos(a) * d, math.sin(a) * d, -.12) + V(*r.normal(0, .22, 2), 0); h = tall * r.uniform(.55, 1.2); t = r.uniform(0, 6.28)
        o = V(math.cos(t), math.sin(t), 0); s = V(-o[1], o[0], 0) * wide * r.uniform(.75, 1.3); c = lean * r.uniform(.3, 1.5) * h; j = len(m.P); g = ("a", "b", "c")[r.integers(3)]
        for v in (root - s, root + s, root + o * c * .22 + V(0, 0, h * .55) + s * .85, root + o * c * .22 + V(0, 0, h * .55) - s * .85, root + o * c + V(0, 0, h)):
            n = V(0, 0, 1.) + o * .25; m.P.append(V(*v)); m.N.append(n / np.linalg.norm(n))
        for back in (0, 5): # frente e verso com a mesma normal: nenhum lado fica preto
            if back: m.P += m.P[j:j + 5]; m.N += m.N[j:j + 5]
            for q in ((0, 1, 2), (0, 2, 3), (3, 2, 4)): m.T.append(tuple(j + back + x for x in (q[::-1] if back else q))); m.G.append(g)
    return m
GRASS = {"a": (196, 200, 178), "b": (222, 226, 196), "c": (246, 244, 208)}
def blade(tall): return lambda p, n, g: .64 + .4 * min(1, max(0, p[2]) / tall)
WOOD = {"base": (232, 226, 218)}

if __name__ == "__main__":
    reset(); items = []
    oak = lambda s: [(h, a + s, u, l, w) for h, a, u, l, w in ((5.0, .2, 4.2, 4.6, .42), (7.2, 2.4, 3.6, 4.3, .38), (8.0, 4.4, 3.4, 4.2, .36), (8.8, 1.3, 3.6, 2.4, .32), (8.9, 3.4, 4.2, 2., .3))]
    for name, args in (("Tronco1", dict(seed=1, height=9.4, r=1., tris=1700, branches=oak(0))), ("Tronco2", dict(seed=12, height=9.6, r=.98, tris=1700, roots=4, bend=.9, plates=9, branches=oak(1.1)[1:])),
                       ("Tronco3", dict(seed=23, height=9.2, r=1.06, tris=1700, roots=6, bend=.7, plates=7, branches=oak(2.3))), ("TroncoPinho", dict(seed=31, height=15, r=.82, tris=1000, roots=4, bend=.12, plates=8, top=.2, flare=1.25, branches=[(3.2 + i * .55, i * 2.4, -.15, 1.5, .11) for i in range(3)]))):
        m, info = trunk(**args); items.append((name, m, WOOD, tint(info)))
    m, info = giant(); items.append(("TroncoAnciao", m, WOOD, tint(info)))
    items += [("Capim1", grass(5, 100, 1.25), GRASS, blade(1.25)), ("Capim2", grass(6, 90, 1.5, lean=.7), GRASS, blade(1.5)), ("CapimAlto", grass(7, 60, 3.4, 2.6, .55, .17), GRASS, blade(3.4))]
    export("Mata", items, sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2:
        put = []; paint = {"Tr": {"base": (124, 92, 66)}, "Ca": {"a": (74, 112, 40), "b": (92, 134, 48), "c": (126, 164, 66)}}
        for (n, m, c, sh), x, k in zip(items, (-21, -14, -7, -.5, 15, 24, 24, 31), (1, 1, 1, 1, .45, .8, .8, 1)): M = np.eye(4); M[:3, :3] *= k; M[0, 3] = x; M[1, 3] = -7 if n == "Capim1" else 1 if n == "Capim2" else 0; put.append((m, paint[n[:2]], sh, M))
        photo(put, sys.argv[2], (3, -60, 12), (3, 0, 7), 30, (1700, 700))
