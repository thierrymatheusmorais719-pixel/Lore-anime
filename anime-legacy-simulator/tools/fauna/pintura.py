"""Pintura à mão por contas: cor em degradê, sombra nas dobras, luz nas quinas, pincelada e desenhos em faixa.
Usada pelos animais do mar no estilo anime (baleia.py, tubaroes.py...)."""
from bichos import *

def rgb(*c): return np.array(c, float)
def ramp(x, stops):
    """stops: [(posição, cor)] -> cor misturada."""
    x = min(max(x, stops[0][0]), stops[-1][0])
    for (a, ca), (b, cb) in zip(stops, stops[1:]):
        if x <= b:
            k = (x - a) / (b - a); k = k * k * (3 - 2 * k); return ca * (1 - k) + cb * k
    return stops[-1][1]
def brush(p, size, long=3.2):
    """Pincelada: manchas compridas no sentido do corpo, em degraus suaves (-1 a 1)."""
    q = np.asarray(p, float) / size; q = q * V(1, 1 / long, 1)
    n = .6 * noise(q, 1) + .4 * noise(q * 2.1 + 3.7, 1) + .3 * noise(q * 4.3 + 9, 1); return math.tanh(n * 3.2)
KEY = lambda p: (round(float(p[0]), 3), round(float(p[1]), 3), round(float(p[2]), 3))
class Relief:
    """Dobras e quinas da pele, medidas de uma vez para a malha toda. ao: 0 = dobra funda, 1 = pele aberta; edge > 0 em quina."""
    def __init__(self, f, reach, fine): self.f, self.reach, self.fine, self.seen = f, reach, fine, {}
    def prime(self, m, at=(0, 0, 0), flip=False):
        P = np.array(m.P) + np.array(at, float); N = np.array(m.N); s = V(-1, 1, 1) if flip else V(1, 1, 1); P, N = P * s, N * s; r, e = self.reach, self.fine
        ao = np.clip(.6 * self.f(P + N * r) / r + .4 * self.f(P + N * r * .4) / (r * .4), 0, 1.15)
        A = np.cross(N, np.where(np.abs(N[:, 2:]) < .9, [[0., 0, 1]], [[0., 1, 0]])); A /= np.maximum(np.linalg.norm(A, axis=1, keepdims=True), 1e-9); B = np.cross(N, A)
        edge = np.clip(sum(self.f(P + D * e) for D in (A, -A, B, -B)) / 4 / e * 3, -1, 1)
        for p, a, b in zip(P, ao, edge): self.seen[KEY(p)] = (float(a), float(b))
    def at(self, p): return self.seen.get(KEY(p), (1., 0.))
def ribbon(points, wide, steps=60, axes=(1, 2)):
    """Faixa pintada que segue uma curva e afina nas pontas: devolve f(P) < 0 dentro da faixa. axes = plano do desenho."""
    c = spline([(*q, 0) for q in points], steps)[:, :2]; t = np.linspace(0, 1, steps); w = wide * np.sin(math.pi * np.clip(t, .02, .98) ** .75)
    def f(P):
        q = P[:, axes][:, None]; a, b = c[:-1][None], c[1:][None]; ab = b - a; k = np.clip(((q - a) * ab).sum(2) / (ab * ab).sum(2), 0, 1)
        return (np.linalg.norm(q - a - ab * k[..., None], axis=2) - (w[:-1] + (w[1:] - w[:-1]) * k)).min(1)
    return f
def draw(m, f, g, of, size): # desenho fino: divide a malha só onde a faixa passa
    refine(m, f, size, of, size * .55); vals = iter(f(np.array(m.P))); m.cut(lambda p, n: float(next(vals)), g, of)
def swirl(center, r, turns, start, way=1, n=26):
    """Pontos de uma espiral, do meio para fora."""
    return [(center[0] + r * (i / n) ** .8 * math.cos(start + way * turns * 2 * math.pi * i / n), center[1] + r * (i / n) ** .8 * math.sin(start + way * turns * 2 * math.pi * i / n)) for i in range(2, n + 1)]
def big_eye(m, f, at, out, r, lid="lid", iris=.8, pupil=.5, slit=1.25, brow=.5):
    """Olho de anime: pálpebra grossa, íris viva e dois brilhos."""
    q = snap(f, V(*at)); n = V(*out) / np.linalg.norm(out)
    ring(m, q, n, [(-r * .6, r * 1.9, lid), (r * .22, r * 1.5, lid), (r * .42, r * 1.16, lid), (r * .2, r * .95, lid)], 26)
    eyeball(m, q - n * r * .42, n, r, iris, pupil, slit, (24, 16))
WHITE = np.array((255., 255, 255))

# ---------------------------------------------------------------- acabamento de um bicho inteiro, já em peças
def warp(pieces, fn):
    """Exagera a silhueta: fn leva pontos (N, 3) do bicho para o lugar novo. Juntas e normais vão junto. Nadadeira direita = espelho da esquerda."""
    out = []; e = 1e-3; I = np.eye(3)
    for name, m, c, sh, j, up in pieces:
        P = np.array(m.P) + j; J = np.stack([(fn(P + I[i] * e) - fn(P - I[i] * e)) / (2 * e) for i in range(3)], 2); N = np.linalg.solve(np.transpose(J, (0, 2, 1)), np.array(m.N)[..., None])[..., 0]
        q = fn(np.array(j, float)[None])[0]; m.P = list(fn(P) - q); m.N = list(N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)); out.append((name, m, c, sh, q, up))
    return out
