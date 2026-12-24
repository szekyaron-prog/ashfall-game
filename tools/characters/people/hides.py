"""The skins that aren't human: what they add over the human paint. Each is a recipe for skin.paint;
its pattern gets the colours so far and returns new ones, its height the relief that goes with them."""
import numpy as np
from noise3 import fbm, cells

sm = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
col = lambda *c: np.array(c, np.float32)


def lay(c, k, to):
    """Paint `to` over c by k."""
    return c * (1 - k[:, None]) + to * k[:, None]


def tone(c, k, by):
    return c * (1 + (col(*by) - 1) * np.clip(k, 0, 1)[:, None])


def zones(s):
    """0..1 maps every pattern needs: near the eyes, on the lips, front of the trunk, palms and soles, away from the face."""
    P = s.P
    e, mo = s.eye, s.mouth
    eye = s.near([e[0], e[1], e[2]], [.022, .016, .04])
    face = s.near([0, (e[1] + mo[1]) / 2, mo[2]], [.060, .060, .075])
    belly = sm(s.Nn[:, 2], .1, .75) * sm(P[:, 1], .7, .95) * (1 - sm(P[:, 1], mo[1] - .05, mo[1] + .02)) * (np.abs(P[:, 0]) < .2)
    throat = s.near([0, mo[1] - .085, mo[2] - .05], [.05, .05, .06])
    back = sm(-s.Nn[:, 2], -.1, .5)
    limb = sm(np.abs(P[:, 0]), .55, .75) + sm(-P[:, 1], -.35, -.05)
    return dict(eye=eye, face=face, belly=np.maximum(belly, throat), back=back, limb=np.clip(limb, 0, 1))


_memo = {}


def plates(s, seed):
    """Scales: rounded cells, small on the face and hands, larger on the crown, back and arms."""
    k = (id(s), seed)
    if k not in _memo:
        z = zones(s)
        q = s.P * [1, .72, 1]
        small, big = cells(q, 150, seed, .75), cells(q, 74, seed + 1, .75)
        w = sm(1 - np.clip(z["face"] * 1.2 + z["limb"] * .5, 0, 1) + .12 * fbm(s.P, 30, 2, seed), .35, .65)
        w = (w > .5).astype(np.float32)
        d1, d2, i = [a * (1 - w) + b * w for a, b in zip(small, big)]
        _memo[k] = (d1, np.clip((d2 - d1) * 2.6, 0, 1), i, w)
    return _memo[k]


def scales(s, c, i):
    z = zones(s); d1, rim, idn, w = plates(s, i["seed"])
    c = c * (.72 + .42 * idn + .16 * i["big"])[:, None]
    c = lay(c, z["belly"] * .75, col(.60, .50, .36) * (.8 + .3 * idn)[:, None])
    dark = sm(fbm(s.P * [1, 1.6, 1], 12, 3, 71) + .5 * z["back"], .25, .55)
    c = tone(c, dark * .75, (.42, .40, .42))
    c = c * (.30 + .70 * sm(rim, .02, .42))[:, None]
    c = c * (1 + .30 * np.clip(.35 - d1, 0, .35) / .35 * sm(rim, .3, .8))[:, None]
    return tone(c, z["eye"] * .7, (.45, .40, .40))


def scales_h(s, i):
    _, rim, idn, w = plates(s, i["seed"])
    return (sm(rim, 0, .75) * 2.6 + .5 * idn) * (1 + .9 * w) + .3 * i["small"]


def frog(s, c, i):
    z = zones(s); P = s.P
    d1, d2, idn = cells(P + .008 * np.stack([i["mid"]] * 3, 1), 21, 5)
    spot = sm(.44 * idn + .10 - d1, 0, .05) * (idn > .35) * (1 - z["belly"])
    ring = np.exp(-((.44 * idn + .10 - d1) / .035) ** 2) * (idn > .35) * (1 - z["belly"])
    c = lay(c, z["belly"] * .85, col(.62, .60, .44) * (.9 + .15 * i["mid"])[:, None])
    c = tone(c, spot * .85, (.32, .34, .26)); c = tone(c, ring * .5, (1.35, 1.35, 1.0))
    band = np.exp(-((P[:, 1] - s.eye[1] + .012 + .35 * (np.abs(P[:, 0]) - .03)) / .008) ** 2) * (np.abs(P[:, 0]) > .045) * i["headish"]
    return tone(tone(c, band * .8, (.32, .28, .22)), z["eye"] * .5, (.6, .55, .4))


