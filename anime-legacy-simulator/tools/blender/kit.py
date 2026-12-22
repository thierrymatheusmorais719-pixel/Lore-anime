"""Peças de modelagem para as skins: superfícies 'loft', mechas de cabelo, mãos, rosto e atlas de cor.
1 unidade = 1 stud. O personagem olha para -Y (Blender); a direita DELE fica em -X. Origem = centro do tronco."""
import math, random
import bpy
import numpy as np
from mathutils import Vector
from PIL import Image, ImageDraw, ImageFilter

ATLAS = 1024
CELL = 64
FACE_HALF = 0.70  # metade do quadrado projetado no rosto (studs)


def rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


class Skin:
    """Um personagem: várias malhas nomeadas + um atlas de cores compartilhado."""

    def __init__(self, name):
        self.name, self.meshes, self.sw, self.face = name, {}, {}, None

    def swatch(self, spec):
        """spec = '#cor' ou ('#base', '#ponta'): degradê vertical (v=0 base, v=1 ponta)."""
        if isinstance(spec, str):
            spec = (spec, spec)
        if spec not in self.sw:
            self.sw[spec] = len(self.sw)
            assert len(self.sw) <= 120
        return self.sw[spec]

    def uv(self, spec, v):
        i = self.swatch(spec)
        cx, cy = (i % 16) * CELL + CELL / 2, 512 + (i // 16) * CELL
        return (cx / ATLAS, (cy + 6 + (CELL - 12) * min(max(v, 0), 1)) / ATLAS)

    def mesh(self, name):
        return self.meshes.setdefault(name, dict(v=[], f=[], uv=[]))

    def add(self, name, verts, faces, uvs):
        m = self.mesh(name)
        o = len(m["v"])
        m["v"] += [tuple(p) for p in verts]
        m["f"] += [tuple(i + o for i in f) for f in faces]
        m["uv"] += uvs

    # ---------------------------------------------------------------- superfícies
    def tube(self, name, frames, spec, segs=20, caps=(True, True), n=2.4, face_uv=False, arc=None, thick=0):
        """frames: lista de (centro, eixoU, eixoV, meiaU, meiaV[, expoente]). Liga os anéis em sequência.
        arc=(a0,a1) em graus deixa a superfície aberta (casacos, capas); thick dá espessura."""
        rings = []
        closed = arc is None
        cnt = segs if closed else segs + 1
        for fr in frames:
            c, U, V, a, b = fr[:5]
            e = fr[5] if len(fr) > 5 else n
            ring = []
            for i in range(cnt):
                t = 2 * math.pi * i / segs if closed else math.radians(arc[0] + (arc[1] - arc[0]) * i / segs)
                ct, st = math.cos(t), math.sin(t)
                x = math.copysign(abs(ct) ** (2 / e), ct) * a
                y = math.copysign(abs(st) ** (2 / e), st) * b
                ring.append(Vector(c) + Vector(U) * x + Vector(V) * y)
            rings.append(ring)
        layers = [rings]
        if thick:
            inner = []
            for fr, ring in zip(frames, rings):
                c = Vector(fr[0])
                inner.append([p + (c - p).normalized() * thick for p in ring])
            layers.append(inner)
        verts, faces, uvs = [], [], []
        R = len(rings)

        def quad(ids, vs):
            faces.append(ids)
            uvs.append([self.uv(spec, v) for v in vs])
        for li, lay in enumerate(layers):
            base = len(verts)
            for ring in lay:
                verts += ring
            for r in range(R - 1):
                for i in range(segs):
                    j = (i + 1) % cnt
                    q = [base + r * cnt + i, base + r * cnt + j, base + (r + 1) * cnt + j, base + (r + 1) * cnt + i]
                    vs = [r / (R - 1), r / (R - 1), (r + 1) / (R - 1), (r + 1) / (R - 1)]
                    if li:
                        q.reverse(); vs.reverse()
                    quad(q, vs)
        if thick:
            off = R * cnt
            for r, v in ((0, 0), (R - 1, 1)):
                for i in range(segs):
                    j = (i + 1) % cnt
                    q = [r * cnt + i, r * cnt + j, off + r * cnt + j, off + r * cnt + i]
                    quad(q if r else q[::-1], [v] * 4)
            if not closed:
                for r in range(R - 1):
                    for i in (0, cnt - 1):
                        q = [r * cnt + i, (r + 1) * cnt + i, off + (r + 1) * cnt + i, off + r * cnt + i]
                        quad(q if i else q[::-1], [r / (R - 1)] * 4)
        elif closed:
            for k, r, v in ((0, 0, 0), (1, R - 1, 1)):
                if caps[k]:
                    verts.append(Vector(frames[r][0]))
                    ci = len(verts) - 1
                    for i in range(segs):
                        q = [ci, r * cnt + (i + 1) % cnt, r * cnt + i]
                        quad(q if k == 0 else q[::-1], [v] * 3)
        if face_uv:
            hc = face_uv
            for k, f in enumerate(faces):
                pts = [verts[i] - hc for i in f]
                if all(p.y < -0.12 for p in pts) and all(abs(p.x) < FACE_HALF and abs(p.z) < FACE_HALF for p in pts):
                    # personagem olha para -Y: a textura é vista de frente, então u cresce com +X
                    uvs[k] = [((p.x / FACE_HALF * .5 + .5) * .5, (p.z / FACE_HALF * .5 + .5) * .5) for p in pts]
        self.add(name, verts, faces, uvs)

    def loft(self, name, rows, spec, at=(0, 0, 0), flip=1, **k):
        """rows: (z, meiaLargura, meiaProfundidade[, dx, dy, expoente]) de baixo para cima."""
        X, Y = Vector((1, 0, 0)), Vector((0, 1, 0))
        fr = []
        for r in rows:
            dx, dy = (r[3] if len(r) > 3 else 0) * flip, r[4] if len(r) > 4 else 0
            c = Vector(at) + Vector((dx, dy, r[0]))
            fr.append((c, X, Y, r[1], r[2]) + ((r[5],) if len(r) > 5 else ()))
        self.tube(name, fr, spec, **k)

    def path(self, name, pts, prof, spec, out=None, segs=6, steps=9, n=2, caps=(True, True)):
        """Mecha/tira ao longo de uma Bezier. prof(t) -> (meiaLargura, meiaEspessura). out = normal para fora."""
        P = [Vector(p) for p in pts]

        def bez(t):
            q = P
            while len(q) > 1:
                q = [q[i].lerp(q[i + 1], t) for i in range(len(q) - 1)]
            return q[0]
        fr = []
        O = Vector(out) if out else Vector((0, 0, 1))
        for i in range(steps):
            t = i / (steps - 1)
            c = bez(t)
            T = (bez(min(1, t + .02)) - bez(max(0, t - .02))).normalized()
            U = T.cross(O)
            U = U.normalized() if U.length > 1e-3 else T.orthogonal().normalized()
            V = U.cross(T).normalized()
            a, b = prof(t)
            fr.append((c, V, U, max(b, .002), max(a, .002)))
            O = V
        self.tube(name, fr, spec, segs=segs, n=n, caps=caps)

    def ball(self, name, c, r, spec, segs=14, rows=8, n=2):
        rx, ry, rz = r if isinstance(r, tuple) else (r, r, r)
        rs = []
        for i in range(rows + 1):
            a = -math.pi / 2 + math.pi * i / rows
            rs.append((rz * math.sin(a), max(rx * math.cos(a), .002), max(ry * math.cos(a), .002)))
        self.loft(name, rs, spec, at=c, segs=segs, n=n, caps=(False, False))

    def box(self, name, c, half, spec, U=(1, 0, 0), V=(0, 1, 0), bevel=.25):
        """caixa chanfrada (fivelas, placas): loft com expoente alto."""
        U, V = Vector(U).normalized(), Vector(V).normalized()
        W = U.cross(V).normalized()
        a, b, h = half
        k = min(a, b, h) * bevel * 2
        fr = [(Vector(c) + W * z, U, V, a - s, b - s, 9) for z, s in ((-h, k), (-h + k, 0), (h - k, 0), (h, k))]
        self.tube(name, fr, spec, segs=20)

    # ---------------------------------------------------------------- cabelo
    def lock(self, name, pts, w, th, spec, out, steps=9, bulge=.25):
        def prof(t):
            s = (1 - t) ** .75 * (1 + bulge * math.sin(math.pi * min(1, t * 1.6)))
            return w * s, th * s
        self.path(name, pts, prof, spec, out=out, steps=steps, caps=(True, False))

    # ---------------------------------------------------------------- saída
    def build(self, tex_dir):
        img = self.atlas()
        path = f"{tex_dir}/{self.name}.png"
        img.save(path)
        mat = bpy.data.materials.new(self.name)
        mat.use_nodes = True
        nt = mat.node_tree
        b = nt.nodes["Principled BSDF"]
        b.inputs["Roughness"].default_value = .62
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(path)
        nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
        objs = []
        for name, m in self.meshes.items():
            me = bpy.data.meshes.new(name)
            me.from_pydata(m["v"], [], m["f"])
            uvl = me.uv_layers.new(name="UVMap")
            k = 0
            for poly, uv in zip(me.polygons, m["uv"]):
                poly.use_smooth = True
                for li, c in zip(poly.loop_indices, uv):
                    uvl.data[li].uv = c
                    k += 1
            me.validate()
            me.set_sharp_from_angle(angle=math.radians(50))
            if "_Neon_" in name:
                nm = bpy.data.materials.new(name)
                nm.use_nodes = True
                c = [((x / 255) ** 2.2) for x in rgb(name.split("_Neon_")[1])] + [1]
                p = nm.node_tree.nodes["Principled BSDF"]
                p.inputs["Base Color"].default_value = c
                p.inputs["Emission Color"].default_value = c
                p.inputs["Emission Strength"].default_value = 3
                me.materials.append(nm)
            else:
                me.materials.append(mat)
            o = bpy.data.objects.new(name, me)
            # origem no centro da caixa (é onde o Roblox põe o centro do MeshPart)
            co = np.array([v.co[:] for v in me.vertices])
            ctr = (co.min(0) + co.max(0)) / 2
            me.transform(__import__("mathutils").Matrix.Translation(-Vector(ctr)))
            o.location = ctr
            bpy.context.scene.collection.objects.link(o)
            objs.append(o)
        return objs

    def atlas(self):
        a = np.zeros((ATLAS, ATLAS, 3), np.uint8)
        for (c0, c1), i in self.sw.items():
            x, y = (i % 16) * CELL, 512 + (i // 16) * CELL
            t = np.clip((np.arange(CELL) - 6) / (CELL - 12), 0, 1)[:, None]
            col = np.array(rgb(c0)) * (1 - t) + np.array(rgb(c1)) * t
            a[y:y + CELL, x:x + CELL] = col[:, None, :]
        a = a[::-1]  # v=0 embaixo
        img = Image.fromarray(a.copy())
        if self.face:
            img.paste(self.face, (0, 512))
        return img


# -------------------------------------------------------------------- rosto (desenhado em 2048 e reduzido)
def face(skin, iris=("#3b1d8f", "#b06bff"), brow="#1a1420", mood="serio", mouth="linha", scar=False, mask=None, lash="#15101a",
         glow=False, blush=True, marks=None):
    S = 2048
    im = Image.new("RGB", (S, S), rgb(skin))
    d = ImageDraw.Draw(im)
    dark = tuple(int(c * .72) for c in rgb(skin))

    def P(x, y):  # coordenadas em studs, a partir do centro da cabeça
        return (S / 2 + x / FACE_HALF * S / 2, S / 2 - y / FACE_HALF * S / 2)

    def poly(pts, col):
        d.polygon([P(*p) for p in pts], fill=col)

    def curve(pts, col, w0, w1=None):
        """traço com pressão variável (Bezier)"""
        w1 = w0 if w1 is None else w1
        for i in range(121):
            t = i / 120
            q = pts
            while len(q) > 1:
                q = [(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t) for a, b in zip(q, q[1:])]
            r = (w0 + (w1 - w0) * t) / FACE_HALF * S / 2
            x, y = P(*q[0])
            d.ellipse([x - r, y - r, x + r, y + r], fill=col)
    if blush:
        ov = Image.new("L", (S, S), 0)
        od = ImageDraw.Draw(ov)
        for s in (-1, 1):
            x, y = P(s * .36, -.17)
            od.ellipse([x - 150, y - 70, x + 150, y + 70], fill=70)
        im.paste(Image.new("RGB", (S, S), (240, 110, 100)), (0, 0), ov.filter(ImageFilter.GaussianBlur(45)))
        d = ImageDraw.Draw(im)
    ey = -.02
    for s in (-1, 1):
        def m(pts):
            return [(s * x, y) for x, y in pts]
        tilt = {"serio": .035, "bravo": .07, "calmo": .0}[mood]
        # contorno do olho: canto interno (x menor) -> externo
        top = [(.115, ey + .055 - tilt), (.18, ey + .125), (.30, ey + .135 + tilt * .4), (.40, ey + .06 + tilt)]
        bot = [(.385, ey - .02), (.33, ey - .095), (.19, ey - .10), (.13, ey - .03)]

        def bez(pts, n=30):
            out = []
            for i in range(n + 1):
                t = i / n
                q = pts
                while len(q) > 1:
                    q = [(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t) for a, b in zip(q, q[1:])]
                out.append(q[0])
            return out
        shape = bez(top) + bez(bot)
        mk = Image.new("L", (S, S), 0)
        ImageDraw.Draw(mk).polygon([P(*p) for p in m(shape)], fill=255)
        eye = Image.new("RGB", (S, S), (250, 250, 255) if not glow else rgb(iris[1]))
        e = ImageDraw.Draw(eye)
        cx, cy, rx, ry = s * .255, ey + .012, .083, .112
        if not glow:
            c0, c1 = rgb(iris[0]), rgb(iris[1])
            for i in range(60):
                t = i / 59
                yy = cy + ry - 2 * ry * t
                w = rx * math.sqrt(max(0, 1 - ((yy - cy) / ry) ** 2))
                a, b = P(cx - w, yy + ry / 28), P(cx + w, yy - ry / 28)
                e.rectangle([a[0], a[1], b[0], b[1]], fill=tuple(int(p + (q - p) * t) for p, q in zip(c0, c1)))
            a, b = P(cx - rx, cy + ry), P(cx + rx, cy - ry)
            e.ellipse([a[0], a[1], b[0], b[1]], outline=tuple(int(c * .45) for c in c0), width=20)
            a, b = P(cx - .036, cy + .052), P(cx + .036, cy - .045)
            e.ellipse([a[0], a[1], b[0], b[1]], fill=(18, 10, 24))
            # sombra da pálpebra
            sh = Image.new("L", (S, S), 0)
            a, b = P(cx - .3, ey + .2), P(cx + .3, ey + .062)
            ImageDraw.Draw(sh).rectangle([a[0], a[1], b[0], b[1]], fill=95)
            eye.paste(Image.new("RGB", (S, S), (40, 25, 70)), (0, 0), sh.filter(ImageFilter.GaussianBlur(16)))
            e = ImageDraw.Draw(eye)
            for dx, dy, r in ((-.034, .048, .027), (.032, -.05, .014)):
                x, y = P(cx + dx, cy + dy)
                q = r / FACE_HALF * S / 2
                e.ellipse([x - q, y - q, x + q, y + q], fill=(255, 255, 255))
        else:
            x, y = P(cx, cy)
            e.ellipse([x - 60, y - 60, x + 60, y + 60], fill=(255, 255, 255))
        im.paste(eye, (0, 0), mk)
        d = ImageDraw.Draw(im)
        curve(m(top), rgb(lash), .010, .021)
        curve(m([(.39, ey + .07 + tilt), (.43, ey + .085 + tilt), (.46, ey + .125 + tilt)]), rgb(lash), .017, .003)
        curve(m(bot), dark, .003, .005)
        by = ey + .215
        curve(m([(.10, by - tilt * 1.7), (.24, by + .035), (.44, by - .01 + tilt)]), rgb(brow), .025, .008)
    curve([(-.012, -.17), (.014, -.205), (-.006, -.215)], dark, .006, .003)
    my = -.345
    if mouth == "linha":
        curve([(-.085, my), (0, my - .012), (.085, my + .006)], (110, 45, 45), .006, .006)
    elif mouth == "sorriso":
        curve([(-.10, my + .008), (0, my - .035), (.12, my + .045)], (110, 40, 45), .007, .008)
    elif mouth == "dentes":
        poly([(-.13, my + .03), (0, my + .012), (.14, my + .045), (.10, my - .055), (-.08, my - .05)], (70, 15, 25))
        poly([(-.115, my + .022), (0, my + .006), (.125, my + .036), (.10, my - .008), (-.09, my - .012)], (250, 248, 245))
    if scar:
        curve([(.17, .33), (.21, .05), (.29, -.27)], (170, 75, 65), .011, .006)
    for pts, col, w in marks or []:
        curve(pts, rgb(col), w, w * .3)
    if mask:
        poly([(-.7, -.09), (-.35, -.125), (0, -.10), (.35, -.125), (.7, -.09), (.7, -.7), (-.7, -.7)], rgb(mask))
        md = tuple(int(c * .6) for c in rgb(mask))
        curve([(-.7, -.09), (-.35, -.13), (0, -.095), (.35, -.13), (.7, -.09)], md, .007)
        curve([(0, -.12), (.01, -.3), (0, -.6)], md, .004)
        curve([(-.5, -.3), (-.25, -.33), (-.06, -.27)], md, .005, .002)
        curve([(.5, -.3), (.25, -.33), (.06, -.27)], md, .005, .002)
    return im.resize((512, 512), Image.LANCZOS)
