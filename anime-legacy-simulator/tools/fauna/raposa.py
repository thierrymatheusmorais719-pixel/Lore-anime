"""Boss Enko, a Raposa das Nove Chamas, desenho próprio do jogo: agachada para o bote, peito largo, braços abertos com o cotovelo alto, mãos grandes de
garras claras, sobrancelha pesada que corre até a orelha, mancha preta em volta dos olhos, juba creme no peito e nove caudas em forma de chama
que clareiam até a ponta creme. O pelo é relevo: mechas esculpidas na silhueta, e por dentro a normal e a tinta desenham os tufos.

Uso: python raposa.py pasta_saida [foto.png]      Frente em -Y, patas em Z = 0.
"""
import re
import sys
from sculpt import *
from bichos import move, mirror, cut, thin, grad

W3 = (255, 255, 255)
RAMP = {"base": ((186, 84, 28), (254, 150, 62), (255, 206, 130)), "mane": ((188, 98, 34), (252, 170, 80), (255, 216, 142)), "dark": ((14, 12, 16), (40, 36, 42), (84, 78, 88)), "inner": ((14, 12, 16), (40, 36, 42), (84, 78, 88)), "deep": ((120, 48, 22), (156, 68, 32), (186, 92, 48))} # fundo, meio e alto do pelo
C = {"claw": (226, 222, 212), "root": (96, 72, 60), "tooth": (240, 230, 206), "gum": (112, 34, 40), "nose": (22, 18, 22), "mouth": (70, 18, 26), "tongue": (176, 62, 70), "haze": (84, 90, 98), "white": (222, 226, 226), "iris": (204, 18, 26), "warm": (232, 52, 42), "rim": (92, 4, 16), "pupil": (24, 12, 20), "spark": (255, 250, 232)}
unit = lambda v: np.array(v, float) / max(1e-9, np.linalg.norm(v))
key = lambda p: tuple(np.round(p, 3))
def lerp(a, b, t): return np.array(a, float) + (np.array(b, float) - np.array(a, float)) * t

def step(x, a, b): k = min(1, max(0, (x - a) / (b - a))); return k * k * (3 - 2 * k)


# ---------------------------------------------------------------- pelo
def wool(p): # ruído suave de -1 a 1
    p = np.asarray(p, float); i = np.floor(p); f = p - i; f = f * f * (3 - 2 * f); s = 0
    for c in np.ndindex(2, 2, 2): h = np.sin((i + c) @ V(127.1, 311.7, 74.7)) * 43758.5453; s = s + (h - np.floor(h)) * np.prod(np.where(c, f, 1 - f), axis=1)
    return s * 2 - 1
def pelo3(q): # q = (ao longo do pelo, dois eixos de través): fileiras de tufos que nascem baixos e terminam altos, de ponta rasgada
    a, b, c = np.asarray(q, float).T * .62; big = wool(np.column_stack([b * .75, c * .75, a * .2])); lock = wool(np.column_stack([b * 1.7, c * 1.7, a * .42]) + 5); t = np.mod(a * .36 + .9 * lock + .7 * big, 1)
    return .5 * np.where(t < .8, t / .8, (1 - t) / .2) + .3 * lock + .2 * big 
def relief(Q, B, N, amp): # B = os três eixos de Q no espaço (n, 3, 3). Devolve a normal com o relevo e a altura do tufo
    e = .06; h = pelo3(Q); g = np.stack([(pelo3(Q + e * np.eye(3)[k]) - h) / e for k in range(3)], 1); G = np.einsum("nk,nkj->nj", g, B); G -= N * (G * N).sum(1)[:, None]; L = np.linalg.norm(G, axis=1, keepdims=True); G *= np.minimum(1, 1.6 / np.maximum(L, 1e-9))
    N = N - G * amp; return N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9), h
SMOOTH = {"tooth", "gum", "claw", "root", "nose", "mouth", "tongue", "white", "iris", "warm", "rim", "pupil", "spark"}
def dress(m, f, flow, amp=.3, calm=None): # f = a forma (sombra das dobras), flow = para onde o pelo corre
    P, N = np.array(m.P, float), np.array(m.N, float); F = unit(flow); A = unit(np.cross(F, V(.31, .2, .93))); B = np.stack([F, A, np.cross(F, A)]); k = np.full(len(P), amp)
    for t, g in zip(m.T, m.G):
        if g in SMOOTH: k[list(t)] = 0
        elif g in ("dark", "inner"): k[list(t)] = np.minimum(k[list(t)], amp * .6)
    if calm is not None: k = k * calm(P)
    M, h = relief(P @ B.T, np.repeat(B[None], len(P), 0), N, k[:, None]); ao = 0; g0 = np.maximum(f(P + N * .1) / .1, .35)
    for d, w in ((.5, .35), (1.3, .35), (2.8, .3)): ao = ao + w * np.clip(f(P + N * d) / (d * np.minimum(g0, 1)), 0, 1)
    m.K = np.clip(.5 + .25 * N[:, 2] + .17 * h * np.minimum(1, k / max(amp, 1e-9) + .25), 0, 1); m.A = np.clip(ao, 0, 1); M = M * .82 + V(0, -.05, .26); m.N = list(M / np.linalg.norm(M, axis=1, keepdims=True)); return m # um pouco de luz do céu até por baixo
def tint(g, k, a): # cor do ponto: rampa do pelo, escurecida nas dobras
    r = RAMP.get(g); c = np.array(C[g], float) * (.72 + .5 * k) if r is None else lerp(r[0], r[1], min(1, k * 2)) if k < .5 else lerp(r[1], r[2], k * 2 - 1)
    return c * (.4 + .6 * a) * V(1, 1 - .1 * (1 - a), 1 + .1 * (1 - a)) # dobras fundas e meio arroxeadas
def tones(P, N): # a pele não é de uma cor só: o alto puxa para o pêssego, o baixo para o ferrugem, com manchas largas e miúdas
    big, mid, tiny = wool(P * .23 + 3), wool(P * .7 + 11), wool(P * 2.3 + 7); sky = np.clip(N[:, 2] * .55 + .3 + .4 * big, 0, 1)[:, None]; rust = np.clip(-N[:, 2] * .5 + .12 + .5 * mid, 0, 1)[:, None]
    return (1 + sky * V(.03, .05, .3)) * (1 - rust * V(.07, .12, .22)) * (1 + .05 * tiny + .05 * mid)[:, None]
def piece(name, m, joint=(0, 0, 0), parent=None, color=None): # malha em coordenadas do bicho -> peça com a junta na origem
    j = V(*joint); move(m, j); K, A = getattr(m, "K", np.full(len(m.P), .55)), getattr(m, "A", np.ones(len(m.P))); T = {key(p): (k, a, q) for p, k, a, q in zip(m.P, K, A, tones(np.array(m.P, float) + j, np.array(m.N, float)))}
    def sh(p, n, g): k, a, q = T[key(p)]; return np.clip(tint(g, k, a) * (q if g in ("base", "mane") else 1) if color is None else color(p, k, a), 0, 255) / 255
    return (name, m, {g: W3 for g in set(m.G)}, sh, j, parent)
