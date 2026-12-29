# Passa o Gamabunta do dono do jogo (Gamabunta_V6.glb) para as malhas do jogo (SeaMeshes/Gamabunta*). Forma, pose e cores são as do arquivo;
# aqui só se tira peso e se separa o que mexe: cabeça (com o cachimbo), braços com as mangas e pernas.
# uso: python -I tools/fauna/gama_dono.py Gamabunta_V6.glb src/ReplicatedStorage/Modules/SeaMeshes
import base64, os, re, struct, sys, time
import bpy
import numpy as np

path, folder = sys.argv[1:3]; t0 = time.time()
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=path)
C = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0]], float) # Blender -> Roblox (frente = -Z)
# número do objeto no arquivo -> parte do jogo e triângulos que ficam
PARTS = {"01": ("Cabeca", 36000), "02": ("Cabeca", 15000), "03": ("Corpo", 7000), "04": ("Corpo", 3600), "05": ("Corpo", 20000), "06": ("Perna", 9500), "07": ("Braco", 6000), "08": ("Braco", 11500), "09": ("Cabeca", 5400), "10": ("Corpo", 8000)}
joints = {"Cabeca": (0, .4, 5.6), "BracoD": (-3.6, -.6, 6.0), "BracoE": (3.6, -.6, 6.0), "PernaD": (-2.6, 1.8, 1.8), "PernaE": (2.6, 1.8, 1.8)}
srgb = lambda c: np.where(c <= .0031308, c * 12.92, 1.055 * np.maximum(c, 1e-6) ** (1 / 2.4) - .055)
pieces = {}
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
    pieces.setdefault(part, []).append((P[L[first]], N[L[first]], K[first] * 3., T))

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
