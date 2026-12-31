"""Synthesises every sound of the opening into assets/audio/*.wav (needs only numpy).
Run: python tools/make_sounds.py [name ...]   Loops are built on circular noise, so they are seamless."""
import os, sys, wave
import numpy as np

SR = 32000
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
SOUNDS = {}


def sound(fn):
    SOUNDS[fn.__name__] = fn
    return fn


def rng(seed):
    return np.random.default_rng(seed)


def t_(d):
    return np.arange(int(SR * d)) / SR


def band(x, lo, hi, soft=0.35):
    """Circular band-pass with smooth log-frequency skirts."""
    n = len(x)
    f = np.maximum(np.fft.rfftfreq(n, 1 / SR), 1e-3)
    lf = np.log2(f)
    g = 1 / (1 + np.exp(-(lf - np.log2(max(lo, 1e-3))) / (soft * 0.25)))
    g *= 1 / (1 + np.exp((lf - np.log2(hi)) / (soft * 0.25)))
    return np.fft.irfft(np.fft.rfft(x) * g, n)


def noise(d, seed, tilt=0.0):
    """Circular noise; tilt -1 is pink, -2 is brown."""
    n = int(SR * d)
    x = np.fft.rfft(rng(seed).standard_normal(n))
    f = np.maximum(np.fft.rfftfreq(n, 1 / SR), 20)
    y = np.fft.irfft(x * (f / 1000) ** (tilt / 2), n)
    return y / (np.std(y) + 1e-9)


def slow(d, seed, rate, lo=0.0, hi=1.0):
    """Smooth circular random control signal."""
    n = int(SR * d)
    k = max(2, int(d * rate))
    r = rng(seed).random(k)
    p = np.arange(n) / n * k
    i = p.astype(int)
    u = p - i
    u = u * u * (3 - 2 * u)
    return lo + (hi - lo) * (r[i % k] * (1 - u) + r[(i + 1) % k] * u)


def add(dst, src, at, g=1.0, wrap=False):
    i = int(at * SR)
    if wrap:
        dst[(i + np.arange(len(src))) % len(dst)] += src * g
    else:
        m = min(len(src), len(dst) - i)
        if m > 0:
            dst[i:i + m] += src[:m] * g


def reverb(x, secs=1.5, wet=0.35, seed=5, bright=4000):
    n = int(SR * secs)
    ir = rng(seed).standard_normal(n) * np.exp(-np.arange(n) / SR * 5 / secs)
    m = len(x) + n
    ir = band(np.concatenate([ir, np.zeros(16)]), 120, bright)[:n]
    y = np.fft.irfft(np.fft.rfft(x, m) * np.fft.rfft(ir, m), m)
    y *= np.std(x) / (np.std(y) + 1e-9)
    out = np.concatenate([x, np.zeros(n)])
    return out * (1 - wet) + y * wet * 1.4


def env(d, a, r, curve=2.0):
    t = t_(d)
    return np.minimum(1, t / max(a, 1e-4)) * np.clip((d - t) / max(r, 1e-4), 0, 1) ** curve


def voice(d, f0, seed, vowels, breath=0.1, jitter=0.03, size=1.0):
    """Glottal pulses through moving formants: a wordless human or monstrous voice."""
    n = int(SR * d)
    r = rng(seed)
    f = np.asarray(f0) * (1 + jitter * (slow(d, seed + 1, 9, -1, 1)))
    ph = np.cumsum(np.broadcast_to(f, n)) / SR
    src = 2 * (ph % 1) - 1
    src = np.diff(src, prepend=0) * -1 + breath * r.standard_normal(n)
    out = np.zeros(n)
    seg = max(1, len(vowels))
    pos = np.linspace(0, seg - 1e-6, n)
    for i, fm in enumerate(vowels):
        w = np.clip(1 - np.abs(pos - i - 0.5) * 1.0, 0, 1) if seg > 1 else np.ones(n)
        s = src * w
        for k, (fc, g) in enumerate(zip(fm, (1.0, 0.6, 0.3))):
            bw = 1.13 + 0.05 * k
            out += band(s, fc * size / bw, fc * size * bw, 0.25) * g
    return out / (np.max(np.abs(out)) + 1e-9)


