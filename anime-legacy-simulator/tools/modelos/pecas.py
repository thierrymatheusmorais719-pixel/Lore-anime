"""Leva peças soltas de efeito dos arquivos do dono do jogo para ReplicatedStorage > Modelos, sem mudar cor, imagem, tamanho nem partícula. Quem toca é o módulo VfxPecas.
Uso (Python com numpy e zstandard):  python pecas.py saber <day1.rbxl> <day2.rbxm> <day3.rbxm> <day4.rbxm>
Cada peça fica com o próprio meio na origem. EmitCount e EmitDelay (quantas partículas saem e quando) vão junto como atributos, do jeito que estão no arquivo."""
import base64, os, struct, sys
import numpy as np
import xml.etree.ElementTree as ET
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from converter import CLASSES, Escritor, cascos, matriz
from ler_rbx import ler
CONTAS = ("EmitCount", "EmitDelay", "EmitDuration", "EffectDuration", "Width0_Start", "Width0_End", "Width1_Start", "Width1_End", "Transparency_Scale_Start", "Transparency_Scale_End")
FALTA = {"Orientation": 0, "Brightness": 1.0, "Squash": [[0, 0, 0], [1, 0, 0]], "FlipbookStartRandom": False, "FlipbookFramerate": [1, 1], "WindAffectsDrag": False}

def atributos(d): # o formato do Roblox: quantos, e para cada um o nome, o tipo 6 (número) e o valor
    b = struct.pack("<I", len(d))
    for k, v in d.items(): b += struct.pack("<I", len(k)) + k.encode() + b"\x06" + struct.pack("<d", v)
    return base64.b64encode(b).decode()
class Pecas(Escritor):
    def item(self, pai, r, nome=None, filhos=True):
        o = self.O[r]
        if o["c"] == "SurfaceAppearance": # nos arquivos novos a imagem vem com o nome terminado em Content
            for k in ("ColorMap", "MetalnessMap", "NormalMap", "RoughnessMap"): o["p"].setdefault(k, o["p"].get(k + "Content"))
        if o["c"] == "MeshPart":
            for k in ("MeshId", "TextureID"): o["p"][k] = o["p"].get(k) or o["p"].get({"MeshId": "MeshContent", "TextureID": "TextureContent"}[k]) or ""
        for k, v in FALTA.items():
            if o["c"] == "ParticleEmitter": o["p"].setdefault(k, v)
        for k in CLASSES.get(o["c"], "").split():
            if o["p"].get(k, 0) is None: del o["p"][k]
        e = super().item(pai, r, nome, filhos)
        conta = {k: float(v) for k, v in (o["p"].get("AttributesSerialize") or {}).items() if k in CONTAS and isinstance(v, (int, float))} if isinstance(o["p"].get("AttributesSerialize"), dict) else {}
        if e is not None and conta: ET.SubElement(e.find("Properties"), "BinaryString", name="AttributesSerialize").text = atributos(conta)
        return e
def acha(O, nome, classe=None, dentro=None):
    def desce(r):
        for f in O[r]["k"]: yield f; yield from desce(f)
    lista = desce(dentro) if dentro is not None else O
    return next(r for r in lista if O[r]["p"].get("Name") == nome and (classe is None or O[r]["c"] == classe))
def peca(w, pasta, r, nome=None, base=None): # `base` = o ponto que vira a origem (sem ele, o meio da própria peça)
    w.inv = np.linalg.inv(matriz(w.O[r]["p"]["CFrame"]) if base is None else base); return w.item(pasta, r, nome)
def pasta(w, nome, classe="Folder", pai=None):
    e = ET.SubElement(w.raiz if pai is None else pai, "Item", {"class": classe, "referent": "P" + nome}); ET.SubElement(ET.SubElement(e, "Properties"), "string", name="Name").text = nome; return e

