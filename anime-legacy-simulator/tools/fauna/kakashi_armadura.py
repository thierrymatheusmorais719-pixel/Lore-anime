# A armadura do guardião do Kakashi, desenho próprio do jogo, vestida no corpo do arquivo do dono (a cabeça é a dele): peitoral em placas, ombreiras em camadas,
# manoplas e grevas com lâminas, saia de placas e asas de penas soltas, que deslizam umas sobre as outras quando a asa dobra.
# Medidas do arquivo: frente = -Y, direita dele = -X, 0 a 11,9 de altura. Quem chama é o susanos_dono.py.
import math
import numpy as np

V = lambda *a: np.array(a, float)
unit = lambda v: np.asarray(v, float) / max(1e-9, np.linalg.norm(v))
mix = lambda a, b, t: np.asarray(a, float) * (1 - t) + np.asarray(b, float) * t
def smooth(x, a=0., b=1.): t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
ARMOR, CLOTH, TRIM, PLUME = (.2, .8), (.03, .30), (.62, 1.), (.07, .64) # do tom mais fundo ao mais claro de cada material
out = {} # parte -> [(P, N, tom fundo, tom claro, luz da quina, T)]

def normals(P, T):
    n = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); N = np.zeros_like(P)
    for k in range(3): np.add.at(N, T[:, k], n)
    return N / np.maximum(np.linalg.norm(N, axis=1), 1e-9)[:, None]
def add(part, P, T, kind, glow=None, N=None): # peça do lado direito (…D) ganha a gêmea do esquerdo
    P, T = np.asarray(P, float), np.asarray(T, int); glow = np.zeros(len(P)) if glow is None else np.asarray(glow, float); N = normals(P, T) if N is None else N
    lo = np.full(len(P), kind[0]); hi = kind[1] - (kind[1] - kind[0]) * .38 * (1 - smooth(P[:, 2], P[:, 2].min(), P[:, 2].max())) * (kind == ARMOR); out.setdefault(part, []).append((P, N, lo, hi, glow, T))
    if part[-1] == "D": m = V(-1, 1, 1); out.setdefault(part[:-1] + "E", []).append((P * m, N * m, lo, hi, glow, T[:, ::-1]))
def both(part, P, T, kind, glow=None): # peça do tronco que tem gêmea do outro lado
    add(part, P, T, kind, glow); add(part, np.asarray(P) * V(-1, 1, 1), np.asarray(T)[:, ::-1], kind, glow)
def grid(nu, nv, wrap=False):
    T = []
    for i in range(nu if wrap else nu - 1):
        for j in range(nv - 1): a, b = i * nv + j, (i + 1) % nu * nv + j; T += [(a, b, b + 1), (a, b + 1, a + 1)]
    return np.array(T)
def plate(part, f, nu=13, nv=9, thick=.07, kind=ARMOR, ridge=0., lip=.045, twin=False, line=None, out_=None):
    """placa: f(u, v) -> ponto, u e v de -1 a 1. A borda desce em chanfro, a quina acende; `ridge` levanta o meio; `line` = onde corre um friso aceso (em v)"""
    e = lambda n: np.concatenate([[-1, -1 + .1], np.linspace(-1, 1, n)[1:-1], [1 - .1, 1]]) if n > 4 else np.linspace(-1, 1, n)
    U, W = np.sort(e(nu)), np.sort(e(nv)); nu, nv = len(U), len(W); P = np.array([[f(u, v) for v in W] for u in U], float)
    du, dv = np.gradient(P, axis=0), np.gradient(P, axis=1); N = np.cross(du, dv); N /= np.maximum(np.linalg.norm(N, axis=2), 1e-9)[..., None]
    mid = P.mean((0, 1)); ref = out_ if out_ is not None else mid - V(0, 0, mid[2])
    flip = (N * ref).sum(2).mean() < 0
    if flip: N = -N
    uu, vv = np.meshgrid(U, W, indexing="ij"); rim = np.maximum(np.abs(uu), np.abs(vv)); h = thick * np.where(rim > .99, .15, 1.) + ridge * np.maximum(0, 1 - np.abs(uu) * 1.0) ** 1.3 * (1 - np.abs(vv) ** 4)
    lipz = lip * smooth(rim, .72, .88) * (rim < .985); h = h + lipz
    glow = np.where(rim > .85, 1., 0) * np.where(rim > .99, .55, 1) + ridge * 3 * np.maximum(0, 1 - np.abs(uu) * 5)
    if line is not None: glow = np.maximum(glow, np.exp(-((vv - line) / .09) ** 2) * (np.abs(uu) < .8)); h = h - .02 * np.exp(-((vv - line) / .09) ** 2)
    Q = P + N * h[..., None]; B = P - N * thick * .5; T = grid(nu, nv); T = T[:, ::-1] if flip else T
    n = nu * nv; A = np.vstack([Q.reshape(-1, 3), B.reshape(-1, 3)]); F = [T, T[:, ::-1] + n]
    loop = [i * nv for i in range(nu)] + [(nu - 1) * nv + j for j in range(1, nv)] + [i * nv + nv - 1 for i in range(nu - 2, -1, -1)] + [j for j in range(nv - 2, 0, -1)]
    s = [(a, b) for a, b in zip(loop, loop[1:] + loop[:1])]; R = np.array([t for a, b in s for t in ((a, a + n, b + n), (a, b + n, b))]); F.append(R[:, ::-1] if flip else R)
    (both if twin else add)(part, A, np.vstack(F), kind, np.concatenate([np.clip(glow, 0, 1).ravel(), np.zeros(n)]))
