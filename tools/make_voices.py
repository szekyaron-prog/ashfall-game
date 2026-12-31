"""Voices of the game: every spoken line of opening.json, alignment.json, dunmarrow.json, hollow.json,
traders.json, companions.json, cult.json, byways.json,
greatwood.json and loot.json, spoken by
Chatterbox Turbo (Resemble AI, MIT, https://huggingface.co/ResembleAI/chatterbox-turbo-ONNX).
The voices in tools/voices are invented: blends of Kokoro's computer voices (Apache 2.0), made deeper
or higher. Nobody's recording is used. No rasp, breath or other noise is added: Chatterbox copies it.
  python tools/make_voices.py MODEL_DIR WORK_DIR [part parts] [only]     (needs: pip install onnxruntime "tokenizers<1" numpy)
  blender --background --factory-startup --python tools/pack_voices.py -- WORK_DIR     (makes the .ogg files)
MODEL_DIR holds the full speech_encoder, embed_tokens and conditional_decoder, language_model_q4 and tokenizer.json.
Lines already in WORK_DIR are skipped. Files are named by the first 12 letters of md5("speaker|text"),
which is how scripts/world/sfx.gd finds them."""
import hashlib, json, os, re, sys, time, wave
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, "..", "assets", "data")
R = 24000
START, STOP, QUIET = 6561, 6562, 4299
CAST = {"": "narrator", "Captain Hasp": "captain", "First Sailor": "pike", "Second Sailor": "wick", "Crew": "sailor", "Boatswain Tolly": "tolly",
        "The Voice": "voice", "The Asker": "demon", "door_weaver": "folk_f", "door_smith": "folk_m", "door_carter": "sailor", "door_old": "folk_f",
        "door_baker": "folk_m", "door_bett": "folk_f", "A man's voice": "hob", "Corrin": "sailor",
        "tobin": "osbert", "gunn": "aldith", "osk": "folk_m", "pim": "hob", "dunstan": "pike", "washer": "singer", "una": "folk_f", "ebba": "server"}
CROWD = ["sailor", "pike", "folk_m", "wick"]
# how a line is played: start of the line -> [cue the model knows, loudness]
ACT = [("Up! Come on", "[angry]", 1.25), ("Don't look it in the eye", "[whispering]", .8), ("That's what Tam said", "[fear]", 1.15), ("Because it's a murderer", "[angry]", 1.35),
       ("Tam was fifteen", "", .75), ("I was teaching him knots", "[crying]", .8), ("Let us do it, Captain", "", 1.1), ("It's a ship, Tolly", "[sigh]", 1), ("I'm a fair man", "[sigh]", 1),
       ("Well. That makes my", "[chuckle]", 1), ("Go on, Tolly!", "[angry]", 1.4), ("Captain? There's someone", "[fear]", .9), ("My name is Aldric", "[fear]", 1.05),
       ("Everyone who could steer", "[fear]", 1.1), ("It's getting warmer", "[whispering]", .8), ("It's awake.", "[whispering]", .85), ("It's turned its back", "[surprised]", 1.25),
       ("A log swings", "[surprised]", 1.2), ("There's no room. I'm", "[fear]", .8), ("Please don't tell them", "[fear]", .9), ("You gave me a fright", "[laugh]", 1.05),
       ("Please. Please come in", "[fear]", .95), ("Ansel? Ansel, I'm in here", "[fear]", 1.0), ("Your cheek is on", "", .85), ("Everything goes dark", "", .8),
       # the companions
       ("Don't come any closer!", "[fear]", 1.0), ("Shut the door. Please.", "[whispering]", .85), ("Don't talk. Don't knock.", "[whispering]", .8), ("I'm not scared. I'm just", "[whispering]", .9), ("It's a rope!", "[angry]", 1.15),
       ("Do that again. No. No!", "[surprised]", 1.15), ("Alive! All of them!", "[laugh]", 1.1), ("Six of them! Dumpling", "[laugh]", 1.0), ("Which spoons?", "[chuckle]", 1.0), ("I was nineteen.", "", .75), ("In time for. Huh.", "[chuckle]", 1.0),
       # the Table
       ("Shh.", "[whispering]", .75), ("Nothing yet.", "[whispering]", .75), ("You! You with the face!", "[surprised]", 1.15), ("Is it done? Is it really", "[laugh]", 1.05), ("I could smell it.", "", .8), ("Don't tell anybody that.", "[crying]", .85),
       ("Oh, no. And we'd laid", "[gasp]", 1.0), ("Dad?", "[surprised]", .9), ("She shouted it, though.", "[crying]", .9), ("She was so cold.", "[crying]", .9)]
