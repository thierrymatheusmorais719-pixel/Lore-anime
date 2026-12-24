"""Animais do mar: tubarão, polvo, peixe-palhaço, peixe-cirurgião e tartaruga.

Uso: python bichos.py pasta_saida Nome [foto.png]     Frente em -Y. O corpo sai fatiado em vértebras (Body, S2, S3...):
cada peça nasce com a junta na origem e sabe em qual outra está presa.
"""
import sys
from sculpt import *
FIN = lambda p, n: 1

def part(f, lo, hi, step, target, fine=0): m = sculpt(f, lo, hi, step, target); m.fine = fine; return m
def chain(m, cuts, lap, c, sh, at, name="S", first="Body", root=None, axis=1, whole=0.): # fatias presas uma na outra; at(corte) = junta
    out, last, where = [], root[0] if root else None, V(*(root[1] if root else (0, 0, 0)))
    for i, s in enumerate(slices(m, cuts, lap, axis, whole)):
        joint = where if i == 0 else V(*at(cuts[i - 1])); n = first if i == 0 else name + str(i + 1); out.append(link(n, s, c, sh, joint, last)); last = n
    return out
def link(name, m, c, sh, joint=(0, 0, 0), parent=None): # malha em coordenadas do bicho -> peça com a junta na origem
    j = V(*joint); return (name, move(m, j), c, lambda p, n, g: sh(p + j, n, g), j, parent)
def cut(m, f, g, of=None):
    if getattr(m, "fine", 0): refine(m, f, m.fine, of)
    vals = iter(f(np.array(m.P))); m.cut(lambda p, n: float(next(vals)), g, of)
def stripe(m, f, w, g, of): # faixa |f| < w com as duas bordas retas
    cut(m, lambda P: f(P) - w, "_", of); cut(m, lambda P: f(P) + w, of, "_"); m.G = [g if x == "_" else x for x in m.G]
def thin(m, f, w, zone, g, of): # risco fino |f| < w dentro da zona, inteiro mesmo onde os triângulos são grandes
    cut(m, lambda P: np.maximum(f(P) - w, zone(P)), "_t", (of,)); cut(m, lambda P: f(P) + w, of, ("_t",)); m.G = [g if x == "_t" else x for x in m.G]
def scales(m, seeds, w, g, of, flat=1): # cada semente vira uma placa; o que sobra é a divisa
    Q = np.array(seeds)
    for i in range(len(Q)):
        def f(P):
            d = np.linalg.norm(P[:, None] * V(1, 1, flat) - Q[None], axis=2); own = d[:, i].copy(); d[:, i] = 1e9; return (own - d.min(1)) / 2 + w
        cut(m, f, g, of)
def move(m, at): m.P = [p - np.array(at, float) for p in m.P]; return m
def balls(m, spots, group):
    for c, r in spots: m.merge(pill(c, (r * 2,) * 3, group, 2, (8, 5)))
def grad(f, q, e=.05): I = np.eye(3) * e; d = f(np.vstack([q + I, q - I])); g = d[:3] - d[3:]; return g / (np.linalg.norm(g) or 1)
def snap(f, q): # leva o ponto q até a pele
    for _ in range(14):
        d = f(q[None])[0]
        if abs(d) < .002: break
        q = q - grad(f, q) * d * .9
    return q
def mirror(f): g = Mesh(); g.P = [p * V(-1, 1, 1) for p in f.P]; g.N = [n * V(-1, 1, 1) for n in f.N]; g.T = [(a, c, b) for a, b, c in f.T]; g.G = list(f.G); return g
def light(k=.86, up=.24): return lambda p, n, g: k + up * max(0, n[2]) - .06 * max(0, -n[2])

