"""As cinco skins originais do Anime Legacy Simulator. Nomes das malhas: <Membro>, <Membro>__Detalhe ou
<Membro>__Detalhe_Neon_RRGGBB (o EnemyRig do jogo prende cada detalhe no membro e liga o material Neon)."""
import math, random
from mathutils import Vector
from kit import Skin, face

HC = Vector((0, 0, 1.62))  # centro da cabeça
HR = Vector((.66, .62, .70))
ARM_X = 1.29
LEG_X = .47
SIDES = (("Right", -1), ("Left", 1))  # a direita do personagem fica em -X


def sph(az, el, k=1.0):
    """ponto na cabeça: az 0 = frente (-Y), 90 = lado esquerdo dele (+X), 180 = nuca"""
    a, e = math.radians(az), math.radians(el)
    c, z = math.cos(e), math.sin(e)
    q = (abs(c) ** 2.7 + abs(z) ** 2.7) ** (-1 / 2.7)  # superelipse: acompanha o topo mais cheio da cabeça
    return HC + Vector((math.sin(a) * c * HR.x, -math.cos(a) * c * HR.y, z * HR.z)) * k * q


def grow_head(s, k):
    """cabeça maior (proporção de anime), a partir da base do pescoço"""
    for n, m in s.meshes.items():
        if n.startswith("Head"):
            m["v"] = [(x * k, y * k, .93 + (z - .93) * k) for x, y, z in m["v"]]
    return s


def head(s, skin):
    s.loft("Head", [(-.72, .10, .08, 0, -.12), (-.69, .22, .20, 0, -.10), (-.60, .345, .36, 0, -.06), (-.44, .475, .48, 0, -.02), (-.22, .575, .555),
                    (.02, .62, .59), (.26, .625, .60), (.46, .57, .56), (.60, .43, .43), (.68, .24, .24), (.70, .05, .05)],
           skin, at=HC, segs=40, n=2.35, face_uv=HC)
    for _, x in SIDES:
        s.ball("Head", HC + Vector((x * .63, .04, -.06)), (.075, .12, .17), skin, segs=10, rows=6)
    s.loft("Head", [(-.95, .24, .23, 0, .05), (-.55, .22, .22, 0, .04)], skin, at=HC, segs=16)


def scalp(s, spec, front=.30, k=1.07):
    """calota que cobre o topo e a nuca, por baixo das mechas"""
    rows, seg = 12, 28
    V, F, U = [], [], []
    for r in range(rows + 1):
        for i in range(seg):
            az = 360 * i / seg
            c = (1 + math.cos(math.radians(az))) / 2  # 1 na frente, 0 na nuca
            low = -48 + c ** 1.3 * (48 + math.degrees(math.asin(front)) + 12)
            el = low + (89 - low) * r / rows
            V.append(sph(az, el, k))
    for r in range(rows):
        for i in range(seg):
            j = (i + 1) % seg
            F.append((r * seg + i, r * seg + j, (r + 1) * seg + j, (r + 1) * seg + i))
            U.append([s.uv(spec, .15)] * 4)
    s.add("Head__Cabelo", V, F, U)


def spike(s, az, el, L, w, spec, lift=.5, side=0, th=.10, droop=0, k=.98, name="Head__Cabelo"):
    b = sph(az, el, k)
    out = (b - HC).normalized()
    a = math.radians(az)
    lat = Vector((math.cos(a), math.sin(a), 0)) * side
    d = (out + Vector((0, 0, lift)) + lat).normalized()
    tip = b + d * L + Vector((0, 0, -droop))
    mid = b + (out * .75 + d * .35) * L * .5
    s.lock(name, [b - out * .06, mid, tip], w, th, spec, out)


def fall(s, az, el, end_az, end_el, w, spec, k=1.2, k2=1.12, th=.07, curl=0, name="Head__Cabelo"):
    """mecha que escorre pela cabeça (franja, laterais)"""
    b = sph(az, el, .98)
    m = sph((az + end_az) / 2, (el + end_el) / 2 + 14, k)
    t = sph(end_az, end_el, k2) + Vector((0, -curl, 0))
    s.lock(name, [b, m, t], w, th, spec, (m - HC).normalized())


def arm(s, side, x, skin, sleeve=None, sleeve_to=-.05, glove=None, bulk=1.0, cuff=None):
    N, at = f"{side} Arm", (ARM_X * x, 0, 0)
    b = bulk
    s.loft(N, [(-.62, .165 * b, .175 * b), (-.42, .205 * b, .215 * b), (-.18, .255 * b, .265 * b), (.02, .235 * b, .25 * b), (.12, .24 * b, .25 * b), (.36, .29 * b, .30 * b),
               (.62, .335 * b, .345 * b), (.80, .31 * b, .32 * b), (.93, .19 * b, .2 * b), (.96, .05, .05)], skin, at=at, segs=20, n=2.2)
    if sleeve:
        s.loft(N, [(sleeve_to, .325 * b, .335 * b), (sleeve_to + .04, .335 * b, .345 * b), (.3, .355 * b, .365 * b), (.62, .385 * b, .395 * b), (.84, .345 * b, .355 * b), (.97, .2 * b, .21 * b), (1.0, .05, .05)],
               sleeve, at=at, segs=22, n=2.3)
        if cuff:
            s.loft(N, [(sleeve_to - .06, .325 * b, .335 * b), (sleeve_to - .04, .355 * b, .365 * b), (sleeve_to + .07, .36 * b, .37 * b), (sleeve_to + .09, .33 * b, .34 * b)], cuff, at=at, segs=22)
    h = glove or skin
    if glove:
        s.loft(N, [(-.66, .19 * b, .2 * b), (-.62, .21 * b, .22 * b), (-.34, .265 * b, .275 * b), (-.30, .285 * b, .295 * b), (-.24, .285 * b, .295 * b), (-.22, .24 * b, .25 * b)], glove, at=at, segs=20)
    # mão fechada: palma, 4 dedos dobrados e polegar
    c = Vector((ARM_X * x, -.01, -.79))
    s.loft(N, [(-.17, .10 * b, .165 * b), (-.12, .135 * b, .20 * b), (.05, .14 * b, .205 * b), (.17, .115 * b, .15 * b), (.21, .08, .10)], h, at=c, segs=16, n=3)
    for i in range(4):
        y = -.15 + i * .1
        p = c + Vector((x * .06, y * b, -.02))
        s.path(N, [p + Vector((x * .06, 0, .03)), p + Vector((x * .13, 0, -.2)), p + Vector((-x * .14, 0, -.2)), p + Vector((-x * .17, 0, .02))],
               lambda t: (.052 * b, .055 * b), h, out=(0, 1, 0), segs=8, steps=8, n=2.4)
    s.path(N, [c + Vector((-x * .05, -.17, .12)), c + Vector((-x * .13, -.27, .0)), c + Vector((-x * .15, -.14, -.09))], lambda t: (.058 * b, .058 * b), h, out=(1, 0, 0), segs=8, steps=7)


