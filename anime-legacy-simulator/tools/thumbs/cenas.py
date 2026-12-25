"""As thumbnails do Anime Legacy, uma função por conceito.
Uso: THUMB_FONTE=letra.ttf python cenas.py <cena,cena...> <saída> [porcento] [amostras]      precisa de bpy, numpy, scipy, Pillow e OpenEXR."""
import re
from estudio import *
import acabar as ac
WHITE, WARM, COLD = (1, 1, 1), (1, .78, .52), (.45, .66, 1)

def bandit(i, at): # bandido da vila, na pose do jogo, com o centro do corpo na origem
    ps = scene("bandido")["parts"][1 + 24 * i:1 + 24 * (i + 1)]; c = Vector(ps[1]["p"]); build(ps, f"bandido{i}", at @ Matrix.Translation(-c))

def acao(px): # A: o soco do Punho Cometa, no meio da vila
    sc = bpy.context.scene; stage("mapa", (-80, 1.2, -4), -90, 330, 50, lambda p, r: p["s"] == "Head" or np.hypot(r[0], r[2]) < 13 and r[1] > .6 or r[0] < -6 and abs(r[2]) < 9 and r[1] > .6)
    at = T(-.5, 3.6, .6) @ rot(0, 14, 0) @ rot(-20, 0, 12); W = hero("luta_punhocometa_00", at, dict(ra=(96, 14, 0), la=(-46, 0, -38), rl=(34, 0, 8), ll=(-34, 0, -10), head=(16, -12, -8)), dict(mood="bravo", mouth_kind="grito", iris=(40, 130, 255), hair=(120, 128, 150)), glow=3)
    fist = W["ra"] @ Vector((0, -1.3, 0)); back = W["ra"].to_3x3() @ Vector((0, 1, 0))
    for k in range(9):
        a = 2 * math.pi * (k + .3) / 9; side = Vector((math.cos(a), math.sin(a), 0)); pts = [fist + side * (.8 + 2.2 * t) + back * (.2 + 7 * t) for t in np.linspace(1, 0, 14)]; ribbon(pts, lambda t: .05 + .13 * t, side.cross(back).normalized(), (1, .72, .12) if k % 2 else (.15, .45, 1), 7)
    bandit(1, T(6.2, 5.2, 5) @ rot(-35, 160, 50)); bandit(6, T(-6.8, 4.6, 7) @ rot(30, 150, -65)); bandit(3, T(2.8, 7.2, 13) @ rot(-60, 180, 20)); rocks(26, ((-8, 8), (.3, 6), (1, 9)), (.15, .55), (120, 104, 84))
    camera((.9, 2.7, -7.6), (-.15, 4.2, 0), 50, -6, W["head"].translation, 5.6); sky((.12, .3, .75), (.45, .62, .9), (1, .74, .5), .85)
    light("SUN", (40, 34, 30), (0, 0, 0), 4.2, (1, .74, .46), 1); light("AREA", (4, 7, -9), W["head"].translation, 700, (1, .93, .86), 4); light("AREA", (-7, 6, 4), (0, 4, 0), 1500, (.35, .6, 1), 3); light("POINT", fist + Vector((0, .6, -1.6)), (0, 0, 0), 130, (1, .8, .4), .3)
    def end(rgb, z): im = ac.grade(rgb, z, ((1., .68, .5), 60, 420, .6), 1.05, .55, 1.1, 1.16, 1.1, .4, (.01, 0, .03), (.02, .01, -.01)); im = ac.speed(im, (.42, .5), (255, 244, 220), 80, .6, 3, 110); return ac.logo(im, .665, .035, .3)
    return end

