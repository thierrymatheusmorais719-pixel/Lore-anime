"""Vigia imperfeito: o guardião ainda incompleto do ArcoVoltaico, pela folha de referência do dono do jogo. Meio corpo de ossos de energia roxa,
crânio de chifres com olhos amarelos, costelas atrás de quem chama; o braço direito já tem carne e protege a frente, o esquerdo ainda é só osso.

Uso: python imperfeito.py pasta_saida [foto.png]
Frente = -Y, chão em Z = 0; o jogador (5 studs) fica em pé na origem. Um lutador por baixo dá a escala do desenho.
"""
import sys
from multiprocessing import Pool
from sculpt import *

unit = lambda v: np.array(v, float) / max(1e-9, np.linalg.norm(v))
key = lambda p: tuple(np.round(p, 4))
def near(ds, k=.08):
    d = ds[0]
    for e in ds[1:]: d = smin(d, e, k)
    return d
def tube(p, pts, radii, k=.05): return near([cone(p, a, b, ra, rb) for a, b, ra, rb in zip(pts, pts[1:], radii, radii[1:])], k)
def bone(p, a, b, r, head=1.75): # haste fina com duas cabeças em cada ponta
    a, b = V(*a), V(*b); u = unit(b - a); w = unit(np.cross(u, V(.1, 1, .2))); m = (a + b) / 2; d = near([cone(p, a, m, r * 1.15, r * .82), cone(p, m, b, r * .82, r * 1.15)], r * .5)
    for c, s in ((a, 1), (b, -1)):
        for t in (1, -1): d = smin(d, ellipsoid(p, c + w * t * r * .72 + u * s * r * .2, (r * head * .72,) * 3), r * .5)
    return d
def fold(p): return np.column_stack([np.abs(p[:, 0]), p[:, 1:]]) # os dois lados iguais

# ---------------------------------------------------------------- tronco
SP = spline([(0, 2.8, .7), (0, 2.95, 1.9), (0, 3.3, 3.3), (0, 3.35, 4.9), (0, 2.95, 6.1), (0, 2.1, 6.95), (0, 1.35, 7.7)], 17)
WIDE, LOW = [1.3, 1.8, 2.12, 2.3, 2.38, 2.34, 2.2, 1.95, 1.6], [.12, .3, .48, .62, .74, .84, .92, .95, .9]
def rib(i):
    z0 = 6.35 - i * .47; y0 = np.interp(z0, SP[:, 2], SP[:, 1]); front = .62 + .05 * i; end = 1 if i < 6 else (.8, .66, .52)[i - 6]; P = []
    for t in np.linspace(.02, end, 9):
        a = t * math.pi; c = (y0 + front) / 2; x = WIDE[i] * math.sin(a) ** .8 if a < math.pi - .01 else 0
        P.append(V(max(x, .22), c + (y0 - front) / 2 * math.cos(a), z0 - LOW[i] * math.sin(min(a, 2.2) / 2.2 * math.pi / 2) + (.28 if i > 1 else .05) * step(t, .7, 1)))
    return P
def step(x, a, b): k = min(1, max(0, (x - a) / (b - a))); return k * k * (3 - 2 * k)
RIBS = [rib(i) for i in range(9)]
def blade(p): # escápula: placa triangular com a crista
    pts = smooth_poly([(-.1, .15), (1.75, .5), (1.6, .05), (.95, -.9), (.45, -2.05), (.2, -1.9)], 1); d = fin(p, pts, (1.15, 3.42, 6.2), (.92, -.38, .06), (0, .06, 1), .16, .3, 0, None, .3)
    return smin(d, tube(p, [V(1.2, 3.55, 6.15), V(2.1, 3.3, 6.5), V(2.95, 2.45, 6.95)], [.1, .17, .24]), .12)
