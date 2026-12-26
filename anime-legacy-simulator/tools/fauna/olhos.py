"""Olhos de verdade para qualquer bicho já pintado: esfera com íris em degradê, contorno, pupila, dois brilhos e pálpebras que fecham.
Acha o olho antigo (grupos rim/iris/pupil/glint), tira ele e a argola em volta e monta o novo no lugar. As pálpebras viram peças
próprias (LidL, LidR = de cima; LowL, LowR = de baixo) com o giro que fecha cada uma; quem pisca no jogo é o módulo Blink."""
from sculpt import *
from pintura import KEY, rgb

OLD, RINGS = {"rim", "iris", "pupil", "glint"}, {"lid", "ring", "glow", "shut", "mark"}
def comps(m):
    up = list(range(len(m.P)))
    def top(i):
        while up[i] != i: up[i] = up[up[i]]; i = up[i]
        return i
    where = {} # pontos iguais contam como um só
    for i, p in enumerate(m.P): k = tuple(np.round(p, 5)); up[top(i)] = top(where.setdefault(k, i))
    for a, b, c in m.T: up[top(b)] = top(a); up[top(c)] = top(a)
    out = {}
    for i, t in enumerate(m.T): out.setdefault(top(t[0]), []).append(i)
    return list(out.values())

def olhos(pieces, iris, size=1., push=0., pupil=(.52, .62), wide=46, white=(236, 242, 250), up=34, low=42, tilt=0, seg=26, skin=None, ring=None, lids=True, tint=None, gaze=0):
    """iris = (cor de dentro, cor de fora). up/low = até onde a pálpebra aberta desce/sobe, em graus. tilt = inclinação para o focinho (olhar bravo). gaze = quantos graus a pupila vira para a frente (olho de lado sem isso fica vesgo)."""
    out, extra = [], []; iris = [np.array(c, float) for c in iris]; white = np.array(white, float); ring = np.array(ring if ring is not None else iris[1] * .28, float); W = math.radians(wide)
    for name, m, c, sh, j, parent in pieces:
        if "iris" not in m.G: out.append((name, m, c, sh, j, parent)); continue
        P = np.array(m.P); groups = comps(m); eyes = []; drop = set()
        for g in groups:
            if any(m.G[t] == "iris" for t in g):
                v = np.array(sorted({i for t in g for i in m.T[t]})); a = np.array(sorted({i for t in g if m.G[t] in ("iris", "pupil") for i in m.T[t]})); lo, hi = P[v].min(0), P[v].max(0); mid = (lo + hi) / 2; o = P[a].mean(0) - mid
                eyes.append((mid, float(np.median(np.linalg.norm(P[v] - mid, axis=1))), o / np.linalg.norm(o)))
        for g in groups:
            kinds = {m.G[t] for t in g}; q = P[[i for t in g for i in m.T[t]]]; near = min(np.linalg.norm(q - e[0], axis=1).max() / e[1] for e in eyes)
            if kinds & OLD or (kinds <= RINGS and near < 3): drop |= set(g)
        keep = [i for i in range(len(m.T)) if i not in drop]; m.T, m.G = [m.T[i] for i in keep], [m.G[i] for i in keep]; used = sorted({i for t in m.T for i in t}); new = {v: i for i, v in enumerate(used)}
        m.P, m.N, m.T = [m.P[i] for i in used], [m.N[i] for i in used], [tuple(new[i] for i in t) for t in m.T]
        tone = {}
        for t, g in zip(m.T, m.G):
            for i in t: tone.setdefault(i, g)
        frames = []
        for mid, r0, o in eyes:
            r = r0 * size; center = mid + o * (r0 - r + push * r); s = 1 if mid[0] > 0 else -1; u = V(0, 0, 1) - o * o[2]; u /= np.linalg.norm(u); a = np.cross(o, u); k = math.radians(tilt); ta = a * math.cos(k) - s * u * math.sin(k); tu = u * math.cos(k) + s * a * math.sin(k); frames.append((center, r, o, u, a))
            hole = o; g = -s * math.radians(gaze); o = V(o[0] * math.cos(g) - o[1] * math.sin(g), o[0] * math.sin(g) + o[1] * math.cos(g), o[2]); u = V(0, 0, 1) - o * o[2]; u /= np.linalg.norm(u); a = np.cross(o, u); frames[-1] = (center, r, o, u, a)
            at = len(m.P); rows = [("oPupila", lambda q: 0.), ("oPupila", None), ("oIris", None)] # pupila oval: a borda segue a elipse
            edge = lambda q: W / math.hypot(math.cos(q) / pupil[0], math.sin(q) / pupil[1])
            spec = [("oPupila", lambda q: edge(q) * .02), ("oPupila", edge)], [("oIris", edge)] + [("oIris", lambda q, t=t: edge(q) + (W - edge(q)) * t) for t in (.35, .7, 1.)], [("oLimbo", lambda q: W), ("oLimbo", lambda q: W * 1.13)], [("oBranco", lambda q: W * 1.13), ("oBranco", lambda q: max(W * 1.4, 1.05)), ("oBranco", lambda q: 1.5), ("oBranco", lambda q: 2.0)]
            Q = np.linspace(0, 2 * math.pi, seg, endpoint=False)
            def net(rows, k=1., cen=(0, 0), closed=True):
                at = len(m.P)
                for g, f in rows:
                    for q in Q:
                        ang = f(q); x, y = cen[0] + ang * math.cos(q), cen[1] + ang * math.sin(q); ang = math.hypot(x, y); d = (a * x + u * y) / ang if ang > 1e-9 else a; n = o * math.cos(ang) + d * math.sin(ang); m.P.append(center + n * r * k); m.N.append(n)
                for i in range(len(rows) - 1):
                    for b in range(seg):
                        w = [at + i * seg + b, at + i * seg + (b + 1) % seg, at + (i + 1) * seg + (b + 1) % seg, at + (i + 1) * seg + b]
                        for t in ((w[0], w[1], w[2]), (w[0], w[2], w[3])):
                            n = np.cross(m.P[t[1]] - m.P[t[0]], m.P[t[2]] - m.P[t[0]])
                            if np.linalg.norm(n) > 1e-12: m.T.append(t if n @ m.N[t[0]] > 0 else (t[0], t[2], t[1])); m.G.append(rows[i][0])
            for part in spec: net(part)
            net([("oBrilho", lambda q: 1e-3), ("oBrilho", lambda q: W * .27)], 1.012, (W * .36 * s, W * .44)); net([("oBrilho", lambda q: 1e-3), ("oBrilho", lambda q: W * .12)], 1.012, (-W * .4 * s, -W * .42))
            o = hole
            if not lids: continue
            side = "L" if s > 0 else "R"; far = np.linalg.norm(np.array(m.P)[:len(used)] - center, axis=1); skins = []
            for w in (1, -1): # cor da pele logo acima e logo abaixo do olho
                near = [i for i in np.where((far < r * 2.6) & (far > r * .9))[0] if ((m.P[i] - center) @ tu) * w > r * .3 and i in tone]; near = near or ([int(np.argmin(far))] if len(far) else [])
                if not near: break
                g = [tone[i] for i in near]; pick = max(set(g), key=g.count) if skin is None else skin
                near = [i for i in near if tone[i] == pick] or near; skins.append(np.mean([np.array(c[tone[i]], float) * sh(m.P[i], m.N[i], tone[i]) for i in near], 0))
            if tint is not None: skins = [np.array(tint, float)] * 2 # o olho é uma peça à parte, sem pele em volta
            for kind, way, edge_, col, shut in (("Lid", 1, up, skins[0], up + 12), ("Low", -1, low, skins[1], low - 10)):
                L = Mesh(); rowsL = [(0, .985), (0, 1.05), (3, 1.095), (9, 1.11), (24, 1.09), (50, 1.07), (85, 1.05), (125, 1.04)]; nb = max(9, seg // 2); B = np.linspace(0, math.pi, nb)
                for e, k in rowsL:
                    ps = math.radians(edge_ + e) * way
                    for b in B:
                        flat = 1 + (k - 1) * (.35 + .65 * math.sin(b)); n = ta * math.cos(b) + (o * math.cos(ps) + tu * math.sin(ps)) * math.sin(b); L.P.append(n * r * flat); L.N.append(n if e > 1 else (lambda z: z / np.linalg.norm(z))(n * .5 - (tu * math.cos(ps) - o * math.sin(ps)) * way))
                for i in range(len(rowsL) - 1):
                    for b in range(nb - 1):
                        w = [i * nb + b, i * nb + b + 1, (i + 1) * nb + b + 1, (i + 1) * nb + b]
                        for t in ((w[0], w[1], w[2]), (w[0], w[2], w[3])):
                            n = np.cross(L.P[t[1]] - L.P[t[0]], L.P[t[2]] - L.P[t[0]])
                            if np.linalg.norm(n) > 1e-12: L.T.append(t if n @ (L.N[t[0]] + L.N[t[1]] + L.N[t[2]]) > 0 else (t[0], t[2], t[1])); L.G.append("cilio" if i == 0 else "pele")
                def paintL(p, n, g, col=col, r=r, o=o, tu=tu, way=way, edge_=edge_):
                    if g == "cilio": return col * (.2 if way > 0 else .42) / 255
                    ps = math.degrees(math.atan2((p @ tu) * way, p @ o)) - edge_; k = min(1, max(0, ps / 30)); return col * (.66 + .34 * k) * (.94 + .1 * max(0, n[2])) / 255
                turn = np.cross(o, tu) * -way * math.radians(shut); extra.append((kind + side, L, {"cilio": (255,) * 3, "pele": (255,) * 3}, paintL, center + j, name, turn))
        def shade(p, n, g, sh=sh, frames=frames):
            if g[0] != "o" or g not in ("oPupila", "oIris", "oLimbo", "oBranco", "oBrilho"): return sh(p, n, g)
            center, r, o, u, a = min(frames, key=lambda f: np.linalg.norm(p - f[0])); q = (p - center) / np.linalg.norm(p - center); y, x = q @ u, q @ a; ang = math.acos(max(-1, min(1, q @ o))); top = min(1, max(0, y / math.sin(W) * .5 + .5))
            if g == "oBrilho": return np.ones(3)
            if g == "oPupila": return rgb(10, 10, 20) / 255 + iris[1] / 255 * .10 * (1 - top)
            if g == "oLimbo": return ring * (1 - .35 * top) / 255
            if g == "oBranco": return white * (1 - .42 * top ** 1.5) * (1 - .3 * min(1, max(0, ang - W) / 1.2)) / 255
            az = math.atan2(y, x); e = W / math.hypot(math.cos(az) / pupil[0], math.sin(az) / pupil[1]); t = min(1, max(0, (ang - e) / max(1e-6, W - e))); streak = 1 + .13 * math.cos(az * seg / 2) * (1 - abs(2 * t - 1)); col = iris[0] * (1 - t) + iris[1] * t
            col = col * streak * (1 - .55 * top ** 1.4); return (col + (255 - col) * .38 * max(0, 1 - top * 2.1) * (1 - abs(2 * t - 1))) / 255 # sombra da pálpebra em cima, luz presa embaixo
        out.append((name, m, {**c, **{g: (255,) * 3 for g in ("oPupila", "oIris", "oLimbo", "oBranco", "oBrilho")}}, shade, j, parent))
    return out + extra

DARK = (26, 30, 48)
LOOK = { # o jeito de olhar de cada um
    "Tubarao": dict(skin="base", iris=((255, 226, 90), (236, 120, 20)), white=(22, 34, 54), size=1.7, push=.08, pupil=(.26, .78), up=17, low=34, tilt=20, wide=52),
    "TubaraoBranco": dict(skin="base", iris=((130, 220, 255), (24, 92, 168)), white=(18, 24, 42), size=1.65, push=.08, pupil=(.5, .62), up=14, low=34, tilt=24, wide=52),
    "TubaraoMartelo": dict(skin="base", iris=((255, 236, 130), (222, 140, 24)), white=(36, 24, 62), size=1.12, push=.05, pupil=(.72, .3), up=18, low=34, tilt=14, wide=52),
    "Orca": dict(skin="base", iris=((120, 220, 250), (22, 86, 150)), white=(24, 30, 52), size=1.12, push=.05, up=26, low=38, tilt=10, wide=54),
    "Baleia": dict(iris=((126, 214, 236), (28, 78, 138)), white=(206, 220, 234), size=1.2, push=.02, up=24, low=36, tilt=8, wide=50, pupil=(.6, .5)),
    "Golfinho": dict(skin="side", iris=((96, 170, 226), (22, 52, 108)), white=(226, 238, 250), size=1.12, push=-.08, up=40, low=44, wide=54, pupil=(.62, .68)),
    "ArraiaManta": dict(skin="base", iris=((140, 250, 236), (20, 110, 150)), white=(28, 38, 74), size=1.1, up=28, low=40, tilt=8, wide=52),
    "PeixeEspada": dict(skin="base", iris=((255, 232, 120), (226, 130, 30)), white=(226, 236, 246), size=1.12, push=.02, up=24, low=42, tilt=14, wide=50, seg=20),
    "Tartaruga": dict(skin="base", iris=((236, 186, 88), (112, 66, 24)), white=(240, 236, 214), size=1.06, push=-.04, up=32, low=40, wide=54, pupil=(.64, .7), tilt=-6),
    "Polvo": dict(skin="base", iris=((255, 226, 104), (226, 128, 26)), white=(250, 236, 216), size=1.05, up=26, low=38, wide=56, pupil=(.78, .26)),
    "CavaloMarinho": dict(skin="base", iris=((255, 218, 110), (206, 112, 40)), white=(238, 240, 250), size=1.1, up=36, low=44, wide=52, seg=18, pupil=(.6, .68)),
    "Palhaco": dict(skin="base", iris=((255, 186, 84), (170, 62, 16)), white=(255, 246, 232), size=1.1, up=42, low=48, wide=54, seg=16, pupil=(.62, .68)),
    "Cirurgiao": dict(skin="base", iris=((120, 196, 255), (28, 58, 150)), white=(236, 244, 255), size=1.12, up=40, low=48, wide=54, seg=16, pupil=(.6, .66)),
    # bichos de terra
    "Raposa": dict(iris=((255, 250, 244), (240, 228, 220)), white=(255, 250, 244), size=1.35, push=-.12, up=18, low=26, tilt=38, gaze=24, wide=34, seg=26, pupil=(.42, .62), tint=(58, 36, 44), ring=(226, 210, 204)),
    "Urso": dict(iris=((190, 120, 54), (74, 38, 18)), white=(60, 44, 38), size=1.12, up=32, low=42, wide=58, seg=18, pupil=(.56, .6)),
    "Lobo": dict(iris=((255, 224, 120), (200, 130, 36)), white=(240, 236, 226), size=1.1, up=22, low=36, tilt=16, wide=54, seg=18, pupil=(.42, .46)),
    "Tigre": dict(iris=((246, 236, 130), (150, 150, 40)), white=(244, 240, 226), size=1.1, up=17, low=34, tilt=18, wide=56, seg=18, pupil=(.42, .46)),
    "Raposinha": dict(iris=((250, 190, 90), (150, 78, 22)), white=(250, 244, 232), size=1.12, up=32, low=42, tilt=6, wide=56, seg=18, pupil=(.44, .66)),
    "Esquilo": dict(iris=((120, 76, 44), (40, 24, 18)), white=(46, 32, 28), size=1.06, up=46, low=52, wide=62, seg=16, pupil=(.72, .74)),
    "Coruja": dict(iris=((255, 214, 70), (228, 128, 20)), white=(60, 40, 30), size=1.04, up=38, low=48, tilt=8, wide=66, seg=20, pupil=(.5, .5)),
    "Dragao": dict(iris=((255, 236, 110), (232, 96, 24)), white=(52, 26, 26), size=1.12, up=20, low=34, tilt=20, wide=58, seg=22, pupil=(.2, .84)),
}
def aplica(name, pieces):
    if name not in LOOK: return pieces
    return olhos([q for q in pieces if len(q) > 4], **LOOK[name]) + [q for q in pieces if len(q) == 4] # os de 4 são gomos soltos (braço do polvo)
def fechado(pieces, k): # para fotos: k = 1 fecha as pálpebras
    out = []
    for n, m, c, sh, j, up, *t in pieces:
        M = np.eye(4); M[:3, 3] = j
        if t and k: ang = np.linalg.norm(t[0]); M[:3, :3] = np.array(__import__("mathutils").Matrix.Rotation(ang * k, 3, Vector(t[0] / ang)))
        out.append((n, m, c, sh, M))
    return out
