# Passa o Santuário Malevolente do dono do jogo (.blend) para as malhas do jogo (SeaMeshes/Templo*). Forma e cores são as do arquivo; aqui só se tira
# peso (bocas, pilares e caveiras penduradas quase inteiros; telhas e ossos, mais), a imagem de 4096 vira cor nos pontos e entra a sombra dos cantos.
# uso: python -I tools/fauna/templo_dono.py Santuario_Malevolente_V2.blend src/ReplicatedStorage/Modules/SeaMeshes
import base64, math, os, re, struct, sys, time
import bpy, bmesh
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

path, folder = sys.argv[1:3]; t0 = time.time()
bpy.ops.wm.open_mainfile(filepath=path, load_ui=False, use_scripts=False)
C = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0]], float) # Blender -> Roblox (a fachada, que é o sul, vira a frente = -Z)
KEEP = [("Palato", .75), ("Língua", 1), ("Incisivos", .5), ("Câmara", 1), ("Hashira", 1), ("Kumimono", .6), ("Taruki", .5), ("Água", .36), ("Ombreiras", .32), ("Sumimune", .55), ("Chifres", .5), ("Hafu", .65),
    ("Entalhes", .5), ("Caveira", 1), ("Pingentes", 1), ("Fachada", .8), ("Fundos", .4), ("Ossada", .6), ("Fragmentos", .5)]
work = [o for o in bpy.context.scene.objects if o.type == "MESH" and o.name != "Estúdio" and not o.hide_render]
img = next(n.image for m in bpy.data.materials if m.users and m.node_tree for n in m.node_tree.nodes if n.type == "TEX_IMAGE" and n.image)
W, H = img.size; px = np.empty(W * H * 4, np.float32); img.pixels.foreach_get(px); px = px.reshape(H, W, 4)[:, :, :3]
print("abriu", len(work), "peças, %.0fs" % (time.time() - t0))
big_v, big_f, off = [], [], 0; raw = {}
def arrays(me, m):
    me.calc_loop_triangles(); n, l, t = len(me.vertices), len(me.loops), len(me.loop_triangles)
    P, L, T, N, U = np.empty(n * 3), np.empty(l, int), np.empty(t * 3, int), np.empty(l * 3), np.empty(l * 2)
    me.vertices.foreach_get("co", P); me.loops.foreach_get("vertex_index", L); me.loop_triangles.foreach_get("loops", T); me.corner_normals.foreach_get("vector", N); me.uv_layers[0].data.foreach_get("uv", U)
    P = P.reshape(-1, 3) @ m[:3, :3].T + m[:3, 3]; N = N.reshape(-1, 3) @ np.linalg.inv(m[:3, :3]); N /= np.maximum(np.linalg.norm(N, axis=1), 1e-9)[:, None]; T = T.reshape(-1, 3)
    return P, L, T[:, ::-1] if np.linalg.det(m[:3, :3]) < 0 else T, N, U.reshape(-1, 2)
for o in work: # o original: de onde saem a cor e a sombra
    P, L, T, N, U = arrays(o.data, np.array(o.matrix_world)); raw[o.name] = (P, L[T], U[T], BVHTree.FromPolygons(P.tolist(), L[T].tolist())); big_v.append(P); big_f.append(L[T] + off); off += len(P)
whole = BVHTree.FromPolygons(np.vstack(big_v).tolist(), np.vstack(big_f).tolist())
for o in work:
    k = next(r for n, r in KEEP if n in o.name)
    if k < 1: mod = o.modifiers.new("Leve", "DECIMATE"); mod.ratio = k
    if "Hashira" in o.name: mod = o.modifiers.new("Veio", "SUBSURF"); mod.subdivision_type = "SIMPLE"; mod.levels = 1 # mais pontos nos pilares: aparece o veio da madeira
deps = bpy.context.evaluated_depsgraph_get()
rng = np.random.default_rng(4); DIRS = rng.normal(size=(20, 3)); DIRS /= np.linalg.norm(DIRS, axis=1)[:, None]
def texel(uv): # média de um quadradinho da imagem
    x, y = (np.clip(uv[:, 0], 0, .9999) * W).astype(int), (np.clip(uv[:, 1], 0, .9999) * H).astype(int)
    return np.mean([px[np.clip(y + b, 0, H - 1), np.clip(x + a, 0, W - 1)] for a in (-2, 0, 2) for b in (-2, 0, 2)], 0)
def paint(name, Q): # cor do original no lugar mais perto de cada ponto
    P, F, UV, tree = raw[name]; uv = np.empty((len(Q), 2))
    for i, q in enumerate(Q.tolist()):
        at, _, f, _ = tree.find_nearest(q); a, b, c = P[F[f]]; v0, v1, v2 = b - a, c - a, np.array(at) - a
        d00, d01, d11, d20, d21 = v0 @ v0, v0 @ v1, v1 @ v1, v2 @ v0, v2 @ v1; den = d00 * d11 - d01 * d01
        w = np.array([1 / 3] * 3) if den < 1e-14 else np.array([0, (d11 * d20 - d01 * d21) / den, (d00 * d21 - d01 * d20) / den])
        if den >= 1e-14: w[0] = 1 - w[1] - w[2]
        w = np.clip(w, .06, None); uv[i] = (w / w.sum()) @ UV[f] # longe da borda do desenho: não pega a cor do vizinho
    return texel(uv)
