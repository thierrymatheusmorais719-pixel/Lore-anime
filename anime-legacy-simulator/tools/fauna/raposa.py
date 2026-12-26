"""Boss Enko, a Raposa das Nove Chamas, desenho próprio do jogo em 2.5D (dois tons lisos e contorno preto):
pelo laranja, juba creme no peito, mancha escura em volta dos olhos, coroa de chama na testa, olhos brancos de íris vermelha com fenda
rentes ao rosto e nove caudas em forma de chama que clareiam até a ponta creme, cada uma com nove gomos.

Uso: python raposa.py pasta_saida [foto.png]      Frente em -Y, patas em Z = 0. Medidas: 60,7 de altura com as caudas.
"""
import re
import sys
from sculpt import *
from bichos import link, mirror, cut, thin, grad

FUR, DEEP, DARK, INNER = (244, 134, 50), (176, 78, 30), (34, 22, 26), (70, 38, 40)
C = {"base": FUR, "deep": DEEP, "low": (208, 92, 34), "dark": DARK, "inner": INNER, "line": (18, 12, 14), "claw": (62, 34, 38), "tooth": (246, 238, 222), "nose": (34, 22, 28), "mouth": (92, 26, 34), "tongue": (168, 66, 74), "mane": (250, 224, 190), "fold": (222, 178, 142), "gold": (255, 226, 132), "sock": (58, 36, 36), "white": (240, 234, 226), "iris": (206, 14, 30), "warm": (244, 58, 58), "rim": (92, 4, 16), "pupil": (24, 12, 20), "spark": (255, 250, 232)}

LINE_W = .19

def tufts(d, p, list_, k=.5): # mechas: cones finos que saem da pele
    for base, tip, w in list_:
        b, t = np.array(base, float), np.array(tip, float); lo, hi = np.minimum(b, t) - w - 1.2, np.maximum(b, t) + w + 1.2
        near = ((p > lo) & (p < hi)).all(1)
        if near.any(): d[near] = smin(d[near], cone(p[near], b, t, w, .05), k)
    return d
def both(list_): return list_ + [((-b[0], b[1], b[2]), (-t[0], t[1], t[2]), w) for b, t, w in list_ if abs(b[0]) > .01 or abs(t[0]) > .01]
def step(x, a, b): k = min(1, max(0, (x - a) / (b - a))); return k * k * (3 - 2 * k)

FLAT = lambda n, up=V(0, .82, -.3): (lambda v: v / np.linalg.norm(v))(.42 * np.array(n, float) + up) # normal quase toda para cima: a luz do jogo bate por igual, como num desenho (eixos do Roblox)
def shade(p, n, g): return .9 + .15 * max(0, n[2]) if g in ("tooth", "claw", "nose", "tongue") else 1.
def toon(m, f, limbs=False, top=99): # a sombra da folha, recortada na malha com a borda limpa: por baixo, no peito e alto das patas da frente, por dentro das coxas
    def field(P):
        e = .12; I = np.eye(3) * e; N = np.column_stack([f(P + I[k]) - f(P - I[k]) for k in range(3)]); N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9); w = .07 * np.sin(P[:, 1] * .8 + 1) + .05 * np.sin(P[:, 0] * 1.7 + P[:, 2] * .9); d = N[:, 2] + .36 + w
        d = np.maximum(d, P[:, 2] - top)
        if limbs:
            d = np.minimum(d, np.maximum(np.maximum(N[:, 1] + .4 + w, P[:, 1] + 5), np.maximum(np.abs(P[:, 0]) - 3 - (21 - P[:, 2]) * .55 + 3 * w, 11.6 + 2 * w - P[:, 2]) * .4))
            d = np.minimum(d, np.maximum(.55 + w - -N[:, 0] * np.sign(P[:, 0]), np.maximum(P[:, 2] - 18, 11.4 + 2 * w - P[:, 2]) * .4))
        return d
    m.fine = .75; cut(m, field, "low", ("base",)); return m
def hull(f, lo, hi, cut_, n): # contorno preto: a mesma forma um fio maior e virada do avesso; só aparece na beirada
    m = sculpt(lambda p: f(p) - LINE_W, np.array(lo, float) - .8, np.array(hi, float) + .8, cut_, n); m.T = [(a, c, b) for a, b, c in m.T]; m.N = [-q for q in m.N]; m.G = ["line"] * len(m.T); return m