# ================================================================ TUBARÃO-BRANCO (30 studs)
class Boca:
    """Boca de tubarão sem emenda. A parte de baixo tem exatamente a pele da cabeça (`torso`); em volta do canto da boca ela é cortada
    em fatias de leque: a da frente é a mandíbula (Jaw) e as da garganta (Gola1, Gola2...) giram cada vez menos até chegar no corpo.
    Ao abrir, uma fatia escorrega para dentro da outra, então a pele dobra e nunca aparece fresta. ZM = linha da boca, C = canto (y)."""
    CUTS = [30, 44, 58, 72, 86, 100, 114, 128]; CORPO = 121 # graus em volta do canto da boca; 0 = para a frente, 90 = para baixo
    def __init__(s, torso, ZM, C, k=1.): s.torso, s.ZM, s.C, s.k = torso, ZM, C, k
    def leque(s, p): return np.arctan2(np.maximum(s.ZM - p[:, 2], 0), s.C - p[:, 1])
    def ceu(s, p): k = s.k; return smax(smax(s.torso(p) + .32 * k, p[:, 2] - s.ZM - .85 * k, .3), p[:, 1] - s.C - .7 * k, .3)
    def corpo(s, d, p):
        a = math.radians(s.CORPO); n = (p[:, 1] - s.C) * math.sin(a) + (s.ZM - p[:, 2]) * math.cos(a) # plano que sai do canto da boca
        return smax(np.maximum(d, -np.maximum(n, p[:, 2] - s.ZM)), -s.ceu(p), .1)
    def carne(s, p): return np.minimum(s.ceu(p) - .05, np.maximum(np.maximum(s.torso(p) + .3, np.degrees(s.leque(p)) - s.CORPO - 4), p[:, 2] - s.ZM + .04))
    def fundo(s, p): k = s.k; return smax(s.torso(p) + .44 * k, s.ZM - .95 * k - p[:, 2], .25)
    def lingua(s, p, g=0): k = s.k; return ellipsoid(p, (0, s.C - 1.3 * k, s.ZM - .95 * k), (.84 * k + g, 2.3 * k + g, .4 * k + g))
    def baixo(s, p):
        casca = smax(s.torso(p) + .012, p[:, 2] - s.ZM + .02, .1); d = smax(casca, -s.fundo(p), .14)
        return smin(d, np.maximum(s.lingua(p), casca + .1), .14)
    def pinta(s, j, line): j.G = ["base"] * len(j.G); cut(j, line, "white"); cut(j, lambda P: s.fundo(P) - .08, "gum"); cut(j, lambda P: s.lingua(P, .03), "tongue", ("gum",))
    def pecas(s, j, c, sh): # o ângulo entra como quarta coordenada, e a malha é fatiada nele
        A = s.leque(np.array(j.P)) * 2; j.P = [np.r_[p, a] for p, a in zip(j.P, A)]; j.N = [np.r_[n, 0] for n in j.N]; out = []
        for i, m in enumerate(slices(j, [math.radians(a) * 2 for a in s.CUTS], .12, 3, .5)[:-1]):
            m.P = [p[:3] for p in m.P]; m.N = [n[:3] / (np.linalg.norm(n[:3]) or 1) for n in m.N]; out.append(link("Gola%d" % i if i else "Jaw", m, c, sh, (0, s.C, s.ZM), "Body"))
        return out
    def dentes(s, mesh, up, inset, z, count, big, lean, seed=2): # fileira de lâminas que acompanha o contorno do lábio
        rng = np.random.default_rng(seed); A = np.linspace(-1.5, 1.5, 241); D = np.column_stack([np.sin(A), -np.cos(A), 0 * A]); O = V(0, s.C, s.ZM); T = np.zeros(len(A)); step = 6.4 * s.k
        for _ in range(26): T = np.where(s.torso(O + D * (T + step)[:, None]) + inset < 0, T + step, T); step /= 2 if _ > 0 else 1.
        Q = O + D * T[:, None]; L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(Q, axis=0), axis=1))]; at = np.linspace(L[-1] * .035, L[-1] * .965, count)
        for l in at:
            c = V(*[np.interp(l, L, Q[:, i]) for i in range(3)]); e = V(*[np.interp(l + .05, L, Q[:, i]) - np.interp(l - .05, L, Q[:, i]) for i in range(3)]); side = e / np.linalg.norm(e); o = V(side[1], -side[0], 0); c[2] = z; m = abs(2 * l / L[-1] - 1)
            h = big * (1 - .5 * m ** 1.6) * rng.uniform(.9, 1.1); w = min(h * .42, L[-1] / count * .5); K = V(0, 0, -up * h); P = [c - side * w - K * .35, c + side * w - K * .35, c - o * .15 * h - K * .35, c + o * .16 * h + K * .25, c + K - o * lean + side * rng.uniform(-.04, .04) * h]
            for a in ((0, 1, 3), (1, 4, 3), (4, 0, 3), (1, 2, 4), (2, 0, 4)):
                q = [P[i] for i in a]; f = np.cross(q[1] - q[0], q[2] - q[0]); f /= np.linalg.norm(f) or 1
                if f @ (sum(q) / 3 - (c + K * .2)) < 0: q = [q[0], q[2], q[1]]; f = -f
                mesh.add(q, [f] * 3, [(0, 1, 2)], "tooth")