A, E, I, O, U = (750, 1150, 2500), (520, 1800, 2500), (300, 2250, 3000), (480, 850, 2500), (330, 750, 2300)
VOW = [A, E, I, O, U]


# ---------------- ambience loops ----------------
@sound
def amb_ocean():
    d = 32
    t = t_(d)
    out = band(noise(d, 1, -1.5), 40, 500) * 0.25
    for i, (cycles, ph) in enumerate([(4, 0.0), (5, 0.37), (3, 0.61)]):
        p = (t / d * cycles + ph) % 1
        crest = np.where(p < 0.35, (p / 0.35) ** 2.2, np.exp(-(p - 0.35) * 4.2))
        crest *= 1 - np.clip((p - 0.93) / 0.07, 0, 1)
        out += band(noise(d, 10 + i, -0.8), 250, 5500) * crest * 0.42
        out += band(noise(d, 20 + i, -1.2), 60, 320) * crest ** 1.5 * 0.4
        hiss = np.where(p > 0.4, np.clip((p - 0.4) * 5, 0, 1) * np.exp(-(p - 0.4) * 5), 0)
        out += band(noise(d, 30 + i), 3500, 11000) * hiss * 0.12
    return out, 0.55


@sound
def amb_storm():
    d = 24
    out = band(noise(d, 40, -1), 80, 900) * slow(d, 41, 0.6, 0.35, 1) * 0.5
    for i in range(3):
        c = 300 + i * 170
        out += band(noise(d, 44 + i), c * 0.93, c * 1.08, 0.12) * slow(d, 50 + i, 0.5, 0, 1) ** 2 * 0.35
    out += band(noise(d, 60), 2500, 12000) * slow(d, 61, 1.2, 0.5, 1) * 0.2
    return out, 0.55


def _creak(seed, d=1.4, f=160):
    r = rng(seed)
    n = int(SR * d)
    rate = f * 0.16 * (1 + 0.5 * np.sin(np.linspace(0, np.pi * r.uniform(0.8, 1.8), n)))
    ph = np.cumsum(rate) / SR
    clicks = np.diff(np.floor(ph), prepend=0) * r.uniform(0.6, 1.0, n)
    y = np.zeros(n)
    for m, g in ((1, 1), (2.3, 0.7), (4.1, 0.5), (6.7, 0.25)):
        y += band(clicks, f * m * 0.94, f * m * 1.06, 0.15) * g
    y *= env(d, 0.15, d * 0.7, 1.2)
    return y / (np.max(np.abs(y)) + 1e-9)


@sound
def amb_ship():
    d = 28
    out = band(noise(d, 70, -2), 30, 220) * slow(d, 71, 0.4, 0.4, 1) * 0.5
    out += band(noise(d, 73, -1), 300, 1800) * slow(d, 74, 0.35, 0, 1) ** 2 * 0.12
    r = rng(75)
    for i in range(13):
        add(out, _creak(80 + i, r.uniform(0.8, 2.2), r.uniform(110, 330)), i * d / 13 + r.uniform(0, 1.4), r.uniform(0.2, 0.6), True)
    return out, 0.5


def _bird(seed):
    r = rng(seed)
    kind = seed % 4
    out = np.zeros(int(SR * 2.6))
    if kind == 0:   # falling thrush phrase
        for k in range(r.integers(3, 6)):
            d = r.uniform(0.09, 0.2)
            t = t_(d)
            f = r.uniform(2300, 3900)
            w = np.sin(2 * np.pi * (f * t + r.uniform(-2500, 2500) * t * t + 18 * np.sin(2 * np.pi * 38 * t) / 38)) * env(d, 0.02, 0.08)
            add(out, w, k * 0.27 + r.uniform(0, 0.05), r.uniform(0.5, 1))
    elif kind == 1:  # trill
        d = 0.8
        t = t_(d)
        w = np.sin(2 * np.pi * (4300 * t - 500 * t * t)) * (0.5 + 0.5 * np.sin(2 * np.pi * 21 * t)) ** 2 * env(d, 0.1, 0.4)
        add(out, w, 0)
    elif kind == 2:  # low dove or owl
        for k, dd in enumerate((0.35, 0.22, 0.6)):
            t = t_(dd)
            add(out, np.sin(2 * np.pi * (395 * t + 9 * np.sin(2 * np.pi * 5 * t) / 5)) * env(dd, 0.09, 0.2), k * 0.5, 0.9)
    else:            # two note tit call
        for k in range(4):
            d = 0.13
            t = t_(d)
            add(out, np.sin(2 * np.pi * (4700 if k % 2 == 0 else 3650) * t) * env(d, 0.02, 0.08), k * 0.19, 0.8)
    return out