def boss(px): # D: o Kraken contra o navio
    o = (700, -34, -1254); at = rot(0, 180, 0) @ Matrix.Translation(-Vector(o)); K, _ = movers("kr_ruge", lambda s: "Kraken" in s, at); build(K, "kraken", at, glow=14, tint=(1.25, .8, .8))
    ship = [p for p in scene("kr_ruge")["parts"]]; build(ship, "navio", T(40, 7, -60) @ rot(-6, 155, 10), glow=3, tint=(.75, .75, .8)); ocean(0, 1500, 14, 5.5, (.004, .04, .08), .01, spec=.15)
    camera((16, 9, -138), (1, 33, 0), 48, 4); sky((.012, .02, .05), (.05, .09, .16), (.16, .3, .38), .8)
    light("AREA", (-70, 120, 60), (0, 40, 0), 900000, (.35, .75, 1), 50); light("AREA", (80, 100, 40), (0, 40, 0), 500000, (.4, .6, 1), 40); light("AREA", (20, 40, -130), (0, 36, -10), 150000, (1, .72, .55), 40); light("POINT", (0, 18, -52), (0, 0, 0), 26000, (1, .25, .08), 6); light("POINT", (40, 20, -66), (0, 0, 0), 2500, (1, .7, .35), 1)
    def end(rgb, z):
        rgb = ac.clouds(rgb, z, (.012, .022, .04), (.22, .34, .44), 4, 1.3, .72, 1.3); rgb = ac.flash(rgb, z, ((.70, -.02), (.80, .52)), (.55, .8, 1), 5, 1.8, 2.2)
        im = ac.grade(rgb, z, ((.10, .22, .30), 120, 1400, .7), 1.15, .7, 1., 1.15, 1.14, .5, (0, .01, .035), (.02, .01, 0)); im = ac.words(im, "BOSS KRAKEN", (.965, .885), .17, (255, 250, 235), (255, 96, 48), (30, 6, 14), (255, 50, 20), 3, anchor="rm"); return ac.logo(im, .025, .035, .27)
    return end

def mount(kind, source, at, rider, pose, face, lift=0, up=1.): # montaria do jogo com um lutador na sela
    ps = scene(source)["parts"]; seat = next(p for p in ps if p["s"] == "Block" and p["c"] == [206, 58, 48] and p["z"][0] == 2); o = Vector(seat["p"]); near = [p for p in ps if p["s"].split("/")[0] in (f"Sea:{kind}", f"Sea:Sela{kind}") and (Vector(p["p"]) - o).length < 40]
    d = Vector(next(p for p in near if p["s"] == f"Sea:{kind}/Head")["p"]) - Vector(next(p for p in near if p["s"] == f"Sea:{kind}/Body")["p"]); back = Matrix.Rotation(-math.atan2(-d.x, -d.z), 4, "Y")
    build(near, kind, at @ back @ Matrix.Translation(-o)); return hero(rider, at @ T(0, lift, 0), {"rl": (62, 0, 34), "ll": (62, 0, -34), **pose}, face, glow=2.6)

def reacao(px): # C: o meteoro caindo na vila e o susto de quem está embaixo
    stage("mapa", (-80, 1.2, -4), -90, 330, 50, lambda p, r: p["s"] == "Head" or np.hypot(r[0], r[2]) < 13 and r[1] > .6 or r[0] < -6 and abs(r[2]) < 9 and r[1] > .6 or 0 < r[0] < 30 and abs(r[2]) < 13 and r[1] > .9)
    W = hero("luta_lanternafesta_00", T(1.75, 3.5, -.4) @ rot(0, -16, 0) @ rot(-10, 0, 7), dict(ra=(158, 0, 26), la=(150, 0, -30), rl=(46, 0, 6), ll=(-38, 0, -6), head=(8, 4, 5)), dict(mood="susto", mouth_kind="susto", iris=(120, 60, 30), hair=(34, 24, 30), sweat=True), glow=4)
    ps = [p for p in scene("met_0140")["parts"] if "Meteoro" in p["s"]]; c = Vector(ps[1]["p"]); at = T(-54, 60, 116) @ rot(20, 40, 0) @ Matrix.Scale(1.7, 4) @ Matrix.Translation(-c); build([p for p in ps if "Rock" in p["s"]], "rocha", at); build([p for p in ps if "Glow" in p["s"]], "lava", at, glow=6)
    core = Vector((-54, 60, 116)); d = Vector((-.55, .75, .35)).normalized(); cam = camera((.7, 1.9, -8.6), (-.75, 4.6, 0), 50, 5, W["head"].translation, 6.3)
    for k in range(16): a = 2 * math.pi * k / 16; s = Vector((math.cos(a), math.sin(a), 0)); ribbon([core + s * (31 + 5 * math.sin(t * 9 + k)) * (1 - .55 * t) + d * (150 * t - 18) for t in np.linspace(1, 0, 16)], lambda t: 1 + 7 * t, s.cross(d).normalized(), (1, .28, .05) if k % 2 else (1, .6, .16), 5)
    rocks(26, ((-60, 20), (20, 90), (50, 130)), (1.2, 4), (70, 44, 36)); rocks(14, ((-8, 8), (.5, 8), (3, 12)), (.12, .4), (110, 80, 66)); sky((.16, .02, .05), (.62, .12, .08), (1, .42, .16), .75)
    light("SUN", (-46, 62, 120), (0, 0, 0), 5, (1, .42, .2), 4); light("AREA", (4, 6, -9), W["head"].translation, 800, (1, .9, .84), 4); light("AREA", (7, 5, 3), W["head"].translation, 700, (1, .45, .2), 3); light("POINT", core - d * 40, (0, 0, 0), 900000, (1, .4, .12), 20)
    def end(rgb, z):
        rgb = ac.clouds(rgb, z, (.10, .012, .02), (1.1, .32, .1), 9, 1.5, .62, 1.2); im = ac.grade(rgb, z, ((.85, .24, .10), 40, 420, .72), 1.05, .7, 1.05, 1.16, 1.12, .45, (.03, 0, .02), (.02, .01, -.02)); im = ac.speed(im, (.76, .3), (255, 220, 180), 60, .86, 8, 80)
        im = ac.words(im, "CORRE!", (.965, .83), .27, (255, 252, 230), (255, 178, 30), (40, 6, 10), (255, 90, 20), 5, anchor="rm"); return ac.logo(im, .02, .03, .235)
    return end