def saber(d1, d2, d3, d4):
    raiz = None
    for arq, conjunto, nomes in ((d1, "LightAxes", "appear appearhandle disappear reappear trail RealAxe"), (d2, "FlameGrant", "granting grantanend"), (d2, "GoldenVow", "goldenstart halfbakedvowaura goldenvow"),
                                 (d3, "Dragonwound", "ProjSlash fx jump slash"), (d4, "LightThrust", "SpinPart fx initial")):
        O, SS = ler(arq); desloca = 0 if raiz is None else max(int(e.get("referent")[1:]) for e in raiz.iter("Item") if e.get("referent")[1:].isdigit()) + 1
        O = {r + desloca: dict(o, k=[f + desloca for f in o["k"]], p={k: (v + desloca if k in ("Attachment0", "Attachment1") else v) for k, v in o["p"].items()}) for r, o in O.items()}
        w = Pecas(O)
        if raiz is None: raiz = pasta(w, "Saber"); dono = w
        g = pasta(w, conjunto, pai=raiz); de = acha(O, conjunto, "Folder")
        for n in nomes.split(): peca(w, g, acha(O, n, "Part", de))
        if arq == d1 and conjunto == "LightAxes": # a Excalibur que a personagem do arquivo segura, no espaço da mão direita (lâmina para -Z)
            mao = matriz(O[next(r for r in O if O[r]["p"].get("Name") == "RightHand" and O[r]["c"] == "MeshPart")]["p"]["CFrame"]); cabo = acha(O, "Excaliba", "MeshPart"); m = pasta(w, "Excalibur", "Model", raiz)
            for r in [cabo] + [f for f in O[cabo]["k"] if O[f]["c"] == "MeshPart"]: w.inv = np.linalg.inv(mao); w.item(m, r, "Lamina", False)
            for f in O[cabo]["k"]: O[f]["p"]["Name"] = "Excaliba" if O[f]["c"] == "MeshPart" else ""
            cascos(O, SS, {"Excaliba": [255, 255, 255]}) # forma aproximada, só para as fotos
    dono.grava("Saber.rbxmx")
def aizen(lugar): # a cena do despertar do Aizen: as peças soltas (Aizen.rbxmx) e a câmera e os óculos quadro a quadro (AizenDados.luau). O boneco, a roupa e os scripts do arquivo não entram
    from converter import camera, cortes_de, grava_dados, milesimos
    from scipy.spatial.transform import Rotation, Slerp
    from collections import OrderedDict
    O, SS = ler(lugar); w = Pecas(O); raiz = pasta(w, "Aizen"); N = lambda r: O[r]["p"].get("Name"); topo = lambda n: next(r for r in O if N(r) == n and O[r]["c"] in ("Part", "MeshPart") and O.get(O[r]["up"], {}).get("c") == "Workspace")
    cam, corpo, novo = (next(r for r in O if N(r) == n and O[r]["c"] == "Model") for n in ("Aizen Cam", "Aizen Player", "aizen new"))
    lente = acha(O, "Camera", "Part", cam); luz = topo("Light"); outra = acha(O, "other", "Part", luz); hog = topo("Hogyoku")
    def so(r, *classes): O[r]["k"] = [k for k in O[r]["k"] if O[k]["c"] in classes] # fica só o efeito
    so(lente, "Attachment"); braco = acha(O, "Right Arm", "Part", novo); so(braco, "Attachment")
    pai = O[outra]["up"]; O[pai]["k"].remove(outra)
    for r in (lente, braco, luz, outra): O[r]["p"]["Transparency"] = 1
    for o in O.values(): # a grade "Custom" do arquivo é uma das comuns
        if o["p"].get("FlipbookLayout") == 4: print("grade", o["p"]["FlipbookSizeX"], o["p"]["FlipbookSizeY"]); o["p"]["FlipbookLayout"] = {2: 1, 4: 2, 8: 3}[o["p"]["FlipbookSizeX"]]
    for r, nome in ((lente, "Lente"), (topo("Leaves"), "Folhas"), (luz, "Luz"), (outra, "Fagulhas"), (topo("Starry"), "Estrelas"), (braco, "Cacos"), (hog, "Hogyoku")): peca(w, raiz, r, nome)
    w.grava("Aizen.rbxmx")
    seq = lambda m: acha(O, "KeyframeSequence", "KeyframeSequence", m); casa = np.linalg.inv(matriz(O[acha(O, "HumanoidRootPart", "Part", corpo)]["p"]["CFrame"])); TOTAL = 448
    def quadros(ts, Ms, corta): # um valor a cada 1/60 s; não mistura os dois lados de um corte
        f = np.array(ts) * 60; R = Slerp(f, Rotation.from_matrix([m[:3, :3] for m in Ms])); P = np.array([m[:3, 3] for m in Ms]); saida = []
        for q in np.arange(TOTAL).clip(f[0], f[-1]):
            i = min(int(np.searchsorted(f, q, "right")) - 1, len(f) - 2); m = np.eye(4)
            if corta and np.linalg.norm(P[i + 1] - P[i]) > 1.5: m = Ms[i]
            else: m[:3, :3] = R(q).as_matrix(); m[:3, 3] = [np.interp(q, f, P[:, a]) for a in range(3)]
            saida.append(m)
        return saida
    ts, C = camera(O, seq(cam), casa @ matriz(O[acha(O, "HumanoidRootPart", "Part", cam)]["p"]["CFrame"])); q = milesimos(quadros(ts, C, True), 24); c = cortes_de(q); print("cortes da câmera", c)
    j = acha(O, "Glasses", "Motor6D", corpo); c0, c1 = (matriz(O[j]["p"][k]) for k in ("C0", "C1")); ts, G = camera(O, seq(corpo), np.eye(4), peca="Glasses"); volta = np.linalg.inv(c0 @ np.linalg.inv(c1))
    G = quadros(ts, [c0 @ g @ np.linalg.inv(c1) @ volta for g in G], False); G = [g @ np.linalg.inv(G[0]) for g in G]; print("óculos", [(i, G[i][:3, 3].round(1).tolist()) for i in range(0, 200, 12)])
    D = OrderedDict(Cena=OrderedDict(dura=7.45, corta=[x / 60 for x in c]))
    grava_dados("Aizen", D, ["GERADO por tools/modelos/pecas.py (aizen) a partir do arquivo do dono do jogo. Não editar à mão.", "camera e Oculos = 8 números por quadro, 60 por segundo, em milésimos (posição, giro, abertura). Oculos = o quanto eles saem do lugar em volta da cabeça."],
        ["Dados.Cena.camera = { %s }" % ", ".join(map(str, q)), "Dados.Cena.Oculos = { %s }" % ", ".join(map(str, milesimos(G, 0)))])