# ---------------------------------------------------------------- tronco
NECK, NO = V(0, -14.9, 25.7), V(0, -7.4, 23); NA = (NECK - NO) / np.linalg.norm(NECK - NO); NN = V(0, NA[1], -1) - NA * (V(0, NA[1], -1) @ NA); NN /= np.linalg.norm(NN) # eixo do pescoço e o lado de baixo dele
def trunk(p):
    d = ellipsoid(p, (0, -5.2, 20.4), (5.7, 6.6, 7.2), (14, 0, 0)); d = smin(d, ellipsoid(p, (0, 3.8, 21.6), (4.6, 11, 4.6)), 4); d = smin(d, ellipsoid(p, (0, 13.4, 20.6), (5.3, 6.4, 5.8)), 3.6)
    d = smin(d, cone(p, (0, -7.4, 23), NECK, 4.5, 3), 2.6)
    for s in (-1, 1): d = smin(d, ellipsoid(p, (s * 4.5, -6.2, 19.2), (3.1, 4.5, 5.8), (12, 0, 0)), 1.6); d = smin(d, ellipsoid(p, (s * 4.2, 14.5, 19.4), (3, 4.8, 5), (-10, 0, 0)), 1.8)
    d = smin(d, cone(p, (0, 16.1, 22.6), (0, 20, 23.4), 3, 1.9), 1.8) # de onde saem as caudas
    return d
def out(c, n, f=None): # anda de c para fora até sair da pele
    q = np.array(c, float); f = f or trunk
    for _ in range(40): q = q + n * max(0, -f(q[None])[0]) * .8
    return q
# crina na nuca e juba na frente do pescoço: mechas grandes que nascem na pele e apontam para baixo
NAPE = [((x, -12.6 + i * 1.9, 28 - i * .3), (x * 1.3, -9.6 + i * 1.9, 29.9 - i * .36 - .14 * abs(i - 1.5) ** 1.5), 1) for i in range(5) for x in ((0,) if i % 2 == 0 else (-.95, .95))]
RUFF = []
for r_, s in enumerate((.92, .62, .32, .02, -.26)):
    for f_ in ((-66, -33, 0, 33, 66) if r_ % 2 == 0 else (-82, -49, -16, 16, 49, 82)):
        n = NN * math.cos(math.radians(f_)) + V(1, 0, 0) * math.sin(math.radians(f_)); b_ = out(NO + (NECK - NO) * s, n); RUFF.append((b_ - n * .5, out(b_ - NA * 2.9, n) + n * 1.15, 1.2))
def body(p): return tufts(trunk(p), p, NAPE + RUFF, .35)

# ---------------------------------------------------------------- cabeça
HJ = V(0, -13.8, 23.6)
LIP = lambda y: 20.7 + np.clip(y + 25.4, 0, 9) * .2 # a boca sobe para o canto
E0, E1 = V(3.2, -17, 26.7), V(9.2, -8.2, 37.2) # raiz e ponta da orelha
EA = (E1 - E0) / np.linalg.norm(E1 - E0); EL = float(np.linalg.norm(E1 - E0)); EN = V(.62, -.78, .1); EN = EN - EA * (EN @ EA); EN /= np.linalg.norm(EN); EW = np.cross(EA, EN)
def ear(p): # folha funda: larga no meio, aberta para a frente e para fora
    q = p - E0; t = q @ EA / EL; b, n = q @ EW, q @ EN; k = np.clip(t, 0, 1); w = 3.3 * np.clip(np.sin(np.pi * np.clip(.2 + .8 * k, 0, 1)), 0, 1) ** 1.05 + .02
    n = n + .16 * b * b / np.maximum(w, .4) * 1.0; r = lambda b, n, w, h: (np.sqrt((b / w) ** 2 + (n / h) ** 2) - 1) * np.minimum(w, h)
    out = r(b, n, w, np.maximum(w * .42, .05)); out = np.maximum(out, np.maximum(-t - .06, t - 1) * EL)
    return out, r(b, n - w * .36, w * .8, np.maximum(w * .5, .03)), t, b / w, n / w