def raro(px): # B: o poder secreto, Regente do Crepúsculo, com a legião dele
    d = scene("reg_sob_208")["parts"]; gods = {"Vesper": ((0, -10), T(4.6, 0, 6.5) @ rot(0, 192, 0)), "Baluarte": ((-9, 15), T(-4.8, 0, 6.5) @ rot(0, 10, 0)), "Augure": ((-9, -15), T(10.2, 0, 8) @ rot(0, 24, 0)), "Punho": ((17, 0), T(0, 0, 19) @ rot(0, 80, 0)), "Sentinela": ((8.5, -15), T(-10.6, 0, 6) @ rot(0, -14, 0))}
    for k, (c, at) in gods.items(): build([p for p in d if p["s"].startswith("Sea:Legiao" + k) and math.hypot(p["p"][0] - c[0], p["p"][2] - c[1]) < 9], k, at @ T(-c[0], 0, -c[1]), glow=1.7, tint=(1.6, 1.4, 1.9))
    me = [p for p in d if math.hypot(p["p"][0], p["p"][2]) < 3.4 and p["p"][1] > .2 and max(p["z"]) < 7 and not p["s"].startswith(("Sea:Rochas", "Sea:Legiao", "Sea:Energia")) and p["m"] != "Slate"]; build(me, "regente", T(0, 0, -1), glow=.75); h = next(p for p in me if p["s"] == "Head"); put_face(T(0, 0, -1) @ T(*h["p"]), dict(mood="bravo", mouth_kind="meio", iris=(176, 70, 255), hair=(26, 18, 34)), "regente")
    build([p for p in d if p["s"].startswith("Sea:Regente/Pillar") ], "pilares", Matrix(), glow=1.6); build([{"s": "Block", "z": [900, 2, 900], "p": [0, -1, 0], "r": [1, 0, 0, 0, 1, 0, 0, 0, 1], "c": [52, 40, 74], "m": "Basalt", "t": 0}], "chao")
    sun = Vector((0, 36, 90)); build([{"s": "Ball", "z": [52, 52, 52], "M": T(*sun), "c": [0, 0, 0], "m": "Neon", "t": 0}], "sol"); q = rng.random
    for r, w, p in ((26.8, 1.1, 9), (30, .3, 5)): tube([sun + Vector((math.cos(a) * r, math.sin(a) * r, 0)) for a in np.linspace(0, 2 * math.pi, 90)], w, (.62, .22, 1), p)
    for k in range(5): bolt((-20 + k * 10 + rng.normal(0, 2), .3, 5 + rng.uniform(0, 8)), (-16 + k * 8, rng.uniform(4, 9), 9), (.66, .3, 1), .035, .3, 14, 5)
    rocks(30, ((-16, 16), (.5, 12), (0, 26)), (.2, .8), (44, 32, 62)); camera((.5, 1.7, -10), (0, 4.1, 0), 50, 2, (0, 4, -1), 8); sky((.03, .008, .09), (.11, .03, .28), (.34, .1, .6), .9)
    light("AREA", (4, 7, -11), (0, 4.4, -1), 650, (.95, .86, 1), 3); light("AREA", (0, 26, 60), (0, 4, 0), 60000, (.6, .25, 1), 26); light("AREA", (-12, 8, -8), (-6, 5, 8), 2200, (.7, .4, 1), 5); light("AREA", (12, 8, -8), (6, 5, 8), 2200, (.7, .4, 1), 5)
    def end(rgb, z):
        rgb = ac.clouds(rgb, z, (.02, .005, .05), (.42, .16, .8), 12, 1.4, .6, 1.4); im = ac.grade(rgb, z, ((.30, .10, .62), 14, 260, .6), 1.15, .75, 1., 1.14, 1.12, .45, (.01, 0, .03), (.01, 0, .02))
        im = ac.words(im, "PODER SECRETO", (.5, .815), .145, (255, 255, 255), (206, 150, 255), (24, 6, 44), (150, 60, 255), 0); im = ac.words(im, "0,2% DE CHANCE", (.5, .935), .08, (255, 240, 160), (255, 186, 40), (24, 6, 44), None, 0); return ac.logo(im, .02, .03, .235)
    return end

