"""Estúdio das thumbnails: monta no Blender os modelos REAIS do jogo (exportados pelo simulador em tools/preview/data), com pose, rosto e luz de cinema.
Só entra o que existe no jogo. Coordenadas sempre as do Roblox (Y para cima; o personagem olha para -Z)."""
import base64, json, math, os, struct, sys
import bpy, numpy as np
from mathutils import Matrix, Vector, Euler
HERE = os.path.dirname(os.path.abspath(__file__)); DATA = os.path.join(HERE, "..", "preview", "data"); TMP = os.environ.get("THUMB_TMP", "/tmp/thumbs"); os.makedirs(TMP, exist_ok=True)
sys.path.insert(0, HERE); import rostos
R2B = Matrix.Rotation(math.radians(90), 4, "X") # Roblox -> Blender
rng = np.random.default_rng(5)

def reset(samples=48, res=(1920, 1080), scale=100):
    bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; sc.render.engine = "CYCLES"; c = sc.cycles; c.device = "CPU"; c.samples = samples
    c.use_adaptive_sampling = True; c.adaptive_threshold = .03; c.use_denoising = True; c.denoiser = "OPENIMAGEDENOISE"; c.max_bounces = 5; c.diffuse_bounces = 2; c.glossy_bounces = 2; c.transparent_max_bounces = 24; c.transmission_bounces = 2
    c.caustics_reflective = c.caustics_refractive = False; c.sample_clamp_indirect = 4
    sc.render.resolution_x, sc.render.resolution_y = res; sc.render.resolution_percentage = scale; sc.render.threads_mode = "FIXED"; sc.render.threads = 4; sc.view_settings.view_transform = "Standard"
    bpy.context.view_layer.use_pass_z = True; sc.render.image_settings.media_type = "MULTI_LAYER_IMAGE"; MATS.clear(); return sc

# ------------------------------------------------------------------ geometria
def srgb(c): c = np.asarray(c, float) / 255; return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
def rbox(size, r, seg): # caixa com cantos arredondados de raio fixo
    h = np.array(size) / 2; r = min(r, h.min() * .98); a = np.linspace(0, math.pi / 2, seg + 1); V, F = [], []
    ax = [np.concatenate([-np.ones(seg + 1), np.ones(seg + 1)])] ; t = np.concatenate([-np.tan(a[::-1] / 2 * 1.0) if False else np.linspace(-1, 0, seg + 1), np.linspace(0, 1, seg + 1)]); s = np.concatenate([-np.ones(seg + 1), np.ones(seg + 1)]); n = len(t)
    for k in range(3):
        for sg in (-1, 1):
            base = len(V)
            for i in range(n):
                for j in range(n):
                    d = np.zeros(3); c = np.zeros(3); u, v = (k + 1) % 3, (k + 2) % 3; d[k] = sg; d[u], d[v] = math.tan(t[i] * math.pi / 4), math.tan(t[j] * math.pi / 4); c[k] = sg; c[u], c[v] = s[i], s[j]
                    V.append(c * (h - r) + d / np.linalg.norm(d) * r)
            for i in range(n - 1):
                for j in range(n - 1): q = [base + i * n + j, base + (i + 1) * n + j, base + (i + 1) * n + j + 1, base + i * n + j + 1]; F.append(q if sg > 0 else q[::-1])
    return np.array(V), F
def cyl(h, r, n=40, bev=.03): # eixo X
    bev = min(bev, h * .3, r * .3); prof = [(-h / 2, r - bev), (-h / 2 + bev, r), (h / 2 - bev, r), (h / 2, r - bev)]; V = [(x, q * math.cos(2 * math.pi * i / n), q * math.sin(2 * math.pi * i / n)) for x, q in prof for i in range(n)]
    F = [[a * n + i, a * n + (i + 1) % n, (a + 1) * n + (i + 1) % n, (a + 1) * n + i][::-1] for a in range(3) for i in range(n)]; F += [list(range(n))[::-1] , [3 * n + i for i in range(n)]]; return np.array(V), F
