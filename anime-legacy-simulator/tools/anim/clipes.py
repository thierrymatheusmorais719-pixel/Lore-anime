"""As poses-chave de todas as animações R6 do jogador (desenho original deste jogo). Quem transforma isto em animação é o r6.py, no Blender.

Medidas em studs e graus, com o personagem olhando para a frente. Canais de cada chave:
  move  (direita, cima, frente)  deslocamento do quadril
  torso, head, ra, la  (X, Y, Z)  X+ = para trás no tronco e para cima/frente na cabeça e nos braços; Y+ = vira para a esquerda; Z = abre de lado
  rf, lf (direita, altura do chão, frente)  onde está a sola de cada pé: a perna é calculada, então o pé não escorrega nem entra no chão
  hips  graus que o quadril vira   spin  graus de cambalhota do corpo inteiro
Um canal que não aparece numa chave continua na curva entre as chaves vizinhas. `ease`: "LINEAR" ou "BEZIER" (padrão), daquela chave em diante.
"""
CLIPS = {}

def clip(name, time, loop, keys, note=""):
    CLIPS[name] = {"time": time, "loop": loop, "keys": keys, "note": note}

def mirrored(ch):
    f = {}
    for k, v in ch.items():
        if k == "ease": f[k] = v; continue
        if k in ("move", "rf", "lf"): v = (-v[0], v[1], v[2])
        elif k in ("hips",): v = -v
        elif k in ("torso", "head", "ra", "la"): v = (v[0], -v[1], -v[2])
        f[{"rf": "lf", "lf": "rf", "ra": "la", "la": "ra"}.get(k, k)] = v
    return f
def mirror(new, old, note=""):
    c = CLIPS[old]; clip(new, c["time"], c["loop"], [(t, mirrored(k)) for t, k in c["keys"]], note)

# ---------------------------------------------------------------- PARADO
A = dict(move=(.04, -.1, 0), torso=(-5, 24, 0), head=(5, -22, 0), ra=(-9, 0, 13), la=(15, -6, -12), rf=(.78, 0, -.5), lf=(-.56, 0, .42), hips=22, spin=0)
def K(base, **ch): return {**base, **ch}
clip("Idle", 2.6, True, [
    (0, A), (.24, K(A, move=(.07, -.2, 0), torso=(-7.5, 25.5, 1.2), head=(8, -23.5, -1), ra=(-12, 0, 15), la=(18.5, -6, -13.5))),
    (.5, K(A, move=(.03, -.05, .02), torso=(-2.6, 23, .3), head=(2.2, -21, 0), ra=(-6, 0, 18), la=(11, -6, -16.5))),
    (.76, K(A, move=(.0, -.12, .01), torso=(-4.6, 23.6, -.6), head=(5, -22, .8), ra=(-8, 0, 15), la=(13.5, -6, -13))), (1, A)], "base solta: em pé, um ombro à frente, peso na perna de trás, o peito enche e os braços vêm depois")
clip("IdleAjusta", 2.4, False, [
    (0, A), (.13, K(A, move=(.04, -.2, 0), torso=(-9, 10, 1), head=(9, -8, 2), ra=(26, -10, 10), la=(30, 14, -8))),
    (.27, K(A, move=(.04, -.06, 0), torso=(2, -8, 1), head=(3, 8, 5), ra=(84, 46, 0), la=(72, -34, -2))),
    (.42, K(A, move=(.04, -.09, 0), torso=(0, -6, 1), head=(1, 6, -5), ra=(80, 42, 0), la=(78, -40, -2))),
    (.56, K(A, move=(.03, -.02, .02), torso=(4, 16, 0), head=(-3, -15, 0), ra=(-26, 0, 28), la=(-18, 0, -28))),
    (.76, K(A, move=(.05, -.15, 0), torso=(-6, 25, 0), head=(7, -23, 0), ra=(-6, 0, 11), la=(18, -4, -10))), (1, A)], "junta os punhos, estala o pescoço e solta os ombros")
clip("IdlePeso", 2.8, False, [
    (0, A), (.18, K(A, move=(.26, -.12, 0), torso=(-3, 14, -5), head=(2, -34, 7), ra=(-4, 0, 17), la=(6, 0, -5))),
    (.44, K(A, move=(.28, -.09, 0), torso=(-2, 12, -5), head=(5, -44, 8), ra=(-2, 0, 18), la=(4, 0, -4))),
    (.62, K(A, move=(-.12, -.13, 0), torso=(-6, 22, 3), head=(4, 14, -3), ra=(-12, 0, 9), la=(12, 0, -15))),
    (.8, K(A, move=(-.1, -.09, 0), torso=(-5, 23, 3), head=(5, 18, -3), ra=(-10, 0, 10), la=(13, 0, -14))), (1, A)], "joga o peso no quadril e olha para os dois lados")