def tronco(p):
    q = fold(p); d = None
    for i, c in enumerate(SP):
        u = unit(SP[min(i + 1, 16)] - SP[max(i - 1, 0)]); big = 1.16 - .035 * i; back = unit(np.cross(V(1, 0, 0), u)); back = back if back[1] > 0 else -back
        e = smin(cone(q, c - u * .1, c + u * .1, .27 * big, .27 * big), cone(q, c + back * .15, c + back * .72 - V(0, 0, .3), .13, .05), .1); e = smin(e, cone(q, c + back * .12, c + back * .2 + V(.58 * big, 0, .02), .12, .07), .08); d = e if d is None else smin(d, e, .035)
    for i, P in enumerate(RIBS): d = smin(d, tube(q, P, [.2, .19, .18, .175, .17, .165, .16, .15, .13 if i < 6 else .05]), .05)
    st = near([ellipsoid(q, (0, .62, 6.0), (.52, .17, .36)), ellipsoid(q, (0, .6, 5.35), (.3, .15, .5)), ellipsoid(q, (0, .66, 4.6), (.33, .15, .48)), cone(q, (0, .72, 4.2), (0, .8, 3.7), .16, .04)], .12); d = smin(d, st, .08)
    d = smin(d, tube(q, [V(.42, .55, 6.25), V(1.2, .45, 6.6), V(2.1, .85, 6.75), V(2.95, 1.6, 6.9)], [.25, .18, .18, .27]), .06)
    d = smin(d, blade(q), .06)
    return d
# ---------------------------------------------------------------- crânio e queixo
EYE, SOCK = V(.4, -.8, 8.44), (.33, .46, .27)
def grin(q): return .24 * np.clip(q[:, 0] / .56, 0, 1.15) ** 2 # a boca sobe para os lados: sorriso de caveira
def casca(q):
    d = smin(ellipsoid(q, (0, .42, 9.05), (.98, 1.2, 1.08)), ellipsoid(q, (0, -.3, 8.35), (.8, .56, .66)), .4); d = smin(d, smax(ellipsoid(q, (0, -.26, 7.98), (.6, .62, .74)), 7.62 + grin(q) - q[:, 2], .03), .16) # o osso de cima desce inteiro até a raiz dos dentes
    d = smin(d, tube(q, [V(.4, -.7, 8.08), V(.72, -.42, 8.1), V(.86, .2, 8.4)], [.13, .16, .1]), .2) # maçã do rosto
    return smin(d, tube(q, [V(.1, -.86, 8.6), V(.42, -.8, 8.8), V(.78, -.45, 9.04)], [.15, .17, .1]), .16) # sobrancelha brava
def sock(q): return smin(ellipsoid(q, EYE, SOCK, (0, -16, 0)), ellipsoid(q, (.8, .05, 8.02), (.2, .4, .2)), .02)
def nariz(q): return np.maximum.reduce([q[:, 0] * .905 + (q[:, 2] - 8.33) * .425, 8.03 - q[:, 2], q[:, 1] + .5]) - .02 # um furo só, em triângulo
def teeth(q, z, h): # 8 de cada lado da frente, no tamanho da folha: baixos, com vão preto entre um e outro, que seguem a curva da boca e sobem com ela
    L = []
    for i in range(6):
        a = (i + .5) * .25; c = V(.565 * math.sin(a), -.29 - .59 * math.cos(a), 0); c[2] = z + .24 * (c[0] / .56) ** 2
        u = V(0, 0, h * (1 - .03 * i) - .05); L.append(cone(q, c - u, c + u, .053, .053))
    return np.minimum.reduce(L)
def cima(q): return teeth(q, 7.54, .118)
def baixo(q): return teeth(q, 7.2, .108)
def fundo(q): return ellipsoid(q, (0, -.2, 7.43), (.49, .54, .27)) # o escuro de dentro, atrás dos dentes
def cranio(p):
    q = fold(p); d = smax(smax(casca(q), -sock(q), .04), -nariz(q), .02); d = np.minimum(smin(d, cima(q), .012), fundo(q))
    return smin(d, tube(q, spline([V(.66, .2, 9.6), V(1.05, .22, 9.8), V(1.4, .16, 10.12), V(1.64, .04, 10.55), V(1.72, -.06, 10.95)], 9), np.interp(np.linspace(0, 1, 9), (0, .3, .6, .85, 1), (.36, .28, .18, .08, .015)), .1), .14)
