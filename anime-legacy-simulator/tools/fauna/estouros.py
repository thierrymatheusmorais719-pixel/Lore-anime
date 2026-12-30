"""As formas 3D do instante do acerto. Quatro desenhos diferentes, para o mesmo golpe não sair sempre igual:
  Ponta   estrela irregular: lanças grossas de tamanhos misturados para todos os lados
  Coroa   línguas curvas que abrem em volta e sobem, como um respingo
  Giro    pás torcidas em redemoinho
  Racha   dois leques finos em sentidos opostos (o golpe que atravessa), no eixo X
Todas com raio perto de 1, na origem, frente em -Z do Roblox. Brancas, com as faces de baixo mais escuras (é o que dá volume sem depender da luz do lugar): quem usa dá a cor. Modelo original.
Uso: python estouros.py pasta_saida [foto.png]"""
import sys
from sculpt import *

def tongue(m, path, wide, thin, n=6):
    """lâmina ao longo de `path` [(ponto, lado, largura 0..1)]: seção em losango, ponta afiada"""
    rows = len(path); base = len(m.P); ring = []
    for i, (p, side, w) in enumerate(path):
        a = path[max(0, i - 1)][0]; b = path[min(rows - 1, i + 1)][0]; go = b - a; go /= np.linalg.norm(go); side = side - go * (side @ go); side /= np.linalg.norm(side); up = np.cross(go, side)
        ring.append([p + side * wide * w, p + up * thin * w, p - side * wide * w, p - up * thin * w])
    for i in range(rows - 1):
        for j in range(4):
            q = [ring[i][j], ring[i][(j + 1) % 4], ring[i + 1][(j + 1) % 4], ring[i + 1][j]]; mid = (path[i][0] + path[i + 1][0]) / 2
            for t in ((0, 1, 2), (0, 2, 3)):
                c = [q[k] for k in t]; g = np.cross(c[1] - c[0], c[2] - c[0]); size = np.linalg.norm(g)
                if size < 1e-9: continue
                g /= size
                if g @ (sum(c) / 3 - mid) < 0: c[1], c[2] = c[2], c[1]; g = -g
                k = len(m.P); m.P += c; m.N += [g] * 3; m.T.append((k, k + 1, k + 2)); lit = g @ V(.3, -.25, .92); m.G.append("base" if lit > .3 else "meio" if lit > -.35 else "sombra")
WIDTH = (.25, .8, 1, .82, .5, .2, .0)
def straight(m, d, long, wide, thin, start=.04):
    any_ = V(0, 0, 1) if abs(d[2]) < .8 else V(1, 0, 0); side = np.cross(d, any_); tongue(m, [(d * (start + (long - start) * i / 6), side, w) for i, w in enumerate(WIDTH)], wide, thin)
def ponta(seed):
    m = Mesh(); rng = np.random.default_rng(seed); n = 22
    for i in range(n):
        y = 1 - 2 * (i + .5) / n; a = i * 2.39996 + rng.uniform(-.25, .25); r = math.sqrt(1 - y * y); d = V(r * math.cos(a), y, r * math.sin(a)); long = (1, .52, .74, .4)[i % 4] * rng.uniform(.88, 1.06); straight(m, d, long, .115 * (.6 + long * .5), .115 * (.6 + long * .5))
    return m
def coroa(seed):
    m = Mesh(); rng = np.random.default_rng(seed); n = 15
    for i in range(n):
        a = i / n * math.tau + rng.uniform(-.12, .12); tall = (1, .55, .78)[i % 3] * rng.uniform(.85, 1.1); out = V(math.cos(a), math.sin(a), 0); side = V(-math.sin(a), math.cos(a), 0); lean = rng.uniform(-.25, .25); path = []
        for k, w in enumerate(WIDTH):
            t = k / 6; path.append((out * (.28 + .62 * t ** .75) + V(0, 0, 1) * tall * (t ** 1.5) * 1.05 + side * lean * t * t, side, (w if k else .9)))
        tongue(m, path, .13, .045)
    return m
def giro(seed):
    m = Mesh(); rng = np.random.default_rng(seed); n = 9
    for i in range(n):
        a0 = i / n * math.tau + rng.uniform(-.1, .1); long = (1, .66, .84)[i % 3]; path = []
        for k, w in enumerate(WIDTH):
            t = k / 6; a = a0 + 1.75 * t * long; r = .12 + .9 * long * t; p = V(r * math.cos(a), r * math.sin(a), .22 * math.sin(t * math.pi) * (1 if i % 2 else -1)); path.append((p, V(math.cos(a), math.sin(a), .5), w))
        tongue(m, path, .12, .05)
    return m
def racha(seed):
    m = Mesh(); rng = np.random.default_rng(seed)
    for s in (-1, 1):
        for i in range(8):
            f = (i / 7 * 2 - 1); a = f * .5 + rng.uniform(-.04, .04); long = (1 - .5 * abs(f)) * (1, .72)[i % 2] * rng.uniform(.9, 1.05); d = V(s * math.cos(a), rng.uniform(-.14, .14), math.sin(a)); d /= np.linalg.norm(d); straight(m, d, long, .06, .035, .02)
    return m
def main():
    reset(); out = [("Ponta1", ponta(3)), ("Ponta2", ponta(8)), ("Coroa1", coroa(5)), ("Coroa2", coroa(11)), ("Giro1", giro(2)), ("Racha1", racha(6))]
    out = [("Estouro" + n, m) for n, m in out]
    export("Estouro", [(n, m, {"base": (255, 255, 255), "meio": (214, 206, 206), "sombra": (150, 132, 140)}, None, V(0, 0, 0), None) for n, m in out], sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2: photo([(m, {"base": (255, 190, 90), "meio": (214, 154, 73), "sombra": (150, 98, 49)}, None, np.array([[1, 0, 0, (i % 3) * 2.5 - 2.5], [0, 1, 0, 0], [0, 0, 1, 1.25 - 2.5 * (i // 3)], [0, 0, 0, 1]])) for i, (n, m) in enumerate(out)], sys.argv[2], (2.5, -11, 5), (0, 0, 0), 46, (1200, 820))
if __name__ == "__main__": main()
