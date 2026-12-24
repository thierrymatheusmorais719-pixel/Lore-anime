#!/usr/bin/env python3
"""Sons próprios do jogo, feitos por conta (nada gravado, nada baixado). Uso: python sons.py [pasta de saída]    precisa de numpy e ffmpeg.
Cada função devolve um som mono em 44,1 kHz; o arquivo sai em .ogg, pronto para enviar ao Roblox (ver AudioConfig.Proprios)."""
import os, subprocess, sys
import numpy as np
SR = 44100
rng = np.random.default_rng(7)

def T(sec): return np.arange(int(sec * SR)) / SR
def noise(sec): return rng.standard_normal(int(sec * SR))
def band(x, lo, hi, soft=.25):
    """Filtro por espectro, com bordas suaves (em oitavas)."""
    f = np.fft.rfftfreq(len(x), 1 / SR) + 1e-6; g = 1 / (1 + (lo / f) ** (2 / soft)) / (1 + (f / hi) ** (2 / soft)); return np.fft.irfft(np.fft.rfft(x) * g, len(x))
def env(t, a, d, p=1.): return np.clip(t / a, 0, 1) ** p * np.exp(-np.maximum(t - a, 0) / d)
def sweep(t, f0, f1, k): # senoide que desce (ou sobe) de f0 para f1
    f = f1 + (f0 - f1) * np.exp(-t / k); return np.sin(2 * np.pi * np.cumsum(f) / SR)
def drive(x, k): return np.tanh(x * k) / np.tanh(k)
def add(out, x, at, gain=1.):
    i = int(at * SR); n = min(len(x), len(out) - i)
    if n > 0: out[i:i + n] += x[:n] * gain
def room(x, sec, wet, lo=120, hi=5200): # cauda de eco, com o agudo sumindo antes
    n = int(sec * SR); r = noise(sec) * np.exp(-T(sec) / (sec * .24)); r = band(r, lo, hi); r /= np.sqrt((r ** 2).sum()); size = len(x) + n
    y = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(r, size), size); y[:len(x)] += x / max(wet, 1e-3) * 1.; return y * wet
def level(x, peak=.92): return x / np.abs(x).max() * peak

def tsu(pitch=1., weight=1.):
    """Um sinal de mão: o ar cortado entre os dedos ("ts") e as palmas que se encontram ("u")."""
    t = T(.2); out = np.zeros(len(t))
    hiss = band(noise(.2), 4200 * pitch, 11500, .2) * (env(t, .012, .017) + .5 * env(np.maximum(t - .028, 0), .006, .02) * (t > .028))
    air = band(noise(.2), 1300 * pitch, 3600 * pitch, .3) * env(np.maximum(t - .016, 0), .012, .024) * (t > .016)
    palm = band(noise(.2), 420 * pitch, 1700 * pitch, .4) * env(np.maximum(t - .034, 0), .0015, .013) * (t > .034)
    body = sweep(t, 330 * pitch, 150 * pitch, .02) * env(np.maximum(t - .034, 0), .002, .022) * (t > .034)
    out = hiss * .62 + air * .75 + palm * 1.25 * weight + body * .55 * weight
    return level(room(drive(out / np.abs(out).max(), 1.7), .22, .16, 500, 7000))
def tsu_fim():
    a = tsu(.82, 1.9); t = T(1.5); out = np.zeros(int(1.6 * SR)); add(out, a, 0, .85)
    add(out, sweep(t, 170, 62, .07) * env(t, .003, .22), .034, .6)
    add(out, band(noise(1.5), 180, 900) * env(t, .01, .14), .034, .9)
    for f in (587, 883, 1174): add(out, np.sin(2 * np.pi * f * t * (1 + .0006 * np.sin(31 * t))) * env(t, .05, .3), .04, .05)
    return level(room(drive(out, 1.2), .9, .2))
def queda(sec=4.6):
    """O meteoro descendo: ronco que cresce, ar rasgado que afina e estalos de rocha."""
    t = T(sec); u = t / sec; grow = .06 + .94 * u ** 2.3
    low = drive(band(noise(sec), 55, 190) * (1 + .5 * np.sin(2 * np.pi * (7 + 9 * u) * t)), .7); mid = band(noise(sec), 160, 640) * (1 + .35 * band(noise(sec), .5, 9) * 9)
    out = level(low, 1) * 1.1 + level(mid, 1) * .62 * u ** .8
    parts = 6 # o rasgo do ar sobe de tom: faixas que se revezam
    for i in range(parts): c = i / (parts - 1); w = np.exp(-((u - c) * parts * .62) ** 2); out += level(band(noise(sec), 700 * 2 ** (c * 2.1), 1250 * 2 ** (c * 2.1)), 1) * w * .42
    for _ in range(60):
        at = sec * rng.random() ** .5; n = T(.07); add(out, band(noise(.07), 700, 6000) * np.exp(-n / .007), at, .09 + .16 * at / sec)
    out *= grow; out[-int(.03 * SR):] *= np.linspace(1, 0, int(.03 * SR)); return level(out, .85)
def explosao(sec=6.):
    """A batida: estalo, soco grave, segunda onda logo atrás, fogo rolando e pedras caindo."""
    t = T(sec); out = np.zeros(int(sec * SR))
    add(out, band(noise(.3), 900, 14000) * np.exp(-T(.3) / .022), 0, .75)
    add(out, drive(sweep(t, 190, 44, .15) * env(t, .002, .6), 3.2), 0, .8); add(out, drive(sweep(t, 110, 38, .3) * env(t, .02, .9), 2.6), .16, .5)
    boom = level(band(noise(sec), 70, 900), 1); add(out, drive(boom * env(t, .004, .7), 4), 0, 1.35)
    swell = np.interp(t, (0, .1, .5, 1.3, 2.6, sec), (0, .3, 1, .55, .22, 0)); wob = 1 + .55 * level(band(noise(sec), 1, 7), 1)
    add(out, level(band(noise(sec), 70, 340), 1) * swell * wob, .05, 1.05); add(out, level(band(noise(sec), 350, 3200), 1) * swell ** 1.4 * wob, .05, .62) # o fogo que rola
    for _ in range(110):
        at = .35 + 4.4 * rng.random() ** 1.7; d = .015 + .05 * rng.random(); n = T(.3); f = 140 + 900 * rng.random() ** 2
        add(out, (band(noise(.3), f, f * 5) + np.sin(2 * np.pi * f * n) * .5) * np.exp(-n / d), at, .09 + .26 * rng.random() * (1 - at / 5.4))
    out = room(drive(out, 1.1), 1.8, .16, 40, 2600)[:int(sec * SR)]; out[-SR:] *= np.linspace(1, 0, SR) ** 1.5; return level(out, .96)

SONS = {"SinalMao": lambda: tsu(), "SinalFim": tsu_fim, "MeteoroQueda": queda, "MeteoroExplosao": explosao}
def save(x, path):
    raw = (np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "6", "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", path], input=raw, check=True)
if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "sons"); os.makedirs(out, exist_ok=True)
    for name, make in SONS.items(): save(make(), os.path.join(out, name + ".ogg")); print("ok", name)
