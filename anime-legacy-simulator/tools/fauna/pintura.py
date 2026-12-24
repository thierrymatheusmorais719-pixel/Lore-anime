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
    refine(m, f, size, of, True); vals = iter(f(np.array(m.P))); m.cut(lambda p, n: float(next(vals)), g, of)
def swirl(center, r, turns, start, way=1, n=26):
    """Pontos de uma espiral, do meio para fora."""
    return [(center[0] + r * (i / n) ** .8 * math.cos(start + way * turns * 2 * math.pi * i / n), center[1] + r * (i / n) ** .8 * math.sin(start + way * turns * 2 * math.pi * i / n)) for i in range(2, n + 1)]
def big_eye(m, f, at, out, r, lid="lid", iris=.8, pupil=.5, slit=1.25, brow=.5):
    """Olho de anime: pálpebra grossa, íris viva e dois brilhos."""
    q = snap(f, V(*at)); n = V(*out) / np.linalg.norm(out)
    ring(m, q, n, [(-r * .6, r * 1.9, lid), (r * .22, r * 1.5, lid), (r * .42, r * 1.16, lid), (r * .2, r * .95, lid)], 26)
    eyeball(m, q - n * r * .42, n, r, iris, pupil, slit, (24, 16))
WHITE = (255, 255, 255)