def frog_h(s, i):
    d1, _, idn = cells(s.P, 130, 8)
    w = np.clip((.42 * idn - d1) * 5, 0, 1) * (idn > .5)
    return w * 2.4 + .35 * i["small"]


def turtle(s, c, i):
    z = zones(s); P = s.P
    d1, d2, idn = cells(P * [1, .55, 1], 88, 6)
    crack = 1 - sm(d2 - d1, .02, .22)
    st = sm(np.sin(np.arctan2(P[:, 0], P[:, 2] - s.eye[2] + .09) * 11 + 2.5 * fbm(P, 9, 2, 4)), .55, .85) * i["headish"] * (1 - z["eye"])
    c = lay(c, st * .60, col(.58, .50, .22) * (.8 + .3 * idn)[:, None])
    c = lay(c, z["belly"] * .6, col(.55, .49, .33) * (.85 + .2 * idn)[:, None])
    c = c * (.80 + .28 * idn)[:, None]
    return tone(c, crack * .75, (.36, .34, .30))


def turtle_h(s, i):
    d1, d2, idn = cells(s.P * [1, .55, 1], 88, 6)
    return sm(d2 - d1, 0, .35) * 2.6 + .6 * idn + .5 * i["small"]


def fungus(s, c, i):
    z = zones(s); P = s.P
    fib = fbm(P * [3.2, .5, 3.2], 60, 3, 4)
    c = c * (1 + .16 * fib + .10 * i["mid"])[:, None]
    edge = np.clip(z["limb"] + sm(fbm(P, 7, 3, 9), .15, .6) * .6, 0, 1)
    c = tone(c, edge * .7, (.62, .46, .52))
    d1, _, idn = cells(P, 46, 12)
    c = lay(c, sm(.32 * idn - d1, 0, .06) * (idn > .55) * .7, col(.74, .68, .56))
    d1, _, idn = cells(P, 120, 13)
    c = tone(c, sm(.30 * idn - d1, 0, .05) * (idn > .6) * .7, (.40, .34, .32))
    return tone(c, z["eye"] * .8, (.42, .32, .36))


def fungus_h(s, i):
    d1, _, idn = cells(s.P, 46, 12)
    return .8 * fbm(s.P * [3.2, .5, 3.2], 60, 3, 4) + 1.6 * sm(.32 * idn - d1, 0, .08) * (idn > .55)


def strands(s):
    """Short fur lying down and back: streaks along the body."""
    P = s.P
    side = np.abs(s.Nn[:, 0]) > .7
    u = np.where(side, P[:, 2], P[:, 0])
    arm = np.abs(P[:, 0]) > .22
    q = np.where(arm[:, None], np.stack([P[:, 0] * .10, P[:, 1], P[:, 2]], 1), np.stack([u + .10 * P[:, 1] * np.sign(P[:, 0]), P[:, 1] * .10, s.Nn[:, 0] * .01], 1))
    return fbm(q, 420, 3, 3), fbm(q, 130, 3, 7)


def fur(s, c, i):
    z = zones(s); P = s.P
    a, b = strands(s)
    c = c * (.86 + .34 * a + .26 * b + .12 * i["big"])[:, None]
    light = np.clip(z["belly"] * .9 + s.near(s.mouth + [0, .004, 0], [.030, .024, .035]) * .9 + s.near([s.eye[0], s.eye[1] + .018, s.eye[2]], [.02, .008, .03]) * .6, 0, 1)
    c = lay(c, light * .55, col(.66, .60, .50) * (.85 + .25 * a)[:, None])
    pt = P + .012 * np.stack([i["mid"]] * 3, 1)
    stripe = sm(np.sin(pt[:, 1] * 95 + 5 * fbm(P, 8, 2, 5) + 30 * np.abs(P[:, 0])), .45, .8) * (1 - light) * sm(fbm(P, 6, 2, 21), -.4, .1)
    c = tone(c, stripe * .50, (.42, .38, .36))
    nose = s.near(s.nose + [0, -.003, 0], [.011, .0085, .02])
    c = lay(c, sm(nose, .35, .6), col(.20, .13, .12))
    return tone(tone(c, z["limb"] * .5, (.55, .50, .48)), z["eye"] * .75, (.35, .30, .28))


def fur_h(s, i):
    a, b = strands(s)
    return 1.5 * a + 1.3 * b


