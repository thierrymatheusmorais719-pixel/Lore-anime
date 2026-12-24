"""Procura normais zeradas nas malhas de SeaMeshes (no Roblox virariam NaN) e troca pela média das faces vizinhas.
Uso: python3 tools/fauna/normais.py [--so-olhar]"""
import base64, glob, os, re, struct, sys
HERE = os.path.dirname(os.path.abspath(__file__))
FOLDER = os.path.join(HERE, "..", "..", "src", "ReplicatedStorage", "Modules", "SeaMeshes")
ONLY_LOOK = "--so-olhar" in sys.argv
total = 0
def vec(text): return [float(x) for x in text.split(",")]
def fix(match):
    global total
    data = bytearray(base64.b64decode(match[4]))
    n, f = struct.unpack_from("<HH", data, 0)
    bad = {i for i in range(n) if not any(data[4 + i * 12 + 6:4 + i * 12 + 9])}
    if not bad: return match[0]
    total += len(bad)
    print("  %s/%s: %d de %d" % (name, match[1], len(bad), n))
    size = [b - a for a, b in zip(vec(match[2]), vec(match[3]))]
    P = [[v / 65535 * s for v, s in zip(struct.unpack_from("<HHH", data, 4 + i * 12), size)] for i in range(n)]
    add = {i: [0.0, 0.0, 0.0] for i in bad}
    for k in range(f):
        tri = struct.unpack_from("<HHH", data, 4 + n * 12 + k * 6)
        if not bad.intersection(tri): continue
        a, b, c = (P[i] for i in tri)
        u, v = [b[j] - a[j] for j in range(3)], [c[j] - a[j] for j in range(3)]
        cross = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]]
        for i in tri:
            if i in add: add[i] = [p + q for p, q in zip(add[i], cross)]
    for i, d in add.items():
        length = sum(x * x for x in d) ** .5
        d = [x / length for x in d] if length > 1e-12 else [0, 1, 0]
        struct.pack_into("<bbb", data, 4 + i * 12 + 6, *(round(x * 127) for x in d))
    return match[0].replace(match[4], base64.b64encode(bytes(data)).decode())
for path in sorted(glob.glob(os.path.join(FOLDER, "*.luau"))):
    name = os.path.basename(path)[:-5]
    text = open(path, encoding="utf-8").read()
    new = re.sub(r'Name = "(\w+)".*?Min = Vector3\.new\((.*?)\), Max = Vector3\.new\((.*?)\).*?Data = "(.*?)"', fix, text, flags=re.S)
    if new != text and not ONLY_LOOK: open(path, "w", encoding="utf-8").write(new)
print("normais zeradas:", total)
