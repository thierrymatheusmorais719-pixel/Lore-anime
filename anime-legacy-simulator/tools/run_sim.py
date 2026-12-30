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
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "modelos"))
from no_simulador import modelos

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
    tree.append(modelos()) # os modelos prontos (.rbxmx) que o Rojo põe em ReplicatedStorage > Modelos
    mods = os.path.join(SRC, "ReplicatedStorage", "Modules")
    for f in sorted(os.listdir(mods)):
        if f.endswith(".luau"):
            tree.append('SIM.module(Modules, "%s", %s)' % (f[:-5], wrap(os.path.join(mods, f))))
        elif os.path.isdir(os.path.join(mods, f)): # pasta de módulos (CarMeshes)
            tree.append('local Mod_%s = Instance.new("Folder"); Mod_%s.Name = "%s"; Mod_%s.Parent = Modules' % (f, f, f, f))
            for g in sorted(os.listdir(os.path.join(mods, f))):
                tree.append('SIM.module(Mod_%s, "%s", %s)' % (f, g[:-5], wrap(os.path.join(mods, f, g))))
    count = [0]
    def walk(folder, parent, kind): # pastas dentro de pastas; em cada uma, módulos antes dos scripts
        suffix = ".server.luau" if kind == "Script" else ".client.luau"
        scripts = []
        for f in sorted(os.listdir(folder)):
            full = os.path.join(folder, f)
            if os.path.isdir(full):
                count[0] += 1
                var = "DIRS[%d]" % count[0]
                tree.append('%s = Instance.new("Folder"); %s.Name = "%s"; %s.Parent = %s' % (var, var, f, var, parent))
                scripts += walk(full, var, kind)
            elif f.endswith(suffix):
                scripts.append((f[:-len(suffix)], parent, wrap(full)))
            elif f.endswith(".luau"):
                tree.append('SIM.module(%s, "%s", %s)' % (parent, f[:-5], wrap(full)))
        return scripts
    tree.append("local DIRS = {}")
    # MapBuilder primeiro (como no Roblox, a ordem não é garantida; os outros esperam Workspace.Islands)
    for name, parent, code in sorted(walk(os.path.join(SRC, "ServerScriptService"), "SSS", "Script"), key=lambda t: (t[0] != "MapBuilder", t[0])):
        tree.append('table.insert(GAME.server, SIM.script(%s, "Script", "%s", %s))' % (parent, name, code))
    for name, _, code in sorted(walk(os.path.join(SRC, "StarterPlayerScripts"), "nil", "LocalScript"), key=lambda t: t[0]):
        tree.append('table.insert(GAME.client, SIM.script(nil, "LocalScript", "%s", %s))' % (name, code))
    parts.append("\n".join(tree))
    test = open(scenario, encoding="utf-8").read()
    if "-- COM PODERES APOSENTADOS" in test:  # o código destes poderes continua no jogo; o teste liga os três de volta só no simulador
        old = "local RETIRED = { InfinitoCeleste = true, CeifaLunar = true, RegenteCrepusculo = true }"
        assert any(old in x for x in parts), "GameConfig.RETIRED mudou"
        parts = [x.replace(old, "local RETIRED = {} :: { [string]: boolean }") for x in parts]
    parts.append(ENV + open(scenario, encoding="utf-8").read())
    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False, encoding="utf-8") as fh:
        fh.write("\n\n".join(parts))
        bundle = fh.name
    try:
        code = subprocess.run([luau, bundle]).returncode
    finally:
        os.remove(bundle)  # ~30 MB cada: sem isto o disco enche
    sys.exit(code)

if __name__ == "__main__":
    main()