def queixo(p): # mandíbula inteira: placa que sobe até a orelha, canto marcado, borda que desce até um queixo estreito com a ponta redonda
    q = fold(p); d = smin(ellipsoid(q, (.72, .3, 7.72), (.085, .36, .52), (8, 0, 0)), cone(q, (.68, .26, 7.4), (.62, -.05, 7.22), .15, .14), .1)
    d = smin(d, near([cone(q, (.66, .22, 7.36), (.42, -.42, 6.95), .15, .15), cone(q, (.42, -.42, 6.95), (.12, -.82, 6.6), .15, .15)], .06), .08) # a borda de baixo
    d = smin(d, ellipsoid(q, (0, -.29, 7.1), (.6, .62, .4)), .1); d = smin(d, near([cone(q, (0, -.68, 6.98), (0, -.82, 6.56), .22, .17), ellipsoid(q, (0, -.88, 6.54), (.2, .16, .16))], .08), .12)
    d = smax(d, -smax(ellipsoid(q, (0, .3, 6.9), (.42, .66, .3)), q[:, 2] - 7.0, .04), .05) # oca por baixo
    d = smax(d, np.where(q[:, 1] < .12, q[:, 2] - 7.09 - grin(q), -9.), .02) # os dentes nascem daqui
    return smin(d, baixo(q), .012)
def boca(P, row, sign): # 1 = traço preto: por dentro da boca e na raiz entre os dentes
    q = fold(P); t = row(q); g = grin(q); front = (q[:, 1] < .02) & (q[:, 0] < .6) & (np.hypot(q[:, 0] / .6, (q[:, 1] + .29) / .66) > .3); u = (q[:, 2] - g - 7.36) * sign
    inside = np.sqrt((q[:, 0] / .53) ** 2 + ((q[:, 1] + .29) / .555) ** 2) < 1
    return np.where((t > .008) & front & (u > -.4) & np.where(inside, u < .3, u < .235), 1., 0.)
# ---------------------------------------------------------------- braços: o esquerdo (x > 0) de osso, o direito (x < 0) já com músculo
SE, EE, WE = V(3.05, 1.55, 6.65), V(5.35, .9, 4.15), V(5.2, -2.5, 2.7)
SD, ED, WD = V(-3.0, 1.55, 6.6), V(-5.75, .35, 3.55), V(-2.35, -3.0, 2.0)
def fingers(w, way, out, k, spread, bend, long=1.):
    way, out = unit(way), unit(V(*out) - unit(way) * (unit(way) @ V(*out))); across = np.cross(way, out); L = []
    for i, l in enumerate((1.0, 1.12, 1.05, .86)):
        s = i - 1.5; u = unit(way + across * s * spread); a = w + (way * .95 + across * s * .36) * k; P = [w + across * s * .15 * k, a]
        for j, h in enumerate((.72, .5, .42)): u = unit(u * math.cos(bend) - out * math.sin(bend)); P.append(P[-1] + u * h * l * k * long)
        L.append(P)
    u = unit(way * .6 - across * 1.0 - out * .3); P = [w - across * .15 * k, w + u * .55 * k]
    for h in (.55, .5): u = unit(u + way * .55); P.append(P[-1] + u * h * k * long)
    return L + [P]
