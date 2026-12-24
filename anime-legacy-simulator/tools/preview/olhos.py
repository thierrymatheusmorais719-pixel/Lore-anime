#!/usr/bin/env python3
"""Vídeo dos bichos piscando, com os módulos reais do jogo no simulador e desenho em three.js.
Uso: python3 olhos.py <luau> <node_modules com three> <pasta de saída> [páginas, ex. 1,2,3]    (QUADRO=n tira só uma foto por página)"""
import functools, http.server, json, os, re, shutil, subprocess, sys, threading
HERE = os.path.dirname(os.path.abspath(__file__)); luau, nm, out = [os.path.abspath(p) for p in sys.argv[1:4]]; pages = (sys.argv[4] if len(sys.argv) > 4 else "1,2,3").split(","); www = os.path.join(out, "www"); os.makedirs(www, exist_ok=True)
scene = os.path.join(www, "cena.luau"); open(scene, "w").write("".join("local %s = %s\n" % (k, "true" if os.environ.get(k) else "false") for k in ("BOCA", "NOVOS")) + open(os.path.join(HERE, "export_olhos.luau")).read()) # BOCA=1: só os tubarões mordendo
run = subprocess.run([sys.executable, os.path.join(HERE, "..", "run_sim.py"), luau, scene], capture_output=True, text=True); names = set()
for line in run.stdout.splitlines():
    if line.startswith("PAGINA "): _, k, data = line.split(" ", 2); open(os.path.join(www, "p%s.json" % k), "w").write(data); names |= set(re.findall(r'\["(\w+)/', data))
    elif line.strip(): print(line[:300])
if run.returncode or not names or "ERRO" in run.stdout: sys.exit(run.stderr[-1500:] or "erro no simulador")
sea = {}; folder = os.path.join(HERE, "..", "..", "src", "ReplicatedStorage", "Modules", "SeaMeshes")
for f in os.listdir(folder):
    kind = re.sub(r"\d+\.luau$", "", f)
    if kind in names:
        for m in re.finditer(r'Name = "(\w+)".*?Data = "(.*?)"', open(os.path.join(folder, f)).read(), re.S): sea[kind + "/" + m[1]] = m[2]
json.dump(sea, open(os.path.join(www, "sea.json"), "w")); shutil.copy(os.path.join(HERE, "olhos.html"), www)
if not os.path.exists(os.path.join(www, "three")): os.symlink(os.path.join(nm, "three"), os.path.join(www, "three"))
class Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a): pass
srv = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(Quiet, directory=www)); threading.Thread(target=srv.serve_forever, daemon=True).start()
JS = """const { chromium } = require('playwright'); const [url, out, pages, only] = process.argv.slice(1); (async () => { const jobs = pages.split(',').flatMap(p => only ? [[p, 0, 1]] : [[p, 0, 2], [p, 1, 2]]); const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
await Promise.all([0, 1, 2].map(async () => { while (jobs.length) { const [p, a, n] = jobs.shift(), g = await b.newPage({ viewport: { width: 1280, height: 720 } }); g.on('pageerror', e => console.log('erro:', e.message)); await g.goto(url + '?p=' + p); await g.waitForFunction(() => window.READY, null, { timeout: 60000 }); const F = await g.evaluate(() => window.FRAMES);
for (let i = only ? +only : Math.floor(F * a / n); i < (only ? +only + 1 : Math.floor(F * (a + 1) / n)); i++) { await g.evaluate(i => window.show(i), i); await g.screenshot({ path: `${out}/q${p}_${String(i).padStart(4, '0')}.jpg`, type: 'jpeg', quality: 93 }); } await g.close(); } })); await b.close(); })();"""
r = subprocess.run(["node", "-e", JS, "http://127.0.0.1:%d/olhos.html" % srv.server_port, out, ",".join(pages), os.environ.get("QUADRO", "")], env=dict(os.environ, NODE_PATH=subprocess.run(["npm", "root", "-g"], capture_output=True, text=True).stdout.strip())); sys.exit(r.returncode)
