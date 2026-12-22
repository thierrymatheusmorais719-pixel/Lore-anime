#!/usr/bin/env python3
"""Gera modelos/<Skin>.glb (um por personagem, com a textura embutida) e renders em preview/.
Uso: python build_skins.py [--render] [--so Nome] [--rapido]     (precisa de: pip install bpy pillow)"""
import math, os, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bpy
from mathutils import Vector
import skins

OUT = os.path.join(HERE, "..", "..", "modelos")
PREV = os.path.join(HERE, "..", "..", "preview")
args = sys.argv[1:]
FAST = "--rapido" in args
only = args[args.index("--so") + 1] if "--so" in args else None
dest = args[args.index("--saida") + 1] if "--saida" in args else PREV


def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def root_box():
    """caixa 2x2x1 na origem: diz ao EnemyRig a escala, o centro e a orientação que o importador usou"""
    me = bpy.data.meshes.new("Raiz")
    v = [(x, y, z) for x in (-1, 1) for y in (-.5, .5) for z in (-1, 1)]
    me.from_pydata(v, [], [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)])
    o = bpy.data.objects.new("Raiz", me)
    o.hide_render = True
    bpy.context.scene.collection.objects.link(o)
    return o


def check(s, objs):
    """regras de que o EnemyRig depende"""
    by = {o.name: o for o in objs}
    for n in ("Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg"):
        assert n in by, (s.name, n)
    d = by["Left Arm"].location.x - by["Right Arm"].location.x
    assert abs(d - 2 * skins.ARM_X) < .09, ("distância entre os braços", d)
    tris = {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in objs}
    assert max(tris.values()) < 20000, tris  # limite por MeshPart no importador
    lo = min((o.matrix_world @ v.co).z for o in objs for v in o.data.vertices)
    print(f"{s.name}: {len(objs)} malhas, {sum(tris.values())} triângulos (maior {max(tris.values())}), braços {d:.3f}, sola {lo:.3f}")


def export(s, objs):
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, s.name + ".glb"), export_format="GLB", use_selection=True, export_yup=True, export_apply=True, export_animations=False)


def stage(ground=True):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 16 if FAST else 56
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 4
    sc.view_settings.view_transform = "Standard"
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (.17, .19, .34, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = .9

    def area(loc, e, size, col, tgt=(0, 0, .3)):
        l = bpy.data.lights.new("a", "AREA")
        l.energy, l.size, l.color = e, size, col
        o = bpy.data.objects.new("a", l)
        o.location = loc
        o.rotation_euler = (Vector(tgt) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        sc.collection.objects.link(o)
    area((-6, -11, 9), 1150, 5, (1, .94, .86))
    area((9, -8, 4), 380, 6, (.65, .75, 1))
    area((5, 9, 8), 1100, 4, (1, .7, .5))
    area((-8, 8, 6), 800, 4, (.6, .6, 1))
    if ground:
        me = bpy.data.meshes.new("g")
        me.from_pydata([(-60, -60, -3), (60, -60, -3), (60, 60, -3), (-60, 60, -3)], [], [(0, 1, 2, 3)])
        m = bpy.data.materials.new("g")
        m.use_nodes = True
        m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (.10, .10, .19, 1)
        m.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = .45
        me.materials.append(m)
        sc.collection.objects.link(bpy.data.objects.new("g", me))


def shoot(path, cam, tgt, lens, res):
    sc = bpy.context.scene
    c = bpy.data.cameras.new("c")
    c.lens = lens
    o = bpy.data.objects.new("c", c)
    o.location = cam
    o.rotation_euler = (Vector(tgt) - Vector(cam)).to_track_quat("-Z", "Y").to_euler()
    sc.collection.objects.link(o)
    sc.camera = o
    k = 50 if FAST else 100
    sc.render.resolution_x, sc.render.resolution_y, sc.render.resolution_percentage = res[0], res[1], k
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


def group():
    """foto do elenco"""
    clear()
    tmp = tempfile.mkdtemp()
    for name, x, y, k, rot in (("BossImperador", 0, 2.4, 1.5, 0), ("CapitaoEspiritual", -6.6, -.6, 1.1, 16), ("NinjaRenegado", 6.6, -.6, 1, -16), ("Bandido", 3.5, -1.8, 1, -9), ("Heroi", -3.3, -1.8, 1, 9)):
        s = [q for q in (f() for f in skins.ALL) if q.name == name][0]
        piv = bpy.data.objects.new("p_" + name, None)
        bpy.context.scene.collection.objects.link(piv)
        arms = []
        for o in s.build(tmp):
            side = -1 if o.name.startswith("Right Arm") else 1 if o.name.startswith("Left Arm") else 0
            o.parent = piv
            if side:  # braços levemente abertos, girando no ombro
                sh = Vector((side * 1.0, 0, .62))
                M = __import__("mathutils").Matrix
                r = M.Translation(sh) @ M.Rotation(math.radians(-side * 9), 4, "Y") @ M.Rotation(math.radians(8 * side), 4, "X") @ M.Translation(-sh)
                o.matrix_local = r @ M.Translation(o.location)
        piv.location, piv.scale, piv.rotation_euler.z = (x, y, 3 * k - 3), (k, k, k), math.radians(rot)
    stage()
    shoot(os.path.join(dest, "12_skins.png"), (0, -24, 2.6), (0, 0, 1.0), 43, (1600, 1000))


def main():
    if "--grupo" in args:
        return group()
    tmp = tempfile.mkdtemp()
    todo = [f for f in skins.ALL if not only or f().name == only]
    for f in todo:
        clear()
        s = f()
        objs = s.build(tmp)
        objs.append(root_box())
        bpy.context.view_layer.update()
        check(s, objs)
        if "--sem-glb" not in args:
            export(s, objs)
        if "--render" in args:
            stage()
            if "--costas" in args or FAST:  # frente e costas lado a lado
                piv = bpy.data.objects.new("p", None)
                for o in objs:
                    c = o.copy()
                    bpy.context.scene.collection.objects.link(c)
                    c.parent = piv
                    o.location.x -= 2.6
                bpy.context.scene.collection.objects.link(piv)
                piv.location.x, piv.rotation_euler.z = 2.6, math.radians(155)
                shoot(os.path.join(dest, f"skin_{s.name}.png"), (0, -15, 1.6), (0, 0, .1), 50, (1600, 1100))


if __name__ == "__main__":
    main()