def ichigo(lugar): # o ataque da Bankai (osichigo): só a câmera, em volta do corpo (IchigoFinalDados.luau). O arquivo não tem efeito nem som; o texto dele não entra
    from converter import camera, cortes_de, grava_dados, milesimos
    from scipy.spatial.transform import Rotation, Slerp
    from collections import OrderedDict
    O, SS = ler(lugar); lente, corpo = acha(O, "Camichigo", "Model"), acha(O, "ichigofullbringbankai", "Model"); chao = lambda m: matriz(O[acha(O, "HumanoidRootPart", "Part", m)]["p"]["CFrame"])
    ts, C = camera(O, acha(O, "ichigocam", "KeyframeSequence", lente), np.linalg.inv(chao(corpo)) @ chao(lente)); f = np.array(ts) * 60; P = np.array([m[:3, 3] for m in C]); R = Slerp(f, Rotation.from_matrix([m[:3, :3] for m in C])); q = np.arange(int(14.12 * 60) + 1).clip(f[0], f[-1]); M_ = []
    for x in q:
        i = min(int(np.searchsorted(f, x, "right")) - 1, len(f) - 2); m = np.eye(4)
        if np.linalg.norm(P[i + 1] - P[i]) > 2.5: m = C[i] # corte: não mistura os dois lados
        else: m[:3, :3] = R(x).as_matrix(); m[:3, 3] = [np.interp(x, f, P[:, a]) for a in range(3)]
        M_.append(m)
    def fov(x): # a abertura do Moon Animator, em quadros de 24 por segundo
        K = [(0, 24.94, 0), (260, 24.94, 1), (289, 36.66, 0), (294, 42.98, 1), (298, 57.41, 0), (999, 57.41, 0)]; i = max(j for j in range(len(K) - 1) if K[j][0] <= x); a, b = K[i], K[i + 1]; u = (x - a[0]) / (b[0] - a[0]); return a[1] + (b[1] - a[1]) * (u * u * (3 - 2 * u) if a[2] else u)
    n = milesimos(M_, [fov(x * .4) for x in q]); c = cortes_de(n, 2500); print("cortes da câmera", c, "quadros", len(M_))
    grava_dados("IchigoFinal", OrderedDict(Cena=OrderedDict(dura=14.1, corta=[x / 60 for x in c])), ["GERADO por tools/modelos/pecas.py (ichigo) a partir do arquivo do dono do jogo. Não editar à mão.", "camera = 8 números por quadro, 60 por segundo, em milésimos (posição, giro, abertura)."], ["Dados.Cena.camera = { %s }" % ", ".join(map(str, n))])
