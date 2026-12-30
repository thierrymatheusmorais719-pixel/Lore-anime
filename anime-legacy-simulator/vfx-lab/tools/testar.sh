#!/bin/bash
# Todos os testes do laboratório, em paralelo. Uso: bash vfx-lab/tools/testar.sh <luau> <API-Dump.json>
cd "$(dirname "$0")" || exit 1; t=$(mktemp -d)
for p in R6 R15 jogo semmalha; do (timeout 115 python3 -B rodar.py "$1" "$2" testes.luau $p >"$t/$p" 2>&1) & done; wait
cat "$t"/*; rm -r "${t:?}"