def only(m, f): # troca o grupo de tudo
    m.G = [f] * len(m.G); return m
def horn(pts, group, step=.13, n=110, root=None): # garra ou presa: cones em fila que afinam
    pts = [(np.array(p, float), r) for p, r in pts]; f = lambda p: near([cone(p, a, b, ra, rb) for (a, ra), (b, rb) in zip(pts, pts[1:])]); L = np.array([p for p, _ in pts]); w = max(r for _, r in pts) + .3
    m = only(sculpt(f, L.min(0) - w, L.max(0) + w, step, n), group)
    if root: a, b = pts[0][0], unit(pts[-1][0] - pts[0][0]); cut(m, lambda P: (P - a) @ b - root, "root", (group,))
    P = np.array(m.P); t = (P - pts[0][0]) @ unit(pts[-1][0] - pts[0][0]); m.K = np.clip(.35 + .5 * t / max(t.max(), 1e-9), 0, 1); m.A = np.ones(len(P)); return m
def near(ds):
    d = ds[0]
    for e in ds[1:]: d = smin(d, e, .12)
    return d
def merge_all(ms):
    o = Mesh(); K, A = [], []
    for m in ms: o.merge(m); K.append(m.K); A.append(m.A)
    o.K, o.A = np.concatenate(K), np.concatenate(A); return o
def flip(m): q = mirror(m); q.K, q.A = m.K, m.A; return q

# ---------------------------------------------------------------- mechas soltas: lâminas finas e curvas, de ponta clara
def skin_n(f, p, e=.05): # para onde a pele aponta
    p = np.asarray(p, float); g = np.stack([f(p + e * np.eye(3)[k]) - f(p - e * np.eye(3)[k]) for k in range(3)], 1); return g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)
def stick(f, p): # leva os pontos até a pele
    p = np.array(p, float)
    for _ in range(12): p = p - skin_n(f, p) * f(p)[:, None] * .8
    return p
def locks(f, spots, flow, long, w, up, seed=0, far=.25): # spots = de onde nascem; flow = para onde deitam (um só ou um por ponto)
    g = np.random.RandomState(seed); b = stick(f, spots); n = skin_n(f, b); F = np.broadcast_to(np.asarray(flow, float), b.shape) + g.normal(0, .16, b.shape); F = F - n * (F * n).sum(1)[:, None]; F /= np.maximum(np.linalg.norm(F, axis=1, keepdims=True), 1e-9)
    k = g.uniform(.7, 1.3, len(b)); L, W = long * k, w * (.55 + .45 * k); X = np.cross(F, n); bend = g.uniform(-far, far, len(b)); m = Mesh(); P, N, T, K = [], [], [], []
    mid = stick(f, b + F * (L * .55)[:, None]) ; end = stick(f, b + F * L[:, None]); nm, ne = skin_n(f, mid), skin_n(f, end)
    for i in range(len(b)):
        s, q = X[i] * W[i], len(P); c = X[i] * bend[i] * L[i]; root, half, tip = b[i] - n[i] * .16, mid[i] + c * .3 + nm[i] * up * .22, end[i] + c + ne[i] * up
        P += [root - s * .8, root + n[i] * W[i] * .5, root + s * .8, half - s * .78 - nm[i] * .08, half + nm[i] * W[i] * .42, half + s * .78 - nm[i] * .08, tip]
        x = X[i]; N += [unit(v) for v in (n[i] - x * .5, n[i], n[i] + x * .5, nm[i] - x * .5, nm[i], nm[i] + x * .5, ne[i] + F[i] * .3)]; K += [.44, .5, .44, .5, .64, .5, .92]
        P += [root - s * .8, root + s * .8, half - s * .78 - nm[i] * .08, half + s * .78 - nm[i] * .08, tip]; N += [unit(-n[i] * .6 - F[i] * .2 + V(0, 0, .5))] * 5; K += [.2, .2, .32, .32, .7] # lado de baixo com a sua própria luz
        for a, o in [(a, n[i]) for a in ((0, 1, 4), (0, 4, 3), (1, 2, 5), (1, 5, 4), (3, 4, 6), (4, 5, 6))] + [(a, -n[i]) for a in ((7, 9, 10), (7, 10, 8), (9, 11, 10))]:
            v = [np.array(P[q + j]) for j in a]; T.append(tuple(q + j for j in (a if np.cross(v[1] - v[0], v[2] - v[0]) @ o > 0 else (a[0], a[2], a[1]))))
    N = np.array(N) * .82 + V(0, -.05, .26); m.add(np.array(P), N / np.linalg.norm(N, axis=1, keepdims=True), T, "base"); m.K, m.A = np.array(K), np.full(len(P), .94); return m
def coat(f, lo, hi, n, ok, flow, long, w, up, seed): # espalha n mechas na pele, sem amontoar
    g = np.random.RandomState(seed); p = stick(f, g.uniform(lo, hi, (n * 14, 3))); p = p[(np.abs(f(p)) < .05) & ok(p)]; keep = []
    for q in p:
        if len(keep) < n and all(np.linalg.norm(q - k) > w * 2.3 for k in keep): keep.append(q)
    return locks(f, np.array(keep), flow, long, w, up, seed)

# ---------------------------------------------------------------- tronco
NO, NECK = V(0, -9.5, 19.4), V(0, -17.2, 21.2); NA = unit(NECK - NO); NN = unit(V(0, NA[1], -1) - NA * (V(0, NA[1], -1) @ NA)) # eixo do pescoço e o lado de baixo dele
def trunk(p):
    d = ellipsoid(p, (0, -5.6, 17.4), (7.2, 8, 6.9), (-8, 0, 0)); d = smin(d, ellipsoid(p, (0, 5.5, 17.6), (5.5, 10.5, 5)), 4); d = smin(d, ellipsoid(p, (0, 14.4, 17.4), (5.6, 6.6, 5.9)), 3.4) # peito, barriga funda, quadril
    d = smin(d, cone(p, NO, NECK, 5.6, 4.1), 2.6)
    for s in (-1, 1):
        d = smin(d, ellipsoid(p, (s * 6.4, -7, 18.6), (4.3, 5.2, 5.4), (0, s * 14, 0)), 1.8); d = smin(d, ellipsoid(p, (s * 3.5, -3.6, 23), (1.9, 5.4, 1.7), (8, 0, s * -9)), 1.5) # ombro e omoplata
        d = smin(d, ellipsoid(p, (s * 5.1, 13.4, 16.4), (3.3, 5.4, 5.2), (12, 0, 0)), 1.8)
    d = smin(d, chain_([(0, -9, 24), (0, 2, 22.6), (0, 13, 23)], .8, p), 1.6); return smin(d, cone(p, (0, 16.5, 19.8), (0, 20.6, 21.2), 3.4, 2.2), 1.8) # espinha e de onde saem as caudas