def tanjiro(lugar): # a cena do despertar do Tanjiro (tanjirothing): peças em Tanjiro.rbxmx; câmera, lugares e o corte de fogo em TanjiroDados.luau. O boneco e o plugin de efeitos do arquivo não entram
    from converter import camera, cortes_de, grava_dados, milesimos
    from scipy.spatial.transform import Rotation, Slerp
    from collections import OrderedDict
    O, SS = ler(lugar); w = Pecas(O); raiz = pasta(w, "Tanjiro"); N = lambda r: O[r]["p"].get("Name"); topo = lambda n, c=("Part", "Model"): next(r for r in O if N(r) == n and O[r]["c"] in c and O.get(O[r]["up"], {}).get("c") == "Workspace")
    corpo, lente, fogo = topo("awakening animation"), topo("AnimCam"), topo("FireSlash"); chao = lambda m: matriz(O[acha(O, "HumanoidRootPart", "Part", m)]["p"]["CFrame"]); casa = np.linalg.inv(chao(corpo)); cabeca = acha(O, "Head", "Part", corpo); testa = np.linalg.inv(matriz(O[cabeca]["p"]["CFrame"]))
    for o in O.values():
        if o["p"].get("FlipbookLayout") == 4: o["p"]["FlipbookLayout"] = {2: 1, 4: 2, 8: 3}[o["p"]["FlipbookSizeX"]]
        if o["c"] in ("Part", "MeshPart"): o["p"].update(CanCollide=False, CanTouch=False, CanQuery=False, CastShadow=False)
    def junta(r, outras): # peças que andam juntas viram uma só: as outras entram na primeira
        for x in outras: O[O[x]["up"]]["k"].remove(x); O[r]["k"].append(x); O[x]["up"] = r
    lugar_de = OrderedDict(); onde = lambda r, de=casa: de @ matriz(O[r]["p"]["CFrame"])
    def poe(r, nome, no=None, de=casa): lugar_de[nome] = onde(r, de) if no is None else de @ no; O[r]["p"]["Name"] = nome; peca(w, raiz, r, nome)
    alto = lambda r, p: (lambda m: (m.__setitem__((slice(3), 3), p), m)[1])(matriz(O[r]["p"]["CFrame"])) # onde o Moon Animator põe a peça enquanto ela aparece
    for n, p in (("aura", (-145.9398, 1.3294, 56.8117)), ("VFXFloor", (-146.437, .3505, 58.2093))): r = topo(n); poe(r, {"aura": "Aura", "VFXFloor": "Chao"}[n], alto(r, p))
    poe(topo("Part"), "Fundo")
    olhos = acha(O, "FH", "MeshPart", cabeca); poe(olhos, "OlhosFechados", de=testa)
    aberto = next(k for r in O[corpo]["k"] if N(r) == "Accessory (MeshPartAccessory)" for k in O[r]["k"] if O[k]["c"] == "MeshPart"); O[aberto]["k"] = []; poe(aberto, "OlhosAbertos", de=testa)
    ar = [k for k in O[cabeca]["k"] if N(k) in ("breathright2", "breathleft1", "3", "4")]; junta(ar[0], ar[1:]); poe(ar[0], "Respira", de=testa)
    lados = [k for k in O[fogo]["k"] if O[k]["c"] == "Part"]; soltos = [k for k in lados if N(k) in ("Main", "Part", "Particles")]; miolo = next(k for k in soltos if N(k) == "Particles")
    luz = acha(O, "PointLight", "PointLight", miolo); a = O[acha(O, "PartIcleProperties", None, luz)]["p"]["AttributesSerialize"]; O[luz]["k"] = []; O[luz]["p"].update(Brightness=a["PLBrightness"][0][1], Range=a["PLRange"][0][1], Color=tuple(a["PLColor"][0][1:])) # vai de 1 a 0 em 1 s
    junta(miolo, [k for k in soltos if k != miolo]); poe(miolo, "Explosao")
    D = OrderedDict(); cortes = []
    for n in ("FireSlash", "Slash"): # cada corte é uma malha com 16 desenhos em fila: um por vez, uma volta só na vida dela
        r = next(k for k in lados if N(k) == n); a = O[acha(O, "PartIcleProperties", None, r)]["p"]["AttributesSerialize"]; im = sorted(O[acha(O, "MeshFlipbooks", None, r)]["k"], key=lambda k: int(N(k))); molde = acha(O, "RenderTemplate", "Part", r); g = lambda k: a[k][0]
        gira = Rotation.from_euler("y", g("RotY"), degrees=True) * Rotation.from_euler("x", g("RotX"), degrees=True) * Rotation.from_euler("z", g("RotZ"), degrees=True); m = matriz(O[r]["p"]["CFrame"]); m[:3, :3] = m[:3, :3] @ gira.as_matrix()
        O[acha(O, "Mesh", "SpecialMesh", molde)]["p"]["Scale"] = [a["Size" + e][0][1] for e in "XYZ"]; O[acha(O, "Decal", "Decal", molde)]["p"].update(Texture=O[im[0]]["p"]["Texture"], Transparency=1); nome = {"FireSlash": "CorteFogo", "Slash": "CorteBrasa"}[n]; poe(molde, nome, m)
        cortes.append(OrderedDict(peca=nome, dura=round(g("Lifetime"), 3), brilho=a["Brightness"], cor=a["Color"], some=a["Transparency"], fila=[O[k]["p"]["Texture"] for k in im]))
    r = next(k for k in lados if N(k) == "BeamSlash"); molde = acha(O, "RenderTemplate", "Part", r); faixa = acha(O, "Beam", "Beam", molde); a = O[acha(O, "PartIcleProperties", None, faixa)]["p"]["AttributesSerialize"]; giro = O[next(k for k in O[r]["k"] if N(k) == "PartIcleProperties")]["p"]["AttributesSerialize"]["RotSpeedY"]
    im = sorted(O[acha(O, "BeamFlipbooks", None, faixa)]["k"], key=lambda k: int(N(k))); some = O[acha(O, "1", "Configuration", faixa)]["p"]["AttributesSerialize"]["Transparency"]; O[faixa]["k"] = []
    O[faixa]["p"].update({k: a[k][0][1] for k in ("Width0", "Width1", "CurveSize0", "CurveSize1")}, FaceCamera=a["FaceCamera"], Segments=int(a["Segments"][0][1]), Texture=O[im[0]]["p"]["Texture"], Transparency=[[t, v, 0] for t, v, _ in some]); poe(molde, "Faixa")
    D["Faixa"] = OrderedDict(dura=round(a["BeamLifetime"][0], 3), gira=giro, vida=1, fila=[O[k]["p"]["Texture"] for k in im]); w.grava("Tanjiro.rbxmx")
    fim = 231; ts, C = camera(O, next(r for r in O if N(r) == "KeyframeSequence_1" and O[r]["c"] == "KeyframeSequence"), casa @ matriz(O[acha(O, "Root", "Part", lente)]["p"]["CFrame"]) @ matriz(O[acha(O, "Cam", "Motor6D", lente)]["p"]["C0"]), peca="Cam"); f = np.array(ts) * 60; P = np.array([m[:3, 3] for m in C]); R = Slerp(f, Rotation.from_matrix([m[:3, :3] for m in C])); M_ = []
    for x in np.arange(fim + 1).clip(f[0], f[-1]):
        i = min(int(np.searchsorted(f, x, "right")) - 1, len(f) - 2); m = np.eye(4)
        if np.linalg.norm(P[i + 1] - P[i]) > 2.5: m = C[i] # corte: não mistura os dois lados
        else: m[:3, :3] = R(x).as_matrix(); m[:3, 3] = [np.interp(x, f, P[:, e]) for e in range(3)]
        M_.append(m)
    n = milesimos(M_, [float(np.interp(x, [0, 60, 67, 102, 119, 132, 157, 230], [40, 35, 80, 75, 40, 70, 65, 60])) for x in range(fim + 1)]); c = cortes_de(n, 2500); print("cortes da câmera", c, "saltos", np.linalg.norm(np.diff(np.array(n).reshape(-1, 8)[:, :3], axis=0), axis=1).max())
    lua = lambda m: "CF(%s)" % ", ".join("%g" % round(float(v), 4) for v in list(m[:3, 3]) + list(m[:3, :3].ravel()))
    D = OrderedDict([("Cena", OrderedDict(dura=3.85, corta=[x / 60 for x in c]))] + list(D.items()))
    grava_dados("Tanjiro", D, ["GERADO por tools/modelos/pecas.py (tanjiro) a partir do arquivo do dono do jogo. Não editar à mão.", "camera = 8 números por quadro, 60 por segundo, em milésimos (posição, giro, abertura). Lugar = onde cada peça fica, a partir do corpo (Olhos e Respira: a partir da cabeça).", "Cortes e Faixa = os desenhos em fila do corte de fogo; curvas em { tempo, valor, folga } e cores em { tempo, r, g, b }."],
        ["Dados.Lugar = { %s }" % ", ".join("%s = %s" % (k, lua(v)) for k, v in lugar_de.items()), "Dados.Cortes = {"] + ["\t{ %s }," % ", ".join("%s = %s" % (k, curva(v)) for k, v in x.items()) for x in cortes] + ["}", "Dados.Cena.camera = { %s }" % ", ".join(map(str, n))])
    d = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "src", "ReplicatedStorage", "Modules", "TanjiroDados.luau"); x = open(d, encoding="utf-8").read().replace("local CF, V = CFrame.new, Vector3.new", "local CF = CFrame.new"); open(d, "w", encoding="utf-8").write(x)
