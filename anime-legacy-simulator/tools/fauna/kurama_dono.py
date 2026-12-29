# Passa a Kurama dourada do dono do jogo (Kurama_V9.blend) para as malhas do jogo (SeaMeshes/Kurama*) e para o módulo KuramaJuntas.
# Forma, pose, selos, dentes e garras são os do arquivo; aqui só se tira peso e se separa o que mexe: quadril, tronco, cabeça, mandíbula, braços, mãos, dedos, pernas, pés e
# seis gomos em cada uma das nove caudas. O brilho do arquivo muda com a câmera (amarelo de frente, laranja na beira): aqui ele é gravado em cada ponto, como se vê de frente e de trás.
# uso: python -I tools/fauna/kurama_dono.py Kurama_V9.blend src/ReplicatedStorage/Modules
import base64, os, re, struct, sys, time
import bpy
import numpy as np

path, out = sys.argv[1:3]; t0 = time.time(); folder = os.path.join(out, "SeaMeshes")
bpy.ops.wm.open_mainfile(filepath=path, use_scripts=False)
C = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0]], float) # Blender -> Roblox (frente = -Z). D = direita dela = +X no jogo = -x no arquivo
KEEP = {"Kurama • Corpo contínuo": 38000, "Máscara de chakra": 36000} # triângulos que ficam
THIN = {"Friso": .3, "Núcleo": .5, "Boca": .5, "Traço de chakra": .5, "Narina": .4, "Nariz": .5, "Queixo": .6, "Marcas": .6} # enfeites com ponto demais; dentes, garras e caudas vão inteiros
RINGS, GOMOS = 44, 6 # a cauda do arquivo é um tubo de 49 anéis de 44 pontos
srgb = lambda c: np.where(c <= .0031308, c * 12.92, 1.055 * np.maximum(c, 1e-6) ** (1 / 2.4) - .055)
unit = lambda v: np.array(v, float) / np.linalg.norm(v)

def paint(mat, N): # a cor do material do arquivo para cada direção
    nodes = mat.node_tree.nodes; em = next((n for n in nodes if n.type == "EMISSION"), None)
    if em is None: c = np.tile(np.array(next(n for n in nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value[:3]) * 1.4, (len(N), 1))
    else:
        force = em.inputs["Strength"].default_value; ramp = next((n for n in nodes if n.type == "VALTORGB"), None)
        if ramp is None: c = np.tile(np.array(em.inputs["Color"].default_value[:3]) * force, (len(N), 1))
        else:
            front, flank = np.abs(N @ unit((0, -1, .22))), np.abs(N[:, 0]) * .42
            t = np.clip(1 - np.maximum(front, flank), 0, 1) * 1.05; el = ramp.color_ramp.elements; at = [e.position for e in el]
            c = np.stack([np.interp(t, at, [e.color[k] for e in el]) for k in range(3)], 1) * force
    return np.clip(srgb(np.clip(c, 0, 1)), 0, 1) * 255

def grab(o, keep=None): # pontos, normais, cores e triângulos; na divisa de dois materiais o ponto vira dois, para a linha ficar nítida
    dup = o
    if keep:
        count = sum(len(p.vertices) - 2 for p in o.data.polygons)
        if count > keep: mod = o.modifiers.new("Leve", "DECIMATE"); mod.ratio = keep / count; bpy.context.view_layer.update()
    low = dup.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); low.calc_loop_triangles(); n = len(low.vertices)
    P, N, T, M = np.empty(n * 3), np.empty(n * 3), np.empty(len(low.loop_triangles) * 3, int), np.empty(len(low.loop_triangles), int)
    low.vertices.foreach_get("co", P); low.vertices.foreach_get("normal", N); low.loop_triangles.foreach_get("vertices", T); low.loop_triangles.foreach_get("material_index", M)
    m = np.array(o.matrix_world); P = P.reshape(-1, 3) @ m[:3, :3].T + m[:3, 3]; N = N.reshape(-1, 3) @ np.linalg.inv(m[:3, :3]); N /= np.maximum(np.linalg.norm(N, axis=1), 1e-9)[:, None]
    T = T.reshape(-1, 3); T = T[:, ::-1] if np.linalg.det(m[:3, :3]) < 0 else T
    pair, inv = np.unique(T + n * M[:, None], return_inverse=True); who, mat = pair % n, pair // n; K = np.zeros((len(pair), 3))
    for k in np.unique(mat): K[mat == k] = paint(o.material_slots[int(k)].material, N[who[mat == k]])
    return P[who], N[who], K, inv.reshape(T.shape), who