def chain_(pts, r, p): return near([cone(p, V(*a), V(*b), r, r) for a, b in zip(pts, pts[1:])])
def out(c, n, f=None): # anda de c para fora até sair da pele
    q = np.array(c, float); f = f or trunk
    for _ in range(40): q = q + n * max(0, -f(q[None])[0]) * .8
    return q
def body(p): return trunk(p)
SCALES = False # mechas soltas espalhadas pela pele toda: parecem escama. O pelo miúdo é entalhado na imagem "Pelo" (SkinTexture)
def body_fur():
    X = lambda P: np.abs(P[:, 0]); L = []
    L.append(locks(trunk, [((i % 2 - .5) * 1.1 + d, -15 + i * 1.05, 30) for i in range(24) for d in ((-1.3, 0, 1.3) if i < 13 else (0,))], (0, 1, .25), 2.2, .42, .95, 1)) # crina da nuca às costas
    for j, s in enumerate((.98,) if not SCALES else (.98, .5, -.06)): # gola em fileiras, do pescoço ao peito
        A = np.radians(np.arange(-132, 133, 13) + (j % 2) * 6.5); C_ = NO + (NECK - NO) * s; L.append(locks(trunk, [C_ + (NN * math.cos(a) + V(1, 0, 0) * math.sin(a)) * 7 for a in A], -NA + NN * .1, 1.9, .5, .34, 10 + j))
    if SCALES: L.append(coat(trunk, (-12, -14, 12), (12, 2, 27), 130, lambda P: (P[:, 2] > 15) & (P[:, 1] > -10), (0, 1, -.2), 1.5, .36, .16, 21)); L.append(coat(trunk, (-9, 2, 12), (9, 20, 25), 110, lambda P: P[:, 2] > 13, (0, 1, -.25), 1.4, .34, .13, 22))
    if SCALES: L.append(locks(trunk, [(s * x, y, 11) for s in (-1, 1) for x in (1, 2.6) for y in np.arange(-2, 12, 1.7)], (0, 1, -.2), 1.7, .42, .3, 23))
    return merge_all(L)
def furry(m, *f): o = merge_all([m, *f]); o.fine = getattr(m, "fine", None); return o

# ---------------------------------------------------------------- cabeça (esculpida na escala dela; seat() leva para o lugar)
HJ = V(0, -13.8, 23.6)
LIP = lambda y: 20.7 + np.clip(y + 25.4, 0, 9) * .2 # a boca sobe para o canto
E0, E1 = V(3.4, -16.8, 26.9), V(10, -4.6, 38.8) # raiz e ponta da orelha
EA = (E1 - E0) / np.linalg.norm(E1 - E0); EL = float(np.linalg.norm(E1 - E0)); EN = V(.62, -.78, .1); EN = EN - EA * (EN @ EA); EN /= np.linalg.norm(EN); EW = np.cross(EA, EN)
def ear(p): # folha funda: larga no meio, aberta para a frente e para fora
    q = p - E0; t = q @ EA / EL; b, n = q @ EW, q @ EN; k = np.clip(t, 0, 1); w = 2.85 * np.clip(np.sin(np.pi * np.clip(.2 + .8 * k, 0, 1)), 0, 1) ** 1.05 + .02
    n = n + .16 * b * b / np.maximum(w, .4) * 1.0; r = lambda b, n, w, h: (np.sqrt((b / w) ** 2 + (n / h) ** 2) - 1) * np.minimum(w, h)
    out = r(b, n, w, np.maximum(w * .36, .05)); out = np.maximum(out, np.maximum(-t - .06, t - 1) * EL)
    return out, r(b, n - w * .36, w * .8, np.maximum(w * .5, .03)), t, b / w, n / w
def head_fur():
    S = (-1, 1); f = head_form; L = [locks(f, [(s * 4.6, -15.6 + .55 * abs(i - 4) ** .9 * .5, 26 - i * .72) for s in S for i in range(9)], (0, 1, -.16), 2.3, .5, .6, 31), locks(f, [(s * 4.4, -14.2, 25.6 - i * .78) for s in S for i in range(8)], (0, 1, -.2), 2.4, .52, .75, 32)] # franja da bochecha, em duas fileiras
    L.append(locks(f, [(x, -15.8 + abs(x) * .2, 30) for x in (-1.8, -1.05, -.35, .35, 1.05, 1.8)], (0, 1, .5), 1.5, .32, .6, 33)); L.append(locks(f, [(x, -14.2, 30) for x in (-2.2, -1.45, -.7, 0, .7, 1.45, 2.2)], (0, 1, .4), 1.7, .34, .7, 34))
    if SCALES: L.append(coat(f, (-5, -21, 20), (5, -12, 29), 60, lambda P: (np.abs(P[:, 0]) > 1.4) & (mascara(P) > .5) & (P[:, 2] > LIP(P[:, 1]) + 1) & (P[:, 1] > -19.5) & (almond(P) > 1), (0, 1, .1), .9, .22, .07, 35))
    return merge_all(L)
def snarl(p): # rugas atravessadas no focinho e o vinco entre as sobrancelhas
    x, y, z = p.T; top = np.clip((z - 23.2 - (y + 22) * .12) / .8, 0, 1); s = y + .35 * np.abs(x) ** 1.4
    lines = np.clip(np.sin(s * 5.2) - .1, 0, 1) * np.exp(-((y + 21.4) / 1.5) ** 2) * np.exp(-(x / 1.5) ** 2) * top * .16
    return lines + .3 * np.exp(-(x / .2) ** 2) * np.exp(-((y + 19.4) / 1.5) ** 2) * np.clip((z - 25) / .8, 0, 1)
def head_form(p):
    d = ellipsoid(p, (0, -15.2, 25.3), (4, 5.4, 3.5), (18, 0, 0)); d = smin(d, ellipsoid(p, (0, -15.2, 22.9), (4.7, 4, 3)), 1.6)
    d = smin(d, cone(p, (0, -17.2, 26), (0, -25.5, 22.5), 1.75, 1.02), 1.3); d = smin(d, cone(p, (0, -18.6, 23.5), (0, -25.6, 21.9), 2.6, 1.35), 1.4); d = smin(d, ellipsoid(p, (0, -22, 23.5), (.95, 4, .85), (20, 0, 0)), .7) # testa, focinho comprido e a ponte dele
    for s in (-1, 1):
        q = p * V(s, 1, 1) - (EYE - ED * 1.5 + EAX * .35); q = np.column_stack([q @ EAX, q @ EUP, q @ ED]); d = smin(d, ellipsoid(q, (0, 0, 0), (2.35, 1.9, 1.35)), .7) # o rosto alarga atrás do focinho: é nessa parede, virada para a frente, que o olho fica
        d = smax(d, .9 - np.linalg.norm((p - (EYE + ED * 1.05) * V(s, 1, 1)) * V(1, .8, 1), axis=1), .35) # a órbita: o olho fica no fundo
        brow = near([cone(p, V(s * a[0], *a[1:]), V(s * b[0], *b[1:]), ra, rb) for (a, ra), (b, rb) in zip(BROW, BROW[1:])]); d = smin(d, brow, .95) # sobrancelha pesada: nasce no focinho e corre até a orelha
        d = smin(d, ellipsoid(p, (s * 1.28, -22.8, 21.95), (1.05, 3.4, 1.05), (11, 0, 0)), .6); d = smin(d, ellipsoid(p, (s * 3.3, -17.6, 22.7), (1.5, 2.4, 1.6)), 1) # beiço de cima e músculo da bochecha
    return d + snarl(p)