def tubarao(dorsal=None, tail=None):
    ZM = -.75 # altura da boca
    def torso(p):
        y = p[:, 1]
        r = smooth(y, [-15.4, -15, -14.3, -13, -11, -7.5, -3, 1, 5, 9, 12.2, 14], [.02, .34, .72, 1.24, 1.92, 2.72, 3.1, 2.95, 2.25, 1.25, .66, .5]); cz = smooth(y, [-15, -10, -3, 6, 14], [.5, .25, 0, .25, .55])
        d = (np.hypot(p[:, 0] / .92, (p[:, 2] - cz) / 1.06) - r) * .85
        return smax(d, np.abs(y + .5) - 14.5, .6)
    B = Boca(torso, ZM, -8.0)
    GILLS = [(-7.15 + i * .5, 1.45 - i * .06) for i in range(5)]
    def body(p):
        d = torso(p); x = np.abs(p[:, 0]); d = d - .1 * np.exp(-((x - 1.35) / .55) ** 2 - ((p[:, 1] + 12) / 1.1) ** 2 - ((p[:, 2] - 1.15) / .3) ** 2) # sobrancelha
        d = smin(d, fin(p, smooth_poly(dorsal or [(-3.4, -1), (2.9, -1), (1.5, 1.2), (1.15, 2.6), (1.6, 4.3), (2.5, 6), (1.9, 6.5), (-.1, 4.7)], 3), (0, -1.4, 2.6), (0, 1, 0), (0, 0, 1), .36, 1.3, rim=.3), .6)
        d = smin(d, fin(p, smooth_poly([(-.8, -.4), (.8, -.4), (.55, .4), (1.1, 1.15), (.4, 1.15)], 2), (0, 8.4, 1.6), (0, 1, 0), (0, 0, 1), .16, .5, rim=.35), .3)
        d = smin(d, ellipsoid(p, (0, 12.4, .55), (1.12, 2, .24)), .4) # quilha
        d = smin(d, fin(p, smooth_poly(tail or [(-1.4, 0), (.4, 2.1), (3.2, 7), (4.2, 7.5), (4, 6.6), (3.55, 6.1), (3.3, 5), (2.2, 2), (1.5, -.1), (2.1, -2.9), (2.8, -5.1), (1.7, -4.7), (0, -2.1)], 3), (0, 13.4, .55), (0, 1, 0), (0, 0, 1), .38, 1.1, rim=.3), .5)
        for s in (-1, 1): d = smin(d, fin(p, smooth_poly([(-.3, -.8), (1.6, .2), (1.9, 1.5), (1, .95), (-.3, .9)], 2), (s * .9, 5.2, -1.2), (s * .72, .2, -.7), (0, 1, 0), .18, .6, rim=.35), .3)
        for y, h in GILLS: # guelras escavadas
            d = d + .15 * np.exp(-((p[:, 1] - y - .1 * (p[:, 2] - .3) ** 2) / .12) ** 2) * np.clip((h - np.abs(p[:, 2] - .1)) / .3, 0, 1) * (x > 1.4) * (x < 3.4)
        d = d + .035 * np.exp(-((p[:, 2] - .75) / .1) ** 2) * (x > 1.2) * (p[:, 1] > -5) # linha lateral
        d = smax(d, -(np.sqrt((x - .78) ** 2 * .6 + (p[:, 1] + 13.75) ** 2 + (p[:, 2] + .12) ** 2) - .15), .08) # narinas
        return B.corpo(d, p)
    m = part(body, (-3.7, -15.8, -5.8), (3.7, 18.6, 11.4), .125, 7000, .5)
    line = lambda P: P[:, 2] + .55 + (.1 * np.sin(P[:, 1] * 1.3) + .07 * np.sin(P[:, 1] * 2.9 + 1)) * np.clip((P[:, 1] + 12.8) / 1.5, 0, 1) - np.interp(P[:, 1], [-15.2, -14.4, -12.6, -11, -8, 0, 7, 12], [.5, .5, .45, .45, .1, -.6, -.55, .2])
    cut(m, lambda P: line(P) + 9 * np.clip((P[:, 1] - 12) / 2, 0, 1), "white")
    cut(m, B.carne, "gum")
    for y, h in GILLS: [thin(m, lambda P: P[:, 1] - y - .1 * (P[:, 2] - .3) ** 2, .055, lambda P: np.maximum(np.abs(P[:, 2] - .1) - h + .1, 1.5 - np.abs(P[:, 0])), "slit", g) for g in ("base", "white")]
    for y0, z0, a, n in ((-1.2, 1.2, .5, 1.1), (-.7, 1.05, .5, .9), (-.3, 1.0, .55, .6), (2.6, .5, -.35, .8)): # cicatrizes finas
        ca, sa = math.cos(a), math.sin(a); thin(m, lambda P: (P[:, 2] - z0) * ca - (P[:, 1] - y0) * sa, .035, lambda P: np.maximum(np.abs((P[:, 1] - y0) * ca + (P[:, 2] - z0) * sa) - n, .5 - P[:, 0]), "scar", "base")
    B.dentes(m, 1, .24, ZM + .08, 25, .72, .04); B.dentes(m, 1, .42, ZM + .16, 17, .5, .1, 5)
    for s in (-1, 1):
        at = V(s * 1.5, -11.75, .72); out = V(s * .93, -.32, .12)
        ring(m, at, out, [(-.1, .42, "lid"), (.1, .37, "lid"), (.12, .32, "lid"), (.02, .29, "lid")], 20); eyeball(m, at - out * .07, out, .3, .96, .8)
    # mandíbula: peça própria, com gengiva, língua e dentes
    j = part(B.baixo, (-3.3, -14.2, -3.6), (3.3, -5.2, -.4), .09, 4200, .3); B.pinta(j, line)
    B.dentes(j, -1, .3, ZM - .08, 23, .56, .08, 3); B.dentes(j, -1, .5, ZM - .16, 15, .42, .1, 7)
    wing = [(-.9, -1.5), (3.2, -.9), (6.2, 1.1), (8.3, 3.4), (8.7, 4.5), (7.6, 4.3), (5.2, 2.7), (3, 1.9), (1.6, 1.9), (-.9, 1.7)]; root = V(1.9, -4.2, -1.5); U, W = V(.9, .16, -.42), V(0, 1, 0)
    pf = lambda p: fin(p, smooth_poly(wing, 3), root, U, W, .46, 1.6, .012, rim=.3); a = part(pf, (.6, -6.6, -7.2), (10.4, 2, .2), .11, 1500, .3)
    up = np.cross(U / np.linalg.norm(U), W - U * (U @ W) / (U @ U)); up = up * np.sign(up[2]); cut(a, lambda P: (P - root) @ up - .012 * ((P - root) @ U / np.linalg.norm(U)) ** 2 * np.sign(up @ np.cross(U, W)) + .1, "white")
    c = {"base": (92, 112, 130), "white": (232, 235, 238), "gum": (150, 34, 50), "tongue": (206, 104, 112), "slit": (34, 44, 56), "scar": (148, 164, 178), "tooth": (252, 250, 240), "lid": (62, 78, 94), "rim": (18, 20, 26), "iris": (30, 34, 44), "pupil": (8, 9, 12), "glint": (255, 255, 255)}
    def shade(p, n, g):
        if g in ("base", "scar"):
            tip = max(0, abs(p[0]) - 6.4) * .1 + max(0, p[2] - 7) * .08 # pontas das nadadeiras mais escuras
            return .88 + .26 * max(0, n[2]) + .07 * noise(p, .8) + .05 * noise(p, 2.7) - .14 * max(0, min(1, (p[2] - .6) / 2.4)) - min(.3, tip)
        if g == "white": return .9 + .1 * max(0, n[2]) + .035 * noise(p, 1.7) - .1 * max(0, min(1, (p[2] + 1.2) / 1.4))
        if g == "gum": return .5 + .6 * max(0, min(1, (-p[1] - 8) / 4)) # garganta escura
        return 1
    CUTS = [-3.4, -.8, 1.7, 4, 6.2, 8.2, 10, 11.6, 13, 14.6, 16.2]
    return chain(m, CUTS, .42, c, shade, lambda y: (0, y, float(np.interp(y, [-10, -3, 6, 14], [.25, 0, .25, .55]))), whole=1.4) + B.pecas(j, c, shade) + [link("FinL", a, c, shade, root, "Body"), link("FinR", mirror(a), c, shade, root * V(-1, 1, 1), "Body")], (-20, -31, -2)