G = dict(move=(0, -.3, .03), torso=(-13, 38, 0), head=(12, -36, 0), ra=(58, 42, 4), la=(82, -4, -6), rf=(.92, 0, -.8), lf=(-.6, 0, .72), hips=34, spin=0)
clip("CombatIdle", .92, True, [
    (0, G), (.24, K(G, move=(.05, -.42, 0), torso=(-16, 39.5, 1.6), head=(15, -37.5, -1.4), ra=(53, 42, 6), la=(76, -4, -7))),
    (.52, K(G, move=(.0, -.2, .07), torso=(-11, 37, 0), head=(9.5, -35, 0), ra=(63, 42, 3), la=(87, -4, -5))),
    (.78, K(G, move=(-.05, -.31, .04), torso=(-13.5, 37.5, -1.2), head=(12, -35.5, 1), ra=(59, 42, 4), la=(83, -4, -6)))
    , (1, G)], "guarda de lutador: punhos altos, quicando na ponta dos pés")

# ---------------------------------------------------------------- LOCOMOÇÃO (o tempo é uma volta: dois passos)
def gait(contact, off, back, passing, reach, duty, side="r"):
    """caminho de um pé: contato -> apoio reto no chão (velocidade igual à do corpo) -> sai atrás -> passa -> estende"""
    x = .5 if side == "r" else -.5
    pts = [(0, (x, 0, contact), "LINEAR"), (duty, (x, 0, off), None), (duty + .13, (x, back[0], back[1]), None), (duty + .13 + (1 - duty - .13) * .45, (x * .8, passing[0], passing[1]), None), (.86, (x, reach[0], reach[1]), None)]
    return pts
def cycle(body, foot, extra=None):
    """junta o corpo (chaves de meia volta, espelhadas na outra metade) com os dois pés defasados em meia volta"""
    keys = {}
    for t, ch in body:
        keys.setdefault(round(t, 4), {}).update(ch); keys.setdefault(round(t + .5, 4), {}).update(mirrored(ch))
    for name, shift, s in (("rf", 0, 1), ("lf", .5, -1)):
        for t, p, e in foot:
            u = round((t + shift) % 1, 4); keys.setdefault(u, {})[name] = (p[0] * s, p[1], p[2])
            if e: keys[u].setdefault("ease", {})[name] = e
            if u == 0: keys.setdefault(1.0, {})[name] = (p[0] * s, p[1], p[2])
    keys.setdefault(1.0, {}).update({k: v for k, v in keys[0].items() if k != "ease"})
    return sorted(keys.items())
STRIDE = {}
def walk(name, stride, duty, reach, body, foot, note):
    STRIDE[name] = stride; clip(name, 1, True, cycle(body, foot), note)
# ANDAR (16 studs/s): trote solto. Contato > afunda > empurra > voo curto; o ombro contrário avança com a perna e os braços chegam um pouco depois do tronco
w = 10.2; d = .25; z = w * d / 2
walk("Walk", w, d, z, [
    (0, dict(move=(.0, -.24, .03), torso=(-10, -15, 1.5), head=(8, 13, -1), ra=(-36, 0, 12), la=(38, -14, -8), hips=11, spin=0)),
    (.1, dict(move=(.08, -.36, .02), torso=(-12.5, -13, 3.2), head=(11, 11, -2.4), ra=(-41, 0, 14), la=(44, -16, -8), hips=8)),
    (.24, dict(move=(.07, -.1, .04), torso=(-9, -4, 2.2), head=(7, 3, -1.6), ra=(-20, 0, 13), la=(20, -8, -10), hips=0)),
    (.37, dict(move=(.03, .04, .04), torso=(-8, 7, .4), head=(6, -6, -.4), ra=(15, 6, 11), la=(-14, 0, -12), hips=-7))],
    gait(z, -z, (.62, -1.75), (.62, .15), (.36, 1.5), d), "trote solto: ombros giram contra o quadril, corpo quica a cada passo")
