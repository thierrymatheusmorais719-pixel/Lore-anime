"""Leva peças soltas de efeito dos arquivos do dono do jogo para ReplicatedStorage > Modelos, sem mudar cor, imagem, tamanho nem partícula. Quem toca é o módulo VfxPecas.
Uso (Python com numpy e zstandard):  python pecas.py saber <day1.rbxl> <day2.rbxm> <day3.rbxm> <day4.rbxm>
Cada peça fica com o próprio meio na origem. EmitCount e EmitDelay (quantas partículas saem e quando) vão junto como atributos, do jeito que estão no arquivo."""
import base64, os, struct, sys
import numpy as np
import xml.etree.ElementTree as ET
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from converter import CLASSES, Escritor, cascos, matriz
from ler_rbx import ler
CONTAS = ("EmitCount", "EmitDelay", "EmitDuration")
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
if __name__ == "__main__": globals()[sys.argv[1]](*sys.argv[2:])
