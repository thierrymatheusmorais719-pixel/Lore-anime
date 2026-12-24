#!/usr/bin/env python3
"""Trilha do vídeo do meteoro: os sons próprios do jogo nos mesmos tempos do ArtesClient. Uso: python meteoro_mix.py saida.wav [segundos]"""
import subprocess, sys
import numpy as np
from sons import *
LEN = float(sys.argv[2]) if len(sys.argv) > 2 else 10.5
SEALS, SIGNS, FALL = (.26, .44, .61, .77, .93, 1.08, 1.22, 1.42), 1.9, 6.5 # ArtesClient.SEALS e GameConfig (Signs, Fall)
out = np.zeros(int((LEN + 2) * SR))
for i, at in enumerate(SEALS[:-1]): add(out, tsu(.94 + ((i + 1) * 5 % 4) * .045), at, .8)
add(out, tsu_fim(), SEALS[-1], .85)
add(out, queda(FALL - SIGNS), SIGNS, .55); add(out, explosao(), FALL, 1.)
out = drive(out[:int(LEN * SR)], 1.15); out[-SR:] *= np.linspace(1, 0, SR)
subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-", sys.argv[1]], input=(level(out) * 32767).astype("<i2").tobytes(), check=True)