def leg(s, side, x, pants, shoe, sole, baggy=1.0, wrap=None, boot=None):
    N, at = f"{side} Leg", (LEG_X * x, 0, 0)
    g = baggy
    s.loft(N, [(-2.66, .20, .21), (-2.62, .27 * g, .28 * g), (-2.48, .315 * g, .325 * g), (-2.2, .315 * g, .33 * g), (-1.95, .315 * g, .335 * g), (-1.8, .335 * g, .35 * g), (-1.5, .385 * g, .40 * g),
               (-1.2, .42, .43 * g), (-1.0, .41, .43), (-.86, .30, .36)], pants, at=at, segs=22, n=2.4)
    # dobras da calça
    for z, w in ((-2.45, .30), (-1.88, .335)):
        s.loft(N, [(z - .05, w * g, (w + .01) * g), (z, (w + .035) * g, (w + .045) * g), (z + .05, w * g, (w + .01) * g)], pants, at=at, segs=22, n=2.4)
    if wrap:
        for i in range(6):
            z = -2.62 + i * .085
            s.loft(N, [(z - .045, .265, .275), (z, .30, .31), (z + .045, .265, .275)], wrap, at=(at[0], 0, 0), segs=20)
    if boot:
        s.loft(N, [(-2.75, .27, .29), (-2.6, .285, .30), (-2.3, .33 * g, .345 * g), (-2.12, .36 * g, .375 * g), (-2.06, .385 * g, .40 * g), (-1.99, .385 * g, .40 * g), (-1.97, .33 * g, .345 * g)], boot, at=at, segs=22)
        shoe = boot
    # tênis/bota: sola, gáspea arredondada e biqueira
    s.loft(N, [(-3.0, .27, .46, 0, -.13), (-2.985, .295, .485, 0, -.13), (-2.89, .30, .49, 0, -.13), (-2.875, .28, .465, 0, -.13)], sole, at=at, segs=28, n=2.7)
    s.loft(N, [(-2.885, .275, .455, 0, -.13), (-2.80, .28, .45, 0, -.12), (-2.70, .265, .37, 0, -.06), (-2.60, .245, .28, 0, .0), (-2.50, .245, .26, 0, .02), (-2.47, .20, .21, 0, .02)], shoe, at=at, segs=28, n=2.5)
    if not boot:
        for i in range(3):
            y = -.36 + i * .1
            s.path(N, [(at[0] - .13, y, -2.735 + i * .065), (at[0], y - .05, -2.67 + i * .07), (at[0] + .13, y, -2.735 + i * .065)], lambda t: (.026, .02), sole, out=(0, 0, 1), steps=6)


def torso(s, spec, waist=.60, chest=.92, hips=.70, pants=None):
    if pants:
        s.loft("Torso", [(-1.10, .32, .32), (-1.06, hips * .95, .42), (-.88, hips + .085, .465), (-.66, hips + .04, .435), (-.60, hips - .06, .36)], pants, segs=36, n=2.6)
    s.loft("Torso", [(-1.08, .30, .30), (-1.04, hips * .9, .40), (-.88, hips + .06, .44), (-.62, hips, .40), (-.32, waist, .36), (.0, waist + .10, .40), (.34, chest - .04, .47, 0, -.02),
                     (.62, chest, .46), (.82, chest - .06, .40), (.95, .62, .32), (1.02, .30, .26, 0, .03)], spec, segs=36, n=2.6)


def belt(s, spec, buckle, z=-.62, w=.74, d=.45, h=.09):
    s.loft("Torso", [(z - h, w, d), (z - h * .8, w + .03, d + .03), (z + h * .8, w + .03, d + .03), (z + h, w, d)], spec, segs=36, n=2.6)
    if buckle:
        s.box("Torso", (0, -d - .05, z), (.14, .05, h * 1.25), buckle, U=(1, 0, 0), V=(0, 1, 0))


def jacket(s, spec, trim, bottom=-.75, open_deg=26, flare=.0, collar=True, chest=.92, hips=.76, inner=.045, segs=34, fat=0):
    """casaco aberto na frente (arco que deixa livre a frente do peito)"""
    arc = (270 + open_deg, 630 - open_deg)
    rows = [(bottom, hips + .10 + flare, .50 + flare, 0, flare * .3), (-.6 if bottom < -.65 else bottom + .1, hips + .06, .475), (-.3, .70, .44), (0, .78, .475), (.34, chest + .04, .545, 0, -.02), (.62, chest + .07, .53), (.84, chest - .02, .46), (.98, .62, .37), (1.06, .40, .33, 0, .02)]
    rows = [(q[0], q[1] + fat, q[2] + fat) + tuple(q[3:]) for q in rows]
    s.loft("Torso__Casaco", rows, spec, segs=segs, n=2.6, arc=arc, thick=inner)
    for e in (arc[0], arc[1] - 360):  # debrum nas bordas da frente
        pts = []
        for r in rows:
            t = math.radians(e)
            x = math.copysign(abs(math.cos(t)) ** (2 / 2.6), math.cos(t)) * r[1]
            y = math.copysign(abs(math.sin(t)) ** (2 / 2.6), math.sin(t)) * r[2] + (r[4] if len(r) > 4 else 0)
            pts.append(Vector((x, y - .01, r[0])))
        for a, b in zip(pts, pts[1:]):
            s.path("Torso__Casaco", [a, b], lambda t: (.045, .03), trim, out=(0, -1, 0), steps=2, segs=8)
    r = rows[0]
    s.loft("Torso__Casaco", [(bottom - .03, r[1] - .02, r[2] - .02, 0, r[4]), (bottom - .02, r[1] + .025, r[2] + .025, 0, r[4]), (bottom + .07, r[1] + .02, r[2] + .02, 0, r[4]), (bottom + .08, r[1] - .02, r[2] - .02, 0, r[4])], trim, segs=segs, n=2.6, arc=arc, thick=.05)
    if collar:
        s.loft("Torso__Casaco", [(.90, .47, .36, 0, .04), (1.04, .43, .38, 0, .05), (1.20, .50, .46, 0, .06), (1.24, .53, .49, 0, .06)], trim, segs=segs, n=2.3, arc=(270 + 40, 630 - 40), thick=.05)


def bolt(s, mesh, pts, w, spec, out):
    """raio em zigue-zague"""
    for a, b in zip(pts, pts[1:]):
        s.path(mesh, [a, b], lambda t: (w * (1 - .35 * t), .02), spec, out=out, steps=2, segs=6)