CHEEK = both([((4.6, -16.8 + i * .25, 26.2 - i * 1.25), (5.9 - .25 * abs(i - 2), -14.2 + i * .1, 26 - i * 1.45), .66) for i in range(5)] + [((4.1, -15.6, 20.4), (5, -13.4, 19.4), .55)])
CROWN = [((x, -17.4, 29), (x * 1.15, -15.6, 30.2 - abs(x) * .1), .5) for x in (-1.7, -.85, 0, .85, 1.7)]
def head_form(p):
    d = ellipsoid(p, (0, -15.4, 25.4), (3.7, 5.4, 3.3), (24, 0, 0)); d = smin(d, ellipsoid(p, (0, -15.4, 23), (4.7, 3.9, 3)), 1.6)
    d = smin(d, cone(p, (0, -17.2, 26.6), (0, -25.2, 22.5), 1.7, .8), 1.4) # a linha reta da testa ao nariz
    d = smin(d, cone(p, (0, -18.6, 23.7), (0, -25.4, 21.7), 2.4, 1), 1.5); d = smin(d, ellipsoid(p, (0, -21.6, 23.9), (1, 3.6, .9), (24, 0, 0)), .8) # focinho e a ponte dele
    for s in (-1, 1):
        d = smin(d, cone(p, (s * .8, -21.3, 25), (s * 3.9, -17.2, 27.9), .5, .62), .8) # sobrancelha brava, desce para o focinho
        d = smin(d, ellipsoid(p, (s * 1.14, -22.6, 21.9), (1.02, 3.4, 1.1), (12, 0, 0)), .7) # beiço de cima
    return d
GAP = lambda y: np.interp(y, [-26, -23.8], [.1, 1]) # quase fechada na frente
def slot(p): # a fenda da boca, aberta só para mostrar os dentes
    return np.maximum(p[:, 2] - LIP(p[:, 1]) - .3 * GAP(p[:, 1]), p[:, 1] + 17.7)
EYE = V(2.4, -19.9, 25.25); ED = grad(head_form, EYE); ED = ED + V(0, -1.15, .1); ED /= np.linalg.norm(ED) # para onde o olho olha: reto para fora da pele, um pouco à frente
EAX = V(.72, .42, .5); EAX = EAX - ED * (EAX @ ED); EAX /= np.linalg.norm(EAX); EUP = np.cross(EAX, ED); EUP = EUP if EUP[2] > 0 else -EUP # ao longo do olho (sobe para fora) e para cima
EL_, EH = 1.5, .9; FR = V(0, -.8, .6)
def almond(P, k=1.): # amêndoa brava: reta em cima, cheia embaixo (< 0 = dentro)
    q = P * np.column_stack([np.where(P[:, 0] < 0, -1, 1), np.ones(len(P)), np.ones(len(P))]) - EYE; x, y = q @ EAX / k, q @ EUP / k; c = np.clip(1 - (x / EL_) ** 2, 0, 1) ** .8
    return np.where(np.abs(x) > EL_, np.hypot(np.abs(x) - EL_, y), np.where(y > 0, y - EH * .5 * c, -y - EH * c)) * k
def eye(k=1., lift=.07, group="white", f=None): # placa que copia a curva do rosto
    m = Mesh(); n, rows = 40, 9; P = [EYE]; f = f or skull
    for i in range(1, rows + 1):
        for a in np.linspace(0, 2 * math.pi, n, endpoint=False):
            x = math.cos(a); c = max(0, 1 - x * x) ** .8 * math.copysign(1, math.sin(a)); P.append(EYE + (EAX * x * EL_ + EUP * c * EH * (.5 if c > 0 else 1)) * i / rows * k)
    P = np.array(P) + ED * 1.6
    for _ in range(40): P = P - ED * np.maximum(f(P) - lift, 0)[:, None] * .8
    N = np.repeat(ED[None], len(P), 0); T = [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)]
    for i in range(rows - 1):
        for j in range(n): a, b, c, d = 1 + i * n + j, 1 + i * n + (j + 1) % n, 1 + (i + 1) * n + (j + 1) % n, 1 + (i + 1) * n + j; T += [(a, d, c), (a, c, b)]
    T = [q if np.cross(P[q[1]] - P[q[0]], P[q[2]] - P[q[0]]) @ ED > 0 else (q[0], q[2], q[1]) for q in T]; m.add(P, N, T, group); return m
def pelo(P): # pontas de pelo em volta do olho, penteadas para trás
    q = P * np.column_stack([np.where(P[:, 0] < 0, -1, 1), np.ones(len(P)), np.ones(len(P))]) - EYE; a = np.arctan2(q @ EUP * 1.5, q @ EAX) / (2 * math.pi); u = np.mod(np.abs(a) * 26 + .3 * np.sin(a * 31), 1); return .5 * np.minimum(u, (1 - u) * 3) * (.7 + .3 * np.sin(a * 44))
