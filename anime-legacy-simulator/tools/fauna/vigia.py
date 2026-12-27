"""Vigia da Tempestade: o guardião do ArcoVoltaico, esculpido pela folha de referência do dono do jogo ("Modelo de avatar roxo"): corpo magro, dois
braços, rosto fino de nariz comprido e boca rasgada, cabelo em labaredas, quimono cruzado com faixa e saia de pregas, placas de escama nos
lados, ombreiras quadriculadas, duas asas de demônio, duas katanas de energia (com guarda em estrela) e botas de ponta virada. Quem usa o golpe fica na testa.

Uso: python vigia.py pasta_saida [foto.png] [frente|costas|lado|tres|rosto|perfil]
Em pé, frente = -Y, pés no chão, 9,9 unidades até o alto do crânio, mais 1,2 das pernas alongadas no fim (o jogo aumenta). Esculpe só o lado esquerdo (x > 0); o direito é espelho.
"""
import os, sys, pickle
from multiprocessing import Pool
from sculpt import *
from colosso import box, chain, curve, side, mirror

TAU = 2 * math.pi
DEEP, BODY, LILAC, PALE = V(18, 4, 34), V(130, 54, 194), V(162, 80, 230), V(196, 124, 255)
unit = lambda v: np.array(v, float) / max(1e-9, np.linalg.norm(v))
key = lambda p: tuple(np.round(p, 4))
def ramp(k): # 0 = fundo escuro, 1 = borda acesa
    k = np.clip(k, 0, 1)[:, None]; return np.where(k < .45, DEEP + (BODY - DEEP) * k / .45, np.where(k < .8, BODY + (LILAC - BODY) * (k - .45) / .35, LILAC + (PALE - LILAC) * (k - .8) / .2))
def spectral(f, m, low, high): # traço escuro nas dobras, quina só um pouco mais clara e um grão leve, como no desenho
    P, N = np.array(m.P), np.array(m.N); e = .09; hollow = np.clip(f(P + N * e) / e, -.2, 1); edge = np.clip((e + f(P - N * e)) / e, 0, 1.4)
    k = .02 + .42 * np.clip((hollow - .28) / .58, 0, 1) + .2 * np.clip(edge, 0, 1) ** 1.5 + .1 * (P[:, 2] - low) / (high - low) + .05 * N[:, 2] + .035 * np.sin(P @ V(91, 57, 73)) * np.sin(P @ V(-63, 101, 47)); return ramp(k - .16 * np.clip(1 - f(P + N * .3) / .3, 0, 1))

# ---------------------------------------------------------------- penas e placas (malha direta, fio limpo)
def plume(root, way, face, long, wide, bow=0., thick=.05, shape=(.5, .92, 1, .86, .52), ridge=.6, tone=0., rows=9, barbs=True):
    """Pena: nasce em root, vai na direção way, com o lado de fora virado para face. bow = quanto a ponta cai para face."""
    t = np.linspace(0, 1, rows); way = unit(way); face = np.array(face, float); face = unit(face - way * (face @ way)); across = np.cross(way, face)
    w = np.interp(t, np.linspace(0, .86, len(shape)), shape); w = np.where(t > .86, shape[-1] * np.sqrt(np.clip((1 - t) / .14, 0, 1)), w) * wide / 2; w[-1] = .004
    mid = np.array(root, float) + np.outer(t * long, way) + np.outer(bow * t * t * long, face); U = np.array([-1, -.55, 0, .55, 1]); m = Mesh(); C = []
    for s in (1, -1):
        h = np.array([.12, .62, 1, .62, .12]) * thick * s; G = mid[:, None] + across * (U[None, :] * w[:, None])[..., None] + face * (h[None, :] * (1 - .6 * t[:, None]) + (ridge * thick * (np.abs(U) < .1)) * (s > 0))[..., None]
        N = np.cross(np.gradient(G, axis=0), np.gradient(G, axis=1)); N /= np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-9); N *= np.sign((N * face * s).sum(2, keepdims=True) + 1e-9); T = []
        for i in range(rows - 1):
            for j in range(4):
                a, b, c, d = i * 5 + j, i * 5 + j + 1, i * 5 + j + 6, i * 5 + j + 5; Q = G.reshape(-1, 3); n = N.reshape(-1, 3)[a]
                T += [q if np.cross(Q[q[1]] - Q[q[0]], Q[q[2]] - Q[q[0]]) @ n > 0 else (q[0], q[2], q[1]) for q in ((a, b, c), (a, c, d))]
        m.add(G.reshape(-1, 3), N.reshape(-1, 3), T, "base")
        k = np.array([.92, .3, .74, .36, .92])[None] * np.ones((rows, 1)) + (t[:, None] - .6) * .34 + tone
        if barbs: k += np.where(np.arange(rows) % 2 == 0, .05, -.05)[:, None] * (np.abs(U) > .3) * (np.abs(U) < .9)
        C.append(ramp((k - (.12 if s < 0 else 0)).ravel()))
    return m, np.concatenate(C)
def join(*parts):
    m = Mesh(); C = []
    for a, c in parts: m.merge(a); C.append(c)
    return m, np.concatenate(C)
def flip(part): a, c = part; return mirror(a), c # as cores seguem a ordem dos pontos
def soft(m, C, turns=2): # espalha a tinta entre vizinhos: some o serrilhado nas dobras
    T = np.array(m.T); a, b = np.concatenate([T[:, 0], T[:, 1], T[:, 2]]), np.concatenate([T[:, 1], T[:, 2], T[:, 0]]); n = np.bincount(a, minlength=len(C)) + 1e-9
    N = np.array(m.N, float)
    for _ in range(turns): N = .5 * N + .5 * np.stack([np.bincount(a, N[b, k], len(N)) for k in range(3)], 1) / n[:, None]
    m.N = [tuple(v) for v in N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)]
    for _ in range(turns): C = .45 * C + .55 * np.stack([np.bincount(a, C[b, k], len(C)) for k in range(3)], 1) / n[:, None]
    return C
def noise(p): # ruído suave de -1 a 1
    p = np.asarray(p, float); i = np.floor(p); f = p - i; f = f * f * (3 - 2 * f); out = 0
    for c in np.ndindex(2, 2, 2):
        h = np.sin((i + c) @ V(127.1, 311.7, 74.7)) * 43758.5453; out = out + (h - np.floor(h)) * np.prod(np.where(c, f, 1 - f), axis=1)
    return out * 2 - 1
def cells(p): # couro: 1 nas rugas entre as células, 0 no meio delas
    i = np.floor(p); a = b = np.full(len(p), 9.)
    for c in np.ndindex(3, 3, 3):
        j = i + np.array(c) - 1; h = np.sin(np.stack([j @ V(127.1, 311.7, 74.7), j @ V(269.5, 183.3, 246.1), j @ V(113.5, 271.9, 124.6)], 1)) * 43758.5453; d = np.linalg.norm(j + h - np.floor(h) - p, axis=1); a, b = np.minimum(a, d), np.where(d < a, a, np.minimum(b, d))
    return np.clip(1 - (b - a) / .3, 0, 1)
def pele(p): return .4 * noise(p * 9) + .25 * noise(p * V(26, 26, 9)) # rugas largas: as miúdas vêm da imagem do jogo (SkinTexture)
def pano(p): return .5 * noise(p * V(15, 15, 3.2)) + .3 * noise(p * V(4, 4, 17)) + .35 * noise(p * 3.1) # trama grossa e amassado
def couro(p): return -.6 * cells(p * 3.4) + .35 * noise(p * 8) # asas, ombreiras e botas
def liso(p): return noise(p * 1.6) # ondas largas e macias
def aco(p): return .6 * noise(p * V(9, 1.3, 22)) + .4 * noise(p * V(20, 3, 9)) # riscos ao longo do fio
def surface_(m, C, f, cut, tint): # f = relevo: entorta a luz (normais) e suja a tinta; por cima, manchas grandes, desgaste e pó
    P, N = np.array(m.P, float), np.array(m.N, float); h = f(P); e = .03; G = np.stack([f(P + v) - h for v in np.eye(3) * e], 1) / e; G -= N * (G * N).sum(1)[:, None]
    N = N - G * cut; m.N = [tuple(v) for v in N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)]
    big, mid = noise(P * 1.1 + 7), noise(P * 2.7 + 31); shade = 1.24 + tint * h + .13 * big + .08 * mid; C = C * shade[:, None]
    C = C + (C.mean(1, keepdims=True) * V(1.02, .88, 1.1) - C) * np.clip(.16 + .16 * mid, 0, .4)[:, None] # a cor perde a pureza de plástico
    warm = noise(P * 1.7 + 53); C = C * (1 + warm[:, None] * V(.09, 0, -.05)); return np.clip(C, 0, 255)