BROW = [((.62, -22.3, 24.5), .5), ((1.25, -21.4, 25.5), .95), ((2.75, -20.3, 26.3), 1.05), ((3.55, -18.2, 27.75), .94)] + [(tuple(E0 + EA * EL * k + EW * w * (1 if EW[0] < 0 else -1)), w_) for k, w, w_ in ((.1, 1.5, .78), (.24, 2.15, .55), (.42, 2.3, .3))]
GAP = lambda y: np.interp(y, [-26.4, -24], [.15, 1]) # quase fechada na frente
def slot(p): # a fenda da boca, funda e aberta
    return np.maximum(p[:, 2] - LIP(p[:, 1]) - .34 * GAP(p[:, 1]), p[:, 1] + 16.9)
EYE = V(2.5, -20.35, 25.0); ED = unit(V(.36, -.92, .1)) # para onde o olho olha: para a FRENTE, um de cada lado do focinho
EAX = V(.9, .36, .17); EAX = EAX - ED * (EAX @ ED); EAX /= np.linalg.norm(EAX); EUP = np.cross(EAX, ED); EUP = EUP if EUP[2] > 0 else -EUP # ao longo do olho (sobe para fora) e para cima
EL_, EH, CUT, RISE = 1.22, 1.08, .3, .4 # meia largura, meia altura, e a linha da sobrancelha: altura no meio e quanto sobe para fora
def edge(c, s): # até onde o olho vai em cada direção: um círculo cortado por uma reta inclinada, de quinas macias
    line = CUT / np.maximum(s - RISE * c, 1e-3); h = np.clip(.5 + .5 * (line - 1) / .16, 0, 1); return line * (1 - h) + h - .16 * h * (1 - h)
def almond(P, k=1.): # < 0 = dentro do olho
    q = P * np.column_stack([np.where(P[:, 0] < 0, -1, 1), np.ones(len(P)), np.ones(len(P))]) - EYE; x, y = q @ EAX / k / EL_, q @ EUP / k / EH; n = np.maximum(np.hypot(x, y), 1e-6)
    return (n - edge(x / n, y / n)) * k
def socket(p): # o buraco do olho: redondo e fundo
    s = np.where(p[:, 0] < 0, -1, 1); q = p * np.column_stack([s, np.ones(len(p)), np.ones(len(p))]) - EYE; return np.maximum(almond(p), -1.5 - q @ ED)
def eye(k=1., lift=-.3, group="white"): # fatia de globo que acompanha a curva do rosto
    m = Mesh(); n, rows = 44, 9; P = [EYE]; D = [0.]; f = head_form
    for i in range(1, rows + 1):
        for a in np.linspace(0, 2 * math.pi, n, endpoint=False):
            x, y = math.cos(a), math.sin(a); g = float(edge(x, y)) * i / rows; D.append(g); P.append(EYE + (EAX * x * EL_ + EUP * y * EH) * g * k)
    P = np.array(P) + ED * 1.6
    for _ in range(60): P = P - ED * np.maximum(f(P), 0)[:, None] * .8
    q = P - EYE; x, y, s = q @ EAX, q @ EUP, q @ ED; M = np.column_stack([np.ones(len(x)), x, y, x * x, y * y, x * y]); low = y < .25; s = M @ np.linalg.lstsq(M[low], s[low], rcond=None)[0]; P = P + ED * (s - q @ ED + lift + .42 * np.sqrt(1 - .98 * np.array(D) ** 2) - .2)[:, None] # a bola do olho salta para fora no meio
    q = P - EYE; N = ED * .75 + (EAX * (q @ EAX / EL_)[:, None] + EUP * (q @ EUP / EH)[:, None]) * .7; N /= np.linalg.norm(N, axis=1, keepdims=True); T = [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)]
    for i in range(rows - 1):
        for j in range(n): a, b, c, d = 1 + i * n + j, 1 + i * n + (j + 1) % n, 1 + (i + 1) * n + (j + 1) % n, 1 + (i + 1) * n + j; T += [(a, d, c), (a, c, b)]
    T = [q if np.cross(P[q[1]] - P[q[0]], P[q[2]] - P[q[0]]) @ ED > 0 else (q[0], q[2], q[1]) for q in T]; m.add(P, N, T, group); return m
def pelo(P): # pontas de pelo em volta do olho, penteadas para trás
    q = P * np.column_stack([np.where(P[:, 0] < 0, -1, 1), np.ones(len(P)), np.ones(len(P))]) - EYE; a = np.arctan2(q @ EUP * 1.5, q @ EAX) / (2 * math.pi); u = np.mod(np.abs(a) * 26 + .3 * np.sin(a * 31), 1); return .5 * np.minimum(u, (1 - u) * 3) * (.7 + .3 * np.sin(a * 44))
MASK = [((1.15, -22.1, 24.3), .12), ((1.7, -21.2, 24.65), .4), (tuple(EYE), .8), ((3.7, -18.3, 25.9), 1.3), ((4.2, -16.6, 27), 1.3), ((5.2, -14.2, 29.6), 1.9)]
def mascara(P): # nasce em ponta perto do focinho, abraça o olho e sobe por baixo da sobrancelha até dentro da orelha
    q = P * np.column_stack([np.where(P[:, 0] < 0, -1, 1), np.ones(len(P)), np.ones(len(P))]); d = near([cone(q, V(*a), V(*b), ra, rb) for (a, ra), (b, rb) in zip(MASK, MASK[1:])]); d = np.minimum(d, almond(P) - .16); back = np.clip((q[:, 1] + 20) / 3, 0, 1)
    brow = near([cone(q, V(*a), V(*b), ra * .74, rb * .74) for (a, ra), (b, rb) in zip(BROW[1:], BROW[2:])]); return np.maximum(d - .45 * pelo(P) * back, np.where(almond(P) < .22, -9, -brow)) # a sobrancelha fica laranja
