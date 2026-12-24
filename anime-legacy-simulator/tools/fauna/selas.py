"""Sela da baleia-jubarte: assento de couro, manta, correias, fivelas, estribos e rédeas de corda, no formato do dorso dela.
Uso: python selas.py pasta_saida Baleia [foto.png]     Mesmas medidas de bichos.py (frente em -Y, cima em +Z)."""
from montarias import *
import bichos

def soften(m, angle=52): # sombreado liso onde a dobra é suave; as quinas continuam marcadas
    P = np.array(m.P); T = np.array(m.T); a, b, c = P[T[:, 0]], P[T[:, 1]], P[T[:, 2]]; n = np.cross(b - a, c - a); size = np.linalg.norm(n, axis=1, keepdims=True); f = n / np.maximum(size, 1e-9)
    near = {}; lim = math.cos(math.radians(angle))
    for i, t in enumerate(m.T):
        for v in t: near.setdefault(tuple(np.round(P[v], 3)), []).append(i)
    Q, N, U = [], [], []
    for i, t in enumerate(m.T):
        k = len(Q)
        for v in t:
            s = sum(n[j] for j in near[tuple(np.round(P[v], 3))] if f[j] @ f[i] > lim); L = np.linalg.norm(s); Q.append(P[v]); N.append(s / L if L > 1e-9 else f[i])
        U.append((k, k + 1, k + 2))
    m.P, m.N, m.T = Q, N, U; return m

def leather(p, n, g): # couro gasto: manchas suaves e luz de cima
    if g in ("metal", "gold", "stud"): return .82 + .4 * max(0, n[2])
    return .8 + .3 * max(0, n[2]) + .1 * noise(p, 1.3) + .06 * noise(p, 3.1)

def back(y): # o mesmo perfil do corpo em bichos.baleia
    w = smooth(np.array([y]), [-28, -27.4, -26, -21, -13, -5, 3, 10, 17, 22, 25], [.7, 1.6, 2.7, 4.4, 5.4, 5.6, 4.8, 3.3, 1.9, 1.15, .9])[0]
    return y, w, smooth(np.array([y]), [-28, -25, -18, -6, 4, 14, 24], [.4, 1.3, 2.9, 4.3, 3.9, 2.8, 1.5])[0], smooth(np.array([y]), [-28, -26, -20, -12, -4, 5, 14, 24], [-1, -2.5, -4.9, -6, -5.2, -3, -.9, .15])[0]
def curve(pts, n): return [V(*p) for p in spline(pts, n)]

