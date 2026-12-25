"""Desenhos originais da interface: sinais dos golpes (o jogo pinta com a cor do poder) e ícones brancos dos menus.
Uso: python tools/hud/desenhar.py [foto.png]. Nenhuma imagem de fora; quem lê é o módulo HudArte.
Cada ponto ocupa 1 byte: 4 bits do traço e 4 bits do brilho em volta dele."""
import base64, math, pathlib, sys
import numpy as np
from PIL import Image, ImageFilter
ROOT = pathlib.Path(__file__).resolve().parents[2]; sys.path.insert(0, str(ROOT / "tools/barras"))
import icones as I
from icones import Pen, K, N, R
rad = math.radians; C = lambda a, r=1, x=0, y=0: (x + r * math.cos(rad(a)), y + r * math.sin(rad(a)))

def star(p, x, y, n, r0, r1, turn=90, fill=255): p.poly(*[C(turn + i * 180 / n, r0 if i % 2 == 0 else r1, x, y) for i in range(n * 2)], fill=fill)
def bolt(p, x, y, s, tilt=0, fill=255):
    q = [(.18, 1), (-.42, -.08), (-.06, -.04), (-.22, -1), (.44, .2), (.06, .16), (.42, 1)]; c, z = math.cos(rad(tilt)), math.sin(rad(tilt)); p.poly(*[(x + s * (a * c - b * z), y + s * (a * z + b * c)) for a, b in q], fill=fill)
def shard(p, x, y, s, a, w=.24): # cristal com um lado na sombra
    t, l, r, b = C(a, s, x, y), C(a + 90, s * w, x, y), C(a - 90, s * w, x, y), C(a + 180, s * .5, x, y); p.poly(t, l, b, r); p.poly(t, r, b, fill=150)
def shield(p, s=1, inner=True):
    e = [(0, .8), (.58, .56), (.54, -.12), (0, -.82), (-.54, -.12), (-.58, .56)]; p.poly(*[(x * s, y * s) for x, y in e])
    if inner: p.poly(*[(x * s * .8, y * s * .8) for x, y in e], fill=90); p.poly(*[(x * s * .8, y * s * .8) for x, y in (e[0], e[1], e[2], e[3])], fill=170)
def fist(p, x=0, y=0, s=1):
    q = lambda a, b: (x + a * s, y + b * s)
    for i in range(4): cx = -.42 + i * .27; p.stroke([q(cx, .3 - abs(i - 1.4) * .05), q(cx, -.02)], .25 * s); 
    p.poly(q(-.54, .1), q(.52, .1), q(.46, -.42), q(.28, -.78), q(-.3, -.78), q(-.52, -.36))
    for i in range(3): p.poly(q(-.3 + i * .27, .44), q(-.27 + i * .27, .44), q(-.27 + i * .27, .02), q(-.3 + i * .27, .02), fill=0)
    p.stroke([q(-.5, -.12), q(.16, -.1)], .23 * s); p.poly(q(-.5, .02), q(.24, .04), q(.24, 0), q(-.5, -.02), fill=0); p.poly(q(-.4, -.25), q(.2, -.23), q(.2, -.27), q(-.4, -.29), fill=0)
def swirl(p, n=3, r=.78, w=.2, turns=200, x=0, y=0, start=.14):
    for k in range(n): p.stroke([C(k * 360 / n + turns * t, start + (r - start) * t, x, y) for t in np.linspace(0, 1, 18)], w, .02)
def body(p, x, y, s, fill=255):
    p.disc(x, y + .36 * s, .25 * s, fill); q = [(x + s * .46 * math.cos(rad(a)), y - .46 * s + s * .5 * math.sin(rad(a))) for a in range(0, 181, 12)]; p.poly(*q, (x - .46 * s, y - .62 * s), (x + .46 * s, y - .62 * s), fill=fill)

# ---------------------------------------------------------------- golpes
def bala(p):
    for x, y, s in ((-.3, .26, .8), (-.05, -.42, .66), (.36, .3, .56)): p.stroke([(x + .1, y), (x - .5 * s, y - .12 * s)], .34 * s, .02); p.disc(x + .12, y + .02, .2 * s); p.disc(x + .16, y + .02, .1 * s, 120)
def cometa(p):
    for y, l in ((.26, .9), (0, 1.25), (-.26, .9)): p.stroke([(.4, y * .7), (.4 - l, y * 1.3 - .1)], .26, .01)
    p.disc(.42, 0, .32); p.disc(.48, .04, .18, 110); star(p, .48, .04, 4, .16, .05)
