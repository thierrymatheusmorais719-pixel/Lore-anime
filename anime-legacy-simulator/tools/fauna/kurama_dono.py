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

LONGER = 1.5 # o dono pediu o corpo mais comprido: a barriga e o peito esticam isto, e ombros, braços e cabeça sobem juntos, sem mudar de forma
ease = lambda x: np.clip(x, 0, 1) ** 2 * (3 - 2 * np.clip(x, 0, 1))
def stretch(P):
    x, z = np.abs(P[:, 0]), P[:, 2]; arm = np.where(x > 4.9, 1, ease((x - 1.9) / .8) * ease((z - 5.4) / .8))
    return P + np.outer(np.maximum(ease((z - 5) / 2.6), arm), (0, 0, LONGER))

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
    if not o.name.startswith("Cauda"): P = stretch(P) # depois de pintar: a cor de cada ponto fica a do arquivo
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

body = bpy.data.objects["Kurama • Corpo contínuo"]; P, N, K, T, _ = grab(body, KEEP[body.name]); X = np.abs(P[:, 0])
GOLD = np.array([255, 226, 66.]) # o laranja da beira vale para a pose do arquivo; num braço que gira ele viraria uma faixa queimada na frente. Nos braços a cor é quase uma só
def calm(K, much): return K + (GOLD - K) * (np.clip(much, 0, 1) * (K[:, 0] > 200))[:, None]
K = calm(K, np.where(P[:, 2] > 5.2, .82 * np.clip((X - 1.9) / 1.3, 0, 1), .5 * np.clip((X - 1.6) / 1, 0, 1))); SKIN, TONE = P, K
def middle(pick): q = P[pick]; return (q.min(0) + q.max(0)) / 2
planes = {} # corte de cada junta: (ponto, direção para a ponta)
for q, s in (("D", -1), ("E", 1)):
    mine = P[:, 0] * s > 0; arm = mine & (P[:, 2] > 5.4)
    sh, el, wr, tip = [middle(arm & (np.abs(X - x) < .12)) for x in (2.75, 4.6, 6.15, 7.15)]
    hip, knee, hock = np.array([1.35 * s, -.05, 4.55]), np.array([3.3 * s, -.85, 3.05]), np.array([3.87 * s, .42, 1.8])
    joints.update({"Braco" + q: sh, "Ante" + q: el, "Mao" + q: wr, "Dedos" + q: tip, "Coxa" + q: hip, "Canela" + q: knee, "Pe" + q: hock})
    planes.update({"Braco" + q: (sh, unit((s, 0, .5))), "Ante" + q: (el, unit(unit(el - sh) + unit(wr - el))), "Mao" + q: (wr, unit(unit(wr - el) + unit(tip - wr))),
        "Coxa" + q: (hip, unit((s, 0, -.27))), "Canela" + q: (knee, unit(unit(knee - hip) + unit(hock - knee))), "Pe" + q: (hock, unit((0, -.12, -1)))})
UP_OF = {"Braco": "Tronco", "Ante": "Braco", "Mao": "Ante", "Coxa": "Quadril", "Canela": "Coxa", "Pe": "Canela"}
BENDS = {"Braco": (-.4, 1.15, 16), "Ante": (-.65, .65, 8), "Mao": (-.5, .4, 6), "Canela": (-.55, .55, 6)} # juntas em fatias: cada fatia gira um pouco mais que a anterior, e a dobra sai redonda
joints.update(zip(("Tronco", "Cabeca", "Queixo"), stretch(np.array([[0, 0, 6.05], [-.08, -1.0, 8.95], [-.15, -2.15, 8.42]]))))
def label(Q): # a parte do corpo de cada ponto
    res = np.where(Q[:, 2] > joints["Tronco"][2], "Tronco", "Quadril").astype("U12"); past = lambda n: (Q - planes[n][0]) @ planes[n][1] > 0
    for q, s in (("D", -1), ("E", 1)):
        side = Q[:, 0] * s > 0; up = Q[:, 2] > np.where(np.abs(Q[:, 0]) > 4.9, 4.9, 5.55)
        for n, zone in (("Braco", up), ("Coxa", ~up)):
            limb = side & zone & past(n + q); res[limb] = n + q
            for m in (("Ante", "Mao") if n == "Braco" else ("Canela", "Pe")): limb = limb & past(m + q); res[limb] = m + q
    return res
