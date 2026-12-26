#!/usr/bin/env python3
"""Poses do guardião de armadura: diz onde cada mão, cotovelo e arma deve estar e calcula os giros das juntas. Uso: python poses_armadura.py
Medidas do modelo no sistema do Roblox (X direita, Y cima, -Z frente). O que sai no terminal é colado em GuardiaoAnima.luau (tabela AIM)."""
import numpy as np
from scipy.optimize import least_squares
from scipy.spatial.transform import Rotation
rad = np.radians
def R(p, y, r):
    (a, b, c), (d, e, f) = np.cos(rad((p, y, r))), np.sin(rad((p, y, r)))
    return np.array([[1, 0, 0], [0, a, -d], [0, d, a]]) @ np.array([[b, 0, e], [0, 1, 0], [-e, 0, b]]) @ np.array([[c, -f, 0], [f, c, 0], [0, 0, 1]])
J = {"Tronco": (0, .4, .2), "BracoD": (2.4, 4.6, 0), "AnteD": (3.2, 3.5, -1.3), "GarraD": (4.35, 1.7, -3.15), "BracoE": (-2.4, 4.6, 0), "AnteE": (-3.2, 3.5, -1.3), "GarraE": (-4.35, 1.7, -3.15)}
J = {k: np.array(v, float) for k, v in J.items()}
def euler(M, near=(0, 0, 0)):
    y = np.arcsin(np.clip(M[0, 2], -1, 1)); p, r = np.arctan2(-M[1, 2], M[2, 2]), np.arctan2(-M[0, 1], M[0, 0]); best = None
    for c in ((p, y, r), (p + np.pi, np.pi - y, r + np.pi)):
        c = np.degrees(c); c = c - 360 * np.round((c - near) / 360); d = np.abs(c - near).sum()
        if best is None or d < best[0]: best = (d, c)
    return best[1]
def turned(p, y, r_): return Rotation.from_matrix(R(p, y, r_)).as_rotvec() # o quanto a junta gira de verdade
last = {}
SPREAD = np.random.default_rng(4).normal(0, 50, (12, 6)) # vários começos, para não cair num braço torcido
def solve(name, corpo, tronco, right=None, left=None, blade=None, shield=None, solto=False):
    """right/left = (mão, cotovelo); blade = (para onde a lâmina aponta, lado do fio); shield = (cotovelo, giro do escudo no mundo); solto = medidas a partir do tronco, sem contar a inclinação dele"""
    c = list(corpo) + [0] * (5 - len(corpo)); C = np.eye(3) if solto else R(*c[:3]); T = C if solto else C @ R(*tronco); move = np.array([0, 0, 0]) if solto else np.array([0, c[4], c[3]]); base = move + C @ J["Tronco"]; out = {"Corpo": c, "Tronco": list(tronco)}
    def limb(s, hand, elbow):
        up, low = "Braco" + s, "Ante" + s; root = base + T @ (J[up] - J["Tronco"])
        def place(x): A = T @ R(*x[:3]); e = root + A @ (J[low] - J[up]); B = A @ R(*x[3:]); return e, e + B @ (J["Garra" + s] - J[low]), B
        def cost(x): e, h, _ = place(x); return np.concatenate([(h - hand) * 3, (e - elbow) * .45, turned(*x[:3]) * .5, turned(*x[3:]) * .7, (x - seed) * .001])
        seed = np.concatenate([last.get(up, [0] * 3), last.get(low, [0] * 3)]).astype(float); got = min((least_squares(cost, seed + d) for d in np.vstack([np.zeros(6), SPREAD])), key=lambda g: g.cost); x = got.x
        near = euler(R(*x[:3]), last.get(up, [0] * 3)), euler(R(*x[3:]), last.get(low, [0] * 3)); x = np.concatenate(near); e, h, B = place(x); print("--   %s %s: mão %s pedida %s, cotovelo %s" % (name, s, h.round(1), hand, e.round(1))); last[up], last[low] = x[:3], x[3:]; out[up], out[low] = x[:3], x[3:]; return B
    if right:
        B = limb("D", *right)
        if blade:
            z = -np.array(blade[0], float); z /= np.linalg.norm(z); y = np.array(blade[1], float); y -= z * (z @ y); y /= np.linalg.norm(y); W = np.stack([np.cross(y, z), y, z], 1)
            out["Espada"] = last["Espada"] = euler(B.T @ W, last.get("Espada", (0, 0, 0)))
    if left: limb("E", *left)
    if shield:
        elbow, turn = shield; root = base + T @ (J["BracoE"] - J["Tronco"])
        cost = lambda x: np.concatenate([(root + T @ R(*x) @ (J["AnteE"] - J["BracoE"]) - elbow) * 3, turned(*x) * .3]); x = min((least_squares(cost, q) for q in ([0, 0, 0], [40, 0, 0], [0, 40, 0], [30, 0, -30])), key=lambda g: g.cost).x; x = euler(R(*x)); A = T @ R(*x); out["BracoE"] = x; out["Escudo"] = euler(A.T @ R(*turn))
    print("	%s = { %s }," % (name, ", ".join("%s = { %s }" % (k, ", ".join("%g" % round(float(q), 2 if i > 2 else 0) for i, q in enumerate(v))) for k, v in out.items() if np.any(np.abs(v) > .4))))