def pair(m): q = mirror(m); m.merge(q); return m
def skull(p):
    d = head_form(p)
    for s in (-1, 1): o, i, t, _, _ = ear(p * V(s, 1, 1)); d = smin(d, smax(o, -np.where((t > .1) & (t < 1.1), i, 9), .34), .7)
    return smax(smax(d, -slot(p), .18), -socket(p), .1)
def row(spots, seed): # dentes: (y, comprimento, largura, para baixo?), cada um torto do seu jeito
    r_ = np.random.RandomState(seed); L = []
    for y, long, w, down in spots:
        for s in (-1, 1):
            x = float(np.interp(y, [-26, -24.8, -22, -19, -17], [.55, 1.18, 1.8, 2.5, 3])) * (1 if down else .9); z = LIP(y) + (.5 if down else -.72); k = -1 if down else 1; j = r_.uniform(-.1, .1, 2); a = V(s * x, y, z)
            L.append(horn([(a, w), (a + V(s * .07 + j[0] * .5, j[1], k * long * .55), w * .56), (a + V(s * .02 + j[0], j[1] + .14, k * long), .035)], "tooth", w * .3, 110)); gum = only(sculpt(lambda p: ellipsoid(p, a, (w * 1.12, w * 1.3, w * .62)), a - w * 2, a + w * 2, w * .5, 36), "gum"); gum.K, gum.A = np.full(len(gum.P), .5), np.ones(len(gum.P)); L.append(gum)
    return L
def build_head():
    m = sculpt(skull, (-13.5, -28.5, 17), (13.5, -1, 43), .2, 9600); m.fine = .55
    def inside(P):
        s = np.where(P[:, 0] > 0, 1, -1); o, i, t, b, n = ear(P * np.column_stack([s, np.ones(len(P)), np.ones(len(P))])); return np.maximum(np.maximum(np.abs(b) - .76 * np.sqrt(np.clip((t - .1) / .22, 1e-4, 1)), -.2 - n), np.maximum(o - .5, np.abs(t - .53) - .43))
    cut(m, inside, "inner", ("base",))
    A = lambda P: np.column_stack([np.abs(P[:, 0]), P[:, 1], P[:, 2]])
    cut(m, mascara, "dark", ("base",)) # mancha preta grande em volta do olho, do focinho até perto da orelha
    cut(m, lambda P: np.maximum(almond(P) - .3, (A(P) - EYE) @ EUP - .15 + .3 * ((A(P) - EYE) @ EAX)), "haze", ("dark", "base")) # sombra cinza embaixo do olho
    cut(m, lambda P: np.maximum(np.abs(P[:, 2] - LIP(P[:, 1]) - .42) - .4 * np.clip((-16 - P[:, 1]) / 1.4, 0, 1), np.maximum(P[:, 1] + 16, -26 - P[:, 1])), "dark", ("base",)) # lábio preto e grosso
    for i in range(3): thin(m, lambda P, i=i: P[:, 2] - 24.1 + i * .85 - (P[:, 1] + 18) * .16 * (1 - i), .08, lambda P, i=i: np.maximum(np.maximum(-18.4 + i * .2 - P[:, 1], P[:, 1] + 14.6), 3 - np.abs(P[:, 0])), "deep", "base") # riscos da bochecha
    dress(m, skull, (0, 1, .12), .12, lambda P: .25 + .75 * np.clip((P[:, 1] + 21.5) / 4.5, 0, 1)); m = furry(m, head_fur()) # focinho de pelo curto
    nose = only(sculpt(lambda p: smax(smin(ellipsoid(p, (0, -26.5, 22.85), (1.08, .78, .7)), ellipsoid(p, (0, -26.35, 22), (.4, .5, .55)), .3), -np.minimum(ellipsoid(p, (.5, -27.2, 22.85), (.2, .28, .13), (0, 24, 0)), ellipsoid(p, (-.5, -27.2, 22.85), (.2, .28, .13), (0, -24, 0))), .08), (-2, -28.4, 20.6), (2, -24.6, 24.2), .1, 620), "nose")
    roof = only(sculpt(lambda p: np.maximum(head_form(p) + .5, np.abs(p[:, 2] - LIP(p[:, 1]) - .6) - .35), (-4.5, -27.5, 19), (4.5, -14, 24.5), .22, 460), "mouth")
    for q in (nose, roof): q.K, q.A = np.clip(.4 + .4 * np.array(q.N)[:, 2], 0, 1), np.ones(len(q.P))
    teeth = merge_all(row([(-24.7, 1.75, .44, 1), (-25.7, .6, .24, 1), (-23.6, .75, .32, 1), (-22.7, 1.0, .38, 1), (-21.75, .7, .33, 1), (-20.8, .95, .38, 1), (-19.9, .66, .32, 1), (-19, .8, .34, 1), (-18.15, .55, .28, 1)], 1) + [nose, roof])
    e = eye(); e.fine = .075; loc = lambda P: ((P - EYE) @ EAX, (P - EYE) @ EUP)
    VU = V(0, 0, 1) - ED * ED[2]; VU /= np.linalg.norm(VU); VA = np.cross(VU, ED); O = EYE - EUP * .02 - EAX * .36; far = lambda P: np.hypot((P - O) @ VA, (P - O) @ VU) # íris redonda e pequena, encostada no canto de dentro e meio coberta pela sobrancelha: as duas olham para a frente
    cut(e, lambda P: far(P) - .6, "rim", ("white",)); cut(e, lambda P: far(P) - .49, "iris", ("rim",)); cut(e, lambda P: np.maximum(far(P) - .36, (P - O) @ VU + .14), "warm", ("iris",))
    cut(e, lambda P: np.abs((P - O) @ VA) - .15 * np.clip(1 - ((P - O) @ VU / .36) ** 2, -1, 1), "pupil", ("iris", "warm")) # fenda em pé
    cut(e, lambda P: np.hypot((P - O) @ VA + .2, (P - O) @ VU - .12) - .095, "spark", ("iris", "warm")); cut(e, lambda P: np.hypot((P - O) @ VA - .24, (P - O) @ VU + .26) - .05, "spark", ("iris", "warm")); glow = pair(e)
    lid = eye(1.14, .1, "base"); lid.fine = .1; cut(lid, lambda P: np.abs(loc(P)[1] + .3 - .16 * loc(P)[0] ** 2) - .09, "dark", ("base",)) # olho fechado de desenho: a placa cobre o olho por um instante
    for q in (glow, lid): q.K = np.full(len(q.P), .56)
    lid = pair(lid); lid.K, lid.A, glow.A = np.full(len(lid.P), .5), np.ones(len(lid.P)), np.ones(len(glow.P)); GP = np.array(glow.P); GQ = np.column_stack([np.abs(GP[:, 0]), GP[:, 1], GP[:, 2]]) - EYE; glow.K = .64 - .22 * np.clip((GQ @ EUP + .02) / .5, 0, 1) - .16 * np.clip((np.abs(GQ @ EAX) - .9) / .6, 0, 1)
    # olho vivo: sombra da sobrancelha em cima, branco que escurece na beirada, íris com raios, anel claro por dentro e beira escura
    q = GQ + EYE; x, y = GQ @ EAX / EL_, GQ @ EUP / EH; R = far(q); ang = np.arctan2((q - O) @ VU, (q - O) @ VA); under = .4 * np.clip((y - (CUT + RISE * x) + .62) / .62, 0, 1) ** 1.6
    ball = .62 - .75 * np.clip((np.hypot(x, y) - .55) / .45, 0, 1) ** 1.5 - .3 * np.exp(-((R - .6) / .06) ** 2)
    iris = 1.0 + .7 * np.exp(-((R - .27) / .1) ** 2) - .85 * np.clip((R - .36) / .13, 0, 1) + .3 * np.sin(ang * 19 + 2 * np.sin(ang * 5)) * np.clip((R - .16) / .1, 0, 1)
    glow.K = np.where(R < .5, iris, ball); glow.A = 1 - .62 * under * np.where(R < .5, .8, 1)
    return m, teeth, glow, lid
