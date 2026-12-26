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
# feitas aqui, não estão no arquivo: o antebraço esquerdo (o direito espelhado, que aparece quando o escudo se desfaz) e as armas de fogo negro
MADE = {"AnteE": ((3.2, -1.3, 3.5), "BracoE", 5200), "Arco": ((4.35, -3.15, 1.7), "AnteE", 0), "Espada": ((-4.35, -3.15, 1.7), "Mao", 0), "Flecha": ((0, 0, 0), None, 0)}
ORDER = ["Tronco", "Cabeca", "Glow", "BracoD", "AnteD", "Mao", "Dedos", "Pontas", "Fogo", "BracoE", "Escudo", "AnteE", "Arco", "Espada", "Flecha"]
AWAY = {k: V(60 * (i + 1), 0, 0) for i, k in enumerate(MADE)} # pintadas longe do corpo, para ele não fazer sombra nelas
# cor por material: fundo, meio, claro e a borda acesa — a mesma tinta do gigante perfeito (GLOW, em vigia.py). No jogo a peça brilha sozinha: cor clara demais viraria branco
TINT = {"Ametista": ((38, 11, 88), (108, 47, 194), (138, 74, 228), (174, 116, 252)), "Índigo": ((28, 7, 68), (90, 36, 170), (122, 58, 212), (156, 94, 242)),
    "Abismo": ((3, 1, 8), (8, 4, 18), (16, 7, 32), (70, 30, 112)), "Aura": ((84, 36, 176), (112, 50, 200), (140, 76, 230), (174, 116, 252)),
    "Cristal": ((176, 120, 190), (206, 150, 214), (226, 176, 230), (238, 200, 240)), "Olhar": ((255, 226, 130),) * 4,
    "Brasa": ((120, 34, 196), (172, 62, 236), (208, 96, 250), (238, 160, 255)), "Lamina": ((4, 1, 10), (12, 5, 26), (30, 12, 58), (150, 62, 224))}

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

