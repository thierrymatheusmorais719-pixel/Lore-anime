"""Escultura por contas: cada bicho é uma soma suave de formas (distância assinada), vira malha, é simplificado no
Blender sem perder o brilho das curvas e recebe tinta com borda exata.

Coordenadas: frente = -Y, cima = +Z, em studs. No Roblox: X = -x, Y = z, Z = y (frente = -Z).
"""
import base64, math, os, re, struct, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "cars"))
import numpy as np
import bpy
from mathutils import Euler, Vector
from skimage.measure import marching_cubes
from scipy.interpolate import PchipInterpolator
from common import reset, only, apply, tris
from shapes import Mesh, pill, surface

V = lambda *a: np.array(a, float)
def rot(x=0, y=0, z=0):
    return np.array(Euler([math.radians(a) for a in (x, y, z)]).to_matrix())

# ---------------------------------------------------------------- formas (recebem p = pontos (N, 3))
def ellipsoid(p, c, r, turn=None):
    q = p - np.array(c, float)
    if turn is not None: q = q @ rot(*turn)
    r = np.array(r, float); k0 = np.linalg.norm(q / r, axis=1); k1 = np.linalg.norm(q / (r * r), axis=1)
    return np.where(k1 > 1e-9, k0 * (k0 - 1) / np.maximum(k1, 1e-9), -r.min())

def cone(p, a, b, ra, rb):
    """Cone de pontas redondas de a até b."""
    a, b = np.array(a, float), np.array(b, float); ba = b - a; l2 = ba @ ba; rr = ra - rb; a2 = l2 - rr * rr; il2 = 1 / l2
    pa = p - a; y = pa @ ba; z = y - l2; x = pa * l2 - y[:, None] * ba; x2 = (x * x).sum(1); y2 = y * y * l2; z2 = z * z * l2
    k = np.sign(rr) * rr * rr * x2
    return np.where(np.sign(z) * a2 * z2 > k, np.sqrt(x2 + z2) * il2 - rb, np.where(np.sign(y) * a2 * y2 < k, np.sqrt(x2 + y2) * il2 - ra, (np.sqrt(np.maximum(x2 * a2 * il2, 0)) + y * rr) * il2 - ra))

def smin(a, b, k):
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b + (a - b) * h - k * h * (1 - h)
def smax(a, b, k): return -smin(-a, -b, k)

def poly2(u, v, pts):
    """Distância assinada a um polígono no plano."""
    n = len(pts); d = np.full(len(u), 1e9); s = np.ones(len(u))
    for i in range(n):
        ax, ay = pts[i]; bx, by = pts[i - 1]; ex, ey = bx - ax, by - ay; wx, wy = u - ax, v - ay
        t = np.clip((wx * ex + wy * ey) / (ex * ex + ey * ey), 0, 1); dx, dy = wx - ex * t, wy - ey * t; d = np.minimum(d, dx * dx + dy * dy)
        c1, c2, c3 = v >= ay, v < by, ex * wy > ey * wx
        s = np.where((c1 & c2 & c3) | (~c1 & ~c2 & ~c3), -s, s)
    return s * np.sqrt(d)

def smooth_poly(pts, steps=2):
    p = [np.array(q, float) for q in pts]
    for _ in range(steps):
        p = [q for i in range(len(p)) for q in (p[i] * .78 + p[(i + 1) % len(p)] * .22, p[i] * .22 + p[(i + 1) % len(p)] * .78)]
    return [tuple(q) for q in p]

def fin(p, pts, origin, u, v, thick, soft, bend=0., rays=None, rim=.05):
    """Nadadeira: contorno no plano (u, v) saindo de origin; engrossa da borda para dentro. bend curva para fora do plano."""
    u, v = np.array(u, float), np.array(v, float); u /= np.linalg.norm(u); v -= u * (u @ v); v /= np.linalg.norm(v); w = np.cross(u, v)
    q = p - np.array(origin, float); a, b, c = q @ u, q @ v, q @ w
    if rays: n, amp, a0, b0 = rays; thick = thick * (1 - amp * (.5 + .5 * np.cos(n * np.arctan2(b - b0, a - a0)))) # raios da nadadeira
    if bend: c = c - bend * a * a
    box = np.array(pts, float); lo, hi = box.min(0), box.max(0); far = np.hypot(np.maximum(np.maximum(lo[0] - a, a - hi[0]), 0), np.maximum(np.maximum(lo[1] - b, b - hi[1]), 0))
    d = far.copy(); near = far < 1.5
    if near.any(): d[near] = poly2(a[near], b[near], pts) # longe da nadadeira basta a distância até a caixa dela
    return smax(d, np.abs(c) - thick * np.sqrt(np.clip(-d / soft, rim, 1)), np.min(thick) * .5)

