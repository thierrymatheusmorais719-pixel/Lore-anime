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
A = dict(move=(0, -.36, .02), torso=(-15, 20, 0), head=(12, -19, 0), ra=(-20, 0, 17), la=(17, -8, -13), rf=(.86, 0, -.66), lf=(-.68, 0, .58), hips=18, spin=0)
def K(base, **ch): return {**base, **ch}
clip("Idle", 3.0, True, [
    (0, A), (.27, K(A, move=(.05, -.42, .01), torso=(-17.4, 21.2, .8), head=(14.6, -20.4, -.8), ra=(-23.5, 0, 19), la=(20.5, -8, -14.6))),
    (.54, K(A, move=(.02, -.31, .04), torso=(-12.6, 18.8, .2), head=(9.4, -18, 0), ra=(-16.5, 0, 20.4), la=(13.6, -8, -16))),
    (.8, K(A, move=(-.03, -.35, .02), torso=(-14.2, 19.6, -.6), head=(11.2, -19, .7), ra=(-18.6, 0, 17.6), la=(15.8, -8, -13.4))), (1, A)], "base ninja: joelhos dobrados, um ombro à frente, respira fundo")
clip("IdleAjusta", 2.6, False, [
    (0, A), (.2, K(A, move=(.05, -.26, 0), torso=(-13, 8, 1), head=(12, -4, 3), ra=(34, -18, 6), la=(38, 20, -4))),
    (.34, K(A, move=(.05, -.25, 0), torso=(-12, 3, 1), head=(-6, 2, 4), ra=(62, 34, 2), la=(58, -30, -2))),
    (.5, K(A, move=(.05, -.24, 0), torso=(-11, 5, 1), head=(-4, 0, 3), ra=(57, 30, 2), la=(64, -34, -2))),
    (.72, K(A, torso=(-6, 14, 0), head=(9, -14, -2), ra=(-20, 0, 22), la=(-4, 0, -20))), (1, A)], "ajeita os punhos na frente do peito")
clip("IdlePeso", 3.0, False, [
    (0, A), (.22, K(A, move=(.24, -.24, 0), torso=(-7, 18, -4), head=(4, -30, 6), ra=(-6, 0, 18), la=(4, 0, -7))),
    (.5, K(A, move=(.26, -.22, 0), torso=(-6, 17, -4), head=(7, -34, 7), ra=(-4, 0, 19), la=(3, 0, -7))),
    (.68, K(A, move=(-.05, -.23, 0), torso=(-10, 8, 2), head=(5, 16, -3), ra=(-13, 0, 12), la=(12, 0, -14))), (1, A)], "troca o peso de perna e olha de lado")
G = dict(move=(0, -.5, .08), torso=(-23, 34, 0), head=(20, -32, 0), ra=(52, 12, 9), la=(84, -10, -4), rf=(1.0, 0, -.98), lf=(-.7, 0, .86), hips=30, spin=0)
clip("CombatIdle", 1.24, True, [
    (0, G), (.26, K(G, move=(.06, -.58, .04), torso=(-25.5, 36, 1.4), head=(22.4, -34, -1.2), ra=(47, 12, 11), la=(89, -10, -5))),
    (.5, K(G, move=(.02, -.45, .13), torso=(-21.4, 33, 0), head=(18.5, -31, 0), ra=(57, 12, 8), la=(80, -10, -3))),
    (.76, K(G, move=(-.06, -.57, .06), torso=(-25, 35, -1.4), head=(21.8, -33, 1.2), ra=(49, 12, 10), la=(87, -10, -5))), (1, G)], "guarda baixa e larga, pronta para avançar")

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
# ANDAR: ereto e firme. O corpo desce no contato e sobe na passagem; o ombro e o braço acompanham a perna do outro lado, com um pequeno atraso
w = 8.4; d = .3; z = w * d / 2
walk("Walk", w, d, z, [
    (0, dict(move=(.0, -.3, .02), torso=(-8, -10, .5), head=(6, 9, -.5), ra=(-31, 0, 9), la=(29, 0, -11), hips=8, spin=0)),
    (.09, dict(move=(.07, -.35, .02), torso=(-10, -8, 1.8), head=(8.5, 7, -1.4), ra=(-34, 0, 10), la=(33, 0, -12), hips=6)),
    (.25, dict(move=(.08, -.12, .03), torso=(-7.5, 0, 1.6), head=(5.5, 0, -1.2), ra=(-6, 0, 11), la=(4, 0, -10), hips=0)),
    (.37, dict(move=(.04, -.04, .03), torso=(-6.5, 6, .4), head=(4.5, -5.5, -.3), ra=(17, 0, 11), la=(-17, 0, -9), hips=-5))],
    gait(z, -z, (.55, -1.62), (.42, .0), (.34, 1.36), d), "andar firme: corpo ereto, passada longa, braços soltos balançando ao contrário das pernas")
