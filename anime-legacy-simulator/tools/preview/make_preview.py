#!/usr/bin/env python3
"""Gera as imagens de prévia do jogo (SEM Roblox Studio).

1. Roda o servidor e o cliente REAIS no simulador (tools/run_sim.py + export_game.luau)
2. Salva a cena 3D e a HUD em tools/preview/data/*.json
3. Renderiza com three.js (render.html) e desenha a HUD real por cima (ui.html) com Chromium/Playwright
4. Salva os PNG em anime-legacy-simulator/preview/

Requer: luau (CLI), node com playwright, e uma pasta com node_modules de three@0.160 e @fontsource
(fredoka-one, montserrat). Uso:
  python3 tools/preview/make_preview.py <luau> <pasta_node_modules>
"""
import functools, http.server, json, os, shutil, subprocess, sys, threading

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.abspath(os.path.join(HERE, "..", ".."))
DATA = os.path.join(HERE, "data")
OUT = os.path.join(GAME, "preview")

def main():
    luau, nm = sys.argv[1], os.path.abspath(sys.argv[2])
    os.makedirs(os.path.join(DATA, "fonts"), exist_ok=True)
    os.makedirs(OUT, exist_ok=True)
    proc = subprocess.run([sys.executable, os.path.join(HERE, "..", "run_sim.py"), luau, os.path.join(HERE, "export_game.luau")],
                          capture_output=True, text=True)
    scenes = 0
    for line in proc.stdout.splitlines():
        if line.startswith("SCENE ") or line.startswith("UISCENE "):
            kind, name, js = line.split(" ", 2)
            json.loads(js)  # valida
            prefix = "scene_" if kind == "SCENE" else "ui_"
            open(os.path.join(DATA, prefix + name + ".json"), "w", encoding="utf-8").write(js)
            scenes += 1
        elif line.startswith("ERRO"):
            print(line)
    if proc.returncode != 0 or scenes == 0:
        print(proc.stdout[-3000:], proc.stderr[-3000:])
        sys.exit("falha ao exportar a cena")
    # fontes locais (Fredoka One ~ FredokaOne do Roblox; Montserrat ~ Gotham)
    css = []
    for fam, pkg, files in [("Fredoka One", "fredoka-one", [("fredoka-one-latin-400-normal.woff2", 400)]),
                            ("Montserrat", "montserrat", [("montserrat-latin-700-normal.woff2", 700), ("montserrat-latin-900-normal.woff2", 900)])]:
        for f, w in files:
            shutil.copy(os.path.join(nm, "@fontsource", pkg, "files", f), os.path.join(DATA, "fonts", f))
            css.append("@font-face{font-family:'%s';font-weight:%d;src:url(%s) format('woff2')}" % (fam, w, f))
    open(os.path.join(DATA, "fonts", "local.css"), "w").write("\n".join(css))
    shutil.copytree(os.path.join(GAME, "modelos"), os.path.join(DATA, "modelos"), dirs_exist_ok=True)
    # servidor HTTP: /vendor/three -> node_modules/three ; /preview -> esta pasta
    root = os.path.join(DATA, "_www")
    shutil.rmtree(root, ignore_errors=True)
    os.makedirs(os.path.join(root, "vendor"))
    os.symlink(os.path.join(nm, "three"), os.path.join(root, "vendor", "three"))
    os.symlink(HERE, os.path.join(root, "preview"))
    class Quiet(http.server.SimpleHTTPRequestHandler):
        def log_message(self, *a):
            pass
    handler = functools.partial(Quiet, directory=root)
    srv = http.server.ThreadingHTTPServer(("127.0.0.1", 8766), handler)
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    try:
        r = subprocess.run(["node", os.path.join(HERE, "shoot.js"), OUT, "http://127.0.0.1:8766/preview/"], env=dict(os.environ, NODE_PATH=os.pathsep.join(p for p in [nm, os.environ.get("NODE_PATH", ""), subprocess.run(["npm", "root", "-g"], capture_output=True, text=True).stdout.strip()] if p)))
        if r.returncode != 0:
            sys.exit("falha ao renderizar")
    finally:
        srv.shutdown()
        shutil.rmtree(root, ignore_errors=True)

if __name__ == "__main__":
    main()