FE = fingers(WE + V(0, -.15, -.05), (-.12, -.85, -.42), (.25, -.3, .9), 1.05, .2, .42)
FD = fingers(WD + V(.1, -.05, 0), (.93, -.3, -.12), (-.25, -.95, .1), 1.15, .15, .17)
def upE(p): return bone(p, SE, EE, .3)
def digits(p, F, lo, hi, r, tip, k, knob=0): # um trecho dos quatro dedos, do nó `lo` ao `hi`; o polegar fica na palma
    d = np.full(len(p), 9.)
    for P in F[:4]:
        for j in range(lo, hi): d = smin(d, cone(p, P[j], P[j + 1], r, tip if j == 3 else r * .85), k)
        if knob:
            for j in range(lo, hi): d = smin(d, ellipsoid(p, P[j], (knob,) * 3), .03)
    return d
def thumb(p, F, r, tip, k):
    P = F[4]; return near([cone(p, a, b, r, tip if i == len(P) - 2 else r * .85) for i, (a, b) in enumerate(zip(P, P[1:]))], k)
def curl(F): # onde os dedos dobram (dois lugares) e em volta de que eixo eles fecham
    a, b = np.mean([P[1] for P in F[:4]], 0), np.mean([P[2] for P in F[:4]], 0); way, bend = unit(np.mean([P[2] - P[1] for P in F[:4]], 0)), np.mean([P[4] - P[2] for P in F[:4]], 0); return a, b, unit(np.cross(way, bend))
def handE(p): return smin(smin(ellipsoid(p, WE + V(0, -.2, -.08), (.34, .34, .27)), digits(p, FE, 0, 1, .12, .1, .03), .06), thumb(p, FE, .12, .035, .03), .04)
def fingE(p): return digits(p, FE, 1, 2, .12, .1, .03, .15)
def tipE(p): return digits(p, FE, 2, 4, .11, .035, .03, .14)
def lowE(p):
    s = V(.02, .1, .2); d = smin(bone(p, EE + s, WE + s * 1.1, .19), bone(p, EE - s, WE - s, .16), .04); return smin(d, ellipsoid(p, WE, (.27,) * 3), .1)
def fibra(p, a, b, n, deep): # feixes de músculo ao longo do braço
    u = unit(b - a); x = unit(np.cross(u, V(.2, 1, .1))); y = np.cross(u, x); q = p - a; an = np.arctan2(q @ y, q @ x); t = q @ u; return deep * np.sin(an * n + 1.1 * np.sin(t * 1.3) + .5 * t)
def chama(p, roots, k=.07): return near([tube(p, [V(*a), V(*a) + V(*w) * .5 + V(*b), V(*a) + V(*w)], [r, r * .62, .012]) for a, w, b, r in roots], k) # farrapos de carne em labareda
FO = [((-2.75, 1.7, 7.0), (-.35, .5, 1.35), (.2, 0, 0), .26), ((-3.3, 1.45, 7.0), (-.75, .2, 1.05), (.1, 0, -.1), .24), ((-2.45, 1.1, 6.95), (.35, .1, 1.05), (-.2, 0, 0), .2), ((-3.0, 2.1, 6.8), (-.4, 1.1, .8), (0, 0, .1), .22), ((-3.9, 1.6, 6.1), (-.95, .5, .7), (0, 0, -.2), .2), ((-4.3, 1.4, 5.5), (-.8, .7, .55), (0, 0, -.2), .16)]
FC = [((-5.7, .7, 3.9), (-.55, .75, 1.5), (-.2, .1, 0), .24), ((-6.05, .4, 3.5), (-.85, .4, .8), (0, 0, -.1), .2), ((-5.4, .8, 3.3), (-.3, 1.05, .35), (0, 0, -.1), .2), ((-4.6, -.7, 3.65), (-.25, .2, .95), (.1, 0, 0), .15), ((-3.8, -1.5, 3.2), (-.4, .1, .7), (.1, 0, 0), .12)]
def upD(p):
    m = lambda t: SD + (ED - SD) * t; d = near([cone(p, SD, ED, .78, .56), ellipsoid(p, m(.12) + V(-.15, 0, .15), (.98, .95, .98)), ellipsoid(p, m(.5) + V(.1, -.25, -.05), (.7, .7, .9), (0, 45, 0)), ellipsoid(p, m(.5) + V(-.1, .3, .05), (.62, .62, .95), (0, 45, 0))], .3)
    return smin(d + fibra(p, SD, ED, 7, .035), chama(p, FO), .16)
