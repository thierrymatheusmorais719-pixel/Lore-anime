# Passa a raposa do arquivo .blend do dono do jogo para as malhas do jogo (SeaMeshes/Raposa*) e para o módulo RaposaMovimento.
# A forma, as cores e a animação são as do arquivo. Aqui só se tira peso: menos triângulos no corpo e um fio de pelo mais largo no lugar de vários.
# Cada osso do esqueleto vira uma peça. Toda ação do esqueleto vai junto, com o nome que tem no arquivo.
# uso: python -I tools/fauna/raposa_dono.py arquivo.blend src/ReplicatedStorage/Modules
import base64, os, re, struct, sys, tempfile, time
import bpy
import numpy as np

bpy.ops.wm.open_mainfile(filepath=sys.argv[1], use_scripts=False)
out = sys.argv[2]; t0 = time.time(); sc = bpy.context.scene
C = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0]], float) # Blender -> Roblox (frente = -Z)
rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
names = [b.name for b in rig.data.bones]; slot = {n: i for i, n in enumerate(names)}
clean = lambda n: n.replace(".", "")
meshes = [o for o in bpy.data.objects if o.type == "MESH" and o.parent == rig]
sc.frame_set(1)

# as cores como aparecem no arquivo: o próprio material é gravado em cada ponto
sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 1
for o in bpy.data.objects: o.select_set(False)
def baked(o):
    me = o.data; a = me.color_attributes.new("Gravada", "FLOAT_COLOR", "POINT"); me.color_attributes.active_color = a
    bpy.context.view_layer.objects.active = o; o.select_set(True)
    bpy.ops.object.bake(type="EMIT", target="VERTEX_COLORS"); o.select_set(False)
    c = np.zeros(len(me.vertices) * 4); me.color_attributes["Gravada"].data.foreach_get("color", c); c = np.maximum(c.reshape(-1, 4)[:, :3], 0)
    return seen(c)
