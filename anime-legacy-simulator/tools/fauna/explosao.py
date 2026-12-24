"""Explosão do meteoro, esculpida: bola de fogo em gomos, haste e chapéu do cogumelo e a parede de poeira da onda de choque.
São formas cheias (nada transparente). Raio 10; o jogo aumenta. Desenho original.

Uso: python explosao.py pasta_saida [foto.png]
"""
import sys
from sculpt import *

rng = np.random.default_rng(5)
def balls(n, make):
    return [make(i) for i in range(n)]
def cloud(p, list_, k):
    d = np.full(len(p), 1e3)
    for c, r in list_: d = smin(d, np.linalg.norm(p - c, axis=1) - r, k)
    return d
def fuzz(p, s): return np.sin(p[:, 0] * s + 1.3 * np.sin(p[:, 1] * s * .7)) * np.sin(p[:, 1] * s * 1.1 + 2) * np.sin(p[:, 2] * s * .9 + 1.7 * np.sin(p[:, 0] * s * .5))
def golden(n, low=-1.):
    i = np.arange(n) + .5; z = 1 - i / n * (1 - low); a = i * 2.39996; r = np.sqrt(np.maximum(1 - z * z, 0)); return np.column_stack([r * np.cos(a), r * np.sin(a), z])

FOGO = [(V(0, 0, 0), 6.6)] + [(d * rng.uniform(5.6, 7.), rng.uniform(1.9, 3.3)) for d in golden(46)]
CAP = [(V(math.cos(a) * 6.2, math.sin(a) * 6.2, rng.uniform(-.6, .5)), rng.uniform(2.3, 3.3)) for a in np.linspace(0, 2 * math.pi, 15, endpoint=False)] + [(V(0, 0, 1.4), 5.4)] + [(V(d[0] * 5, d[1] * 5, 1.6 + d[2] * 4.2), rng.uniform(1.7, 2.7)) for d in golden(22, .1)]
STEM = [(V(math.cos(i * 2.4) * 1.1, math.sin(i * 2.4) * 1.1, -10 + i * .95), 2.1 + 1.6 * abs(i / 21 - .5) ** 1.5 * 2 + rng.uniform(-.2, .4)) for i in range(22)]
WAVE = [(V(math.cos(a) * (10 + rng.uniform(-.25, .5)), math.sin(a) * (10 + rng.uniform(-.25, .5)), h), r) for a in np.linspace(0, 2 * math.pi, 46, endpoint=False) for h, r in ((.35, rng.uniform(.75, 1.05)), (1.25 + rng.uniform(-.2, .3), rng.uniform(.5, .85)))]
def crown(list_, n, share, solid=lambda c, r: True): # gomos menores em cima de cada gomo, só do lado de fora
    out = list(list_)
    for c, r in list_:
        for d in golden(n) @ rot(rng.uniform(0, 360), rng.uniform(0, 360), 0):
            s = r * share * rng.uniform(.6, 1.7); at = c + d * (r * 1.12 - s * .55)
            if all(np.linalg.norm(at - q) > w * .97 for q, w in list_ if q is not c): out.append((at, s))
    return out
FOGO, CAP, STEM = crown(FOGO, 11, .42), crown(CAP, 11, .42), crown(STEM, 9, .42)
WAVE = crown(WAVE, 7, .42)
def shape(list_, k, amp, s): return lambda p: cloud(p, list_, k) - amp * fuzz(p, s)
FORMS = {
    "Fogo": (shape(FOGO, .3, .16, 2.3), (-12,) * 3, (12,) * 3, .3, 17000),
    "Chapeu": (shape(CAP, .3, .16, 2.3), (-12, -12, -6), (12, 12, 10), .3, 16000),
    "Haste": (shape(STEM, .3, .16, 2.3), (-8, -8, -16), (8, 8, 15), .27, 11000),
    "Onda": (shape(WAVE, .16, .07, 4), (-13, -13, -1.2), (13, 13, 3.4), .2, 18000),
}
ROCK, EMBER, GOLD = np.array((92, 62, 56.)), np.array((240, 84, 20.)), np.array((255, 214, 96.))
DUST, SHADE = np.array((214, 186, 152.)), np.array((128, 98, 80.))
PAINT = {"base": (255, 255, 255)}
def main():
    reset(); items, shots = [], []
    for name, (f, lo, hi, step, n) in FORMS.items():
        m = sculpt(f, lo, hi, step, n); P, N = np.array(m.P), np.array(m.N)
        # quanto o ponto está enterrado entre dois gomos: a luz do fogo aparece nas dobras
        far = .75 if name != "Onda" else .35
        deep = np.clip((far - f(P + N * far)) / far * 1.25, 0, 1)
        up = np.clip(N[:, 2] * .5 + .5, 0, 1)[:, None]; deep = deep[:, None]
        if name == "Onda": c = SHADE + (DUST - SHADE) * np.clip(up * 1.15 - deep * .5, 0, 1)
        else:
            c = ROCK * (.5 + .6 * up); c = c + (EMBER - c) * np.clip(deep * 3.2, 0, 1); c = c + (GOLD - c) * np.clip(deep * 2.6 - 1., 0, 1)
        table = {tuple(p): q / 255 for p, q in zip(P, np.clip(c, 0, 255))}
        look = lambda p, n, g, t=table: t.get(tuple(p), 1)
        items.append((name, m, PAINT, look, V(0, 0, 0), None)); shots.append((m, PAINT, look))
    export("Explosao", items, sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2:
        at = {"Fogo": V(-15, 0, 4), "Chapeu": V(13, 0, 17), "Haste": V(13, 0, 1), "Onda": V(0, 0, -14)}; list_ = []
        for (name, *_), (m, a, b) in zip(items, shots):
            t = {tuple(np.array(p) + at[name]): b(p, None, None) for p in m.P}; m.P = [np.array(p) + at[name] for p in m.P]
            list_.append((m, a, lambda p, n, g, t=t: t.get(tuple(p), 1), None))
        photo(list_, sys.argv[2], (6, -72, 26), (0, 0, 3), 40, (1000, 760))
if __name__ == "__main__": main()
