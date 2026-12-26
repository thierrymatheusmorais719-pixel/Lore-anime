"""Vigia da Tempestade: o guardião de ossos do ArcoVoltaico de armadura completa. Desenho original deste jogo: máscara de garça de bico
comprido, lua deitada na cabeça, penacho, couraça de penas, lanterna acesa no peito, quatro asas, pés de ave e duas lâminas em forma de raio.

Uso: python vigia.py pasta_saida [foto.png]
Em pé, frente = -Y, pés no chão, 9,9 unidades até o alto do crânio (o jogo aumenta). Esculpe só o lado esquerdo (x > 0); o direito é espelho.
"""
import sys, pickle
from multiprocessing import Pool
from sculpt import *
from colosso import box, chain, curve, side, mirror

TAU = 2 * math.pi
DEEP, BODY, LILAC, PALE = V(66, 40, 142), V(134, 100, 232), V(200, 172, 255), V(242, 232, 255)
unit = lambda v: np.array(v, float) / max(1e-9, np.linalg.norm(v))
key = lambda p: tuple(np.round(p, 4))
def ramp(k): # 0 = fundo escuro, 1 = borda acesa
    k = np.clip(k, 0, 1)[:, None]; return np.where(k < .45, DEEP + (BODY - DEEP) * k / .45, np.where(k < .8, BODY + (LILAC - BODY) * (k - .45) / .35, LILAC + (PALE - LILAC) * (k - .8) / .2))
def spectral(f, m, low, high): # dobras escuras, quinas claras e mais luz no alto: energia presa numa armadura
    P, N = np.array(m.P), np.array(m.N); e = .09; hollow = np.clip(f(P + N * e) / e, -.2, 1); edge = np.clip((e + f(P - N * e)) / e, 0, 1.4)
    k = .02 + .36 * hollow + .62 * np.clip(edge, 0, 1) ** .8 + .1 * (P[:, 2] - low) / (high - low) + .06 * N[:, 2]; return ramp(k)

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
def solid(f, lo, hi, step, target): m = sculpt(f, lo, hi, step, target); return m, spectral(f, m, lo[2], hi[2])
def scales(u, v, w, h): # penas em losango: a ponta de baixo de cada uma fica alta
    a, b = np.mod(u / w + v / h, 1), np.mod(v / h - u / w, 1); return 1 - (a + b) / 2

# ---------------------------------------------------------------- corpo
def skin(f, ang, z, c=(0, 0)): # ponto da pele na direção ang (0 = frente) e na altura z
    d = V(math.sin(ang), -math.cos(ang), 0); o = V(c[0], c[1], z); lo, hi = 0., 2.6
    for _ in range(26): mid = (lo + hi) / 2; lo, hi = (mid, hi) if f((o + d * mid)[None])[0] < 0 else (lo, mid)
    return o + d * lo
def coat(f, rows, skip=lambda a, z: False, c=(0, 0)): # couraça: cada pena deita na pele e cobre a raiz da fileira de baixo
    out = []
    for k, (z, n, long, wide, half, tone) in enumerate(rows):
        for i in range(n):
            a = (i - (n - 1) / 2) * half
            if skip(a, z): continue
            top = skin(f, a, z, c); low = skin(f, a, z - long * .7, c); way = low - top; face = V(math.sin(a), -math.cos(a), .25); out.append(plume(top + face * .015, way + face * .08, face, long, wide, .02, .05, (.8, 1, 1, .9, .58), tone=tone, rows=7))
    return out
