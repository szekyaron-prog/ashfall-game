"""The music of Ashfall, written out note by note. Everything sits around D minor, so any
piece can fade into any other. Two tunes come back in different clothes:

LAMENT  the song of the hero: menu, shore, battle, victory
ASK     the Asker's question, D to E flat, never answered: vision, wood, den, night
"""
from orchestra import Track, note

V1 = "VSCO 1 Percussion/"
BIG = V1 + "drums/bass/bdrum_fff*"
SOFT_BIG = "Percussion/BDrumNewhit_v4*"
DEEP = "Percussion/BDrumNewhit_v7*"
HIDE = V1 + "drums/other/ethnic/giant/sticks/*_f_*"
HIDE_SOFT = V1 + "drums/other/ethnic/giant/hand/*_mp_*"
MALLET = V1 + "drums/other/ethnic/giant/mallet/*_ff_*"
TENOR = V1 + "drums/tenor/tenor_lower/tenor_ff_*"
TENOR_SOFT = V1 + "drums/tenor/tenor_lower/tenor_mf_*"
LOG = "Percussion/LogDrumLo*v3*"
ANVIL = "Percussion/Anvil_Hit1_v3*"
GONG = V1 + "varMetal/Gong/gong_hit_f.wav"
GONG_SOFT = V1 + "varMetal/Gong/gong_hit_mp.wav"
GONG_SCRAPE = V1 + "varMetal/Gong/gong_scrape_1.wav"
CYMBAL = "Percussion/cymbal-crash1_ff*"
CYMBAL_RISE = "Percussion/susCymb1-cresc-Long*"
CYMBAL_RISE_SHORT = "Percussion/susCymb1-cresc-Median*"
BOWED = "Percussion/susCymb1-bow-1.wav"
BOWED_HIGH = "Percussion/susCymb1-bow-3.wav"
RUB = "Percussion/bassdrum_rub[234]*"
DRUM_ROLL = V1 + "drums/bass/bdrum_roll_quieter.wav"

LAMENT = ("D4:1.5 E4:.5 F4:2 E4:1 C4:1 A3:2 Bb3:1.5 C4:.5 D4:1 F4:1 E4:3 -:1 "
          "D4:1.5 E4:.5 F4:1 A4:1 G4:1.5 F4:.5 E4:1 C4:1 Bb3:1 D4:1 C#4:2 D4:3 -:1")
LAMENT_BASS = "D2:4 C2:4 Bb1:4 A1:4 D2:4 C2:4 G1:2 A1:2 D2:4"
LAMENT_CELLO = "A2:4 A2:4 Bb2:4 A2:4 A2:4 G2:4 G2:2 A2:2 A2:4"
LAMENT_VIOLA = "F3:4 E3:4 D3:4 C#3:4 F3:4 E3:4 D3:2 E3:2 D3:4"

# kettle drums: recording, and the note it was tuned to
KETTLES = [(1, 42.0), (2, 47.2), (3, 49.4), (4, 52.3), (5, 55.0)]


def shift(text, octaves):
    """The same line in another octave."""
    out = []
    for word in text.split():
        names, length = word.split(":")
        if names != "-":
            names = "+".join(n[:-1] + str(int(n[-1]) + octaves) for n in names.split("+"))
        out.append(names + ":" + length)
    return " ".join(out)


def kettle(t, beat, name, db, roll=False, **kw):
    midi = note(name)
    i, tuned = min(KETTLES, key=lambda k: abs(k[1] - midi))
    path = "Percussion/Timpani/Rolls/Timpani%d_Roll_v3*" if roll else "Percussion/Timpani/Timpani%d_Hit_v3*"
    t.hit(path % i, beat, db, midi - tuned, 0.1, bus="kettles", **kw)


def harp(t, beat, names, step, vel, who="harp", ring=4.0):
    """Plucked one after the other and left to ring."""
    for i, n in enumerate(names.split()):
        if n != "-":
            t.play(who, beat + i * step, note(n), ring, vel)