def mascara(P): # comprida e afinada nas pontas, com a beirada em pelo
    q = P * np.column_stack([np.where(P[:, 0] < 0, -1, 1), np.ones(len(P)), np.ones(len(P))]) - EYE; x, y = q @ EAX, q @ EUP; t = np.where(x < 0, x / -3.5, x / 3.9); c = np.clip(1 - t ** 2, 0, 1) ** .8
    mid = .1 * np.clip(x, 0, 9) ** 1.3 - .06 * np.clip(-x, 0, 9) ** 1.4; h = np.where(y > mid, 1.32, 1.72) * c; return np.maximum(np.maximum(np.abs(y - mid) - h - pelo(P) * .8 * c, (np.abs(t) - 1) * 3), -2.6 - q @ ED)
def pair(m): q = mirror(m); m.merge(q); return m
def flame(P, at, along, size, turn=0., face=(1, 0, 0)): # marca de chama: gota com a ponta virada (< 0 = dentro)
    q = P - np.array(at, float); u = np.array(along, float); u /= np.linalg.norm(u); w = np.cross(u, np.array(face, float)); w /= np.linalg.norm(w); t = q @ u / size; s = q @ w / size - turn * np.clip(t, 0, 2) ** 2
    return (np.abs(s) - .34 * np.sqrt(np.clip(t + .32, 0, 9)) * np.clip(1 - t, 0, 1) * 1.3) * size
def skull(p):
    d = head_form(p)
    for s in (-1, 1): o, i, t, _, _ = ear(p * V(s, 1, 1)); d = smin(d, smax(o, -np.where((t > .1) & (t < 1.1), i, 9), .34), .7)
    d = tufts(d, p, CHEEK + CROWN, .4)
    return smax(d, -slot(p), .18)
def row(m, spots): # dentes: (y, comprimento, largura, para baixo?)
    for y, long, w, down in spots:
        for s in (-1, 1):
            x = float(np.interp(y, [-25.6, -24.6, -22, -19, -17.6], [.5, 1.04, 1.56, 2.14, 2.5])) * (1 if down else .9); z = LIP(y) + (.42 if down else -.62); r, t = V(s * x, y, z), V(s * (x + .05), y, z + (-long if down else long))
            tip = .04; q = sculpt(lambda p: cone(p, r, t, w, tip), np.minimum(r, t) - w - .3, np.maximum(r, t) + w + .3, w * .42, 40); q.G = ["tooth"] * len(q.G); m.merge(q)
