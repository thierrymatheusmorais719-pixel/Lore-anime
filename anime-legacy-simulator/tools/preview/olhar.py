#!/usr/bin/env python3
"""Fotos da habilidade Olhar da Tempestade (OlharTempestade). Uso: python3 tools/preview/olhar.py <luau> <node_modules>"""
import functools, http.server, json, os, shutil, subprocess, sys, threading
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_preview as mp
from hud import JS
luau, nm = sys.argv[1], os.path.abspath(sys.argv[2])
game = open(os.path.join(mp.HERE, "export_game.luau"), encoding="utf-8").read()
layout = game[game.index("local GUI_CLASSES"):game.index('local function num(x)\n\treturn string.format("%.3f", x)\nend\nlocal function c3')].replace("pictures, pictureCount = {}, 0", "pictures, pictureCount = {}, 900")
scene = os.path.join(mp.DATA, "_olhar.luau")
open(scene, "w", encoding="utf-8").write(open(os.path.join(mp.HERE, "export_olhar.luau"), encoding="utf-8").read().replace("--#LAYOUT", layout))
r = subprocess.run([sys.executable, os.path.join(mp.HERE, "..", "run_sim.py"), luau, scene], capture_output=True, text=True)
names = []
for line in r.stdout.splitlines():
    if line.startswith("UISCENE "):
        _, name, js = line.split(" ", 2)
        open(os.path.join(mp.DATA, "ui_%s.json" % name), "w", encoding="utf-8").write(js)
        if not name.startswith("imagem"): names.append("%s,%d,%d" % (name, json.loads(js)["w"], json.loads(js)["h"]))
    else: print(line[:300])
if r.returncode: sys.exit(r.stderr[-1500:])
mp.fonts(nm)
for i in [*range(1, 13), 21, 22, 23]: # a cena 3D do mesmo instante por trás (make_preview.py, parte "olhar")
    shot = os.path.join(mp.OUT, "luta_olhar_%02d.png" % i)
    if os.path.exists(shot): shutil.copy(shot, os.path.join(mp.DATA, "bg_%d.png" % i))
class Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a): pass
srv = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(Quiet, directory=mp.HERE)); threading.Thread(target=srv.serve_forever, daemon=True).start()
js = os.path.join(mp.DATA, "_hud.js"); open(js, "w").write(JS.replace("&bg=data/_fundo.png", "&bg=data/bg_${name.split('_')[1]}.png"))
subprocess.run(["node", js, "http://127.0.0.1:%d/" % srv.server_port, mp.OUT] + names, check=True); srv.shutdown()