LIPS = {"Braco": .14, "Ante": .09, "Mao": .07, "Canela": .09} # quanto uma fatia entra na outra: no ombro, que é grosso e gira muito, mais
def trim(P, N, K, T, d): # corta a malha no plano d = 0 e fica com o lado d > 0: a beira sai lisa, sem dente de triângulo
    inside = d[T] > 0; many = inside.sum(1); keep = [T[many == 3]]; base = len(P); more = []
    def edge(a, b): # ponto novo onde a aresta cruza o plano
        nonlocal base
        t = (d[a] / (d[a] - d[b]))[:, None]; more.append([X[a] + (X[b] - X[a]) * t for X in (P, N, K)]); base += len(a); return np.arange(base - len(a), base)
    for lone in (1, 2): # um ponto dentro: sobra um triângulo; dois dentro: sobra um quadrado
        f = T[many == lone]
        if not len(f): continue
        turn = (inside[many == lone] == (lone == 1)).argmax(1); a, b, c = [f[np.arange(len(f)), (turn + i) % 3] for i in range(3)]
        if lone == 1: keep.append(np.stack([a, edge(a, b), edge(a, c)], 1))
        else: x, y = edge(b, a), edge(c, a); keep += [np.stack([x, b, c], 1), np.stack([x, c, y], 1)]
    return [np.vstack([X] + [m[i] for m in more]) for i, X in enumerate((P, N, K))] + [np.vstack(keep)]
def slab(P, N, K, T, at, way, lo=None, hi=None, sink=0.): # a fatia entre dois planos; a sobra que entra na vizinha afunda, para nenhuma beira saltar
    if lo is not None: P, N, K, T = trim(P, N, K, T, (P - at) @ way - lo)
    if hi is not None: P, N, K, T = trim(P, N, K, T, hi - (P - at) @ way)
    if sink:
        d = (P - at) @ way; over = np.zeros(len(P))
        if lo is not None: over = np.maximum(over, lo + sink - d)
        if hi is not None: over = np.maximum(over, d - hi + sink)
        P = P - N * (np.clip(over / sink, 0, 1) * sink * .55)[:, None]
    return P, N, K, T
