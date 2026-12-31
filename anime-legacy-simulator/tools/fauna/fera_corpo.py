"""O CORPO da forma de Quatro Caudas: blocos chanfrados quase pretos com manchas vermelhas, cotovelo, joelho e cintura que dobram, patas chatas com unhas pequenas,
cabeça arredondada com coroa de pontas, orelhas curvas e o queixo que abre no zigue-zague dos dentes. Tudo desenhado aqui, por contas (os riscos do pelo são a imagem "Fera" do SkinTexture).
Cada peça fica medida a partir da junta dela: frente = -Z, osso para baixo = -Y. O braço e a perna daqui são os da direita; os da esquerda são o espelho.
Quem usa é o quatro_caudas.py."""
import numpy as np
from scipy import ndimage
from scipy.spatial import ConvexHull

rng = np.random.default_rng(44)
V = lambda *a: np.array(a, float)
BLACK, BLOOD, HOT, NAIL, ROOT = V(30, 8, 11), V(150, 12, 18), V(255, 44, 42), V(236, 222, 208), V(96, 40, 38)
unit = lambda v: v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
ARM, FORE, THIGH, SHIN, SOLE = .9, .92, .88, .92, .26 # comprimento dos ossos e altura do pulso: os mesmos números do QuatroCaudas.luau

# ---- a cor: preto com manchas vermelhas de beira esfumada
GRID = 64
def cloud(sigma): q = ndimage.gaussian_filter(rng.standard_normal((GRID,) * 3), sigma, mode="wrap"); return q / q.std()
WIDE, THIN = cloud(3.4), cloud(1.3)
look = lambda vol, P, size: ndimage.map_coordinates(vol, ((np.atleast_2d(P) + 9.3) / size * GRID).T, order=1, mode="grid-wrap")
def heat(P, more=0): return np.clip((look(WIDE, P, 6.5) + .55 * look(THIN, P, 5.) + .42 + more) / 1.25, 0, 1) # 0 = preto, 1 = aceso
def coat(P, more=0):
    h = heat(P, more)[:, None]; return np.where(h < .5, BLACK + (BLOOD - BLACK) * (h * 2) ** 1.3, BLOOD + (HOT - BLOOD) * (h * 2 - 1))

def outward(P, T, mid=None): # todos os triângulos virados para fora de uma peça fechada
    f = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); q = P[T].mean(1) - (P.mean(0) if mid is None else mid); return T[:, ::-1] if (f * q).sum() < 0 else T
def join(*parts):
    at = np.cumsum([0] + [len(p[0]) for p in parts]); return tuple(np.vstack([p[k] for p in parts]) for k in range(3)) + (np.vstack([p[3] + o for p, o in zip(parts, at)]),)
def mirror(piece): P, N, C, T = piece; f = V(-1, 1, 1); return P * f, N * f, C, T[:, ::-1]

# ---- blocos chanfrados: a casca de uma nuvem de pontos, dividida até caber a pintura
def block(points, more=0, limit=.16):
    H = ConvexHull(np.array(points, float)); eq = H.equations[:, :3].round(3); tris, norms = [], []
    area = np.linalg.norm(np.cross(H.points[H.simplices[:, 1]] - H.points[H.simplices[:, 0]], H.points[H.simplices[:, 2]] - H.points[H.simplices[:, 0]]), axis=1)
    faces, which = np.unique(eq, axis=0, return_inverse=True); which = which.reshape(-1); size = np.bincount(which, area)
    near = {v: np.unique(which[(H.simplices == v).any(1)]) for v in H.vertices}
    for s, w in zip(H.simplices, which):
        n = faces[w]; q = H.points[s]
        if np.cross(q[1] - q[0], q[2] - q[0]) @ n < 0: q = q[::-1]; s = s[::-1]
        tris.append(q); norms.append([unit(sum(faces[k] * size[k] for k in near[v] if faces[k] @ n > .86)) for v in s]) # só as faces quase iguais se misturam: a quina continua viva
    tris, norms = np.array(tris), np.array(norms)
    while True:
        e = np.linalg.norm(tris - np.roll(tris, -1, 1), axis=2); k = e.argmax(1); big = e.max(1) > limit
        if not big.any(): break
        t, n, k = tris[big], norms[big], k[big]; r = np.arange(len(t)); a, b, c = k, (k + 1) % 3, (k + 2) % 3
        mid, mn = (t[r, a] + t[r, b]) / 2, unit(n[r, a] + n[r, b])
        tris = np.concatenate([tris[~big], np.stack([t[r, a], mid, t[r, c]], 1), np.stack([mid, t[r, b], t[r, c]], 1)]); norms = np.concatenate([norms[~big], np.stack([n[r, a], mn, n[r, c]], 1), np.stack([mn, n[r, b], n[r, c]], 1)])
    P, N = tris.reshape(-1, 3), norms.reshape(-1, 3); one, first, inv = np.unique(np.hstack([P, N]).round(4), axis=0, return_index=True, return_inverse=True)
    P, N = P[first], N[first]; return P, N, coat(P, more), inv.reshape(-1, 3)