pieces, joints = {}, {"Quadril": np.array([0, .1, 4.7])}
def give(part, P, N, K, T):
    if len(T): used, inv = np.unique(T, return_inverse=True); pieces.setdefault(part, []).append((P[used], N[used], K[used], inv.reshape(T.shape)))
bpy.ops.mesh.primitive_uv_sphere_add(segments=22, ring_count=13, radius=1); sphere = bpy.context.object; ball = sphere.data; ball.calc_loop_triangles()
B = np.array([v.co[:] for v in ball.vertices]); BT = np.array([t.vertices[:] for t in ball.loop_triangles])
bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=8, radius=1); bead = bpy.context.object; bead.data.calc_loop_triangles()
SB, ST = np.array([v.co[:] for v in bead.data.vertices]), np.array([t.vertices[:] for t in bead.data.loop_triangles])
gold = next(m for m in bpy.data.materials if m.name == "Chakra solar")
def lump(part, at, size): # por dentro da junta: dobrando, aparece corpo (com a cor do lado) e não um buraco
    Q = B * size + at; near = np.array([np.linalg.norm(SKIN - q, axis=1).argmin() for q in Q]); give(part, Q, B, TONE[near], BT)

body = bpy.data.objects["Kurama • Corpo contínuo"]; P, N, K, T, _ = grab(body, KEEP[body.name]); SKIN, TONE = P, K
X = np.abs(P[:, 0])
def middle(pick): q = P[pick]; return (q.min(0) + q.max(0)) / 2
planes = {} # corte de cada junta: (ponto, direção para a ponta)
for q, s in (("D", -1), ("E", 1)):
    mine = P[:, 0] * s > 0; arm = mine & (P[:, 2] > 5.4)
    sh, el, wr, tip = [middle(arm & (np.abs(X - x) < .12)) for x in (2.75, 4.6, 6.15, 7.15)]
    hip, knee, hock = np.array([1.35 * s, -.05, 4.55]), np.array([3.3 * s, -.85, 3.05]), np.array([3.87 * s, .42, 1.8])
    joints.update({"Braco" + q: sh, "Ante" + q: el, "Mao" + q: wr, "Dedos" + q: tip, "Coxa" + q: hip, "Canela" + q: knee, "Pe" + q: hock})
    planes.update({"Braco" + q: (sh, unit((s, 0, .5))), "Ante" + q: (el, unit(unit(el - sh) + unit(wr - el))), "Mao" + q: (wr, unit(unit(wr - el) + unit(tip - wr))),
        "Coxa" + q: (hip, unit((s, 0, -.27))), "Canela" + q: (knee, unit(unit(knee - hip) + unit(hock - knee))), "Pe" + q: (hock, unit((0, -.12, -1)))})
joints["Tronco"] = np.array([0, 0, 6.05]); joints["Cabeca"] = np.array([-.08, -1.0, 8.95]); joints["Queixo"] = np.array([-.15, -2.15, 8.42])
def label(Q): # a parte do corpo de cada ponto
    res = np.where(Q[:, 2] > joints["Tronco"][2], "Tronco", "Quadril").astype("U12"); past = lambda n: (Q - planes[n][0]) @ planes[n][1] > 0
    for q, s in (("D", -1), ("E", 1)):
        side = Q[:, 0] * s > 0; up = Q[:, 2] > np.where(np.abs(Q[:, 0]) > 4.9, 4.9, 5.55)
        for n, zone in (("Braco", up), ("Coxa", ~up)):
            limb = side & zone & past(n + q); res[limb] = n + q
            for m in (("Ante", "Mao") if n == "Braco" else ("Canela", "Pe")): limb = limb & past(m + q); res[limb] = m + q
    return res
