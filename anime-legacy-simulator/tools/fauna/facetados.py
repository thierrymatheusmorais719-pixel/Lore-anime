"""Animais facetados (poucas faces grandes e planas): orca, tubarão-branco e arraia-manta.

Uso: python facetados.py pasta_saida Nome [foto.png]     Frente em -Y. CAM=x,y,z escolhe a câmera da foto.
Cada bicho é uma fila de anéis ligados; toda face tem uma cor lisa e a normal exata dela, então as quinas aparecem.
"""
from bichos import *

def loft(rings, group="base", m=None):
    """Liga anéis de mesmo número de pontos. group(i, j) ou nome. Fecha as pontas."""
    R = [np.array(r, float) for r in rings]; n = len(R[0]); R = [np.repeat(R[0].mean(0)[None], n, 0)] + R + [np.repeat(R[-1].mean(0)[None], n, 0)]
    tri = []
    for i in range(len(R) - 1):
        for j in range(n):
            a, b, c, d = R[i][j], R[i][(j + 1) % n], R[i + 1][(j + 1) % n], R[i + 1][j]; g = group(min(max(i - 1, 0), len(rings) - 2), j) if callable(group) else group
            tri += [((a, b, c), g), ((a, c, d), g)] if (i + j) % 2 else [((a, b, d), g), ((b, c, d), g)]
    volume = sum(np.dot(t[0], np.cross(t[1], t[2])) for t, _ in tri); m = m or Mesh()
    for t, g in tri:
        if volume < 0: t = (t[0], t[2], t[1])
        k = np.cross(t[1] - t[0], t[2] - t[0]); size = np.linalg.norm(k)
        if size > 1e-5: m.add(t, [k / size] * 3, [(0, 1, 2)], g)
    return m

def hull(rows, sides=12, power=2.25, cz=None):
    """rows: (y, meia largura, topo, fundo[, altura do meio]). Anéis de um corpo arredondado."""
    out = []
    for y, w, top, low, *mid in rows:
        z = mid[0] if mid else (top + low) / 2; ring = []
        for k in range(sides):
            a = 2 * math.pi * (k + .5) / sides; s, c = math.sin(a), math.cos(a); e = 2 / power
            ring.append((w * math.copysign(abs(s) ** e, s), y, z + (top - z if c > 0 else z - low) * math.copysign(abs(c) ** e, c)))
        out.append(ring)
    return out

def wing(sections, up, group="base", m=None):
    """Nadadeira: sections = [(ponto da frente, ponto de trás, meia grossura)] da raiz à ponta; up = lado de cima."""
    up = V(*up) / np.linalg.norm(up)
    return loft([[a, a + (b - a) * .3 + up * h, a + (b - a) * .72 + up * h * .7, b, a + (b - a) * .72 - up * h * .7, a + (b - a) * .3 - up * h] for a, b, h in ((V(*a), V(*b), h) for a, b, h in sections)], group, m)

def patch(m, pts, group, of, ax=(1, 2), where=lambda P: np.full(len(P), -1.)):
    """Mancha de bordas retas: pts = polígono convexo no plano ax; vale dos dois lados do corpo."""
    q = [np.array(p, float) for p in pts]; mid = sum(q) / len(q)
    def side(i):
        a, b = q[i], q[(i + 1) % len(q)]; n = V(b[1] - a[1], a[0] - b[0]); n = n / np.linalg.norm(n) * (1 if n @ (mid - a) < 0 else -1)
        return lambda P: np.column_stack([np.abs(P[:, ax[0]]) if ax[0] == 0 else P[:, ax[0]], P[:, ax[1]]]) @ n - a @ n
    keep = lambda P, i=None: side(0)(P)
    for t, g in enumerate(m.G): # só faces inteiras do lado certo entram
        if g == of and max(where(np.array([m.P[i] for i in m.T[t]]))) >= 0: m.G[t] = "_no"
    cut(m, keep, "_", (of,))
    for i in range(1, len(q)): cut(m, lambda P: -side(i)(P), of, ("_",))
    m.G = [group if g == "_" else of if g == "_no" else g for g in m.G]

def facet(p, n, g): # cada face um tom um pouco diferente
    n = np.asarray(n); return .9 + .16 * max(0, n[2]) - .07 * max(0, -n[2]) + .075 * math.sin(n[0] * 9 + n[1] * 23 + n[2] * 14)