def pilar(p):
    p.poly((-.7, -.62), (.7, -.62), (.6, -.78), (-.6, -.78)); p.flame(0, -.62, 1.5, .34); p.flame(-.4, -.6, .8, .18, -.1); p.flame(.4, -.6, .8, .18, .1); p.disc(0, -.34, .13, 90)
def sol(p):
    star(p, 0, 0, 10, .86, .46); p.disc(0, 0, .46, 0); p.disc(0, 0, .38); p.disc(.1, .08, .25, 170); p.disc(.14, .12, .12)
def asas(p):
    for s in (-1, 1):
        for i, (a, l) in enumerate(((62, .95), (42, .92), (22, .8), (0, .62), (-24, .44))): p.stroke([(s * .08, -.28 + i * .03), (s * (.08 + l * .55 * math.cos(rad(a - 12))), -.28 + l * .62 * math.sin(rad(a + 12))), (s * (.08 + l * math.cos(rad(a))), -.28 + l * math.sin(rad(a)))], .2, .02)
    p.stroke([(0, .1), (0, -.7)], .16, .02)
def lancas(p): shard(p, -.42, .02, .78, 72, .2); shard(p, .05, .1, .95, 82, .2); shard(p, .5, -.06, .7, 96, .22)
def trilha(p):
    for i, x in enumerate((-.62, -.24, .14)): p.poly((x, .3), (x + .14, .3), (x + .42, -.02), (x + .14, -.34), (x, -.34), (x + .24, -.02), fill=110 + i * 60)
    shard(p, .5, -.02, .42, 0, .5); p.stroke([(-.8, -.6), (.8, -.5)], .03, .12)
def floco(p):
    for a in range(0, 360, 60):
        p.stroke([(0, 0), C(a + 30, .84)], .11, .07)
        for r in (.36, .6): b = C(a + 30, r); p.stroke([b, C(a + 78, .24 - r * .08, *b)], .08, .03); p.stroke([b, C(a - 18, .24 - r * .08, *b)], .08, .03)
    star(p, 0, 0, 6, .2, .1, 0)
def picos(p):
    for x, h, w in ((-.46, .86, .34), (.46, 1.0, .36), (0, 1.42, .44)): p.poly((x - w, -.66), (x, -.66 + h), (x + w, -.66), fill=0); p.poly((x - w * .9, -.66), (x, -.72 + h), (x + w * .9, -.66)); p.poly((x + .02, -.76 + h), (x + w * .9, -.66), (x + w * .16, -.66), (x + w * .24, -.3), fill=130)
def escudo(p): shield(p); star(p, 0, .06, 4, .34, .1)
def cadeia(p): bolt(p, -.4, .16, .62, 14); bolt(p, .34, -.06, .74, -8); p.stroke([(-.2, .1), (.1, .3), (.24, .1)], .07, .04)
def passo(p):
    for y, l in ((.5, .5), (.18, .8), (-.16, .7), (-.48, .4)): p.stroke([(-.86, y), (-.86 + l, y)], .02, .1)
    bolt(p, .34, 0, .86, -14)
def chuva(p):
    for x, y, r in ((-.4, .38, .26), (0, .5, .34), (.4, .38, .27)): p.disc(x, y, r)
    p.poly((-.6, .4), (.62, .4), (.56, .14), (-.54, .14)); [bolt(p, x, y, s, -6) for x, y, s in ((-.42, -.34, .4), (.02, -.46, .5), (.44, -.34, .4))]
def tridente(p):
    p.stroke([(0, -.88), (0, .5)], .1); p.poly((0, .92), (.13, .5), (-.13, .5)); p.stroke([(-.46, .5), (-.4, .1), (0, .0), (.4, .1), (.46, .5)], .11)
    for s in (-1, 1): p.poly((s * .46, .86), (s * .58, .4), (s * .34, .46)); bolt(p, s * .5, -.44, .32, s * -10)
def contra(p): swirl(p, 2, .8, .24, 280); star(p, 0, 0, 4, .28, .08)
def garra(p):
    for x, l in ((-.42, .8), (0, 1), (.42, .8)): p.stroke([(x + .24 * l, .74 * l), (x + .1, .1), (x - .26 * l, -.78 * l)], .05, .05); p.arc(x - .72 * l, 0, .9 * l, -48 + 0, 52, .2)