@sound
def amb_forest():
    d = 60
    gust = slow(d, 100, 0.22, 0.15, 1) ** 1.5
    out = band(noise(d, 101, -0.6), 500, 5000) * gust * 0.13
    out += band(noise(d, 102, -1.4), 70, 450) * slow(d, 103, 0.3, 0.3, 1) * 0.12
    leaf = noise(d, 104) * (rng(105).random(int(SR * d)) < 0.004)
    out += band(leaf, 1800, 9000) * gust * 1.6
    r = rng(106)
    for i in range(15):
        dist = r.uniform(0.25, 1)
        b = reverb(_bird(110 + i) * 0.5, 1.6, 0.35 + 0.45 * dist, 120 + i, 5200)
        add(out, b, i * d / 15 + r.uniform(0, 2.4), 0.13 * (1.15 - dist), True)
    for i in range(3):
        add(out, reverb(_creak(140 + i, 1.8, 210), 1.2, 0.5), 9 + i * 19, 0.09, True)
    return out, 0.4


@sound
def amb_creek():
    d = 14
    out = band(noise(d, 150, -0.5), 350, 3500) * 0.16
    r = rng(151)
    for i in range(420):
        dd = r.uniform(0.02, 0.07)
        t = t_(dd)
        f = r.uniform(380, 1900)
        add(out, np.sin(2 * np.pi * (f * t + f * 3 * t * t)) * env(dd, 0.004, dd * 0.8), r.uniform(0, d), r.uniform(0.03, 0.16), True)
    return out, 0.4


@sound
def amb_cave():
    d = 30
    out = band(noise(d, 160, -2), 28, 160) * slow(d, 161, 0.3, 0.4, 1) * 0.35
    out += band(noise(d, 162), 180, 420, 0.2) * slow(d, 163, 0.25, 0, 1) ** 2 * 0.06
    r = rng(164)
    for i in range(17):
        dd = 0.09
        t = t_(dd)
        f = r.uniform(900, 2100)
        drip = np.sin(2 * np.pi * (f * t + f * 4 * t * t)) * env(dd, 0.002, 0.08)
        add(out, reverb(drip, 2.2, 0.7, 170 + i, 6000), r.uniform(0, d), r.uniform(0.15, 0.4), True)
    return out, 0.42


@sound
def crowd_murmur():
    d = 16
    out = np.zeros(SR * d)
    r = rng(200)
    for v in range(13):
        f0 = r.uniform(85, 165)
        for k in range(9):
            dd = r.uniform(0.5, 1.5)
            vs = [VOW[j] for j in r.integers(0, 5, 4)]
            w = voice(dd, f0 * r.uniform(0.9, 1.25), 210 + v * 20 + k, vs, 0.16) * env(dd, 0.06, 0.2)
            w *= 0.55 + 0.45 * np.sin(2 * np.pi * r.uniform(3, 5) * t_(dd) + r.uniform(0, 6))
            add(out, w, r.uniform(0, d), r.uniform(0.1, 0.34), True)
    return out, 0.42


