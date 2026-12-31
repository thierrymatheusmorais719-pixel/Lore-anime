"""Grava as malhas da forma de QUATRO CAUDAS (SeaMeshes/QuatroCaudas*): o corpo, a cabeça e as caudas desenhados no fera_corpo.py.
Os gomos (Gomo1..36) são as fatias das caudas que se dobram, da base à ponta. Cada peça fica medida a partir da junta dela.
Uso: python tools/fauna/quatro_caudas.py src/ReplicatedStorage/Modules/SeaMeshes"""
import base64, os, re, struct, sys
import numpy as np
import fera_corpo as fera

folder = sys.argv[1]
pieces = {**fera.corpo(), **fera.longe(), **fera.gomos()}
vec, lines, total = lambda v: "Vector3.new(%.4f, %.4f, %.4f)" % tuple(v), [], 0
for name, (P, N, K, T) in pieces.items():
    lo, hi = P.min(0), P.max(0); buf = np.zeros(len(P), dtype=[("p", "<u2", 3), ("n", "i1", 3), ("c", "u1", 3)])
    buf["p"] = np.round((P - lo) / (hi - lo) * 65535); buf["n"] = np.round(np.clip(N, -1, 1) * 127); buf["c"] = np.clip(np.round(K), 0, 255); total += len(T) * (4 if name.startswith("Gomo") else 0 if name.startswith("Cauda") else 1)
    lines.append('\t{ Name = "%s", Min = %s, Max = %s, Color = Color3.fromRGB(%d, %d, %d), Data = "%s" },' % (name, vec(lo), vec(hi), *np.clip(K.mean(0), 0, 255), base64.b64encode(struct.pack("<HH", len(P), len(T)) + buf.tobytes() + T.astype("<u2").tobytes()).decode()))
    if not name.startswith("Gomo") or name in ("Gomo1", "Gomo36"): print("%-8s %6d pontos %6d triângulos  %s" % (name, len(P), len(T), (hi - lo).round(2)))
pages = [[]]
for line in lines: # um módulo do Roblox guarda até 200 mil letras
    if sum(map(len, pages[-1])) + len(line) > 190000 and pages[-1]: pages.append([])
    pages[-1].append(line)
for f in os.listdir(folder):
    if re.fullmatch(r"QuatroCaudas\d+\.luau", f): os.remove(os.path.join(folder, f))
for i, page in enumerate(pages, 1):
    open(os.path.join(folder, "QuatroCaudas%d.luau" % i), "w", encoding="utf-8").write("--!strict\n-- QuatroCaudas%d (ModuleScript) — ReplicatedStorage > Modules > SeaMeshes\n-- Malha 3D pintada, feita por tools/fauna/quatro_caudas.py. Não edite à mão.\nreturn {\n%s\n}\n" % (i, "\n".join(page)))
print(total, "triângulos no corpo inteiro, em", len(pages), "módulos", [sum(map(len, p)) for p in pages])
