#!/usr/bin/env python3
"""Mede as rotinas por quadro do cliente no simulador e diz de que arquivo é cada uma. Uso: medir_quadros.py <luau> [ilha|mar|gigante]"""
import os, re, runpy, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__)); luau, place = sys.argv[1], (sys.argv + ["ilha"])[2]
run, PERFIL = subprocess.run, "perfil" in sys.argv
def spy(cmd, **k):
    text = open(cmd[1], encoding="utf-8").read(); first = next(i for i, l in enumerate(text.split("\n"), 1) if "SIM.module(" in l or "SIM.script(" in l); text = text.replace('-- Medidor:', 'local LUGAR, FIRST, CONTAR = "%s", %d, %s -- Medidor:' % (place, first, 'false' if PERFIL else 'true'), 1); open(cmd[1], "w", encoding="utf-8").write(text)
    name, start = "?", 0; owner = []
    for i, l in enumerate(text.split("\n"), 1):
        m = re.search(r'SIM\.(?:module|script)\([^"]*(?:"LocalScript", |"Script", )?"(\w+)", function\(script\)', l)
        if m: name, start = m[1], i
        owner.append((name, i - start))
    try: r = run(["stdbuf", "-oL", cmd[0], *(["--profile=2000"] if PERFIL else ["--codegen"]), "-O2", *cmd[1:]], capture_output=True, text=True, timeout=100, cwd=os.environ.get('TMPDIR') if PERFIL else None)
    except subprocess.TimeoutExpired as e: print("passou do tempo:", (e.stdout or b"").decode()[-1500:]); sys.exit(1)
    print(r.stderr[-1500:])
    for l in r.stdout.split("\n"):
        m = re.match(r"ROTINA (\d+) (.*)", l)
        if m: n, at = owner[int(m[1]) - 1]; print("%-20s ~%-5d %s" % (n, at, m[2]))
        elif re.match(r"TOTAL|SOLTAS|ERRO|.*error", l): print(l)
    if PERFIL: # quem gasta tempo durante a partida toda (servidor + cliente), por função de cima
        import collections; tops = collections.Counter()
        for l in open(os.path.join(os.environ.get("TMPDIR", "."), "profile.out"), encoding="utf-8"):
            us, _, stack = l.rpartition(" ")[0], 0, 0; n, _, rest = l.partition(" "); seen = set()
            for f in rest.strip().split(";"):
                m = re.search(r",([^,]*),(\d+)$", f)
                if m and int(m[2]) >= first:
                    w = owner[int(m[2]) - 1]; seen.add("%s.%s:%d" % (w[0], m[1] or "?", w[1]))
            for w in seen: tops[w] += int(n)
        for w, n in tops.most_common(60): print("%8.0f ms  %s" % (n / 1000, w))
    return r
subprocess.run = spy; sys.argv = ["run_sim.py", luau, os.path.join(HERE, "medir_quadros.luau")]
runpy.run_path(os.path.join(HERE, "run_sim.py"), run_name="__main__")
