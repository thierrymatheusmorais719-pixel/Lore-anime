"""O Suzano de armadura: o modelo é do dono do jogo (fontes/SuzanoArmadura.blend, feito de peças com nome). Aqui ele só é enxugado, pintado e separado
nas partes que mexem. Uso: python armadura.py <pasta de saída> [foto.png]. O arquivo é aberto sem rodar nada que esteja dentro dele."""
import os, re, sys
import numpy as np, bpy
from multiprocessing import get_context
from mathutils import Vector, noise as mist
from mathutils.bvhtree import BVHTree
from sculpt import Mesh, V, export, photo

def key(p): return tuple(np.round(p, 5))
HERE = os.path.dirname(os.path.abspath(__file__))
# peça: (junta, quem segura, triângulos, quais objetos do arquivo). A primeira regra que serve fica com o objeto; .000 = nome sem número
def n(*names): return re.compile("^(%s)$" % "|".join(names))
RULES = [
    ("Glow", n(r"Olho.*", r"Luz interior.*", "Selo")),
    ("Fogo", n(r"Fogo negro.*", "Selo da chama")),
    ("Dedos", n("Garra", r"Garra\.0(04|08|12)", r"Articulação.*")),
    ("Pontas", n(r"Garra.*")),
    ("Mao", n("Palma", "Polegar")),
    ("AnteD", n(r"Escama.*", "Pulso", r"Centelha\.006")),
    ("Escudo", n("Égide", r"Espiral.*", r"Borda viva.*", r"Brasão.*", r"Labareda\.00[678]", r"Fagulha\.00[678]", r"Língua\.00[678]", r"Ponta de fogo.*", r"Centelha\.00[45]")),
    ("BracoD", n("Ombreira", "Braçal", r"Braçal\.00[12]", "Labareda", "Fagulha", "Língua", "Rastro", r"Rastro\.00[12]", "Centelha", r"Centelha\.008")),
    ("BracoE", n(r"Ombreira\.001", r"Braçal\.00[345]", r"Labareda\.001", r"Fagulha\.001", r"Língua\.001", r"Rastro\.00[345]")),
    ("Tronco", n("Tronco", r"Costela.*", r"Couraça.*", "Gola")),
    ("Cabeca", n(r".*")),
]
PARTS = {"Tronco": ((0, .2, .4), None, 8500), "Cabeca": ((0, .1, 5.0), "Tronco", 19000), "Glow": ((0, .1, 5.0), "Cabeca", 1100),
    "BracoD": ((-2.4, 0, 4.6), "Tronco", 6500), "AnteD": ((-3.2, -1.3, 3.5), "BracoD", 5000), "Mao": ((-3.0, -1.9, 2.4), "AnteD", 2400), "Dedos": ((-4.3, -2.7, 1.5), "Mao", 3600), "Pontas": ((-4.45, -3.3, .95), "Dedos", 3400), "Fogo": ((-4.4, -3.6, 1.5), "Mao", 3000),
    "BracoE": ((2.4, 0, 4.6), "Tronco", 5500), "Escudo": ((3.0, -1.3, 3.6), "BracoE", 18000)}
ORDER = ["Tronco", "Cabeca", "Glow", "BracoD", "AnteD", "Mao", "Dedos", "Pontas", "Fogo", "BracoE", "Escudo"]
# cor por material: fundo, meio, claro e a borda acesa. No jogo a peça brilha sozinha: cor clara demais viraria branco
TINT = {"Ametista": ((26, 7, 54), (72, 22, 124), (104, 42, 164), (156, 96, 214)), "Índigo": ((14, 5, 30), (34, 13, 66), (56, 24, 102), (104, 58, 168)),
    "Abismo": ((3, 1, 8), (8, 4, 18), (16, 7, 32), (70, 30, 112)), "Aura": ((56, 20, 104), (98, 40, 164), (128, 66, 196), (164, 108, 224)),
    "Cristal": ((176, 120, 190), (206, 150, 214), (226, 176, 230), (238, 200, 240)), "Olhar": ((255, 226, 130),) * 4}

