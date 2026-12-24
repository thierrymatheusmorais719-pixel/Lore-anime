"""Arte original da tela inicial: logo, botão JOGAR em forma de onda e ícones. Letras, onda e sinais são desenhados aqui, traço a traço.

Uso: python desenhar.py [pasta_das_fotos]
"""
import base64, math, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.cluster.vq import kmeans2
from scipy.spatial import cKDTree

OUT = Path(__file__).resolve().parents[2] / "src/ReplicatedStorage/Modules/LobbyArt"; K = 3
blur = lambda a, k: np.asarray(Image.fromarray((a * 255).clip(0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(k * K)), float) / 255
grow = lambda a, k: blur((blur(a, k) > .06) * 1., .5) if k else a

class Tela:
    """Camada de desenho em pixels finais, com K vezes mais resolução por dentro."""
    def __init__(s, w, h): s.w, s.h = w, h; s.px = np.zeros((h * K, w * K, 4))
    def mask(s, polys):
        im = Image.new("L", (s.w * K, s.h * K)); d = ImageDraw.Draw(im)
        for p in polys: d.polygon([(x * K, y * K) for x, y in p], fill=255)
        return np.asarray(im, float) / 255
    def lay(s, m, rgb):
        a = m[..., None]; c = np.broadcast_to(np.array(rgb, float), s.px.shape[:2] + (3,)); under = s.px[..., 3:] ; total = a + under * (1 - a)
        s.px[..., :3] = (c * a + s.px[..., :3] * under * (1 - a)) / np.maximum(total, 1e-6); s.px[..., 3:] = total
    def small(s):
        p = s.px.copy(); p[..., :3] *= p[..., 3:]; q = p.reshape(s.h, K, s.w, K, 4).mean((1, 3)); q[..., :3] /= np.maximum(q[..., 3:], 1e-6); q[..., 3] *= 255
        q = q.clip(0, 255); q[q[..., 3] < 5] = 0; return q
def ramp(y, stops):
    c = np.array([x for _, x in stops], float); t = np.array([x for x, _ in stops]); return np.stack([np.interp(y, t, c[:, i]) for i in range(3)], -1)
def save(name, img, note, extra="", cut=1):
    h, w = img.shape[:2]; flat = img.reshape(-1, 4); solid = flat[flat[:, 3] > 0]; rng = np.random.default_rng(3); some = solid[rng.choice(len(solid), min(60000, len(solid)), False)]
    pal, _ = kmeans2(some, some[rng.choice(len(some), 255, False)], iter=14, minit="matrix", missing="warn"); pal = np.vstack([np.nan_to_num(pal), [0, 0, 0, 0]]).round().clip(0, 255).astype(np.uint8)
    idx = cKDTree(pal.astype(float)).query(flat)[1]; idx[flat[:, 3] == 0] = 255; idx = idx.astype(np.uint8).reshape(h, w); OUT.mkdir(parents=True, exist_ok=True)
    for k, piece in enumerate(np.array_split(idx, cut)):
        n = name + (str(k + 1) if cut > 1 else ""); data = np.array([w, piece.shape[0], 256], "<u2").tobytes() + pal.tobytes() + piece.tobytes()
        body = base64.b64encode(data).decode(); (OUT / (n + ".luau")).write_text("--!strict\n-- %s (ModuleScript) — ReplicatedStorage > Modules > LobbyArt\n-- %s (%dx%d), gerado por tools/lobby/desenhar.py. Não edite à mão: quem lê é o módulo LobbyArte.\n\nreturn { %sData = \"%s\" }\n" % (n, note, w, piece.shape[0], extra, body)); print(n, len(body) // 1024, "KB")
    return pal[idx]

# ---------------------------------------------------------------- letras de lâmina: cada traço é um corte, grosso no meio e afiado na ponta
def cut(a, b, w=.2, tip0=.0, tip1=.0, w1=None):
    (x0, y0), (x1, y1) = a, b; dx, dy = x1 - x0, y1 - y0; l = math.hypot(dx, dy); dx, dy = dx / l, dy / l; n = (-dy, dx); w1 = w if w1 is None else w1; q = lambda x, y, s, k, t: (x + n[0] * s * k / 2 + dx * t, y + n[1] * s * k / 2 + dy * t)
    return [q(x0, y0, 1, w, -tip0), q(x0, y0, -1, w, 0), q(x1, y1, -1, w1, 0), q(x1, y1, 1, w1, tip1)]
def arc(cx, cy, rx, ry, a0, a1, w=.2, tip=.35):
    t = np.linspace(0, 1, 26); A = np.radians(a0 + (a1 - a0) * t); W = w * np.clip(np.minimum(1, t / .08 + .5) * np.minimum(1, (1 - t) / tip + .08), 0, 1) / 2
    return [(cx + (rx + k) * math.cos(a), cy + (ry + k) * math.sin(a)) for a, k in zip(A, W)] + [(cx + (rx - k) * math.cos(a), cy + (ry - k) * math.sin(a)) for a, k in reversed(list(zip(A, W)))]
G = { # largura, traços; x para a direita, y para cima
    "A": (.80, [cut((.08, 0), (.42, 1), .19, .10), cut((.72, 0), (.44, 1), .25, .06, .12), cut((.16, .3), (.86, .36), .13, .0, .16)]),
    "N": (.82, [cut((.12, 0), (.12, .98), .2, .14), cut((.14, .94), (.68, .06), .23), cut((.7, 0), (.7, 1), .2, 0, .2)]),
    "I": (.30, [cut((.14, 0), (.14, 1), .23, .12, .12)]),
    "M": (1.02, [cut((.1, 0), (.16, 1), .2, .12), cut((.17, .95), (.5, .32), .2), cut((.5, .32), (.86, .95), .18), cut((.92, 0), (.86, 1), .23, .02, .16)]),
    "E": (.70, [cut((.12, 0), (.12, 1), .22, .0, .1), cut((.06, .9), (.7, .92), .19, 0, .16), cut((.1, .5), (.56, .52), .16, 0, .14), cut((.06, .09), (.72, .1), .2, 0, .18)]),
    "L": (.68, [cut((.13, .02), (.13, 1), .23, 0, .2), cut((.06, .1), (.72, .11), .22, .0, .26)]),
    "G": (.82, [arc(.46, .5, .36, .41, 42, 352, .22, .2), cut((.46, .47), (.9, .47), .16, .06, .1), cut((.8, .06), (.8, .5), .18, .16)]),
    "C": (.76, [arc(.46, .5, .36, .41, 46, 318, .23, .3)]),
    "Y": (.76, [cut((.03, 1), (.42, .42), .23, .12), cut((.8, 1.02), (.3, -.16), .19, .2, .12)]),
    "O": (.86, [arc(.44, .5, .35, .41, 100, 462, .22, .06)]), "J": (.62, [cut((.46, .2), (.46, 1), .23, 0, .14), arc(.24, .24, .23, .2, 10, -190, .2, .5)]),
    "R": (.80, [cut((.13, 0), (.13, 1), .22, .16), arc(.32, .7, .32, .22, 105, -100, .2, .2), cut((.3, .5), (.78, .0), .22, 0, .2)]),
}
def word(text, x, y, size, gap=.07, slant=.17, bow=0., swell=0.):
    """Palavra inclinada; `bow` curva a linha de base e `swell` engrossa as pontas."""
    total = sum(G[c][0] + gap for c in text) - gap; at, out = 0, []
    for c in text:
        w, strokes = G[c]
        for s in strokes:
            p = []
            for u, v in s:
                X = at + u; k = 2 * X / total - 1; h = size * (1 + swell * k * k); p.append((x + (X + v * slant) * size, y - v * h + bow * k * k * size))
            out.append(p)
        at += w + gap
    return out, total * size

def wave(cx, cy, s, flip=1):
    """Onda que corre e se enrola: a marca do jogo."""
    top = [(-2.6, .55), (-1.7, .5), (-.9, .2), (-.35, -.35), (.2, -.85), (.9, -1.08), (1.55, -.92), (1.95, -.45), (1.92, .02), (1.62, .3), (1.3, .26), (1.16, .02), (1.3, -.2), (1.5, -.16)]
    low = [(1.44, -.36), (1.12, -.38), (.86, -.08), (.92, .4), (1.3, .72), (1.9, .74), (2.6, .5), (1.8, 1.04), (.8, 1.12), (-.4, .98), (-1.5, .8)]
    P = np.array(top + low); n = len(P); out = []
    for i in range(n): # curva de Catmull-Rom fechada
        a, b, c, d = P[i - 1], P[i], P[(i + 1) % n], P[(i + 2) % n]
        for t in np.linspace(0, 1, 8, endpoint=False): out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return [(cx + x * s * flip, cy + y * s) for x, y in out]
def logo():
    T = Tela(640, 300); H, W = T.px.shape[:2]; Y, X = np.mgrid[0:H, 0:W] / K
    # lua-maré ao fundo: disco com nove raios de água e uma onda atravessando
    cx, cy = 500, 98; r = np.hypot(X - cx, Y - cy); ang = np.arctan2(Y - cy, X - cx)
    rays = T.mask([[(cx + 80 * math.cos(a - .1), cy + 80 * math.sin(a - .1)), (cx + 97 * math.cos(a + .13), cy + 97 * math.sin(a + .13)), (cx + 80 * math.cos(a + .16), cy + 80 * math.sin(a + .16))] for a in np.arange(9) * 2 * math.pi / 9])
    T.lay(rays, (255, 206, 118)); T.lay(np.clip(77 - r, 0, 1), (10, 34, 66)); T.lay(np.clip(72 - r, 0, 1), ramp((Y - cy + 72) / 144, [(0, (255, 226, 158)), (.5, (255, 164, 104)), (1, (228, 88, 96))]))
    w1 = T.mask([wave(322, 158, 118)]); T.lay(grow(w1, 3.4), (6, 20, 44)); T.lay(w1, ramp((Y - 40) / 240, [(0, (150, 255, 236)), (.35, (34, 184, 200)), (1, (10, 62, 128))]))
    w2 = T.mask([[(x + 7, y + 15) for x, y in wave(322, 158, 106)]]) * w1; T.lay(w2 * .55, ramp((Y - 60) / 200, [(0, (22, 132, 178)), (1, (6, 34, 86))]))
    rng = np.random.default_rng(4) # respingos em gota ao redor da crista
    for _ in range(26):
        a, d = rng.uniform(-2.7, .2), rng.uniform(1.0, 1.3); x, y, z = 462 + 118 * d * math.cos(a), 132 + 104 * d * math.sin(a), rng.uniform(1.4, 4.6)
        if 6 < x < 632 and 6 < y < 200: T.lay(np.clip(z - np.hypot(X - x, (Y - y)), 0, 1), (206, 255, 246))
    # letras: sombra funda, contorno azul-noite, lateral de cobre e face dourada
    a, wa = word("ANIME", 54, 124, 80, .09, .2, -.04); b, wb = word("LEGACY", 24, 262, 114, .07, .2, -.05, .1)
    top, big = T.mask(a), T.mask(b); both = np.maximum(top, big)
    shift = lambda m, dx, dy: np.roll(np.roll(m, dy * K, 0), dx * K, 1)
    side = np.max([shift(both, 0, k) for k in range(0, 9)], 0); T.lay(blur(grow(side, 4), 5) * .55, (2, 8, 22)); T.lay(grow(side, 3.4), (7, 18, 44)); T.lay(side, ramp(Y / 300, [(0, (176, 74, 44)), (1, (116, 34, 50))]))
    f = lambda y0, y1: ramp((Y - y0) / (y1 - y0), [(0, (255, 255, 238)), (.42, (255, 236, 170)), (.5, (255, 196, 92)), (.62, (255, 176, 66)), (1, (255, 222, 132))])
    T.lay(big, f(146, 262)); T.lay(top, ramp((Y - 42) / 84, [(0, (255, 255, 255)), (.5, (214, 255, 247)), (1, (92, 224, 220))]))
    edge = np.clip(both - shift(both, 1, 2), 0, 1); T.lay(edge * .85, (255, 255, 250)); low = np.clip(both - shift(both, -1, -2), 0, 1); T.lay(low * .4, (150, 60, 30))
    # corte de luz diagonal atravessando LEGACY
    T.lay(big * np.clip(1 - np.abs((X + Y * .55 - 352) / 13), 0, 1) * .75, (255, 255, 255)); T.lay(big * np.clip(1 - np.abs((X + Y * .55 - 376) / 4), 0, 1) * .6, (255, 255, 255))
    return T.small()

def play():
    """Botão JOGAR: casco de onda com a crista enrolada na direita. A palavra é desenhada junto."""
    T = Tela(460, 150); H, W = T.px.shape[:2]; Y, X = np.mgrid[0:H, 0:W] / K
    pts = [(10, 98), (26, 40), (120, 32), (240, 34), (318, 26), (360, 10), (408, 9), (440, 34), (446, 66), (430, 86), (410, 82), (404, 64), (416, 54)]; back = [(402, 48), (386, 62), (390, 92), (416, 112), (452, 112), (424, 134), (360, 142), (220, 136), (70, 138), (22, 130)]
    P = np.array(pts + back, float); n = len(P); q = []
    for i in range(n):
        a, b, c, d = P[i - 1], P[i], P[(i + 1) % n], P[(i + 2) % n]
        for t in np.linspace(0, 1, 9, endpoint=False): q.append(tuple(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)))
    m = T.mask([q]); T.lay(blur(grow(m, 2), 4) * .6, (2, 10, 26)); T.lay(grow(m, 2.6), (8, 20, 44)); T.lay(m, ramp((Y - 10) / 130, [(0, (255, 240, 178)), (.3, (255, 200, 96)), (.62, (250, 140, 62)), (1, (206, 74, 66))]))
    inner = np.clip(1 - blur(1 - m, 3.2) * 2, 0, 1); rim = m * (1 - inner); T.lay(rim * .55 * (Y < 74), (255, 255, 236)); T.lay(rim * .4 * (Y >= 74), (120, 26, 44))
    for k in range(4): # veios de água
        line = np.abs(Y - (106 + k * 9 + 5 * np.sin(X / 38 + k * 1.3) - .00022 * (X - 200) ** 2)); T.lay(inner * np.clip(1.5 - line, 0, 1) * (.42 - k * .07) * np.clip((X - 30) / 60, 0, 1), (255, 232, 168))
    foam = [(446 - 9 * k ** 1.25, 116 + 2.6 * k, 4.6 - .5 * k) for k in range(7)]
    for x, y, r in foam: T.lay(np.clip(r - np.hypot(X - x, Y - y), 0, 1), (255, 250, 224))
    letters, w = word("JOGAR", 0, 0, 70, .1, .2); x0 = 206 - w / 2; letters = [[(x + x0, y + 116) for x, y in p] for p in letters]
    l = T.mask(letters); side = np.max([np.roll(l, k * K, 0) for k in range(5)], 0); T.lay(grow(side, 2.4), (74, 16, 40)); T.lay(l, ramp((Y - 44) / 74, [(0, (255, 255, 255)), (.55, (255, 250, 226)), (1, (255, 222, 160))]))
    return T.small()

N = 64
def icons():
    """Ícones em traço de lâmina, num quadro só: brancos, para o jogo pintar com a cor que quiser."""
    def base(): return Tela(N, N)
    line = lambda pts, w: [cut(p, q, w, w * .4, w * .4) for p, q in zip(pts, pts[1:])]
    def disc(x, y, r, n=40): return [(x + r * math.cos(k / n * 2 * math.pi), y + r * math.sin(k / n * 2 * math.pi)) for k in range(n)]
    def ringed(T, x, y, r, w): return T.mask([disc(x, y, r)]) * (1 - T.mask([disc(x, y, r - w)]))
    S = {}
    def add(name, fn): T = base(); T.lay(np.clip(fn(T), 0, 1), (255, 255, 255)); S[name] = T.small()
    add("Heroi", lambda T: np.maximum(T.mask([disc(32, 19, 10.5), [(10, 58), (15, 39), (26, 32), (32, 38), (38, 32), (49, 39), (54, 58)], [(21, 14), (17, 3), (30, 8)], [(43, 14), (49, 4), (34, 8)]]) * (1 - T.mask([[(20, 20), (44, 17), (44, 21), (20, 24)], [(24, 47), (52, 43), (53, 47), (24, 51)]])), T.mask([[(43, 18), (60, 12), (54, 19), (61, 24), (43, 21)]])))
    add("Loja", lambda T: T.mask([[(9, 25), (55, 25), (51, 57), (13, 57)], [(6, 17), (58, 17), (58, 23), (6, 23)]]) * (1 - T.mask([[(26, 33), (32, 27.5), (38, 33), (32, 47)]])) + ringed(T, 32, 16, 12.5, 4.5) * (np.mgrid[0:N * K, 0:N * K][0] < 17 * K))
    def helm(T): m = np.maximum(ringed(T, 32, 32, 20, 6), T.mask([disc(32, 32, 6.5)])); return np.maximum(m, T.mask([cut((32 + 6 * math.cos(a), 32 + 6 * math.sin(a)), (32 + 28 * math.cos(a), 32 + 28 * math.sin(a)), 5.2, 0, 1.5) for a in np.arange(8) * math.pi / 4 + .2]))
    add("Ajustes", helm)
    add("Noticias", lambda T: T.mask([[(11, 9), (47, 9), (47, 50), (53, 50), (53, 56), (17, 56), (17, 15), (11, 15)], [(49, 17), (55, 17), (55, 48), (49, 48)]]) * (1 - T.mask([[(22, 17), (42, 17), (42, 29), (22, 29)], [(22, 34), (42, 34), (42, 37.5), (22, 37.5)], [(22, 42), (36, 42), (36, 45.5), (22, 45.5)]])))
    def spiral(T): t = np.linspace(0, 1, 70); p = [(32 + 27 * u ** .8 * math.cos(u * 12.4 + .5), 32 + 27 * u ** .8 * math.sin(u * 12.4 + .5)) for u in t]; return T.mask([[*disc(32, 32, 3.2)]] + [cut(a, b, 6.6 * math.sin(math.pi * min(1, u * .8 + .2)) + .6, .6, .6) for a, b, u in zip(p, p[1:], t)])
    add("Mundo", spiral)
    add("Som", lambda T: np.maximum(T.mask([[(8, 25), (18, 25), (32, 12), (32, 52), (18, 39), (8, 39)]]), np.maximum(ringed(T, 28, 32, 17, 4.6), ringed(T, 28, 32, 28, 4.6)) * (np.mgrid[0:N * K, 0:N * K][1] > 36 * K) * (np.abs(np.mgrid[0:N * K, 0:N * K][0] / K - 32) < (np.mgrid[0:N * K, 0:N * K][1] / K - 24))))
    add("Voltar", lambda T: T.mask([[(38, 8), (48, 14), (28, 32), (48, 50), (38, 56), (12, 32)]]))
    add("Lua", lambda T: T.mask([disc(32, 32, 24)]) * (1 - T.mask([disc(42, 26, 20)])))
    add("Sol", lambda T: T.mask([disc(32, 32, 12.5)] + [[(32 + 16 * math.cos(a - .2), 32 + 16 * math.sin(a - .2)), (32 + 29 * math.cos(a + .1), 32 + 29 * math.sin(a + .1)), (32 + 16 * math.cos(a + .2), 32 + 16 * math.sin(a + .2))] for a in np.arange(8) * math.pi / 4]))
    add("Nuvem", lambda T: T.mask([disc(22, 27, 11), disc(37, 23, 14), disc(47, 32, 9), disc(15, 33, 7.5), [(15, 28), (47, 28), (47, 41), (15, 41)]] + [[(16 + k * 12, 46), (20 + k * 12, 46), (15 + k * 12, 58)] for k in range(3)]))
    add("Chefe", lambda T: T.mask([[(6, 6), (20, 14), (32, 10), (44, 14), (58, 6), (54, 32), (44, 46), (39, 58), (25, 58), (20, 46), (10, 32)]]) * (1 - T.mask([[(15, 27), (28, 33), (24, 38), (17, 35)], [(49, 27), (36, 33), (40, 38), (47, 35)], [(29, 50), (31, 50), (31, 58), (29, 58)], [(33, 50), (35, 50), (35, 58), (33, 58)]])))
    add("Certo", lambda T: T.mask([[(8, 34), (15, 27), (27, 38), (50, 10), (57, 16), (28, 54)]]))
    return S

if __name__ == "__main__":
    a = save("Logo", logo(), "Logo ANIME LEGACY", cut=2); b = save("Jogar", play(), "Botão JOGAR"); S = icons(); sheet = np.concatenate(list(S.values()), 0)
    c = save("Icones", sheet, "Ícones, um embaixo do outro", "Size = %d, Names = { %s }, " % (N, ", ".join('"%s"' % n for n in S)))
    if len(sys.argv) > 1:
        a = np.concatenate([a], 0) if isinstance(a, np.ndarray) else a; big = Image.new("RGBA", (1180, 420), (22, 38, 70, 255)); big.alpha_composite(Image.fromarray(a.astype(np.uint8), "RGBA"), (10, 10)); big.alpha_composite(Image.fromarray(b.astype(np.uint8), "RGBA"), (680, 60))
        for i in range(len(S)): big.alpha_composite(Image.fromarray(c[i * N:(i + 1) * N].astype(np.uint8), "RGBA"), (20 + i * 74, 336))
        big.save(sys.argv[1] + "/arte.png")