def fan(f): # placas do peito: duas asas dobradas que abraçam a lanterna, das costelas até o ombro
    def front(x, z): # ponto da pele visto de frente
        lo, hi = -1.6, 0.
        for _ in range(26): mid = (lo + hi) / 2; lo, hi = (lo, mid) if f(V(x, mid, z)[None])[0] < 0 else (mid, hi)
        return V(x, lo, z)
    out = []
    for deg, a, b, wide, tone, up in ((-62, .8, 1.5, .5, -.06, .02), (-34, .78, 1.72, .56, .0, .05), (-6, .76, 1.86, .58, .05, .09), (22, .74, 1.74, .54, .1, .13), (52, .72, 1.3, .44, .14, .17)):
        k = math.radians(deg); go = V(math.cos(k), 0, math.sin(k)); o = V(0, 0, 7.42); A, B, M = (front(*(o + go * q)[[0, 2]]) for q in (a - .14, b, (a + b) / 2)); way = B - A; n = np.cross(way, V(-go[2], 0, go[0])); n = unit(n) * (1 if n[1] < 0 else -1)
        lift = max(0, (M - (A + B) / 2) @ n) + .04 + up * .5; one = plume(A + n * lift, way, n, np.linalg.norm(way), wide, -.03, .07, (.55, .9, 1, .95, .6), tone=tone); out += [one, flip(one)]
    return out
def tronco():
    def body(p):
        q = side(p); d = smin(ellipsoid(q, (.42, -.02, 7.4), (1.14, .84, 1.0)), ellipsoid(p, (0, 0, 6.1), (.84, .62, .95)), .4); d = smin(d, ellipsoid(p, (0, .02, 5.1), (.98, .72, .62)), .25)
        d = smin(d, cone(q, (.3, .12, 8.35), (1.5, .08, 8.02), .4, .4), .25); return smin(d, cone(p, (0, .08, 8.2), (0, .02, 9.1), .36, .32), .12)
    ring = lambda p, cz, r: np.hypot(p[:, 0], p[:, 2] - cz) - r
    def f(p):
        y = p[:, 1]; d = body(p); hole = np.maximum(ring(p, 7.42, .44), y + .3); d = smax(d, -hole, .04) # nicho da lanterna
        belt = np.maximum(np.abs(np.hypot(p[:, 0] / 1.32, y) - .74) - .1, np.abs(p[:, 2] - 5.42) - .15); d = np.minimum(d, belt - .02)
        return np.minimum(d, np.maximum(np.maximum(np.abs(p[:, 0]) * .8 + np.abs(p[:, 2] - 5.42) - .34, y + .7), -y - .98))
    parts = [solid(f, (-2.05, -1.2, 4.4), (2.05, 1.2, 9.35), .042, 5200)]
    def moon(p): # lua que abraça a lanterna, e o aro dela
        y = p[:, 1]; return np.minimum(np.maximum(np.maximum(ring(p, 7.36, .84), -ring(p, 7.62, .66)), np.abs(y + .86) - .15) - .025, np.maximum(np.maximum(ring(p, 7.42, .56), -ring(p, 7.42, .45)), np.abs(y + .8) - .14) - .02)
    m, C = solid(moon, (-1, -1.15, 6.35), (1, -.5, 8.3), .024, 1900); parts.append((m, np.clip(C * .8 + 52, 0, 255)))
    for x in (0, .36, -.36): parts.append(plume(V(x, -.52 + abs(x) * .3, 8.52), V(x * .9, -.62, -1), V(x, -1, .55), .62 + .1 * (x == 0), .46, .0, .045, (.8, 1, 1, .85, .5), tone=.04, rows=6)) # peitoral de penas embaixo do pescoço
    near = lambda a, z: abs(a) < 1.75 and z > 6.6 # a frente do peito tem placas próprias
    parts += coat(body, [(8.2, 13, .95, .62, .46, .1), (7.72, 12, .95, .62, .5, .04), (7.24, 13, .95, .58, .48, .0), (6.78, 12, .9, .5, .52, -.04), (6.5, 13, .85, .5, .48, -.02), (6.12, 12, .75, .46, .52, -.08)], near)
    parts += fan(body)
    for i in range(9): # gola de penas em pé, aberta na frente
        a = (i / 8 - .5) * 4.3 + math.pi; out = V(math.sin(a), -math.cos(a), 0); parts.append(plume(V(out[0] * .62, out[1] * .5 + .1, 8.2), out * .42 + V(0, 0, 1), -out, 1.05 + .4 * max(0, -math.cos(a)), .5, -.12, .045, (.8, 1, .95, .8, .5), tone=.02))
    for layer, (n, long, wide, z, tilt, tone) in enumerate(((10, 2.5, .95, 5.35, .3, -.1), (9, 1.5, .86, 5.44, .42, .06))): # saia: penas largas em duas camadas
        for i in range(n):
            a = (i + .5 * (1 - layer)) / n * TAU; out = V(math.sin(a), -math.cos(a), 0); parts.append(plume(V(out[0] * (.95 + .06 * layer), out[1] * (.72 + .06 * layer), z), out * tilt + V(0, 0, -1), out, long * (1 + .16 * max(0, -math.cos(a))), wide, .05, .055, (.8, .95, 1, .94, .6), tone=tone))
    return join(*parts)
