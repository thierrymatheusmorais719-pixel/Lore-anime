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

def curve(t, pts): # volume por pontos (milissegundo, dB)
    ms, db = zip(*pts); return 10 ** (np.interp(t * 1000, ms, db) / 20)
def tsu(pitch=1., weight=1.):
    """Um sinal de mão: a manga e os dedos cortando o ar, "tsu". O ar agudo chega primeiro, a batida oca de 1 kHz logo atrás, e some em 0,2 s."""
    t = T(.26); q = lambda lo, hi: level(band(noise(.26), lo * pitch, hi * pitch, .2), 1)
    out = q(2100, 4200) * curve(t, ((0, -60), (15, -33), (45, -8), (62, -3), (90, -10), (120, -18), (200, -32), (240, -60)))
    out += q(4200, 11000) * curve(t, ((0, -60), (15, -36), (50, -10), (62, -9), (90, -18), (200, -36), (240, -60))) * .9
    out += q(1250, 2200) * curve(t, ((0, -60), (30, -20), (50, -9), (80, -9), (120, -20), (240, -60)))
    out += q(780, 1300) * curve(t, ((0, -60), (45, -18), (68, 0), (108, -2), (125, -15), (165, -16), (200, -26), (240, -60))) * 1.25 * weight
    out += q(380, 800) * curve(t, ((0, -60), (45, -20), (62, -9), (110, -11), (200, -22), (240, -60))) * .9 * weight
    out += sweep(t, 420 * pitch, 210 * pitch, .03) * curve(t, ((0, -60), (55, -26), (66, -13), (110, -24), (240, -60))) * weight
    return level(drive(out, 1.1))
def olhos(sec=3.1):
    """Os olhos despertando: um zunido grave que puxa, o corte e a lâmina de metal que fica vibrando no agudo."""
    t = T(sec); hit = .19; u = np.maximum(t - hit, 0); on = (t >= hit) * np.clip(u / .006, 0, 1); out = np.zeros(len(t))
    pull = np.clip(t / .05, 0, 1) * np.where(t < hit, .5 + .5 * t / hit, np.exp(-u / .03))
    out += level(band(noise(sec), 90, 420), 1) * pull * .3 + np.sin(2 * np.pi * (930 + 500 * (t / hit) ** 3 * (t < hit)) * t) * pull * .09
    hold = on * np.interp(u, (0, .12, 1.55, sec), (.8, 1, .72, 0)) ; beat = 1 + .16 * np.sin(2 * np.pi * 6.3 * t) + .08 * np.sin(2 * np.pi * 17 * t)
    glide = 1 - .34 * np.exp(-u / .055) # a lâmina sobe até o tom e para ali
    for f, g in ((2960, .3), (3615, .34), (3790, .13), (4835, .15), (6050, .2), (7420, .07), (10480, .05)):
        out += np.sin(2 * np.pi * np.cumsum(f * glide * (1 + .0012 * np.sin(2 * np.pi * (4 + f % 5) * t))) / SR) * hold * beat * g * np.exp(-u * f / 9000)
    out += level(band(noise(sec), 2300, 7000), 1) * hold * .62 + level(band(noise(sec), 7000, 13000), 1) * hold * .2 * np.exp(-u / .9)
    out += level(band(noise(sec), 110, 900), 1) * hold * (.3 + .25 * np.interp(u, (0, 1.2, 1.7, sec), (0, .1, 1, 0)))
    add(out, level(band(noise(.25), 500, 12000), 1) * np.exp(-T(.25) / .028), hit, .8); add(out, sweep(T(.7), 210, 58, .08) * env(T(.7), .003, .17), hit, .75)
    out = room(drive(out, 1.5), 1.1, .14, 300, 7000)[:len(t)]; out[-int(.7 * SR):] *= np.linspace(1, 0, int(.7 * SR)) ** 1.6; return level(out, .9)