def slab(x, z, y, c, tip=0): # uma ponta de bloco: a tampa na altura y, com o canto cortado; tip = para que lado ela fecha
    return [V(sx * (x - (c if k == 0 else 0)), y - tip * (c if k != 2 else 0) if k != 2 else y - tip * c, sz * (z - (c if k == 1 else 0))) for sx in (-1, 1) for sz in (-1, 1) for k in (0, 1)] + [V(sx * (x - c), y, sz * (z - c)) for sx in (-1, 1) for sz in (-1, 1)]
def knuckle(x, r, c, at, down): # a dobra: meio cilindro deitado em X
    return [at + V(sx * w, (-1 if down else 1) * q * np.cos(a), q * np.sin(a)) for a in np.linspace(-np.pi / 2, np.pi / 2, 9) for sx in (-1, 1) for w, q in ((x, r - c), (x - c, r))]

# ---- pontas: uma linha curva que afina (coroa, orelhas, mechas, unhas)
def spike(points, r, flat, color, tip, up=V(0, 0, 1), sides=6, power=.8):
    a, m, b = [np.array(q, float) for q in points]; S = (0, .3, .58, .82); P, N, C = [], [], []
    for s in S:
        c = a * (1 - s) ** 2 + m * 2 * s * (1 - s) + b * s * s; d = unit((m - a) * (1 - s) + (b - m) * s); x = unit(np.cross(d, up)); y = np.cross(x, d); w = r * (1 - s) ** power
        for j in range(sides): t = 2 * np.pi * j / sides; o = x * np.cos(t) + y * np.sin(t) * flat; P.append(c + o * w); N.append(unit(x * np.cos(t) * flat + y * np.sin(t))); C.append(color + (tip - color) * s)
    P.append(b); N.append(unit(b - m)); C.append(tip); n = len(S)
    T = [t for i in range(n - 1) for j in range(sides) for t in ((i * sides + j, i * sides + (j + 1) % sides, (i + 1) * sides + j), (i * sides + (j + 1) % sides, (i + 1) * sides + (j + 1) % sides, (i + 1) * sides + j))] + [((n - 1) * sides + j, (n - 1) * sides + (j + 1) % sides, n * sides) for j in range(sides)]
    P, N, T = np.array(P), np.array(N), np.array(T); f = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); return P, N, np.array(C, float), T[:, ::-1] if (f * N[T].mean(1)).sum() < 0 else T
def tuft(root, way, up, long, wide, h): # uma mecha de pelo que sai da quina
    root, way, up = np.array(root, float), unit(np.array(way, float)), unit(np.array(up, float)); c = BLACK + (BLOOD - BLACK) * h; return spike((root - way * .08, root + way * long * .5 + up * long * .1, root + way * long + up * long * .02), wide, .42, c, c * .8 + HOT * .2 * h, up, 5)