def solid(f, lo, hi, step, target): m = sculpt(f, lo, hi, step, target); return m, soft(m, spectral(f, m, lo[2], hi[2]))
def scales(u, v, w, h): # penas em losango: a ponta de baixo de cada uma fica alta
    a, b = np.mod(u / w + v / h, 1), np.mod(v / h - u / w, 1); return 1 - (a + b) / 2

# ---------------------------------------------------------------- corpo
def skin(f, ang, z, c=(0, 0)): # ponto da pele na direção ang (0 = frente) e na altura z
    d = V(math.sin(ang), -math.cos(ang), 0); o = V(c[0], c[1], z); lo, hi = 0., 2.6
    for _ in range(26): mid = (lo + hi) / 2; lo, hi = (mid, hi) if f((o + d * mid)[None])[0] < 0 else (lo, mid)
    return o + d * lo
def plate(G, K, core, thick=.06, closed=False, back=True, shade=.3):
    """Placa de armadura: G = grade de pontos do lado de fora, K = brilho de cada ponto, core = um ponto do lado de dentro. Borda acesa."""
    G, K = np.array(G, float), np.array(K, float); r, c = G.shape[:2]; m = Mesh(); C = []
    H = np.concatenate([G[:, -2:-1], G, G[:, 1:2]], 1) if closed else G; N = np.cross(np.gradient(H, axis=0), np.gradient(H, axis=1)); N = N[:, 1:-1] if closed else N
    N /= np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-9); N *= np.sign((N * (G - np.array(core, float))).sum(2, keepdims=True) + 1e-9); I = G - N * thick
    for Q, W, dark in ((G, N, 0), (I, -N, shade)) if back else ((G, N, 0),):
        q, n, T = Q.reshape(-1, 3), W.reshape(-1, 3), []
        for i in range(r - 1):
            for j in range(c - 1): p = i * c + j; T += [t if np.cross(q[t[1]] - q[t[0]], q[t[2]] - q[t[0]]) @ n[p] > 0 else (t[0], t[2], t[1]) for t in ((p, p + 1, p + c + 1), (p, p + c + 1, p + c))]
        m.add(q, n, T, "base"); C.append(ramp(K.ravel() - dark))
    edge = [((i, 0), (i + 1, 0)) for i in range(r - 1)] + [((i, c - 1), (i + 1, c - 1)) for i in range(r - 1)] if not closed else []
    mid = G.reshape(-1, 3).mean(0)
    for (i, j), (k, l) in edge + [((i, j), (i, j + 1)) for i in (0, r - 1) for j in range(c - 1)]:
        q = [G[i, j], G[k, l], I[k, l], I[i, j]]; n = unit(np.cross(q[1] - q[0], q[3] - q[0])); far = V(0, 0, 1 if i == 0 else -1) if i == k else q[0] - mid; n = n if n @ far > 0 else -n
        m.add(q, [n] * 4, [t if np.cross(q[t[1]] - q[t[0]], q[t[2]] - q[t[0]]) @ n > 0 else (t[0], t[2], t[1]) for t in ((0, 1, 2), (0, 2, 3))], "base"); C.append(ramp(np.full(4, .1)))
    return m, np.concatenate(C)
def spike(root, way, face, long, wide, bow=-.1, tone=.04): return plume(root, way, face, long, wide, bow, .09, (.75, 1, .86, .56, .24), ridge=.5, tone=tone, rows=8, barbs=False) # mecha em lâmina
def folds(p, n, deep, turn=1.): a = np.arctan2(p[:, 1], p[:, 0] - .8); w = np.sin(p[:, 2] * n + turn * 2.6 * np.sin(a + p[:, 2] * .7)); return deep * (1 - np.abs(w)) ** 2 * (.6 + .4 * np.sin(a * 3 + 1)) # dobras de tecido

W1 = V(.55, .72, 7.9)
def tronco():
    def body(p):
        q = side(p); d = smin(ellipsoid(q, (.42, -.02, 7.6), (1.12, .84, 1.0)), ellipsoid(p, (0, 0, 6.3), (1.08, .74, 1.0)), .4); d = smin(d, ellipsoid(p, (0, .02, 5.3), (1.05, .76, .7)), .25)
        d = smin(d, cone(q, (.3, .12, 8.35), (1.5, .08, 8.1), .4, .44), .25); return smin(d, cone(p, (0, .06, 8.2), (0, .0, 9.0), .36, .33), .12)
    line = lambda z: -.62 + np.interp(z, [6.2, 7.3, 8.3, 8.9], [0, .74, 1.12, 1.06]) # beira da aba de cima (vai do ombro esquerdo à cintura direita)
    under = lambda z: -line(z)
    def f(p):
        x, y, z = p[:, 0], p[:, 1], p[:, 2]; q = side(p); d = body(p); front = np.clip((-y - .05) / .2, 0, 1) * (z > 6.1)
        over, low = x - line(z), under(z) - x # distância até a gola de cada aba
        neck = np.maximum(np.maximum(line(z) - x, x - under(z)), 7.28 - z) # decote em V
        d = smax(d, -np.maximum(np.maximum(-neck * 0 + neck, y + .28), z - 8.75), .03) # o decote é fundo
        d = np.minimum(d, np.maximum(cone(p, (0, .06, 7.4), (0, .05, 9.0), .44, .36), 7.2 - z) + .012 * np.cos(np.arctan2(x, -y) * 16)) # peito e pescoço por dentro
        sheet = np.where(over > 0, over, np.where(low > 0, low + .15, 0)); groove = 1 - np.abs(np.mod(sheet - .5 + .1 * np.sin(z * 1.3), .36) / .18 - 1)
        d = d + .05 * front * (sheet > .42) * np.clip((groove - .55) / .45, 0, 1) ** 1.4 # dobras paralelas à gola
        back = np.clip((y - .1) / .2, 0, 1); d = d + .04 * back * (z > 6.1) * np.clip((np.abs(np.sin(np.arctan2(x, y) * 9)) * -1 + .22) / .22, 0, 1)
        low_ = np.clip((5.84 - z) / 2.44, 0, 1); h = np.hypot(q[:, 0] / 1.3, y) - .93 - .5 * low_ ** .9; u, v = np.arctan2(y, q[:, 0] / 1.3) * .95, z - 5.95; oval = np.hypot(u / .74, (v - .28) / .8) - 1 # placas ovais dos lados, coladas no corpo
        a, b = np.mod(u / .25 + .5 * (np.floor(v / .18) % 2), 1) - .5, np.mod(v / .18, 1); scale = np.clip(1 - np.abs(np.hypot(a * 1.5, 1 - b) - .72) / .22, 0, 1)
        d = np.minimum(d, np.maximum(oval * .7, np.abs(h) - .1 + .05 * scale)); d = np.minimum(d, np.hypot(oval * .8, h - .08) - .06)
        ring = np.hypot(x / 1.3, y) - .93 # faixa da cintura em voltas
        d = np.minimum(d, np.maximum(np.abs(ring) - .09 + .05 * np.clip(1 - np.abs(np.mod(z - 5.74 + .03 * np.sin(np.arctan2(x, y) * 3), .19) - .095) / .03, 0, 1), np.abs(z - 6.02) - .3) - .02)
        return smin(d, cone(q, W1 - V(.2, .4, 0), W1 + V(.02, .06, .04), .5, .38), .08) # encaixe das asas
    parts = [solid(f, (-2.1, -1.35, 4.6), (2.1, 1.35, 9.05), .034, 14500)]
    def front(x, z): # pele do peito vista de frente
        lo, hi = -1.7, .2
        for _ in range(24): mid = (lo + hi) / 2; lo, hi = (lo, mid) if body(V(x, mid, z)[None])[0] < 0 else (mid, hi)
        return lo
    for s, end, lift in ((-1, 7.0, .07), (1, 6.25, .13)): # golas largas que se cruzam: a do ombro esquerdo passa por cima
        zs = np.linspace(8.92, end, 26); G = []; K = []
        for z in zs:
            x = float(line(z)); G.append([(s * (x + u * .34), front(x + u * .34, z) - lift, z) for u in (0, .06, .3, .47, .53, .7, .94, 1)]); K.append([.05, .5, .56, .5, .02, .5, .5, .05][:8])
        parts.append(plate(G, K, (0, .6, 7), .1))
    return join(*parts)
