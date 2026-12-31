"""Formas parecidas (cascos.json) das malhas do Guts, só para as FOTOS fora do Roblox, feitas olhando a miniatura do catálogo. No jogo aparece a malha verdadeira.
Uso: python tools/modelos/formas_guts.py"""
import json, os
import numpy as np
AQUI = os.path.dirname(os.path.abspath(__file__)); pi = np.pi; ale = np.random.RandomState(4)
def tiras(cor, *listas): # cada lista = pares (borda, borda), nas medidas da caixa (-0,5 a 0,5)
    V, F = [], []
    for l in listas:
        F += [len(V) // 3 + i for k in range(len(l) - 1) for i in (2 * k, 2 * k + 1, 2 * k + 2, 2 * k + 1, 2 * k + 3, 2 * k + 2)]
        V += [int(round(float(c) * 999)) for par in l for p in par for c in p]
    return {"v": V, "f": F, "c": cor}
def tubo(secoes, cantos=16, base=0.): # secoes = (y, raio x, raio z)
    P = lambda s, t: (s[1] * np.cos(t), s[0], s[2] * np.sin(t))
    return [[(P(a, base + 2 * pi * i / cantos), P(b, base + 2 * pi * i / cantos)) for i in range(cantos + 1)] for a, b in zip(secoes, secoes[1:])]
def coroa(pontas, fundo): # respingo em bacia, com pontas de alturas diferentes
    alt = ale.uniform(.35, 1, pontas); lista = []
    for i in range(pontas * 2 + 1):
        t = pi * i / pontas; h = alt[(i // 2) % pontas] if i % 2 else .16; r = lambda y: .5 * np.sqrt(max(0, 1 - (1 - y) ** 2 * .9))
        lista.append((tuple((r(fundo) * np.cos(t), fundo - .5, r(fundo) * np.sin(t))), (r(h) * np.cos(t), h - .5, r(h) * np.sin(t))))
    return [lista]
def fios(n):
    out = []
    for k in range(n):
        a, b, r1, w = 2 * pi * k / n, ale.uniform(.5, 1.6), ale.uniform(.3, .5), .02
        P = lambda s, d: ((.08 + (r1 - .08) * s ** .6) * np.cos(a + b * s + d), s - .5, (.08 + (r1 - .08) * s ** .6) * np.sin(a + b * s + d))
        out.append([(P(i / 14, -w * 8 * (1 - i / 14)), P(i / 14, w * 8 * (1 - i / 14))) for i in range(15)])
    return out
def chifre(p, q, r):
    p, q = np.array(p, float), np.array(q, float)
    return [[(tuple(p + r * np.array((np.cos(t), 0, np.sin(t)))), tuple(q)) for t in np.linspace(0, 2 * pi, 7)]]
branco, ferro, preto, couro = [255] * 3, [92, 94, 100], [44, 42, 46], [70, 46, 36]
arq = os.path.join(AQUI, "cascos.json"); T = json.load(open(arq))
T["133745174621014"] = tiras(ferro, *tubo([(-.5, 0, 0), (-.38, .4, .5), (.5, .5, .5), (.5, 0, 0)], 6))
T["101327822838028"] = tiras(preto, *tubo([(-.5, 0, 0), (-.5, .2, .5), (-.1, .45, .5), (.5, .5, .5), (.5, 0, 0)], 4, pi / 4))
T["110810582934554"] = tiras(preto, *tubo([(-.5, .4, .4), (.5, .4, .4)])); T["72230943112706"] = tiras(couro, *tubo([(y / 16 - .5, .5 - .08 * (y % 2), .5 - .08 * (y % 2)) for y in range(17)]))
T["119179007345715"] = tiras(ferro, *tubo([(-.5, .4, .4), (0, .5, .5), (.5, .2, .2), (.5, 0, 0)]))
elmo = tubo([(-.35, .42, .40), (-.1, .47, .44), (.12, .43, .42), (.3, .28, .3), (.4, 0, .05)], 14)
elmo = [[tuple((x, y, z * (1.15 if z < 0 else 1) - (.12 if z < -.2 and y < 0 else 0)) for x, y, z in par) for par in l if not False] for l in elmo]
T["86160827631052"] = tiras(preto, *elmo, *[c for s in (-1, 1) for c in chifre((s * .44, -.1, .1), (s * .5, .5, .3), .05) + chifre((s * .42, -.3, 0), (s * .5, -.5, .2), .05)], *chifre((0, -.2, -.42), (0, -.5, -.5), .12))
queixo = [((.5 * s, .1, .5), (.42 * s, -.35, .5)) for s in (-1,)] + [((x, .1, z), (x * .9, -.4, z)) for x, z in ((-.46, .2), (-.3, -.2), (0, -.5), (.3, -.2), (.46, .2), (.5, .5))]
T["73942045359420"] = tiras(preto, queixo, *[chifre((x, .08, z), (x, .5, z), .035)[0] for x, z in ((-.42, .1), (-.34, -.1), (-.2, -.32), (.2, -.32), (.34, -.1), (.42, .1))])
T["77635809559893"] = tiras(branco, *coroa(15, .06)); T["108844912031049"] = tiras(branco, *coroa(11, .0)); T["114769055194730"] = tiras(branco, *fios(14))
T["750305703"] = tiras(branco, [((.5 * np.cos(t), .5, .5 * np.sin(t)), (.48 * np.cos(t), -.5, .48 * np.sin(t))) for t in np.linspace(0, 2 * pi, 41)])
json.dump(T, open(arq, "w"), separators=(",", ":")); print(len(T), "formas")