def cabeca():
    beak = curve([((0, -.42, 9.46), .36), ((0, -.98, 9.3), .25), ((0, -1.55, 8.98), .15), ((0, -1.98, 8.56), .035)], 9); jaw = curve([((0, -.4, 9.12), .2), ((0, -.95, 8.94), .13), ((0, -1.42, 8.68), .03)], 6)
    moon = curve([((0, -.16, 10.08), .15), ((.5, -.12, 10.16), .15), ((.95, -.08, 10.5), .125), ((1.16, -.04, 10.98), .085), ((1.1, 0, 11.44), .02)], 13)
    def f(p):
        q = side(p); s = q.copy(); s[:, 0] *= 1.25 # bico mais alto que largo
        d = ellipsoid(p, (0, .06, 9.45), (.5, .62, .55)); d = smin(d, chain(s, beak, .05) * .85, .1); d = np.minimum(d, chain(s, jaw, .05) * .85)
        d = smin(d, cone(p, (0, .06, 8.7), (0, .06, 9.3), .36, .36), .1)
        d = smin(d, chain(q, curve([((.06, -.78, 9.62), .06), ((.34, -.5, 9.76), .1), ((.62, .0, 9.98), .07), ((.78, .5, 10.22), .015)], 9)), .05) # sobrancelha de lâmina
        d = smax(d, -ellipsoid(q, (.33, -.62, 9.5), (.2, .16, .085), (0, 18, 0)), .03) # olho
        groove = cone(q, (.2, -.75, 9.34), (.1, -1.5, 8.98), .035, .02); d = smax(d, -groove, .03) # narina
        return smin(d, chain(q, moon, .03), .05)
    parts = [solid(f, (-1.35, -2.15, 8.35), (1.35, .95, 11.55), .032, 5600)]
    for i, (x, tilt, long, wide) in enumerate(((0, 1.5, 1.75, .46), (.2, 1.1, 1.6, .42), (.36, .66, 1.42, .4), (.44, .24, 1.25, .38), (.46, -.25, 1.1, .36))): # penacho para trás
        one = plume((x, .28 + .03 * i, 9.86 - i * .17), V(x * .9, 1, tilt), V(x * 1.2, -.5 * tilt, 1), long, wide, -.14, .04, tone=.04)
        parts += [one] if x == 0 else [one, flip(one)]
    for i in range(2): # guarda do pescoço
        one = plume((.42, -.16 + i * .3, 9.25), V(.28, -.02 + i * .18, -1), V(1, -.3 + i * .5, .2), .86 - i * .08, .42, .06, .045, tone=.0); parts += [one, flip(one)]
    return join(*parts)
