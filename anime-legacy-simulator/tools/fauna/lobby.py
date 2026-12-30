"""Santuário das Nove Marés (tela inicial): portal de pedra, ondas esculpidas, espirais de energia, rochas e faróis.
Tudo desenhado aqui por conta (modelo original do jogo). Cada peça nasce na origem; quem monta é o módulo LobbyCena.

Uso: python lobby.py pasta_saida [foto.png]
"""
import sys
from sculpt import *

STONE = {"a": (66, 78, 104), "b": (92, 106, 134), "c": (46, 54, 78), "gold": (214, 164, 82), "moss": (52, 112, 110)}
TAU = 2 * math.pi; R = np.random.default_rng(9)

def flat(m, quad, g):
    """Face plana (3 ou 4 pontos) com a normal da própria face."""
    q = [np.array(p, float) for p in quad]; n = np.cross(q[1] - q[0], q[2] - q[0]); l = np.linalg.norm(n)
    if l < 1e-9 and len(q) > 3: n = np.cross(q[2] - q[0], q[3] - q[0]); l = np.linalg.norm(n)
    if l < 1e-9: return
    n /= l; at = len(m.P); m.P += q; m.N += [n] * len(q); m.T.append((at, at + 1, at + 2)); m.G.append(g)
    if len(q) == 4: m.T.append((at, at + 2, at + 3)); m.G.append(g)
def loft(m, rings, groups, caps=True, smooth_=False):
    """Pele entre anéis de pontos (mesma quantidade em cada um). groups(i, j) = cor da faixa."""
    rings = [np.array(r, float) for r in rings]; n = len(rings[0]); mid = [r.mean(0) for r in rings]
    if smooth_:
        G = np.array(rings); du = np.roll(G, -1, 1) - np.roll(G, 1, 1); dv = np.gradient(G, axis=0); N = np.cross(du, dv); N /= np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-9)
        N *= np.sign((N * (G - np.array(mid)[:, None])).sum(2).mean() or 1); at = len(m.P); m.P += list(G.reshape(-1, 3)); m.N += list(N.reshape(-1, 3))
    for i in range(len(rings) - 1):
        for j in range(n):
            k = (j + 1) % n; q = [rings[i][j], rings[i][k], rings[i + 1][k], rings[i + 1][j]]; out = np.mean(q, 0) - (mid[i] + mid[i + 1]) / 2; f = np.cross(q[1] - q[0], q[2] - q[0])
            back = f @ out < 0
            if smooth_:
                ids = [at + i * n + j, at + i * n + k, at + (i + 1) * n + k, at + (i + 1) * n + j]; ids = ids[::-1] if back else ids
                m.T += [(ids[0], ids[1], ids[2]), (ids[0], ids[2], ids[3])]; m.G += [groups(i, j)] * 2
            else: flat(m, q[::-1] if back else q, groups(i, j))
    if caps:
        for r, c, s in ((rings[0], mid[0], mid[0] - mid[1]), (rings[-1], mid[-1], mid[-1] - mid[-2])):
            for j in range(n):
                q = [c, r[j], r[(j + 1) % n]]; flat(m, q if np.cross(q[1] - q[0], q[2] - q[0]) @ s > 0 else [q[0], q[2], q[1]], groups(0 if s is mid[0] - mid[1] else len(rings) - 2, j))
polar = lambda r, a, y: V(r * math.cos(a), y, r * math.sin(a)) # plano do portal: X e Z; Y = profundidade (frente = -Y)

def block(m, r0, r1, a0, a1, y0, y1, bev, g="a", top=None):
    """Pedra em arco com as quinas chanfradas."""
    ring = lambda a, k: [polar(r, a, y) for r, y in ((r0 + bev + k, y0 + k), (r1 - bev - k, y0 + k), (r1 - k, y0 + bev + k), (r1 - k, y1 - bev - k), (r1 - bev - k, y1 - k), (r0 + bev + k, y1 - k), (r0 + k, y1 - bev - k), (r0 + k, y0 + bev + k))]
    d = bev / r1; loft(m, [ring(a0, bev * .7), ring(a0 + d, 0), ring((a0 + a1) / 2, 0), ring(a1 - d, 0), ring(a1, bev * .7)], lambda i, j: (top or "b") if j in (1, 2) else ("c" if j in (5, 6, 7) else g))