@sound
def crowd_jeer():
    d = 4.2
    out = np.zeros(int(SR * d))
    r = rng(500)
    for v in range(17):
        dd = r.uniform(0.7, 1.9)
        t = np.linspace(0, 1, int(SR * dd))
        f = r.uniform(135, 260) * (1 + 0.35 * np.sin(np.pi * t))
        w = voice(dd, f, 510 + v, [VOW[j] for j in r.integers(0, 5, 2)], 0.25) * env(dd, 0.08, 0.5)
        add(out, np.tanh(w * 2), abs(r.normal(0.35, 0.5)), r.uniform(0.2, 0.5))
    return reverb(out, 0.7, 0.2), 0.7


# ---------------- story ----------------
@sound
def demon_voice():
    """A tongue nobody speaks: stacked low voices, played backwards into their own echo."""
    d = 9.5
    out = np.zeros(int(SR * d))
    r = rng(600)
    at = 0.3
    k = 0
    while at < d - 1.4:
        dd = r.uniform(0.35, 0.95)
        t = np.linspace(0, 1, int(SR * dd))
        base = r.uniform(44, 62) * (1.15 - 0.3 * t)
        vs = [VOW[j] for j in r.integers(0, 5, r.integers(2, 4))]
        w = sum(voice(dd, base * m, 610 + k * 5 + j, vs, 0.35, 0.09, 0.72) * g for j, (m, g) in enumerate(((1, 1), (1.503, 0.6), (0.5, 0.9), (2.02, 0.3))))
        w = np.tanh(w * 2.4) * env(dd, 0.04, 0.2)
        if r.random() < 0.7:
            c = 0.12
            add(out, band(r.standard_normal(int(SR * c)), 900, 4500) * env(c, 0.01, 0.1), at - 0.06, 0.28)
        add(out, w, at, 0.6)
        at += dd + r.uniform(0.02, 0.28)
        k += 1
    rev = reverb(out[::-1], 2.6, 0.75, 9, 2600)[::-1][-len(out):]
    y = reverb(out * 0.75 + rev * 0.4, 3.0, 0.4, 11, 2400)
    y += band(noise(len(y) / SR, 650, -2)[:len(y)], 25, 80) * 0.12 * np.minimum(1, np.linspace(6, 0, len(y)))
    return y, 0.92


@sound
def vision_voice():
    d = 3.4
    out = np.zeros(int(SR * d))
    r = rng(700)
    for k in range(7):
        dd = 0.42
        vs = [VOW[j] for j in r.integers(0, 5, 2)]
        w = voice(dd, r.uniform(190, 225), 710 + k, vs, 1.6, 0.02, 1.08) * env(dd, 0.1, 0.25)
        add(out, w, 0.15 + k * 0.4, 0.5)
    return reverb(out[::-1], 2.8, 0.72, 13, 6500), 0.55


@sound
def vision_drone():
    d = 24
    t = t_(d)
    out = np.zeros(len(t))
    for i, f in enumerate((55, 82.5, 110, 130.8, 164.8, 220)):
        fr = round(f * d) / d
        det = (round(f * d) + 5 + i) / d
        out += (np.sin(2 * np.pi * fr * t) + np.sin(2 * np.pi * det * t)) * slow(d, 720 + i, 0.25, 0.1, 1) / (1 + i * 0.6)
    out += band(noise(d, 730), 900, 5000) * slow(d, 731, 0.3, 0, 1) ** 2 * 0.25
    return out, 0.42


@sound
def heartbeat():
    d = 4.0
    out = np.zeros(int(SR * d))
    for b in range(4):
        for off, g in ((0, 1), (0.27, 0.65)):
            t = t_(0.3)
            add(out, np.sin(2 * np.pi * (58 * t - 50 * t * t)) * np.exp(-t * 15) * np.minimum(1, t * 220), b * 1.0 + off, g)
    return out, 0.8


@sound
def tinnitus():
    d = 5
    t = t_(d)
    y = np.sin(2 * np.pi * 3900 * t) * 0.5 + np.sin(2 * np.pi * 3907 * t) * 0.4 + band(noise(d, 745, -2), 40, 200) * 0.3
    return y * env(d, 0.02, 4.6, 1.6), 0.35


