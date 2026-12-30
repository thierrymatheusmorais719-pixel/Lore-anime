#!/usr/bin/env python3
"""Gera as imagens de prévia do jogo (SEM Roblox Studio).

1. Roda o servidor e o cliente REAIS no simulador (tools/run_sim.py + export_game.luau)
2. Salva a cena 3D e a HUD em tools/preview/data/*.json
3. Renderiza com three.js (render.html) e desenha a HUD real por cima (ui.html) com Chromium/Playwright
4. Salva os PNG em anime-legacy-simulator/preview/

Requer: luau (CLI), node com playwright, e uma pasta com node_modules de three@0.160 e @fontsource
(fredoka-one, montserrat). Uso:
  python3 tools/preview/make_preview.py <luau> <pasta_node_modules> [filtro dos nomes]
"""
import functools, http.server, io, json, os, re, shutil, subprocess, sys, threading, urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.abspath(os.path.join(HERE, "..", ".."))
DATA = os.path.join(HERE, "data")
OUT = os.path.join(GAME, "preview")

# texturas de partícula que vêm instaladas com o Roblox (cópia pública do Roblox-Client-Tracker); só para a prévia
TRACKER = "https://raw.githubusercontent.com/MaximumADHD/Roblox-Client-Tracker/roblox/textures/particles/"

def textures():
    from PIL import Image
    folder = os.path.join(DATA, "tex")
    os.makedirs(folder, exist_ok=True)
    for name in ("explosion01_implosion_main", "explosion01_shockwave_main", "explosion01_core_main", "fire_main", "smoke_main", "sparkles_main", "forcefield_vortex_main"):
        png = os.path.join(folder, name + ".png")
        if not os.path.exists(png):
            Image.open(io.BytesIO(urllib.request.urlopen(TRACKER + name + ".dds", timeout=30).read())).convert("RGBA").save(png)

def flipbook():
    sys.path.insert(0, os.path.join(GAME, "tools", "vfx"))
    import flipbook as f
    f.layers(os.path.join(DATA, "tex"))

from concurrent.futures import ThreadPoolExecutor