def fera(p):
    p.poly((-.7, .84), (-.62, .1), (-.4, -.24), (0, -.8), (.4, -.24), (.62, .1), (.7, .84), (.24, .42), (-.24, .42)); p.poly((-.6, .6), (-.52, .24), (-.32, .4), fill=110); p.poly((.6, .6), (.52, .24), (.32, .4), fill=110)
    for s in (-1, 1): p.poly((s * .44, .16), (s * .12, -.06), (s * .34, -.1), fill=0); p.stroke([(s * .8, -.16), (s * .44, -.24)], .02, .06); p.stroke([(s * .74, -.42), (s * .36, -.36)], .02, .06)
    p.poly((-.09, -.56), (.09, -.56), (0, -.68), fill=0)
def rugido(p):
    p.arc(-.62, 0, .5, -58, 58, .18); p.arc(-.62, 0, .86, -52, 52, .2); p.arc(-.62, 0, 1.24, -46, 46, .22); star(p, -.6, 0, 6, .3, .13)
def esfera(p):
    p.disc(0, 0, .5); p.disc(.08, .08, .36, 150); p.disc(.16, .16, .16)
    for r, t in ((.78, 24), (.7, 204)): p.arc(0, 0, r, t, t + 150, .13)
    for a in (100, 230, 340): p.disc(*C(a, .86), .07)
def mascara(p):
    p.poly((-.52, .4), (-.7, .92), (-.26, .56), (.26, .56), (.7, .92), (.52, .4), (.56, -.2), (.3, -.66), (0, -.82), (-.3, -.66), (-.56, -.2))
    for s in (-1, 1): p.poly((s * .46, .24), (s * .1, .04), (s * .38, -.02), fill=0); p.poly((s * .3, -.34), (s * .2, -.34), (s * .24, -.62), fill=255)
    p.poly((-.36, -.3), (.36, -.3), (.26, -.56), (-.26, -.56), fill=0); [p.poly((x - .07, -.3), (x + .07, -.3), (x, -.5)) for x in (-.24, -.08, .08, .24)]; p.poly((-.05, .16), (.05, .16), (.08, -.14), (-.08, -.14), fill=120)
def choque(p):
    for r, w in ((.84, .1), (.58, .12)): p.ring(0, 0, r, w)
    star(p, 0, 0, 8, .42, .16)
def punhos(p):
    for y, l in ((.62, .5), (.4, .7), (-.6, .5)): p.stroke([(-.9, y), (-.9 + l, y)], .02, .09)
    fist(p, .14, .02, .86)
def estrelas(p): star(p, -.12, -.06, 4, .74, .18); star(p, .5, .5, 4, .4, .1); star(p, .5, -.5, 4, .3, .08); star(p, -.56, .56, 4, .26, .07)
def luaCorte(p): p.arc(-.06, 0, .66, 60, 300, .5); p.stroke([(-.3, -.7), (.86, .56)], .02, .09); p.stroke([(-.06, -.8), (.9, .2)], .02, .07)
def orbita(p):
    p.disc(0, 0, .3); p.disc(.07, .07, .15, 160)
    for a in range(0, 360, 60): f = Pen(); f.flame(0, 0, .5, .14); im = f.im.rotate(a, center=(R / 2, R / 2), translate=(int(.4 * R / 2 * math.sin(rad(-a))), int(-.4 * R / 2 * math.cos(rad(a))))); p.im.paste(255, mask=im)
def prisma(p): p.poly((0, .86), (.62, .3), (0, -.86), (-.62, .3)); p.poly((0, .86), (.62, .3), (.2, .3), fill=170); p.poly((.2, .3), (.62, .3), (0, -.86), fill=110); p.poly((-.62, .3), (-.2, .3), (0, -.86), fill=200); p.stroke([(-.62, .3), (.62, .3)], .04)
def dominio(p):
    p.ring(0, 0, .86, .07); p.ring(0, 0, .6, .05); p.ring(0, 0, .32, .09); p.disc(0, 0, .11); [p.stroke([C(a, .32), C(a, .82)], .04, .12) for a in range(0, 360, 45)]
def santuario(p):
    p.poly((-.9, .5), (-.78, .78), (.78, .78), (.9, .5), (0, .58)); p.poly((-.62, .36), (.62, .36), (.62, .22), (-.62, .22)); [p.poly((x - .1, .5), (x + .1, .5), (x + .13, -.8), (x - .13, -.8)) for x in (-.44, .44)]; p.flame(0, -.8, .92, .24)
def flecha(p):
    p.stroke([(-.76, -.76), (.5, .5)], .09); p.poly((.88, .88), (.3, .66), (.66, .3)); p.flame(-.36, -.5, .7, .18, .2); [p.stroke([(-.6 + i * .12, -.6 + i * .12), (-.86 + i * .12, -.44 + i * .12)], .07, .03) for i in range(2)]; [p.stroke([(-.6 + i * .12, -.6 + i * .12), (-.44 + i * .12, -.86 + i * .12)], .07, .03) for i in range(2)]