def stone(s, c, i):
    z = zones(s); P = s.P
    d1, d2, idn = cells(P, 36, 9)
    f1, f2, idf = cells(P, 120, 10)
    c = c * (.72 + .40 * idn + .16 * i["mid"] + .14 * i["small"] + .12 * idf)[:, None]
    crack = 1 - sm(d2 - d1, .0, .10); thin = (1 - sm(f2 - f1, 0, .06)) * .5
    c = tone(c, np.maximum(crack, thin) * .85, (.25, .23, .21))
    moss = sm(fbm(P, 13, 5, 31) + .35 * s.Nn[:, 1] + .25 * crack, .30, .62) * (1 - z["face"] * .6)
    c = lay(c, moss * .8, col(.20, .25, .10) * (1 + .5 * i["small"] + .3 * i["fine"])[:, None])
    lichen = sm(fbm(P, 28, 3, 44), .45, .6) * (1 - moss)
    return lay(c, lichen * .55, col(.58, .56, .44))


def stone_h(s, i):
    d1, d2, _ = cells(s.P, 36, 9); f1, f2, _ = cells(s.P, 120, 10)
    return 3.0 * sm(d2 - d1, 0, .14) + 1.2 * sm(f2 - f1, 0, .08) + 1.0 * i["small"] + .5 * i["fine"]


def lava(s):
    P = s.P; z = zones(s)
    q = P + .010 * np.stack([fbm(P, 22, 3, 1), fbm(P, 22, 3, 2), fbm(P, 22, 3, 3)], 1)
    d1, d2, idn = cells(q, 27, 14)
    where = sm(fbm(P, 6.5, 3, 15) + .35 * z["limb"] + .22 * z["back"] - .30 * z["face"], .02, .42)
    return where, (1 - sm(d2 - d1, .01, .085)) * where, idn


def ember(s, c, i):
    where, crack, idn = lava(s)
    c = lay(c, where * .85, col(.10, .075, .065) * (.7 + .7 * idn + .4 * i["small"])[:, None])
    glow = np.exp(-((where - .25) / .16) ** 2)
    c = lay(c, glow * .5, col(.45, .16, .06))
    return lay(c, crack, col(.95, .38, .08))


def ember_glow(s):
    where, crack, idn = lava(s)
    hot = crack ** 1.5 * (.55 + .45 * fbm(s.P, 60, 2, 8))
    return np.clip(hot, 0, 1)[:, None] * col(1.0, .30, .05)


def ember_h(s, i):
    where, crack, idn = lava(s)
    return where * (1.2 * idn + 1.2 * i["small"]) - crack * 2.2


def infernal(s, c, i):
    z = zones(s); P = s.P
    dark = np.clip(z["limb"] + .8 * sm(fbm(P, 8, 4, 17), .1, .55) + .3 * z["back"], 0, 1)
    c = tone(c, dark * .8, (.36, .30, .34))
    v = 1 - np.abs(fbm(P, 17, 3, 19)) * 9
    c = tone(c, np.clip(v, 0, 1) * .55, (.45, .30, .34))
    ridge = np.exp(-((P[:, 0]) / .006) ** 2) * i["headish"] * sm(P[:, 1], s.eye[1] + .02, s.eye[1] + .05)
    return tone(tone(c, ridge * .5, (.4, .35, .35)), z["eye"] * .8, (.32, .26, .28))


def infernal_h(s, i):
    d1, d2, idn = cells(s.P, 70, 18)
    return (sm(d2 - d1, 0, .2) * 1.2) * sm(fbm(s.P, 8, 4, 17), .1, .5) + .4 * i["small"]


def orcish(s, c, i):
    z = zones(s); P = s.P
    c = c * (1 + .16 * i["big"] + .14 * i["mid"])[:, None]
    c = tone(c, sm(fbm(P, 11, 4, 23), .1, .6) * .55, (.66, .60, .56))
    c = lay(c, z["belly"] * .3, c * col(1.12, 1.05, 1.0))
    d1, _, idn = cells(P, 60, 25)
    wart = sm(.17 * idn - d1, 0, .05) * (idn > .74)
    c = tone(c, wart * .7, (.68, .52, .48))
    scar = np.zeros(len(P), np.float32)
    rng = np.random.default_rng(3)
    for _ in range(26):
        o = P[rng.integers(len(P))]; d = rng.normal(size=3); d /= np.linalg.norm(d); L = rng.uniform(.02, .055)
        t = np.clip((P - o) @ d, -L, L); q = np.linalg.norm(P - o - t[:, None] * d + .0015 * i["mid"][:, None], axis=1)
        scar = np.maximum(scar, np.clip(1.2 - q / (.0022 * (1.05 - np.abs(t) / L)).clip(1e-4), 0, 1))
    c = lay(c, scar * .65, c * col(1.35, 1.02, 1.0) + .03)
    return tone(c, z["eye"] * .7, (.48, .42, .40))


