"""Peças dos golpes da forma de QUATRO CAUDAS: a mão de chakra aberta, o punho, o bloco de concreto já dividido nos cacos em que ele se quebra e o rasgo de quatro garras.
Desenhos originais do jogo. Frente = -Y, cima = +Z aqui; no Roblox a frente vira -Z.
Uso: python tools/fauna/quatro_golpes.py src/ReplicatedStorage/Modules/SeaMeshes [foto.png]"""
import sys
from sculpt import *

def arrays(m): return np.array(m.P, float), np.array(m.N, float), np.array(m.T, int)
def coat(P, N, T, color, fat, edge): # a casca virada do avesso: só aparece em volta da silhueta e acende a beirada
    return np.vstack([P, P + N * fat]), np.vstack([N, -N]), np.vstack([color, np.tile(edge, (len(P), 1))]), np.vstack([T, T[:, ::-1] + len(P)])
def limb(p, pts, rr, k=.06):
    d = np.full(len(p), 9.)
    for i in range(len(pts) - 1): d = smin(d, cone(p, pts[i], pts[i + 1], rr[i], rr[i + 1]), k)
    return d
SKIN, CLAW = V(104, 4, 12), V(255, 118, 62)
def hand(open_):
    # dedos: (base, dobras...) e a garra em gancho na ponta
    F = []
    for x, s, z in ((-.42, -.34, .04), (-.14, -.12, .1), (.14, .12, .1), (.42, .34, .04)):
        if open_: F.append(([(x, -.42, z), (x + s * .55, -.9, z + .16), (x + s * .9, -1.26, z - .06)], [(x + s * .9, -1.26, z - .06), (x + s * 1.05, -1.58, z - .28), (x + s * .98, -1.74, z - .66)]))
        else: F.append(([(x, -.4, .18), (x, -.8, .24), (x, -.94, -.12), (x, -.6, -.3)], [(x, -.62, -.32), (x, -.42, -.42), (x, -.2, -.4)]))
    F.append(([(.5, -.02, -.06), (.92, -.36, -.18), (.96, -.72, -.34)], [(.96, -.72, -.34), (.88, -.98, -.52), (.74, -1.08, -.78)]) if open_ else ([(.5, 0, -.1), (.74, -.42, -.3), (.36, -.78, -.42)], [(.36, -.78, -.42), (.12, -.84, -.46), (-.06, -.8, -.44)]))
    fingers = lambda p: np.min([limb(p, b, (.2, .19, .16) if open_ else (.21, .22, .2, .16)) for b, _ in F], 0)
    claws = lambda p: np.min([limb(p, c, (.13, .085, .008), .03) for _, c in F], 0)
    def f(p):
        d = ellipsoid(p, (0, -.1, .02), (.62, .56, .3)); d = smin(d, cone(p, (0, .3, 0), (0, 1, 0), .36, .44), .2)
        d = smin(d, fingers(p), .09); d = d + .014 * np.sin(p[:, 1] * 9 + 3 * np.sin(p[:, 0] * 4)) * np.sin(p[:, 0] * 8 + p[:, 2] * 5)
        return smin(d, claws(p), .025)
    m = sculpt(f, (-1.2, -1.95, -.95), (1.2, 1.55, .7), .034, 3000); P, N, T = arrays(m)
    claw = np.clip((fingers(P) - claws(P)) / .05, 0, 1)[:, None]; tip = np.clip(-P[:, 1:2] / 1.7, 0, 1) if open_ else .5
    vein = np.array([.5 + .5 * math.sin(p[1] * 7 + 2.4 * math.sin(p[0] * 5) + p[2] * 4) for p in P])[:, None] ** 3
    skin = (SKIN * (.62 + .3 * vein) + V(60, 0, 2) * vein) * (.72 + .28 * np.clip(N[:, 2:3], 0, 1))
    return coat(P, N, T, skin * (1 - claw) + (CLAW * (.55 + .45 * tip)) * claw, .035, (255, 34, 26))

# o bloco: 2,2 x 2,2 x 1,1, com ferros dentro. As sementes dividem o bloco; cada caco é a parte do bloco mais perto da semente dele, então juntos eles fecham o bloco inteiro
SEEDS = np.array([(-.62, -.6, .1), (.5, -.72, -.08), (.02, .05, .06), (-.74, .52, -.1), (.72, .32, .12), (.1, .84, -.05)]) * (1, 1, .9)
rng = np.random.default_rng(11); CUT = rng.normal(size=(18, 3)) * (1, 1, .35); CUT /= np.linalg.norm(CUT, axis=1)[:, None]; FAR = np.abs(CUT) @ V(1.1, 1.1, .5) - rng.uniform(.18, .4, 18)
BARS = [((x, -1.5, z), (x * 1.05 + .06, 1.42, z + .05)) for x, z in ((-.7, -.16), (-.05, -.12), (.62, -.18))] + [((-1.46, y, .1), (1.5, y + .08, .06)) for y in (-.5, .45)]
grit = lambda p: .022 * np.sin(p[:, 0] * 11 + 2 * np.sin(p[:, 1] * 7)) * np.sin(p[:, 1] * 13 + p[:, 2] * 9) + .012 * np.sin(p[:, 0] * 29) * np.sin(p[:, 1] * 31 + p[:, 2] * 23)
def block(p): return np.maximum(np.max(np.abs(p) - V(1.1, 1.1, .5), axis=1), np.max(p @ CUT.T - FAR, axis=1)) + grit(p)
def bars(p): return np.min([cone(p, a, b, .042, .042) for a, b in BARS], 0) + .006 * np.sin((p[:, 0] + p[:, 1]) * 60)
def caco(i):
    def cell(p): # distância até a divisa com o vizinho mais perto, com a quebra irregular
        q = p + .07 * np.column_stack([np.sin(p[:, 1] * 6 + p[:, 2] * 5), np.sin(p[:, 0] * 7 + 1), np.sin(p[:, 0] * 5 + p[:, 1] * 6)]); d = np.full(len(p), -9.)
        for j, s in enumerate(SEEDS):
            if j != i: w = s - SEEDS[i]; d = np.maximum(d, (q - (s + SEEDS[i]) / 2) @ w / np.linalg.norm(w))
        return d
    def f(p): return np.minimum(np.maximum(block(p), cell(p)), np.maximum(bars(p), cell(p) - .1))
    m = sculpt(f, (-1.6, -1.6, -.7), (1.6, 1.6, .7), .034, 1500); P, N, T = arrays(m)
    iron, inside = (bars(P) < np.maximum(block(P), cell(P)) - .004)[:, None], np.clip(1 - np.abs(cell(P)) / .05, 0, 1)[:, None]
    n = np.array([noise(p, 9) for p in P])[:, None]; stone = np.array([noise(p + 3, 21) for p in P])[:, None] > .42
    face = V(192, 188, 179) * (.86 + .16 * n) * (.86 + .14 * np.clip(N[:, 2:3], 0, 1)); raw_ = np.where(stone, V(140, 126, 110), V(214, 208, 194)) * (.84 + .2 * n)
    return P, N, np.where(iron, V(104, 58, 36) * (.8 + .3 * n), face * (1 - inside) + raw_ * inside), T