w = 12.6; d = .2; z = w * d / 2
walk("Run", w, d, z, [
    (0, dict(move=(.02, -.42, .12), torso=(-34, -7, 1.4), head=(29, 6, -1), ra=(-46, 6, 15), la=(-34, -6, -17), hips=10, spin=0)),
    (.09, dict(move=(.06, -.5, .12), torso=(-37, -5, 2.4), head=(32, 4, -1.8), ra=(-48, 6, 17), la=(-31, -6, -15), hips=7)),
    (.25, dict(move=(.05, -.2, .14), torso=(-33, 0, 1.4), head=(28, 0, -1), ra=(-41, 6, 16), la=(-38, -6, -16), hips=0)),
    (.37, dict(move=(.02, -.1, .14), torso=(-31, 5, .2), head=(26.5, -4, 0), ra=(-36, 6, 15), la=(-44, -6, -15), hips=-6))],
    gait(z, -z, (.95, -1.7), (.55, .1), (.5, 1.6), d), "corrida ninja: tronco inclinado, braços soltos para trás, joelho alto e passada longa")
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
    (0, dict(move=(0, -.36, 0), torso=(-15, 14, 0), head=(13, -13, 0), ra=(-14, 0, 14), la=(14, 0, -12), rf=(.66, 0, -.7), lf=(-.6, 0, .56), hips=14, spin=0)),
    (.35, dict(move=(0, -.46, .1), torso=(-27, 10, -1), head=(24, -9, 1), ra=(12, 0, 13), la=(-18, 0, -14), rf=(.58, 0, -1.15), lf=(-.52, .3, .9), hips=8)),
    (1, dict(move=(0, -.26, .12), torso=(-22, -6, .5), head=(18, 5, 0), ra=(-32, 0, 11), la=(18, 0, -12), rf=(.5, .34, 1.36), lf=(-.5, .02, -1.3), hips=-4))], "inclina, empurra o chão e já sai no passo")
clip("WalkStop", .36, False, [
    (0, dict(move=(0, -.3, 0), torso=(-7, -8, 0), head=(5, 7, 0), ra=(-26, 0, 11), la=(24, 0, -12), rf=(.55, 0, .7), lf=(-.55, .12, -.8), hips=0, spin=0)),
    (.4, dict(move=(0, -.4, -.04), torso=(-3, 6, 0), head=(3, -6, 0), ra=(6, 0, 15), la=(6, 0, -15), rf=(.72, 0, .2), lf=(-.62, .16, .1), hips=8)),
    (1, A)], "dois passinhos curtos e o corpo assenta")
clip("RunStop", .5, False, [
    (0, dict(move=(0, -.6, 0), torso=(-40, 4, 0), head=(35, -4, 0), ra=(-40, 0, 26), la=(-40, 0, -26), rf=(.55, 0, -.4), lf=(-.6, .1, .95), hips=0, spin=0)),
    (.24, dict(move=(0, -.9, -.26), torso=(13, 28, -5), head=(-8, -26, 3), ra=(30, 0, 48), la=(18, 0, -60), rf=(.95, 0, -.8), lf=(-.66, 0, 1.28), hips=28)),
    (.55, dict(move=(0, -.62, .05), torso=(-25, 26, 0), head=(21, -24, 0), ra=(-30, 0, 28), la=(22, -6, -24), rf=(.9, 0, -.74), lf=(-.68, 0, .78), hips=24)),
    (1, A)], "derrapa na perna da frente, o braço abre e o corpo assenta na base")

# ---------------------------------------------------------------- AR
clip("Jump", .42, False, [
    (0, dict(move=(0, -.62, 0), torso=(-30, 6, 0), head=(26, -4, 0), ra=(-54, 0, 22), la=(-54, 0, -22), rf=(.55, 0, -.4), lf=(-.55, 0, .3), hips=0, spin=0)),
    (.26, dict(move=(0, .05, 0), torso=(7, 2, 0), head=(12, 0, 0), ra=(108, 0, 24), la=(92, 0, -30), rf=(.45, -.12, -.55), lf=(-.45, .1, -.1))),
    (.6, dict(move=(0, .05, 0), torso=(-9, -12, 0), head=(16, 10, 0), ra=(38, 0, 40), la=(-34, 0, -34), rf=(.5, .35, -1.25), lf=(-.5, .85, .95), hips=-10)),
    (1, dict(move=(0, .05, 0), torso=(-14, -14, 0), head=(16, 12, 0), ra=(-26, 0, 34), la=(-46, 0, -30), rf=(.5, .5, -1.4), lf=(-.5, 1.0, .85), hips=-12))], "agacha, impulsiona com os braços e recolhe um joelho")