def build_head():
    m = sculpt(skull, (-13.5, -28, 17), (13.5, -1, 43), .24, 7200); m.fine = .45
    def inside(P):
        s = np.where(P[:, 0] > 0, 1, -1); o, i, t, b, n = ear(P * np.column_stack([s, np.ones(len(P)), np.ones(len(P))])); return np.maximum(np.maximum(np.abs(b) - .76 * np.sqrt(np.clip((t - .1) / .22, 1e-4, 1)), -.2 - n), np.maximum(o - .5, np.abs(t - .53) - .43))
    cut(m, inside, "inner", ("base",))
    A = lambda P: np.column_stack([np.abs(P[:, 0]), P[:, 1], P[:, 2]])
    cut(m, mascara, "dark", ("base",)) # mancha preta grande em volta do olho, do focinho até perto da orelha
    cut(m, lambda P: np.minimum(flame(P, (0, -18.6, 26.7), (0, .6, 1), 2.9, 0, FR), np.minimum(flame(A(P), (1.15, -18, 27.2), (.3, .6, 1), 2.1, -.12, FR), flame(A(P), (2.1, -17.6, 27.5), (.6, .5, 1), 1.5, -.16, FR))), "gold", ("base",)) # coroa de chama na testa
    cut(m, lambda P: np.maximum(np.abs(P[:, 2] - LIP(P[:, 1]) - .34) - .32 * np.clip((-16.9 - P[:, 1]) / 1.4, 0, 1), np.maximum(P[:, 1] + 16.9, -25.6 - P[:, 1])), "dark", ("base",)) # lábio
    for i in range(3): thin(m, lambda P, i=i: P[:, 2] - 24.4 + i * .85 - (P[:, 1] + 18) * .16 * (1 - i), .07, lambda P, i=i: np.maximum(np.maximum(-18.6 + i * .2 - P[:, 1], P[:, 1] + 15.4), 3 - np.abs(P[:, 0])), "deep", "base") # riscos da bochecha
    for lane, zone in ((lambda P: P[:, 2] - 26.05 - .5 * (np.abs(P[:, 0]) - .9) ** 2, lambda P: np.maximum(np.abs(np.abs(P[:, 0]) - 1.1) - .55, P[:, 1] + 18.5)),): thin(m, lane, .06, zone, "dark", "base") # vinco bravo entre os olhos
    nose = sculpt(lambda p: smin(ellipsoid(p, (0, -26.2, 22.5), (.66, .55, .5)), ellipsoid(p, (0, -26, 22), (.3, .4, .42)), .3), (-2, -28, 20.5), (2, -24.5, 24), .13, 300); nose.G = ["nose"] * len(nose.G); m.merge(nose)
    roof = sculpt(lambda p: np.maximum(head_form(p) + .55, np.abs(p[:, 2] - LIP(p[:, 1]) - .5) - .3), (-4, -27, 19), (4, -15, 24), .22, 420); roof.G = ["mouth"] * len(roof.G); m.merge(roof)
    row(m, [(-24.5, 1.15, .36, 1), (-25.4, .4, .2, 1)] + [(-23.4 + i * .95, .62 - .04 * i, .36, 1) for i in range(6)])
    e = eye(); e.fine = .07; loc = lambda P: ((P - EYE) @ EAX, (P - EYE) @ EUP)
    VU = V(0, 0, 1) - ED * ED[2]; VU /= np.linalg.norm(VU); VA = np.cross(VU, ED); O = EYE - EUP * .06; far = lambda P: np.hypot((P - O) @ VA, (P - O) @ VU) # íris redonda, bem no meio do olho: não tem como ficar vesgo
    cut(e, lambda P: far(P) - .66, "rim", ("white",)); cut(e, lambda P: far(P) - .57, "iris", ("rim",)); cut(e, lambda P: np.maximum(far(P) - .5, (P - O) @ VU + .1), "warm", ("iris",))
    cut(e, lambda P: np.abs((P - O) @ VA) - .13 * np.clip(1 - ((P - O) @ VU / .46) ** 2, -1, 1), "pupil", ("iris", "warm")) # fenda em pé
    cut(e, lambda P: np.hypot((P - O) @ VA + .27, (P - O) @ VU - .24) - .11, "spark", ("iris", "warm")); glow = pair(e)
    lid = eye(1.06, .12, "base"); lid.fine = .1; cut(lid, lambda P: np.abs(loc(P)[1] + .3 - .16 * loc(P)[0] ** 2) - .09, "dark", ("base",)) # olho fechado de desenho: a placa cobre o olho por um instante
    return m, glow, pair(lid)
JJ = V(0, -17.2, 21.6)
def jaw(p):
    d = cone(p, (0, -16.6, 20.4), (0, -24.4, 19.7), 2.5, .95); d = smin(d, ellipsoid(p, (0, -17.6, 20.6), (3, 3, 1.7)), 1)
    d = smax(d, p[:, 2] - LIP(p[:, 1]) + .55 * GAP(p[:, 1]), .2); return d
def build_jaw():
    m = sculpt(jaw, (-4.5, -27, 15.5), (4.5, -12.5, 24), .22, 1900); m.fine = .3; cut(m, lambda P: LIP(P[:, 1]) - .78 - P[:, 2], "mouth", ("base",)); cut(m, lambda P: np.maximum(np.abs(P[:, 2] - LIP(P[:, 1]) + .8) - .24, P[:, 1] + 17.3), "dark", ("base", "mouth"))
    row(m, [(-23.95, .95, .32, 0), (-24.9, .36, .18, 0)] + [(-22.9 + i * .95, .5, .32, 0) for i in range(6)])
    t = sculpt(lambda p: ellipsoid(p, (0, -20, 20.7), (.95, 3.6, .34), (-11, 0, 0)), (-2, -25, 19), (2, -15, 23), .2, 220); t.G = ["tongue"] * len(t.G); m.merge(t); return m

# ---------------------------------------------------------------- patas (lado direito; o esquerdo é espelhado)
SF, EF, WF = V(5, -5.6, 19.8), V(5.4, -2.9, 12.3), V(5.5, -4.5, 3.6) # ombro, cotovelo, pulso
SB, EB, HB = V(4.8, 14.4, 19.8), V(5.3, 14.8, 12.8), V(5.4, 22.8, 9.2) # quadril, joelho, calcanhar
def paw(p, c): # peito do pé chato e quatro dedos compridos e separados
    d = ellipsoid(p, (c[0], c[1] - 1, 1.25), (2, 2.5, 1.2))
    for i in (-1.5, -.5, .5, 1.5):
        a = V(c[0] + i * 1.02, c[1] - 1.8, 1.25); b = V(c[0] + i * 1.3, c[1] - 4.5 + .3 * abs(i), .72); d = smin(d, cone(p, a, b, .74, .62), .28)
    return d