def meteoro(p):
    for a, b, w in (((.0, .1), (.86, .9), .44), ((-.3, .16), (.3, .92), .3), ((.1, -.2), (.92, .4), .3)): p.stroke([a, b], w, .01)
    p.disc(-.26, -.28, .5, 0); p.disc(-.26, -.28, .45); p.disc(-.1, -.2, .12, 90); p.disc(-.42, -.42, .1, 90); p.disc(-.4, -.1, .07, 90)
def guerreiro(p):
    p.poly((0, .9), (.2, .5), (.62, .74), (.44, .2), (.5, -.3), (.2, -.76), (-.2, -.76), (-.5, -.3), (-.44, .2), (-.62, .74), (-.2, .5)); [p.poly((s * .36, .12), (s * .08, -.08), (s * .3, -.1), fill=0) for s in (-1, 1)]; p.poly((-.24, -.34), (.24, -.34), (.12, -.62), (-.12, -.62), fill=100); p.poly((0, .5), (.1, .2), (-.1, .2), fill=90)
def raio(p): bolt(p, 0, 0, .92, -8)
def feixe(p):
    p.poly((-.5, .16), (.94, .36), (.94, -.36), (-.5, -.16)); p.poly((-.4, .06), (.94, .16), (.94, -.16), (-.4, -.06), fill=140); star(p, -.52, 0, 8, .42, .18)
def chama(p): p.flame(0, -.78, 1.7, .5); q = Pen(); q.flame(0, -.7, .9, .26); p.im.paste(110, mask=q.im)
def geada(p): [shard(p, *C(a, .16), .72 if a % 90 == 0 else .5, a, .26) for a in range(0, 360, 45)]
def aura(p): p.flame(-.36, -.72, 1.1, .2, -.14); p.flame(.36, -.72, 1.1, .2, .14); p.flame(0, -.8, 1.66, .3); q = Pen(); body(q, 0, -.2, .74); p.im.paste(0, mask=q.im.filter(ImageFilter.MaxFilter(9))); p.im.paste(255, mask=q.im)
def repulsao(p): p.disc(0, 0, .26); [p.poly(C(a, .9), C(a + 16, .58), C(a + 6, .6), C(a + 6, .36), C(a - 6, .36), C(a - 6, .6), C(a - 16, .58)) for a in range(0, 360, 45)]
def atracao(p): p.disc(0, 0, .2); [p.poly(C(a, .34), C(a + 26, .6), C(a + 8, .58), C(a + 6, .9), C(a - 6, .9), C(a - 8, .58), C(a - 26, .6)) for a in range(0, 360, 60)]
def vazio(p): p.disc(0, 0, .56); p.disc(0, 0, .42, 0); p.disc(0, 0, .2); [p.stroke([C(a, .56), C(a + 40, .92)], .14, .02) for a in range(0, 360, 60)]
def cortes(p): [p.stroke([(x - .5, y + .5), (x, y), (x + .5, y - .5)], .02 + .1 * (i == 1), .02) or p.arc(x - .8, y - .8, 1.13, 14, 76, .15) for i, (x, y) in enumerate(((.18, .18), (0, 0), (-.18, -.18)))]; p.arc(.7, -.6, 1.0, 104, 166, .15)

# ---------------------------------------------------------------- menus
def festa(p): body(p, -.5, .1, .74, 150); body(p, .5, .1, .74, 150); q = Pen(); body(q, 0, -.06, 1.06); p.im.paste(0, mask=q.im.filter(ImageFilter.MaxFilter(27))); p.im.paste(255, mask=q.im)
def cla(p): # estandarte com uma onda
    p.stroke([(-.62, .84), (.62, .84)], .1); p.poly((-.5, .76), (.5, .76), (.5, -.66), (0, -.4), (-.5, -.66)); p.disc(0, .2, .33, 0); p.arc(0, .2, .2, 20, 330, .12); p.disc(.02, .2, .07)
    p.disc(-.66, .84, .08); p.disc(.66, .84, .08)
def arvore(p):
    p.stroke([(0, -.6), (.02, -.1), (0, .3)], .2, .1); p.stroke([(0, -.14), (-.4, .2)], .1, .05); p.stroke([(0, -.06), (.42, .24)], .1, .05); [p.stroke([(0, -.56), (s * .44, -.78)], .13, .03) for s in (-1, 1)]
    for x, y, r in ((0, .62, .26), (-.48, .36, .22), (.5, .4, .22), (-.24, .14, .13), (.28, .12, .13)): p.disc(x, y, r + .05, 0); p.disc(x, y, r); p.disc(x, y, r * .45, 60)
