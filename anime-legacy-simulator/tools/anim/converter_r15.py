"""Passa animações R15 dos arquivos do dono do jogo para o corpo R6 (o jogador é sempre R6), no formato dos outros pacotes do AnimationSystem.
Uso (Python com numpy): python converter_r15.py <NomePack> <saida.luau> <Clipe>=<arquivo>:<sequência>[:t0,q0/t1,q1/...] ...
O tronco segue o quadril e o peito, cada braço aponta do ombro para a mão e cada perna do quadril para o pé, com a ponta no lugar exato; o cotovelo e o joelho, que o
R6 não tem, somem. `Hand` e `Left` guardam o giro de cada mão, para a arma apontar como no arquivo. Os pares t,q acertam o tempo do jogo com o do arquivo."""
import math, os, sys
import numpy as np
AQUI = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(AQUI, "..", "modelos"))
from ler_rbx import giro, ler
def M(cf): m = np.eye(4); m[:3, :3] = np.array(giro(cf[1])).reshape(3, 3); m[:3, 3] = cf[0]; return m
def T(x, y, z): m = np.eye(4); m[:3, 3] = (x, y, z); return m
# as juntas do corpo R15 do arquivo (todas sem giro): peça -> (pai, C0, C1)
J = {"LowerTorso": ("HumanoidRootPart", (0, -.9, 0), (0, -.18, 0)), "UpperTorso": ("LowerTorso", (0, .18, 0), (0, -.72, 0)), "Head": ("UpperTorso", (0, .72, 0), (0, -.5, 0))}
for lado, s in (("Right", 1), ("Left", -1)):
    J.update({lado + "UpperArm": ("UpperTorso", (.7 * s, .5067, 0), (-.35 * s, .3549, 0)), lado + "LowerArm": (lado + "UpperArm", (0, -.3007, 0), (0, .2328, 0)), lado + "Hand": (lado + "LowerArm", (0, -.4508, 0), (0, .1125, 0)),
              lado + "UpperLeg": ("LowerTorso", (.35 * s, -.18, 0), (0, .3787, 0)), lado + "LowerLeg": (lado + "UpperLeg", (0, -.361, 0), (0, .3411, 0)), lado + "Foot": (lado + "LowerLeg", (0, -.4924, 0), (0, .0917, 0))})
CHAO = -2.7 # sola do R15 em pé, medida do meio do corpo
K = 1.11 # perna do R6 / perna do R15
def orth(R): u, _, v = np.linalg.svd(R); return u @ v
def gira(eixo, a):
    x, y, z = eixo; k = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]]); return np.eye(3) + math.sin(a) * k + (1 - math.cos(a)) * k @ k
def entre(A, B, k): # giro pelo caminho curto
    R = A.T @ B; c = max(-1, min(1, (np.trace(R) - 1) / 2)); th = math.acos(c)
    if th < 1e-4: return A
    if th > 3.12: return orth(A * (1 - k) + B * k) if k != .5 else A
    return A @ gira(np.array([R[2, 1] - R[1, 2], R[0, 2] - R[2, 0], R[1, 0] - R[0, 1]]) / (2 * math.sin(th)), th * k)
def em(Ks, t):
    if not Ks: return np.eye(4)
    if t <= Ks[0][0]: return Ks[0][1]
    for (a, A, e), (b, B, _) in zip(Ks, Ks[1:]):
        if t < b:
            k = (t - a) / (b - a); k = 0 if e == 1 else k * k * (3 - 2 * k) if e in (3, 5) else k
            m = np.eye(4); m[:3, :3] = entre(A[:3, :3], B[:3, :3], k); m[:3, 3] = A[:3, 3] * (1 - k) + B[:3, 3] * k; return m
    return Ks[-1][1]
def sequencia(path, nome):
    O, _ = ler(path); nm = lambda r: O[r]["p"].get("Name"); tr = {}
    alvo = next(r for r, o in O.items() if o["c"] == "KeyframeSequence" and nm(r) == nome)
    for k in O[alvo]["k"]:
        if O[k]["c"] != "Keyframe": continue
        st = list(O[k]["k"])
        while st:
            q = st.pop(); st += O[q]["k"]; p = O[q]["p"]
            if O[q]["c"] == "Pose" and p.get("Weight", 1) > 0: tr.setdefault(nm(q), []).append((O[k]["p"]["Time"], M(p["CFrame"]), p.get("EasingStyle", 0)))
    for v in tr.values(): v.sort(key=lambda x: x[0])
    return tr, max(v[-1][0] for v in tr.values())
def fk(tr, t):
    P = {"HumanoidRootPart": np.eye(4)}
    for n, (pai, a, b) in J.items(): P[n] = P[pai] @ T(*a) @ em(tr.get(n), t) @ np.linalg.inv(T(*b))
    return P
def aponta(R, d): # o giro mais parecido com R em que o "para baixo" vai para d
    b, g = -R[:, 1], d / np.linalg.norm(d); e = np.cross(b, g); s = np.linalg.norm(e)
    return R if s < 1e-5 else gira(e / s, math.atan2(s, float(b @ g))) @ R
