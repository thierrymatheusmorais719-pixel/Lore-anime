"""Transforma os modelos enviados pelo dono do jogo em arquivos que entram no jogo pelo Rojo (ReplicatedStorage > Modelos).
Uso (Python com numpy e zstandard):  python converter.py portal <Portal.rbxm>
                                      python converter.py kamehameha <Goku-Character-Model-Free.rbxl>
                                      python converter.py agua <WaterSystemV5.rbxl>
                                      python converter.py goku <Goku-Character-Model-Free.rbxl>
                                      python converter.py esferas <RasenganOS.rbxm> <gojo.rbxm>
                                      python converter.py cortes <greenslashos.rbxm>
                                      python converter.py aparencia <Character_Customization.rbxl>
                                      python converter.py bijudama <VFXPack.rbxl>
                                      python converter.py golpes <VFXPack.rbxl>
                                      python converter.py explosao <JaxelosOSExplosion.rbxm>
                                      python converter.py garra <Fire_Slash_Attack_VFX.rbxm>
                                      python converter.py aura <VFXPack.rbxl>
                                      python converter.py sukuna <Sukuna_Spin_kick_OS_.rbxm> <SukunaCleaveVFX.rbxm> <bigfugaboi.rbxm>
Malhas, imagens, partículas, cores e tempos saem do arquivo como estão; só mudam o lugar, o tamanho e o que é de física.
Também guarda em cascos.json a forma aproximada de cada malha (a casca de colisão que vem no arquivo), usada só nas fotos fora do Roblox.
"""
import colorsys, json, os, re, struct, sys
import numpy as np
import xml.etree.ElementTree as ET
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from ler_rbx import giro, ler
AQUI = os.path.dirname(os.path.abspath(__file__))

TIPOS = {
    "bool": "Anchored CanCollide CanTouch CanQuery CastShadow Massless DoubleSided Enabled LockedToPart FlipbookStartRandom WindAffectsDrag FaceCamera Shadows",
    "float": "Transparency Reflectance Brightness Drag LightEmission LightInfluence Rate ShapePartial TimeScale VelocityInheritance ZOffset Width0 Width1 CurveSize0 CurveSize1 TextureLength TextureSpeed Range Angle",
    "int": "Segments",
    "token": "Material shape EmissionDirection FlipbookLayout FlipbookMode Orientation Shape ShapeInOut ShapeStyle TextureMode Face CollisionFidelity RenderFidelity",
    "Vector3": "size InitialSize Acceleration", "Vector2": "SpreadAngle", "CoordinateFrame": "CFrame",
    "NumberRange": "Lifetime Speed RotSpeed Rotation FlipbookFramerate", "NumberSequence": "Size Squash", "ColorSequence": "", "Content": "MeshId TextureID Texture", "Ref": "Attachment0 Attachment1",
}
TIPO = {n: t for t, ns in TIPOS.items() for n in ns.split()}
TIPO.update(AssetId="Content", TextureId="Content", UsePartColor="bool", MeshType="token", Scale="Vector3", Offset="Vector3", VertexColor="Vector3")
CLASSES = {
    "MeshPart": "Anchored CanCollide CanTouch CanQuery CastShadow CFrame Color3uint8 Material MeshId TextureID size InitialSize Transparency Reflectance DoubleSided CollisionFidelity RenderFidelity Massless",
    "Part": "Anchored CanCollide CanTouch CanQuery CastShadow CFrame Color3uint8 Material size Transparency shape Massless",
    "Attachment": "CFrame", "Model": "", "Folder": "",
    "UnionOperation": "Anchored CanCollide CanTouch CanQuery CastShadow CFrame Color3uint8 Material AssetId size InitialSize Transparency UsePartColor Massless",
    "SpecialMesh": "MeshId TextureId MeshType Scale Offset VertexColor", "Decal": "Texture Face Transparency",
    "ParticleEmitter": "Acceleration Brightness Color Drag EmissionDirection Enabled FlipbookFramerate FlipbookLayout FlipbookMode FlipbookStartRandom Lifetime LightEmission LightInfluence LockedToPart Orientation Rate RotSpeed Rotation Shape ShapeInOut ShapePartial ShapeStyle Size Speed SpreadAngle Squash Texture TimeScale Transparency VelocityInheritance WindAffectsDrag ZOffset",
    "Beam": "Attachment0 Attachment1 Brightness Color CurveSize0 CurveSize1 Enabled FaceCamera LightEmission LightInfluence Segments Texture TextureLength TextureMode TextureSpeed Transparency Width0 Width1 ZOffset",
    "PointLight": "Brightness Color Enabled Range Shadows", "SpotLight": "Angle Brightness Color Enabled Face Range Shadows",
}
g = lambda x: "%g" % round(float(x), 5)

def matriz(cf):
    m = np.eye(4); m[:3, :3] = np.array(giro(cf[1])).reshape(3, 3); m[:3, 3] = cf[0]
    return m
def estica(p, k): # partículas e luzes crescem junto com o modelo
    p = dict(p)
    p["Size"] = [[a, b * k, c * k] for a, b, c in p["Size"]]
    p["Speed"] = [v * k for v in p["Speed"]]; p["Acceleration"] = [v * k for v in p["Acceleration"]]; p["ZOffset"] *= k
    return p