def corpo():
    out = {}; tufts = lambda rows: [tuft(r, w, u, l * rng.uniform(.85, 1.15), wd, heat(V(*r))[0]) for r, w, u, l, wd in rows]
    # TRONCO (do peito à cintura; +Y = para a cabeça) e QUADRIL (da cintura para trás)
    chest = slab(1.02, .52, 1.0, .17, 1) + slab(1.0, .5, .1, .15) + knuckle(.93, .46, .12, V(0, -.14, 0), True)
    out["Tronco"] = join(block(chest, .1), block(slab(.4, .36, 1.3, .1, 1) + slab(.46, .42, .8, .1)), *tufts([((x, .98 - .12 * abs(x), .4), (x * .25, .55, .75), (0, -.6, .8), .42, .13) for x in (-.62, -.32, 0, .32, .62)] + [((x, .55, .5), (x * .2, -.45, .8), (0, 0, 1), .36, .12) for x in (-.72, -.26, .22, .7)] + [((x, .12, .49), (x * .2, -.55, .75), (0, 0, 1), .32, .11) for x in (-.5, .02, .52)]))
    hip = slab(.86, .46, -.84, .16, -1) + slab(.93, .47, -.3, .13) + knuckle(.92, .455, .12, V(0, 0, 0), False)
    out["Quadril"] = join(block(hip, .15), *tufts([((x, y, .45), (x * .3, -.6, .7), (0, 0, 1), .3, .11) for x, y in ((-.6, -.1), (0, -.2), (.58, -.08), (-.3, -.5), (.32, -.52))]))
    # BRAÇO e ANTEBRAÇO: um bloco só quando esticado; dobrado, uma quina redonda
    out["BracoD"] = join(block(slab(.52, .5, .44, .15, 1) + slab(.52, .5, -.2, .13) + knuckle(.49, .465, .1, V(0, -ARM, 0), True), .05), *tufts([((.34, .4, .3), (.45, .3, .9), (0, 1, .3), .3, .11), ((-.05, .42, .4), (0, .35, .9), (0, 1, .3), .34, .12), ((.44, .05, .42), (.5, -.3, .8), (1, 0, .4), .28, .1), ((.0, -.42, .46), (0, -.4, .9), (0, 0, 1), .3, .11), ((.3, -.78, .44), (.3, -.35, .9), (0, 0, 1), .3, .11)]))
    out["AnteD"] = join(block(knuckle(.485, .455, .1, V(0, 0, 0), False) + slab(.5, .48, -.3, .12) + slab(.46, .44, -FORE - .02, .1, -1)), *tufts([((-.2, -.12, .43), (-.1, -.2, 1), (0, 0, 1), .32, .11), ((.24, -.2, .44), (.2, -.35, .9), (0, 0, 1), .3, .11), ((0, -.5, .44), (0, -.45, .9), (0, 0, 1), .28, .1), ((.46, -.42, .2), (.8, -.6, .3), (1, 0, 0), .24, .09)]))
    # COXA e CANELA
    out["PernaD"] = join(block(slab(.48, .49, .4, .14, 1) + slab(.49, .49, -.2, .12) + knuckle(.46, .45, .1, V(0, -THIGH, 0), True), .05), *tufts([((.42, -.1, .4), (.5, -.4, .8), (1, 0, .4), .28, .1), ((.05, -.3, .46), (0, -.4, .9), (0, 0, 1), .3, .11)]))
    out["CanelaD"] = join(block(knuckle(.455, .44, .1, V(0, 0, 0), False) + slab(.46, .45, -.3, .11) + slab(.43, .41, -SHIN - .02, .1, -1)), *tufts([((-.16, -.2, .42), (-.1, -.3, .9), (0, 0, 1), .28, .1), ((.2, -.45, .42), (.15, -.45, .9), (0, 0, 1), .26, .1)]))
    # PATAS: o fim do bloco, chato no chão, com quatro dedos curtos e uma unha pequena e curva em cada um
    def foot(x, back, front):
        parts = [block([p * V(1, 1, 1) + V(0, 0, (front + back) / 2) for p in slab(x, (back - front) / 2, .12, .1, 1) + slab(x, (back - front) / 2, -SOLE, .07, -1)], -.2)]
        for i in range(4):
            c = (i - 1.5) * x * .5; ahead = front - (.16 if i in (1, 2) else .1); w = x * .225; yaw = (i - 1.5) * .09
            parts.append(block([V(c + yaw + sx * (w - (.045 if k == 0 else 0)), y, z) for sx in (-1, 1) for y, z, k in ((-SOLE, front + .2, 1), (-SOLE, ahead, 0), (-SOLE + .05, ahead - .04, 0), (-.08, ahead, 0), (-.0, front + .02, 1), (-.0, front + .2, 1))], -.25))
            a = V(c + yaw, -SOLE + .1, ahead - .01); parts.append(spike((a, a + V(yaw * .5, .035, -.13), a + V(yaw, -.085, -.2)), .056, .85, ROOT, NAIL, V(0, 1, 0), 7, .7))
        return join(*parts)
    out["MaoD"], out["PeD"] = foot(.5, .46, -.46), foot(.46, .43, -.46)
    for name in ("Braco", "Ante", "Perna", "Canela", "Mao", "Pe"): out[name + "E"] = mirror(out[name + "D"])
    out.update(cabeca()); return out