def tsu_fim():
    a = tsu(.82, 1.9); t = T(1.5); out = np.zeros(int(1.6 * SR)); add(out, a, 0, 1.)
    add(out, sweep(t, 170, 62, .07) * env(t, .003, .22), .06, .5)
    add(out, band(noise(1.5), 180, 900) * env(t, .01, .14), .06, .55)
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
def pedras(out, count, start, spread, gain, low=140): # pedras caindo: estalo oco com o seu próprio tom
    end = len(out) / SR
    for _ in range(count):
        at = start + spread * rng.random() ** 1.6; d = .012 + .05 * rng.random(); n = T(.28); f = low + 900 * rng.random() ** 2.2
        add(out, (level(band(noise(.28), f, f * 5), 1) * .6 + np.sin(2 * np.pi * f * n) * .5) * np.exp(-n / d), at, gain * (.3 + .7 * rng.random()) * max(0, 1 - at / end))
def explosao(sec=6.):
    """O meteoro batendo no chão: estalo da rocha, soco grave, o solo se rasgando, terra subindo e pedras caindo para todo lado. Sem fogo."""
    t = T(sec); out = np.zeros(int(sec * SR))
    for at, g in ((0, .8), (.035, .5), (.09, .4)): add(out, level(band(noise(.3), 500, 9000), 1) * np.exp(-T(.3) / .018), at, g)
    add(out, drive(sweep(t, 170, 40, .16) * env(t, .002, .7), 3.2), 0, 1.); add(out, drive(sweep(t, 96, 34, .3) * env(t, .02, 1.), 2.6), .17, .65)
    add(out, drive(level(band(noise(sec), 60, 700), 1) * env(t, .004, .55), 4), 0, 1.15)
    grain = np.clip(level(band(noise(sec), 6, 38), 1), 0, 1) ** 1.4 # o solo rasgando: ronco em solavancos, não um chiado liso
    add(out, level(band(noise(sec), 90, 900), 1) * grain * np.interp(t, (0, .08, .6, 2., 3.6, sec), (0, 1, .8, .35, .1, 0)), .03, 2.6)
    add(out, level(band(noise(sec), 900, 4200), 1) * np.interp(t, (0, .15, .9, 2.4, 4.4, sec), (0, .5, 1, .5, .15, 0)), .05, .2) # terra chovendo
    pedras(out, 150, .3, 4.6, .42)
    out = room(drive(out, 1.1), 1.8, .16, 40, 2400)[:int(sec * SR)]; out[-SR:] *= np.linspace(1, 0, SR) ** 1.5; return level(out, .96)

# ---------------------------------------------------------------- golpes
def fim(x, part=.45): # o fim do som some devagar: sem corte seco nem estalinho
    n = int(len(x) * part); y = x.copy(); y[-n:] *= np.linspace(1, 0, n) ** 1.7; return y
def sala(x, *a): return room(fim(x), *a)
def ar(sec, lo, hi, peak, gain=1.): # algo rápido cortando o ar: a faixa sobe até `peak` (0 a 1) e desce
    t = T(sec); u = t / sec; out = np.zeros(len(t))
    for k in range(5):
        c = k / 4; w = np.exp(-((u - peak) ** 2) / (2 * (.05 + .1 * (1 - c)) ** 2)); f = lo * (hi / lo) ** c
        out += level(band(noise(sec), f * .8, f * 1.5), 1) * w * (1 - .45 * c)
    return level(out * np.sin(np.pi * np.clip(u, 0, 1)) ** .5, gain)
def soco(sec, f0, f1, click, flesh, k=.03): # corpo do soco: batida que desce, estalo da mão e o abafado
    t = T(sec); out = drive(sweep(t, f0, f1, k) * env(t, .0015, sec * .22), 2.4)
    out += level(band(noise(sec), 1500, 6500), 1) * env(t, .0008, .009) * click + level(band(noise(sec), 220, 1300), 1) * env(t, .002, .035) * flesh; return fim(out, .6)