class Escritor:
    """Escreve um .rbxmx. `base` é o ponto que vira o meio do modelo; `k`, quanto ele cresce."""
    def __init__(self, objetos, base=None, k=1.0, muda=None):
        self.O, self.inv, self.k, self.muda = objetos, np.linalg.inv(base) if base is not None else np.eye(4), k, muda or (lambda o, p: p)
        self.raiz = ET.Element("roblox", version="4"); self.refs = set()
    def valor(self, pai, nome, v):
        tipo = TIPO.get(nome)
        if nome == "Transparency" and isinstance(v, list): tipo = "NumberSequence"
        if nome == "Color": tipo = "ColorSequence" if isinstance(v, list) else "Color3"
        if nome == "Color3uint8": tipo = "Color3uint8"
        e = ET.SubElement(pai, tipo, name=nome)
        if tipo == "bool": e.text = str(bool(v)).lower()
        elif tipo == "float": e.text = g(v)
        elif tipo in ("int", "token"): e.text = str(v)
        elif tipo in ("Vector3", "Vector2"):
            for eixo, x in zip("XYZ", v): ET.SubElement(e, eixo).text = g(x)
        elif tipo == "CoordinateFrame":
            for n, x in zip(["X", "Y", "Z"] + ["R%d%d" % (a, b) for a in range(3) for b in range(3)], list(v[:3, 3]) + list(v[:3, :3].reshape(9))): ET.SubElement(e, n).text = g(x)
        elif tipo == "NumberRange": e.text = "%s %s" % (g(v[0]), g(v[1]))
        elif tipo in ("NumberSequence", "ColorSequence"): e.text = " ".join(g(x) for ponto in v for x in ponto)
        elif tipo == "Color3":
            for eixo, x in zip("RGB", v): ET.SubElement(e, eixo).text = g(x)
        elif tipo == "Color3uint8": e.text = str(0xFF000000 | round(v[0] * 255) << 16 | round(v[1] * 255) << 8 | round(v[2] * 255))
        elif tipo == "Content":
            m = re.search(r"(\d+)\s*$", v or "")
            ET.SubElement(e, "url" if m else "null").text = "rbxassetid://" + m[1] if m else None
        elif tipo == "Ref": e.text = "R%d" % v if v in self.O else "null"
    def item(self, pai, r, nome=None, filhos=True):
        o = self.O[r]; c = o["c"]
        if c not in CLASSES: return None
        p = dict(o["p"])
        if c in ("MeshPart", "Part", "UnionOperation"):
            m = self.inv @ matriz(p["CFrame"]); m[:3, 3] *= self.k
            p.update(CFrame=m, Anchored=True, CanCollide=False, CanTouch=False, CanQuery=False, Massless=True, CollisionFidelity=2)
            p["size"] = [v * self.k for v in p["size"]]
            if p.get("TextureID") is None: p["TextureID"] = ""
        elif c == "Attachment":
            m = matriz(p["CFrame"]); m[:3, 3] *= self.k; p["CFrame"] = m
        elif c == "ParticleEmitter": p = estica(p, self.k)
        elif c in ("PointLight", "SpotLight"): p["Range"] = min(60, p["Range"] * self.k)
        elif c == "Beam":
            for n in ("Width0", "Width1", "CurveSize0", "CurveSize1", "TextureLength", "ZOffset"): p[n] = p[n] * self.k
        p = self.muda(o, p)
        if p is None: return None
        e = ET.SubElement(pai, "Item", {"class": c, "referent": "R%d" % r}); props = ET.SubElement(e, "Properties")
        ET.SubElement(props, "string", name="Name").text = nome or p.get("Nome") or o["p"].get("Name")
        for n in CLASSES[c].split():
            if n in p: self.valor(props, n, p[n])
        if filhos:
            for f in o["k"]: self.item(e, f)
        return e
    def grava(self, nome):
        ET.indent(self.raiz, " "); ET.ElementTree(self.raiz).write(os.path.join(AQUI, nome), encoding="utf-8", xml_declaration=False)
        print(nome, sum(1 for _ in self.raiz.iter("Item")), "objetos")

def acha(O, nome, classe=None, dentro=None):
    def filhos(r):
        for f in O[r]["k"]:
            yield f; yield from filhos(f)
    return next(r for r in (filhos(dentro) if dentro is not None else O) if O[r]["p"].get("Name") == nome and (not classe or O[r]["c"] == classe))

def cascos(O, SS, cores):
    arq = os.path.join(AQUI, "cascos.json"); todos = json.load(open(arq)) if os.path.exists(arq) else {}
    for r, o in O.items():
        p = o["p"]
        if o["c"] != "MeshPart" or p["Name"] not in cores: continue
        b = SS[p["PhysicalConfigData"][1]]; q = 51; V, F = [], []
        while q + 48 <= len(b):
            q += 40; n = struct.unpack("<I", b[q:q + 4])[0]; q += 8; vs = struct.unpack("<%df" % n, b[q:q + 4 * n]); q += 4 * n
            m = struct.unpack("<I", b[q:q + 4])[0]; q += 4; ix = struct.unpack("<%dI" % m, b[q:q + 4 * m]); q += 4 * m
            k = len(V) // 3; V += [round(v / p["InitialSize"][i % 3] * 999) for i, v in enumerate(vs)]; F += [k + i for i in ix]
        todos[re.search(r"(\d+)$", p["MeshId"])[1]] = {"v": V, "f": F, "c": cores[p["Name"]]}
    json.dump(todos, open(arq, "w"), separators=(",", ":"))

def portal(path):
    """O portal do menu: a boca fica no meio (0,0,0), a frente aponta para -Z e tudo cresce 4,6 vezes (o arco fica com 61 studs de altura)."""
    O, SS = ler(path); m = acha(O, "AncPortal"); boca = acha(O, "Portal", "Part", m)
    base = matriz(O[boca]["p"]["CFrame"]); base = base @ matriz((O[O[boca]["k"][0]]["p"]["CFrame"][0], ("id", 2))) @ np.diag([-1.0, 1, -1, 1])
    w = Escritor(O, base, 4.6); e = w.item(w.raiz, m, "PortalMenu"); w.grava("PortalMenu.rbxmx")
    pedra, raiz = [112, 134, 122], [124, 84, 52]
    cascos(O, SS, {"platform": [88, 118, 98], "PreArc": pedra, "Stupeni": [128, 146, 138], "tree": raiz, "Arc": pedra, "LOW": [98, 124, 108]})

def quadro(p): # ponto do mundo vira a origem; o feixe do arquivo vai para -X, aqui a frente é -Z
    m = np.eye(4); m[:3, 0], m[:3, 1], m[:3, 2], m[:3, 3] = (0, 0, -1), (0, 1, 0), (1, 0, 0), p
    return m