# CABEÇA: um cilindro de cantos redondos cortado na linha da boca. O corte é o próprio zigue-zague dos dentes: fechada, só um fio aceso; aberta, os dentes de cima e os de baixo
SMILE, HINGE = np.radians(35), V(0, -.16, .3)
def surface(a, y): # a = ângulo a partir da frente
    r = .632 * np.clip(1 - np.abs(np.asarray(y) / .55) ** 5, 0, 1) ** (1 / 3); return np.stack([-np.sin(a) * r, np.broadcast_to(y, r.shape), -np.cos(a) * r], -1)
def cabeca():
    teeth = 7; steps = teeth * 4; mouth = np.linspace(-SMILE, SMILE, steps + 1); jaw = np.radians(66) # a boca vai só de um olho ao outro; dali a emenda desce para o queixo
    side = np.linspace(SMILE, jaw, 9)[1:]; back = np.linspace(jaw, 2 * np.pi - jaw, 22)[1:-1]; A = np.concatenate([-side[::-1], mouth, side, back]); off = np.abs(np.where(A > np.pi, A - 2 * np.pi, A))
    line = -.27 + .06 * np.clip(off / SMILE, 0, 1) ** 2; tooth = np.arange(len(mouth)) / 4 # o canto da boca sobe
    zig = np.zeros(len(A)); zig[len(side):len(side) + len(mouth)] = (.5 - np.abs(tooth % 1 - .5) * 2 + .0) * .1 * np.clip((SMILE - np.abs(mouth)) / .12, 0, 1) ** .5
    drop = np.clip((off - SMILE) / (jaw - SMILE), 0, 1) ** .9; line = line * (1 - drop) - .6 * drop
    def shell(top):
        gap = .021 * np.clip((SMILE + .05 - off) / .12, 0, 1); cut = np.clip(line + zig + (gap if top else -gap), -.549, .5); rows = 14 if top else 7; q = np.linspace(0, 1, rows); end = .549 if top else -.549
        Y = end + (cut[None] - end) * (q[:, None] ** (1.5 if top else 1.1)); w = len(A); P = surface(np.broadcast_to(A, Y.shape), Y).reshape(-1, 3)
        T = np.array([t for i in range(rows - 1) for j in range(w) for t in ((i * w + j, i * w + (j + 1) % w, (i + 1) * w + j), (i * w + (j + 1) % w, (i + 1) * w + (j + 1) % w, (i + 1) * w + j))]); T = outward(P, T, V(0, 0, 0))
        e = 1e-3; ang = np.broadcast_to(A, Y.shape).reshape(-1); y = Y.reshape(-1); N = unit(np.cross(surface(ang, np.minimum(y + e, .5499)) - surface(ang, np.maximum(y - e, -.5499)), surface(ang + e, y) - surface(ang - e, y))); N = np.where(((N * P).sum(1) < 0)[:, None], -N, N); N[~np.isfinite(N).all(1)] = V(0, 1 if top else -1, 0)
        rim = P[-w:]; lip = rim * V(.86, 1, .86); B = np.vstack([rim, lip, lip * .5 + V(0, -.02 if top else -.24, 0), V(0, -.02 if top else -.46, 0)[None]]); n = V(0, -1 if top else 1, 0) # por dentro da boca
        I = np.array([t for i in range(2) for j in range(w) for t in ((i * w + j, i * w + (j + 1) % w, (i + 1) * w + j), (i * w + (j + 1) % w, (i + 1) * w + (j + 1) % w, (i + 1) * w + j))] + [(2 * w + j, 2 * w + (j + 1) % w, 3 * w) for j in range(w)])
        if (np.cross(B[I[:, 1]] - B[I[:, 0]], B[I[:, 2]] - B[I[:, 0]]) * n).sum() < 0: I = I[:, ::-1]
        caps = [] # a tampa de cima (ou o fundo do queixo)
        c = np.vstack([P[:w], V(0, end, 0)[None]]); K = outward(c, np.array([(j, (j + 1) % w, w) for j in range(w)]), V(0, 0, 0)); caps.append((c, np.tile(V(0, 1 if top else -1, 0), (w + 1, 1)), coat(c, -.5), K))
        return join((P, N, coat(P, -.75), T), *caps, (B, np.tile(n, (len(B), 1)), np.vstack([np.tile(BLACK, (2 * w, 1)), np.tile(BLOOD, (w + 1, 1))]), I))
    crown = []
    for i in range(15): # a coroa: pontas de tamanhos trocados em volta do alto da cabeça
        a = 2 * np.pi * i / 15 + .1; long = (.34, .2, .28)[i % 3] * (1 + .7 * (1 - np.cos(a)) / 2); p = V(-np.sin(a) * .5, .4, -np.cos(a) * .5); o = V(-np.sin(a), 0, -np.cos(a)); crown.append(spike((p, p + o * .16 + V(0, long * .5, 0), p + o * (.22 + .3 * long) + V(0, long, .1)), .17, .5, BLACK, BLACK * 1.3, o, 6, .9))
    for i in range(7): a = 2 * np.pi * i / 7; p = V(-np.sin(a) * .26, .46, -np.cos(a) * .26 + .05); o = V(-np.sin(a), 0, -np.cos(a) + .3); crown.append(spike((p, p + o * .06 + V(0, .22, 0), p + o * .16 + V(0, .3 + .08 * (i % 2), 0)), .15, .5, BLACK, BLACK * 1.3, unit(o), 6, .9))
    for i in range(9): # a nuca
        a = np.pi + (i - 4) * .27; y = (.18, -.08, .05)[i % 3]; p = V(-np.sin(a) * .58, y, -np.cos(a) * .58); o = V(-np.sin(a), 0, -np.cos(a)); crown.append(spike((p, p + o * .16 + V(0, .05, 0), p + o * .32 + V(0, -.12, 0)), .13, .5, BLACK, BLACK * 1.4, V(0, 1, 0), 5, .9))
    ear = spike(((.4, .3, .04), (.86, .74, .06), (.92, 1.36, .02)), .25, .6, BLACK, BLOOD, V(0, 0, 1), 9, .62)
    eyes = []
    for s in (1, -1): # os olhos: dois discos redondos rentes à cabeça
        rings = [(0, .0), (.5, .0), (.85, 0), (1, .0), (1.04, -.05)]; P = np.array([surface(np.array(s * .36 + r * .235 * np.cos(t)), np.array(.075 + r * .148 * np.sin(t))) * V(1 + (.02 + d) / .632, 1, 1 + (.02 + d) / .632) for r, d in rings for t in np.linspace(0, 2 * np.pi, 28, endpoint=False)]); n = 28
        T = np.array([t for i in range(4) for j in range(n) for t in ((i * n + j, i * n + (j + 1) % n, (i + 1) * n + j), (i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j))]); N = unit(P * V(1, 0, 1)); f = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
        eyes.append((P, N, np.tile(V(255, 38, 34), (len(P), 1)), T[:, ::-1] if (f * N[T].mean(1)).sum() < 0 else T))
    low = shell(False); return {"Cabeca": join(shell(True), *crown, ear, mirror(ear)), "Queixo": (low[0] - HINGE,) + low[1:], "Glow": join(*eyes), "Goela": orb()}
