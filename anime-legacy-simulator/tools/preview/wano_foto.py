# Fotos do mapa de Wano feitas com os DADOS DO JOGO (SeaMeshes/Wano*, WanoPintura e WanoPlanta), nas medidas do Roblox (a luz é a do Blender).
# uso: python tools/preview/wano_foto.py pasta_de_saida nome,ex,ey,ez,lx,ly,lz,lente ...   (studs, contados do centro da ilha e da água)
import base64, glob, math, os, re, struct, sys
import bpy, numpy as np
from mathutils import Vector, Matrix
HERE = os.path.dirname(os.path.abspath(__file__)); M = os.path.join(HERE, "..", "..", "src", "ReplicatedStorage", "Modules")
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
art = open(M + "/WanoPintura.luau").read(); side = int(re.search(r"Side = (\d+)", art)[1]); g = np.frombuffer(base64.b64decode(re.search(r'Data = "(.*?)"', art)[1]), np.uint8).reshape(side, side)
img = bpy.data.images.new("arte", side, side); px = np.ones((side, side, 4), np.float32); px[:, :, :3] = (np.flipud(g) / 255.0)[:, :, None]; img.pixels = px.ravel().tolist()
mat = bpy.data.materials.new("m"); mat.use_nodes = True; nt = mat.node_tree; b = nt.nodes["Principled BSDF"]; b.inputs["Roughness"].default_value = .75
t = nt.nodes.new("ShaderNodeTexImage"); t.image = img; c = nt.nodes.new("ShaderNodeVertexColor"); c.layer_name = "Cor"; mix = nt.nodes.new("ShaderNodeMixRGB"); mix.blend_type = "MULTIPLY"; mix.inputs[0].default_value = 1
nt.links.new(c.outputs[0], mix.inputs[1]); nt.links.new(t.outputs[0], mix.inputs[2]); nt.links.new(mix.outputs[0], b.inputs["Base Color"])
F = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0]], float)  # jogo -> Blender
three = lambda s: np.array([float(x) for x in s.split(",")]); meshes = {}
for f in glob.glob(M + "/SeaMeshes/Wano*.luau"):
    for name, lo, hi, data in re.findall(r'Name = "(\w+)".*?Min = Vector3.new\((.*?)\), Max = Vector3.new\((.*?)\),.*?Data = "(.*?)"', open(f).read()):
        raw = base64.b64decode(data); n, k = struct.unpack_from("<HH", raw); lo, hi = three(lo), three(hi)
        v = np.frombuffer(raw, np.dtype([("p", "<u2", 3), ("n", "i1", 3), ("c", "u1", 3)]), n, 4); fc = np.frombuffer(raw, "<u2", k * 3, 4 + n * 12).reshape(-1, 3); uv = np.frombuffer(raw, "<u2", n * 2, 4 + n * 12 + k * 6).reshape(-1, 2) / 65535
        me = bpy.data.meshes.new(name); me.from_pydata(((v["p"] / 65535 - .5) * (hi - lo) @ F).tolist(), [], fc.tolist()); me.materials.append(mat)
        srgb = v["c"] / 255; lin = np.where(srgb < .04045, srgb / 12.92, ((srgb + .055) / 1.055) ** 2.4); loops = fc.ravel()
        a = me.color_attributes.new("Cor", "FLOAT_COLOR", "CORNER"); a.data.foreach_set("color", np.c_[lin[loops], np.ones(len(loops))].ravel())
        u = me.uv_layers.new(); u.data.foreach_set("uv", np.c_[uv[loops, 0], 1 - uv[loops, 1]].ravel()); me.normals_split_custom_set((v["n"][loops] / 127 @ F).tolist()); meshes[name] = me
plan = open(M + "/WanoPlanta.luau").read(); K = 1 / .28
for name, at, grow, turn in re.findall(r'Name = "(\w+)", At = Vector3.new\((.*?)\), Grow = Vector3.new\((.*?)\), Turn = ([-\d.]+)', plan):
    o = bpy.data.objects.new(name, meshes[name]); a = math.radians(float(turn)); R = np.array([[math.cos(a), 0, math.sin(a)], [0, 1, 0], [-math.sin(a), 0, math.cos(a)]])
    W = F.T @ R @ np.diag(three(grow) * K) @ F; m = np.eye(4); m[:3, :3] = W; m[:3, 3] = F.T @ ((three(at) + [0, 8.3, 0]) * K); o.matrix_world = Matrix(m.tolist()); sc.collection.objects.link(o)
if os.environ.get("BLOCOS"):  # os blocos em que se pisa, em vermelho
    red = bpy.data.materials.new("r"); red.diffuse_color = (1, 0, 0, 1); red.use_nodes = True; red.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (1, .05, .05, 1)
    for line in re.findall(r'^\t"([^"]*;[^"]*)",', plan, re.M):
        for q in line.split(";"):
            q = np.array([float(x) for x in q.split()]); lo, hi = (q[:3] + [0, 8.3, 0]) * K, (q[3:] + [0, 8.3, 0]) * K; bpy.ops.mesh.primitive_cube_add(size=1, location=F.T @ ((lo + hi) / 2), scale=np.abs(F.T) @ (hi - lo) * 1.002); bpy.context.object.data.materials.append(red)
sea = bpy.data.materials.new("mar"); sea.use_nodes = True; p = sea.node_tree.nodes["Principled BSDF"]; p.inputs["Base Color"].default_value = (.012, .09, .2, 1); p.inputs["Roughness"].default_value = .18
bpy.ops.mesh.primitive_plane_add(size=9000); bpy.context.object.data.materials.append(sea)
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.5, .7, 1, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .85
sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN")); sun.data.energy = 3.6; sun.data.angle = .02; sun.rotation_euler = (math.radians(48), 0, math.radians(35)); sc.collection.objects.link(sun)
sc.render.engine = "CYCLES"; sc.cycles.samples = int(os.environ.get("AMOSTRAS", 24)); sc.cycles.use_denoising = True; sc.view_settings.view_transform = "Standard"; sc.render.resolution_x, sc.render.resolution_y = 1280, 720; sc.render.threads_mode = "FIXED"; sc.render.threads = 4
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); cam.data.clip_end = 20000; sc.collection.objects.link(cam); sc.camera = cam
for shot in sys.argv[2:]:
    name, *v = shot.split(","); v = [float(x) for x in v]; e, l = Vector(F.T @ np.array(v[:3])), Vector(F.T @ np.array(v[3:6])); cam.location = e; cam.rotation_euler = (l - e).to_track_quat("-Z", "Y").to_euler(); cam.data.lens = v[6]; sc.render.filepath = os.path.join(sys.argv[1], name + ".png"); bpy.ops.render.render(write_still=True)
