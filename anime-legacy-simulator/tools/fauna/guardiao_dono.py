# Passa o guardião do arquivo .blend do dono do jogo para as malhas do jogo (SeaMeshes/Desperto*). A forma é a do arquivo, sem mudança;
# só a luz do desenho é gravada na cor de cada face, porque a peça brilha sozinha no jogo.
# uso: python -I tools/fauna/guardiao_dono.py arquivo.blend src/ReplicatedStorage/Modules/SeaMeshes
import base64, os, re, struct, sys
import bpy
import numpy as np

bpy.ops.wm.open_mainfile(filepath=sys.argv[1], use_scripts=False)
folder = sys.argv[2]
SUN, SIDE = np.array([-0.45, -0.75, 0.62]), np.array([0.8, -0.1, 0.35])
SUN, SIDE = SUN / np.linalg.norm(SUN), SIDE / np.linalg.norm(SIDE)

def srgb(c): return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.maximum(c, 1e-6) ** (1 / 2.4) - 0.055)
def tint(mat):
    if not mat: return np.array([0.4, 0.25, 0.8])
    c = np.array(mat.diffuse_color[:3])
    for n in (mat.node_tree.nodes if mat.node_tree else []):
        if n.type == "BSDF_PRINCIPLED": c = np.array(n.inputs["Base Color"].default_value[:3])
        elif n.type == "EMISSION": return np.array(n.inputs["Color"].default_value[:3])
    return c

ARMS = ("Antebra\u00e7o", "Bra\u00e7al", "Bra\u00e7o", "Dedos", "Manopla", "Ombreira", "Palma", "Polegar")
groups = {"Corpo": ([], []), "Bracos": ([], []), "Glow": ([], []), "Faisca": ([], [])}
deps = bpy.context.evaluated_depsgraph_get()
for o in bpy.data.objects:
    if o.type != "MESH" or o.hide_render: continue
    name = re.sub(r"\.\d+$", "", o.name)
    verts, faces = groups["Glow" if name == "Olho" else "Faisca" if name.startswith("Fa\u00edsca") else "Bracos" if name in ARMS else "Corpo"]
    ev = o.evaluated_get(deps); me = ev.to_mesh(); me.calc_loop_triangles(); w = np.array(o.matrix_world)
    P = np.array([v.co[:] for v in me.vertices]) @ w[:3, :3].T + w[:3, 3]
    for t in me.loop_triangles:
        a, b, c = (P[i] for i in t.vertices); n = np.cross(b - a, c - a); size = np.linalg.norm(n)
        if size < 1e-9: continue
        n = n / size; col = tint(me.materials[t.material_index] if len(me.materials) else None)
        light = 1.25 if name == "Olho" else 0.24 + 0.85 * max(0, n @ SUN) + 0.38 * max(0, n @ SIDE) + 0.16 * max(0, n[2])
        color = np.clip(srgb(np.clip(col * light, 0, 1)) * 255, 0, 255)
        k = len(verts)
        for p in (a, b, c): verts.append(((-p[0], p[2], p[1]), (-n[0], n[2], n[1]), color))
        faces.append((k, k + 1, k + 2))
vec = lambda v: "Vector3.new(%.3f, %.3f, %.3f)" % tuple(v)
lines = []
for name, (verts, faces) in groups.items():
    P = np.array([v[0] for v in verts]); lo, hi = P.min(0), P.max(0)
    raw = bytearray(struct.pack("<HH", len(verts), len(faces)))
    for p, n, c in verts:
        raw += struct.pack("<HHHbbbBBB", *[int(round((p[i] - lo[i]) / max(1e-6, hi[i] - lo[i]) * 65535)) for i in range(3)], *[int(round(x * 127)) for x in n], *[int(x) for x in c])
    for f in faces: raw += struct.pack("<HHH", *f)
    lines.append('\t{ Name = "%s", Min = %s, Max = %s, Color = Color3.fromRGB(%d, %d, %d), Data = "%s" },' % (name, vec(lo), vec(hi), *np.mean([v[2] for v in verts], 0), base64.b64encode(bytes(raw)).decode()))
    print(name, len(faces), "triângulos", lo.round(2), hi.round(2))
pages = [[]]
for line in lines:
    assert len(line) < 190000, "peça grande demais para um módulo"
    if pages[-1] and sum(map(len, pages[-1])) + len(line) > 180000: pages.append([])
    pages[-1].append(line)
for i, page in enumerate(pages, 1):
    with open(os.path.join(folder, "Desperto%d.luau" % i), "w", encoding="utf-8") as fh:
        fh.write("--!strict\n-- Desperto%d (ModuleScript) — ReplicatedStorage > Modules > SeaMeshes\n-- Malha 3D pintada, feita por tools/fauna/guardiao_dono.py. Não edite à mão: quem lê é o módulo SeaMesh.\n-- Modelo do arquivo .blend enviado pelo dono do jogo\n\nreturn {\n%s\n}\n" % (i, "\n".join(page)))
print(len(pages), "módulos,", sum(map(len, lines)) // 1024, "KB")