def aba(a, b): # um pedaço da saia de pregas, do ângulo a ao b (0 = frente, 180 = costas). Cada um gira na cintura e se apoia na perna, então a perna nunca atravessa o pano
    def make():
        us = np.radians(np.linspace(a, b, 27)); G, K = [], []
        for v in np.linspace(0, 1, 8):
            w = np.mod(us / TAU * 22, 1); fold = np.clip(np.abs(w * 2 - 1) * 3.2, 0, 1); rad = .95 + .46 * v ** .9 - (.02 + .09 * v) * (1 - fold); wide = 1 + .1 * v; mid = math.radians((a + b) / 2); turn = mid + (us - mid) * wide
            G.append([(math.sin(u) * k * 1.24, -math.cos(u) * k, 5.86 - 2.3 * v) for u, k in zip(turn, rad)]); K.append(.02 + .46 * fold + .06 * v)
        return plate(G, K, (0, 0, 4.6), .06)
    return make
def cintura(u): g = math.radians(u); return V(math.sin(g) * 1.17, -math.cos(g) * .94, 5.8)
def tela(G, out): # grade de pontos -> malha virada para fora
    G = np.array(G, float); n, k = G.shape[:2]; q = G.reshape(-1, 3); N = np.array(out, float).reshape(-1, 3); T = []; m = Mesh()
    for i in range(n - 1):
        for j in range(k - 1): p = i * k + j; T += [t if np.cross(q[t[1]] - q[t[0]], q[t[2]] - q[t[0]]) @ N[p] > 0 else (t[0], t[2], t[1]) for t in ((p, p + 1, p + k + 1), (p, p + k + 1, p + k))]
    m.add(q, N, T, "base"); return m
def vinco(Q, r, ponta=.35): # risco escuro: um tubinho fino ao longo dos pontos, afinando nas pontas
    Q = np.array(Q, float); W = np.gradient(Q, axis=0); W /= np.maximum(np.linalg.norm(W, axis=1, keepdims=True), 1e-9); O = Q - (Q.mean(0) + V(0, 40, 0)); O -= W * (O * W).sum(1, keepdims=True); O /= np.maximum(np.linalg.norm(O, axis=1, keepdims=True), 1e-9); A = np.cross(W, O)
    t = np.linspace(0, 1, len(Q)); w = r * (ponta + (1 - ponta) * np.minimum(1, np.minimum(t, 1 - t) * 6)); g = np.linspace(0, TAU, 6); D = O[:, None] * np.cos(g)[None, :, None] + A[:, None] * np.sin(g)[None, :, None]; return tela(Q[:, None] + D * w[:, None, None], D)
FRENTE = [(.345, 9.2, .038, .15), (.242, 9.1, .037, .14), (.14, 9.01, .033, .12), (0, 8.79, .032, .06)] # os furos vistos de frente: três de cada lado, em pé, e o pequeno no queixo (x, z, largura, altura)
EYE = V(.225, -.6, 9.43) # olho em fenda, com a ponta de dentro mais baixa
def fenda(q): return ellipsoid(q, EYE, (.2, .26, .056), (0, -24, 0))
def brasa(P): # olho preto com a brasa alaranjada no meio, vermelha em volta, que se apaga para a beira
    d = np.hypot(np.abs(P[:, 0]) - EYE[0] + .012, (P[:, 2] - EYE[2]) * 1.1)
    return np.stack([np.interp(d, (.01, .026, .046, .075), c) for c in ((255, 255, 150, 8), (196, 74, 4, 2), (70, 10, 4, 10))], 1)
NECK, BIG = V(0, .06, 8.72), 1.08 # a cabeça é esculpida menor e cresce a partir do pescoço
SKULL = V(0, .08, 9.62)
def mecha(a, start, stop, reach, lean=0., fat=.17): # labareda de cabelo: gruda no crânio e se solta na ponta. a = lado, start/stop = da testa (0) à nuca (180)
    up = V(math.sin(math.radians(a)), 0, math.cos(math.radians(a))); pts = []
    for t, r in ((0, .08), (.26, fat), (.5, fat * .98), (.76, fat * .6), (1, .006)):
        g = math.radians(start + (stop - start) * t); R = .57 + (reach - .57) * max(0, (t - .3) / .7) ** 1.6; pts.append((SKULL + (V(0, -1, 0) * math.cos(g) + up * math.sin(g)) * R + V(0, 0, lean * max(0, t - .4) ** 1.5), r))
    return curve(pts, 9)
def perto(p, one): # chain, mas só faz a conta exata de quem está perto da mecha: longe, basta a distância até a caixa dela
    Q = np.array([c for c, _ in one], float); R = max(r for _, r in one); out = np.linalg.norm(np.maximum(np.maximum(Q.min(0) - R - p, p - Q.max(0) - R), 0), axis=1) + .02; near = out < .16
    if near.any(): out[near] = chain(p[near], one, .03)
    return out
class Lingua:
    """Labareda de cabelo: fita larga e achatada que sai do crânio, faz uma barriga para um lado e vira a ponta para o outro, como fogo. root = raiz, flow = para onde corre, out = lado de fora."""
    def __init__(self, root, flow, out, long, wide, curl, up=0., thick=.46):
        T = unit(flow); O = np.array(out, float); O = unit(O - T * (O @ T)); A = np.cross(T, O); t = np.linspace(0, 1, 15)[:, None]
        self.c = V(*root) + T * long * t + A * long * curl * (1.25 * t ** 3 - .62 * np.sin(math.pi * t)) + V(0, 0, 1) * long * up * t ** 2; self.t = t[:, 0]
        self.w = wide * np.interp(self.t, [0, .22, .5, .78, .93, 1], [.85, 1, .84, .48, .2, .05]); W = np.gradient(self.c, axis=0); W /= np.linalg.norm(W, axis=1, keepdims=True); self.O = O - W * (W @ O)[:, None]; self.O /= np.linalg.norm(self.O, axis=1, keepdims=True); self.A = np.cross(W, self.O); self.thick = thick
        self.lo, self.hi = (self.c - self.w[:, None]).min(0), (self.c + self.w[:, None]).max(0)
    def olha(self, p): # distância até a fita, a altura nela (0 raiz, 1 ponta) e o quanto está perto da beira
        best, T, E = np.full(len(p), 9.), np.zeros(len(p)), np.zeros(len(p))
        for i in range(len(self.c) - 1):
            a, ab = self.c[i], self.c[i + 1] - self.c[i]; u = np.clip((p - a) @ ab / (ab @ ab), 0, 1); q = p - a - u[:, None] * ab; mix = lambda x: x[i] + (x[i + 1] - x[i]) * u; w = mix(self.w); h = w * self.thick
            O, A = self.O[i] + (self.O[i + 1] - self.O[i]) * u[:, None], self.A[i] + (self.A[i + 1] - self.A[i]) * u[:, None]; along = (q * np.cross(A, O)).sum(1); x, y = (q * A).sum(1), (q * O).sum(1); k = np.sqrt((x / w) ** 2 + (y / h) ** 2 + (along / w) ** 2)
            d = np.where(k > 1e-6, (k - 1) * np.sqrt(x * x + y * y + along * along) / np.maximum(k, 1e-6), -h); d = np.maximum(d, -h); on = d < best; best = np.where(on, d, best); T = np.where(on, mix(self.t), T); E = np.where(on, np.abs(x) / w, E)
        return best, T, E
    def __call__(self, p, far=.16):
        d = np.linalg.norm(np.maximum(np.maximum(self.lo - p, p - self.hi), 0), axis=1) + .02; near = d < far
        if near.any(): d[near] = self.olha(p[near])[0]
        return d