def claws(m, c):
    for i in (-1.5, -.5, .5, 1.5):
        a = V(c[0] + i * 1.32, c[1] - 4.8 + .3 * abs(i), .82); b = a + V(i * .1, -1.15, -.55); q = sculpt(lambda p: cone(p, a, b, .33, .05), np.minimum(a, b) - .6, np.maximum(a, b) + .6, .14, 80); q.G = ["claw"] * len(q.G); m.merge(q)
def merge(p, c, r, limb, k): # o alto da perna repete a pele do corpo (um fio por baixo) e escorre para a perna: parada, não se vê emenda
    return smin(smax(body(p) + .04, ellipsoid(p, c, r), 1.6), limb, k)
def fu(p): d = merge(p, (4.6, -6, 18.2), (4.4, 4.6, 5.6), cone(p, (4.7, -5.2, 16.5), EF, 2.4, 2.1), 2.4); return tufts(d, p, [((5.5, -1.4 - i * .1, 13.2 - i * .8), (5.6, -.2, 12 - i * .9), .55) for i in range(2)])
def fl(p): d = smin(cone(p, EF, WF, 2.28, 1.45), cone(p, WF, (5.5, -5.6, 1.4), 1.42, 1.6), .7); return tufts(smin(d, paw(p, WF), .6), p, [((5.5, -1.3 - i * .1, 12 - i * .8), (5.6, -.2 - i * .1, 10.6 - i * .9), .5) for i in range(3)])
def bu(p): return merge(p, (4.4, 14.2, 17.4), (4.4, 5.4, 5.8), smin(cone(p, (4.5, 16.2, 15.6), EB + V(0, 1.2, .1), 2.6, 2.4), cone(p, (4.4, 12.6, 15.4), EB, 2.1, 2.2), 1.2), 2.4)
def bl(p):
    d = smin(cone(p, EB, HB, 2.3, 1.45), cone(p, HB, (5.5, 21.9, 1.5), 1.4, 1.45), 1); d = smin(d, ellipsoid(p, HB + V(0, .5, .1), (.95, .9, 1.1)), .5); return smin(d, paw(p, FB), .6)
FB = V(5.5, 21.2, 0)
def leg(f, lo, hi, n, foot=None):
    m = sculpt(f, lo, hi, .3, n)
    if foot is not None: claws(m, foot)
    return m

# ---------------------------------------------------------------- cauda: uma chama inteira ao longo de +Y, fatiada em nove gomos
SEG, TAILS, LAP = 4.9, 9, .9
TL = SEG * TAILS
def radius(u): return smooth(u, [0, .08, .2, .38, .55, .68, .84, .94, 1], [1, 1.1, 1.65, 2.95, 3.9, 4, 2.9, 1.3, .02])
def around(u, a): # quase lisa, como na folha
    return 1 + (.012 * np.cos(3 * a + 3.2 * u + .6)) * np.sin(np.pi * np.clip(u * 1.06, 0, 1)) ** .6
CURL = [0, 8, 11, 12, 10, 5, -4, -12, -14] # o mesmo S de FoxPose
CUM = np.cumsum(CURL) # para onde cada gomo aponta, em graus
O = np.vstack([[0, 0], np.cumsum(np.column_stack([np.cos(np.radians(CUM)), np.sin(np.radians(CUM))]) * SEG, 0)]) # onde fica cada junta (y, z)
UU = np.linspace(0, 1, 901); AA = np.radians(smooth(UU, np.concatenate([[0], (np.arange(TAILS) + .5) / TAILS, [1]]), np.concatenate([[CUM[0]], CUM, [CUM[-1] - 4]])))
LINE = np.vstack([[0, 0], np.cumsum(np.column_stack([np.cos(AA), np.sin(AA)])[:-1] * TL / 900, 0)]); LINE = LINE + np.array([smooth(UU, np.arange(TAILS + 1) / TAILS, (O - np.column_stack([np.interp(np.arange(TAILS + 1) / TAILS, UU, LINE[:, k]) for k in (0, 1)]))[:, k]) for k in (0, 1)]).T
# a curva da cauda parada já vem na malha (as juntas só somam o balanço): a luz corre lisa de um gomo para o outro
def skin(u, a):
    r = radius(u) * around(u, a); t = np.interp(u, UU, AA); y, z = np.interp(u, UU, LINE[:, 0]), np.interp(u, UU, LINE[:, 1]); h = r * np.sin(a) * .86
    return np.stack([r * np.cos(a), y - h * np.sin(t), z + h * np.cos(t)], -1)