def orcish_h(s, i):
    d1, _, idn = cells(s.P, 60, 25)
    return 2.2 * sm(.19 * idn - d1, 0, .07) * (idn > .74) + .5 * i["small"]


def sky(s, c, i):
    z = zones(s); P = s.P
    q = P + .05 * np.stack([fbm(P, 5, 3, 1), fbm(P, 5, 3, 2), fbm(P, 5, 3, 3)], 1)
    cloud = sm(fbm(q, 10, 5, 27), -.05, .55)
    c = lay(c, cloud * .55, col(.80, .82, .84))
    c = tone(c, z["limb"] * .65, (.55, .62, .80))
    v = np.clip(1 - np.abs(fbm(P, 24, 3, 28)) * 11, 0, 1)
    c = tone(c, v * .35, (.55, .68, .95))
    return tone(c, z["eye"] * .55, (.55, .58, .80))


def tide(s, c, i):
    z = zones(s); P = s.P
    d1, rim, idn, w = plates(s, 51)
    on = np.clip(1.05 - z["face"] * 1.25 - z["belly"], 0, 1) * sm(fbm(P, 9, 3, 29), -.45, .05)
    c = lay(c, z["belly"] * .6, col(.66, .72, .68))
    c = c * (1 + on * (-.30 + .45 * idn))[:, None]
    c = tone(c, on * (1 - sm(rim, .02, .4)) * .8, (.36, .42, .50))
    st = sm(np.sin(P[:, 1] * 60 + 4 * fbm(P, 7, 2, 30)), .5, .9) * on
    c = tone(c, st * .55, (.38, .52, .62))
    y = s.mouth[1] - .055
    for k in range(3):                     # gills
        g = np.exp(-((P[:, 1] - y + .016 * k + .30 * (P[:, 2] - s.eye[2] + .09)) / .0018) ** 2) * (np.abs(P[:, 0]) > .034) * (np.abs(P[:, 2] - s.eye[2] + .088) < .024) * (P[:, 1] < s.mouth[1] - .02) * i["headish"]
        c = tone(c, g, (.50, .16, .18))
    return tone(c, z["eye"] * .6, (.45, .52, .62))


def tide_h(s, i):
    z = zones(s); _, rim, idn, _ = plates(s, 51)
    return sm(rim, 0, .7) * 1.8 * np.clip(1.05 - z["face"] * 1.25 - z["belly"], 0, 1)


def seams(s):
    """Where sheets of metal meet, and the rivets along them."""
    P, e, mo = s.P, s.eye, s.mouth
    x = np.abs(P[:, 0]); L = []
    head = P[:, 1] > mo[1] - .075
    L.append(np.where(head, np.abs(P[:, 1] - (e[1] + .040 + .10 * x)), 9)); L.append(np.where(head & (P[:, 1] > e[1] + .04), x, 9))
    L.append(np.where(head & (P[:, 1] < e[1] + .03), np.abs(x - (.050 + .10 * (P[:, 1] - mo[1]))), 9))
    L.append(np.where(head & (x < .05), np.abs(P[:, 1] - (mo[1] - .017 + 4 * x ** 2)), 9))
    L.append(np.where(head & (P[:, 2] < e[2] - .06), np.abs(P[:, 2] - (e[2] - .088)), 9))
    for h in (.93, 1.06, 1.20, 1.34): L.append(np.where(x < .19, np.abs(P[:, 1] - h - .02 * np.cos(x * 20)), 9))
    for a in (.21, .33, .455, .60, .71): L.append(np.where(P[:, 1] > 1.2, np.abs(x - a), 9))
    for h in (.12, .28, .44, .56, .72): L.append(np.where(P[:, 1] < .86, np.abs(P[:, 1] - h), 9))
    L.append(np.where((~head) & (x < .19) & (P[:, 1] > .9), x, 9))
    d = np.min(L, 0)
    r1, _, idr = cells(P, 62, 41, .25)
    rivet = (r1 < .16) & (d > .004) & (d < .013)
    return d, rivet


