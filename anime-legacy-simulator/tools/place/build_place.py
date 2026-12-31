#!/usr/bin/env python3
"""Junta tudo (scripts, Remotes, mapa) em AnimeLegacySimulator.rbxl, pronto para abrir no Roblox Studio.

Uso: python3 tools/place/build_place.py <luau> <rojo>
Depois confere o conteúdo: monta também em XML e compara cada script com src/ e o mapa com o do MapBuilder.
"""
import json, os, subprocess, sys, tempfile
import xml.etree.ElementTree as ET

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.abspath(os.path.join(HERE, "..", ".."))

def main():
    luau, rojo = sys.argv[1:3]
    out = subprocess.run([sys.executable, os.path.join(HERE, "..", "run_sim.py"), luau, os.path.join(HERE, "export_map.luau")], capture_output=True, text=True)
    trees = {name: json.loads(js) for tag, name, js in (l.split(" ", 2) for l in out.stdout.splitlines() if l.startswith("MAPA "))}
    if set(trees) != {"Islands", "Maps"}:
        sys.exit("falha ao exportar o mapa:\n" + out.stdout[-2000:] + out.stderr[-2000:])
    for name, tree in trees.items():
        with open(os.path.join(HERE, name + ".model.json"), "w", encoding="utf-8") as fh:
            json.dump({k: v for k, v in tree.items() if k != "name"}, fh, ensure_ascii=False, separators=(",", ":"))
    project = os.path.join(GAME, "default.project.json")
    subprocess.run([rojo, "build", project, "-o", os.path.join(GAME, "AnimeLegacySimulator.rbxl")], check=True)
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "x.rbxlx")
        subprocess.run([rojo, "build", project, "-o", path], check=True)
        root = ET.parse(path).getroot()
    found, scripts = {}, {}
    def walk(item, where):
        name = next((p.text for p in item.findall("Properties/string") if p.get("name") == "Name"), item.get("class"))
        here = where + "/" + name
        found.setdefault(here, item)
        if item.get("class") in ("Script", "LocalScript", "ModuleScript"):
            source = next(p.text for p in item.find("Properties") if p.get("name") == "Source")
            scripts[where.rsplit("/", 1)[-1] + "/" + name] = (item.get("class"), source) # a pasta entra na chave: há arquivos de mesmo nome em pastas diferentes
        return 1 + sum(walk(c, here) for c in item.findall("Item"))
    for item in root.findall("Item"):
        walk(item, "")
    total = 0
    for folder, _, files in os.walk(os.path.join(GAME, "src")):
        for f in files:
            cls = "Script" if f.endswith(".server.luau") else "LocalScript" if f.endswith(".client.luau") else "ModuleScript"
            code = open(os.path.join(folder, f), encoding="utf-8").read()
            got = scripts.get(os.path.basename(folder) + "/" + f.split(".")[0])
            assert got and got[0] == cls and got[1].strip() == code.strip(), "script diferente no arquivo: " + f
            total += 1
    assert total == len(scripts), "script a mais no arquivo"
    count = lambda n: 1 + sum(map(count, n["children"]))
    for name, tree in trees.items():
        assert len(list(found["/Workspace/" + name].iter("Item"))) == count(tree), "mapa incompleto: " + name
    # cada modelo de tools/modelos tem de estar no arquivo, inteiro
    folder = os.path.join(GAME, "tools", "modelos"); models = sorted(f for f in os.listdir(folder) if f.endswith(".rbxmx"))
    for f in models:
        want = sum(1 for _ in ET.parse(os.path.join(folder, f)).getroot().iter("Item")); item = found.get("/ReplicatedStorage/Modelos/" + f[:-6])
        assert item is not None, "modelo fora do jogo (falta em default.project.json): " + f
        assert sum(1 for _ in item.iter("Item")) == want, "modelo incompleto no jogo: " + f
    print("OK: %d scripts iguais a src/, %d modelos inteiros, ilhas com %d objetos, cidade com %d" % (total, len(models), count(trees["Islands"]), count(trees["Maps"])))

if __name__ == "__main__":
    main()