# CORRER (26 studs/s): disparada de atleta. Tronco deitado, peito girando, braço da frente cruza o peito e o de trás abre; joelho alto e os dois pés no ar
w = 15; d = .17; z = w * d / 2
RUNFOOT = gait(z, -z, (1.15, -1.75), (1.0, .3), (.62, 1.8), d)
walk("Run", w, d, z, [
    (0, dict(move=(.02, -.3, .1), torso=(-25, -24, 3), head=(21, 21, -2), ra=(-62, -4, 20), la=(74, -34, -2), hips=16, spin=0)),
    (.09, dict(move=(.09, -.5, .08), torso=(-30, -20, 5), head=(27, 17, -4), ra=(-70, -4, 23), la=(82, -38, -2), hips=11)),
    (.21, dict(move=(.08, -.12, .14), torso=(-25, -7, 3.2), head=(21, 6, -2.4), ra=(-38, -2, 21), la=(42, -20, -6), hips=1)),
    (.35, dict(move=(.03, .12, .14), torso=(-21, 11, .6), head=(17, -10, -.4), ra=(20, 12, 14), la=(-16, 0, -16), hips=-10))],
    RUNFOOT, "disparada: peito gira, braços cortam o ar e o corpo voa entre um passo e outro")
walk("RunNinja", w, d, z, [
    (0, dict(move=(.02, -.4, .16), torso=(-40, -10, 3), head=(35, 9, -2), ra=(-52, 6, 13), la=(-40, -8, -19), hips=14, spin=0)),
    (.09, dict(move=(.08, -.6, .14), torso=(-45, -8, 5), head=(41, 7, -4), ra=(-57, 6, 16), la=(-35, -8, -23), hips=10)),
    (.21, dict(move=(.07, -.24, .2), torso=(-40, -2, 3), head=(35, 2, -2.4), ra=(-50, 6, 20), la=(-46, -8, -17), hips=1)),
    (.35, dict(move=(.03, -.02, .2), torso=(-36, 6, .6), head=(31, -5, -.4), ra=(-42, 6, 21), la=(-54, -8, -13), hips=-9))],
    RUNFOOT, "corrida ninja: corpo rente, braços soltos para trás batendo com o vento")
w = 7.4; d = .32; z = w * d / 2
walk("Back", w, d, z, [
    (0, dict(move=(.0, -.28, -.04), torso=(-3, 7, .6), head=(2, -7, 0), ra=(22, 0, 10), la=(-18, 0, -10), hips=6, spin=0)),
    (.1, dict(move=(.06, -.32, -.04), torso=(-2, 5, 1.6), head=(1, -5, -1), ra=(23, 0, 11), la=(-20, 0, -11), hips=4)),
    (.3, dict(move=(.06, -.12, -.04), torso=(-4, -2, 1), head=(3, 2, -.6), ra=(2, 0, 11), la=(3, 0, -11), hips=-2))],
    [(0, (.52, 0, -z), "LINEAR"), (d, (.52, 0, z), None), (d + .2, (.48, .34, .6), None), (d + .44, (.52, .32, -1.0), None)], "recuo na ponta dos pés")
# lateral: um pé abre, o outro alcança
w = 6.6; d = .28; z = w * d / 2
def side_keys():
    body = dict(move=(.05, -.3, 0), torso=(-7, 0, 5), head=(5, 0, -4), ra=(8, 0, 20), la=(12, 0, -16), hips=0, spin=0)
    k = {0: dict(body, rf=(.75 + z, 0, -.1), lf=(-.35, .22, .12), ease={"rf": "LINEAR"}),
         .14: dict(move=(.02, -.35, 0), torso=(-9, 0, 6.5), ra=(2, 0, 25), la=(17, 0, -11), lf=(-.05, .3, .14)),
         d: dict(rf=(.75 - z, 0, -.1), move=(.0, -.28, 0), torso=(-7, 0, 5)),
         .5: dict(move=(-.02, -.18, 0), torso=(-5, 0, 2.5), head=(4, 0, -2), ra=(12, 0, 14), la=(6, 0, -21), lf=(-.72 + z, 0, .12), rf=(.15, .28, -.1), ease={"lf": "LINEAR"}),
         .7: dict(rf=(1.0, .36, -.1), move=(.0, -.24, 0)),
         .5 + d: dict(lf=(-.72 - z, 0, .12), move=(.03, -.26, 0), torso=(-6, 0, 4))}
    k[1.0] = {a: b for a, b in k[0].items() if a != "ease"}
    return sorted(k.items())
STRIDE["SideR"] = w; clip("SideR", 1, True, side_keys(), "passo lateral curto"); mirror("SideL", "SideR"); STRIDE["SideL"] = w