def juba(tall=1., low=8.5, fall=1.): # cabelo de fogo: uma massa só, com as labaredas nascendo juntas em camadas, da testa à nuca
    L = []; at = V(0, .08, 9.66); lado = lambda a: V(math.sin(math.radians(a)), 0, math.cos(math.radians(a)))
    for y, r, back, long, wide, angles in ((-.36, .42, .02, 1.02, .19, (-98, -78, -59, -42, -26, -9, 8, 25, 43, 60, 79, 98)), (-.14, .4, .14, 1.2, .21, (-104, -84, -66, -49, -33, -17, 0, 18, 34, 50, 67, 85, 104)), (.12, .38, .42, 1.3, .24, (-100, -76, -54, -33, -11, 10, 32, 55, 77, 100)), (.38, .32, .85, 1.3, .26, (-84, -56, -28, 0, 27, 57, 84))):
        for i, a in enumerate(angles):
            d = lado(a); high = max(0, math.cos(math.radians(a))); size = (.8 + .34 * ((i * 7 + int(y * 50)) % 5) / 4) * (1 + (tall - 1) * (.6 + .4 * high)); turn = (1 if a > 0 else -1) * (1 if i % 3 else -1) # umas viram para fora, outras para dentro: fogo não é simétrico
            L.append(Lingua(at + d * r + V(0, y, 0), d * (1 - .25 * high) + V(0, back, .3 + .5 * high), d * .3 + V(0, -.95, .1), long * size, wide, (.17 + .07 * (i % 3)) * turn * (1 - .4 * high), .1 + .42 * (1 - high)))
    z, row = 10.0, 0
    while z > low: # a nuca: fileiras que caem para trás e levantam a ponta
        k = (z - low) / (10.0 - low)
        for i, x in enumerate(np.linspace(-.44, .44, 4 + row % 2)): L.append(Lingua((x * (.7 + .3 * k), .34 + .3 * k, z), (x * 1.1, 1, -.35 - .3 * (1 - k)), (x * .6, .5, 1), (1.05 + .3 * k) * fall * (.88 + .24 * ((i * 3 + row) % 4) / 3), .27, .3 * (1 if (i + row) % 2 else -1), .5))
        z -= .36; row += 1
    for s in (1, -1): # as mechas compridas dos dois lados do rosto, que descem até o ombro e viram para fora
        L += [Lingua((s * .5, .02, 9.4), (s * .5, .1, -1), (s, -.5, 0), 1.0 * fall, .2, -.24 * s, .12), Lingua((s * .5, .16, 9.7), (s * .85, .25, -.75), (s * .6, -.6, .3), 1.02 * fall, .23, -.28 * s, .3), Lingua((s * .46, .22, 9.1), (s * .6, .4, -.9), (s, -.3, .2), .86 * fall, .22, -.3 * s, .22)]
    return L
def massa(p): return smin(ellipsoid(p, (0, .3, 9.74), (.54, .52, .46)), ellipsoid(p, (0, .36, 9.1), (.44, .4, .62)), .12) # o volume por baixo das labaredas: não sobra buraco entre elas
def rosto(p):
    """O rosto pela imagem do dono: testa lisa, sobrancelha pesada em V, chaminhas na testa, focinho em quina e queixo comprido em V."""
    q = side(p); y = p[:, 1]; d = ellipsoid(p, SKULL, (.49, .6, .58)); d = smin(d, cone(p, (0, .06, 8.6), (0, .06, 9.3), .31, .34) + .012 * np.cos(np.arctan2(p[:, 0], -y) * 14), .08)
    d = smin(d, chain(q, [((.44, -.1, 9.44), .09), ((.41, -.2, 9.14), .085), ((.27, -.4, 8.83), .08), ((.12, -.55, 8.66), .075), ((0, -.58, 8.63), .08)], .02), .05); d = smin(d, cone(p, (0, -.16, 9.36), (0, -.42, 8.74), .43, .14), .08) # maxilar reto, em V
    d = smin(d, ellipsoid(p, (0, -.33, 9.76), (.44, .29, .27)), .06); d = smin(d, chain(p, [((0, -.42, 9.32), .22), ((0, -.5, 9.05), .19), ((0, -.55, 8.82), .11)], .05), .08) # testa alta e focinho
    d = smin(d, chain(q, [((.14, -.58, 9.31), .05), ((.29, -.5, 9.32), .06), ((.44, -.24, 9.42), .06)], .05), .07) # maçã do rosto
    d = smax(d, -fenda(q), .01); d = smin(d, chain(p, [((0, -.64, 9.5), .035), ((0, -.72, 9.34), .035), ((0, -.75, 9.14), .03), ((0, -.7, 8.94), .02)], .03), .09) # a quina no meio, no lugar do nariz comprido
    d = smin(d, chain(q, curve([((.02, -.69, 9.475), .045), ((.14, -.69, 9.54), .07), ((.31, -.59, 9.635), .085), ((.46, -.38, 9.71), .05), ((.55, -.24, 9.78), .01)], 11), .015), .02) # sobrancelha pesada, que tampa o alto do olho
    d = smin(d, chain(q, curve([((.1, -.69, 9.58), .035), ((.2, -.69, 9.64), .062), ((.275, -.66, 9.73), .045), ((.275, -.64, 9.85), .005)], 9), .012), .015); return smin(d, chain(q, curve([((.27, -.56, 9.85), .04), ((.37, -.51, 9.89), .075), ((.45, -.45, 10.0), .055), ((.44, -.44, 10.16), .005)], 9), .012), .015) # as chaminhas da testa
def pinta(P, hair, cor, C, skin=None): # cor de cada labareda: funda na raiz e na fresta, acesa na ponta e na beira
    D = np.stack([one(P) for one in hair]); o = np.argsort(D, 0)[:2]; near = np.take_along_axis(D, o, 0); t, e = np.zeros(len(P)), np.zeros(len(P))
    for i, one in enumerate(hair):
        on = o[0] == i
        if on.any(): _, t[on], e[on] = one.olha(P[on])
    gap = np.clip(1 - (near[1] - near[0]) / .05, 0, 1) * (t < .75); return np.where((near[0] < .035)[:, None], cor(t, np.clip(e, 0, 1), gap), C)