# ================================================================ POLVO (manto + gomo dos braços)
def polvo():
    rng = np.random.default_rng(9); bumps = []
    def head0(p):
        d = ellipsoid(p, (0, 1.6, 7.4), (3.1, 3.5, 4.2), (-18, 0, 0)); d = smin(d, cone(p, (0, .1, 4.4), (0, 0, .8), 2.1, 2.5), 1.2)
        d = smin(d, ellipsoid(p, (0, 0, .9), (3.7, 3.7, 1.25)), 1.1) # membrana entre os braços
        for s in (-1, 1):
            d = smin(d, ellipsoid(p, (s * 1.75, -1.35, 4.35), (1.05, 1.15, 1.15)), .5)
            d = smin(d, cone(p, (s * 1.75, -1.0, 5.1), (s * 2.05, -1.05, 5.85), .42, .13), .35) # chifrinho em cima do olho
        for k in range(8):
            b = math.radians(22.5 + 45 * k); o = V(math.sin(b), -math.cos(b), 0); d = smin(d, cone(p, o * 1.2 + V(0, 0, 1.4), o * 3.35 + V(0, 0, .22), 1.2, .8), .9)
        return smax(d, -(p[:, 2] + 1.1), .3)
    while len(bumps) < 70: # verruguinhas da pele
        q = V(rng.uniform(-3.4, 3.4), rng.uniform(-3, 5.4), rng.uniform(4.6, 11.8)); q = snap(head0, q)
        if (q[1] < -.6 and q[2] < 6.2) or any(np.linalg.norm(q - c) < .62 for c, _ in bumps): continue
        bumps.append((q, rng.uniform(.1, .24)))
    C = np.array([c for c, _ in bumps]); K = np.array([k for _, k in bumps])
    def head(p):
        d = head0(p)
        for i in range(0, len(C), 10): d = d - (K[i:i + 10] * np.exp(-((p[:, None] - C[i:i + 10]) ** 2).sum(2) / (K[i:i + 10] * 1.5) ** 2)).sum(1) * .8
        for s in (-1, 1): d = smin(d, np.maximum(cone(p, (s * 1.9, .9, 3.1), (s * 2.9, .1, 2.7), .62, .46), -cone(p, (s * 2.5, .4, 2.85), (s * 3.6, -.4, 2.4), .2, .36)), .3) # sifão
        return d + .045 * np.sin(p[:, 2] * 7 + 1.2 * np.sin(p[:, 0] * 2)) * np.exp(-((p[:, 2] - 3.3) / .6) ** 2) # rugas do pescoço
    m = part(head, (-5.4, -5.4, -1.8), (5.4, 6.4, 12.8), .12, 7200, .3)
    spots = []
    while len(spots) < 40: # manchas claras e escuras do manto
        q = snap(head0, V(rng.uniform(-3.4, 3.4), rng.uniform(-3, 5.4), rng.uniform(5.6, 11.8)))
        if all(np.linalg.norm(q - c) > r + .5 for c, r in spots): spots.append((q, rng.uniform(.28, .62)))
    for i, (q, r) in enumerate(spots): # manchas redondas, um pouco altas
        r *= .72; ring(m, q, grad(head0, q), [(-.12, r * 1.06, x := "pale" if i % 3 == 0 else "dark"), (.07, r, x), (.13, r * .6, x), (.15, .001, x)], 11)
    for s in (-1, 1):
        at = V(s * 2.18, -2.0, 4.42); out = V(s * .72, -.68, .1); ring(m, at, out, [(-.1, .86, "lid"), (.3, .74, "lid"), (.4, .62, "lid"), (.24, .55, "lid")], 18)
        eyeball(m, at - out * .06, out, .62, .84, .74, .36, (20, 14))
    L = 1.095; R0 = .95; Q = .905
    def seg(sides, tip=False):
        r1 = .16 if tip else R0 * Q; g = part(lambda p: cone(p, (0, 0, 0), (0, -L * (2.6 if tip else 1), 0), R0, r1), (-1.2, -3.6, -1.2), (1.2, 1.2, 1.2), .12, 150)
        g.N = [n if tip and p[1] < -L * 2.5 else (lambda q: q / (np.linalg.norm(q) or 1))(p * V(1, 0, 1)) for p, n in zip(g.P, g.N)] # brilho contínuo de um gomo para o outro
        cut(g, lambda P: P[:, 2] + .34, "under")
        for k in range(3 if tip else 1):
            y = L * (.5 + k * .8); r = R0 + (r1 - R0) * y / (L * (2.6 if tip else 1)); q = .3 * r / R0
            for s in (-1, 1):
                n = V(s * .42, 0, -.91); c = V(0, -y, 0) + n * r * .97; ring(g, c, n, [(-.06, q * 1.05, "sucker"), (.1, q, "sucker"), (.05, .001, "cup")], sides)
        return g
    c = {"base": (222, 98, 40), "dark": (182, 66, 34), "pale": (246, 146, 74), "neck": (168, 54, 42), "arm": (126, 32, 52), "edge": (160, 58, 58), "under": (250, 178, 104), "sucker": (255, 214, 162), "cup": (214, 128, 84), "lid": (196, 78, 36), "rim": (70, 26, 22), "iris": (252, 194, 48), "pupil": (22, 12, 16), "glint": (255, 255, 255)}
    pose = []; tips = []
    for k in range(8):
        b = 22.5 + 45 * k; M = np.eye(4); M[:3, :3] = rot(0, 0, b); M[:3, 3] = (math.sin(math.radians(b)) * 2.7, -math.cos(math.radians(b)) * 2.7, .3)
        turn = np.interp(np.arange(14) * 10 / 14, range(12), [-16, -8, 8, 22, 26, 22, 14, 0, -20, -36, -42, -42] if k % 2 else [-8, 0, 8, 12, 14, 18, 22, 28, 32, 34, 36, 36]) * 10 / 14
        for i in range(14):
            J = np.eye(4); J[:3, :3] = rot(-turn[i], 0, 0); M = M @ J; Z = np.eye(4) * Q ** i; Z[3, 3] = 1; (tips if i == 13 else pose).append(M @ Z); T = np.eye(4); T[1, 3] = -L * Q ** i; M = M @ T
    def shade(p, n, g):
        if g in ("edge", "under", "sucker", "cup", "arm"): return .84 + .28 * max(0, n[2]) + (.05 * noise(p, 1.6) if g == "arm" and p[2] > .8 else 0)
        if g in ("base", "dark", "pale"): # laranja em cima, vinho embaixo, passando de um para o outro aos poucos
            k = min(1, max(0, (p[2] - 1.7 - .35 * noise(p, 1.1)) / 3.4)); k = k * k * (3 - 2 * k); mix = np.array(c["arm"], float) / np.array(c["base"], float)
            return (mix * (1 - k) + k) * (.82 + .28 * max(0, n[2]) + .05 * noise(p, 1.9) + .04 * noise(p, 4.3) + .012 * (p[2] - 7))
        return 1
    ac = {**c, "base": c["arm"]}; top = lambda p, n, g: .84 + .26 * max(0, n[2]) if g != "cup" else 1
    CUTS = [6.15, 7.5, 8.8, 10]
    return chain(m, CUTS, .3, c, shade, lambda z: (0, .55 + (z - 6.15) * .33, z), axis=2, whole=1.5) + [("Arm", seg(7), ac, top), ("Tip", seg(6, True), ac, top)], (-17, -37, 15), {"Arm": pose, "Tip": tips}

