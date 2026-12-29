# Passa o Gamabunta do dono do jogo (Gamabunta_V6.glb) para as malhas do jogo (SeaMeshes/Gamabunta*). Forma, pose e cores são as do arquivo;
# aqui só se tira peso e se separa o que mexe: cabeça (com o cachimbo), braço, antebraço, mão, coxa, canela, pé e o cabo da espada.
# Peças a mais, desenhadas aqui: a lâmina (o arquivo só tem a bainha), as pálpebras e o papo, que ficam escondidos até ele usar.
# uso: python -I tools/fauna/gama_dono.py Gamabunta_V6.glb src/ReplicatedStorage/Modules/SeaMeshes
import base64, os, re, struct, sys, time
import bpy
import numpy as np

path, folder = sys.argv[1:3]; t0 = time.time()
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=path)
C = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0]], float) # Blender -> Roblox (frente = -Z)
# número do objeto no arquivo -> parte do jogo e triângulos que ficam
PARTS = {"01": ("Cabeca", 36000), "02": ("Cabeca", 15000), "03": ("Corpo", 7000), "04": ("Corpo", 3600), "05": ("Corpo", 20000), "06": ("Perna", 9500), "07": ("Braco", 6000), "08": ("Braco", 11500), "09": ("Cabeca", 5400), "10": ("Corpo", 8000)}
joints = {"Cabeca": (0, .4, 5.6), "BracoD": (-3.8, -1.1, 6.1), "AnteD": (-5.7, -2.9, 4.1), "MaoD": (-6.45, -3.6, 2.6), "CoxaD": (-2.2, 1.9, 1.5), "CanelaD": (-6.1, -1.2, 1.9), "PeD": (-3.3, 1.9, .5),
    "Papo": (0, -3.6, 4.5), "PalpebraD": (-1.54, -4.52, 7.33), "Cabo": (-5.6, .65, 4.7), "Espada": (-6.45, -3.6, 2.6)} # as mesmas do GuardiaoSapo
joints.update({k[:-1] + "E": (-v[0], v[1], v[2]) for k, v in list(joints.items()) if k[-1] == "D"})
srgb = lambda c: np.where(c <= .0031308, c * 12.92, 1.055 * np.maximum(c, 1e-6) ** (1 / 2.4) - .055)
pieces = {}
def give(part, P, N, K, T): used, inv = np.unique(T, return_inverse=True); pieces.setdefault(part, []).append((P[used], N[used], K[used], inv.reshape(T.shape)))
def islands(P, T): # número do pedaço solto de cada ponto
    key = np.unique(P.round(4), axis=0, return_inverse=True)[1].reshape(-1); lab = np.arange(key.max() + 1); E = np.vstack([key[T[:, :2]], key[T[:, 1:]]])
    while True:
        new = lab.copy(); low = np.minimum(new[E[:, 0]], new[E[:, 1]]); np.minimum.at(new, E[:, 0], low); np.minimum.at(new, E[:, 1], low); new = new[new]
        if (new == lab).all(): return lab[key]
        lab = new
work = [o for o in bpy.data.objects if o.type == "MESH"]
for o in work:
    part, keep = PARTS[o.name[:2]]; count = sum(len(p.vertices) - 2 for p in o.data.polygons)
    if count > keep: mod = o.modifiers.new("Leve", "DECIMATE"); mod.ratio = keep / count
