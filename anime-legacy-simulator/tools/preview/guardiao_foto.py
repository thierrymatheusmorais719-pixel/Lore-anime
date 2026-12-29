# Fotos dos guardiões (SeaMeshes/Guardiao<Nome>*) feitas com os DADOS DO JOGO: a malha e a cor de cada ponto, acesas como no material Neon.
# uso: python tools/preview/guardiao_foto.py saida.png Nome [parte=gx,gy,gz ...]   (giro em graus da parte em volta da junta dela, nos eixos do jogo)
import base64, glob, math, os, re, struct, sys
import bpy, numpy as np
from mathutils import Vector, Matrix, Euler
M = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "src", "ReplicatedStorage", "Modules", "SeaMeshes")
out, who = sys.argv[1:3]; turns = {a.split("=")[0]: [math.radians(float(x)) for x in a.split("=")[1].split(",")] for a in sys.argv[3:]}
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
F = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0]], float); three = lambda s: np.array([float(x) for x in s.split(",")])
mat = bpy.data.materials.new("m"); mat.use_nodes = True; nt = mat.node_tree; e = nt.nodes.new("ShaderNodeEmission"); c = nt.nodes.new("ShaderNodeVertexColor"); c.layer_name = "Cor"
nt.links.new(c.outputs[0], e.inputs[0]); nt.links.new(e.outputs[0], nt.nodes["Material Output"].inputs[0]); lo_, hi_ = np.full(3, 1e9), np.full(3, -1e9)
for f in glob.glob(os.path.join(M, "Guardiao%s*.luau" % who)):
    for name, joint, lo, hi, data in re.findall(r'Name = "([^"]+)", Joint = Vector3\.new\(([^)]*)\), Min = Vector3\.new\(([^)]*)\), Max = Vector3\.new\(([^)]*)\).*?Data = "([^"]*)"', open(f).read()):
        raw = base64.b64decode(data); n, m = struct.unpack("<HH", raw[:4]); lo, hi, joint = three(lo), three(hi), three(joint)
        v = np.frombuffer(raw, dtype=[("p", "<u2", 3), ("n", "i1", 3), ("c", "u1", 3)], count=n, offset=4); t = np.frombuffer(raw, "<u2", m * 3, 4 + n * 12).reshape(-1, 3)
        p = v["p"] / 65535 * (hi - lo) + lo; g = turns.get(name.split("_")[0]) or (turns.get("Cabeca") if name == "Glow" else None)
        if g: p = (p - joint) @ np.array(Euler(g).to_matrix()).T + joint
        lo_, hi_ = np.minimum(lo_, p.min(0)), np.maximum(hi_, p.max(0))
        me = bpy.data.meshes.new(name); me.from_pydata((p @ F).tolist(), [], t.tolist()); a = me.color_attributes.new("Cor", "FLOAT_COLOR", "POINT"); k = v["c"] / 255.0
        k = np.where(k <= .04045, k / 12.92, ((k + .055) / 1.055) ** 2.4); a.data.foreach_set("color", np.hstack([k, np.ones((n, 1))]).ravel()); me.materials.append(mat); sc.collection.objects.link(bpy.data.objects.new(name, me))
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.05, .07, .11, 1)
sc.render.engine = "CYCLES"; sc.cycles.samples = 16; sc.cycles.use_denoising = False; sc.view_settings.view_transform = "Standard"; sc.render.resolution_x, sc.render.resolution_y = 1000, 900
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.type = "ORTHO"; mid, span = (lo_ + hi_) / 2, hi_ - lo_; cam.data.ortho_scale = max(span[0], span[2], span[1] * 1.1) * 1.06; cam.data.clip_end = 500
for i, a in enumerate((0, 50, 180)): # frente, três quartos e costas
    a = math.radians(a); d = np.array([math.sin(a), .12, -math.cos(a)]) * 80; e, l = Vector((mid + d) @ F), Vector(mid @ F); cam.location = e; cam.rotation_euler = (l - e).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = out.replace(".png", "_%d.png" % i); bpy.ops.render.render(write_still=True)
