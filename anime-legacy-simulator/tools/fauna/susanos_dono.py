# Passa os três guardiões dos arquivos .blend do dono do jogo (Kakashi, Shisui e Ituchi) para as malhas do jogo (SeaMeshes/Guardiao<Nome>*).
# A forma, a pose e as cores são as do arquivo; aqui só se tira peso e se separa cada parte que mexe (cabeça, braços, asas, portas do peito).
# uso: python -I tools/fauna/susanos_dono.py Kakashi|Shisui|Ituchi arquivo.blend src/ReplicatedStorage/Modules/SeaMeshes
import base64, os, re, struct, sys, tempfile, time
import bpy
import numpy as np

who, path, folder = sys.argv[1:4]; t0 = time.time()
bpy.ops.wm.open_mainfile(filepath=path, use_scripts=False); sc = bpy.context.scene
C = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0]], float) # Blender -> Roblox (frente = -Z)
plain = lambda o: re.sub(r"[ .\d]+$", "", o.name)
def above(o): # nomes de todos os pais
    r = []
    while o.parent: o = o.parent; r.append(o.name)
    return r
def middle(o): b = np.array([list(o.matrix_world @ __import__("mathutils").Vector(p)) for p in o.bound_box]); return (b.min(0) + b.max(0)) / 2

WING = ("Pena longa", "Filete", "Filete posterior", "Membrana", "Arco", "Crista da asa", "Base da asa", "Ligamento")
FACE = ("Máscara contínua", "Arco de fogo", "Arco inferior", "Cavidade orbital", "Dente", "Espiral da coroa", "Mandíbula", "Narina", "Nasal", "Olho de chakra", "Osso nasal", "Relevo da coroa", "Veio de chakra", "Vinco da testa", "Zigomático")
HAND, THIGH = ("Palma", "Polegar"), ("Calça • tecido",)
def kakashi(o, n, up, c): # todas as juntas do corpo; as asas são cortadas em três depois (WINGCUT)
    side = "D" if c[0] < 0 else "E"
    if n in WING: return "Asa" + side
    if up:
        side = up[0][-1]
        if up[0].startswith("Ombreira") or n in ("Manga", "Punho"): return "Braco" + side
        return "Dedos" + side if n == "Dedo" else "Mao" + side if n in HAND else "Antebraco" + side
    if n in THIGH: return "Coxa" + side
    if n == "Greva" or n == "Friso" and .62 < c[2] < 2.36: return "Perna" + side
    if n == "Bota" or n == "Friso" and c[2] <= .62: return "Pe" + side
    if n == "Friso" and c[2] < 4.3 and abs(c[0]) > .25 and o.name and c[2] < 3.8: return "Coxa" + side
    if c[2] > 9.25 and not n.startswith("Manto") and n != "Armadura": return "Cabeca"
    return "Tronco" if c[2] > 6.35 or n == "Quimono" else "Corpo"
def shisui(o, n, up, c): # ombro, cotovelo, mão e dedos soltos; a armadura é cortada na cintura depois (WAIST)
    if n == "Agulha de chakra": return "Agulhas"
    if up: return "PortaD" if up[0] == "Dobradiça" else "PortaE"
    if n == "Faísca": return "Faisca"
    if n in FACE: return "Cabeca"
    side = "D" if c[0] < 0 else "E"; x = abs(c[0])
    if n in ("Lança", "Espiral", "Cabo") or n in ("Dedo", "Polegar"): return "MaoD" if side == "D" else "DedosE"
    if n == "Labareda" and c[2] < 1 and x < 5.2: return "Corpo"
    if n == "Base de chakra": return "Corpo"
    if n == "Núcleo" and x > 5.4: return "Mao" + side
    if n == "Lâmina" or n in ("Arco", "Friso") and x > 4.75: return "Ante" + side
    if n == "Labareda" and x > 3.1: return ("Mao" if side == "D" and (x > 6.2 or c[1] < -1.9) else "Ante" if x > 4.9 and c[2] < 5.6 else "Braco") + side
    return "Braco" + side if x > (3.2 if side == "D" else 3.1) or n in ("Espinho", "Núcleo") else "Tronco"