def path(pts, n): # curva macia pelos pontos (x, y, z, ...)
    p = np.array(pts, float); k = np.linspace(0, len(p) - 1, n); i = np.minimum(k.astype(int), len(p) - 2); t = (k - i)[:, None]; a, b, c, d = p[np.maximum(i - 1, 0)], p[i], p[i + 1], p[np.minimum(i + 2, len(p) - 1)]
    return .5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3)
def tube(part, pts, n=14, m=16, kind=ARMOR, front=V(0, -1, 0), shape=None, glow=None, twin=False): # pts = (x, y, z, raio para o lado, raio para a frente). shape(a, t) = relevo
    p = path(pts, n); C = p[:, :3]; D = np.gradient(C, axis=0); P, G = [], []
    for i in range(n):
        d = unit(D[i]); s = unit(np.cross(d, front)); f = np.cross(s, d)
        for a in np.linspace(0, 2 * np.pi, m, endpoint=False): # a = 0 para a frente
            t = i / (n - 1); k = 1 + (shape(a, t) if shape else 0); P.append(C[i] + (f * math.cos(a) * p[i, 4] + s * math.sin(a) * p[i, 3]) * k); G.append(glow(a, t) if glow else 0)
    T = [(i * m + j, i * m + (j + 1) % m, (i + 1) * m + (j + 1) % m) for i in range(n - 1) for j in range(m)] + [(i * m + j, (i + 1) * m + (j + 1) % m, (i + 1) * m + j) for i in range(n - 1) for j in range(m)]
    P += [C[0], C[-1]]; G += [0, 0]; q = n * m; T += [(q, (j + 1) % m, j) for j in range(m)] + [(q + 1, q - m + j, q - m + (j + 1) % m) for j in range(m)]
    P, T = np.array(P), np.array(T); v = P[T]; vol = np.einsum("ij,ij->i", v[:, 0] - C.mean(0), np.cross(v[:, 1] - C.mean(0), v[:, 2] - C.mean(0))).sum(); T = T if vol > 0 else T[:, ::-1]
    (both if twin else add)(part, P, T, kind, np.clip(G, 0, 1))
def blade(part, pts, wide, thick, side, n=9, kind=ARMOR, twin=False, tip=1.): # lâmina ou espinho: losango que afina até a ponta; `side` = para onde é larga
    p = path(pts, n); D = np.gradient(p, axis=0); P, G = [], []
    for i in range(n):
        t = i / (n - 1); w = wide * (1 - t ** 1.7) * min(1, .72 + t * 1.6) + .004; h = thick * (1 - t ** 2) + .003; d = unit(D[i]); s = unit(np.asarray(side) - d * (np.asarray(side) @ d)); u = np.cross(d, s)
        P += [p[i] + s * w, p[i] + s * w * .45 + u * h * .8, p[i] + u * h, p[i] - s * w * .45 + u * h * .8, p[i] - s * w, p[i] - s * w * .45 - u * h * .8, p[i] - u * h, p[i] + s * w * .45 - u * h * .8]
        G += [1, .1 + tip * t ** 3, .05 + tip * t ** 3, .1 + tip * t ** 3] * 2
    T = [t for i in range(n - 1) for j in range(8) for t in ((i * 8 + j, i * 8 + (j + 1) % 8, i * 8 + 8 + (j + 1) % 8), (i * 8 + j, i * 8 + 8 + (j + 1) % 8, i * 8 + 8 + j))] + [(0, j + 1, j) for j in range(1, 7)]
    P, T = np.array(P), np.array(T); c = P.mean(0); v = P[T] - c; T = T if np.einsum("ij,ij->i", v[:, 0], np.cross(v[:, 1], v[:, 2])).sum() > 0 else T[:, ::-1]
    (both if twin else add)(part, P, T, kind, np.clip(G, 0, 1))
