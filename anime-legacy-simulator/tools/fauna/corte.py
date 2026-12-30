"""O corte de espada em desenho 2D: meia-lua fina de pontas vivas, com a borda de dentro rasgada e riscos de velocidade atrás, e a faixa clara (Luz)
que fica rente ao fio. Deitada, raio 1, avança para +ângulo. Branca: quem usa dá a cor. Desenho original do jogo.

Uso: python corte.py pasta_saida [foto.png]
"""
import sys
from sculpt import *

def lua(m, a0, a1, r, wide, thick, teeth=0., head=.62, n=44):
    rows = []
    for i in range(n + 1):
        u = i / n; k = (u / head if u < head else (1 - u) / (1 - head)); k = math.sin(min(1, k) * math.pi / 2) ** (1.25 if u < head else .8)
        saw = (u * 7.3) % 1; bite = 1 - teeth * saw * (1 - u) ** .5 if teeth else 1
        w = max(1e-3, wide * k); a = math.radians(a0 + (a1 - a0) * u); c = lambda q, z: V(-math.cos(a) * q, math.sin(a) * q, z)
        rows.append((c(r, 0), c(r - w * .34, w * thick), c(r - w * bite, 0), c(r - w * .34, -w * thick)))
    def quad(A, B, C, D, up):
        f = np.cross(B - A, C - A); f = f if np.linalg.norm(f) > 1e-12 else np.cross(C - A, D - A); l = np.linalg.norm(f)
        if l < 1e-12: return
        f = f / l * (1 if f[2] * up > 0 else -1); at = len(m.P); m.P += [A, B, C, D]; m.N += [f] * 4
        for t in ((0, 1, 2), (0, 2, 3)):
            g = np.cross(m.P[at + t[1]] - m.P[at], m.P[at + t[2]] - m.P[at])
            if np.linalg.norm(g) < 1e-12: continue
            m.T.append(tuple(at + j for j in (t if g @ f > 0 else (t[0], t[2], t[1])))); m.G.append("base")
    for p, q in zip(rows, rows[1:]):
        quad(p[0], q[0], q[1], p[1], 1); quad(p[1], q[1], q[2], p[2], 1); quad(p[0], q[0], q[3], p[3], -1); quad(p[3], q[3], q[2], p[2], -1)
def main():
    reset(); out = []; shots = []
    wide, luz, fino, fio = Mesh(), Mesh(), Mesh(), Mesh()
    lua(wide, -84, 80, 1, .36, .16, .34); lua(wide, -96, 30, .7, .05, .3); lua(wide, -78, 8, .59, .035, .3); lua(wide, -104, -20, .86, .04, .3)
    lua(luz, -70, 78, 1.004, .17, .36)
    lua(fino, -88, 82, 1, .15, .2); lua(fino, -100, 0, .87, .03, .3)
    lua(fio, -74, 80, 1.004, .07, .45)
    for k, (n, m) in enumerate((("Largo", wide), ("LargoLuz", luz), ("Fino", fino), ("FinoLuz", fio))):
        out.append((n, m)); shots.append((m, {"base": ((40, 110, 235), (235, 250, 255))[k % 2]}, None, np.array([[1, 0, 0, (k // 2) * 2.2 - 1.1], [0, 1, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1]])))
    export("Corte", [(n, m, {"base": (255, 255, 255)}, None, V(0, 0, 0), None) for n, m in out], sys.argv[1], "Modelo original do jogo")
    if len(sys.argv) > 2: photo(shots, sys.argv[2], (0, -3, 6), (0, 0, 0), 45, (1100, 600), glow=range(4))
if __name__ == "__main__": main()
