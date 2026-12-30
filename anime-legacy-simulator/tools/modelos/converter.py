"""Transforma os modelos enviados pelo dono do jogo em arquivos que entram no jogo pelo Rojo (ReplicatedStorage > Modelos).
Uso (Python com numpy e zstandard):  python converter.py portal <Portal.rbxm>
                                      python converter.py kamehameha <Goku-Character-Model-Free.rbxl>
                                      python converter.py agua <WaterSystemV5.rbxl>
                                      python converter.py goku <Goku-Character-Model-Free.rbxl>
                                      python converter.py esferas <RasenganOS.rbxm> <gojo.rbxm>
Malhas, imagens, partículas, cores e tempos saem do arquivo como estão; só mudam o lugar, o tamanho e o que é de física.
Também guarda em cascos.json a forma aproximada de cada malha (a casca de colisão que vem no arquivo), usada só nas fotos fora do Roblox.
"""
import json, os, re, struct, sys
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
CLASSES = {
    "MeshPart": "Anchored CanCollide CanTouch CanQuery CastShadow CFrame Color3uint8 Material MeshId TextureID size InitialSize Transparency Reflectance DoubleSided CollisionFidelity RenderFidelity Massless",
    "Part": "Anchored CanCollide CanTouch CanQuery CastShadow CFrame Color3uint8 Material size Transparency shape Massless",
    "Attachment": "CFrame", "Model": "", "Folder": "",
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
        if c in ("MeshPart", "Part"):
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

if __name__ == "__main__":
    {"portal": portal, "kamehameha": kamehameha, "goku": goku, "agua": agua, "esferas": esferas}[sys.argv[1]](*sys.argv[2:])
