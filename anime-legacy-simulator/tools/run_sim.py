#!/usr/bin/env python3
"""Roda os scripts REAIS de src/ num simulador do Roblox (FORA do Roblox Studio).

Monta um único arquivo Luau com:
  tools/roblox_mock.luau   tipos do Roblox (Vector3, CFrame, Instance...) em Luau puro
  tools/sim_runtime.luau   relógio virtual, task.*, Players, DataStore em memória, física mínima
  tools/sim_anime.luau     árvore do jogo, require(ModuleScript), WaitForChild com espera
  cada script de src/ como função (ModuleScript / Script / LocalScript)
  e o cenário pedido (tools/sim_scenarios.luau por padrão), executado com o CLI oficial `luau`.

Uso: python3 tools/run_sim.py [caminho/do/luau] [cenario.luau]
O simulador NÃO é o Roblox: não há renderização, colisão real, rede, nem o motor de física.
"""
import json, os, re, struct, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "src")
ENV = "local task, os, typeof, warn = SIM.task, SIM.os, SIM.typeof, SIM.warn\n"

def wrap(path):
    code = open(path, encoding="utf-8").read()
    code = re.sub(r"^--!\w+\s*$", "", code, flags=re.M)
    code = re.sub(r"\bexport type\b", "type", code)
    return "function(script)\n" + ENV + code + "\nend"

def skins_lua():
    """nome, centro e tamanho de cada malha dos modelos/*.glb (lidos do próprio arquivo)"""
    folder, out = os.path.join(HERE, "..", "modelos"), []
    for f in sorted(os.listdir(folder)) if os.path.isdir(folder) else []:
        if not f.endswith(".glb"):
            continue
        raw = open(os.path.join(folder, f), "rb").read()
        g = json.loads(raw[20:20 + struct.unpack("<I", raw[12:16])[0]])
        rows = []
        for n in g["nodes"]:
            if "mesh" in n:
                acc = [g["accessors"][p["attributes"]["POSITION"]] for p in g["meshes"][n["mesh"]]["primitives"]]
                lo = [min(a["min"][i] for a in acc) for i in range(3)]
                hi = [max(a["max"][i] for a in acc) for i in range(3)]
                t = n.get("translation", [0, 0, 0])
                assert not {"rotation", "scale", "matrix"} & set(n), (f, n["name"])
                rows.append('{"%s",%s}' % (n["name"], ",".join("%.5f" % v for v in [t[i] + (lo[i] + hi[i]) / 2 for i in range(3)] + [hi[i] - lo[i] for i in range(3)])))
        out.append("%s={%s}" % (f[:-4], ",".join(rows)))
    return "SIM.skins = {" + ",\n".join(out) + "}"

def main():
    args = sys.argv[1:]
    luau = args[0] if args else "luau"
    scenario = args[1] if len(args) > 1 else os.path.join(HERE, "sim_scenarios.luau")
    parts = [open(os.path.join(HERE, f), encoding="utf-8").read() for f in ("roblox_mock.luau", "sim_runtime.luau", "sim_anime.luau")]
    tree = ["local RS = game:GetService('ReplicatedStorage')",
            "local SSS = game:GetService('ServerScriptService')",
            "local Modules = Instance.new('Folder'); Modules.Name = 'Modules'; Modules.Parent = RS",
            "GAME = { server = {}, client = {} }"]
    mods = os.path.join(SRC, "ReplicatedStorage", "Modules")
    for f in sorted(os.listdir(mods)):
        if f.endswith(".luau"):
            tree.append('SIM.module(Modules, "%s", %s)' % (f[:-5], wrap(os.path.join(mods, f))))
    sss = os.path.join(SRC, "ServerScriptService")
    # MapBuilder primeiro (como no Roblox, a ordem não é garantida; os outros esperam Workspace.Islands)
    for f in sorted(os.listdir(sss), key=lambda n: (n != "MapBuilder.server.luau", n)):
        full = os.path.join(sss, f)
        if f.endswith(".server.luau"):
            tree.append('table.insert(GAME.server, SIM.script(SSS, "Script", "%s", %s))' % (f[:-len(".server.luau")], wrap(full)))
        elif f.endswith(".luau"):
            tree.append('SIM.module(SSS, "%s", %s)' % (f[:-5], wrap(full)))
    sps = os.path.join(SRC, "StarterPlayerScripts")
    for f in sorted(os.listdir(sps)):
        if f.endswith(".client.luau"):
            tree.append('table.insert(GAME.client, SIM.script(nil, "LocalScript", "%s", %s))' % (f[:-len(".client.luau")], wrap(os.path.join(sps, f))))
    parts.append(skins_lua())
    parts.append("\n".join(tree))
    parts.append(ENV + open(scenario, encoding="utf-8").read())
    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False, encoding="utf-8") as fh:
        fh.write("\n\n".join(parts))
        bundle = fh.name
    sys.exit(subprocess.run([luau, bundle]).returncode)

if __name__ == "__main__":
    main()