def corte_ar(): return level(ar(.3, 420, 3400, .48), .8)
def toque(): return level(sala(drive(soco(.32, 260, 92, .8, .9), 1.5), .25, .1, 200, 5000), .9)
def peso():
    out = np.zeros(int(.75 * SR)); add(out, soco(.7, 210, 48, 1., 1.2, .05), .0); add(out, fim(sweep(T(.6), 88, 40, .1) * env(T(.6), .01, .2), .6), .015, .9)
    return level(sala(drive(out, 2.), .5, .14, 80, 3800), .95)
def lamina(sec, base, ring, body): # fio da espada: chiado curto e parciais de metal que não se casam
    t = T(sec); out = ar(sec, 1500, 7800, .16, .9)
    for i, m in enumerate((1, 1.52, 2.31, 2.87, 3.94)): out += np.sin(2 * np.pi * base * m * t * (1 + .002 * np.exp(-t / .05))) * env(t, .004, ring / (1 + .5 * i)) * .2 / (1 + .4 * i)
    return out + soco(sec, 190, 80, .3, .7) * body
def hit(): return level(sala(lamina(.42, 2350, .06, .7), .3, .1, 400, 8000), .9)
def crit():
    out = np.zeros(int(.95 * SR)); add(out, lamina(.9, 2900, .2, .9), 0); add(out, fim(sweep(T(.8), 150, 42, .07) * env(T(.8), .002, .22), .6), .02, 1.)
    return level(sala(drive(out, 1.4), .6, .16, 120, 8000), .95)
def dash(): return level(ar(.42, 240, 2300, .3) + ar(.42, 700, 5200, .22, .5), .85)
def bloqueio():
    t = T(.45); out = soco(.45, 320, 130, .5, .8)
    for f, g in ((412, .5), (873, .35), (1390, .22), (2210, .12)): out += np.sin(2 * np.pi * f * t) * env(t, .001, .05) * g
    return level(sala(drive(out, 1.6), .3, .12, 200, 5000), .9)
def aparar():
    t = T(1.3); out = level(band(noise(1.3), 2500, 12000), 1) * env(t, .0006, .012) * .9
    for f, g, d in ((1760, .4, .3), (2637, .42, .42), (3322, .3, .34), (4705, .24, .26), (6120, .14, .18)): out += np.sin(2 * np.pi * f * t) * (1 + .2 * np.sin(2 * np.pi * 9 * t)) * env(t, .001, d) * g
    return level(sala(out + sweep(t, 240, 90, .03) * env(t, .001, .06) * .6, .7, .16, 600, 9000), .9)
def quebra():
    out = np.zeros(int(1.2 * SR)); add(out, soco(.5, 240, 70, 1., 1.), 0, .9)
    for _ in range(46):
        at = .7 * rng.random() ** 2; n = T(.2); f = 1500 + 5200 * rng.random(); add(out, np.sin(2 * np.pi * f * n) * np.exp(-n / (.01 + .04 * rng.random())), at, .3 * (1 - at))
    return level(sala(out, .5, .12, 400, 9000), .92)

# ---------------------------------------------------------------- pancadas grandes
def impacto():
    out = np.zeros(int(1.3 * SR)); add(out, soco(.9, 170, 46, 1., 1.3, .07), 0, 1.2); add(out, level(band(noise(1.2), 90, 1100), 1) * env(T(1.2), .004, .2), 0, .9)
    return level(sala(drive(out, 2.2), .9, .16, 60, 3200), .95)
def pancada():
    out = np.zeros(int(2.1 * SR)); add(out, soco(1.2, 140, 36, 1., 1.4, .1), 0, 1.4); add(out, drive(level(band(noise(1.6), 60, 800), 1) * env(T(1.6), .004, .33), 3), 0, .9); pedras(out, 34, .14, 1.3, .4, 180)
    return level(sala(drive(out, 1.7), 1.1, .15, 50, 2800), .96)