def descoberta(px): # E: achando a Aldeia das Mil Folhas
    stage("mar_Folhas", (1548, -22, 3590), 0, 520, 70, lambda p, r: r[2] < 34 and abs(r[0]) < 40, glow=1.6)
    build([{"s": "Block", "z": [15, 5, 9], "M": T(6, 14.6, 1) @ rot(0, 14, 0), "c": [104, 92, 80], "m": "Rock", "t": 0}, {"s": "Block", "z": [14.6, .6, 8.7], "M": T(6, 17.2, 1) @ rot(0, 14, 0), "c": [88, 140, 58], "m": "Grass", "t": 0}], "mirante")
    W = hero("luta_ecojade_00", T(2.9, 20.5, -.4) @ rot(0, 30, 0) @ rot(-6, 0, 0), dict(la=(20, 0, -106), ra=(30, 0, 34), rl=(16, 0, 8), ll=(-14, 0, -10), head=(-4, -8, -4)), dict(mood="feliz", mouth_kind="riso", iris=(40, 190, 120), hair=(30, 60, 44)), glow=3)
    camera((1.0, 21.6, -8.8), (-2.0, 21.4, 6), 54, -3, W["head"].translation, 9); sky((.08, .3, .85), (.4, .68, 1), (1, .9, .72), 1.)
    light("SUN", (60, 60, -30), (0, 0, 0), 4.6, (1, .86, .62), 1); light("AREA", (4, 24, -7), W["head"].translation, 240, (1, .95, .88), 3); light("AREA", (8, 24, 5), W["head"].translation, 420, (1, .82, .5), 3)
    def end(rgb, z): rgb = ac.clouds(rgb, z, (.55, .66, .85), (1.5, 1.4, 1.3), 21, 1.6, .55, 1.1); im = ac.grade(rgb, z, ((.62, .80, 1.), 90, 800, .4), 1.05, .5, 1.1, 1.2, 1.1, .35, (0, .005, .02), (.02, .015, -.01)); im = ac.words(im, "EXPLORE!", (.965, .87), .19, (255, 255, 240), (120, 236, 130), (10, 40, 30), (40, 160, 90), 3, anchor="rm"); return ac.logo(im, .70, .03, .27)
    return end

FACE = dict(mood="susto", mouth_kind="susto", iris=(150, 110, 230), hair=(40, 34, 52))
def fraco(px): # F, lado esquerdo: o começo, treinando na vila
    stage("mapa", (-80, 1.2, -4), -90, 330, 50, lambda p, r: p["s"] == "Head" or np.hypot(r[0], r[2]) < 13 and r[1] > .6 or r[0] < -6 and abs(r[2]) < 9 and r[1] > .6)
    W = hero("luta_penaprata_00", T(3.5, 3, .4) @ rot(0, -20, 0) @ rot(-4, 0, -3), dict(ra=(52, 0, -18), la=(52, 0, 18), rl=(8, 0, 4), ll=(-8, 0, -6), head=(-8, -10, 8)), {**FACE, "sweat": True}); camera((1.2, 4.3, -9), (1.0, 3.9, 0), 50, 0, W["head"].translation, 9); bandit(2, T(5.9, 3.1, 4.8) @ rot(0, 60, 0)) if False else None
    sky((.35, .42, .5), (.6, .65, .7), (.85, .82, .78), .8); light("SUN", (40, 60, -20), (0, 0, 0), 2, (1, .95, .88), 3); light("AREA", (4, 7, -8), W["head"].translation, 300, WHITE, 4)
    return lambda rgb, z: ac.grade(rgb, z, ((.72, .74, .78), 20, 260, .7), .95, .2, 1.2, .55, .98, .4)
