"""A small orchestra: plays scores with the VSCO 2 Community Edition recordings (CC0).

Every note is a real recording of a player, tuned and levelled when it is loaded.
Tracks are rendered in a circle: what rings past the last bar is added to the first,
so they loop without a seam.
"""
import glob
import os
import re

import numba
import numpy as np
import soundfile as sf
from scipy.signal import butter, fftconvolve, sosfilt, sosfiltfilt

SR = 44100
PC = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
NAME = re.compile(r"_([A-G]#?)(-?\d)(?:_|\.)")

# name: (folder, how to play it, low-pass in Hz, place left/right)
SECTIONS = {
    "violins": ("Strings/Violin Section/susVib", "sustain", 8500, -0.45),
    "violins_trem": ("Strings/Violin Section/Trem", "sustain", 8500, -0.45),
    "violins_short": ("Strings/Violin Section/Spic", "short", 14000, -0.45),
    "violins_pizz": ("Strings/Violin Section/Pizz", "short", 12000, -0.45),
    "violas": ("Strings/Viola Section/susvib", "sustain", 10000, 0.15),
    "violas_trem": ("Strings/Viola Section/trem", "sustain", 10000, 0.15),
    "violas_short": ("Strings/Viola Section/spic", "short", 13000, 0.15),
    "cellos": ("Strings/Cello Section/susvib", "sustain", 9000, 0.35),
    "cellos_trem": ("Strings/Cello Section/trem", "sustain", 9000, 0.35),
    "cellos_short": ("Strings/Cello Section/spic", "short", 12000, 0.35),
    "cellos_pizz": ("Strings/Cello Section/pizzT", "short", 9000, 0.35),
    "bass": ("Strings/Solo Contrabass/SusVib", "sustain", 6000, 0.5),
    "bass_plain": ("Strings/Solo Contrabass/SusNV", "sustain", 5000, 0.4),
    "bass_trem": ("Strings/Solo Contrabass/Trem", "sustain", 6000, 0.5),
    "bass_short": ("Strings/Solo Contrabass/Spic", "short", 9000, 0.5),
    "bass_pizz": ("Strings/Solo Contrabass/Pizz", "short", 7000, 0.5),
    "fiddle": ("Strings/Solo Violin/Arco Vib", "sustain", 7500, -0.12),
    "fiddle_short": ("Strings/Solo Violin/spic", "short", 9000, -0.12),
    "fiddle_pizz": ("Strings/Solo Violin/Pizz", "short", 9000, -0.3),
    "violas_pizz": ("Strings/Viola Section/pizz", "short", 9000, 0.25),
    "harp": ("Strings/Harp", "ring", 12000, -0.3),
    "horn": ("Brass/F Horn/sus", "sustain", 8000, -0.25),
    "horn_short": ("Brass/F Horn/stac", "short", 9000, -0.25),
    "trombone": ("Brass/Tenor Trombone/sus", "sustain", 8000, 0.3),
    "trombone_short": ("Brass/Tenor Trombone/stac", "short", 10000, 0.3),
    "trumpet": ("Brass/Trumpet/susvib", "sustain", 5500, -0.1),
    "tuba": ("Brass/Tuba/sus", "sustain", 5000, 0.4),
    "tuba_short": ("Brass/Tuba/stac", "short", 6000, 0.4),
    "clarinet": ("Woodwinds/Clarinet/susLong", "sustain", 8000, 0.1),
    "flute": ("Woodwinds/Flute/susvib", "sustain", 10000, -0.1),
    "bassoon": ("Woodwinds/Bassoon/sus", "sustain", 7000, 0.2),
    "piano": ("Keys/Upright Nr1", "ring", 9000, 0.0),
    "organ": ("Keys/Organ/Quiet", "sustain", 6000, 0.0),
}


def note(name: str) -> int:
    """"D4" -> 62, "Bb3" -> 58."""
    n = PC[name[0]]
    i = 1
    while name[i] in "#b":
        n += 1 if name[i] == "#" else -1
        i += 1
    return n + 12 * (int(name[i:]) + 1)


