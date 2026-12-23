"""Builds the game's recorded sounds from CC0 packs (see assets/audio/CREDITS.md).
Run in Blender, which brings the decoders and numpy:
  blender --background --factory-startup --python tools/build_recordings.py -- PACKS_DIR SYNTH_DIR OUT_DIR VOICES_DIR
Each result is matched in loudness to the synthesised sound it replaces, so the mix stays put."""
import aud, glob, os, sys, wave
import numpy as np

PACKS, SYNTH, OUT, VOX = sys.argv[sys.argv.index("--") + 1:]   # VOX: work folder of make_voices.py
R = 44100


def load(path, start=0.0, secs=None):
    s = aud.Sound(path)
    rate, ch = s.specs[0], s.specs[1]
    if secs:
        s = s.limit(start, start + secs)
    a = np.array(s.data()).reshape(-1, int(ch)).mean(1)
    return pitch(a, rate / R)


def pack(p, start=0.0, secs=None):
    hits = [h for h in sorted(glob.glob(os.path.join(PACKS, p), recursive=True)) if "._" not in h]
    return load(hits[0], start, secs)


def old(n):
    return load(os.path.join(SYNTH, n + ".wav"))


def pitch(a, k):   # k > 1: higher and shorter
    n = int(len(a) / k)
    return np.interp(np.arange(n) * k, np.arange(len(a)), a)


def vox(n, secs):
    return ends(load(os.path.join(VOX, n + ".wav"))[:int(secs * R)], .02, .3)


def band(a, lo, hi=20000):
    f = np.fft.rfft(a, len(a) + 4096)
    q = np.fft.rfftfreq(len(a) + 4096, 1 / R)
    g = 1 / np.sqrt(1 + (lo / np.maximum(q, 1)) ** 6) / np.sqrt(1 + (q / hi) ** 6)
    return np.fft.irfft(f * g)[:len(a)]


def rms(a):
    return np.sqrt((a ** 2).mean()) + 1e-9


def ends(a, i=.004, o=.05):
    a = a.copy(); i, o = int(i * R), min(int(o * R), len(a) // 2)
    a[:i] *= np.linspace(0, 1, i); a[-o:] *= np.linspace(1, 0, o)
    return a


def trim(a):
    k = np.nonzero(np.abs(a) > np.abs(a).max() * .06)[0]
    return a[max(0, k[0] - 200):k[-1] + 2000]


def mix(*parts):   # (sound, start seconds, gain)
    out = np.zeros(max(int(t * R) + len(a) for a, t, g in parts))
    for a, t, g in parts:
        out[int(t * R):int(t * R) + len(a)] += a * g / rms(a)
    return out


def loop(a, x=2.0):   # crossfade the tail into the head: seamless
    n = int(x * R); w = np.linspace(0, np.pi / 2, n)
    b = a[:-n].copy(); b[:n] = a[:n] * np.sin(w) + a[-n:] * np.cos(w)
    return b


def save(name, a, by="rms", gain=1.0):
    o = old(name)
    a = a - a.mean()
    a *= rms(o) / rms(a) if by == "rms" else np.abs(o).max() / np.abs(a).max()
    a *= gain; lim = .95; a = np.where(np.abs(a) > .6, np.sign(a) * (.6 + (lim - .6) * np.tanh((np.abs(a) - .6) / (lim - .6))), a)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R)
        w.writeframes((a * 32767).astype("<i2").tobytes())
    print("REC %s %.1fs rms %.3f peak %.2f" % (name, len(a) / R, rms(a), np.abs(a).max()))


# the beast: real bears, slowed to its size
b1, b2 = pack("bear/x/**/bear_01.ogg"), pack("bear/x/**/bear_02.ogg")
save("growl", ends(band(mix((pitch(b1, .62), 0, 1), (pitch(b2, .5), .25, .7), (vox("beast_growl", 2.6), .05, .55)), 45), .03, .4))
ro = pack("creature/**/roar_02.ogg")
save("roar", ends(band(mix((pitch(b2, .55), 0, 1), (pitch(b1, .45), .35, 1), (pitch(ro, .42), .1, .7), (pitch(b2, .4), 1.5, .5), (vox("beast_roar", 4.2), .1, .75)), 40), .02, .8))