def estouro():
    t = T(2.8); out = np.zeros(len(t)); add(out, level(band(noise(.2), 900, 13000), 1) * np.exp(-T(.2) / .014), 0, .8)
    add(out, drive(sweep(t, 180, 40, .13) * env(t, .002, .5), 3.4), 0, 1.); add(out, drive(level(band(noise(2.8), 70, 1300), 1) * env(t, .004, .42), 4), 0, 1.)
    add(out, level(band(noise(2.8), 60, 420), 1) * np.interp(t, (0, .3, 1.2, 2.8), (0, 1, .4, 0)), .04, .8)
    return level(sala(drive(out, 1.2), 1.4, .17, 45, 3000)[:len(t)] * np.interp(t, (0, 2., 2.8), (1, 1, 0)), .96)

# ---------------------------------------------------------------- elementos
def fogo(sec=1.7):
    t = T(sec); body = np.interp(t, (0, .1, .32, 1., sec), (0, .8, 1, .42, 0)); flick = 1 + .7 * level(band(noise(sec), 5, 24), 1)
    out = level(band(noise(sec), 90, 520), 1) * body * flick * 1.1 + level(band(noise(sec), 520, 3600), 1) * body ** 1.6 * flick * .55 + ar(sec, 160, 1100, .16, .8)
    for _ in range(55): at = .1 + 1.35 * rng.random(); add(out, level(band(noise(.03), 1800, 9000), 1) * np.exp(-T(.03) / .003), at, .1 + .22 * rng.random() * (1 - at / sec))
    return level(sala(drive(out, 1.3), .6, .1, 80, 3600)[:len(t)] * np.interp(t, (0, sec - .3, sec), (1, 1, 0)), .92)
def gelo(sec=1.4):
    t = T(sec); out = ar(sec, 1300, 6500, .1, .5)
    for i in range(70): # cristais crescendo: estalinhos que sobem de tom
        u = rng.random(); at = .02 + .6 * u; n = T(.3); f = (1900 + 3800 * u) * (1 + .3 * rng.random()); add(out, np.sin(2 * np.pi * f * n) * np.exp(-n / (.012 + .05 * rng.random())), at, .1 + .16 * rng.random())
    add(out, level(band(noise(.3), 700, 5000), 1) * np.exp(-T(.3) / .016), .06, .7); add(out, soco(.4, 230, 90, .4, .6), .06, .5)
    return level(sala(out, .9, .2, 900, 9500)[:len(t)] * np.interp(t, (0, sec - .4, sec), (1, 1, 0)), .9)
def raio(sec=1.5):
    t = T(sec); gate = (level(band(noise(sec), 20, 130), 1) > .1).astype(float); gate = np.convolve(gate, np.ones(60) / 60, "same"); fade = env(t, .001, .2)
    buzz = np.sign(np.sin(2 * np.pi * np.cumsum(118 + 60 * level(band(noise(sec), 3, 40), 1)) / SR)); out = level(band(buzz + noise(sec) * .8, 900, 9500), 1) * gate * fade * 1.2
    add(out, level(band(noise(.1), 1200, 15000), 1) * np.exp(-T(.1) / .006), 0, 1.3); add(out, level(band(noise(sec), 60, 480), 1) * env(t, .02, .32), .02, .9)
    return level(sala(drive(out, 1.8), .9, .14, 80, 6000)[:len(t)] * np.interp(t, (0, sec - .4, sec), (1, 1, 0)), .92)