def _choke(seed, f):
    r = rng(seed)
    d = 2.4
    out = np.zeros(int(SR * d))
    at = 0
    while at < d - 0.4:
        dd = r.uniform(0.09, 0.34)
        w = voice(dd, f * r.uniform(0.7, 1.5), int(seed * 100 + at * 50), [VOW[r.integers(0, 5)]], 1.4, 0.25)
        gate = (np.sin(2 * np.pi * r.uniform(24, 42) * t_(dd)) > -0.2).astype(float)
        add(out, np.tanh(w * gate * 2) * env(dd, 0.01, 0.07), at, r.uniform(0.4, 1) * (1 - at / d * 0.6))
        at += dd + r.uniform(0.03, 0.22)
    return band(reverb(out, 0.5, 0.2), 180, 5000), 0.55


SOUNDS["choke1"] = lambda: _choke(21, 120)
SOUNDS["choke2"] = lambda: _choke(22, 160)
SOUNDS["choke3"] = lambda: _choke(23, 95)


@sound
def gasp():
    d = 1.5
    y = band(noise(d, 760), 500, 5200) * env(d, 0.5, 0.6) + voice(d, np.linspace(210, 300, int(SR * d)), 761, [A, E], 1.8) * env(d, 0.5, 0.7) * 0.5
    return y, 0.55


@sound
def thunder():
    d = 6
    t = t_(d)
    e = np.exp(-t * 0.8) * (0.4 + 0.6 * slow(d, 770, 5))
    y = band(noise(d, 771, -2), 22, 260) * e
    c = np.exp(-t * 9)
    return y + band(noise(d, 772), 300, 6000) * c * 0.7, 0.9


@sound
def crash():
    d = 8
    t = t_(d)
    out = band(noise(d, 780, -2), 22, 200) * np.exp(-t * 0.7) * 1.1
    r = rng(781)
    for i in range(46):
        at = min(d - 1, abs(r.normal(0.1, 1.5)))
        dd = r.uniform(0.08, 0.5)
        tt = t_(dd)
        crack = r.standard_normal(len(tt)) * np.exp(-tt * r.uniform(12, 45))
        f = r.uniform(150, 1300)
        add(out, band(crack, f * 0.6, f * 3.2) * 2.6, at, r.uniform(0.4, 1.4) * np.exp(-at * 0.45))
    for i in range(5):
        add(out, _creak(790 + i, 2.2, 85 + 30 * i), i * 1.1, 0.8)
    out += band(noise(d, 799, -0.6), 200, 7000) * np.clip(t - 0.5, 0, 1) * np.exp(-np.clip(t - 1.5, 0, None) * 0.7) * 0.55
    return np.tanh(reverb(out, 2, 0.25) * 0.9), 0.97


# ---------------- creature ----------------
@sound
def roar():
    d = 3.0
    t = np.linspace(0, 1, int(SR * d))
    f = 78 * (1 + 0.55 * np.sin(np.pi * np.minimum(1, t * 1.6)))
    y = sum(voice(d, f * m, 800 + i, [O, A, A, U], 0.9, 0.16, 0.62) * g for i, (m, g) in enumerate(((1, 1), (0.51, 0.9), (1.47, 0.5))))
    y *= 0.7 + 0.3 * np.sin(2 * np.pi * 27 * t * d)
    y = np.tanh(y * 3.2) * env(d, 0.12, 1.5, 1.4)
    return reverb(y, 1.6, 0.28, 15, 3500), 0.95


@sound
def growl():
    d = 2.4
    y = voice(d, 47, 820, [U, O, U], 0.8, 0.2, 0.6) + voice(d, 71, 821, [O, U], 0.8, 0.2, 0.6) * 0.5
    y *= 0.6 + 0.4 * np.sin(2 * np.pi * 21 * t_(d))
    return np.tanh(y * 2) * env(d, 0.3, 0.9), 0.6