def sphere(n=24, m=14):
    V = [(math.sin(math.pi * j / m) * math.cos(2 * math.pi * i / n) / 2, math.cos(math.pi * j / m) / 2, math.sin(math.pi * j / m) * math.sin(2 * math.pi * i / n) / 2) for j in range(m + 1) for i in range(n)]
    return np.array(V), [[j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i] for j in range(m) for i in range(n)]
def head(w=1.2, h=1.2, n=48): # cabeça clássica: cilindro com as bordas bem redondas
    r = w / 2; b = r * .52; prof = [(0, -h / 2)] + [(r - b + b * math.sin(a), -h / 2 + b - b * math.cos(a)) for a in np.linspace(0, math.pi / 2, 9)] + [(r - b + b * math.cos(a), h / 2 - b + b * math.sin(a)) for a in np.linspace(0, math.pi / 2, 9)] + [(0, h / 2)]
    V = [(q * math.cos(2 * math.pi * i / n), y, q * math.sin(2 * math.pi * i / n)) for q, y in prof for i in range(n)]; return np.array(V), [[a * n + i, (a + 1) * n + i, (a + 1) * n + (i + 1) % n, a * n + (i + 1) % n] for a in range(len(prof) - 1) for i in range(n)]
WEDGE = (np.array([[-.5,-.5,-.5],[-.5,-.5,.5],[-.5,.5,.5],[.5,-.5,-.5],[.5,-.5,.5],[.5,.5,.5]]), [[0,1,2],[3,5,4],[0,3,4,1],[1,4,5,2],[0,2,5,3]])
CORNER = (np.array([[-.5,-.5,-.5],[.5,-.5,-.5],[.5,-.5,.5],[-.5,-.5,.5],[.5,.5,-.5]]), [[0,1,2,3],[0,4,1],[1,4,2],[2,4,3],[3,4,0]])
_sea = None; _dec = {}
def painted(key):
    global _sea
    if _sea is None: _sea = {**json.load(open(DATA + "/sea.json")), **json.load(open(DATA + "/cars.json"))}
    if key not in _dec:
        raw = base64.b64decode(_sea[key]); n, f = struct.unpack_from("<HH", raw); car = key.startswith("Mesh"); st = 9 if car else 12; v = np.frombuffer(raw, np.uint8, n * st, 4).reshape(n, st)
        pos = v[:, :6].copy().view("<u2").reshape(n, 3) / 65535 - .5; col = None if car else srgb(v[:, 9:12]); idx = np.frombuffer(raw, "<u2", f * 3, 4 + n * st).reshape(f, 3); _dec[key] = pos, idx.tolist(), col
    return _dec[key]