def olhos(p): return ellipsoid(side(p), (.33, -.55, 9.5), (.17, .1, .06), (0, 18, 0))
SH, EL, WR = V(1.78, .02, 8.02), V(2.3, .1, 6.25), V(2.5, -.12, 4.72)
def braco():
    f = lambda p: smin(ellipsoid(p, SH, (.54, .54, .54)), cone(p, SH + V(.08, 0, -.4), EL, .44, .34), .15)
    parts = [solid(f, (1.1, -.75, 5.7), (2.95, .8, 8.75), .036, 800)]
    for z, r, n, long, wide, lean, tone in ((6.95, .42, 6, .8, .5, .14, -.1), (7.62, .52, 6, .95, .72, .42, -.04), (8.12, .5, 6, 1.1, .8, .62, .03), (8.52, .24, 5, 1.15, .74, 1.25, .1)):
        for i in range(n):
            a = (i / (n - 1) - .5) * 3.5; out = V(math.cos(a), math.sin(a), 0); k = 1 + .25 * max(0, math.cos(a)); parts.append(plume(V(SH[0] + .06 * (8.1 - z), SH[1], z) + out * r, out * lean * k + V(0, 0, -1), out + V(0, 0, .5), long * k, wide, .06, .055, (.75, 1, 1, .9, .56), tone=tone, rows=7))
    for i, (x, l) in enumerate(((.1, 1.25), (.34, 1.0))): parts.append(plume(SH + V(x, .0, .42), V(.75 + x, .2, 1.1), V(-.6, -.6, .6), l, .4, -.1, .05, tone=.08)) # ponta erguida
    return join(*parts)
def antebraco():
    grip = WR + V(.02, -.06, -.42)
    def f(p):
        d = cone(p, EL, WR, .36, .27); t = np.clip((p - EL) @ (WR - EL) / ((WR - EL) @ (WR - EL)), 0, 1)
        d = smin(d, cone(p, EL + V(.05, .15, .1), EL + V(.2, .75, .62), .2, .02), .08); d = np.minimum(d, box(p, WR + V(0, 0, .06), (.3, .31, .07), .06)); d = smin(d, box(p, grip + V(.04, 0, .1), (.17, .27, .24), .1), .06) # cotovelo, pulso e palma
        for k in range(4): # dedos fechados no cabo, que corre em Y
            y = grip[1] - .24 + k * .16; d = np.minimum(d, chain(p, [((grip[0] + .16, y, grip[2] + .12), .088), ((grip[0] + .1, y, grip[2] - .17), .084), ((grip[0] - .15, y, grip[2] - .17), .076), ((grip[0] - .19, y, grip[2] + .03), .06)], .03))
        return np.minimum(d, chain(p, [((grip[0] - .1, grip[1] - .22, grip[2] + .22), .1), ((grip[0] - .24, grip[1] - .3, grip[2] + .06), .075)], .03))
    parts = [solid(f, (1.75, -.75, 3.85), (3.05, 1.1, 7.1), .032, 2300)]
    for z, n, tone in ((6.05, 5, .02), (5.6, 5, -.04), (5.2, 5, -.08)): # manopla de penas
        for i in range(n): a = i / n * TAU + z; t = (EL[2] - z) / (EL[2] - WR[2]); c = EL + (WR - EL) * t; out = V(math.cos(a), math.sin(a), 0); parts.append(plume(c + out * (.33 - .07 * t), unit(WR - EL) + out * .12, out, .72, .44, .02, .04, (.8, 1, 1, .9, .55), tone=tone, rows=6))
    for i in range(3): parts.append(plume(EL + V(.28, .02 + i * .1, -.15 - i * .3), V(.55, .5, .8), V(.8, -.3, -.4), .95 - i * .14, .34, -.08, .04, tone=.04)) # barbatana de penas
    return join(*parts)
HP, KN, AN = V(.58, 0, 4.95), V(.86, -.1, 2.8), V(.95, .06, .62)
def coxa():
    f = lambda p: smin(cone(p, HP, KN, .64, .47), ellipsoid(p, KN + V(0, -.02, 0), (.48, .5, .47)), .1)
    parts = [solid(f, (-.2, -.9, 2.2), (1.7, .9, 5.7), .045, 700)]
    for z, n, tone in ((4.5, 7, -.02), (3.95, 7, -.06), (3.45, 7, -.1)):
        for i in range(n): a = (i + .5 * (z < 4)) / n * TAU; t = (HP[2] - z) / (HP[2] - KN[2]); c = HP + (KN - HP) * t; out = V(math.sin(a), -math.cos(a), 0); parts.append(plume(c + out * (.62 - .15 * t), unit(KN - HP) + out * .1, out, .86, .6, .02, .045, (.8, 1, 1, .9, .58), tone=tone, rows=6))
    return join(*parts)