@sound
def howl():
    """Three wolves, one after the other, a long way off."""
    out = np.zeros(int(6.4 * SR))
    for at, f, d, g, seed in ((0.0, 392, 3.6, 1.0, 91), (1.3, 330, 3.4, .55, 92), (2.5, 466, 3.0, .4, 93)):
        t = t_(d)
        rise = 0.62 + 0.38 * np.clip(t / 0.55, 0, 1) ** 0.6
        fall = 1 - 0.3 * np.clip((t - d * .55) / (d * .45), 0, 1) ** 2
        f0 = f * rise * fall * (1 + 0.008 * np.sin(2 * np.pi * 4.6 * t) * np.clip(t - .8, 0, 1)) * (1 + 0.01 * slow(d, seed, 3, -1, 1)[:len(t)])
        ph = 2 * np.pi * np.cumsum(f0) / SR
        x = np.sin(ph) + .34 * np.sin(2 * ph + .4) + .13 * np.sin(3 * ph) + .05 * np.sin(4 * ph)
        x += .05 * band(noise(d, seed + 9), 500, 2200)[:len(t)]
        add(out, x * env(d, .35, 1.3) [:len(t)] * g, at)
    return reverb(out, 2.6, .6, 94, 2600), 0.7


@sound
def tail_slam():
    d = 1.6
    t = t_(d)
    y = np.sin(2 * np.pi * (70 * t - 16 * t * t)) * np.exp(-t * 6) + band(noise(d, 830), 200, 4500) * np.exp(-t * 14) * 0.6
    y += band(noise(d, 831), 1200, 9000) * np.exp(-t * 4) * 0.12
    return reverb(np.tanh(y * 2), 1.2, 0.25), 0.95


# ---------------- actions ----------------
def _hit(seed, lo, hi, dec, low=0.0, d=0.5):
    t = t_(d)
    return band(noise(d, seed), lo, hi) * np.exp(-t * dec) + low * np.sin(2 * np.pi * (95 * t - 60 * t * t)) * np.exp(-t * 16)


SOUNDS["swing"] = lambda: (band(noise(0.42, 850), 500, 3800) * np.sin(np.linspace(0, np.pi, int(SR * 0.42))) ** 3, 0.45)
SOUNDS["hit_flesh"] = lambda: (np.tanh(_hit(851, 150, 2600, 22, 1.5) * 2), 0.8)
SOUNDS["hit_wood"] = lambda: (np.tanh(_hit(852, 250, 1500, 20, 0.9) * 2), 0.7)
SOUNDS["body_fall"] = lambda: (np.tanh(_hit(853, 60, 700, 11, 1.7, 0.8) * 2), 0.85)
SOUNDS["rope_cut"] = lambda: (reverb(band(noise(0.7, 854), 900, 8000) * np.abs(np.sin(np.linspace(0, 44, int(SR * 0.7)))) ** 5 * env(0.7, 0.02, 0.4), 0.5, 0.2), 0.55)
SOUNDS["splash"] = lambda: (band(noise(1.5, 855, -0.5), 300, 7000) * env(1.5, 0.03, 1.4, 2.6), 0.6)


@sound
def door_clang():
    d = 2.2
    t = t_(d)
    y = band(noise(d, 860), 400, 5000) * np.exp(-t * 26)
    for f, g, k in ((212, 1, 4), (341, 0.7, 5), (587, 0.5, 6), (913, 0.4, 8), (1490, 0.25, 11)):
        y += np.sin(2 * np.pi * f * t) * np.exp(-t * k) * g * 0.45
    return reverb(y, 1.1, 0.3), 0.75


@sound
def chain():
    out = np.zeros(int(SR * 1.3))
    r = rng(870)
    for i in range(21):
        t = t_(0.13)
        f = r.uniform(1700, 5200)
        add(out, (np.sin(2 * np.pi * f * t) + np.sin(2 * np.pi * f * 1.53 * t)) * np.exp(-t * 48), r.uniform(0, 1.1), r.uniform(0.1, 0.5))
    return reverb(out, 0.4, 0.15), 0.4


def _step(seed, lo, hi, dec, low):
    d = 0.3
    t = t_(d)
    grain = noise(d, seed) * (0.4 + 0.6 * (rng(seed + 1).random(len(t)) < 0.06))
    return band(grain, lo, hi) * np.exp(-t * dec) * np.minimum(1, t * 90) + low * np.sin(2 * np.pi * 82 * t) * np.exp(-t * 32), 0.4


