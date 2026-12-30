"""Anima o boneco R6 no Blender e leva o resultado para o jogo.

Uso (Blender como módulo `bpy`, ou `blender -b -P r6.py -- <argumentos>`):
  python r6.py exportar                 clipes.py -> Blender (curvas) -> src/.../AnimationSystem/AnimationDefinitions.luau e tools/anim/AnimacoesR6.rbxmx
  python r6.py foto saida.png Run Jump 6  folha com 6 poses de cada clipe
  python r6.py video pasta 0 120        um PNG por quadro com seis bonecos em movimento (juntar com o ffmpeg)
  python r6.py blend saida.blend        o arquivo do Blender com o boneco e uma Action por clipe, para editar à mão

Blender: X = direita, Y = frente, Z = cima (o Roblox usa X, -Z, Y). Os pés são metas no chão: a perna reta do R6 aponta para a meta e, quando
a meta está perto demais, sobe um pouco para dentro do tronco (é assim que o R6 "dobra" o joelho).
"""
import math, os, sys
import bpy
import numpy as np
from mathutils import Matrix, Vector, Euler
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from clipes import CLIPS, STRIDE
from pacote_r6 import PACOTE, STRIDE_PACOTE # animações prontas do pacote do dono, copiadas quadro a quadro
SRC = os.path.join(HERE, "..", "..", "src", "ReplicatedStorage", "Modules", "AnimationSystem")
RATE = 30
CH = {"move": 3, "torso": 3, "head": 3, "ra": 3, "la": 3, "rf": 3, "lf": 3, "hips": 1, "spin": 1}
rad, deg = math.radians, math.degrees

# ---------------------------------------------------------------- curvas
def build():
    """um Empty por canal; cada clipe vira uma Action com F-Curves de verdade"""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    ctl = {}
    for n in CH:
        o = bpy.data.objects.new("ctl_" + n, None); bpy.context.scene.collection.objects.link(o); o.empty_display_size = .25; ctl[n] = o
    acts = {}
    for name, c in CLIPS.items():
        for ch, width in CH.items():
            o = ctl[ch]; o.animation_data_clear(); o.location = (0, 0, 0)
            last = None
            for t, k in c["keys"]:
                if ch not in k and (t > 0 or any(ch in q for _, q in c["keys"])): continue
                v = k.get(ch, 0); v = (v or (0, 0, 0)) if width == 3 else (v, 0, 0)
                o.location = v; o.keyframe_insert("location", frame=t * 100)
            a = o.animation_data.action if o.animation_data else None
            assert a, (name, ch)
            a.name = name + "." + ch; a.use_fake_user = True
            ease = {round(t * 100, 3): k["ease"][ch] for t, k in c["keys"] if ch in k.get("ease", {})}
            for fc in curves(a):
                for p in fc.keyframe_points:
                    p.interpolation = ease.get(round(p.co.x, 3), "BEZIER"); p.handle_left_type = p.handle_right_type = "AUTO_CLAMPED"
                if c["loop"]: smooth_loop(fc)
                fc.update()
            acts[name, ch] = a
    return acts
def curves(a):
    return list(a.fcurves) if hasattr(a, "fcurves") else [f for l in a.layers for s in l.strips for b in s.channelbags for f in b.fcurves]
def smooth_loop(fc):
    """emenda a volta: repete a volta inteira antes e depois, para a curva entrar e sair com a mesma inclinação"""
    pts = [(p.co.x, p.co.y, p.interpolation) for p in fc.keyframe_points if p.co.x < 99.99]
    while fc.keyframe_points: fc.keyframe_points.remove(fc.keyframe_points[0], fast=True)
    for lap in (-1, 0, 1):
        for x, y, i in pts: fc.keyframe_points.insert(x + lap * 100, y, options={"FAST"})
    fc.update()
    for n, p in enumerate(fc.keyframe_points): p.interpolation = pts[n % len(pts)][2]; p.handle_left_type = p.handle_right_type = "AUTO_CLAMPED"

def sample(acts, name, u):
    out = {}
    for ch, width in CH.items():
        v = [0, 0, 0]
        for fc in curves(acts[name, ch]): v[fc.array_index] = fc.evaluate(u * 100)
        out[ch] = v if width == 3 else v[0]
    return out