def gate():
    """Aro do portal, raio interno 27: 45 pedras em arco, filete de ouro, nove chaves com cristas de onda."""
    m = Mesh()
    for i in range(45):
        a, b = i / 45 * TAU, (i + 1) / 45 * TAU; key = i % 5 == 2; w = R.uniform(-.5, .5)
        if key: block(m, 26.4, 36.2, a - .012, b + .012, -4.6, 4.2, .7, "b", "a")
        else: block(m, 27.2, 33.6 + w, a + .006, b - .006, -3 + w * .4, 3, .55, "a" if i % 2 else "b")
    for r0, r1, y in ((28.1, 28.7, -3.5), (32., 32.4, -3.35)): # filetes
        for i in range(9):
            a = (i * 5 + 3.1) / 45 * TAU; loft(m, [[polar(r, a + (TAU / 9 - .16) * k / 14, q) for r, q in ((r0, y), (r1, y), (r1, y + 1.2), (r0, y + 1.2))] for k in range(15)], lambda *_: "gold")
    for i in range(9): # cristas: cada maré é uma onda de pedra que se enrola para o mesmo lado
        a = (i * 5 + 2.5) / 45 * TAU; u, t = V(math.cos(a), 0, math.sin(a)), V(-math.sin(a), 0, math.cos(a)); big = 1.25 if i in (2,) else 1
        path = [(35.2, -2.6, 3.2, 2.9), (38.2, -2.2, 2.7, 2.5), (41, -1, 2.1, 2.1), (43., 1, 1.5, 1.6), (43.4, 3.1, 1., 1.1), (42.2, 4.7, .6, .7), (40.8, 4.9, .25, .3)]
        rings = []
        for k, (h, s, w, d) in enumerate(path):
            h = 35.2 + (h - 35.2) * big; s *= big; p0, p1 = path[max(0, k - 1)], path[min(len(path) - 1, k + 1)]; f = V(p1[0] - p0[0], p1[1] - p0[1], 0); f /= np.linalg.norm(f); side = V(-f[1], f[0], 0); c = u * h + t * s; o = u * side[0] + t * side[1]
            rings.append([c + o * w * x + V(0, d * y, 0) for x, y in ((1, 0), (.55, -.9), (-.5, -.9), (-1, 0), (-.5, .9), (.55, .9))])
        loft(m, rings, lambda i_, j: "gold" if j == 1 and i_ > 0 else "b" if j in (0, 5) else "a")
    return m
def stroke(m, pts, w, y, h, g="a"):
    """Risco gravado em relevo no plano do portal."""
    q = np.array(pts, float); d = np.gradient(q, axis=0); d /= np.linalg.norm(d, axis=1, keepdims=True); s = np.column_stack([-d[:, 1], d[:, 0]])
    ww = np.broadcast_to(np.array(w, float), len(q)); rings = [[V(p[0] + e[0] * k * x, yy, p[1] + e[1] * k * x) for x, yy in ((1, y), (.6, y - h), (-.6, y - h), (-1, y))] for p, e, k in zip(q, s, ww)]; loft(m, rings, lambda *_: g)
def runes():
    """Nove sinais de maré (inventados), um em cada chave do aro, e o fio de luz de dentro."""
    m = Mesh(); L = np.linspace
    for i in range(9):
        a = (i * 5 + 2.5) / 45 * TAU; one = Mesh(); k = i % 3
        wave = [(x, .55 * math.sin(x * 2.1 + i)) for x in L(-1.7, 1.7, 13)]
        stroke(one, wave, .2, -4.55, .3)
        if k == 0: stroke(one, [(1.1 * math.cos(q) * (1 - q / 9), 2 + 1.1 * math.sin(q) * (1 - q / 9)) for q in L(0, 5.2, 16)], .19, -4.55, .3)
        elif k == 1: stroke(one, [(x, 1.4 + 1.3 * (1 - (x / 1.5) ** 2)) for x in L(-1.5, 1.5, 9)], .19, -4.55, .3); stroke(one, [(0, 1.2), (0, 1.9)], .24, -4.55, .3)
        else: stroke(one, [(-1.3, 1.3), (0, 2.9)], .19, -4.55, .3); stroke(one, [(1.3, 1.3), (0, 2.9)], .19, -4.55, .3)
        stroke(one, [(-.9 + .9 * j, -1.6) for j in range(3)] if k else [(-.6, -2.2), (0, -1.4), (.6, -2.2)], .2, -4.55, .3)
        c, s = math.cos(a - math.pi / 2), math.sin(a - math.pi / 2); T = np.array([[c, 0, -s], [0, 1, 0], [s, 0, c]]); one.P = [T @ (p + V(0, 0, 31.2)) for p in one.P]; one.N = [T @ n for n in one.N]; m.merge(one)
    N = 72; loft(m, [[polar(r, q / N * TAU, y) for r, y in ((27.15, -1.9), (26.7, -1.5), (26.7, 1.2), (27.15, 1.6))] for q in range(N + 1)], lambda *_: "a", False)
    return m