clip("RunStart", .3, False, [
    (0, dict(move=(0, -.2, 0), torso=(-8, 16, 0), head=(7, -14, 0), ra=(-10, 0, 14), la=(14, 0, -12), rf=(.66, 0, -.5), lf=(-.56, 0, .42), hips=16, spin=0)),
    (.35, dict(move=(0, -.62, .06), torso=(-36, 18, -2), head=(32, -15, 2), ra=(40, 14, 10), la=(-52, 0, -22), rf=(.6, 0, -1.15), lf=(-.52, .5, 1.0), hips=14)),
    (1, dict(move=(0, -.2, .12), torso=(-25, -12, 1.5), head=(21, 11, -1), ra=(-46, 0, 18), la=(48, -22, -4), rf=(.5, .5, 1.5), lf=(-.5, .02, -1.35), hips=-4))], "afunda, enrola o corpo e explode no primeiro passo")
clip("WalkStop", .34, False, [
    (0, dict(move=(0, -.24, 0), torso=(-8, -8, 0), head=(6, 7, 0), ra=(-26, 0, 12), la=(26, 0, -12), rf=(.55, 0, .7), lf=(-.55, .12, -.8), hips=0, spin=0)),
    (.38, dict(move=(.02, -.34, -.08), torso=(3, 16, -1), head=(-1, -14, 0), ra=(14, 0, 20), la=(8, 0, -20), rf=(.74, 0, .05), lf=(-.6, .16, .2), hips=14)),
    (.7, dict(move=(.05, -.14, .02), torso=(-8, 25, .6), head=(8, -23, 0), ra=(-14, 0, 14), la=(19, -4, -12), rf=(.78, 0, -.46), lf=(-.56, 0, .42), hips=21)),
    (1, A)], "dois passinhos curtos, passa um pouco do ponto e assenta")
clip("RunStop", .52, False, [
    (0, dict(move=(0, -.5, 0), torso=(-26, 6, 0), head=(22, -5, 0), ra=(-40, 0, 26), la=(30, 0, -24), rf=(.55, 0, -.4), lf=(-.6, .1, .95), hips=0, spin=0)),
    (.2, dict(move=(0, -.86, -.34), torso=(20, 34, -6), head=(-14, -32, 4), ra=(24, 0, 62), la=(44, 0, -58), rf=(.95, 0, -.7), lf=(-.66, 0, 1.4), hips=32)),
    (.42, dict(move=(0, -.76, -.24), torso=(12, 33, -5), head=(-7, -31, 3), ra=(14, 0, 54), la=(34, 0, -50), rf=(.94, 0, -.72), lf=(-.66, 0, 1.2), hips=31)),
    (.7, dict(move=(.02, -.32, .08), torso=(-15, 27, 1), head=(14, -25, 0), ra=(-26, 0, 20), la=(26, -4, -16), rf=(.85, 0, -.6), lf=(-.6, 0, .6), hips=25)),
    (1, A)], "derrapa na perna da frente com o corpo jogado para trás, depois assenta")

# ---------------------------------------------------------------- AR
clip("Jump", .42, False, [
    (0, dict(move=(0, -.7, 0), torso=(-32, 8, 0), head=(26, -6, 0), ra=(-58, 0, 24), la=(-58, 0, -24), rf=(.55, 0, -.4), lf=(-.55, 0, .3), hips=0, spin=0)),
    (.2, dict(move=(0, .16, 0), torso=(12, 4, 0), head=(6, -2, 0), ra=(146, 0, 16), la=(124, 0, -22), rf=(.4, -.2, -.75), lf=(-.42, -.1, -.35))),
    (.52, dict(move=(0, .08, 0), torso=(-4, -16, -2), head=(10, 14, 1), ra=(70, 10, 34), la=(-44, 0, -40), rf=(.45, .15, -1.3), lf=(-.5, 1.25, 1.15), hips=-14)),
    (1, dict(move=(0, .05, 0), torso=(-12, -20, -2), head=(14, 18, 1), ra=(34, 8, 42), la=(-52, 0, -34), rf=(.5, .4, -1.45), lf=(-.5, 1.35, 1.05), hips=-16))], "mola: estica o corpo inteiro para cima e puxa um joelho")