# ================================================================ PEIXES
def swimmer(m, c, shade, cuts, side, wing): # peixe: corpo em vértebras e as duas nadadeiras que abanam
    f = membrane(*wing); f.fine = 0
    return chain(m, cuts, .1, c, shade, lambda y: (0, y, 0), whole=.75) + [link("FinL", f, c, shade, side, "Body"), link("FinR", mirror(f), c, shade, V(*side) * V(-1, 1, 1), "Body")]
flat = lambda pts, x=0: [(x, y, z) for y, z in pts]

def palhaco():
    def core(p): d = ellipsoid(p, (0, -.25, 0), (.64, 1.72, 1.0)); d = smin(d, ellipsoid(p, (0, -1.4, -.06), (.45, .52, .6)), .35); return smin(d, cone(p, (0, .8, 0), (0, 1.75, 0), .52, .27), .45)
    def body(p):
        d = core(p); x = np.abs(p[:, 0])
        d = d + .035 * np.exp(-((np.hypot(p[:, 1] + 1.35, p[:, 2] * .9) - .66) / .05) ** 2) * (p[:, 1] > -1.1) * (x > .15) # guelra
        lips = -.2 + .25 * x * x; d = d - .035 * np.exp(-((p[:, 1] + 1.88) / .13) ** 2 - ((np.abs(p[:, 2] - lips) - .07) / .06) ** 2) + .09 * np.exp(-((p[:, 2] - lips) / .035) ** 2) * (p[:, 1] < -1.6) # lábios e boca
        return smax(d, p[:, 1] - 1.68, .05)
    m = part(body, (-.9, -2.3, -1.3), (.9, 1.9, 1.3), .035, 1300, .2)
    for y, w in ((-.95, .2), (.15, .24), (1.32, .13)):
        f = lambda P, y=y: P[:, 1] - y - .17 * np.cos(P[:, 2] * 1.9) - .02 * np.sin(P[:, 2] * 5); every = lambda P: -np.ones(len(P))
        thin(m, f, w + .05, every, "black", "base"); thin(m, f, w, every, "band", "black")
    thin(m, lambda P: P[:, 2] + .2 - .25 * P[:, 0] ** 2, .018, lambda P: P[:, 1] + 1.68, "mouth", "base")
    trim = [(.7, "base"), (.76, "pale"), (1.01, "black")]
    m.merge(membrane(flat([(-.8, .72), (-.25, .86), (.3, .78), (.75, .56), (1.2, .3)]), flat([(-.72, 1.02), (-.32, 1.4), (.12, 1.3), (.4, 1.16), (.82, 1.5), (1.3, 1.38), (1.5, .72)]), 12, trim, .05, .05, .012))
    m.merge(membrane(flat([(.35, -.74), (.8, -.54), (1.2, -.3)]), flat([(.45, -1.12), (.8, -1.45), (1.28, -1.3), (1.48, -.7)]), 9, trim, .045, .05, .012))
    for k in (-1, 1): m.merge(membrane([(k * .16, -.72, -.78), (k * .2, -.3, -.84)], [(k * .3, -.6, -1.38), (k * .42, -.2, -1.62), (k * .34, .12, -1.2)], 6, trim, .045, .04, .012))
    m.merge(membrane(flat([(1.5, -.24), (1.56, 0), (1.5, .24)]), flat([(2.02, -.78), (2.5, -.66), (2.72, -.3), (2.76, 0), (2.72, .3), (2.5, .66), (2.02, .78)]), 10, trim, .06, .03, .012))
    for s in (-1, 1):
        at = snap(core, V(s * .43, -1.32, .2)); out = grad(core, at); ring(m, at, out, [(-.08, .2, "ring"), (.035, .175, "ring"), (.03, .14, "ring")], 18); eyeball(m, at - out * .06, out, .158, .86, .7, 1, (16, 12))
    c = {"base": (250, 112, 18), "band": (252, 250, 246), "black": (26, 24, 34), "pale": (255, 206, 128), "mouth": (132, 44, 14), "ring": (255, 150, 44), "rim": (40, 22, 18), "iris": (226, 92, 20), "pupil": (14, 12, 16), "glint": (255, 255, 255)}
    def shade(p, n, g):
        if g not in ("base", "band"): return 1
        k = .88 + .2 * max(0, n[2]) + .03 * noise(p, 4); return k * np.array([1, 1 + .16 * n[2] - .06 * max(0, -n[2]), 1]) if g == "base" else k + .04
    side = (.52, -.45, -.25); wing = ([(.5, -.42, -.46), (.56, -.42, -.25), (.5, -.42, -.04)], [(.72, .1, -.86), (.98, .52, -.72), (1.1, .68, -.3), (1.0, .55, .1), (.74, .1, .26)], 6, trim, .04, -.06, .012)
    return swimmer(m, c, shade, [-.4, .2, .7, 1.18, 1.58, 2.05], side, wing), (-5, -5.4, 1.6)

