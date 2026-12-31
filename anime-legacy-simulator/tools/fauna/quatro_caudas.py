"""Passa a forma de QUATRO CAUDAS do dono do jogo (QuatroCaudas_R6_OlhosRedondos.glb) para as malhas do jogo (SeaMeshes/QuatroCaudas*).
Forma, rosto e pintura são os do arquivo. O Roblox não recebe a imagem por aqui: a pintura vai para os vértices, e as peças de poucos pontos são subdivididas para caber nela.
Os gomos (Gomo1..32) são as fatias das caudas que se dobram, da base à ponta. Cada peça fica medida a partir da junta dela.
Uso: python -I tools/fauna/quatro_caudas.py QuatroCaudas_R6_OlhosRedondos.glb src/ReplicatedStorage/Modules/SeaMeshes"""
import base64, io, json, os, re, struct, sys
import numpy as np
from PIL import Image
from scipy import ndimage

path, folder = sys.argv[1:3]
raw = open(path, "rb").read(); size = struct.unpack_from("<I", raw, 12)[0]; doc = json.loads(raw[20:20 + size]); data = raw[20 + size + 8:]
KIND, WIDE = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}, {"SCALAR": 1, "VEC2": 2, "VEC3": 3}
def read(i):
    a = doc["accessors"][i]; v = doc["bufferViews"][a["bufferView"]]; n = WIDE[a["type"]]; assert "byteStride" not in v
    return np.frombuffer(data, KIND[a["componentType"]], a["count"] * n, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, n)
view = doc["bufferViews"][doc["images"][0]["bufferView"]]; skin = np.asarray(Image.open(io.BytesIO(data[view.get("byteOffset", 0):][:view["byteLength"]])).convert("RGB"), float)
# nome no arquivo -> nome no jogo, junta (studs, pés em y = 0) e quantas vezes cada triângulo é dividido em quatro
PARTS = {"K4Tronco": ("Tronco", (0, 3, 0), 2), "K4BracoD": ("BracoD", (1.5, 3, 0), 2), "K4BracoE": ("BracoE", (-1.5, 3, 0), 2), "K4PernaD": ("PernaD", (.5, 1, 0), 2), "K4PernaE": ("PernaE", (-.5, 1, 0), 2),
    "K4Cabeca": ("Cabeca", (0, 4.5, 0), 0), "K4Luz": ("Glow", (0, 4.5, 0), 0), "K4Cauda1": ("Cauda1", (.32, 2.38888, .27), 0), "K4Cauda2": ("Cauda2", (.133, 2.58934, .257), 0),
    "K4Cauda3": ("Cauda3", (-.1664, 2.53794, .315), 0), "K4Cauda4": ("Cauda4", (-.3337, 2.348788, .283), 0)}
def split(P, N, U, T):
    E = np.sort(np.vstack([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]), 1); one, inv = np.unique(E, axis=0, return_inverse=True); m = inv.reshape(3, -1).T + len(P); mid = lambda A: np.vstack([A, A[one].mean(1)])
    a, b, c = T.T; x, y, z = m.T; return mid(P), mid(N), mid(U), np.vstack([np.column_stack(q) for q in ((a, x, z), (x, b, y), (z, y, c), (x, y, z))])
def paint(U, soft): # a cor média em volta de cada ponto: o grão da pintura menor que a distância entre os pontos viraria chuvisco
    img = np.dstack([ndimage.gaussian_filter(skin[..., k], soft) for k in range(3)]); h, w = skin.shape[:2]
    return np.column_stack([ndimage.map_coordinates(img[..., k], [U[:, 1] * h - .5, U[:, 0] * w - .5], order=1, mode="nearest") for k in range(3)])
pieces = {}
for node in doc["nodes"]:
    name, joint, deep = PARTS[node["name"]]; prim = doc["meshes"][node["mesh"]]["primitives"][0]; at = prim["attributes"]
    P, N, T = read(at["POSITION"]).astype(float) + node["translation"] - np.array(joint), read(at["NORMAL"]).astype(float), read(prim["indices"]).reshape(-1, 3).astype(int)
    if "TEXCOORD_0" not in at: pieces[name] = (P, N, np.full((len(P), 3), 255.), T); continue
    U = read(at["TEXCOORD_0"]).astype(float)
    for _ in range(deep): P, N, U, T = split(P, N, U, T)
    pieces[name] = (P, N / np.maximum(np.linalg.norm(N, axis=1), 1e-9)[:, None], np.clip(paint(U, 5) * 1.35, 0, 255), T)