def sela_baleia():
    H = Hide([back(y) for y in np.arange(-20, 8.01, 1.)], 2); m = Mesh(); Y = -5.4; k = 1.45; top = back(Y)[2]; h = lambda y: Y + y * k; N = 22; A = 46
    ys = lambda r: [h(y) for y in np.linspace(-r, r, 7)]
    H.drape(ys(2.5), -A, A, .04, .16, "dark", m, N); H.drape(ys(2.25), -A + 3, A - 3, .19, .13, "leather", m, N) # manta e aba
    for a in (-A + 5, A - 5): H.strap(h(0), a - 1, a + 1, 4.2 * k, .33, .05, "edge", m, 3)
    H.drape(ys(1.45), -29, 29, .32, .14, "edge", m, N); H.drape(ys(1.32), -27, 27, .44, .09, "leather", m, N)
    prof = [(-2.0, .35, .75), (-1.85, .62, 1.05), (-1.6, .82, 1.12), (-1.3, .92, .9), (-.9, .98, .62), (-.4, 1.02, .47), (.2, 1.08, .43), (.8, 1.16, .52), (1.25, 1.22, .8), (1.6, 1.2, 1.2), (1.88, 1.08, 1.5), (2.08, .8, 1.5), (2.2, .4, 1.25)]
    loft(hull([(h(y), w * k, top + t * k, top - .6 * k) for y, w, t in prof], 18, 2.7), "leather", m); loft(hull([(h(y + .02), w * k * .74, top + (t + .07) * k, top) for y, w, t in prof[4:9]], 16, 2.7), "edge", m)
    rim = [(-x, y, z) for x, y, z in ((.98, 1.5, 1.05), (.86, 1.9, 1.44), (.45, 2.14, 1.6))]; rim = rim + [(0, 2.18, 1.64)] + [(-x, y, z) for x, y, z in rim[::-1]]; tube(curve([(x * k * 1.02, h(y), top + z * k) for x, y, z in rim], 18), .13 * k, "dark", 8, (0, 1, 0), m)
    tube([(0, h(-1.7), top + .9 * k), (0, h(-1.8), top + 1.35 * k), (0, h(-1.86), top + 1.72 * k)], [.26 * k, .17 * k, .2 * k], "dark", 12, m=m); m.merge(pill((0, h(-1.88), top + 1.82 * k), (.86 * k, .86 * k, .34 * k), "edge", 2, (16, 8), (8, 0, 0))) # arção
    for y in (-1.5, 1.5): # correias que dão a volta na barriga, com fivela
        H.strap(h(y), 36, 324, .5 * k, .24, .13, "dark", m, 46); [H.strap(h(y + e), 36, 324, .05 * k, .36, .03, "edge", m, 46) for e in (-.2, .2)]
        for s in (-1, 1):
            c = H.at(h(y), math.radians(66) * s, .44); o = H.at(h(y), math.radians(66) * s, 1.4) - c; o /= np.linalg.norm(o); up = np.cross(o, (0, 1, 0)); up /= np.linalg.norm(up); q = [c + V(0, a_, 0) + up * b_ for a_, b_ in ((-.52, -.5), (.52, -.5), (.52, .5), (-.52, .5))]
            for i in range(4): tube([q[i], q[(i + 1) % 4]], .1, "metal", 8, o, m)
            tube([c, c + V(0, -.5, 0) + o * .08], .07, "metal", 6, o, m)
    for s in (-1, 1): # estribos
        a, b = sorted((s * 24, s * 82)); H.strap(h(.05), a, b, .42 * k, .5, .11, "leather", m, 16); c = H.at(h(.05), math.radians(82) * s, .66)
        ring_ = curve([c + V(0, 0, .15), c + V(0, -.62, -.5), c + V(0, -.8, -1.3), c + V(0, -.7, -1.65)], 9) + curve([c + V(0, .7, -1.65), c + V(0, .8, -1.3), c + V(0, .62, -.5), c + V(0, 0, .15)], 9); tube(ring_, .1, "metal", 8, (1, 0, 0), m); tube([c + V(0, -.72, -1.66), c + V(0, .72, -1.66)], [(.34, .1)] * 2, "metal", 8, (1, 0, 0), m)
        for y in np.linspace(-2.05, 2.05, 8): m.merge(pill(H.at(h(y), math.radians(A - 1.2) * s, .34), (.26,) * 3, "stud", 2, (10, 6))) # tachas
    tube([(-1.9, h(2.85), top + .62 * k), (1.9, h(2.85), top + .62 * k)], .52 * k, "roll", 18, (0, 1, 0), m); [tube([(s * 1.9, h(2.85), top + .62 * k), (s * 1.96, h(2.85), top + .62 * k)], .36 * k, "rollin", 16, (0, 1, 0), m) for s in (-1, 1)]; [tube([(x - .14, h(2.85), top + .62 * k), (x + .14, h(2.85), top + .62 * k)], .56 * k, "dark", 18, (0, 1, 0), m) for x in (-1.15, 1.15)] # cobertor enrolado
    for s in (-1, 1): # rédeas de corda trançada, do arção até a argola no canto da boca
        P = curve([(s * .25, h(-1.75), top + 1.55 * k), (s * 1.9, h(-2.6), top + 1.0 * k), *[H.at(y, math.radians(a) * s, .42) for y, a in ((-10.4, 40), (-11.4, 62), (-12, 84), (-12.3, 100))]], 44)
        for j in (0, 1): tube([p + V(0, math.sin(i * .9 + j * math.pi) * .09, math.cos(i * .9 + j * math.pi) * .09) for i, p in enumerate(P)], .13, "rope", 7, (0, 1, .2), m)
        ring(m, P[-1], (s, 0, 0), [(-.1, .34, "metal"), (0, .5, "metal"), (.1, .34, "metal"), (0, .24, "metal"), (-.1, .34, "metal")], 14)
    return [("Sela", *link("Sela", soften(m), LEATHER, leather, (0, -7.5, -.562), None)[1:])]

if __name__ == "__main__":
    reset(); pieces = sela_baleia(); export("SelaBaleia", pieces, sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 3:
        whale, cam = bichos.baleia(); items = []; cam = [float(v) for v in os.environ.get("CAM", "-30,-34,17").split(",")]; aim = [float(v) for v in os.environ.get("OLHA", "0,-6,1").split(",")]
        for n, m, c, sh, *l in whale + pieces: M = np.eye(4); M[:3, 3] = l[0]; items.append((m, c, sh, M))
        photo(items, sys.argv[3], cam, aim, 42)
        if len(sys.argv) > 4: photo(items, sys.argv[4], (-11, -12, 11), (0, -5.6, 4.6), 42)