def hz(midi: float) -> float:
    return 440.0 * 2.0 ** ((midi - 69.0) / 12.0)


def low_pass(x, f, order=2):
    return sosfilt(butter(order, f, "low", fs=SR, output="sos"), x, axis=0)


def high_pass(x, f, order=2):
    return sosfilt(butter(order, f, "high", fs=SR, output="sos"), x, axis=0)


TAPS, PHASES = 24, 1024


def _kernels(cut):
    """Windowed sinc weights for every position between two samples."""
    j = np.arange(TAPS) - (TAPS // 2 - 1)
    d = np.arange(PHASES + 1)[:, None] / PHASES - j
    k = cut * np.sinc(d * cut) * (0.5 + 0.5 * np.cos(np.pi * d / (TAPS / 2 + 0.5)))
    return (k / k.sum(1, keepdims=True)).astype(np.float32)


@numba.njit(cache=True, fastmath=True)
def _bend(x, step, n, kernels):
    out = np.zeros((n, 2), np.float32)
    lead = TAPS // 2 - 1
    for i in range(n):
        p = i * step
        k = int(p)
        if k + TAPS - lead >= x.shape[0]:
            break
        w = kernels[int((p - k) * PHASES + 0.5)]
        a = b = np.float32(0)
        first = k - lead
        for j in range(max(0, -first), TAPS):
            a += x[first + j, 0] * w[j]
            b += x[first + j, 1] * w[j]
        out[i, 0] = a
        out[i, 1] = b
    return out


def bend(x, step, n):
    """n samples of x played at another speed."""
    return _bend(x, float(step), int(n), _kernels(min(1.0, 1.0 / step)))


def likeness(x, f):
    """How well x repeats itself at the pitch f (1 = perfectly)."""
    lag = SR / f
    n = len(x) - int(lag) - 2
    k = int(lag)
    t = lag - k
    y = x[k:k + n] * (1 - t) + x[k + 1:k + 1 + n] * t
    a = x[:n]
    return float(a @ y / np.sqrt((a @ a) * (y @ y) + 1e-12))


class Take:
    """One recording, cut to where the note starts."""

    def __init__(self, path):
        x, sr = sf.read(path, dtype="float32", always_2d=True)
        assert sr == SR, path
        if x.shape[1] == 1:
            x = np.repeat(x, 2, axis=1)
        x = sosfiltfilt(butter(2, 24, "high", fs=SR, output="sos"), x, axis=0).astype(np.float32)
        hop = 441
        m = x.mean(1)
        e = np.sqrt((m[: len(m) // hop * hop].reshape(-1, hop) ** 2).mean(1) + 1e-14)
        top = np.percentile(e, 98)
        first = int(np.argmax(e > top * 0.03))
        self.onset = max(0, first - 1) * hop
        self.x = x[self.onset:]
        e = e[first:]
        live = np.nonzero(e > top * 0.16)[0]
        self.end = (int(live[-1]) + 1) * hop if len(live) else len(self.x)
        a, b = int(self.end * 0.25), max(int(self.end * 0.75), int(self.end * 0.25) + 4 * hop)
        self.level = float(np.sqrt((self.x[a:b] ** 2).mean() + 1e-14))
        self.peak = float(np.abs(self.x).max() + 1e-9)
        self.cents = 0.0
        start = np.convolve(np.abs(self.x[:SR // 4]).mean(1), np.ones(220) / 220, "same")
        self.speaks = float(np.argmax(start > start.max() * 0.5)) / SR  # from bow on string to a clear note

    def body(self):
        a = min(int(self.end * 0.3), int(1.5 * SR))
        m = self.x[a:a + int(1.4 * SR)].mean(1).astype(np.float64)
        return m - m.mean()


class Section:
    def __init__(self, root, name):
        folder, self.kind, self.lp, self.pan = SECTIONS[name]
        self.name = name
        self.takes = {}  # midi -> [Take], quiet to loud
        rows = []
        for path in sorted(glob.glob(os.path.join(root, folder, "*.wav"))):
            base = os.path.basename(path)
            if name == "organ":
                m = re.search(r"Man3Quiet_(\d+)", base) or re.search(r"PedalQuiet_(\d+)", base)
                rows.append((int(m.group(1)), Take(path)))
                continue
            m = NAME.search(base)
            if m:
                rows.append((note(m.group(1) + m.group(2)), Take(path)))
        if name == "organ":
            self._find_organ(rows)
        else:
            self._tune(rows)

    @staticmethod
    def _sample(t):
        b = t.body()
        return b if len(b) >= 8000 else t.x[: int(0.5 * SR)].mean(1).astype(np.float64)

    def _add(self, midi, t):
        """Notes how many cents the player was off and files the recording under its note."""
        b = self._sample(t)
        cs = np.arange(-70, 71, 2)
        s = np.array([likeness(b, hz(midi + c / 100)) for c in cs])
        best = float(cs[s.argmax()])
        t.cents = best if s.max() > 0.5 and abs(best) < 66 else 0.0
        self.takes.setdefault(midi, []).append(t)

    def _tune(self, rows):
        """The recordings name octaves in different ways: listen for the real one."""
        votes = {0: 0, 12: 0, 24: 0}
        for midi, t in rows:
            b = self._sample(t)
            s = {k: max(likeness(b, hz(midi + k + c / 100)) for c in range(-40, 41, 10)) for k in votes}
            best = max(s.values())
            # a tone also repeats at every octave below itself: the highest good match is the pitch
            votes[max(k for k in s if s[k] > best - 0.08)] += 1
        shift = max(votes, key=votes.get)
        for midi, t in rows:
            self._add(midi + shift, t)

    def _find_organ(self, rows):
        """Organ pipes are numbered, not named."""
        for _i, t in rows:
            m = t.x[SR:SR * 3].mean(1)
            spec = np.abs(np.fft.rfft(m * np.hanning(len(m)), 1 << 18))
            f = np.fft.rfftfreq(1 << 18, 1 / SR)
            best = max(range(24, 97), key=lambda n: sum(
                np.log(1e-6 + spec[(f > hz(n) * h * 0.985) & (f < hz(n) * h * 1.015)].max()) / h for h in (1, 2, 3, 4)))
            self._add(best, t)

    def pick(self, midi, vel, turn):
        near = min(self.takes, key=lambda m: (abs(m - midi), m))
        ts = self.takes[near]
        ranked = sorted(ts, key=lambda t: t.level)
        if self.kind == "short":
            half = max(1, len(ranked) // 2)
            pool = ranked[half:] if vel > 0.55 and len(ranked) > 1 else ranked[:half]
            t = pool[turn % len(pool)]
        else:
            t = ranked[min(len(ranked) - 1, int(vel * len(ranked)))]
        return t, midi - near


class Orchestra:
    def __init__(self, root):
        self.root = root
        self._sections = {}
        self._hits = {}

    def section(self, name):
        if name not in self._sections:
            self._sections[name] = Section(self.root, name)
        return self._sections[name]

    def hit(self, path):
        if path not in self._hits:
            found = sorted(glob.glob(os.path.join(self.root, path)))
            assert found, path
            self._hits[path] = [Take(f) for f in found]
        return self._hits[path]


def place(x, pan):
    """Turns a stereo recording towards one side without losing its room."""
    a = (pan + 1) * np.pi / 4
    left, right = np.cos(a) * np.sqrt(2), np.sin(a) * np.sqrt(2)
    return x * np.array([left, right], np.float32)


def fades(n, attack, release):
    env = np.ones(n, np.float32)
    a = min(n, max(1, int(attack * SR)))
    r = min(n, max(1, int(release * SR)))
    env[:a] *= np.sin(np.linspace(0, np.pi / 2, a)) ** 2
    env[n - r:] *= np.cos(np.linspace(0, np.pi / 2, r)) ** 2
    return env[:, None]


class Track:
    """A looping piece. Times are in beats."""

    def __init__(self, orch, bpm, beats, seed=1, loop=True, tail=6.0, tight=False):
        self.o = orch
        self.beat = 60.0 / bpm
        self.loop = loop
        self.tight = tight  # short notes speak on the beat instead of starting on it: for fast music
        self.n = int(round(beats * self.beat * SR)) + (0 if loop else int(tail * SR))
        self.dry = {}
        self.rng = np.random.default_rng(seed)
        self.turn = 0

    def _bus(self, name):
        if name not in self.dry:
            self.dry[name] = np.zeros((self.n, 2), np.float32)
        return self.dry[name]

    def _add(self, bus, at, x):
        b = self._bus(bus)
        i = int(round(at * SR))
        if self.loop:
            i %= self.n
            while len(x):
                k = min(len(x), self.n - i)
                b[i:i + k] += x[:k]
                x = x[k:]
                i = 0
        elif i < self.n:
            i = max(0, i)
            b[i:i + len(x)] += x[: self.n - i]

    def play(self, who, beat, midi, beats, vel=0.6, attack=None, release=None, swell=None, late=0.0, bite=0.0):
        """One note. vel 0..1 picks the recording and the level; swell is a list of levels over the note.
        bite: seconds of slow bow start to leave out, for held notes in a fast tune."""
        s = self.o.section(who)
        self.turn += 1
        t, up = s.pick(midi, vel, self.turn)
        cents = up * 100 - t.cents + self.rng.normal(0, 2.5)
        step = 2 ** (cents / 1200)
        dur = beats * self.beat
        gain = 10 ** ((vel - 1.0) * 26 / 20) * 10 ** (self.rng.normal(0, 0.5) / 20)
        if s.kind == "sustain":
            gain *= 0.1 / t.level
            attack = 0.09 if attack is None else attack
            release = 0.45 if release is None else release
            x = self._held(t, step, dur + release, int(bite * SR))
        else:
            gain *= 0.42 / t.peak
            attack = 0.001 if attack is None else attack
            full = int((len(t.x) - 20) / step)
            if s.kind == "ring":
                release = 1.2 if release is None else release
                full = min(full, int((dur + release) * SR))
            else:
                release = 0.12 if release is None else release
            x = bend(t.x, step, full)
        x = x * fades(len(x), attack, release)
        if swell:
            pts = np.linspace(0, len(x), len(swell))
            x = x * np.interp(np.arange(len(x)), pts, swell)[:, None].astype(np.float32)
        slack = 0.012 if s.kind == "sustain" else 0.006
        when = beat * self.beat + self.rng.uniform(-slack, slack) + late
        # slow players start a little early so the note speaks on the beat
        if s.kind == "sustain":
            when -= min(0.06, attack * 0.4)
        elif self.tight:
            when -= t.speaks / step
        self._add(who, when, place(x * gain, s.pan).astype(np.float32))

    @staticmethod
    def _held(t, step, secs, skip_in=0):
        """A long note. When the recording runs out, the players change bow: a slow cross-fade."""
        n = int(secs * SR)
        x = t.x[skip_in:]
        have = int(min(t.end - skip_in, len(x) - 20) / step)
        if n <= have:
            return bend(x, step, n)
        first = bend(x, step, have)
        skip = min(int(0.35 * SR), have // 4)
        cross = min(int(1.1 * SR), (have - skip) // 3)
        ramp = np.linspace(0, np.pi / 2, cross)[:, None]
        out = np.zeros((n + have, 2), np.float32)
        out[:have] = first
        at = have
        while at < n:
            again = first[skip:]
            out[at - cross:at] *= np.cos(ramp)
            piece = again.copy()
            piece[:cross] *= np.sin(ramp)
            out[at - cross:at - cross + len(piece)] += piece
            at += len(piece) - cross
        return out[:n].astype(np.float32)

    def line(self, who, beat, text, vel=0.6, over=0.12, **kw):
        """"D4:1.5 E4:.5 -:2 A3+D4:4" one after the other. Returns the beat it ends on."""
        for word in text.split():
            names, length = word.split(":")
            length = float(length)
            v = vel
            if names.endswith("!"):
                names, v = names[:-1], min(1.0, vel + 0.16)
            if names != "-":
                for nm in names.split("+"):
                    self.play(who, beat, note(nm), length + over, v, **kw)
            beat += length
        return beat

    def hit(self, path, beat, db=0.0, pitch=0.0, pan=0.0, secs=None, attack=0.0, release=0.4, lp=None, bus="drums", back=False):
        """A drum, gong or cymbal. path may hold a * for several takes. db is the peak level.
        back: beat is where the sound is loudest, for swells."""
        ts = self.o.hit(path)
        self.turn += 1
        t = ts[self.turn % len(ts)]
        step = 2 ** ((pitch + self.rng.normal(0, 0.12)) / 12)
        n = int((len(t.x) - 20) / step)
        if secs:
            n = min(n, int(secs * SR))
        x = bend(t.x, step, n) * (10 ** (db / 20) / t.peak)
        x = x * fades(len(x), max(attack, 0.0008), min(release, n / SR / 2))
        if lp:
            x = low_pass(x, lp).astype(np.float32)
        at = beat * self.beat + self.rng.uniform(-0.005, 0.005)
        if back:
            env = np.convolve(np.abs(x).mean(1), np.ones(2205) / 2205, "same")
            at -= env.argmax() / SR
            if at < 0 and not self.loop:
                x = x[int(-at * SR):]
                at = 0
        self._add(bus, at, place(x, pan).astype(np.float32))

    # ---------- the room and the mix ----------
    def mix(self, levels, room=3.2, wet=0.32, dark=4200.0, wets=None, grit=None):
        """levels: section -> dB. grit: section -> how hard the bow digs in, 0 to 1. Returns the finished stereo track before loudness."""
        dry = np.zeros((self.n, 2), np.float32)
        send = np.zeros((self.n, 2), np.float32)
        for name, x in self.dry.items():
            assert name in levels, "no level for " + name
            if name in SECTIONS:
                x = low_pass(x if not self.loop else np.concatenate([x[-SR:], x]), SECTIONS[name][2])[-self.n:]
            if grit and name in grit:
                loud = np.sqrt((x ** 2).mean()) * 4 / (1 + 5 * grit[name])
                x = np.tanh(x / loud) * loud * (1 + 1.5 * grit[name])
            g = 10 ** (levels[name] / 20)
            dry += (x * g).astype(np.float32)
            send += (x * g * (wets or {}).get(name, 1.0)).astype(np.float32)
        ir = hall(room, dark)
        send = high_pass(send, 110)
        out = np.zeros((self.n, 2))
        for c in range(2):
            y = fftconvolve(send[:, c], ir[:, c])
            if self.loop:
                for i in range(0, len(y), self.n):
                    part = y[i:i + self.n]
                    out[: len(part), c] += part
            else:
                out[:, c] = y[: self.n]
        return dry * (1 - wet * 0.45) + out * wet


_halls = {}


def hall(secs, dark, seed=7):
    """A stone hall: early echoes, then a tail whose high notes die first."""
    if (secs, dark) in _halls:
        return _halls[(secs, dark)]
    rng = np.random.default_rng(seed)
    n = int(secs * 1.25 * SR)
    t = np.arange(n) / SR
    out = np.zeros((n, 2))
    edges = [90, 250, 500, 1000, 2000, 4000, 8000, 14000]
    for lo, hi in zip(edges[:-1], edges[1:]):
        mid = np.sqrt(lo * hi)
        rt = secs / (1 + (mid / dark) ** 1.2) * (0.85 if mid < 200 else 1.0)
        band = sosfilt(butter(2, [lo, hi], "band", fs=SR, output="sos"), rng.normal(size=(n, 2)), axis=0)
        out += band * 10 ** (-3 * t / rt)[:, None] / (1 + (mid / dark) ** 0.8)
    out *= (1 - np.exp(-t / 0.018))[:, None]
    for _ in range(14):
        d = rng.uniform(0.011, 0.085)
        out[int(d * SR), rng.integers(2)] += rng.choice([-1, 1]) * 9 * np.exp(-d * 14)
    out = np.concatenate([np.zeros((int(0.018 * SR), 2)), out])
    out /= np.sqrt((out ** 2).sum(0)).mean()
    _halls[(secs, dark)] = out
    return out
