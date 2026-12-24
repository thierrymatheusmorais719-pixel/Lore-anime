#!/usr/bin/env python3
"""Vídeo do meteoro com som: sinais de mão, queda e explosão, com os scripts reais do jogo no simulador e desenho em three.js.
Uso: python3 meteoro_video.py <luau> <node_modules com three> <pasta de saída> [quadros, ex. 0-314 ou 20,60,150]    (REUSAR=1 não exporta de novo)"""
import functools, http.server, json, os, re, subprocess, sys, threading
import make_preview as mp
HERE, DATA = mp.HERE, mp.DATA; luau, nm, out = [os.path.abspath(p) for p in sys.argv[1:4]]; pick = sys.argv[4] if len(sys.argv) > 4 else "0-314"; os.makedirs(out, exist_ok=True)
frames = list(range(int(pick.split("-")[0]), int(pick.split("-")[1]) + 1)) if "-" in pick else [int(x) for x in pick.split(",")]
if not os.environ.get("REUSAR"):
    os.environ.update(CENA="combate", PARTES="guerra-" + os.environ.get("GRUPO", "video")); mp.export(luau); mp.textures()
sea, folder = {}, os.path.join(mp.GAME, "src", "ReplicatedStorage", "Modules", "SeaMeshes") # só as malhas desta cena: cada quadro abre depressa
for f in os.listdir(folder):
    kind = re.sub(r"\d+\.luau$", "", f)
    if kind in ("Dedos", "Meteoro", "Explosao"):
        for m in re.finditer(r'Name = "(\w+)".*?Data = "(.*?)"', open(os.path.join(folder, f), encoding="utf-8").read(), re.S): sea["Sea:%s/%s" % (kind, m[1])] = m[2]
sea = json.dumps(sea).encode()
class Site(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a): pass
    def do_GET(self):
        if self.path.startswith(("/preview/data/sea.json", "/preview/data/cars.json")):
            body = sea if "sea" in self.path else b"{}"; self.send_response(200); self.send_header("Content-Length", str(len(body))); self.end_headers(); self.wfile.write(body)
        else: super().do_GET()
    def translate_path(self, path):
        path = path.split("?")[0]; return os.path.join(nm, "three", path[14:]) if path.startswith("/vendor/three/") else os.path.join(HERE, path[9:])
srv = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Site); threading.Thread(target=srv.serve_forever, daemon=True).start()
JS = """const { chromium } = require('playwright'); const [url, out, list] = process.argv.slice(1); (async () => { const jobs = list.split(','); const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
await Promise.all([0, 1, 2, 3].map(async () => { const g = await b.newPage({ viewport: { width: 960, height: 540 }, deviceScaleFactor: +(process.env.NITIDEZ || 1) }); g.on('pageerror', e => console.log('erro:', e.message)); while (jobs.length) { const n = jobs.shift().padStart(4, '0');
await g.goto(`${url}?scene=met_${n}&shadow=110&fogn=500&fogf=2200&leve=1`); await g.waitForFunction(() => window.READY === true, null, { timeout: 60000 }); await g.screenshot({ path: `${out}/f${n}.jpg`, type: 'jpeg', quality: 94 }); } })); await b.close(); })();"""
sys.exit(subprocess.run(["node", "-e", JS, "http://127.0.0.1:%d/preview/render.html" % srv.server_port, out, ",".join(map(str, frames))], env=dict(os.environ, NODE_PATH=subprocess.run(["npm", "root", "-g"], capture_output=True, text=True).stdout.strip())).returncode)