# ------------------------------------------------------------------ materiais
MATS = {}
def material(kind, t=0., glow=2.2, tint=None, lit=None):
    key = (kind, round(t, 2), glow, tint, lit)
    if key in MATS: return MATS[key]
    m = bpy.data.materials.new(kind); m.use_nodes = True; nt = m.node_tree; N, L = nt.nodes, nt.links; b = next(n for n in N if n.type == "BSDF_PRINCIPLED"); at = N.new("ShaderNodeVertexColor"); at.layer_name = "Col"; col = at.outputs[0]
    if tint: mx = N.new("ShaderNodeMix"); mx.data_type = "RGBA"; mx.blend_type = "MULTIPLY"; mx.inputs[0].default_value = 1; L.new(col, mx.inputs[6]); mx.inputs[7].default_value = (*tint, 1); col = mx.outputs[2]
    rough = {"Metal": .28, "Marble": .3, "SmoothPlastic": .32, "Plastic": .35, "Fabric": .62, "Glass": .1, "Pele": .42, "Bicho": .38}.get(kind, .8); b.inputs["Roughness"].default_value = rough
    if kind in ("Neon", "ForceField"):
        L.new(col, b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = glow; b.inputs["Base Color"].default_value = (0, 0, 0, 1)
    else:
        scale, amt, bump = {"Grass": (.9, .5, .5), "LeafyGrass": (1.2, .5, .5), "Slate": (.6, .45, .5), "Rock": (.35, .5, .6), "Basalt": (.5, .4, .5), "Ground": (.5, .4, .4), "Wood": (1.5, .3, .15), "WoodPlanks": (1.5, .35, .2), "Fabric": (9, .1, .06), "Bicho": (1.2, .16, .12), "Cobblestone": (1.2, .4, .5), "Concrete": (.5, .2, .1)}.get(kind, (3, .06, .02))
        tc = N.new("ShaderNodeNewGeometry"); no = N.new("ShaderNodeTexNoise"); no.inputs["Scale"].default_value = scale; no.inputs["Detail"].default_value = 5; L.new(tc.outputs["Position"], no.inputs["Vector"])
        mr = N.new("ShaderNodeMapRange"); mr.inputs[1].default_value = .3; mr.inputs[2].default_value = .7; mr.inputs[3].default_value = 1 - amt; mr.inputs[4].default_value = 1 + amt * .5; L.new(no.outputs[0], mr.inputs[0])
        hs = N.new("ShaderNodeHueSaturation"); L.new(col, hs.inputs["Color"]); L.new(mr.outputs[0], hs.inputs["Value"]); L.new(hs.outputs[0], b.inputs["Base Color"]); bp = N.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = bump; bp.inputs["Distance"].default_value = .15; L.new(no.outputs[0], bp.inputs["Height"]); L.new(bp.outputs[0], b.inputs["Normal"])
        if kind == "Metal": b.inputs["Metallic"].default_value = .7
        if kind == "Pele": b.inputs["Subsurface Weight"].default_value = .12; b.inputs["Subsurface Radius"].default_value = (.3, .12, .08)
        if lit: L.new(col, b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = lit
        if kind == "Energia": # corpo do gigante: brilha nas bordas, como o contorno do jogo
            lw = N.new("ShaderNodeLayerWeight"); lw.inputs[0].default_value = .35; mm = N.new("ShaderNodeMath"); mm.operation = "MULTIPLY_ADD"; mm.inputs[1].default_value = glow; mm.inputs[2].default_value = .28; L.new(lw.outputs["Facing"], mm.inputs[0]); L.new(col, b.inputs["Emission Color"]); L.new(mm.outputs[0], b.inputs["Emission Strength"])
    if t > .02: b.inputs["Alpha"].default_value = 1 - t
    MATS[key] = m; return m

def mesh(name, V, F, C, mat, smooth=True):
    me = bpy.data.meshes.new(name); lens = np.fromiter((len(f) for f in F), int, len(F)); loops = np.concatenate([np.asarray(f, int) for f in F]) if len(F) else np.zeros(0, int)
    me.vertices.add(len(V)); me.vertices.foreach_set("co", np.asarray(V, np.float32).ravel()); me.loops.add(len(loops)); me.loops.foreach_set("vertex_index", loops); me.polygons.add(len(lens)); st = np.concatenate([[0], np.cumsum(lens)[:-1]]); me.polygons.foreach_set("loop_start", st)
    if smooth: me.polygons.foreach_set("use_smooth", np.ones(len(lens), bool))
    me.update(calc_edges=True); a = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT"); a.data.foreach_set("color", np.c_[C, np.ones(len(C))].astype(np.float32).ravel())
    ob = bpy.data.objects.new(name, me); me.materials.append(mat); bpy.context.collection.objects.link(ob)
    if smooth: me.set_sharp_from_angle(angle=math.radians(38))
    return ob

CUBE = rbox((1, 1, 1), 1e-6, 1); CUBE = (np.array([[x, y, z] for x in (-.5, .5) for y in (-.5, .5) for z in (-.5, .5)]), [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]); ROD = cyl(1, .5, 14, .001); EGG = sphere(14, 8)
def shape(p):
    if p.get("longe"): # cenário ao fundo: formas simples
        z = np.array(p["z"], float)
        if p["s"] in ("Block", "Rounded"): return CUBE[0] * z, CUBE[1], None
        if p["s"] == "Cylinder": d = min(z[1], z[2]); return ROD[0] * np.array([z[0], d, d]), ROD[1], None
        if p["s"] == "Ellipsoid": return EGG[0] * z, EGG[1], None
    s, z = p["s"], p["z"]; col = None
    if s.startswith(("Sea:", "Mesh:")): V, F, col = painted(s); V = V * np.array(z)
    elif s == "Head": V, F = head(z[0], z[1])
    elif s == "Rounded": V, F = rbox(z, .13, 3)
    elif s == "Ball": V, F = sphere(); V = V * min(z)
    elif s == "Ellipsoid": V, F = sphere(); V = V * np.array(z)
    elif s == "Cylinder": V, F = cyl(z[0], min(z[1], z[2]) / 2)
    elif s in ("Wedge", "CornerWedge"): V, F = WEDGE if s == "Wedge" else CORNER; V = V * np.array(z)
    else: V, F = rbox(z, min(.05, min(z) * .2), 1)
    return V, F, col

def build(parts, name="cena", at=Matrix(), glow=2.2, scale=None, energia=False, lit=None, tint=None):
    """Junta as peças num objeto por material. `at` = onde pôr (matriz no espaço do Roblox)."""
    groups = {}
    for p in parts:
        M = p.get("M") or Matrix(((p["r"][0], p["r"][1], p["r"][2], p["p"][0]), (p["r"][3], p["r"][4], p["r"][5], p["p"][1]), (p["r"][6], p["r"][7], p["r"][8], p["p"][2]), (0, 0, 0, 1)))
        V, F, col = shape(p); W = np.array(R2B @ at @ M); V = V @ W[:3, :3].T + W[:3, 3]; m = p["m"]
        if col is None or m == "Neon" and not p["s"].startswith("Sea:Energia"): col = np.tile(srgb(p["c"]), (len(V), 1))
        elif m != "Neon":
            col = col * srgb(p["c"]) # como no Roblox: a cor da peça multiplica a pintura
            m = p["m"] if p["s"].startswith("Sea:Lutas") else "Energia" if energia else p.get("mm") or "Bicho"
        if p["s"] == "Head": m = "Pele"
        g = groups.setdefault((m, p["t"]), [[], [], [], 0]); g[0].append(V); g[1].extend([[i + g[3] for i in f] for f in F]); g[2].append(col); g[3] += len(V)
    return [mesh(f"{name}_{m}", np.concatenate(g[0]), g[1], np.concatenate(g[2]), material(m, t, glow, tint, lit if m not in ("Neon",) else None)) for (m, t), g in groups.items()]
def stage(name, origin, yaw=0, radius=300, near=45, skip=None, glow=2.2, terrain=True, tint=None, **k):
    """Cenário real do jogo em volta de `origin`, virado de modo que `origin` seja o (0,0,0) do palco."""
    d = scene(name); o = np.array(origin, float); at = rot(0, yaw, 0) @ Matrix.Translation(-Vector(origin)); out = []
    for p in d["parts"]:
        e = np.linalg.norm(np.array(p["p"]) - o)
        if e > radius + max(p["z"]) / 2 or p["t"] > .9 or skip and skip(p, np.array(p["p"]) - o): continue
        out.append({**p, "longe": e > near, "mm": "LeafyGrass" if p["s"].startswith(("Sea:Folhagem", "Sea:Mata")) else None})
    obs = build(out, name, at, glow=glow, tint=tint, **k)
    for t in d.get("terrain") or [] if terrain else []:
        n = t["n"]; h = np.array(t["h"], float); i, j = np.meshgrid(np.arange(n), np.arange(n)); V = np.c_[t["x"] + i.ravel() * t["step"], h, t["z"] + j.ravel() * t["step"]]; ok = h > -9000; a = (np.arange(n - 1)[:, None] * n + np.arange(n - 1)[None]).ravel(); q = np.c_[a, a + n, a + n + 1, a + 1]; q = q[ok[q].all(1)]; V[~ok, 1] = 0; W = np.array(R2B @ at)
        mesh("relevo", V @ W[:3, :3].T + W[:3, 3], q.tolist(), srgb(np.array(d["mats"])[np.array(t["m"])]), material("Grass", tint=tint))
    return d, at
def movers(name, keep, at, frame=-1): # bichos do mar: peças que se movem, no quadro pedido
    w = scene(name)["waves"]; f = w["frames"][frame]; a = f["m"]; out = []
    for i in range(0, len(a), 16):
        m = w["movers"][a[i]]; x = a[i + 1:i + 16]
        if keep(m["s"]): out.append({**m, "z": x[:3], "p": x[3:6], "r": x[6:]})
    return out, f
def ocean(level, size=900, res=10, height=3., deep=(.004, .03, .06), foam=.35, seed=3, wind=14, t=2., spec=.35):
    bpy.ops.mesh.primitive_plane_add(); ob = bpy.context.object; o = ob.modifiers.new("o", "OCEAN"); o.geometry_mode = "GENERATE"; o.repeat_x = o.repeat_y = 3; o.spatial_size = int(size / 3); o.resolution = o.viewport_resolution = res; o.wave_scale = height; o.wind_velocity = wind; o.choppiness = 1.1; o.wave_scale_min = .1; o.random_seed = seed; o.time = t; o.use_foam = True; o.foam_coverage = foam; o.foam_layer_name = "espuma"
    ob.location = (0, 0, level); m = bpy.data.materials.new("mar"); m.use_nodes = True; N, L = m.node_tree.nodes, m.node_tree.links; b = next(n for n in N if n.type == "BSDF_PRINCIPLED"); at = N.new("ShaderNodeVertexColor"); at.layer_name = "espuma"; no = N.new("ShaderNodeTexNoise"); no.inputs["Scale"].default_value = .8; no.inputs["Detail"].default_value = 8; ge = N.new("ShaderNodeNewGeometry"); L.new(ge.outputs["Position"], no.inputs["Vector"])
    mu = N.new("ShaderNodeMath"); mu.operation = "MULTIPLY"; L.new(at.outputs[0], mu.inputs[0]); L.new(no.outputs[0], mu.inputs[1]); ra = N.new("ShaderNodeValToRGB"); ra.color_ramp.elements[0].position = .6; ra.color_ramp.elements[1].position = 1.; ra.color_ramp.elements[0].color = (*deep, 1); ra.color_ramp.elements[1].color = (.75, .85, .9, 1); L.new(mu.outputs[0], ra.inputs[0]); L.new(ra.outputs[0], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = .22; b.inputs["Specular IOR Level"].default_value = spec; bp = N.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = .35; n2 = N.new("ShaderNodeTexNoise"); n2.inputs["Scale"].default_value = 1.6; n2.inputs["Detail"].default_value = 6; L.new(ge.outputs["Position"], n2.inputs["Vector"]); L.new(n2.outputs[0], bp.inputs["Height"]); L.new(bp.outputs[0], b.inputs["Normal"]); ob.data.materials.append(m)
    for p in ob.data.polygons: p.use_smooth = True
    return ob
def scene(name): return json.load(open(f"{DATA}/scene_{name}.json"))

# ------------------------------------------------------------------ personagens
def rot(x=0, y=0, z=0): return Euler((math.radians(x), math.radians(y), math.radians(z)), "YXZ").to_matrix().to_4x4()
def T(x, y, z): return Matrix.Translation((x, y, z))
def rest_parts(source): # lutador parado, com cada peça presa ao membro dela
    parts = [p for p in scene(source)["parts"] if max(p["z"]) < 30 and abs(p["p"][0]) < 4.5 and abs(p["p"][2]) < 3.5 and not (p["m"] == "Slate" and p["c"] == [88, 92, 90])]; mat = lambda p: Matrix(((*p["r"][0:3], p["p"][0]), (*p["r"][3:6], p["p"][1]), (*p["r"][6:9], p["p"][2]), (0, 0, 0, 1)))
    body = parts[:10]; torso, hd, ra, _, la, _, rl, _, ll, _ = body; frames = {"torso": mat(torso), "head": mat(hd)}
    for k, p in (("ra", ra), ("la", la), ("rl", rl), ("ll", ll)): frames[k] = mat(p) @ T(0, .29 - 1, 0) # centro do membro: caixa 1x2x1
    half = {"torso": (1, 1, .5), "head": (.6, .6, .6)}; out = {k: [] for k in frames}
    for i, p in enumerate(parts):
        M = mat(p); c = M.translation
        if i < 10: k = ("torso", "head", "ra", "ra", "la", "la", "rl", "rl", "ll", "ll")[i]
        elif c.y > 3.95 and abs(c.x) < 1.25 and c.z < .62: k = "head"
        elif c.z > .42 and c.y > 1.7: k = "torso"
        else:
            def far(f): q = frames[f].inverted() @ c; h = half.get(f, (.5, 1, .5)); return sum(max(0, abs(q[j]) - h[j]) ** 2 for j in range(3)) + (0 if (frames[f].to_3x3().inverted() @ M.to_3x3()).to_euler().to_quaternion().angle < .05 else .02)
            k = min((f for f in frames if f != "head"), key=far)
        out[k].append({**p, "L": frames[k].inverted() @ M})
    return out
JOINT = {"ra": ((1, .5, 0), (-.5, .5, 0)), "la": ((-1, .5, 0), (.5, .5, 0)), "rl": ((.5, -1, 0), (0, 1, 0)), "ll": ((-.5, -1, 0), (0, 1, 0)), "head": ((0, 1, 0), (0, -.6, 0))}
def hero(source, at, pose, face=None, scale=1, glow=2.2, drop=None, extra=None):
    """pose: graus por membro (x = frente/trás, y = giro, z = abre). Braço direito em +X. Devolve onde ficou cada membro."""
    limbs = rest_parts(source); root = at @ Matrix.Scale(scale, 4) @ rot(*pose.get("torso", (0, 0, 0))); W = {"torso": root}
    for k, (a, b) in JOINT.items(): W[k] = root @ T(*a) @ rot(*pose.get(k, (0, 0, 0))) @ T(-b[0], -b[1], -b[2])
    parts = [{**p, "M": W[k] @ p["L"]} for k, ps in limbs.items() for p in ps if not (drop and drop(k, p))]
    obs = build(parts, source, glow=glow)
    if face: obs.append(put_face(W["head"], face, source))
    return W
def put_face(H, spec, name):
    path = f"{TMP}/rosto_{name}_{abs(hash(str(sorted(spec.items()))))}.png"; rostos.face(path, **spec); n, m = 32, 24; r, b, h = .6, .6 * .52, .6; V, UV, F = [], [], []
    for j in range(m + 1):
        y = -.56 + 1.12 * j / m; a = abs(y); q = r if a < h - b else r - b + math.sqrt(max(0, b * b - (a - h + b) ** 2))
        for i in range(n + 1): u = i / n; an = math.radians((u - .5) * 96); V.append((-math.sin(an) * (q + .012), y, -math.cos(an) * (q + .012))); UV.append((u, j / m))
    F = [[j * (n + 1) + i, j * (n + 1) + i + 1, (j + 1) * (n + 1) + i + 1, (j + 1) * (n + 1) + i] for j in range(m) for i in range(n)]; W = np.array(R2B @ H); V = np.array(V) @ W[:3, :3].T + W[:3, 3]
    return textured("rosto", V, F, UV, path, emit=.12)
def textured(name, V, F, UV, path, emit=None, color=None, power=1., alpha=1.):
    """emit=None: luz pura (efeito). Com número: superfície normal que brilha só isso."""
    mt = bpy.data.materials.new(name); mt.use_nodes = True; N, L = mt.node_tree.nodes, mt.node_tree.links; b = next(n for n in N if n.type == "BSDF_PRINCIPLED"); im = N.new("ShaderNodeTexImage"); im.image = bpy.data.images.load(path, check_existing=True); im.extension = "CLIP"
    col = im.outputs[0]
    if color: mx = N.new("ShaderNodeMix"); mx.data_type = "RGBA"; mx.blend_type = "MULTIPLY"; mx.inputs[0].default_value = 1; L.new(col, mx.inputs[6]); mx.inputs[7].default_value = (*color, 1); col = mx.outputs[2]
    if emit is not None: L.new(col, b.inputs["Base Color"]); b.inputs["Roughness"].default_value = .4; L.new(col, b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = emit
    else: b.inputs["Base Color"].default_value = (0, 0, 0, 1); b.inputs["Specular IOR Level"].default_value = 0; L.new(col, b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = power
    ma = N.new("ShaderNodeMath"); ma.operation = "MULTIPLY"; ma.inputs[1].default_value = alpha; L.new(im.outputs[1], ma.inputs[0]); L.new(ma.outputs[0], b.inputs["Alpha"])
    ob = mesh(name, V, F, np.ones((len(V), 3)), mt); uv = ob.data.uv_layers.new(); idx = np.zeros(len(ob.data.loops), int); ob.data.loops.foreach_get("vertex_index", idx); uv.data.foreach_set("uv", np.array(UV, np.float32)[idx].ravel()); ob.visible_shadow = emit is not None and False; return ob

# ------------------------------------------------------------------ câmera e luz
def camera(pos, look, fov=50, roll=0, focus=None, fstop=None): # fov vertical, como no Roblox
    cam = bpy.data.cameras.new("cam"); ob = bpy.data.objects.new("cam", cam); bpy.context.collection.objects.link(ob); p, l = R2B @ Vector(pos), R2B @ Vector(look); ob.matrix_world = Matrix.Translation(p) @ (l - p).to_track_quat("-Z", "Y").to_matrix().to_4x4() @ Matrix.Rotation(math.radians(roll), 4, "Z")
    cam.sensor_fit = "VERTICAL"; cam.angle = math.radians(fov); cam.clip_end = 9000
    if fstop: cam.dof.use_dof = True; cam.dof.focus_distance = (R2B @ Vector(focus or look) - p).length; cam.dof.aperture_fstop = fstop
    bpy.context.scene.camera = ob; return ob
def light(kind, pos, look, power, color=(1, 1, 1), size=4, spot=60):
    d = bpy.data.lights.new(kind, kind); d.energy = power; d.color = color; ob = bpy.data.objects.new(kind, d); bpy.context.collection.objects.link(ob); p = R2B @ Vector(pos); ob.matrix_world = Matrix.Translation(p) @ (R2B @ Vector(look) - p).to_track_quat("-Z", "Y").to_matrix().to_4x4()
    if kind == "AREA": d.size = size
    elif kind == "SUN": d.angle = math.radians(size)
    else: d.shadow_soft_size = size
    if kind == "SPOT": d.spot_size = math.radians(spot)
    return ob
def sky(top, mid, low, strength=1., img=None):
    w = bpy.data.worlds.new("ceu"); bpy.context.scene.world = w; w.use_nodes = True; N, L = w.node_tree.nodes, w.node_tree.links; bg = next(n for n in N if n.type == "BACKGROUND"); tc = N.new("ShaderNodeTexCoord"); sp = N.new("ShaderNodeSeparateXYZ"); L.new(tc.outputs["Generated"], sp.inputs[0]); r = N.new("ShaderNodeValToRGB"); L.new(sp.outputs[2], r.inputs[0])
    e = r.color_ramp.elements; e[0].position = 0; e[0].color = (*low, 1); e[1].position = .75; e[1].color = (*top, 1); k = e.new(.2); k.color = (*mid, 1)
    L.new(r.outputs[0], bg.inputs[0]); bg.inputs[1].default_value = strength

# ------------------------------------------------------------------ efeitos
def glowmat(color, power, fade=False):
    m = bpy.data.materials.new("luz"); m.use_nodes = True; N, L = m.node_tree.nodes, m.node_tree.links; b = next(n for n in N if n.type == "BSDF_PRINCIPLED"); b.inputs["Base Color"].default_value = (0, 0, 0, 1); b.inputs["Specular IOR Level"].default_value = 0; b.inputs["Emission Color"].default_value = (*color, 1); b.inputs["Emission Strength"].default_value = power
    if fade: at = N.new("ShaderNodeVertexColor"); at.layer_name = "Col"; L.new(at.outputs[0], b.inputs["Alpha"]) # o cinza do vértice é a opacidade
    return m
def tube(points, r, color, power=8): # fio de luz (raio, corrente)
    cu = bpy.data.curves.new("fio", "CURVE"); cu.dimensions = "3D"; cu.bevel_depth = 1; cu.bevel_resolution = 2; s = cu.splines.new("POLY"); s.points.add(len(points) - 1)
    for i, p in enumerate(points): s.points[i].co = (*(R2B @ Vector(p)), 1); s.points[i].radius = r * (math.sin(math.pi * min(1, .12 + .88 * (1 - i / (len(points) - 1)))) ** .5 if len(points) > 2 else 1)
    ob = bpy.data.objects.new("fio", cu); cu.materials.append(glowmat(color, power)); bpy.context.collection.objects.link(ob); ob.visible_shadow = False; return ob
def bolt(a, b, color, r=.06, jag=.18, n=14, power=9, forks=2):
    a, b = np.array(a, float), np.array(b, float); L = np.linalg.norm(b - a); P = [a + (b - a) * i / n + (rng.normal(0, jag * L / n * 1.6, 3) if 0 < i < n else 0) for i in range(n + 1)]; tube(P, r, color, power)
    for _ in range(forks): i = rng.integers(3, n - 2); bolt(P[i], P[i] + (b - a) * .3 + rng.normal(0, L * .16, 3), color, r * .55, jag, 7, power, 0)
def ribbon(points, widths, up, color, power, inner=None): # risco de golpe: some no começo e no fim
    V, C, F = [], [], []; n = len(points)
    for i, p in enumerate(points): t = i / (n - 1); w = widths(t); u = Vector(up(t) if callable(up) else up); a = min(1, t * 1.6) * (1 if t < .93 else (1 - t) / .07); V += [R2B @ (Vector(p) - u * w), R2B @ Vector(p), R2B @ (Vector(p) + u * w * .25)]; C += [[0] * 3, [a * .85] * 3, [a] * 3]
    for i in range(n - 1): o = i * 3; F += [[o, o + 1, o + 4, o + 3], [o + 1, o + 2, o + 5, o + 4]]
    ob = mesh("risco", np.array(V), F, np.array(C), glowmat(color, power, True)); ob.visible_shadow = False; return ob
def billboard(path, pos, size, color=None, power=1., roll=0, rect=(0, 0, 1, 1), alpha=1., cam=None):
    cam = cam or bpy.context.scene.camera; q = cam.matrix_world.to_3x3(); c = R2B @ Vector(pos); a = math.radians(roll); x, y = q @ Vector((math.cos(a), math.sin(a), 0)), q @ Vector((-math.sin(a), math.cos(a), 0)); w, h = size
    V = [c - x * w / 2 - y * h / 2, c + x * w / 2 - y * h / 2, c + x * w / 2 + y * h / 2, c - x * w / 2 + y * h / 2]; u0, v0, u1, v1 = rect; ob = textured("placa", np.array(V), [[0, 1, 2, 3]], [(u0, v0), (u1, v0), (u1, v1), (u0, v1)], path, None, color, power, alpha); ob.visible_shadow = False; return ob
def rocks(n, area, size, color=(88, 92, 90), m="Slate"):
    out = []
    for _ in range(n): c = [rng.uniform(*area[i]) for i in range(3)]; s = rng.uniform(*size); M = T(*c) @ rot(*rng.uniform(0, 360, 3)); out.append({"s": "Wedge" if rng.random() < .4 else "Block", "z": [s * rng.uniform(.7, 1.6), s, s * rng.uniform(.7, 1.2)], "M": M, "c": color, "m": m, "t": 0})
    return build(out, "pedras")

def render(path): # guarda a imagem em luz linear e a profundidade; o acabamento é em acabar.py
    sc = bpy.context.scene; st = sc.render.image_settings; st.file_format = "OPEN_EXR_MULTILAYER" ; st.color_depth = "16"; st.exr_codec = "ZIP"; sc.render.filepath = path; bpy.ops.render.render(write_still=True)