def ituchi(o, n, up, c): # a hierarquia do arquivo já traz cada junta: ombros, antebraços, punhos com as armas, elmo e as chamas da cabeça
    if "Susanoo de Itachi" not in up: return None
    if n in ("Faísca", "Brasa", "Brasa no solo", "Chama solta"): return "Faisca"
    if "Chamas da cabeça" in up: return "Nuca" if n in ("Nuca • cascata", "Crista dorsal", "Chama lateral") else "Coroa"
    if "Elmo" in up: return "Cabeca"
    if "Punho da espada" in up: return "MaoD"
    if "Punho da cabaça" in up: return "Cabaca"
    if "Punho de Yata" in up: return "Escudo"
    if any(u.startswith("Antebraços") for u in up): return "SeloD" if "selamento" in n or c[2] < 2.45 else "AnteD"
    if "Antebraço • escudo" in up: return "AnteE"
    if "Ombros" in up: return "BracoD" if c[0] < 0 else "BracoE"
    return "Corpo" if n == "Base de energia" or n.endswith("Lâmina curva") and c[2] < 2 else "Tronco"
RULE = { # partes, eixo de cada junta (medidas do arquivo) e quanto de cada peça fica
    "Kakashi": (kakashi, {"Cabeca": (0, -.1, 9.3), "Corpo": (0, 0, 4.9), "Tronco": (0, .1, 6.1), "BracoD": (-1.35, 0, 8.7), "AntebracoD": (-1.7, -.35, 7.35), "MaoD": (-1.95, -.95, 6), "DedosD": (-1.95, -1.05, 5.62), "AsaD": (-.9, 1, 9), "AsaMeioD": (-4.3, 1.5, 9), "AsaPontaD": (-7.3, 1.9, 9), "CoxaD": (-.75, 0, 4.5), "PernaD": (-.85, 0, 2.36), "PeD": (-.9, .05, .5)},
        {"Pena longa": .3, "Filete": .1, "Filete posterior": .1, "Hakama plissado": .2, "Calça • tecido": .16, "Membrana": .3, "Quimono": .3, "Manto posterior": .5, "Corda": .25, "Rebite": .08, "Friso": .22, "Núcleo": .12, "": .4}),
    "Shisui": (shisui, {"Cabeca": (-1, -.6, 5.9), "Tronco": (-.4, 0, 1.1), "BracoD": (-3.4, -.1, 5.7), "AnteD": (-4.95, -.65, 3.75), "MaoD": (-6.35, -1.85, 1.95), "BracoE": (3.2, -.2, 6.6), "AnteE": (5, -1.35, 4.75), "MaoE": (6.3, -2.6, 3.15), "DedosE": (6.5, -3, 3.05), "PortaD": (-2.6, -1.2, 3.5), "PortaE": (2.6, -1.2, 3.5)},
        {"Máscara contínua": .27, "Labareda": .3, "Núcleo": .3, "": .6}),
    "Ituchi": (ituchi, {"Tronco": (0, 0, 1.6), "Cabeca": (0, -.4, 6.3), "Coroa": (.3, .3, 8.6), "Nuca": (0, .8, 9), "BracoD": (-3.8, 0, 5.2), "AnteD": (-4.75, -.9, 3), "MaoD": (-6.35, -2.95, 4.6), "SeloD": (-4.7, -1.1, 2.5), "Cabaca": (-6.7, -3.4, 2.1), "BracoE": (3.8, 0, 5.2), "AnteE": (4.8, -.9, 2.9), "Escudo": (4.75, -3.6, 4.2)},
        {"Brasa no solo": .06, "Chama solta": .25, "Brasa": .15, "Faísca": .3, "": .42}),
}
rule, joints, keep = RULE[who]
if who == "Kakashi": joints.update({k[:-1] + "E": (-v[0], v[1], v[2]) for k, v in list(joints.items()) if k[-1] == "D"})
WAIST = {"Shisui": ("Armadura", .85), "Ituchi": ("Trama interna", 1.7)}.get(who) # peça que dobra na cintura e a altura do corte
WINGCUT = (4.3, 7.3) # onde a asa dobra (distância do meio do corpo)

