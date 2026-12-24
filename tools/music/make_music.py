"""Plays the score in score.py and writes assets/audio/music_*.ogg.

    python3 tools/music/make_music.py VSCO_FOLDER [piece ...] [--out DIR]

VSCO_FOLDER is an unpacked copy of VSCO 2 Community Edition (CC0, 2 GB):
https://github.com/sgossner/VSCO-2-CE. Needs numpy, scipy, numba, soundfile and pyloudnorm.
"""
import argparse
import os
import sys
from concurrent.futures import ProcessPoolExecutor

os.environ.setdefault("OPENBLAS_NUM_THREADS", "1")  # one process per piece instead
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np
import pyloudnorm
import soundfile as sf
from scipy.ndimage import maximum_filter1d, uniform_filter1d

import score
from orchestra import SR, Orchestra, high_pass

CEILING = 10 ** (-1.5 / 20)


def master(x, loudness, loop):
    """Sets the loudness and rounds off the few peaks that stick out."""
    pad = SR if loop else 0
    if loop:  # the end leads into the start, for the filters too
        x = np.concatenate([x[-pad:], x, x[:pad]])
    x = high_pass(x, 32)
    x *= 10 ** ((loudness - pyloudnorm.Meter(SR).integrated_loudness(x)) / 20)
    peak = maximum_filter1d(np.abs(x).max(1), 441)
    gain = uniform_filter1d(np.minimum(1.0, CEILING / np.maximum(peak, 1e-9)), 441)
    x = x * gain[:, None]
    if loop:
        return x[pad:-pad]
    x[-SR:] *= np.linspace(1, 0, SR)[:, None]
    return x


def write(job):
    root, name, out = job
    track, levels, room, loudness = score.PIECES[name](Orchestra(root))
    x = master(track.mix(levels, **room), loudness, track.loop)
    path = os.path.join(out, name + ".ogg")
    with sf.SoundFile(path, "w", SR, 2, format="OGG", subtype="VORBIS", compression_level=0.45) as f:
        for i in range(0, len(x), SR):  # libsndfile fails on one long write
            f.write(x[i:i + SR])
    return "%s  %.1f s  peak %.2f  %.1f MB" % (name, len(x) / SR, np.abs(x).max(), os.path.getsize(path) / 1e6)


def main():
    p = argparse.ArgumentParser()
    p.add_argument("vsco")
    p.add_argument("pieces", nargs="*")
    p.add_argument("--out", default=os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/audio"))
    a = p.parse_args()
    names = a.pieces or list(score.PIECES)
    with ProcessPoolExecutor(min(4, os.cpu_count())) as pool:
        for line in pool.map(write, [(a.vsco, n, a.out) for n in names]):
            print(line, flush=True)


if __name__ == "__main__":
    main()