def seen(c): # a cor final da imagem no arquivo (mesma exposição e mesmo filtro de cor da cena)
    w = 512; h = -(-len(c) // w); px = np.ones((w * h, 4), np.float32); px[: len(c), :3] = c
    im = bpy.data.images.new("cor", w, h, float_buffer=True); im.colorspace_settings.name = "Linear Rec.709"; im.pixels.foreach_set(px.ravel())
    f = os.path.join(tempfile.gettempdir(), "raposa_cor.png"); st = sc.render.image_settings; st.file_format, st.color_mode, st.color_depth = "PNG", "RGB", "8"
    im.save_render(f, scene=sc); bpy.data.images.remove(im)
    back = bpy.data.images.load(f); back.colorspace_settings.name = "Non-Color"; q = np.empty(w * h * 4, np.float32); back.pixels.foreach_get(q); bpy.data.images.remove(back); os.remove(f)
    q = q.reshape(-1, 4)[: len(c), :3]; top = np.maximum(q.max(1, keepdims=True), 1e-4) # no arquivo a cor já é a final; no jogo a luz ainda escurece: sobe a claridade sem mudar o tom
    return q * np.minimum(1.35, np.maximum(0.98 / top, 1)) * 255

def bones_of(o): # o osso que mais puxa cada ponto
    groups = [slot.get(g.name, 0) for g in o.vertex_groups]; res = np.zeros(len(o.data.vertices), int)
    for v in o.data.vertices:
        if len(v.groups): g = max(v.groups, key=lambda g: g.weight); res[v.index] = groups[g.group]
    return res

LEG = re.compile(r"(Braco|Antebraco|Mao|Coxa|Perna|Tarso|Pe)[DE]$")
def shared(o): # quanto cada osso das patas puxa cada ponto
    groups = [slot.get(g.name, 0) for g in o.vertex_groups]; S = np.zeros((len(o.data.vertices), len(names)), np.float32)
    for v in o.data.vertices:
        for g in v.groups: S[v.index, groups[g.group]] = g.weight
    return S
KEEP = { # os dentes (Presas) vão inteiros, como no arquivo: pedido do dono do jogo
        "Rosto": 0.75, "Mandibula": 0.6, "Presas": 1.0, "Olhos": 0.45}
FUR = 0.36 # parte dos fios que fica
pieces = {}
def add(key, P, N, K, faces):
    if len(faces): pieces.setdefault(key, []).append((P, N, K, faces))
rng = np.random.default_rng(7)
for o in meshes:
    fur = o.name.startswith("Pelo"); me = o.data
    K = baked(o); W = bones_of(o)
    if fur:
        P = np.zeros(len(me.vertices) * 3); me.vertices.foreach_get("co", P); P = P.reshape(-1, 5, 3); K = K.reshape(-1, 5, 3); W = W.reshape(-1, 5)[:, 0]
        pick = np.sort(rng.permutation(len(P))[: int(len(P) * FUR)]); P, K, W = P[pick], K[pick], W[pick]
        f0 = [tuple(f.vertices) for f in me.polygons[:3]]
        a, b, tip = P[:, 0], P[:, 1], P[:, 4]; mid = (a + b) / 2
        a, b = mid + (a - mid) * 1.75, mid + (b - mid) * 1.75; tip = mid + (tip - mid) * 1.08
        n = np.cross(P[:, f0[0][1]] - P[:, f0[0][0]], P[:, f0[0][2]] - P[:, f0[0][0]]); n /= np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]
        n2 = np.cross(b - a, tip - a); turn = (n2 * n).sum(1) < 0
        a[turn], b[turn] = b[turn].copy(), a[turn].copy()
        for k in np.unique(W):
            m = W == k; q = m.sum()
            add("Pelo-" + clean(names[k]), np.stack([a[m], b[m], tip[m]], 1).reshape(-1, 3), np.repeat(n[m], 3, 0), np.stack([K[m][:, 0], K[m][:, 1], K[m][:, 4]], 1).reshape(-1, 3), np.arange(q * 3).reshape(-1, 3))
        continue
    # corpo: menos triângulos, guardando cor e osso de cada ponto
    dup = o.copy(); dup.data = me.copy(); sc.collection.objects.link(dup); dup.modifiers.clear()
    dec = dup.modifiers.new("Leve", "DECIMATE"); dec.ratio = KEEP.get(o.name, 0.5)
    low = dup.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); low.calc_loop_triangles()
    P0 = np.zeros(len(me.vertices) * 3); me.vertices.foreach_get("co", P0); P0 = P0.reshape(-1, 3)
    from mathutils.kdtree import KDTree
    tree = KDTree(len(P0)); [tree.insert(p, i) for i, p in enumerate(P0)]; tree.balance()
    P = np.array([v.co[:] for v in low.vertices]); N = np.array([v.normal[:] for v in low.vertices]); near = np.array([tree.find(p)[1] for p in P])
    pull = shared(o)[near]; K, W = K[near], W[near]; T = np.array([t.vertices[:] for t in low.loop_triangles])
    if o.name not in ("Olhos", "Presas"): # por dentro de cada junta das patas, uma bola de pelo: dobrando muito, aparece corpo e não um buraco
        import bmesh
        ball = bpy.data.meshes.new("Bola"); bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=9, radius=1); bm.to_mesh(ball); bm.free(); ball.calc_loop_triangles()
        B = np.array([v.co[:] for v in ball.vertices]); BT = np.array([t.vertices[:] for t in ball.loop_triangles])
        for n in names:
            b = rig.data.bones[n]
            if not LEG.match(clean(n)) or not b.parent: continue
            at = np.array(b.head_local); far = np.linalg.norm(P - at, axis=1); ring = np.argsort(far)[:60]; size = far[ring].mean()
            if size > 9: continue
            cor = np.array([np.sort(K[np.argsort(np.linalg.norm(P - (at + q * size * 1.35), axis=1))[:40]], 0)[24:36].mean(0) for q in B]) # a cor do pelo que está ao lado
            add(clean(b.parent.name), B * size * .97 + at, B, cor, BT); print("junta", n, round(float(size), 2))
    for k in np.unique(W): # a face da emenda fica nos dois lados: a junta dobra sem abrir buraco
        add("Olhos" if o.name == "Olhos" else ("Dente-" if o.name == "Presas" else "") + clean(names[k]), P, N, K, T[((W[T] == k) | ((pull[T, k] > .1) if LEG.match(clean(names[k])) else False)).any(1)] if o.name != "Olhos" else (T if k == np.unique(W)[0] else T[:0]))
    print(o.name, len(me.polygons), "->", len(T), "%.0fs" % (time.time() - t0), flush=True)

vec = lambda v: "Vector3.new(%.3f, %.3f, %.3f)" % tuple(v)
lines, total = [], 0
def cut(name, V, F): # um módulo do Roblox guarda até 200 mil letras: peça maior vira pedaços ("Parte2-Cabeca")
    if len(V) * 12 + len(F) * 6 < 142000: return [(V, F)]
    order = np.argsort(V[F, 2].mean(1)); half = len(F) // 2; res = []
    for f in (F[order[:half]], F[order[half:]]):
        used, inv = np.unique(f, return_inverse=True); res += cut(name, V[used], inv.reshape(f.shape))
    return res