# ---------------------------------------------------------------- pose do R6 (mesma conta do jogo, em eixos do Roblox)
def rot(x, y, z): # Y, depois X, depois Z
    return Matrix.Rotation(rad(y), 4, "Y") @ Matrix.Rotation(rad(x), 4, "X") @ Matrix.Rotation(rad(z), 4, "Z")
def T(x, y, z): return Matrix.Translation((x, y, z))
def solve(s):
    """canais -> valores do jogo: move, torso, head, ra, la, perna direita e esquerda (X, Y, Z, encolhe), spin"""
    m = s["move"]; body = T(m[0], m[1], -m[2]) @ T(0, -1, 0) @ rot(*s["torso"]) @ T(0, 1, 0)
    legs = []
    for side, foot in ((1, s["rf"]), (-1, s["lf"])):
        hip = body @ Vector((.5 * side, -1, 0)); goal = Vector((foot[0], foot[1] - 3, -foot[2])); d = goal - hip
        yaw = s["hips"] * .6; d2 = Matrix.Rotation(-rad(yaw), 3, "Y") @ d; L = d.length
        n = d2.normalized(); b = deg(math.asin(max(-1, min(1, n.x)))); a = deg(math.atan2(-n.z, -n.y))
        up = max(-.12, min(1.0, 2 - L)); R = rot(a, yaw, b); low = (hip + R.to_3x3() @ Vector((0, up - 2, 0))).y - .5 * (abs(R[1][0]) + abs(R[1][2]))
        if low < -3.06: up = min(1.15, up + (-3.06 - low) / max(.35, R[1][1])) # a quina da sola não entra no chão
        legs.append((a, yaw, b, up))
    return dict(move=(m[0], m[1], -m[2]), torso=s["torso"], head=s["head"], ra=s["ra"], la=s["la"], rl=legs[0], ll=legs[1], spin=s["spin"])
def pose(v):
    """valores do jogo -> matriz de cada peça, no espaço do HumanoidRootPart"""
    g = T(0, -.4, 0) @ Matrix.Rotation(rad(v["spin"]), 4, "X") @ T(0, .4, 0)
    body = T(*v["move"]) @ T(0, -1, 0) @ rot(*v["torso"]) @ T(0, 1, 0)
    out = {"Torso": body, "Head": body @ T(0, 1, 0) @ rot(*v["head"]) @ T(0, .5, 0)}
    for n, s, k in (("Right Arm", 1, "ra"), ("Left Arm", -1, "la")): out[n] = body @ T(1.25 * s, .6, 0) @ rot(*v[k]) @ T(.25 * s, -.6, 0)
    for n, s, k in (("Right Leg", 1, "rl"), ("Left Leg", -1, "ll")):
        x, y, z, up = v[k]; hip = body @ Vector((.5 * s, -1, 0)); out[n] = T(*hip) @ rot(x, y, z) @ T(0, up - 1, 0)
    return {n: g @ m for n, m in out.items()}
SIZE = {"Torso": (2, 2, 1), "Head": (1.2, 1.2, 1.2), "Right Arm": (1, 2, 1), "Left Arm": (1, 2, 1), "Right Leg": (1, 2, 1), "Left Leg": (1, 2, 1)}

# ---------------------------------------------------------------- exportar
ORDER = [("move", 3), ("torso", 3), ("head", 3), ("ra", 3), ("la", 3), ("rl", 4), ("ll", 4), ("spin", 1)]
def frames(acts, name):
    c = CLIPS[name]; n = 40 if name in STRIDE else max(4, round(c["time"] * RATE))
    rows = [solve(sample(acts, name, i / n)) for i in range(n + 1)]
    if c["loop"]: rows[-1] = rows[0]
    return n, rows