for _i in range(3):
    SOUNDS["step_sand%d" % (_i + 1)] = lambda i=_i: _step(900 + i, 500, 5000, 15, 0.3)
    SOUNDS["step_leaf%d" % (_i + 1)] = lambda i=_i: _step(910 + i, 1200, 9000, 17, 0.5)
    SOUNDS["step_wood%d" % (_i + 1)] = lambda i=_i: _step(920 + i, 120, 1300, 34, 1.6)
    SOUNDS["step_stone%d" % (_i + 1)] = lambda i=_i: _step(930 + i, 700, 4200, 42, 0.8)


@sound
def dice():
    out = np.zeros(int(SR * 1.15))
    r = rng(940)
    at = 0.0
    gap = 0.045
    while at < 1.0:
        t = t_(0.06)
        f = r.uniform(1400, 3100)
        click = (np.sin(2 * np.pi * f * t) * 0.5 + r.standard_normal(len(t)) * 0.6) * np.exp(-t * 130)
        add(out, click, at, r.uniform(0.5, 1) * (1.1 - at))
        at += gap * r.uniform(0.6, 1.4)
        gap *= 1.14
    return band(reverb(out, 0.3, 0.15), 300, 9000), 0.55


def _bell(f, d=2.6):
    t = t_(d)
    y = sum(np.sin(2 * np.pi * f * m * t) * np.exp(-t * k) * g for m, g, k in ((1, 1, 1.9), (2.01, 0.5, 2.8), (2.76, 0.35, 4), (5.4, 0.14, 7)))
    return reverb(y * np.minimum(1, t * 350), 2.2, 0.4, 17, 5500)


SOUNDS["rune1"] = lambda: (_bell(146.8), 0.6)
SOUNDS["rune2"] = lambda: (_bell(174.6), 0.6)
SOUNDS["rune3"] = lambda: (_bell(220.0), 0.6)
SOUNDS["rune4"] = lambda: (_bell(261.6), 0.6)
SOUNDS["pickup"] = lambda: (_bell(587, 0.8) * 0.6, 0.35)


def _chord(fs, gap):
    out = np.zeros(int(SR * 4.8))
    for i, f in enumerate(fs):
        add(out, _bell(f, 2.0), i * gap, 0.6)
    return out, 0.55


SOUNDS["success"] = lambda: _chord((293.7, 440.0, 587.3), 0.11)
SOUNDS["fail"] = lambda: _chord((155.6, 146.8, 110.0), 0.16)


@sound
def stone_grind():
    d = 4.0
    y = band(noise(d, 950, -1), 45, 700) * (0.6 + 0.4 * slow(d, 951, 16)) * env(d, 0.4, 0.9)
    t = t_(0.7)
    add(y, np.sin(2 * np.pi * (60 * t - 20 * t * t)) * np.exp(-t * 7), 3.2, 4)
    return reverb(y, 1.4, 0.25), 0.85


def _ring(d, fs, dec, seed):
    """A thin blade ringing: a few inharmonic partials that die away."""
    t = t_(d); r = rng(seed); y = np.zeros_like(t)
    for i, f in enumerate(fs):
        y += np.sin(2 * np.pi * f * (1 + .0015 * np.sin(2 * np.pi * 5 * t)) * t + r.random() * 6) * np.exp(-t * dec * (1 + .35 * i)) / (1 + .6 * i)
    return y


def _scrape(d, seed, up):
    """Steel along the mouth of a leather and wood scabbard."""
    n = noise(d, seed); t = np.linspace(0, 1, len(n)); k = t if up else 1 - t
    grain = 0.6 + 0.4 * np.abs(noise(d, seed + 1, -1.2))
    low, high = band(n, 900, 2600), band(noise(d, seed + 2), 3000, 9000)
    return (low * (1 - k) + high * (0.25 + 0.9 * k)) * grain * np.sin(np.pi * np.clip(t, 0, 1)) ** 0.6