def cabeca():
    hair = juba(.76, 8.6, .8)
    ys = np.linspace(-1.2, .3, 301)
    def pele_(x, z, lift=0.): d = rosto(np.stack([np.full(301, x), ys, np.full(301, z)], 1)); return V(x, ys[np.argmax(d < 0)] - lift, z) # a pele vista de frente
    def f(p):
        q = side(p); d = rosto(p)
        flat = q * V(1, 1.9, 1); ear = chain(flat, curve([((.42, .0, 9.08), .06), ((.62, .04, 9.36), .16), ((.86, .08, 9.74), .11), ((1.1, .12, 10.2), .006)], 9), .03) / 1.5; d = smin(d, np.maximum(ear, -ellipsoid(q, (.74, -.12, 9.56), (.07, .1, .28), (0, 32, 0))), .03) # orelha em lâmina
        d = smin(d, chain(q, curve([((.46, .06, 9.5), .1), ((.53, .02, 9.1), .12), ((.55, .04, 8.76), .09), ((.66, .08, 8.38), .01)], 8), .03), .02) # mecha que desce na frente da orelha
        d = smin(d, np.maximum(massa(p), -.34 - p[:, 1] - .9 * np.maximum(0, 9.95 - p[:, 2])), .03)
        for one in hair: d = smin(d, one(p), .035)
        return d
    m, C = solid(f, (-1.62, -1.0, 7.95), (1.62, 2.2, 11.4), .024, 22500); P = np.array(m.P); q = side(P)
    C[fenda(q) < .008] = V(4, 0, 8) # olhos pretos
    parts, kind = [(m, C)], []; solto = lambda e, cor: (parts.append((e, np.tile(np.asarray(cor, float), (len(e.P), 1)))), kind.append((2, len(e.P))))
    for k, tint, fat in ((2, V(16, 10, 22), 0), (3, V(255, 26, 40), .008)): # globo preto com a brasa no meio e, por cima dele, o vermelho que só acende na chegada
        for s in (-1, 1): e = sculpt(lambda p: ellipsoid(p * V(s, 1, 1), EYE + V(0, .1 - fat, 0), (.15 + fat, .075, .05 + fat), (0, -24, 0)), (-.5, -.75, 9.2), (.5, -.3, 9.7), .011, 900 if k == 2 else 160); parts.append((e, brasa(np.array(e.P)) if k == 2 else np.tile(tint, (len(e.P), 1)))); kind.append((k, len(e.P)))
    C = pinta(P, hair, lambda t, e, gap: C * (.5 + .55 * t + .3 * e ** 4 * t)[:, None] * (1 - .5 * gap)[:, None], C); parts[0] = (m, C) # risco escuro onde uma mecha encosta na outra
    for x, z, w, h in FRENTE: # os furos: miolo preto deitado na pele e a beira roxa escura
        for s in ((-1, 1) if x else (1,)):
            us = np.linspace(0, TAU, 21); oval = lambda k, lift: [pele_(s * x + math.sin(u) * w * k, z + math.cos(u) * h * k, lift) for u in us]
            solto(tela([oval(k, .018) for k in (.02, .35, .7, 1.)], [[V(0, -1, 0)] * 21] * 4), V(6, 0, 12)); solto(vinco(oval(1.03, .012), .011, 1.), V(78, 24, 150))
    for pts, r, two in (([(0, 9.4), (0, 9.2), (0, 9.0), (0, 8.87)], .009, 0), ([(.045, 9.42), (.12, 9.33), (.085, 9.27), (.085, 9.14), (.05, 8.98), (.012, 8.88)], .008, 1), ([(.3, 9.17), (.285, 9.14)], .007, 1), ([(.2, 9.07), (.175, 9.05)], .007, 1), ([(.105, 9.0), (.06, 8.97)], .007, 1), ([(.41, 9.24), (.385, 9.22)], .007, 1), ([(.12, 9.345), (.23, 9.325), (.35, 9.39)], .008, 1)): # riscos escuros: a quina, a placa do focinho, a costura entre os furos e embaixo do olho
        Q = spline([V(x, 0, z) for x, z in pts], 13) if len(pts) > 2 else np.linspace(V(pts[0][0], 0, pts[0][1]), V(pts[1][0], 0, pts[1][1]), 4)
        for s in ((1, -1) if two else (1,)): solto(vinco([pele_(s * a[0], a[2], .001) for a in Q], r), V(46, 8, 100))
    rim = [(-.092, 9.655), (.092, 9.655), (.142, 9.83), (0, 9.965), (-.142, 9.83)]; mid = V(0, 0, 9.82) # a pedra de cinco lados: moldura escura, chanfro e a face clara
    ponto = lambda k, y: [V(x * k, y + .16 * max(0, z - 9.7), 9.82 + (z - 9.82) * k) for x, z in rim]; A, B, D, F = ponto(1.14, -.56), ponto(1.12, -.665), ponto(1., -.675), ponto(.74, -.715)
    for i in range(5):
        j = (i + 1) % 5; out = unit(V(rim[i][0] + rim[j][0], 0, rim[i][1] + rim[j][1] - 2 * 9.82))
        for G, n, cor in (([[A[i], A[j]], [B[i], B[j]]], out, V(40, 10, 96)), ([[B[i], B[j]], [D[i], D[j]]], V(0, -1, 0), V(40, 10, 96)), ([[D[i], D[j]], [F[i], F[j]]], unit(out + V(0, -.8, 0)), (V(116, 66, 196), V(150, 96, 226), V(196, 150, 250), V(214, 172, 255), V(136, 82, 214))[i])): solto(tela(G, [[n, n]] * 2), cor)
    solto(tela([[F[0], F[1]], [F[4], F[2]], [F[3], F[3]]], [[V(0, -1, 0)] * 2] * 3), V(172, 118, 240))
    m, C = join(*parts); P = np.array(m.P); fios = np.full(len(P), 9.); own = np.zeros(len(P)); at = len(parts[0][1])
    for one in hair: fios = np.minimum(fios, one(P))
    for k, n in kind: own[at:at + n] = k; at += n
    face = (P[:, 1] < -.2) & (P[:, 2] < 9.72); m.P = [tuple(v) for v in NECK + (P - NECK) * BIG]; return m, np.c_[C, np.where(own > 0, own, (fios < .02) & ~face)] # quarta coluna: 0 rosto, 1 cabelo, 2 olho preto, 3 olho aceso
SH, EL, WR = V(1.62, .02, 8.02), V(2.18, .08, 6.3), V(2.44, -.1, 4.95) # braço de cima
HOLD = V(.02, -.06, -.42) # do pulso até o meio do punho
def manga(S, E, top):
    axis = unit(E - S); L = np.linalg.norm(E - S)
    def f(p): # manga bufante, presa por um punho no cotovelo
        t = (p - S) @ axis / L; near = np.linalg.norm(p - S - np.outer(np.clip(t, 0, 1.02) * L, axis), axis=1); a = np.arctan2(p[:, 1] - S[1], (p - S) @ V(-axis[2], 0, axis[0])); wide = np.interp(t, [-.2, 0, .5, .8, .92, 1.0], [top, top, top * 1.02, top * 1.12, top * 1.02, top * .78])
        crease = np.clip(1 - np.abs(np.sin(a * 2 + 1.2 * np.sin(t * 3))) / .3, 0, 1) ** 1.5 * np.clip(t * 1.6, 0, 1); d = np.maximum(near - wide + .035 * crease, (t - 1.0) * L); d = smin(d, ellipsoid(p, S, (top, top, top)), .1)
        d = np.minimum(d, np.maximum(np.abs(near - top * .7) - .1, np.abs(t - 1.0) * L - .07) - .02); return np.minimum(d, cone(p, S, E, .34, .34))
    lo, hi = np.minimum(S, E) - V(top + .2, top + .2, .3), np.maximum(S, E) + V(top + .2, top + .2, top + .15); return solid(f, tuple(lo), tuple(hi), .036, 2300)
def ombreira():
    e, n = unit((.985, 0, -.17)), unit((.17, 0, .985)); O = V(1.74, .02, 8.66)
    arch = lambda s, y: -.36 * (np.abs(y) / .85) ** 2.2 - .1 * s * s # abraça o ombro
    def f(p): # base escura com moldura, curva por cima do ombro
        c = p - O; s, y = c @ e, c[:, 1]; h = c @ n - arch(s, y); edge = np.maximum(np.abs(s) - 1.0, np.abs(y) - .88)
        return np.minimum(np.maximum(edge, np.abs(h) - .06), np.maximum(np.maximum(edge, -.09 - edge), np.abs(h - .02) - .13)) - .015
    m, C = solid(f, (.6, -1.05, 7.95), (3.0, 1.1, 9.3), .03, 1500); P = np.array(m.P) - O; inner = np.maximum(np.abs(P @ e) - .9, np.abs(P[:, 1]) - .78) < 0; C[inner] = DEEP; parts = [(m, C)]
    for a in range(3):
        for b in range(4): # quadrados acolchoados, com o traço escuro entre eles
            G = []
            for u in (0, .1, .5, .9, 1):
                G.append([O + e * x + V(0, 1, 0) * y + n * (arch(x, y) + (.085 if u in (0, 1) or v in (0, 1) else .15)) for v in (0, .1, .5, .9, 1) for x, y in ((-.89 + (a + .03 + .94 * u) * .593, -.77 + (b + .03 + .94 * v) * .385),)])
            parts.append(plate(G, [[.08 if u in (0, 4) or v in (0, 4) else .52 + .05 * ((a + b) % 2) for v in range(5)] for u in range(5)], O - n * 2, .05, back=False))
    return join(*parts)
def antebraco(E, W, fist):
    grip = W + HOLD; axis = unit(W - E); L = np.linalg.norm(W - E)
    def f(p):
        t = (p - E) @ axis / L; d = cone(p, E, W, .34, .25); d = np.minimum(d, np.maximum(cone(p, E, W, .37, .28), np.abs(t - .93) * L - .1) - .015) # punho da luva
        if fist:
            d = smin(d, box(p, grip + V(.04, 0, .1), (.17, .27, .24), .1), .08)
            for k in range(4): # dedos fechados no cabo, que corre em Y
                y = grip[1] - .24 + k * .16; d = np.minimum(d, chain(p, [((grip[0] + .16, y, grip[2] + .12), .088), ((grip[0] + .1, y, grip[2] - .17), .084), ((grip[0] - .15, y, grip[2] - .17), .076), ((grip[0] - .19, y, grip[2] + .03), .06)], .03))
            return np.minimum(d, chain(p, [((grip[0] - .1, grip[1] - .22, grip[2] + .22), .1), ((grip[0] - .24, grip[1] - .3, grip[2] + .06), .075)], .03))
        d = smin(d, box(p, W + V(.03, -.02, -.32), (.12, .27, .28), .08), .1) # mão aberta, dedos soltos
        for k in range(4):
            y = W[1] - .25 + k * .155; long = (.5, .62, .6, .44)[k]; o = W + V(.03, 0, -.55); d = smin(d, chain(p, [((o[0], y, o[2]), .085), ((o[0] + .02, y + (k - 1.5) * .05, o[2] - long * .5), .08), ((o[0] - .1, y + (k - 1.5) * .07, o[2] - long), .055)], .02), .025)
        return smin(d, chain(p, [((W[0], W[1] - .2, W[2] - .14), .1), ((W[0] - .04, W[1] - .46, W[2] - .42), .085), ((W[0] - .1, W[1] - .5, W[2] - .7), .055)], .02), .04)
    lo, hi = np.minimum(E, W) - V(.6, .75, 1.35), np.maximum(E, W) + V(.6, .6, .45); return solid(f, tuple(lo), tuple(hi), .03, 2500)