def kamehameha(path):
    """O feixe azul (a segunda versão do arquivo, de brilho 50) em cinco grupos, cada um com a origem no eixo do feixe: Carga (nas mãos), Saida
    (boca), Ponta (fim), Solta (estouro da saída) e Faisca (faíscas ao longo). O código do jogo põe cada grupo no lugar."""
    O, _ = ler(path); pasta = O[acha(O, "WaveCollision")]["up"]; f = O[pasta]["k"]; faixa, feixe = [x for x in f if O[x]["c"] == "Model"][1:3]
    onde = lambda r: np.array(O[r]["p"]["CFrame"][0]); por = lambda n: acha(O, n, None, pasta); partes = O[feixe]["k"]
    A, B = onde(partes[0]), onde(partes[1])
    def muda(o, p):
        if "Brightness" in p: p["Brightness"] = min(p["Brightness"], 50) # o arquivo tem valores de 1000, que viram um borrão branco
        if "Enabled" in p and o["c"] != "PointLight": p["Enabled"] = False # o código liga na hora certa
        return p
    chao = [x for x in f if O[x]["c"] == "Part" and O[x]["p"]["Name"] == "Part"]
    caixa = next(x for x in O[faixa]["k"] if O[x]["p"]["size"][0] > 60); boca = next(x for x in O[faixa]["k"] if any(O[y]["p"]["Name"] == "a0" for y in O[x]["k"]))
    # (grupo, peças, recuo em studs a partir da boca)
    planos = [("Carga", [por("Charge"), por("ChargeGather")], None), ("Saida", [partes[0], partes[3], por("WaveStart")], A), ("Ponta", [partes[1], partes[2], por("WaveCollision")], B),
              ("Solta", [por("Blast"), boca] + chao, A), ("Faisca", [caixa], None)]
    for nome, k in (("Kamehameha", 1.15), ("KamehamehaRapido", 0.62)):
        w = Escritor(O, None, k, muda); raiz = ET.SubElement(w.raiz, "Item", {"class": "Model", "referent": "RAIZ"}); ET.SubElement(ET.SubElement(raiz, "Properties"), "string", name="Name").text = nome
        for i, (grupo, pecas, eixo) in enumerate(planos):
            g_ = ET.SubElement(raiz, "Item", {"class": "Model", "referent": "G%d" % i}); ET.SubElement(ET.SubElement(g_, "Properties"), "string", name="Name").text = grupo
            for r in pecas: # centraliza no eixo do feixe (no arquivo cada peça ficou uns palmos fora) e guarda só o recuo ao longo dele
                p = onde(r).copy()
                if eixo is not None: p[0] = eixo[0]
                w.inv = np.linalg.inv(quadro(p)); w.item(g_, r)
        w.grava(nome + ".rbxmx")

def agua(path):
    """As imagens da água (Gerstner > Appearance). No arquivo a água é meio transparente; no jogo existe a água do Terrain logo embaixo, então aqui a
    imagem vai por cima da cor da peça (AlphaMode Overlay): as mesmas imagens e a mesma cor, sem uma água aparecendo dentro da outra."""
    O, SS = ler(path); r = acha(O, "Appearance", "SurfaceAppearance", acha(O, "Gerstner")); p = O[r]["p"]
    raiz = ET.Element("roblox", version="4"); ps = ET.SubElement(ET.SubElement(raiz, "Item", {"class": "SurfaceAppearance", "referent": "AGUA"}), "Properties")
    ET.SubElement(ps, "string", name="Name").text = "Agua"; ET.SubElement(ps, "token", name="AlphaMode").text = "0"; cor = ET.SubElement(ps, "Color3", name="Color")
    for eixo, x in zip("RGB", p["Color"]): ET.SubElement(cor, eixo).text = g(x)
    for n in ("ColorMap", "MetalnessMap", "NormalMap", "RoughnessMap"): ET.SubElement(ET.SubElement(ps, "Content", name=n), "url").text = p[n]; print("  ", n, p[n])
    ET.ElementTree(raiz).write(os.path.join(AQUI, "Agua.rbxmx"), encoding="utf-8")

def goku(path):
    """O boneco R6Goku: roupa, braços e cabelo separados pelo membro do R6 a que pertencem, cada peça medida a partir do meio do membro. A cabeça, o
    tronco e as pernas lisas e sem textura do arquivo (o manequim) ficam de fora: no jogo quem está embaixo é o corpo do próprio jogador."""
    O, SS = ler(path); m = acha(O, "R6Goku"); k = 2 / 1.9936; meio = np.array(O[acha(O, "Torso", "MeshPart", m)]["p"]["CFrame"][0])
    membros = {"Head": (0, 1.5), "Torso": (0, 0), "Right Arm": (1.5, 0), "Left Arm": (-1.5, 0), "Right Leg": (.5, -2), "Left Leg": (-.5, -2)}
    w = Escritor(O, None, k); raiz = ET.SubElement(w.raiz, "Item", {"class": "Model", "referent": "RAIZ"}); ET.SubElement(ET.SubElement(raiz, "Properties"), "string", name="Name").text = "Goku"
    pasta = {}
    for i, n in enumerate(membros):
        pasta[n] = ET.SubElement(raiz, "Item", {"class": "Folder", "referent": "M%d" % i}); ET.SubElement(ET.SubElement(pasta[n], "Properties"), "string", name="Name").text = n
    for r in O[m]["k"]:
        p = O[r]["p"]
        if not p["TextureID"]: continue
        d = (np.array(p["CFrame"][0]) - meio) * k; n = min(membros, key=lambda q: abs(d[0] - membros[q][0]) * 3 + abs(d[1] - membros[q][1])); base = np.eye(4); base[:3, 3] = meio + np.array(membros[n] + (0,)) / k
        w.inv = np.linalg.inv(base); w.item(pasta[n], r, p["Name"].replace(".", "_")); print("  %-13s %-10s" % (p["Name"], n), np.round(d - np.array(membros[n] + (0,)), 2))
    w.grava("Goku.rbxmx")
    laranja, azul, pele, cabelo = [222, 104, 44], [38, 62, 140], [226, 178, 160], [34, 34, 36]
    cascos({r: O[r] for r in O[m]["k"]}, SS, {**{n: laranja for n in ("Torso.002", "Torso.004", "LeftArm.001", "LeftArm.008", "LeftLeg.001", "LeftLeg.005")}, **{n: azul for n in ("Torso.001", "Torso.003", "LeftArm.002", "LeftArm.003",
        "LeftArm.010", "LeftArm.011", "LeftLeg.002", "LeftLeg.006")}, "LeftLeg.003": [190, 70, 50], "LeftLeg.007": [190, 70, 50], "LeftArm.009": pele, "LeftArm.012": pele, "Head.001": cabelo})

def esferas(rasengan, gojo):
    """As esferas de energia: a do Rasengan e as três do Gojo (azul, vermelha e roxa). Cada uma vira uma peça invisível de 1 stud com as partículas do
    arquivo, no tamanho do arquivo; o tamanho de cada golpe é conta do OrbeModelo. O boneco que vinha segurando a esfera fica de fora."""
    for path, nome, novo in ((rasengan, "Rasengan", "OrbeRasengan"), (gojo, "Blue", "OrbeAzul"), (gojo, "Red", "OrbeVermelho"), (gojo, "HollowPurple", "OrbeRoxo")):
        O, _ = ler(path); r = acha(O, nome, "Part"); base = np.eye(4); base[:3, 3] = O[r]["p"]["CFrame"][0]
        def muda(o, p):
            if o["c"] == "Part": p["Transparency"] = 1
            if "Brightness" in p: p["Brightness"] = min(p["Brightness"], 50)
            return p
        w = Escritor(O, base, 1, muda); w.item(w.raiz, r, novo); w.grava(novo + ".rbxmx")

