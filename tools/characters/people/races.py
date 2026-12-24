"""The head of every ancestry as a displacement of the pack's head. F: heads.Face (landmarks, brushes)."""
import numpy as np
from noise3 import fbm, cells

NAMES = ["Aetheris", "Clank", "Drakona", "Dwarf", "Earthkin", "Elf", "Emberkin", "Faerie", "Faun", "Firbolg", "Fungril", "Galapa", "Giant", "Gnome",
         "Goblin", "Halfling", "Human", "Infernis", "Katari", "Orc", "Ribbet", "Simiah", "Skykin", "Tidekin"]
# how large the eyes are, in steps of the Eyes_Large slider (-.5 is a real human's)
EYES = {"Drakona": -.6, "Dwarf": -.8, "Earthkin": -.9, "Elf": -.15, "Faerie": .55, "Faun": -.2, "Firbolg": -.5, "Fungril": .1, "Galapa": -.5, "Giant": -1.0, "Gnome": -.1,
        "Goblin": .45, "Halfling": -.25, "Katari": .30, "Orc": -.95, "Ribbet": 1.5, "Simiah": -.45, "Skykin": -.2, "Tidekin": -.05, "Clank": -.5}


def mix(F, **k):
    """A mixture of the face sliders."""
    return sum(F.sliders[n] * v for n, v in k.items())


def muzzle(F, dz, dy=0.0, wide=.032, high=.034, flat=0.0):
    """Nose and mouth pushed out together."""
    c = (F.nose + F.mouth) / 2 + [0, -.004, .004]
    m = F.m(c)
    w = np.exp(-(np.abs(m[:, 0]) / wide) ** 3 - (np.abs(m[:, 1]) / high) ** 3) * np.clip((m[:, 2] + .062) / .055, 0, 1)
    out = w[:, None] * np.array([0, dy, dz])
    if flat:
        out[:, 2] -= w * flat * np.maximum(F.v[:, 2] - c[2], 0)      # a snout has no nose standing out of it
    return out


def no_nose(F, k=1.0):
    return F.push(F.nose, [.017, .015, .024], [-.002 * k, .001, -.0175 * k]) + F.push([0, F.nose[1] + .016, F.nose[2] - .008], [.013, .016, .02], [0, 0, -.009 * k])


def no_ears(F, k=1.0):
    """Pressed flat against the skull."""
    v = F.v
    box = np.clip(1.6 - np.abs(v[:, 1] - F.ear0[1] - .002) / .030, 0, 1) * np.clip(1.7 - np.abs(v[:, 2] - F.ear0[2] + .010) / .028, 0, 1)
    return -np.c_[np.sign(v[:, 0]) * np.maximum(np.abs(v[:, 0]) - .0705, 0) * box * .96 * k, np.zeros((len(v), 2))]


def long_ears(F, out, up, back, k=1.0):
    """Drawn out to a point."""
    w = F.ear() * np.clip((F.v[:, 1:2] - F.ear0[1] + .012) / .040, 0, 1.4) ** 1.8 * k
    thin = -F.ear() * np.clip((F.v[:, 1:2] - F.ear0[1]) / .03, 0, 1) * np.c_[0 * F.v[:, :2], (F.v[:, 2] - F.ear0[2] + .006) * .45]
    return (w * np.array([out, up, back])) * np.c_[F.side, np.ones((len(F.v), 2))] + thin


def skull(F, c, r, k):
    return F.scale(c, r, k)