HP, KN, AN = V(.58, 0, 4.95), V(.86, -.1, 2.8), V(.95, .06, .62)
def coxa(): # calça fofa: estufa até o joelho, onde é presa
    f = lambda p: smin(cone(p, HP, KN + V(0, 0, .15), .7, .74), ellipsoid(p, KN + V(0, .02, .06), (.8, .78, .66)), .12) + folds(p, 2.6, -.045) + folds(p, 4.8, -.02, -1.4)
    return solid(f, (-.35, -1.1, 2.0), (1.95, 1.1, 5.8), .042, 1900)
def canela():
    X = .92
    def f(p):
        x, y, z = p[:, 0] - X, p[:, 1] - .02, p[:, 2]; a = np.arctan2(y, x); r = np.hypot(x, y); d = smin(ellipsoid(p, KN + V(0, .02, 0), (.6, .58, .4)), cone(p, KN - V(0, 0, .2), (X, .02, 2.3), .47, .47), .1)
        d = np.minimum(d, np.maximum(np.abs(r - .48) - .07, np.abs(z - 2.28) - .1) - .03) # faixa embaixo do joelho
        k = np.clip((2.22 - z) / 1.08, 0, 1); wall = r - (.46 + .26 * k ** .8) - (.03 * np.sin(a * 6 + 1) + .02 * np.sin(a * 3)) * k; pleat = .03 * k * np.clip(1 - np.abs(np.sin(a * 3.5 + .6)) / .16, 0, 1) # uma barra só, que abre em sino, com poucos vincos
        d = np.minimum(d, np.maximum(np.maximum(wall + pleat, .46 - r - .5 * (1 - k)) * .85, np.maximum(z - 2.22, 1.14 + .03 * np.sin(a * 4) - z)))
        return np.minimum(d, cone(p, (X, .02, 2.1), AN, .37, .27)) # perna fina e lisa
    return solid(f, (.05, -.95, .3), (1.8, 1.0, 3.5), .034, 3000)
def pe():
    toe = curve([((.95, -.62, .25), .27), ((.96, -1.08, .2), .19), ((.97, -1.4, .27), .12), ((.97, -1.62, .46), .055), ((.97, -1.7, .62), .012)], 11)
    def f(p): # sapato de bico fino, um pouco virado para cima, com o cano em V
        d = smin(cone(p, AN + V(0, 0, .16), (.95, .02, .34), .28, .3), ellipsoid(p, (.95, -.38, .26), (.34, .64, .27)), .12); d = smin(d, chain(p, toe, .05), .09); d = smin(d, ellipsoid(p, (.95, .26, .28), (.3, .28, .27)), .07)
        top = .74 - .34 * np.clip((-p[:, 1] - .1) / .42, 0, 1); d = d - .035 * np.clip((top - p[:, 2]) / .03, 0, 1) * (p[:, 2] < 1)
        P = np.clip(p[:, 1], -.98, .24); sole = np.hypot(p[:, 0] - .95, p[:, 1] - P) - .35 + .1 * np.clip((-p[:, 1] - .5) / .5, 0, 1); return np.maximum(np.minimum(d, np.maximum(sole, np.abs(p[:, 2] - .06) - .06) - .02), -p[:, 2])
    return solid(f, (.4, -1.9, -.08), (1.5, .75, 1.1), .03, 1500)

# ---------------------------------------------------------------- asas e lâmina
def asa_alta():
    """Asa de demônio: uma pele só, com borda grossa, barra em ondas e escamas na frente."""
    line = lambda pts, v: np.array([np.interp(v, np.linspace(0, 1, len(pts)), [p[k] for p in pts]) for k in range(3)]); bend = lambda pts, n: [a for a, _ in curve([(p, .1) for p in pts], n)]
    outer = bend([(2.15, 1.3, 11.1), (3.0, 1.5, 10.5), (4.1, 1.8, 9.2), (4.75, 2.05, 7.2), (4.95, 2.15, 5.4), (4.72, 2.1, 3.6)], 25); inner = bend([(2.12, 1.28, 11.0), (1.95, 1.2, 10.2), (1.4, 1.02, 9.2), (.75, .85, 8.1), (1.3, 1.0, 7.1), (2.5, 1.35, 6.2), (3.7, 1.75, 4.9), (4.66, 2.08, 3.7)], 25)
    def at(u, v): # u = da borda de dentro à de fora, v = do alto à ponta
        a, b = line(inner, v), line(outer, v); low = np.clip((v - .5) / .12, 0, 1) * np.clip((1 - v) / .06, 0, 1); a = a + (b - a) * low * .2 * (1 - abs(math.sin((v - .5) * math.pi * 10))) ** 1.4 # pontas da barra
        return a + (b - a) * u + V(0, .34 * math.sin(math.pi * u) * math.sin(math.pi * min(1, v * 1.1)) ** .7, 0)
    us, vs = np.linspace(0, 1, 11), np.linspace(0, 1, 54); G = [[at(u, v) for u in us] for v in vs]; K = [[.62 - .14 * math.sin(math.pi * u) + .05 * math.sin(v * 31 + u * 9) for u in us] for v in vs]; parts = [plate(G, K, (2.4, 6, 7.5), .07, shade=.06)]
    tip = outer[0]; bones = [chainp for chainp in [[(V(*W1), .3), (V(1.4, 1.05, 9.2), .24), (V(1.95, 1.22, 10.3), .22), (V(*tip) + V(0, 0, .0), .2)]]] # braço da asa: acaba na ponta, onde fica o cabo da katana
    bones.append([(p, .2 - .13 * i / 24) for i, p in enumerate(outer)])
    f = lambda p: reduce_min([chain(p, b, .03) for b in bones]); parts.append(solid(f, (.1, .3, 2.6), (5.9, 2.7, 13.1), .06, 4200))
    rng = np.random.RandomState(7)
    for j, v in enumerate(np.linspace(.07, .9, 22)): # escamas na face da frente, em fileiras que se cobrem
        for i in range(7):
            if v > .55 and i < 1: continue
            u = min(.93, (i + .45 + .5 * (j % 2) + rng.uniform(-.08, .08)) / 7.4); o = at(u, v + rng.uniform(-.012, .012)); d = at(min(1, u + .02), v) - o; e = at(u, v + .02) - o; n = np.cross(d, e); n = unit(n if n[1] < 0 else -n); one, _ = plume(o + n * .02, unit(at(u, min(1, v + .05)) - o) * .5 + V(rng.uniform(-.1, .1), 0, -.8) + n * .16, n, rng.uniform(.66, .78), rng.uniform(.44, .52) * min(1., .55 + 1.6 * math.sin(math.pi * v)), .0, .035, (.7, 1, .95, .6), tone=-.3, rows=4, barbs=False); k = np.tile([.0, .5, .6, .5, .0], (4, 1)) + rng.uniform(-.06, .06); k[-1] = .0; k[2, [1, 3]] = .36; k[0] = .16; parts.append((one, ramp(np.concatenate([k.ravel(), k.ravel()])))) # traço escuro em volta
    asa_alta.skin = (len(parts[0][0].P), len(parts[1][0].P)); return join(*parts)
def reduce_min(ds):
    d = ds[0]
    for e in ds[1:]: d = np.minimum(d, e)
    return d
