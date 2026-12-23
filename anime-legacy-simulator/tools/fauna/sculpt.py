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
    d = poly2(a, b, pts)
    return smax(d, np.abs(c) - thick * np.sqrt(np.clip(-d / soft, rim, 1)), np.min(thick) * .5)

# ---------------------------------------------------------------- escultura -> malha
def sculpt(f, lo, hi, step, target, name="x"):
    """Transforma a forma f em malha com `target` triângulos e a normal exata da forma."""
    lo, hi = np.array(lo, float), np.array(hi, float); n = np.ceil((hi - lo) / step).astype(int) + 1
    ax = [lo[i] + np.arange(n[i]) * step for i in range(3)]
    vol = np.empty(n, np.float32)
    for i, x in enumerate(ax[0]):
        Y, Z = np.meshgrid(ax[1], ax[2], indexing="ij")
        vol[i] = f(np.column_stack([np.full(Y.size, x), Y.ravel(), Z.ravel()])).reshape(Y.shape)
    P, F, _, _ = marching_cubes(vol, 0., spacing=(step,) * 3); P = P + lo
    me = bpy.data.meshes.new(name); me.from_pydata(P.tolist(), [], F.tolist()); me.update()
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)
    if len(F) > target: apply(o, "DECIMATE", ratio=target / len(F), use_collapse_triangulate=True)
    me = o.data; me.calc_loop_triangles()
    P = np.array([v.co[:] for v in me.vertices]); T = np.array([t.vertices[:] for t in me.loop_triangles])
    e = step * .8; N = np.column_stack([f(P + e * np.eye(3)[i]) - f(P - e * np.eye(3)[i]) for i in range(3)])
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
    fn = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); flip = (fn * N[T].mean(1)).sum(1) < 0
    T[flip] = T[flip][:, [0, 2, 1]]
    bpy.data.objects.remove(o)
    m = Mesh(); m.add(P, N, [tuple(int(i) for i in t) for t in T], "base")
    return m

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
    for name, m, paint, shade in pieces:
        verts, idx = pack(m, paint, shade); assert len(verts) < 60000 and len(idx) < 20000, (name, len(verts), len(idx)) # limite do EditableMesh
        P = np.array([v[0] for v in verts]); lo, hi = P.min(0), P.max(0); raw = bytearray(struct.pack("<HH", len(verts), len(idx)))
        for p, n, c in verts:
            raw += struct.pack("<HHHbbbBBB", *[int(round((p[i] - lo[i]) / max(1e-6, hi[i] - lo[i]) * 65535)) for i in range(3)], *[int(max(-127, min(127, round(x * 127)))) for x in n], *[int(round(x)) for x in c])
        for t in idx: raw += struct.pack("<HHH", *t)
        total += len(idx); vec = lambda v: "Vector3.new(%.3f, %.3f, %.3f)" % tuple(v)
        mean = np.mean([v[2] for v in verts], 0)
        lines.append('\t{ Name = "%s", Min = %s, Max = %s, Color = Color3.fromRGB(%d, %d, %d), Data = "%s" },' % (name, vec(lo), vec(hi), *mean, base64.b64encode(bytes(raw)).decode()))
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