def lowD(p):
    m = lambda t: ED + (WD - ED) * t; d = near([cone(p, ED, m(.35), .6, .78), cone(p, m(.35), WD, .74, .4)], .22) + fibra(p, ED, WD, 7, .04); d = smin(d, chama(p, FC), .16); return smin(d, ellipsoid(p, WD, (.42,) * 3), .1)
def handD(p): return smin(smin(ellipsoid(p, WD + V(.5, -.2, -.05), (.72, .3, .52), (0, 8, -18)), ellipsoid(p, WD, (.4,) * 3), .2), smin(digits(p, FD, 0, 1, .2, .18, .07), thumb(p, FD, .2, .07, .07), .1), .12)
def fingD(p): return digits(p, FD, 1, 2, .195, .17, .07, .2)
def tipD(p): return digits(p, FD, 2, 4, .17, .06, .07, .18)

# ---------------------------------------------------------------- tinta: energia lilás com traço escuro nas dobras
TINT = V(26, 6, 58), V(74, 26, 140), V(118, 54, 196), V(150, 84, 224), V(186, 126, 242) # no jogo ele é aceso: cor clara aqui viraria branco
def paint(m, f, dark=None, tooth=None):
    P, N = np.array(m.P), np.array(m.N); a = np.clip(f(P + N * .1) / .1, 0, 1); b = np.clip(f(P + N * .45) / .45, 0, 1); k = .26 + .2 * N[:, 2] - .09 * N[:, 1] + .16 * b + .22 * a; k = k - .55 * (1 - a) ** 1.4 - .12 * (1 - b)
    fog = np.array([noise(p, 2.1) for p in P]); k += .07 * fog; k = np.clip(k, 0, 1)
    if dark is not None: k = k * (1 - .97 * np.clip(dark(P), 0, 1))
    C = np.stack([np.interp(k, (0, .28, .5, .72, .92), [c[j] for c in TINT]) for j in range(3)], 1) * (np.clip(k / .08, .25, 1))[:, None]
    if tooth is not None: w = np.clip(1.5 - np.abs(tooth(fold(P))) / .009, 0, 1)[:, None]; C = C * (1 - w) + V(176, 158, 194) * (.45 + .55 * a)[:, None] * w # dente claro (a peça é acesa no jogo: mais que isto estoura)
    return C
def furo(P): # fundo das órbitas, do nariz e da boca
    q = fold(P); return np.maximum(np.clip(-casca(q) / .05 - .3, 0, 1) * (np.minimum(sock(q), nariz(q)) < .04), boca(P, cima, 1))
PARTS = [("Tronco", tronco, (-3.4, .1, .1), (3.4, 4.4, 8.2), .085, 17500, (0, 2.8, .7), None, None), ("Cabeca", cranio, (-2.1, -1.3, 7.2), (2.1, 1.9, 11.4), .042, 13000, (0, 1.2, 7.7), "Tronco", furo), ("Queixo", queixo, (-1.2, -1.3, 6.2), (1.2, .7, 8.4), .036, 7500, (0, .25, 8.1), "Cabeca", lambda P: boca(P, baixo, -1)),
    ("BracoD", upD, (-7, -.8, 2.8), (-1.6, 3.6, 8.7), .1, 5000, SD, "Tronco", None), ("AnteD", lowD, (-7.4, -5, .6), (2.2, 2.2, 5.8), .09, 5200, ED, "BracoD", None), ("BracoE", upE, (2.3, 0, 3.4), (6.1, 2.3, 7.4), .07, 2200, SE, "Tronco", None), ("AnteE", lowE, (4, -5.6, .1), (6.8, 1.6, 5), .065, 3600, EE, "BracoE", None),
    ("MaoD", handD, (-3.4, -5, .6), (2.2, -1.4, 3.8), .062, 2600, WD, "AnteD", None), ("DedosD", fingD, (-3.4, -5, .6), (2.2, -1.4, 3.8), .055, 1500, curl(FD)[0], "MaoD", None), ("PontasD", tipD, (-3.4, -5, .6), (2.4, -1.4, 3.8), .055, 2200, curl(FD)[1], "DedosD", None),
    ("MaoE", handE, (4, -5.8, .1), (7, -1.6, 3.6), .045, 2200, WE, "AnteE", None), ("DedosE", fingE, (4, -5.8, 0), (7, -1.6, 3.6), .045, 1500, curl(FE)[0], "MaoE", None), ("PontasE", tipE, (4, -5.8, 0), (7, -1.6, 3.6), .045, 2200, curl(FE)[1], "DedosE", None)]
