#!/usr/bin/env python3
"""Vídeo do movimento dos guardiões da tecla G, com o código real do jogo no simulador. Uso: python3 guardiao_video.py <luau> <node_modules com three> <saída.mp4> ossos|armadura|madara [quadros soltos, ex. 10,20,30]
Com quadros soltos sai uma folha de fotos (<saída>.png) no lugar do vídeo. REUSAR=1 não simula de novo."""
import http.server, json, os, re, subprocess, sys, threading, shutil
import make_preview as mp
luau, nm, out, kind = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2]), os.path.abspath(sys.argv[3]), sys.argv[4]; pick = [int(x) for x in sys.argv[5].split(",")] if len(sys.argv) > 5 else None
species = {"ossos": "Imperfeito", "armadura": "Armadura", "madara": "Colosso", "kakashi": "GuardiaoKakashi", "shisui": "GuardiaoShisui", "ituchi": "GuardiaoItuchi", "kurama": "Raposa", "gamabunta": "Gamabunta", "dourada": "Kurama"}[kind]; tmp = out + "_quadros"; os.makedirs(tmp, exist_ok=True); log = os.path.join(tmp, "sim.txt")
if not os.environ.get("REUSAR"):
    src = open(os.path.join(mp.HERE, "export_combate.luau"), encoding="utf-8").read(); f = os.path.join(mp.DATA, "_anima_%s.luau" % kind); os.makedirs(mp.DATA, exist_ok=True)
    open(f, "w", encoding="utf-8").write("PART, GUERRA, FILTRO = 'anima%s', '', nil\n" % kind + src)
    with open(log, "w") as h: subprocess.run([sys.executable, os.path.join(mp.GAME, "tools", "run_sim.py"), luau, f], stdout=h, stderr=subprocess.STDOUT, timeout=110)
size, frames = {}, []
for l in open(log, encoding="utf-8"):
    if l.startswith("TAMANHO "): _, n, v = l.split(); size[n] = [float(x) for x in v.split(",")]
    elif l.startswith("QUADRO "):
        _, pos, rest = l.rstrip("\n").split(" ", 2); frames.append({"pos": [float(x) for x in pos.split(",")], "parts": [[p.split(":")[0], [float(x) for x in p.split(":")[1].split(",")]] for p in rest.split(";") if p]})
if not frames: sys.exit("nenhum quadro; veja " + log)
sea, folder = {}, os.path.join(mp.GAME, "src", "ReplicatedStorage", "Modules", "SeaMeshes")
for f in os.listdir(folder):
    if re.sub(r"\d+\.luau$", "", f) == species:
        for m in re.finditer(r'Name = "([\w-]+)".*?Data = "(.*?)"', open(os.path.join(folder, f), encoding="utf-8").read(), re.S): sea[m[1]] = m[2]
view = json.loads(os.environ.get("VISTA", "[-16,13,-36,0,7.5,1]" if kind == "ossos" else "[-24,19,-50,0,11,4]" if kind == "armadura" else "[-34,26,-62,0,14,4,1.6]" if kind == "shisui" else "[-38,30,-70,0,17,4,1.8]" if kind == "ituchi" else "[-190,120,-260,0,82,0,6]" if kind == "kakashi" else "[-230,130,-330,0,84,0,7]" if kind == "dourada" else "[-330,110,-330,0,70,0,8]" if kind == "kurama" else "[-210,110,-250,0,104,0,6]"))
scene = json.dumps({"sea": sea, "size": size, "frames": frames, "view": view}).encode()
class Site(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a): pass
    def do_GET(self):
        if self.path.endswith("cena.json"): self.send_response(200); self.send_header("Content-Length", str(len(scene))); self.end_headers(); self.wfile.write(scene)
        else: super().do_GET()
    def translate_path(self, path):
        path = path.split("?")[0]; return os.path.join(nm, "three", path[14:]) if path.startswith("/vendor/three/") else os.path.join(mp.HERE, os.path.basename(path))
srv = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Site); threading.Thread(target=srv.serve_forever, daemon=True).start()
JS = """const { chromium } = require('playwright'); const [url, out, list] = process.argv.slice(1); (async () => { const all = list.split(',').map(Number), jobs = [...all]; const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
await Promise.all([0, 1].map(async () => { const g = await b.newPage({ viewport: { width: 960, height: 540 } }); g.on('pageerror', e => console.log('erro:', e.message)); await g.goto(url); await g.waitForFunction(() => window.READY === true, null, { timeout: 60000 });
while (jobs.length) { const n = jobs.shift(); await g.evaluate(i => draw(i), n); await g.screenshot({ path: `${out}/f${String(all.indexOf(n)).padStart(4, '0')}.jpg`, type: 'jpeg', quality: 92 }); } })); await b.close(); })();"""
for f in os.listdir(tmp):
    if f.endswith(".jpg"): os.remove(os.path.join(tmp, f))
want = pick or list(range(len(frames))); root = subprocess.run(["npm", "root", "-g"], capture_output=True, text=True).stdout.strip()
subprocess.run(["node", "-e", JS, "http://127.0.0.1:%d/guardiao.html" % srv.server_port, tmp, ",".join(map(str, want))], env=dict(os.environ, NODE_PATH=root), check=True)
if pick: subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", tmp + "/f%04d.jpg", "-vf", "scale=640:-1,tile=4x%d" % -(-len(pick) // 4), "-frames:v", "1", out + ".png"], check=True)
else: subprocess.run(["ffmpeg", "-v", "error", "-y", "-framerate", "30", "-i", tmp + "/f%04d.jpg", "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "20", out], check=True)
print(kind, len(frames), "quadros")