def sword(s, mesh, hilt, d, L, blade, grip, guard, sheath=None, w=.07):
    """hilt = ponta do cabo; d = direção da lâmina"""
    d = Vector(d).normalized()
    h = Vector(hilt)
    side = d.cross(Vector((0, 1, 0))).normalized()
    s.path(mesh, [h, h + d * .62], lambda t: (.06, .06), grip, out=(0, 1, 0), segs=10, steps=3)
    for i in range(6):
        c = h + d * (.06 + i * .1)
        s.path(mesh, [c, c + d * .045], lambda t: (.072, .072), guard, out=(0, 1, 0), segs=8, steps=3)
    g = h + d * .65
    s.box(mesh, g, (.17, .12, .03), guard, U=side, V=Vector((0, 1, 0)))
    curve = side * -.12
    s.path(mesh, [g, g + d * L * .5 + curve, g + d * L], (lambda t: (w * 1.25, .062)) if sheath else (lambda t: (w * (1 if t < .85 else (1 - t) / .15 + .02), .018)),
           sheath or blade, out=(0, 1, 0), segs=10 if sheath else 6, steps=14)


# ============================================================================ HERÓI — raio violeta
def heroi():
    s = Skin("Heroi")
    skin, hair, tip = "#f2c39c", ("#17131f", "#2b2338"), ("#1c1528", "#a04dff")
    s.face = face(skin, iris=("#4a16b0", "#c58aff"), brow="#17131f", mouth="sorriso")
    head(s, skin); scalp(s, "#17131f")
    r = random.Random(4)
    for az, el, L, w, li, si in ((180, 78, .85, .25, .9, .1), (0, 72, .80, .24, 1.0, .25), (60, 62, .85, .25, .7, .2), (-60, 62, .85, .25, .7, -.2), (120, 58, .80, .25, .5, .2), (-120, 58, .80, .25, .5, -.2),
                                 (180, 45, .80, .26, .25, 0), (90, 30, .62, .23, .25, .5), (-90, 30, .62, .23, .25, -.5), (140, 22, .68, .24, -.05, .1), (-140, 22, .68, .24, -.05, -.1), (180, 12, .62, .24, -.3, 0),
                                 (150, -12, .5, .2, -.6, 0), (-150, -12, .5, .2, -.6, 0), (180, -22, .45, .2, -.8, 0), (105, 2, .45, .18, -.3, .4), (-105, 2, .45, .18, -.3, -.4), (30, 70, .7, .2, .9, .5), (-30, 66, .75, .22, .8, -.4)):
        spike(s, az, el, L, w * 1.3, tip if r.random() < .55 else hair, lift=li, side=si, th=.14)
    for lay, (el, L) in enumerate(((64, .62), (40, .60), (14, .55), (-10, .46))):  # segunda camada: enche a nuca
        for i, az in enumerate(range(100, 270, 28)):
            spike(s, az + 12 * (lay % 2), el, L + r.uniform(-.05, .12), .27, tip if (i + lay) % 3 == 0 else hair, lift=.35 - lay * .28, side=r.uniform(-.15, .15), th=.12)
    for az, ea, ee, w in ((-14, -34, 8, .16), (4, -8, 2, .17), (18, 14, 10, .15), (34, 38, 6, .15), (-32, -56, 4, .15), (52, 66, -8, .13), (-52, -72, -14, .13)):
        fall(s, az, 58, ea, ee, w, tip if az in (4, 34) else hair, k=1.27, k2=1.2, curl=.03)
    white, black, vio = ("#d9d9e6", "#ffffff"), ("#16141f", "#2a2636"), ("#7a2be0", "#b36bff")
    torso(s, white, pants=("#2a2838", "#3a3750"))
    s.loft("Torso", [(.95, .29, .27, 0, .03), (1.0, .32, .30, 0, .03), (1.08, .27, .26, 0, .03)], vio, segs=20)
    jacket(s, black, vio, bottom=-.52, open_deg=30)
    belt(s, "#3a2a22", "#e8c04a", z=-.72)
    # bolsos, raio nas costas (Neon) e colar
    for x in (-1, 1):
        s.box("Torso__Casaco", (x * .55, -.50, -.12), (.15, .03, .13), vio, U=(1, -.25 * x, 0), V=(.25 * x, 1, 0))
    bolt(s, "Torso__Raio_Neon_B45CFF", [(.22, .56, .72), (-.12, .575, .28), (.12, .57, .22), (-.20, .53, -.34)], .10, vio, (0, 1, 0))
    s.path("Torso", [(-.24, -.24, 1.0), (-.12, -.56, .62), (.12, -.56, .62), (.24, -.24, 1.0)], lambda t: (.018, .018), "#e8c04a", out=(0, -1, 0), steps=14)
    s.box("Torso__Pingente_Neon_B45CFF", (0, -.53, .66), (.055, .03, .075), vio, U=(1, 0, 1), V=(0, 1, 0))
    for side, x in SIDES:
        arm(s, side, x, skin, black, -.02, glove=black, cuff=vio)
        s.loft(f"{side} Arm__Faixa_Neon_B45CFF", [(.40, .355, .365), (.41, .378, .388), (.46, .382, .392), (.47, .36, .37)], vio, at=(ARM_X * x, 0, 0), segs=22, n=2.3)
        leg(s, side, x, ("#2a2838", "#3a3750"), ("#ececf4", "#ffffff"), vio, baggy=.98)
        for sx in (-1, 1):
            bolt(s, f"{side} Leg", [(x * LEG_X + sx * .285, -.02, -2.62), (x * LEG_X + sx * .29, -.16, -2.72), (x * LEG_X + sx * .29, -.10, -2.76), (x * LEG_X + sx * .29, -.28, -2.85)], .04, vio, (sx, 0, 0))
    return s