def katana(fat, thick, tint, short): # lâmina de katana feita de energia: comprida, fina, um fio só e a curva leve para cima. O cabo passa pela origem e a ponta corre para -Y
    ts = np.linspace(0, 1, 49); body = np.clip(ts / .03, 0, 1) ** .5; tip = np.clip((1 - ts) / .11, 0, 1); mid = .62 * ts ** 2; y = -.58 - (5.78 - short) * ts; m = Mesh(); C = []
    up = .115 * fat * body * tip ** .35; dn = (.2 + .012 * np.sin(ts * 60)) * fat * body * tip ** .9 # costas retas, fio que sobe até a ponta
    rim = [(.35, 1.), (1, .55), (.8, 0), (.45, -.6), (0, -1.)]
    for s in (1, -1):
        G = np.array([[(s * thick * w * min(b_, .15 + e_), y[i], mid[i] + (up[i] if u > 0 else dn[i]) * u) for w, u in rim] for i, (b_, e_) in enumerate(zip(body, tip))]); N = np.cross(np.gradient(G, axis=0), np.gradient(G, axis=1)); L = np.linalg.norm(N, axis=2, keepdims=True); N = np.where(L > 1e-9, N / np.maximum(L, 1e-9), V(s, 0, 0)); N *= np.where(N[..., :1] * s < 0, -1, 1); q, n, T = G.reshape(-1, 3), N.reshape(-1, 3), []
        for i in range(len(ts) - 1):
            for j in range(4):
                p = i * 5 + j
                for t in ((p, p + 1, p + 6), (p, p + 6, p + 5)):
                    o = np.cross(q[t[1]] - q[t[0]], q[t[2]] - q[t[0]])
                    if np.linalg.norm(o) > 1e-9: T.append(t if o[0] * s > 0 else (t[0], t[2], t[1]))
        m.add(q, n, T, "base"); k = np.repeat(ts, 5)[:, None]; C.append(np.array(tint[0], float) * (1 - k) + np.array(tint[1], float) * k)
    return m, np.concatenate(C)
def lamina(): return katana(1.5, .1, ((168, 20, 236), (214, 60, 255)), -.06) # o brilho de fora
def nucleo(): return katana(.86, .115, ((255, 214, 255), (255, 244, 255)), .1) # o aço de luz, quase branco
def cabo():
    rays = [(math.tau * i / 10 + .1, (.62, .4)[i % 2]) for i in range(10)] # guarda em estrela: dez pontas de luz, longas e curtas
    def f(p):
        r = np.hypot(p[:, 0], p[:, 2]); a = np.arctan2(p[:, 0], p[:, 2]); d = np.maximum(r - .1 - .014 * np.sin(p[:, 1] * 30 + a * 2) * np.sin(p[:, 1] * 30 - a * 2), np.maximum(-.5 - p[:, 1], p[:, 1] - 1.25)); d = np.minimum(d, np.maximum(r - .125, np.abs(p[:, 1] - 1.27) - .07))
        for w, long in rays: d = smin(d, cone(p, (0, -.52, 0), (math.sin(w) * long, -.52 - .16 * long, math.cos(w) * long), .12, .008), .03)
        return np.minimum(d, ellipsoid(p, (0, -.54, 0), (.2, .1, .2)))
    return solid(f, (-.8, -.9, -.8), (.8, 1.5, .8), .024, 1700)

CHEST = V(0, 0, 5.6)
PARTS = [("Tronco", tronco, CHEST, None), ("Cabeca", cabeca, V(0, .08, 8.75), "Tronco"), ("Ombro", ombreira, V(1.0, .02, 8.75), "Tronco"), ("Braco", lambda: manga(SH, EL, .56), SH, "Tronco"),
    ("EMao", lambda: antebraco(EL, WR, True), EL, "Braco"), ("DMao", lambda: antebraco(EL, WR, True), EL, "Braco"),
    ("Aba", aba(1, 64), cintura(33), "Tronco"), ("Lado", aba(56, 124), cintura(90), "Tronco"), ("Rabo", aba(116, 179), cintura(147), "Tronco"),
    ("Coxa", coxa, HP, "Tronco"), ("Canela", canela, KN, "Coxa"), ("Garra", pe, AN, "Canela"), ("AsaAlta", asa_alta, W1, "Tronco"), ("Raio", lamina, V(0, 0, 0), None), ("Nucleo", nucleo, V(0, 0, 0), None), ("Cabo", cabo, V(0, 0, 0), None)]
PAIRS = {"Aba", "Lado", "Rabo", "Ombro", "Braco", "Coxa", "Canela", "Garra", "AsaAlta"} # esculpidos de um lado e espelhados
DIM = [1.] # a luz do Blender é mais forte que a do jogo: a foto usa a tinta mais escura
SKIN = {n: (liso, .012, .05) for n in ("Tronco", "Cabeca", "Ombro", "Braco", "Coxa", "Canela", "Garra", "Aba", "Lado", "Rabo", "AsaAlta")} | {"Cabo": (aco, .02, .14)} # o corpo é de luz: liso, sem ruga nem trama
SLIM = V(.97, .97, 1) # largura do corpo, na mesma altura. A cabeça e as asas não mudam: só acompanham o corpo
def magro(name, P, N, joint):
    P, N, J = np.array(P, float), np.array(N, float), np.array(joint, float)
    if name in ("Cabeca", "Raio", "Nucleo", "Cabo"): return P, N, J
    if name == "AsaAlta": d = J * SLIM - J; return P + d, N, J + d
    k = np.repeat(SLIM[None], len(P), 0)
    if name == "Tronco": k = k * np.column_stack([1 - w * np.exp(-((P[:, 2] - 6.15) / .75) ** 2) + c * np.exp(-((P[:, 2] - 7.75) / .9) ** 2) for w, c in ((.03, .06), (.02, .03), (0, 0))]) # peito largo, cintura só um pouco mais fina
    N = N / k; return P * k, N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9), J * SLIM
class Perna:
    """Alonga as pernas de uma escultura pronta: estica do tornozelo ao quadril, afina em volta do osso e sobe o resto do corpo. O pé não muda."""
    def __init__(self, hip, knee, ankle, longa, magra, cima): self.h, self.k, self.a, self.longa, self.magra, self.cima = hip, knee, ankle, longa, magra, cima; self.fator = 1 + longa / (hip[2] - ankle[2])
    def junta(self, J, tipo=None): return J if tipo == "pe" else V(J[0], J[1], self.a[2] + (J[2] - self.a[2]) * self.fator) if tipo == "canela" else J + V(0, 0, self.longa)
    def estica(self, P, N, canela):
        z, zs = P[:, 2], [self.a[2], self.k[2], self.h[2]]; cx, cy = [np.interp(z, zs, [self.a[i], self.k[i], self.h[i]]) for i in (0, 1)]
        if canela: u = np.clip((z - self.a[2] - .15) / .5, 0, 1); fat = 1 - (1 - self.magra) * u * u * (3 - 2 * u)
        else: fat = self.magra + (self.cima - self.magra) * np.clip((z - self.h[2] + .65) / .9, 0, 1) # no quadril continua largo, por dentro da saia
        Q = np.stack([cx + (P[:, 0] - cx) * fat, cy + (P[:, 1] - cy) * fat, self.a[2] + (z - self.a[2]) * np.where(z > self.a[2], self.fator, 1)], 1); M = N / np.stack([fat, fat, np.full(len(z), self.fator)], 1)
        return Q, M / np.maximum(np.linalg.norm(M, axis=1, keepdims=True), 1e-9)
PERNA = Perna(HP * SLIM, KN * SLIM, AN * SLIM, 1.2, .9, 1.) # pernas mais compridas, a pedido do dono
def alta(name, got): # peça pronta -> peça no corpo de pernas compridas
    P, N, T, G, C, hair, J = got
    if name in ("Raio", "Nucleo", "Cabo", "Garra"): return got
    P, N = np.array(P, float), np.array(N, float); P, N = PERNA.estica(P, N, name == "Canela") if name in ("Coxa", "Canela") else (P + V(0, 0, PERNA.longa), N)
    return [tuple(v) for v in P], [tuple(v) for v in N], T, G, C, hair, PERNA.junta(np.array(J, float), "canela" if name == "Canela" else None)