def gem(part, c, r, twin=False): # cristal facetado, aceso
    c = np.array(c, float); P = [c + V(0, -r[1], 0), c + V(0, r[1], 0)] + [c + V(math.sin(a) * r[0], 0, math.cos(a) * r[2]) for a in np.linspace(0, 2 * np.pi, 6, endpoint=False)]
    T = [t for j in range(6) for t in ((0, 2 + (j + 1) % 6, 2 + j), (1, 2 + j, 2 + (j + 1) % 6))]; P, T = np.array(P), np.array(T); P = P[T].reshape(-1, 3); T = np.arange(len(P)).reshape(-1, 3); v = P[T] - c
    T = np.where((np.einsum("ij,ij->i", v[:, 0], np.cross(v[:, 1], v[:, 2])) > 0)[:, None], T, T[:, ::-1]); (both if twin else add)(part, P, T, TRIM, np.repeat([.9, .55, 1, .7] * 3, 3)[: len(P)])

rad = math.radians
def torso(a, z, k=1.): # a pele do tronco: a = 0 na frente, 90 no lado
    w = np.interp(z, [5.8, 6.4, 7.2, 8, 8.6, 9, 9.35], [1.02, .95, 1.1, 1.38, 1.5, 1.3, .8]); d = np.interp(z, [5.8, 6.4, 7.2, 8, 8.6, 9, 9.35], [.8, .74, .82, .96, .98, .82, .6]); s, c = math.sin(rad(a)), math.cos(rad(a))
    return V(-w * k * math.copysign(abs(s) ** .85, s), -d * k * math.copysign(abs(c) ** .85, c), z)

def peito():
    tube("Tronco", [(0, 0, z, abs(torso(90, z)[0]), abs(torso(0, z)[1])) for z in (5.9, 6.4, 7.2, 8, 8.6, 9, 9.35)], 16, 28, CLOTH, shape=lambda a, t: -.03 + .012 * math.cos(a * 14))
    def pec(u, v): # peitoral: duas placas largas que se encontram numa quina no meio
        a = 47 + u * 45; low = 7.72 + .34 * ((u + 1) / 2) ** 1.6; z = mix(low, 9.02 - .16 * ((u + 1) / 2) ** 2, (v + 1) / 2)
        return torso(a, float(z), 1.05 + .11 * math.cos(u * 1.35) * math.cos(v * 1.3 + .25))
    plate("Tronco", pec, 17, 13, .08, ridge=.05, twin=True, line=-.52)
    plate("Tronco", lambda u, v: torso(u * 13 * (1 - .45 * abs(v)), 8.42 + v * .72, 1.17), 7, 11, .06, ridge=.07)
    def trap(u, v): a = 90 + u * 62; k = (v + 1) / 2; return mix(torso(a, 8.82, 1.08), V(-math.sin(rad(a)) * .72, -math.cos(rad(a)) * .62, 9.42), k) # do ombro ao pescoço
    plate("Tronco", trap, 11, 7, .05, ridge=.03, twin=True)
    for i in range(4): # barriga em gomos, cada um por cima do de baixo
        z0 = 7.42 - i * .37
        def band(u, v, z0=z0, i=i): a = u * (78 - i * 3); return torso(a, z0 + v * .235 - .16 * (1 - abs(u)) ** 1.5, 1.04 + .05 * (1 - v) / 2)
        plate("Tronco", band, 19, 6, .06, ridge=.05)
    for i in range(3): # costelas
        def rib(u, v, i=i): a = 104 + u * 26; return torso(a, 7.95 - i * .5 + v * .24 - .12 * u, 1.04 + .05 * (1 - v) / 2)
        plate("Tronco", rib, 9, 6, .06, twin=True)
    for i in range(6): # costas em gomos, com uma fileira de lâminas na espinha
        z0 = 8.8 - i * .46
        def back(u, v, z0=z0): return torso(180 + u * 58, z0 + v * .28 - .12 * (1 - abs(u)), 1.05 + .05 * (1 - v) / 2)
        plate("Tronco", back, 13, 6, .06, ridge=.06); y = -torso(0, z0)[1] * 1.1
        blade("Tronco", [(0, y, z0 + .1), (0, y + .3, z0 + .02), (0, y + .62 - i * .05, z0 - .3)], .16, .06, (0, 0, 1), 7)
    def gola(u, v): a = 180 + u * 128; k = 1 - .32 * abs(u) ** 2.2; return V(-math.sin(rad(a)) * (1.12 + .3 * (v + 1) / 2), -math.cos(rad(a)) * (.86 + .34 * (v + 1) / 2) + .05, 8.98 + (v + 1) / 2 * .72 * k) # gola alta, aberta na frente
    plate("Tronco", gola, 25, 7, .06, line=.1)
    gem("Tronco", (0, -1.2, 8.42), (.2, .14, .3))
    for s in (-1, 1): blade("Tronco", [(s * .14, -1.16, 8.66), (s * .5, -1.2, 8.92), (s * 1.02, -1.0, 9.12)], .09, .06, (0, 0, 1), 8, TRIM); blade("Tronco", [(s * .1, -1.16, 8.16), (s * .3, -1.17, 7.9), (s * .36, -1.1, 7.5)], .07, .05, (1, 0, 0), 7, TRIM)