R = CLIPS["Jump"]["keys"][-1][1]
clip("Rise", .8, True, [(0, R), (.5, K(R, torso=(-12, -14, 0), ra=(-22, 0, 37), la=(-42, 0, -33), rf=(.5, .55, -1.35), lf=(-.5, .95, .88))), (1, R)], "subindo")
P = dict(move=(0, 0, 0), torso=(-8, -6, 0), head=(3, 5, 0), ra=(6, 0, 62), la=(-8, 0, -58), rf=(.6, .5, -.95), lf=(-.6, .75, .7), hips=-6, spin=0)
clip("Apex", .9, True, [(0, P), (.5, K(P, torso=(-10, -6, 1), ra=(10, 0, 66), la=(-12, 0, -62))), (1, P)], "ponto mais alto, solto")
F = dict(move=(0, 0, 0), torso=(-16, 8, 0), head=(-4, -7, 0), ra=(-26, 0, 74), la=(18, 0, -78), rf=(.62, .25, -.75), lf=(-.62, .6, .62), hips=8, spin=0)
clip("Fall", .7, True, [(0, F), (.27, K(F, torso=(-17.5, 8, 1.5), ra=(-20, 0, 79), la=(13, 0, -73), lf=(-.62, .52, .56))), (.6, K(F, torso=(-15, 8, -1.5), ra=(-30, 0, 70), la=(23, 0, -82), rf=(.62, .33, -.68))), (1, F)], "caindo, braços no equilíbrio")
D = dict(move=(0, 0, 0), torso=(-34, 0, 0), head=(18, 0, 0), ra=(-74, 0, 36), la=(-74, 0, -36), rf=(.6, .7, -1.35), lf=(-.6, .95, -1.1), hips=0, spin=0)
clip("FallFast", .36, True, [(0, D), (.3, K(D, ra=(-69, 0, 40), la=(-79, 0, -32), rf=(.62, .8, -1.3))), (.65, K(D, ra=(-79, 0, 32), la=(-69, 0, -40), lf=(-.62, .85, -1.15))), (1, D)], "mergulho com os braços para trás")
clip("LandSoft", .3, False, [
    (0, dict(move=(0, -.2, 0), torso=(-12, 4, 0), head=(2, 0, 0), ra=(4, 0, 58), la=(12, 0, -58), rf=(.7, 0, -.4), lf=(-.7, 0, .4), hips=6, spin=0)),
    (.24, dict(move=(0, -.66, .04), torso=(-28, 8, 0), head=(20, -6, 0), ra=(-34, 0, 36), la=(-28, 0, -38), rf=(.82, 0, -.6), lf=(-.78, 0, .52), hips=8)),
    (.6, dict(move=(0, -.24, 0), torso=(-9, 11, 0), head=(6, -9, 0), ra=(4, 0, 20), la=(16, 0, -18), rf=(.74, 0, -.52), lf=(-.64, 0, .44), hips=9)), (1, A)], "amortece e levanta")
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
    (0, dict(move=(0, -.35, -.05), torso=(-16, 10, 0), head=(14, -8, 0), ra=(20, 0, 14), la=(10, 0, -14), rf=(.6, 0, -.6), lf=(-.6, 0, .5), hips=10, spin=0)),
    (.2, dict(move=(0, -.74, .3), torso=(-66, 14, 0), head=(56, -10, 0), ra=(-58, 10, 22), la=(-66, -10, -14), rf=(.5, .52, -1.75), lf=(-.55, .32, 1.35), hips=8)),
    (.6, dict(move=(0, -.7, .3), torso=(-63, 10, 0), head=(54, -8, 0), ra=(-64, 10, 18), la=(-58, -10, -20), rf=(.5, .62, -1.72), lf=(-.55, .2, 1.4), hips=8)),
    (1, dict(move=(0, -.36, .04), torso=(-24, 10, 0), head=(20, -8, 0), ra=(-18, 0, 18), la=(-6, 0, -18), rf=(.7, 0, -.7), lf=(-.62, 0, .75), hips=10))], "corpo rente ao chão")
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
# estilo ninja: entra baixo, com o corpo todo atrás do golpe, e a mão que não bate voa para trás
clip("Punch1", .42, False, [
    (0, K(G, torso=(-18, -14, 0), head=(16, 12, 0), la=(-20, 0, -14), ra=(82, 6, 6))),
    (.12, K(G, move=(0, -.72, -.08), torso=(-26, 46, 0), head=(24, -43, 0), la=(-52, 0, -24), ra=(70, 10, 10), hips=34)),
    (.3, K(G, move=(0, -.82, .72), torso=(-40, -46, 0), head=(35, 42, 0), la=(128, 40, -2), ra=(-48, 0, 30), rf=(.85, .06, -1.3), lf=(-.62, 0, 1.62), hips=-14)),
    (.5, K(G, move=(0, -.8, .68), torso=(-39, -42, 0), head=(34, 38, 0), la=(126, 37, -2), ra=(-46, 0, 30), rf=(.85, .04, -1.3), lf=(-.62, 0, 1.62), hips=-12)), (1, G)], "avança rente ao chão e fura com a esquerda")