def canela():
    def f(p):
        d = smin(cone(p, KN, AN, .44, .3), ellipsoid(p, (.92, .2, 2.05), (.4, .42, .66)), .12); shin = np.maximum(cone(p, (.86, -.24, 2.75), (.95, -.14, .95), .4, .3), p[:, 1] + .04); d = smin(d, shin - .04, .04)
        for z in (.86, 1.02): d = np.minimum(d, box(p, (.95, .05, z), (.4 , .42, .06), .06))
        return d
    parts = [solid(f, (.2, -.9, .25), (1.7, .9, 3.35), .038, 1300)]
    for i, (x, long, z) in enumerate(((0, 1.25, -.2), (.28, 1.0, -.24), (-.28, 1.0, -.24))): parts.append(plume(KN + V(x, -.54 + abs(x) * .5, z), V(x * .8, -.36, 1), V(x * 1.6, -1, -.1), long, .52, -.06, .05, (.75, 1, .95, .7, .4), tone=.05)) # joelheira
    for i, (x, z, long) in enumerate(((0, 2.42, 1.3), (.3, 2.3, 1.15), (-.3, 2.3, 1.15), (.46, 2.2, 1.0), (-.46, 2.2, 1.0))): parts.append(plume(V(.88 + x, -.66 + x * x * 1.7 + abs(x) * .1, z), V(.06, .1, -1), V(x * 2, -1, 0), long, .46, .02, .05, (.8, 1, .95, .75, .45), tone=-.02)) # greva
    return join(*parts)
def pe():
    def f(p):
        d = smin(cone(p, AN, (.95, -.05, .36), .3, .3), ellipsoid(p, (.95, -.12, .26), (.34, .42, .22)), .1)
        for x, y in ((.95, -1.5), (.42, -1.22), (1.5, -1.22), (1.0, .98)): # três dedos na frente e um atrás, com garra
            b = V(x, y, .2); a = V(.95, -.12, .3); mid = (a + b) / 2 + V(0, 0, .13); go = unit(b - a); d = smin(d, chain(p, [(a, .19), (mid, .16), (b, .13)], .05), .05); d = np.minimum(d, chain(p, [(b + V(0, 0, .03), .11), (b + go * .22 + V(0, 0, .02), .07), (b + go * .44 - V(0, 0, .13), .015)], .02))
        return np.maximum(d, -p[:, 2])
    return solid(f, (.1, -2.05, -.08), (1.95, 1.5, 1.0), .034, 1900)

# ---------------------------------------------------------------- asas e lâmina
def asa(bone, count, long, ang, wide, covers, target):
    """bone = ossos com raio; ang = direção da pena no plano da asa (graus, 0 = para fora, -90 = para baixo), da raiz à ponta."""
    line = curve(bone, 21); pts = np.array([a for a, _ in line]); at = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]); at /= at[-1]; spot = lambda s: np.array([np.interp(s, at, pts[:, k]) for k in range(3)]); parts = []
    def f(p):
        d = chain(p, line, .06); tip = pts[-1]; return np.minimum(d, chain(p, [(tip, bone[-1][1]), (tip + V(.22, -.08, .32), .1), (tip + V(.2, -.2, .66), .01)], .03)) # garra na dobra
    lo, hi = pts.min(0) - .6, pts.max(0) + V(.7, .6, .85); parts.append(solid(f, lo, hi, .05, target))
    def fan(s, table): a = math.radians(np.interp(s, np.linspace(0, 1, len(table)), table)); return V(math.cos(a), .1, math.sin(a))
    for i in range(count):
        s = i / (count - 1); L = np.interp(s, np.linspace(0, 1, len(long)), long); parts.append(plume(spot(.12 + .88 * s) + V(0, .1 + .012 * (i % 2) + .1 * s, 0), fan(s, ang), V(0, -1, 0), L, wide * (1 - .15 * s), .035 if i % 2 else .05, .045, (.45, .85, 1, .92, .6), tone=-.1 + .1 * s, rows=11))
    for row, (n, k, w, tone) in enumerate(covers): # coberteiras: fileiras curtas por cima, na frente e atrás
        for i in range(n):
            s = i / (n - 1); L = np.interp(s, np.linspace(0, 1, len(long)), long) * k; way = fan(s, np.array(ang) + 4)
            for face in (-1, 1): parts.append(plume(spot(.08 + .92 * s) + V(0, face * (.07 + .05 * row), .04), way, V(0, face, 0), L, w, .02, .04, (.6, .95, 1, .92, .62), tone=tone, rows=7))
    return join(*parts)