def cortes(path):
    """Os três cortes verdes do Zoro (SlashVFX4, 5 e 6). Em cada um a origem é o meio do círculo do corte, +Y é o eixo em que ele gira e -Z é a frente no
    meio do giro. Peças: Arco (as faixas de luz, que giram), Folha (as folhas de corte) e Brasa (faíscas e fumaça em volta). A quantidade de
    partículas de cada estouro (EmitCount) vai em Rate, porque aqui nada fica ligado: quem solta é o VfxZoro.
    Ficam de fora, para o clique ser leve: metade das brasas dos dois primeiros cortes, as repetidas da mesma peça e as duas imagens em grade 4x2 e 3x4;
    e as malhas de vento, que só têm imagem dentro do plugin em que o efeito foi feito."""
    O, _ = ler(path); eixo = lambda m, i: np.array(m)[:3, i]
    for i, nome in enumerate(("SlashVFX4", "SlashVFX5", "SlashVFX6")):
        grupo = acha(O, nome, "Model"); arcos, todos = [], []
        def anda(r):
            for f in O[r]["k"]: todos.append(f); anda(f)
        anda(grupo)
        for r in todos: # cada Beamslash vai de Start a End girando em volta do próprio eixo
            k = {O[f]["p"].get("Name"): f for f in O[r]["k"]} if O[r]["c"] == "Model" else {}
            if "Start" not in k or not any(O[f]["c"] == "Beam" for a in O[k["Start"]]["k"] for f in [a] + O[a]["k"]): continue
            A, B = matriz(O[k["Start"]]["p"]["CFrame"]), matriz(O[k["End"]]["p"]["CFrame"]); R = A[:3, :3].T @ B[:3, :3]
            arcos.append((k["Start"], A, np.degrees(np.arctan2(R[0, 2], R[0, 0]))))
        sinal = 1 if sum(a[2] for a in arcos) > 0 else -1; print(nome, "giros", [round(a[2]) for a in arcos])
        y = sum(eixo(a[1], 1) for a in arcos) * sinal; y /= np.linalg.norm(y); meio = np.mean([a[1][:3, 3] for a in arcos], axis=0); frente = np.zeros(3)
        for r, A, g_ in arcos[:4]: # a barriga do arco no meio do giro (abs: sempre pelo sentido da maioria)
            at = next(O[f]["p"]["CFrame"] for f in O[r]["k"] if O[f]["c"] == "Attachment" and O[f]["p"]["Name"] == "0"); d = A[:3, :3] @ np.array(giro(at[1])).reshape(3, 3)[:, 0]
            v = np.radians(abs(g_) / 2); frente += d * np.cos(v) + np.cross(y, d) * np.sin(v)
        z = -(frente - y * (frente @ y)); z /= np.linalg.norm(z); base = np.eye(4); base[:3, 0], base[:3, 1], base[:3, 2], base[:3, 3] = np.cross(y, z), y, z, meio
        vistos = set()
        def muda(o, p):
            if o["c"] == "ParticleEmitter":
                if p["FlipbookLayout"] == 4:
                    grade = (p["FlipbookSizeX"], p["FlipbookSizeY"])
                    if grade not in ((4, 4), (2, 2)): return None
                    p["FlipbookLayout"] = 2 if grade == (4, 4) else 1
                chave = (o["up"], p["Name"]); p["Texture"] = p["TextureContent"]
                if O[o["up"]]["p"]["Name"].lower().startswith("spec") and chave in vistos and p["Name"] != "Sideways Spec 4": return None
                vistos.add(chave); p["Rate"] = float((o["p"].get("AttributesSerialize") or {}).get("EmitCount", 1)); p["Brightness"] = min(p["Brightness"], 50)
            if o["c"] == "Beam": p["Texture"] = p["TextureContent"]; p["Brightness"] = min(p["Brightness"], 2.2) # o arquivo tem 10: no clique, um golpe atrás do outro, tampava o personagem
            if o["c"] in ("Part", "Attachment", "Beam", "ParticleEmitter"): return p
        w = Escritor(O, base, 1, muda); raiz = ET.SubElement(w.raiz, "Item", {"class": "Model", "referent": "RAIZ"}); ET.SubElement(ET.SubElement(raiz, "Properties"), "string", name="Name").text = "CorteZoro%d" % (i + 1)
        for r, A, g_ in arcos: w.item(raiz, r, "Arco")
        w.item(raiz, acha(O, "Slashformori", "Part", grupo), "Folha"); salto = 1 if i == 2 else 2
        for n in ("Specs", "tuffspecs"):
            pecas = sorted((f for f in O[acha(O, n, "Model", grupo)]["k"] if O[f]["c"] == "Part"), key=lambda f: O[f]["p"]["Name"])
            for f in pecas[::salto]: w.item(raiz, f, "Brasa")
        w.grava("CorteZoro%d.rbxmx" % (i + 1))