# places
wind = band(pack("storm-arwen-2022/*.flac", 20, 46), 60, 5000)
save("amb_storm", loop(mix((pack("rain/*.ogg", 30, 46), 0, 1), (wind, 0, .9))))
waves, t, rng = [], 0.0, np.random.default_rng(4)
clips = [pack("beach-ocean-waves/wave_0%d*.flac" % i) for i in (1, 2, 3, 4)]
while t < 40:
    c = clips[len(waves) % 4]; c = pitch(c, rng.uniform(.62, .85))
    waves.append((ends(c, .9, 1.4), t, rng.uniform(.6, 1.1))); t += rng.uniform(1.6, 2.9)
bed = np.tile(ends(pitch(clips[0], .5), .1, .1), 7)[:int(42 * R)]
save("amb_ocean", loop(band(mix(*waves), 50)[:int(41 * R)], 3))
save("amb_forest", loop(mix((pack("forest/*.mp3", 0, 44), 0, .7), (band(pack("storm-arwen-2022/*.flac", 70, 44), 80, 2500), 0, 1))), gain=3.4)
save("amb_creek", loop(band(pack("waves/*.mp3", 20, 32), 120)))
save("amb_cave", loop(mix((pack("loopable-dungeon-ambience/*.ogg", 0, 60), 0, 1), (np.resize(old("amb_cave"), 60 * R), 0, .35))))
creak = [pitch(pack("woodmetal/**/wood_squeak_0%d.ogg" % i), k) for i, k in ((1, .35), (2, .4), (1, .5), (2, .3))]
ship = np.resize(old("amb_ship"), 34 * R)
save("amb_ship", loop(mix((ship, 0, 1), *[(ends(creak[i % 4], .05, .2), 2 + i * 3.7, .8) for i in range(8)])[:34 * R]))

# steps
def step(n, src, k, lo=120):
    save(n, ends(band(trim(band(pack(src), lo)), lo)if k == 1 else pitch(trim(band(pack(src), lo)), k), .002, .06), "peak")
for i, (f, k) in enumerate((("leaves01", 1), ("leaves02", .95), ("leaves01", .86))): step("step_leaf%d" % (i + 1), "steps/x/**/%s.ogg" % f, k, 250)
for i, (f, k) in enumerate((("stone01", 1), ("stone01", .9), ("stone01", 1.1))): step("step_stone%d" % (i + 1), "steps/x/**/%s.ogg" % f, k)
for i, f in enumerate(("wood01", "wood02", "wood03")): step("step_wood%d" % (i + 1), "steps/x/**/%s.ogg" % f, .92, 70)

# blows and things
save("hit_wood", ends(pitch(trim(pack("woodmetal/**/wood_hit_03.ogg")), .8)), "peak")
br = [pack("woodmetal/**/wood_breaking_0%d.ogg" % i) for i in (1, 2)]
save("crash", ends(mix((old("crash"), 0, 1), (pitch(br[0], .45), .02, .9), (pitch(br[1], .5), .35, .8), (pitch(br[0], .6), .9, .6), (pitch(br[1], .7), 1.5, .4)), .002, .5))
save("door_clang", ends(mix((pitch(pack("woodmetal/**/metal_slam_01.ogg"), .7), 0, 1), (old("door_clang"), 0, .5)), .002, .3), "peak")
save("chain", ends(mix(*[(pitch(pack("woodmetal/**/keys_0%d.ogg" % i), .6), t, 1) for i, t in ((1, 0), (2, .3), (3, .7))]), .002, .2), "peak")
save("swing", ends(pitch(pack("swishes-sound-pack/x/**/swish-9.wav"), .7), .005, .05), "peak")
for i in (1, 2, 3):
    save("choke%d" % i, ends(mix((old("choke%d" % i), 0, 1), (pitch(pack("creature/**/cough_0%d.ogg" % i), .85), .15, .7), (pitch(pack("creature/**/cough_0%d.ogg" % (i % 3 + 1)), .75), .9, .5), (pitch(vox("choke", 2.4), (.95, 1.08, .86)[i - 1]), .3, .5)), .01, .2))