def export(acts):
    os.makedirs(SRC, exist_ok=True)
    o = ["--!strict", "-- AnimationDefinitions (ModuleScript) — ReplicatedStorage > Modules > AnimationSystem > AnimationDefinitions",
         "-- GERADO por tools/anim/r6.py a partir das curvas feitas no Blender (tools/anim/clipes.py). Não editar à mão.",
         "-- Cada quadro tem 24 números: move (3), torso (3), head (3), braço direito (3), braço esquerdo (3), perna direita (X, Y, Z, encolhe),",
         "-- perna esquerda (idem) e spin. Ângulos em décimos de grau; distâncias em milésimos de stud.", "",
         "export type Clip = { Time: number, Loop: boolean, Count: number, Stride: number?, Data: { number } }", "local Clips: { [string]: Clip } = {}"]
    dist = {0, 1, 2, 18, 22}
    for name, c in CLIPS.items():
        n, rows = frames(acts, name); data = []
        for r in rows:
            flat = [x for k, w in ORDER for x in (r[k] if w > 1 else (r[k],))]
            data += [round(x * (1000 if i in dist else 10)) for i, x in enumerate(flat)]
        o.append("Clips.%s = { Time = %g, Loop = %s, Count = %d, %sData = { %s } } -- %s" % (name, c["time"], str(c["loop"]).lower(), n, "Stride = %g, " % STRIDE[name] if name in STRIDE else "", ", ".join(map(str, data)), c["note"] or "espelho"))
    o += ["", "-- pacote R6 do dono do jogo (tools/anim/pacote_r6.py): AnimationConfig.Troca diz onde cada uma entra"]
    for name, (time, loop, n, note, rows) in PACOTE.items():
        o.append("Clips.%s = { Time = %g, Loop = %s, Count = %d, %sData = { %s } } -- %s" % (name, time, str(loop).lower(), n, "Stride = %g, " % STRIDE_PACOTE[name] if name in STRIDE_PACOTE else "", ", ".join(str(x) for r in rows for x in r), note))
    o += ["", "return Clips", ""]
    open(os.path.join(SRC, "AnimationDefinitions.luau"), "w", encoding="utf-8").write("\n".join(o))
    rbxmx(acts); print("%d clipes, %d KB" % (len(CLIPS), sum(map(len, o)) // 1024))
JOINT = {"Torso": ((0, 0, 0), (0, 0, 0), "root"), "Head": ((0, 1, 0), (0, -.5, 0), "root"), "Right Arm": ((1, .5, 0), (-.5, .5, 0), 90), "Left Arm": ((-1, .5, 0), (.5, .5, 0), -90), "Right Leg": ((1, -1, 0), (.5, 1, 0), 90), "Left Leg": ((-1, -1, 0), (-.5, 1, 0), -90)}
def rbxmx(acts):
    """as mesmas animações como KeyframeSequence, para publicar pelo editor de animações do Roblox se um dia quiser"""
    ref = [0]
    def item(cls, props, kids=()):
        ref[0] += 1; return '<Item class="%s" referent="A%d"><Properties>%s</Properties>%s</Item>' % (cls, ref[0], props, "".join(kids))
    def s(n, v): return '<string name="%s">%s</string>' % (n, v)
    def cf(m): return '<CoordinateFrame name="CFrame"><X>%.4f</X><Y>%.4f</Y><Z>%.4f</Z>' % tuple(m.translation) + "".join("<R%d%d>%.5f</R%d%d>" % (i, j, m[i][j], i, j) for i in range(3) for j in range(3)) + "</CoordinateFrame>"
    turn = Matrix(((-1, 0, 0, 0), (0, 0, 1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
    seqs = []
    for name, c in CLIPS.items():
        n, rows = frames(acts, name); keys = []; step = 1 if c["loop"] and name not in STRIDE else 2
        idx = list(range(0, n + 1, step)); idx += [n] if idx[-1] != n else []
        for i in idx:
            P = pose(rows[i]); tr = {}
            for part, (c0, c1, r) in JOINT.items():
                R = turn if r == "root" else Matrix.Rotation(rad(r), 4, "Y"); base = Matrix.Identity(4) if part == "Torso" else P["Torso"]
                tr[part] = (T(*c0) @ R).inverted() @ base.inverted() @ P[part] @ (T(*c1) @ R)
            po = lambda p, kids=(): item("Pose", s("Name", p) + cf(tr.get(p, Matrix.Identity(4))) + '<float name="Weight">1</float>', kids)
            keys.append(item("Keyframe", s("Name", "Keyframe") + '<float name="Time">%.4f</float>' % (i / n * (c["time"] if name not in STRIDE else .5)), [po("HumanoidRootPart", [po("Torso", [po(p) for p in JOINT if p != "Torso"])])]))
        prio = 0 if name in ("Idle", "CombatIdle", "IdleAjusta", "IdlePeso") else 1 if name in STRIDE or name in ("RunStart", "RunStop", "Jump", "Rise", "Apex", "Fall", "FallFast", "LandSoft", "LandHard") else 2
        seqs.append(item("KeyframeSequence", s("Name", name) + '<bool name="Loop">%s</bool><token name="Priority">%d</token>' % (str(c["loop"]).lower(), prio), keys))
    open(os.path.join(HERE, "AnimacoesR6.rbxmx"), "w").write('<roblox version="4">' + item("Folder", s("Name", "AnimacoesR6"), seqs) + "</roblox>")

# ---------------------------------------------------------------- boneco, foto e .blend
RB = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1))) # Roblox -> Blender
def material(name, color):
    m = bpy.data.materials.get(name)
    if not m:
        m = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (*[c ** 2.2 for c in color], 1); b.inputs["Roughness"].default_value = .6
    return m
def solid(kind, size, round):
    """caixa ou cilindro (deitado no eixo Z) com as quinas arredondadas"""
    import bmesh
    bm = bmesh.new()
    if kind == "box": bmesh.ops.create_cube(bm, size=1); rim = bm.edges[:]
    elif kind == "ball": bmesh.ops.create_uvsphere(bm, u_segments=28, v_segments=16, radius=.5); rim = []
    else: bmesh.ops.create_cone(bm, cap_ends=True, segments=28, radius1=.5, radius2=.5, depth=1); rim = [e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) < .01]
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    if rim: bmesh.ops.bevel(bm, geom=rim, offset=round, segments=4, affect="EDGES")
    me = bpy.data.meshes.new("x"); bm.to_mesh(me); bm.free()
    for p in me.polygons: p.use_smooth = kind != "box"
    return me
SKIN, SUIT, PANTS, RED, HAIR, WRAP, INK = ("pele", (.95, .77, .62)), ("roupa", (.17, .27, .47)), ("calca", (.15, .17, .25)), ("detalhe", (.82, .17, .15)), ("cabelo", (.12, .12, .16)), ("faixa", (.80, .80, .78)), ("olho", (.05, .05, .07))
def pieces(n):
    """o que se vê em cada peça: { forma, tamanho, posição, quina, cor } em eixos do Blender"""
    if n == "Head":
        out = [("cyl", (1.2, 1.2, 1.2), (0, 0, 0), .2, SKIN), ("ball", (1.36, 1.36, 1.05), (0, -.05, .26), 0, HAIR), ("cyl", (1.38, 1.38, .18), (0, 0, .17), .04, RED)]
        out += [("box", (.12, .06, .24), (x, .575, -.12), .02, INK) for x in (-.2, .2)]
        out += [("box", (.12, .5, .1), (.1 * s, -.8, .08 - .05 * s), .03, RED) for s in (-1, 1)]
        return out
    if n == "Torso": return [("box", (2, 1, 2), (0, 0, 0), .06, SUIT), ("box", (2.05, 1.05, .24), (0, 0, -.68), .04, RED)]
    if "Arm" in n: return [("box", (1, 1, 1.1), (0, 0, .45), .06, SUIT), ("box", (.92, .92, .5), (0, 0, -.32), .04, WRAP), ("box", (.98, .98, .46), (0, 0, -.77), .08, SKIN)]
    return [("box", (1, 1, 1.45), (0, 0, .275), .06, PANTS), ("box", (1.03, 1.03, .56), (0, 0, -.72), .08, WRAP)]
def limb(name):
    """a peça inteira numa malha só"""
    import bmesh
    me = bpy.data.meshes.get("m_" + name)
    if me: return me
    me = bpy.data.meshes.new("m_" + name); whole = bmesh.new()
    for i, (kind, size, at, round, color) in enumerate(pieces(name)):
        part = solid(kind, size, round); part.transform(T(*at)); start = len(whole.faces); whole.from_mesh(part); whole.faces.ensure_lookup_table()
        for f in whole.faces[start:]: f.material_index = i
        me.materials.append(material(*color))
    whole.to_mesh(me); whole.free(); return me
def body(P, at, tag):
    for n, m in P.items():
        o = bpy.data.objects.new(n + tag, limb(n)); o.matrix_world = T(*at) @ RB @ m @ RB.inverted(); bpy.context.scene.collection.objects.link(o)
def stage(cam, look, lens, size):
    sc = bpy.context.scene; w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.62, .7, .8, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .9
    s = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); s.rotation_euler = (rad(40), 0, rad(-35)); s.data.energy = 3; s.data.angle = .1; sc.collection.objects.link(s)
    c = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); c.location = cam; c.rotation_euler = (Vector(look) - Vector(cam)).to_track_quat("-Z", "Y").to_euler(); c.data.lens = lens; sc.collection.objects.link(c); sc.camera = c; c.data.type = "ORTHO"; c.data.ortho_scale = lens
    sc.render.engine = "CYCLES"; sc.cycles.samples = 8; sc.cycles.use_denoising = True; sc.view_settings.view_transform = "Standard"; sc.render.resolution_x, sc.render.resolution_y = size