def r6(P, parado):
    ponto = lambda n, x, y, z: (P[n] @ np.array([x, y, z, 1]))[:3]
    muda = lambda p: np.array([p[0] * K, (p[1] - CHAO) * K - 3, p[2] * K])
    quadril = muda((ponto("RightUpperLeg", 0, .3787, 0) + ponto("LeftUpperLeg", 0, .3787, 0)) / 2)
    R = entre(P["UpperTorso"][:3, :3], P["LowerTorso"][:3, :3], .3)
    if not parado: quadril = quadril * [0, 1, 0] # quem anda com o personagem é o jogo
    O_ = {}; m = np.eye(4); m[:3, :3] = R; m[:3, 3] = quadril + R @ [0, 1, 0]; O_["Torso"] = m; base = quadril - muda((ponto("RightUpperLeg", 0, .3787, 0) + ponto("LeftUpperLeg", 0, .3787, 0)) / 2)
    m = np.eye(4); m[:3, :3] = P["Head"][:3, :3]; m[:3, 3] = (O_["Torso"] @ [0, 1, 0, 1])[:3] + m[:3, :3] @ [0, .5, 0]; O_["Head"] = m
    for lado, s in (("Right", 1), ("Left", -1)):
        omb = ponto(lado + "UpperArm", 0, .3549, 0); mao = ponto(lado + "Hand", 0, -.1, 0); d = (mao - omb) * 1.28 # braço do R6 mais comprido
        R_ = aponta(entre(P[lado + "UpperArm"][:3, :3], P[lado + "LowerArm"][:3, :3], .6), d); L = np.linalg.norm(d)
        topo = (O_["Torso"] @ [1.5 * s, .5, 0, 1])[:3]; m = np.eye(4); m[:3, :3] = R_; m[:3, 3] = topo - R_[:, 1] * (.5 - min(.45, max(0, 1.5 - L))) ; O_[lado + " Arm"] = m
        O_["mao" + lado] = R_.T @ P[lado + "Hand"][:3, :3]
        sola = muda(ponto(lado + "Foot", 0, -.135, 0)) + base; topo = (O_["Torso"] @ [.5 * s, -1, 0, 1])[:3]; d = sola - topo; L = np.linalg.norm(d)
        R_ = aponta(P[lado + "UpperLeg"][:3, :3] if L < .4 else entre(P[lado + "UpperLeg"][:3, :3], P[lado + "LowerLeg"][:3, :3], .5), d); m = np.eye(4); m[:3, :3] = R_; m[:3, 3] = topo - R_[:, 1] * (1 - min(1, max(-.12, 2 - L))); O_[lado + " Leg"] = m
    return O_
def quat(R):
    t = np.array([R[0, 0] - R[1, 1] - R[2, 2], R[1, 1] - R[0, 0] - R[2, 2], R[2, 2] - R[0, 0] - R[1, 1], np.trace(R)]); k = int(np.argmax(t)); a = math.sqrt(1 + t[k]) / 2; b = .25 / a
    s = lambda i, j: (R[i, j] + R[j, i]) * b; d = [(R[2, 1] - R[1, 2]) * b, (R[0, 2] - R[2, 0]) * b, (R[1, 0] - R[0, 1]) * b]
    return np.array([[a, s(0, 1), s(0, 2), d[0]], [s(0, 1), a, s(1, 2), d[1]], [s(0, 2), s(1, 2), a, d[2]], [d[0], d[1], d[2], a]][k])
c, s_ = math.cos(math.radians(-55)), math.sin(math.radians(-55)); ESP = np.array([[1, 0, 0], [0, c, -s_], [0, s_, c]]) # Espada.Grip
def main(nome, saida, pedidos):
    o = ["--!strict", "-- %s (ModuleScript) — ReplicatedStorage > Modules > AnimationSystem > %s" % (nome, nome),
         "-- GERADO por tools/anim/converter_r15.py a partir das animações R15 enviadas pelo dono do jogo, passadas para o corpo R6. Não editar à mão.",
         "-- Mesmo formato do MovimentoPack (42 números por quadro, em milésimos). Hand = giro da arma na mão direita; Left = na esquerda.", "",
         "export type Clip = { Time: number, Loop: boolean, Count: number, Stride: number?, Wide: boolean?, Hand: { number }?, Left: { number }?, Grip: { number }?, Data: { number } }", "local Clips: { [string]: Clip } = {}"]
    for pedido in pedidos:
        clipe, resto = pedido.split("=", 1); resto = resto.split(":"); tr, fim = sequencia(resto[0], resto[1])
        ritmo = [tuple(map(float, x.split(","))) for x in resto[2].split("/")] if len(resto) > 2 else [(0, 0), (fim, fim)]
        dura = ritmo[-1][0]; n = max(8, round(dura * 60)); D, H, L = [], [], []; prev = {}
        def junta(lista, k, R):
            q = quat(R); q = -q if k in prev and prev[k] @ q < 0 else q; prev[k] = q; lista += [round(x * 1000) for x in q]
        baixo = 9
        for i in range(n + 1):
            P = r6(fk(tr, float(np.interp(dura * i / n, *zip(*ritmo)))), False); inv = np.linalg.inv(P["Torso"])
            baixo = min(baixo, min((P[x] @ [0, -1, 0, 1])[1] for x in ("Right Leg", "Left Leg")))
            for x in ("Torso", "Head", "Right Arm", "Left Arm", "Right Leg", "Left Leg"):
                m = inv @ P[x] if x in ("Head", "Right Arm", "Left Arm") else P[x]; D += [round(v * 1000) for v in m[:3, 3]]; junta(D, x, m[:3, :3])
            junta(H, "d", P["maoRight"] @ ESP.T); junta(L, "e", P["maoLeft"] @ ESP.T)
        print("%-18s %-22s %.2f s, %d quadros, sola mais baixa %.2f (chão -3)" % (clipe, resto[1], dura, n, baixo)); f = lambda v: ", ".join(map(str, v))
        o.append("Clips.%s = { Time = %g, Loop = false, Count = %d, Wide = true, Hand = { %s }, Left = { %s }, Data = { %s } } -- %s" % (clipe, round(dura, 4), n, f(H), f(L), f(D), resto[1]))
    open(saida, "w", encoding="utf-8").write("\n".join(o + ["", "return Clips", ""]))
if __name__ == "__main__": main(sys.argv[1], sys.argv[2], sys.argv[3:])