def rasgo(): # quatro garras no ar: meias-luas que afinam nas pontas, amarelas por dentro, vermelhas por fora e com contorno preto
    Ps, Ns, Cs, Ts, at = [], [], [], [], 0
    for g in range(4):
        rad_, wide, a0, a1, lift = 1 - g * .17, .05 - g * .005, -1.32 + g * .13, 1.22 - g * .1, (g - 1.5) * .11
        for shell in (0, 1):
            n, k = 26, 6; P, N, C = [], [], []
            for i in range(n + 1):
                t = i / n; a = a0 + (a1 - a0) * t; w = wide * math.sin(math.pi * t ** .72) ** .8 + 1e-4; o = V(math.sin(a), -math.cos(a), 0); r = rad_ - .05 * math.sin(a * 2 + g)
                for j in range(k):
                    q = 2 * math.pi * j / k; e = o * math.cos(q) + V(0, 0, 1) * math.sin(q); s = (1 + .16 * shell * (w > .01)) + 0; ww = (w * 1.5 + .012 * shell, w * .55 + .012 * shell)
                    P.append(o * r + o * math.cos(q) * ww[0] + V(0, 0, lift + math.sin(q) * ww[1])); N.append(e * (-1 if shell else 1))
                    hot = np.clip(.5 - .75 * math.cos(q) + .3 * t, 0, 1); C.append(V(14, 0, 3) if shell else V(214, 14, 10) * (1 - hot) + V(255, 176, 66) * hot)
            T = [t for i in range(n) for j in range(k) for t in ((i * k + j, i * k + (j + 1) % k, (i + 1) * k + j), (i * k + (j + 1) % k, (i + 1) * k + (j + 1) % k, (i + 1) * k + j))]
            P, N, T = np.array(P), np.array(N), np.array(T)
            if ((np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]) * N[T].mean(1)).sum() < 0): T = T[:, ::-1]
            Ps.append(P); Ns.append(N); Cs.append(np.array(C)); Ts.append(T + at); at += len(P)
    return np.vstack(Ps), np.vstack(Ns), np.vstack(Cs), np.vstack(Ts)

def main():
    reset(); pieces = {"Mao": hand(True), "Punho": hand(False), "Rasgo": rasgo()}
    for i in range(len(SEEDS)): pieces["Caco%d" % (i + 1)] = caco(i)
    vec, lines = lambda v: "Vector3.new(%.4f, %.4f, %.4f)" % tuple(v), []
    for name, (P, N, K, T) in pieces.items():
        P, N = (np.column_stack([-q[:, 0], q[:, 2], q[:, 1]]) for q in (P, N)); lo, hi = P.min(0), P.max(0)
        buf = np.zeros(len(P), dtype=[("p", "<u2", 3), ("n", "i1", 3), ("c", "u1", 3)]); buf["p"] = np.round((P - lo) / (hi - lo) * 65535); buf["n"] = np.round(np.clip(N, -1, 1) * 127); buf["c"] = np.clip(np.round(K), 0, 255)
        lines.append('\t{ Name = "%s", Min = %s, Max = %s, Color = Color3.fromRGB(%d, %d, %d), Data = "%s" },' % (name, vec(lo), vec(hi), *np.clip(K.mean(0), 0, 255), base64.b64encode(struct.pack("<HH", len(P), len(T)) + buf.tobytes() + T.astype("<u2").tobytes()).decode()))
        print("%-7s %5d pontos %5d triângulos %s" % (name, len(P), len(T), (hi - lo).round(2)), len(lines[-1]))
    pages = [[]]
    for line in lines: # um módulo do Roblox guarda até 200 mil letras
        if sum(map(len, pages[-1])) + len(line) > 190000 and pages[-1]: pages.append([])
        pages[-1].append(line)
    for i, page in enumerate(pages, 1):
        open(os.path.join(sys.argv[1], "FeraGolpes%d.luau" % i), "w", encoding="utf-8").write("--!strict\n-- FeraGolpes%d (ModuleScript) — ReplicatedStorage > Modules > SeaMeshes\n-- Malha 3D pintada, feita por tools/fauna/quatro_golpes.py. Modelo original do jogo\nreturn {\n%s\n}\n" % (i, "\n".join(page)))
    print(len(pages), "módulos")
if __name__ == "__main__": main()