# ============================================================================ BANDIDO — sucateiro da vila
def bandido():
    s = Skin("Bandido")
    skin, hair, h2 = "#d69a6c", ("#3a1d12", "#7a3d1e"), ("#4a2516", "#b0602c")
    s.face = face(skin, iris=("#5a3208", "#e0a030"), brow="#2a140c", mood="bravo", mouth="dentes", scar=True)
    head(s, skin); scalp(s, "#3a1d12")
    r = random.Random(9)
    for az in range(0, 360, 36):
        spike(s, az, 58 + r.uniform(-5, 5), .62 + r.uniform(0, .2), .22, h2 if r.random() < .5 else hair, lift=.7, side=r.uniform(-.4, .4))
    for az in list(range(75, 290, 24)):
        spike(s, az, 26, .5 + r.uniform(0, .18), .2, hair if r.random() < .5 else h2, lift=-.1, side=r.uniform(-.3, .3))
    for az in range(110, 260, 26):
        spike(s, az, -8, .45, .18, hair, lift=-.6, side=r.uniform(-.2, .2))
    spike(s, 0, 84, .8, .24, h2, lift=1.2)
    for az, ea in ((-22, -34), (0, 8), (24, 40)):
        spike(s, az, 52, .5, .17, h2, lift=.45, side=(ea - az) / 40)
    # faixa vermelha com nó e pontas
    red = ("#a3161c", "#e23a30")
    s.loft("Head__Faixa", [(.20, .635, .615), (.21, .675, .655), (.37, .67, .65), (.38, .62, .60)], red, at=HC, segs=36, n=2.35)
    s.ball("Head__Faixa", HC + Vector((0, .69, .28)), (.10, .08, .09), red, segs=10, rows=6)
    for x in (-1, 1):
        s.path("Head__Faixa", [HC + Vector((x * .03, .70, .27)), HC + Vector((x * .25, 1.05, .25)), HC + Vector((x * .28, 1.15, -.35)), HC + Vector((x * .5, 1.3, -.6))], lambda t: (.09 + .05 * t, .018), red, out=(0, 1, 0), steps=12)
    torso(s, skin, waist=.64, pants=("#4d4a3a", "#77725a"))
    # faixas no abdômen
    for i in range(7):
        z = -.62 + i * .11
        w, d = (.70, .41) if i < 2 else (.66 + .012 * i, .38 + .008 * i)
        tilt = .02 * (-1) ** i
        s.loft("Torso", [(z - .06, w, d), (z, w + .035, d + .035, 0, tilt), (z + .06, w, d)], ("#cfc3a8", "#efe6cf"), segs=32, n=2.6)
    vest = ("#4b3524", "#7a5836")
    jacket(s, vest, ("#c9b48c", "#e6d6b2"), bottom=-.42, open_deg=42, collar=False)
    s.loft("Torso__Casaco", [(.84, .60, .43, 0, .03), (.98, .60, .47, 0, .04), (1.10, .50, .42, 0, .05), (1.12, .38, .34, 0, .05)], ("#b8a27a", "#e6d6b2"), segs=30, n=2.2, arc=(270 + 34, 630 - 34), thick=.07)
    for i, (x, z) in enumerate(((.55, .3), (-.6, -.05))):  # remendos
        s.box("Torso__Casaco", (x, -.52 if i == 0 else -.50, z), (.13, .03, .12), red if i else "#5a7a4a", U=(1, -.2 * (1 if x > 0 else -1), .15), V=(.2 * (1 if x > 0 else -1), 1, 0))
    belt(s, red, None, z=-.72, h=.13)
    s.path("Torso", [(.42, -.46, -.70), (.52, -.60, -.95), (.46, -.52, -1.45)], lambda t: (.10 + .05 * t, .03), red, out=(0, -1, 0), steps=8)
    s.path("Torso", [(.36, -.47, -.72), (.28, -.62, -.95), (.24, -.56, -1.25)], lambda t: (.08 + .04 * t, .03), red, out=(0, -1, 0), steps=8)
    # correia no peito e porrete com pregos nas costas
    s.path("Torso__Porrete", [(-.62, -.30, .92), (-.45, -.72, .35), (.5, -.66, -.1), (.66, -.36, -.52)], lambda t: (.075, .025), "#2e1f16", out=(0, -1, 0), steps=16)
    wood = ("#5d3b22", "#94643a")
    a, b = Vector((.62, .66, -.95)), Vector((-.78, .74, 1.42))
    s.path("Torso__Porrete", [a, b], lambda t: (.075 + .15 * t ** 1.6 if t < .97 else .16, .075 + .15 * t ** 1.6 if t < .97 else .16), wood, out=(0, 1, 0), segs=12, steps=14)
    dd = (b - a).normalized()
    u = dd.cross(Vector((0, 1, 0))).normalized()
    for i in range(4):
        c = a + dd * (1.55 + i * .32)
        s.path("Torso__Porrete", [c - dd * .035, c + dd * .035], lambda t: (.20 + i * .012, .20 + i * .012), "#6d7078", out=(0, 1, 0), segs=14, steps=3) if i % 2 == 0 else None
        for k in range(5):
            an = k * 72 + i * 36
            dr = u * math.cos(math.radians(an)) + Vector((0, 1, 0)) * math.sin(math.radians(an))
            s.path("Torso__Porrete", [c + dr * .1, c + dr * .36], lambda t: (.04 * (1 - t) + .003, .04 * (1 - t) + .003), "#b9bcc6", out=dd, segs=6, steps=4)
    for side, x in SIDES:
        arm(s, side, x, skin, bulk=1.1)
        for i in range(6):
            z = -.56 + i * .085
            w = .20 + i * .013
            s.loft(f"{side} Arm", [(z - .045, w, w), (z, w + .035, w + .04, 0, .01 * (-1) ** i), (z + .045, w, w)], ("#cfc3a8", "#efe6cf"), at=(ARM_X * x, 0, 0), segs=18)
        leg(s, side, x, ("#4d4a3a", "#77725a"), ("#3a2a1e", "#5a4230"), "#241a14", baggy=1.08, wrap=("#cfc3a8", "#efe6cf"))
    # ombreira de sucata (só no ombro direito)
    for i in range(3):
        s.loft("Right Arm__Ombreira", [(.86 - i * .19, .42, .43), (.88 - i * .19, .455 + i * .012, .465 + i * .012), (1.0 - i * .19, .42 - .10 * (i == 0), .43 - .10 * (i == 0)), (1.08 - i * .19, .32 - .2 * (i == 0), .33 - .2 * (i == 0))], ("#5a5f6b", "#9aa2b0"), at=(-ARM_X - .02, 0, .02), segs=22)
    s.path("Right Arm__Ombreira", [(-ARM_X - .1, 0, 1.0), (-ARM_X - .28, 0, 1.36)], lambda t: (.09 * (1 - t) + .004, .09 * (1 - t) + .004), "#c4c8d2", out=(0, 1, 0), segs=8, steps=4)
    return s


