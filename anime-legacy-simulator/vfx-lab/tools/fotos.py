#!/usr/bin/env python3
"""Fotos e vídeo dos efeitos, com o código real no simulador.
Uso: python3 vfx-lab/tools/fotos.py <luau> <API-Dump.json> <node_modules com three> <saida.jpg|saida.mp4> "id;rig;tempos;camera;anda;paleta" ["outra cena" ...]
Opções por variável: COLS (colunas da folha), LARG (largura de cada foto), DIA=1 (de dia), W e H (tamanho)."""
import http.server, json, os, subprocess, sys, tempfile, threading
from concurrent.futures import ThreadPoolExecutor
import rodar
AQUI = rodar.AQUI; luau, dump, nm, out = map(os.path.abspath, sys.argv[1:5]); pedidos = sys.argv[5:]; TEX = os.path.join(AQUI, "..", "..", "tools", "preview", "data", "tex")
W, H = int(os.environ.get("W", 960)), int(os.environ.get("H", 540)); tmp = tempfile.mkdtemp(prefix="vfxlab_")
def sim(i):
    log = os.path.join(tmp, "sim%d.txt" % i)
    with open(log, "w") as f: rodar.roda(luau, dump, os.path.join(AQUI, "cena.luau"), pedidos[i], f)
    return log
geos, cenas = None, []
with ThreadPoolExecutor(3) as ex: logs = list(ex.map(sim, range(len(pedidos))))
for l in logs:
    for ln in open(l, encoding="utf-8", errors="replace"):
        if ln.startswith("GEOS "): geos = geos or json.loads(ln[5:])
        elif ln.startswith("CENA "): cenas.append(json.loads(ln[5:]))
        else: print(ln.rstrip()[:300])
if not cenas: sys.exit("nenhuma cena")
corpo = json.dumps({"geos": geos, "cenas": cenas}).encode()
class Site(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a): pass
    def do_GET(self):
        if self.path == "/cena.json": self.send_response(200); self.send_header("Content-Length", str(len(corpo))); self.end_headers(); self.wfile.write(corpo)
        else: super().do_GET()
    def translate_path(self, p):
        p = p.split("?")[0]
        if p.startswith("/vendor/three/"): return os.path.join(nm, "three", p[14:])
        if p.startswith("/tex/"):
            proprio = os.path.join(AQUI, "..", "texturas", os.path.basename(p)); return proprio if os.path.exists(proprio) else os.path.join(TEX, os.path.basename(p))
        return os.path.join(AQUI, os.path.basename(p))
srv = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Site); threading.Thread(target=srv.serve_forever, daemon=True).start()
JS = """const { chromium } = require('playwright'); const [url, out, n, w, h, esc] = process.argv.slice(1); (async () => { const jobs = [...Array(+n).keys()]; const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
await Promise.all([0, 1, 2].slice(0, Math.min(3, +n)).map(async () => { const g = await b.newPage({ viewport: { width: +w, height: +h }, deviceScaleFactor: +esc }); g.on('pageerror', e => console.log('erro:', e.message)); await g.goto(url); await g.waitForFunction(() => window.READY === true, null, { timeout: 60000 });
while (jobs.length) { const i = jobs.shift(); await g.evaluate(i => draw(i), i); await g.screenshot({ path: `${out}/f${String(i).padStart(4, '0')}.jpg`, type: 'jpeg', quality: 93 }); } })); await b.close(); })();"""
raiz = subprocess.run(["npm", "root", "-g"], capture_output=True, text=True).stdout.strip(); video = out.endswith(".mp4")
subprocess.run(["node", "-e", JS, "http://127.0.0.1:%d/foto.html%s" % (srv.server_port, "?dia=1" if os.environ.get("DIA") else ""), tmp, str(len(cenas)), str(W), str(H), os.environ.get("ESC", "1")], env=dict(os.environ, NODE_PATH=raiz), check=True)
if video: subprocess.run(["ffmpeg", "-v", "error", "-y", "-framerate", os.environ.get("FPS", "30"), "-i", tmp + "/f%04d.jpg", "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "20", out], check=True)
else:
    c = min(int(os.environ.get("COLS", 3)), len(cenas)); subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", tmp + "/f%04d.jpg", "-vf", "scale=%s:-1,tile=%dx%d:padding=4" % (os.environ.get("LARG", 640), c, -(-len(cenas) // c)), "-frames:v", "1", "-q:v", "3", out], check=True)
print(len(cenas), "quadros ->", out)