def split(P, N, K, T): # a face da emenda fica nos dois lados, com a beira enfiada para dentro: dobrando, nenhuma ponta fica de fora
    W = label(P); tuck = P.copy()
    for n, (at, way) in planes.items():
        near = (np.abs((P - at) @ way) < .45) & (np.linalg.norm(P - at, axis=1) < 1.8); axis = at + np.outer((P[near] - at) @ way, way); tuck[near] = axis + (P[near] - axis) * .86
    P = P.copy()
    for n, (at, way) in planes.items(): # a beira do corte também afunda um pouco, aos poucos: o serrilhado fica por baixo da bola da junta
        d = np.abs((P - at) @ way); near = (d < .34) & (np.linalg.norm(P - at, axis=1) < 1.8); axis = at + np.outer((P[near] - at) @ way, way); P[near] = axis + (P[near] - axis) * (.9 + .1 * d[near, None] / .34)
    near = np.abs(P[:, 2] - joints["Tronco"][2]) < .3; axis = joints["Tronco"] * [1, 1, 0] + P[near] * [0, 0, 1]; tuck[near & (np.abs(P[:, 0]) < 2)] = (axis + (P[near] - axis) * .9)[np.abs(P[near][:, 0]) < 2]
    for n in np.unique(W): f = T[(W[T] == n).any(1)]; give(n, np.where((W == n)[:, None], P, tuck), N, K, f)
split(P, N, K, T); W = label(P)
for n, (at, way) in planes.items(): # a bola de cada junta tem a grossura do corpo ali
    far = np.abs((P - at) @ way); ring = P[(far < .12) & (np.linalg.norm(P - at, axis=1) < 1.7)] - at; ring -= np.outer(ring @ way, way); size = np.percentile(np.linalg.norm(ring, axis=1), 25) * .93
    parent = {"Braco": "Tronco", "Ante": "Braco", "Mao": "Ante", "Coxa": "Quadril", "Canela": "Coxa", "Pe": "Canela"}[n[:-1]]; lump(parent + (n[-1] if parent not in ("Tronco", "Quadril") else ""), at, size); print("junta", n, at.round(2), round(float(size), 2))
    if parent == "Tronco": lump(n, at + way * .12, size * 1.1) # o ombro gira muito (nas quatro patas o braço desce): uma bola presa no braço cobre a beira do corte
lump("Quadril", joints["Tronco"], np.array([1.27, .78, .8]))
print("corpo", len(T), "%.0fs" % (time.time() - t0), flush=True)

JAW = re.compile(r"(Queixo|Língua|Dente inferior|Canino inferior|Pré-molar|Contorno)")
for o in [o for o in bpy.data.objects if o.type == "MESH" and o not in (body, sphere, bead)]:
    P, N, K, T, who = grab(o, KEEP.get(o.name) or next((int(sum(len(p.vertices) - 2 for p in o.data.polygons) * k) for n, k in THIN.items() if o.name.startswith(n)), None)); mid = (P.min(0) + P.max(0)) / 2; q = "D" if mid[0] < 0 else "E"
    if (np.cross(P[T[:, 1]] - mid, P[T[:, 2]] - mid) * (P[T[:, 0]] - mid)).sum() < 0: # peça virada do avesso (a pintura dos olhos): o Blender mostra os dois lados, o jogo só o de fora
        T, N = T[:, ::-1], -N; K = np.vstack([K]); print("do avesso:", o.name)
    if o.name.startswith("Cauda"):
        c = chr(64 + int(o.name[-2:])); ring = who // RINGS; last = ring.max(); mean = np.array([P[ring == i].mean(0) for i in range(last + 1)]); each = last / GOMOS
        for g in range(GOMOS):
            name = "Cauda" + c + chr(97 + g); a, b = round(each * g), round(each * (g + 1)); joints[name] = mean[a]
            low = ring[T].min(1); Q = P.copy()
            if g: skirt = ring == a - 1; Q[skirt] = mean[a - 1] + (P[skirt] - mean[a - 1]) * .9 # a beira entra por baixo do gomo anterior: a faixa emenda sem degrau
            give(name, Q, N, K, T[(low >= a - (1 if g else 0)) & ((low < b) | (g == GOMOS - 1))])
            if g: # a bola tem a cor do anel
                size = np.linalg.norm(P[ring == a] - mean[a], axis=1).mean() * .96; near = np.linalg.norm((SB[:, None] * size + mean[a]) - P[None, ring == a], axis=2).argmin(1); give(name, SB * size + mean[a], SB, K[ring == a][near], ST)
        joints["Cauda" + c + "z"] = mean[last]
    elif re.match(r"Garra|Polegar", o.name): give("Dedos" + q if o.name.startswith("Garra") else "Mao" + q, P, N, K, T)
    elif o.name.startswith("Tinta"): split(P, N, K, T) # as linhas dos selos acompanham o braço e a perna
    elif re.match(r"Arco", o.name): give("Pe" + q, P, N, K, T)
    elif re.match(r"Friso|Núcleo|Chama", o.name): give(label(mid[None])[0], P, N, K, T); print(o.name, label(mid[None])[0], end="; ")
    else: give("Queixo" if JAW.match(o.name) else "Cabeca", P, N, K, T)