def passaro(sec=1.2): # os raios na mão cantando: dezenas de pios curtos e agudos, que sobem e descem, por cima do chiado elétrico
    t = T(sec); out = np.zeros(len(t)); at = 0.
    while at < sec - .06:
        n = rng.uniform(.018, .045); u = T(n); f0 = rng.uniform(2600, 4300); bend = rng.uniform(500, 1900) * rng.choice((-1, 1))
        f = f0 + bend * np.sin(np.pi * u / n) + 220 * np.sin(2 * np.pi * 95 * u); wave = np.sin(2 * np.pi * np.cumsum(f) / SR)
        add(out, (wave + .35 * np.sin(4 * np.pi * np.cumsum(f) / SR)) * np.sin(np.pi * u / n) ** .7, at, rng.uniform(.45, 1)); at += rng.uniform(.009, .026)
    gate = (level(band(noise(sec), 30, 170), 1) > .05).astype(float); gate = np.convolve(gate, np.ones(40) / 40, "same")
    out = level(out, 1) + level(band(noise(sec), 2200, 13000), 1) * gate * .5 + level(band(noise(sec), 90, 420), 1) * .16
    return level(drive(out, 1.4) * np.interp(t, (0, .01, sec - .12, sec), (0, 1, 1, 0)), .85)
def energia(sec=1.8):
    t = T(sec); up = 1 - np.exp(-t / .35); body = np.interp(t, (0, .12, .9, sec), (0, 1, .55, 0)); out = np.zeros(len(t))
    for m, g in ((1, .6), (1.5, .4), (2.01, .3), (3.02, .16), (4.03, .1)): out += np.sin(2 * np.pi * np.cumsum((95 + 75 * up) * m * (1 + .01 * np.sin(2 * np.pi * 7 * t))) / SR) * g
    out = drive(out * (1 + .4 * np.sin(2 * np.pi * (13 + 9 * up) * t)), 1.4) * body + level(band(noise(sec), 600, 4200), 1) * body ** 2 * .4 + ar(sec, 260, 2400, .12, .7)
    return level(sala(out, .9, .18, 150, 6000)[:len(t)] * np.interp(t, (0, sec - .4, sec), (1, 1, 0)), .9)
def sombra(sec=1.8): # sopro que anda para trás, um coro grave desafinado e o baque abafado
    t = T(sec); out = level(band(noise(sec), 120, 900), 1) * np.interp(t, (0, .34, .4, 1.1, sec), (.05, 1, .35, .2, 0)) * .9
    for f, g in ((61, .7), (64.7, .55), (92, .35), (97.5, .3), (137, .18)): out += np.sin(2 * np.pi * f * t + 2.2 * np.sin(2 * np.pi * f * .5 * t)) * g * np.interp(t, (0, .3, .5, 1.3, sec), (0, .6, 1, .45, 0))
    add(out, soco(.9, 120, 34, .3, 1.2, .09), .36, 1.4); return level(sala(drive(out, 1.9), 1.1, .2, 50, 2400)[:len(t)] * np.interp(t, (0, sec - .4, sec), (1, 1, 0)), .92)
def vento(sec=1.1):
    t = T(sec); out = ar(sec, 260, 2600, .24, 1.) + ar(sec, 900, 6800, .36, .45); hum = np.sin(2 * np.pi * np.cumsum(620 + 260 * np.sin(np.pi * np.clip(t / .6, 0, 1))) / SR) * np.interp(t, (0, .2, .7, sec), (0, .16, .05, 0))
    return level(sala(out + hum, .5, .12, 300, 6000)[:len(t)] * np.interp(t, (0, sec - .3, sec), (1, 1, 0)), .88)
def espada(): # corte limpo: o ar fino primeiro e o fio cantando atrás
    out = np.zeros(int(.7 * SR)); add(out, ar(.26, 1100, 8200, .42, 1.), 0); add(out, lamina(.5, 2900, .09, .15), .05, .4); return level(sala(out, .4, .12, 600, 9000), .88)
def chute():
    out = np.zeros(int(.9 * SR)); add(out, ar(.24, 200, 1900, .6, .8), 0); add(out, soco(.6, 190, 52, .9, 1.4, .05), .13, 1.3); return level(sala(drive(out, 1.8), .5, .13, 70, 3400), .94)