def personagem(p): # chapéu de palha e gola
    p.poly((-.86, .16), (0, .84), (.86, .16), (.4, .26), (-.4, .26)); p.poly((-.32, .18), (.32, .18), (.28, -.16), (0, -.34), (-.28, -.16)); p.poly((-.3, .06), (.3, .06), (.28, -.04), (-.28, -.04), fill=0); p.poly((-.7, -.8), (-.56, -.3), (-.22, -.24), (0, -.46), (.22, -.24), (.56, -.3), (.7, -.8)); p.poly((-.03, -.46), (.03, -.46), (.16, -.82), (.08, -.82), fill=0)
def menu(p): [p.stroke([(-.62, y), (.62, y)], .17) for y in (.46, 0, -.46)]
def loja(p):
    p.poly((-.62, .8), (.62, .8), (.84, .3), (-.84, .3)); [p.disc(-.63 + i * .42, .3, .21, 255 if i % 2 == 0 else 150) for i in range(4)]; [p.poly((-.62 + i * .31, .8), (-.31 + i * .31, .8), (-.42 + i * .42, .3), (-.84 + i * .42, .3), fill=255 if i % 2 == 0 else 150) for i in range(4)]
    p.poly((-.66, .06), (.66, .06), (.66, -.8), (-.66, -.8)); p.poly((-.5, -.1), (.02, -.1), (.02, -.5), (-.5, -.5), fill=0); p.poly((.18, -.1), (.5, -.1), (.5, -.8), (.18, -.8), fill=0)
def mapa(p): p.ring(0, 0, .86, .1); star(p, 0, 0, 4, .7, .16); p.poly((0, .7), C(45, .16), (0, 0), fill=130); p.poly((.7, 0), C(-45, .16), (0, 0), fill=130); p.poly((0, -.7), C(225, .16), (0, 0), fill=130); p.poly((-.7, 0), C(135, .16), (0, 0), fill=130)
def barco(p): p.poly((-.84, -.36), (.84, -.36), (.56, -.78), (-.56, -.78)); p.stroke([(0, -.34), (0, .86)], .08); p.poly((.08, .8), (.74, -.2), (.08, -.2)); p.poly((-.08, .62), (-.6, -.2), (-.08, -.2), fill=160)
def montaria(p): # cauda de baleia saindo da água
    p.poly((-.12, -.5), (-.1, .06), (-.4, .22), (-.86, .72), (-.36, .7), (0, .4), (.36, .7), (.86, .72), (.4, .22), (.1, .06), (.12, -.5)); [p.arc(x, -.86, .34, 28, 152, .14) for x in (-.56, 0, .56)]
def ilha(p): p.stroke([(.04, -.4), (-.06, .06), (.06, .4)], .13, .09); [p.arc(.06 + s * .32, .2, .38, 60 if s > 0 else 30, 150 if s > 0 else 120, .17) for s in (-1, 1)]; [p.stroke([(.06, .4), (.06 + s * .3, .74), (.06 + s * .62, .62)], .13, .02) for s in (-1, 1)]; p.poly(*[(.78 * math.cos(rad(a)), -.62 + .36 * math.sin(rad(a))) for a in range(0, 181, 10)]); p.stroke([(-.86, -.76), (.86, -.76)], .07)
def treino(p): fist(p, 0, .04, 1)
def autoTreino(p): p.arc(0, 0, .74, 100, 340, .16); p.poly((-.34, .94), (-.02, .7), (-.36, .48)); q = Pen(); q.flame(0, -.44, 1, .3); p.im.paste(255, mask=q.im)
def autoFarm(p): p.arc(-.34, 0, .84, -72, 72, .16); p.stroke([(-.08, .8), (-.08, -.8)], .04); p.stroke([(-.8, 0), (.66, 0)], .08); p.poly((.92, 0), (.5, .2), (.5, -.2))
def pvp(p): p.sword(-.4, -.44, 48, 1.02); q = Pen(); q.sword(.4, -.44, 132, 1.02); p.im.paste(0, mask=q.im.filter(ImageFilter.MaxFilter(15))); p.im.paste(255, mask=q.im)
def graficos(p): [p.stroke([(-.74, y), (.74, y)], .08) or p.disc(x, y, .19, 0) or p.disc(x, y, .15) for x, y in ((-.3, .5), (.36, 0), (-.1, -.5))]
def adm(p): shield(p, 1, False); star(p, 0, .06, 5, .4, .17, 90, 0)
def inicio(p): p.poly((0, .84), (.88, .08), (.66, .08), (.66, -.74), (.2, -.74), (.2, -.2), (-.2, -.2), (-.2, -.74), (-.66, -.74), (-.66, .08), (-.88, .08))
def girar(p): p.disc(0, .12, .6); p.disc(.06, .18, .47, 90); star(p, .04, .16, 4, .4, .1); p.poly((-.5, -.56), (.5, -.56), (.64, -.84), (-.64, -.84))
def rebirth(p): p.poly((-.74, -.36), (-.84, .5), (-.36, .14), (0, .74), (.36, .14), (.84, .5), (.74, -.36)); p.poly((-.74, -.48), (.74, -.48), (.74, -.7), (-.74, -.7)); [p.disc(x, y, .09) for x, y in ((-.84, .56), (0, .8), (.84, .56))]
def correr(p): # sandália com vento
    p.poly((-.18, .72), (.2, .72), (.24, .04), (.8, -.22), (.86, -.5), (-.24, -.5)); p.poly((-.26, -.56), (.86, -.56), (.86, -.72), (-.26, -.72)); [p.stroke([(-.9, y), (-.9 + l, y)], .02, .1) for y, l in ((.44, .5), (.06, .6), (-.32, .46))]; p.poly((-.18, .4), (.22, .4), (.22, .3), (-.18, .3), fill=0)