def clank(s, c, i):
    P = s.P; d, rivet = seams(s)
    c = np.ones_like(c) * np.array(col(*CLANK["base"]))
    c = c * (.86 + .14 * i["big"] + .13 * i["mid"] + .08 * i["small"])[:, None]
    scr = np.clip(1 - np.abs(fbm(P * [1, 6, 2], 40, 2, 33)) * 22, 0, 1)
    c = c * (1 + .35 * scr)[:, None]
    green = sm(fbm(P, 12, 5, 34) + .5 * np.exp(-d / .006), .28, .62)
    c = lay(c, green * .75, col(.20, .30, .25) * (1 + .4 * i["small"])[:, None])
    rust = sm(fbm(P, 17, 5, 35) + .45 * np.exp(-d / .004), .42, .72)
    c = lay(c, rust * .85, col(.25, .12, .055) * (1 + .5 * i["small"])[:, None])
    c = tone(c, np.exp(-(d / .0016) ** 2), (.08, .07, .06))
    return np.where(rivet[:, None], c * 1.35 + .03, c)


def clank_h(s, i):
    d, rivet = seams(s)
    return -6 * np.exp(-(d / .0018) ** 2) + 4.0 * rivet + .5 * i["small"] + .5 * i["mid"]


k = .69     # painted skin against the swatch it stands for
hue = lambda r, g, b: (r * k, g * k, b * k)
RECIPES = {
    "Scales": dict(base=hue(.62, .56, .48), beard=0, freckles=0, blood=.25, dirt=.45, age=0, pattern=scales, height=scales_h, pores=.1, gloss=.82, folds=.55, lips=(.30, .22, .19)),
    "Frog": dict(base=hue(.60, .70, .42), beard=0, freckles=0, blood=.2, dirt=.45, age=0, pattern=frog, height=frog_h, pores=.1, gloss=.55, folds=.5, lips=(.42, .42, .28)),
    "Turtle": dict(base=hue(.58, .60, .44), beard=0, freckles=0, blood=.2, dirt=.6, age=.8, pattern=turtle, height=turtle_h, pores=.1, gloss=1.05, folds=.6, lips=(.40, .36, .25)),
    "Fungus": dict(base=hue(.80, .72, .64), beard=0, freckles=0, blood=.35, dirt=.5, age=0, pattern=fungus, height=fungus_h, pores=.2, gloss=1.1, folds=.6, lips=(.42, .28, .30)),
    "Fur": dict(base=hue(.62, .54, .46), beard=0, freckles=0, blood=.1, dirt=.4, age=0, pattern=fur, height=fur_h, pores=0, gloss=1.25, folds=.4, lips=(.16, .11, .10)),
    "Stone": dict(base=hue(.62, .58, .51), beard=0, freckles=0, blood=0, dirt=.5, age=0, pattern=stone, height=stone_h, pores=0, gloss=1.4, folds=.5, lips=(.33, .29, .25)),
    "Ember": dict(base=hue(.80, .54, .40), beard=.2, freckles=0, blood=.9, dirt=.35, age=.2, pattern=ember, height=ember_h, glow=ember_glow),
    "Infernal": dict(base=hue(.72, .40, .38), beard=.2, freckles=0, blood=.6, dirt=.4, age=.3, pattern=infernal, height=infernal_h, lips=(.26, .10, .11)),
    "Orcish": dict(base=hue(.56, .62, .42), beard=.5, freckles=.1, blood=.55, dirt=.7, age=.6, pattern=orcish, height=orcish_h, lips=(.36, .27, .20)),
    "Sky": dict(base=hue(.76, .80, .86), beard=0, freckles=0, blood=.35, dirt=.3, age=0, pattern=sky, lips=(.44, .40, .50)),
    "Tide": dict(base=hue(.52, .67, .71), beard=0, freckles=0, blood=.25, dirt=.3, age=0, pattern=tide, height=tide_h, pores=.3, gloss=.7, lips=(.34, .34, .42)),
    "Clank": dict(base=hue(.72, .62, .48), beard=0, freckles=0, blood=0, dirt=.4, age=0, pattern=clank, height=clank_h, pores=0, gloss=.75, folds=.5),
}
CLANK = RECIPES["Clank"]