def last_vigil(o):
    """Menu. The lament, first alone, then with everyone."""
    t = Track(o, 56, 128, 3)
    low = dict(attack=1.2, release=2.2)
    for b in range(0, 16, 8):
        t.line("bass_plain", b, "D2:8", 0.55, 0.6, **low)
        t.line("cellos", b, "D2+A2:8", 0.42, 0.6, **low)
    t.hit(GONG_SOFT, 0, -13, lp=2500, release=6)
    t.hit(BOWED, 8, -24, -3, -0.3, lp=5000, attack=1.5, release=4)
    harp(t, 2, "D3 A3 D4 E4 F4", 0.5, 0.55)
    harp(t, 10, "D3 Bb3 D4 E4 A4", 0.5, 0.52)
    t.line("fiddle", 12, "A3:1 D4:1 Eb4:2.6", 0.4, attack=0.35, release=1.0)
    # the lament, cellos alone over held strings
    t.line("cellos", 16, shift(LAMENT, -1), 0.72, attack=0.12, release=0.5)
    t.line("bass", 16, LAMENT_BASS, 0.5, 0.25, attack=0.4, release=0.9)
    t.line("violas", 16, "A3:4 A3:4 F3:4 E3:4 A3:4 G3:4 G3:2 E3:2 F3:4", 0.42, 0.25, attack=0.7, release=1.2)
    for i, c in enumerate(["D3 A3 F4", "C3 A3 E4", "Bb2 F3 D4", "A2 E3 C#4", "D3 A3 F4", "C3 G3 E4", "G2 D3 Bb3", "D3 A3 D4"]):
        harp(t, 16 + i * 4 + 2, c, 0.5, 0.4)
    # the horn looks further away
    t.line("horn", 48, "A3:2 C4:2 G3:3 E3:1 D4:2 Bb3:1 C4:1 D4:4 D4:2 C4:1 Bb3:1 A3:3 F3:1 G3:2 F3:1 D3:1 E3:2 C#3:2", 0.62, attack=0.12, release=0.6)
    t.line("bass", 48, "F1:4 C2:4 G1:4 D2:4 Bb1:4 F1:4 G1:4 A1:4", 0.55, 0.25, attack=0.4, release=0.9)
    t.line("cellos", 48, "C3:4 G2:4 Bb2:4 A2:4 F2:4 C3:4 D3:4 E3:4", 0.5, 0.25, attack=0.5, release=1.0)
    t.line("violas", 48, "F3+A3:4 E3+C4:4 D3+G3:4 F3+A3:4 D3+Bb3:4 F3+A3:4 G3+Bb3:4 A3+C#4:4", 0.45, 0.25, attack=0.6, release=1.2)
    t.line("violins", 48, "C5:4 G4:4 G4:4 A4:4 F4:4 A4:4 Bb4:4 A4:4", 0.36, 0.25, attack=0.9, release=1.3)
    kettle(t, 72, "A2", -21, roll=True, secs=8 * t.beat + 1, attack=5.0, release=1.2)
    t.hit(CYMBAL_RISE, 80, -21, release=2.5, back=True, lp=7000)
    # everyone
    kettle(t, 80, "D3", -12)
    t.hit(SOFT_BIG, 80, -12)
    t.line("violins", 80, shift(LAMENT, 1), 0.68, attack=0.1, release=0.5)
    t.line("violas", 80, LAMENT, 0.55, attack=0.12, release=0.5)
    t.line("horn", 80, "F3:4 E3:4 D3:2 F3:2 E3:2 C#3:2 D3:2 F3:2 G3:2 E3:2 D3:2 E3:2 D3:4", 0.58, attack=0.15, release=0.7)
    t.line("cellos", 80, "D3+A3:4 C3+A3:4 Bb2+F3:4 A2+E3:4 D3+A3:4 C3+G3:4 G2+D3:2 A2+E3:2 D3+A3:4", 0.6, 0.2, attack=0.3, release=0.9)
    t.line("bass", 80, LAMENT_BASS, 0.68, 0.2, attack=0.25, release=0.9)
    t.line("tuba", 80, LAMENT_BASS, 0.35, 0.1, attack=0.4, release=0.9)
    for b, n in ((88, "Bb2"), (92, "A2"), (96, "D3"), (104, "G2"), (106, "A2"), (108, "D3")):
        kettle(t, b, n, -17)
    # and nobody
    t.line("cellos", 112, "D2+A2:8", 0.5, 0.6, **low)
    t.line("bass_plain", 112, "D2:8", 0.5, 0.6, **low)
    t.line("cellos", 120, "D2+A2:8", 0.42, 0.6, **low)
    t.line("fiddle", 113, "F4:1.5 E4:.5 D4:3 -:1 A3:1 D4:1 Eb4:4", 0.46, attack=0.25, release=1.2)
    t.hit(BOWED, 118, -25, -3, 0.3, lp=5000, attack=1.5, release=4)
    harp(t, 122, "D3 A3 D4 A4", 0.75, 0.45)
    return t, dict(violins=1, violas=-4, cellos=0, bass=-2, bass_plain=-4, fiddle=0, horn=0, tuba=-8, harp=0, drums=0, kettles=0), dict(room=3.8, wet=0.42), -21


def contrition(o):
    """The prison ship. A slow work song nobody is singing."""
    t = Track(o, 69, 120, 5)
    chords = ["D2 A2 D3", "A1 E2 C#3", "D2 A2 F3", "D2 A2 F3", "G1 D2 Bb2", "C2 G2 E3", "A1 E2 C#3", "D2 A2 D3"]
    for bar in range(40):
        b = bar * 3
        r, f, th = chords[bar % 8].split()
        t.play("bass_pizz", b, note(r), 2, 0.72)
        t.play("bass_pizz", b + 2, note(f), 1, 0.5)
        t.hit(HIDE_SOFT, b, -17, -4, lp=1800)
        if bar % 2:
            t.hit(LOG, b + 2, -27, -5, 0.4, lp=1500)
        if bar >= 8:
            t.play("cellos_trem", b, note(th), 3, 0.34, attack=0.8, release=0.8, swell=[0.6, 1, 0.6])
        if bar % 8 == 7:
            t.hit(GONG_SCRAPE, b, -27, -6, -0.4, lp=3500, attack=0.5, release=2)
    song = "D3:2 F3:1 E3:2 D3:1 A3:2 G3:1 A3:3 Bb3:2 A3:1 G3:2 E3:1 E3:1.5 F3:.5 E3:1 D3:3"
    for b in (0, 24, 96):
        t.line("bass_plain", b, "D2:24", 0.3, 0.6, attack=2, release=2)
    t.line("bassoon", 24, song, 0.6, attack=0.08, release=0.4)
    t.line("violas", 48, "D3+F3:3 C#3+E3:3 D3+F3:3 F3+A3:3 D3+G3:3 E3+G3:3 E3+A3:3 D3+F3:3", 0.42, 0.2, attack=0.6, release=1.0)
    t.line("horn", 48, song, 0.5, attack=0.12, release=0.6)
    t.line("cellos", 72, song, 0.66, attack=0.1, release=0.5)
    t.line("fiddle", 72, "F4:3 E4:3 D4:3 F4:3 G4:3 E4:2 G4:1 A4:3 F4:3", 0.42, attack=0.4, release=0.9)
    t.line("violas", 72, "D3+A3:3 C#3+A3:3 D3+A3:3 D3+A3:3 D3+Bb3:3 E3+C4:3 E3+A3:3 F3+A3:3", 0.45, 0.2, attack=0.5, release=1.0)
    t.line("clarinet", 98, "A3:1 D4:1.5 Eb4:3.5 -:3 A3:1 D4:1 Eb4:1 D4:5", 0.36, attack=0.3, release=0.9)
    t.hit(RUB, 6, -24, 0, 0.3, lp=900, attack=0.4, release=1.5)
    t.hit(RUB, 114, -23, 0, -0.3, lp=900, attack=0.4, release=1.5)
    return t, dict(bass_pizz=-2, bass_plain=0, cellos_trem=-6, bassoon=-2, violas=-5, horn=-1, cellos=0, fiddle=-2, clarinet=-2, drums=0), dict(room=2.4, wet=0.34, dark=3000), -23