vec = lambda v: "Vector3.new(%.3f, %.3f, %.3f)" % tuple(v)
def cut(V, F): # um módulo do Roblox guarda até 200 mil letras: peça maior vira pedaços
    if len(V) * 12 + len(F) * 6 < 142000: return [(V, F)]
    mid = V[F, :3].mean(1); order = np.argsort(mid[:, np.argmax(np.ptp(mid, 0))]); half = len(F) // 2; res = []
    for f in (F[order[:half]], F[order[half:]]): used, inv = np.unique(f, return_inverse=True); res += cut(V[used], inv.reshape(f.shape))
    return res
lines, total = [], 0; print()
for name, parts in sorted(pieces.items()):
    V, F, base = [], [], 0
    for P, N, K, T in parts: V.append(np.hstack([P @ C.T, N @ C.T, K])); F.append(T + base); base += len(P)
    V, F = np.vstack(V), np.vstack(F)
    for bit, (v, f) in enumerate(cut(V, F), 1):
        lo, hi = v[:, :3].min(0), v[:, :3].max(0); hi = np.maximum(hi, lo + .05); raw = np.zeros(len(v), dtype=[("p", "<u2", 3), ("n", "i1", 3), ("c", "u1", 3)])
        raw["p"] = np.round((v[:, :3] - lo) / (hi - lo) * 65535); raw["n"] = np.round(np.clip(v[:, 3:6], -1, 1) * 127); raw["c"] = np.clip(v[:, 6:], 0, 255)
        data = struct.pack("<HH", len(v), len(f)) + raw.tobytes() + f.astype("<u2").tobytes(); total += len(f)
        lines.append('\t{ Name = "%s", Joint = %s, Min = %s, Max = %s, Color = Color3.fromRGB(%d, %d, %d), Data = "%s" },' % (name + ("_p%d" % bit if bit > 1 else ""), vec(C @ joints[name]), vec(lo), vec(hi), *v[:, 6:].mean(0), base64.b64encode(data).decode()))
        if not name.startswith("Cauda") or name[-1] == "a": print(name, bit, len(f), lo.round(1), hi.round(1))
for old in os.listdir(folder):
    if re.fullmatch(r"Kurama\d+\.luau", old): os.remove(os.path.join(folder, old))
pages = [[]]
for line in sorted(lines, key=len, reverse=True):
    assert len(line) < 199000, len(line)
    page = next((p for p in pages if sum(map(len, p)) + len(line) < 190000), None)
    if page is None: page = []; pages.append(page)
    page.append(line)
HEAD = "--!strict\n-- %s (ModuleScript) — ReplicatedStorage > Modules%s\n-- %s, feita por tools/fauna/kurama_dono.py a partir do arquivo .blend enviado pelo dono do jogo. Não edite à mão.\n"
for i, page in enumerate(pages, 1):
    open(os.path.join(folder, "Kurama%d.luau" % i), "w", encoding="utf-8").write(HEAD % ("Kurama%d" % i, " > SeaMeshes", "Malha 3D pintada") + "return {\n%s\n}\n" % "\n".join(page))
open(os.path.join(out, "KuramaJuntas.luau"), "w", encoding="utf-8").write(HEAD % ("KuramaJuntas", "", "Lista das juntas da Kurama dourada") + "return {\n%s\n} :: { [string]: Vector3 }\n" % "\n".join("\t%s = %s," % (n, vec(C @ v)) for n, v in sorted(joints.items())))
print("Kurama", len(lines), "peças,", total, "triângulos,", len(pages), "módulos,", sum(map(len, lines)) // 1024, "KB, %.0fs" % (time.time() - t0))
