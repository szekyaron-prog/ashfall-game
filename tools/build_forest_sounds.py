"""Builds the sounds of the woods (assets/audio/wood_*.ogg) from CC0 recordings, see assets/audio/CREDITS.md.
  python3 tools/build_forest_sounds.py PACKS_DIR OUT_DIR
PACKS_DIR holds one folder for each OpenGameArt page, named like the page. Needs ffmpeg, numpy and scipy.
Every sound is made mono, because the game places it somewhere between the trees. The air takes the
highs off what is far away, and the trees answer with a long soft echo."""
import glob, os, subprocess, sys
import numpy as np
from scipy.signal import butter, fftconvolve, istft, sosfiltfilt, stft

PACKS, OUT = sys.argv[1:3]
R = 44100
rng = np.random.default_rng(11)


def load(pat, start=0.0, secs=None):
    hits = sorted(glob.glob(os.path.join(PACKS, pat), recursive=True))
    if not hits:
        sys.exit("missing " + pat)
    cut = ["-ss", str(start)] + (["-t", str(secs)] if secs else [])
    raw = subprocess.run(["ffmpeg", "-v", "error", *cut, "-i", hits[0], "-ac", "1", "-ar", str(R), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, "<f4").astype(float)


def pitch(a, k):            # k < 1: lower and longer
    n = int(len(a) / k)
    return np.interp(np.arange(n) * k, np.arange(len(a)), a)


def stretch(a, k, n=2048):  # longer, at the same pitch (phase vocoder)
    hop = n // 4
    _, _, z = stft(np.pad(a, n), R, nperseg=n, noverlap=n - hop)
    at = np.arange(0, z.shape[1] - 2, 1 / k)
    i = at.astype(int)
    f = at - i
    mag = abs(z[:, i]) * (1 - f) + abs(z[:, i + 1]) * f
    turn = np.angle(z[:, i + 1]) - np.angle(z[:, i])
    phase = np.cumsum(np.concatenate([np.angle(z[:, :1]), turn[:, :-1]], 1), 1)
    return istft(mag * np.exp(1j * phase), R, nperseg=n, noverlap=n - hop)[1]


def band(a, lo, hi=16000):
    a = np.pad(a, 2000)
    return sosfiltfilt(butter(2, [lo, hi], "band", fs=R, output="sos"), a)


def ends(a, i=.01, o=.1):
    a = a.copy()
    i, o = int(i * R), min(int(o * R), len(a) // 2)
    a[:i] *= np.linspace(0, 1, i)
    a[-o:] *= np.linspace(1, 0, o) ** 2
    return a


def trim(a, k=.03):
    on = np.nonzero(abs(a) > abs(a).max() * k)[0]
    return a[max(0, on[0] - 400):on[-1] + 3000]


def trees(secs, hi):        # what a wood answers: no walls, only trunks, thicker and darker with time
    n = int(secs * R)
    t = np.arange(n) / R
    tail = rng.standard_normal(n) * np.exp(-9 * t / secs) * np.minimum(1, t / .05)
    for d in rng.uniform(.03, .32, 14):
        tail[int(d * R)] += rng.choice([-1, 1]) * 6 * np.exp(-4 * d)
    tail = band(tail, 160, hi)
    return tail / np.sqrt((tail ** 2).sum())


def far(a, hi=3000, wet=.8, secs=2.4):   # hi: how much the air lets through; wet: how far away
    a = band(a, 60, hi)
    e = fftconvolve(a, trees(secs, hi * .8))
    out = np.zeros(len(e))
    out[:len(a)] = a * (1 - wet * .4)
    return out + e * wet * .4


def mix(*parts):            # (sound, start seconds, gain)
    out = np.zeros(max(int(t * R) + len(a) for a, t, g in parts))
    for a, t, g in parts:
        out[int(t * R):int(t * R) + len(a)] += a * g / abs(a).max()
    return out


def loud(a):                # how loud the ear finds the loudest moment, in dB (A-weighted)
    q, _, z = stft(a, R, nperseg=4096)
    ear = 12194 ** 2 * q ** 4 / ((q ** 2 + 20.6 ** 2) * np.sqrt((q ** 2 + 107.7 ** 2) * (q ** 2 + 737.9 ** 2)) * (q ** 2 + 12194 ** 2) + 1e-9)
    return 10 * np.log10(np.sort((abs(z) ** 2 * ear[:, None] ** 2).sum(0))[-5] + 1e-12)


def write(name, a):
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(R), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "4",
                    "-fflags", "+bitexact", "-flags:a", "+bitexact", os.path.join(OUT, "wood_" + name + ".ogg")], input=a.astype("<f4").tobytes(), check=True)
    print("%-10s %5.1f s  loud %.1f  peak %.2f" % (name, len(a) / R, loud(a), abs(a).max()))