clip("Punch2", .42, False, [
    (0, K(G, torso=(-32, -36, 0), head=(28, 32, 0), la=(100, 24, -2), ra=(-40, 0, 26))),
    (.12, K(G, move=(.06, -.62, .1), torso=(-24, -54, 4), head=(21, 49, 0), ra=(-64, 0, 38), la=(84, 14, -4), hips=-18)),
    (.31, K(G, move=(-.04, -.78, .8), torso=(-42, 62, 4), head=(37, -56, 0), ra=(132, -52, 2), la=(-54, 0, -32), rf=(.6, .1, -1.15), lf=(-.6, 0, 1.6), hips=38)),
    (.5, K(G, move=(-.04, -.76, .76), torso=(-41, 58, 4), head=(36, -52, 0), ra=(129, -48, 2), la=(-50, 0, -32), rf=(.6, .06, -1.15), lf=(-.6, 0, 1.6), hips=36)), (1, G)], "gancho girado de direita, com o quadril inteiro")
clip("Punch3", .42, False, [
    (0, K(G, torso=(-28, 40, 0), ra=(20, 0, 26), hips=30)),
    (.11, K(G, move=(-.05, -.86, -.05), torso=(-46, 72, -8), head=(38, -60, 0), ra=(40, 0, 12), la=(-40, 0, -62), hips=40)),
    (.27, K(G, move=(.05, -.22, .3), torso=(32, -68, -18), head=(-10, 58, 8), ra=(-50, 0, 58), la=(70, 30, -76), rf=(.8, 0, -.6), lf=(.05, 2.15, 2.0), hips=-58)),
    (.5, K(G, move=(.05, -.25, .28), torso=(28, -74, -18), head=(-7, 62, 8), ra=(-54, 0, 54), la=(66, 34, -70), rf=(.8, 0, -.6), lf=(.42, 1.95, 1.86), hips=-64)), (1, G)], "agacha, gira e chuta na altura do rosto")
clip("Punch4", .46, False, [
    (0, K(G, torso=(-32, 10, 0), head=(27, -9, 0))),
    (.11, K(G, move=(0, -.95, .05), torso=(-54, -38, 0), head=(52, 30, 0), ra=(-72, 0, 30), la=(-50, 0, -30), rf=(.95, 0, -1.05), lf=(-.75, 0, .85), hips=-12)),
    (.26, K(G, move=(0, .5, .34), torso=(24, 40, 5), head=(6, -32, 0), ra=(180, 0, 2), la=(-56, 0, -44), rf=(.5, .3, -1.05), lf=(-.5, 1.5, 1.1), hips=26)),
    (.52, K(G, move=(0, .44, .34), torso=(20, 48, 5), head=(9, -40, 0), ra=(184, 0, 4), la=(-60, 0, -48), rf=(.5, .34, -1.15), lf=(-.5, 1.3, .9), hips=28)), (1, G)], "mola o corpo e sobe com o punho, tirando os pés do chão")

# ---------------------------------------------------------------- ÁGUA, ESCADA E ASSENTO
from nado import NADO # Swim, SwimIdle e Dive
for _n, (_t, _loop, _note, _keys) in NADO.items(): clip(_n, _t, _loop, _keys, _note)
C0 = dict(move=(0, -.1, 0), torso=(-6, 0, 3), head=(16, 0, 0), ra=(166, 0, 6), la=(104, 0, -8), rf=(.5, .1, .55), lf=(-.5, .85, .8), hips=0, spin=0)
clip("Climb", .8, True, [(0, C0), (.5, mirrored(C0)), (1, C0)], "sobe mão após mão")
Q = dict(move=(0, 0, 0), torso=(-3, 0, 0), head=(3, 0, 0), ra=(38, 0, 4), la=(38, 0, -4), rf=(.55, 1.85, 1.9), lf=(-.55, 1.85, 1.9), hips=0, spin=0)
clip("Sit", 3, True, [(0, Q), (.5, K(Q, torso=(-4.4, 0, 0), ra=(39.5, 0, 4.6), la=(39.5, 0, -4.6))), (1, Q)], "sentado")
Q2 = K(Q, torso=(-13, 0, 0), head=(11, 0, 0), ra=(56, -8, 6), la=(56, 8, -6), rf=(1.45, .75, .85), lf=(-1.45, .75, .85))
clip("Ride", 1.4, True, [(0, Q2), (.5, K(Q2, move=(0, .06, 0), torso=(-15.5, 0, 0), ra=(59, -8, 7), la=(59, 8, -7))), (1, Q2)], "montado, segurando as rédeas")
