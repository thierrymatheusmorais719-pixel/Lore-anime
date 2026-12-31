# Passa a Kurama dourada de quatro patas do dono do jogo (Kurama_V7_Chakra.blend) para as malhas do jogo (SeaMeshes/Kurama*) e para o módulo KuramaJuntas.
# Forma, dentes, garras e pintura são os do arquivo, sem tirar triângulo nenhum. A coleção "Pelagem opcional" vem desligada no arquivo e fica de fora, como lá.
# As listras pretas da imagem são recortadas na própria malha (linha nítida de perto) e a luz do material é gravada em cada ponto.
# Cada osso vira uma peça; onde dois ossos dividem a pele, ela sai em fatias, e cada fatia gira um pouco mais que a anterior: a dobra fica redonda.
# uso: python -I tools/fauna/kurama_chakra.py Kurama_V7_Chakra.blend src/ReplicatedStorage/Modules
from amarelo_chakra import amarelo
import base64, os, re, struct, sys, tempfile, time
import bpy
import numpy as np
from scipy import ndimage

path, out = sys.argv[1:3]; t0 = time.time(); folder = os.path.join(out, "SeaMeshes")
bpy.ops.wm.open_mainfile(filepath=path, use_scripts=False)
C = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0]], float) # Blender -> Roblox (frente = -Z). D = direita dela = +X no jogo
sc = bpy.context.scene; rig = next(o for o in bpy.data.objects if o.type == "ARMATURE"); names = [b.name for b in rig.data.bones]; slot = {n: i for i, n in enumerate(names)}
up_of = [slot[b.parent.name] if b.parent else -1 for b in rig.data.bones]
def clean(n): return "Cauda" + chr(64 + int(n[1:3])) + chr(96 + int(n[4])) if re.match(r"C\d\d_\d", n) else n.replace(".", "")
SLICES = (("Braco", 8), ("Antebraco", 8), ("Mao", 7), ("Coxa", 7), ("Perna", 7), ("Tarso", 7), ("Pe", 6), ("Torax", 7), ("Pescoco", 7), ("Cabeca", 6), ("Cauda", 4), ("Mandibula", 5), ("Orelha", 4))
def slices(bone): c = clean(names[bone]); return next((n for k, n in SLICES if re.match(k + r"([DE]|[A-I][a-e])?$", c)), 1)
rig.data.pose_position = "REST"; bpy.context.view_layer.update()
meshes = [o for o in bpy.data.objects if o.type == "MESH" and o.parent == rig and not o.name.startswith("Pelo")]
lin = lambda c: np.where(c <= .04045, c / 12.92, ((np.maximum(c, 0) + .055) / 1.055) ** 2.4)
srgb = lambda c: np.where(c <= .0031308, c * 12.92, 1.055 * np.maximum(c, 1e-6) ** (1 / 2.4) - .055)

# a imagem: a parte clara sem as linhas (preenchida pelo vizinho) e, à parte, onde estão as linhas
im = next(i for i in bpy.data.images if i.name.startswith("ChakraV7")); W, H = im.size; px = np.empty(W * H * 4, np.float32); im.pixels.foreach_get(px); px = px.reshape(H, W, 4)[:, :, :3]
top = px.max(2); ink = np.clip((.42 - top) / .3, 0, 1); near = ndimage.distance_transform_edt(ndimage.binary_dilation(ink > .02, iterations=3), return_distances=False, return_indices=True)
light = px[near[0], near[1]]; INK = lin(px[(top < .12) & (top > .06)].mean(0)); print("imagem", W, H, "tinta", (srgb(INK) * 255).round(), "%.0fs" % (time.time() - t0), flush=True)
def look(img, uv): x = np.clip((uv[:, 0] * W).astype(int), 0, W - 1); y = np.clip((uv[:, 1] * H).astype(int), 0, H - 1); return img[y, x]
def dark(uv): # 0 a 1, lido entre os pontos da imagem
    x, y = np.clip(uv[:, 0] * W - .5, 0, W - 1.001), np.clip(uv[:, 1] * H - .5, 0, H - 1.001); i, j = x.astype(int), y.astype(int); a, b = x - i, y - j
    return (ink[j, i] * (1 - a) + ink[j, i + 1] * a) * (1 - b) + (ink[j + 1, i] * (1 - a) + ink[j + 1, i + 1] * a) * b