def shade(p, n, g): return 1 if g in ("rim", "iris", "pupil", "glint", "tooth", "eye") else facet(p, n, g)
def sides(f, m): return [link(n, k, *f[0], at * V(s, 1, 1), "Body") for n, s, k, at in (("FinL", 1, m, V(*f[1])), ("FinR", -1, mirror(m), V(*f[1])))]
def eye(piece, at, r):
    for s in (-1, 1): e = pill((0, 0, 0), (r * 1.1, r * 2, r * 2), "eye", 2, (8, 6)); e.P = [q + V(s * at[0], at[1], at[2]) for q in e.P]; e.merge(pill((s * (at[0] + r * .48), at[1] - r * .35, at[2] + r * .4), (r * .3, r * .5, r * .5), "glint", 2, (6, 4))); piece[1].merge(e)

# ================================================================ ORCA (30 studs)
def orca():
    m = loft(hull([(-14.3, .95, .45, -.95), (-13.3, 1.85, 1.35, -1.55), (-11.4, 2.7, 2.5, -2.2), (-8.4, 3.45, 3.4, -2.95), (-4.6, 3.9, 3.95, -3.5), (-.5, 3.8, 3.9, -3.5), (3.6, 3.1, 3.3, -2.85), (7.2, 2.1, 2.5, -1.75), (10.2, 1.2, 1.8, -.5), (12.6, .62, 1.35, .35), (14, .3, 1.0, .6)]))
    line = lambda P: P[:, 2] - np.interp(P[:, 1], [-14.6, -13, -10, -7, -5.4, -2, 2, 6, 8.5], [-.3, -.55, -.95, -1.5, -2.35, -2.8, -2.5, -1.35, -1.6])
    refine(m, line, 1.4); cut(m, line, "white")
    patch(m, [(-11.6, .75), (-10.9, 1.55), (-9.2, 1.9), (-7.9, 1.6), (-8.2, .75), (-9.8, .25)], "white", "base", where=lambda P: 1.2 - np.abs(P[:, 0]))
    patch(m, [(3, -2.3), (4.6, -.6), (7.6, .75), (8.8, .7), (7.4, -.9), (5, -2.1)], "white", "base", where=lambda P: .4 - np.abs(P[:, 0]))
    patch(m, [(2.9, 5), (2.4, 2.6), (3.6, 1.2), (5.0, .9), (5.3, 1.8), (4.7, 5)], "saddle", "base")
    wing([((0, -2.7, 3.2), (0, 3.1, 3.0), .75), ((0, -1.1, 5.4), (0, 2.6, 5.2), .55), ((0, .5, 8.4), (0, 2.6, 8.3), .38), ((0, 1.7, 11), (0, 2.8, 11.1), .2), ((0, 2.2, 11.5), (0, 2.7, 11.5), .1)], (1, 0, 0), "base", m)
    for s in (-1, 1): wing([((-s * .4, 11.6, .85), (-s * .4, 14.9, .85), .42), ((s * 1.6, 12.5, .9), (s * 1.4, 15.5, .9), .34), ((s * 4, 14, 1.05), (s * 4, 16.3, 1.05), .22), ((s * 6.1, 16, 1.25), (s * 6.1, 17.1, 1.25), .1)], (0, 0, 1), "base", m)
    root = V(3.0, -5.6, -2.0); d, back = V(.74, .28, -.6), V(-.25, 1, .1); at = lambda k, b: root + d * k + back * b
    f = wing([(at(-.8, -1.3), at(-.8, 1.5), .5), (at(1.6, -1.7), at(1.6, 2.1), .5), (at(4.4, -1.6), at(4.4, 2.7), .4), (at(6.6, -.7), at(6.6, 2.3), .28), (at(7.5, .3), at(7.5, 1.6), .12)], np.cross(d, back))
    c = {"base": (38, 42, 52), "white": (236, 240, 244), "saddle": (150, 156, 166), "eye": (10, 11, 15), "glint": (255, 255, 255)}
    out = chain(m, [-.5, 3.6, 7.2, 10.2, 12.6], .3, c, shade, lambda y: (0, y, float(np.interp(y, [-3, 4, 14], [0, .2, .85]))))
    eye(out[0], (2.36, -12.1, .35), .24)
    return out + sides(((c, shade), root), f), (-29, -36, 9)