def segment(i, sides=30, rows=6, fat=0.):
    a = np.linspace(0, 2 * math.pi, sides, endpoint=False); lo, hi = i * SEG, (i + 1) * SEG; last = i == TAILS - 1
    y = np.concatenate([[lo - LAP], np.linspace(lo, hi, rows + (5 if last else 0)), [] if last else [hi + LAP]]); m = Mesh(); P, N = [], []
    for q in y:
        u = np.clip(q / TL, 0, 1); G = skin(u, a); e = 2e-3;  du = skin(np.clip(u + e, 0, 1), a) - skin(np.clip(u - e, 0, 1), a); da = skin(u, a + .01) - skin(u, a - .01); n = np.cross(du, da); c = V(0, np.interp(u, UU, LINE[:, 0]), np.interp(u, UU, LINE[:, 1])); n *= np.sign((n * (G - c)).sum(1, keepdims=True)); L = np.linalg.norm(n, axis=1, keepdims=True); n = np.where(L > 1e-9, n / np.maximum(L, 1e-9), V(0, 1, 0))
        out = max(0, lo - q, q - hi); G = G + n * (fat - out * .45) # as sobras entram por baixo do gomo vizinho: dobrar não abre fresta
        t = math.radians(CUM[i]); R = np.array([[1, 0, 0], [0, math.cos(t), math.sin(t)], [0, -math.sin(t), math.cos(t)]]); P += list((G - V(0, *O[i])) @ R.T); N += list(n @ R.T)
    T = []
    for r in range(len(y) - 1):
        for k in range(sides):
            w = [r * sides + k, r * sides + (k + 1) % sides, (r + 1) * sides + (k + 1) % sides, (r + 1) * sides + k]
            for t in ((w[0], w[1], w[2]), (w[0], w[2], w[3])):
                n = np.cross(P[t[1]] - P[t[0]], P[t[2]] - P[t[0]])
                if np.linalg.norm(n) > 1e-7: T.append(t if n @ (N[t[0]] + N[t[1]] + N[t[2]]) > 0 else (t[0], t[2], t[1]))
    m.add(np.array(P), -np.array(N) if fat else np.array(N), [(a, c, b) for a, b, c in T] if fat else T, "line" if fat else "base")
    if not fat: # a sombra corre pela beirada de baixo da cauda
        side = lambda t: np.mean([((q % sides) - (t[0] % sides) + sides // 2) % sides - sides // 2 for q in t]) + t[0] % sides; m.G = ["low" if 204 < 360 / sides * (side(t) % sides) < 336 else "base" for t in m.T]
    return m
FAN = [(0, 36), (26, 28), (31, 18), (41, 5), (45, -8)] # de dentro para fora: quanto abre para o lado e quanto sobe na raiz (graus); o mesmo de FoxPose
HEAD, HJ2 = .94, V(0, -15, 25.9) # a cabeça foi esculpida um pouco maior e mais à frente
def seat(m): m.P = [HJ2 + (np.array(p) - HJ) * HEAD for p in m.P]; return m
def main():
    reset(); P = []
    def add(name, m, line, sh, at, up): P.append(link(name, m, C, sh, at, up)); P.append(link("Line" + name, line, C, sh, at, name))
    B = toon(sculpt(body, (-9, -21, 10), (9, 24, 35), .34, 8200), body, True); X = lambda P: np.abs(P[:, 0]); A = lambda P: np.column_stack([X(P), P[:, 1], P[:, 2]])
    bib = lambda P: np.maximum(1.5 + 1.1 * np.abs(((P - NO) @ NA * .55) % 2 - 1) - (P - NO) @ NN, P[:, 1] + 8.6 + 1.2 * np.abs((X(P) * .7) % 2 - 1)); side = lambda P: np.maximum(bib(P), X(P) - 4.3 - .7 * np.abs((P[:, 2] * .55) % 2 - 1) - np.clip(P[:, 2] - 21, 0, 4) * .3); cut(B, side, "mane", ("base",)); cut(B, side, "fold", ("low",))
    add("Body", B, hull(body, (-9, -21, 10), (9, 24, 35), .48, 2600), shade, V(0, 0, 19), None)
    h, glow, lid = build_head(); JJ2 = HJ2 + (JJ - HJ) * HEAD; add("Head", seat(toon(h, skull, top=20.6)), seat(hull(skull, (-13.5, -28, 17), (13.5, -1, 43), .34, 3600)), shade, HJ2, "Body"); P.append(link("Glow", seat(glow), C, shade, HJ2, "Head")); P.append(link("Fechado", seat(lid), C, shade, HJ2, "Head")); add("Jaw", seat(toon(build_jaw(), jaw)), seat(hull(jaw, (-4.5, -27, 15.5), (4.5, -12.5, 24), .32, 700)), shade, JJ2, "Head")
    for name, f, lo, hi, n, at, up, foot in (("FrontU", fu, (0, -13, 7), (10, 2, 26), 1500, SF, "Body", None), ("FrontD", fl, (1.5, -13, -.6), (10, 2, 16), 3000, EF, "FrontU", WF), ("BackU", bu, (0, 6, 7), (10, 23, 25), 1600, SB, "Body", None), ("BackD", bl, (1.5, 11, -.6), (10, 26, 17), 3200, EB, "BackU", FB)):
        r = toon(leg(f, lo, hi, n, foot), f, True)
        line = hull(f, lo, hi, .36, 700 if foot is None else 1500)
        for side, a, b, s in (("L", r, line, 1), ("R", mirror(r), mirror(line), -1)): add(name + side, a, b, shade, at * V(s, 1, 1), up + side if up != "Body" else up) # +X do Blender = esquerda do bicho
    def ember(i): # cor pela altura na cauda inteira, em degraus macios
        def f(p, n, g):
            u = float(np.clip((i * SEG + p[1]) / TL + .03 * math.sin(p[0] * 1.7 + i), 0, 1)); hot, tip = step(u, .4, .74), step(u, .72, .97); k = .8 if g == "low" else 1.; c = np.array(FUR, float) * (1 - hot) + V(252, 156, 58) * hot; c = c * (1 - tip) + V(255, 232, 178) * tip
            return c * k / 255
        return f
    WHITE = {**C, "base": (255, 255, 255), "low": (255, 255, 255)}
    for i in range(TAILS): P.append(link("Tail%d" % (i + 1), segment(i), WHITE, ember(i), V(0, 0, 0), None)); P.append(link("LineTail%d" % (i + 1), segment(i, 14, 3, LINE_W), C, shade, V(0, 0, 0), None))
    for p in P:
        k = re.search(r"Tail(\d)", p[0]); t = math.radians(CUM[int(k[1]) - 1]) if k else 0 # na cauda, o "para cima" é o da cauda inteira: sem degrau de luz entre os gomos
        p[1].flat = lambda n, up=V(0, .82 * math.cos(t), -.82 * -math.sin(t)) if k else V(0, .82, -.3): FLAT(n, up)
    export("Raposa", P, sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2:
        P = [p for p in P if p[0][:4] != "Line"]; items = []; at = {}
        for name, mesh, c, sh, j, _ in P:
            if name == "Fechado" and not os.environ.get("PISCA"): continue
            M = np.eye(4); M[:3, 3] = j
            if name[:4] != "Tail": items.append((mesh, c, sh, M)); at[name] = len(items) - 1
        T = {p[0]: p for p in P}
        for k in range(TAILS):
            turn, rise = FAN[abs(k - 4)]; s = np.sign(k - 4); M = np.eye(4); M[:3, :3] = rot(0, 0, -s * turn) @ rot(rise, 0, 0); M[:3, 3] = (s * abs(k - 4) * .3, 19.2, 24.6 - abs(k - 4) * .6)
            for i in range(TAILS):
                J = np.eye(4); J[:3, :3] = rot(CURL[i], 0, 0); M = M @ J; _, mesh, c, sh, _, _ = T["Tail%d" % (i + 1)]; items.append((mesh, c, sh, M.copy())); D = np.eye(4); D[1, 3] = SEG; M = M @ D
        for n, (cam, look, lens) in enumerate((((62, -84, 48), (0, 6, 28), 45), ((-600, 12, 30), (0, 12, 30), 250), ((0, -600, 30), (0, 0, 30), 250), ((-22, -48, 30), (0, -17, 25.5), 60))):
            if str(n) in os.environ.get("FOTOS", "0123"): photo(items, sys.argv[2].replace(".png", "%d.png" % n), cam, look, lens, (1100, 850), (at["Glow"],))
if __name__ == "__main__": main()