# spelled for the ear
SAY = {"OSH VELUN TA. OSH TAMAR EN. IRREM SUL ASHAR.": "Osh veloon tah. Osh tah-mar enn. Ear-em sool ah-shar.", "draughts": "drafts", "draught": "draft", "draughty": "drafty", "Wystan": "Wistan", "Cael": "Kale", "Odile": "Oh-deel", "ANSEL IM IN HERE.": "Ansel, I'm in here.", "I'M HERE TOO, HOB.": "I'm here too, Hob."}
SILENT = ("_about", "start_objective", "beast_name", "end_title")


def spoken(t):
    for a, b in sorted(SAY.items(), key=lambda x: -len(x[0])):
        t = t.replace(a, b)
    t = re.sub(r"^\{name\}\. ", "", t)          # the hero's name cannot be recorded in advance
    t = re.sub(r",? \{name\}", "", t).replace('"', "")
    return re.sub(r"\b[A-Z]{2,}\b", lambda m: m.group().lower(), t)


def load(n):
    return json.load(open(os.path.join(DATA, n + ".json"), encoding="utf-8"))


def opening():
    for k, v in load("opening").items():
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
    a = load("alignment")
    for t in [a["prelude"], a["yes"][1], a["no"][1]] + [q["q"] for q in a["questions"]] + [a["verdict"].replace("{a}", x[0]) for x in a["alignments"].values()]:
        yield "The Voice", t


def village():
    d = load("dunmarrow")
    for who, p in d["people"].items():
        yield from map(tuple, p["hello"])
        for t in p["again"]:
            yield from [("folk_m", t), ("folk_f", t)] if who == "folk" else [(who, t)]
        for q in p["topics"]:
            yield from map(tuple, q["lines"])
        if who not in ("folk", "marta", "mosk"):
            for q in d["shared"]:
                yield from ((who if w == "*" else w, t) for w, t in q["lines"])
    for part in list(d["burial"].values()) + d["unease"] + [d["bowls"]] + [v for v in d["doors"].values() if isinstance(v, list)]:
        yield from map(tuple, part)
    # the quests: things to look at, extra words at the doors, and answers with lines of their own
    asks = [q for p in d["people"].values() for q in p["topics"]]
    for t in d.get("things", []) + [m for v in d["doors"].get("more", {}).values() for m in v] + [c for q in asks + d.get("things", []) for c in q.get("choose", [])]:
        yield from map(tuple, t["lines"])
    for k, t in d["doors"].get("hum_later", {}).items():
        yield "door_" + k, t["line"]
    for k, t in d["doors"]["hum_after"].items():
        yield "door_" + k, t
    for k, t in d["narration"].items():
        if k != "v_end_title":
            yield "", t
    for k, t in load("hollow")["narration"].items():     # the wood above the village, and the stag in it
        if k not in SILENT:
            yield "A man's voice" if k in ("h_voice", "h_voice_1") else "", t
    for k, v in load("greatwood")["narration"].items():  # the Harrow Wood; Corrin is the man at the bandits' fire
        if k not in SILENT and not k.endswith("_why"):
            for t in v if isinstance(v, list) else [v]:
                yield "Corrin" if k.startswith("g_toll_") or k == "g_chest_no" else "", t
    for who, p in load("traders").items():             # what they say over the goods; the player's "ask" stays silent
        if isinstance(p, dict):
            for k in ("hello", "deal", "none", "broke", "haggle", "offended"):
                yield who, p[k]


def told(o, who):
    """Everything said in one person's part of companions.json or cult.json. What the player says (ask, say) stays silent."""
    for k in ("hello", "lines", "stay", "back", "freed"):
        for w, t in o.get(k, []):
            yield who if w == "*" else w, t
    for k in ("again", "after"):
        for t in o[k] if isinstance(o.get(k), list) else []:      # a topic may say "again": true
            yield who, t
    for t in o.get("remarks", []):
        yield who, t["line"]
    for k in ("village", "topics", "choose"):
        for t in o.get(k, []):
            yield from told(t, who)
    for t in [o[k] for k in ("meet", "leaves") if isinstance(o.get(k), dict)] + [v for v in o.get("roll", {}).values() if isinstance(v, dict)]:
        yield from told(t, who)