deps = bpy.context.evaluated_depsgraph_get()
for o in work:
    part = PARTS[o.name[:2]][0]; part += o.name[-1] if part in ("Braco", "Perna") else ""
    low = o.evaluated_get(deps).to_mesh(); low.calc_loop_triangles(); n, loops = len(low.vertices), len(low.loops)
    P, N, K, T, L = np.empty(n * 3), np.empty(n * 3), np.empty(loops * 4), np.empty(len(low.loop_triangles) * 3, int), np.empty(loops, int)
    low.vertices.foreach_get("co", P); low.vertices.foreach_get("normal", N); low.color_attributes["Color"].data.foreach_get("color", K); low.loop_triangles.foreach_get("loops", T); low.loops.foreach_get("vertex_index", L)
    m = np.array(o.matrix_world); P = P.reshape(-1, 3) @ m[:3, :3].T + m[:3, 3]; N = N.reshape(-1, 3) @ np.linalg.inv(m[:3, :3]); N /= np.maximum(np.linalg.norm(N, axis=1), 1e-9)[:, None]
    K = np.round(np.clip(srgb(K.reshape(-1, 4)[:, :3]), 0, 1) * 85).astype(int) # o mesmo ponto com duas cores (fim da manga, borda do olho) vira dois: a divisa fica nítida
    _, first, inv = np.unique(np.column_stack([L, K]), axis=0, return_index=True, return_inverse=True); inv = inv.reshape(-1)
    T = inv[T].reshape(-1, 3)
    if np.linalg.det(m[:3, :3]) < 0: T = T[:, ::-1]
    P, N, K = P[L[first]], N[L[first]], K[first] * 3.; side = part[-1]
    if part[:5] == "Perna" or o.name[:2] == "10": # cada pedaço solto do arquivo vira a parte dele
        tag = islands(P, T)
        for q in np.unique(tag):
            f = T[tag[T[:, 0]] == q]; lo, hi = P[f].min((0, 1)), P[f].max((0, 1))
            if not len(f): continue
            give(("Pe" if hi[2] < 1 else "Coxa" if hi[2] > 2.7 else "Canela") + side if part[:5] == "Perna" else "Cabo" if hi[0] < -5 else part, P, N, K, f)
    elif o.name[:2] == "08": # o braço é uma peça só: cortado no cotovelo e no pulso, com sobra
        tall = P[T, 2].mean(1)
        for bit, a, b in (("Braco", 3.7, 99), ("Ante", 2.35, 4.5), ("Mao", -9, 2.9)): give(bit + side, P, N, K, T[(tall > a) & (tall < b)])
    else: give(part, P, N, K, T)

bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, radius=1); ball = bpy.context.object.data; ball.calc_loop_triangles()
B = np.array([v.co[:] for v in ball.vertices]); BT = np.array([t.vertices[:] for t in ball.loop_triangles])
def near(part, at, size): # a cor da pele do lugar, com o papel do arquivo
    P, K = np.vstack([p[0] for p in pieces[part]]), np.vstack([p[2] for p in pieces[part]]); d = np.linalg.norm(P - np.array(at), axis=1); return np.median(K[np.argsort(d)[:size]], 0)
def lump(part, at, size, tone, T=BT): give(part, B * size + np.array(at), B / np.array(size) / np.linalg.norm(B / np.array(size), axis=1)[:, None], np.clip(np.repeat(tone[None], len(B), 0) * (.86 + .14 * B[:, 2:]), 0, 255), T)
skin = near("Cabeca", (0, -3.9, 4.2), 300)
lump("Papo", (0, -3.35, 4.75), (1.75, 1.15, .95), np.clip(skin * 1.12, 0, 255))
for q, x in (("D", -1), ("E", 1)):
    j = lambda n: joints[n + q]
    lump("Braco" + q, j("Ante"), (1.02, 1, .95), near("Ante" + q, j("Ante"), 200)); lump("Ante" + q, j("Mao"), (.8, .72, .7), near("Mao" + q, j("Mao"), 200)); lump("Coxa" + q, j("Canela"), (.95, .95, .85), near("Coxa" + q, j("Canela"), 200)); lump("Canela" + q, j("Pe"), (.8, .75, .5), near("Pe" + q, j("Pe"), 200))
    lump("Palpebra" + q, j("Palpebra"), (.55, .42, .42), near("Cabeca", (x * 1.5, -4.2, 7.8), 60), BT[B[BT][:, :, 2].min(1) > -.05]) # meia casca virada para cima; fecha girando para a frente