# ============================================================================ NINJA RENEGADO — lua carmesim
def ninja():
    s = Skin("NinjaRenegado")
    skin, hair, h2 = "#ecc4a4", ("#1a1030", "#3a2570"), ("#22143c", "#6a48c8")
    s.face = face(skin, iris=("#8a0a2a", "#ff4a68"), brow="#1a1030", mood="bravo", mask="#20243a", blush=False)
    head(s, skin); scalp(s, "#1a1030")
    # franja longa de um lado e rabo de cavalo alto
    for az, ea, ee, w in ((10, 34, -12, .20), (-6, 12, 4, .17), (24, 56, -30, .19), (44, 74, -42, .17), (-24, -28, 12, .15), (-40, -60, -12, .15), (-58, -78, -36, .15), (66, 90, -44, .16), (-76, -94, -40, .16)):
        fall(s, az, 62, ea, ee, w, h2 if az in (10, 44, -40) else hair, k=1.25, k2=1.17, curl=.02)
    for az in range(100, 270, 20):
        fall(s, az, 50, az, -34, .19, hair if az % 40 else h2, k=1.16, k2=1.1)
    knot = HC + Vector((0, .50, .62))
    for i in range(3):
        s.path("Head__Cabelo", [knot + Vector((0, -.03 + i * .07, i * .05)), knot + Vector((0, .02 + i * .07, .04 + i * .05))], lambda t: (.16, .16), ("#c01838", "#ff4a5e"), out=(1, 0, 0), segs=14, steps=3)
    r = random.Random(3)
    for i in range(13):
        a = r.uniform(-1, 1)
        t = knot + Vector((a * .75, 1.05 + r.uniform(-.1, .35), -.55 - r.uniform(0, 1.0)))
        s.lock("Head__Cabelo", [knot + Vector((a * .06, .12, .1)), knot + Vector((a * .35, .75, .75)), knot + Vector((a * .6, 1.15, .1)), t], .15, .06, h2 if i % 3 == 0 else hair, (a * .4, .6, .7), steps=12)
    navy, steel, crim = ("#1b1e30", "#30354f"), ("#5b6480", "#a8b2cc"), ("#8e0f2c", "#e02a48")
    torso(s, navy, waist=.56)
    # colete com placas e malha em X
    s.loft("Torso", [(-.28, .60, .38), (-.26, .645, .42), (.0, .73, .455), (.34, .92, .53, 0, -.02), (.60, .95, .51), (.70, .88, .47), (.72, .80, .42)], ("#262a42", "#3c4364"), segs=36, n=2.6)
    for i, (z, w, y) in enumerate(((.46, .30, -.575), (.18, .26, -.545), (-.08, .21, -.49))):
        for x in (-1, 1):
            s.box("Torso", (x * w * .95, y + .03, z), (w * .78, .045, .115), steel, U=(1, .22 * x, 0), V=(-.22 * x, 1, 0))
    for x in (-1, 1):
        s.path("Torso", [(x * .62, .1, .95), (x * .66, -.5, .92), (x * .5, -.62, .5)], lambda t: (.07, .03), crim, out=(0, -1, .4), steps=10)
    belt(s, crim, steel, z=-.66, w=.73, h=.10)
    # saia de tecido lateral
    for a0, a1 in ((285, 345), (195, 255), (60, 120)):
        s.loft("Torso__Saia", [(-1.62, .93, .62), (-1.3, .92, .56), (-.95, .92, .51), (-.66, .77, .46)], navy, segs=10, n=2.5, arc=(a0, a1), thick=.04)
        s.loft("Torso__Saia", [(-1.66, .935, .625), (-1.64, .955, .645), (-1.56, .95, .64), (-1.54, .92, .61)], crim, segs=10, n=2.5, arc=(a0, a1), thick=.05)
    # cachecol volumoso com duas pontas ao vento
    for i, (z, w) in enumerate(((.92, .50), (1.04, .46), (1.15, .42))):
        s.loft("Torso__Cachecol", [(z - .10, w - .06, w - .10, 0, .02), (z - .06, w + .05, w + .0, 0, .01), (z + .03, w + .06, w + .01, .01, 0), (z + .10, w - .05, w - .09, 0, .02)], crim, segs=30, n=2.1)
    for k, (x, l) in enumerate(((.28, 2.0), (-.05, 2.35))):
        s.path("Torso__Cachecol", [(x, .42, 1.02), (x + .45, 1.1, 1.25), (x + .35, 1.5, .35), (x + .9, l, .1), (x + .75, l + .35, -.35)], lambda t: (.15 + .09 * t, .022), crim, out=(0, .3, 1), steps=20)
    # duas katanas cruzadas nas costas
    for x in (-1, 1):
        sword(s, "Torso__Katanas", (x * .98, .58 + .1 * (x > 0), 1.62), (-x * .62, 0, -1), 2.0, "#dfe6f5", "#1a1626", "#d9b45a", sheath=("#15131f", "#2c2740"))
    for side, x in SIDES:
        arm(s, side, x, skin, navy, -.12, glove=navy)
        for i in range(3):  # braçadeira de placas
            s.box(f"{side} Arm", (x * (ARM_X + .24), 0, -.52 + i * .14), (.045, .16 + .02 * i, .06), steel, U=(1, 0, .25 * x), V=(0, 1, 0))
        for i in range(3):
            z = .92 - i * .17
            s.loft(f"{side} Arm__Ombreira", [(z - .11, .385 + i * .012, .395 + i * .012), (z - .09, .43 + i * .012, .44 + i * .012), (z + .02, .40 - .06 * (i == 0), .41 - .06 * (i == 0)), (z + .10, .30 - .14 * (i == 0), .31 - .14 * (i == 0))], steel if i % 2 == 0 else crim, at=(ARM_X * x, 0, .02), segs=22)
        leg(s, side, x, navy, ("#15131f", "#2a2638"), "#0e0c14", baggy=.96, wrap=("#4a5070", "#7a83a8"))
        s.box(f"{side} Leg", (LEG_X * x, -.41, -1.86), (.17, .05, .17), steel)
    return s