# os gomos: fatias exatas de uma cauda só, da base (1) à ponta (GOMOS), com a grossura da conta do QuatroCaudas.luau. Cada fatia já nasce com o afinamento, a normal e a cor do lugar dela:
# encostadas, formam uma superfície lisa. Nas duas bocas ela entra um pouco na vizinha, para a curva não abrir fresta. Medida: largura média = 1, comprimento = 1, ponta em -Z.
# A cor é o degradê do arquivo: miolo escuro e beirada acesa. A beirada são duas cascas viradas do avesso, que só aparecem em volta da silhueta, cada uma mais clara que a de dentro
GOMOS, around, over = 36, 18, .3
place = lambda q: q * (1.3 - .3 * q) # onde cada fatia começa: mais curtas perto da ponta, que é onde a cauda mais dobra
thick = lambda u: .35 * (1 - u) + .675 * np.sin(np.pi * np.clip(u, 0, 1)) ** .85 + .026
def slice_(g, rows, fat, extra, near, far, back):
    a, b = place(g / GOMOS), place((g + 1) / GOMOS); wide = thick(a) + thick(b); long = 7.6 * (b - a) / wide # 7.6 = comprimento de uma cauda, em studs: só para a inclinação da normal
    z = np.concatenate([[-over], np.linspace(0, 1, rows + 1), [1 + over]]); P, N, C = [], [], []
    for q in z:
        u = np.clip(a + (b - a) * q, 0, 1); r = thick(u) / wide * fat * (1 if 0 <= q <= 1 else .965) + extra / wide; slope = (thick(min(u + .004, 1)) - thick(max(u - .004, 0))) / .008 * (b - a) / wide / long
        for j in range(around + 1): t = 2 * np.pi * j / around; P.append((r * np.cos(t), r * np.sin(t), .5 - q)); N.append((np.cos(t), np.sin(t), slope)); C.append(np.array(near) * (1 - u) + np.array(far) * u)
    w = around + 1; T = [t for i in range(len(z) - 1) for j in range(around) for t in ((i * w + j, i * w + j + 1, (i + 1) * w + j), (i * w + j + 1, (i + 1) * w + j + 1, (i + 1) * w + j))]
    P, N, C, T = np.array(P), np.array(N), np.array(C, float), np.array(T); N /= np.linalg.norm(N, axis=1)[:, None]
    if g == GOMOS - 1: # a ponta fecha
        tip = len(P); ring = (len(z) - 1) * w; P = np.vstack([P, (0, 0, -.5 - over * 1.6)]); N = np.vstack([N, (0, 0, -1)]); C = np.vstack([C, far]); T = np.vstack([T, [(ring + j, ring + j + 1, tip) for j in range(around)]])
    out = (np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]) * N[T].mean(1)).sum() > 0
    return P, -N if back else N, C, T if out != back else T[:, ::-1]
for g in range(GOMOS):
    parts = [slice_(g, 3, .93, 0, (72, 0, 4), (112, 2, 8), False), slice_(g, 1, 1, 0, (150, 5, 10), (186, 10, 14), True), slice_(g, 1, 1, .045, (255, 30, 24), (255, 40, 30), True)]; at = np.cumsum([0] + [len(p[0]) for p in parts])
    pieces["Gomo%d" % (g + 1)] = tuple(np.vstack([p[k] for p in parts]) for k in range(3)) + (np.vstack([p[3] + o for p, o in zip(parts, at)]),)

vec, lines, total = lambda v: "Vector3.new(%.4f, %.4f, %.4f)" % tuple(v), [], 0
for name, (P, N, K, T) in pieces.items():
    lo, hi = P.min(0), P.max(0); buf = np.zeros(len(P), dtype=[("p", "<u2", 3), ("n", "i1", 3), ("c", "u1", 3)])
    buf["p"] = np.round((P - lo) / (hi - lo) * 65535); buf["n"] = np.round(np.clip(N, -1, 1) * 127); buf["c"] = np.clip(np.round(K), 0, 255); total += len(T)
    lines.append('\t{ Name = "%s", Min = %s, Max = %s, Color = Color3.fromRGB(%d, %d, %d), Data = "%s" },' % (name, vec(lo), vec(hi), *K.mean(0), base64.b64encode(struct.pack("<HH", len(P), len(T)) + buf.tobytes() + T.astype("<u2").tobytes()).decode()))
    print("%-8s %6d pontos %6d triângulos  %s" % (name, len(P), len(T), (hi - lo).round(2)))
pages = [[]]
for line in lines: # um módulo do Roblox guarda até 200 mil letras
    if sum(map(len, pages[-1])) + len(line) > 190000 and pages[-1]: pages.append([])
    pages[-1].append(line)
for f in os.listdir(folder):
    if re.fullmatch(r"QuatroCaudas\d+\.luau", f): os.remove(os.path.join(folder, f))
for i, page in enumerate(pages, 1):
    open(os.path.join(folder, "QuatroCaudas%d.luau" % i), "w", encoding="utf-8").write("--!strict\n-- QuatroCaudas%d (ModuleScript) — ReplicatedStorage > Modules > SeaMeshes\n-- Malha 3D pintada, feita por tools/fauna/quatro_caudas.py a partir do arquivo .glb enviado pelo dono do jogo. Não edite à mão.\nreturn {\n" % i + "\n".join(page) + "\n}\n")
print(total, "triângulos em", len(pages), "módulos", [sum(map(len, p)) for p in pages])