chosen = []
if who == "Shisui": # as agulhas só têm tamanho com o peito aberto: guarda a forma delas nessa pose e fecha de novo
    knob = bpy.data.objects["Tsukumo"]; knob["Abertura"] = 1.0; knob.update_tag(); sc.frame_set(sc.frame_current); deps = bpy.context.evaluated_depsgraph_get()
    needles = [(o, bpy.data.meshes.new_from_object(o.evaluated_get(deps), depsgraph=deps), o.evaluated_get(deps).matrix_world.copy()) for o in bpy.data.objects if plain(o) == "Agulha de chakra"]
    for o, me, w in needles: chosen.append(("Agulhas", "Agulha", me, w)); print("agulha", [round(x, 2) for x in w.to_scale()])
    for o, _, _ in needles: bpy.data.objects.remove(o)
    knob["Abertura"] = 0.0; knob.update_tag(); sc.frame_set(sc.frame_current)
bpy.context.view_layer.update(); deps = bpy.context.evaluated_depsgraph_get()
for o in list(bpy.data.objects):
    if o.type not in ("MESH", "CURVE") or o.hide_render: continue
    part = rule(o, plain(o), above(o), middle(o))
    if part is None: continue
    me = bpy.data.meshes.new_from_object(o.evaluated_get(deps), preserve_all_data_layers=True, depsgraph=deps)
    if not len(me.polygons): continue
    chosen.append((part, plain(o), me, o.matrix_world.copy()))
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
objs = []
for i, (part, name, me, w) in enumerate(chosen):
    if me.users: me = me.copy(); chosen[i] = (part, name, me, w)
    n = len(me.vertices); co = np.empty(n * 3); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3); lo = co.min(0)
    while me.color_attributes: me.color_attributes.remove(me.color_attributes[0])
    for key, val in (("coObject", co), ("coGenerated", (co - lo) / np.maximum(np.ptp(co, 0), 1e-6))): me.attributes.new(key, "FLOAT_VECTOR", "POINT").data.foreach_set("vector", val.ravel()) # o desenho do material segue a peça mesmo depois de juntar tudo
    me.attributes.new("dono", "INT", "POINT").data.foreach_set("value", np.full(n, i))
    o = bpy.data.objects.new(name, me); o.matrix_world = w; sc.collection.objects.link(o); objs.append(o)
bpy.context.view_layer.update()
twins = [o.copy() for o in objs]
for t in twins: t.data = t.data.copy(); sc.collection.objects.link(t); t.select_set(True)
for o in objs: o.hide_render = True
bpy.context.view_layer.objects.active = twins[0]; bpy.ops.object.join(); whole = bpy.context.view_layer.objects.active
whole.data.color_attributes.active_color = whole.data.color_attributes.new("Gravada", "FLOAT_COLOR", "POINT")
print("peças juntas", len(objs), len(whole.data.vertices), "%.0fs" % (time.time() - t0), flush=True)

# as cores como aparecem no arquivo: o próprio material é gravado em cada ponto, visto de frente (a borda clara vem do ângulo da vista)
lit = {}
for m in bpy.data.materials:
    if not m.node_tree: continue
    out = next((n for n in m.node_tree.nodes if n.type == "OUTPUT_MATERIAL"), None); src = out and out.inputs[0].links and out.inputs[0].links[0].from_node
    if src and src.type == "MIX_SHADER": # um pouco transparente no arquivo: guarda só a cor
        glow = next((n for n in m.node_tree.nodes if n.type == "EMISSION"), None)
        if glow: m.node_tree.links.new(glow.outputs[0], out.inputs[0])
    for n in [n for n in m.node_tree.nodes if n.type == "TEX_COORD"]:
        for sock in n.outputs:
            for link in list(sock.links):
                assert sock.name in ("Object", "Generated"), sock.name
                at = m.node_tree.nodes.new("ShaderNodeAttribute"); at.attribute_name = "co" + sock.name; m.node_tree.links.new(at.outputs["Vector"], link.to_socket)
    if src and src.type == "BSDF_PRINCIPLED": lit[m.name] = src.inputs["Emission Strength"].default_value