GLOW = V(22, 4, 56), V(72, 26, 146), V(112, 50, 200), V(140, 76, 230), V(174, 116, 252) # corpo de energia: da dobra mais funda à quina acesa
def acesa(name, P, N, C): # no jogo o material é Neon, que não recebe luz: o volume fica pintado aqui
    N = np.array(N, float); k = C.max(1); lo, hi = np.percentile(k, (3, 97)); k = np.clip((k - lo) / max(1., hi - lo), 0, 1)
    k = .08 + .6 * k + .13 * k ** 5 + .06 * N[:, 2] - .04 * N[:, 1]; k = .5 + (k - .5) * .95 if name == "Cabeca" else .46 + (k - .5) * 1.3 # traço mais fundo nas dobras
    if name == "Cabeca": # maxilar mais fundo dos lados e por baixo, e o pescoço na sombra: o rosto se destaca do peito
        Q = np.array(P, float); down = Q[:, 2] < 9.75; k = k - (.34 * np.clip((np.abs(N[:, 0]) - .5) / .4, 0, 1) + .4 * np.clip((-N[:, 2] - .15) / .5, 0, 1)) * (down & (Q[:, 1] < .1)); neck = np.clip((Q[:, 1] + .46) / .06, 0, 1) * np.clip((8.92 - Q[:, 2]) / .1, 0, 1) * (np.abs(Q[:, 0]) < .42); k = k * (1 - .85 * neck)
    if name == "AsaAlta": # mesma tinta do corpo; as escamas com o traço escuro em volta, a borda e os ossos mais acesos
        a, b = asa_alta.skin; at = np.arange(len(k)); bone = (at >= a) & (at < a + b); k = np.where(bone, .3 + .45 * k, np.where(at < a, .34 + .3 * k, .02 + .62 * np.clip(C.max(1) / 200, 0, 1)))
    if name == "Tronco": k = np.where(np.array(P)[:, 2] > 8.8, 0, k) # o alto do pescoço fica dentro da cabeça e aparece no fundo do rasgo do rosto
    if name in ("Coxa", "Canela"): # em volta do joelho as duas peças têm a mesma tinta: a emenda não aparece
        P = np.array(P); w = np.clip((P[:, 2] - 2.4) / .12, 0, 1) if name == "Canela" else np.clip((KN[2] + 1.5 - P[:, 2]) / 1.1, 0, 1); k = k + (.56 + .16 * N[:, 2] - .05 * N[:, 1] - k) * w * .85
    k = np.clip(k, 0, 1); tint = np.stack([np.interp(k, (0, .28, .56, .8, 1), [c[j] for c in GLOW]) for j in range(3)], 1)
    P = np.array(P, float); Q = P + .22 * np.stack([noise(P * 2.3 + a) for a in (3, 17, 41)], 1); size = 1.9 if name == "Cabeca" else 1.15 # nuvens roxas de beira macia sob a pele de luz, como no desenho
    fog = .62 * noise(Q * size + 9) + .38 * noise(Q * size * 2.4 + 23); dark = np.clip((fog - .04) / .2, 0, 1); lit = np.clip((-fog - .12) / .25, 0, 1); tint = tint * (1 - dark[:, None] * V(.14, .22, .02))
    return tint + (V(204, 150, 255) - tint) * (.3 * lit * np.clip((k - .4) / .3, 0, 1))[:, None]
def make(i): reset(); m, C = PARTS[i][1](); hair = C[:, 3] if C.shape[1] > 3 else None; raw = C[:, :3]; C = raw if PARTS[i][0] in ("Raio", "Nucleo") else surface_(m, raw, *SKIN.get(PARTS[i][0], (liso, .012, .05))); C = C if hair is None else np.where(hair[:, None] > 1, raw, C); C = C if PARTS[i][0] in ("Raio", "Nucleo") else np.where((np.zeros(len(C)) if hair is None else hair)[:, None] > 1, C, acesa(PARTS[i][0], m.P, m.N, C)); C = C if PARTS[i][0] != "Cabeca" else C + (V(6, 0, 12) - C) * np.clip((20 - raw.max(1)) / 7, 0, 1)[:, None]; P, N, J = magro(PARTS[i][0], m.P, m.N, PARTS[i][2]); return [tuple(v) for v in P], [tuple(v) for v in N], m.T, m.G, C, hair, J
def main():
    out = []; order = sorted(range(len(PARTS)), key=lambda i: -(PARTS[i][0] in ("Tronco", "Cabeca", "AsaAlta", "Raio"))); cache = os.environ.get("VIGIA_CACHE") # pasta com peças prontas (parte.pk): refaz só o que não estiver lá
    if cache: done = [pickle.load(open(os.path.join(cache, p[0] + ".pk"), "rb")) if os.path.exists(os.path.join(cache, p[0] + ".pk")) else make(i) for i, p in enumerate(PARTS)]
    else: done = Pool(4).map(make, order, 1); done = [done[order.index(i)] for i in range(len(PARTS))]
    done = [alta(p[0], d) for p, d in zip(PARTS, done)]
    paint = {"base": (255, 255, 255)}
    parts = []
    for (name, _, _, parent), (P, N, T, G, C, hair, joint) in zip(PARTS, done): # o cabelo vira peça própria: no jogo, a imagem dele é de fios
        if hair is None: parts.append((name, joint, parent, P, N, T, G, C)); continue
        own = np.array([np.median(hair[list(t)]) for t in T])
        for piece, up_, keep in ((name, parent, own == 0), ("Cabelo", name, own == 1), ("Olhos", name, own == 2), ("Glow", name, own == 3)):
            F = np.array(T)[keep]; used, inv = np.unique(F, return_inverse=True); parts.append((piece, joint, up_, [P[i] for i in used], [N[i] for i in used], [tuple(t) for t in inv.reshape(-1, 3)], [G[i] for i in np.where(keep)[0]], C[used]))
    for name, joint, parent, P, N, T, G, C in parts:
        m = Mesh(); m.P, m.N, m.T, m.G = P, N, T, G; table = {key(p): c / 255 for p, c in zip(P, C)}; white = lambda p, n, g, t=table: t[key(p)] * DIM[0]
        swap = lambda p, n, g, t=table: t[key(V(-p[0], p[1], p[2]))] * DIM[0]
        if name in PAIRS or "Mao" in name:
            up = lambda s: s + parent if parent in PAIRS else parent; base = name.lstrip("ED") if "Mao" in name else name
            if name in PAIRS or name[0] == "E": out.append(("E" + base, m, paint, white, joint, up("E")))
            if name in PAIRS or name[0] == "D": out.append(("D" + base, mirror(m), paint, swap, joint * V(-1, 1, 1), up("D")))
        else: out.append((name, m, paint, white, joint, parent))
    export("Vigia", out, sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2:
        DIM[0] = .55; reset(); byname = {o[0]: o for o in out}; world = {}
        turn = {"EBraco": (0, -72, 0), "EMao": (0, -4, 90), "DBraco": (0, 24, 0), "DMao": (0, 6, 0)} # a pose da folha
        def place(n):
            if n not in world:
                o = byname[n]; M = np.eye(4); M[:3, :3] = rot(*turn.get(n, (0, 0, 0))); M[:3, 3] = o[4] - M[:3, :3] @ o[4]; world[n] = (place(o[5]) if o[5] else np.eye(4)) @ M
            return world[n]
        put = [(o[1], o[2], o[3], place(o[0])) for o in out if o[0] not in ("Raio", "Nucleo", "Cabo")]
        for hand, at, aim, b in [(h, ((WR + HOLD) * SLIM + V(0, 0, PERNA.longa)) * V(s, 1, 1), t, byname[n]) for h, s, t in (("EMao", 1, (0, 0, 0)), ("DMao", -1, (42, 0, -30))) for n in ("Raio", "Nucleo", "Cabo")]: M = np.eye(4); M[:3, :3] = rot(*aim); M[:3, 3] = at; put.append((b[1], b[2], b[3], place(hand) @ M))
        view = sys.argv[3] if len(sys.argv) > 3 else "frente"; cam = {"frente": ((0, -34, 8), (0, 0, 7), 58), "costas": ((-5, 34, 9), (0, 0, 7), 58), "lado": ((-34, -3, 8), (0, 0, 6.8), 62), "tres": ((13, -26, 12.7), (0, 0, 6.6), 58), "rosto": ((0, -7, 10.9), (0, 0, 10.95), 58), "perfil": ((-5.4, -4.6, 11.4), (0, -.3, 10.95), 58)}[view]
        photo(put, sys.argv[2], *cam, (1300, 1000))
if __name__ == "__main__": main()
