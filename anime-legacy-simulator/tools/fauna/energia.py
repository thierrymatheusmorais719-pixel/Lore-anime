"""Formas de energia em 3D para os poderes: núcleo, rede, vórtice, onda, coroa, cauda, disco, cosmos e estrelas. Desenho original.

Uso: python energia.py pasta_saida [foto.png]. Raio 1; brancas: quem usa dá a cor. Tudo é feito de fitas com volume que nascem finas,
engordam e acabam rasgadas, nunca de círculos perfeitos.
"""
import sys
from sculpt import *

unit = lambda v: v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
def ribbon(m, path, up, width, thick, g="base"):
    """Fita com volume: corte em losango (esquerda, cima, direita, baixo) ao longo do caminho."""
    n = len(path); d = np.gradient(path, axis=0); d = unit(d); up = unit(up - (up * d).sum(1, keepdims=True) * d); side = np.cross(d, up); w = np.broadcast_to(width, n)[:, None]; t = np.broadcast_to(thick, n)[:, None]
    P = np.stack([path - side * w, path + up * t, path + side * w, path - up * t], 1).reshape(-1, 3); N = np.stack([-side, up, side, -up], 1).reshape(-1, 3); T = []
    for i in range(n - 1):
        for k in range(4):
            a, b, c, e = i * 4 + k, i * 4 + (k + 1) % 4, i * 4 + 4 + (k + 1) % 4, i * 4 + 4 + k; T += [(a, b, c), (a, c, e)]
    q = P[np.array(T)]; fn = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]); flip = (fn * N[np.array(T)].mean(1)).sum(1) < 0
    m.add(P, N, [(t[0], t[2], t[1]) if f else t for t, f in zip(T, flip)], g)
    tail = .55 + .45 * np.sin(np.linspace(0, 1, n) * math.pi) ** .6 # miolo claro, bordas e pontas escuras: a fita ganha volume mesmo sendo luz pura
    for i in range(n):
        for k in range(4): glow[tuple(P[i * 4 + k])] = tail[i] * (1 if k % 2 else .5)
def swell(u, peak=.35, sharp=1.): return np.where(u < peak, np.sin(u / peak * math.pi / 2), np.cos((u - peak) / (1 - peak) * math.pi / 2)) ** sharp
def wave(p, s, o=0.): return np.sin(p[:, 0] * s + o + 1.4 * np.sin(p[:, 1] * s * .8 + o)) * np.sin(p[:, 1] * s * 1.1 + 2 + o) + np.sin(p[:, 2] * s * .9 + 1.6 * np.sin(p[:, 0] * s * .6 + o) + 1) * .8
def globe(nu, nv, inward=False):
    a, e = np.meshgrid(np.arange(nu) / nu * 2 * math.pi, (np.arange(nv + 1) / nv - .5) * math.pi); P = np.stack([np.cos(a) * np.cos(e), np.sin(a) * np.cos(e), np.sin(e)], -1).reshape(-1, 3); T = []
    for j in range(nv):
        for i in range(nu):
            a0, b0, c0, d0 = j * nu + i, j * nu + (i + 1) % nu, (j + 1) * nu + (i + 1) % nu, (j + 1) * nu + i; T += ([(a0, b0, c0)] if j else []) + ([(a0, c0, d0)] if j < nv - 1 else [])
    return P, [(t[0], t[2], t[1]) if inward else t for t in T]

glow = {} # brilho das fitas
tone = {} # brilho de cada vértice: a massa clareia nas cristas e escurece nos vales
def core():
    P, T = globe(60, 32); q = P + .32 * np.stack([wave(P, 2.1), wave(P + 3, 2.1), wave(P + 7, 2.1)], 1); h = 1 - np.abs(wave(q, 3.1)) / 1.8; h = np.clip(h, 0, 1) ** 1.6
    m = Mesh(); R = P * (.88 + .12 * h)[:, None]; m.add(R, P, T, "base")
    for r, x in zip(R, h): tone["Nucleo", tuple(r)] = .16 + .84 * x
    return m