for name, parts in sorted(pieces.items()):
    V, F, base = [], [], 0
    for P, N, K, T in parts:
        used, inv = np.unique(T, return_inverse=True); inv = inv.reshape(T.shape)
        V.append(np.hstack([P[used] @ C.T, N[used] @ C.T, K[used]])); F.append(inv + base); base += len(used)
    bits = cut(name, np.vstack(V), np.vstack(F)); whole = name
    for bit, (V, F) in enumerate(bits, 1):
     if bit > 1: name = ("Parte%d-" % bit if "-" not in whole else whole.split("-")[0] + "%d-" % bit) + whole.split("-")[-1]
     lo, hi = V[:, :3].min(0), V[:, :3].max(0); hi = np.maximum(hi, lo + 0.05)
     raw = np.zeros(len(V), dtype=[("p", "<u2", 3), ("n", "i1", 3), ("c", "u1", 3)])
     raw["p"] = np.round((V[:, :3] - lo) / (hi - lo) * 65535); raw["n"] = np.round(V[:, 3:6] * 127); raw["c"] = np.clip(V[:, 6:], 0, 255)
     data = struct.pack("<HH", len(V), len(F)) + raw.tobytes() + F.astype("<u2").tobytes(); total += len(F)
     lines.append('\t{ Name = "%s", Min = %s, Max = %s, Color = Color3.fromRGB(%d, %d, %d), Data = "%s" },' % (name, vec(lo), vec(hi), *V[:, 6:].mean(0), base64.b64encode(data).decode()))
folder = os.path.join(out, "SeaMeshes")
for old in os.listdir(folder):
    if re.fullmatch(r"Raposa\d+\.luau", old): os.remove(os.path.join(folder, old))
pages = [[]]
for line in sorted(lines, key=len, reverse=True):
    assert len(line) < 199000, (line[:40], len(line))
    page = next((p for p in pages if sum(map(len, p)) + len(line) < 190000), None)
    if page is None: page = []; pages.append(page)
    page.append(line)
HEAD = "--!strict\n-- %s (ModuleScript) — ReplicatedStorage > Modules%s\n-- %s, feita por tools/fauna/raposa_dono.py a partir do arquivo .blend enviado pelo dono do jogo. Não edite à mão.\n\n"
for i, page in enumerate(pages, 1):
    open(os.path.join(folder, "Raposa%d.luau" % i), "w", encoding="utf-8").write(HEAD % ("Raposa%d" % i, " > SeaMeshes", "Malha 3D pintada") + "return {\n%s\n}\n" % "\n".join(page))
print(len(lines), "peças,", total, "triângulos,", len(pages), "módulos,", sum(map(len, lines)) // 1024, "KB")

# o movimento: lugar e giro de cada osso em relação ao corpo parado do arquivo, 8 vezes por segundo
rest = [np.array(b.matrix_local) for b in rig.data.bones]; C4 = np.eye(4); C4[:3, :3] = C
from mathutils import Matrix
fps, clips = sc.render.fps, []
for act in bpy.data.actions:
    if not (act == rig.animation_data.action or any('pose.bones' in c.data_path for l in getattr(act, "layers", []) for s in l.strips for b in s.channelbags for c in b.fcurves)): continue
    rig.animation_data.action = act; a, b = act.frame_range; step = fps / 8; count = max(1, int(round((b - a) / step))); raw = bytearray()
    for i in range(count):
        f = a + (b - a) * i / count; sc.frame_set(int(f), subframe=f % 1)
        for n, r in zip(names, rest):
            m = Matrix(C4 @ np.array(rig.pose.bones[n].matrix) @ np.linalg.inv(r) @ C4.T); q = m.to_quaternion(); p = m.to_translation()
            raw += struct.pack("<7h", *[int(np.clip(round(x * 200), -32767, 32767)) for x in p], *[int(round(x * 32767)) for x in (q.x, q.y, q.z, q.w)])
    clips.append('\t{ Name = "%s", Time = %.3f, Frames = %d, Data = "%s" },' % (act.name, (b - a) / fps, count, base64.b64encode(bytes(raw)).decode()))
    print("ação", act.name, count, "quadros")
joints = ["\t%s = %s," % (clean(b.name), vec(C @ np.array(b.head_local))) for b in rig.data.bones] + ["\t%sPonta = %s," % (clean(b.name), vec(C @ np.array(b.tail_local))) for b in rig.data.bones if b.name.endswith("_5")]
open(os.path.join(out, "RaposaMovimento.luau"), "w", encoding="utf-8").write(HEAD % ("RaposaMovimento", "", "Animação da raposa") + "local Movimento = {}\nMovimento.Bones = { %s }\nMovimento.Joints = {\n%s\n} :: { [string]: Vector3 }\nMovimento.Clips = {\n%s\n}\nreturn Movimento\n" % (", ".join('"%s"' % clean(n) for n in names), "\n".join(joints), "\n".join(clips)))
print("vista", sc.view_settings.view_transform, "%.0fs" % (time.time() - t0))