def company():
    d, c = load("companions"), load("cult")
    for who, p in [*d.items(), *c["people"].items()]:
        if isinstance(p, dict):
            yield from told(p, who)
    for n in d["nights"]:
        yield from told(n, "")
    for s in c["scenes"].values():
        yield from ((w, t) for w, t in s if t not in c["narration"])      # a narrator's line there is the name of one below
    for t in c["narration"].values():
        yield "", t


# narrator's lines that stand in the scripts (camp.gd, rest_menu.gd, village.gd), not in a data file
ASIDE = ["You sit down for an hour, and nobody wants anything from you.",
         "You sleep. Nothing eats anybody. In the morning the fire is still warm underneath.",
         "You hold your hands out to the fire. It's glad of the company, or it's just burning.",
         "Nobody shouts. But in the next room somebody stops talking."]


def asides():
    for t in ASIDE:
        yield "", t
    for o in load("loot").values():          # searching a body or a chest
        for k in ("text", "again"):
            if isinstance(o, dict) and " " in o.get(k, ""):       # one word is the name of a line in another file
                yield "", o[k]


def byways():
    """The people, finds and graves of byways.json."""
    d = load("byways")
    for who, p in [*d["people"].items(), *((k, {"topics": v}) for k, v in d["village"].items())]:
        yield from told(p, who)
    for o in d["things"]:
        yield from told(o, "")
    for g in d["graves"]:
        yield from ((w, t) for w, t in g["lines"] + g["after"])
    for t in d["narration"].values():
        yield "", t


def key(who, t):
    return hashlib.md5((who + "|" + t).encode()).hexdigest()[:12]


def read(p):
    with wave.open(p) as w:
        assert (w.getsampwidth(), w.getframerate(), w.getnchannels()) == (2, R, 1)
        return np.frombuffer(w.readframes(w.getnframes()), "<i2").astype(np.float32) / 32768