W1, W2 = V(.55, .72, 7.75), V(.5, .74, 6.55)
asa_alta = lambda: asa([(W1, .3), ((1.5, 1.35, 8.9), .27), ((2.7, 1.5, 10.6), .22), ((3.9, 1.42, 11.75), .19), ((4.7, 1.3, 11.95), .16)], 17, (2.0, 2.9, 3.9, 4.9, 5.4, 5.0), (-84, -66, -48, -30, -8, 14), .74, ((13, .56, .6, .02), (11, .3, .52, .1)), 900)
asa_baixa = lambda: asa([(W2, .24), ((1.3, 1.3, 6.75), .2), ((2.3, 1.45, 6.9), .17), ((3.2, 1.4, 6.6), .13)], 11, (1.7, 2.3, 3.1, 4.3, 4.6), (-96, -80, -64, -46, -30), .62, ((9, .52, .52, .02), (7, .27, .44, .1)), 600)
def lamina():
    """Lâmina de raio: o cabo passa pela origem e o fio corre para -Y, dobrando duas vezes como um relâmpago."""
    line = [(-.55, 0, .3), (-2.35, .1, .36), (-2.36, .36, .4), (-4.1, .3, .34), (-4.11, .54, .36), (-5.4, .6, .26), (-6.5, .86, .03)] # (y, meio, meia largura)
    m = Mesh(); C = []; U = np.array([-1, -.62, 0, .62, 1]); Q = np.array([[(s * h, y, z + u * w) for u, h in zip(U, (0, .08, .13, .08, 0))] for s in (1, -1) for y, z, w in [(-.55 + (y + .55) * 1.18, z * 1.2, w * 1.3) for y, z, w in line]]).reshape(2, len(line), 5, 3)
    for s in range(2):
        for i in range(len(line) - 1):
            for j in range(4): # faces planas: lâmina facetada
                a, b, c, d = Q[s, i, j], Q[s, i, j + 1], Q[s, i + 1, j + 1], Q[s, i + 1, j]; n = np.cross(b - a, d - a); n = n if np.linalg.norm(n) > 1e-9 else np.cross(c - b, d - b); n = unit(n)
                if n[0] * (1 - 2 * s) < 0: n = -n
                m.add([a, b, c, d], [n] * 4, [t if np.cross([a, b, c, d][t[1]] - a, [a, b, c, d][t[2]] - a) @ n > 0 else (t[0], t[2], t[1]) for t in ((0, 1, 2), (0, 2, 3))], "base"); k = {0: (1, .5, .5, 1), 1: (.42, .3, .3, .42), 2: (.3, .42, .42, .3), 3: (.5, .85, .85, .5)}[j]; C.append(ramp(np.array(k)))
    def f(p):
        d = np.maximum(np.hypot(p[:, 0], p[:, 2]) - .1 - .014 * np.sin(p[:, 1] * 38 + np.arctan2(p[:, 0], p[:, 2]) * 2), np.maximum(-.5 - p[:, 1], p[:, 1] - .95)); d = np.minimum(d, ellipsoid(p, (0, 1.02, 0), (.15, .17, .15)))
        for z in (1, -1): d = np.minimum(d, chain(p, [((0, -.5, 0), .13), ((0, -.42, .42 * z), .1), ((0, -.72, .6 * z), .07), ((0, -.62, .95 * z), .012)], .02)) # guarda em ziguezague
        return d
    return join((m, np.concatenate(C)), solid(f, (-.3, -.95, -1.1), (.3, 1.3, 1.1), .026, 1300))