def export(luau, part=None):
    scene = os.path.join(HERE, {"cidade": "export_city.luau", "mar": "export_sea.luau", "ondas": "export_waves.luau", "bandido": "export_bandit.luau", "fauna": "export_fauna.luau", "combate": "export_combate.luau"}.get(os.environ.get("CENA"), "export_game.luau"))
    if os.environ.get("CENA") == "tempestade":
        code = open(os.path.join(HERE, "export_waves.luau"), encoding="utf-8").read()
        scene = os.path.join(DATA, "_tempestade.luau")
        open(scene, "w", encoding="utf-8").write("TEMPO = 'Tempestade'\n" + code)
    if os.environ.get("CENA") == "hora":
        code = open(os.path.join(HERE, "export_game.luau"), encoding="utf-8").read()
        scene = os.path.join(DATA, "_hora.luau")
        open(scene, "w", encoding="utf-8").write("HORA = true\n" + code)
    if os.environ.get("CENA") in ("artes", "celular"):
        code = open(os.path.join(HERE, "export_game.luau"), encoding="utf-8").read()
        scene = os.path.join(DATA, "_hud.luau")
        open(scene, "w", encoding="utf-8").write("HUD = '%s'\n" % os.environ["CENA"] + code)
    if os.environ.get("CENA") == "lobby": # a tela inicial: computador e celular ao mesmo tempo
        if not part:
            with ThreadPoolExecutor(2) as pool:
                list(pool.map(lambda p: export(luau, p), os.environ.get("PARTES", "pc,celular").split(",")))
            return
        game = open(os.path.join(HERE, "export_game.luau"), encoding="utf-8").read() # o cálculo da tela é o mesmo da prévia do jogo
        layout = game[game.index("local GUI_CLASSES"):game.index('local function num(x)\n\treturn string.format("%.3f"')].replace("pictures, pictureCount = {}, 0", "pictures, pictureCount = {}, %d" % (100 if part == "pc" else 200))
        code = open(os.path.join(HERE, "export_lobby.luau"), encoding="utf-8").read().replace("--#LAYOUT", layout)
        scene = os.path.join(DATA, "_lobby_base.%s.luau" % part)
        open(scene, "w", encoding="utf-8").write(code)
    if os.environ.get("CENA") == "fauna" and not part: # três partes independentes, ao mesmo tempo
        with ThreadPoolExecutor(3) as pool:
            list(pool.map(lambda p: export(luau, p), os.environ.get("PARTES", "bichos,ataque,video").split(",")))
        return
    if os.environ.get("CENA") == "combate" and not part: # partes independentes, ao mesmo tempo
        with ThreadPoolExecutor(3) as pool:
            list(pool.map(lambda p: export(luau, p), os.environ.get("PARTES", "vazio,socos,sinal,guerra-artes,guerra-artes2,guerra-golpes,guerra-passos").split(",")))
        return
    if not part and os.environ.get("CENA") in (None, "", "jogo", "mar", "raposa", "bosque"): # folhas e rostos: os mesmos módulos do jogo
        base = os.path.join(HERE, "export_sea.luau") if os.environ.get("CENA") in ("raposa", "bosque") else scene
        code = open(os.path.join(HERE, "peles.luau"), encoding="utf-8").read() + open(os.path.join(HERE, "folhas.luau"), encoding="utf-8").read() + open(base, encoding="utf-8").read()
        scene = os.path.join(DATA, "_folhas_%s%s.luau" % (os.environ.get("CENA") or "jogo", os.environ.get("ILHA", "")))
        open(scene, "w", encoding="utf-8").write("ILHA, RAPOSA, BOSQUE = '%s', %s, %s\n" % (os.environ.get("ILHA", ""), str(os.environ.get("CENA") == "raposa").lower(), str(os.environ.get("CENA") == "bosque").lower()) + code)
    if part:
        code = open(os.path.join(HERE, "peles.luau"), encoding="utf-8").read() + open(scene, encoding="utf-8").read()
        scene = os.path.join(DATA, "_parte_%s.luau" % part)
        open(scene, "w", encoding="utf-8").write("PART, GUERRA, FILTRO = '%s', '%s', '%s'\nFILTRO = if FILTRO == '' then nil else FILTRO\n" % tuple((part + "--").split("-")[:3]) + code)
    # a foto usa outra câmera, não a do simulador: aqui ninguém fica parado por estar "fora da tela"
    code = open(scene, encoding="utf-8").read().replace("--#ROSTO", open(os.path.join(HERE, "rosto_aceso.luau"), encoding="utf-8").read())
    scene = os.path.join(DATA, "_visto_%s" % os.path.basename(scene).lstrip("_"))
    open(scene, "w", encoding="utf-8").write('require(game:GetService("ReplicatedStorage").Modules.Visao).look = function() end\n' + code)
    proc = subprocess.run([sys.executable, os.path.join(HERE, "..", "run_sim.py"), luau, scene],
                          capture_output=True, text=True)
    scenes = 0
    lines = proc.stdout.splitlines()
    for i, line in enumerate(lines): # um erro de script some no meio das cenas: mostra
        if "ERRO NO" in line or "attempt to" in line and "ERRO NO" not in line:
            print("ERRO de script:", " | ".join(x[:160] for x in lines[i:i + 4]))
    for line in lines:
        if line.startswith("SCENE ") or line.startswith("UISCENE "):
            kind, name, js = line.split(" ", 2)
            json.loads(js)  # valida
            prefix = "scene_" if kind == "SCENE" else "ui_"
            open(os.path.join(DATA, prefix + name + ".json"), "w", encoding="utf-8").write(js)
            scenes += 1
        elif line.startswith(("ERRO", "PE ", "LINHA ")):
            print(line)
    if proc.returncode != 0 or scenes == 0:
        print(proc.stdout[-3000:], proc.stderr[-3000:])
        sys.exit("falha ao exportar a cena")

def fonts(nm):
    os.makedirs(os.path.join(DATA, "fonts"), exist_ok=True)
    css = []
    for fam, pkg, files in [("Fredoka One", "fredoka-one", [("fredoka-one-latin-400-normal.woff2", 400)]),
                            ("Montserrat", "montserrat", [("montserrat-latin-500-normal.woff2", 500), ("montserrat-latin-700-normal.woff2", 700), ("montserrat-latin-900-normal.woff2", 900)]),
                            ("Oswald", "oswald", [("oswald-latin-600-normal.woff2", 600)]), ("Fondamento", "fondamento", [("fondamento-latin-400-normal.woff2", 400)]), ("Merriweather", "merriweather", [("merriweather-latin-700-normal.woff2", 700)]), ("Bangers", "bangers", [("bangers-latin-400-normal.woff2", 400)])]:
        for f, w in files:
            if not os.path.exists(os.path.join(nm, "@fontsource", pkg, "files", f)):
                continue # sem a fonte instalada, a prévia usa a reserva
            shutil.copy(os.path.join(nm, "@fontsource", pkg, "files", f), os.path.join(DATA, "fonts", f))
            css.append("@font-face{font-family:'%s';font-weight:%d;src:url(%s) format('woff2')}" % (fam, w, f))
    open(os.path.join(DATA, "fonts", "local.css"), "w").write("\n".join(css))

