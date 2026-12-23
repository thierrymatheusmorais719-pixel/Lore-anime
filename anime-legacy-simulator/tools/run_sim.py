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
import os, re, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "src")
ENV = "local task, os, typeof, warn = SIM.task, SIM.os, SIM.typeof, SIM.warn\n"

def wrap(path):
    code = open(path, encoding="utf-8").read()
    code = re.sub(r"^--!\w+\s*$", "", code, flags=re.M)
    code = re.sub(r"\bexport type\b", "type", code)
    return "function(script)\n" + ENV + code + "\nend"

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
        elif os.path.isdir(os.path.join(mods, f)): # pasta de módulos (CarMeshes)
            tree.append('local Mod_%s = Instance.new("Folder"); Mod_%s.Name = "%s"; Mod_%s.Parent = Modules' % (f, f, f, f))
            for g in sorted(os.listdir(os.path.join(mods, f))):
                tree.append('SIM.module(Mod_%s, "%s", %s)' % (f, g[:-5], wrap(os.path.join(mods, f, g))))
    sss = os.path.join(SRC, "ServerScriptService")
    # MapBuilder primeiro (como no Roblox, a ordem não é garantida; os outros esperam Workspace.Islands)
    for f in sorted(os.listdir(sss), key=lambda n: (n != "MapBuilder.server.luau", n)):
        full = os.path.join(sss, f)
        if os.path.isdir(full): # pasta de um sistema (Maps, Vehicles): módulos antes dos scripts
            tree.append('local Dir_%s = Instance.new("Folder"); Dir_%s.Name = "%s"; Dir_%s.Parent = SSS' % (f, f, f, f))
            for g in sorted(os.listdir(full), key=lambda n: (n.endswith(".server.luau"), n)):
                code = wrap(os.path.join(full, g))
                if g.endswith(".server.luau"):
                    tree.append('table.insert(GAME.server, SIM.script(Dir_%s, "Script", "%s", %s))' % (f, g[:-len(".server.luau")], code))
                else:
                    tree.append('SIM.module(Dir_%s, "%s", %s)' % (f, g[:-5], code))
        elif f.endswith(".server.luau"):
            tree.append('table.insert(GAME.server, SIM.script(SSS, "Script", "%s", %s))' % (f[:-len(".server.luau")], wrap(full)))
        elif f.endswith(".luau"):
            tree.append('SIM.module(SSS, "%s", %s)' % (f[:-5], wrap(full)))
    sps = os.path.join(SRC, "StarterPlayerScripts")
    for f in sorted(os.listdir(sps)):
        if f.endswith(".client.luau"):
            tree.append('table.insert(GAME.client, SIM.script(nil, "LocalScript", "%s", %s))' % (f[:-len(".client.luau")], wrap(os.path.join(sps, f))))
    parts.append("\n".join(tree))
    parts.append(ENV + open(scenario, encoding="utf-8").read())
    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False, encoding="utf-8") as fh:
        fh.write("\n\n".join(parts))
        bundle = fh.name
    sys.exit(subprocess.run([luau, bundle]).returncode)

if __name__ == "__main__":
    main()