LAMP = V(0, -.62, 7.42)
def luz(f, lo, hi, n): m = sculpt(f, lo, hi, .025, n); return m, np.tile(V(232, 216, 255), (len(m.P), 1))
PARTS = [("Tronco", tronco, V(0, 0, 5.4), None), ("Cabeca", cabeca, V(0, .08, 8.75), "Tronco"), ("Braco", braco, SH, "Tronco"), ("Mao", antebraco, EL, "Braco"), ("Coxa", coxa, HP, "Tronco"), ("Canela", canela, KN, "Coxa"), ("Garra", pe, AN, "Canela"),
    ("AsaAlta", asa_alta, W1, "Tronco"), ("AsaBaixa", asa_baixa, W2, "Tronco"), ("Raio", lamina, V(0, 0, 0), None),
    ("LuzOlhos", lambda: luz(olhos, (-.6, -.75, 9.3), (.6, -.4, 9.7), 220), V(0, .08, 8.75), "Cabeca"), ("LuzPeito", lambda: luz(lambda p: ellipsoid(p, LAMP, (.34, .3, .34)), LAMP - .45, LAMP + .45, 260), V(0, 0, 5.4), "Tronco")]
PAIRS = {"Braco", "Mao", "Coxa", "Canela", "Garra", "AsaAlta", "AsaBaixa"}
GRIP = WR + V(.02, -.06, -.42)
def make(i): reset(); m, C = PARTS[i][1](); return m.P, m.N, m.T, m.G, C
def main():
    out = []; done = Pool(4).map(make, sorted(range(len(PARTS)), key=lambda i: -(PARTS[i][0] in ("Tronco", "Cabeca", "AsaAlta", "Mao"))), 1); order = sorted(range(len(PARTS)), key=lambda i: -(PARTS[i][0] in ("Tronco", "Cabeca", "AsaAlta", "Mao"))); done = [done[order.index(i)] for i in range(len(PARTS))]; paint = {"base": (255, 255, 255)}
    for (name, _, joint, parent), (P, N, T, G, C) in zip(PARTS, done):
        m = Mesh(); m.P, m.N, m.T, m.G = P, N, T, G; table = {key(p): c / 255 for p, c in zip(P, C)}; white = lambda p, n, g, t=table, s=1: t[key(V(p[0] * s, p[1], p[2]))]
        if name in PAIRS:
            up = lambda s: s + parent if parent in PAIRS else parent
            out.append(("E" + name, m, paint, white, joint, up("E"))); out.append(("D" + name, mirror(m), paint, lambda p, n, g, t=table: t[key(V(-p[0], p[1], p[2]))], joint * V(-1, 1, 1), up("D")))
        else: out.append((name, m, paint, white, joint, parent))
    export("Vigia", out, sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2:
        reset(); put = [(m, c, s, None) for n, m, c, s, *_ in out if n != "Raio"]; b = next(o for o in out if o[0] == "Raio")
        for s in (1, -1): M = np.eye(4); M[:3, :3] = rot(12, 0, 22 * s); M[:3, 3] = GRIP * V(s, 1, 1); put.append((b[1], b[2], b[3], M))
        view = sys.argv[3] if len(sys.argv) > 3 else "frente"; cam = {"frente": ((3, -30, 7.5), (0, 0, 6.2), 42), "costas": ((-9, 28, 9), (0, 0, 6.2), 42), "perto": ((3, -9, 9.6), (0, 0, 8.1), 42), "lado": ((30, -4, 7), (0, 0, 6.2), 42)}[view]
        photo(put, sys.argv[2], *cam, (1300, 1000))
if __name__ == "__main__": main()
