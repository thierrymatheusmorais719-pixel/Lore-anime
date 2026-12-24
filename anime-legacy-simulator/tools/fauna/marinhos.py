"""Golfinho, tubarão-martelo e cavalo-marinho, lisos e com olhos encaixados na pele.
Uso: python marinhos.py pasta_saida Golfinho|TubaraoMartelo|CavaloMarinho [foto.png]   (CAM, OLHA e LENTE mudam a câmera)"""
from bichos import *

def eye(m, f, at, out, r, lid, iris=.78, pupil=.6): # olho afundado na pele, com pálpebra em volta
    q = snap(f, V(*at)); n = V(*out) / np.linalg.norm(out)
    ring(m, q, n, [(-r * .5, r * 1.75, lid), (r * .16, r * 1.42, lid), (r * .3, r * 1.12, lid), (r * .16, r * .94, lid)], 20)
    eyeball(m, q - n * r * .55, n, r, iris, pupil)

# ================================================================ GOLFINHO (14 studs)
def golfinho():
    Y = [-5.5, -5.2, -4.6, -3.7, -2, 0, 2, 4, 5.5, 6.6]
    def torso(p):
        y = p[:, 1]; w = smooth(y, Y, [.2, .52, .9, 1.22, 1.5, 1.46, 1.08, .56, .28, .2]); top = smooth(y, Y, [.32, .8, 1.16, 1.4, 1.66, 1.68, 1.36, .88, .56, .42]); bot = smooth(y, Y, [-.3, -.55, -.84, -1.14, -1.46, -1.36, -.92, -.36, -.02, .08])
        c, h = (top + bot) / 2, (top - bot) / 2; return smax((np.hypot(p[:, 0] / w, (p[:, 2] - c) / h) - 1) * np.minimum(w, h) * .82, np.abs(y - .5) - 6, .3)
    lip = lambda y: np.interp(y, [-7.3, -6.6, -5.6, -4.9, -4.3], [-.3, -.33, -.38, -.34, -.06])
    def skin(p):
        d = torso(p)
        beak = smin(cone(p * V(.82, 1, 1), (0, -4.7, -.2), (0, -6.75, -.2), .47, .2), cone(p * V(.78, 1, 1), (0, -4.6, -.5), (0, -6.95, -.42), .42, .17), .1)
        return smin(d, beak, .26)
    def body(p):
        d = skin(p); x = np.abs(p[:, 0])
        d = d + .075 * np.exp(-((p[:, 2] - lip(p[:, 1])) / .05) ** 2) * np.clip((-4.25 - p[:, 1]) / .3, 0, 1) # sorriso
        d = smin(d, fin(p, smooth_poly([(-1.1, -.5), (1.2, -.5), (1.12, .3), (1.42, 1.1), (2.05, 1.85), (1.6, 1.95), (.55, 1.45), (-.35, .5)], 3), (0, .3, 1.55), (0, 1, 0), (0, 0, 1), .2, .75, rim=.3), .42)
        d = smin(d, ellipsoid(p, (0, 5.2, .3), (.15, 1.5, .5)), .22) # quilha da cauda
        for s in (-1, 1): d = smin(d, fin(p, smooth_poly([(-.25, -.75), (.8, -.45), (2.1, .55), (2.75, 1.5), (2.25, 1.5), (1.3, 1.1), (.4, 1.2), (.05, .85), (-.25, .95)], 3), (0, 6.2, .26), (s, 0, .05), (0, 1, 0), .19, .6, rim=.3), .3)
        d = smax(d, -ellipsoid(p, (0, -3.75, 1.42), (.17, .1, .13)), .05) # respiro
        for s in (-1, 1): d = d + .05 * np.exp(-((p[:, 0] - s * 1.16) ** 2 + (p[:, 1] + 3.75) ** 2 * .5 + (p[:, 2] + .05) ** 2) / .06)
        return d
    m = part(body, (-3.2, -7.4, -1.8), (3.2, 8.2, 3.9), .066, 3800, .42)
    wave = lambda P: .05 * np.sin(P[:, 1] * 2.1) + .03 * np.sin(P[:, 1] * 5)
    cut(m, lambda P: np.maximum(P[:, 2] - np.interp(P[:, 1], [-7.3, -5, -4.3, -3, 0, 3, 5.2, 6], [-.32, -.36, -.42, -.5, -.42, -.06, .1, -.4]) - wave(P), P[:, 1] - 5.6), "white")
    cut(m, lambda P: np.maximum(P[:, 2] - np.interp(P[:, 1], [-7.3, -5.2, -4, -2, 0, 2.5, 5, 6], [-.12, .1, .3, .42, .62, .86, .5, -.2]) - wave(P), P[:, 1] - 5.6), "side", ("base",))
    thin(m, lambda P: P[:, 2] - lip(P[:, 1]), .024, lambda P: P[:, 1] + 4.45, "mouth", "white"); thin(m, lambda P: P[:, 2] - lip(P[:, 1]), .024, lambda P: P[:, 1] + 4.45, "mouth", "side")
    for s in (-1, 1): thin(m, lambda P: P[:, 2] - .02 - .1 * (P[:, 1] + 3.8), .05, lambda P: np.maximum(np.maximum(-5.1 - P[:, 1], P[:, 1] + 4.05), .2 - s * P[:, 0]), "mark", "side") # risco escuro do bico ao olho
    for s in (-1, 1): eye(m, body, (s * 1.12, -3.75, -.02), (s, -.24, .06), .135, "mark")
    wing = [(-.35, -.75), (.9, -.55), (2.1, .3), (2.85, 1.35), (2.45, 1.5), (1.5, .95), (.7, .7), (-.35, .7)]; root = V(1.02, -2.1, -.82); U, W = V(.86, .28, -.46), V(0, 1, 0)
    a = part(lambda p: fin(p, smooth_poly(wing, 3), root, U, W, .2, .7, .01, rim=.3), (.3, -3.3, -2.8), (4.2, .7, 0), .05, 420)
    c = {"base": (66, 88, 116), "side": (124, 146, 170), "white": (232, 236, 240), "mark": (48, 62, 84), "mouth": (52, 62, 80), "rim": (16, 18, 24), "iris": (54, 40, 34), "pupil": (8, 8, 12), "glint": (255, 255, 255)}
    def shade(p, n, g):
        if g == "base": return .86 + .3 * max(0, n[2]) + .05 * noise(p, 1.1) + .025 * noise(p, 3.7)
        if g == "side": return .94 + .1 * max(0, n[2]) + .04 * noise(p, 1.4) - .1 * max(0, min(1, (p[2] - .2) / 1.2))
        if g == "white": return .9 + .1 * max(0, n[2] + .4) + .025 * noise(p, 1.8)
        return 1
    return chain(m, [-1.4, .4, 2, 3.4, 4.6, 5.6], .22, c, shade, lambda y: (0, y, float(np.interp(y, [-3, 0, 3, 6], [0, .1, .3, .3]))), whole=.9) + [link("FinL", a, c, shade, root, "Body"), link("FinR", mirror(a), c, shade, root * V(-1, 1, 1), "Body")], (-13, -15, 3)

