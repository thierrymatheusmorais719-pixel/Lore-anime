#!/usr/bin/env python3
"""Monta 3-GUIA.md. Cada técnica TEM de ter os 13 itens: se faltar um, este programa para com erro.
Uso: python3 vfx-lab/docs/guia.py"""
import os
ITENS = ["O que é", "Por que existe", "Quando usar", "Instâncias", "Onde criar", "Propriedades que você muda", "Valores para começar", "Código", "Como testar", "Erros comuns", "Como consertar", "Combina com", "Como deixar leve"]
AQUI = os.path.dirname(os.path.abspath(__file__)); partes, tecnicas = [], 0
for bloco in open(os.path.join(AQUI, "guia.txt"), encoding="utf-8").read().split("\n=== ")[1:]:
    titulo, _, corpo = bloco.partition("\n")
    if titulo.startswith("#"): partes.append((titulo + "\n\n" + corpo.strip()).strip()); continue
    campos = [c.strip("\n") for c in corpo.strip().split("\n@ ")]; campos[0] = campos[0].removeprefix("@ ")
    if len(campos) != 13: raise SystemExit("%s: %d itens, precisa de 13" % (titulo, len(campos)))
    tecnicas += 1; partes.append("### %s\n\n" % titulo + "\n".join("%d. **%s.** %s" % (i + 1, n, ("\n" + c if c.startswith("```") else c).replace("\n", "\n   ")) for i, (n, c) in enumerate(zip(ITENS, campos))))
open(os.path.join(AQUI, "3-GUIA.md"), "w", encoding="utf-8").write("\n\n".join(partes) + "\n"); print(tecnicas, "técnicas com os 13 itens")
