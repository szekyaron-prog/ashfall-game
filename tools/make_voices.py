"""Voices for the opening: every spoken line of opening.json and alignment.json, made with Kokoro
(Apache 2.0, https://huggingface.co/hexgrad/Kokoro-82M). Voices are blends of Kokoro's stock voices,
aged and roughened here; none copies a real person. Lines already made are skipped, so after a text
change only the new lines are generated.
  python tools/make_voices.py MODEL_DIR WORK_DIR [part parts]      (needs: pip install kokoro-onnx)
  blender --background --factory-startup --python tools/pack_voices.py -- WORK_DIR   (makes the .ogg files)
Files are named by the first 12 letters of md5("speaker|text"), which is how scripts/world/sfx.gd finds them."""
import hashlib, json, os, re, sys, wave
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, "..", "assets", "data")
R = 24000
# blend, pace, pitch, rasp, breath, room, extra
CAST = {
    "": dict(mix={"am_santa": .35, "bm_lewis": .4, "bm_fable": .25}, pace=.9, pitch=.9, rasp=.38, breath=.05, room=.05, sway=1),
    "Captain Hasp": dict(mix={"bm_george": .75, "bm_daniel": .25}, pace=.88, pitch=.95, rasp=.06, breath=.01, room=.02),
    "First Sailor": dict(mix={"bm_fable": .5, "am_fenrir": .5}, pace=.95, pitch=.86, rasp=.3, breath=.05, room=.1),
    "Second Sailor": dict(mix={"bm_daniel": .5, "am_puck": .5}, pace=.98, pitch=1.03, rasp=.05, breath=.04, room=.1),
    "Crew": dict(mix={"bm_fable": 1}, each=["bm_fable", "am_fenrir", "bm_lewis", "am_puck", "bm_daniel"], pace=1.12, pitch=1.0, rasp=.2, breath=.02, room=.08),
    "Boatswain Tolly": dict(mix={"am_onyx": .7, "bm_lewis": .3}, pace=.86, pitch=.84, rasp=.15, breath=.02, room=.03),
    "The Voice": dict(mix={"bf_emma": .5, "bm_fable": .5}, pace=.84, pitch=1.0, rasp=0, breath=.12, room=.5, under=.55),
    "The Asker": dict(mix={"am_onyx": .6, "bm_lewis": .4}, pace=.72, pitch=.62, rasp=.5, breath=.1, room=.55, under=.72),
}
SAY = {"OSH VELUN TA. OSH TAMAR EN. IRREM SUL ASHAR.": "Osh veloon tah. Osh tahmar en. Irrem sool ashar."}   # spelled for the ear
SILENT = ("_about", "start_objective", "beast_name", "end_title")


def spoken(t):
    for a, b in SAY.items():
        t = t.replace(a, b)
    t = re.sub(r"^\{name\}\. ", "", t)          # the hero's name cannot be recorded in advance
    t = re.sub(r",? \{name\}", "", t)
    return re.sub(r"\b[A-Z]{2,}\b", lambda m: m.group().lower(), t)


def lines():
    d = json.load(open(os.path.join(DATA, "opening.json"), encoding="utf-8"))
    for k, v in d.items():
        if k == "choice":
            for _, t in v:
                yield "Captain Hasp", t
            continue
        if k in SILENT or k.startswith("tut_") or k.endswith("_why"):
            continue
        for x in v if isinstance(v, list) else [v]:
            who, t = x if isinstance(x, list) else ("The Voice" if k.startswith("vision") else "", x)
            if re.search("[A-Za-z]", t):
                yield who, t
    a = json.load(open(os.path.join(DATA, "alignment.json"), encoding="utf-8"))
    for t in [a["prelude"], a["yes"][1], a["no"][1]] + [q["q"] for q in a["questions"]] + [a["verdict"].replace("{a}", x) for x in a["alignments"]]:
        yield "The Voice", t


def key(who, t):
    return hashlib.md5((who + "|" + t).encode()).hexdigest()[:12]


def pitch(a, k):
    n = int(len(a) / k)
    return np.interp(np.arange(n) * k, np.arange(len(a)), a)


def tone(a, lo, hi, shelf=0.0):
    n = len(a) + 2048; q = np.fft.rfftfreq(n, 1 / R)
    g = 1 / np.sqrt(1 + (lo / np.maximum(q, 1)) ** 4) / np.sqrt(1 + (q / hi) ** 4) * (1 + shelf * np.exp(-((q - 170) / 110) ** 2))
    return np.fft.irfft(np.fft.rfft(a, n) * g, n)[:len(a)]