# ================================================================ TUBARÃO-MARTELO (30 studs)
def tubarao_martelo():
    CY, ZM = -9.9, -.62; HINGE = (0, -9.5, -.95)
    def torso(p):
        y = p[:, 1]
        r = smooth(y, [-13.6, -13.1, -12, -10.4, -7.5, -3, 1, 5, 9, 12.2, 14], [.3, .85, 1.36, 1.78, 2.34, 2.7, 2.5, 1.92, 1.1, .6, .45]); cz = smooth(y, [-13, -10, -3, 6, 14], [.3, .2, 0, .25, .55])
        return smax((np.hypot(p[:, 0] / .9, (p[:, 2] - cz) / 1.08) - r) * .85, np.abs(y - .3) - 13.8, .6)
    HEAD = [(0, -1.1), (1, -1.42), (2, -1.32), (2.7, -1.02), (3.6, -1.05), (4.9, -.45), (5.9, .3), (6.15, .95), (5.7, 1.45), (4.4, 1.25), (3, 1.3), (1.9, 2.1), (1, 3.2)]
    HEAD = smooth_poly(HEAD + [(-x, y) for x, y in HEAD[:0:-1]], 3)
    def hammer(p): # lâmina larga; a borda da frente é ondulada
        return smin(fin(p, HEAD, (0, -13, .34), (1, 0, 0), (0, 1, 0), .74, 1.5, rim=.42), np.minimum(ellipsoid(p, (5.62, -12.35, .34), (.62, .8, .6)), ellipsoid(p, (-5.62, -12.35, .34), (.62, .8, .6))), .45)
    bowl = lambda p, g=0: ellipsoid(p, (0, CY, ZM), (1.62 + g, 2.2 + g, 1.4 + g)); under = lambda p: np.maximum(np.maximum(p[:, 1] - CY - .5, p[:, 2] - ZM), np.minimum(bowl(p, .2), 9))
    roof = lambda p, g=0: ellipsoid(p, (0, CY + .2, ZM), (1.2 + g, 1.95 + g, .8 + g)); pit = lambda p, g=0: ellipsoid(p, (0, CY + .2, ZM + .1), (1.16 + g, 1.8 + g, .95 + g))
    GILLS = [(-7.2 + i * .5, 1.4 - i * .06) for i in range(5)]
    def body(p):
        d = smin(torso(p), hammer(p), .9); x = np.abs(p[:, 0])
        d = smin(d, fin(p, smooth_poly([(-2.9, -1.1), (2.5, -1.1), (1.6, 1), (1.45, 3), (1.9, 5.4), (2.9, 7.7), (2.2, 8.1), (.6, 5.9), (-1, 2.6)], 3), (0, -2.8, 2.3), (0, 1, 0), (0, 0, 1), .36, 1.4, rim=.3), .6)
        d = smin(d, fin(p, smooth_poly([(-1, -.4), (.9, -.4), (.7, .5), (1.7, 1.35), (.5, 1.45)], 2), (0, 8.2, 1.35), (0, 1, 0), (0, 0, 1), .17, .5, rim=.35), .3)
        d = smin(d, fin(p, smooth_poly([(-.9, .4), (.9, .4), (.75, -.5), (1.6, -1.3), (.4, -1.4)], 2), (0, 8, -.75), (0, 1, 0), (0, 0, 1), .17, .5, rim=.35), .3)
        d = smin(d, fin(p, smooth_poly([(-1.4, 0), (.6, 2.3), (3.6, 7.2), (5, 8.4), (4.7, 7.2), (3.9, 6.4), (3.3, 4.8), (2.1, 1.9), (1.4, -.1), (1.9, -2.5), (2.6, -4.2), (1.5, -3.8), (0, -1.9)], 3), (0, 13.2, .55), (0, 1, 0), (0, 0, 1), .36, 1.1, rim=.3), .5)
        for s in (-1, 1): d = smin(d, fin(p, smooth_poly([(-.3, -.8), (1.6, .2), (1.9, 1.5), (1, .95), (-.3, .9)], 2), (s * .8, 4.4, -1.2), (s * .72, .2, -.7), (0, 1, 0), .18, .6, rim=.35), .3)
        for y, h in GILLS: d = d + .14 * np.exp(-((p[:, 1] - y - .1 * (p[:, 2] - .3) ** 2) / .12) ** 2) * np.clip((h - np.abs(p[:, 2] - .1)) / .3, 0, 1) * (x > 1.2) * (x < 3)
        d = smax(d, -(np.sqrt((x - 4.35) ** 2 * .35 + (p[:, 1] + 13.75) ** 2 + (p[:, 2] - .2) ** 2) - .17), .08) # narinas na borda do martelo
        return smax(smax(d, -under(p), .12), -roof(p), .1)
    m = part(body, (-6.8, -15, -5.4), (6.8, 19, 10.8), .12, 6000, .55)
    line = lambda P: P[:, 2] + .42 + .1 * np.sin(P[:, 1] * 1.3) + .06 * np.sin(P[:, 1] * 2.9 + 1) - np.interp(P[:, 1], [-14.6, -12.4, -11, -8, 0, 7, 12], [.55, .5, .3, .1, -.5, -.4, .2])
    cut(m, lambda P: line(P) + 9 * np.clip((P[:, 1] - 11.5) / 2, 0, 1), "white")
    cut(m, lambda P: np.minimum(roof(P, .05), np.maximum(np.maximum(np.abs(P[:, 1] - CY - .45) - .3, P[:, 2] - ZM + .06), torso(P) + .12)), "gum")
    for y, h in GILLS: [thin(m, lambda P: P[:, 1] - y - .1 * (P[:, 2] - .3) ** 2, .055, lambda P: np.maximum(np.abs(P[:, 2] - .1) - h + .1, 1.3 - np.abs(P[:, 0])), "slit", g) for g in ("base", "white")]
    rng = np.random.default_rng(5)
    def teeth(mesh, up, rx, ry, z, count, big, lean):
        for a in np.linspace(-1.36, 1.36, count):
            o = V(math.sin(a) * ry, -math.cos(a) * rx, 0); o /= np.linalg.norm(o); side = V(-o[1], o[0], 0); k0 = V(rx * math.sin(a), CY - ry * math.cos(a), z); h = big * (1 - .4 * abs(a) / 1.36) * rng.uniform(.88, 1.1); w = h * .38; k = V(0, 0, -up * h)
            P = [k0 - side * w + k * -.3, k0 + side * w + k * -.3, k0 - o * .15 + k * -.3, k0 + o * .08 + k * .25, k0 + k + o * lean]
            for t in ((0, 1, 3), (1, 4, 3), (4, 0, 3), (1, 2, 4), (2, 0, 4)):
                q = [P[i] for i in t]; f = np.cross(q[1] - q[0], q[2] - q[0]); f /= np.linalg.norm(f) or 1
                if f @ (sum(q) / 3 - (k0 + k * .2 - o * .03)) < 0: q = [q[0], q[2], q[1]]; f = -f
                mesh.add(q, [f] * 3, [(0, 1, 2)], "tooth")
    teeth(m, 1, 1.32, 1.94, ZM + .08, 17, .5, .02)
    for s in (-1, 1): eye(m, hammer, (s * 6.2, -12.4, .36), (s, -.1, .04), .33, "lid", .9, .5)
    def jaw(p):
        d = smax(bowl(p), p[:, 2] - ZM + .02, .14); d = smax(d, -pit(p), .1); d = smin(d, np.maximum(ellipsoid(p, (0, CY - .1, -1.35), (.7, 1.4, .36)), bowl(p, -.1)), .14)
        return smax(d, p[:, 1] - CY - 1, .1)
    j = part(jaw, (-2, -12.6, -2.4), (2, -8.6, -.3), .085, 1100); j.G = ["white"] * len(j.G); cut(j, lambda P: pit(P, .06), "gum"); cut(j, lambda P: np.maximum(ellipsoid(P, (0, CY - .1, -1.35), (.66, 1.34, .44)), -1.32 - P[:, 2]), "tongue", ("gum",))
    teeth(j, -1, 1.24, 1.84, ZM - .08, 15, .42, .06)
    wing = [(-.9, -1.4), (2.6, -.9), (5, .8), (6.7, 2.9), (7, 3.9), (6, 3.7), (4.2, 2.4), (2.5, 1.7), (1.4, 1.7), (-.9, 1.6)]; root = V(1.6, -4.6, -1.3); U, W = V(.88, .16, -.45), V(0, 1, 0)
    a = part(lambda p: fin(p, smooth_poly(wing, 3), root, U, W, .42, 1.5, .012, rim=.3), (.3, -7, -6.4), (8.8, 1.2, .3), .1, 700, .5)
    up = np.cross(U / np.linalg.norm(U), W - U * (U @ W) / (U @ U)); up = up * np.sign(up[2]); cut(a, lambda P: (P - root) @ up + .06, "white")
    c = {"base": (112, 120, 122), "white": (234, 235, 232), "gum": (150, 34, 50), "tongue": (206, 104, 112), "slit": (40, 46, 50), "tooth": (252, 250, 240), "lid": (78, 84, 88), "rim": (18, 20, 24), "iris": (196, 176, 96), "pupil": (8, 9, 12), "glint": (255, 255, 255)}
    def shade(p, n, g):
        if g == "base": return .88 + .24 * max(0, n[2]) + .06 * noise(p, .8) + .04 * noise(p, 2.7) - .12 * max(0, min(1, (p[2] - .6) / 2.4)) - min(.24, max(0, p[2] - 8) * .09)
        if g == "white": return .9 + .1 * max(0, n[2]) + .03 * noise(p, 1.7)
        if g == "gum": return .5 + .6 * max(0, min(1, (-p[1] + CY + .6) / 2))
        return 1
    return chain(m, [-3.4, -.8, 1.7, 4, 6.2, 8.2, 10, 11.6, 13, 14.6], .42, c, shade, lambda y: (0, y, float(np.interp(y, [-10, -3, 6, 14], [.2, 0, .25, .55]))), whole=1.4) + [link("Jaw", j, c, shade, HINGE, "Body"), link("FinL", a, c, shade, root, "Body"), link("FinR", mirror(a), c, shade, root * V(-1, 1, 1), "Body")], (-24, -31, 3)