deep = lambda r: 34 * max(0, 1 - r / 27) ** 1.7 # o fundo do portal afunda como um redemoinho
def well():
    """Redemoinho de fundo: funil liso que clareia até o miolo."""
    m = Mesh(); rs = [0, .7, 1.6, 3, 5, 7.5, 10.5, 14, 18, 22.5, 27]; n = 64
    for r in rs:
        for j in range(n): m.P.append(polar(r, j / n * TAU + r * .05, deep(r) + 1.2)); m.N.append(V(0, -1, 0))
    for i in range(len(rs) - 1):
        for j in range(n):
            a, b, c, d = i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j; m.T += [(a, c, b), (a, d, c)]; m.G += ["a"] * 2
    for t in range(len(m.T)):
        a, b, c = m.T[t]
        if np.cross(m.P[b] - m.P[a], m.P[c] - m.P[a])[1] > 0: m.T[t] = (a, c, b)
    return m
def tide(arms, r0, r1, turn, wide, lift, seed, frill=0.):
    """Camada de marés: braços em espiral que nascem finos na borda, engordam e somem no miolo, com a crista recortada em espuma."""
    m = Mesh(); q = np.random.default_rng(seed); K = 40
    for k in range(arms):
        a0 = (k + q.uniform(-.18, .18)) / arms * TAU; w0 = wide * q.uniform(.6, 1.25); end = r1 * q.uniform(.86, 1); ph = q.uniform(0, 6)
        L, H = [], []
        for i in range(K + 1):
            u = i / K; r = end + (r0 - end) * u; a = a0 + turn * math.log(end / r); w = w0 * (r / r1) ** .75 * math.sin(math.pi * min(1, u * 1.06 + .02)) ** .7
            foam = 1 + frill * abs(math.sin(u * 23 + ph)) * (1 - u); y = deep(r) - lift
            L.append(polar(r - w * .5, a, y)); H.append(polar(r + w * .5 * foam, a, y - .25 * w))
        at = len(m.P); m.P += L + H; m.N += [V(0, -1, 0)] * (2 * K + 2)
        for i in range(K):
            for t in ((at + i, at + i + 1, at + K + 1 + i), (at + i + 1, at + K + 2 + i, at + K + 1 + i)):
                back = np.cross(m.P[t[1]] - m.P[t[0]], m.P[t[2]] - m.P[t[0]])[1] > 0; m.T.append((t[0], t[2], t[1]) if back else t); m.G.append("a")
    return m

def curl():
    """Onda guardiã: parede de pedra que sobe do mar e se enrola por cima, em lâminas; altura 40."""
    m = Mesh(); n = 34
    for layer, (off, k, w) in enumerate(((0, 1, 1), (3.4, .86, .9), (-3.4, .8, .86), (6.4, .66, .72), (-6.2, .6, .7))):
        rings = []
        for i in range(n):
            u = i / (n - 1)
            if u < .55: v = u / .55; c = V(-9 + 5 * v ** 2, 0, -4 + 31 * v)
            else: v = (u - .55) / .45; q = math.pi * (1 - 1.72 * v); rr = 8.8 * (1 - .62 * v); c = V(-4 + 8.8 + rr * math.cos(q), 0, 27 + rr * math.sin(q) * 1.05)
            rings.append(c)
        P = np.array(rings) * V(k, 1, k); d = np.gradient(P, axis=0); d /= np.linalg.norm(d, axis=1, keepdims=True); s = np.column_stack([d[:, 2], np.zeros(n), -d[:, 0]]); U = np.linspace(0, 1, n)
        T = (5.6 * (1 - U) ** .8 + .25) * w; D = (2.3 * (1 - U * .75)) * w; rib = .3 * (np.arange(n) % 2) * (1 - U)
        loft(m, [[p + e * (t + b) * x + V(0, off * (1 - .35 * uu) + dd * y, 0) for x, y in ((1, 0), (.4, -1), (-.7, -1), (-1, 0), (-.7, 1), (.4, 1))] for p, e, t, dd, uu, b in zip(P, s, T, D, U, rib)], lambda i, j: "gold" if i in (9, 10) else "b" if j in (1, 2, 5) and i % 4 else "moss" if i < 5 else "a")
    return m