def split(P, N, K, T): # a face da emenda fica nos dois lados, com a beira enfiada para dentro: dobrando, nenhuma ponta fica de fora
    W = label(P); tuck = P.copy(); full = T; mid = P[T].mean(1); M = label(mid); stay = np.ones(len(T), bool)
    for n, (at, way) in planes.items(): # as fatias saem das duas partes que elas ligam
        if n[:-1] not in BENDS: continue
        lo, hi, count = BENDS[n[:-1]]; up = UP_OF[n[:-1]]; up += "" if up == "Tronco" else n[-1]; d = (mid - at) @ way; wide = (hi - lo) / count; LIP = LIPS[n[:-1]]; joints["Ini" + n], joints["Fim" + n] = at + way * lo, at + way * hi
        near = np.isin(M, (up, n)) & (np.linalg.norm(mid - at, axis=1) < 1.8); e = ((P - at) @ way)[T]; near &= (e.max(1) > lo) & (e.min(1) < hi); stay &= ~near; F = T[near]
        if not len(F): continue
        give(up, *slab(P, N, K, F, at, way, None, lo + LIP, LIP)); give(n, *slab(P, N, K, F, at, way, hi - LIP, None, LIP))
        for k in range(count):
            name = "Dobra" + n + chr(97 + k); joints[name] = at + way * (lo + (k + .5) * wide); give(name, *slab(P, N, K, F, at, way, lo + k * wide - LIP, lo + (k + 1) * wide + LIP, LIP))
    T = T[stay]; M = M[stay]
    for n, (at, way) in planes.items():
        if n[:-1] in BENDS: continue
        near = (np.abs((P - at) @ way) < .45) & (np.linalg.norm(P - at, axis=1) < 1.8); axis = at + np.outer((P[near] - at) @ way, way); tuck[near] = axis + (P[near] - axis) * .86
    P = P.copy()
    for n, (at, way) in [x for x in planes.items() if x[0][:-1] not in BENDS]: # a beira do corte também afunda um pouco, aos poucos: o serrilhado fica por baixo da bola da junta
        d = np.abs((P - at) @ way); near = (d < .34) & (np.linalg.norm(P - at, axis=1) < 1.8); axis = at + np.outer((P[near] - at) @ way, way); P[near] = axis + (P[near] - axis) * (.9 + .1 * d[near, None] / .34)
    near = np.abs(P[:, 2] - joints["Tronco"][2]) < .3; axis = joints["Tronco"] * [1, 1, 0] + P[near] * [0, 0, 1]; tuck[near & (np.abs(P[:, 0]) < 2)] = (axis + (P[near] - axis) * .9)[np.abs(P[near][:, 0]) < 2]
    for n in np.unique(M): # nas juntas em fatias cada face fica de um lado só; nas outras, nos dois
        f = T[(M == n) | ((W[T] == n).any(1) & np.isin(M, [m for m in np.unique(M) if m[:-1] not in ("Braco", "Ante", "Mao", "Canela")]) & (n[:-1] not in ("Braco", "Ante", "Mao", "Canela")))]
        give(n, np.where(((W == n) | (n[:-1] in ("Braco", "Ante", "Mao", "Canela")))[:, None], P, tuck), N, K, f)

# AS PATAS: no lugar das mãos de gente do arquivo entram patas de raposa esculpidas aqui: almofada, quatro dedos arqueados, esporão e garras curvas. Atrás, os dedos e as garras crescem do pé
CLAW = [np.array(c, float) for c in ((255, 176, 38), (214, 96, 16), (70, 24, 14))] # da raiz para a ponta
def tube(part, path, radii, up, color, wide=1., rings=26, sides=18): # um tubo macio por uma curva; wide = mais largo que alto
    path, at = np.array(path, float), np.linspace(0, 1, len(path)); u = np.linspace(0, 1, rings)
    fit = np.polyfit(at, path, min(3, len(path) - 1)); line = np.stack([np.polyval(fit[:, k], u) for k in range(3)], 1); r = np.interp(u, np.linspace(0, 1, len(radii)), radii)
    r = np.convolve(np.pad(r, 2, mode="edge"), [.1, .2, .4, .2, .1], "valid"); r[0] *= .55; r[-1] *= .3
    way = np.gradient(line, axis=0); way /= np.linalg.norm(way, axis=1)[:, None]; side = np.cross(way, up); side /= np.linalg.norm(side, axis=1)[:, None]; top = np.cross(side, way)
    a = np.linspace(0, 2 * np.pi, sides, endpoint=False); ca, sa = np.cos(a)[None, :, None], np.sin(a)[None, :, None]
    Q = (line[:, None] + (side[:, None] * ca * wide + top[:, None] * sa) * r[:, None, None]).reshape(-1, 3)
    slope = np.gradient(r) / np.maximum(np.linalg.norm(np.gradient(line, axis=0), axis=1), 1e-6)
    n = (side[:, None] * ca / wide + top[:, None] * sa - way[:, None] * slope[:, None, None]).reshape(-1, 3); n /= np.linalg.norm(n, axis=1)[:, None]
    i, j = np.meshgrid(np.arange(rings - 1), np.arange(sides), indexing="ij"); p0, p1 = i * sides + j, i * sides + (j + 1) % sides
    F = np.concatenate([np.stack([p0, p1, p0 + sides], -1).reshape(-1, 3), np.stack([p1, p1 + sides, p0 + sides], -1).reshape(-1, 3)])
    Q = np.vstack([Q, line[0], line[-1]]); n = np.vstack([n, -way[0], way[-1]]); e = len(Q) - 2; last = (rings - 1) * sides
    F = np.vstack([F, [[e, (k + 1) % sides, k] for k in range(sides)], [[e + 1, last + k, last + (k + 1) % sides] for k in range(sides)]])
    if (np.cross(Q[F[:, 1]] - Q[F[:, 0]], Q[F[:, 2]] - Q[F[:, 0]]) * n[F].mean(1)).sum() < 0: F = F[:, ::-1]
    give(part, Q, n, color(np.append(np.repeat(u, sides), (0, 1)), n), F)