def cintura():
    def oval(a, z, k): return V(-math.sin(rad(a)) * k * 1.06, -math.cos(rad(a)) * k * .84, z)
    tube("Corpo", [(0, 0, 6.15, 1.0, .78), (0, 0, 5.7, 1.1, .86), (0, 0, 4.9, 1.24, .88), (0, 0, 4.2, 1.1, .74)], 10, 28, CLOTH)
    plate("Corpo", lambda u, v: oval(180 + u * 180, 6.0 + v * .17 - .1 * abs(u) ** 6, 1.12), 41, 5, .08) # cinturão
    gem("Corpo", (0, -1.04, 5.93), (.22, .12, .24))
    for i, (a0, half, long) in enumerate(((52, 25, 1.35), (98, 24, 1.6), (140, 21, 1.35))): # saia de placas: três andares de cada lado
        for j in range(3):
            L = long / 3
            def tas(u, v, j=j, a0=a0, half=half, L=L): t = (1 - v) / 2; z = 5.88 - j * L * .92 - t * L * 1.28 - .16 * t * (1 - abs(u)); return oval(a0 + u * half * (.92 + .1 * j), z, 1.14 + .13 * j + .17 * t)
            plate("Corpo", tas, 9, 7, .06, ridge=.05, twin=True)
    for front in (True, False): # os dois panos do meio, com ponta
        def tab(u, v, front=front): t = (1 - v) / 2; w = .34 + .1 * t; z = 5.86 - t * (1.95 if front else 2.7) - .4 * t ** 4 * (1 - abs(u)); y = 1.0 + .26 * t + .05 * math.sin(t * 5) * (1 - abs(u)); return V(u * w, -y if front else y, z)
        plate("Corpo", tab, 9, 15, .05, CLOTH, ridge=.03)
        def emb(u, v, front=front): t = (1 - v) / 2; y = 1.07 + .26 * (.2 + .5 * t); return V(u * .13 * (1 - abs(v) ** 2 * .9), -y - .04 if front else y + .04, 5.35 - t * .95)
        plate("Corpo", emb, 5, 9, .05, TRIM)

