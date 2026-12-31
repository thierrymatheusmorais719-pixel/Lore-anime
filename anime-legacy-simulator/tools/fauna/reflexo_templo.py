# O REFLEXO do Santuário Malevolente na água do domínio: a fachada do templo (malhas SeaMeshes/Templo*, do arquivo do dono do jogo) vista de frente e fatiada em faixas deitadas.
# Cada faixa guarda uma altura do templo; no jogo (VfxAgua) elas se esticam no piso conforme a câmera, que é a conta de um espelho d'água de verdade, e ondulam.
# uso: python -I tools/fauna/reflexo_templo.py src/ReplicatedStorage/Modules/SeaMeshes
import base64, os, re, struct, sys
import numpy as np
folder = sys.argv[1]; CELL, ROWS = 0.085, 4 # tamanho de cada quadradinho e quantas fileiras deles há em cada faixa
three = lambda s, k: np.array([float(x) for x in re.search(k + r" = Vector3\.new\(([^)]*)\)", s).group(1).split(",")])
P, K, F, off = [], [], [], 0
for name in sorted(os.listdir(folder)):
    if not re.fullmatch(r"Templo\d+\.luau", name): continue
    s = open(os.path.join(folder, name), encoding="utf-8").read(); raw = base64.b64decode(re.search(r'Data = "([^"]*)"', s).group(1)); n, m = struct.unpack("<HH", raw[:4])
    rec = np.frombuffer(raw, np.dtype([("p", "<u2", 3), ("n", "i1", 3), ("c", "u1", 3)]), n, 4); lo, hi = three(s, "Min"), three(s, "Max")
    P.append(lo + rec["p"] / 65535 * (hi - lo)); K.append(rec["c"].astype(float)); F.append(np.frombuffer(raw, "<u2", m * 3, 4 + n * 12).reshape(-1, 3).astype(int) + off); off += n
P, K, F = np.vstack(P), np.vstack(K), np.vstack(F); wide = np.abs(P[:, 0]).max(); top = P[:, 1].max(); SUB = 3
W, H = int(np.ceil(wide / CELL)) * 2, int(np.ceil(top / CELL / ROWS)) * ROWS; w, h = W * SUB, H * SUB; step = CELL / SUB
deep, img = np.full((h, w), 1e9), np.zeros((h, w, 3)) # foto de frente: fica o que está mais perto de quem olha (-Z)
for t in F:
    q = P[t]; x, y = q[:, 0] / step + w / 2, q[:, 1] / step
    x0, x1, y0, y1 = max(0, int(x.min())), min(w - 1, int(x.max()) + 1), max(0, int(y.min())), min(h - 1, int(y.max()) + 1)
    if x1 < x0 or y1 < y0: continue
    gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + .5, np.arange(y0, y1 + 1) + .5); den = (y[1] - y[2]) * (x[0] - x[2]) + (x[2] - x[1]) * (y[0] - y[2])
    if abs(den) < 1e-9: continue
    a = ((y[1] - y[2]) * (gx - x[2]) + (x[2] - x[1]) * (gy - y[2])) / den; b = ((y[2] - y[0]) * (gx - x[2]) + (x[0] - x[2]) * (gy - y[2])) / den; c = 1 - a - b
    z = a * q[0, 2] + b * q[1, 2] + c * q[2, 2]; win = deep[y0:y1 + 1, x0:x1 + 1]; hit = (a >= 0) & (b >= 0) & (c >= 0) & (z < win)
    win[hit] = z[hit]; img[y0:y1 + 1, x0:x1 + 1][hit] = (a[..., None] * K[t[0]] + b[..., None] * K[t[1]] + c[..., None] * K[t[2]])[hit]
seen = (deep < 1e8).reshape(H, SUB, W, SUB); cover = seen.sum((1, 3)); color = (img.reshape(H, SUB, W, SUB, 3) * seen[..., None]).sum((1, 3)) / np.maximum(cover, 1)[..., None]
full = cover >= SUB * SUB / 2; vec = lambda v: "Vector3.new(%.4f, %.4f, %.4f)" % tuple(v); total = 0; lines = []
for i in range(H // ROWS):
    ids, V, T = {}, [], []
    def corner(r, x): # a cor de cada canto é a média dos quadradinhos em volta
        if (r, x) not in ids:
            near = [color[a, b] for a in (r - 1, r) for b in (x - 1, x) if 0 <= a < H and 0 <= b < W and full[a, b]]
            ids[r, x] = len(V); V.append([(x - W / 2) * CELL, .01 * (-1) ** (r + x), -(r - i * ROWS) * CELL, *np.mean(near, 0)])
        return ids[r, x]
    for r in range(i * ROWS, (i + 1) * ROWS):
        for x in range(W):
            if full[r, x]: a, b, c, d = corner(r, x), corner(r, x + 1), corner(r + 1, x + 1), corner(r + 1, x); T += [(a, b, c), (a, c, d)]
    for x, z in ((-wide, 0), (wide, -ROWS * CELL)): # um grão em cada canto deixa todas as faixas com a mesma medida
        n = len(V); g = -.004 * np.sign(x); V += [[x, 0, z, 9, 6, 6], [x + g, 0, z, 9, 6, 6], [x, 0, z + (-.004 if z == 0 else .004), 9, 6, 6]]; T.append((n, n + 1, n + 2))
    n = len(V); V = np.array(V); lo, hi = np.array([-wide, -.01, -ROWS * CELL]), np.array([wide, .01, 0]); rec = np.zeros(n, np.dtype([("p", "<u2", 3), ("n", "i1", 3), ("c", "u1", 3)]))
    rec["p"] = np.round(np.clip((V[:, :3] - lo) / (hi - lo), 0, 1) * 65535); rec["n"] = (0, 127, 0); rec["c"] = np.clip(V[:, 3:], 0, 255)
    data = struct.pack("<HH", n, len(T)) + rec.tobytes() + np.array(T, "<u2").tobytes(); total += len(T)
    lines.append('\t{ Name = "Reflexo%d", Joint = Vector3.new(0, 0, 0), Min = %s, Max = %s, Color = Color3.fromRGB(90, 70, 60), Data = "%s" },' % (i + 1, vec(lo), vec(hi), base64.b64encode(data).decode()))
files, now = [[]], 0
for line in lines:
    if now + len(line) > 190000: files.append([]); now = 0
    files[-1].append(line); now += len(line)
for i, part in enumerate(files, 1):
    open(os.path.join(folder, "Reflexo%d.luau" % i), "w", encoding="utf-8").write("--!strict\n-- Reflexo%d (ModuleScript) — ReplicatedStorage > Modules > SeaMeshes\n-- O reflexo do Santuário Malevolente na água, feito por tools/fauna/reflexo_templo.py a partir das malhas Templo*. Não edite à mão: quem lê é o módulo SeaMesh.\nreturn {\n%s\n}\n" % (i, "\n".join(part)))
print("Reflexo:", len(lines), "faixas de", ROWS * CELL, "|", total, "triângulos |", len(files), "arquivos | largura", round(wide * 2, 2), "altura", round(top, 2), "frente", P[:, 2].min().round(2))
if len(sys.argv) > 2: from PIL import Image; Image.fromarray(np.where(full[..., None], color, [40, 90, 140]).astype("u1")[::-1]).resize((W * 5, H * 5)).save(sys.argv[2])