JJ = V(0, -16.6, 21.5)
def jaw(p):
    d = cone(p, (0, -15.8, 20.3), (0, -24.8, 19.7), 2.7, 1.1); d = smin(d, ellipsoid(p, (0, -16.8, 20.4), (3.6, 3, 1.9)), 1)
    return smax(d, p[:, 2] - LIP(p[:, 1]) + .6 * GAP(p[:, 1]), .2)
def build_jaw():
    m = sculpt(jaw, (-5, -27.5, 15), (5, -11.5, 24), .2, 3400); m.fine = .3; cut(m, lambda P: LIP(P[:, 1]) - .82 - P[:, 2], "mouth", ("base",)); cut(m, lambda P: np.maximum(np.abs(P[:, 2] - LIP(P[:, 1]) + .95) - .36, P[:, 1] + 16.4), "dark", ("base", "mouth")); dress(m, jaw, (0, 1, .1), .1); m = furry(m, locks(jaw, [(x, y + abs(x) * .2, 16) for y in (-19, -17.6, -16.2) for x in (-2.4, -1.6, -.8, 0, .8, 1.6, 2.4)], (0, 1, -.1), 1.5, .36, .4, 36))
    t = only(sculpt(lambda p: smax(ellipsoid(p, (0, -20.4, 20.75), (1.25, 4, .42), (-11, 0, 0)), .16 - np.hypot(p[:, 0], (p[:, 2] - 21.2 - (p[:, 1] + 20.4) * .2) * .8), .15), (-2, -25.4, 19), (2, -15, 23), .16, 420), "tongue"); t.K, t.A = np.clip(.4 + .4 * np.array(t.N)[:, 2], 0, 1), np.ones(len(t.P))
    return m, merge_all(row([(-24.1, 1.45, .4, 0), (-25.1, .5, .22, 0), (-23, .7, .32, 0), (-22.1, .92, .36, 0), (-21.2, .64, .3, 0), (-20.3, .86, .34, 0), (-19.4, .6, .3, 0), (-18.5, .7, .3, 0)], 2) + [t])

# ---------------------------------------------------------------- patas (lado direito; o esquerdo é espelhado)
SF, EF, WF = V(7.6, -7, 18.8), V(15.4, -4.2, 16.8), V(16.6, -11, 3.1) # ombro, cotovelo, pulso: braço aberto, cotovelo alto
SB, EB, HB = V(5.2, 13.6, 16.4), V(9.8, 8.6, 11.4), V(9.6, 16.2, 3) # quadril, joelho, tornozelo
def hand(p, w, k, fan, long): # palma, dedos em leque com o nó alto, e o polegar
    c = w + V(.2, -1.5, -1.3) * k; w = np.array(w); d = smin(ellipsoid(p, c, V(2.5, 2.7, 1.6) * k), cone(p, w + V(0, .05, -.1), c, 1.45 * k, 1.7 * k), .9)
    for a, b, e, _ in toes(w, k, fan, long): d = smin(d, smin(cone(p, a, b, .95 * k, .98 * k), cone(p, b, e, .92 * k, .66 * k), .12), .32 * k)
    for a, b, e, _ in toes(w, k, fan, long): d = smin(d, cone(p, w + V(0, -.3, .75 * k), b + V(0, 0, .62 * k), .42 * k, .46 * k), .3 * k) # tendões do pulso até os nós
    for a, b, e, u in toes(w, k, fan, long): # dobras de pele em cima de cada nó
        q = p - b; t = q @ u; d = d + .07 * k * np.clip(np.sin(t * 7 / k), 0, 1) * np.exp(-(t / (.75 * k)) ** 2) * np.exp(-((np.linalg.norm(q - t[:, None] * u, axis=1) - .9 * k) / (.5 * k)) ** 2) * (q[:, 2] > 0)
    return np.maximum(d, -p[:, 2] + .02)
def toes(w, k, fan, long):
    L = []
    for g, l in zip(fan, long): u = V(math.sin(math.radians(g)), -math.cos(math.radians(g)), 0); o = V(w[0] + .2 * k, w[1] - 1.5 * k, 0); a = o + u * 1.3 * k + V(0, 0, 1.7 * k); b = o + u * (1.9 + l * .42) * k + V(0, 0, 2.05 * k); e = o + u * (1.9 + l) * k + V(0, 0, .82 * k); L.append((a, b, e, u))
    return L
def claws(w, k, fan, long): return [horn([(e - u * .3 * k + V(0, 0, .22 * k), .54 * k), (e + u * 1.2 * k + V(0, 0, .24 * k), .4 * k), (e + u * 2.6 * k + V(0, 0, -.6 * k), .05)], "claw", .15, 150, .42 * k) for a, b, e, u in toes(w, k, fan, long)]
FA, LA = (-74, -31, -7, 17, 43), (1.9, 3.3, 3.8, 3.6, 2.9); FB_, LB = (-24, -3, 18, 40), (2.7, 3.2, 3, 2.4)
def merge(p, c, r, limb, k): # o alto da perna repete a pele do corpo (um fio por baixo) e escorre para a perna: parada, não se vê emenda
    return smin(smax(body(p) + .05, ellipsoid(p, c, r), 1.6), limb, k)
def fu(p):
    d = smin(cone(p, SF, EF, 3.5, 2.3), ellipsoid(p, (10.6, -6.6, 18.6), (3.2, 2.9, 2.7), (0, 22, 0)), 1); d = smin(d, ellipsoid(p, (11.2, -4.6, 16), (3.2, 2, 2), (0, 22, 0)), 1) # deltoide e tríceps
    d = merge(p, SF, (4.2, 5, 5.4), d, 2); return d + sinew(p, SF, EF, 5, .12, 8) * np.clip(-body(p) * -1.2, 0, 1)