def braco():
    S_, E_, H_ = V(-1.38, 0, 8.7), V(-1.72, -.35, 7.35), V(-1.95, -.93, 6.08)
    tube("BracoD", [(*mix(S_, E_, t), r, r * .95) for t, r in ((-.12, .36), (.15, .5), (.5, .46), (.85, .36), (1.05, .33))], 14, 18, CLOTH, shape=lambda a, t: .05 * math.sin(t * 40))
    ax = unit(E_ - S_)
    def ring(at, r, z0, z1, half, a0=0, flare=.1): # placa em volta do braço entre dois pontos do eixo
        def f(u, v): t = z0 + (z1 - z0) * (1 - v) / 2; c = at(t); d = unit(at(t + .01) - at(t - .01)); s = unit(np.cross(d, V(0, -1, 0))); fr = np.cross(s, d); a = rad(a0 + u * half); return c + (fr * math.cos(a) + s * math.sin(a)) * (r(t) + flare * (1 - v) / 2)
        return f
    up = lambda t: mix(S_, E_, t); lo = lambda t: mix(E_, H_, t)
    # para fora = -X; descobre o ângulo do lado de fora em cada osso
    def outer(at): d = unit(at(.51) - at(.49)); s = unit(np.cross(d, V(0, -1, 0))); return 90 if s[0] < 0 else -90
    for i in range(2): plate("BracoD", ring(up, lambda t: .5, .42 + i * .22, .74 + i * .22, 118, outer(up), .09), 17, 6, .06, ridge=.04, out_=V(-1, -.2, 0))
    # ombreiras: quatro placas que descem em leque, a de cima com três chifres
    c = V(-1.42, .02, 8.62)
    for i in range(4):
        def pad(u, v, i=i):
            t = (1 - v) / 2; e = rad(80 - i * 27 - t * 46); a = rad(u * (74 - i * 5)); R = 1.02 - i * .06 + .1 * t + .2 * t ** 2 * (1 - abs(u)) ** 1.2
            return c + V(-math.cos(e) * math.cos(a) * R * 1.12, -math.sin(a) * R * (.62 + .38 * math.cos(e)), math.sin(e) * R * .92)
        plate("BracoD", pad, 17, 9, .08, ridge=.09, line=-.45 if i < 3 else None, out_=V(-1, 0, .8 - i * .3))
    for y, L, x in ((-.42, .8, -1.72), (.02, 1.15, -1.8), (.46, .8, -1.72)): blade("BracoD", [(x, y, 9.42), (x - .42 * L, y * 1.15, 9.42 + .32 * L), (x - .62 * L, y * 1.35, 9.42 + .98 * L)], .17, .09, (1, 0, .3), 10)
    # antebraço
    tube("AntebracoD", [(*lo(t), r, r) for t, r in ((-.08, .32), (.2, .4), (.6, .33), (1, .23))], 12, 16, CLOTH)
    plate("AntebracoD", ring(lo, lambda t: .47 - .16 * t, .1, .98, 150, outer(lo), .02), 21, 13, .07, ridge=.08, line=-.6, out_=V(-1, -.4, 0)); plate("AntebracoD", ring(lo, lambda t: .52, .0, .3, 125, outer(lo), .1), 17, 5, .06, ridge=.05, out_=V(-1, -.4, 0))
    for i in range(3): p = lo(.22 + i * .26); blade("AntebracoD", [p + V(-.36 + i * .05, .06, 0), p + V(-.66 + i * .05, .2, .22), p + V(-.86 + i * .1, .42, .72 - i * .08)], .15 - i * .02, .055, (0, .3, 1), 9)
    p = lo(0.); blade("AntebracoD", [p + V(0, .3, .02), p + V(-.04, .6, .12), p + V(-.08, .95, .5)], .18, .1, (1, 0, 0), 9) # espinho do cotovelo
    # mão: palma, polegar e dedos com garra
    tube("MaoD", [(-1.95, -.93, 6.14, .23, .17), (-1.96, -1.0, 5.9, .31, .17), (-1.97, -1.08, 5.62, .33, .15)], 7, 14, CLOTH); plate("MaoD", lambda u, v: V(-1.97 + u * .29, -1.05 - .19 - .02 * v, 5.88 + v * .24), 9, 6, .05, ridge=.05, out_=V(0, -1, 0))
    tube("MaoD", [(-1.68, -1.02, 5.92, .1, .1), (-1.5, -1.15, 5.7, .1, .1), (-1.46, -1.25, 5.46, .085, .085)], 6, 8, CLOTH); blade("MaoD", [(-1.46, -1.25, 5.52), (-1.45, -1.33, 5.34), (-1.52, -1.42, 5.16)], .08, .07, (1, 0, 0), 6, TRIM)
    for j in range(4):
        x = -1.71 - j * .175; L = (.92, 1.06, 1, .84)[j]; q = [(x, -1.08, 5.66), (x - .02, -1.2, 5.66 - .3 * L), (x - .02, -1.2, 5.66 - .56 * L)]
        tube("DedosD", [(*a, r, r) for a, r in zip(q, (.088, .085, .07))], 7, 8, CLOTH); m = mix(q[0], q[1], .6); plate("DedosD", lambda u, v, m=m: V(m[0] + u * .075, m[1] - .085 + .03 * u * u, m[2] + v * .12), 5, 5, .035, out_=V(0, -1, 0)); e = V(*q[2]); blade("DedosD", [e + V(0, 0, .08), e + V(0, -.07, -.12), e + V(0, -.02, -.36)], .075, .07, (1, 0, 0), 7, TRIM)

