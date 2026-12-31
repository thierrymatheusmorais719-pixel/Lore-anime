"""Lê uma animação de corpo R6 feita no Blender (boneco "__Rig" do plugin de animação) e gera um pacote igual aos do converter_movimento.py.
Uso (Python com bpy e numpy): python converter_blend.py arquivo.blend saida.luau NomeDoPacote NomeDoClipe "descrição" [último quadro]
Os scripts do .blend ficam desligados. Cada peça é lida no lugar final dela (com as restrições do boneco resolvidas), quadro a quadro, no tempo do arquivo."""
import math, os, sys
import bpy, numpy as np
src, out, pack, clip, note = sys.argv[1:6]
bpy.ops.wm.open_mainfile(filepath=src, use_scripts=False, load_ui=False)
scene = bpy.context.scene
last = int(sys.argv[6]) if len(sys.argv) > 6 else scene.frame_end
fps = scene.render.fps / scene.render.fps_base
ORDER = ["Torso", "Head", "Right Arm", "Left Arm", "Right Leg", "Left Leg"]
REST = {"Torso": (0, 3, 0), "Head": (0, 4.5, 0), "Right Arm": (1.5, 3, 0), "Left Arm": (-1.5, 3, 0), "Right Leg": (.5, 1, 0), "Left Leg": (-.5, 1, 0)}
B = np.array([[1, 0, 0, 0], [0, 0, 1, 0], [0, -1, 0, 0], [0, 0, 0, 1.0]])  # Blender (Z para cima) -> Roblox (Y para cima, frente em -Z)
def quat(R):
    t = np.array([R[0,0]-R[1,1]-R[2,2], R[1,1]-R[0,0]-R[2,2], R[2,2]-R[0,0]-R[1,1], np.trace(R)]); k = int(np.argmax(t)); a = math.sqrt(1 + t[k]) / 2; b = .25 / a
    s = lambda i, j: (R[i,j] + R[j,i]) * b; d = [(R[2,1]-R[1,2])*b, (R[0,2]-R[2,0])*b, (R[1,0]-R[0,1])*b]
    return np.array([[a, s(0,1), s(0,2), d[0]], [s(0,1), a, s(1,2), d[1]], [s(0,2), s(1,2), a, d[2]], [d[0], d[1], d[2], a]][k])
def unquat(q):
    x, y, z, w = q / np.linalg.norm(q)
    return np.array([[1-2*(y*y+z*z), 2*(x*y-z*w), 2*(x*z+y*w)], [2*(x*y+z*w), 1-2*(x*x+z*z), 2*(y*z-x*w)], [2*(x*z-y*w), 2*(y*z+x*w), 1-2*(x*x+y*y)]])
rows, prev, err = [], {}, 0
for f in range(last + 1):
    scene.frame_set(f); P = {}
    for n in ORDER:
        m = B @ np.array(bpy.data.objects[n].matrix_world); c = np.eye(4); c[:3, 3] = REST[n]; m = m @ c; m[1, 3] -= 3
        u, _, v = np.linalg.svd(m[:3, :3]); m[:3, :3] = u @ v; P[n] = m
    low = min((P[n] @ np.array([x, -1, z, 1]))[1] for n in ("Right Leg", "Left Leg") for x in (-.5, .5) for z in (-.5, .5))
    for n in ORDER: P[n][1, 3] -= min(0, low + 3.05)  # o pé nunca entra no chão
    inv = np.linalg.inv(P["Torso"]); r = []; T = None
    for n in ORDER:
        m = inv @ P[n] if n in ("Head", "Right Arm", "Left Arm") else P[n]; q = quat(m[:3, :3])
        if n in prev and np.dot(prev[n], q) < 0: q = -q
        prev[n] = q; seven = [round(x * 1000) for x in list(m[:3, 3]) + list(q)]; r += seven
        g = np.eye(4); g[:3, 3] = np.array(seven[:3]) / 1000; g[:3, :3] = unquat(np.array(seven[3:]) / 1000); T = g if n == "Torso" else T
        g = T @ g if n in ("Head", "Right Arm", "Left Arm") else g
        err = max(err, max(np.linalg.norm((P[n] - g) @ np.array([x, y, .5, 1])) for x in (-.5, .5) for y in (-1, 1)))
    rows.append(r)
head = f"""--!strict
-- {pack} (ModuleScript) — ReplicatedStorage > Modules > AnimationSystem > {pack}
-- GERADO por tools/anim/converter_blend.py a partir de "{os.path.basename(src).split('-', 1)[-1]}", enviado pelo dono do jogo. Não editar à mão.
-- Cada quadro tem 42 números, em milésimos: para tronco, cabeça, braço direito, braço esquerdo, perna direita e perna esquerda, a posição
-- (x, y, z) e o giro (quatérnio). Tronco e pernas em volta do personagem; cabeça e braços em volta do tronco.

export type Clip = {{ Time: number, Loop: boolean, Count: number, Stride: number?, Wide: boolean?, Hand: {{ number }}?, Grip: {{ number }}?, Data: {{ number }} }}
local Clips: {{ [string]: Clip }} = {{}}
"""
open(out, "w", encoding="utf-8").write(head + "Clips.%s = { Time = %g, Loop = false, Count = %d, Wide = true, Data = { %s } } -- %s\n\nreturn Clips\n" % (clip, round(last / fps, 4), last, ", ".join(str(x) for r in rows for x in r), note))
print("quadros", last, "tempo", last / fps, "erro (studs)", round(err, 4))