def web(seed, strands):
    g = np.random.default_rng(seed); m = Mesh()
    for i in range(strands):
        ax = unit(g.normal(size=3)); s = unit(np.cross(ax, g.normal(size=3))); c = np.cross(ax, s); long = g.uniform(1.6, 4.2); u = np.linspace(0, 1, 26); a = g.uniform(0, 6) + u * long; lat = g.uniform(-.7, .7) + (u - .5) * g.uniform(-1.3, 1.3)
        n = np.outer(np.cos(a) * np.cos(lat), s) + np.outer(np.sin(a) * np.cos(lat), c) + np.outer(np.sin(lat), ax); r = 1 + .07 * np.sin(a * 2 + i) + .16 * np.clip(u - .7, 0, 1) # a ponta se solta da esfera
        ribbon(m, n * r[:, None], n, g.uniform(.008, .036) * swell(u, .4), .01 * swell(u, .4))
    return m
def vortex():
    g = np.random.default_rng(4); m = Mesh(); up = np.tile(V(0, 0, 1), (30, 1))
    for i in range(7): # sete braços desiguais; cada um é um feixe de fios finos que se abre na ponta
        base = i / 7 * 2 * math.pi + g.uniform(-.25, .25); reach = g.uniform(.74, 1); turn = g.uniform(2.6, 3.8)
        for k in range(8):
            lo = g.uniform(0, .45) ** 1.3; u = np.linspace(lo, lo + (1 - lo) * g.uniform(.6, 1), 30); v = (u - u[0]) / (u[-1] - u[0]); side = (k - 3.5) / 3.5
            r = .1 + (reach - .1) * u ** .85 + side * .03 * u; a = base + turn * u ** .7 + side * (.05 + .2 * u); h = .18 * r * r + g.uniform(-.05, .05) * u
            ribbon(m, np.stack([np.cos(a) * r, np.sin(a) * r, h], 1), up, g.uniform(.006, .02) * (1.5 if k in (3, 4) else 1) * swell(v, .5), .008 * swell(v, .5))
    return m
def shock():
    g = np.random.default_rng(9); m = Mesh()
    for i in range(30): # arcos finos e soltos, em raios e alturas diferentes: juntos lembram uma onda de choque partida
        a0 = i / 30 * 2 * math.pi + g.uniform(-.2, .2); u = np.linspace(0, 1, 24); a = a0 + u * g.uniform(.35, 1.5); r = g.uniform(.7, 1.) + .1 * u * g.uniform(-.4, 1.4); out = np.stack([np.cos(a), np.sin(a), 0 * a], 1); h = .16 * g.random() ** 2 * np.sin(u * math.pi)
        ribbon(m, out * r[:, None] + np.outer(h, V(0, 0, 1)), out * .5 + V(0, 0, 1), g.uniform(.004, .017) * swell(u, .3), .006 * swell(u, .3))
    for i in range(30): # riscos que saem de raspão, quase na direção do giro
        a = g.uniform(0, 6.28); u = np.linspace(0, 1, 14); r = g.uniform(.8, .95) + u * g.uniform(.12, .5); t = a + u * g.uniform(.25, .7); ribbon(m, np.stack([np.cos(t) * r, np.sin(t) * r, .22 * u * g.random()], 1), np.tile(V(0, 0, 1), (14, 1)), g.uniform(.003, .009) * swell(u, .3), .004 * swell(u, .3))
    return m
def crown():
    g = np.random.default_rng(21); m = Mesh()
    for i in range(34):
        z = 1 - 2 * (i + .5) / 34; a = i * 2.39996 + g.uniform(-.25, .25); d = V(math.cos(a) * math.sqrt(1 - z * z), math.sin(a) * math.sqrt(1 - z * z), z); u = np.linspace(0, 1, 9); long = .42 + .58 * g.random() ** 1.7; bend = np.cross(d, unit(g.normal(size=3))) * g.uniform(.05, .2)
        path = np.outer(.1 + u * (long - .1), d) + np.outer(u ** 2 * long, bend); w = g.uniform(.045, .1) * (1 - u) ** .85 * np.minimum(1, u * 6 + .3); ribbon(m, path, np.tile(unit(np.cross(d, V(.3, .5, .8))), (9, 1)), w, w * .8)
    return m