def f0(a):
    hop, w = 240, 1200; out = np.zeros(len(a) // hop + 1); last = 100.0
    for i in range(0, len(a) - w, hop):
        x = a[i:i + w] * np.hanning(w); c = np.fft.irfft(np.abs(np.fft.rfft(x, 4096)) ** 2)[:w]
        j = R // 320 + c[R // 320:R // 55].argmax()
        if c[0] > .05 and c[j] > .4 * c[0]:
            last = R / j
        out[i // hop] = last
    out[out == 0] = last
    return np.interp(np.arange(len(a)), np.arange(len(out)) * hop, np.convolve(np.pad(out, 4, "edge"), np.ones(9) / 9, "valid"))


def env(a):
    return np.sqrt(np.convolve(a ** 2, np.ones(600) / 600, "same"))


def roughen(a, rasp, breath, rng):
    if rasp:   # vocal fry: every second pulse weaker, wandering a little
        ph = np.cumsum(f0(a) / 2) / R * 2 * np.pi
        slow = np.interp(np.arange(len(a)), np.arange(0, len(a) + 2400, 2400), rng.uniform(.5, 1.25, len(a) // 2400 + 2)[:len(np.arange(0, len(a) + 2400, 2400))])
        a = a * (1 + rasp * slow * np.sin(ph)) / (1 + rasp * .5)
        a = np.tanh(a * (1 + 3 * rasp)) / (1 + 2 * rasp)
    if breath:
        a = a + tone(rng.normal(0, 1, len(a)), 1400, 6000) * env(a) * breath * 3
    return a


def room(a, amount, secs, rng):
    if not amount:
        return a
    n = int(secs * R); ir = rng.normal(0, 1, n) * np.exp(-np.arange(n) / R * 5.5 / secs); ir = tone(ir, 200, 3200); ir /= np.sqrt((ir ** 2).sum())
    L = len(a) + n; wet = np.fft.irfft(np.fft.rfft(a, L) * np.fft.rfft(ir, L), L)
    return np.pad(a, (0, n)) + wet * amount


def perform(k, who, t):
    c = CAST[who]; rng = np.random.default_rng(int(key(who, t), 16) % 2 ** 32)
    style = sum(k.get_voice_style(v) * w for v, w in c["mix"].items())
    parts = [p for p in re.split(r"(?<=[.!?:])\s+", spoken(t)) if re.search("[A-Za-z]", p)]
    out = [np.zeros(int(.04 * R))]
    for i, p in enumerate(parts):
        pace, pi, loud = c["pace"], c["pitch"], 1.0
        if c.get("sway"):   # the old man leans on some words and mutters others
            m = rng.uniform(-1, 1); pace *= 1 + .09 * m; pi *= 1 + .05 * m; loud = 1 + .22 * m
            if i == len(parts) - 1 and i:
                pace *= .93; pi *= .97
        if p.endswith("!"):
            loud *= 1.25; pi *= 1.05
        if c.get("each"):   # a crowd: a different throat for every shout
            style = k.get_voice_style(c["each"][i % len(c["each"])])
        a, _ = k.create(p, voice=style, speed=float(np.clip(pace / pi, .5, 2)), lang="en-gb")
        a = np.asarray(a, float); q = np.nonzero(np.abs(a) > .01)[0]
        if len(q) == 0:
            continue
        a = pitch(a[max(0, q[0] - 400):q[-1] + 1200], pi)
        if c.get("under"):
            b = pitch(np.interp(np.linspace(0, len(a) - 1, int(len(a) * c["under"])), np.arange(len(a)), a), c["under"])
            n = max(len(a), len(b)); a = np.pad(a, (0, n - len(a))) + .6 * np.pad(b, (0, n - len(b)))
        out += [roughen(a, c["rasp"], c["breath"], rng) * loud, np.zeros(int(R * (.42 if p.endswith("...") else .24) / c["pace"]))]
    a = np.concatenate(out[:-1])
    a = room(tone(a, 70, 7500, .5 if c["rasp"] > .2 else .2), c["room"], 2.4 if c["room"] > .3 else .5, rng)
    e = env(a); a *= .11 / np.sqrt((a[e > e.max() * .15] ** 2).mean())
    a = np.where(np.abs(a) > .6, np.sign(a) * (.6 + .33 * np.tanh((np.abs(a) - .6) / .33)), a)
    n = int(.05 * R); a[-n:] *= np.linspace(1, 0, n)
    return a


def write(path, a):
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((np.clip(a, -1, 1) * 32767).astype("<i2").tobytes())


if __name__ == "__main__":
    from kokoro_onnx import Kokoro
    model, work = sys.argv[1:3]; part, parts = (int(x) for x in sys.argv[3:5]) if len(sys.argv) > 4 else (0, 1)
    os.makedirs(work, exist_ok=True); todo = sorted(set(lines()))
    k = Kokoro(os.path.join(model, "kokoro-v1.0.onnx"), os.path.join(model, "voices-v1.0.bin"))
    json.dump({key(*x): x for x in todo}, open(os.path.join(work, "lines%d.json" % part), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    for who, t in todo[part::parts]:
        f = os.path.join(work, key(who, t) + ".wav")
        if not os.path.exists(f):
            a = perform(k, who, t); write(f, a); print("VOICE %-20s %5.1fs %s" % (who or "Narrator", len(a) / R, t[:60].encode("ascii", "replace").decode()), flush=True)
    if part == 0:   # raw throats for tools/build_recordings.py to bury under the bears and the choking
        S = {"beast_growl": ("Hrrrrmmmm. Grrraaahm.", "The Asker", .8), "beast_roar": ("Rraaaaaagh! Raaaaaaah!", "The Asker", .75), "choke": ("Ack. Kuh. Hack. Uhhh.", "First Sailor", 1.05)}
        for n, (t, who, p) in S.items():
            write(os.path.join(work, n + ".wav"), pitch(perform(k, who, t), p))
    print("VOICES DONE", len(todo))
