"""Montarias e bichos facetados: baleia-azul, golfinho, tubarão-martelo, cavalo-marinho, urso, dragão, lobo, tigre, raposa, coruja e esquilo.

Uso: python montarias.py pasta_saida Nome [foto.png]     Frente em -Y, cima em +Z. Nos bichos de terra o chão é z = 0.
Peças da sela (Sela, Cabresto, Redea) são separadas: o mesmo urso serve de montaria e de bicho solto.
Pernas: PFL1..3 (frente, esquerda, coxa/canela/pata), PTR1..3 (trás, direita). Rabo: T1.. Asas: WL1..
"""
from facetados import *

LEATHER = {"leather": (122, 74, 48), "dark": (78, 48, 36), "edge": (164, 112, 72), "metal": (168, 176, 186), "gold": (222, 180, 74), "rope": (170, 124, 80), "stud": (214, 218, 224), "roll": (126, 116, 88), "rollin": (88, 80, 60)}
EYES = {"eye": (14, 14, 18), "glint": (255, 255, 255)}
def flat(p, n, g): return 1 if g in ("rim", "iris", "pupil", "glint", "tooth", "eye", "glow") else facet(p, n, g)

def tube(path, radii, group, sides=8, up=(1, 0, 0), m=None):
    """Cano facetado ao longo de path. radii: número, (lado, altura) ou lista com um desses por ponto; up aponta o lado."""
    P = [V(*p) for p in path]; rings = []
    for i, p in enumerate(P):
        t = P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]; t /= np.linalg.norm(t); a = V(*up); a -= t * (a @ t); a /= np.linalg.norm(a); b = np.cross(t, a)
        r = radii[i] if isinstance(radii, list) else radii; ra, rb = r if hasattr(r, "__len__") else (r, r)
        rings.append([p + a * ra * math.cos(q) + b * rb * math.sin(q) for q in (2 * math.pi * (k + .5) / sides for k in range(sides))])
    return loft(rings, group, m)