def esquiva(p):
    for y, l, r in ((.36, .9, .2), (0, 1.2, .24), (-.36, .74, .18)): p.stroke([(-.8, y), (-.8 + l, y)], .05, .12); p.arc(-.8 + l, y + r, r, -90, 120, .16) if y >= 0 else p.arc(-.8 + l, y - r, r, -120, 90, .16)
def defesa(p): shield(p)
def ki(p): chama(p)
def yen(p): p.disc(0, 0, .8); p.disc(0, 0, .66, 60); p.stroke([(-.3, .46), (0, .04)], .13); p.stroke([(.3, .46), (0, .04)], .13); p.stroke([(0, .04), (0, -.5)], .13); [p.stroke([(-.28, y), (.28, y)], .09) for y in (-.04, -.25)]
def despertar(p):
    up = [(x, .06 + .34 * math.cos(x * math.pi / 1.6)) for x in np.linspace(-.8, .8, 30)]; p.poly(*up, *[(x, .12 - y) for x, y in reversed(up)]); p.disc(0, .06, .27, 0); p.disc(0, .06, .19); [p.stroke([C(a, .5, 0, .06), C(a, .84, 0, .06)], .12, .02) for a in (50, 90, 130)]; [p.stroke([(x, -.4), (x * 1.2, -.8 + abs(x) * .3)], .1, .02) for x in (-.36, 0, .36)]
def fechar(p): p.stroke([(-.5, .5), (.5, -.5)], .2); p.stroke([(-.5, -.5), (.5, .5)], .2)
def vida(p): p.disc(-.34, .28, .37); p.disc(.34, .28, .37); p.poly((-.68, .14), (0, -.76), (.68, .14), (0, .3)); p.disc(-.42, .38, .1, 120)
def missao(p): p.poly((-.5, .7), (.5, .7), (.5, -.7), (-.5, -.7)); p.stroke([(-.6, .72), (.6, .72)], .2); p.stroke([(-.6, -.72), (.6, -.72)], .2); p.poly((-.1, .46), (.1, .46), (.06, -.12), (-.06, -.12), fill=0); p.disc(0, -.32, .1, 0)
def espirito(p): swirl(p, 3, .86, .24, 230); p.disc(0, 0, .17)
def seta(p): p.poly((-.3, .6), (.4, 0), (-.3, -.6), (-.02, 0))
def certo(p): p.stroke([(-.56, .02), (-.16, -.4), (.6, .46)], .2)
def pontos(p): p.disc(-.5, 0, .14); p.disc(0, 0, .14); p.disc(.5, 0, .14)