def load():
    bpy.context.preferences.filepaths.use_scripts_auto_execute = False
    bpy.ops.wm.open_mainfile(filepath=os.path.join(HERE, "fontes", "SuzanoArmadura.blend"), use_scripts=False, load_ui=False)
    groups = {k: [] for k in PARTS}
    for o in sorted(bpy.data.objects, key=lambda o: o.name):
        if o.type != "MESH" or o.name.startswith(("Partícula", "Fundo")): continue
        o.name = o.name; name = re.sub(r"\.000$", "", o.name)
        groups[next(g for g, r in RULES if r.match(name))].append(o)
    size = lambda o: max(o.dimensions)
    for g, objs in groups.items(): # cada objeto recebe triângulos pelo tamanho; as espirais, finas e compridas, recebem mais
        w = {o: size(o) ** 1.15 * (1.9 if o.name.startswith("Espiral") else .7 if o.name.startswith(("Centelha", "Língua", "Fagulha")) else 1) for o in objs}; tot = sum(w.values())
        for o in objs:
            sub = next((m for m in o.modifiers if m.type == "SUBSURF"), None)
            if sub: sub.levels = 1 if o.name.startswith(("Espiral", "Selo da")) else 2
            elif len(o.data.vertices) > 100 and not o.name.startswith(("Olho", "Luz")): o.modifiers.new("s", "SUBSURF").levels = 2 if size(o) > 2.5 else 1
            o["alvo"] = max(60, PARTS[g][2] * w[o] / tot)
    bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get(); have = {}
    for objs in groups.values():
        for o in objs: me = o.evaluated_get(dg).to_mesh(); me.calc_loop_triangles(); have[o] = len(me.loop_triangles)
    for o, c in have.items():
        if c > o["alvo"]: d = o.modifiers.new("d", "DECIMATE"); d.ratio = o["alvo"] / c; d.use_collapse_triangulate = True
    bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get(); out = {}
    for g, objs in groups.items():
        out[g] = []
        for o in objs:
            me = o.evaluated_get(dg).to_mesh(); me.calc_loop_triangles(); M = o.matrix_world; R = M.to_3x3().inverted().transposed()
            P = np.array([M @ v.co for v in me.vertices]); N = np.array([(R @ v.normal).normalized() for v in me.vertices]); T = [tuple(t.vertices) for t in me.loop_triangles]
            if M.to_3x3().determinant() < 0: T = [t[::-1] for t in T]
            out[g].append((o.name, o.data.materials[0].name, P, N, T))
    keep = [] # os nós dos dedos vêm num objeto só por dedo: os da frente vão com as pontas
    for name, mat, P, N, T in out["Dedos"]:
        if not name.startswith("Articulação"): keep.append((name, mat, P, N, T)); continue
        top = list(range(len(P)))
        def root(i):
            while top[i] != i: top[i] = top[top[i]]; i = top[i]
            return i
        for a, b, c in T: top[root(a)] = root(b); top[root(b)] = root(c)
        isle = np.array([root(i) for i in range(len(P))]); front = np.array([P[isle == k][:, 1].mean() < -3.15 for k in isle])
        for flag, bag in ((False, keep), (True, out["Pontas"])):
            at = np.flatnonzero(front == flag); to = {int(i): j for j, i in enumerate(at)}
            if len(at): bag.append((name, mat, P[at], N[at], [tuple(to[i] for i in t) for t in T if t[0] in to]))
    out["Dedos"] = keep
    return out

def rays(count=26):
    i = np.arange(count) + .5; z = 1 - i / count; a = i * 2.39996; r = np.sqrt(1 - z * z); return np.stack([r * np.cos(a), r * np.sin(a), z], 1)
GOT, TREE, D = {}, None, rays()
def paint(name):
    m, C = Mesh(), []; m.P, m.N, m.T, m.G = [], [], [], []
    for obj, mat, P, N, T in GOT[name]:
        # borda: o quanto o ponto é saliente em relação aos vizinhos
        conv = np.zeros(len(P)); cnt = np.zeros(len(P))
        for t in T:
            for a, b in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0])):
                e = P[a] - P[b]; l = np.linalg.norm(e) + 1e-9; conv[a] += N[a] @ e / l; conv[b] -= N[b] @ e / l; cnt[a] += 1; cnt[b] += 1
        conv = conv / np.maximum(cnt, 1); rim = np.clip((conv - .2) / .32, 0, 1)
        tint = np.array(TINT[mat], float)
        for i, (p, nn) in enumerate(zip(P, N)):
            up_ = V(0, 0, 1) if abs(nn[2]) < .9 else V(1, 0, 0); x = np.cross(up_, nn); x /= np.linalg.norm(x) + 1e-9; y = np.cross(nn, x); o = Vector(p + nn * .03); hit = 0.
            for d in D:
                h = TREE.ray_cast(o, Vector(x * d[0] + y * d[1] + nn * d[2]), .8)
                if h[0] is not None: hit += (1 - h[3] / .8) * (.4 + .6 * d[2])
            ao = min(1, hit / len(D) * 2.0); cloud = mist.fractal(Vector(p * .85), .9, 2.0, 4)
            k = .5 + .17 * nn[2] - .14 * nn[1] + .42 * cloud - .75 * ao + .75 * rim[i] * (1 - ao)
            C.append([np.interp(k, (0, .4, .72, 1.05), tint[:, j]) for j in range(3)])
        base = len(m.P); m.P += [np.array(p) for p in P]; m.N += [np.array(v) for v in N]; m.T += [(a + base, b + base, c + base) for a, b, c in T]; m.G += ["base"] * len(T)
    return m.P, m.N, m.T, m.G, C
def main():
    global GOT, TREE
    GOT = load(); allP, allT = [], []
    for objs in GOT.values():
        for _, _, P, _, T in objs: base = len(allP); allP += [tuple(p) for p in P]; allT += [(a + base, b + base, c + base) for a, b, c in T]
    TREE = BVHTree.FromPolygons(allP, allT); out, W = [], {"base": (255, 255, 255)}
    work = sorted(ORDER, key=lambda n: -PARTS[n][2])
    with get_context("fork").Pool(4) as pool: done = dict(zip(work, pool.map(paint, work, 1)))
    for name in ORDER:
        joint, up, _ = PARTS[name]; m = Mesh(); m.P, m.N, m.T, m.G, C = done[name]
        m.P = [p - V(*joint) for p in m.P]; L = {}
        for p, v, c in zip(m.P, m.N, C): L[key(p)] = np.array(c) / 255
        out.append((name, m, W, (lambda L: lambda p, v, g: L[key(p)])(L), V(*joint), up))
    export("Armadura", out, sys.argv[1], "Modelo feito pelo dono do jogo (tools/fauna/fontes/SuzanoArmadura.blend)")
    if len(sys.argv) > 2:
        bpy.ops.wm.read_factory_settings(use_empty=True); items = [] # sem a cena de estúdio do arquivo, que é lenta
        for name, m, c, sh, j, _ in out: M = np.eye(4); M[:3, 3] = j; items.append((m, c, sh, M))
        for i, cam in enumerate(((0, -26, 5), (-19, -17, 7), (0, 26, 6))): photo(items, sys.argv[2].replace(".png", "%d.png" % i), cam, (0, 0, 4.2), 50, (1000, 760), (2,))
if __name__ == "__main__": main()