def shape(r, F):
    e, n, mo, ch = F.eye, F.nose, F.mouth, F.chin
    male = F.sex == "Male"
    v = F.v
    top = np.array([0, F.top - .05, e[2] - .085])
    if r == "Human":
        return np.zeros_like(v)
    if r == "Elf":
        return long_ears(F, .022, .058, -.030) + mix(F, Cheekbones_High=.9, Cheeks_Hollow=.5, Eyes_Upturned=.9, Jaw_Wide=-.5, Nose_Wide=-.3) + F.push(ch, [.03, .02, .03], [-.004, -.004, .002])
    if r == "Aetheris":
        return long_ears(F, .004, .012, -.010) + mix(F, Cheekbones_High=.8, Eyes_Upturned=.4, Nose_Hump=-.4, Jaw_Wide=-.2, Lips_Full=.4) + skull(F, top, [.09, .06, .10], [1, 1.10, 1.02])
    if r == "Dwarf":
        return mix(F, Nose_Wide=1.3, Nose_Long=.8, Nose_Hump=.6, Brow_Heavy=1.4, Jaw_Wide=1.1, Cheeks_Full=.9, Face_Aged=.45, Ears_Large=.5) + F.push(n, [.018, .015, .02], [.002, -.002, .006]) + skull(F, [0, mo[1], e[2] - .06], [.09, .07, .1], [1.08, .96, 1.03])
    if r == "Giant":
        return mix(F, Brow_Heavy=1.7, Jaw_Wide=1.5, Chin_Prominent=1.1, Nose_Wide=.9, Nose_Long=.8, Nose_Hump=1.0, Cheeks_Hollow=.7, Face_Aged=.5, Mouth_Wide=.5) + F.push([0, ch[1], ch[2] - .01], [.05, .022, .04], [.006, -.008, .004]) + skull(F, top, [.09, .06, .1], [.95, .94, 1])
    if r == "Halfling":
        return long_ears(F, .003, .014, -.006) + mix(F, Cheeks_Full=1.0, Nose_Upturned=.7, Nose_Wide=.35, Jaw_Wide=-.3, Lips_Full=.3) + F.push(ch, [.03, .02, .03], [0, .004, -.002])
    if r == "Gnome":
        return long_ears(F, .016, .022, -.012) + mix(F, Ears_Large=1.0, Nose_Long=1.9, Nose_Wide=1.0, Cheeks_Full=.7, Brow_Heavy=.4, Jaw_Wide=-.4, Face_Aged=.35) + F.push(n, [.016, .014, .022], [.002, -.001, .010]) + skull(F, top, [.09, .06, .1], [1.04, 1.12, 1.02])
    if r == "Faerie":
        return long_ears(F, .026, .030, -.030) + mix(F, Eyes_Upturned=1.6, Cheekbones_High=1.0, Jaw_Wide=-1.2, Nose_Long=-.9, Nose_Wide=-.5, Nose_Upturned=.4, Mouth_Wide=-.5) + F.push([.02, ch[1], ch[2] - .01], [.03, .02, .03], [-.007, .004, 0]) + skull(F, top, [.09, .07, .1], [1.04, 1.06, 1.02])
    if r == "Faun":
        return no_ears(F, .75) + mix(F, Nose_Wide=.8, Nose_Hump=.3, Eyes_Upturned=.8, Cheekbones_High=.6, Jaw_Wide=-.4, Brow_Heavy=.4) + muzzle(F, .007, 0, .026, .030) + F.push([0, n[1] + .022, n[2] - .010], [.018, .020, .02], [.003, 0, .004])
    if r == "Infernis":
        return long_ears(F, .012, .028, -.022) + mix(F, Cheekbones_High=1.4, Cheeks_Hollow=1.0, Brow_Heavy=1.1, Eyes_Upturned=1.1, Chin_Prominent=.8, Nose_Hump=.6) + F.push(ch, [.018, .018, .03], [-.003, -.006, .003])
    if r == "Orc":
        return long_ears(F, .012, .016, -.014) + mix(F, Brow_Heavy=2.1, Jaw_Wide=2.0, Chin_Prominent=.7, Nose_Wide=1.7, Nose_Long=-.5, Nose_Hump=-.6, Cheekbones_High=.8, Mouth_Wide=1.0, Cheeks_Hollow=.4) \
            + F.push(n, [.02, .016, .022], [.003, .004, -.006]) + F.push([0, mo[1] - .010, mo[2]], [.040, .012, .035], [.002, .002, .0085]) + F.push([0, ch[1], ch[2] - .012], [.045, .02, .04], [.007, -.004, .004]) + skull(F, top, [.09, .06, .1], [.93, .90, 1])
    if r == "Goblin":
        return long_ears(F, .125, .030, -.040, 1.0) + mix(F, Ears_Large=.8, Nose_Long=2.4, Nose_Hump=1.6, Nose_Wide=.5, Mouth_Wide=1.6, Brow_Heavy=1.1, Cheeks_Hollow=1.1, Cheekbones_High=1.1, Jaw_Wide=-.6, Face_Aged=.7, Lips_Full=-.6) \
            + F.push(n, [.014, .014, .02], [-.001, -.006, .010]) + F.push(ch, [.018, .018, .03], [-.002, -.006, .012]) + skull(F, top, [.09, .06, .1], [1.06, .84, 1.05])
    if r == "Firbolg":
        return no_ears(F) + muzzle(F, .026, -.005, .034, .036, .35) + mix(F, Brow_Heavy=.7, Jaw_Wide=.8, Nose_Long=-.4) + F.scale([0, n[1] - .002, n[2]], [.026, .016, .03], [1.8, 1.15, 1]) + F.push([0, n[1] + .028, n[2] - .012], [.024, .028, .03], [.007, 0, .013]) + F.push([.030, mo[1], mo[2]], [.02, .02, .03], [.006, 0, .002])
    if r == "Simiah":
        return no_ears(F, .5) + mix(F, Ears_Large=.9, Brow_Heavy=2.0, Nose_Wide=.9, Mouth_Wide=.9, Lips_Full=-.5) + no_nose(F, .75) + muzzle(F, .017, -.003, .037, .029) + F.push([0, ch[1], ch[2]], [.04, .02, .03], [.002, .006, -.003]) + F.push([.035, mo[1] + .002, mo[2] - .010], [.02, .02, .03], [.005, 0, .008]) + skull(F, top, [.09, .055, .1], [.96, .88, 1])
    if r == "Katari":
        return no_ears(F) + no_nose(F, .65) + muzzle(F, .017, .002, .025, .024, .25) + F.push([.012, mo[1] + .012, n[2] - .008], [.012, .010, .02], [.004, 0, .005]) + mix(F, Eyes_Upturned=1.5, Cheekbones_High=.7, Jaw_Wide=-.2, Nose_Wide=.4, Lips_Full=-.8, Mouth_Wide=-.2) \
            + F.push([0, n[1] + .024, n[2] - .012], [.016, .022, .02], [.004, 0, .005]) + F.push(ch, [.035, .02, .03], [0, .006, -.006]) + skull(F, top, [.09, .06, .1], [1.04, .92, 1]) + F.swell([.058, e[1] - .035, e[2] - .04], [.02, .03, .03], .006)
    if r == "Drakona":
        hard = (cells(v, 62, 3)[2] - .5)[:, None] * F.n * .0014
        return no_ears(F) + no_nose(F, .85) + muzzle(F, .048, -.004, .031, .032, .3) + F.push([0, n[1] + .030, n[2] - .015], [.022, .030, .03], [.004, 0, .020]) + mix(F, Brow_Heavy=2.6, Cheekbones_High=1.2, Jaw_Wide=1.1, Mouth_Wide=.9, Lips_Full=-1.1) \
            + F.push([.010, n[1] + .002, n[2] + .004], [.007, .007, .02], [.004, .004, .003]) + skull(F, top, [.09, .06, .1], [.94, .88, 1.06]) + hard
    if r == "Galapa":
        beak = F.push([0, mo[1] + .010, mo[2] + .004], [.011, .014, .02], [0, -.006, .013])
        return no_ears(F) + no_nose(F, 1.0) + muzzle(F, .024, -.002, .040, .032, .3) + beak + mix(F, Brow_Heavy=1.4, Lips_Full=-1.2, Mouth_Wide=1.4, Jaw_Wide=.6, Face_Aged=1.2) + skull(F, top, [.095, .07, .1], [.97, .82, 1.04]) + F.push([0, ch[1], ch[2]], [.04, .02, .03], [0, .007, -.006])
    if r == "Ribbet":
        up = F.push([e[0] + .008, e[1] + .004, e[2]], [.030, .026, .040], [.013, .024, .004])
        return no_ears(F) + no_nose(F, 1.12) + muzzle(F, .015, -.004, .052, .034, .4) + up + F.scale(mo, [.055, .022, .05], [1.85, 1, 1]) + mix(F, Lips_Full=-.4) + F.push([.045, mo[1] - .004, mo[2] - .03], [.035, .030, .045], [.014, 0, .004]) \
            + skull(F, top, [.095, .075, .11], [1.02, .66, 1.05]) + F.push([0, ch[1] - .01, ch[2] - .02], [.05, .025, .04], [.008, .004, .002])
    if r == "Fungril":
        return no_ears(F, .85) + no_nose(F, .55) + mix(F, Lips_Full=-.4, Mouth_Wide=-.4, Cheeks_Full=.5, Jaw_Wide=-.3, Nose_Wide=.4) + F.swell(v.mean(0), [.2, .2, .2], .0) + (fbm(v, 34, 3, 5) * .0016)[:, None] * F.n
    if r == "Clank":
        return no_ears(F, .8) + mix(F, Jaw_Wide=.5, Cheekbones_High=.6, Brow_Heavy=.3, Nose_Hump=-.4, Cheeks_Hollow=.7)
    if r == "Earthkin":
        d1, d2, idn = cells(v, 36, 9)
        hard = ((idn - .5) * .0065 - .0030 * np.clip(1 - (d2 - d1) * 7, 0, 1))[:, None] * F.n * (np.linalg.norm(F.m(e), axis=1) > .024)[:, None] * (np.linalg.norm(F.m(mo) / [1.4, 1, 1.5], axis=1) > .020)[:, None]
        return no_ears(F, .7) + mix(F, Brow_Heavy=2.2, Jaw_Wide=1.7, Nose_Wide=.9, Chin_Prominent=.6, Cheekbones_High=.8, Lips_Full=-.3) + hard
    if r == "Emberkin":
        return long_ears(F, .008, .018, -.016) + mix(F, Cheekbones_High=1.1, Cheeks_Hollow=.7, Brow_Heavy=.6, Jaw_Wide=.2)
    if r == "Skykin":
        return long_ears(F, .010, .030, -.038) + mix(F, Cheekbones_High=1.2, Nose_Hump=.9, Nose_Long=.6, Nose_Wide=-.5, Jaw_Wide=-.8, Cheeks_Hollow=.5, Eyes_Upturned=.6) + skull(F, top, [.09, .06, .1], [.97, 1.05, 1.05])
    if r == "Tidekin":
        return no_ears(F, .9) + no_nose(F, .30) + mix(F, Eyes_Upturned=.8, Cheekbones_High=1.0, Lips_Full=.5, Nose_Wide=.3, Jaw_Wide=-.4) + skull(F, top, [.09, .06, .1], [.97, 1.02, 1.06])
    raise KeyError(r)