def box(c, s, group, m=None, turn=(0, 0, 0)):
    R = rot(*turn); c = V(*c); return loft([[c + R @ V(x * s[0] / 2, y * s[1] / 2, z * s[2] / 2) for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for y in (-1, 1)], group, m)
def spike(at, tip, r, group, m=None, sides=5, up=(1, 0, 0)): return tube([at, V(*at) * .3 + V(*tip) * .7, tip], [r, r * (.42 if not hasattr(r, "__len__") else 1) if not hasattr(r, "__len__") else (r[0] * .45, r[1] * .45), .02], group, sides, up, m)

class Hide:
    """Superfície de um corpo feito com hull: diz onde fica a pele, para vestir sela, correias, placas e listras."""
    def __init__(self, rows, power=2.25): self.R = sorted((tuple(r) if len(r) > 4 else (*r, (r[2] + r[3]) / 2) for r in rows)); self.e = 2 / power
    def at(self, y, a, off=0.):
        q = [np.interp(y, [r[0] for r in self.R], [r[i] for r in self.R]) for i in range(5)]; w, top, low, mid = q[1] + off, q[2] + off, q[3] - off, q[4]; s, c = math.sin(a), math.cos(a)
        return V(w * math.copysign(abs(s) ** self.e, s), y, mid + (top - mid if c > 0 else mid - low) * math.copysign(abs(c) ** self.e, c))
    def drape(self, ys, a0, a1, off, thick, group, m=None, n=10): # manta de y0 a y1, do ângulo a0 ao a1 (0 = costas, 180 = barriga)
        A = np.radians(np.linspace(a0, a1, n)); return loft([[self.at(y, a, off + thick) for a in A] + [self.at(y, a, off) for a in A[::-1]] for y in ys], group, m)
    def strap(self, y, a0, a1, w, off, thick, group, m=None, n=12, lean=0., taper=False): # faixa que dá a volta no corpo
        A = np.radians(np.linspace(a0, a1, n)); rings = []
        for i, a in enumerate(A):
            h = w / 2 * (max(.06, math.sin(math.pi * (i + .3) / (n - .4))) if taper else 1); q = y + lean * (i / (n - 1) - .5); rings.append([self.at(q - h, a, off), self.at(q - h, a, off + thick), self.at(q + h, a, off + thick), self.at(q + h, a, off)])
        return loft(rings, group, m)

def saddle(hide, y0, z, k=1., straps=(-.9, .9), roll=False, stirrup=104, wide=66, studs=False):
    """Sela completa: manta, aba, assento com arção, correias com fivela e estribos. (y0, z) = meio do assento."""
    m = Mesh(); h = lambda y: y0 + y * k
    hide.drape([h(-2.3), h(0), h(2.3)], -wide, wide, .05, .1, "dark", m); hide.drape([h(-2.05), h(0), h(2.05)], -wide + 5, wide - 5, .15, .1, "leather", m)
    hide.drape([h(-1.3), h(0), h(1.3)], -wide * .62, wide * .62, .25, .12, "edge", m); hide.drape([h(-1.15), h(0), h(1.15)], -wide * .58, wide * .58, .37, .06, "leather", m)
    rows = [(-1.9, .5, .95), (-1.55, .85, 1.1), (-1.1, 1.0, .62), (-.3, 1.05, .42), (.7, 1.15, .5), (1.4, 1.25, .95), (1.8, 1.15, 1.45), (2.05, .8, 1.3)] # y, meia largura, altura
    loft(hull([(h(y), w * k, z + t * k, z - .55 * k) for y, w, t in rows], 8, 2.6), "leather", m); loft(hull([(h(y + .1), w * k * .8, z + (t + .09) * k, z) for y, w, t in rows[2:6]], 8, 2.6), "edge", m)
    tube([(0, h(-1.65), z + .8 * k), (0, h(-1.75), z + 1.65 * k)], [.24 * k, .2 * k], "dark", 6, m=m); tube([(0, h(-1.75), z + 1.6 * k), (0, h(-1.75), z + 1.85 * k)], [.42 * k, .34 * k], "edge", 8, m=m)
    for y in straps:
        hide.strap(h(y), 40, 320, .42 * k, .27, .1, "dark", m, 18)
        for s in (-1, 1):
            c = hide.at(h(y), math.radians(wide + 14) * s, .42); q = hide.at(h(y), math.radians(wide + 14) * s, .9) - c; yaw = math.degrees(math.atan2(-q[0] * 0, 1)); box(c, (.14 * k, .62 * k, .62 * k), "gold" if studs else "metal", m); box(c + V(s * .05, 0, 0), (.14 * k, .34 * k, .34 * k), "dark", m)
    for s in (-1, 1): # estribo pendurado
        a, b = sorted((s * 38, s * stirrup)); hide.strap(h(.1), a, b, .36 * k, .5, .09, "leather", m, 9); c = hide.at(h(.1), math.radians(stirrup) * s, .62)
        tube([c + V(0, y * k, zz * k) for y, zz in ((-.12, .1), (-.5, -.95), (.5, -.95), (.12, .1))], .1 * k, "metal", 5, m=m)
    if studs:
        for s in (-1, 1):
            for y in np.linspace(-1.85, 1.85, 6): c = hide.at(h(y), math.radians(wide - 9) * s, .27); m.merge(pill(c, (.24 * k,) * 3, "stud", 2, (6, 4)))
            for a in np.linspace(24, wide - 12, 4):
                for y in (-1.9, 1.9): m.merge(pill(hide.at(h(y), math.radians(a) * s, .27), (.22 * k,) * 3, "stud", 2, (6, 4)))
    if roll: tube([(-1.35 * k, h(2.7), z + .75 * k), (1.35 * k, h(2.7), z + .75 * k)], .52 * k, "roll", 8, (0, 1, 0), m); tube([(-1.39 * k, h(2.7), z + .75 * k), (1.39 * k, h(2.7), z + .75 * k)], .3 * k, "rollin", 8, (0, 1, 0), m); [tube([(s * .8 * k - .1, h(2.7), z + .75 * k), (s * .8 * k + .1, h(2.7), z + .75 * k)], .57 * k, "dark", 8, (0, 1, 0), m) for s in (-1, 1)]
    return m

def pair(name, piece, c, sh, at, parent): # peça dos dois lados
    other = mirror(piece); return [link(name.replace("#", "L"), piece, c, sh, at, parent.replace("#", "L")), link(name.replace("#", "R"), other, c, sh, V(*at) * V(-1, 1, 1), parent.replace("#", "R"))]
def legs(c, sh, spec, claws=None, sides=8):
    """spec: {'F': [pontos (x, y, z, raio lado, raio fundo)] x 4 juntas + pata]} -> três peças por perna."""
    out = []
    for end, (joints, foot) in spec.items():
        J = [V(*j[:3]) for j in joints]; R = [j[3:5] for j in joints]
        for i in range(2):
            a, b = J[i], J[i + 1]; d = b - a; ra, rb = R[i], R[i + 1]; mid = [(x + y) / 2 for x, y in zip(ra, rb)]; sw = 1.06
            path = [a - d * (.16 if i == 0 else .1), a + d * .1, a + d * .55, b, b + d * .07]; rad = [(ra[0] * .78, ra[1] * .78), ra, (mid[0] * sw, mid[1] * sw), rb, (rb[0] * .7, rb[1] * .7)]
            out += pair("P%s#%d" % (end, i + 1), tube(path, rad, "base" if i == 0 else "shin", sides), c, sh, J[i], "Body" if i == 0 else "P%s#1" % end)
        w, front, back, h = foot; p = J[2]; m = loft(hull([(p[1] + back, w * .7, p[2] * .9, 0), (p[1] + back * .3, w * .95, p[2] * 1.25, 0), (p[1] - front * .45, w * 1.05, h * 1.05, 0), (p[1] - front * .85, w * .95, h * .75, 0), (p[1] - front, w * .7, h * .4, .05)], 8, 3), "paw"); m.P = [q + V(p[0], 0, 0) for q in m.P]
        for k in (-1, 0, 1):
            if claws: spike((p[0] + k * w * .58, p[1] - front * .86, h * .38), (p[0] + k * w * .62, p[1] - front - claws, .04), claws * .34, "claw", m)
            else: box((p[0] + (k + .5) * w * .5, p[1] - front * .82, h * .5), (.05, front * .42, h * .62), "line", m) if k < 1 else None
        out += pair("P%s#3" % end, m, c, sh, p, "P%s#2" % end)
    return out
def ear(m, at, tip, w, inner, outer="base", thick=.16): # orelha: concha triangular com o lado de dentro claro
    at, tip = V(*at), V(*tip); up = tip - at; side = V(1, 0, 0) * w; f = V(0, -thick, 0); loft([[at - side + f * .6, at + side + f * .6, at + side - f, at - side - f], [at + up * .55 - side * .82 + f * .6, at + up * .55 + side * .82 + f * .6, at + up * .55 + side * .7 - f, at + up * .55 - side * .7 - f], [tip - side * .08 + f * .4, tip + side * .08 + f * .4, tip + side * .08 - f * .4, tip - side * .08 - f * .4]], outer, m)
    q = at + f * .75 + up * .08; loft([[q - side * .66, q + side * .66, q + side * .66 - f * .4, q - side * .66 - f * .4], [q + up * .48 - side * .5, q + up * .48 + side * .5, q + up * .48 + side * .5 - f * .4, q + up * .48 - side * .5 - f * .4], [q + up * .76 - side * .06, q + up * .76 + side * .06, q + up * .76 + side * .06 - f * .3, q + up * .76 - side * .06 - f * .3]], inner, m)
def look(m, at, r, out=(1, -.35, .05)): # olho simples dos dois lados
    for s in (-1, 1):
        o = V(out[0] * s, out[1], out[2]); o /= np.linalg.norm(o); c = V(at[0] * s, at[1], at[2]); m.merge(pill(c, (r * 2,) * 3, "eye", 2, (8, 6))); m.merge(pill(c + o * r * .8 + V(0, -r * .1, r * .42), (r * .55,) * 3, "glint", 2, (6, 4)))
def tail_of(rows, cuts, c, sh, root, sides=8): # rabo ao longo de +Y
    m = loft(hull(rows, sides, 2)); return m
def finish(m, cuts, c, sh, root, lap=.18): return chain(m, cuts, lap, c, sh, lambda y: (0, y, root[2]), "T", "T1", ("Body", root))

# ================================================================ URSO (11 studs de comprimento, 8 de altura)
def urso():
    c = {"base": (136, 90, 64), "shin": (118, 78, 57), "paw": (86, 60, 50), "claw": (58, 48, 46), "line": (60, 42, 36), "muzzle": (178, 132, 98), "nose": (36, 32, 34), "inner": (92, 62, 48), **EYES, **LEATHER}
    R = [(5.5, .9, 5.9, 4.3), (4.9, 1.85, 6.9, 3.2), (3.2, 2.5, 7.45, 2.6), (.6, 2.6, 7.3, 2.35), (-1.8, 2.6, 7.75, 2.5), (-3.6, 2.4, 8.0, 3.0), (-5.0, 1.95, 7.7, 3.9), (-5.9, 1.2, 7.1, 4.8)]; b = loft(hull(R, 12))
    n = loft(hull([(-4.0, 1.75, 7.5, 4.1), (-5.6, 1.85, 7.7, 4.4), (-7.0, 1.5, 7.6, 5.0)], 10), "base")
    h = loft(hull([(-6.0, 1.2, 7.9, 5.2), (-6.6, 1.72, 8.35, 5.05), (-7.7, 1.82, 8.4, 5.0), (-8.6, 1.5, 7.95, 5.1), (-9.0, 1.1, 7.2, 5.2)], 12)); loft(hull([(-8.5, 1.05, 7.1, 5.15), (-9.4, .92, 6.85, 5.2), (-10.2, .72, 6.65, 5.35), (-10.45, .5, 6.5, 5.6)], 10), "muzzle", h)
    loft(hull([(-10.0, .42, 6.8, 6.25), (-10.55, .46, 6.82, 6.2), (-10.68, .28, 6.7, 6.3)], 8), "nose", h); box((0, -10.35, 5.86), (.06, .3, .55), "nose", h); [box((s * .3, -10.32, 5.62), (.62, .16, .07), "nose", h, (0, s * 14, 0)) for s in (-1, 1)]
    look(h, (1.2, -8.62, 7.2), .24)
    for s in (-1, 1): tube([(s * 1.35, -7.05, 8.0), (s * 1.62, -7.0, 8.55), (s * 1.72, -7.0, 9.1)], [(.5, .3), (.62, .3), (.3, .2)], "base", 8, m=h); tube([(s * 1.42, -7.24, 8.2), (s * 1.62, -7.3, 8.6), (s * 1.7, -7.26, 8.92)], [(.3, .1), (.4, .1), (.18, .06)], "inner", 8, m=h)
    out = [link("Body", b, c, flat), link("Neck", n, c, flat, (0, -4.6, 6.1), "Body"), link("Head", h, c, flat, (0, -6.5, 6.5), "Neck")]
    out += legs(c, flat, {"F": ([(1.6, -3.5, 5.0, 1.15, 1.4), (1.75, -3.7, 2.5, .88, .95), (1.75, -3.6, .75, .78, .85)], (.95, 1.5, .9, .8)), "T": ([(1.55, 3.6, 5.0, 1.25, 1.7), (1.7, 3.2, 2.5, .9, 1.0), (1.7, 3.9, .75, .72, .8)], (.92, 1.5, .85, .8))}, .4)
    t = loft(hull([(5.0, .42, 6.3, 5.5), (5.8, .5, 6.3, 5.3), (6.3, .25, 5.95, 5.5)], 8, 2)); out.append(link("T1", t, c, flat, (0, 5.2, 5.9), "Body"))
    H = Hide(R); out.append(link("Sela", saddle(H, .3, 7.75, 1.0, roll=True), c, flat, (0, 0, 0), "Body"))
    halter = Mesh(); N = Hide([(-9.8, .85, 6.8, 5.2), (-9.0, 1.05, 7.15, 5.18), (-8.6, 1.5, 7.95, 5.1), (-6.6, 1.75, 8.4, 5.05)]); N.strap(-9.25, 0, 360, .26, .04, .08, "leather", halter, 14)
    for s in (-1, 1): tube([(s * 1.04, -9.2, 6.2), (s * 1.62, -8.4, 6.2), (s * 1.9, -7.3, 6.5)], (.06, .12), "leather", 5, (1, 0, 0), halter); box((s * 1.06, -9.25, 6.1), (.12, .42, .42), "metal", halter)
    out.append(link("Cabresto", halter, c, flat, (0, -6.5, 6.5), "Head"))
    rein = Mesh(); [tube([(s * x, y, z) for x, y, z in ((1.12, -9.2, 5.95), (1.75, -8.2, 4.7), (2.3, -6.6, 4.1), (2.62, -4.8, 4.7), (2.45, -3.0, 6.4), (1.0, -1.8, 8.2), (.2, -1.6, 8.9))], (.07, .15), "edge", 5, (1, 0, 0), rein) for s in (-1, 1)]
    out.append(link("Redea", rein, c, flat, (0, -4.6, 6.1), "Neck")); return out, (-15, -19, 11), (0, -1.5, 4.6)

# ================================================================ LOBO DE GUERRA (com armadura)
def lobo():
    c = {"base": (74, 72, 78), "shin": (112, 110, 116), "paw": (96, 94, 100), "claw": (40, 38, 42), "line": (50, 48, 54), "fur": (60, 58, 64), "fur2": (96, 94, 100), "face": (124, 122, 128), "nose": (26, 24, 28), "inner": (52, 46, 50), "gum": (132, 44, 56), "tooth": (240, 230, 206), "iris": (246, 206, 44), "plate": (106, 70, 54), "trim": (150, 152, 158), "blue": (58, 66, 156), "gold": (230, 190, 60), **EYES, **{k: v for k, v in LEATHER.items() if k != "gold"}}; rng = np.random.default_rng(5)
    R = [(5.0, .6, 6.7, 5.3), (4.4, 1.25, 7.1, 4.5), (3.0, 1.6, 7.3, 4.0), (.8, 1.5, 7.1, 3.75), (-1.4, 1.75, 7.35, 3.3), (-3.2, 1.8, 7.7, 3.2), (-4.4, 1.4, 7.6, 3.9), (-5.0, .9, 7.3, 4.8)]; b = loft(hull(R, 10)); H = Hide(R)
    def coat(m, hide, y0, y1, count, size, a0=0, a1=120, groups=("fur", "fur", "fur2")): # tufos de pelo deitados para trás
        for _ in range(count):
            y, a = rng.uniform(y0, y1), math.radians(rng.uniform(a0, a1)) * rng.choice((-1, 1)); p = hide.at(y, a, -.1); o = hide.at(y, a, .5) - p; o /= np.linalg.norm(o) or 1; k = size * rng.uniform(.7, 1.25); spike(p, p + o * k * .42 + V(0, k * .95, -k * .22), (k * .3, k * .14), groups[rng.integers(3)], m, 4, np.cross(o, (0, 1, 0)) + V(1e-3, 0, 0))
    coat(b, H, -3.6, -2.0, 26, 1.1, 0, 170); coat(b, H, 3.4, 4.6, 12, .8, 0, 120)
    NR = [(-3.4, 1.55, 7.9, 4.0), (-4.6, 1.5, 8.7, 4.8), (-5.8, 1.3, 9.3, 5.9), (-6.6, 1.05, 9.5, 6.7)]; n = loft(hull(NR, 10)); coat(n, Hide(NR), -6.4, -3.7, 95, 1.35, 0, 180)
    h = loft(hull([(-5.7, .85, 9.6, 7.2), (-6.4, 1.22, 9.95, 7.1), (-7.3, 1.2, 9.85, 7.35), (-8.0, 1.0, 9.45, 7.7), (-8.4, .78, 9.05, 7.75), (-9.2, .66, 8.9, 7.85), (-9.8, .5, 8.75, 8.0)], 10)); cut(h, lambda P: P[:, 2] - np.interp(P[:, 1], [-9.8, -8.4, -7.3, -5.7], [8.5, 8.6, 8.7, 8.3]), "face", ("base",))
    loft(hull([(-9.5, .36, 8.95, 8.45), (-10.0, .38, 8.93, 8.4), (-10.14, .22, 8.82, 8.5)], 8), "nose", h); cut(h, lambda P: np.maximum(P[:, 2] - 8.02, P[:, 1] + 8.2), "gum", ("face",))
    for s in (-1, 1):
        ear(h, (s * .74, -6.35, 9.6), (s * .98, -6.1, 11.2), .5, "inner"); at = V(s * .86, -8.0, 8.92); out_ = V(s * .8, -.6, .12); ring(h, at, out_, [(-.04, .27, "nose"), (.07, .24, "nose"), (.05, .02, "nose")], 8); h.merge(pill(at + out_ * .05, (.36, .36, .36), "iris", 2, (8, 6))); h.merge(pill(at + out_ * .15, (.17,) * 3, "eye", 2, (6, 5))); box(at + V(s * .02, .06, .3), (.5, .5, .1), "base", h, (18, s * 24, s * 30))
        for y, z, k in ((-9.55, 8.08, .55), (-9.2, 8.0, .28), (-8.9, 7.96, .3), (-8.6, 7.92, .28)): spike((s * .46, y, z), (s * .44, y, z - k), .1, "tooth", h)
        for i in range(7): p = V(s * 1.02, -6.9 + i * .16, 8.9 - i * .28); spike(p, p + V(s * .5, .95, -.42), (.3, .12), "fur2" if i % 2 else "face", h, 4, (0, .3, 1))
    j = loft(hull([(-7.6, .6, 7.9, 7.3), (-8.4, .62, 7.86, 7.2), (-9.1, .52, 7.88, 7.35), (-9.6, .36, 7.93, 7.55)], 8), "face"); cut(j, lambda P: 7.84 - P[:, 2], "gum", ("face",)); [spike((s * .38, y, 7.85), (s * .4, y - .03, 7.85 + k), .09, "tooth", j) for s in (-1, 1) for y, k in ((-9.4, .46), (-9.05, .24), (-8.75, .24), (-8.45, .22))]
    out = [link("Neck", n, c, flat, (0, -3.9, 6.5), "Body"), link("Head", h, c, flat, (0, -6.1, 8.2), "Neck"), link("Jaw", j, c, flat, (0, -7.7, 7.9), "Head")]
    L = legs(c, flat, {"F": ([(1.05, -3.3, 5.0, .62, .95), (1.15, -3.0, 2.9, .46, .52), (1.15, -3.2, .7, .36, .42)], (.56, 1.05, .5, .62)), "T": ([(1.0, 3.3, 5.6, .72, 1.25), (1.15, 2.7, 3.3, .5, .62), (1.15, 3.9, .7, .36, .42)], (.54, 1.0, .5, .6))})
    for n_, _m, _c, _s, j_, _p in list(L): # caneleiras presas nas canelas (peças à parte: o lobo solto não usa)
        if n_[1:] in ("FL2", "FR2", "TL2", "TR2"):
            top, low = (V(0, 0, 0), V(0, -.2, -2.2)) if n_[1] == "F" else (V(0, 0, 0), V(0, 1.2, -2.6)); a, b_ = top * .82 + low * .18, top * .22 + low * .78; m = Mesh()
            tube([a, (a + b_) / 2, b_], [(.68, .74), (.6, .64), (.54, .58)], "plate", 8, m=m); [tube([q, q + (b_ - a) * .08], [r, r + .06], g, 8, m=m) for q, r, g in ((a, .71, "trim"), (b_ - (b_ - a) * .14, .6, "blue"), (b_, .59, "gold"))]; L.append(("Greva" + n_[1:3], m, c, flat, j_, n_))
    T = [(4.6, .35, 6.6, 5.9), (5.6, .5, 6.65, 5.7), (7.0, .72, 6.75, 5.4), (8.4, .6, 6.6, 5.5), (9.6, .1, 6.2, 5.9)]; t = loft(hull(T, 8, 2), "fur"); coat(t, Hide(T, 2), 5.0, 9.0, 60, 1.05, 0, 180); out += L + finish(t, [6.2, 7.6], c, flat, (0, 4.8, 6.3))
    s_ = saddle(H, .2, 7.3, .8, roll=True, wide=80)
    armor = Mesh()
    for s in (-1, 1): # placas de ombro e de quadril com friso, e um losango dourado de emblema
        for y0, y1, a0, a1 in ((-3.9, -2.0, 22, 112), (2.3, 3.9, 18, 104)):
            span = sorted((s * a0, s * a1)); H.drape([y0, (y0 + y1) / 2, y1], *span, .3, .14, "plate", armor); low = sorted((s * (a1 - 9), s * a1)); H.drape([y0 - .02, y1 + .02], *low, .32, .17, "gold", armor, 3); mid = sorted((s * (a1 - 18), s * (a1 - 9))); H.drape([y0 - .02, y1 + .02], *mid, .32, .16, "blue", armor, 3)
            top = sorted((s * a0, s * (a0 + 6))); H.drape([y0, y1], *top, .32, .18, "trim", armor, 3); [H.drape([y - .06, y + .06], *span, .32, .19, "trim", armor) for y in (y0, y1)]; band = sorted((s * (a0 + 38), s * (a0 + 44))); H.drape([y0, y1], *band, .32, .18, "trim", armor, 3)
            p = H.at((y0 + y1) / 2, math.radians(a0 + 24) * s, .52); tube([p - V(s * .05, 0, 0), p + V(s * .06, 0, 0)], [(.3, .42), (.24, .34)], "gold", 4, (0, 1, 1), armor)
    for y0, y1, off, k, g in ((-4.9, -3.75, .2, .14, "plate"), (-3.95, -3.72, .24, .18, "gold"), (-4.18, -3.95, .24, .16, "blue"), (-4.96, -4.8, .22, .18, "trim")): H.drape([y0, y1], 96, 264, off, k, g, armor, 12)
    s_.merge(armor); out = [link("Body", b, c, flat)] + out + [link("Sela", s_, c, flat, (0, 0, 0), "Body")]; return out, (-17, -18, 9), (0, -1, 5.4)

# ================================================================ DRAGÃO (20 studs do focinho ao fim do rabo x 36 de asa)
def dragao():
    c = {"base": (44, 128, 176), "shin": (36, 92, 176), "paw": (38, 88, 184), "claw": (92, 98, 106), "belly": (104, 200, 214), "line": (52, 128, 158), "horn": (104, 112, 118), "spike": (72, 88, 100), "wing": (34, 152, 164), "bone": (40, 112, 184), "nostril": (18, 34, 60), "glow": (255, 244, 130), "face": (70, 176, 196), **LEATHER}
    def scale(p, n, g): # azul embaixo, turquesa em cima
        k = facet(p, n, g)
        if g in ("base", "shin", "paw", "bone"): t = max(0, min(1, (p[2] - 2) / 9)); return k * np.array([.82 + .35 * t, .74 + .5 * t, 1.08 - .1 * t])
        return k
    R = [(6.2, 1.0, 7.6, 5.4), (5.2, 2.0, 8.6, 4.4), (3.4, 2.55, 9.0, 3.7), (1.0, 2.5, 8.7, 3.6), (-1.6, 2.75, 8.9, 3.2), (-3.6, 2.6, 9.2, 3.5), (-5.0, 1.9, 9.2, 4.7), (-5.6, 1.2, 8.9, 5.8)]; b = loft(hull(R, 12)); H = Hide(R); [H.drape([y, y + .78], 128, 232, .02, .12, "belly", b, 7) for y in np.arange(-4.6, 4.4, .92)]
    NP = [(0, -4.0, 7.2), (0, -5.4, 8.6), (0, -6.4, 10.4), (0, -7.0, 12.2), (0, -7.6, 13.6)]; NR = [(1.75, 1.9), (1.55, 1.65), (1.25, 1.35), (1.1, 1.2), (1.0, 1.0)]; n1 = tube(NP[:3], NR[:3], "base", 10); n2 = tube(NP[1:], [(q[0] * .97, q[1] * .97) for q in NR[1:]], "base", 10); n2 = tube(NP[2:], NR[2:], "base", 10)
    def plates(m, a, b_, ra, rb, count):
        a, b_ = V(*a), V(*b_)
        for i in range(count): p = a + (b_ - a) * (i + .5) / count; r = ra + (rb - ra) * (i + .5) / count; d = (b_ - a) / count; f = np.cross(V(1, 0, 0), d); f /= np.linalg.norm(f); f *= -np.sign(f[1]); q = p + f * r * .93; loft([[q - V(r * .72, 0, 0) - d * .44, q + V(r * .72, 0, 0) - d * .44, q + V(r * .72, 0, 0) + d * .44, q - V(r * .72, 0, 0) + d * .44], [q + f * .2 - V(r * .55, 0, 0) - d * .36, q + f * .2 + V(r * .55, 0, 0) - d * .36, q + f * .2 + V(r * .55, 0, 0) + d * .36, q + f * .2 - V(r * .55, 0, 0) + d * .36]], "belly", m)
    plates(n1, NP[0], NP[1], 1.85, 1.6, 2); plates(n1, NP[1], NP[2], 1.6, 1.3, 2); plates(n2, NP[2], NP[3], 1.3, 1.15, 2); plates(n2, NP[3], NP[4], 1.15, 1, 1)
    def crest(m, p, k, back=.7): spike(V(*p), V(*p) + V(0, back * k, k), (k * .16, k * .5), "spike", m, 4)
    for y, z, k in ((-3.2, 9.0, 1.0), (4.3, 8.7, .8), (5.4, 8.3, .8)): crest(b, (0, y, z), k)
    crest(n1, (0, -4.0, 9.0), 1.1); crest(n1, (0, -4.9, 10.2), 1.1); crest(n2, (0, -5.6, 11.6), 1.0); crest(n2, (0, -6.3, 13.0), .95)
    h = loft(hull([(-6.7, 1.05, 14.8, 12.9), (-7.4, 1.5, 15.2, 12.75), (-8.5, 1.55, 15.1, 13.0), (-9.4, 1.2, 14.6, 13.15), (-10.4, .95, 14.25, 13.2), (-11.3, .95, 14.2, 13.2), (-11.9, .6, 13.95, 13.3)], 10)); loft(hull([(-6.9, .9, 13.4, 12.3), (-8.4, 1.1, 13.3, 12.4), (-9.4, .9, 13.25, 12.6)], 8), "face", h)
    spike((0, -11.0, 14.1), (0, -11.35, 15.5), .34, "horn", h)
    for s in (-1, 1):
        tube([(s * .75, -7.6, 15.0), (s * 1.15, -6.4, 16.0), (s * 1.75, -5.2, 17.2), (s * 1.95, -4.7, 18.2)], [.44, .36, .2, .03], "horn", 6, m=h); spike((s * .55, -8.7, 15.0), (s * .65, -8.2, 16.2), .3, "horn", h); spike((s * 1.4, -7.5, 14.2), (s * 3.0, -6.3, 14.7), (.12, .42), "face", h, 4, (0, 0, 1)); spike((s * 1.4, -7.7, 13.4), (s * 2.6, -6.5, 13.1), (.12, .38), "face", h, 4, (0, 0, 1)); spike((s * 1.0, -8.0, 12.7), (s * 1.6, -7.5, 11.9), .26, "horn", h)
        box((s * 1.18, -9.0, 14.72), (.62, 1.3, .32), "face", h, (14, s * 22, s * 14)); m_ = pill((s * .6, -11.6, 13.95), (.24, .42, .24), "nostril", 2, (6, 4)); h.merge(m_)
        for y in (-11.4, -10.6, -9.8): spike((s * .72, y, 13.3), (s * .74, y, 12.92), .1, "horn", h)
    crest(h, (0, -7.6, 15.0), 1.1, .9); crest(h, (0, -8.8, 14.9), .8, .9)
    glow = Mesh(); [glow.merge(pill((s * 1.36, -9.05, 14.3), (.22, .62, .3), "glow", 2, (8, 5), (0, 0, s * 14))) for s in (-1, 1)]
    j = loft(hull([(-8.3, 1.0, 13.1, 12.3), (-9.6, .85, 13.12, 12.4), (-10.8, .74, 13.14, 12.55), (-11.5, .45, 13.1, 12.75)], 8), "face"); spike((0, -10.9, 12.6), (0, -11.0, 11.6), (.42, .3), "face", j)
    out = [link("Body", b, c, scale), link("Neck", n1, c, scale, (0, -4.2, 7.4), "Body"), link("Neck2", n2, c, scale, NP[2], "Neck"), link("Head", h, c, scale, (0, -7.4, 13.6), "Neck2"), link("Jaw", j, c, scale, (0, -8.4, 13.0), "Head"), link("Glow", glow, c, flat, (0, -7.4, 13.6), "Head")]
    out += legs(c, scale, {"F": ([(1.9, -3.4, 5.9, 1.05, 1.4), (2.15, -2.7, 3.3, .82, .95), (2.15, -3.2, .85, .66, .75)], (.95, 1.6, .8, .85)), "T": ([(1.9, 3.8, 6.4, 1.2, 1.9), (2.1, 2.9, 3.7, .88, 1.1), (2.1, 4.4, .85, .62, .7)], (.95, 1.6, .8, .85))}, .75)
    tr = [(5.4, 1.1, 7.9, 5.9), (7.4, 1.05, 7.75, 5.9), (9.8, .82, 7.5, 6.0), (12.4, .6, 7.3, 6.15), (15, .4, 7.1, 6.35), (17.4, .16, 6.95, 6.6)]; t = loft(hull(tr, 8, 2)); TH = Hide(tr, 2); [TH.drape([y, y + .95], 130, 230, .02, .08, "belly", t, 5) for y in np.arange(6, 15, 1.1)]
    for i, y in enumerate(np.arange(6.3, 17, 1.05)): crest(t, (0, y, np.interp(y, [r[0] for r in tr], [r[2] for r in tr]) - .1), .82 - i * .04)
    spike((0, 17, 6.8), (0, 19.0, 7.5), (.1, .6), "spike", t, 4); out += finish(t, [7.6, 9.6, 11.6, 13.6, 15.5], c, scale, (0, 5.6, 6.8))
    # asa aberta ao longo de X: braço, antebraço e dedos, com a pele entre eles
    Z = 8.7; A, E, W_ = V(1.7, -2.6, Z), V(6.4, -4.4, Z), V(11.6, -5.4, Z)
    def skin(pts, m): q = [V(x, y, Z) for x, y in pts]; return loft([[p + V(0, 0, .05) for p in q], [p - V(0, 0, .05) for p in q]], "wing", m)
    w1 = tube([A - V(.5, 0, 0), A, (A + E) / 2, E, E + (E - A) * .03], [.5, .62, .46, .5, .3], "bone", 7, (0, 0, 1)); skin([(1.7, -2.6), (6.4, -4.4), (6.4, 4.4), (3.6, 3.9), (1.7, 4.6)], w1)
    w2 = tube([E - (W_ - E) * .03, E, W_, W_ + (W_ - E) * .03], [.3, .46, .4, .2], "bone", 7, (0, 0, 1)); skin([(6.4, -4.4), (11.6, -5.4), (12.6, 5.6), (9.2, 4.2), (6.4, 4.4)], w2); tube([E, (6.6, 0, Z), (6.4, 4.6, Z)], [.26, .18, .04], "bone", 5, (0, 0, 1), w2)
    w3 = Mesh(); skin([(11.6, -5.4), (19.4, -3.4), (17.0, -.2), (17.6, 3.4), (14.6, 3.6), (12.6, 5.6)], w3); [tube([W_, W_ * .5 + V(*tip, Z) * .5 + V(0, 0, .12), V(*tip, Z)], [.36, .24, .04], "bone", 5, (0, 0, 1), w3) for tip in ((19.8, -3.4), (17.8, 3.7), (12.7, 6.0))]; spike(W_ + V(0, -.1, .1), W_ + V(.7, -1.9, .7), .32, "horn", w3)
    for nm, m, at, par in (("W#1", w1, A, "Body"), ("W#2", w2, E, "W#1"), ("W#3", w3, W_, "W#2")): out += pair(nm, m, c, scale, at, par)
    out.append(link("Sela", saddle(H, -.4, 9.0, 1.08, (-.5, .6), stirrup=98, studs=True), c, flat, (0, 0, 0), "Body"))
    rein = Mesh()
    for s in (-1, 1):
        ring(rein, (s * 1.0, -10.4, 13.1), (s, 0, 0), [(-.1, .22, "metal"), (.1, .42, "metal"), (.1, .22, "metal"), (-.1, .2, "metal")], 8); P = spline([(s * 1.08, -10.4, 12.9), (s * 1.7, -10.0, 10.8), (s * 2.5, -8.0, 8.4), (s * 2.9, -5.4, 8.2), (s * 2.4, -3.6, 9.4), (s * .5, -2.4, 10.6)], 22)
        for a, b_ in zip(P[:-1], P[1:]): tube([a + (b_ - a) * .08, b_ - (b_ - a) * .08], (.15, .24), "leather" if s < 0 else "rope", 4, (1, 0, 0), rein)
    out.append(link("Redea", rein, c, flat, NP[2], "Neck2")); return out, (-34, -36, 22), (0, -1, 7.5)

# ================================================================ TIGRE
def tigre():
    c = {"base": (222, 134, 52), "shin": (222, 134, 52), "paw": (190, 104, 48), "line": (120, 62, 34), "white": (226, 222, 212), "stripe": (38, 32, 32), "nose": (34, 30, 32), "iris": (228, 190, 40), "inner": (196, 180, 172), "tip": (44, 38, 38), **EYES}
    R = [(5.0, 1.2, 6.2, 3.9), (4.3, 1.75, 6.6, 3.1), (2.0, 1.85, 6.6, 2.7), (-1.0, 1.95, 6.7, 2.6), (-3.2, 2.0, 7.0, 2.6), (-4.6, 1.7, 7.0, 3.3), (-5.1, 1.2, 6.8, 4.1)]; b = loft(hull(R, 10, 2.8)); H = Hide(R, 2.8); refine(b, lambda P: P[:, 2] - 3.5, 1.2); cut(b, lambda P: P[:, 2] - 3.55 - .3 * np.abs((P[:, 1] * .6) % 1 - .5) * 2, "white")
    for i, y in enumerate(np.arange(-3.9, 4.8, .82)):
        for s in (-1, 1): H.strap(y + (i % 2) * .12, *sorted((s * 3, s * (92 + 22 * (i % 3)))), .36 + .08 * (i % 2), .01, .035, "stripe", b, 10, .6 * s * (1 if i % 2 else -.6), True)
        if i % 2: [H.strap(y + .42, *sorted((s * 58, s * 124)), .26, .01, .035, "stripe", b, 7, -.4 * s, True) for s in (-1, 1)]
    n = loft(hull([(-4.2, 1.55, 6.9, 3.8), (-5.2, 1.45, 7.2, 4.3), (-6.0, 1.2, 7.3, 5.0)], 10, 2.6)); refine(n, lambda P: P[:, 2] - 5, .9); cut(n, lambda P: P[:, 2] - 4.9, "white")
    HR = [(-5.4, 1.3, 8.0, 5.1), (-6.0, 1.75, 8.3, 4.95), (-7.0, 1.75, 8.35, 5.0), (-7.8, 1.45, 7.9, 5.2)]; h = loft(hull(HR, 12, 2.6)); HH = Hide(HR, 2.6); refine(h, lambda P: P[:, 2] - 6.2, .9); cut(h, lambda P: P[:, 2] - 6.25 + .9 * np.clip(1.2 - np.abs(P[:, 0]), 0, 1), "white")
    loft(hull([(-7.6, .85, 7.2, 5.9), (-8.6, .62, 6.95, 5.95), (-9.1, .5, 6.75, 6.0)], 8, 3), "base", h); [loft([[V(s * .43 + a * .46, y, z) for a, z in ((-1, 5.35 + k), (1, 5.35 + k), (1, 6.32 - k), (-1, 6.32 - k))] for y, k in ((-7.7, 0), (-9.0, .02), (-9.25, .16))], "white", h) for s in (-1, 1)]; loft(hull([(-7.7, .72, 5.6, 4.9), (-8.8, .6, 5.5, 4.95)], 8, 3), "white", h)
    loft(hull([(-9.0, .5, 6.78, 6.2), (-9.34, .52, 6.76, 6.24)], 6, 3), "nose", h); box((0, -9.27, 6.0), (.07, .1, .5), "nose", h); [box((s * .36, -9.24, 5.62), (.76, .1, .08), "nose", h, (0, s * 16, 0)) for s in (-1, 1)]
    for s in (-1, 1):
        at = V(s * .85, -7.82, 7.12); o = V(s * .3, -1, .05); box(at + V(s * .06, .05, .06), (.98, .16, .86), "white", h, (0, 0, s * 18)); ring(h, at, o, [(-.02, .33, "nose"), (.08, .31, "nose"), (.07, .02, "nose")], 8); h.merge(pill(at + o * .06, (.44,) * 3, "iris", 2, (8, 6))); h.merge(pill(at + o * .22, (.18,) * 3, "eye", 2, (6, 5)))
        tube([(s * 1.05, -6.1, 8.1), (s * 1.4, -6.05, 8.75), (s * 1.5, -6.05, 9.2)], [(.52, .22), (.58, .24), (.3, .16)], "stripe", 8, m=h); tube([(s * 1.08, -6.3, 8.2), (s * 1.38, -6.32, 8.7), (s * 1.46, -6.28, 9.0)], [(.36, .08), (.4, .08), (.18, .06)], "inner", 8, m=h)
        for y, a0, a1, w in ((-5.8, 30, 118, .3), (-6.4, 42, 122, .26), (-6.95, 60, 116, .22)): HH.strap(y, *sorted((s * a0, s * a1)), w, .01, .04, "stripe", h, 8, .3 * s, True)
        for x, z, t in ((.2, 7.9, 10), (.42, 7.62, 24)): box((s * x, -7.72 + (z - 7.6) * .55, z), (.1, .34, .42), "stripe", h, (38, s * t, 0))
    HH.strap(-7.2, -26, 26, .2, .01, .05, "stripe", h, 6, 0, True); HH.strap(-6.7, -34, 34, .22, .01, .05, "stripe", h, 6, 0, True)
    out = [link("Body", b, c, flat), link("Neck", n, c, flat, (0, -4.6, 5.6), "Body"), link("Head", h, c, flat, (0, -5.8, 6.5), "Neck")]; L = legs(c, flat, {"F": ([(1.2, -3.4, 4.2, .82, 1.05), (1.25, -3.4, 2.2, .72, .78), (1.25, -3.4, .72, .66, .7)], (.85, 1.2, .75, .72)), "T": ([(1.15, 3.6, 4.5, .85, 1.35), (1.25, 3.2, 2.4, .7, .8), (1.25, 3.7, .72, .62, .68)], (.82, 1.2, .72, .72))}, sides=8)
    for n_, m, *_ in L:
        if n_[-1] in "12":
            for z in ((-.5, -1.1, -1.7) if n_[-1] == "1" else (-.45, -1.0)): r = (1.02 if n_[1] == "F" else 1.3) if n_[-1] == "1" else .8; w = .88 if n_[-1] == "1" else .74; k = z / (2 if n_[-1] == "1" else 1.6); sg = 1 if n_[2] == "L" else -1; tube([(sg * .12, 0, z), (sg * .12, 0, z - .16)], [(w, r * (1 + k * .22)), (w * .98, r * (1 + k * .24))], "stripe", 8, m=m)
    t = loft(hull([(4.6, .42, 6.2, 5.35), (7.5, .36, 6.1, 5.4), (10.4, .34, 6.1, 5.42), (10.8, .2, 5.95, 5.55)], 8, 2.6))
    for y in np.arange(5.7, 9.9, .8): tube([(0, y, 5.76), (0, y + .34, 5.76)], (.43, .43), "stripe", 8, m=t)
    tube([(0, 10.0, 5.76), (0, 10.9, 5.76)], (.42, .4), "tip", 8, m=t); return out + L + finish(t, [5.9, 7.2, 8.5, 9.6], c, flat, (0, 4.8, 5.8)), (-17, -17, 9), (0, 0, 4)

# ================================================================ RAPOSA
def raposa():
    c = {"base": (222, 98, 40), "shin": (106, 58, 42), "paw": (92, 50, 38), "line": (60, 34, 28), "white": (240, 218, 184), "nose": (64, 40, 34), "inner": (238, 208, 172), "tipw": (244, 236, 224), **EYES}
    R = [(2.1, .42, 3.0, 2.0), (1.8, .72, 3.25, 1.65), (.9, .82, 3.35, 1.5), (0, .78, 3.3, 1.5), (-.9, .86, 3.4, 1.4), (-1.6, .8, 3.5, 1.5), (-2.1, .5, 3.4, 2.0)]; b = loft(hull(R, 14)); refine(b, lambda P: P[:, 2] - 2, .5); cut(b, lambda P: P[:, 2] - np.interp(P[:, 1], [-2.2, -1.5, -.8, 2], [2.8, 2.5, 1.75, 1.72]), "white")
    n = loft(hull([(-1.4, .74, 3.7, 1.9), (-1.9, .72, 4.1, 2.3), (-2.3, .66, 4.4, 2.9)], 12)); cut(n, lambda P: P[:, 1] + 1.75 + (P[:, 2] - 2.6) * .25 + np.abs(P[:, 0]) * .5, "white", ("base",))
    h = loft(hull([(-1.45, .7, 4.9, 3.2), (-1.8, 1.08, 5.2, 2.95), (-2.4, 1.2, 5.25, 2.9), (-3.0, 1.0, 4.95, 3.0), (-3.4, .62, 4.3, 3.12), (-3.9, .36, 3.95, 3.25), (-4.3, .18, 3.8, 3.4)], 14)); refine(h, lambda P: P[:, 2] - 3.8, .4); cut(h, lambda P: P[:, 2] - np.interp(P[:, 1], [-4.3, -3.4, -2.6, -1.6], [3.68, 3.75, 3.95, 3.7]), "white")
    h.merge(pill((0, -4.36, 3.72), (.34, .3, .28), "nose", 2, (8, 6))); look(h, (.7, -3.08, 4.12), .23, (.6, -1, .1)); [ear(h, (s * .68, -2.05, 4.95), (s * .98, -1.95, 6.55), .46, "inner", thick=.13) for s in (-1, 1)]
    out = [link("Body", b, c, flat), link("Neck", n, c, flat, (0, -1.6, 2.9), "Body"), link("Head", h, c, flat, (0, -2.0, 3.8), "Neck")]; out += legs(c, flat, {"F": ([(.5, -1.3, 2.3, .38, .46), (.52, -1.3, 1.2, .28, .3), (.52, -1.3, .36, .25, .27)], (.33, .5, .3, .36)), "T": ([(.48, 1.4, 2.4, .4, .62), (.52, 1.2, 1.3, .28, .34), (.52, 1.55, .36, .24, .26)], (.32, .5, .28, .36))}, sides=10)
    t = loft(hull([(1.9, .2, 3.1, 2.6), (2.6, .42, 3.35, 2.4), (3.6, .66, 3.55, 2.2), (4.6, .64, 3.55, 2.25), (5.3, .4, 3.3, 2.5), (5.8, .06, 2.95, 2.85)], 12, 2)); refine(t, lambda P: P[:, 1] - 4.7, .4); cut(t, lambda P: 4.75 - P[:, 1] + .22 * np.cos(np.arctan2(P[:, 0], P[:, 2] - 2.9) * 5), "tipw"); return out + finish(t, [2.8, 3.8, 4.7], c, flat, (0, 2.0, 2.85), .12), (-9, -9, 5.6), (0, .4, 2.9)

# ================================================================ CORUJA (2,6 studs)
def coruja():
    c = {"base": (128, 80, 58), "belly": (226, 206, 174), "mark": (202, 108, 54), "mark2": (136, 88, 66), "orange": (206, 104, 44), "face": (232, 212, 182), "rim": (52, 44, 48), "iris": (240, 190, 50), "beak": (150, 106, 72), "claw": (178, 158, 134), "wing": (120, 74, 54), **EYES}
    rows = [(.0, .3, .3), (.25, .62, .6), (.8, .86, .8), (1.4, .82, .78), (1.9, .62, .62), (2.1, .4, .4)]; b = tube([(0, 0, z + .25) for z, *_ in rows], [(w, d) for _, w, d in rows], "base", 12); refine(b, lambda P: P[:, 1] + .2, .4); cut(b, lambda P: P[:, 1] + .32 - .12 * (P[:, 2] - .4), "belly"); cut(b, lambda P: P[:, 2] - .52, "orange", ("belly",))
    for z, xs in ((1.65, (-.32, .32)), (1.4, (0,)), (1.25, (-.42, .42)), (1.0, (-.2, .22)), (.75, (-.34, .32))):
        for x in xs: y = -math.sqrt(max(0, 1 - (x / .84) ** 2)) * np.interp(z, [.25, .8, 1.4, 1.9], [.6, .8, .8, .68]) - .02; [box((x + s * .07, y, z + .25), (.2, .06, .08), "mark" if (z * 20) % 2 < 1 else "mark2", b, (0, s * -42, 0)) for s in (-1, 1)]
    for s in (-1, 1): [tube([(s * .3 + k * .1, -.1, .3), (s * .3 + k * .14, -.36, .16), (s * .3 + k * .15, -.42, -.02)], [.06, .07, .02], "claw", 5, m=b) for k in (-1, 0, 1)]
    h = tube([(0, 0, z) for z in (2.2, 2.45, 2.95, 3.4, 3.65)], [(.62, .56), (.86, .74), (.92, .78), (.74, .66), (.4, .4)], "base", 12); refine(h, lambda P: P[:, 1] + .35, .4); cut(h, lambda P: P[:, 1] + .3 + .35 * np.clip(P[:, 2] - 3.2, 0, 1), "face"); cut(h, lambda P: P[:, 2] - 2.5, "orange", ("face",))
    for s in (-1, 1):
        at = V(s * .4, -.72, 2.98); o = V(s * .3, -1, 0); ring(h, at, o, [(-.08, .34, "rim"), (.06, .34, "rim"), (.06, .27, "iris"), (.08, .02, "iris")], 8); h.merge(pill(at + o * .08, (.3, .14, .3), "eye", 2, (8, 6))); h.merge(pill(at + o * .15 + V(.05, 0, .07), (.1,) * 3, "glint", 2, (6, 4)))
        spike((s * .34, -.72, 3.28), (s * .95, -.1, 3.75), (.1, .16), "face", h, 4, (0, 1, 0)); spike((s * .62, -.2, 3.45), (s * 1.0, .1, 4.15), (.2, .12), "base", h, 4); spike((s * .7, -.1, 3.35), (s * 1.2, .2, 3.9), (.16, .1), "mark2", h, 4)
    spike((0, -.74, 2.95), (0, -.92, 2.5), .13, "beak", h, 5); w = Mesh(); loft([[V(.78 + x, y, z) for x, y in ((0, -.42), (.16, -.2), (.16, .4), (0, .6))] if z > .5 else [V(.7 + x, y, z) for x, y in ((0, .3), (.08, .4), (.08, .66), (0, .74))] for z in (2.05, 1.6, 1.0, .35)], "wing", w)
    for z in (1.65, 1.35, 1.05): [box((.955, -.02 + k * .24, z), (.03, .22, .07), "mark", w, (s * 40, 0, 0)) for k in (0, 1) for s in (-1, 1)]
    t = loft([[V(x, y, z) for x, y in ((-w_, .35 + d), (w_, .35 + d), (w_, .5 + d), (-w_, .5 + d))] for z, w_, d in ((.8, .3, 0), (.1, .42, .2), (-.25, .3, .3))], "mark2"); out = [link("Body", b, c, flat), link("Head", h, c, flat, (0, 0, 2.3), "Body"), link("T1", t, c, flat, (0, .35, .7), "Body")] + pair("W#1", w, c, flat, (.72, .05, 2.0), "Body"); return out, (-5, -7.4, 3.6), (0, 0, 1.9)

# ================================================================ ESQUILO (em pé, 2,6 studs)
def esquilo():
    c = {"base": (160, 88, 62), "shin": (160, 88, 62), "paw": (184, 112, 84), "line": (110, 60, 44), "white": (234, 210, 160), "nose": (84, 46, 42), "inner": (220, 190, 150), "tailin": (226, 198, 130), **EYES}
    b = tube([(0, 0, z) for z in (.35, .6, 1.1, 1.6, 1.95)], [(.4, .42), (.64, .62), (.62, .56), (.46, .42), (.34, .3)], "base", 10); refine(b, lambda P: P[:, 1] + .2, .3); cut(b, lambda P: P[:, 1] + .22 + .55 * np.clip(np.abs(P[:, 0]) - .28, 0, 1) - .0 * P[:, 2], "white")
    h = loft(hull([(.42, .4, 2.75, 2.1), (.1, .66, 3.0, 1.85), (-.4, .7, 3.0, 1.82), (-.78, .5, 2.75, 1.92), (-1.0, .28, 2.5, 2.02)], 10)); refine(h, lambda P: P[:, 2] - 2.3, .3); cut(h, lambda P: P[:, 2] - 2.24 + .1 * np.clip(-P[:, 1] - .5, 0, 1), "white"); h.merge(pill((0, -1.02, 2.42), (.16, .12, .12), "nose", 2, (6, 5))); [box((s * .07, -1.0, 2.2), (.16, .05, .035), "nose", h, (0, s * 28, 0)) for s in (-1, 1)]; look(h, (.47, -.7, 2.5), .12, (.7, -1, .1)); [ear(h, (s * .4, .02, 2.85), (s * .52, .06, 3.45), .2, "inner", thick=.07) for s in (-1, 1)]
    out = [link("Body", b, c, flat), link("Head", h, c, flat, (0, .1, 1.95), "Body")]; arm = tube([(.4, -.12, 1.6), (.52, -.34, 1.2), (.3, -.6, 1.12), (.12, -.64, 1.16)], [.17, .15, .11, .07], "base", 6); out += pair("A#1", arm, c, flat, (.42, -.1, 1.55), "Body")
    leg = tube([(.34, .02, .8), (.38, -.04, .4), (.36, -.02, .12)], [(.26, .32), (.24, .26), (.17, .2)], "base", 8); box((.36, -.2, .08), (.3, .62, .16), "paw", leg); out += pair("PT#1", leg, c, flat, (.34, .02, .7), "Body")
    P = [(0, .45, .5), (0, .95, .9), (0, 1.15, 1.7), (0, 1.1, 2.5), (0, 1.25, 3.2), (0, 1.75, 3.45), (0, 2.1, 3.1), (0, 2.0, 2.75)]; r = [(.16, .16), (.34, .32), (.46, .4), (.48, .42), (.48, .42), (.42, .38), (.28, .26), (.1, .1)]; t1 = tube(P[:4], r[:4], "base", 8); t2 = tube(P[3:], r[3:], "base", 8); cut(t2, lambda q: np.maximum(q[:, 2] - 3.05, 1.62 - q[:, 1]), "tailin"); return out + [link("T1", t1, c, flat, P[0], "Body"), link("T2", t2, c, flat, P[3], "T1")], (-6.4, -5.6, 3), (0, .5, 1.7)

# ================================================================ BALEIA-AZUL COM SELA (46 studs)
def baleia_azul():
    c = {"base": (54, 112, 186), "white": (214, 230, 236), "pleat": (164, 190, 204), "mouth": (24, 46, 88), "hole": (30, 58, 104), **EYES, **LEATHER}
    R = [(-22, 1.6, .7, -1.7, -.9), (-20.6, 2.9, 1.5, -2.8, -.9), (-17.5, 4.1, 2.6, -4.0, -.8), (-13, 5.0, 3.8, -5.0, -.6), (-8, 5.4, 4.6, -5.3), (-2, 5.4, 4.9, -5.1), (4, 4.7, 4.6, -4.2), (9.5, 3.4, 3.7, -2.7), (14.5, 2.0, 2.7, -1.0), (18.5, 1.0, 1.9, .3), (21, .5, 1.5, .8)]; m = loft(hull(R, 16))
    line = lambda P: P[:, 2] - np.interp(P[:, 1], [-22.2, -19, -15, -12, -10.4, -9, -4, 3, 10, 14], [-.9, -.75, -.7, -1.0, -1.9, -2.6, -2.4, -2.3, -1.7, -1.2]); refine(m, line, 1.8); cut(m, line, "white"); H = Hide(R); lip = lambda y: math.acos(max(-1, min(1, (np.interp(y, [-22.2, -19, -15, -12, -10.4], [-.78, -.62, -.55, -.85, -1.75]) - np.interp(y, [r[0] for r in H.R], [r[4] for r in H.R])) / 3)))
    for s in (-1, 1): # risca da boca: fenda escura em relevo do focinho até o olho
        pts = [V(s * (np.interp(y, [r[0] for r in H.R], [r[1] for r in H.R]) * math.sqrt(max(.05, 1 - (max(0, abs(z - np.interp(y, [r[0] for r in H.R], [r[4] for r in H.R]))) / 4.5) ** 2)) + .02), y, z) for y, z in ((-21.9, -.72), (-20.6, -.65), (-17.5, -.6), (-14.5, -.62), (-12, -.95), (-10.6, -1.7))]; tube(pts, [(.16, .3)] * 5 + [(.05, .08)], "mouth", 6, (1, 0, 0), m)
    tube([(-1.6, -21.95, -.72), (0, -22.25, -.72), (1.6, -21.95, -.72)], [(.3, .16)] * 3, "mouth", 6, (0, 0, 1), m)
    for a in range(126, 236, 12): H.drape([-19, -15, -10, -4], a - .9, a + .9, .01, .05, "pleat", m, 2)
    for s in (-1, 1): box((s * .3, -9.4, 4.62), (.22, 1.1, .3), "hole", m, (0, 0, s * 10))
    wing([((0, 10.2, 3.2), (0, 12.8, 2.8), .3), ((0, 11.8, 4.6), (0, 13.2, 4.4), .1)], (1, 0, 0), "base", m)
    for s in (-1, 1): wing([((-s * .4, 18.6, 1.15), (-s * .4, 22.6, 1.15), .5), ((s * 2.6, 19.6, 1.2), (s * 2.2, 23.2, 1.2), .4), ((s * 6, 21.8, 1.35), (s * 6, 24.6, 1.35), .26), ((s * 9, 24.8, 1.55), (s * 9, 25.9, 1.55), .1)], (0, 0, 1), "base", m)
    root = V(4.6, -7.4, -2.6); d, back = V(.8, .34, -.48), V(-.3, 1, .1); at = lambda k, q: root + d * k + back * q; f = wing([(at(-1, -1.6), at(-1, 1.6), .62), (at(3, -1.6), at(3, 1.9), .56), (at(7, -.6), at(7, 2.2), .42), (at(10.4, .9), at(10.4, 2.4), .24), (at(11.4, 1.6), at(11.4, 2.2), .12)], np.cross(d, back))
    out = chain(m, [2.6, 6.8, 10.4, 13.6, 16.4, 18.8], .4, c, flat, lambda y: (0, y, float(np.interp(y, [-3, 6, 21], [0, .4, 1.15]))), whole=1.2); eye(out[0], (5.0, -10.2, -.7), .42)
    s_ = saddle(H, -3, 5.4, 1.35, (-1.1, 1.1), stirrup=84, wide=40); ropes = Mesh(); [tube(spline([(s * 4.95, -11.2, -1.3), (s * 5.75, -9.6, -3.2), (s * 6.0, -7.2, -2.2), (s * 5.7, -6.2, 1.0), (s * 3.4, -5.8, 4.8), (s * .5, -5.4, 7.2)], 12), .17, "rope" if s > 0 else "edge", 5, (0, 1, 0), ropes) for s in (-1, 1)]
    return out + sides(((c, flat), root), f) + [link("Sela", s_, c, flat, (0, 0, 0), "Body"), link("Redea", ropes, c, flat, (0, 0, 0), "Body")], (-36, -42, 13), (0, -1, 0)

# ================================================================ GOLFINHO (12 studs)
def golfinho():
    c = {"base": (92, 126, 164), "white": (178, 198, 214), "mouth": (50, 70, 96), **EYES}
    R = [(-6.6, .22, -.02, -.4, -.24), (-6.1, .44, .1, -.55, -.24), (-5.1, .56, .3, -.68, -.2), (-4.7, .82, .8, -.85, -.05), (-4.1, 1.12, 1.2, -1.05), (-2.6, 1.42, 1.5, -1.35), (-.6, 1.5, 1.55, -1.4), (1.4, 1.2, 1.35, -1.05), (3.2, .75, 1.0, -.45), (4.8, .36, .75, .05), (5.7, .18, .6, .25)]; m = loft(hull(R, 12)); line = lambda P: P[:, 2] - np.interp(P[:, 1], [-6.6, -4.7, -2.5, 1.5, 3], [-.3, -.35, -.65, -.8, -.9]); refine(m, line, .6); cut(m, line, "white")
    for s in (-1, 1): tube([(s * .25, -6.5, -.2), (s * .5, -5.9, -.2), (s * .62, -5.0, -.15), (s * .98, -4.5, .02)], [(.03, .04), (.035, .05), (.035, .05), (.02, .03)], "mouth", 5, (1, 0, 0), m)
    box((0, -3.6, 1.24), (.3, .22, .1), "mouth", m, (14, 0, 0)); wing([((0, -1.2, 1.35), (0, 1.0, 1.25), .24), ((0, -.1, 2.35), (0, 1.0, 2.2), .16), ((0, .95, 3.05), (0, 1.35, 2.95), .06)], (1, 0, 0), "base", m)
    for s in (-1, 1): wing([((-s * .15, 4.9, .45), (-s * .15, 6.2, .45), .16), ((s * .9, 5.4, .48), (s * .8, 6.4, .48), .12), ((s * 2.2, 6.4, .55), (s * 2.2, 6.9, .55), .05)], (0, 0, 1), "base", m)
    root = V(1.05, -2.5, -.75); d, back = V(.72, .42, -.55), V(-.35, 1, .1); at = lambda k, q: root + d * k + back * q; f = wing([(at(-.3, -.5), at(-.3, .6), .18), (at(1.2, -.35), at(1.2, .65), .15), (at(2.4, .15), at(2.4, .7), .08), (at(2.9, .5), at(2.9, .72), .03)], np.cross(d, back)); out = chain(m, [-.4, 1.2, 2.7, 4.0, 5.1], .14, c, flat, lambda y: (0, y, float(np.interp(y, [-1, 6], [0, .45]))), whole=.5); eye(out[0], (1.0, -4.15, .12), .12); return out + sides(((c, flat), root), f), (-9.5, -11, 3.5), (0, 0, .2)

# ================================================================ TUBARÃO-MARTELO (30 studs)
def tubarao_martelo():
    c = {"base": (106, 122, 138), "fin": (98, 102, 108), "white": (222, 226, 228), "gum": (120, 46, 52), "slit": (52, 60, 72), "tooth": (246, 244, 236), "line": (70, 82, 96), **EYES}
    R = [(-13.4, 1.0, .75, -.5, .1), (-12, 1.6, 1.25, -.8, .1), (-9.4, 2.3, 2.1, -1.0, 0), (-7.3, 2.75, 2.7, -1.1, -.1), (-7.25, 2.75, 2.7, -2.5, -.1), (-3.6, 3.15, 3.7, -3.0), (0, 3.0, 3.75, -2.9), (4, 2.35, 3.0, -2.1), (8, 1.45, 2.1, -1.0), (11.2, .8, 1.45, -.1), (14, .4, 1.1, .4)]; m = loft(hull(R, 10), lambda i, j: "step" if i == 3 else "base"); m.G = [g if g != "step" else "gum" if max(abs(m.P[i][0]) for i in t) < 2.4 and max(m.P[i][2] for i in t) < -.2 else "white" if max(m.P[i][2] for i in t) < -.2 else "base" for g, t in zip(m.G, m.T)]
    line = lambda P: P[:, 2] - np.interp(P[:, 1], [-13.4, -9, -5, 0, 6, 12], [.05, -.35, -1.0, -1.35, -.8, .1]); refine(m, line, 1.4, ("base",)); cut(m, line, "white", ("base",)); cut(m, lambda P: np.maximum.reduce([np.abs(P[:, 0]) - np.interp(P[:, 1], [-11, -7.3], [.8, 2.0]), P[:, 2] + .35, P[:, 1] + 7.3, -10.9 - P[:, 1]]), "gum", ("white",))
    H = [(0, -14.5, -10.6, .1, .7, .55), (2, -14.3, -10.8, .12, .66, .5), (4.2, -13.5, -10.9, .15, .55, .42), (6, -12.6, -10.4, .18, .6, .48), (6.7, -12.0, -10.6, .18, .4, .34)]; ringx = lambda x, a, b, z, t, l, s: [(s * x, a, z), (s * x, a * .7 + b * .3, z + t), (s * x, a * .25 + b * .75, z + t), (s * x, b, z), (s * x, a * .25 + b * .75, z - l), (s * x, a * .7 + b * .3, z - l)]
    loft([ringx(*r, -1) for r in H[:0:-1]] + [ringx(*r, 1) for r in H], lambda i, j: "base" if j < 3 else "white", m)
    for i in range(4): y = -6.6 + i * .72; [patch(m, [(y, 1.4), (y + .2, 1.4), (y + .36, -1.3), (y + .18, -1.3)], "slit", of, where=lambda P: 1.5 - np.abs(P[:, 0])) for of in ("base", "white")]
    F = lambda *s: wing(s, (1, 0, 0), "fin", m)
    F(((0, -3.4, 3.4), (0, 2.6, 3.3), .7), ((0, -.9, 6.4), (0, 2.4, 6.2), .44), ((0, 1.6, 9.6), (0, 3.0, 9.5), .2), ((0, 2.7, 10.6), (0, 3.2, 10.6), .08)); F(((0, 8.2, 1.9), (0, 10, 1.6), .22), ((0, 9.4, 3.3), (0, 10.4, 3.2), .08)); F(((0, 8.6, -.6), (0, 10.2, -.4), .2), ((0, 10, -1.9), (0, 11, -1.8), .08))
    F(((0, 12.8, .3), (0, 15.0, .3), .3), ((0, 14.4, 3.2), (0, 16.4, 2.6), .28), ((0, 17.2, 6.8), (0, 18.8, 6.2), .18), ((0, 19.4, 9.2), (0, 20.2, 9.0), .07)); F(((0, 12.8, 1.2), (0, 15.0, 1.2), .3), ((0, 14.2, -1.4), (0, 15.8, -1.2), .24), ((0, 15.8, -4.0), (0, 16.8, -4.0), .1))
    for s in (-1, 1): wing([((s * .9, 4.6, -1.5), (s * .9, 6.8, -1.1), .22), ((s * 2.4, 6.6, -3.0), (s * 2.3, 7.8, -2.8), .08)], (-s * .6, 0, .8), "fin", m)
    jr = [(-11.0, .4, -1.0, -1.25, -1.08), (-10.4, 1.0, -.95, -1.65, -1.1), (-8.8, 1.75, -.95, -2.2, -1.15), (-6.6, 2.0, -1.1, -2.4, -1.5)]; j = loft(hull(jr, 10), "white"); cut(j, lambda P: np.maximum(np.abs(P[:, 0]) - np.interp(P[:, 1], [r[0] for r in jr], [r[1] for r in jr]) * .7, -P[:, 2] - 1.06), "gum")
    for s in (-1, 1):
        for y in np.linspace(-10.5, -7.8, 6): x = float(np.interp(y, [r[0] for r in jr], [r[1] for r in jr])); spike((s * x * .84, y, -1.1), (s * x * .82, y, -.68), .15, "tooth", j, 4); spike((s * x * .92, y + .2, -.45), (s * x * .9, y + .2, -.98), .16, "tooth", m, 4)
    root = V(2.5, -4.0, -1.8); d, back = V(.74, .34, -.6), V(-.3, 1, .1); at = lambda k, q: root + d * k + back * q; up = np.cross(d, back); up *= np.sign(up[2]); f = wing([(at(-.8, -1.6), at(-.8, 1.7), .5), (at(2.6, -1.0), at(2.6, 1.8), .4), (at(6, .5), at(6, 2.2), .26), (at(8.6, 2.2), at(8.6, 2.8), .1)], up, "fin")
    out = chain(m, [-3, -.4, 2, 4.4, 6.6, 8.6, 10.6, 12.4, 13.8], .3, c, flat, lambda y: (0, y, float(np.interp(y, [-3, 4, 14], [0, .3, .75])))); body = out[0][1]
    for s in (-1, 1): ring(body, (s * 6.62, -11.4, .2), (s, -.1, 0), [(-.1, .5, "line"), (.14, .42, "line"), (.12, .02, "line")], 6); body.merge(pill((s * 6.8, -11.4, .2), (.3, .56, .6), "eye", 2, (8, 6))); body.merge(pill((s * 6.95, -11.55, .36), (.12, .18, .18), "glint", 2, (6, 4)))
    return out + [link("Jaw", j, c, flat, (0, -7.2, -1.15), "Body")] + sides(((c, flat), root), f), (-22, -36, 9), (0, 1, 1)

# ================================================================ CAVALO-MARINHO (em pé, 7 studs)
def cavalo_marinho():
    c = {"base": (58, 178, 186), "deep": (44, 92, 146), "head": (46, 74, 132), "belly": (242, 176, 82), "seam": (190, 128, 60), "fin": (66, 204, 192), "eyew": (190, 238, 236), "mouth": (24, 38, 74), **EYES}
    P = spline([(0, .55, 2.6), (0, .5, 1.9), (0, .1, 1.0), (0, -.35, .1), (0, -.3, -.7), (0, .3, -1.6), (0, .72, -2.4), (0, .7, -3.1), (0, .2, -3.75), (0, -.6, -3.9), (0, -1.2, -3.4), (0, -1.15, -2.8), (0, -.75, -2.55), (0, -.5, -2.8), (0, -.62, -3.05)], 26); L = np.linspace(0, 1, 26); W = np.interp(L, [0, .1, .22, .34, .48, .6, .75, .9, 1], [.5, .58, .82, .9, .55, .4, .3, .19, .07]); D = np.interp(L, [0, .1, .22, .34, .48, .6, .75, .9, 1], [.56, .7, 1.05, 1.1, .62, .45, .33, .2, .07])
    def piece(a, b_):
        m = Mesh(); rings = []
        for i in range(a, b_):
            t = P[min(i + 1, 25)] - P[max(i - 1, 0)]; t /= np.linalg.norm(t); f = np.cross(t, V(1, 0, 0)); k = 1 if (i % 2) else .93; rings.append([P[i] + V(1, 0, 0) * W[i] * k * math.sin(q) + f * D[i] * k * math.cos(q) for q in (2 * math.pi * (j + .5) / 10 for j in range(10))])
        return loft(rings, lambda i, j: ("belly" if (a + i) % 2 else "seam") if j in (9, 8, 0) and a + i < 17 else "deep" if j in (3, 4, 5) and a + i > 9 else "base", m)
    cuts = [0, 11, 14, 17, 20, 23, 26]; out = []; b = piece(0, 12)
    fan = Mesh(); q0 = V(0, 1.05, .2)
    for i in range(5): a0, a1 = [math.radians(-52 + 26 * (i + d)) for d in (0, 1)]; loft([[q0 + V(x, 0, .1 * (k - .5)) for k in (0, 1)] + [q0 + V(x, math.cos(a) * 1.75, math.sin(a) * 1.75) for a in (a1, a0)] for x in (-.06, .06)], "fin", fan)
    crest = [(2.85 + .0, 1.02), (3.5, .75), (3.9, .1), (4.05, -.6)]; h = loft(hull([(.95, .34, 3.35, 2.4), (.6, .62, 3.8, 2.1), (-.1, .72, 3.95, 2.1), (-.8, .6, 3.6, 2.25), (-1.2, .34, 3.0, 2.35)], 10), "head"); tube([(0, -1.0, 2.68), (0, -1.9, 2.42), (0, -2.6, 2.2), (0, -2.75, 2.15)], [(.3, .34), (.22, .24), (.27, .28), (.22, .24)], "head", 8, m=h); tube([(0, -2.72, 2.16), (0, -2.79, 2.14)], [.16, .15], "mouth", 6, m=h)
    for (z0, y0), (z1, y1) in zip([(1.7, 1.15), (2.4, 1.3), (3.05, 1.22), (3.65, .85), (4.0, .3)], [(2.4, 1.3), (3.05, 1.22), (3.65, .85), (4.0, .3), (4.05, -.3)]): k = .55; loft([[V(x, y0 - .35, z0 - .12), V(x, y0 + k * .5, z0 + .1), V(x, y1 + k * .5, z1 + .18), V(x, y1 - .35, z1 - .12)] for x in (-.07, .07)], "fin", b if z1 < 2.5 else h)
    for s in (-1, 1): ring(h, (s * .62, -.5, 3.05), (s, -.35, .05), [(-.06, .3, "fin"), (.06, .27, "eyew"), (.08, .02, "eyew")], 8); h.merge(pill((s * .69, -.53, 3.05), (.12, .3, .3), "eye", 2, (8, 6))); h.merge(pill((s * .75, -.6, 3.13), (.08, .11, .11), "glint", 2, (6, 4)))
    out = [link("Body", b, c, flat), link("Head", h, c, flat, (0, .5, 2.4), "Body"), link("Leque", fan, c, flat, q0, "Body")]; last = "Body"
    for i, (a, b_) in enumerate(zip(cuts[1:-1], cuts[2:])): n = "S%d" % (i + 2); out.append(link(n, piece(a - 1 if a > 0 else 0, min(26, b_ + 1)), c, flat, P[a], last)); last = n
    f = loft([[V(.82 + x * .2, y - .2 * x, z) for y, z in ((.1, .65), (.75, .8), (.95, .3), (.65, -.15), (.1, .0))] for x in (0, .35)], "fin"); return out + pair("Fin#", f, c, flat, (.8, .15, .3), "Body"), (-11, -9, 2), (0, -.4, .2)

NEW = {"Urso": urso, "Lobo": lobo, "Dragao": dragao, "Tigre": tigre, "Raposa": raposa, "Coruja": coruja, "Esquilo": esquilo, "BaleiaAzul": baleia_azul, "Golfinho": golfinho, "TubaraoMartelo": tubarao_martelo, "CavaloMarinho": cavalo_marinho}
if __name__ == "__main__":
    reset(); name = sys.argv[2]; pieces, cam, aim = NEW[name](); export(name, pieces, sys.argv[1], "Modelo original do jogo, estilo facetado")
    if len(sys.argv) > 3:
        cam = [float(v) for v in os.environ["CAM"].split(",")] if "CAM" in os.environ else cam; items = []; where = {}
        for n, m, c, sh, *l in pieces: M = np.eye(4); M[:3, 3] = l[0]; items.append((m, c, sh, M))
        photo(items, sys.argv[3], cam, aim, 42)