def comet(): # o nariz fica na origem, apontado para a frente (-Y); a cauda vai para trás
    g = np.random.default_rng(6); m = Mesh()
    for i in range(20):
        a = i / 20 * 2 * math.pi + g.uniform(-.12, .12); u = np.linspace(0, 1, 26); long = g.uniform(.9, 2.6); y = -.62 + u * long; r = .98 * np.sqrt(np.clip(1 - np.clip(1 - (y + .62) / .95, 0, 1) ** 2, 0, 1)) * (1 - .32 * np.clip(y, 0, 3) / 2); t = a + u * long * .55
        out = np.stack([np.cos(t), 0 * t, np.sin(t)], 1); path = out * (r + .03)[:, None]; path[:, 1] = y; ribbon(m, path, out, g.uniform(.05, .12) * swell(u, .28), .02 * swell(u, .28))
    return m
def fire(): # línguas de fogo em volta de um corpo: base no chão, altura 1, raio de até 1
    g = np.random.default_rng(12); m = Mesh()
    for i in range(24):
        a = i * 2.39996 + g.uniform(-.2, .2); u = np.linspace(0, 1, 18); r0 = g.uniform(.45, .95); tall = g.uniform(.4, 1) * (1.25 - .45 * r0); k = g.uniform(0, 6); r = r0 * (1 - .5 * u ** 1.4) + .07 * np.sin(u * 7 + k) * u; t = a + .3 * np.sin(u * 5 + k) * u + .5 * u ** 2
        path = np.stack([np.cos(t) * r, np.sin(t) * r, u * tall], 1); w = g.uniform(.06, .13) * swell(np.clip(u + .12, 0, 1), .32) * (1 + .3 * np.sin(u * 11 + k)); ribbon(m, path, np.stack([np.cos(t), np.sin(t), 0 * t], 1), w, w * .35)
    return m
def blaze(): # fogo com as cores já pintadas: lâminas finas e tortas lado a lado, que se bifurcam; largura 2 em X, altura 1
    g = np.random.default_rng(31); m = Mesh()
    def tongue(foot, tall, wide, drift):
        u = np.linspace(0, 1, 22); o = g.uniform(0, 6.28); sway = (.035 + .09 * u) * np.sin(u * g.uniform(5, 8) + o) * tall; P = np.stack([foot[0] + drift * u ** 1.6 + sway, foot[1] + .1 * np.sin(u * 4 + o * 2) * u, foot[2] + tall * u], 1)
        w = wide * np.sin(np.clip(u * 1.5 + .22, 0, 1) * math.pi / 2) * (1 - u) ** .75 * (1 + .25 * np.sin(u * 9 + o))
        ribbon(m, P, np.tile(V(0, 1, 0), (22, 1)), w, w * .2)
        return P, w
    for i in range(30):
        x = (i + g.uniform(-.4, .4)) / 29 * 2 - 1; deep = g.uniform(-.2, .2); tall = g.uniform(.45, 1) * (1 - .3 * abs(x) ** 3); P, w = tongue(V(x * .93, deep, 0), tall, g.uniform(.055, .11), g.uniform(-.12, .12))
        if i % 2: j = int(g.integers(7, 13)); tongue(P[j], tall * g.uniform(.25, .42), w[j] * .75, g.choice([-1, 1]) * g.uniform(.08, .16)) # galho que se solta
    return m
def heat(p, n, g): # a cor vem da altura; a face de trás de cada lâmina fica um pouco mais escura
    ramp = np.array([(1, .95, .66), (1, .74, .26), (1, .43, .08), (.9, .17, .03), (.5, .04, .01)]); h = p[2] * 1.05 + .06 * math.sin(p[0] * 19 + p[1] * 9); return np.array([np.interp(h, [0, .22, .5, .78, 1.05], ramp[:, k]) for k in range(3)]) * (.8 + .2 * glow.get(tuple(p), 1))