def grow(center, r, k, side=True):
    """Aumenta k vezes tudo que está a até r de center (e do espelho dele), sem degrau."""
    c = V(*center)
    def f(P):
        for s in ((1, -1) if side else (1,)):
            q = P - c * V(s, 1, 1); w = np.clip(1 - (q * q).sum(1) / r ** 2, 0, 1)[:, None] ** 2; P = P + q * (k - 1) * w
        return P
    return f
def girth(ys, ks, cz=lambda y: 0, power=(1, 1)):
    """Engrossa ou afina o corpo conforme y."""
    def f(P):
        k = smooth(P[:, 1], ys, ks); z = cz(P[:, 1]); return np.column_stack([P[:, 0] * k ** power[0], P[:, 1], z + (P[:, 2] - z) * k ** power[1]])
    return f
def mark(pieces, f, g, of, size=.3, only=None, thin_=True):
    """Desenho pintado que atravessa as peças do corpo."""
    for name, m, _, _, j, _ in pieces:
        if only and not only(name): continue
        w = lambda P: f(P + j)
        if thin_: draw(m, w, g, of, size)
        else: refine(m, w, size, of); vals = iter(w(np.array(m.P))); m.cut(lambda p, n: float(next(vals)), g, of)

def paint(pieces, skins, level, plain, reach=1.2, stroke=1., rays=20, loose=()):
    """Pinta o bicho todo: degradê por altura, sombra nas dobras (raios contra o bicho inteiro), luz nas quinas e pincelada.
    skins[grupo] = (degradê, cor da sombra); plain[grupo] = cor lisa."""
    from mathutils.bvhtree import BVHTree
    P, T = [], []
    for name, m, _, _, j, _ in pieces:
        if name not in loose: at = len(P); P += [tuple(p + j) for p in m.P]; T += [tuple(at + i for i in t) for t in m.T]
    tree = BVHTree.FromPolygons(P or [(0, 0, 0), (1e-3, 0, 0), (0, 1e-3, 0)], T or [(0, 1, 2)], all_triangles=True); g = (1 + 5 ** .5) / 2; k = np.arange(rays) + .5; z = np.sqrt(1 - k / rays * .92); a = 2 * math.pi * k / g; H = np.column_stack([np.sqrt(1 - z * z) * np.cos(a), np.sqrt(1 - z * z) * np.sin(a), z])
    out = []; done = {}
    for name, m, c, _, j, up in pieces:
        Q = np.array(m.P); N = np.array(m.N); n = len(Q); E = np.array([(t[i], t[(i + 1) % 3]) for t in m.T for i in range(3)]); E = np.vstack([E, E[:, ::-1]]); twin = done.get(name.replace("R", "L", 1)) if re.match(r"(Fin|Leg)R", name) else None
        if twin is not None and len(twin[0]) == n: ao, edge = twin
        else:
            ao = np.ones(n); kind = [None] * n
            for t, h in zip(m.T, m.G):
                for i in t: kind[i] = h
            for i in range(n):
                if kind[i] not in skins or name in loose: continue
                w = N[i]; u = np.cross(w, V(0, 0, 1) if abs(w[2]) < .9 else V(1, 0, 0)); u /= np.linalg.norm(u) or 1; D = H @ np.array([u, np.cross(w, u), w]); o = Vector(Q[i] + j + w * .02 * reach); lost = 0.
                for d in D:
                    hit, hn, _, far = tree.ray_cast(o, Vector(d), reach)
                    if hit is not None and hn.dot(Vector(d)) < 0: lost += 1 - far / reach
                ao[i] = 1 - lost / rays
            deg = np.maximum(np.bincount(E[:, 0], minlength=n), 1); D = Q[E[:, 1]] - Q[E[:, 0]]; L = np.maximum(np.linalg.norm(D, axis=1), 1e-6); edge = -np.bincount(E[:, 0], (D * N[E[:, 0]]).sum(1) / L, n) / deg
            for _ in range(2): ao = .5 * ao + .5 * np.bincount(E[:, 0], ao[E[:, 1]], n) / deg; edge = .5 * edge + .5 * np.bincount(E[:, 0], edge[E[:, 1]], n) / deg
        done[name] = (ao, edge); seen = {KEY(p): (x, y) for p, x, y in zip(Q, ao, edge)}
        def shade(p, n, g, seen=seen, j=j, hand=(-1 if "R" in name[-3:] and name[:3] in ("Fin", "Leg") else 1)):
            if g not in skins: return .86 + .16 * max(0, n[2]) if g in ("tooth", "shell", "lid") else 1
            ao, edge = seen.get(KEY(p), (1., 0.)); w = (p + j) * V(hand, 1, 1); stops, deep = skins[g]; col = ramp(level(w, n * V(hand, 1, 1), g) + .11 * brush(w, stroke), stops)
            k = min(1, max(0, (1 - ao) * 2.1 - .06)); col = col * (1 - k) + deep * k
            col = col + (WHITE - col) * min(.4, max(0, edge - .06) * 1.1) + (WHITE - col) * .07 * max(0, n[2]); return col * (.9 + .1 * max(0, n[2] + .4)) / 255
        out.append((name, m, {**plain, **{g: WHITE for g in skins}}, shade, j, up))
    return out
def blend(a, b, k): return a * (1 - k) + b * k