def sinew(p, a, b, n, deep, seed): # feixes de músculo e pregas que correm ao longo do osso
    u = unit(b - a); x = unit(np.cross(u, V(.2, 1, .1))); y = np.cross(u, x); q = p - a; ang = np.arctan2(q @ y, q @ x); t = q @ u
    return deep * (np.sin(ang * n + .22 * t + 1.6 * wool(p * .3 + seed)) * .6 + wool(np.column_stack([ang * 2.2, t * .28, t * 0 + seed])) * .8)
def fl(p):
    d = smin(near([cone(p, EF, EF * .22 + WF * .78, 2.35, 1.62), cone(p, EF * .22 + WF * .78, WF + V(0, -.3, -.5), 1.62, 1.95)]), ellipsoid(p, EF * .72 + WF * .28 + V(.35, -.5, 0), (2.5, 2.6, 3.8), (-24, 0, 0)), .9); ax = WF - EF
    return d + sinew(p, EF, WF, 5, .13, 3)
def bu(p):
    d = smin(cone(p, SB, EB, 4, 2.5), ellipsoid(p, (7.6, 12.2, 14.6), (3.5, 4.4, 3.9), (30, 0, 0)), 1.2); return merge(p, SB + V(-.2, .4, .2), (4, 5.6, 5.6), d, 2)
def bl(p):
    d = smin(near([cone(p, EB, EB * .25 + HB * .75, 2.5, 1.36), cone(p, EB * .25 + HB * .75, HB + V(0, -.3, -.4), 1.36, 1.6)]), ellipsoid(p, EB * .7 + HB * .3 + V(0, .7, 0), (2.1, 2.3, 3), (40, 0, 0)), .9); return smin(d, ellipsoid(p, HB + V(0, .8, .6), (1.2, 1.2, 1.3)), .6)
fp = lambda p: hand(p, WF, 1.24, FA, LA); bp = lambda p: hand(p, HB, .92, FB_, LB)

# ---------------------------------------------------------------- cauda: uma chama inteira ao longo de +Y, fatiada em nove gomos
SEG, TAILS, LAP = 6.2, 9, 1.0
TL = SEG * TAILS
def radius(u): return smooth(u, [0, .08, .2, .38, .55, .68, .84, .94, 1], [.95, .95, 1.3, 2.45, 3.45, 3.6, 2.5, 1.05, .02])
def around(u, a): # quase lisa, como na folha
    return 1 + (.012 * np.cos(3 * a + 3.2 * u + .6)) * np.sin(np.pi * np.clip(u * 1.06, 0, 1)) ** .6
CURL = [0, 8, 13, 16, 13, 5, -7, -15, -18] # o mesmo S de FoxPose
CUM = np.cumsum(CURL) # para onde cada gomo aponta, em graus
O = np.vstack([[0, 0], np.cumsum(np.column_stack([np.cos(np.radians(CUM)), np.sin(np.radians(CUM))]) * SEG, 0)]) # onde fica cada junta (y, z)
UU = np.linspace(0, 1, 901); AA = np.radians(smooth(UU, np.concatenate([[0], (np.arange(TAILS) + .5) / TAILS, [1]]), np.concatenate([[CUM[0]], CUM, [CUM[-1] - 4]])))
LINE = np.vstack([[0, 0], np.cumsum(np.column_stack([np.cos(AA), np.sin(AA)])[:-1] * TL / 900, 0)]); LINE = LINE + np.array([smooth(UU, np.arange(TAILS + 1) / TAILS, (O - np.column_stack([np.interp(np.arange(TAILS + 1) / TAILS, UU, LINE[:, k]) for k in (0, 1)]))[:, k]) for k in (0, 1)]).T
# a curva da cauda parada já vem na malha (as juntas só somam o balanço): a luz corre lisa de um gomo para o outro
def skin(u, a):
    r = radius(u) * around(u, a); t = np.interp(u, UU, AA); y, z = np.interp(u, UU, LINE[:, 0]), np.interp(u, UU, LINE[:, 1]); h = r * np.sin(a) * .86
    return np.stack([r * np.cos(a), y - h * np.sin(t), z + h * np.cos(t)], -1)
def segment(i, sides=30, rows=7):
    a = np.linspace(0, 2 * math.pi, sides, endpoint=False); lo, hi = i * SEG, (i + 1) * SEG; last = i == TAILS - 1
    y = np.concatenate([[lo - LAP], np.linspace(lo, hi, rows + (6 if last else 0)), [] if last else [hi + LAP]]); m = Mesh(); P, N, K = [], [], []; t0 = math.radians(CUM[i]); R = np.array([[1, 0, 0], [0, math.cos(t0), math.sin(t0)], [0, -math.sin(t0), math.cos(t0)]])
    for q in y:
        u = np.clip(q / TL, 0, 1); G = skin(u, a); e = 2e-3; du = skin(np.clip(u + e, 0, 1), a) - skin(np.clip(u - e, 0, 1), a); da = skin(u, a + .01) - skin(u, a - .01); n = np.cross(du, da); c = V(0, np.interp(u, UU, LINE[:, 0]), np.interp(u, UU, LINE[:, 1])); n *= np.sign((n * (G - c)).sum(1, keepdims=True)); L = np.linalg.norm(n, axis=1, keepdims=True); n = np.where(L > 1e-9, n / np.maximum(L, 1e-9), V(0, 1, 0))
        t = np.interp(u, UU, AA); r = radius(u); B = np.repeat(np.stack([V(0, math.cos(t), math.sin(t)), V(1, 0, 0), V(0, -math.sin(t), math.cos(t))])[None], sides, 0); w, h = relief(np.column_stack([np.full(sides, u * TL * .4), r * np.cos(a), r * np.sin(a)]), B, n, .24 * min(1, r))
        side = n @ V(0, -math.sin(t), math.cos(t)); K.append(np.clip(.56 + .2 * side + .13 * h, 0, 1)); G = G + n * (.2 * h * min(1, r * .6) - max(0, lo - q, q - hi) * .45)[:, None]; P += list((G - V(0, *O[i])) @ R.T); w = w * .82 + V(0, -.05, .26); w /= np.linalg.norm(w, axis=1, keepdims=True); N += list(w @ R.T) # as sobras entram por baixo do gomo vizinho: dobrar não abre fresta
    T = []
    for r in range(len(y) - 1):
        for k in range(sides):
            w = [r * sides + k, r * sides + (k + 1) % sides, (r + 1) * sides + (k + 1) % sides, (r + 1) * sides + k]; mid = np.mean([P[q] for q in range(r * sides, (r + 2) * sides)], 0)
            for t in ((w[0], w[1], w[2]), (w[0], w[2], w[3])):
                n = np.cross(P[t[1]] - P[t[0]], P[t[2]] - P[t[0]])
                if np.linalg.norm(n) > 1e-7: T.append(t if n @ (np.mean([P[q] for q in t], 0) - mid) > 0 else (t[0], t[2], t[1]))
    m.add(np.array(P), np.array(N), T, "base"); m.K = np.concatenate(K); m.A = np.repeat([.45 + .55 * step(q, 0, 9) for q in y], sides); return m