def orb(n=12, m=24): # a luz de dentro da boca: uma bola de lado 1
    N = np.array([(np.sin(x) * np.cos(y), np.cos(x), np.sin(x) * np.sin(y)) for x in np.linspace(0, np.pi, n + 1) for y in np.linspace(0, 2 * np.pi, m + 1)]); w = m + 1
    T = np.array([t for i in range(n) for j in range(m) for t in ((i * w + j, i * w + j + 1, (i + 1) * w + j), (i * w + j + 1, (i + 1) * w + j + 1, (i + 1) * w + j))]); return N * .5, N, np.tile(V(255, 38, 34), (len(N), 1)), outward(N * .5, T, V(0, 0, 0))

# ---- CAUDAS: fatias encostadas, da base à ponta, com a grossura quase igual e a borda serrilhada de pelo. As contas são as mesmas do QuatroCaudas.luau
LINKS, LONG = 36, 8.4 # LONG = comprimento de uma cauda em studs, só para a inclinação da luz e o tamanho das mechas
place = lambda q: q * (1.3 - .3 * q) # onde cada fatia começa: mais curtas perto da ponta, que é onde a cauda mais dobra
def thick(u): q = np.clip(u / .4, 0, 1); return (.27 + .2 * q * q * (3 - 2 * q)) * (1 - np.clip((u - .66) / .34, 0, 1) ** 1.7) + .012
def gomos():
    out, over, around = {}, .3, 12
    for g in range(LINKS):
        a, b = place(g / LINKS), place((g + 1) / LINKS); wide = thick(a) + thick(b); long = LONG * (b - a); z = [-over, 0, .5, 1, 1 + over]; P, N, S = [], [], []
        for q in z:
            u = np.clip(a + (b - a) * q, 0, 1); r = thick(u) / wide * (1 if 0 <= q <= 1 else .96); slope = (thick(min(u + .004, 1)) - thick(max(u - .004, 0))) / .008 / LONG
            for j in range(around + 1): t = 2 * np.pi * j / around; P.append((r * np.cos(t), r * np.sin(t), .5 - q)); N.append(unit(V(np.cos(t), np.sin(t), slope))); S.append((np.cos(t) * .45, np.sin(t) * .45, u * LONG))
        w = around + 1; T = np.array([t for i in range(len(z) - 1) for j in range(around) for t in ((i * w + j, i * w + j + 1, (i + 1) * w + j), (i * w + j + 1, (i + 1) * w + j + 1, (i + 1) * w + j))]); P, N, S = np.array(P), np.array(N), np.array(S); f = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
        parts = [(P, N, coat(S), T[:, ::-1] if (f * N[T].mean(1)).sum() < 0 else T)]
        if g < LINKS - 1:
            for j in range(5): # as mechas: saem da casca e se deitam para a ponta; a medida é a da fatia (largura 1, comprimento 1)
                t = 2 * np.pi * ((j + .5 * (g % 2)) / 5 + g * .07 + rng.uniform(-.03, .03)); d = V(np.cos(t), np.sin(t), 0); r = thick((a + b) / 2) / wide; reach = rng.uniform(.34, .5) / long * (thick(a) / .47) ** .6; h = heat(V(np.cos(t) * .45, np.sin(t) * .45, (a + b) / 2 * LONG))[0]; c = BLACK + (BLOOD - BLACK) * h
                parts.append(spike((d * r * .86 + V(0, 0, .3), d * r * 1.03 + V(0, 0, .3 - reach * .5), d * r * rng.uniform(1.08, 1.2) + V(0, 0, .3 - reach)), .15, .5, c, c * .9, d, 4, .9))
        else: # a ponta fecha
            tip = len(P); ring = (len(z) - 1) * w; q = parts[0]; T = np.vstack([q[3], outward(np.vstack([P, (0, 0, -1.6)]), np.array([(ring + j, ring + j + 1, tip) for j in range(around)]), V(0, 0, 0))]); parts[0] = (np.vstack([P, (0, 0, -1.6)]), np.vstack([N, (0, 0, -1)]), np.vstack([q[2], BLACK]), T)
        out["Gomo%d" % (g + 1)] = join(*parts)
    return out