def asker(o):
    """The vision. A question asked again and again by something patient."""
    t = Track(o, 48, 96, 7)
    slow = dict(attack=2.2, release=3.0)
    for b in range(0, 96, 16):
        t.line("organ", b, "D2+A2:16", 0.5, 1.5, **slow)
        t.line("bass_plain", b + 4, "D2:12", 0.45, 1.0, **slow)
    for b, hi in ((4, "D5+Eb5"), (20, "A4+Bb4"), (36, "D5+Eb5"), (52, "F5+E5"), (68, "D5+Eb5"), (84, "A4+Bb4")):
        t.line("violins_trem", b, hi + ":8", 0.3, 0.8, attack=3, release=4, swell=[0.2, 1, 0.3])
    for b, who, line in ((6, "fiddle", "A3:1 D4:1 Eb4:4"), (22, "clarinet", "A3:1 D4:1 Eb4:4"),
                         (38, "fiddle", "A3:1 D4:1 Eb4:2 D4:1 C#4:3"), (54, "horn", "A2:1 D3:1 Eb3:4"),
                         (70, "fiddle", "A4:1 D5:1 Eb5:5"), (86, "clarinet", "D4:1 Eb4:1 A3:5")):
        t.line(who, b, line, 0.48, attack=0.35, release=1.6)
    t.line("violas", 32, "D3+A3:8 D3+Bb3:8 C#3+G3:8 D3+F3:8 Eb3+Bb3:8 D3+A3:8", 0.4, 0.8, **slow)
    t.line("cellos", 32, "D2:8 G2:8 A2:8 Bb2:8 G2:8 D2:8", 0.42, 0.8, **slow)
    for b, n in ((0, "D2"), (14, "A1"), (30, "D2"), (46, "Eb2"), (62, "D2"), (78, "Bb1")):
        t.play("piano", b, note(n), 7, 0.6)
        t.play("piano", b + 0.03, note(n) + 12, 7, 0.4)
    t.hit(GONG_SOFT, 0, -15, -3, lp=1800, release=8)
    t.hit(GONG_SOFT, 48, -17, -3, lp=1800, release=8)
    for b, p in ((10, -0.5), (42, 0.5), (74, -0.2)):
        t.hit(BOWED, b, -23, -4, p, lp=4500, attack=2, release=5)
    for b in (18, 50, 82):
        t.hit(RUB, b, -19, -2, 0.2, lp=700, attack=0.8, release=2)
    return t, dict(organ=-3, bass_plain=-1, violins_trem=-5, fiddle=0, clarinet=-1, horn=-1, violas=-4, cellos=-2, piano=3, drums=-3), dict(room=5.2, wet=0.6, dark=3500), -23


def shore(o):
    """The beach after the wreck. Quiet, and glad of it."""
    t = Track(o, 60, 112, 9)
    chords = [("D2", "D3 A3 E4 F4 A4 F4 E4 A3"), ("Bb1", "Bb2 F3 D4 F4 A4 F4 D4 F3"),
              ("F1", "F2 C3 A3 C4 G4 C4 A3 C3"), ("C2", "C3 G3 D4 E4 G4 E4 D4 G3"),
              ("G1", "G2 D3 Bb3 D4 A4 D4 Bb3 D3"), ("F1", "F2 C3 A3 D4 F4 D4 A3 C3"),
              ("Bb1", "Bb2 F3 A3 D4 F4 D4 A3 F3"), ("A1", "A2 E3 A3 D4 E4 C#4 A3 E3")]
    for bar in range(28):
        root, arp = chords[bar % 8] if bar < 24 else chords[[0, 4, 6, 7][bar - 24]]
        thin = bar < 4 or bar >= 24
        harp(t, bar * 4, arp if not thin else " ".join(arp.split()[:5]), 0.5, 0.5 if not thin else 0.42, ring=3)
        t.play("bass_plain", bar * 4, note(root), 4.5, 0.4, attack=0.9, release=1.5)
    pad = "D3+A3:4 D3+F3:4 C3+A3:4 E3+G3:4 D3+Bb3:4 C3+A3:4 D3+F3:4 E3+A3:2 E3+C#4:2"
    for b in (16, 48):
        t.line("violas", b, pad, 0.36, 0.3, attack=1.0, release=1.6)
    t.line("clarinet", 16, "-:1 A3:1 D4:1 E4:1 F4:3 D4:1 C4:3 A3:1 G3:4 -:1 Bb3:1 D4:1 F4:1 A4:2 G4:1 F4:1 D4:3 C4:1 E4:2 C#4:2", 0.52, attack=0.14, release=0.6)
    t.line("cellos", 32, "Bb2:4 A2:4 F2:4 A2:4 D3:4 F3:4 C3:4 E3:4 D3:4 F3:4 D3:4 A2:4", 0.42, 0.3, attack=0.8, release=1.4)
    t.line("fiddle", 48, "A4:3 F4:1 D4:3 E4:1 F4:2 C4:2 D4:1 E4:1 G4:2 F4:1.5 D4:.5 Bb3:2 A3:2 C4:1 F4:1 D4:3 F4:1 E4:4", 0.5, attack=0.2, release=0.8)
    # the lament, as if remembered
    t.line("flute", 80, "D4:1.5 E4:.5 F4:2 D4:4 C4:3 A4:1 G4:4", 0.42, attack=0.15, release=0.8)
    t.line("violas", 80, "D3+A3:4 D3+F3:4 C3+A3:4 E3+G3:4", 0.36, 0.3, attack=1.0, release=1.6)
    t.line("clarinet", 98, "D4:2 A3:4 -:1 E4:2 C#4:3", 0.36, attack=0.3, release=1.2)
    t.hit(BOWED, 0, -29, -3, 0.4, lp=4500, attack=2, release=5)
    t.hit(BOWED_HIGH, 64, -31, -5, -0.4, lp=5000, attack=2, release=5)
    return t, dict(harp=0, bass_plain=-1, violas=-4, clarinet=1, cellos=-4, fiddle=-1, flute=-1, drums=0), dict(room=3.4, wet=0.42), -23