FAN = [(0, 46), (20, 43), (40, 40), (60, 37), (79, 34)] # de dentro para fora: quanto tomba para o lado e quanto sobe na raiz (graus); o mesmo de FoxPose
ROOT = V(0, 19.6, 21.2)
HEAD, HJ2, TILT = 1.13, V(0, -16.4, 21.6), rot(12) # a cabeça: tamanho, lugar e o focinho apontado para baixo
def seat(m): m.P = [HJ2 + TILT @ ((np.array(p) - HJ) * HEAD) for p in m.P]; m.N = [TILT @ np.array(n) for n in m.N]; return m
def main():
    reset(); P = []
    m = sculpt(body, (-13, -22, 8), (13, 24, 31), .32, 12500); m.fine = .6; X = lambda P: np.abs(P[:, 0])
    cut(m, lambda P: np.maximum(np.maximum(P[:, 2] - 19.6 + .62 * X(P) - .8 * wool(P * 1.1), P[:, 1] + 6.8 + 1.6 * wool(P * .9 + 4)), X(P) - 5.6 - .9 * wool(P * 1.3 + 9)), "mane", ("base",)); P.append(piece("Body", furry(dress(m, body, (0, 1, -.28), .22), body_fur()), (0, 0, 19)))
    h, teeth, glow, lid = build_head(); JJ2 = HJ2 + TILT @ ((JJ - HJ) * HEAD); j, low = build_jaw()
    P += [piece("Head", seat(h), HJ2, "Body"), piece("Dentes", seat(teeth), HJ2, "Head"), piece("Glow", seat(glow), HJ2, "Head"), piece("Fechado", seat(lid), HJ2, "Head"), piece("Jaw", seat(j), JJ2, "Head"), piece("Presas", seat(low), JJ2, "Jaw")]
    down = V(0, .25, -1); clear = lambda P: trunk(P) > .5
    FUR = {"FrontU": lambda: [locks(fu, [EF + V(x, 2.6, z) for x in (-2.4, -1.2, 0, 1.2) for z in (-.6, 1)], (.3, 1, .1), 1.9, .44, .8, 42)], # ombro e franja do cotovelo
        "FrontD": lambda: [locks(fl, [lerp(EF, WF, t) + V(x, 3, 0) for t in np.linspace(.04, .8, 8) for x in (-1, 0, 1)], (0, .7, -.7), 1.9, .42, .75, 44)],
        "BackU": lambda: [locks(bu, [(x, 19, z) for x in (6, 7.6, 9) for z in (10, 12, 14, 16)], (0, .8, -.7), 1.9, .44, .7, 46)],
        "BackD": lambda: [locks(bl, [lerp(EB, HB, t) + V(x, 3, 1) for t in (.45, .6, .75, .9) for x in (-.6, .5)], (0, .8, -.5), 1.6, .36, .6, 48)]}
    for name, f, lo, hi, st, n, at, up, flow, nail in (("FrontU", fu, (1, -14, 10), (20.5, 2, 26), .3, 3000, SF, "Body", EF - SF, None), ("FrontD", fl, (11, -16, -.4), (21, 2.5, 21.5), .27, 2800, EF, "FrontU", WF - EF, None), ("FrontP", fp, (8, -24, -.2), (27, -5.5, 6.6), .2, 3600, WF, "FrontD", V(0, -1, -.4), claws(WF, 1.24, FA, LA)),
            ("BackU", bu, (0, 4, 7), (15, 23, 24), .3, 2600, SB, "Body", EB - SB + V(0, 4, -2), None), ("BackD", bl, (5, 4, 0), (15, 22, 16), .27, 2000, EB, "BackU", HB - EB, None), ("BackP", bp, (4, 6, -.2), (17, 20, 6), .19, 2600, HB, "BackD", V(0, -1, -.4), claws(HB, .92, FB_, LB))):
        g = dress(sculpt(f, lo, hi, st, n), (lambda p, f=f: np.minimum(f(p), body(p))) if name in ("FrontD", "BackD") else f, flow, .03 if name[-1] == "P" else .2)
        g = merge_all([g] + (nail or FUR[name]()))
        for side, q, s in (("L", g, 1), ("R", flip(g), -1)): P.append(piece(name + side, q, at * V(s, 1, 1), up + side if up != "Body" else up))
    def ember(i): # cor pela altura na cauda inteira: laranja, âmbar e a ponta creme
        def f(p, k, a):
            u = float(np.clip((i * SEG + p[1]) / TL + .035 * math.sin(p[0] * 2.3 + i) + .05 * (k - .5), 0, 1)); hot, tip = step(u, .5, .9), step(u, .84, 1); c = tint("base", k, a); c = lerp(c, V(255, 176, 92) * (.62 + .62 * k) * (.5 + .5 * a), hot * .5); return lerp(c, V(255, 206, 128) * (.7 + .46 * k), tip * .7)
        return f
    for i in range(TAILS): P.append(piece("Tail%d" % (i + 1), segment(i), color=ember(i)))
    export("Raposa", P, sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2:
        items = []; at = {}
        for name, mesh, c, sh, j, _ in P:
            if name == "Fechado" and not os.environ.get("PISCA"): continue
            M = np.eye(4); M[:3, 3] = j
            if name in ("Jaw", "Presas"): M[:3, :3] = rot(9)
            if name[:4] != "Tail": items.append((mesh, c, sh, M)); at[name] = len(items) - 1
        T = {p[0]: p for p in P}
        for k in range(TAILS):
            turn, rise = FAN[abs(k - 4)]; s = np.sign(k - 4); M = np.eye(4); M[:3, :3] = rot(0, s * turn, 0) @ rot(rise, 0, 0); M[:3, 3] = ROOT + V(s * abs(k - 4) * .3, 0, -abs(k - 4) * .4)
            for i in range(TAILS):
                J = np.eye(4); J[:3, :3] = rot(CURL[i], 0, 0); M = M @ J; _, mesh, c, sh, _, _ = T["Tail%d" % (i + 1)]; items.append((mesh, c, sh, M.copy())); D = np.eye(4); D[1, 3] = SEG; M = M @ D
        for n, (cam, look, lens) in enumerate((((44, -70, 26), (0, 0, 22), 45), ((-600, 6, 26), (0, 6, 26), 250), ((0, -90, 16), (0, 0, 20), 50), ((-20, -52, 24), (0, -20, 21), 60))):
            if str(n) in os.environ.get("FOTOS", "0123"): photo(items, sys.argv[2].replace(".png", "%d.png" % n), cam, look, lens, (1300, 900), (at["Glow"],))
if __name__ == "__main__": main()