def smooth(x, xs, ys): return PchipInterpolator(xs, ys)(np.clip(x, xs[0], xs[-1])) # perfil curvo, sem quinas

# ---------------------------------------------------------------- escultura -> malha
def settle(f, P, step, turns=3):
    """Encosta cada ponto na superfície exata da forma: tira os serrilhados da grade."""
    e = step * .3
    for _ in range(turns):
        G = np.column_stack([f(P + e * np.eye(3)[i]) - f(P - e * np.eye(3)[i]) for i in range(3)]) / (2 * e); d = f(P)
        P = P - G * np.clip(d / np.maximum((G * G).sum(1), .2), -step * .4, step * .4)[:, None]
    return P

def volume(f, ax, step, jump=4):
    """Valores da forma na grade: primeiro uma grade grossa, depois só os pontos perto da pele (bem mais rápido)."""
    shape = [len(a) for a in ax]; big = [np.append(a[::jump], a[::jump][-1] + jump * step) for a in ax]
    G = np.stack(np.meshgrid(*big, indexing="ij"), -1).reshape(-1, 3); far = np.concatenate([f(q) for q in np.array_split(G, max(1, len(G) // 60000))]).reshape([len(a) for a in big]).astype(np.float32)
    vol = np.empty(shape, np.float32); reach = jump * step * 2.2
    cell = np.minimum.reduce([np.abs(far[i:far.shape[0] - 1 + i, j:far.shape[1] - 1 + j, k:far.shape[2] - 1 + k]) for i in (0, 1) for j in (0, 1) for k in (0, 1)]) < reach
    near = cell.repeat(jump, 0).repeat(jump, 1).repeat(jump, 2)[:shape[0], :shape[1], :shape[2]]; vol[:] = far[:-1, :-1, :-1].repeat(jump, 0).repeat(jump, 1).repeat(jump, 2)[:shape[0], :shape[1], :shape[2]]
    I = np.argwhere(near); Q = np.column_stack([ax[k][I[:, k]] for k in range(3)]); vol[near] = np.concatenate([f(q) for q in np.array_split(Q, max(1, len(Q) // 60000))])
    return vol

def sculpt(f, lo, hi, step, target, name="x"):
    """Transforma a forma f em malha com `target` triângulos e a normal exata da forma."""
    lo, hi = np.array(lo, float), np.array(hi, float); n = np.ceil((hi - lo) / step).astype(int) + 1
    ax = [lo[i] + np.arange(n[i]) * step for i in range(3)]
    vol = volume(f, ax, step)
    P, F, _, _ = marching_cubes(vol, 0., spacing=(step,) * 3); P = settle(f, P + lo, step)
    me = bpy.data.meshes.new(name); me.from_pydata(P.tolist(), [], F.tolist()); me.update()
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)
    if len(F) > target: apply(o, "DECIMATE", ratio=target / len(F), use_collapse_triangulate=True)
    me = o.data; me.calc_loop_triangles()
    P = settle(f, np.array([v.co[:] for v in me.vertices]), step, 2); T = np.array([t.vertices[:] for t in me.loop_triangles])
    e = step * .8; N = np.column_stack([f(P + e * np.eye(3)[i]) - f(P - e * np.eye(3)[i]) for i in range(3)])
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
    fn = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); flip = (fn * N[T].mean(1)).sum(1) < 0
    T[flip] = T[flip][:, [0, 2, 1]]
    bpy.data.objects.remove(o)
    m = Mesh(); m.add(P, N, [tuple(int(i) for i in t) for t in T], "base")
    return m

def refine(m, f, size, of=None, thin=False): # thin: divide também a aresta que passa por cima de um risco fino sem perceber
    """Divide só os triângulos que o risco f = 0 atravessa, até ficarem menores que size: a linha pintada sai curva."""
    for _ in range(5 if thin else 4):
        P = np.array(m.P); T = np.array(m.T); val = f(P) < 0; ok = np.array([not of or g in of for g in m.G]); mid = {}
        for i in range(3):
            a, b = T[:, i], T[:, (i + 1) % 3]
            hit = (val[a] != val[b]) & (np.linalg.norm(P[a] - P[b], axis=1) > size)
            if thin: hit |= (val[a] == val[b]) & (sum((f(P[a] + (P[b] - P[a]) * t) < 0) != val[a] for t in (.25, .5, .75)) > 0) & (np.linalg.norm(P[a] - P[b], axis=1) > (.05 if thin is True else thin))
            for x, y in zip(*(q[ok & hit] for q in (a, b))): mid.setdefault((min(x, y), max(x, y)), 0)
        if not mid: return
        for a, b in mid:
            n = m.N[a] + m.N[b]; mid[a, b] = len(m.P); m.P.append((m.P[a] + m.P[b]) / 2); m.N.append(n / (np.linalg.norm(n) or 1))
        T2, G2 = [], []
        for t, g in zip(m.T, m.G):
            k = [mid.get((min(t[i], t[(i + 1) % 3]), max(t[i], t[(i + 1) % 3]))) for i in range(3)]; n = sum(q is not None for q in k)
            if n == 0: new = [t]
            elif n == 3: new = [(t[0], k[0], k[2]), (k[0], t[1], k[1]), (k[2], k[1], t[2]), tuple(k)]
            else:
                i = next(i for i in range(3) if k[i] is not None and (n == 1 or k[(i + 1) % 3] is not None)); a, b, c = t[i], t[(i + 1) % 3], t[(i + 2) % 3]; x, y = k[i], k[(i + 1) % 3]
                new = [(a, x, c), (x, b, c)] if n == 1 else [(x, b, y), (a, x, y), (a, y, c)]
            T2 += new; G2 += [g] * len(new)
        m.T, m.G = T2, G2

def spline(pts, n):
    q = np.array(pts, float); at = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]); return PchipInterpolator(at, q)(np.linspace(0, at[-1], n))

def membrane(base, tip, rays, bands, thick=.05, bow=0., scallop=.05):
    """Nadadeira de peixe: pele fina esticada entre raios, da linha base até a linha tip. bands = [(até onde, grupo)]."""
    cols = 2 * rays + 1; B, E = spline(base, cols), spline(tip, cols); rows = sorted({0, .4, 1, *[b for b, _ in bands]}); W = np.cross(np.gradient(B * .5 + E * .5, axis=0), E - B); W /= np.linalg.norm(W, axis=1, keepdims=True)
    m = Mesh(); ray = np.arange(cols) % 2 == 0; long = np.where(ray, 1, 1 - scallop)[:, None]; arch = np.sin(np.linspace(0, math.pi, cols))[:, None]; sides = []
    for s in (1, -1):
        G = np.array([B + (E - B) * v * long + W * (bow * arch * v * v + s * (thick * (1 - .85 * v) * np.where(ray, 1, .4))[:, None]) for v in rows]); N = np.cross(np.gradient(G, axis=0), np.gradient(G, axis=1)); N /= np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-9)
        N *= np.sign((N * W[None] * s).sum(2, keepdims=True)); sides.append(G); at = len(m.P); m.P += list(G.reshape(-1, 3)); m.N += list(N.reshape(-1, 3))
        for i in range(len(rows) - 1):
            g = next(name for top, name in bands if (rows[i] + rows[i + 1]) / 2 < top)
            for j in range(cols - 1):
                a, b, c, d = at + i * cols + j, at + i * cols + j + 1, at + (i + 1) * cols + j + 1, at + (i + 1) * cols + j
                for t in ((a, b, c), (a, c, d)): m.T.append(t if np.cross(m.P[t[1]] - m.P[t[0]], m.P[t[2]] - m.P[t[0]]) @ m.N[t[0]] > 0 else (t[0], t[2], t[1])); m.G.append(g)
    def rim(A, C, out): # fecha a borda
        n = len(A); q = np.vstack([A, C]); m.add(q, np.vstack([out, out]), [t if np.cross(q[t[1]] - q[t[0]], q[t[2]] - q[t[0]]) @ out[t[0] % n] > 0 else (t[0], t[2], t[1]) for j in range(n - 1) for t in ((j, j + 1, n + j + 1), (j, n + j + 1, n + j))], bands[-1][1])
    unit = lambda q: q / np.maximum(np.linalg.norm(q, axis=1, keepdims=True), 1e-9)
    rim(sides[0][-1], sides[1][-1], unit(E - B)); rim(sides[0][:, 0], sides[1][:, 0], np.repeat(unit((E[:1] - E[1:2])), len(rows), 0)); rim(sides[0][:, -1], sides[1][:, -1], np.repeat(unit(E[-1:] - E[-2:-1]), len(rows), 0))
    return m

def slices(m, cuts, lap, axis=1, whole=0.):
    """Fatia a malha em vértebras ao longo de um eixo. Cada fatia entra um pouco por baixo da vizinha (lap), então dobrar não
    abre fresta. Pedaços soltos menores que `whole` (olhos, dentes, verrugas) ficam inteiros numa fatia só."""
    P = np.array(m.P); T = np.array(m.T); up = list(range(len(P)))
    def top(i):
        while up[i] != i: up[i] = up[up[i]]; i = up[i]
        return i
    for a, b, c in m.T:
        x = top(a)
        for q in (b, c): up[top(q)] = x
    root = np.array([top(t[0]) for t in m.T]); q = P[:, axis][T]; lo, hi = q.min(1), q.max(1); edges = [-1e9, *cuts, 1e9]; alone = np.full(len(T), -1)
    for g in np.unique(root):
        k = root == g; a, b = lo[k].min(), hi[k].max()
        if b - a < whole: alone[k] = np.searchsorted(cuts, (a + b) / 2)
    out = []
    for i in range(len(edges) - 1):
        a, b = edges[i] - lap, edges[i + 1] + lap; keep = np.where((alone == i) | ((alone < 0) & (hi > a) & (lo < b)))[0]; used = np.unique(T[keep]); where = {v: j for j, v in enumerate(used)}; free = {where[v] for t in keep if alone[t] == i for v in T[t]}
        s = Mesh(); s.P = [P[v].copy() for v in used]; s.N = [m.N[v] for v in used]; s.T = [tuple(where[v] for v in T[t]) for t in keep]; s.G = [m.G[t] for t in keep]
        skip = {tuple(s.P[v]) for v in free}
        for edge, way in ((a, 1), (b, -1)):
            if abs(edge) < 1e8: s.cut(lambda p, n: 1 if tuple(p) in skip else (p[axis] - edge) * way, None)
        for j, p in enumerate(s.P):
            if tuple(p) not in skip: s.P[j] = p - s.N[j] * .1 * max(0, edges[i] - p[axis], p[axis] - edges[i + 1])
        out.append(s)
    return out

def ring(m, c, n, profile, sides, up=None):
    """Gira o perfil [(altura, raio, grupo da faixa seguinte)] em volta de n: ventosas, cracas, pálpebras."""
    n = np.array(n, float); n /= np.linalg.norm(n); u = np.cross(n, V(0, 0, 1) if abs(n[2]) < .9 else V(1, 0, 0)); u /= np.linalg.norm(u); v = np.cross(n, u); at = len(m.P)
    for i, (h, r, _) in enumerate(profile):
        (h0, r0), (h1, r1) = profile[max(0, i - 1)][:2], profile[min(len(profile) - 1, i + 1)][:2]; dh, dr = h1 - h0, r1 - r0; k = math.hypot(dh, dr) or 1
        for q in np.linspace(0, 2 * math.pi, sides, endpoint=False):
            e = u * math.cos(q) + v * math.sin(q); m.P.append(np.array(c, float) + n * h + e * r); m.N.append((e * dh - n * dr) / k)
    for i in range(len(profile) - 1):
        for k in range(sides):
            a, b = at + i * sides + k, at + i * sides + (k + 1) % sides
            for t in ((a, b, b + sides), (a, b + sides, a + sides)):
                f = np.cross(m.P[t[1]] - m.P[t[0]], m.P[t[2]] - m.P[t[0]])
                if np.linalg.norm(f) < 1e-9: continue
                m.T.append(t if f @ sum(m.N[j] for j in t) > 0 else (t[0], t[2], t[1])); m.G.append(profile[i][2])

def eyeball(m, at, out, r, iris, pupil=.5, slit=1., seg=(18, 12)):
    """Olho com aro escuro, íris, pupila e um ponto de luz. slit < 1 achata a pupila."""
    e = pill((0, 0, 0), (r * 2,) * 3, "rim", 2, seg)
    e.cut(lambda p, n: math.hypot(p[0], p[2]) - r * iris if p[1] < 0 else 1, "iris"); e.cut(lambda p, n: math.hypot(p[0], p[2] / slit) - r * iris * pupil if p[1] < 0 else 1, "pupil")
    y = -np.array(out, float); y /= np.linalg.norm(y); x = np.cross(y, V(0, 0, 1)); x /= np.linalg.norm(x); R = np.column_stack([x, y, np.cross(x, y)])
    e.merge(pill((-r * .3, -r * .86, r * .34), (r * .34, r * .2, r * .34), "glint", 2, (8, 5)))
    e.P = [R @ q + np.array(at, float) for q in e.P]; e.N = [R @ q for q in e.N]; m.merge(e)

def noise(p, s):
    p = np.asarray(p, float); return float(math.sin(p[0] * s + 1.3 * math.sin(p[1] * s * .7)) * math.sin(p[1] * s * 1.1 + 2) * math.sin(p[2] * s * .9 + 1.7 * math.sin(p[0] * s * .5)))

def cells(points, seeds):
    """Escamas: distância até a divisa entre as duas sementes mais próximas."""
    d = np.sort(np.linalg.norm(points[:, None] - seeds[None], axis=2), axis=1); return (d[:, 1] - d[:, 0]) / 2

# ---------------------------------------------------------------- gravação
def pack(m, paint, shade):
    seen, verts, idx = {}, [], []
    for t, g in zip(m.T, m.G):
        tri = []
        for i in t:
            p, n = m.P[i], m.N[i]
            key = (i, g)
            if key not in seen:
                c = np.array(paint[g], float) * (shade(p, n, g) if shade else 1)
                seen[key] = len(verts); verts.append(((-p[0], p[2], p[1]), (-n[0], n[2], n[1]), np.clip(c, 0, 255)))
            tri.append(seen[key])
        if len(set(tri)) == 3: idx.append(tri)
    return verts, idx

def export(species, pieces, folder, note):
    """pieces: [(nome, malha, tintas, sombra)]. Cada peça nasce com a junta na origem. Vértice = posição 16 bits, normal 8, cor 8."""
    lines, total = [], 0; os.makedirs(folder, exist_ok=True)
    for name, m, paint, shade, *link in pieces:
        verts, idx = pack(m, paint, shade); assert len(verts) < 60000 and len(idx) < 20000, (name, len(verts), len(idx)) # limite do EditableMesh
        P = np.array([v[0] for v in verts]); lo, hi = P.min(0), P.max(0); raw = bytearray(struct.pack("<HH", len(verts), len(idx)))
        flat = getattr(m, "flat", None) # troca a normal gravada (luz de desenho) sem mexer na pintura
        for p, n, c in verts:
            if flat: n = flat(n)
            raw += struct.pack("<HHHbbbBBB", *[int(round((p[i] - lo[i]) / max(1e-6, hi[i] - lo[i]) * 65535)) for i in range(3)], *[int(max(-127, min(127, round(x * 127)))) for x in n], *[int(round(x)) for x in c])
        for t in idx: raw += struct.pack("<HHH", *t)
        total += len(idx); vec = lambda v: "Vector3.new(%.3f, %.3f, %.3f)" % tuple(v)
        mean = np.mean([v[2] for v in verts], 0)
        joint = "" if not link else 'Joint = %s, %s' % (vec((-link[0][0], link[0][2], link[0][1])), 'Parent = "%s", ' % link[1] if link[1] else "") + ('Turn = Vector3.new(%.4f, %.4f, %.4f), ' % (-link[2][0], link[2][2], link[2][1]) if len(link) > 2 else "")
        lines.append('\t{ Name = "%s", ' % name + joint + 'Min = %s, Max = %s, Color = Color3.fromRGB(%d, %d, %d), Data = "%s" },' % (vec(lo), vec(hi), *mean, base64.b64encode(bytes(raw)).decode()))
        print("  %-10s %5d triângulos %5d vértices" % (name, len(idx), len(verts)))
    for old in os.listdir(folder):
        if re.fullmatch(species + r"\d+\.luau", old): os.remove(os.path.join(folder, old))
    pages = [[]]
    for line in lines:
        if pages[-1] and sum(map(len, pages[-1])) + len(line) > 180000: pages.append([])
        pages[-1].append(line)
    for i, page in enumerate(pages, 1):
        with open(os.path.join(folder, "%s%d.luau" % (species, i)), "w", encoding="utf-8") as fh:
            fh.write("--!strict\n-- %s%d (ModuleScript) — ReplicatedStorage > Modules > SeaMeshes\n-- Malha 3D pintada, gerada por tools/fauna. Não edite à mão: quem lê é o módulo SeaMesh.\n-- %s\n\nreturn {\n%s\n}\n" % (species, i, note, "\n".join(page)))
    print("%s: %d triângulos, %d KB em %d módulos" % (species, total, sum(map(len, lines)) // 1024, len(pages)))

# ---------------------------------------------------------------- foto
def photo(items, path, cam, look, lens=45, size=(900, 600), glow=()):
    """items: [(malha, tintas, sombra, matriz 4x4 ou None)]"""
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    sc = bpy.context.scene
    for k, (m, paint, shade, mat) in enumerate(items):
        me = bpy.data.meshes.new("f%d" % k); me.from_pydata([tuple(p) for p in m.P], [], m.T); me.polygons.foreach_set("use_smooth", [True] * len(m.T))
        col = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER"); data = []
        for t, g in zip(m.T, m.G):
            for i in t:
                c = np.clip(np.array(paint[g], float) * (shade(m.P[i], m.N[i], g) if shade else 1) / 255, 0, 1) ** 2.2; data += [*c, 1]
        col.data.foreach_set("color", data); me.normals_split_custom_set_from_vertices([tuple(n) for n in m.N])
        o = bpy.data.objects.new("f%d" % k, me); sc.collection.objects.link(o)
        if getattr(m, "drawn", False): o.visible_shadow = o.visible_diffuse = o.visible_glossy = False  # desenho colado: no jogo também não faz sombra
        if mat is not None: o.matrix_world = [list(r) for r in np.array(mat).T] if False else __import__("mathutils").Matrix(np.array(mat).tolist())
        mt = bpy.data.materials.new("m"); mt.use_nodes = True; nt = mt.node_tree; b = nt.nodes["Principled BSDF"]; a = nt.nodes.new("ShaderNodeVertexColor"); a.layer_name = "Col"
        nt.links.new(a.outputs[0], b.inputs["Base Color"]); b.inputs["Roughness"].default_value = .5
        if k in glow: nt.links.new(a.outputs[0], b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = 1.2
        me.materials.append(mt)
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.32, .55, .72, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .8
    s = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); s.rotation_euler = (math.radians(42), 0, math.radians(-35)); s.data.energy = 3; s.data.angle = .1; sc.collection.objects.link(s)
    c = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); c.location = cam; c.rotation_euler = (Vector(look) - Vector(cam)).to_track_quat("-Z", "Y").to_euler(); c.data.lens = lens; c.data.clip_end = 2000; sc.collection.objects.link(c); sc.camera = c
    sc.render.engine = "CYCLES"; sc.cycles.samples = 12; sc.cycles.use_denoising = True; sc.view_settings.view_transform = "Standard"
    sc.render.resolution_x, sc.render.resolution_y = size; sc.render.filepath = path; bpy.ops.render.render(write_still=True)