grip = pieces["Cabo"]; axis = np.array([-6.8, -.5, 6.0]) - np.array([-5.6, .65, 4.7]); axis /= np.linalg.norm(axis); hand = np.array([-6.7, -3.95, 1.95])
v = np.cross(axis, [0, 1, 0]); c = axis @ np.array([0, 1, 0]); X = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]]); R = np.eye(3) + X + X @ X / (1 + c); heart = np.vstack([p[0] for p in grip]); heart = (heart.min(0) + heart.max(0)) / 2
for P, N, K, T in list(grip): give("Espada", (P - heart) @ R.T + hand, N @ R.T, K, T)
P, K, n = [], [], 26
for i in range(n): # a lâmina: fio embaixo, dorso em cima, curva de leve e ponta
    t = i / (n - 1); y = -.7 - 9.2 * t; lift = .9 * t ** 2; w = .52 * (1 - max(0, (t - .86) / .14) ** 1.6) + .01; e = hand + np.array([0, y, lift]); P += [e + [0, 0, w], e + [-.13 * (1 - t * .5), 0, w * .55], e + [-.09, 0, -w * .25], e + [0, 0, -w], e + [.09, 0, -w * .25], e + [.13 * (1 - t * .5), 0, w * .55]]; K += [(96, 104, 120), (150, 158, 172), (196, 204, 216), (246, 250, 255), (196, 204, 216), (150, 158, 172)]
T = np.array([t for i in range(n - 1) for j in range(6) for t in ((i * 6 + j, i * 6 + (j + 1) % 6, i * 6 + 6 + (j + 1) % 6), (i * 6 + j, i * 6 + 6 + (j + 1) % 6, i * 6 + 6 + j))]); P = np.array(P); N = np.zeros_like(P); m = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); mid = np.repeat(P.reshape(n, 6, 3).mean(1), 6, 0)
if ((m * (P[T].mean(1) - mid[T[:, 0]])).sum(1)).sum() < 0: T, m = T[:, ::-1], -m
for k in range(3): np.add.at(N, T[:, k], m)
give("Espada", P, N / np.maximum(np.linalg.norm(N, axis=1), 1e-9)[:, None], np.array(K, float), T)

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
    V, F = np.vstack(V), np.vstack(F); joint = joints.get(name, (0, 0, 0))
    for bit, (v, f) in enumerate(cut(V, F), 1):
        lo, hi = v[:, :3].min(0), v[:, :3].max(0); hi = np.maximum(hi, lo + .05); raw = np.zeros(len(v), dtype=[("p", "<u2", 3), ("n", "i1", 3), ("c", "u1", 3)])
        raw["p"] = np.round((v[:, :3] - lo) / (hi - lo) * 65535); raw["n"] = np.round(np.clip(v[:, 3:6], -1, 1) * 127); raw["c"] = np.clip(v[:, 6:], 0, 255)
        data = struct.pack("<HH", len(v), len(f)) + raw.tobytes() + f.astype("<u2").tobytes(); total += len(f)
        lines.append('\t{ Name = "%s", Joint = %s, Min = %s, Max = %s, Color = Color3.fromRGB(%d, %d, %d), Data = "%s" },' % (name + ("_p%d" % bit if bit > 1 else ""), vec(C @ np.array(joint, float)), vec(lo), vec(hi), *v[:, 6:].mean(0), base64.b64encode(data).decode()))
        print(name, bit, len(f), lo.round(1), hi.round(1))
for old in os.listdir(folder):
    if re.fullmatch(r"Gamabunta\d+\.luau", old): os.remove(os.path.join(folder, old))
pages = [[]]
for line in sorted(lines, key=len, reverse=True):
    assert len(line) < 199000, len(line)
    page = next((p for p in pages if sum(map(len, p)) + len(line) < 190000), None)
    if page is None: page = []; pages.append(page)
    page.append(line)
for i, page in enumerate(pages, 1):
    open(os.path.join(folder, "Gamabunta%d.luau" % i), "w", encoding="utf-8").write("--!strict\n-- Gamabunta%d (ModuleScript) — ReplicatedStorage > Modules > SeaMeshes\n-- Malha 3D pintada, feita por tools/fauna/gama_dono.py a partir do arquivo .glb enviado pelo dono do jogo. Não edite à mão: quem lê é o módulo SeaMesh.\nreturn {\n%s\n}\n" % (i, "\n".join(page)))
print("Gamabunta", len(lines), "peças,", total, "triângulos,", len(pages), "módulos,", sum(map(len, lines)) // 1024, "KB, %.0fs" % (time.time() - t0))