def fur(up): # dourado que clareia em cima e fica laranja embaixo e nas dobras
    return lambda u, n: np.array([255, 158, 22.]) + (np.array([255, 236, 88.]) - (255, 158, 22)) * ease(.1 + .95 * (n @ up))[:, None] * (.72 + .28 * ease(u * 5))[:, None]
def horn(up): return lambda u, n: np.stack([np.interp(u, (0, .4, 1), [c[k] for c in CLAW]) for k in range(3)], 1) * (.86 + .22 * np.clip(n @ up, 0, 1))[:, None]
def toe(part, root, f, up, side, long, r, claw, splay, drop): # um dedo: nasce baixo, arqueia no nó e pisa na ponta; a garra sai de cima da ponta e desce em curva
    f = unit(f + side * splay); p = lambda a, u: root + f * a * long + up * u
    tube(part, [p(0, 0), p(.34, r * .85), p(.68, r * .6), p(1, -drop)], [r * .95, r * 1.1, r * .98, r * 1.08, r * .8], up, fur(up), 1.06)
    q = lambda a, u: p(1, -drop) + f * (r * .35 + a * claw) + up * (r * .3 + u * claw)
    tube(part, [q(0, 0), q(.4, .1), q(.78, -.08), q(1.04, -.42)], [r * .62, r * .56, r * .4, r * .22, r * .04], up, horn(up), .82, 22, 14)
def lobes(part, blobs, up): # bolhas fundidas numa forma só
    bm = []
    for at, axes, size in blobs: bm.append(B * size @ np.array(axes) + at)
    mesh = bpy.data.meshes.new("pata"); mesh.from_pydata(np.vstack(bm).tolist(), [], np.vstack([BT + i * len(B) for i in range(len(bm))]).tolist()); o = bpy.data.objects.new("Pata", mesh); bpy.context.collection.objects.link(o)
    m = o.modifiers.new("a", "REMESH"); m.mode, m.voxel_size = "VOXEL", .045; m = o.modifiers.new("b", "SMOOTH"); m.factor, m.iterations = .5, 14; m = o.modifiers.new("c", "DECIMATE"); m.ratio = .45; bpy.context.view_layer.update()
    low = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); low.calc_loop_triangles(); Q, n = np.array([v.co[:] for v in low.vertices]), np.array([v.normal[:] for v in low.vertices]); F = np.array([t.vertices[:] for t in low.loop_triangles])
    give(part, Q, n, fur(up)(np.ones(len(Q)), n), F); bpy.data.objects.remove(o)