def tube(points, radii, sides=8, flat=1., wide=None, fine=4):
    """tubo liso por `points`, afinando por `radii`; `flat` < 1 achata na direção `wide`"""
    pts, rad_ = np.array(points, float), np.array(radii, float); x = np.arange(len(pts)); xs = np.linspace(0, len(pts) - 1, (len(pts) - 1) * fine + 1)
    from scipy.interpolate import PchipInterpolator as curve
    C, R = curve(x, pts)(xs), curve(x, rad_)(xs); P, T = [], []; side = V(*(wide or (1, 0, 0)))
    for i, c in enumerate(C):
        t = C[min(i + 1, len(C) - 1)] - C[max(i - 1, 0)]; t /= np.linalg.norm(t) + 1e-9; u = side - t * (side @ t); u /= np.linalg.norm(u) + 1e-9; w = np.cross(t, u)
        for k in range(sides): a = 2 * np.pi * k / sides; P.append(c + R[i] * (u * np.cos(a) * flat + w * np.sin(a)))
    for i in range(len(C) - 1):
        for k in range(sides): a, b, c, d = i * sides + k, i * sides + (k + 1) % sides, (i + 1) * sides + k, (i + 1) * sides + (k + 1) % sides; T += [(a, b, d), (a, d, c)]
    for end, ring in ((C[0], range(sides)), (C[-1], range((len(C) - 1) * sides, len(C) * sides))):
        P.append(end); ring = list(ring); o = len(P) - 1; T += [((o, ring[(k + 1) % sides], ring[k]) if end is C[0] else (o, ring[k], ring[(k + 1) % sides])) for k in range(sides)]
    P = np.array(P); N = np.zeros_like(P)
    for a, b, c in T: f = np.cross(P[b] - P[a], P[c] - P[a]); N[a] += f; N[b] += f; N[c] += f
    if sum((N[i] @ (P[i] - C[i // sides])) for i in range(sides, 2 * sides)) < 0: T = [t[::-1] for t in T]; N = -N
    return P, N / (np.linalg.norm(N, axis=1)[:, None] + 1e-9), T
def tongue(root, out, along, size, thick):
    """língua de fogo: nasce em `root`, abre para `out` e se curva para `along`"""
    a, o, l = V(*root), V(*out), V(*along); return tube([a, a + (o * .45 + l * .2) * size, a + (o * .62 + l * .62) * size, a + (o * .5 + l * 1.05) * size], [thick, thick * .8, thick * .45, .012], 6, .5, fine=3)
def weapons():
    arco, espada, flecha = [], [], []
    # ARCO: em pé (Z), aponta para -Y; dois chifres de fogo que se dobram para trás e viram na ponta
    for s in (1, -1):
        limb = [(0, 0, 0), (0, -.34, .75 * s), (0, -.42, 1.7 * s), (0, .02, 2.75 * s), (0, .72, 3.5 * s), (0, .8, 4.2 * s), (0, .38, 4.75 * s)]
        arco.append(("arco", "Lamina", *tube(limb, [.2, .27, .3, .25, .18, .12, .015], 10, .62)))
        arco.append(("fio", "Brasa", *tube([(0, p[1] - .17, p[2]) for p in limb[1:6]], [.03, .09, .1, .08, .02], 6, .8)))
        for at, size, thick in ((1, .75, .15), (2, 1.0, .17), (3, 1.05, .15), (4, .8, .11)):
            p = limb[at]; arco.append(("chama", "Lamina" if at % 2 else "Ametista", *tongue(p, (0, -.8, .25 * s), (0, .25, 1. * s), size, thick)))
    arco.append(("punho", "Ametista", *tube([(0, 0, -.5), (0, -.02, 0), (0, 0, .5)], [.2, .25, .2], 10)))
    # ESPADA: sai para -Y, lâmina preta de labareda com o fio aceso dos dois lados
    n_ = 9; ys = np.linspace(-.55, -7.6, n_); wave = [.06 * np.sin(i * 1.9) for i in range(n_)]; wid = [.34, .46, .56, .5, .56, .48, .42, .28, .012]
    core = [(0, y, w) for y, w in zip(ys, wave)]
    espada.append(("lamina", "Lamina", *tube(core, wid, 10, .3)))
    espada.append(("fio", "Brasa", *tube([(0, y, w) for (_, y, w) in core[:-1]] + [(0, -7.85, 0)], [w * 1.17 for w in wid[:-1]] + [.01], 10, .13)))
    for i, s in ((1, 1), (2, -1), (3, 1), (4, -1), (5, 1), (6, -1)):
        espada.append(("dente", "Lamina", *tongue((0, ys[i], wave[i] + s * wid[i] * .6), (0, -.2, .75 * s), (0, -1., .15 * s), .95 - i * .06, .2 - i * .015)))
    espada.append(("cabo", "Ametista", *tube([(0, 1.15, 0), (0, .3, 0), (0, -.6, 0)], [.17, .15, .18], 8))); espada.append(("pomo", "Brasa", *tube([(0, 1.45, 0), (0, 1.28, 0), (0, 1.1, 0)], [.03, .24, .05], 8)))
    for s in (1, -1): espada.append(("guarda", "Ametista", *tube([(0, -.55, 0), (0, -.72, .55 * s), (0, -.55, 1.05 * s), (0, -1.05, 1.4 * s)], [.24, .2, .13, .012], 8, .7)))
    # FLECHA: aponta para -Y, a origem é onde a corda prende
    flecha.append(("haste", "Brasa", *tube([(0, .1, 0), (0, -2.4, 0), (0, -4.7, 0)], [.06, .085, .06], 6)))
    for w in ((1, 0, 0), (0, 0, 1)): flecha.append(("ponta", "Lamina", *tube([(0, -4.3, 0), (0, -4.75, 0), (0, -5.3, 0), (0, -6.3, 0)], [.05, .42, .3, .012], 8, .22, w)))
    flecha.append(("brasa", "Brasa", *tube([(0, -4.4, 0), (0, -5, 0), (0, -5.9, 0)], [.1, .17, .02], 8)))
    for k in range(3):
        a = k * 2.0944 + .5; o = (np.sin(a), .25, np.cos(a)); flecha.append(("pena", "Ametista", *tongue((0, -.9, 0), o, (0, 1., 0), .95, .13))); flecha.append(("chama", "Lamina", *tongue((0, -4.2, 0), o, (0, 1., 0), .9, .12)))
    return {"Arco": arco, "Espada": espada, "Flecha": flecha}
def left(got):
    """o antebraço esquerdo: o direito espelhado, enxuto, com a mão fechada em volta do punho do arco"""
    parts = {}
    def turn(P, N, at, deg):
        a, R = np.radians(deg), None; c, s_ = np.cos(a), np.sin(a); R = np.array([[1, 0, 0], [0, c, -s_], [0, s_, c]]); return (P - V(*at)) @ R.T + V(*at), N @ R.T
    objs = [o + (0,) for k in ("AnteD", "Mao") for o in got[k]] + [o + (1,) for o in got["Dedos"]] + [o + (2,) for o in got["Pontas"]]; out = []; total = sum(len(o[4]) for o in objs)
    for name, mat, P, N, T, bend in objs:
        if bend == 2: P, N = turn(P, N, PARTS["Pontas"][0], CLOSE[1])
        if bend: P, N = turn(P, N, PARTS["Dedos"][0], CLOSE[0])
        me = bpy.data.meshes.new("e"); me.from_pydata([(-p[0], p[1], p[2]) for p in P], [], [t[::-1] for t in T]); me.shade_smooth(); o = bpy.data.objects.new("e", me); bpy.context.scene.collection.objects.link(o)
        d = o.modifiers.new("d", "DECIMATE"); d.ratio = min(1, max(24, len(T) * MADE["AnteE"][2] / total) / len(T)); d.use_collapse_triangulate = True; parts[o] = (name, mat)
    bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get()
    for o, (name, mat) in parts.items(): me = o.evaluated_get(dg).to_mesh(); me.calc_loop_triangles(); out.append((name, mat, np.array([v.co[:] for v in me.vertices]), np.array([v.normal[:] for v in me.vertices]), [tuple(t.vertices) for t in me.loop_triangles]))
    return out
CLOSE = (-38, -46) # quanto a mão esquerda fecha: dedos e pontas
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
    GOT = load(); PARTS.update(MADE); extra = weapons(); extra["AnteE"] = left(GOT)
    for k, objs in extra.items(): move = AWAY[k] + (V(*MADE[k][0]) if k != "AnteE" else 0); GOT[k] = [(a, b, P + move, N, T) for a, b, P, N, T in objs]
    allP, allT = [], []
    for objs in GOT.values():
        for _, _, P, _, T in objs: base = len(allP); allP += [tuple(p) for p in P]; allT += [(a + base, b + base, c + base) for a, b, c in T]
    TREE = BVHTree.FromPolygons(allP, allT); out, W = [], {"base": (255, 255, 255)}
    work = sorted(ORDER, key=lambda n: -PARTS[n][2])
    with get_context("fork").Pool(4) as pool: done = dict(zip(work, pool.map(paint, work, 1)))
    for name in ORDER:
        joint, up, _ = PARTS[name]; m = Mesh(); m.P, m.N, m.T, m.G, C = done[name]
        m.P = [p - V(*joint) - AWAY.get(name, 0) for p in m.P]; L = {}
        for p, v, c in zip(m.P, m.N, C): L[key(p)] = np.array(c) / 255
        out.append((name, m, W, (lambda L: lambda p, v, g: L[key(p)])(L), V(*joint), up))
    export("Armadura", out, sys.argv[1], "Modelo feito pelo dono do jogo (tools/fauna/fontes/SuzanoArmadura.blend)")
    if len(sys.argv) > 2:
        bpy.ops.wm.read_factory_settings(use_empty=True); items = [] # sem a cena de estúdio do arquivo, que é lenta
        for k, (name, m, c, sh, j, _) in enumerate(o for o in out if o[0] not in ("Escudo", "Flecha")): M = np.eye(4); M[:3, 3] = j; items.append((m, c, sh, M))
        for i, cam in enumerate(((0, -26, 5), (-19, -17, 7), (0, 26, 6))): photo(items, sys.argv[2].replace(".png", "%d.png" % i), cam, (0, 0, 4.2), 50, (1000, 760), (2,))
if __name__ == "__main__": main()