def main():
    luau, nm = sys.argv[1], os.path.abspath(sys.argv[2])
    os.makedirs(os.path.join(DATA, "fonts"), exist_ok=True)
    os.makedirs(OUT, exist_ok=True)
    # CENA=cidade, CENA=mar ou CENA=ondas: exporta só a cidade, o Mar 1 ou o vídeo das ondas; sem isso, exporta o resto do jogo
    # REUSAR=1: usa as cenas exportadas da última vez (só tira fotos)
    if not os.environ.get("REUSAR"):
        export(luau)
    if os.environ.get("SO_EXPORTAR"): # várias cenas exportadas ao mesmo tempo; depois as fotos com REUSAR=1
        return
    textures()
    flipbook()
    # malhas dos carros, para o three.js desenhar os mesmos dados que o jogo lê
    cars, folder = {}, os.path.join(GAME, "src", "ReplicatedStorage", "Modules", "CarMeshes")
    for f in sorted(os.listdir(folder)):
        for m in re.finditer(r'Name = "(\w+)", Min = Vector3.new\((.*?)\), Max = Vector3.new\((.*?)\), Data = "(.*?)"', open(os.path.join(folder, f), encoding="utf-8").read()):
            cars["Mesh:%s/%s" % (re.sub(r"\d+\.luau$", "", f), m[1])] = m[4]
    json.dump(cars, open(os.path.join(DATA, "cars.json"), "w"))
    # malhas pintadas dos bichos do mar
    beasts, folder = {}, os.path.join(GAME, "src", "ReplicatedStorage", "Modules", "SeaMeshes")
    for f in sorted(os.listdir(folder)):
        for m in re.finditer(r'Name = "([\w-]+)".*?Data = "(.*?)"', open(os.path.join(folder, f), encoding="utf-8").read(), re.S):
            beasts["Sea:%s/%s" % (re.sub(r"\d+\.luau$", "", f), m[1])] = m[2]
    json.dump(beasts, open(os.path.join(DATA, "sea.json"), "w"))
    shutil.copy(os.path.join(HERE, "..", "modelos", "cascos.json"), os.path.join(DATA, "cascos.json")) # forma aproximada dos modelos do dono
    # fontes locais (Fredoka One ~ FredokaOne do Roblox; Montserrat ~ Gotham)
    fonts(nm)
    # servidor HTTP: /vendor/three -> node_modules/three ; /preview -> esta pasta
    port = int(os.environ.get("PORTA", "8766")) # PORTA diferente = várias levas de fotos ao mesmo tempo
    root = os.path.join(DATA, "_www%d" % port)
    shutil.rmtree(root, ignore_errors=True)
    os.makedirs(os.path.join(root, "vendor"))
    os.symlink(os.path.join(nm, "three"), os.path.join(root, "vendor", "three"))
    os.symlink(HERE, os.path.join(root, "preview"))
    class Quiet(http.server.SimpleHTTPRequestHandler):
        def log_message(self, *a):
            pass
    handler = functools.partial(Quiet, directory=root)
    srv = http.server.ThreadingHTTPServer(("127.0.0.1", port), handler)
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    try:
        r = subprocess.run(["node", os.path.join(HERE, "shoot.js"), OUT, "http://127.0.0.1:%d/preview/" % port] + sys.argv[3:4], env=dict(os.environ, NODE_PATH=os.pathsep.join(p for p in [nm, os.environ.get("NODE_PATH", ""), subprocess.run(["npm", "root", "-g"], capture_output=True, text=True).stdout.strip()] if p)))
        if r.returncode != 0:
            sys.exit("falha ao renderizar")
    finally:
        srv.shutdown()
        shutil.rmtree(root, ignore_errors=True)

if __name__ == "__main__":
    main()