R = CLIPS["Jump"]["keys"][-1][1]
clip("Rise", .8, True, [(0, R), (.5, K(R, torso=(-10, -20, -2), ra=(40, 8, 46), la=(-47, 0, -38), rf=(.5, .47, -1.4), lf=(-.5, 1.28, 1.08))), (1, R)], "subindo")
P = dict(move=(0, 0, 0), torso=(-16, -12, 0), head=(8, 10, 0), ra=(28, 0, 66), la=(-14, 0, -62), rf=(.6, .75, -.8), lf=(-.6, 1.3, .8), hips=-10, spin=0)
clip("Apex", .9, True, [(0, P), (.5, K(P, torso=(-18, -12, 1.5), ra=(33, 0, 71), la=(-19, 0, -67))), (1, P)], "ponto mais alto: corpo recolhido, braços abertos")
F = dict(move=(0, 0, 0), torso=(4, 14, 0), head=(-20, -12, 0), ra=(30, 0, 98), la=(12, 0, -106), rf=(.7, .5, -.85), lf=(-.62, .15, .5), hips=12, spin=0)
clip("Fall", .56, True, [(0, F), (.27, K(F, torso=(2.5, 14, 2), ra=(36, 0, 105), la=(6, 0, -98), lf=(-.62, .24, .42))), (.6, K(F, torso=(5.5, 14, -2), ra=(24, 0, 92), la=(18, 0, -113), rf=(.7, .6, -.75))), (1, F)], "caindo: o vento joga os braços para cima e as pernas procuram o chão")
D = dict(move=(0, 0, 0), torso=(-34, 0, 0), head=(18, 0, 0), ra=(-74, 0, 36), la=(-74, 0, -36), rf=(.6, .7, -1.35), lf=(-.6, .95, -1.1), hips=0, spin=0)
clip("FallFast", .36, True, [(0, D), (.3, K(D, ra=(-69, 0, 40), la=(-79, 0, -32), rf=(.62, .8, -1.3))), (.65, K(D, ra=(-79, 0, 32), la=(-69, 0, -40), lf=(-.62, .85, -1.15))), (1, D)], "mergulho com os braços para trás")
clip("LandSoft", .34, False, [
    (0, dict(move=(0, -.15, 0), torso=(-4, 8, 0), head=(-8, -6, 0), ra=(20, 0, 84), la=(16, 0, -88), rf=(.72, 0, -.5), lf=(-.66, 0, .42), hips=12, spin=0)),
    (.2, dict(move=(0, -.86, .04), torso=(-34, 14, 0), head=(27, -12, 0), ra=(-30, 0, 44), la=(-22, 0, -46), rf=(.86, 0, -.6), lf=(-.74, 0, .52), hips=16)),
    (.52, dict(move=(.02, .0, .02), torso=(1, 22, 0), head=(0, -20, 0), ra=(4, 0, 22), la=(22, 0, -20), rf=(.8, 0, -.52), lf=(-.6, 0, .44), hips=20)), (1, A)], "afunda, devolve e assenta")
clip("LandHard", .72, False, [
    (0, dict(move=(0, -.35, 0), torso=(-18, 0, 0), head=(4, 0, 0), ra=(20, 0, 74), la=(20, 0, -74), rf=(.8, 0, -.5), lf=(-.8, 0, .5), hips=0, spin=0)),
    (.12, dict(move=(0, -1.12, .1), torso=(-58, 20, 0), head=(44, -12, 0), ra=(66, 0, 10), la=(-68, 0, -46), rf=(.95, 0, -1.25), lf=(-.92, 0, .95), hips=14)),
    (.4, dict(move=(0, -1.04, .1), torso=(-52, 19, 0), head=(34, -12, 0), ra=(61, 0, 11), la=(-60, 0, -42), rf=(.95, 0, -1.25), lf=(-.92, 0, .95), hips=14)),
    (.74, dict(move=(0, -.46, .03), torso=(-22, 14, 0), head=(18, -12, 0), ra=(10, 0, 20), la=(-6, 0, -24), rf=(.82, 0, -.72), lf=(-.7, 0, .6), hips=11)), (1, A)], "um punho no chão e o outro braço para trás")
clip("AirJump", .52, False, [
    (0, dict(move=(0, -.1, 0), torso=(-18, 0, 0), head=(4, 0, 0), ra=(-40, 0, 30), la=(-40, 0, -30), rf=(.45, .2, -.4), lf=(-.45, .2, .2), hips=0, spin=0, ease={"spin": "BEZIER"})),
    (.2, dict(torso=(-40, 0, 0), head=(-22, 0, 0), ra=(56, 14, 6), la=(56, -14, -6), rf=(.4, 1.0, 1.0), lf=(-.4, 1.05, .85), spin=-70)),
    (.62, dict(torso=(-42, 0, 0), head=(-22, 0, 0), ra=(58, 14, 6), la=(58, -14, -6), rf=(.4, 1.0, 1.0), lf=(-.4, 1.05, .85), spin=-300)),
    (1, dict(move=(0, .02, 0), torso=(-9, -8, 0), head=(6, 6, 0), ra=(4, 0, 60), la=(-14, 0, -56), rf=(.55, .5, -1.0), lf=(-.55, .8, .75), hips=-8, spin=-360))], "cambalhota ninja")

