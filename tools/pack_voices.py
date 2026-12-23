"""Second half of tools/make_voices.py: turns its .wav files into the small .ogg files the game plays."""
import aud, glob, json, os, sys
work = sys.argv[sys.argv.index("--") + 1]
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio", "voice")
os.makedirs(out, exist_ok=True)
want = json.load(open(os.path.join(work, "lines0.json"), encoding="utf-8"))
for k in want:
    aud.Sound(os.path.join(work, k + ".wav")).write(os.path.join(out, k + ".ogg"), 24000, 1, aud.FORMAT_FLOAT32, aud.CONTAINER_OGG, aud.CODEC_VORBIS, 72000)
for f in glob.glob(os.path.join(out, "*.ogg")):
    if os.path.basename(f)[:-4] not in want:
        os.remove(f)
        if os.path.exists(f + ".import"):
            os.remove(f + ".import")
json.dump(want, open(os.path.join(out, "lines.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
print("PACKED", len(want), sum(os.path.getsize(os.path.join(out, k + ".ogg")) for k in want) // 1024, "KB")