PAWS = {}
for q, s in (("D", -1), ("E", 1)):
    f, palm = [unit(C.T @ np.array(v)) for v in ((((1.4, -.48, -1.59), (-.67, .11, -.73)) if q == "D" else ((-1.4, -.19, -.53), (.39, .12, -.91))))]
    up = -unit(palm - f * (palm @ f)); side = np.cross(f, up); inner = side if side[2] > 0 else -side # o lado do esporão: o de cima no arquivo, que vira o de dentro quando a pata pisa
    ring = next(o for o in bpy.data.objects if o.name == ("Núcleo.003" if q == "D" else "Núcleo.006")); R = grab(ring)[0]; at = (R.min(0) + R.max(0)) / 2
    mine = (P[T].mean(1)[:, 0] * s > 5) & (((P[T].mean(1) - at) @ f) > .12); T = T[~mine] # sai a mão antiga, do bracelete para a frente
    axes = (f, side, up); base = at + f * .98
    lobes("Mao" + q, [(at + f * .22, axes, (.3, .31, .3)), (at + f * .55, axes, (.45, .47, .31)), (at + f * .86, axes, (.3, .58, .26)), (at + f * .72 - up * .2, axes, (.34, .4, .18))], up)
    joints["Dedos" + q] = base; PAWS[q] = (f, palm)
    for k, far in ((-1.5, .88), (-.5, 1.04), (.5, 1.04), (1.5, .88)): toe("Dedos" + q, base - f * .12 + side * k * .34 - up * .02, f, up, side, far, .235, .82, k * .12, .1)
    toe("Mao" + q, at + f * .42 + inner * .36 - up * .06, f, up, inner, .5, .15, .5, .75, .12)
    ahead, sky, x = np.array([0, -1, 0.]), np.array([0, 0, 1.]), np.array([1, 0, 0.])
    for k, far in ((-1.5, .9), (-.5, 1.04), (.5, 1.04), (1.5, .9)): toe("Pe" + q, np.array([4.18 * s, -.72, .3]) + x * k * .33, ahead, sky, x, far, .27, .74, k * .1, .02)
split(P, N, K, T); W = label(P)
for n, (at, way) in planes.items(): # a bola de cada junta tem a grossura do corpo ali
    far = np.abs((P - at) @ way); ring = P[(far < .12) & (np.linalg.norm(P - at, axis=1) < 1.7)] - at; ring -= np.outer(ring @ way, way); size = np.percentile(np.linalg.norm(ring, axis=1), 25) * (.8 if n[:-1] in BENDS else .93)
    parent = UP_OF[n[:-1]]; lump(parent + (n[-1] if parent not in ("Tronco", "Quadril") else ""), at, size); print("junta", n, at.round(2), round(float(size), 2))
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
    elif re.match(r"Garra|Polegar|Arco", o.name): continue # as garras do arquivo deram lugar às patas esculpidas
    elif o.name.startswith("Tinta"): split(P, N, K, T) # as linhas dos selos acompanham o braço e a perna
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
def pose(f, palm): f = unit(f); up = -unit(np.array(palm) - f * (np.array(palm) @ f)); return np.stack([np.cross(up, -f), up, -f], 1)
for q, s in (("D", 1), ("E", -1)): # altura do pulso com a pata no chão (GuardiaoRaposa.WRIST)
    f, palm = [C @ v for v in PAWS[q]]; turn = pose((.1 * s, -1.4, -1), (0, -1, 0)) @ pose(f, palm).T; g = np.radians(-42 * s); spin = np.array([[np.cos(g), 0, np.sin(g)], [0, 1, 0], [-np.sin(g), 0, np.cos(g)]]); knot, wrist = C @ joints["Dedos" + q], C @ joints["Mao" + q]
    low = [((np.vstack([p[0] for p in pieces[n + q]]) @ C.T - (knot if n == "Dedos" else 0)) @ (spin.T if n == "Dedos" else np.eye(3)) + (knot if n == "Dedos" else 0) - wrist) @ turn.T for n in ("Mao", "Dedos")]
    print("pulso", q, [round(-l[:, 1].min(), 2) for l in low])
print("Kurama", len(lines), "peças,", total, "triângulos,", len(pages), "módulos,", sum(map(len, lines)) // 1024, "KB, %.0fs" % (time.time() - t0))
