#!/usr/bin/env python3
"""Roda o código REAL de vfx-lab/src no simulador (fora do Roblox Studio).
Uso: python3 vfx-lab/tools/rodar.py <luau> <API-Dump.json> <cenario.luau> [texto que vira 'ARGS = ...']
Dump: https://github.com/MaximumADHD/Roblox-Client-Tracker (API-Dump.json)"""
import json, os, re, subprocess, sys, tempfile
AQUI = os.path.dirname(os.path.abspath(__file__)); JOGO = os.path.join(AQUI, "..", "..", "tools"); SRC = os.path.join(AQUI, "..", "src")
ENV = "local task, os, typeof, warn = SIM.task, SIM.os, SIM.typeof, LAB_WARN\n"
CLASSES = ["Part", "MeshPart", "Attachment", "ParticleEmitter", "Beam", "Trail", "PointLight", "Folder", "Model", "Motor6D", "ColorCorrectionEffect", "BloomEffect", "Frame", "ScreenGui", "TextLabel", "TextButton", "TextBox", "UIListLayout",
           "UIPadding", "UICorner", "UIStroke", "UIGridLayout", "ScrollingFrame", "RemoteEvent", "UIAspectRatioConstraint", "UISizeConstraint", "UITextSizeConstraint", "UIScale", "CanvasGroup", "Humanoid", "Camera", "Highlight", "BillboardGui"]

def propriedades(dump):
    cs = {c["Name"]: c for c in json.load(open(dump, encoding="utf-8"))["Classes"]}; out = []
    for n in CLASSES:
        t, c = {}, n
        while c in cs:
            for m in cs[c]["Members"]:
                if m["MemberType"] == "Property":
                    sec = m.get("Security"); w = sec.get("Write") if isinstance(sec, dict) else sec
                    t.setdefault(m["Name"], "P" if w not in (None, "None") or "ReadOnly" in (m.get("Tags") or []) else "S")
                elif m["MemberType"] == "Callback": t.setdefault(m["Name"], "S")
            c = cs[c].get("Superclass")
        out.append('["%s"] = { %s }' % (n, ", ".join('["%s"]="%s"' % kv for kv in t.items())))
    return "API_PROPS = { " + ",\n".join(out) + " }"

def embrulha(path):
    s = re.sub(r"^--!\w+\s*$", "", open(path, encoding="utf-8").read(), flags=re.M)
    s = re.sub(r"\bexport type\b", "type", s)
    return "function(script)\n" + ENV + s + "\nend"

def pacote(cenario, dump, args=""):
    p = [open(os.path.join(JOGO, f), encoding="utf-8").read() for f in ("roblox_mock.luau", "sim_runtime.luau", "sim_anime.luau")]
    p += [propriedades(dump), "do\n" + open(os.path.join(AQUI, "sim_lab.luau"), encoding="utf-8").read() + "\nend", "LAB_WARN = function(...) LAB.problema('warn: ' .. table.concat({ ... }, ' ')) end"]
    arv = ["do local RS = game:GetService('ReplicatedStorage'); local SSS = game:GetService('ServerScriptService'); GAME = { server = {}, client = {} }"]; n = [0]
    def anda(pasta, pai):
        for f in sorted(os.listdir(pasta)):
            q = os.path.join(pasta, f)
            if os.path.isdir(q):
                n[0] += 1; v = "P[%d]" % n[0]; arv.append('%s = Instance.new("Folder"); %s.Name = "%s"; %s.Parent = %s' % (v, v, f, v, pai)); anda(q, v)
            elif f.endswith(".server.luau"): arv.append('table.insert(GAME.server, SIM.script(%s, "Script", "%s", %s))' % (pai, f[:-12], embrulha(q)))
            elif f.endswith(".client.luau"): arv.append('table.insert(GAME.client, SIM.script(%s, "LocalScript", "%s", %s))' % (pai, f[:-12], embrulha(q)))
            elif f.endswith(".luau"): arv.append('SIM.module(%s, "%s", %s)' % (pai, f[:-5], embrulha(q)))
    arv.append("local P = {}; local SP = Instance.new('Folder'); SP.Name = 'PlayerScripts'; GAME.jogador = SP")
    anda(os.path.join(SRC, "ReplicatedStorage"), "RS"); anda(os.path.join(SRC, "ServerScriptService"), "SSS"); anda(os.path.join(SRC, "StarterPlayerScripts"), "SP")
    p += ["\n".join(arv) + "\nend", "ARGS = [==[" + args + "]==]", ENV.replace("LAB_WARN", "SIM.warn") + open(cenario, encoding="utf-8").read()]
    return "\n\n".join(p)

def roda(luau, dump, cenario, args="", saida=None, limite=110):
    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False, encoding="utf-8") as f: f.write(pacote(cenario, dump, args))
    try: return subprocess.run([luau, f.name], stdout=saida, stderr=subprocess.STDOUT, timeout=limite).returncode
    finally: os.remove(f.name)

if __name__ == "__main__": sys.exit(roda(sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4] if len(sys.argv) > 4 else ""))