def foam_tips():
    """Pontas acesas das ondas guardiãs."""
    m = Mesh(); q = np.random.default_rng(3)
    for k in range(9):
        t = k / 8; a = math.pi * (.98 - 1.45 * t); rr = 8.8 * (1 - .5 * t) + 1.4; c = V(4.8 + rr * math.cos(a), q.uniform(-3, 3), 27 + rr * 1.05 * math.sin(a)); o = V(math.cos(a - .8), q.uniform(-.2, .2), math.sin(a - .8)); s = q.uniform(1.3, 2.6)
        rings = [[c + o * h * s + polar(w * s, j / 5 * TAU, 0) for j in range(5)] for h, w in ((-.3, .1), (0, .3), (.6, .2), (1.5, .015))]; loft(m, rings, lambda *_: "a")
    return m

def plate():
    """Piso do santuário, raio 12: três degraus redondos e a espiral das marés gravada."""
    m = Mesh(); prof = [(13.2, -3.5), (13.2, -.9), (12.6, -.6), (12.6, -.1), (11, .1), (11, .55), (10.7, .75), (0, .75)]; n = 54
    for (r0, z0), (r1, z1) in zip(prof, prof[1:]):
        for j in range(n):
            a, b = j / n * TAU, (j + 1) / n * TAU; p = lambda r, q, z: V(r * math.cos(q), r * math.sin(q), z); cut = "abca"[(j // 3) % 4] if r0 > 10.8 else "b"
            if r1 > 0: q = [p(r0, a, z0), p(r0, b, z0), p(r1, b, z1), p(r1, a, z1)]; flat(m, q, cut)
            else:
                for lo, hi, g in ((7.2, 10.7, "a" if j // 3 % 2 else "b"), (3.6, 7.2, "b" if (j + 2) // 6 % 2 else "a"), (0, 3.6, "c")): flat(m, [p(hi, a, z1), p(hi, b, z1), p(lo, b, z1), p(lo, a, z1)] if lo else [p(hi, a, z1), p(hi, b, z1), V(0, 0, z1)], g)
    return m
def plate_lines():
    m = Mesh()
    def line(pts, w):
        q = np.array(pts, float); d = np.gradient(q, axis=0); d /= np.linalg.norm(d, axis=1, keepdims=True)
        for i in range(len(q) - 1):
            s = [np.array([-e[1], e[0]]) * w / 2 for e in d[i:i + 2]]; flat(m, [V(*(q[i] - s[0]), .82), V(*(q[i + 1] - s[1]), .82), V(*(q[i + 1] + s[1]), .82), V(*(q[i] + s[0]), .82)], "a")
    line([(7.2 * math.cos(a), 7.2 * math.sin(a)) for a in np.linspace(0, TAU, 65)], .16); line([(10.3 * math.cos(a), 10.3 * math.sin(a)) for a in np.linspace(0, TAU, 73)], .1)
    for k in range(9): line([(r * math.cos(k * TAU / 9 + 1.1 * math.log(r)), r * math.sin(k * TAU / 9 + 1.1 * math.log(r))) for r in np.linspace(3.7, 7.1, 12)], .16)
    line([(3.45 * math.cos(a), 3.45 * math.sin(a)) for a in np.linspace(0, TAU, 49)], .1); line([(1.15 * math.cos(a), 1.15 * math.sin(a)) for a in np.linspace(0, TAU, 25)], .12)
    for k in range(3): # o emblema do meio: três marés que giram em volta do sol
        q = lambda r, off: (r * math.cos(k * TAU / 3 + off + .95 * (r - 1.3)), r * math.sin(k * TAU / 3 + off + .95 * (r - 1.3)))
        rs = np.linspace(1.4, 3.3, 14); out = [q(r, .42 * math.sin((r - 1.4) / 1.9 * math.pi) ** .8) for r in rs]; inn = [q(r, -.42 * math.sin((r - 1.4) / 1.9 * math.pi) ** .8) for r in rs]
        for i in range(13): flat(m, [V(*inn[i], .82), V(*out[i], .82), V(*out[i + 1], .82), V(*inn[i + 1], .82)][::1], "a")
    return m
def stairs():
    """Escadaria em meia-lua até a boca do portal (frente = -Y)."""
    m = Mesh(); n = 40
    for k in range(7):
        r, z = 27 - k * 2.3, -3.5 + (k + 1) * 1.5
        for j in range(n):
            a, b = [math.pi + q / n * math.pi for q in (j, j + 1)]; p = lambda rr, q, h: V(rr * math.cos(q) * 1.15, rr * math.sin(q), h); g = "ab"[(j // 4 + k) % 2]
            flat(m, [p(r, a, z - 1.5), p(r, b, z - 1.5), p(r, b, z - .25), p(r, a, z - .25)], g); flat(m, [p(r, a, z - .25), p(r, b, z - .25), p(r - .25, b, z), p(r - .25, a, z)], "gold" if k % 3 == 2 else "b"); flat(m, [p(r - .25, a, z), p(r - .25, b, z), p(r - 2.4 if k < 6 else 0, b, z), p(r - 2.4 if k < 6 else 0, a, z)], "b" if g == "a" else "a")
    return m

def globe(n):
    import lua; return lua.globe(n)
def rock(seed, stretch, amp=.32, n=2, floor=None):
    """Pedra facetada."""
    P, T = globe(n); q = np.random.default_rng(seed); W = [(q.normal(size=3) * k, q.uniform(0, 6)) for k in (1.4, 2.3, 3.8) for _ in range(3)]; m = Mesh()
    Q = [p * (1 + amp * sum(math.sin(p @ w + o) for w, o in W) / 4) * np.array(stretch) for p in P]
    for t in T:
        f = [Q[i] for i in t]; nz = np.cross(f[1] - f[0], f[2] - f[0]); nz /= np.linalg.norm(nz); flat(m, f, "moss" if nz[2] > .72 else "b" if nz[2] > .1 else "a" if nz[2] > -.4 else "c")
    return m
def spire(seed):
    """Pico do mar, ao longe: agulha de pedra em camadas."""
    m = Mesh(); q = np.random.default_rng(seed); rings = []; n = 9; lean = q.normal(size=2) * .05
    for i, h in enumerate(np.linspace(0, 1, 11)):
        r = 13 * (1 - h) ** .8 * (1.12 if i % 3 == 0 else .92) + .3; rings.append([V(r * (1 + .22 * math.sin(3 * a + seed + i * .4)) * math.cos(a) + lean[0] * h * 70, r * math.sin(a) * (1 + .18 * math.cos(2 * a + i)) + lean[1] * h * 70, h * 70) for a in np.linspace(0, TAU, n, endpoint=False)])
    loft(m, rings, lambda i, j: "moss" if i % 3 == 0 and j % 2 else "ab"[(i + j) % 2] if i % 3 else "c"); return m
def lamp():
    """Farol das marés: coluna torcida com uma concha aberta em cima."""
    m = Mesh(); rings = []
    for h, r in ((-3, 1.5), (0, 1.35), (.5, 1.35), (.7, .75), (3, .55), (6, .5), (8, .62), (8.4, 1.1), (8.7, 1.15)): rings.append([V(r * (1.12 if j % 2 else .9) * math.cos(j / 10 * TAU + h * .22), r * (1.12 if j % 2 else .9) * math.sin(j / 10 * TAU + h * .22), h) for j in range(10)])
    loft(m, rings, lambda i, j: "gold" if i in (2, 7) else "b" if j % 2 else "a")
    for k in range(5): # pétalas da concha
        a = k / 5 * TAU; u, t = V(math.cos(a), math.sin(a), 0), V(-math.sin(a), math.cos(a), 0)
        loft(m, [[u * r + t * w * x + V(0, 0, h) + u * y for x, y in ((1, 0), (0, .16), (-1, 0), (0, -.1))] for h, r, w in ((8.6, .7, .45), (9.3, 1.25, .72), (10.2, 1.4, .7), (11, 1.05, .4), (11.5, .6, .06))], lambda i, j: "gold" if i == 3 else "b")
    return m
def pearl(): m = Mesh(); m.merge(pill((0, 0, 9.8), (1.7,) * 3, "a", 2, (16, 10))); return m
tint = lambda *c: {"a": c}; WHITE = tint(255, 255, 255); LIT = {"Runas": tint(122, 255, 236), "Mare1": tint(22, 118, 190), "Mare2": tint(72, 230, 222), "Mare3": tint(255, 238, 186), "OndaLuz": tint(196, 255, 244), "PisoLuz": tint(150, 246, 236), "FarolLuz": tint(255, 198, 112)}; one = lambda p, n, g: 1
def aged(lo, hi, k=.4):
    def f(p, n, g): return (.72 + .28 * min(1, max(0, (p[2] - lo) / (hi - lo))) + .16 * n[2]) * (1 + .09 * noise(p, k))
    return f
def glow(p, n, g):
    r = math.hypot(p[0], p[2]) / 27; c = [(0, (255, 252, 226)), (.09, (196, 255, 240)), (.24, (60, 210, 214)), (.5, (18, 104, 168)), (.78, (16, 48, 122)), (1, (10, 20, 66))]
    for (a, x), (b, y) in zip(c, c[1:]):
        if r <= b + 1e-6: k = (r - a) / (b - a); return (np.array(x) + (np.array(y) - np.array(x)) * k) / 255
    return np.array(c[-1][1]) / 255
if __name__ == "__main__":
    reset(); O = V(0, 0, 0)
    items = [("Aro", gate(), STONE, aged(-34, 34)), ("Runas", runes(), WHITE, one), ("Poco", well(), WHITE, glow), ("Mare1", tide(9, 2.6, 26.6, 1.5, 5.6, .5, 1, .35), WHITE, one), ("Mare2", tide(11, 1.6, 26.4, 1.9, 2.4, 1.3, 2, .5), WHITE, one), ("Mare3", tide(7, 1.2, 25.6, 2.3, .8, 2.1, 5), WHITE, one),
        ("Onda", curl(), STONE, aged(-4, 40)), ("OndaLuz", foam_tips(), WHITE, one), ("Piso", plate(), STONE, aged(-3.5, 1)), ("PisoLuz", plate_lines(), WHITE, one), ("Escada", stairs(), STONE, aged(-4, 7)),
        ("Rocha1", rock(1, (3, 2.4, 3.6)), STONE, aged(-3, 3)), ("Rocha2", rock(2, (4, 3.2, 2.4)), STONE, aged(-3, 3)), ("Rocha3", rock(5, (2, 2.2, 3.4)), STONE, aged(-3, 3)), ("Laje", rock(8, (3.4, 2.8, .7), .2), STONE, aged(-1, 1)), ("Pico1", spire(3), STONE, aged(0, 70)), ("Pico2", spire(8), STONE, aged(0, 70)), ("Farol", lamp(), STONE, aged(-3, 11)), ("FarolLuz", pearl(), WHITE, one)]
    items = [i for i in items if i[0] not in ("Aro", "Runas", "Poco", "Mare1", "Mare2", "Mare3", "Escada")] # o portal agora é o do arquivo do dono (tools/modelos/converter.py)
    items = [(n, m, LIT.get(n, c), s) for n, m, c, s in items]; export("Lobby", [(n, m, c, s, O, None) for n, m, c, s in items], sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2:
        d = {n: (m, c, s) for n, m, c, s in items}; tr = lambda x, y, z, k=1, f=1: np.array([[k * f, 0, 0, x], [0, k, 0, y], [0, 0, k, z], [0, 0, 0, 1.]])
        put = [(*d["Onda"], tr(-46, -6, 0)), (*d["Onda"], tr(46, -6, 0, 1, -1)), (*d["OndaLuz"], tr(-46, -6, 0)), (*d["Piso"], tr(0, -80, 0)), (*d["PisoLuz"], tr(0, -80, 0)), (*d["Pico1"], tr(-95, 90, -4)), (*d["Pico2"], tr(100, 120, -4, 1.3)), (*d["Farol"], tr(-15, -66, 0)), (*d["FarolLuz"], tr(-15, -66, 0)), (*d["Rocha1"], tr(-22, -30, 30)), (*d["Rocha2"], tr(24, -40, 34)), (*d["Laje"], tr(0, -58, .2))]
        photo(put, sys.argv[2], (10, -150, 16), (0, 0, 30), 34, (1100, 640), glow=(1, 2, 3, 4, 5, 8, 10, 15))