@sound
def draw_blade():
    y = np.zeros(int(SR * 1.15))
    add(y, _hit(910, 200, 1200, 40, 0, 0.12), 0.0, 0.25)
    add(y, _scrape(0.36, 911, True), 0.05, 0.22)
    add(y, _ring(0.75, [2730, 4210, 6180, 7940], 6.5, 912), 0.36, 0.10)
    return y, 0.42


@sound
def sheathe():
    y = np.zeros(int(SR * 1.15))
    add(y, _hit(920, 1500, 5000, 60, 0, 0.1), 0.50, 0.2)
    add(y, _scrape(0.40, 921, False), 0.52, 0.2)
    add(y, _hit(922, 120, 900, 30, 90, 0.2), 0.90, 0.6)
    return y, 0.42


def _knock(f, seed, soft):
    # a heavy little die landing on leather over oak: a hard tick, a woody ring, a dull thump
    r = rng(seed)
    t = t_(0.34)
    y = r.standard_normal(len(t)) * np.exp(-t * 420) * (0.8 - soft * 0.4)
    for m, g, k in ((1, 0.7, 70), (1.83, 0.45, 95), (2.71, 0.3, 130), (4.2, 0.2, 170)):
        y += np.sin(2 * np.pi * f * m * t + r.uniform(0, 6)) * np.exp(-t * k) * g
    y += np.sin(2 * np.pi * (96 + 40 * np.exp(-t * 60)) * t) * np.exp(-t * 28) * (0.55 + soft * 0.5)
    return band(reverb(y, 0.22, 0.10), 60, 9500), 0.6


SOUNDS["dice_knock1"] = lambda: _knock(640, 1201, 0.0)
SOUNDS["dice_knock2"] = lambda: _knock(530, 1202, 0.3)
SOUNDS["dice_knock3"] = lambda: _knock(760, 1203, 0.6)


@sound
def crow():
    """Three rough caws, each falling a little."""
    out = np.zeros(int(SR * 1.5))
    for i, (at, f, g) in enumerate([(0.0, 610, 1.0), (0.42, 590, 0.9), (0.86, 560, 0.75)]):
        t = t_(0.3)
        env = np.minimum(t / 0.02, 1) * np.clip((0.3 - t) / 0.12, 0, 1)
        ph = 2 * np.pi * np.cumsum(f * (1.08 - 0.5 * t) * (1 + 0.05 * np.sign(np.sin(2 * np.pi * 74 * t)))) / SR
        src = sum(np.sin(k * ph) / k ** 0.6 for k in range(1, 12)) * (0.6 + 0.4 * np.sin(2 * np.pi * 74 * t))
        src += 1.4 * noise(0.3, 900 + i)
        add(out, band(src, 700, 3600) * env, at, g)
    return out, 0.6


@sound
def mare_bell():
    """A small dull brass bell on a harness: two or three knocks."""
    out = np.zeros(int(SR * 1.8))
    for at, g in [(0.0, 1.0), (0.31, 0.55), (0.5, 0.3)]:
        t = t_(1.2)
        s = sum(a * np.sin(2 * np.pi * f * t) * np.exp(-t * d) for f, a, d in [(883, 1.0, 5.5), (1421, 0.7, 7), (2317, 0.45, 10), (3190, 0.25, 15), (4630, 0.12, 24)])
        add(out, s * np.minimum(t / 0.002, 1), at, g)
    return out, 0.6


def write(name):
    y, peak = SOUNDS[name]()
    y = np.asarray(y, float)
    y = y - np.mean(y)
    y = y / (np.max(np.abs(y)) + 1e-9) * peak
    loop = name.startswith(("amb_", "crowd_murmur", "vision_drone", "heartbeat"))
    if not loop:
        k = min(200, len(y) // 4)
        y[:k] *= np.linspace(0, 1, k)
        y[-k:] *= np.linspace(1, 0, k)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((np.clip(y, -1, 1) * 32767).astype("<i2").tobytes())
    print(name, round(len(y) / SR, 2), "s", flush=True)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for nm in (sys.argv[1:] or list(SOUNDS)):
        write(nm)