def aparencia(path):
    """As peças de vestir da tela de personalizar: uma pasta por tipo, um modelo por opção, e cada peça medida a partir do membro do R6 em que vai
    (atributo não: o nome da peça é o nome do membro). Os blocos invisíveis que só serviam de régua no arquivo ficam de fora. Rostos e cores não são
    peças: os números das imagens estão em AparenciaConfig. A raça "Dwarf" do arquivo fica de fora: é só um cilindro solto na frente do quadril."""
    O, SS = ler(path); conteudo = acha(O, "Content", "Folder"); w = Escritor(O); raiz = ET.SubElement(w.raiz, "Item", {"class": "Folder", "referent": "RAIZ"})
    ET.SubElement(ET.SubElement(raiz, "Properties"), "string", name="Name").text = "Aparencia"; conta = [0]
    def caixa(pai, classe, nome):
        conta[0] += 1; e = ET.SubElement(pai, "Item", {"class": classe, "referent": "C%d" % conta[0]}); ET.SubElement(ET.SubElement(e, "Properties"), "string", name="Name").text = nome; return e
    def pecas(r):
        if "CFrame" in O[r]["p"] and "size" in O[r]["p"]: yield r
        for f in O[r]["k"]: yield from pecas(f)
    membros = {"Head": (0, 1.5, 0), "Torso": (0, 0, 0), "Right Arm": (1.5, 0, 0), "Left Arm": (-1.5, 0, 0), "Right Leg": (.5, -2, 0), "Left Leg": (-.5, -2, 0)}
    def membro(tipo, nome):
        if tipo in ("Hair", "FacialHair", "Hats", "Races"): return "Head"
        n = nome.lower().replace(" ", "").replace("righarm", "rightarm") # um dos nomes veio sem o "t"
        return next((m for m in membros if n.startswith(m.lower().replace(" ", ""))), "Torso")
    cores = {}
    for tipo, pasta in (("Hair", "Cabelo"), ("FacialHair", "Barba"), ("Hats", "Chapeu"), ("Back", "Costas"), ("Shirts", "Camisa"), ("Pants", "Calca"), ("Races", "Raca")):
        g_ = caixa(raiz, "Folder", pasta); fonte = acha(O, tipo, "Folder", conteudo)
        for m in sorted(O[fonte]["k"], key=lambda r: O[r]["p"]["Name"]):
            nome = O[m]["p"]["Name"]
            if nome in ("Human", "Dwarf"): continue
            ps = list(pecas(m)); regua = next(r for r in ps if O[r]["p"]["Name"] in ("Handle", "Torso")); base = matriz(O[regua]["p"]["CFrame"]); e = caixa(g_, "Model", nome)
            for r in ps:
                p = O[r]["p"]
                if p["Transparency"] >= 1: continue
                onde = membro(tipo, p["Name"]); d = np.eye(4)
                if tipo in ("Shirts", "Pants"): d[:3, 3] = membros[onde] # a régua dessas é o tronco; das outras, o próprio membro
                w.inv = np.linalg.inv(base @ d); filho = w.item(e, r, onde, False)
                for f in O[r]["k"]:
                    if O[f]["c"] in ("SpecialMesh", "Decal"): w.item(filho, f)
                if O[r]["c"] == "MeshPart": cores[p["Name"]] = [round(255 * v) for v in p["Color3uint8"]] if not p["TextureID"] else [92, 78, 70]
                print("  %-7s %-6s %-10s" % (pasta, nome, onde), np.round((w.inv @ matriz(p["CFrame"]))[:3, 3], 2))
    w.grava("Aparencia.rbxmx")

def bijudama(path):
    """O fogo da explosão da Bijudama: o efeito "Meteor" do pacote (o número 28 da folha de teste). A origem é o meio da bola de lava, no tamanho do arquivo
    (bola de 10 studs); quem põe no tamanho da explosão, faz crescer e apaga é o VfxDomoLuz.fire. Tudo sai desligado."""
    O, _ = ler(path) # o pacote tem dois com este nome: vale o que traz a bola de lava
    r = next(r for r in O if O[r]["p"].get("Name") == "Meteor" and O[r]["c"] == "Model" and sum(O[f]["c"] == "Part" for f in O[r]["k"]) == 2); base = np.eye(4); base[:3, 3] = next(O[f]["p"]["CFrame"][0] for f in O[r]["k"] if O[f]["c"] == "Part")
    def muda(o, p):
        if "Enabled" in p: p["Enabled"] = False
        if o["c"] == "PointLight": p["Shadows"] = False
        return p
    w = Escritor(O, base, 1, muda); w.item(w.raiz, r, "FogoBijudama"); w.grava("FogoBijudama.rbxmx")

# efeito no jogo: (número na folha de teste, peça do arquivo que carrega as partículas, "estoura" de uma vez ou "fica" ligado, partículas que não entram)
GOLPES = {
    "BolaDeFogo": (77, 6104, "fica", ("Smoke",)), "Hiken": (5, 245, "fica", ()), "Chama": (57, 3551, "fica", ()), "Choque": (27, 2043, "fica", ("ParticleEmitter",)),
    "FogoGrande": (11, 714, "estoura", ()), "AcertoFogo": (67, 5895, "estoura", ()), "GiroFogo": (78, 6144, "estoura", ()),
    "Riscos": (12, 1003, "estoura", ()), "Corte": (72, 6010, "estoura", ()), "Aneis": (44, 2631, "estoura", ()),
    "Faisca": (13, 1166, "estoura", ()), "Estrela": (14, 1174, "estoura", ()), "Soco": (71, 5990, "estoura", ()), "SocoForte": (70, 5967, "estoura", ("Blood",)),
    "Azul": (41, 2580, "estoura", ()), "Escuro": (58, 3560, "estoura", ()), "Impacto": (95, 9541, "estoura", ()), "Estilhaco": (24, 1645, "estoura", ()),
    "Redemoinho": (56, 3537, "fica", ()), "Puxao": (4, 227, "fica", ()), "Bolha": (47, 2657, "estoura", ("Main Spark", "Main Spark 2")), # esses dois usam imagem que só existe no lugar do autor
    "Raios": (26, 2016, "fica", ()), "Tempestade": (19, 1220, "fica", ()), "EstilhacoRoxo": (23, 1639, "estoura", ()),
}
def golpes(path):
    """Os efeitos do pacote usados nos ataques, todos num arquivo só: cada um é uma peça invisível de 1 stud com as partículas do arquivo, desligadas. O que
    estoura leva em Rate quantas partículas soltar (o EmitCount do arquivo; sem ele, uma conta pela quantidade por segundo). Quem usa é o VfxGolpes."""
    O, _ = ler(path); w = Escritor(O); pasta = ET.SubElement(w.raiz, "Item", {"class": "Folder", "referent": "GOLPES"}); ET.SubElement(ET.SubElement(pasta, "Properties"), "string", name="Name").text = "Golpes"
    for nome, (n, r, tipo, fora) in GOLPES.items():
        raiz = r if O[r]["c"] in ("Part", "MeshPart") else next(f for f in O[r]["k"] if O[f]["c"] == "Part"); soma, largo = 0, 0
        def muda(o, p):
            nonlocal soma, largo
            if o["c"] in ("Part", "MeshPart"): p.update(size=[1, 1, 1], Transparency=1, CastShadow=False, shape=1, Massless=True); return p
            if o["c"] == "Attachment": return p
            if o["c"] != "ParticleEmitter" or o["p"]["Name"] in fora: return None
            p["Texture"] = "rbxassetid://" + re.sub(r"\D", "", p["Texture"]); p["Enabled"] = False; anda = max(abs(v) for v in p["Speed"]); a = p.get("AttributesSerialize") or {}
            if tipo == "estoura": p["Rate"] = min(8, a["EmitCount"]) if a.get("EmitCount") else max(1, min(24, round(p["Rate"] * .1))) if anda > 1 else max(1, min(3, round(p["Rate"] * .06)))
            else: p["Rate"] = min(150, p["Rate"]) # o arquivo pede até 2000 por segundo
            soma += p["Rate"]; largo = max(largo, max(b for _, b, _ in p["Size"]) * .7 + 2 * anda * p["Lifetime"][1] * .6)
            return p
        w.muda, w.inv = muda, np.linalg.inv(matriz(O[raiz]["p"]["CFrame"])); classe = O[raiz]["c"]; O[raiz]["c"] = "Part"; w.item(pasta, raiz, nome); O[raiz]["c"] = classe
        print("  %-11s nº %-3d %-8s %5.0f partículas  %5.1f studs" % (nome, n, tipo, soma, largo))
    w.grava("Golpes.rbxmx")

