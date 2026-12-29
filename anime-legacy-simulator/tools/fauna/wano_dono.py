# Passa o mapa do arquivo .glb do dono do jogo para o jogo, no mesmo visual: as malhas (SeaMeshes/Wano*), a imagem dele (WanoPintura) e a
# planta (WanoPlanta: onde fica cada peça, a beira da ilha e os blocos invisíveis em que se pisa).
# uso: python -I tools/fauna/wano_dono.py arquivo.glb src/ReplicatedStorage/Modules
import base64, collections, os, struct, sys
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from scipy.spatial import ConvexHull

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=sys.argv[1])
OUT = sys.argv[2]
SEA, FOLIAGE = (0, 0), {(0, 2), (1, 2), (2, 2)}
img = bpy.data.images[0]; W, H = img.size
atlas = np.array(img.pixels[:]).reshape(H, W, 4)[:, :, :3]
C = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0]], float)  # Blender -> jogo

# cada quadro da imagem vira uma cor (nos vértices) vezes um desenho em cinza (WanoPintura)
paint, detail = {}, np.ones((H, W))
for i in range(8):
    for j in range(8):
        t = atlas[j * 64:j * 64 + 64, i * 64:i * 64 + 64]; mean = t.reshape(-1, 3).mean(0); lum = t.mean(2) / max(1e-4, mean.mean())
        k = min(np.percentile(lum, 99.5), 1 / max(mean.max(), 1e-3))
        paint[i, j] = np.clip(mean * k * 255, 0, 255); detail[j * 64:j * 64 + 64, i * 64:i * 64 + 64] = np.clip(lum / k, 0, 1)