def cirurgiao():
    def core(p): d = ellipsoid(p, (0, 0, 0), (.46, 1.6, 1.16)); d = smin(d, cone(p, (0, -1.3, -.14), (0, -1.86, -.3), .36, .15), .45); return smin(d, cone(p, (0, 1.1, 0), (0, 1.85, 0), .4, .19), .4)
    def body(p):
        d = core(p); x = np.abs(p[:, 0])
        d = d + .028 * np.exp(-((np.hypot(p[:, 1] + 1.5, p[:, 2] * .8) - .74) / .045) ** 2) * (p[:, 1] > -1.2) * (x > .12) # guelra
        d = d - .03 * np.exp(-((p[:, 1] + 1.95) / .1) ** 2 - ((np.abs(p[:, 2] + .3) - .055) / .05) ** 2) + .06 * np.exp(-((p[:, 2] + .3) / .03) ** 2) * (p[:, 1] < -1.75) # lábios e boca
        return smax(d, p[:, 1] - 1.78, .05)
    m = part(body, (-.7, -2.3, -1.4), (.7, 1.95, 1.4), .035, 1300, .18); eye = V(.3, -1.12, .34)
    mark = lambda P: np.minimum(np.maximum(ellipsoid(P, (0, .35, .22), (3, 1.55, .72)), -ellipsoid(P, (0, .3, .02), (3, .68, .3), (8, 0, 0))), cone(P * V(0, 1, 1), (0, -.7, .5), (0, eye[1], eye[2]), .3, .2))
    cut(m, lambda P: mark(P) - .05, "glow"); cut(m, mark, "black")
    thin(m, lambda P: P[:, 2] + .3, .015, lambda P: P[:, 1] + 1.78, "black", "base")
    cut(m, lambda P: np.maximum(np.maximum(np.abs(P[:, 2]) - .16 * np.clip((P[:, 1] - 1.2) / .5, 0, 1), P[:, 1] - 1.8), 1.2 - P[:, 1]), "yellow") # espinho da cauda
    trim = [(.8, "base"), (.86, "glow"), (1.01, "black")]
    m.merge(membrane(flat([(-1.0, .72), (-.4, 1.0), (.3, 1.0), (1.0, .7), (1.45, .34)]), flat([(-.9, 1.02), (-.3, 1.5), (.45, 1.62), (1.2, 1.4), (1.75, .95), (1.72, .5)]), 15, trim, .045, .04, .012))
    m.merge(membrane(flat([(-.5, -.95), (.2, -1.02), (.9, -.76), (1.45, -.34)]), flat([(-.4, -1.26), (.3, -1.56), (1.1, -1.4), (1.72, -.95), (1.7, -.5)]), 12, trim, .045, .04, .012))
    for k in (-1, 1): m.merge(membrane([(k * .12, -.75, -.86), (k * .14, -.5, -.94)], [(k * .2, -.5, -1.3), (k * .26, -.2, -1.45), (k * .2, -.12, -1.15)], 4, [(1.01, "base")], .04, 0, .012))
    cols = 27; tail = membrane(flat([(1.62, -.2), (1.7, 0), (1.62, .2)]), flat([(2.75, -1.15), (2.52, -.6), (2.42, 0), (2.52, .6), (2.75, 1.15)]), 9, [(1.01, "yellow")], .055, .03, .012); tail.fine = .1
    cut(tail, lambda P: .13 + .74 * np.maximum(P[:, 1] - 1.62, 0) - np.abs(P[:, 2]), "black"); m.merge(tail)
    for s in (-1, 1):
        at = snap(core, V(s * .38, eye[1], eye[2])); out = grad(core, at); ring(m, at, out, [(-.08, .19, "glow"), (.03, .165, "glow"), (.03, .135, "glow")], 18); eyeball(m, at - out * .06, out, .152, .84, .7, 1, (16, 12))
    c = {"base": (30, 72, 232), "glow": (92, 146, 255), "black": (14, 16, 48), "yellow": (253, 218, 32), "rim": (10, 12, 30), "iris": (44, 40, 74), "pupil": (6, 6, 12), "glint": (255, 255, 255)}
    shade = lambda p, n, g: .86 + .28 * max(0, n[2]) + .04 * noise(p, 4) if g in ("base", "black") else .92 + .1 * max(0, n[2])
    wing = ([(.4, -.4, -.36), (.44, -.4, -.2), (.4, -.4, -.04)], [(.6, .1, -.72), (.84, .48, -.55), (.95, .56, -.22), (.84, .42, .08), (.6, .05, .14)], 6, [(.72, "yellow"), (1.01, "yellow")], .035, -.05, .012)
    return swimmer(m, c, shade, [-.4, .2, .72, 1.22, 1.64, 2.1], (.42, -.42, -.2), wing), (-5, -5.4, 1.6)