def write(p, a):
    with wave.open(p + ".part", "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((np.clip(a, -1, 1) * 32767).astype("<i2").tobytes())
    os.replace(p + ".part", p)


def pick(z, seen, rng, temp, pen=1.2, top_k=1000, top_p=.95):
    z = z.astype(np.float64).copy(); u = np.unique(seen)
    z[u] = np.where(z[u] < 0, z[u] * pen, z[u] / pen)
    z /= temp; o = np.argsort(-z)[:top_k]
    p = np.exp(z[o] - z[o[0]]); p /= p.sum()
    keep = max(1, int(np.searchsorted(np.cumsum(p), top_p)) + 1)
    return int(o[rng.choice(len(p[:keep]), p=p[:keep] / p[:keep].sum())])


class Chatterbox:
    def __init__(s, d, threads):
        import onnxruntime as ort
        from tokenizers import Tokenizer
        def get(n):
            o = ort.SessionOptions(); o.intra_op_num_threads = threads
            return ort.InferenceSession(os.path.join(d, n + ".onnx"), o, providers=["CPUExecutionProvider"])
        s.enc, s.emb, s.lm, s.dec = map(get, ("speech_encoder", "embed_tokens", "language_model_q4", "conditional_decoder"))
        s.tok = Tokenizer.from_file(os.path.join(d, "tokenizer.json")); s.refs = {}
        s.past = [i for i in s.lm.get_inputs() if "past_key_values" in i.name]

    def say(s, voice, text, seed, temp=.8):
        if voice not in s.refs:
            s.refs[voice] = s.enc.run(None, {"audio_values": read(os.path.join(HERE, "voices", voice + ".wav"))[None]})
        cond, prompt, spk, feat = s.refs[voice]; rng = np.random.default_rng(seed)
        ids = np.array([s.tok.encode(text).ids], np.int64)
        x = np.concatenate((cond, s.emb.run(None, {"input_ids": ids})[0]), 1); n = x.shape[1]
        past = {i.name: np.zeros([1, 16, 0, 64], np.float16 if "float16" in i.type else np.float32) for i in s.past}
        pos = np.arange(n, dtype=np.int64)[None]; out = [START]
        for _ in range(min(1000, 60 + len(text) * 4)):
            z, *new = s.lm.run(None, dict(inputs_embeds=x, attention_mask=np.ones((1, n), np.int64), position_ids=pos, **past))
            t = pick(z[0, -1], out, rng, temp)
            if t == STOP:
                break
            out.append(t); past = dict(zip(past, new))
            x = s.emb.run(None, {"input_ids": np.array([[t]], np.int64)})[0]; pos = np.array([[n]], np.int64); n += 1
        sp = np.concatenate([prompt, np.array([out[1:] + [QUIET] * 3], np.int64)], 1)
        return s.dec.run(None, dict(speech_tokens=sp, speaker_embeddings=spk, speaker_features=feat))[0].squeeze().astype(float)


def env(a, n=600):
    return np.sqrt(np.convolve(a ** 2, np.ones(n) / n, "same"))


def tidy(a, loud=1.0):
    """Cut the silence round the line and bring every voice to the same loudness. Nothing else."""
    e = env(a); on = np.nonzero(e > e.max() * .02)[0]
    a = a[max(0, on[0] - 1200):on[-1] + 2400]; e = env(a)
    a = a * .11 * loud / np.sqrt((a[e > e.max() * .15] ** 2).mean())
    a = np.where(np.abs(a) > .6, np.sign(a) * (.6 + .33 * np.tanh((np.abs(a) - .6) / .33)), a)
    n = min(len(a), int(.02 * R)); a[:n] *= np.linspace(0, 1, n); a[-n:] *= np.linspace(1, 0, n)
    return a


def take(cb, voice, text, seed):
    """Up to four tries: a take far too short has lost words, one far too long has made some up."""
    want = .45 + len(re.sub(r"\[.*?\]", "", text)) / PACE.get(voice, 15.0); best = None
    for i in range(4):
        a = tidy(cb.say(voice, text, seed + i)); off = abs(np.log(len(a) / R / want)); e = env(a, 2400)
        quiet = np.diff(np.nonzero(np.concatenate(([1], e > e.max() * .03, [1])))[0]).max() / R
        off += max(0, quiet - 1.4)
        if best is None or off < best[0]:
            best = (off, a, i + 1)
        if off < .32:
            break
    return best


PACE = {"host": 12.0, "osbert": 12.5, "carver": 13.0, "singer": 12.5, "nine": 13.0, "mosk": 11.5, "demon": 10.0, "voice": 12.5, "tolly": 12.5, "narrator": 14.0}

if __name__ == "__main__":
    model, work = sys.argv[1:3]; part, parts = (int(x) for x in sys.argv[3:5]) if len(sys.argv) > 4 else (0, 1)
    only = sys.argv[5] if len(sys.argv) > 5 else ""
    os.makedirs(work, exist_ok=True); first = list(dict.fromkeys(opening())); rest = [x for x in dict.fromkeys([*village(), *company(), *byways(), *asides()]) if x not in first]
    if part == 0:
        json.dump({key(*x): x for x in first + rest}, open(os.path.join(work, "lines0.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    todo = [x for x in first + rest if not only or only in x[0] or only in x[1]][part::parts]
    todo = [x for x in todo if not os.path.exists(os.path.join(work, key(*x) + ".wav"))]
    cb = Chatterbox(model, max(2, 8 // parts)); t0 = time.time()
    for n, (who, t) in enumerate(todo):
        cue, loud = next(((c, l) for s, c, l in ACT if t.startswith(s)), ("", 1.0)); text = (cue + " " + spoken(t)).strip(); seed = int(key(who, t)[:6], 16)
        if who == "Crew":   # several throats at once, not quite together
            takes = [take(cb, v, text, seed + 9 * i) for i, v in enumerate(CROWD)]; L = max(len(x[1]) for x in takes) + R; a = np.zeros(L)
            for i, x in enumerate(takes):
                at = int(R * .23 * i); a[at:at + len(x[1])] += x[1] * (1, .8, .7, .6)[i]
            off, tries = max(x[0] for x in takes), 1
        else:
            off, a, tries = take(cb, CAST.get(who, who), text, seed)
        a = tidy(a, loud); write(os.path.join(work, key(who, t) + ".wav"), a)
        print("VOICE %3d/%d %5.0fs %-16s %4.1fs tries %d off %.2f %s %s" % (n + 1, len(todo), time.time() - t0, who or "Narrator", len(a) / R, tries, off, key(who, t), text[:50].encode("ascii", "replace").decode()), flush=True)
    print("VOICES DONE", len(todo), "all", len(first), "+", len(rest), flush=True)