def drowned_wood(o):
    """The forest. Calm on top, something wrong underneath."""
    t = Track(o, 54, 112, 11)
    slow = dict(attack=1.8, release=2.6)
    low = ["D2", "D2", "Db2", "D2", "Bb1", "A1", "Ab1", "D2"] * 2
    inner = ["F3+A3", "F3+A3", "F3+Bb3", "F3+A3", "D3+F3", "E3+A3", "F3+B3", "F3+A3"] * 2
    for i in range(14):
        b = i * 8
        j = i % 8 if i < 13 else 7
        t.play("bass_plain", b, note(low[j]), 8.8, 0.45, **slow)
        t.line("cellos_trem", b, low[j].replace("2", "3").replace("1", "2") + ":8", 0.26, 0.8, attack=2, release=2.5, swell=[0.4, 1, 0.5])
        if i >= 2:
            t.line("violas", b, inner[j] + ":8", 0.34, 0.8, **slow)
    for b, n in ((0, "D3 A3 Eb4"), (12, "D3 F3 A3"), (28, "Db3 F3 Bb3 F4"), (44, "Bb2 F3 D4"), (58, "Ab2 B3 F4"), (76, "D3 A3 Eb4"), (92, "Db3 Bb3 F4"), (106, "D3 A3 D4")):
        harp(t, b, n, 0.75, 0.5, ring=6)
    t.line("flute", 18, "D4:1.5 Eb4:.5 D4:3 -:3 F4:1 E4:.5 Db4:.5 D4:4", 0.44, attack=0.2, release=1.0)
    t.line("clarinet", 34, "A3:1 D4:1 Eb4:3 -:1 D4:1 Bb3:1 A3:3", 0.44, attack=0.25, release=1.0)
    t.line("fiddle", 50, "F5:6 -:2 E5:3 Eb5:4", 0.32, attack=1.2, release=2.2)
    t.line("flute", 66, "A4:1.5 G4:.5 F4:1 D4:3 -:2 Eb4:1 D4:1 Db4:1 D4:4", 0.42, attack=0.2, release=1.0)
    t.line("horn", 82, "D3:2 F3:2 E3:1 C3:1 A2:4", 0.4, attack=0.4, release=1.5)
    t.line("fiddle", 96, "A4:3 Bb4:1 A4:5", 0.34, attack=0.8, release=2.0)
    for b in (7, 23, 39, 55, 71, 87, 103):
        t.hit(LOG, b, -26, -4, 0.5 if b % 32 > 15 else -0.5, lp=1600)
        t.hit(LOG, b + 0.5, -30, -4, 0.5 if b % 32 > 15 else -0.5, lp=1600)
    for b in (16, 64):
        t.hit(HIDE_SOFT, b, -20, -5, lp=900)
    t.hit(BOWED, 26, -26, -5, -0.5, lp=4500, attack=2, release=5)
    t.hit(BOWED_HIGH, 74, -29, -6, 0.5, lp=4500, attack=2, release=5)
    t.hit(GONG_SCRAPE, 100, -29, -7, 0.3, lp=3000, attack=0.6, release=3)
    return t, dict(bass_plain=-2, cellos_trem=-5, violas=-4, harp=-1, flute=-1, clarinet=-1, fiddle=-3, horn=-2, drums=0), dict(room=4.0, wet=0.5, dark=3600), -24