# ---------------------------------------------------------------- ESQUIVAS
clip("DashF", .38, False, [
    (0, dict(move=(0, -.5, -.1), torso=(-20, 24, 0), head=(18, -20, 0), ra=(46, 10, 12), la=(-20, 0, -18), rf=(.6, 0, -.7), lf=(-.6, .1, .6), hips=16, spin=0)),
    (.16, dict(move=(0, -.82, .4), torso=(-68, -16, 3), head=(60, 12, -2), ra=(-74, 6, 26), la=(-60, -8, -20), rf=(.5, .3, -1.95), lf=(-.55, .75, 1.35), hips=-6)),
    (.6, dict(move=(0, -.74, .38), torso=(-63, -12, 2), head=(56, 9, -1), ra=(-66, 6, 30), la=(-70, -8, -26), rf=(.5, .5, -1.85), lf=(-.55, .55, 1.5), hips=-4)),
    (1, dict(move=(0, -.34, .06), torso=(-22, 12, 0), head=(18, -10, 0), ra=(-14, 0, 20), la=(10, 0, -18), rf=(.7, 0, -.7), lf=(-.62, 0, .75), hips=12))], "se lança como flecha, corpo rente ao chão")
clip("DashR", .36, False, [
    (0, dict(move=(-.05, -.4, 0), torso=(-14, 0, 8), head=(10, 0, -6), ra=(20, 0, 14), la=(24, 0, -18), rf=(.7, 0, -.1), lf=(-.7, 0, .1), hips=0, spin=0)),
    (.22, dict(move=(.3, -.72, .05), torso=(-22, -18, -34), head=(16, 16, 24), ra=(-22, 0, 74), la=(48, 0, -8), rf=(1.55, .3, .1), lf=(-1.0, .02, -.15), hips=-14)),
    (.58, dict(move=(.3, -.68, .05), torso=(-22, -20, -31), head=(16, 18, 22), ra=(-28, 0, 68), la=(54, 0, -4), rf=(1.5, .18, .1), lf=(-.85, .42, -.2), hips=-14)),
    (1, dict(move=(.02, -.4, 0), torso=(-16, 4, 3), head=(12, -4, -2), ra=(20, 0, 20), la=(36, 0, -12), rf=(.85, 0, -.3), lf=(-.7, 0, .3), hips=6))], "esquiva baixa de lado"); mirror("DashL", "DashR")
clip("DashB", .4, False, [
    (0, dict(move=(0, -.42, .05), torso=(-24, 8, 0), head=(18, -6, 0), ra=(16, 0, 16), la=(26, 0, -14), rf=(.6, 0, -.4), lf=(-.6, 0, .6), hips=8, spin=0)),
    (.22, dict(move=(0, -.2, -.2), torso=(24, 16, 0), head=(-20, -14, 0), ra=(78, 0, 18), la=(98, 0, -14), rf=(.55, .32, .95), lf=(-.6, .78, 1.6), hips=10)),
    (.55, dict(move=(0, -.28, -.18), torso=(16, 18, 0), head=(-13, -16, 0), ra=(66, 0, 22), la=(88, 0, -16), rf=(.6, .06, -.35), lf=(-.6, .5, 1.45), hips=12)),
    (1, dict(move=(0, -.42, 0), torso=(-17, 26, 0), head=(14, -24, 0), ra=(40, 6, 12), la=(66, -6, -6), rf=(.88, 0, -.75), lf=(-.62, 0, .68), hips=22))], "salta para trás sem largar a guarda")

# ---------------------------------------------------------------- DEFESA E DANO
B = dict(move=(0, -.42, -.06), torso=(-10, 20, 0), head=(14, -17, 0), ra=(112, 34, 6), la=(104, -40, -6), rf=(.85, 0, -.78), lf=(-.66, 0, .66), hips=20, spin=0)
clip("BlockIn", .16, False, [(0, K(G, move=(0, -.3, 0))), (.6, K(B, move=(0, -.5, -.12), torso=(-3, 21, 0), ra=(122, 38, 6), la=(114, -44, -6))), (1, B)], "ergue os dois braços")
clip("Block", 1.6, True, [(0, B), (.5, K(B, move=(0, -.45, -.07), torso=(-11.4, 20.6, 0), ra=(110, 34, 7), la=(106, -40, -7))), (1, B)], "guarda fechada")
clip("BlockOut", .24, False, [(0, B), (.4, K(G, torso=(-15, 24, 0), ra=(64, 4, 22), la=(70, -4, -22))), (1, G)], "abre a guarda")
clip("BlockHit", .24, False, [(0, B), (.2, K(B, move=(0, -.5, -.3), torso=(9, 22, 3), head=(-2, -18, 0), ra=(124, 40, 10), la=(116, -46, -10))), (1, B)], "o golpe empurra a guarda")
clip("Parry", .42, False, [
    (0, B), (.16, K(G, move=(0, -.44, .14), torso=(-10, -42, 0), head=(8, 38, 0), ra=(94, -36, 34), la=(-22, 0, -26), hips=-8)),
    (.5, K(G, move=(0, -.42, .12), torso=(-9, -36, 0), head=(8, 33, 0), ra=(88, -32, 40), la=(-18, 0, -24), hips=-6)), (1, G)], "varre o golpe para fora")