def save(name, a):          # all equally loud, so that wood_sounds.gd alone decides the mix
    a = ends(trim(a - a.mean(), .006), .008, .35)
    a *= 10 ** ((-24 - loud(a)) / 20)
    top = .55               # a creak is a row of sharp clicks: round off only their tips
    write(name, np.where(abs(a) > top, np.sign(a) * (top + (.95 - top) * np.tanh((abs(a) - top) / (.95 - top))), a))


# ---- the air: gusts in the leaves, seamless
gust = band(load("forest_wind.ogg", 24, 64), 90, 9000)
n = 4 * R
w = np.linspace(0, np.pi / 2, n)
gust = gust[2000:-2000]
gust = np.concatenate([gust[:n] * np.sin(w) + gust[-n:] * np.cos(w), gust[n:-n]])
write("wind", gust * 10 ** ((-30 - loud(gust)) / 20))

# ---- the trees: one creaking trunk, leaning in the wind at different weights
tree = load("tree-creaking/*.flac")
long, short = tree[:int(2.3 * R)], tree[int(2.7 * R):int(5.2 * R)]
save("creak1", far(pitch(long, .62), 5000, .5))
save("creak2", far(pitch(short, .5), 4000, .6))
save("creak3", far(mix((pitch(short, .8), 0, .6), (pitch(long, .45), .9, 1)), 3500, .65))
save("creak4", far(pitch(tree, .72), 5500, .45))
save("creak5", far(stretch(pitch(long, .5), 1.5), 2200, .8, 3))
crack = [load("35-wooden-crackshitsdestructions/**/crack0%d*" % i) for i in (1, 4, 8)]
save("crack1", far(crack[0][int(.15 * R):int(1.1 * R)], 4000, .6))
save("crack2", far(pitch(crack[1][int(.2 * R):int(.62 * R)], .8), 3000, .7))
save("crack3", far(pitch(crack[2][int(.15 * R):int(1.2 * R)], .7), 2600, .75))
save("fall", far(mix((pitch(long, .4), 0, .5), (pitch(crack[1], .55), 2.6, .8), (pitch(load("tree-chop-fall-thud/*.ogg", 1.0), .5), 4.2, 1)), 1500, .85, 3.5))
leaf = [load("20-rustles-dry-leaves/**/rustle%02d.flac" % i) for i in range(1, 21)]
save("rustle1", far(mix((leaf[2], 0, .6), (leaf[6], 1.5, 1)), 9000, .2, 1.2))
save("rustle2", far(mix(*[(leaf[i], t, g) for i, t, g in ((9, 0, .7), (11, .32, .8), (8, .7, 1), (15, 1.1, .8), (16, 1.6, .5), (9, 2.1, .3))]), 8000, .25, 1.2))
save("rustle3", far(mix((leaf[12], 0, .8), (leaf[3], 2.2, .6)), 7000, .3, 1.2))
# something heavy that takes four steps in the leaves, and stops
save("steps", far(mix(*[(pitch(leaf[i], .62), t, g) for i, t, g in ((17, 0, .8), (16, .95, .9), (15, 1.85, 1), (18, 2.9, .75))]), 4200, .45, 1.6))

# ---- birds: one at a time, a long way off
song = load("ambient-bird-sounds/*.ogg")
save("bird1", far(song[int(7.4 * R):int(9.6 * R)], 7000, .6))
save("bird2", far(song[int(18.6 * R):int(20.4 * R)], 7000, .65))
save("bird3", far(pitch(song[int(21.0 * R):int(23.0 * R)], .8), 5500, .7))
save("bird4", far(pitch(load("bird-chirping-sounds/*.wav"), .62), 5000, .7))
caw, crows = load("crow-caw/*.wav"), load("crows-singing/*.ogg")
two = load("crow/*.ogg")
save("crow1", far(mix((pitch(two, .9), 0, 1), (pitch(two, .87), 1.15, .7)), 4500, .55))
save("crow2", far(mix((pitch(caw, .78), 0, 1), (pitch(caw, .75), .8, .8), (pitch(caw, .72), 1.65, .55)), 4000, .65))
save("crow3", far(ends(pitch(crows[int(1.5 * R):int(7.5 * R)], .9), .8, 2), 3500, .7))


