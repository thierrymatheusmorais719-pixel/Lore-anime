#!/usr/bin/env python3
"""Procura campos de módulo que são usados e nunca foram criados (no Roblox viram nil e podem parar o código no meio). Uso: python3 tools/campos.py"""
import glob, os, re, sys
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "src")
files = {f: open(f, encoding="utf-8").read() for f in glob.glob(R + "/**/*.luau", recursive=True) if "/SeaMeshes/" not in f and "/CarMeshes/" not in f}
byname = {}
for f in files: byname.setdefault(os.path.basename(f).split(".")[0], []).append(f)
bad = 0
for f, s in sorted(files.items()):
    code = re.sub(r"--\[\[.*?\]\]|--[^\n]*", "", s, flags=re.S)
    for local, target in re.findall(r"^local (\w+)(?:: any)? = require\([^\n]*?(?:WaitForChild\(\"(?:\w+)\"\)|\w+)\)", code, re.M) and re.findall(r"^local (\w+)(?:: any)? = require\([^\n]*?(\w+)\"?\)*(?: :: any)?\)?$", code, re.M):
        mods = byname.get(target)
        if not mods or len(mods) != 1: continue
        m = files[mods[0]]
        ret = re.search(r"^return (\w+)", m, re.M)
        if not ret: continue
        T = ret[1]
        made = set(re.findall(r"\b%s\.(\w+)" % T + r"(?=[^=\n(]*(?:=[^=]|\())", m)) | set(re.findall(r"function %s[.:](\w+)" % T, m)) | set(re.findall(r"export type (\w+)", m)) | set(re.findall(r"^\t(\w+) = ", m, re.M)) | set(re.findall(r"^\t(\w+),?$", m, re.M))
        table = re.search(r"local %s(?::[^=]*)? = (.*)" % T, m)
        if not table or "require" in table[1] or "setmetatable" in m: continue
        for name in sorted(set(re.findall(r"(?<![\w.:])%s\.(\w+)" % local, code))):
            if name not in made and not re.search(r"\b%s\b\s*=|\[\"%s\"\]" % (name, name), m) and not re.search(r"\b%s\.%s\s*=[^=]" % (local, name), code):
                bad += 1; print("%s usa %s.%s, que não existe em %s" % (os.path.relpath(f, R), local, name, target))
print("campos: %d usados sem existir" % bad)
sys.exit(1 if bad else 0)
