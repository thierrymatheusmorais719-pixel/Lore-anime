"""Cometa: carro conceito "Car Concept" (Eric Chadwick / DGG, CC BY 4.0), simplificado para o Roblox, sem texturas nem logotipos.

Uso: python cometa.py CarConcept.glb saida.luau [pasta das fotos]
Modelo: https://github.com/KhronosGroup/glTF-Sample-Assets/tree/main/Models/CarConcept
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Matrix, Vector
from common import *

SCALE, GROUND = 4.3, 0
DROP = ("Emblem", "Wipers", "Engine", "Pedal", "Handle0", "InteriorDoorL06", "InteriorDoorR06", "Brake", "Axles", "HoodInterior", "HoodUnder", "BodyUnderside", "InteriorCage", "InteriorFloormats", "WindowGasket")
BUDGET = {"Paint": 7500, "Trim": 2600, "Glass": 700, "Interior": 1700, "Accent": 700, "Rim": 1500, "Tire": 504, "HeadLight": 200, "TailLight": 200, "Plate": 34}

def group(o):
    m = o.data.materials[0].name
    if "License" in m: return "Plate"
    if "Paint 1" in m: return "Paint"
    if "Paint 2" in m: return "Trim"
    if m == "Glass": return "Glass"
    if m == "Headlight": return "HeadLight"
    if m in ("Brakelight", "Signallight"): return "TailLight"
    if "Interior 3" in m: return "Accent"
    if o.name.startswith("Body") and "Mirror" != m: return "Trim"
    return "Interior"

def load(path):
    reset()
    bpy.ops.import_scene.gltf(filepath=path)
    bpy.context.view_layer.update()
    # a roda traseira esquerda serve para as quatro: volta para a posição de fábrica (sem giro nem esterço)
    hub = bpy.data.objects["WheelRearL"]
    where, turn, _ = hub.matrix_world.decompose()
    back = (Matrix.Translation(where) @ turn.to_matrix().to_4x4()).inverted()
    wheels = {"Rim": [], "Tire": []}
    front = bpy.data.objects["WheelFrontL"].matrix_world.translation.copy()
    rear = hub.matrix_world.translation.copy()
    groups = {}
    for o in list(bpy.data.objects):
        if o.type != "MESH":
            continue
        up = o
        while up.parent and not up.name.startswith("Wheel"):
            up = up.parent
        if up.name.startswith("Wheel") or o.name.startswith("Wheel"):
            if hub in (o, o.parent, up) or o.name.startswith("WheelRearL"):
                if o.name.startswith("WheelRearLRim") or "Tire" in o.data.materials[0].name:
                    mw = back @ o.matrix_world
                    o.parent = None
                    o.matrix_world = mw
                    wheels["Rim" if "Rim" in o.name else "Tire"].append(o)
            continue
        if any(d in o.name for d in DROP):
            continue
        mw = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = mw
        groups.setdefault(group(o), []).append(o)
    keep = set(sum(groups.values(), []) + sum(wheels.values(), []))
    for o in list(bpy.data.objects):
        if o not in keep:
            bpy.data.objects.remove(o)
    print("eixos", front, rear)
    return groups, wheels, front, rear

def main():
    glb, out = sys.argv[1:3]
    groups, wheels, front, rear = load(glb)
    mid = (front.y + rear.y) / 2
    place = Matrix.Scale(SCALE, 4) @ Matrix.Translation((0, -mid, -GROUND))
    done = {}
    for name, objs in {**groups, **wheels}.items():
        ratio = min(1, BUDGET[name] / sum(tris(x) for x in objs))
        for o in objs:
            if o.data.users > 1:
                o.data = o.data.copy()
            o.matrix_world = (Matrix.Scale(SCALE, 4) if name in wheels else place) @ o.matrix_world
        for o in objs:
            only(o)
            bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
            if tris(o) > 60: # cada peça perde na mesma proporção
                simplify(o, max(40, int(tris(o) * ratio)))
        done[name] = join(objs, name)
    for n, o in done.items():
        c = [o.matrix_world @ v.co for v in o.data.vertices]
        print(n, tris(o), [tuple(round(f(p[i] for p in c), 2) for i in range(3)) for f in (min, max)])
    print("eixo", (rear.y - front.y) / 2 * SCALE, "bitola", front.x * SCALE, rear.x * SCALE, "altura do eixo", (front.z - GROUND) * SCALE, (rear.z - GROUND) * SCALE)
    export("Cometa", done, out, "Baseado em \"Car Concept\", de Eric Chadwick / Darmstadt Graphics Group GmbH, licença CC BY 4.0 (modificado: simplificado, sem texturas e logotipos)")
    if len(sys.argv) > 3:
        show(done, sys.argv[3], "cometa", rear.x * SCALE, (rear.y - front.y) / 2 * SCALE, (rear.z - GROUND) * SCALE)

def show(done, folder, name, track, axle, height, paint=None):
    objs = {k: [v] for k, v in done.items()}
    for k in ("Rim", "Tire"):
        base = done[k]
        for sx in (-1, 1):
            for sy in (-1, 1):
                o = base.copy()
                o.data = base.data.copy()
                bpy.context.collection.objects.link(o)
                o.matrix_world = Matrix.Translation((sx * track, sy * axle, height)) @ Matrix.Rotation(0 if sx > 0 else math.pi, 4, "Z")
                objs[k].append(o)
        base.hide_render = True
    photo(objs, os.path.join(folder, name + "_a.png"), (14, -20, 7), paint=paint)
    photo(objs, os.path.join(folder, name + "_b.png"), (-12, 17, 8), paint=paint)

if __name__ == "__main__":
    main()