# ---------------------------------------------------------------- lutadores: um símbolo cada, com a ponta para cima (o HudArte monta os golpes com eles)
def folha(p): p.poly(*[(math.sin(t * math.pi) * .44 * (1 - t * .35), -.62 + 1.5 * t) for t in np.linspace(0, 1, 24)], *[(-math.sin(t * math.pi) * .44 * (1 - t * .35), -.62 + 1.5 * t) for t in np.linspace(1, 0, 24)]); p.stroke([(0, -.9), (0, .6)], .07, .03); p.stroke([(0, -.5), (0, .62)], .05, .02); [p.poly((0, y), (s * .26, y + .2), (s * .24, y + .14), (0, y - .07), fill=0) for y in (-.3, 0, .3) for s in (-1, 1)]
def bobina(p): [p.stroke([(-.5, y - .1), (.5, y + .1)], .19, .15) for y in (-.5, -.2, .1, .4)]; p.stroke([(0, -.92), (0, -.6)], .1); p.stroke([(0, .5), (0, .74)], .1); p.disc(0, .8, .15)
def pena(p):
    p.poly(*[(.36 * math.sin(t * math.pi) ** .6, -.5 + 1.42 * t) for t in np.linspace(0, 1, 20)], *[(-.3 * math.sin(t * math.pi) ** .6, -.5 + 1.42 * t) for t in np.linspace(1, 0, 20)]); p.stroke([(0, -.94), (0, .5)], .08, .02)
    [p.poly((s * .02, y), (s * .5, y + .3), (s * .5, y + .22), (s * .02, y - .06), fill=0) for y, s in ((-.3, 1), (.1, 1), (-.1, -1), (.34, -1))]
def espada(p): p.poly((0, .94), (.13, .7), (.11, -.34), (-.11, -.34), (-.13, .7)); p.poly((0, .94), (.13, .7), (.11, -.34), (0, -.34), fill=150); p.stroke([(-.34, -.38), (.34, -.38)], .13); p.stroke([(0, -.4), (0, -.82)], .13); p.disc(0, -.86, .1)
def lanternaPapel(p):
    p.disc(0, 0, .56); p.poly((-.3, .5), (.3, .5), (.3, .64), (-.3, .64)); p.poly((-.3, -.5), (.3, -.5), (.3, -.64), (-.3, -.64)); p.stroke([(0, .6), (0, .92)], .07); p.stroke([(0, -.6), (0, -.94)], .1, .04)
    [p.poly((-.6, y - .025), (.6, y - .025), (.6, y + .025), (-.6, y + .025), fill=0) for y in (-.3, -.1, .1, .3)]; q = Pen(); q.flame(0, -.26, .56, .15); p.im.paste(0, mask=q.im.filter(ImageFilter.MaxFilter(9))); p.im.paste(255, mask=q.im)
def estrela5(p): star(p, 0, -.04, 5, .92, .42); star(p, 0, -.04, 5, .5, .23, 90, 120); star(p, 0, -.04, 5, .3, .14)
def carpa(p):
    p.poly(*[(.34 * math.sin(t * math.pi) ** .8, .9 - 1.3 * t) for t in np.linspace(0, 1, 20)], *[(-.34 * math.sin(t * math.pi) ** .8, .9 - 1.3 * t) for t in np.linspace(1, 0, 20)]); p.poly((0, -.24), (.42, -.92), (.06, -.7), (-.06, -.7), (-.42, -.92))
    [p.poly((s * .26, .4), (s * .66, .14), (s * .3, .14)) for s in (-1, 1)]; [p.disc(s * .13, .62, .055, 0) for s in (-1, 1)]; [p.poly((-.2, y), (0, y - .1), (.2, y), (.2, y + .05), (0, y - .05), (-.2, y + .05), fill=0) for y in (.3, .08, -.12)]
LUTAS = "folha bobina pena espada lanternaPapel estrela5 carpa".split()

NAMES = """bala cometa pilar sol asas lancas trilha floco picos escudo cadeia passo chuva tridente contra garra fera rugido esfera mascara choque punhos estrelas luaCorte orbita prisma dominio santuario
flecha meteoro guerreiro raio feixe chama geada aura repulsao atracao vazio cortes""".split()
ARTES = ["Muralha", "Mare", "Queda", "Espelho", "Sombras", "Olhar", "Dreno", "CorteColossal", "ImpactoTerrestre", "CorteHorizontal", "CorteVertical", "Investida", "GolpeSupremo"]
MENUS = "festa cla arvore personagem menu loja mapa barco montaria ilha treino autoTreino autoFarm pvp graficos adm inicio girar rebirth correr esquiva defesa ki yen despertar fechar vida missao espirito seta certo".split()