def den(o):
    """Under the dam. Mostly breath, and once in a while a step."""
    t = Track(o, 46, 88, 13)
    slow = dict(attack=2.5, release=3.5)
    for b, n in ((0, "D2"), (12, "D2"), (24, "Eb2"), (36, "D2"), (48, "Db2"), (60, "D2"), (72, "Eb2"), (80, "D2")):
        t.play("bass_plain", b, note(n), 13, 0.5, **slow)
        t.play("bass", b + 5, 38, 8, 0.42, **slow)  # rubs against the step above and below
        t.play("cellos", b + 2, 45, 9, 0.32, **slow)
    for b, line in ((8, "D2:5"), (30, "Eb2:3 D2:4"), (54, "Bb1:3 A1:4"), (76, "D2:2 Eb2:5")):
        t.line("trombone", b, line, 0.42, 0.4, attack=1.2, release=2.0, swell=[0.3, 1, 0.4])
    for b, hi in ((16, "C#4+D4"), (42, "D4+Eb4"), (66, "G#3+A3")):
        t.line("violas_trem", b, hi + ":7", 0.26, 0.6, attack=2.5, release=3, swell=[0.2, 1, 0.2])
    for b in range(0, 88, 8):  # a heart, or a tail on mud
        t.hit(SOFT_BIG, b, -19, -3, lp=350)
        t.hit(SOFT_BIG, b + 0.7, -23, -3, lp=350)
    for b in (4, 21, 38, 57, 71):
        t.hit(RUB, b, -18, -3, 0.4 if b % 2 else -0.4, lp=600, attack=0.8, release=2.5)
    t.hit(BOWED, 14, -24, -7, 0.5, lp=3800, attack=2, release=5)
    t.hit(BOWED, 50, -25, -8, -0.5, lp=3800, attack=2, release=5)
    t.hit(GONG_SCRAPE, 28, -24, -8, -0.3, lp=2500, attack=0.6, release=3)
    t.hit(GONG_SOFT, 62, -20, -5, lp=1200, release=8)
    t.line("clarinet", 34, "A3:1 D4:1 Eb4:5", 0.3, attack=0.6, release=2.0)
    t.line("bassoon", 68, "D2:1 Eb2:1 D2:5", 0.36, attack=0.4, release=1.6)
    return t, dict(bass_plain=1, bass=-3, cellos=-4, trombone=-2, violas_trem=-5, clarinet=-3, bassoon=-3, drums=-1), dict(room=5.0, wet=0.55, dark=2600), -24


# ---------- battle ----------
BARS = 64
BATTLE_BPM = 138
# the chord of every bar: root for the low strings and the notes above it
CHORD = {"Dm": ("D", "D F A"), "Eb": ("Eb", "Eb G Bb"), "Bb": ("Bb", "Bb D F"), "C": ("C", "C E G"),
         "Gm": ("G", "G Bb D"), "A": ("A", "A C# E"), "F": ("F", "F A C"), "Bbm": ("Bb", "Bb Db F")}
BATTLE = (["Dm"] * 7 + ["Eb"]                                      # it circles
          + ["Dm", "Dm", "Eb", "Dm", "Bb", "C", "Dm", "A"]         # horns
          + ["Bb", "Bb", "C", "C", "Dm", "Dm", "A", "A"]           # it comes
          + ["Dm"] * 4 + ["Eb"] * 2 + ["A"] * 2                    # only drums
          + ["Dm", "C", "Bb", "A", "Dm", "C", "Gm", "Dm"] * 2      # the lament, in steel
          + ["Gm", "Gm", "Bbm", "Bbm", "Dm", "Dm", "Eb", "Eb"]     # the ground gives way
          + ["Dm", "Dm", "Dm", "Eb", "Dm", "Dm", "A", "A"])


def near(name, low):
    """The lowest such note at or above low."""
    n = note(name + "0") if name[-1] not in "0123456789" else note(name)
    while n < low:
        n += 12
    return n