def forte(px): # F, lado direito: desperto, com o gigante atrás
    ps = [p for p in scene("gue_colosso")["parts"] if "Colosso" in p["s"]]; build(ps, "gigante", T(-29, 2, 58) @ rot(0, 14, 0), glow=1.6, energia=True); build([{"s": "Block", "z": [900, 2, 900], "p": [0, -1, 0], "r": [1, 0, 0, 0, 1, 0, 0, 0, 1], "c": [62, 60, 84], "m": "Slate", "t": 0}], "chao")
    W = hero("luta_penaprata_00", T(-3.9, 4.3, .6) @ rot(0, 16, 0) @ rot(6, 0, 4), dict(ra=(34, 0, 52), la=(20, 0, -46), rl=(18, 0, 10), ll=(-20, 0, -12), head=(-4, -8, -3)), dict(mood="bravo", mouth_kind="grito", iris=(90, 150, 255), hair=(40, 34, 52)), glow=4)
    camera((-1.0, 1.9, -10.6), (-1.7, 5.9, 0), 52, -3, W["head"].translation, 8); c = Vector((-3.9, 4.6, .6))
    for l, col, pw, al in (("corpo", (.05, .24, 1), 1.5, .85), ("miolo", (.4, .7, 1), 1.1, .7)): billboard(f"{DATA}/tex/Aura_{l}.png", c + Vector((0, 1.6, 1.8 if l == "corpo" else 1.7)), (8.6, 10.6), col, pw, 0, (0, .5, .25, 1), al) # a aura 2.5D do Despertar, o desenho do jogo
    for x in (-3.4, -2.6, 2.6, 3.3): bolt(c + Vector((x, -4.2, 1)), c + Vector((x * 1.25, rng.uniform(0, 4.5), 1.4)), (.45, .72, 1), .03, .3, 12, 7, 1)
    rocks(26, ((-14, 8), (.4, 11), (1, 14)), (.2, .8), (70, 72, 100)); sky((.02, .04, .16), (.06, .14, .5), (.2, .4, 1), .9); light("AREA", (2, 6, -9), W["head"].translation, 420, WHITE, 3); light("AREA", (-9, 7, 5), c, 1800, (.3, .6, 1), 3); light("AREA", (5, 9, 5), c, 1500, (.4, .6, 1), 3); light("AREA", (20, 50, -20), (-22, 26, 66), 90000, (.7, .8, 1), 20)
    def end(rgb, z): rgb = ac.clouds(rgb, z, (.01, .02, .08), (.25, .5, 1.3), 31, 1.4, .62, 1.4); return ac.speed(ac.grade(rgb, z, ((.10, .22, .8), 24, 300, .5), 1.12, .7, 1., 1.2, 1.14, .4, (0, .005, .03), (0, .01, .02)), (.72, .5), (190, 220, 255), 80, .55, 11, 110)
    return end