def photo(acts, path, names, count=8):
    """uma linha por clipe, vista de lado e meio de frente"""
    gap, high = 5.2, 7.4
    def look(n, i):
        if n not in PACOTE: return pose(solve(sample(acts, n, i / (count if CLIPS[n]["loop"] else count - 1))))
        _, loop, k, _, rows = PACOTE[n]; v = [x * (.001 if j in (0, 1, 2, 18, 22) else .1) for j, x in enumerate(rows[round(i / (count if loop else count - 1) * k)])]
        return pose(dict(move=v[:3], torso=v[3:6], head=v[6:9], ra=v[9:12], la=v[12:15], rl=v[15:19], ll=v[19:23], spin=v[23]))
    data = [(r, i, look(n, i)) for r, n in enumerate(names) for i in range(count)]
    for r, i, P in data:
        turn = Matrix.Rotation(rad(float(os.environ.get("VISTA", -122))), 4, "Z"); at = Vector((i * gap, 0, -r * high))
        for n in P: P[n] = RB.inverted() @ turn @ RB @ P[n]
        body(P, at, "_%d_%d" % (r, i))
    import bmesh
    for r in range(len(names)):
        me = bpy.data.meshes.new("chao"); bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); bmesh.ops.scale(bm, vec=(count * gap, 5, .1), verts=bm.verts); bm.to_mesh(me); bm.free(); me.materials.append(material("chao", (.5, .52, .5))); o = bpy.data.objects.new("chao", me); o.location = ((count - 1) * gap / 2, 0, -r * high - 3.05); bpy.context.scene.collection.objects.link(o)
    cx, cz = (count - 1) * gap / 2, -(len(names) - 1) * high / 2; W, Hh = count * gap, len(names) * high
    stage((cx, -40, cz + 7), (cx, 0, cz), max(W, Hh), (1600, int(1600 * Hh / W))); sc = bpy.context.scene; sc.render.filepath = path; bpy.ops.render.render(write_still=True)
