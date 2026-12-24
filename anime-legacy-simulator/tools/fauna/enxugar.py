"""Junta os pontos iguais de uma malha pronta (mesma posição, luz e cor): o desenho não muda e o arquivo fica menor.
Uso: python enxugar.py arquivo.luau ..."""
import base64, re, struct, sys
def slim(m):
    d = base64.b64decode(m.group(1)); n, f = struct.unpack_from("<HH", d, 0); seen, out, new = {}, [], []
    for i in range(n):
        v = d[4 + i * 12:16 + i * 12]
        if v not in seen: seen[v] = len(out); out.append(v)
        new.append(seen[v])
    t = struct.unpack_from("<%dH" % (f * 3), d, 4 + n * 12); tri = [tuple(new[a] for a in t[i:i + 3]) for i in range(0, len(t), 3)]; tri = [a for a in tri if len(set(a)) == 3]
    print(m.start(), n, "->", len(out), "pontos;", f, "->", len(tri), "faces")
    return 'Data = "%s"' % base64.b64encode(struct.pack("<HH", len(out), len(tri)) + b"".join(out) + b"".join(struct.pack("<3H", *a) for a in tri)).decode()
for p in sys.argv[1:]:
    s = open(p, encoding="utf-8").read(); open(p, "w", encoding="utf-8").write(re.sub(r'Data = "([^"]*)"', slim, s))