def disc():
    g = np.random.default_rng(13); m = Mesh()
    for i in range(46):
        r = .5 + .5 * (i / 45) ** .9 + g.uniform(-.015, .015); u = np.linspace(0, 1, 34); a = g.uniform(0, 6.28) + u * g.uniform(1.6, 4.4); path = np.stack([np.cos(a) * r, np.sin(a) * r, .012 * np.sin(a * 2 + i)], 1) * (1 + .05 * u)[:, None]; k = len(m.P); ribbon(m, path, np.tile(V(0, 0, 1), (34, 1)), g.uniform(.012, .03) * swell(u, .5), .008 * swell(u, .5))
        for p in m.P[k:]: tone["Disco", tuple(p)] = np.interp(np.linalg.norm(p), [.5, .62, 1.02], [1, .85, .32])
    return m
def sky():
    P, T = globe(110, 54, True); m = Mesh(); m.add(P, -P, T, "base"); q = P + .28 * np.stack([wave(P, 1.7, 1), wave(P, 1.9, 4), wave(P, 1.6, 7)], 1); band = np.exp(-((P @ unit(V(.45, .3, .85))) / .3) ** 2)
    a, b, c = np.clip(wave(q, 2.3, 2) * .5 + .4, 0, 1), np.clip(wave(q, 2.9, 5) * .5 + .35, 0, 1), np.clip(wave(q, 5.5, 9) * .5 + .5, 0, 1); glow = band * (.35 + .65 * c)
    for p, x, y, z, k in zip(P, a, b, glow, c):
        col = V(7, 6, 22) + V(70, 20, 130) * x ** 2 * (.35 + .65 * z) + V(12, 62, 150) * y ** 2 * (.3 + .7 * z) + V(210, 120, 190) * z ** 2 * x * .75; tone["Cosmo", tuple(p)] = np.clip(col, 0, 255) / 255
    return m
def stars():
    g = np.random.default_rng(31); m = Mesh(); cone = np.array([(1, 1, 1), (1, -1, -1), (-1, 1, -1), (-1, -1, 1)], float)
    for i in range(620):
        d = unit(g.normal(size=3)); d = unit(d - unit(V(.45, .3, .85)) * (d @ unit(V(.45, .3, .85))) * (.75 if i % 2 else 0)); s = .0009 + .0026 * g.random() ** 5; P = d * .955 + cone * s; m.add(P, unit(cone), [(0, 1, 2), (0, 3, 1), (0, 2, 3), (1, 3, 2)], "base"); c = [V(1, 1, 1), V(.7, .87, 1), V(1, .85, .62), V(.86, .74, 1)][i % 4] * g.uniform(.55, 1)
        for p in P: tone["Estrelas", tuple(p)] = c
    return m
PAINT = {"base": (255, 255, 255)}
def main():
    reset(); out = [("Nucleo", core()), ("Rede", web(2, 22)), ("Redemoinho", web(17, 14)), ("Vortice", vortex()), ("Onda", shock()), ("Coroa", crown()), ("Cauda", comet()), ("Labareda", fire()), ("Chama", blaze()), ("Disco", disc()), ("Cosmo", sky()), ("Estrelas", stars())]
    shade = lambda name: heat if name == "Chama" else (lambda p, n, g: tone.get((name, tuple(p)), glow.get(tuple(p), 1)))
    export("Energia", [(n, m, PAINT, shade(n), V(0, 0, 0), None) for n, m in out], sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2:
        tint = [(150, 60, 255), (120, 200, 255), (255, 120, 200), (60, 130, 255), (255, 90, 90), (255, 170, 240), (180, 90, 255), (255, 255, 255)]; shots = [(m, {"base": tint[i]}, shade(n), np.array([[1, 0, 0, (i % 4) * 2.6 - 3.9], [0, 1, 0, 1.5 - (i // 4) * 3.1], [0, 0, 1, 0], [0, 0, 0, 1]])) for i, (n, m) in enumerate(out[:7] + out[8:9])]
        photo(shots, sys.argv[2], (0, -6.5, 11), (0, -.4, 0), 34, (1300, 800), glow=range(8))
if __name__ == "__main__": main()