H = K(G, hips=16)
clip("HurtLight", .28, False, [(0, H), (.22, K(H, move=(0, -.4, -.12), torso=(6, 12, 5), head=(-12, -12, -8), ra=(30, 0, 24), la=(44, 0, -22))), (1, H)], "leve: a cabeça e o peito cedem")
clip("HurtMedium", .46, False, [
    (0, H), (.16, K(H, move=(0, -.46, -.3), torso=(26, -14, 9), head=(-28, 10, -14), ra=(14, 0, 62), la=(28, 0, -66), rf=(.85, 0, -1.05), lf=(-.62, .12, .85))),
    (.5, K(H, move=(0, -.58, -.12), torso=(-20, 6, 4), head=(-10, -4, -6), ra=(4, 0, 34), la=(20, 0, -36), rf=(.9, 0, -1.0), lf=(-.62, 0, .55))), (1, H)], "médio: joga o tronco para trás e recupera")
clip("HurtBack", .4, False, [
    (0, H), (.18, K(H, move=(0, -.48, .28), torso=(-40, 8, -5), head=(30, -6, 8), ra=(-38, 0, 48), la=(-30, 0, -50), rf=(.8, 0, -.7), lf=(-.62, 0, 1.0))), (1, H)], "pelas costas: dobra para a frente")

# ---------------------------------------------------------------- SEQUÊNCIA DE GOLPES (acerto em ~32% do tempo, como no servidor)
# cada golpe: enrola para o lado contrário (15%), estoura no acerto (28%), passa do ponto e segura a pose para o olho ler (até 50%), volta para a guarda
clip("Punch1", .42, False, [
    (0, K(G, torso=(-14, 20, 0), head=(13, -18, 0))),
    (.13, K(G, move=(0, -.5, -.18), torso=(-4, 58, 3), head=(4, -54, -2), la=(26, 6, -34), ra=(66, 46, 2), rf=(.9, 0, -.95), lf=(-.6, .16, .5), hips=42)),
    (.28, K(G, move=(.02, -.6, .62), torso=(-26, -44, -3), head=(23, 41, 2), la=(112, 40, 0), ra=(18, 0, 34), rf=(.8, .12, -1.35), lf=(-.55, 0, 1.45), hips=-16)),
    (.36, K(G, move=(.02, -.62, .7), torso=(-28, -52, -4), head=(25, 48, 3), la=(115, 48, 0), ra=(10, 0, 38), rf=(.8, .14, -1.35), lf=(-.55, 0, 1.45), hips=-20)),
    (.52, K(G, move=(.02, -.58, .66), torso=(-26, -47, -3), head=(23, 43, 2), la=(110, 43, 0), ra=(16, 0, 34), rf=(.8, .1, -1.32), lf=(-.55, 0, 1.45), hips=-17)), (1, G)], "direto de esquerda com o ombro inteiro atrás")
clip("Punch2", .42, False, [
    (0, K(G, torso=(-20, -26, 0), head=(18, 24, 0), la=(84, 26, -2), ra=(26, 0, 26))),
    (.13, K(G, move=(.08, -.52, -.05), torso=(-10, -62, 6), head=(9, 57, -4), ra=(-30, -10, 62), la=(76, 30, -4), rf=(.9, 0, -.9), lf=(-.6, 0, .9), hips=-24)),
    (.28, K(G, move=(-.05, -.6, .74), torso=(-27, 66, 8), head=(23, -60, -5), ra=(104, -44, 14), la=(-26, 0, -50), rf=(.7, .1, -1.15), lf=(-.6, 0, 1.5), hips=44)),
    (.36, K(G, move=(-.06, -.62, .8), torso=(-28, 80, 9), head=(24, -72, -6), ra=(108, -40, 10), la=(-34, 0, -54), rf=(.68, .14, -1.1), lf=(-.6, 0, 1.5), hips=52)),
    (.52, K(G, move=(-.05, -.58, .74), torso=(-26, 72, 8), head=(22, -65, -5), ra=(103, -40, 12), la=(-28, 0, -50), rf=(.7, .1, -1.1), lf=(-.6, 0, 1.5), hips=47)), (1, G)], "cruzado de direita: o quadril puxa e o braço chega por último")