Vs, Fs, base = [], [], 0
for o in work:
    e = o.evaluated_get(deps); P, L, T, N, _ = arrays(e.to_mesh(), np.array(o.matrix_world)); corners = T.reshape(-1); v = L[corners]
    mid = np.repeat(P[L[T]].mean(1), 3, 0); K = paint(o.name, P[v] * .8 + mid * .2)
    key = np.unique(np.column_stack([v, np.round(N[corners] * 2.2), np.floor(K.mean(1) * 3.2)]), axis=0, return_inverse=True)[1].reshape(-1); n = key.max() + 1; cnt = np.bincount(key, minlength=n)[:, None]
    mean = lambda A: np.column_stack([np.bincount(key, A[:, i], n) for i in range(3)]) / cnt
    p, nn, k = mean(P[v]), mean(N[corners]), mean(K); nn /= np.maximum(np.linalg.norm(nn, axis=1), 1e-9)[:, None]
    shade = np.empty(n)
    for i in range(n): # sombra dos cantos: quantos raios batem em alguma coisa perto
        a, m = Vector(p[i] + nn[i] * .03), nn[i]; shade[i] = sum(whole.ray_cast(a, Vector(d if d @ m > 0 else -d), 1.6)[0] is not None for d in DIRS) / len(DIRS)
    k = np.clip(k * (1 - .5 * shade ** 1.4)[:, None], 0, 1); Vs.append(np.hstack([p @ C.T, nn @ C.T, k * 255])); Fs.append(key.reshape(-1, 3) + base); base += n
    e.to_mesh_clear()
V, F = np.vstack(Vs), np.vstack(Fs); P = V[:, :3]; F = F[np.linalg.norm(np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]), axis=1) > 1e-7]
print("cores e sombra, %d triângulos, %d pontos, %.0fs" % (len(F), len(V), time.time() - t0))
vec = lambda v: "Vector3.new(%.4f, %.4f, %.4f)" % tuple(v)
def cut(V, F): # um módulo do Roblox guarda até 200 mil letras: a malha vira pedaços
    if len(V) * 12 + len(F) * 6 < 142000: return [(V, F)]
    mid = V[F, :3].mean(1); order = np.argsort(mid[:, np.argmax(np.ptp(mid, 0))]); half = len(F) // 2; res = []
    for f in (F[order[:half]], F[order[half:]]): used, inv = np.unique(f, return_inverse=True); res += cut(V[used], inv.reshape(f.shape))
    return res
used, inv = np.unique(F, return_inverse=True); lines = []
for bit, (v, f) in enumerate(cut(V[used], inv.reshape(F.shape)), 1):
    lo, hi = v[:, :3].min(0), v[:, :3].max(0); rec = np.zeros(len(v), dtype=[("p", "<u2", 3), ("n", "i1", 3), ("c", "u1", 3)])
    rec["p"] = np.round((v[:, :3] - lo) / (hi - lo) * 65535); rec["n"] = np.round(np.clip(v[:, 3:6], -1, 1) * 127); rec["c"] = np.clip(np.round(v[:, 6:]), 0, 255)
    data = struct.pack("<HH", len(v), len(f)) + rec.tobytes() + f.astype("<u2").tobytes()
    lines.append('\t{ Name = "Templo%d", Joint = Vector3.new(0, 0, 0), Min = %s, Max = %s, Color = Color3.fromRGB(%d, %d, %d), Data = "%s" },' % (bit, vec(lo), vec(hi), *v[:, 6:].mean(0), base64.b64encode(data).decode()))
for old in os.listdir(folder):
    if re.fullmatch(r"Templo\d+\.luau", old): os.remove(os.path.join(folder, old))
for i, line in enumerate(lines, 1):
    assert len(line) < 199000, len(line)
    open(os.path.join(folder, "Templo%d.luau" % i), "w", encoding="utf-8").write("--!strict\n-- Templo%d (ModuleScript) — ReplicatedStorage > Modules > SeaMeshes\n-- Malha 3D pintada, feita por tools/fauna/templo_dono.py a partir do Santuário Malevolente (.blend) do dono do jogo. Não edite à mão: quem lê é o módulo SeaMesh.\nreturn {\n%s\n}\n" % (i, line))
print("Templo", len(lines), "peças,", len(F), "triângulos,", sum(map(len, lines)) // 1024, "KB, tamanho", V[:, :3].min(0).round(2), V[:, :3].max(0).round(2), "%.0fs" % (time.time() - t0))