# ================================================================ TUBARÃO-BRANCO (31 studs)
def tubarao_branco():
    HINGE = V(0, -7.5, -1.15)
    rows = [(-15.3, .4, .7, .1, .35), (-14.2, 1.25, 1.4, -.45, .2), (-12.4, 2.05, 2.1, -.8, 0), (-10, 2.72, 2.8, -1.0, -.1), (-7.65, 3.12, 3.25, -1.05, -.15), (-7.6, 3.12, 3.25, -3.05, -.15), (-4, 3.45, 3.65, -3.4), (0, 3.2, 3.45, -3.05), (4, 2.5, 2.8, -2.25), (8, 1.55, 1.95, -1.05), (11, .85, 1.35, -.1), (13.6, .45, 1.05, .35), (14.6, .25, .9, .5)]
    m = loft(hull(rows, 12), lambda i, j: "step" if i == 4 else "base")
    m.G = [g if g != "step" else "gum" if max(abs(m.P[i][0]) for i in t) < 2.75 and max(m.P[i][2] for i in t) < 0 else "white" if max(m.P[i][2] for i in t) < 0 else "base" for g, t in zip(m.G, m.T)]
    zig = lambda y: .3 * (np.abs((y * .55) % 1 - .5) * 2 - .5) + .16 * (np.abs((y * 1.27 + .3) % 1 - .5) * 2 - .5)
    line = lambda P: P[:, 2] - np.interp(P[:, 1], [-15.4, -14, -12, -8, -5, 0, 6, 11, 14], [.2, .05, -.2, -.3, -.55, -.75, -.4, .25, .55]) - zig(P[:, 1]) * np.clip((P[:, 1] + 8) / 3, 0, 1)
    refine(m, line, .9, ("base",)); cut(m, line, "white", ("base",))
    rim = lambda y: np.interp(y, [-13.7, -13, -12, -10, -7.6], [.3, 1.05, 1.5, 2.02, 2.4])
    cut(m, lambda P: np.maximum.reduce([np.abs(P[:, 0]) - rim(P[:, 1]), P[:, 2] + .3, P[:, 1] + 7.55]), "gum", ("white",))
    for i in range(4): # guelras inclinadas
        y = -6.3 + i * .72
        for of in ("base", "white"): patch(m, [(y, 1.35), (y + .2, 1.35), (y + .02, -1.5), (y - .16, -1.5)], "slit", of, where=lambda P: 1.6 - np.abs(P[:, 0]))
    def teeth(mesh, y0, y1, count, z, big, way, slim, inset=.12):
        ys = np.concatenate([np.linspace(y1, y0, count), [y0 - .12]])
        for s in (-1, 1):
            for y in ys:
                x = float(slim(y)) - inset; e = .06; t = V(float(slim(y + e) - slim(y - e)) * s, 2 * e, 0); t /= np.linalg.norm(t); o = V(t[1] * s, -t[0] * s, 0); c = V(s * x, y, z); w = big * .34
                loft([[c - t * w - o * .1, c - t * w + o * .1, c + t * w + o * .1, c + t * w - o * .1], [c + V(0, 0, way * big) + o * .04 + k for k in (t * -.02, t * .02, t * .021, t * -.021)]], "tooth", mesh)
    def front(mesh, spots, z, big, way): # dentes da frente
        for x, y in spots:
            for s in (-1, 1): c = V(s * x, y, z); w = big * .32; loft([[c + V(a * w, b, 0) for a, b in ((-1, -.1), (-1, .1), (1, .1), (1, -.1))], [c + V(a * .02, b * .1, way * big) for a, b in ((-1, -.1), (-1, .1), (1, .1), (1, -.1))]], "tooth", mesh)
    teeth(m, -13.0, -8.2, 9, -.42, .95, -1, rim, -.02); front(m, [(.24, -13.75), (.7, -13.45)], -.3, .85, -1)
    jr = [(-13.1, .45, -1.05, -1.5, -1.15), (-12.5, 1.15, -1.02, -1.95, -1.15), (-10.6, 1.95, -1.02, -2.6, -1.2), (-8.2, 2.5, -1.05, -3.0, -1.3), (-6.7, 2.4, -1.2, -2.85, -1.6)]
    j = loft(hull(jr, 12), "white"); jaw = lambda y: np.interp(y, [r[0] for r in jr], [r[1] for r in jr])
    cut(j, lambda P: np.maximum(np.abs(P[:, 0]) - jaw(P[:, 1]) * .72, -P[:, 2] - 1.12), "gum")
    teeth(j, -12.6, -8.4, 8, -1.2, .72, 1, jaw, .24); front(j, [(.2, -12.95), (.6, -12.8)], -1.2, .62, 1)
    F = lambda *s: wing(s, (1, 0, 0), "base", m)
    F(((0, -2.9, 3.1), (0, 2.6, 2.8), .7), ((0, -1, 5.2), (0, 2.1, 5), .46), ((0, .9, 7.6), (0, 2.5, 7.4), .24), ((0, 1.9, 8.7), (0, 2.7, 8.7), .09))
    F(((0, 7.6, 1.8), (0, 9, 1.6), .2), ((0, 8.5, 2.75), (0, 9.4, 2.7), .08))
    F(((0, 8.6, -.7), (0, 9.8, -.5), .2), ((0, 9.6, -1.7), (0, 10.4, -1.6), .08))
    F(((0, 12.8, .1), (0, 15.2, .1), .3), ((0, 13.8, 2.4), (0, 15.9, 2.0), .3), ((0, 15.8, 5.2), (0, 17.2, 4.8), .2), ((0, 17.7, 7.9), (0, 18.5, 7.7), .08))
    F(((0, 12.8, 1.2), (0, 15.2, 1.2), .3), ((0, 13.8, -1.2), (0, 15.6, -.9), .28), ((0, 15.2, -3.4), (0, 16.4, -3.3), .18), ((0, 16.2, -4.7), (0, 16.8, -4.7), .08))
    for s in (-1, 1): wing([((s * .9, 4.8, -1.7), (s * .9, 6.8, -1.3), .2), ((s * 2.1, 6.3, -2.7), (s * 2.0, 7.5, -2.5), .08)], (-s * .6, 0, .8), "base", m)
    root = V(2.7, -4.6, -1.7); d, back = V(.84, .3, -.46), V(-.3, 1, .1); at = lambda k, b: root + d * k + back * b
    up = np.cross(d, back); up *= np.sign(up[2]); f = wing([(at(-.8, -1.7), at(-.8, 1.9), .52), (at(2.6, -1.1), at(2.6, 1.8), .42), (at(6, .3), at(6, 2.0), .28), (at(9, 2), at(9, 2.7), .1)], up)
    f.G = ["pale" if f.N[t[0]] @ up < -.2 else g for t, g in zip(f.T, f.G)]
    c = {"base": (122, 130, 140), "white": (232, 236, 240), "pale": (206, 212, 218), "gum": (150, 40, 46), "slit": (56, 62, 72), "tooth": (252, 250, 242), "eye": (12, 13, 17), "glint": (255, 255, 255)}
    out = chain(m, [-3, 0, 2, 4, 6, 8, 9.6, 11, 12.4, 13.7], .3, c, shade, lambda y: (0, y, float(np.interp(y, [-3, 4, 14], [0, .2, .7]))))
    eye(out[0], (2.33, -11.5, .75), .3)
    return out + [link("Jaw", j, c, shade, HINGE, "Body")] + sides(((c, shade), root), f), (-32, -34, 2)