clip("Punch3", .42, False, [
    (0, K(G, torso=(-18, 48, 0), ra=(30, 0, 24), hips=34)),
    (.12, K(G, move=(-.05, -.76, -.05), torso=(-30, 82, -8), head=(24, -70, 0), ra=(52, 0, 14), la=(-20, 0, -66), hips=48)),
    (.27, K(G, move=(.05, -.12, .3), torso=(34, -66, -20), head=(-14, 58, 9), ra=(-48, 0, 62), la=(62, 26, -80), rf=(.8, 0, -.6), lf=(.05, 2.25, 2.0), hips=-58)),
    (.36, K(G, move=(.05, -.1, .32), torso=(36, -78, -21), head=(-15, 68, 9), ra=(-56, 0, 58), la=(56, 30, -86), rf=(.8, 0, -.6), lf=(.42, 2.2, 1.9), hips=-68)),
    (.52, K(G, move=(.05, -.14, .3), torso=(31, -76, -19), head=(-11, 66, 8), ra=(-52, 0, 56), la=(60, 32, -78), rf=(.8, 0, -.6), lf=(.5, 1.95, 1.8), hips=-66)), (1, G)], "gira e chuta alto, com o corpo caindo para trás")
clip("Punch4", .46, False, [
    (0, K(G, torso=(-24, 4, 0), head=(20, -4, 0))),
    (.13, K(G, move=(.05, -1.02, .02), torso=(-44, -52, 6), head=(42, 44, -4), ra=(-46, 0, 40), la=(58, 20, -14), rf=(.95, 0, -1.0), lf=(-.75, 0, .85), hips=-20)),
    (.26, K(G, move=(-.02, .42, .36), torso=(20, 44, 7), head=(8, -36, -3), ra=(168, 10, 4), la=(-44, 0, -52), rf=(.5, .1, -1.15), lf=(-.5, 1.4, 1.1), hips=28)),
    (.35, K(G, move=(-.02, .62, .38), torso=(28, 58, 8), head=(4, -48, -3), ra=(184, 6, 2), la=(-58, 0, -48), rf=(.5, .3, -1.3), lf=(-.5, 1.6, 1.0), hips=34)),
    (.54, K(G, move=(-.02, .5, .36), torso=(22, 54, 7), head=(8, -45, -3), ra=(180, 6, 3), la=(-54, 0, -46), rf=(.5, .34, -1.2), lf=(-.5, 1.4, .9), hips=32)), (1, G)], "afunda até o chão e sobe com o gancho, tirando os pés do chão")

# ---------------------------------------------------------------- ÁGUA, ESCADA E ASSENTO
from nado import NADO # Swim, SwimIdle e Dive
for _n, (_t, _loop, _note, _keys) in NADO.items(): clip(_n, _t, _loop, _keys, _note)
C0 = dict(move=(0, -.1, 0), torso=(-6, 0, 3), head=(16, 0, 0), ra=(166, 0, 6), la=(104, 0, -8), rf=(.5, .1, .55), lf=(-.5, .85, .8), hips=0, spin=0)
clip("Climb", .8, True, [(0, C0), (.5, mirrored(C0)), (1, C0)], "sobe mão após mão")
Q = dict(move=(0, 0, 0), torso=(-3, 0, 0), head=(3, 0, 0), ra=(38, 0, 4), la=(38, 0, -4), rf=(.55, 1.85, 1.9), lf=(-.55, 1.85, 1.9), hips=0, spin=0)
clip("Sit", 3, True, [(0, Q), (.5, K(Q, torso=(-4.4, 0, 0), ra=(39.5, 0, 4.6), la=(39.5, 0, -4.6))), (1, Q)], "sentado")
Q2 = K(Q, torso=(-13, 0, 0), head=(11, 0, 0), ra=(56, -8, 6), la=(56, 8, -6), rf=(1.45, .75, .85), lf=(-1.45, .75, .85))
clip("Ride", 1.4, True, [(0, Q2), (.5, K(Q2, move=(0, .06, 0), torso=(-15.5, 0, 0), ra=(59, -8, 7), la=(59, 8, -7))), (1, Q2)], "montado, segurando as rédeas")