def despertar():
    t = T(2.8); out = np.zeros(len(t)); add(out, ar(.6, 140, 2600, .85, .9), 0); add(out, energia(2.), .4, .8); add(out, drive(sweep(T(2.), 130, 38, .16) * env(T(2.), .002, .6), 3), .48, 1.1)
    add(out, level(band(noise(1.), 300, 8000), 1) * env(T(1.), .001, .09), .48, .8); return level(sala(out, 1.2, .16, 60, 5000)[:len(t)] * np.interp(t, (0, 2.2, 2.8), (1, 1, 0)), .95)
def nivel():
    t = T(1.9); out = np.zeros(len(t)); n = T(1.2) # koto: corda beliscada, escala japonesa subindo
    for i, f in enumerate((440., 493.9, 587.3, 740., 880.)):
        note = sum(np.sin(2 * np.pi * f * m * n * (1 + .0004 * m * m)) * np.exp(-n * (3.2 + 2.1 * m)) / m ** 1.1 for m in range(1, 8)); note += level(band(noise(1.2), 1500, 6000), 1) * np.exp(-n / .004) * .3; add(out, note, i * .085, .5 + .1 * i)
    return level(sala(out, .9, .2, 300, 7000)[:len(t)] * np.interp(t, (0, 1.4, 1.9), (1, 1, 0)), .85)

SONS = {"SinalMao": lambda: tsu(), "SinalFim": tsu_fim, "OlhoAtiva": olhos, "MeteoroQueda": queda, "MeteoroExplosao": explosao,
    "CorteAr": corte_ar, "Toque": toque, "Peso": peso, "Hit": hit, "Crit": crit, "Dash": dash, "Block": bloqueio, "Parry": aparar, "Break": quebra,
    "Impact": impacto, "Slam": pancada, "Blast": estouro, "Fogo": fogo, "Gelo": gelo, "Raio": raio, "RaioPassaro": passaro, "Energia": energia, "Sombra": sombra, "Vento": vento, "Lamina": espada, "Chute": chute, "Awaken": despertar, "LevelUp": nivel}
# ---------------------------------------------------------------- Naruto
def rasengan(sec=4.):
    """A esfera girando na palma, sem voz: vento que dá voltas, cada vez uma camada, e um zunido grave de energia. O fim emenda no começo."""
    n = int(sec * SR); t = np.arange(n) / SR; f = np.fft.rfftfreq(n, 1 / SR); out = np.zeros(n) # ruído feito em círculo: não tem emenda
    def loop(lo, hi): return level(np.fft.irfft(np.fft.rfft(rng.standard_normal(n)) / (1 + (lo / (f + 1e-6)) ** 8) / (1 + (f / hi) ** 8), n), 1)
    for lo, hi, turns, g in ((260, 700, 36, .9), (700, 1900, 52, .8), (1900, 4600, 76, .42), (5000, 10500, 104, .16)): # voltas inteiras em `sec`
        w = .5 + .5 * np.sin(2 * np.pi * turns * t / sec + 1.2 * np.sin(2 * np.pi * 2 * t / sec)); out += loop(lo, hi) * (.28 + .72 * w ** 2) * g
    for hz, g in ((110, .3), (165, .16), (220, .14), (440, .05), (662, .035)): # o zunido, com o tremor das voltas
        k = round(hz * sec); out += np.sin(2 * np.pi * k * t / sec + 2.2 * np.sin(2 * np.pi * 36 * t / sec)) * g
    return level(drive(out, 1.3), .8)
def rasengan_golpe():
    """A esfera entrando no alvo: moe por um instante, abre num estouro de ar e o vento se espalha."""
    sec = 2.6; t = T(sec); out = np.zeros(len(t)); grind = rasengan(1.)[:int(.42 * SR)]; add(out, grind * np.linspace(.5, 1, len(grind)) ** 2, 0, .8)
    add(out, level(band(noise(.25), 600, 11000), 1) * np.exp(-T(.25) / .02), .4, .8); u = T(2.1)
    add(out, drive(sweep(u, 210, 46, .1) * env(u, .002, .42), 3), .4, 1.); add(out, level(band(noise(2.1), 90, 1500), 1) * env(u, .004, .34), .4, 1.1)
    add(out, level(band(noise(2.1), 500, 4200), 1) * np.interp(u, (0, .12, .5, 2.1), (0, 1, .35, 0)) * (.6 + .4 * np.sin(2 * np.pi * 9 * u * np.exp(-u))), .42, .5)
    return level(sala(drive(out, 1.2), 1., .16, 60, 5000)[:len(t)] * np.interp(t, (0, 1.9, sec), (1, 1, 0)), .95)