def novidade(px): # G: os 8 lutadores novos
    stage("mapa", (3558, 7, -3288), 0, 330, 60, lambda p, r: p["s"] == "Head" or np.hypot(r[0], r[2]) < 30 and r[1] > .8 or r[2] < 5 and abs(r[0]) < 30 and r[1] > .8, glow=2.6)
    L = [("punhocometa", 0, 0, 0, dict(ra=(100, 24, 0), la=(-20, 0, -30), rl=(16, 0, 10), ll=(-14, 0, -12), torso=(-6, 10, 0)), dict(mood="bravo", mouth_kind="grito", iris=(40, 130, 255), hair=(120, 128, 150))),
         ("lanternafesta", 3.5, .9, 1.5, dict(ra=(168, 0, 16), la=(24, 0, -20), rl=(10, 0, 8), ll=(-10, 0, -8), torso=(0, -10, -3)), dict(mood="feliz", mouth_kind="riso", iris=(190, 70, 40), hair=(34, 24, 30))),
         ("penaprata", -3.5, .9, 1.5, dict(ra=(40, 0, 34), la=(16, 0, -26), rl=(12, 0, 8), ll=(-12, 0, -8), torso=(0, 14, 3)), dict(mood="confiante", mouth_kind="meio", iris=(150, 110, 230), hair=(40, 34, 52))),
         ("ecojade", 6.6, 1.9, 3.2, dict(ra=(70, -20, 0), la=(70, 20, 0), rl=(10, 0, 8), ll=(-10, 0, -8), torso=(0, -16, 0)), dict(mood="confiante", mouth_kind="meio", iris=(40, 190, 120), hair=(30, 60, 44))),
         ("barrovivo", -6.9, 1.9, 3.2, dict(ra=(30, 0, 40), la=(30, 0, -40), rl=(8, 0, 12), ll=(-8, 0, -12), torso=(0, 18, 0)), dict(mood="bravo", mouth_kind="dentes", iris=(220, 110, 50), hair=(90, 40, 24))),
         ("millaminas", 1.9, 3.1, 4.6, dict(ra=(20, 0, 60), la=(20, 0, -60), torso=(0, -4, 0)), dict(mood="bravo", mouth_kind="meio", iris=(210, 150, 40), hair=(60, 34, 24))),
         ("fiocobre", -1.9, 3.1, 4.6, dict(ra=(150, 0, 20), la=(10, 0, -30), torso=(0, 6, 0)), dict(mood="feliz", mouth_kind="riso", eyes=False, brows=False)),
         ("tintaviva", 9.8, 2.8, 5.4, dict(ra=(120, 0, 24), la=(10, 0, -24), torso=(0, -20, 0)), dict(mood="feliz", mouth_kind="riso", iris=(60, 60, 70), hair=(20, 20, 26)))]
    for n, x, y, z, pose, f in L: hero(f"luta_{n}_00", T(x, 3.05 + y, z), pose, f, glow=3); build([{"s": "Cylinder", "z": [y + .02, 3.4, 3.4], "M": T(x, y / 2, z) @ rot(0, 0, 90), "c": [70, 52, 74], "m": "Slate", "t": 0}], "pedestal") if y else None
    camera((.0, 3.6, -11.2), (0, 3.95, 0), 50, 0, (0, 4.5, 0), 11); sky((.12, .08, .4), (.75, .3, .5), (1, .62, .36), .9); light("SUN", (30, 30, 60), (0, 0, 0), 4, (1, .62, .4), 2); light("AREA", (6, 9, -12), (0, 5, 0), 1900, (1, .94, .88), 6); light("AREA", (-9, 7, -9), (0, 5, 2), 900, (.7, .75, 1), 6); light("AREA", (0, 14, 12), (0, 5, 2), 3200, (1, .55, .75), 8); rocks(16, ((-14, 14), (6, 13), (6, 20)), (.2, .6), (90, 70, 84))
    def end(rgb, z):
        rgb = ac.clouds(rgb, z, (.24, .08, .26), (1.25, .55, .5), 6, 1.4, .55, 1.2); im = ac.grade(rgb, z, ((.95, .42, .42), 30, 420, .6), 1.05, .55, 1.05, 1.16, 1.1, .4, (.01, 0, .03), (.02, .005, 0))
        im = ac.words(im, "8 NOVOS LUTADORES", (.5, .885), .165, (255, 255, 255), (255, 196, 40), (34, 8, 40), (255, 90, 120), 0); return ac.logo(im, .02, .03, .235)
    return end