# ---------------------------------------------------------------- moldura redonda dos golpes: 2 bytes por ponto (claridade e opacidade)
def aro(side=128, k=4):
    n = side * k; y, x = np.mgrid[0:n, 0:n] / n * 2 - 1 + 1 / n; r = np.hypot(x, y); a = np.arctan2(y, x)
    light = np.clip(.62 + .38 * (-y - x * .35), .2, 1) # luz de cima, da esquerda
    lum = np.zeros((n, n)); alpha = np.zeros((n, n))
    def band(r0, r1, value, op=1.): m = (r >= r0) & (r < r1); lum[m] = (value * np.ones((n, n)))[m]; alpha[m] = op
    band(0, .8, .10 + .10 * np.clip(1 - np.hypot(x, y + .3), 0, 1), .8); band(.78, .82, .04)
    bevel = np.clip(1 - np.abs(r - .885) / .062, 0, 1) ** .5; band(.82, .95, light * (.35 + .65 * bevel)); band(.95, .985, .05, .9)
    beads = (np.abs((a * 24 / np.pi) % 2 - 1) < .34) & (np.abs(r - .885) < .02); lum[beads] *= .42 # cordão gravado
    for q in range(4): # quatro garras em cruz
        ang = q * np.pi / 2; u, v = x * np.cos(ang) + y * np.sin(ang), -x * np.sin(ang) + y * np.cos(ang); d = np.abs(u - .885) / .115 + np.abs(v) / .13; m = d < 1; lum[m] = (np.where(v < 0, 1, .62) * (.55 + .45 * light))[m]; alpha[m] = 1; m = (d >= 1) & (d < 1.22) & (r > .8); lum[m] = .05; alpha[m] = np.maximum(alpha[m], .9)
    for q in range(4):
        ang = q * np.pi / 2 + np.pi / 4; d = np.hypot(x - .885 * np.cos(ang), y - .885 * np.sin(ang)); m = d < .06; lum[m] = 1; m = (d >= .06) & (d < .085); lum[m] = .06
    f = lambda m: np.asarray(Image.fromarray((m * 255).clip(0, 255).astype(np.uint8)).resize((side, side), Image.LANCZOS)); al = f(alpha); return np.dstack([(f(lum * alpha) / np.maximum(al, 1) * 255).clip(0, 255).astype(np.uint8), al])


def small(im): return np.asarray(im.resize((N, N), Image.LANCZOS), float)
def main():
    old = {n: f for n, f, _ in I.ICONS}; todo = [(n, globals()[n]) for n in NAMES] + [(n, old[n]) for n in ARTES] + [(n, globals()[n]) for n in MENUS + LUTAS]; tiles = []
    for n, f in todo:
        p = Pen(); f(p); a = small(p.im) / 255; g = small(p.im.filter(ImageFilter.GaussianBlur(4.5 * K))) / 255; tiles.append(((a.clip(0, 1) * 15).round().astype(np.uint8) << 4) | (np.clip(g * 1.35, 0, 1) * 15).round().astype(np.uint8))
    out = ROOT / "src/ReplicatedStorage/Modules/HudArt"; out.mkdir(exist_ok=True); per = 26
    for k in range(0, len(tiles), per):
        part = tiles[k:k + per]; names = ", ".join('"%s"' % n for n, _ in todo[k:k + per]); name = "Sinais%d" % (k // per + 1)
        (out / (name + ".luau")).write_text("--!strict\n-- %s (ModuleScript) — ReplicatedStorage > Modules > HudArt\n-- Sinais dos golpes e ícones dos menus (%dx%d), gerados por tools/hud/desenhar.py. Não edite à mão: quem lê é o módulo HudArte.\n\nreturn { Size = %d, Names = { %s }, Data = \"%s\" }\n" % (name, N, N, N, names, base64.b64encode(np.concatenate(part).tobytes()).decode())); print(name, len(part))
    ring = aro(); (out / "Aro.luau").write_text("--!strict\n-- Aro (ModuleScript) — ReplicatedStorage > Modules > HudArt\n-- Moldura redonda dos golpes, em cinza (o jogo pinta), gerada por tools/hud/desenhar.py. Não edite à mão.\n\nreturn { Size = %d, Data = \"%s\" }\n" % (len(ring), base64.b64encode(ring.tobytes()).decode()))
    if len(sys.argv) > 1:
        Image.merge("LA", [Image.fromarray(ring[..., i].copy()) for i in (0, 1)]).convert("RGBA").resize((512, 512), Image.LANCZOS).save(sys.argv[1].replace(".png", "_aro.png"))
        cols = 14; big = Image.new("L", (cols * 110, (len(tiles) + cols - 1) // cols * 110), 40)
        for i, t in enumerate(tiles): big.paste(Image.fromarray(np.maximum((t >> 4) * 17, (t & 15) * 5 + 20).astype(np.uint8)).resize((100, 100), Image.LANCZOS), (i % cols * 110 + 5, i // cols * 110 + 5))
        big.save(sys.argv[1])
if __name__ == "__main__": main()