def battle(o):
    """The fight."""
    t = Track(o, BATTLE_BPM, BARS * 4, 17)
    strike = (0, 1.5, 3)  # three, three, two
    for bar, name in enumerate(BATTLE):
        b = bar * 4
        part = bar // 8
        root, tones = CHORD[name]
        tones = tones.split()
        r = near(root, 33)
        fifth = near(tones[2], r)
        drums_only = part == 3
        # low strings: a sawing figure with a sour semitone in it
        figure = [r, r, r + 12, r, r + 13 if name == "Dm" else fifth, r, r + 12, fifth]
        if not drums_only or bar >= 28:
            for i, n in enumerate(figure):
                loud = 0.78 if i in (0, 3, 6) else 0.6
                t.play("cellos_short", b + i / 2, n if n >= 36 else n + 12, 0.5, loud)
                if i in (0, 3, 6) or part in (4, 5):
                    t.play("bass_short", b + i / 2, n if n <= 50 else n - 12, 0.5, loud)
        # drums
        for i, at in enumerate(strike):
            t.hit(BIG if i == 0 else MALLET, b + at, -7 if i == 0 else -11, pan=(-0.1, 0.25, -0.25)[i], lp=6000)
        t.hit(DEEP, b, -9, lp=300)
        for at in ((2, 2.5) if bar % 2 else (2, 3.5)):
            t.hit(HIDE, b + at, -16, pan=0.35)
        if drums_only:
            for i in range(8):
                t.hit(TENOR_SOFT if i % 3 else TENOR, b + i / 2, -15 if i % 3 else -10, pan=-0.35, secs=0.4, release=0.25)
            t.hit(LOG, b + 1, -15, pan=0.5)
            t.hit(LOG, b + 2.75, -17, pan=0.5)
        if bar % 8 == 7:  # a run into the next part
            for i in range(8):
                t.hit(TENOR, b + 2 + i / 4, -19 + i * 1.3, pan=-0.35 + i * 0.09, secs=0.4, release=0.25)
            t.hit(CYMBAL_RISE_SHORT, b + 4, -17, back=True, lp=9000, release=1.5)
        if bar % 8 == 0:
            t.hit(CYMBAL, b, -17, lp=9000, release=2)
            kettle(t, b, "D3", -9)
        # upper strings push from the third part on
        if part in (2, 4, 5, 7):
            chord = [near(x, 55) for x in tones]
            for i in range(8):
                t.play("violas_short", b + i / 2, chord[(0, 1, 2, 1, 2, 1, 0, 2)[i]], 0.5, 0.62 if i in strike else 0.52)
        if part in (4, 5):
            chord = [near(x, 62) for x in tones]
            for i in range(16):
                t.play("violins_short", b + i / 4, chord[(0, 1, 2, 1)[i % 4]], 0.25, 0.6 if i % 4 == 0 else 0.5)
        # brass strikes
        if part in (2, 5, 6) or bar in (7, 28, 29, 30, 31, 63):
            for at in strike if bar % 2 else (0,):
                t.play("trombone_short", b + at, near(root, 38), 1, 0.8)
                t.play("trombone_short", b + at, near(tones[2], 45), 1, 0.7)
                t.play("tuba_short", b + at, r if r >= 34 else r + 12, 1, 0.8)
    # horns call
    call = "D3:3 E3:1 F3:4 G3:3 F3:1 D3:4 D3:3 F3:1 G3:2 E3:2 A3:6 C#4:2"
    t.line("horn", 32, call, 0.78, attack=0.05, release=0.3)
    t.line("trombone", 48, "F3:4 D3:4 D3:4 Bb2:4", 0.5, attack=0.1, release=0.4)
    t.line("violins_trem", 32, "D4+A4:8 Eb4+Bb4:4 D4+A4:4 D4+F4:4 E4+G4:4 D4+A4:4 C#4+E4:4", 0.5, attack=0.3, release=0.5)
    # it comes: rising brass
    t.line("trombone", 64, "Bb2:4 D3:4 C3:4 E3:4 D3:4 F3:4 E3:4 C#3:4", 0.72, attack=0.08, release=0.35)
    t.line("horn", 64, "D3:4 F3:4 E3:4 G3:4 F3:4 A3:4 A3:8", 0.74, attack=0.08, release=0.4)
    t.line("violins_trem", 64, "F4+Bb4:8 G4+C5:8 A4+D5:8 A4+E5:4 C#5+E5:4", 0.6, attack=0.3, release=0.5)
    # only drums: a cluster creeps up behind them
    t.line("violas_trem", 96, "D3+Eb3:8 F3+Gb3:8 G3+Ab3:8 A3+Bb3:8", 0.5, attack=1.0, release=0.8, swell=[0.4, 1])
    t.line("trombone", 96, "D2:6 -:2 D2:6 -:2 Eb2:6 -:2", 0.66, attack=0.3, release=0.8, swell=[0.4, 1, 0.8])
    # the lament at half pace, violins and horns, then with violins an octave up
    steel = LAMENT
    t.line("horn", 128, shift(LAMENT, -1), 0.85, attack=0.05, release=0.3)
    t.line("trumpet", 128, steel, 0.5, attack=0.06, release=0.3)
    t.line("violins", 128, steel, 0.66, attack=0.06, release=0.3)
    t.line("violins", 160, shift(LAMENT, 1), 0.78, attack=0.06, release=0.3)
    t.line("horn", 160, shift(LAMENT, -1), 0.85, attack=0.05, release=0.3)
    t.line("trumpet", 160, steel, 0.65, attack=0.06, release=0.3)
    for b in (128, 160):
        t.line("trombone", b, "D3:4 C3:4 Bb2:4 A2:4 D3:4 C3:4 G2:2 A2:2 D3:4", 0.66, attack=0.07, release=0.4)
        t.line("tuba", b, "D2:4 C2:4 Bb1:4 A1:4 D2:4 C2:4 G1+G2:2 A1:2 D2:4", 0.62, attack=0.07, release=0.4)
        t.line("cellos", b, "A3:4 G3:4 F3:4 E3:4 A3:4 G3:4 D3:2 E3:2 F3:4", 0.55, attack=0.15, release=0.4)
    # the ground gives way
    t.line("violins_trem", 192, "Bb4+D5:8 Bb4+Db5:8 A4+D5:8 Bb4+Eb5:4 G4+Eb5:4", 0.66, attack=0.3, release=0.6, swell=[0.6, 1])
    t.line("cellos_trem", 192, "G2+D3:8 Bb2+F3:8 D3+A3:8 Eb3+Bb3:8", 0.6, attack=0.3, release=0.6)
    t.line("horn", 192, "G3:6 A3:2 Bb3:4 Db4:4 D4:6 A3:2 Bb3:8", 0.76, attack=0.08, release=0.4)
    kettle(t, 216, "A2", -14, roll=True, secs=8 * t.beat, attack=2.0, release=0.3)
    # back to circling
    t.line("trombone", 224, "D3:3 Eb3:5 D3:3 Eb3:5 D3:8 A2:4 C#3:4", 0.62, attack=0.08, release=0.5)
    return t, dict(cellos_short=1, bass_short=1, violas_short=1, violins_short=-1, trombone_short=1, tuba_short=-3, horn=1, trumpet=1, trombone=-1, tuba=-2,
                   violins=4, violins_trem=-2, violas_trem=-2, cellos=-6, cellos_trem=-5, drums=3, kettles=2), dict(room=2.2, wet=0.26, dark=4800, wets={"drums": 0.7}), -17