cam = bpy.data.objects.new("frente", bpy.data.cameras.new("frente")); cam.location = (0, -400, 6); cam.rotation_euler = (np.pi / 2, 0, 0); cam.data.clip_end = 900; sc.collection.objects.link(cam); sc.camera = cam
sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 2; sc.render.bake.view_from = "ACTIVE_CAMERA"; sc.render.bake.margin = 0
bpy.ops.object.bake(type="EMIT", target="VERTEX_COLORS"); print("cores gravadas %.0fs" % (time.time() - t0), flush=True)
ink = np.empty(len(whole.data.vertices) * 4); whole.data.color_attributes["Gravada"].data.foreach_get("color", ink); ink = ink.reshape(-1, 4)
mine = np.empty(len(ink), int); whole.data.attributes["dono"].data.foreach_get("value", mine)
for i, (part, name, me, w) in enumerate(chosen):
    c = ink[mine == i]; assert len(c) == len(me.vertices); me.color_attributes.new("Gravada", "FLOAT_COLOR", "POINT").data.foreach_set("color", c.ravel())
bpy.data.objects.remove(whole)

SUN, SIDE = np.array([-.45, -.75, .62]), np.array([.8, .4, .35]); SUN, SIDE = SUN / np.linalg.norm(SUN), SIDE / np.linalg.norm(SIDE)
def seen(c): # a cor final da imagem no arquivo (mesma exposição e mesmo filtro de cor da cena)
    w = 1024; h = -(-len(c) // w); px = np.ones((w * h, 4), np.float32); px[: len(c), :3] = c
    im = bpy.data.images.new("cor", w, h, float_buffer=True); im.colorspace_settings.name = "Linear Rec.709"; im.pixels.foreach_set(px.ravel())
    f = os.path.join(tempfile.gettempdir(), "guardiao_%s.png" % who); st = sc.render.image_settings; st.file_format, st.color_mode, st.color_depth = "PNG", "RGB", "8"
    im.save_render(f, scene=sc); back = bpy.data.images.load(f); back.colorspace_settings.name = "Non-Color"; q = np.empty(w * h * 4, np.float32); back.pixels.foreach_get(q); os.remove(f)
    return np.clip(q.reshape(-1, 4)[: len(c), :3], 0, 1) * 255

pieces, before = {}, 0
for (part, name, me, w), o in zip(chosen, objs):
    before += len(me.polygons); me.calc_loop_triangles(); count = len(me.loop_triangles); ratio = keep.get(name, keep[""] * (1.6 if who == "Kakashi" else 1))
    if count * ratio < 24: ratio = min(1, 24 / count)
    if ratio < 1: mod = o.modifiers.new("Leve", "DECIMATE"); mod.ratio = ratio
deps = bpy.context.evaluated_depsgraph_get()
for (part, name, me, w), o in zip(chosen, objs):
    low = o.evaluated_get(deps).to_mesh(); low.calc_loop_triangles(); n = len(low.vertices)
    P, N, K, T = np.empty(n * 3), np.empty(n * 3), np.empty(n * 4), np.empty(len(low.loop_triangles) * 3, int)
    low.vertices.foreach_get("co", P); low.vertices.foreach_get("normal", N); low.color_attributes["Gravada"].data.foreach_get("color", K); low.loop_triangles.foreach_get("vertices", T)
    m = np.array(w); P = P.reshape(-1, 3) @ m[:3, :3].T + m[:3, 3]; N = N.reshape(-1, 3) @ np.linalg.inv(m[:3, :3]); N /= np.maximum(np.linalg.norm(N, axis=1), 1e-9)[:, None]
    K = np.maximum(K.reshape(-1, 4)[:, :3], 0); mat = me.materials[0].name if len(me.materials) and me.materials[0] else ""
    if lit.get(mat, 9) < 1: K = K / max(lit[mat], .1) * (lit[mat] + .55 * np.maximum(0, N @ SUN) + .25 * np.maximum(0, N @ SIDE) + .1 * np.maximum(0, N[:, 2]))[:, None]
    T = T.reshape(-1, 3)
    if np.linalg.det(m[:3, :3]) < 0: T = T[:, ::-1]
    if who == "Kakashi" and part != "Cabeca": continue
    if WAIST and name == WAIST[0]:
        tall = P[T, 2].mean(1)
        for bit, f in (("Corpo", T[tall < WAIST[1] + .45]), ("Tronco", T[tall > WAIST[1] - .45])): used, inv = np.unique(f, return_inverse=True); pieces.setdefault(bit, []).append((P[used], N[used], K[used], inv.reshape(f.shape)))
        continue
    pieces.setdefault("Glow" if name.startswith("Olho") and part == "Cabeca" else part, []).append((P, N, (name, mat) if who == "Kakashi" else K, T))

if who == "Kakashi": # a cabeça é a do arquivo; o corpo veste a armadura desenhada em kakashi_armadura.py. Tudo recebe a mesma luz pintada e a sombra das dobras
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import kakashi_armadura as arm
    raw = {part: [(P, N, *arm.cabeca(P, N, tag, T), T) for P, N, tag, T in pieces[part]] for part in ("Cabeca", "Glow")}
    for part, more in arm.tudo(WINGCUT).items(): raw.setdefault(part, []).extend(more)
    flat = [(part, g) for part, gs in raw.items() for g in gs]; start = np.cumsum([0] + [len(g[0]) for _, g in flat])
    me = bpy.data.meshes.new("sombra"); me.from_pydata(np.vstack([g[0] + g[1] * .004 for _, g in flat]).tolist(), [], np.vstack([g[5] + s for (_, g), s in zip(flat, start)]).tolist()); me.color_attributes.new("AO", "FLOAT_COLOR", "POINT")
    ob = bpy.data.objects.new("sombra", me); sc.collection.objects.link(ob); me.materials.append(bpy.data.materials.new("branco")); me.materials[0].use_nodes = True
    for o in bpy.data.objects: o.select_set(o is ob); o.hide_render = o is not ob
    bpy.context.view_layer.objects.active = ob; sc.world = sc.world or bpy.data.worlds.new("w"); sc.world.light_settings.distance = 1.1; sc.cycles.samples = 24; sc.render.bake.view_from = "ABOVE_SURFACE"
    bpy.ops.object.bake(type="AO", target="VERTEX_COLORS"); ao = np.empty(len(me.vertices) * 4); me.color_attributes["AO"].data.foreach_get("color", ao); ao = np.clip(ao.reshape(-1, 4)[:, 0], 0, 1); print("sombras %.0fs" % (time.time() - t0), np.percentile(ao, [5, 25, 50, 75, 95]).round(2), flush=True)
    pieces = {}
    for (part, (P, N, lo, hi, glow, T)), s in zip(flat, start): pieces.setdefault(part, []).append((P, N, np.full((len(P), 3), (232., 252., 255.)) if part == "Glow" else arm.pinta(P, N, lo, hi, glow, ao[s:s + len(P)]), T))

if who != "Kakashi": # bolas por dentro das juntas: dobrando muito, aparece o corpo e não um buraco
    bpy.ops.mesh.primitive_uv_sphere_add(segments=18, ring_count=10, radius=1); ball = bpy.context.object.data; ball.calc_loop_triangles()
    B = np.array([v.co[:] for v in ball.vertices]); BT = np.array([t.vertices[:] for t in ball.loop_triangles])
    for part, like, at, size in {"Shisui": [("Corpo", "Corpo", "Tronco", (2.75, 1.35, 1)), ("BracoD", "AnteD", "AnteD", (.5, .5, .5)), ("AnteD", "AnteD", "MaoD", (.42, .42, .42)), ("BracoE", "AnteE", "AnteE", (.56, .56, .56)), ("AnteE", "MaoE", "MaoE", (.5, .5, .5))],
            "Ituchi": [("Corpo", "Corpo", "Tronco", (3.3, 2.1, 1.1)), ("BracoD", "AnteD", "AnteD", (.5, .5, .5)), ("AnteD", "AnteD", "MaoD", (.38, .38, .38)), ("SeloD", "SeloD", "Cabaca", (.32, .32, .32)), ("BracoE", "AnteE", "AnteE", (.5, .5, .5)), ("AnteE", "AnteE", "Escudo", (.4, .4, .4))]}[who]:
        tone = np.median(np.vstack([k for _, _, k, _ in pieces[like]]), 0); pieces[part].append((B * size + joints[at], B, tone * (.7 + .3 * np.maximum(0, B @ SUN)[:, None]), BT))

vec = lambda v: "Vector3.new(%.3f, %.3f, %.3f)" % tuple(v)
def cut(V, F): # um módulo do Roblox guarda até 200 mil letras: peça maior vira pedaços
    if len(V) * 12 + len(F) * 6 < 142000: return [(V, F)]
    mid = V[F, :3].mean(1); order = np.argsort(mid[:, np.argmax(np.ptp(mid, 0))]); half = len(F) // 2; res = []
    for f in (F[order[:half]], F[order[half:]]): used, inv = np.unique(f, return_inverse=True); res += cut(V[used], inv.reshape(f.shape))
    return res
lines, total = [], 0
for name, parts in sorted(pieces.items()):
    V, F, base = [], [], 0
    for P, N, K, T in parts: V.append(np.hstack([P @ C.T, N @ C.T, K])); F.append(T + base); base += len(P)
    V, F = np.vstack(V), np.vstack(F); V[:, 6:] = V[:, 6:] if who == "Kakashi" else seen(V[:, 6:])
    joint = joints.get("Cabeca" if name == "Glow" else name, (0, 0, 0))
    for bit, (v, f) in enumerate(cut(V, F), 1):
        lo, hi = v[:, :3].min(0), v[:, :3].max(0); hi = np.maximum(hi, lo + .05); raw = np.zeros(len(v), dtype=[("p", "<u2", 3), ("n", "i1", 3), ("c", "u1", 3)])
        raw["p"] = np.round((v[:, :3] - lo) / (hi - lo) * 65535); raw["n"] = np.round(np.clip(v[:, 3:6], -1, 1) * 127); raw["c"] = np.clip(v[:, 6:], 0, 255)
        data = struct.pack("<HH", len(v), len(f)) + raw.tobytes() + f.astype("<u2").tobytes(); total += len(f)
        lines.append('\t{ Name = "%s", Joint = %s, Min = %s, Max = %s, Color = Color3.fromRGB(%d, %d, %d), Data = "%s" },' % (name + ("_p%d" % bit if bit > 1 else ""), vec(C @ np.array(joint, float)), vec(lo), vec(hi), *v[:, 6:].mean(0), base64.b64encode(data).decode()))
        print(name, bit, len(f), lo.round(1), hi.round(1))
for old in os.listdir(folder):
    if re.fullmatch(r"Guardiao%s\d+\.luau" % who, old): os.remove(os.path.join(folder, old))
pages = [[]]
for line in sorted(lines, key=len, reverse=True):
    assert len(line) < 199000, len(line)
    page = next((p for p in pages if sum(map(len, p)) + len(line) < 190000), None)
    if page is None: page = []; pages.append(page)
    page.append(line)
for i, page in enumerate(pages, 1):
    open(os.path.join(folder, "Guardiao%s%d.luau" % (who, i)), "w", encoding="utf-8").write("--!strict\n-- Guardiao%s%d (ModuleScript) — ReplicatedStorage > Modules > SeaMeshes\n-- Malha 3D pintada, feita por tools/fauna/susanos_dono.py a partir do arquivo .blend enviado pelo dono do jogo. Não edite à mão: quem lê é o módulo SeaMesh.\nreturn {\n%s\n}\n" % (who, i, "\n".join(page)))
print(who, len(lines), "peças,", total, "triângulos,", len(pages), "módulos,", sum(map(len, lines)) // 1024, "KB, %.0fs" % (time.time() - t0))