def perna():
    H, K, A = V(-.72, 0, 4.6), V(-.85, 0, 2.36), V(-.9, .05, .5)
    tube("CoxaD", [(*mix(H, K, t), r, r * 1.04) for t, r in ((-.02, .56), (.2, .62), (.55, .54), (.85, .43), (1.05, .4))], 14, 20, CLOTH, shape=lambda a, t: .018 * math.sin(a * 5 + t * 9))
    def wrap(at, r, z0, z1, half, a0, flare, point=0.):
        def f(u, v): t = z0 + (z1 - z0) * (1 - v) / 2 + point * (1 - abs(u)) * (1 - v) / 2; a = rad(a0 + u * half); q = r(t) + flare * (1 - v) / 2; c = at(t); return c + V(-math.sin(a) * q, -math.cos(a) * q, 0)
        return f
    th, sh = lambda t: mix(H, K, t), lambda t: mix(K, A, t)
    for i in range(3): plate("CoxaD", wrap(th, lambda t: .65 - .17 * t, .2 + i * .22, .46 + i * .22, 98 - i * 6, 24, .07, .07), 17, 7, .07, ridge=.07, out_=V(-.4, -1, 0))
    for i in range(3): plate("CoxaD", wrap(th, lambda t: .61 - .16 * t, .22 + i * .2, .45 + i * .2, 74, 190, .06, .05), 13, 6, .06, ridge=.05, out_=V(0, 1, 0))
    r = lambda t: np.interp(t, [0, .28, .7, 1], [.42, .5, .36, .3])
    tube("PernaD", [(*sh(t), float(r(t)) * .92, float(r(t)) * .96) for t in (-.06, .15, .35, .65, 1.02)], 14, 18, CLOTH)
    plate("PernaD", wrap(sh, lambda t: float(r(t)) + .06, .16, .98, 104, 8, .06, .05), 19, 17, .08, ridge=.13, line=-.72, out_=V(0, -1, 0))
    for i in range(3): plate("PernaD", wrap(sh, lambda t: float(r(t)) + .03, .14 + i * .25, .42 + i * .25, 66, 184, .07, .04), 11, 6, .06, ridge=.04, out_=V(0, 1, 0))
    def joelho(u, v): a, e = rad(u * 80), rad(v * 62 + 4); q = .56 + .1 * (1 - abs(u)) * max(0, v); return K + V(-math.sin(a) * math.cos(e) * q, -math.cos(a) * math.cos(e) * q - .02, math.sin(e) * q * .92 + .02)
    plate("PernaD", joelho, 13, 11, .08, ridge=.1, out_=V(0, -1, 0)); blade("PernaD", [(-.85, -.6, 2.62), (-.85, -.78, 2.95), (-.86, -.72, 3.42)], .15, .1, (1, 0, 0), 9)
    for i in range(2): p = sh(.3 + i * .3); blade("PernaD", [p + V(-.42 + i * .08, .1, 0), p + V(-.66 + i * .08, .28, .16), p + V(-.76 + i * .1, .5, .6)], .15, .055, (0, .3, 1), 8)
    # pé: escarpe em gomos com três garras e o esporão atrás
    def arch(y, z0, k=1.): w = np.interp(y, [-1.0, -.6, 0, .5], [.34, .42, .38, .32]); h = np.interp(y, [-1.0, -.6, 0, .5], [.2, .34, .62, .56]); return w * k, h * k
    P, n, m = [], 9, 13
    for i in range(n):
        y = -1.0 + 1.5 * i / (n - 1); w, h = arch(y, 0)
        P += [V(-.92 - math.cos(math.pi * j / (m - 1)) * w, y, .02 + math.sin(math.pi * j / (m - 1)) ** .7 * h) for j in range(m)]
    P += [V(-.92, -1.0, .02), V(-.92, .5, .02)]; T = grid(n, m); base = [(i * m, (i + 1) * m, (i + 1) * m + m - 1) for i in range(n - 1)] + [(i * m, (i + 1) * m + m - 1, i * m + m - 1) for i in range(n - 1)]; caps = [(n * m, j, j + 1) for j in range(m - 1)] + [(n * m + 1, (n - 1) * m + j + 1, (n - 1) * m + j) for j in range(m - 1)]
    P = np.array(P); N = normals(P, T); T = T if N[4 * m + 6][2] > 0 else T[:, ::-1]; add("PeD", P, np.vstack([T, np.array(base), np.array(caps)]), CLOTH)
    for i in range(4):
        y0 = -.9 + i * .3
        def toe(u, v, y0=y0): y = y0 + v * .2; w, h = arch(y, 0, 1.07 + .06 * (1 - v) / 2); a = math.pi * (.5 + u * .46); return V(-.92 - math.cos(a) * w, y - .05 * (1 - abs(u)), .03 + math.sin(a) ** .7 * h)
        plate("PeD", toe, 13, 6, .05, ridge=.04, out_=V(0, -.2, 1))
    for dx in (-.23, 0, .23): blade("PeD", [(-.92 + dx, -.92, .17), (-.92 + dx * 1.1, -1.16, .19), (-.92 + dx * 1.2, -1.42, .03)], .1, .09, (1, 0, 0), 7, TRIM)
    blade("PeD", [(-.92, .46, .4), (-.92, .72, .45), (-.92, 1.0, .72)], .11, .09, (1, 0, 0), 7)

