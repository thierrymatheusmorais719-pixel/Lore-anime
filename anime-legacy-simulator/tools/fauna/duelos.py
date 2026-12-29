"""Peças dos golpes de Kakashi e Ituchi: um corvo de asas abertas e uma cabeça de lobo. Desenhos originais do jogo.
Tamanho perto de 1 (comprimento 2, de -1 a 1); a ponta fica na frente (-Y). Claras: o golpe dá a cor.

Uso: python duelos.py pasta_saida [foto.png]
"""
import sys
from sculpt import *

INK = {"base": (255, 255, 255)}
def corvo(): # asas em V: o golpe muda a altura da peça e elas batem
    hull = [(0, -.02), (.2, -.3), (.5, -.36), (.82, -.2), (1.16, .02), (1.3, .3), (1.14, .24), (1.08, .42), (.95, .3), (.86, .5), (.74, .34), (.62, .52), (.5, .36), (.34, .46), (.2, .3), (0, .3)]
    def f(p):
        y = p[:, 1]; r = smooth(y, [-.62, -.4, -.1, .3, .62], [.1, .15, .2, .15, .05]); d = (np.hypot(p[:, 0], (p[:, 2] - .02) * 1.1) - r) * .8 + np.maximum(np.abs(y) - .6, 0)
        d = smin(d, ellipsoid(p, (0, -.62, .07), (.13, .18, .13)), .06); d = smin(d, cone(p, (0, -.76, .06), (0, -1, .0), .065, .012), .03)
        d = smin(d, fin(p, [(-.05, 0), (-.25, .42), (-.12, .4), (0, .48), (.12, .4), (.25, .42), (.05, 0)], (0, .5, .02), (1, 0, 0), (0, 1, 0), .03, .08), .04)
        for s in (-1, 1):
            q = p.copy(); q[:, 2] -= .42 * np.abs(p[:, 0]) ** 1.25
            d = smin(d, fin(q, hull, (0, 0, .08), (s, 0, 0), (0, 1, 0), .034, .1), .05)
        return d
    return sculpt(f, (-1.45, -1.1, -.35), (1.45, 1.1, 1), .034, 1500), lambda p, n, g: (.62 + .38 * max(0, n[2])) * (.72 + .28 * abs(math.sin(p[0] * 13)) if abs(p[0]) > .25 and p[1] > 0 else 1)
def lobo(): # cabeça de lobo mordendo, com a juba soprada para trás
    def f(p):
        d = ellipsoid(p, (0, -.02, .1), (.4, .46, .38)); d = smin(d, cone(p, (0, -.3, .06), (0, -.86, .0), .24, .13), .12); d = smin(d, ellipsoid(p, (0, -.94, .05), (.08, .07, .06)), .04)
        jaw = cone(p, (0, -.12, -.2), (0, -.72, -.42), .17, .08); d = smin(d, jaw, .08)
        for s in (-1, 1):
            d = smin(d, cone(p, (s * .23, .02, .36), (s * .33, .16, .8), .15, .012), .05); d = smin(d, ellipsoid(p, (s * .2, -.28, .27), (.12, .16, .06), (18, 0, s * 20)), .05)
            d = np.minimum(d, cone(p, (s * .1, -.8, -.06), (s * .1, -.8, -.27), .036, .004)); d = np.minimum(d, cone(p, (s * .07, -.68, -.36), (s * .07, -.7, -.2), .03, .004))
            for k in range(3): d = np.minimum(d, cone(p, (s * .14, -.66 + k * .12, -.08), (s * .14, -.66 + k * .12, -.18), .026, .004))
            for k, (z, l, o) in enumerate(((.42, 1, .3), (.2, 1.12, .52), (-.04, .98, .5), (-.26, .8, .34))): d = smin(d, cone(p, (s * .28, .18, z * .8), (s * o, l, z * 1.35), .16, .01), .06)
        for z, l in ((.42, .95), (.1, 1.18), (-.2, .9)): d = smin(d, cone(p, (0, .2, z), (0, l, z * 1.5), .2, .01), .07)
        for s in (-1, 1): d = smax(d, -ellipsoid(p, (s * .235, -.36, .2), (.06, .1, .035), (0, 0, s * 25)), .02) # olho fundo
        return d
    def tone(p, n, g):
        if abs(abs(p[0]) - .225) < .06 and abs(p[1] + .36) < .1 and abs(p[2] - .2) < .04: return .1
        if -.62 < p[1] < -.1 and -.28 < p[2] < -.08 and abs(p[0]) < .12: return .16 # boca
        return .55 + .45 * max(0, n[2]) - .12 * abs(math.sin(p[1] * 9 + p[2] * 4)) * (p[1] > .2)
    return sculpt(f, (-.8, -1.15, -.75), (.8, 1.3, 1), .034, 2600), tone