def longe(): # as caudas inteiras para ver de longe, já no jeito de repouso; medidas a partir de onde nascem
    out = {}
    for i, (rise, open_) in enumerate(zip((16, 47, 53, 21), (50, 16, 13, 47)), 1):
        side, rise, open_ = 1 if i <= 2 else -1, np.radians(rise), np.radians(open_); head = lambda o, r: V(side * np.sin(o) * np.cos(r), np.sin(r), np.cos(o) * np.cos(r)); a = V(0, 0, 0); b = a + head(open_ * .8, rise + .14) * 2.7; c = b + head(open_, rise + .07) * 3.1; d = c + head(open_ * 1.25, rise + .28) * 3.3; P, N, S = [], [], []; U = np.linspace(0, 1, 15)
        for u in U:
            v = 1 - u; p = a * v ** 3 + b * 3 * u * v * v + c * 3 * u * u * v + d * u ** 3; w = unit((b - a) * v * v + (c - b) * 2 * u * v + (d - c) * u * u); x = unit(np.cross(V(0, 1, 0), w)); y = np.cross(w, x)
            for j in range(8): t = 2 * np.pi * j / 8; o = x * np.cos(t) + y * np.sin(t); P.append(p + o * thick(u)); N.append(o); S.append((np.cos(t) * .45, np.sin(t) * .45, u * LONG))
        P, N, S = np.array(P), np.array(N), np.array(S); T = np.array([t for k in range(14) for j in range(8) for t in ((k * 8 + j, k * 8 + (j + 1) % 8, (k + 1) * 8 + j), (k * 8 + (j + 1) % 8, (k + 1) * 8 + (j + 1) % 8, (k + 1) * 8 + j))]); f = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); out["Cauda%d" % i] = (P, N, coat(S), T[:, ::-1] if (f * N[T].mean(1)).sum() < 0 else T)
    return out