def amigos(px): # H: correndo juntos nas montarias do Bosque
    stage("bosque_montar_lobo1", (-1800, -24.4, -640), -90, 420, 60, lambda p, r: re.match(r"Sea:(Lobo|SelaLobo|Esq|Rapos|Coruj)", p["s"]) or np.hypot(r[0], r[2]) < 26 and r[1] > .9 or r[0] < 0 and abs(r[2]) < 26 and r[1] > .9 or p["s"] == "Block" and np.linalg.norm(r) < 14)
    mount("Lobo", "bosque_montar_lobo1", T(4.4, 4.9, -2.5) @ rot(0, 24, 0) @ rot(5, 0, 0), "luta_ecojade_00", dict(ra=(150, 0, 30), la=(60, 0, 0), head=(0, -6, 0)), dict(mood="bravo", mouth_kind="grito", iris=(40, 190, 120), hair=(30, 60, 44)))
    mount("Urso", "bosque_montar_urso1", T(-4.4, 5.9, -.5) @ rot(0, -24, 0) @ rot(3, 0, 0), "luta_lanternafesta_00", dict(ra=(60, 0, 0), la=(160, 0, -24), head=(0, 6, 0)), dict(mood="feliz", mouth_kind="riso", iris=(190, 70, 40), hair=(34, 24, 30)))
    mount("Dragao", "bosque_montar_dragao2", T(-1.5, 11.6, 13) @ rot(0, -46, 0) @ rot(2, 0, 6), "luta_punhocometa_00", dict(ra=(165, 0, 24), la=(50, 0, 0)), dict(mood="feliz", mouth_kind="riso", iris=(40, 130, 255), hair=(120, 128, 150)))
    camera((0, 8.2, -17.5), (0, 6.1, 0), 52, -2, (0, 6, 0), 13); sky((.08, .28, .8), (.42, .68, 1), (1, .86, .62), 1.); light("SUN", (50, 50, -18), (0, 0, 0), 4.4, (1, .84, .58), 1); light("AREA", (4, 13, -17), (0, 7, 0), 2600, (1, .95, .88), 5); light("AREA", (12, 10, 8), (0, 6, 2), 2200, (1, .8, .5), 5); rocks(18, ((-9, 9), (.2, 3), (-3, 6)), (.08, .3), (96, 84, 60))
    def end(rgb, z): rgb = ac.clouds(rgb, z, (.55, .66, .85), (1.5, 1.4, 1.3), 14, 1.5, .55, 1.1); im = ac.grade(rgb, z, ((.66, .82, 1.), 50, 500, .5), 1.05, .5, 1.1, 1.18, 1.1, .38, (0, .005, .02), (.02, .015, -.01)); im = ac.speed(im, (.5, .5), (255, 255, 240), 70, .62, 5, 100); im = ac.words(im, "JOGUE COM AMIGOS", (.5, .915), .135, (255, 255, 255), (120, 220, 255), (10, 26, 60), (30, 120, 255), 0); return ac.logo(im, .745, .03, .235)
    return end

def evolucao(a, b): # F: as duas metades num corte em diagonal
    W, H = a.size; m = ac.Image.new("L", (W, H), 0); d = ac.ImageDraw.Draw(m); d.polygon([(W * .50, 0), (W, 0), (W, H), (W * .38, H)], fill=255); im = ac.Image.composite(b, a, m); lay = ac.Image.new("RGBA", im.size, (0, 0, 0, 0)); e = ac.ImageDraw.Draw(lay); e.line([(W * .50, 0), (W * .38, H)], fill=(255, 255, 255, 255), width=int(W * .009)); im = ac.Image.alpha_composite(ac.Image.alpha_composite(im, lay.filter(ac.ImageFilter.GaussianBlur(W * .008))), lay)
    im = ac.words(im, "NÍVEL 1", (.20, .885), .14, (235, 235, 240), (170, 174, 186), (24, 24, 32), None, 3); im = ac.words(im, "NÍVEL 500", (.965, .87), .20, (255, 255, 255), (90, 190, 255), (8, 16, 60), (40, 120, 255), 3, anchor="rm"); return ac.logo(im, .02, .03, .235)

SCENES = {"acao": acao, "raro": raro, "reacao": reacao, "boss": boss, "descoberta": descoberta, "fraco": fraco, "forte": forte, "novidade": novidade, "amigos": amigos}
if __name__ == "__main__":
    import time
    names, out = sys.argv[1].split(","), sys.argv[2]; pct = int(sys.argv[3]) if len(sys.argv) > 3 else 50; spp = int(sys.argv[4]) if len(sys.argv) > 4 else 16; os.makedirs(out, exist_ok=True)
    for n in names:
        t = time.time(); reset(spp, (1920, 1080), pct); end = SCENES[n](pct); a = time.time() - t; raw = f"{TMP}/{n}_{pct}.exr"
        if not os.environ.get("SO_ACABAR"): render(raw)
        rgb, z = ac.read(raw); end(rgb, z).convert("RGB").save(f"{out}/{n}.png"); print(n, "montar %.0fs, total %.0fs" % (a, time.time() - t), flush=True)
        if n == "forte": evolucao(ac.Image.open(f"{out}/fraco.png").convert("RGBA"), ac.Image.open(f"{out}/forte.png").convert("RGBA")).convert("RGB").save(f"{out}/evolucao.png")