# ================================================================ ARRAIA-MANTA (27 studs de ponta a ponta)
def arraia_manta():
    #       x    frente trás   z    cima  baixo boca  fundo
    HALF = [(0, -5.5, 5.6, 0, 1.75, 1.05, .62, 3.4), (1.4, -5.45, 5.4, 0, 1.6, 1.0, .6, 3.2), (2.4, -5.15, 5.1, 0, 1.38, .9, .48, 2.4), (2.9, -4.6, 4.8, 0, 1.2, .8, 0, 0), (4.6, -3.5, 3.7, .2, .88, .55, 0, 0), (7, -1.9, 2.9, .8, .58, .36, 0, 0), (9.4, .1, 3.1, 1.75, .36, .22, 0, 0), (11.6, 2.4, 4.2, 3.0, .2, .12, 0, 0), (13.4, 4.8, 5.5, 4.4, .06, .05, 0, 0)]
    def ring(x, a, b, z, up, low, gap, deep, s):
        x *= s; L = b - a; return [(x, a, z + gap), (x, a + L * .3, z + up), (x, a + L * .68, z + up * .72), (x, b, z), (x, a + L * .68, z - low * .7), (x, a + L * .3, z - low), (x, a + .15 * (gap > 0), z - gap), (x, a + deep, z - gap * .7), (x, a + deep, z + gap * .7)]
    m = loft([ring(*r, -1) for r in HALF[:0:-1]] + [ring(*r, 1) for r in HALF], lambda i, j: "base" if j < 3 else "white" if j < 6 else "mouth")
    m.G = [g if g != "mouth" or max(abs(m.P[i][0]) for i in t) < 2.95 else "base" for g, t in zip(m.G, m.T)]
    top = lambda P: .1 - P[:, 2]
    for pts in ([(.9, -4.5), (3.2, -4.5), (4.3, -2.8), (1.5, -2.5)], [(1.5, -2.5), (4.3, -2.8), (5.4, -.9), (3.1, .2)], [(3.1, .2), (5.4, -.9), (4.7, 2.0)]): patch(m, pts, "white", "base", (0, 1), top)
    for i in range(4): patch(m, [(1.2, -2.2 + i * .75), (2.5, -2.4 + i * .75), (2.5, -2.22 + i * .75), (1.2, -2.02 + i * .75)], "slit", "white", (0, 1), lambda P: P[:, 2] + .3)
    for s in (-1, 1): # chifres que guiam a comida: escuros por fora, claros por dentro
        h = wing([((s * 2.55, -4.2, .85), (s * 2.55, -4.2, -.75), .42), ((s * 3.0, -6.2, .55), (s * 3.0, -6.0, -1.15), .36), ((s * 2.85, -7.5, 0), (s * 2.8, -7.0, -1.6), .32), ((s * 2.45, -8.4, -.9), (s * 2.45, -7.6, -2.1), .24), ((s * 2.2, -8.5, -1.7), (s * 2.2, -8.0, -2.3), .12)], (1, 0, 0))
        h.G = ["white" if h.N[t[0]][0] * s < .1 else g for t, g in zip(h.T, h.G)]; m.merge(h)
    wing([((0, 3.4, .7), (0, 5.5, .4), .26), ((0, 4.9, 2.0), (0, 5.9, 1.9), .09)], (1, 0, 0), "base", m)
    c = {"base": (78, 98, 124), "white": (226, 234, 240), "mouth": (34, 44, 60), "slit": (120, 132, 146), "eye": (12, 13, 17), "glint": (255, 255, 255)}
    CUTS = [3.7, 5.9, 8.2, 10.6]; parts = slices(m, [-x for x in CUTS[::-1]] + CUTS, .25, 0); body = parts[4]
    out = [link("Body", body, c, shade)]
    for name, seq, s in (("FinL", parts[5:], 1), ("FinR", parts[3::-1], -1)):
        last = "Body"
        for i, g in enumerate(seq): n = name + str(i + 1); out.append(link(n, g, c, shade, (s * CUTS[i], float(np.interp(CUTS[i], [r[0] for r in HALF], [(r[1] + r[2]) / 2 for r in HALF])), float(np.interp(CUTS[i], [r[0] for r in HALF], [r[3] for r in HALF]))), last)); last = n
    tail = loft(hull([(4.6, .5, .5, -.4), (7, .3, .36, -.24), (10, .2, .24, -.16), (13, .13, .16, -.1), (16, .04, .05, -.03)], 6, 2)); last = "Body"
    for i, g in enumerate(slices(tail, [7, 10, 13], .15)): n = "S" + str(i + 2); out.append(link(n, g, c, shade, (0, [4.8, 7, 10, 13][i], 0), last)); last = n
    eye(out[0], (2.98, -4.5, .1), .3)
    return out, (-19, -30, 16)

if __name__ == "__main__":
    reset(); name = sys.argv[2]; pieces, cam = {"Orca": orca, "TubaraoBranco": tubarao_branco, "ArraiaManta": arraia_manta}[name]()
    export(name, pieces, sys.argv[1], "Modelo original do jogo, estilo facetado")
    if len(sys.argv) > 3:
        cam = [float(v) for v in os.environ["CAM"].split(",")] if "CAM" in os.environ else cam; items = []
        for n, m, c, sh, *l in pieces:
            M = np.eye(4); M[:3, 3] = l[0]
            if n == "Jaw": M[:3, :3] = rot(9, 0, 0)
            items.append((m, c, sh, M))
        photo(items, sys.argv[3], cam, (0, 1, 1), 50)