# a explosão da Bijudama (a pasta se chama ExplosaoRosa porque ela já foi rosa): só as três partes "Explosion" do arquivo. (nome no jogo, x e z do meio de cada uma no arquivo). A carga, o projétil, o som e os filtros de tela não entram
EXPLOSAO, CHAO = {152: ("Toque", 1326.5, 96.0), 6: ("Orbe", 1325.6, 263.7), 61: ("Coluna", 1326.6, 561.1)}, 79.7
BAIXA = .6 # a coluna de luz tem 500 studs de alto por 93 de largo no arquivo; aqui, 300 de alto
FUNDO_PRETO = {"15501861373", "8133845150", "18837564141", "76154961046581"} # imagens sem transparência: só servem somadas à luz
PEDRAS = {"136581833933602", "97316834357134"}
def dourada(c, risco=False):
    """As cores da explosão no anime: miolo branco, borda amarelo bem claro e brilho dourado em volta. O roxo do arquivo vira o amarelo claro, o azul vira o dourado,
    cinza ganha um fio de amarelo. O preto vira dourado; só os riscos finos de dentro da coluna (`risco`) ficam num dourado mais forte, para a luz ter contraste."""
    h, s, v = colorsys.rgb_to_hsv(*c)
    if v < .1: return (.96, .74, .34) if risco else (1, .82, .42)
    if s < .12: return (c[0], c[1] * .97, c[2] * .84)
    return colorsys.hsv_to_rgb((43 if h * 360 < 242 else 50) / 360, min(.5, s * .65) if h * 360 < 242 else min(.36, s * .45), 1)
