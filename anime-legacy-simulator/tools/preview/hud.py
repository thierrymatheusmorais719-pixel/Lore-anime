#!/usr/bin/env python3
"""Fotos da interface em quatro telas (computador, notebook, tablet e celular), sem o Roblox Studio.
Uso: python3 tools/preview/hud.py <luau> <node_modules> <fundo.png> [regex]   TELAS=pc,celular escolhe as telas; REUSAR=1 só tira as fotos."""
import functools, glob, http.server, json, os, re, shutil, subprocess, sys, threading
from concurrent.futures import ThreadPoolExecutor
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_preview as mp

def export(luau, part, at):
    game = open(os.path.join(mp.HERE, "export_game.luau"), encoding="utf-8").read()
    layout = game[game.index("local GUI_CLASSES"):game.index('local function num(x)\n\treturn string.format("%.3f", x)\nend\nlocal function c3')].replace("pictures, pictureCount = {}, 0", "pictures, pictureCount = {}, %d" % (300 + at * 100))
    scene = os.path.join(mp.DATA, "_hud_%s.luau" % part)
    open(scene, "w", encoding="utf-8").write("PART = '%s'\n" % part + open(os.path.join(mp.HERE, "export_hud.luau"), encoding="utf-8").read().replace("--#LAYOUT", layout))
    for old in glob.glob(os.path.join(mp.DATA, "ui_hud%s_*.json" % part)):
        os.remove(old)
    r = subprocess.run([sys.executable, os.path.join(mp.HERE, "..", "run_sim.py"), luau, scene], capture_output=True, text=True)
    n = 0
    for line in r.stdout.splitlines():
        if line.startswith("SCENE "):
            open(os.path.join(mp.DATA, "scene_%s.json" % line.split(" ", 2)[1]), "w", encoding="utf-8").write(line.split(" ", 2)[2])
        elif line.startswith("UISCENE "):
            _, name, js = line.split(" ", 2)
            json.loads(js)
            open(os.path.join(mp.DATA, "ui_%s.json" % name), "w", encoding="utf-8").write(js)
            n += 1
        elif not line.startswith("  OK"):
            print(part, line[:300])
    if r.returncode or not n:
        print(part, r.stderr[-1500:])

JS = r"""
const { chromium } = require('playwright');
const [,, base, out, ...names] = process.argv;
(async () => {
  const b = await chromium.launch();
  await Promise.all([0, 1, 2].map(async () => {
    const page = await b.newPage();
    page.on('pageerror', e => console.log('pageerror:', e.message));
    while (names.length) {
      const [name, w, h] = names.shift().split(',');
      await page.setViewportSize({ width: +w, height: +h });
      await page.goto(`${base}ui.html?scene=${name}&bg=data/_fundo.png`);
      await page.waitForFunction(() => window.READY === true, null, { timeout: 60000 });
      await page.evaluate(async () => { const m = new Image(); m.src = new URLSearchParams(location.search).get('bg'); await m.decode().catch(() => 0); await new Promise(f => requestAnimationFrame(() => requestAnimationFrame(f))); }); // o fundo já desenhado
      await page.screenshot({ path: `${out}/${name}.png` });
    }
  }));
  await b.close();
})();
"""

def main():
    luau, nm, back = sys.argv[1], os.path.abspath(sys.argv[2]), sys.argv[3]
    parts = os.environ.get("TELAS", "pc,hd,tablet,celular").split(",")
    os.makedirs(mp.OUT, exist_ok=True)
    if not os.environ.get("REUSAR"):
        with ThreadPoolExecutor(4) as pool:
            list(pool.map(lambda p: export(luau, p[1], p[0]), enumerate(parts)))
    mp.fonts(nm)
    shutil.copy(back, os.path.join(mp.DATA, "_fundo.png"))
    names = []
    for f in sorted(glob.glob(os.path.join(mp.DATA, "ui_hud*_*.json"))):
        name = os.path.basename(f)[3:-5]
        if (len(sys.argv) < 5 or re.search(sys.argv[4], name)) and any(name.startswith("hud" + p + "_") for p in parts):
            head = re.match(r'\{"w":(\d+),"h":(\d+)', open(f, encoding="utf-8").read(60))
            names.append("%s,%s,%s" % (name, head[1], head[2]))
    class Quiet(http.server.SimpleHTTPRequestHandler):
        def log_message(self, *a):
            pass
    srv = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(Quiet, directory=mp.HERE))
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    js = os.path.join(mp.DATA, "_hud.js")
    open(js, "w").write(JS)
    subprocess.run(["node", js, "http://127.0.0.1:%d/" % srv.server_port, mp.OUT] + names, check=True)
    srv.shutdown()

if __name__ == "__main__":
    main()