# ============================================================================ CAPITÃO ESPIRITUAL — maré celeste
def capitao():
    s = Skin("CapitaoEspiritual")
    skin, hair, h2 = "#f6d6bd", ("#7fb4e8", "#e8f6ff"), ("#5a94d8", "#c4e6ff")
    s.face = face(skin, iris=("#0a6a9a", "#5cf0ff"), brow="#5f8fc4", mood="calmo", mouth="linha", lash="#1c2a4a",
                  marks=[([(.30, -.13), (.33, -.22), (.30, -.31)], "#2ab8e0", .016), ([(.38, -.11), (.41, -.19), (.39, -.27)], "#2ab8e0", .013)])
    head(s, skin); scalp(s, "#86b8e8")
    for az, ea, ee, w in ((-4, -30, 2, .19), (-20, -50, -12, .18), (6, 20, 12, .17), (22, 46, -6, .18), (-40, -68, -34, .17), (42, 66, -32, .17)):
        fall(s, az, 66, ea, ee, w, hair if az % 4 else h2, k=1.27, k2=1.2, curl=.03)
    # cabelo comprido, em camadas, até as costas
    r = random.Random(7)
    for lay, (el, ln, y) in enumerate(((58, 2.0, .46), (40, 1.75, .40), (20, 1.4, .34))):
        for i, az in enumerate(range(74, 290, 18)):
            b = sph(az, el, 1.0)
            o = (b - HC).normalized()
            fr = abs(az - 180) / 106
            L = ln * (1 - .30 * fr) + r.uniform(-.12, .12)
            e = Vector((b.x * 1.35 + r.uniform(-.08, .08), max(b.y, .1) * .7 + y + .25 * (1 - fr), HC.z - L))
            s.lock("Head__Cabelo", [b, b + o * .45 + Vector((0, .05, 0)), Vector((e.x * 1.05, e.y + .02, HC.z - L * .55)), e], .19, .06, h2 if (i + lay) % 3 == 0 else hair, (o.x, o.y + .3, .2), steps=12)
    for x in (-1, 1):  # mechas compridas na frente dos ombros
        s.lock("Head__Cabelo", [sph(70 * x, 40, 1.0), sph(72 * x, 5, 1.35), HC + Vector((x * .70, -.42, -.8)), HC + Vector((x * .58, -.60, -1.35))], .13, .055, hair, (x * .6, -.6, 0), steps=12)
    # diadema dourado com pedra
    gold, white, navy, cy = ("#c08a24", "#ffdf7a"), ("#cfdcf2", "#ffffff"), ("#16264a", "#27427c"), ("#1fa4d8", "#7af4ff")
    s.path("Head__Diadema", [sph(-80, 24, 1.16), sph(-40, 18, 1.42), sph(0, 6, 1.36), sph(40, 18, 1.42), sph(80, 24, 1.16)], lambda t: (.035 + .03 * math.sin(math.pi * t), .025), gold, out=(0, -1, 0), steps=22, segs=8)
    s.box("Head__Pedra_Neon_54EAFF", sph(0, 21, 1.225), (.055, .04, .085), cy, U=(1, 0, 1), V=(0, 1, 0))
    torso(s, navy, waist=.58)
    # peitoral azul com friso dourado e gema
    s.loft("Torso", [(-.12, .66, .42), (-.10, .71, .45), (.12, .82, .50), (.36, .94, .56, 0, -.02), (.62, .95, .51), (.74, .86, .46), (.76, .78, .40)], ("#2c57a8", "#5a93e4"), segs=36, n=2.6)
    s.path("Torso", [(-.80, -.36, .74), (-.5, -.80, .30), (0, -.62, -.18)], lambda t: (.045, .03), gold, out=(0, -1, 0), steps=12)
    s.path("Torso", [(.80, -.36, .74), (.5, -.80, .30), (0, -.62, -.18)], lambda t: (.045, .03), gold, out=(0, -1, 0), steps=12)
    s.box("Torso__Gema_Neon_54EAFF", (0, -.60, .36), (.10, .06, .13), cy, U=(1, 0, 1), V=(0, 1, 0))
    s.box("Torso", (0, -.57, .36), (.15, .05, .18), gold, U=(1, 0, 1), V=(0, 1, 0))
    # sobretudo branco longo, com cauda aberta
    jacket(s, white, gold, bottom=-.66, open_deg=48, collar=False, fat=.06)
    for a0, a1 in ((-52, 86), (94, 232)):
        s.loft("Torso__Sobretudo", [(-2.45, 1.16, .98, 0, .22), (-2.0, 1.04, .84, 0, .14), (-1.4, 1.0, .70, 0, .07), (-.9, .97, .58), (-.60, .84, .52)], white, segs=22, n=2.4, arc=(a0, a1), thick=.045)
        s.loft("Torso__Sobretudo", [(-2.49, 1.165, .985, 0, .22), (-2.47, 1.19, 1.01, 0, .22), (-2.33, 1.16, .975, 0, .20), (-2.31, 1.12, .93, 0, .19)], gold, segs=22, n=2.4, arc=(a0, a1), thick=.05)
        s.loft("Torso__Sobretudo", [(-2.22, 1.105, .925, 0, .185), (-2.20, 1.125, .94, 0, .18), (-2.14, 1.11, .92, 0, .17), (-2.12, 1.08, .89, 0, .165)], cy, segs=22, n=2.4, arc=(a0, a1), thick=.04)
    s.loft("Torso__Casaco", [(.88, .52, .40, 0, .05), (1.05, .50, .46, 0, .07), (1.30, .62, .60, 0, .10), (1.42, .70, .68, 0, .12)], white, segs=30, n=2.2, arc=(270 + 52, 630 - 52), thick=.05)
    s.loft("Torso__Casaco", [(1.38, .69, .67, 0, .12), (1.40, .72, .70, 0, .12), (1.45, .73, .71, 0, .125), (1.46, .69, .67, 0, .125)], gold, segs=30, n=2.2, arc=(270 + 52, 630 - 52), thick=.06)
    belt(s, gold, cy, z=-.64, w=.80, d=.48, h=.10)
    # auréola quebrada de cristais atrás das costas
    for i in range(9):
        a = math.radians(-20 + i * 27.5)
        c = Vector((math.cos(a) * 1.55, 1.12, .95 + math.sin(a) * 1.55))
        d = Vector((math.cos(a), 0, math.sin(a)))
        k = .22 + .12 * (i % 2 == 0)
        s.path("Torso__Aureola_Neon_54EAFF", [c - d * k, c + d * k * 1.7], lambda t: (.10 * math.sin(math.pi * min(1, .12 + t * .88)) ** .8 + .004, .05 * math.sin(math.pi * min(1, .12 + t * .88)) + .004), cy, out=(0, 1, 0), segs=4, steps=5)
    for side, x in SIDES:
        arm(s, side, x, skin, white, -.38, glove=navy, bulk=.98)
        s.loft(f"{side} Arm", [(-.46, .33, .34), (-.44, .39, .40), (-.30, .375, .385), (-.28, .33, .34)], gold, at=(ARM_X * x, 0, 0), segs=22)
        s.loft(f"{side} Arm__Ombreira", [(.60, .43, .44), (.62, .475, .485), (.80, .46, .47), (.98, .34, .35), (1.07, .16, .17), (1.09, .02, .02)], ("#2c57a8", "#5a93e4"), at=(ARM_X * x, 0, .02), segs=24)
        s.loft(f"{side} Arm__Ombreira", [(.56, .44, .45), (.58, .50, .51), (.66, .50, .51), (.68, .45, .46)], gold, at=(ARM_X * x, 0, .02), segs=24)
        s.path(f"{side} Arm__Ombreira", [(ARM_X * x + x * .2, 0, 1.0), (ARM_X * x + x * .55, 0, 1.08), (ARM_X * x + x * .72, 0, 1.45)], lambda t: (.13 * (1 - t) + .004, .06 * (1 - t) + .004), gold, out=(0, 1, 0), segs=8, steps=8)
        leg(s, side, x, navy, None, "#0f1830", baggy=.92, boot=("#dfe8f8", "#ffffff"))
        s.loft(f"{side} Leg", [(-2.10, .35, .365), (-2.08, .39, .40), (-1.97, .39, .40), (-1.95, .33, .34)], gold, at=(LEG_X * x, 0, 0), segs=22)
        s.box(f"{side} Leg", (LEG_X * x, -.40, -2.02), (.10, .05, .13), cy, U=(1, 0, 1), V=(0, 1, 0))
    return s