# a sombra dos cantinhos (Ambient Occlusion do material, distância 3,35), gravada em cada ponto
sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 24; ao = bpy.data.materials.new("so_sombra"); ao.use_nodes = True; n = ao.node_tree.nodes; n.clear()
a, e, o_ = n.new("ShaderNodeAmbientOcclusion"), n.new("ShaderNodeEmission"), n.new("ShaderNodeOutputMaterial"); a.inputs["Distance"].default_value = 3.35; a.samples = 4
ao.node_tree.links.new(a.outputs["AO"], e.inputs["Color"]); ao.node_tree.links.new(e.outputs[0], o_.inputs[0])
kinds = {o.name: [m.name if m else "" for m in o.data.materials] for o in meshes}; shade = {}
for o in bpy.data.objects:
    o.select_set(False)
    if o.type == "MESH" and o not in meshes: o.hide_render = True
for o in meshes:
    for i in range(len(o.data.materials)): o.data.materials[i] = ao
for o in meshes:
    a.only_local = o.name.startswith(("Tronco", "Traseira", "Dianteira", "Cauda")) # onde uma malha entra na outra a sombra apareceria como mancha quando ela anda
    c = o.data.color_attributes.new("Sombra", "FLOAT_COLOR", "POINT"); o.data.color_attributes.active_color = c; bpy.context.view_layer.objects.active = o; o.select_set(True)
    bpy.ops.object.bake(type="EMIT", target="VERTEX_COLORS"); o.select_set(False)
    v = np.zeros(len(o.data.vertices) * 4); o.data.color_attributes["Sombra"].data.foreach_get("color", v); shade[o.name] = np.clip(v.reshape(-1, 4)[:, 0], 0, 1)
print("sombra %.0fs" % (time.time() - t0), flush=True)

def ramp(t, stops): # rampa "Ease" do Blender
    at = np.array([s[0] for s in stops]); col = np.array([s[1] for s in stops]); t = np.clip(t, 0, 1); i = np.clip(np.searchsorted(at, t, side="right") - 1, 0, len(at) - 2)
    k = np.clip((t - at[i]) / (at[i + 1] - at[i]), 0, 1); k = (k * k * (3 - 2 * k))[:, None]; return col[i] * (1 - k) + col[i + 1] * k
GOLD = [(0, (1, .361, .034)), (.32, (1, .479, .05)), (.39, (1, .578, .13)), (.45, (1, .738, .356)), (.7, (1, .922, .694)), (1, (1, 1, 1))]
RIM = [(0, (1, 1, 1)), (.45, (1, .965, .823)), (.68, (1, .638, .091)), (.85, (1, .202, .012)), (1, (1, .361, .021))]
CLAY = [(0, (.352, .091, .032)), (.5, (.651, .402, .258)), (1, (1, 1, 1))]
SUN = np.array((-.47, -.54, .69)); unit = lambda v: np.array(v, float) / np.linalg.norm(v)
FLAT = {"Marfim": (1, .863, .342), "Boca • brasa": (.474, .037, .003), "Olhos • delineado": (.007, .004, .009)}
def paint(kind, N, uv, A, inked): # a cor final do material: imagem x luz x beira laranja x sombra
    lit = N @ SUN * .5 + .5; edge = 1 - np.maximum.reduce([np.abs(N @ unit((0, -1, .22))), np.abs(N[:, 0]) * .72, np.abs(N[:, 2]) * .78]); dim = np.array((.48, .19, .065)) + (1 - np.array((.48, .19, .065))) * A[:, None]
    if kind.startswith("Olhos • amarelo"): c = np.array((1, .776, 0)) * np.array((1.48, 1.35, 1.26)) * 1.6 * np.ones((len(N), 1))
    elif kind in FLAT: c = np.array(FLAT[kind]) * ramp(lit, CLAY); c = (c + np.array((.19, .061, .019)) * (.53 * np.clip(edge, 0, 1) ** 3)[:, None]) * dim
    else: c = np.where(inked[:, None], INK, lin(look(light, uv))) * ramp(lit, GOLD) * ramp(edge, RIM) * np.array((1.13, 1.13, 1.12)) * dim
    return np.clip(srgb(np.clip(c, 0, 1)), 0, 1) * 255