if __name__ == "__main__":
    guard = ((-4.6, 5.2, -.6), (4, 14, -8))
    solve("guarda", (0, -10, 0), (3, -16, 3), ((5.7, 1.5, 1.0), (4.6, 3.3, 1.1)), shield=guard)
    # ARCO: de lado, ombro esquerdo na frente. A mão direita sai do arco, vem até o rosto e solta para trás
    solve("arma", (-3, -14, 0, 0, 0), (-2, -26, 0), ((.7, 4.4, -4.4), (3.2, 4.4, -1.8)), ((-.2, 4.6, -6.3), (-1.8, 4.6, -3.4)))
    solve("puxa", (2, -22, 0, .4, 0), (2, -40, -3), ((1.9, 4.9, -1.0), (4.0, 5.6, 1.6)), ((-.1, 4.9, -6.4), (-1.4, 4.8, -3.8)))
    solve("solta", (3, -26, 0, .6, 0), (5, -46, -4), ((5.2, 5.4, 4.4), (3.7, 5.4, 2.8)), ((-.1, 5.1, -6.2), (-1.3, 4.9, -3.8)))
    solve("puxa3", (4, -26, 0, .7, -.2), (4, -44, -6), ((2.2, 4.4, -.6), (4.2, 5.0, 2.0)), ((-.2, 4.7, -6.0), (-1.4, 4.6, -3.6)))
    solve("solta3", (5, -30, 0, .9, -.2), (7, -52, -6), ((4.6, 6.2, 4.6), (3.4, 5.6, 3.0)), ((-.2, 5.1, -5.8), (-1.3, 4.8, -3.6)))
    # ESPADA: o giro, com a lâmina esticada para fora, e o corte que vem de trás da cabeça até o chão. O escudo fica na guarda
    last["BracoD"], last["AnteD"], last["Espada"] = [0] * 3, [0] * 3, (0, 0, 0)
    solve("arma_giro", (-4, -30, 2, .3, -.3), (-8, -26, 4), ((5.4, 2.4, 1.6), (4.2, 3.6, .9)), blade=((.8, -.1, .8), (0, 1, 0)), solto=True)
    solve("giro", (-9, 6, -4, -1.2, -.3), (-10, 14, -5), ((6.5, 3.9, -1.2), (4.3, 4.2, -.6)), blade=((1, .05, -.35), (0, 1, 0)), solto=True)
    solve("passa", (-8, 22, -6, -1.3, -.3), (-9, 30, -7), ((3.2, 3.7, -4.4), (3.6, 4.2, -1.9)), blade=((-.55, .1, -1), (0, 1, 0)), solto=True)
    last["BracoD"], last["AnteD"], last["Espada"] = [60, 0, 10], [30, 0, 0], (0, 0, 0)
    solve("ergue", (8, -8, 0, .6, 0), (12, -10, 0), ((3.2, 9.0, -.6), (3.8, 6.4, -.8)), blade=((-.15, .75, .75), (0, -.7, .7)), solto=True)
    solve("corta", (-14, 6, 0, -1.8, -.35), (-20, 10, 0), ((1.7, 4.3, -4.7), (3.0, 4.6, -2.0)), blade=((-.05, .52, -1), (0, 1, 0)), solto=True)
