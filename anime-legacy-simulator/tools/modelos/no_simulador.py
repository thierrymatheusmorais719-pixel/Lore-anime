"""Escreve, em Luau, a montagem dos modelos de tools/modelos e de ReplicatedStorage > Modelos para o simulador (que não abre .rbxmx)."""
import base64, json, os, re, struct
import xml.etree.ElementTree as ET
AQUI = os.path.dirname(os.path.abspath(__file__))
ENUM = {"EmissionDirection": ("NormalId", "Right Top Back Left Bottom Front"), "Face": ("NormalId", "Right Top Back Left Bottom Front"), "Orientation": ("ParticleOrientation", "FacingCamera FacingCameraWorldUp VelocityParallel VelocityPerpendicular"),
        "FlipbookLayout": ("ParticleFlipbookLayout", "None Grid2x2 Grid4x4 Grid8x8"), "FlipbookMode": ("ParticleFlipbookMode", "Loop OneShot PingPong Random"), "TextureMode": ("TextureMode", "Stretch Wrap Static"), "shape": ("PartType", "Ball Block Cylinder Wedge CornerWedge"),
        "Shape": ("ParticleEmitterShape", "Box Sphere Cylinder Disc"), "ShapeInOut": ("ParticleEmitterShapeInOut", "Outward Inward InAndOut"), "ShapeStyle": ("ParticleEmitterShapeStyle", "Volume Surface")}
NOME = {"size": "Size", "shape": "Shape", "Color3uint8": "Color"}
MATERIAL = {256: "Plastic", 272: "SmoothPlastic", 288: "Neon", 1072: "CrackedLava"}

def valor(e):
    t, n, x = e.tag, e.get("name"), (e.text or "").strip()
    f = [c.text for c in e]; nums = x.split()
    if t == "bool": return x
    if t in ("float", "int"): return x
    if t == "string": return json.dumps(x)
    if t == "token":
        if n == "Material": return "Enum.Material." + MATERIAL.get(int(x), "SmoothPlastic")
        if n in ENUM: return "Enum.%s.%s" % (ENUM[n][0], ENUM[n][1].split()[int(x)])
        return None
    if t == "Vector3": return "Vector3.new(%s)" % ",".join(f)
    if t == "Vector2": return "Vector2.new(%s)" % ",".join(f)
    if t == "CoordinateFrame": return "CFrame.new(%s)" % ",".join(f)
    if t == "Color3": return "Color3.new(%s)" % ",".join(f)
    if t == "Color3uint8": v = int(x); return "Color3.fromRGB(%d,%d,%d)" % (v >> 16 & 255, v >> 8 & 255, v & 255)
    if t == "NumberRange": return "NumberRange.new(%s)" % ",".join(nums)
    if t == "NumberSequence": return "NumberSequence.new({%s})" % ",".join("NumberSequenceKeypoint.new(%s)" % ",".join(nums[i:i + 3]) for i in range(0, len(nums), 3))
    if t == "ColorSequence": return "ColorSequence.new({%s})" % ",".join("ColorSequenceKeypoint.new(%s,Color3.new(%s))" % (nums[i], ",".join(nums[i + 1:i + 4])) for i in range(0, len(nums), 5))
    if t == "Content": u = e.find("url"); return json.dumps(u.text if u is not None else "")
    return None

def atributos(texto): # os números que vão junto da peça (EmitCount...)
    b = base64.b64decode(texto); r, q = {}, 4
    for _ in range(struct.unpack("<I", b[:4])[0]):
        n = struct.unpack("<I", b[q:q + 4])[0]; k = b[q + 4:q + 4 + n].decode(); q += 4 + n + 1; r[k] = struct.unpack("<d", b[q:q + 8])[0]; q += 8
    return r

def modelos():
    out = ["do local pasta = Instance.new('Folder'); pasta.Name = 'Modelos'; pasta.Parent = RS"]
    # só o que está na lista do default.project.json: um modelo esquecido lá não vai para o jogo, e aqui também não pode aparecer
    lista = json.load(open(os.path.join(AQUI, "..", "..", "default.project.json")))["tree"]["ReplicatedStorage"]["Modelos"]
    extra = os.environ.get("MODELOS_EXTRA") # pasta com candidatos, só para a folha de fotos (PARTES=auras-<filtro>): nunca vai para o jogo
    for arq in sorted(os.path.basename(v["$path"]) for v in lista.values() if isinstance(v, dict)) + (sorted(os.path.join(extra, a) for a in os.listdir(extra) if a.endswith(".rbxmx")) if extra else []):
        out.append("do local P, D = { [0] = pasta }, {}"); conta = [0]; ids = {}; depois = []; extras = []
        def anda(item, pai):
            conta[0] += 1; k = conta[0]; ids[item.get("referent")] = k
            ps = []
            for e in item.find("Properties"):
                if e.tag == "BinaryString":
                    extras.extend("P[%d]:SetAttribute(%s, %r)" % (k, json.dumps(n), v) for n, v in atributos(e.text).items())
                    continue
                if e.tag == "Ref":
                    if e.text != "null": depois.append((k, e.get("name"), e.text))
                    continue
                v = valor(e)
                if v is not None and not v.endswith("= nil"): ps.append("%s = %s" % (NOME.get(e.get("name"), e.get("name")), v))
            out.append("D[%d] = { '%s', %d, { %s } }" % (k, item.get("class"), pai, ", ".join(ps)))
            for f in item.findall("Item"): anda(f, k)
        for item in ET.parse(os.path.join(AQUI, arq)).getroot().findall("Item"): anda(item, 0)
        out.append("for i, d in ipairs(D) do local o = Instance.new(d[1]); for k, v in pairs(d[3]) do o[k] = v end; P[i] = o end")
        out += ["P[%d].%s = P[%d]" % (k, n, ids[r]) for k, n, r in depois]
        out += extras
        out.append("for i, d in ipairs(D) do P[i].Parent = P[d[2]] end end")
    return "\n".join(out + ["end"])