BONE = [(-.8, .85, 8.75), (-2.0, 1.25, 10.15), (-3.55, 1.7, 11.75), (-5.6, 1.9, 11.35), (-7.6, 2.0, 10.35), (-9.4, 2.1, 9.0)] # o osso da asa: ombro, cotovelo, punho e ponta
def asa(cuts):
    where = lambda x: "AsaD" if abs(x) < cuts[0] else "AsaMeioD" if abs(x) < cuts[1] else "AsaPontaD"
    fine = path(BONE, 200); run = np.r_[0, np.cumsum(np.linalg.norm(np.diff(fine, axis=0), axis=1))]; run /= run[-1]
    at = lambda t: np.array([np.interp(t, run, fine[:, k]) for k in range(3)])
    def fan(t): a = rad(np.interp(t, [0, .3, .5, .75, 1], [6, 2, 12, 34, 62])); return V(-math.sin(a), .1, -math.cos(a)) # para onde a pena cai: reta perto do corpo, aberta na ponta
    def feather(t, long, wide, y, kind, curl=.12, drop=0., rows=9, power=1.): # pena: haste no meio, barbas em V e ponta afiada
        b = at(t); d = unit(fan(t)); part = where(b[0]); s = unit(np.cross(d, V(0, 1, 0))); up = unit(np.cross(s, d)); up = up if up[1] < 0 else -up; P, G, Q = [], [], []
        for i in range(rows):
            k = i / (rows - 1); w = wide * (.62 + .5 * math.sin(math.pi * min(1, k * .8 + .12))) * (1 - max(0, (k - .62) / .38) ** 1.8) + .004; c = b + V(0, y, 0) + d * (drop + long * k) + V(-curl * long * k * k * .5, .16 * k * k, 0)
            for j, x in enumerate((-1, -.5, 0, .5, 1)): sweep = .16 * abs(x) * wide * 2; P.append(c + s * w * x - d * sweep * (1 - k) * -1 + up * (.05 * (1 - abs(x)) + (.03 if x == 0 else 0) - .05 * abs(x) * w / wide)); G.append((power * (.85 if x == 0 else .75 if abs(x) == 1 else 0.02) * (.35 + .65 * k)) + .5 * max(0, k - .75) * 2 * power)
        P = np.array(P); n = len(P); back = P - up * .03; T = grid(rows, 5); N = normals(P, T); T = T if (N @ up).mean() > 0 else T[:, ::-1]
        add(part, np.vstack([P, back]), np.vstack([T, T[:, ::-1] + n]), kind, np.r_[G, np.array(G) * .8])
    N1 = 30
    for i in range(N1): t = .06 + .94 * i / (N1 - 1); long = np.interp(t, [0, .2, .5, .8, 1], [2.3, 3.5, 4.9, 4.5, 3.3]); feather(t, long, .27 + .04 * math.sin(t * 3), .16 + .045 * (i % 3), PLUME, .1 + .12 * t, .05, 11)
    N2 = 30
    for side in (-1, 1): # as cobertoras: três fileiras curtas por cima, na frente e atrás
        for row, (frac, wide, off) in enumerate(((.52, .25, .09), (.31, .22, .15), (.15, .19, .2))):
            for i in range(N2): t = .05 + .93 * (i + .5 * (row % 2)) / N2; long = np.interp(t, [0, .2, .5, .8, 1], [2.3, 3.5, 4.9, 4.5, 3.3]) * frac; feather(t, long, wide, .2 + side * (off + .02 * (i % 2)), (PLUME[0] + .07 * row, PLUME[1] + .08 * row), .08, 0., 7 if row else 8, .8 - .12 * row)
    for a, b, part in ((0, .435, "AsaD"), (.415, .725, "AsaMeioD"), (.705, 1, "AsaPontaD")): # o braço da asa, blindado
        ts = np.linspace(a, b, 5); tube(part, [(*(at(t) + V(0, .2, 0)), *(2 * [np.interp(t, [0, .35, .7, 1], [.3, .27, .17, .05])])) for t in ts], 31, 12, ARMOR, glow=lambda q, t: max(.8 * max(0, 1 - abs(math.sin(q / 2 + .4)) * 6), .8 * ((t * 5) % 1 < .12)), shape=lambda q, t: .16 * (1 - (t * 5) % 1))
    for t, L in ((.3, .7), (.355, 1.05), (.41, 1.45), (.47, 1.0), (.53, .65)): p = at(t); blade(where(p[0]), [p + V(0, .2, .1), p + V(-.12 * L, .2, .1 + .55 * L), p + V(-.42 * L, .28, .1 + 1.05 * L)], .15, .1, (1, 0, 0), 9)
    p = at(1.); blade("AsaPontaD", [p + V(.2, .2, .1), p + V(-.5, .2, -.5), p + V(-.85, .22, -1.5)], .16, .08, (1, 0, .4), 9)