# ============================================================================ BOSS IMPERADOR — sol negro
def imperador():
    s = Skin("BossImperador")
    skin, hair, h2 = "#b98a78", ("#16080c", "#5a0f18"), ("#1c0a0e", "#d8241c")
    s.face = face(skin, iris=("#ff5a10", "#ffb020"), brow="#16080c", mood="bravo", mouth="dentes", glow=True, blush=False,
                  marks=[([(.20, -.13), (.24, -.3), (.17, -.5)], "#7a0c14", .026), ([(-.20, -.13), (-.24, -.3), (-.17, -.5)], "#7a0c14", .026), ([(0, .45), (0, .3), (0, .2)], "#7a0c14", .03)])
    head(s, skin); scalp(s, "#16080c")
    gold, dark, red = ("#a86a14", "#ffd660"), ("#17141c", "#36303f"), ("#6a0a18", "#c81e30")
    for az, ea, ee, w in ((-30, -58, -10, .17), (30, 58, -10, .17), (-52, -78, -40, .18), (52, 78, -40, .18)):
        fall(s, az, 60, ea, ee, w, hair, k=1.25, k2=1.18)
    r = random.Random(5)
    for lay, (el, L, up) in enumerate(((66, 1.7, .55), (42, 1.75, .25), (18, 1.5, -.05), (-6, 1.2, -.3))):  # juba para trás
        for i, az in enumerate(range(78, 286, 23)):
            b = sph(az, el, 1.0)
            o = (b - HC).normalized()
            fr = abs(az - 180) / 102
            l = L * (1 - .35 * fr) * r.uniform(.88, 1.12)
            t = b + Vector((o.x * .75, .55 + .25 * (1 - fr), up - .55)).normalized() * l
            s.lock("Head__Cabelo", [b, b + o * .5 + Vector((0, .1, up * .7 + .15)), t + Vector((0, -.1, .35)), t], .22, .09, h2 if (i + lay) % 3 == 0 else hair, (o.x, o.y, .6), steps=11)
    # coroa de sol: aro + pontas altas, e chifres
    s.loft("Head__Coroa", [(.24, .64, .62), (.25, .70, .68), (.33, .72, .70), (.42, .71, .69), (.44, .64, .62)], gold, at=HC, segs=36, n=2.35)
    for i in range(11):
        az = -75 + i * 15
        h = .95 - abs(i - 5) * .09
        b = sph(az, 26, 1.17)
        o = Vector((math.sin(math.radians(az)), -math.cos(math.radians(az)), 0))
        s.path("Head__Coroa", [b, b + o * .10 + Vector((0, 0, h * .5)), b + o * .04 + Vector((0, 0, h))], lambda t: (.085 * (1 - t) ** .8 + .004, .045 * (1 - t) + .004), gold, out=o, steps=8, segs=8)
    s.box("Head__Joia_Neon_FF3A20", sph(0, 27, 1.25), (.085, .06, .085), red, U=(1, 0, 1), V=(0, 1, 0))
    for x in (-1, 1):
        s.path("Head__Chifres", [HC + Vector((x * .55, .05, .30)), HC + Vector((x * 1.25, .05, .35)), HC + Vector((x * 1.35, -.10, 1.05)), HC + Vector((x * .95, -.25, 1.45))], lambda t: (.17 * (1 - t) ** .8 + .005, .17 * (1 - t) ** .8 + .005), ("#120e14", "#e05a28"), out=(0, 1, 0), segs=12, steps=18)
        for k in range(4):
            c = HC + Vector((x * (.74 + k * .10), .05 - .004 * k, .325 + .018 * k + .03 * k * k))
            s.ball("Head__Chifres", c, (.05, .175 - k * .008, .175 - k * .008), gold, segs=14, rows=6)
    # barba curta pontuda
    for x, z, l in ((0, -.66, .5), (-.14, -.62, .38), (.14, -.62, .38), (-.27, -.53, .28), (.27, -.53, .28)):
        b = HC + Vector((x, -.38 + abs(x) * .4, z))
        s.lock("Head__Cabelo", [b, b + Vector((x * .2, -.14, -l * .5)), b + Vector((-x * .3, -.10, -l))], .11, .08, hair, (0, -1, 0), steps=7)
    torso(s, dark, waist=.70, chest=1.0, hips=.76)
    # couraça: peito, abdômen em lâminas, frisos e núcleo aceso
    s.loft("Torso", [(.10, .84, .47), (.12, .90, .54), (.30, 1.0, .64, 0, -.03), (.52, 1.04, .63, 0, -.02), (.74, .98, .54), (.90, .76, .44), (.92, .6, .38)], red, segs=40, n=2.7)
    for i in range(4):
        z = .04 - i * .16
        w = .84 - i * .025
        s.loft("Torso", [(z - .12, w - .05, .44), (z - .10, w, .50 - i * .008, 0, -.01), (z + .03, w - .02, .48 - i * .008), (z + .06, w - .1, .42)], dark if i % 2 else ("#2a2530", "#4c4456"), segs=36, n=2.6)
    for x in (-1, 1):
        s.path("Torso", [(x * .98, -.30, .80), (x * .70, -.98, .56), (x * .10, -.78, .10)], lambda t: (.055, .035), gold, out=(0, -1, 0), steps=14)
        s.path("Torso", [(x * .30, -.52, .92), (x * .34, -.78, .7), (x * .12, -.74, .46)], lambda t: (.045, .03), gold, out=(0, -1, 0), steps=10)
    s.ball("Torso", (0, -.655, .36), (.20, .08, .20), gold, segs=20)
    s.ball("Torso__Nucleo_Neon_FF3A20", (0, -.69, .36), (.13, .09, .13), red, segs=18)
    for i in range(8):
        a = math.radians(i * 45 + 22.5)
        d = Vector((math.cos(a), 0, math.sin(a)))
        c = Vector((0, -.67, .36))
        s.path("Torso", [c + d * .16, c + d * .33], lambda t: (.045 * (1 - t) + .003, .03 * (1 - t) + .003), gold, out=(0, -1, 0), steps=4)
    belt(s, gold, None, z=-.68, w=.82, d=.49, h=.12)
    s.ball("Torso", (0, -.55, -.68), (.19, .08, .17), gold, segs=16)
    s.ball("Torso__Fivela_Neon_FF3A20", (0, -.60, -.68), (.09, .07, .08), red)
    # saiote de placas e tecido
    for i, a in enumerate(range(-68, 248, 45)):
        if 250 < a % 360 < 290:
            continue
        s.loft("Torso__Saiote", [(-1.72, 1.02, .76), (-1.68, 1.05, .79), (-1.3, .97, .66), (-.95, .89, .56), (-.74, .83, .50)], ("#2a2530", "#4c4456"), segs=8, n=2.5, arc=(a, a + 38), thick=.06)
        s.loft("Torso__Saiote", [(-1.78, 1.03, .77), (-1.76, 1.08, .82), (-1.66, 1.07, .81), (-1.64, 1.02, .76)], gold, segs=8, n=2.5, arc=(a - 1, a + 39), thick=.07)
    s.path("Torso__Saiote", [(0, -.56, -.8), (0, -.74, -1.3), (0, -.66, -2.15)], lambda t: (.20 + .05 * t, .025), red, out=(0, -1, 0), steps=10)
    s.path("Torso__Saiote", [(0, -.595, -.95), (0, -.76, -1.35), (0, -.70, -2.05)], lambda t: (.05, .025), gold, out=(0, -1, 0), steps=10)
    # capa com ondas e gola de pele
    fr = []
    for k in range(13):
        t = k / 12
        fr.append((.95 - t * 3.75, 1.0 + .75 * t, .50 + .55 * t, 0, .16 + .30 * t))
    V, F, U = [], [], []
    n = 40
    for li in (0, 1):
        for k, (z, w, d, _, dy) in enumerate(fr):
            t = k / 12
            for i in range(n + 1):
                a = math.radians(-8 + 196 * i / n)
                wob = 1 + .07 * t * math.sin(i * .95) + (-.045 if li else 0)
                V.append(Vector((math.cos(a) * w * wob, math.sin(a) * d * wob + dy, z + (.14 * math.sin(i * .95 + .6) * (k == 12)))))
    m = n + 1
    for li, sp in ((0, ("#4a0610", "#a01426")), (1, ("#2a0a10", "#5a1018"))):
        for k in range(12):
            for i in range(n):
                q = [li * 13 * m + k * m + i, li * 13 * m + (k + 1) * m + i, li * 13 * m + (k + 1) * m + i + 1, li * 13 * m + k * m + i + 1]
                vs = [1 - k / 12, 1 - (k + 1) / 12, 1 - (k + 1) / 12, 1 - k / 12]
                F.append(tuple(q if li == 0 else q[::-1]))
                sp2 = gold if (k == 11 and li == 0) else sp
                U.append([s.uv(sp2, v if sp2 is sp else .6) for v in (vs if li == 0 else vs[::-1])])
    s.add("Torso__Capa", V, F, U)
    fur = ("#2a2228", "#8a7a80")
    for lay in range(3):
        for i in range(22):
            a = math.radians(-22 + 224 * i / 21)
            b = Vector((math.cos(a) * (.80 + lay * .10), math.sin(a) * (.46 + lay * .07) + .08, 1.10 - lay * .10))
            o = Vector((math.cos(a), math.sin(a), 0))
            s.lock("Torso__Capa", [b, b + o * .22 + Vector((0, 0, .12)), b + o * (.36 + r.uniform(0, .08)) + Vector((r.uniform(-.05, .05), 0, -.20))], .13, .08, fur, o + Vector((0, 0, .6)), steps=6)
    for side, x in SIDES:
        arm(s, side, x, skin, dark, -.10, glove=dark, bulk=1.12)
        s.loft(f"{side} Arm", [(-.58, .24, .25), (-.56, .30, .31), (-.20, .37, .38), (-.17, .33, .34)], red, at=(ARM_X * x, 0, 0), segs=22)
        for z in (-.57, -.19):
            s.loft(f"{side} Arm", [(z - .05, .28 + (z > -.4) * .06, .29 + (z > -.4) * .06), (z - .03, .33 + (z > -.4) * .065, .34 + (z > -.4) * .065), (z + .03, .33 + (z > -.4) * .065, .34 + (z > -.4) * .065), (z + .05, .28 + (z > -.4) * .06, .29 + (z > -.4) * .06)], gold, at=(ARM_X * x, 0, 0), segs=22)
        for i in range(3):  # ombreiras em camadas com esporões
            z, g = .98 - i * .25, i * .02
            c = (ARM_X * x + x * .10, 0, .02)
            s.loft(f"{side} Arm__Ombreira", [(z - .20, .53 + g, .55 + g), (z - .17, .59 + g, .61 + g), (z, .55 + g - .06 * (i == 0), .57 + g - .06 * (i == 0)), (z + .13, .38 - .10 * (i == 0), .40 - .10 * (i == 0)), (z + .19, .15, .16)], red if i != 1 else dark, at=c, segs=26)
            s.loft(f"{side} Arm__Ombreira", [(z - .235, .55 + g, .57 + g), (z - .22, .615 + g, .635 + g), (z - .15, .61 + g, .63 + g), (z - .135, .55 + g, .57 + g)], gold, at=c, segs=26)
        for dy, L in ((-.22, .55), (0, .8), (.22, .55)):
            b = Vector((ARM_X * x + x * .28, dy, 1.0))
            s.path(f"{side} Arm__Ombreira", [b, b + Vector((x * .35, dy * .5, .10)), b + Vector((x * .45, dy * .8, L))], lambda t: (.11 * (1 - t) + .004, .11 * (1 - t) + .004), gold, out=(0, 1, 0), segs=10, steps=9)
        leg(s, side, x, dark, None, "#0e0b10", baggy=1.02, boot=red)
        s.loft(f"{side} Leg", [(-2.12, .38, .395), (-2.10, .43, .445), (-1.98, .43, .445), (-1.96, .36, .375)], gold, at=(LEG_X * x, 0, 0), segs=22)
        s.path(f"{side} Leg", [(LEG_X * x, -.36, -2.12), (LEG_X * x, -.55, -1.95), (LEG_X * x, -.47, -1.62)], lambda t: (.15 * (1 - t) + .006, .06 * (1 - t) + .004), gold, out=(0, -1, 0), steps=8, segs=8)
        s.loft(f"{side} Leg", [(-2.88, .30, .30, 0, -.32), (-2.85, .305, .305, 0, -.32), (-2.77, .26, .25, 0, -.30), (-2.72, .12, .12, 0, -.28)], gold, at=(LEG_X * x, 0, 0), segs=20)
    return s


HEAD = {"heroi": 1.2, "bandido": 1.16, "ninja": 1.18, "capitao": 1.18, "imperador": 1.12}
ALL = [(lambda f=f: grow_head(f(), HEAD[f.__name__])) for f in (heroi, bandido, ninja, capitao, imperador)]