def battle_peril(o):
    """Played over the fight, bar for bar, when it goes badly."""
    t = Track(o, BATTLE_BPM, BARS * 4, 19)
    for bar, name in enumerate(BATTLE):
        b = bar * 4
        root, tones = CHORD[name]
        tones = tones.split()
        for i in range(16):
            t.hit(TENOR if i % 6 == 0 else TENOR_SOFT, b + i / 4, -12 if i % 6 == 0 else -20, pan=0.4, secs=0.4, release=0.25)
        for i in (1, 3):
            t.hit(ANVIL, b + i, -23, -3, -0.45, lp=7000)
        hi = near(tones[0], 74)
        t.play("violins_trem", b, hi, 4.1, 0.55, attack=0.1, release=0.3)
        t.play("violins_trem", b, hi + 1, 4.1, 0.42, attack=0.6, release=0.3, swell=[0.1, 1])
        for i, n in enumerate((12, 13, 12, 7)):
            t.play("violins_short", b + i, near(root, 62) + n, 0.5, 0.72)
            t.play("violins_short", b + i + 0.5, near(root, 62) + n, 0.5, 0.55)
        if bar % 2:
            t.play("trombone_short", b + 3.5, near(root, 45) + 1, 0.5, 0.8)
            t.play("trombone_short", b + 3, near(root, 45), 0.5, 0.8)
        if bar % 4 == 3:
            t.play("horn", b, near(root, 53) + 1, 3.6, 0.7, attack=0.5, release=0.4, swell=[0.2, 1])
    return t, dict(violins_trem=-3, violins_short=-1, trombone_short=-1, horn=-2, drums=0), dict(room=2.2, wet=0.26, dark=4800, wets={"drums": 0.7}), -20.5


def spared(o):
    """Dunmarrow by day. A hymn for people who will not say what it is for."""
    t = Track(o, 60, 112, 21)
    tune = ("A4:3 B4:.5 A4:.5 G4:2 D4:2 F4:1.5 G4:.5 A4:1 F4:1 E4:4 "
            "F4:1.5 G4:.5 A4:2 C5:1.5 B4:.5 G4:2 A4:1 F4:1 E4:1 C4:1 D4:4")
    chorale = "D3+F3+A3:4 D3+G3+B3:4 D3+F3+A3:4 C3+E3+A3:4 C3+F3+A3:4 C3+E3+G3:4 C3+F3+A3:2 C3+E3+A3:2 D3+F3+A3:4"
    ground = "D2:4 G2:4 D2:4 A2:4 F2:4 C2:4 F2:2 A2:2 D2:4"
    soft = dict(attack=0.35, release=0.9)
    t.line("organ", 0, chorale, 0.42, 0.15, **soft)
    t.line("organ", 0, ground, 0.45, 0.15, **soft)
    t.line("fiddle", 16, "F4:1.5 G4:.5 A4:2 C5:1.5 B4:.5 G4:2 A4:1 F4:1 E4:1 C4:1 D4:4", 0.46, attack=0.18, release=0.8)
    for b, who, v in ((32, "fiddle", 0.6), (72, "fiddle", 0.6)):
        t.line(who, b, tune, v, attack=0.15, release=0.7)
        t.line("organ", b, chorale, 0.36, 0.15, **soft)
        t.line("bass_plain", b, ground.replace("G2", "G1").replace("A2", "A1").replace("F2", "F1"), 0.42, 0.3, attack=0.6, release=1.2)
        t.line("violas", b, "F3:4 G3:4 A3:4 E3:4 F3:4 E3:4 F3:2 E3:2 F3:4", 0.38, 0.3, attack=0.7, release=1.2)
    t.line("cellos", 72, "D3:3 C3:1 B2:4 A2:2 D3:2 C3:4 A2:2 C3:2 E3:3 D3:1 C3:2 A2:2 D3:4", 0.55, attack=0.2, release=0.8)
    t.line("flute", 72, "D5:4 B4:4 D5:4 C5:4 A4:4 G4:4 A4:2 G4:2 F4:4", 0.3, attack=0.4, release=1.0)
    for i, c in enumerate(["D3 A3 D4", "G2 D3 B3", "D3 A3 F4", "A2 E3 C4", "F2 C3 A3", "C3 G3 E4", "F2 C3 A3", "D3 A3 D4"]):
        harp(t, 32 + i * 4 + 1, c, 1.0, 0.36)
        harp(t, 72 + i * 4 + 1, c, 1.0, 0.42)
    # between verses: the harp, and a clarinet that has thought of something
    harp(t, 64, "D3 A3 D4 E4 F4 E4 D4 A3", 0.5, 0.45)
    harp(t, 68, "C3 A3 C4 E4", 0.75, 0.42)
    t.line("clarinet", 65, "A3:1 D4:2 C4:1 A3:3", 0.4, attack=0.2, release=0.9)
    t.line("organ", 104, "D2+D3+A3:7", 0.4, 0.4, attack=0.8, release=2.0)
    t.line("cellos", 104, "D2+A2:7", 0.36, 0.4, attack=1.0, release=2.0)
    t.line("clarinet", 105, "A3:1 D4:1 Eb4:3", 0.3, attack=0.4, release=1.4)
    return t, dict(organ=-2, fiddle=1, bass_plain=-1, violas=-3, cellos=-1, flute=-3, harp=0, clarinet=-1), dict(room=3.6, wet=0.45), -23