TONE = {"Azul profundo • recessos": (0., .1), "Índigo": (.03, .32), "Azul das facetas": (.1, .5), "Safira": (.24, .74), "Celeste": (.4, .9)}
def cabeca(P, N, tag, T): # a cabeça do arquivo, com as cores da armadura: as pontas da coroa e das chamas acendem
    name, mat = tag; lo, hi = TONE.get(mat, (.2, .7)); glow = np.zeros(len(P))
    if name.startswith(("Coroa", "Chama", "Mecha")): glow = smooth(P[:, 2], 10.9, 11.9) * .7
    if name.startswith(("Centro", "Encaixe")): glow += .8
    if mat in ("Safira", "Celeste"): # a quina de cada peça da máscara acende um pouco
        lift, count = np.zeros(len(P)), np.zeros(len(P))
        for a, b in ((0, 1), (1, 2), (2, 0), (1, 0), (2, 1), (0, 2)): e = P[T[:, b]] - P[T[:, a]]; np.add.at(lift, T[:, a], -(e * N[T[:, a]]).sum(1) / np.maximum(np.linalg.norm(e, axis=1), 1e-6)); np.add.at(count, T[:, a], 1)
        glow = np.maximum(glow, .75 * smooth(lift / np.maximum(count, 1), .16, .42))
    return np.full(len(P), lo), np.full(len(P), hi), glow

def juba(): # a juba de energia: mechas pontudas em camadas, da nuca até o meio das costas
    rng = np.random.default_rng(7)
    for row, (z, n, half, L, back) in enumerate(((11.0, 9, 78, 1.5, .75), (10.65, 11, 92, 2.1, .85), (10.25, 12, 96, 2.7, .8), (9.85, 11, 88, 3.0, .7))):
        for i in range(n):
            a = 180 + (i / (n - 1) * 2 - 1) * half + rng.uniform(-3, 3); d = V(-math.sin(rad(a)), -math.cos(rad(a)), 0); q = L * rng.uniform(.82, 1.12); b = V(0, -.1, z) + d * V(.66, .72, 0); w = rng.uniform(-.12, .12)
            f = d * V(.75, 1, 0) * back; side = unit(np.cross(d, V(0, 0, 1)))
            blade("Cabeca", [b - d * .1, b + f * .55 + V(0, 0, .12 - q * .12), b + f * .95 + side * w + V(0, 0, -q * .5), b + f * (1.12 + .12 * row) + side * w * 2 + V(0, 0, -q)], .24, .11, side, 11, (.12, .72), tip=.9)

def tudo(cuts):
    peito(); cintura(); braco(); perna(); asa(cuts); juba(); return out

STOPS = np.array([(3, 7, 30), (6, 24, 78), (9, 66, 150), (18, 130, 212), (72, 206, 248), (206, 249, 255)], float) # do azul da noite ao gelo
def rampa(s): s = np.clip(s, 0, 1) * (len(STOPS) - 1); i = np.minimum(s.astype(int), len(STOPS) - 2); return STOPS[i] + (STOPS[i + 1] - STOPS[i]) * (s - i)[:, None]
SUN, FILL = unit(V(-.45, -.75, .75)), unit(V(.8, -.3, .3))
def pinta(P, N, lo, hi, glow, ao):
    # luz pintada: sol de cima, luz fria do lado, dobras fundas e a quina acesa
    ao = np.minimum(1, ao * 1.25); sun, fill, back = np.maximum(0, N @ SUN), np.maximum(0, N @ FILL), np.maximum(0, N[:, 1]) * .35; s = lo + (hi - lo) * np.clip(.08 + .8 * sun ** 1.2 + .28 * fill + back + .12 * np.maximum(0, N[:, 2]), 0, 1); s = s * (.35 + .65 * ao ** 1.3)
    s = s * (.8 + .25 * smooth(P[:, 2], 0, 11)) # os pés ficam mais fundos, a cabeça e o alto das asas mais claros
    g = np.clip(glow, 0, 1) * (.55 + .45 * ao); return rampa(s + (np.maximum(s, .82) - s) * g)