def olhos():
    m = Mesh()
    for s in (1, -1): e = pill((0, 0, 0), (.4, .3, .24), "base", 2, (16, 10)); R = rot(0, -20 * s, 0); e.P = [R @ q + V(EYE[0] * s, -.62, EYE[2]) for q in e.P]; e.N = [R @ q for q in e.N]; m.merge(e)
    return m
def make(i):
    name, f, lo, hi, st, n, joint, up, dark = PARTS[i]; reset(); m = sculpt(f, lo, hi, st, n); return m.P, m.N, m.T, m.G, paint(m, f, dark, {"Cabeca": cima, "Queixo": baixo}.get(name))
def main():
    order = [0, 1, 4, 6, 3, 2, 5, 7, 8, 9, 10, 11, 12]; got = Pool(4).map(make, order, 1); out, W = [], {"base": (255, 255, 255)}
    def piece(name, m, C, joint, up): m.P = [np.array(p) - V(*joint) for p in m.P]; T = {key(p): c / 255 for p, c in zip(m.P, C)}; out.append((name, m, W, lambda p, n, g: T[key(p)], V(*joint), up))
    for i, (P, N, T, G, C) in zip(order, got): m = Mesh(); m.P, m.N, m.T, m.G = P, N, T, G; piece(PARTS[i][0], m, C, PARTS[i][6], PARTS[i][7])
    e = olhos(); piece("Glow", e, np.repeat(V(255, 206, 22)[None], len(e.P), 0), PARTS[1][6], "Cabeca"); export("Imperfeito", out, sys.argv[1], "Modelo original do jogo")
    for s, F in (("D", FD), ("E", FE)): x = curl(F)[2]; print("eixo dos dedos (Roblox)", s, "V(%.3f, %.3f, %.3f)" % (-x[0], x[2], x[1]))
    if len(sys.argv) > 2:
        reset(); man = Mesh()
        for a, b in (((-1, -.5, 2), (1, .5, 4)), ((-2, -.5, 2), (-1, .5, 4)), ((1, -.5, 2), (2, .5, 4)), ((-1, -.5, 0), (0, .5, 2)), ((0, -.5, 0), (1, .5, 2)), ((-.6, -.6, 4), (.6, .6, 5.1))): man.merge(pill((V(*a) + V(*b)) / 2, V(*b) - V(*a), "base", 5, (12, 8)))
        items = []
        for name, m, c, sh, j, _ in out: M = np.eye(4); M[:3, 3] = j; items.append((m, c, sh, M))
        items.append((man, {"base": (70, 74, 96)}, None, np.eye(4))); D = 27
        for n, (cam, look) in enumerate((((0, -D, 6), (0, 0, 5.4)), ((0, D, 6.5), (0, 0, 5.4)), ((D, 1, 6), (0, 0, 5.4)), ((-D * .62, -D * .72, 7.5), (0, 0, 5.2)))): photo(items, sys.argv[2].replace(".png", "%d.png" % n), cam, look, 50, (1100, 900), (7,))
if __name__ == "__main__": main()