def hoot(f, secs, shake=0.0):   # an owl is nearly a pure tone, so this one bird is drawn, not recorded
    t = np.arange(int(secs * R)) / R
    u = t / secs
    pitch_ = f * (1 + .05 * np.sin(np.pi * np.minimum(1, u * 1.2)) - .05 * u) * (1 + .012 * shake * np.sin(2 * np.pi * 13 * t))
    p = 2 * np.pi * np.cumsum(pitch_) / R
    env = np.sin(np.pi * np.minimum(1, u ** .7)) ** 1.2 * (1 - .45 * shake * (.5 + .5 * np.sin(2 * np.pi * 13 * t)))
    air = band(rng.standard_normal(len(t)), f * .8, f * 1.6)[2000:-2000]
    return env * (np.sin(p) + .13 * np.sin(2 * p) + .05 * np.sin(3 * p) + .05 * air)


save("owl1", far(mix((hoot(410, .75), 0, .9), (hoot(425, .16), 2.6, .5), (hoot(405, 1.25, 1), 2.95, 1)), 2200, .7, 3))
save("owl2", far(mix((hoot(345, .3), 0, .7), (hoot(350, .22), .55, .6), (hoot(340, .55), .9, 1), (hoot(335, .5), 1.75, .8)), 1800, .75, 3))

# ---- what should not be there
howl = load("25-sounds-from-avalanche-minigame/**/howl.ogg")
save("howl1", far(stretch(pitch(howl, .85), 3.6), 1800, .9, 4))
save("howl2", far(mix((stretch(pitch(howl, .72), 4.2), 0, 1), (stretch(pitch(howl, .9), 3.2), 2.1, .5)), 1500, .95, 4))
cry = load("peacock-scream/*.flac")
save("cry1", far(stretch(pitch(cry, .62), 1.5), 2400, .9, 3.5))
save("cry2", far(mix((pitch(cry, .5), 0, 1), (stretch(pitch(cry, .44), 1.7), 2.7, .6)), 1800, .95, 4))
moan = [load("ghost-monster-voice-moaning-growling/**/qubodup-GhostMoan0%d.wav" % i) for i in (2, 3, 4)]
save("moan1", far(pitch(moan[0], .8), 1300, .85, 3.5))
save("moan2", far(pitch(moan[1], .68), 1100, .9, 4))
save("moan3", far(stretch(pitch(load("undead-moans/**/undead-3.ogg"), .6), 1.6), 1200, .9, 4))
save("breath", far(mix((pitch(load("ghost-breath/*.flac"), .72), 0, 1), (pitch(load("ghost-breath/*.flac"), .64), 5.2, .7)), 2600, .3, 1.2))
knock = load("35-wooden-crackshitsdestructions/**/impactwood05*")
knock = ends(pitch(trim(knock, .1)[:int(.5 * R)], .6), .002, .3)
save("knock1", far(mix((knock, 0, 1), (knock, 1.05, .9), (knock, 2.15, 1)), 1700, .8, 3))
save("knock2", far(mix((pitch(knock, .85), 0, 1), (pitch(knock, .85), .7, .8)), 1400, .85, 3))
# the wood holding its breath: wind that hums in hollow trunks, swelling and gone again
wind = load("eerie_wind.ogg")
hum = load("4-atmospheric-ghostly-loops/**/atmoseerie03*")


def swell(a, secs):
    a = a[:int(secs * R)]
    return a * np.sin(np.pi * np.linspace(0, 1, len(a))) ** 1.6


save("hum1", mix((swell(band(pitch(wind, .7), 60, 1600), 17), 0, 1), (swell(band(hum, 50, 900), 17), 0, .45)))
save("hum2", mix((swell(band(pitch(hum, .62), 45, 1000), 20), 0, 1), (swell(band(pitch(wind[int(14 * R):], .55), 60, 1200), 20), 0, .55)))