def bijudama(sec=7.5):
    """A Bijudama explodindo, no estilo dos animes: o som é sugado, um instante de silêncio, o estalo, o soco grave e quatro segundos de estrondo que rola e desmorona."""
    t = T(sec); out = np.zeros(len(t)); hit = .62; s = T(.56)
    add(out, level(band(noise(.56), 300, 5200), 1) * (s / .56) ** 3, 0, .5); add(out, np.sin(2 * np.pi * np.cumsum(90 + 900 * (s / .56) ** 3) / SR) * (s / .56) ** 2.4, 0, .28) # sugada
    for at, g in ((0, 1.), (.045, .6), (.13, .45)): add(out, level(band(noise(.35), 700, 14000), 1) * np.exp(-T(.35) / .022), hit + at, g)
    u = T(sec - hit); add(out, drive(sweep(u, 230, 30, .2) * env(u, .002, 1.1), 3.6), hit, 1.25); add(out, drive(sweep(u, 120, 24, .5) * env(u, .03, 1.9), 2.6), hit + .12, 1.)
    add(out, drive(level(band(noise(len(u) / SR), 50, 1100), 1) * env(u, .004, .8), 4), hit, 1.1)
    roll = np.clip(level(band(noise(len(u) / SR), 2.5, 14), 1), -1, 1) # o estrondo em ondas
    add(out, level(band(noise(len(u) / SR), 32, 380), 1) * (.62 + .6 * roll) * np.interp(u, (0, .3, 3.2, 4.4, u[-1]), (0, 1, .7, .3, 0)), hit, 1.7)
    for i, f in enumerate((62, 93, 124, 187)): add(out, np.sin(2 * np.pi * f * u + 3 * np.sin(2 * np.pi * (5 + i) * u)) * env(u, .06, 1.5), hit, .2) # a energia zunindo por baixo
    for k in range(9): # estouros menores acompanham, cada vez mais fracos
        v = T(1.); add(out, drive(sweep(v, 150, 38, .1) * env(v, .003, .22) + level(band(noise(1.), 80, 1800), 1) * env(v, .003, .16), 2), hit + .45 + k * .4 + rng.uniform(-.1, .1), .62 * .86 ** k)
    add(out, level(band(noise(len(u) / SR), 900, 5200), 1) * np.interp(u, (0, .4, 1.6, 3.6, u[-1]), (0, .3, 1, .5, 0)), hit, .2); pedras(out, 130, 1.4, 4., .36) # a onda de poeira e as pedras
    return level(room(drive(out, 1.25), 2.2, .17, 36, 2800)[:len(t)] * np.interp(t, (0, sec - 1.6, sec), (1, 1, 0)), .97)
SONS |= {"Rasengan": rasengan, "RasenganGolpe": rasengan_golpe, "BijudamaExplode": bijudama}
def save(x, path):
    raw = (np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-", *(("-c:a", "libmp3lame", "-b:a", "192k") if path.endswith(".mp3") else ("-c:a", "libvorbis", "-q:a", "6")), "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", path], input=raw, check=True)
if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "sons"); os.makedirs(out, exist_ok=True)
    for name, make in SONS.items():
        if len(sys.argv) > 2 and name not in sys.argv[2:]: continue # só os pedidos
        save(make(), os.path.join(out, name + (".mp3" if name in ("Rasengan", "RasenganGolpe", "BijudamaExplode") else ".ogg"))); print("ok", name)