def punho(): # punho fechado de madeira, com o tronco atrás
    def f(p):
        a = np.arctan2(p[:, 0], p[:, 2]); bark = .022 * np.sin(a * 9 + 1.6 * np.sin(p[:, 1] * 5)) + .012 * np.sin(a * 17 - p[:, 1] * 7)
        d = cone(p, (0, 1.1, 0), (0, -.1, 0), .36, .27) + bark
        d = smin(d, ellipsoid(p, (0, -.5, 0), (.46, .42, .4)) + bark * .4, .12)
        for k in range(4): x = -.33 + k * .22; d = smin(d, cone(p, (x, -.84, .2), (x, -.9, -.12), .125, .115), .035); d = smin(d, cone(p, (x, -.62, .34), (x, -.86, .22), .11, .12), .035)
        d = smin(d, cone(p, (.44, -.42, -.12), (.12, -.88, -.3), .13, .1), .05)
        for c, e, r in (((.2, .5, .22), (.5, .1, .62), .07), ((-.24, .8, .1), (-.66, .5, .36), .06), ((0, .9, -.2), (.1, .6, -.66), .06)): d = smin(d, cone(p, c, e, r, .012), .05) # galhos quebrados
        return d
    def tone(p, n, g): a = math.atan2(p[0], p[2]); return (.66 + .34 * max(0, n[2])) * (.72 + .28 * abs(math.sin(a * 4.5 + .8 * math.sin(p[1] * 5)))) if p[1] > -.2 else (.7 + .3 * max(0, n[2])) * (.86 + .14 * abs(math.sin(p[1] * 16 + 3 * p[0])))
    return sculpt(f, (-.8, -1.15, -.8), (.8, 1.6, .8), .036, 2600), tone
def espinho(): # espinho curvo de raiz, de pé (a ponta é +Z)
    pts = [(0, 0, -1), (.05, .04, -.4), (.02, .16, .2), (-.02, .06, .7), (0, -.12, 1)]; rr = (.34, .29, .2, .1, .006)
    def f(p):
        a = np.arctan2(p[:, 0], p[:, 1]); d = np.full(len(p), 9.)
        for i in range(4): d = smin(d, cone(p, pts[i], pts[i + 1], rr[i], rr[i + 1]), .05)
        d = d + .018 * np.sin(a * 6 + p[:, 2] * 5) * (p[:, 2] < .6)
        for c, e in (((.2, .05, -.4), (.52, .0, .0)), ((-.14, .12, .1), (-.4, .3, .42)), ((.05, .2, .3), (.24, .42, .56))): d = smin(d, cone(p, c, e, .08, .006), .05)
        return d
    return sculpt(f, (-.75, -.6, -1.4), (.75, .7, 1.1), .03, 1400), lambda p, n, g: (.45 + .55 * min(1, max(0, (p[2] + 1) / 1.7))) * (.8 + .2 * n[2])
def rocha(): # rocha lascada, em camadas
    rng = np.random.default_rng(5); dirs = rng.normal(size=(26, 3)); dirs /= np.linalg.norm(dirs, axis=1)[:, None]; off = rng.uniform(.74, .95, 26)
    def f(p): return np.max(p @ dirs.T - off, axis=1) + .02 * np.sin(p[:, 0] * 7 + p[:, 2] * 4) * np.sin(p[:, 1] * 6)
    return sculpt(f, (-1.15, -1.15, -1.15), (1.15, 1.15, 1.15), .06, 1500), lambda p, n, g: (.5 + .42 * max(0, n[2]) + .08 * n[0]) * (.86 + .14 * abs(math.sin(p[2] * 8 + p[0] * 2)))
def main():
    reset(); C, fc = corvo(); L, fl = lobo(); clear = lambda m, t: (m, lambda *a: min(1, t(*a)) ** .45) # tons claros: a cor vem do jogo
    out = [("Corvo", C, fc), ("Lobo", L, fl)] + [(n, *clear(*k())) for n, k in (("PunhoTronco", punho), ("Espinho", espinho), ("Rocha", rocha))]
    export("Duelos", [(n, m, INK, t, V(0, 0, 0), None) for n, m, t in out], sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2:
        shots = [(m, {"base": c}, t, np.block([[rot(*turn), np.array([[i * 2.4 - 2.4], [0], [-2.6]])], [np.zeros((1, 3)), np.ones((1, 1))]])) for i, ((n, m, t), c, turn) in enumerate(zip(out[2:], ((150, 100, 60), (110, 120, 60), (140, 132, 120)), ((10, 0, 50), (0, 0, 20), (0, 0, 0))))]
        for i, ((n, m, t), c, turn) in enumerate(((out[0], (60, 40, 60), (35, 0, 40)), (out[1], (110, 190, 255), (0, 0, 60)), (out[1], (110, 190, 255), (0, 0, 10)))):
            M = np.eye(4); M[:3, :3] = rot(*turn); M[:3, 3] = (i * 2.7 - 2.7, 0, 0); shots.append((m, {"base": c}, t, M))
        photo(shots, sys.argv[2], (0, -14, 0), (0, 0, -1.3), 45, (1200, 800))
if __name__ == "__main__": main()