SMALL = 256
small = np.flipud(detail).reshape(SMALL, H // SMALL, SMALL, W // SMALL).mean((1, 3))
with open(os.path.join(OUT, "WanoPintura.luau"), "w", encoding="utf-8") as fh:
    fh.write("--!strict\n-- WanoPintura (ModuleScript) — ReplicatedStorage > Modules > WanoPintura\n-- O desenho das superfícies do mapa enviado pelo dono do jogo (tábuas, telhas, grão), em cinza: multiplica a cor de cada peça. Feito por tools/fauna/wano_dono.py\n\nreturn { Side = %d, Data = \"%s\" }\n" % (SMALL, base64.b64encode((small * 255).round().astype(np.uint8).tobytes()).decode()))

def tile(me, p):
    u = np.mean([me.uv_layers[0].data[l].uv[:] for l in p.loop_indices], 0)
    return int(u[0] * 8), int(u[1] * 8)

meshes, places = {}, []
for o in sorted(bpy.data.objects, key=lambda o: o.name):
    if o.type != "MESH": continue
    me = o.data
    if me.name not in meshes:
        key, verts, uvs, faces = {}, [], [], []
        for p in me.polygons:
            t = tile(me, p)
            if me.name == "Mar" and t == SEA: continue  # o mar do jogo entra no lugar
            ids = []
            for l in p.loop_indices:
                v = C @ np.array(me.vertices[me.loops[l].vertex_index].co[:]); n = C @ np.array(me.corner_normals[l].vector[:]); u = me.uv_layers[0].data[l].uv
                k = (*np.round(v, 4), *np.round(n, 2), t, round(u[0], 4), round(u[1], 4))
                if k not in key: key[k] = len(verts); verts.append((v, n, paint[t])); uvs.append((u[0], 1 - u[1]))
                ids.append(key[k])
            for i in range(1, len(ids) - 1): faces.append((ids[0], ids[i], ids[i + 1]))
        meshes[me.name] = []
        cuts = -(-(len(verts) * 16 + len(faces) * 6) // 125000)  # peça comprida demais para um módulo: vai em pedaços
        for k in range(cuts):
            some = faces[len(faces) * k // cuts:len(faces) * (k + 1) // cuts]; used = sorted({i for f in some for i in f}); new = {i: n for n, i in enumerate(used)}
            vs = [verts[i] for i in used]; P = np.array([v[0] for v in vs]); lo, hi = P.min(0), P.max(0)
            raw = bytearray(struct.pack("<HH", len(vs), len(some)))
            for p, n, c in vs: raw += struct.pack("<HHHbbbBBB", *[int(round((p[i] - lo[i]) / max(1e-6, hi[i] - lo[i]) * 65535)) for i in range(3)], *[int(round(np.clip(x, -1, 1) * 127)) for x in n], *[int(x) for x in c])
            for f in some: raw += struct.pack("<HHH", *[new[i] for i in f])
            for i in used: raw += struct.pack("<HH", *[int(round(np.clip(x, 0, 1) * 65535)) for x in uvs[i]])  # lugar na imagem
            meshes[me.name].append((me.name.replace(".", "_") + ("_p%d" % (k + 1) if cuts > 1 else ""), lo, hi, np.mean([v[2] for v in vs], 0), base64.b64encode(bytes(raw)).decode(), len(some)))
    loc, rot, sc = o.matrix_world.decompose()
    R = C @ np.array(rot.to_matrix()) @ C.T; s = np.abs(C) @ np.array(sc)
    for name, lo, hi, *_ in meshes[me.name]: places.append((name, C @ np.array(loc) + R @ (s * (lo + hi) / 2), s, np.degrees(np.arctan2(R[0, 2], R[0, 0])), R))
    assert abs(R[1, 1] - 1) < 1e-3, "peça inclinada: " + o.name

meshes = {m[0]: m for list_ in meshes.values() for m in list_}
vec = lambda v: "Vector3.new(%.3f, %.3f, %.3f)" % tuple(v)
pages = [[]]
for name, lo, hi, col, data, _ in meshes.values():
    line = '\t{ Name = "%s", Image = true, Min = %s, Max = %s, Color = Color3.fromRGB(%d, %d, %d), Data = %s },' % (name, vec(lo), vec(hi), *col, '"%s"' % data)
    if pages[-1] and sum(map(len, pages[-1])) + len(line) > 185000: pages.append([])
    assert len(line) < 199000, name
    pages[-1].append(line)
pages = [p for p in pages if p]
folder = os.path.join(OUT, "SeaMeshes")
for i, page in enumerate(pages, 1):
    with open(os.path.join(folder, "Wano%d.luau" % i), "w", encoding="utf-8") as fh:
        fh.write("--!strict\n-- Wano%d (ModuleScript) — ReplicatedStorage > Modules > SeaMeshes\n-- Malha 3D pintada, feita por tools/fauna/wano_dono.py. Não edite à mão: quem lê é o módulo SeaMesh.\n-- Mapa do arquivo enviado pelo dono do jogo.\n\nreturn {\n%s\n}\n" % (i, "\n".join(page)))

# ONDE SE PISA: blocos nas medidas do arquivo, já nos eixos do jogo
boxes = []
def add(lo, hi):  # nas medidas do Blender
    boxes.append((-hi[0], lo[2], lo[1], -lo[0], hi[2], hi[1]))
def parts(o):
    me = o.data; P = np.array([(o.matrix_world @ v.co)[:] for v in me.vertices])
    _, ix = np.unique(np.round(P, 3), axis=0, return_inverse=True); ix = ix.ravel(); par = list(range(ix.max() + 1))
    def f(a):
        while par[a] != a: par[a] = par[par[a]]; a = par[a]
        return a
    for p in me.polygons:
        v = [ix[i] for i in p.vertices]
        for b in v[1:]: par[f(v[0])] = f(b)
    g = collections.defaultdict(lambda: ([], collections.Counter()))
    for i, k in enumerate(ix): g[f(k)][0].append(i)
    for p in me.polygons: g[f(ix[p.vertices[0]])][1][tile(me, p)] += p.area
    for v, t in g.values():
        q = P[v]; s = np.ptp(q, 0)
        try: full = ConvexHull(q).volume / max(1e-9, s.prod())
        except Exception: full = 0
        yield q, s, full, t.most_common(1)[0][0]
def tree(o): return BVHTree.FromPolygons([o.matrix_world @ v.co for v in o.data.vertices], [tuple(p.vertices) for p in o.data.polygons])
def merge(cells, step):  # {(i, j): (z0, z1)} -> retângulos
    left = dict(cells)
    for i, j in sorted(cells):
        if (i, j) not in left: continue
        z = left[i, j]; a = i; b = j
        while left.get((a + 1, j)) == z: a += 1
        while all(left.get((c, b + 1)) == z for c in range(i, a + 1)): b += 1
        for c in range(i, a + 1):
            for d in range(j, b + 1): del left[c, d]
        add((i * step, j * step, z[0]), ((a + 1) * step, (b + 1) * step, z[1]))
REGIONS = ("Kuri", "Udon", "Kibi", "Hakumai", "Ringo", "Capital", "Onigashima.001")
CELL = 2.8
ground, rows = {}, []
for o in bpy.data.objects:
    if o.type != "MESH": continue
    kind = o.name.split(".")[0]
    if o.name in REGIONS:
        b = tree(o)
        for i in range(-50, 50):
            for j in range(-50, 50):
                h = b.ray_cast(Vector(((i + .5) * CELL + .01, (j + .5) * CELL + .01, 60)), Vector((0, 0, -1)))
                for _ in range(20):  # passa pelas árvores até o chão
                    if h[0] is None or (abs(h[0].z) < .05 and h[1].z > .9): break
                    h = b.ray_cast(h[0] - Vector((0, 0, 1e-3)), Vector((0, 0, -1)))
                if h[0] is not None: ground[i, j] = (-9.0, 0.0)
    if kind == "Monte":
        P = np.array([(o.matrix_world @ v.co)[:] for v in o.data.vertices]); top = P[:, 2].max(); n = max(4, int(top / 3.2))
        for k in range(n):
            z0, z1 = top * k / n, top * (k + 1) / n
            ring = P[(P[:, 2] > z0 - top / n * .5) & (P[:, 2] < z1 + top / n * .5)]
            if len(ring) < 6: continue
            c = (ring.min(0) + ring.max(0)) / 2; r = np.ptp(ring, 0) / 2 * (.96 if k else 1)
            for a, b in ((.92, .38), (.38, .92), (.71, .71)): add((c[0] - r[0] * a, c[1] - r[1] * b, -.5 if k == 0 else z0), (c[0] + r[0] * a, c[1] + r[1] * b, z1))
        continue
    if kind == "Mar":
        for q, s, full, t in parts(o):
            if t in ((4, 3), (3, 3)) and min(s[:2]) > .8: add(q.min(0), q.max(0))
        if o.name == "Mar":
            b = tree(o)
            for j in range(-50, 50):
                row = [x for x in np.arange(-139, 139.1, .5) if (lambda h: h[0] is not None and abs(h[0].z + 3.2) < .12)(b.ray_cast(Vector((x, (j + .5) * CELL, -2.95)), Vector((0, 0, -1))))]
                if row: rows.append((-max(row) - .25, j * CELL, -min(row) + .25, (j + 1) * CELL)); add((min(row) - .25, j * CELL, -9), (max(row) + .25, (j + 1) * CELL, -3.35))
        continue
    if kind == "Ponte":
        q = max(parts(o), key=lambda p: p[1][0] * p[1][1])[0]; b = tree(o); lo, hi = q.min(0), q.max(0); s = hi - lo
        ax = 0 if s[0] >= s[1] else 1; n = max(3, int(round(s[ax] / 2.4))); wide = 6 if o.name == "Ponte.008" else 1
        for k in range(n):
            for w in range(wide):
                p0, p1 = lo.copy(), hi.copy(); p0[ax], p1[ax] = lo[ax] + s[ax] * k / n, lo[ax] + s[ax] * (k + 1) / n
                other = 1 - ax; p0[other], p1[other] = lo[other] + s[other] * w / wide, lo[other] + s[other] * (w + 1) / wide; m = (p0 + p1) / 2
                hs = [h[0].z for d in (-.12, .12) for e in (-.12, .12) for h in [b.ray_cast(Vector((m[0] + d, m[1] + e, 20)), Vector((0, 0, -1)))] if h[0] is not None]
                if hs: p0[2], p1[2] = min(hs) - .5, float(np.median(hs)); add(p0, p1)
        continue
    if o.name == "Onigashima":
        b = tree(o); step = 1.4; layers = [{}, {}, {}, {}]
        for i in range(-24, 28):
            for j in range(-84, -54):
                x, y, z, up, spans = (i + .5) * step + .013, (j + .5) * step + .017, 60.0, None, []
                for _ in range(60):
                    h = b.ray_cast(Vector((x, y, z)), Vector((0, 0, -1)))
                    if h[0] is None: break
                    z = h[0].z - 1e-3
                    if h[1].z > 0:
                        if up is None: up = h[0].z
                    elif up is not None: spans.append([h[0].z, up]); up = None
                if up is not None: spans.append([min(0, up - .3), up])
                out = []
                for a, c in spans:  # de cima para baixo; junta o que está quase encostado
                    a, c = round(a / .7) * .7, round(c / .7) * .7
                    if c <= .7: continue
                    if out and out[-1][0] - c < 1.4: out[-1][0] = min(out[-1][0], a)
                    else: out.append([a, max(c, a + .7)])
                for n, s in enumerate(out[:4]): layers[n][i, j] = tuple(s)
        for l in layers: merge(l, step)
        continue
    for q, s, full, t in parts(o):
        lo, hi = q.min(0), q.max(0)
        if o.name in REGIONS and s[2] > 8 : continue
        if t in FOLIAGE and kind not in ("Castelo0", "Castelo1", "Castelo2", "Castelo3", "Castelo4", "Pousada", "Mirante"): continue  # copa de árvore: passa por dentro
        if .4 < full < .5 and len(q) >= 150 and s.max() < 6: continue
        flat = sorted(s)
        if full > .7 and flat[1] >= .9 and flat[0] >= .25 and (hi[2] < 1 or flat[0] >= .5): add(lo, hi)
        elif full > .7 and s[2] > 1.4 and min(s[:2]) >= .35: add(lo, hi)  # tronco, coluna, poste
        elif .45 < full <= .7 and min(s[:2]) > 3:  # telhado: três degraus
            for k, f in enumerate((1, .7, .38)): add(((lo + hi) / 2 - s * f / 2)[:2].tolist() + [lo[2] + s[2] * k / 3], ((lo + hi) / 2 + s * f / 2)[:2].tolist() + [lo[2] + s[2] * (k + 1) / 3])
merge(ground, CELL)
boxes = [b for b in boxes if not (b[2] < -126 and b[0] > -6.2 and b[3] < .6 and b[5] < -126)]  # os degraus da escadaria viram uma rampa (SeaBuilder)
# beira da ilha, de 5 em 5 graus (ângulo do jogo): anel raso, ilha da caveira e escadaria
shore, ring = [], []
solid = np.array([b for b in boxes if b[1] < -8])
for k in range(72):
    a = np.radians(k * 5); d = np.array([np.cos(a), np.sin(a)]); far = 0
    for r in np.arange(20, 150, .5):
        p = d * r
        if ((solid[:, 0] <= p[0]) & (p[0] <= solid[:, 3]) & (solid[:, 2] <= p[1]) & (p[1] <= solid[:, 5])).any(): far = r
    shore.append(max(far, 1))
    ring.append(max(r for r in np.arange(20, 150, .5) if any(x0 <= d[0] * r <= x1 and z0 <= d[1] * r <= z1 for x0, z0, x1, z1 in rows)))
grid = ["".join("1" if (-i - 1, j) in ground else "0" for i in range(-50, 50)) for j in range(-50, 50)]  # chão seco, uma letra por quadra
num = lambda v: ("%.2f" % v).rstrip("0").rstrip(".").replace("-0.", "-.").lstrip("0") or "0"
with open(os.path.join(OUT, "WanoPlanta.luau"), "w", encoding="utf-8") as fh:
    fh.write("--!strict\n-- WanoPlanta (ModuleScript) — ReplicatedStorage > Modules > WanoPlanta\n-- A planta do mapa enviado pelo dono do jogo, feita por tools/fauna/wano_dono.py (não edite à mão). Tudo nas medidas do arquivo, contado do centro:\n"
             "-- multiplique por Scale. Pieces: peça, lugar do meio dela, tamanho e giro. Shore: beira da ilha de 5 em 5 graus. Land: chão seco (1), quadras de Cell.\n-- Blocks: onde se pisa, seis números por bloco (menor X, Y, Z e maior X, Y, Z).\n\nlocal Planta = {}\nPlanta.Scale = 1 / 0.28 -- 1 stud = 0,28 m: o tamanho do arquivo\nPlanta.Sea = -8.3 -- altura do mar no arquivo\nPlanta.Cell = 2.8\n")
    fh.write("Planta.Pieces = {\n" + "".join('\t{ Name = "%s", At = %s, Grow = %s, Turn = %.2f },\n' % (n, vec(at), vec(s), t) for n, at, s, t, _ in places) + "} :: { { Name: string, At: Vector3, Grow: Vector3, Turn: number } }\n")
    fh.write("Planta.Shore = { %s } :: { number }\n" % ", ".join("%.1f" % s for s in shore))
    fh.write("Planta.Ring = { %s } :: { number } -- só a ilha grande\n" % ", ".join("%.1f" % s for s in ring))
    fh.write("Planta.Land = {\n" + "".join('\t"%s",\n' % g for g in grid) + "}\n")
    fh.write("Planta.Blocks = {\n" + "".join('\t"%s",\n' % ";".join(" ".join(num(v) for v in b) for b in boxes[i:i + 12]) for i in range(0, len(boxes), 12)) + "}\n\nreturn Planta\n")
print(len(meshes), "peças", len(places), "lugares", sum(m[5] for m in meshes.values()), "triângulos", len(pages), "módulos", sum(len(m[4]) for m in meshes.values()) // 1024, "KB", len(boxes), "blocos")
print("giros", sorted({round(p[3]) for p in places}))
