"""A tinta da Kurama do modo chakra: troca o laranja do arquivo por amarelo claro, sem mexer no desenho, nas listras pretas, na boca, nos dentes nem nos olhos.

amarelo(cores, nome) é usada por kurama_chakra.py ao montar. Direto na linha de comando, repinta as malhas já gravadas (uma vez só, sobre as cores do arquivo):
    python amarelo_chakra.py ../../src/ReplicatedStorage/Modules/SeaMeshes
"""
import base64, glob, os, re, struct, sys
import numpy as np

# claridade do ponto no arquivo -> tinta nova: da sombra (mel) à luz (amarelo claro)
LUZ = np.array((60, 100, 140, 180, 225.))
TINTA = np.array(((196, 122, 6), (244, 178, 12), (255, 210, 28), (255, 228, 56), (255, 243, 124.)))
passo = lambda x, a, b: (lambda k: k * k * (3 - 2 * k))(np.clip((x - a) / (b - a), 0, 1))
def amarelo(cor, nome):
    c = np.asarray(cor, float); alto, baixo = c.max(1), c.min(1); viva = (alto - baixo) / np.maximum(alto, 1)
    matiz = np.where(c[:, 0] >= alto, 60 * (c[:, 1] - c[:, 2]) / np.maximum(alto - baixo, 1), 180) # só o que vai do vermelho ao amarelo
    luz = c @ (.30, .59, .11); novo = np.column_stack([np.interp(luz, LUZ, TINTA[:, i]) for i in range(3)])
    k = passo(alto, 70, 130) * passo(viva, .2, .4) * (1 - passo(matiz, 62, 75))
    if nome.startswith(("Cabeca", "Mandibula", "DobraMandibula")): k = k * passo(matiz, 17, 25) # a boca é vermelha de brasa: fica
    if nome.startswith("Olhos"): k = k * 0
    return c + (novo - c) * k[:, None]
def main(pasta):
    for f in glob.glob(os.path.join(pasta, "Kurama[0-9]*.luau")):
        def troca(m):
            raw = bytearray(base64.b64decode(m[3])); n = struct.unpack_from("<H", raw)[0]; v = np.frombuffer(raw, np.uint8, n * 12, 4).reshape(n, 12).copy()
            v[:, 9:12] = np.clip(np.round(amarelo(v[:, 9:12], m[1])), 0, 255); raw[4:4 + n * 12] = v.tobytes()
            return 'Name = "%s"%sColor = Color3.fromRGB(%d, %d, %d), Data = "%s"' % (m[1], m[2], *v[:, 9:12].mean(0), base64.b64encode(bytes(raw)).decode())
        s = open(f, encoding="utf-8").read(); s, q = re.subn(r'Name = "([^"]+)"([^"]*?)Color = Color3\.fromRGB\([^)]*\), Data = "([^"]+)"', troca, s); assert q
        open(f, "w", encoding="utf-8").write(s)
if __name__ == "__main__": main(sys.argv[1])