def explosao(path):
    """Cada parte sai com a origem no chão, no meio dela, no tamanho do arquivo (a esfera tem 100 studs). Tudo desligado: quem põe no tamanho, acende em ordem e apaga é o VfxExplosaoRosa."""
    O, SS = ler(path); w = Escritor(O); pasta = ET.SubElement(w.raiz, "Item", {"class": "Folder", "referent": "EXPLOSAO"}); ET.SubElement(ET.SubElement(pasta, "Properties"), "string", name="Name").text = "ExplosaoRosa"
    for r, (nome, x, z) in EXPLOSAO.items():
        alto = BAIXA if nome == "Coluna" else 1
        def muda(o, p):
            c = o["c"]; deitada = c in ("Part", "MeshPart") and abs(p["CFrame"][1, 0]) > .9 # peças em pé cujo comprimento é o X
            if c in ("Part", "MeshPart"):
                m = p["CFrame"].copy(); m[1, 3] *= alto; t = list(p["size"])
                if alto != 1 and max(t) > 300: t[t.index(max(t))] *= alto
                p.update(CFrame=m, size=t, CastShadow=False, Color3uint8=dourada(p["Color3uint8"]), Reflectance=0)
            elif c == "Attachment":
                m = p["CFrame"].copy(); m[0, 3] *= alto if abs(m[0, 3]) > 100 and abs(m[2, 3]) < 1 and O[o["up"]]["c"] == "Part" and O[o["up"]]["p"]["Name"] != "BeamWind" else 1; p["CFrame"] = m
            elif c in ("ParticleEmitter", "Beam"):
                img = re.sub(r"\D", "", p["Texture"]); p["Enabled"] = False; p["Transparency"] = [[a, min(1, max(0, b)), 0] for a, b, _ in p["Transparency"]]
                if img == "113958093145382": img = "14447188478"; p["Color"] = [[a, .4, .5, 1, e] for a, *_, e in p["Color"]] # este brilho já é azul na própria imagem: no lugar, o outro brilho do mesmo arquivo
                p["Texture"] = "rbxassetid://" + img if img else ""
                for n in ("Size", "Squash"): # o arquivo repete o último ponto no mesmo instante
                    if p.get(n): p[n] = [q for i, q in enumerate(p[n]) if i + 1 == len(p[n]) or p[n][i + 1][0] > q[0]]
                if img not in PEDRAS: p["Color"] = [[a, *dourada((b, d, e), c == "ParticleEmitter"), f] for a, b, d, e, f in p["Color"]]
                if img not in FUNDO_PRETO: p["LightEmission"] = max(0, min(.75, p["LightEmission"])) # toda somada à luz, na frente do céu claro ela sumia
                if c == "Beam": return p
                p["Speed"] = [v * alto if v > 400 else v for v in p["Speed"]]; a = p.get("AttributesSerialize") or {}
                if "EmitDuration" not in a: p["Nome"], p["Rate"] = "Uma", a.get("EmitCount", 1) # nasce de uma vez só: Rate diz quantas
            return p
        base = np.eye(4); base[:3, 3] = (x, CHAO, z); w.muda, w.inv = muda, np.linalg.inv(base); w.item(pasta, r, nome)
    w.grava("ExplosaoRosa.rbxmx")
    arq = os.path.join(AQUI, "cascos.json"); todos = json.load(open(arq)) # a casca destas malhas vem num formato fechado: para a foto, formas parecidas, feitas pela miniatura do catálogo
    pi = np.pi; esfera = lambda t, y: (np.sqrt(max(0, .25 - y * y)) * np.cos(t), y, np.sqrt(max(0, .25 - y * y)) * np.sin(t))
    def fita(pontos): # pontos = pares (borda de cima, borda de baixo)
        return [c for par in pontos for p in par for c in p], [k for i in range(len(pontos) - 1) for k in (2 * i, 2 * i + 1, 2 * i + 2, 2 * i + 1, 2 * i + 3, 2 * i + 2)]
    anel = lambda r, y, de, ate, n=40: [tuple((q * np.cos(t), h, q * np.sin(t)) for q, h in zip(r(i, t), y(i, t))) for i in range(n + 1) for t in [de + (ate - de) * i / n]]
    riscos = lambda n, grosso, longo: [[(esfera(t, y + g), esfera(t, y - g)) for i in range(15) for t in [k * 2.4 + longo * i / 14] for g in [grosso * np.sin(pi * i / 14) + .001]] for k in range(n) for y in [-.44 + .88 * k / (n - 1)]]
    formas = {
        "119622513058728": riscos(13, .02, 2.6), "6553177537": riscos(17, .024, 3.6),
        "643098245": [anel(lambda i, t: (.5 if i % 2 else .43, .3), lambda i, t: (.5 if i % 2 else .2, -.5), 0, 2 * pi, 36)], "903888897": [anel(lambda i, t: (.4, .5 if i % 2 else .46), lambda i, t: (.5, -.5 if i % 2 else .1), 0, 2 * pi, 36)],
        "13643725880": [anel(lambda i, t: (.5, .5), lambda i, t: (.5, -.5), 0, 2 * pi)], "1474874211": [anel(lambda i, t: (.5, .47), lambda i, t: (.2 * np.sin(pi * i / 14), -.3 * np.sin(pi * i / 14)), k * 2.1, k * 2.1 + 1.6, 14) for k in range(3)],
        "94786095125597": [anel(lambda i, t: (.5, .33), lambda i, t: (.5, -.5), 0, 2 * pi)], "4681227436": [anel(lambda i, t: (.5, .45), lambda i, t: (.5 - .5 * i / 40, -.5 + .3 * i / 40), 0, 5.2)],
    }
    for malha, fitas in formas.items():
        V, F = [], []
        for pontos in fitas: v, k = fita(pontos); F += [len(V) // 3 + i for i in k]; V += [round(float(c) * 999) for c in v]
        todos[malha] = {"v": V, "f": F, "c": [255, 255, 255]}
    json.dump(todos, open(arq, "w"), separators=(",", ":"))

def garra(path):
    """O clique da forma de Quatro Caudas (VfxGarra): o corte de fogo do arquivo do dono. As três imagens de corte (New42, New90 e New132) viram as quatro garras;
    as chamas, os riscos e o círculo de faíscas saem como no arquivo. Nada fica ligado: Rate diz quantas partículas cada estouro solta."""
    O, _ = ler(path); base = matriz(next(O[r]["p"]["CFrame"] for r in O if O[r]["c"] == "Part" and any(O[f]["c"] == "PointLight" for f in O[r]["k"])))
    quantas = {"Moving Forward Line": 1, "Circle10": 1, "Fire Dispersing": 3, "Glowing sharp flame": 3}
    def muda(o, p):
        if "Enabled" in p: p["Enabled"] = False
        if o["c"] == "PointLight": p["Shadows"] = False
        if o["c"] == "Attachment" and not o["k"]: return None
        if o["c"] == "ParticleEmitter": p["Rate"] = quantas.get(o["p"]["Name"], 0)
        return p
    w = Escritor(O, base, 1, muda); w.item(w.raiz, next(r for r in O if O[r]["c"] == "Model"), "GarraFogo"); w.grava("GarraFogo.rbxmx")

def aura(path):
    """A aura vermelha das Quatro Caudas: o efeito 38 da folha de teste do pacote ("Kaioken x20"), chamas em ponta que sobem em volta do corpo. Quem liga e segue a fera é o QuatroCaudas."""
    O, _ = ler(path); r = next(r for r in O if O[r]["p"].get("Name") == "Kaioken x20" and O[r]["c"] == "Part")
    def muda(o, p):
        if o["c"] == "PointLight": return None
        if o["c"] == "Part": p.update(size=[1, 1, 1], Transparency=1, CastShadow=False)
        if "Enabled" in p: p["Enabled"] = False
        if o["c"] == "ParticleEmitter": p["Texture"] = "rbxassetid://" + re.sub(r"\D", "", p["Texture"])
        return p
    w = Escritor(O, matriz(O[r]["p"]["CFrame"]), 1, muda); w.item(w.raiz, r, "AuraRubra"); w.grava("AuraRubra.rbxmx")

def sukuna(chute, cleave, fuga, pilar):
    """Os golpes do Sukuna (VfxSukuna), dos três arquivos do dono. Cada momento do golpe vira uma peça invisível com os emissores dele, cada um no seu ponto:
    SukunaChute = Corpo (no tronco de quem chuta) e Acerto (no chão, onde o pé desce); SukunaCleave = Preparo, Braco e Solta; SukunaFuga = Flecha (ponta na origem, voa para -Z) e Chao;
    SukunaPilar = Coluna (cortina de chamas, estouros do chão e raios; meio do chão na origem, em pé) e Raios (a caixa de faíscas em volta).
    Rate diz quantas partículas cada estouro solta (o EmitCount do arquivo); na flecha, que fica ligada, é a do arquivo."""
    def mundo(O, r): # no arquivo há ponto dentro de ponto e pasta dentro de ponto: aqui vale o lugar final
        if O[r]["c"] in ("Part", "MeshPart"): return matriz(O[r]["p"]["CFrame"])
        u = O[r]["up"]
        return mundo(O, u) @ matriz(O[r]["p"]["CFrame"]) if O[r]["c"] == "Attachment" else mundo(O, u)
    def dentro(O, r):
        for f in O[r]["k"]: yield f; yield from dentro(O, f)
    def peca(w, pai, r, nome, base, solta, tamanho=(1, 1, 1), ritmo=None, lugar=None):
        O = w.O; e = ET.SubElement(pai, "Item", {"class": "Part", "referent": "P%d" % r}); props = ET.SubElement(e, "Properties"); ET.SubElement(props, "string", name="Name").text = nome
        for n, v in dict(Anchored=True, CanCollide=False, CanTouch=False, CanQuery=False, CastShadow=False, Massless=True, CFrame=np.eye(4) if lugar is None else lugar, size=tamanho, Transparency=1).items(): w.valor(props, n, v)
        pontos = {}
        for f in dentro(O, r):
            if O[f]["c"] != "ParticleEmitter": continue
            u = O[f]["up"]
            while O[u]["c"] not in ("Attachment", "Part", "MeshPart"): u = O[u]["up"]
            if O[u]["c"] == "Part" and u != r: continue # emissor espalhado numa caixa: vai na peça própria dele
            alvo = e
            if O[u]["c"] == "Attachment":
                if u not in pontos:
                    a = pontos[u] = ET.SubElement(e, "Item", {"class": "Attachment", "referent": "A%d" % u}); q = ET.SubElement(a, "Properties"); ET.SubElement(q, "string", name="Name").text = O[u]["p"]["Name"].strip() or "Ponto"; w.valor(q, "CFrame", np.linalg.inv(base) @ mundo(O, u))
                alvo = pontos[u]
            p = O[f]["p"]; guarda = dict(p); p["Texture"] = "rbxassetid://" + re.sub(r"\D", "", p["Texture"])
            if p.get("FlipbookLayout") == 4: p["FlipbookLayout"] = {2: 1, 4: 2, 8: 3}[p["FlipbookSizeX"]] # "Custom" de 4 por 4 é a grade 4x4 comum
            if ritmo: p["Rate"] = min(p["Rate"], ritmo(p))
            if solta: p["Enabled"] = False; p["Rate"] = max(1, round((p.get("AttributesSerialize") or {}).get("EmitCount", 1)))
            w.item(alvo, f, "".join(c for c in p["Name"] if c.isalnum()) or "Emissor"); O[f]["p"] = guarda
        return e
    def modelo(w, nome):
        m = ET.SubElement(w.raiz, "Item", {"class": "Model", "referent": nome}); ET.SubElement(ET.SubElement(m, "Properties"), "string", name="Name").text = nome; return m
    def eixo(p): m = np.eye(4); m[:3, 3] = p; return m
    # o chute
    O, _ = ler(chute); w = Escritor(O); m = modelo(w, "SukunaChute"); t = O[acha(O, "12", "Attachment")]["up"]
    peca(w, m, t, "Corpo", matriz(O[t]["p"]["CFrame"]), True); h = acha(O, "Hit", "Part"); q = mundo(O, acha(O, "sukunahit1", "Attachment"))[:3, 3]
    peca(w, m, h, "Acerto", eixo((q[0], 0, q[2])), True); w.grava("SukunaChute.rbxmx")
    # o cleave
    O, _ = ler(cleave); w = Escritor(O); m = modelo(w, "SukunaCleave"); base = matriz(O[acha(O, "HumanoidRootPart", "Part")]["p"]["CFrame"])
    for nome, ponto in (("Preparo", "Prepare"), ("Solta", "Release")): peca(w, m, acha(O, ponto, "Attachment"), nome, base, True)
    b = O[acha(O, "StartupArm", "Attachment")]["up"]; peca(w, m, b, "Braco", matriz(O[b]["p"]["CFrame"]), True)
    n = acha(O, "Smoke", "Part"); peca(w, m, n, "Neblina", base, True, O[n]["p"]["size"]); w.grava("SukunaCleave.rbxmx")
    # a flecha de fogo: as faixas de luz ficam presas em pontos de uma peça só
    O, _ = ler(fuga); w = Escritor(O); m = modelo(w, "SukunaFuga"); n = acha(O, "walahimainpart"); base = eixo(O[n]["p"]["CFrame"][0]); e = peca(w, m, n, "Flecha", base, False)
    for f in dentro(O, acha(O, "arou")):
        if O[f]["c"] != "Beam": continue
        for k in ("Attachment0", "Attachment1"):
            u = O[f]["p"][k]; a = ET.SubElement(e, "Item", {"class": "Attachment", "referent": "R%d" % u}); q = ET.SubElement(a, "Properties"); ET.SubElement(q, "string", name="Name").text = "Faixa"; w.valor(q, "CFrame", np.linalg.inv(base) @ mundo(O, u))
        w.item(e, f, "Faixa")
    n = acha(O, "flor", "Part"); peca(w, m, n, "Chao", matriz(O[n]["p"]["CFrame"]), False, O[n]["p"]["size"]); w.grava("SukunaFuga.rbxmx")
    # a explosão da flecha: o pilar de fogo. No arquivo as cortinas são duas, iguais e no mesmo lugar: aqui vai uma
    O, _ = ler(pilar); w = Escritor(O); m = modelo(w, "SukunaPilar"); n = acha(O, "PillarOfFire", "Part"); base = matriz(O[n]["p"]["CFrame"]); centro = eixo((base[0, 3], 0, base[2, 3]))
    poucas = lambda p: 14 / p["Lifetime"][1] if p["Lifetime"][1] < 0.3 else 70 # centenas de partículas iguais no mesmo ponto não mudam a imagem, só pesam
    e = peca(w, m, n, "Coluna", base, False, O[n]["p"]["size"], poucas, np.linalg.inv(centro) @ base); vistos = {}
    for f in dentro(O, n):
        if O[f]["c"] != "Beam": continue
        p = O[f]["p"]; pontos = [np.linalg.inv(base) @ mundo(O, p[k]) for k in ("Attachment0", "Attachment1")]; onde = tuple(round(float(v)) for v in pontos[0][:3, 3])
        if (onde, p["Texture"]) in vistos: continue
        vistos[onde, p["Texture"]] = True
        p["Brightness"], p["LightEmission"] = (1.1, 0.35) if p["LightEmission"] > 0.5 else (1.5, 0) # no arquivo é 3 e tudo soma luz: as chamas viravam um tubo branco
        p["Transparency"] = [[0, 0, 0], [0.55, 0.05, 0], [1, 1, 0]] # a ponta de cima some no ar, em vez de acabar cortada
        for k, q0 in zip(("Attachment0", "Attachment1"), pontos):
            if p[k] in vistos: continue
            vistos[p[k]] = True; a = ET.SubElement(e, "Item", {"class": "Attachment", "referent": "R%d" % p[k]}); q = ET.SubElement(a, "Properties"); ET.SubElement(q, "string", name="Name").text = "Faixa"; w.valor(q, "CFrame", q0)
        w.item(e, f, "Faixa")
    c = next(f for f in O[n]["k"] if O[f]["c"] == "Part"); q = matriz(O[c]["p"]["CFrame"]); peca(w, m, c, "Raios", q, False, O[c]["p"]["size"], poucas, np.linalg.inv(centro) @ q); w.grava("SukunaPilar.rbxmx")

if __name__ == "__main__":
    {"portal": portal, "kamehameha": kamehameha, "goku": goku, "agua": agua, "esferas": esferas, "cortes": cortes, "aparencia": aparencia, "bijudama": bijudama, "golpes": golpes, "explosao": explosao, "garra": garra, "aura": aura, "sukuna": sukuna}[sys.argv[1]](*sys.argv[2:])