pieces = {}; joints = {clean(b.name): np.array(rig.matrix_world @ b.head_local) for b in rig.data.bones}; bends = {}
for b in rig.data.bones:
    if b.name.endswith("_5"): joints[clean(b.name)[:-1] + "z"] = np.array(rig.matrix_world @ b.tail_local)
def quarter(V, T, pick): # divide em quatro os triângulos marcados; V guarda tudo de cada ponto (lugar, direção, imagem, sombra, pesos)
    F = T[pick]; n = len(V); m = len(F); a, b, c = F.T; ab, bc, ca = [np.arange(n + i * m, n + (i + 1) * m) for i in range(3)]
    V = np.vstack([V, (V[a] + V[b]) / 2, (V[b] + V[c]) / 2, (V[c] + V[a]) / 2]); more = np.vstack([np.stack(x, 1) for x in ((a, ab, ca), (ab, b, bc), (ca, bc, c), (ab, bc, ca))]); return V, more
for o in meshes:
    me = o.data; me.calc_loop_triangles(); nt = len(me.loop_triangles); nv = len(me.vertices); m = np.array(o.matrix_world)
    P, N, L, F, M = np.empty(nv * 3), np.empty(len(me.loops) * 3), np.empty(nt * 3, int), np.empty(nt * 3, int), np.empty(nt, int); UV = np.empty(len(me.loops) * 2)
    me.vertices.foreach_get("co", P); me.corner_normals.foreach_get("vector", N); me.loop_triangles.foreach_get("loops", L); me.loop_triangles.foreach_get("vertices", F); me.loop_triangles.foreach_get("material_index", M); me.uv_layers[0].data.foreach_get("uv", UV)
    P = P.reshape(-1, 3) @ m[:3, :3].T + m[:3, 3]; N = N.reshape(-1, 3); UV = UV.reshape(-1, 2); groups = [slot[g.name] for g in o.vertex_groups]; used = sorted(set(groups)); X = np.zeros((nv, len(used)))
    for v in me.vertices:
        for g in v.groups: X[v.index, used.index(groups[g.group])] += g.weight
    X /= np.maximum(X.sum(1), 1e-9)[:, None]
    corner = np.hstack([P[F], N[L], UV[L], shade[o.name][F][:, None], X[F]]); _, first, T = np.unique(np.hstack([F[:, None], np.round(N[L], 3), np.round(UV[L], 5)]), axis=0, return_index=True, return_inverse=True); V = corner[first]; T = T.reshape(-1, 3)
    parent = [used.index(up_of[b]) if up_of[b] in used else -1 for b in used]; count = np.array([slices(b) for b in used])
    for mat in np.unique(M):
        kind = kinds[o.name][int(mat)]; t = T[M == mat]; v = V; gold = kind.startswith("Chakra")
        for turn in range(5): # mais triângulos só onde passa a beira de uma listra ou onde a pele muda de osso depressa demais para uma fatia
            q = v[t]; side = np.linalg.norm(q - np.roll(q, 1, 1), axis=2)[:, :] if False else np.linalg.norm(q[:, :, :3] - np.roll(q[:, :, :3], 1, 1), axis=2).max(1); jump = ((q[:, :, 9:].max(1) - q[:, :, 9:].min(1)) * count).max(1); split = (jump > 1.6) & (side > .25)
            if gold:
                mix = np.array([(i, j, 6 - i - j) for i in range(7) for j in range(7 - i)]) / 6; d = dark((np.einsum("kc,ncu->nku", mix, q[:, :, 6:8])).reshape(-1, 2)).reshape(len(t), -1); split |= (d.max(1) > .5) & (d.min(1) < .5) & (side > 1.0)
            if not split.any(): break
            v, more = quarter(v, t, split); t = np.vstack([t[~split], more])
        inked = np.zeros(len(t), bool)
        if gold: # corta cada triângulo na linha: um lado é tinta, o outro é ouro
            d = dark(v[:, 6:8]) - .5; d[np.abs(d) < 1e-6] = 1e-6; ins = d[t] > 0; k = ins.sum(1); keep, flag = [t[k == 0], t[k == 3]], [np.zeros((k == 0).sum(), bool), np.ones((k == 3).sum(), bool)]
            for lone in (1, 2):
                f = t[k == lone]
                if not len(f): continue
                r = (ins[k == lone] == (lone == 1)).argmax(1); a, b, c = [f[np.arange(len(f)), (r + i) % 3] for i in range(3)]
                def edge(p, q):
                    global v
                    s = (d[p] / (d[p] - d[q]))[:, None]; v = np.vstack([v, v[p] + (v[q] - v[p]) * s]); return np.arange(len(v) - len(p), len(v))
                x, y = edge(a, b), edge(a, c); keep += [np.stack([a, x, y], 1), np.stack([x, b, c], 1), np.stack([x, c, y], 1)]; flag += [np.full(len(f), lone == 1)] + [np.full(len(f), lone != 1)] * 2
            t, inked = np.vstack(keep), np.concatenate(flag)
        area = np.linalg.norm(np.cross(v[t[:, 1], :3] - v[t[:, 0], :3], v[t[:, 2], :3] - v[t[:, 0], :3]), axis=1); t, inked = t[area > 1e-6], inked[area > 1e-6]
        full = v[:, 3:6] / np.maximum(np.linalg.norm(v[:, 3:6], axis=1), 1e-9)[:, None]
        # de qual peça é cada ponto: do osso, ou da fatia entre ele e o que o carrega
        child = np.zeros(len(v), int); level = np.zeros(len(v), int); best = v[:, 9:].argmax(1)
        for i, up in enumerate(parent): # o filho é o que tem o pai junto no mesmo ponto
            if up >= 0: hit = (v[:, 9 + i] > 1e-4) & (v[:, 9 + up] > 1e-4); child[hit] = i + 1; level[hit] = np.round(v[hit, 9 + i] / (v[hit, 9 + i] + v[hit, 9 + up]) * count[i])
        key = np.where(child == 0, best * 100, np.where(level == 0, np.array(parent)[child - 1] * 100, np.where(level >= count[child - 1], (child - 1) * 100, (child - 1) * 100 + level)))
        part = "Olhos" if kind.startswith("Olhos • amarelo") else None
        for one in ([None] if part else np.unique(key)):
            f = np.ones(len(t), bool) if part else (key[t] == one).any(1) # a face da emenda fica nas duas fatias: dobrando, nada abre
            if not f.any(): continue
            if not part: bone = used[one // 100]; name = clean(names[bone]) if one % 100 == 0 else "Dobra" + clean(names[bone]) + chr(96 + one % 100); bends.update({clean(names[bone]): slices(bone)} if one % 100 else {})
            for wet in (False, True):
                g = t[f & (inked == wet)]
                if len(g): used_v, inv = np.unique(g, return_inverse=True); z = v[used_v]; nn = full[used_v]; pieces.setdefault(part or name, []).append((z[:, :3], nn, paint(kind, nn, z[:, 6:8], z[:, 8], np.full(len(z), wet)), inv.reshape(-1, 3)))
    print(o.name, nt, "%.0fs" % (time.time() - t0), flush=True)

vec = lambda v: "Vector3.new(%.3f, %.3f, %.3f)" % tuple(v)
def cut(V, F): # um módulo do Roblox guarda até 200 mil letras: peça maior vira pedaços
    if len(V) * 12 + len(F) * 6 < 142000: return [(V, F)]
    mid = V[F, :3].mean(1); order = np.argsort(mid[:, np.argmax(np.ptp(mid, 0))]); half = len(F) // 2; res = []
    for f in (F[order[:half]], F[order[half:]]): u, inv = np.unique(f, return_inverse=True); res += cut(V[u], inv.reshape(f.shape))
    return res
lines, total = [], 0
for name, parts in sorted(pieces.items()):
    V, F, base = [], [], 0
    for P, N, K, T in parts: V.append(np.hstack([P @ C.T, N @ C.T, K])); F.append(T + base); base += len(P)
    V, F = np.vstack(V), np.vstack(F); _, first, inv = np.unique(np.round(V, 3), axis=0, return_index=True, return_inverse=True); V, F = V[first], inv.reshape(-1)[F]
    for bit, (v, f) in enumerate(cut(V, F), 1):
        lo, hi = v[:, :3].min(0), v[:, :3].max(0); hi = np.maximum(hi, lo + .05); raw = np.zeros(len(v), dtype=[("p", "<u2", 3), ("n", "i1", 3), ("c", "u1", 3)])
        raw["p"] = np.round((v[:, :3] - lo) / (hi - lo) * 65535); raw["n"] = np.round(np.clip(v[:, 3:6], -1, 1) * 127); v[:, 6:] = amarelo(v[:, 6:], name); raw["c"] = np.clip(v[:, 6:], 0, 255)
        data = struct.pack("<HH", len(v), len(f)) + raw.tobytes() + f.astype("<u2").tobytes(); total += len(f)
        lines.append('\t{ Name = "%s", Min = %s, Max = %s, Color = Color3.fromRGB(%d, %d, %d), Data = "%s" },' % (name + ("_p%d" % bit if bit > 1 else ""), vec(lo), vec(hi), *v[:, 6:].mean(0), base64.b64encode(data).decode()))
for old in os.listdir(folder):
    if re.fullmatch(r"Kurama\d+\.luau", old): os.remove(os.path.join(folder, old))
pages = [[]]
for line in sorted(lines, key=len, reverse=True):
    assert len(line) < 199000, len(line)
    page = next((p for p in pages if sum(map(len, p)) + len(line) < 190000), None)
    if page is None: page = []; pages.append(page)
    page.append(line)
HEAD = "--!strict\n-- %s (ModuleScript) — ReplicatedStorage > Modules%s\n-- %s, feita por tools/fauna/kurama_chakra.py a partir do arquivo .blend enviado pelo dono do jogo. Não edite à mão.\n"
for i, page in enumerate(pages, 1): open(os.path.join(folder, "Kurama%d.luau" % i), "w", encoding="utf-8").write(HEAD % ("Kurama%d" % i, " > SeaMeshes", "Malha 3D pintada") + "return {\n%s\n}\n" % "\n".join(page))
# a animação "Alerta" do arquivo: lugar e giro de cada osso em relação à pose de descanso, 8 vezes por segundo
from mathutils import Matrix
rig.data.pose_position = "POSE"; rest = [np.array(b.matrix_local) for b in rig.data.bones]; C4 = np.eye(4); C4[:3, :3] = C; a, b = rig.animation_data.action.frame_range; long = (b - a) / sc.render.fps; count = int(round(long * 8)); raw = bytearray()
for i in range(count):
    f = a + (b - a) * i / count; sc.frame_set(int(f), subframe=f % 1)
    for n, r in zip(names, rest):
        m = Matrix(C4 @ np.array(rig.pose.bones[n].matrix) @ np.linalg.inv(r) @ C4.T); q = m.to_quaternion(); p = m.to_translation()
        raw += struct.pack("<7h", *[int(np.clip(round(x * 200), -32767, 32767)) for x in p], *[int(round(x * 32767)) for x in (q.x, q.y, q.z, q.w)])
body = "local Juntas = {}\n-- onde cada osso nasce (na pose do arquivo)\nJuntas.At = {\n%s\n} :: { [string]: Vector3 }\n-- em quantas fatias a pele se divide entre o osso e o que o carrega\nJuntas.Slices = { %s } :: { [string]: number }\n-- quem carrega quem\nJuntas.Up = { %s } :: { [string]: string }\nJuntas.Bones = { %s }\n-- a animação Alerta do arquivo\nJuntas.Clip = { Time = %.3f, Frames = %d, Data = \"%s\" }\nreturn Juntas\n"
open(os.path.join(out, "KuramaJuntas.luau"), "w", encoding="utf-8").write(HEAD % ("KuramaJuntas", "", "Esqueleto da Kurama dourada") + body % ("\n".join("\t%s = %s," % (n, vec(C @ v)) for n, v in sorted(joints.items())), ", ".join("%s = %d" % x for x in sorted(bends.items())), ", ".join('%s = "%s"' % (clean(n), clean(names[u])) for n, u in zip(names, up_of) if u >= 0), ", ".join('"%s"' % clean(n) for n in names), long, count, base64.b64encode(bytes(raw)).decode()))
print("Kurama", len(lines), "peças,", total, "triângulos,", len(pages), "módulos,", sum(map(len, lines)) // 1024, "KB, %.0fs" % (time.time() - t0))
