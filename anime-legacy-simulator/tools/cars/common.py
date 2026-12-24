"""Funções usadas pelos scripts de carro: juntar, simplificar sem perder o brilho das curvas, fotografar e exportar.

Coordenadas no Blender: frente = -Y, cima = +Z, chão em Z = 0, já em studs. No Roblox: X = -x, Y = z, Z = y (frente = -Z).
"""
import base64, math, os, re, struct
import bpy
from mathutils import Vector

GROUPS = ["Paint", "Trim", "Glass", "Interior", "Accent", "Metal", "HeadLight", "TailLight", "Plate", "Tire", "Rim", "Wood", "Sail", "Hull", "Timber", "Deck", "Iron", "Rope", "Linen", "Seam"]

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def only(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj

def apply(obj, kind, **props):
    m = obj.modifiers.new("m", kind)
    for k, v in props.items():
        setattr(m, k, v)
    only(obj)
    bpy.ops.object.modifier_apply(modifier=m.name)

def tris(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)

def join(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.name = name
    return obj

def simplify(obj, target):
    """Reduz os triângulos e copia as normais do original: com pouca malha, a lataria continua lisa."""
    if tris(obj) <= target:
        return obj
    src = obj.copy()
    src.data = obj.data.copy()
    bpy.context.collection.objects.link(src)
    apply(obj, "WELD", merge_threshold=0.0005) # o glTF separa vértices nas emendas; soltos, a lataria rasga
    apply(obj, "DECIMATE", ratio=target / tris(obj), use_collapse_triangulate=True)
    copy_normals(obj, src)
    bpy.data.objects.remove(src)
    return obj

def copy_normals(obj, src):
    for p in obj.data.polygons:
        p.use_smooth = True
    apply(obj, "DATA_TRANSFER", object=src, use_loop_data=True, data_types_loops={"CUSTOM_NORMAL"}, loop_mapping="POLYINTERP_NEAREST")

def pack(obj):
    """(vértices, índices): cada par posição + normal vira um vértice."""
    me = obj.data
    me.calc_loop_triangles()
    mw = obj.matrix_world
    nm = mw.to_3x3().inverted().transposed()
    flip = mw.determinant() < 0
    seen, verts, idx = {}, [], []
    normals = me.corner_normals
    for t in me.loop_triangles:
        tri = []
        for l in (reversed(t.loops) if flip else t.loops):
            p = mw @ me.vertices[me.loops[l].vertex_index].co
            n = (nm @ Vector(normals[l].vector)).normalized()
            key = (round(-p.x, 2), round(p.z, 2), round(p.y, 2), round(-n.x * 12), round(n.z * 12), round(n.y * 12))
            if key not in seen:
                seen[key] = len(verts)
                verts.append(((-p.x, p.z, p.y), (-n.x, n.z, n.y)))
            tri.append(seen[key])
        if len(set(tri)) == 3:
            idx.append(tri)
    return verts, idx

def export(car, groups, folder, credit):
    """groups: nome -> objeto. Grava ModuleScripts (<Carro>1, <Carro>2...) de até 180 mil letras, o que cabe no editor do Studio."""
    lines, total = [], 0
    for old in os.listdir(folder):
        if re.fullmatch(car + r"\d+\.luau", old):
            os.remove(os.path.join(folder, old))
    for name in GROUPS:
        if name not in groups:
            continue
        verts, idx = pack(groups[name])
        assert len(verts) < 65536
        lo = [min(v[0][i] for v in verts) for i in range(3)]
        hi = [max(v[0][i] for v in verts) for i in range(3)]
        raw = bytearray(struct.pack("<HH", len(verts), len(idx)))
        for p, n in verts:
            raw += struct.pack("<HHHbbb", *[round((p[i] - lo[i]) / max(1e-6, hi[i] - lo[i]) * 65535) for i in range(3)], *[max(-127, min(127, round(c * 127))) for c in n])
        for t in idx:
            raw += struct.pack("<HHH", *t)
        total += len(idx)
        vec = lambda v: "Vector3.new(%.3f, %.3f, %.3f)" % tuple(v)
        lines.append('\t{ Name = "%s", Min = %s, Max = %s, Data = "%s" },' % (name, vec(lo), vec(hi), base64.b64encode(bytes(raw)).decode()))
        print("  %-10s %5d triângulos %5d vértices" % (name, len(idx), len(verts)))
    pages = [[]]
    for line in lines:
        if pages[-1] and sum(map(len, pages[-1])) + len(line) > 180000:
            pages.append([])
        pages[-1].append(line)
    for i, page in enumerate(pages, 1):
        with open(os.path.join(folder, "%s%d.luau" % (car, i)), "w", encoding="utf-8") as fh:
            fh.write("--!strict\n-- %s%d (ModuleScript) — ReplicatedStorage > Modules > CarMeshes\n-- Malha 3D do carro %s, gerada por tools/cars. Não edite à mão: quem lê é o módulo CarMesh.\n-- %s\n\nreturn {\n%s\n}\n" % (car, i, car, credit, "\n".join(page)))
    print("%s: %d triângulos, %d KB em %d módulos" % (car, total, sum(map(len, lines)) // 1024, len(pages)))

COLORS = {"Paint": (.55, .02, .03), "Trim": (.02, .02, .025), "Glass": (.03, .05, .07), "Interior": (.05, .045, .045), "Accent": (.35, .05, .05), "Metal": (.6, .6, .62),
          "HeadLight": (1, .95, .85), "TailLight": (.8, .02, .02), "Plate": (.8, .8, .75), "Tire": (.015, .015, .015), "Rim": (.55, .56, .6), "Wood": (.3, .15, .06), "Sail": (.88, .82, .68), "Hull": (.13, .058, .03), "Timber": (.062, .03, .018), "Deck": (.3, .17, .105), "Iron": (.075, .08, .09), "Rope": (.23, .165, .1), "Linen": (.62, .55, .42), "Seam": (.3, .22, .14)}

def photo(objs, path, cam, look=(0, 0, 1.8), paint=None, lens=40, samples=10):
    sc = bpy.context.scene
    for name, objects in objs.items():
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*(paint if paint and name == "Paint" else COLORS[name]), 1)
        b.inputs["Roughness"].default_value = {"Paint": .25, "Glass": .05, "Rim": .3, "Metal": .3}.get(name, .6)
        b.inputs["Metallic"].default_value = .7 if name in ("Rim", "Metal") else 0
        if name in ("HeadLight", "TailLight"):
            b.inputs["Emission Color"].default_value = (*COLORS[name], 1)
            b.inputs["Emission Strength"].default_value = 2
        if name == "Glass":
            b.inputs["Alpha"].default_value = .7
        for o in objects:
            o.data.materials.clear()
            o.data.materials.append(m)
            for p in o.data.polygons:
                p.material_index = 0
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (.55, .65, .8, 1)
    bpy.ops.mesh.primitive_plane_add(size=200)
    ground = bpy.context.object
    bpy.ops.object.light_add(type="SUN", rotation=(math.radians(50), 0, math.radians(35)))
    sun = bpy.context.object; sun.data.energy = 3
    bpy.ops.object.camera_add(location=cam)
    c = bpy.context.object
    c.rotation_euler = (Vector(look) - Vector(cam)).to_track_quat("-Z", "Y").to_euler()
    c.data.lens = lens
    sc.camera = c
    sc.render.engine = "CYCLES"; sc.cycles.samples = samples; sc.cycles.use_denoising = True
    sc.render.resolution_x, sc.render.resolution_y = 900, 520
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    for o in (ground, sun, c):
        bpy.data.objects.remove(o)