def after_the_bell(o):
    """Dunmarrow by night. The hymn again, with the doors shut."""
    t = Track(o, 50, 96, 23)
    slow = dict(attack=1.6, release=2.4)
    for b, n in ((0, "D2"), (16, "D2"), (32, "Bb1"), (40, "A1"), (48, "D2"), (64, "Db2"), (72, "D2"), (80, "D2")):
        t.play("bass_plain", b, note(n), 16.6 if b in (0, 16, 48, 80) else 8.6, 0.46, **slow)
        t.play("organ", b, note(n) + 12, 16 if b in (0, 16, 48, 80) else 8, 0.3, **slow)
    for i in range(24):  # a clock, or knuckles that do not knock
        if i % 6 != 5:
            t.play("cellos_pizz", i * 4, note("D2"), 1, 0.5)
            t.play("cellos_pizz", i * 4 + 2.5, note("A2" if i % 4 else "Bb2"), 1, 0.34)
    t.line("violas", 16, "F3+A3:8 G3+Bb3:8 F3+Bb3:8 E3+A3:4 E3+G3:4 F3+A3:8 F3+Ab3:8 F3+Bb3:8 F3+A3:8 D3+A3:8", 0.32, 0.8, **slow)
    t.line("fiddle", 18, "A4:3 Bb4:.5 A4:.5 G4:2 D4:3 -:1 F4:1.5 G4:.5 Ab4:3", 0.4, attack=0.35, release=1.4)
    t.line("clarinet", 34, "F3:1.5 G3:.5 Bb3:2 A3:1 F3:1 E3:3", 0.42, attack=0.25, release=1.2)
    t.line("violins", 48, "A5:7 -:1 Ab5:7 -:1 G5:7", 0.2, attack=2.5, release=3.0)
    t.line("cellos", 50, "A2:1 D3:1 Eb3:4 -:2 D3:1 Db3:3 Ab2:3", 0.44, attack=0.3, release=1.3)
    t.line("fiddle", 74, "D4:1 Eb4:4 -:1 D4:1 A3:4", 0.38, attack=0.4, release=1.6)
    harp(t, 0, "D3 A3 D4 Eb4", 1.0, 0.42, ring=6)
    harp(t, 30, "Bb2 F3 D4 E4", 1.0, 0.4, ring=6)
    harp(t, 62, "Db3 Ab3 F4", 1.0, 0.4, ring=6)
    harp(t, 88, "D3 Bb3 Eb4 A3", 1.0, 0.38, ring=6)
    t.hit(BOWED, 26, -27, -5, 0.5, lp=4000, attack=2, release=5)
    t.hit(BOWED_HIGH, 66, -29, -7, -0.5, lp=4000, attack=2, release=5)
    t.hit(RUB, 44, -21, -3, 0.2, lp=600, attack=0.8, release=2.5)
    t.hit(RUB, 84, -21, -4, -0.2, lp=600, attack=0.8, release=2.5)
    return t, dict(bass_plain=0, organ=-6, cellos_pizz=1, violas=-5, fiddle=-1, clarinet=-1, violins=-3, cellos=-2, harp=-1, drums=-3), dict(room=4.2, wet=0.5, dark=3200), -24


# ---------- played once ----------
def victory(o):
    """It is dead. That is all there is to say for it."""
    t = Track(o, 60, 11, 25, loop=False, tail=4)
    kettle(t, 0, "D3", -8)
    t.hit(BIG, 0, -9, lp=4000)
    t.hit(GONG_SOFT, 0, -14, -2, lp=2500, release=6)
    t.line("horn", 0, "D3:1.5 E3:.5 F3:1 A3:1 G3:1.5 F3:.5 E3:2 F#3:3", 0.72, attack=0.08, release=1.4)
    t.line("violins", 0, "D4:1.5 E4:.5 F4:1 A4:1 G4:1.5 F4:.5 E4:2 D4:3", 0.6, attack=0.1, release=1.6)
    t.line("violas", 0, "A3:4 Bb3:2 A3:2 A3:3", 0.5, attack=0.2, release=1.6)
    t.line("cellos", 0, "D3+A2:4 G2+D3:2 A2+E3:2 D2+A2:3", 0.6, attack=0.15, release=1.8)
    t.line("bass", 0, "D2:4 G1:2 A1:2 D2:3", 0.6, attack=0.15, release=1.8)
    kettle(t, 8, "D3", -14)
    return t, dict(horn=1, violins=0, violas=-4, cellos=-1, bass=-1, kettles=0, drums=0), dict(room=3.6, wet=0.42), -19


def defeat(o):
    """The dark comes up to meet you."""
    t = Track(o, 54, 9, 27, loop=False, tail=5)
    t.hit(GONG, 0, -10, -5, lp=1800, release=6)
    t.hit(DEEP, 0, -8, -2, lp=500)
    t.line("cellos", 0, "F3:1.5 E3:.5 D3:2 Db3:2 D3:3", 0.6, attack=0.12, release=1.8)
    t.line("violas", 0, "A3:4 Ab3:2 A3:3", 0.45, attack=0.3, release=1.8)
    t.line("bass", 0, "D2:4 Bb1:2 D2:3", 0.6, attack=0.2, release=2.0)
    t.line("trombone", 4, "Bb2:2 A2:3", 0.4, attack=0.5, release=2.0)
    t.line("fiddle", 5, "D4:1 Eb4:3.5", 0.42, attack=0.4, release=2.0)
    return t, dict(cellos=1, violas=-3, bass=-1, trombone=-4, fiddle=-1, drums=0), dict(room=4.6, wet=0.5, dark=3000), -21


# file name: piece
PIECES = {
    "music_menu": last_vigil,
    "music_ship": contrition,
    "music_vision": asker,
    "music_shore": shore,
    "music_wood": drowned_wood,
    "music_den": den,
    "music_battle": battle,
    "music_battle_peril": battle_peril,
    "music_village": spared,
    "music_night": after_the_bell,
    "music_victory": victory,
    "music_defeat": defeat,
}