def curva(v):
    if isinstance(v, str): return '"%s"' % v
    return "{ %s }" % ", ".join(map(curva, v)) if isinstance(v, (list, tuple)) else "%g" % v
def crimson(lugar): # o clique do Ichigo: os quatro cortes do arquivo Crimson String (CortesRubros.rbxmx). Origem = o meio do corpo de quem corta, na hora do corte, com a frente em -Z
    from converter import camera
    O, SS = ler(lugar); w = Pecas(O); raiz = pasta(w, "CortesRubros"); N = lambda r: O[r]["p"].get("Name"); dono = acha(O, "Caster", "Model"); casa = matriz(O[acha(O, "HumanoidRootPart", "Part", dono)]["p"]["CFrame"])
    ts, T = camera(O, acha(O, "Crimson String", "KeyframeSequence", dono), np.eye(4), peca="Torso"); j = acha(O, "RootJoint", "Motor6D", dono); c0, c1 = matriz(O[j]["p"]["C0"]), matriz(O[j]["p"]["C1"])
    for o in O.values():
        if o["p"].get("FlipbookLayout") == 4: o["p"]["FlipbookLayout"] = {2: 1, 4: 2, 8: 3}[o["p"]["FlipbookSizeX"]]
        if o["c"] == "PointLight": # quanto a luz dura está num valor animado dentro dela
            v = next((O[k]["p"]["AttributesSerialize"] for k in o["k"] if O[k]["c"] == "RayValue"), {}); o["p"]["AttributesSerialize"] = {"EmitDelay": v.get("EmitDelay", 0), "EffectDuration": v.get("Duration", .3)}; o["p"]["Brightness"] = v.get("_START_VALUE", 1)
    for k, nome in enumerate(("1 First cut", "2 Second cut", "3 Blocked", "4 Slam"), 1):
        f = acha(O, nome, "Folder"); at = O[f]["p"]["AttributesSerialize"]; t = at["StartsAt"] + at["HitAfter"]; i = min(range(len(ts)), key=lambda i: abs(ts[i] - t)); anda = (c0 @ T[i] @ np.linalg.inv(c1))[:3, 3]; base = casa.copy(); base[:3, 3] += casa[:3, :3] @ np.array([anda[0], 0, anda[2]])
        g = pasta(w, "Corte%d" % k, "Model", raiz); print(nome, at, "andou", anda.round(2), "meio", base[:3, 3].round(2))
        for r in O[f]["k"]:
            if O[r]["c"] != "MeshPart" or N(r) == "Target slides": continue
            print("   ", N(r), matriz(O[r]["p"]["CFrame"])[:3, 3].round(2), sum(1 for _ in O[r]["k"]))
            O[r]["c"] = "Part"; O[r]["p"].update(Transparency=1, Anchored=True, CanCollide=False, CanTouch=False, CanQuery=False, CastShadow=False); peca(w, g, r, base=base)
    w.grava("CortesRubros.rbxmx")
if __name__ == "__main__": globals()[sys.argv[1]](*sys.argv[2:])