def video(acts, folder, first, last):
    """seis bonecos em movimento (parado, trote, disparada, corrida ninja, sequência de golpes e pulo): um PNG por quadro, a 30 por segundo"""
    def mix(a, b, k): return {n: tuple(x + (y - x) * k for x, y in zip(a[n], b[n])) if isinstance(a[n], tuple) else a[n] + (b[n] - a[n]) * k for n in a}
    def at(n, u): return {k: tuple(v) if hasattr(v, "__len__") else v for k, v in sample(acts, n, u).items()}
    def chain(t, parts, fade=.09):
        total = sum(d for _, d in parts); t %= total; back = parts[-1]
        for n, d in parts:
            if t < d:
                now = at(n, t / d if not CLIPS[n]["loop"] else t / CLIPS[n]["time"] % 1)
                return mix(at(back[0], .999 if not CLIPS[back[0]]["loop"] else 0), now, min(1, t / fade)), n, t / d
            t -= d; back = (n, d)
    def flipped(c): from clipes import mirrored; return {k: v for k, v in mirrored(c).items()}
    combo = [("Punch%d" % i, .42) for i in (1, 2, 3, 4)] + [("CombatIdle", .32)]; whole = sum(d for _, d in combo)
    hop = [("Jump", .34), ("Apex", .2), ("Fall", .26), ("LandSoft", .34), ("Idle", .86)]
    gap, high = 5.6, 7.2; sc = bpy.context.scene; stage((gap, -40, 9), (gap, 0, -high / 2 + .2), 17.4, (800, 676)); sc.cycles.samples = 4; sc.render.use_persistent_data = True; sc.render.image_settings.file_format = "PNG"
    for r in (0, 1):
        o = bpy.data.objects.new("chao%d" % r, solid("box", (3 * gap, 5.4, .1), .02)); o.data.materials.append(material("chao", (.5, .52, .5))); o.location = (gap, 0, -r * high - 3.05); sc.collection.objects.link(o)
    man = [{n: bpy.data.objects.new(n + str(i), limb(n)) for n in SIZE} for i in range(6)]
    lines = [[bpy.data.objects.new("faixa", solid("box", (3.2, .12, .02), .005)) for _ in range(3)] for _ in range(6)]
    for g in man:
        for o in g.values(): sc.collection.objects.link(o)
    for g in lines:
        for o in g: o.data.materials.append(material("faixa", (.8, .8, .78))); sc.collection.objects.link(o)
    for f in range(first, last):
        t = f / 30; up = 0; sets = [(at("Idle", t / 2.6 % 1), 0)]
        for n, v in (("Walk", 16), ("Run", 26), ("RunNinja", 28)): sets.append((at(n, t * v / STRIDE[n] % 1), v))
        c, _, _ = chain(t, combo); sets.append((flipped(c) if int(t / whole) % 2 else c, 0))
        c, n, u = chain(t, hop, .07); air = {"Jump": .34 * u, "Apex": .34 + .2 * u, "Fall": .54 + .26 * u}.get(n); up = 0 if air is None else 17.5 * air * (.8 - air) * (2.6 / 2.8); sets.insert(2, (c, 0))
        for i, (ch, v) in enumerate(sets):
            P = pose(solve(ch)); base = Vector((i % 3 * gap, 0, -(i // 3) * high)); turn = Matrix.Rotation(rad(-62), 4, "Z") if i != 5 else Matrix.Rotation(rad(-118), 4, "Z")
            for n, m in P.items(): man[i][n].matrix_world = T(base.x, base.y, base.z + (up if i == 2 else 0)) @ turn @ RB @ m @ RB.inverted()
            for j, o in enumerate(lines[i]): # riscos no chão andando para trás, na velocidade do corpo
                y = (j * 7 - t * v) % 21 - 10.5; q = turn @ Vector((0, y, 0)); o.matrix_world = T(base.x + q.x, base.y + q.y, base.z - 2.99) @ turn; o.hide_render = v == 0 or abs(q.x) > gap / 2 - .3 or abs(q.y) > 2.4
        sc.render.filepath = os.path.join(folder, "q%04d.png" % f); bpy.ops.render.render(write_still=True)
def blend(acts, path):
    """boneco com as peças animadas quadro a quadro: uma Action por clipe em cada peça"""
    sc = bpy.context.scene; sc.render.fps = RATE; obj = {}
    for n in SIZE: obj[n] = bpy.data.objects.new(n, limb(n)); sc.collection.objects.link(obj[n]); obj[n].rotation_mode = "QUATERNION"
    for name, c in CLIPS.items():
        k, rows = frames(acts, name)
        for n, o in obj.items():
            o.animation_data_clear()
        for i, r in enumerate(rows):
            for n, m in pose(r).items():
                o = obj[n]; o.matrix_world = T(0, 0, 3) @ RB @ m @ RB.inverted(); f = 1 + i * (c["time"] if name not in STRIDE else .5) * RATE / k
                o.keyframe_insert("location", frame=f); o.keyframe_insert("rotation_quaternion", frame=f)
        for n, o in obj.items(): o.animation_data.action.name = "%s | %s" % (name, n); o.animation_data.action.use_fake_user = True
    for ch in CH: bpy.data.objects.remove(bpy.data.objects["ctl_" + ch])
    bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(path), compress=True)
if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    acts = build()
    if a[0] == "exportar": export(acts)
    elif a[0] == "foto": photo(acts, os.path.abspath(a[1]), [n for n in a[2:] if not n.isdigit()] or list(CLIPS), next((int(n) for n in a[2:] if n.isdigit()), 8))
    elif a[0] == "video": video(acts, os.path.abspath(a[1]), int(a[2]), int(a[3]))
    elif a[0] == "blend": blend(acts, a[1])
