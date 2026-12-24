"""Planta da Vila vista de cima, com os nomes, e a lista do que está em cima de outra coisa.
Uso: python planta.py <luau> saida.png [lado em studs = 720] [centro x] [centro z]"""
import sys, os, subprocess, collections
import numpy as np
from PIL import Image, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__))
luau, out = sys.argv[1:3]; side = float(sys.argv[3]) if len(sys.argv) > 3 else 720; ox, oz = (float(sys.argv[4]), float(sys.argv[5])) if len(sys.argv) > 5 else (0, 0)
raw = subprocess.run([sys.executable, os.path.join(HERE, "..", "run_sim.py"), luau, os.path.join(HERE, "planta.luau")], capture_output=True, text=True).stdout
C = np.array([[x, y, z] for x in (-.5, .5) for y in (-.5, .5) for z in (-.5, .5)])
def hull(p):
    p = sorted(map(tuple, p)); r = []
    for seq in (p, p[::-1]):
        h = []
        for q in seq:
            while len(h) > 1 and (h[-1][0] - h[-2][0]) * (q[1] - h[-2][1]) - (h[-1][1] - h[-2][1]) * (q[0] - h[-2][0]) <= 0: h.pop()
            h.append(q)
        r += h[:-1]
    return r
things = collections.OrderedDict(); N = 1400; k = N / side
for line in raw.splitlines():
    if not line.startswith("P\t"): continue
    _, i, kind, name, x, y, z, a, b, c, r, col, shape, solid = line.split("\t")
    R = np.array(r.split(","), float).reshape(3, 3); p = np.array([x, y, z], float); s = np.array([a, b, c], float)
    if shape in ("Ball",) or "Leaves" in name or kind == "Rock": t = np.linspace(0, 6.28, 13); w = (C * s) @ R.T; e = np.abs(w).max(0) * (.9 if kind != "Rock" else 1); poly = [(p[0] + np.cos(q) * e[0], p[2] + np.sin(q) * e[2]) for q in t]; top = p[1] + e[1]; low = p[1] - e[1]
    else: w = (C * s) @ R.T + p; poly = hull(w[:, [0, 2]]); top, low = w[:, 1].max(), w[:, 1].min()
    things.setdefault(int(i), dict(kind=kind, parts=[]))["parts"].append((top, low, poly, tuple(map(int, col.split(","))), name, solid == "true"))
if not things: sys.exit(raw[-2000:])
im = Image.new("RGB", (N, N), (70, 130, 170)); d = ImageDraw.Draw(im)
P = lambda q: ((q[0] - ox + side / 2) * k, (q[1] - oz + side / 2) * k)
for top, _, poly, col, *_ in sorted((p for t in things.values() for p in t["parts"]), key=lambda p: p[0]):
    g = min(1.25, .8 + max(0, top) * .012); d.polygon([P(q) for q in poly], fill=tuple(min(255, int(v * g)) for v in col))
F = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 13)
BIG = {"House", "Stall", "Pagoda", "Torii", "Camp", "Well", "Cart", "Fountain", "Watchtower", "BellTower", "NoticeBoard", "Signpost", "Bridge", "ZenGarden", "Garden", "WaterWheel", "CarpFlags", "FoxGuardian", "GreatSakura", "Portal", "Clothesline", "Spawn", "HouseCorner", "Boat"}
SKIP = {"Ground", "GroundPatch", "GrassPatch", "Path", "PathStone", "TrailStone", "Road", "RoadCurb", "Flower", "FlowerHeart", "FallenLeaf", "Pebble", "Bush", "Mound", "Cliff", "CliffVine", "LedgeMoss", "Moss", "Shore", "ShoreSoil", "Stream", "BankStone", "EnemySpawns", "LanternString", "FloatingRock", "FloatingGrass", "BarrelHoop", "CrateBand", "Grass", "GrassBlade", "Tuft", "TallGrass", "SeaRock", "Rice", "RiceRow", "PaddyBank", "Pond", "PondStone", "PondWater", "Koi", "KoiTail", "Lotus", "LilyPad", "PotRim", "PotPlant"}
mask = {}; T = int(side); 
for i, t in things.items():
    q = np.array([v for p in t["parts"] for v in p[2]]); t["mid"] = (q.min(0) + q.max(0)) / 2; t["low"] = min(p[1] for p in t["parts"]); t["n"] = t["kind"].split(":")[-1]
    if t["kind"] in BIG or ":" in t["kind"] or (len(t["parts"]) > 20 and "Tree" not in t["kind"] and t["kind"] not in SKIP): d.text(P(t["mid"]), t["n"], font=F, fill="white", stroke_width=2, stroke_fill="black", anchor="mm")
    if t["kind"] in SKIP: continue
    m = Image.new("1", (T, T)); e = ImageDraw.Draw(m)
    for p in t["parts"]:
        if p[1] < t["low"] + 9 and "Leaves" not in p[4] and p[0] > .7: e.polygon([(v[0] - ox + side / 2, v[1] - oz + side / 2) for v in p[2]], fill=1)
    a = np.array(m)
    if a.any(): ys, xs = np.nonzero(a); mask[i] = (a, xs.min(), xs.max(), ys.min(), ys.max())
road = np.zeros((T, T), bool)
m = Image.new("1", (T, T)); e = ImageDraw.Draw(m)
for t in things.values():
    if t["kind"] in ("Road", "Path"): [e.polygon([(v[0] - ox + side / 2, v[1] - oz + side / 2) for v in p[2]], fill=1) for p in t["parts"]]
road = np.array(m); keys = list(mask); bad = []
for n, i in enumerate(keys):
    a, x0, x1, y0, y1 = mask[i]; o = int((a & road).sum())
    if o > 6 and things[i]["kind"] not in ("Torii", "Spawn", "Portal", "Fountain", "Bridge", "Lantern"): bad.append((o, things[i], None))
    for j in keys[n + 1:]:
        b, u0, u1, v0, v1 = mask[j]
        if x0 > u1 or u0 > x1 or y0 > v1 or v0 > y1: continue
        o = int((a & b).sum())
        if o > 3 and things[i]["kind"] != things[j]["kind"] or o > 12: bad.append((o, things[i], things[j]))
for o, a, b in sorted(bad, key=lambda q: -q[0])[:90]:
    w = lambda t: f'{t["n"]}({t["mid"][0]:.0f},{t["mid"][1]:.0f})'
    print(f"{o:5d} studs²  {w(a)}  x  {w(b) if b else 'CAMINHO'}")
print(len(bad), "sobreposições;", sum(len(t["parts"]) for t in things.values()), "peças"); im.save(out)