# ================================================================ CAVALO-MARINHO (em pé, 7 studs)
def cavalo_marinho():
    TRUNK = [(.12, 2.55, .3), (.42, 2.05, .37), (.34, 1.45, .55), (.02, .75, .8), (-.02, .1, .84), (.14, -.55, .66), (.32, -1.15, .48), (.4, -1.6, .4)] # (y, z, raio)
    TAIL = [(.4, -1.6, .4), (.36, -2.15, .34), (.16, -2.66, .29), (-.2, -3.02, .245), (-.64, -3.12, .21), (-1.02, -2.9, .175), (-1.14, -2.5, .145), (-.94, -2.18, .118), (-.62, -2.2, .095), (-.52, -2.45, .06)]
    def tube(p, pts, k):
        d = np.full(len(p), 9.)
        for (y0, z0, r0), (y1, z1, r1) in zip(pts, pts[1:]): d = smin(d, cone(p, (0, y0, z0), (0, y1, z1), r0, r1), k)
        return d
    line = spline([(0, y, z) for y, z, _ in TRUNK], 60)
    def along(p): # posição ao longo do tronco, em voltas
        near = np.linalg.norm(p[:, None, 1:] - line[None, :, 1:], axis=2).argmin(1); step = np.linalg.norm(np.diff(line, axis=0), axis=1).sum() / 59; return near * step
    def trunk(p):
        d = tube(p * V(1.12, 1, 1), TRUNK, .3); a = np.arctan2(p[:, 0], -(p[:, 1] - np.interp(p[:, 2], [-1.6, -.55, .1, 1.45, 2.05, 2.55], [.4, .14, -.02, .34, .42, .12])))
        d = d - .045 * np.abs(np.sin(p[:, 2] * 5.6)) ** 6 * np.clip((2.3 - p[:, 2]) / .4, 0, 1) # anéis de osso
        return d - .05 * np.abs(np.cos(a * 2 + math.pi / 4)) ** 8 * np.clip((2.2 - p[:, 2]) / .4, 0, 1) # quinas compridas
    def body(p):
        d = trunk(p)
        for z in np.arange(-1.4, 2.0, .56): # espinhos macios das costas
            y = np.interp(z, [-1.6, -.55, .1, .75, 1.45, 2.05], [.84, .84, .84, .84, .9, .82]); d = smin(d, cone(p, (0, y - .1, z), (0, y + .13, z + .05), .1, .03), .1)
        return d
    m = part(body, (-1.2, -1.2, -2.1), (1.2, 1.4, 3), .035, 2300, .26)
    cut(m, lambda P: np.maximum(np.maximum(np.abs(P[:, 0]) - np.interp(P[:, 2], [-1.5, -.5, .4, 1.6, 2.3], [.16, .36, .46, .3, .14]), P[:, 1] - np.interp(P[:, 2], [-1.6, 0, 1.45, 2.2], [.3, -.2, .1, .3])), 0 * P[:, 0] - 1), "belly")
    for z in np.arange(-1.2, 2.1, .42): thin(m, lambda P: P[:, 2] - z + .08 * np.abs(P[:, 0]), .014, lambda P: P[:, 1], "seam", "belly")
    def skull(p):
        d = ellipsoid(p, (0, -.12, 2.98), (.44, .66, .5), (-12, 0, 0)); d = smin(d, cone(p, (0, .1, 2.75), (0, .16, 2.5), .33, .3), .2)
        d = smin(d, cone(p, (0, -.6, 2.86), (0, -1.6, 2.56), .23, .135), .2); return smin(d, ellipsoid(p, (0, -1.68, 2.54), (.17, .15, .2), (-14, 0, 0)), .1)
    def head(p):
        d = skull(p)
        for s in (-1, 1): d = smin(d, cone(p, (s * .26, -.38, 3.34), (s * .37, -.1, 3.4), .09, .1), .12); d = d + .03 * np.exp(-((np.hypot(p[:, 1] - .1, p[:, 2] - 2.86) - .3) / .035) ** 2) * (np.abs(p[:, 0]) > .2) # sobrancelha e guelra
        for y, z, dy, h in ((-.28, 3.4, -.05, .2), (-.02, 3.45, .06, .34), (.26, 3.36, .2, .3), (.44, 3.1, .28, .16)): d = smin(d, cone(p, (0, y, z - .06), (0, y + dy, z + h), .12, .035), .1) # coroa
        return smax(d, -ellipsoid(p, (0, -1.86, 2.52), (.09, .1, .09)), .04)
    h = part(head, (-.7, -2, 2.1), (.7, .95, 4), .026, 1500, .22)
    cut(h, lambda P: P[:, 1] + 1.5, "belly")
    for s in (-1, 1): eye(h, head, (s * .44, -.3, 3.04), (s, -.34, .08), .15, "lid", .9, .56)
    crest = [(.72, "fin"), (1.01, "tip")]
    back = membrane([(0, .72, 1.05), (0, .8, .6), (0, .8, .1), (0, .76, -.35)], [(0, 1.25, 1.5), (0, 1.75, .95), (0, 1.8, .05), (0, 1.35, -.72)], 13, crest, .04, 0, .06); back.fine = 0
    side = membrane([(.3, .16, 2.95), (.36, .24, 2.75), (.32, .24, 2.55)], [(.52, .62, 3.12), (.64, .78, 2.76), (.52, .6, 2.4)], 6, crest, .025, -.04, .05); side.fine = 0
    c = {"base": (40, 160, 170), "head": (40, 82, 156), "belly": (250, 180, 78), "seam": (206, 128, 48), "fin": (70, 200, 196), "tip": (176, 240, 226), "lid": (28, 58, 118), "rim": (14, 20, 34), "iris": (250, 196, 70), "pupil": (10, 10, 18), "glint": (255, 255, 255)}
    def shade(p, n, g):
        if g == "base": # azul na cabeça, passando para verde-água no corpo
            k = min(1, max(0, (p[2] - 1.7) / 1.1)); k = k * k * (3 - 2 * k); mix = np.array(c["head"], float) / np.array(c["base"], float)
            return (mix * k + 1 - k) * (.84 + .28 * max(0, n[2]) + .07 * noise(p, 3) + .04 * noise(p, 8))
        if g == "belly": return .9 + .14 * max(0, n[2]) + .03 * noise(p, 4)
        return 1
    neck = (0, .16, 2.52); out = [link("Body", m, c, shade), link("Head", h, c, shade, neck, "Body")]
    last = "Body"
    for i in range(0, 9): # rabo em gomos, cada um com o seu anel
        (y0, z0, r0), (y1, z1, r1) = TAIL[i], TAIL[i + 1]
        def seg(p):
            q = p * V(1.1, 1, 1); d = cone(q, (0, y0, z0), (0, y1, z1), r0, r1); return np.minimum(d, 9) - .02 * np.exp(-(((p[:, 1] - (y0 + y1) / 2) * (y1 - y0) + (p[:, 2] - (z0 + z1) / 2) * (z1 - z0)) / math.hypot(y1 - y0, z1 - z0) / .07) ** 2)
        lo = V(-.6, min(y0, y1) - .55, min(z0, z1) - .55); g = part(seg, lo, V(.6, max(y0, y1) + .55, max(z0, z1) + .55), max(.018, r1 * .16), 190 if i < 6 else 130)
        name = "S%d" % (i + 2); out.append(link(name, g, c, shade, (0, y0, z0), last)); last = name
    fr = mirror(side); at = (.32, .2, 2.75)
    out += [link("Dorsal", back, c, shade, (0, .78, .3), "Body"), link("FinL", side, c, shade, at, "Head"), link("FinR", fr, c, shade, V(*at) * V(-1, 1, 1), "Head")]
    return out, (-8.5, -9, 1.2)

ALL = {"Golfinho": golfinho, "TubaraoMartelo": tubarao_martelo, "CavaloMarinho": cavalo_marinho}
if __name__ == "__main__":
    reset(); name = sys.argv[2]; pieces, cam = ALL[name](); export(name, pieces, sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 3:
        env = lambda key, base: tuple(float(v) for v in os.environ[key].split(",")) if key in os.environ else base; items = []
        for n, m, c, sh, *at in pieces:
            M = np.eye(4); M[:3, 3] = at[0]
            if n == "Jaw": M[:3, :3] = rot(14, 0, 0)
            items.append((m, c, sh, M))
        photo(items, sys.argv[3], env("CAM", cam), env("OLHA", (0, .5, .2)), env("LENTE", (50,))[0])