# ================================================================ TARTARUGA-VERDE (casco de 9 studs)
def tartaruga():
    seeds = [V(0, y, 2) for y in (-3.0, -1.25, .75, 2.75, 4.1)] + [V(s * 2.05, y, 1.3) for s in (-1, 1) for y in (-2.3, -.3, 1.75, 3.2)] # placas do casco
    rim = [V(3.9 * math.sin(a), .2 + 4.85 * math.cos(a), -.2) for a in np.linspace(0, 2 * math.pi, 24, endpoint=False)]; S = np.array(seeds + rim)
    def shell(p):
        a = np.arctan2(p[:, 0], p[:, 1] - .2); saw = .1 * np.abs(np.sin(a * 12)) * np.clip((p[:, 1] - .5) / 3, 0, 1) * np.clip((.9 - p[:, 2]) / .9, 0, 1) # borda recortada atrás
        d = ellipsoid(p, (0, .2, -.2), (3.75, 4.7, 2.5)); d = smin(d, ellipsoid(p, (0, .2, -.12), (4.0, 4.95, .42)), .35) - saw
        d = d - .1 * np.exp(-(p[:, 0] / .22) ** 2) * (p[:, 2] > 1) # quilha
        return smax(d + .07 * np.exp(-(cells(p, S) / .07) ** 2) * (p[:, 2] > -.3), -(p[:, 2] + .42), .3)
    def body(p):
        d = smin(ellipsoid(p, (0, .1, -.35), (3.2, 4.2, 1.0)), cone(p, (0, -3.6, -.1), (0, -5.3, .35), 1.0, .78), .5)
        d = d + .05 * np.sin(p[:, 1] * 8 + np.abs(p[:, 0]) * 2) * np.exp(-((p[:, 1] + 4.5) / .5) ** 2) # rugas do pescoço
        d = smin(d, ellipsoid(p, (0, -6.05, .55), (.94, 1.22, .98)), .35); d = smin(d, cone(p, (0, -6.7, .4), (0, -7.18, .18), .56, .24), .3); d = smin(d, ellipsoid(p, (0, -6.35, -.08), (.68, .95, .42)), .22)
        for s in (-1, 1):
            d = smin(d, cone(p, (s * .5, -6.85, 1.02), (s * .92, -6.0, 1.02), .16, .2), .25) # sobrancelha
            d = smax(d, -ellipsoid(p, (s * .92, -6.45, .66), (.24, .4, .3), (0, 0, -s * 16)), .08); d = smax(d, -ellipsoid(p, (s * .13, -7.3, .42), (.05, .12, .05)), .04)
        d = d + .07 * np.exp(-((p[:, 2] + .02 - .1 * (p[:, 1] + 7.1) ** 2 * .6) / .045) ** 2) * np.clip((-5.75 - p[:, 1]) / .3, 0, 1) # linha do bico
        return smin(d, cone(p, (0, 4.2, -.3), (0, 5.4, -.5), .36, .08), .2)
    m = part(body, (-3.8, -7.8, -1.8), (3.8, 5.8, 2), .08, 4200, .34)
    top = [V(0, -6.5, 1.5), V(0, -5.75, 1.55), V(0, -5.05, 1.4)] + [V(s * x, y, z) for s in (-1, 1) for x, y, z in ((.3, -7.0, .95), (.5, -6.35, 1.42), (.62, -5.65, 1.3), (.5, -5.05, 1.2), (.95, -5.95, .95), (.98, -5.45, .8), (.9, -5.0, .75), (1.02, -5.75, .4), (.95, -5.3, .3), (.85, -4.85, .3), (.93, -6.0, -.02), (.85, -5.5, -.12))] # escamas da cabeça
    cut(m, lambda P: np.maximum(P[:, 1] + 4.75, np.maximum(-.2 - P[:, 2] + .5 * np.clip(-5.6 - P[:, 1], 0, 2), .72 * np.clip((-6.1 - P[:, 1]) * 3, 0, 1) + .25 - P[:, 2] - .3 * (P[:, 1] > -5.6))), "_h", ("base",)); scales(m, top, .045, "brown", "_h"); m.G = ["line" if g == "_h" else g for g in m.G]
    belly = lambda P: np.maximum(P[:, 2] + .62, np.hypot(P[:, 0] / 2.7, P[:, 1] / 3.9) - 1); cut(m, belly, "belly", ("base",))
    thin(m, lambda P: P[:, 0], .05, belly, "seam", "belly")
    for y in (-2.6, -1.3, 0, 1.3, 2.6): thin(m, lambda P: P[:, 1] - y - .15 * np.abs(P[:, 0]), .045, belly, "seam", "belly")
    thin(m, lambda P: P[:, 2] + .02 - .06 * (P[:, 1] + 7.1) ** 2, .03, lambda P: P[:, 1] + 5.85, "mouth", "base")
    for s in (-1, 1): eyeball(m, (s * .74, -6.45, .64), (s * .93, -.36, .06), .3, .92, .72, .8); ring(m, (s * .76, -6.46, .64), (s * .93, -.36, .06), [(0, .38, "lid"), (.13, .32, "lid"), (.14, .26, "lid"), (.04, .22, "lid")], 16)
    c = part(shell, (-4.5, -5.3, -.8), (4.5, 5.7, 2.8), .095, 2800, .55); c.G = ["line"] * len(c.G); scales(c, S, .06, "plate", "line"); c.fine = 0
    rng = np.random.default_rng(3)
    for i, q in enumerate(seeds): # raios verdes que saem do centro de cada placa
        own = lambda P: (lambda D: D[:, i] - np.delete(D, i, 1).min(1))(np.linalg.norm(P[:, None] - S[None], axis=2)) / 2 + .1; n = 5 if i % 2 else 6; t0 = rng.uniform(0, 1)
        for k in range(n):
            a = 2 * math.pi * (k + t0 + rng.uniform(-.2, .2)) / n; ca, sa = math.cos(a), math.sin(a); L = rng.uniform(.9, 1.5); w = rng.uniform(.07, .13)
            along = lambda P: (P[:, 0] - q[0]) * ca + (P[:, 1] - q[1]) * sa; wide = lambda P: w * np.clip(1.15 - along(P) / L, -.2, 1)
            side = lambda P: (P[:, 1] - q[1]) * ca - (P[:, 0] - q[0]) * sa
            cut(c, lambda P: np.maximum(np.maximum(side(P) - wide(P), .12 - along(P)), own(P)), "_r", ("plate",)); cut(c, lambda P: side(P) + wide(P), "plate", ("_r",)); c.G = ["ray" if g == "_r" else g for g in c.G]
    m2 = c
    rng = np.random.default_rng(6)
    def flipper(pts, size, target, gap):
        poly = smooth_poly(pts, 2); Q = []
        for _ in range(6000):
            q = V(rng.uniform(.3, size[0]), rng.uniform(-1.6, size[1]), 0); e = poly2(q[:1], q[1:2], poly)[0]; big = gap * (1.25 if e > -.3 else 1)
            if e < -.03 and all(np.linalg.norm(q - k) > big for k in Q): Q.append(q)
        N = np.array(Q)
        def f0(p): return fin(p, poly, (0, 0, 0), (1, 0, 0), (0, 1, 0), .32, .9, -.02, rim=.3) + .035 * np.exp(-(cells(p * V(1, 1, 0), N) / .05) ** 2) * (p[:, 0] > .3)
        f = part(f0, (-1, -2.4, -1.6), size, .085, target, .34)
        cut(f, lambda P: .32 - P[:, 0], "_h", ("base",)); scales(f, Q, .04, "brown", "_h", 0); cut(f, lambda P: P[:, 2] + .02 * P[:, 0] ** 2 + .05, "belly", ("brown", "_h")); f.G = ["line" if g == "_h" else g for g in f.G]
        return f
    a = flipper([(-.4, -1), (1.6, -1.35), (3.6, -.45), (5.6, 1.6), (6, 2.7), (5, 2.75), (3, 1.4), (1.2, .9), (-.4, .8)], (6.6, 3.4, .8), 1700, .46); b = flipper([(-.3, -.6), (1.2, -.6), (2.5, .4), (2.7, 1.3), (1.4, 1.2), (-.3, .6)], (3.2, 2, .8), 700, .46)
    col = {"base": (146, 178, 116), "brown": (116, 84, 58), "plate": (98, 88, 42), "ray": (96, 112, 44), "line": (184, 208, 132), "belly": (222, 214, 160), "seam": (176, 162, 108), "mouth": (70, 74, 48), "lid": (120, 146, 92), "rim": (22, 24, 34), "iris": (40, 48, 92), "pupil": (10, 10, 20), "glint": (255, 255, 255)}
    def shade(p, n, g):
        if g in ("plate", "ray"):
            k = min(1, np.linalg.norm(S - p, axis=1).min() / 1.35) # verde e claro no meio, marrom perto da divisa
            return (np.array([1.05, 1.3, 1]) * (1 - k) + (np.array([1.0, .78, .8]) if g == "plate" else np.array([1.05, .86, .82])) * k) * (.86 + .22 * max(0, n[2]) + .06 * noise(p, 2))
        if g in ("rim", "iris", "pupil", "glint"): return 1
        return .84 + .24 * max(0, n[2]) + .08 * noise(p, 1.9)
    out = []; (skull, neck, trunk) = slices(m, [-5.35, -4.45], .3, 1, 1.2)
    out += [link("Body", trunk, col, shade), link("Shell", m2, col, shade, (0, 0, 0), "Body"), link("Neck", neck, col, shade, (0, -4.45, .1), "Body"), link("Head", skull, col, shade, (0, -5.35, .35), "Neck")]
    for name, f, at, cuts in (("Fin", a, (3.0, -2.9, -.35), [1.5, 2.8, 4.1]), ("Leg", b, (2.5, 3.2, -.4), [1.3])): # nadadeiras em gomos
        for side, k in (("L", 1), ("R", -1)):
            last = "Body"
            for i, g in enumerate(slices(f, cuts, .2, 0)):
                g.P = [q + V(*at) for q in g.P]; n = name + side + str(i + 1); x = ([0] + cuts)[i]
                out.append(link(n, g if k > 0 else mirror(g), col, shade, (k * (at[0] + x), at[1] + (0 if i == 0 else .22 * x if name == "Fin" else 0), at[2]), last)); last = n
    return out, (-13, -17, 9)

ALL = {"Tubarao": tubarao, "Polvo": polvo, "Palhaco": palhaco, "Cirurgiao": cirurgiao, "Tartaruga": tartaruga}
if __name__ == "__main__":
    reset(); name = sys.argv[2]; pieces, cam, *arms = ALL[name](); arms = arms[0] if arms else {}
    export(name, pieces, sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 3:
        items = []; wide = float(os.environ.get("BOCA", "14")); cam = [float(v) for v in os.environ["CAM"].split(",")] if "CAM" in os.environ else cam
        look = [float(v) for v in os.environ["OLHA"].split(",")] if "OLHA" in os.environ else (0, 1 if name == "Tubarao" else 0, 3.4 if name == "Polvo" else 0)
        for n, m, c, sh, *link in pieces:
            if n in arms: items += [(m, c, sh, M) for M in arms[n]]; continue
            M = np.eye(4); M[:3, 3] = link[0]
            if n == "Jaw": M[:3, :3] = rot(wide, 0, 0)
            items.append((m, c, sh, M))
        photo(items, sys.argv[3], cam, look, 50)
