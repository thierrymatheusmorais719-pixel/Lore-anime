#!/usr/bin/env python3
"""Lint e conferência da API do jogo, apontados para vfx-lab/src.
Uso: python3 vfx-lab/tools/conferir.py <luau-analyze> <API-Dump.json>"""
import os, sys
AQUI = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(AQUI, "..", "..", "tools"))
import api_check, lint
api_check.DATATYPE_METHODS.add("guarda")  # Escopo:guarda<T>(): o conferidor do jogo não lê função genérica
for nome, m, arg in (("lint", lint, sys.argv[1]), ("api", api_check, sys.argv[2])):
    m.ROOT = os.path.join(AQUI, "..", "src"); sys.argv = [nome, arg]; print("==", nome)
    try: m.main()
    except SystemExit as e: print("saída", e.code)
