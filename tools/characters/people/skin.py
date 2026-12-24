"""Realistic skin on the pack's bodies: worked out per point in 3D (blotches, freckles, veins,
stubble, pores, dirt) over the pack's own shading, then baked into albedo, normal and roughness.
paint(sex, part, recipe) -> three pictures. part "head" fills its own picture, "body" the whole atlas."""
import os
import numpy as np
from PIL import Image
from scipy import ndimage
import mesh as M
from uvmap import raster, spread
from noise3 import fbm, cells
from body import find, load, pieces

HEAD_BOX = (0.0, 0.0, 0.5, 0.5)
_cache = {}


def grey(a):
    return a @ np.array([.3, .59, .11], a.dtype)


class Surface:
    def __init__(self, sex, part, N):
        g, rig, ms = load(sex)
        self.rig, self.sex, self.N = rig, sex, N
        d = ms["body"]
        kind = pieces(d, rig)
        self.box = HEAD_BOX if part == "head" else (0, 0, 1, 1)
        d = M.compact(d, (np.isin(kind, ["Head"]) & ~(d["uv"][d["f"]] > .5).any((1, 2))) if part == "head" else np.ones(len(kind), bool))
        self.pos, self.nor = raster(d, N, self.box)
        self.ok = ~np.isnan(self.pos[..., 0])
        self.P, self.Nn = self.pos[self.ok].astype(np.float32), self.nor[self.ok]
        self.eye = np.abs(ms["eyes"]["v"]); e = ms["eyes"]["v"]; e = e[e[:, 0] > 0]
        self.eye = (e.min(0) + e.max(0)) / 2
        self.mesh = d
        v = d["v"]
        front = v[(np.abs(v[:, 0]) < .008) & (v[:, 1] > self.eye[1] - .06) & (v[:, 1] < self.eye[1] - .01)]
        self.nose = front[np.argmax(front[:, 2])] * [0, 1, 1]
        tex = {"Male": ("T_Superhero_Male_Ligh.png", "T_Superhero_Male_Normal.png", "T_Superhero_Male_Roughness.png"),
               "Female": ("T_Superhero_Female_Light_BaseColor.png", "T_Superhero_Female_Normal.png", "T_Superhero_Female_Roughness.png")}[sex]
        self.paint = self._tex(tex[0], "")
        self.normal = self._tex(tex[1], "Unity - Godot")
        # mouth: where the pack painted it red
        p = self.paint[self.ok]
        red = p[:, 0] / np.maximum(p[:, 1], .02)
        near = np.linalg.norm((self.P - (self.nose + [0, -.032, -.012])) / [.034, .02, .04], axis=1) < 1
        self.lips = np.zeros(len(self.P), np.float32)
        self.mouth = self.nose + [0, -.032, -.012]
        if near.sum() > 100:
            thr = np.percentile(red[near], 97) * .38 + np.median(red[near]) * .62
            hot = near & (red > thr) & (self.P[:, 1] < self.nose[1] - .016)
            self.mouth = np.array([0, np.median(self.P[hot, 1]), np.percentile(self.P[hot, 2], 80)])
            m = np.zeros(self.ok.shape, np.float32); m[self.ok] = np.clip((red - thr) / (thr * .08) + .5, 0, 1) * (np.linalg.norm((self.P - self.mouth) / [.032, .013, .05], axis=1) < 1)
            self.lips = ndimage.gaussian_filter(m, N / 1400)[self.ok]

    def _tex(self, name, part):
        im = Image.open(find(name, part) if part else find(name)).convert("RGB")
        w, h = im.size
        b = self.box
        im = im.crop((int(b[0] * w), int(b[1] * h), int(b[2] * w), int(b[3] * h))).resize((self.N, self.N), Image.LANCZOS)
        return np.asarray(im, np.float32) / 255

    def near(self, c, r):
        """1 at c (and its mirror), fading out over r (a number or one per axis)."""
        q = self.P * [1, 1, 1]; q[:, 0] = np.abs(q[:, 0])
        return np.exp(-(((q - c) / r) ** 2).sum(1)).astype(np.float32)

    def image(self, a):
        out = np.zeros(self.ok.shape + a.shape[1:], np.float32)
        out[self.ok] = a
        return spread(out, self.ok)


def surface(sex, part, N):
    k = (sex, part, N)
    if k not in _cache:
        _cache[k] = Surface(*k)
    return _cache[k]


def tangent_normal(height, scale):
    """Picture of heights -> slopes (texel space; good enough for fine grain)."""
    return np.stack([-ndimage.sobel(height, 1), -ndimage.sobel(height, 0)], -1) * scale


HUMAN = dict(base=(.585, .425, .345), age=.35, dirt=.55, beard=.5, freckles=.35, blood=1.0)


def spots(s, c, i):
    """Old skin: thin, blotched, liver spots, small broken veins, furrows."""
    P = s.P
    d1, _, idn = cells(P, 58, 61)
    k = np.clip((.30 * idn + .02 - d1) * 14, 0, 1) * (idn > .60) * np.clip(.7 + fbm(P, 9, 2, 62), 0, 1)
    c = c * (1 + (np.array([.66, .54, .46]) - 1) * (k * .75)[:, None])
    v = np.clip(1 - np.abs(fbm(P, 150, 2, 63)) * 6, 0, 1) * (s.near([s.eye[0] + .010, s.nose[1] + .008, s.eye[2]], [.03, .02, .05]) + s.near(s.nose, [.016, .012, .02]))
    c = c * (1 + (np.array([1.02, .62, .58]) - 1) * (np.clip(v, 0, 1) * .6)[:, None])
    return c * (1 + .10 * i["big"] + .06 * i["mid"])[:, None]


def furrows(s, i=None):
    P, e, mo = s.P, s.eye, s.mouth
    ax = np.abs(P[:, 0]); y = P[:, 1] + .0016 * fbm(P, 40, 2, 64)
    w = lambda d, r: np.exp(-(d / r) ** 2)
    front = (P[:, 2] > e[2] - .055) * i["headish"]
    f = sum(w(y - (e[1] + .034 + .0095 * k + .10 * ax * (1 - ax * 9)), .0011) * np.clip(1.2 - ax / .042, 0, 1) for k in range(4)) * .9
    f = f + sum(w(ax - (.0060 + .0045 * k) - .25 * (y - e[1] - .02), .0009) * w(y - (e[1] + .022), .010) for k in range(2))
    a = np.arctan2(y - e[1], ax - e[0]); r = np.hypot(y - e[1], ax - e[0])
    f = f + np.clip(np.sin(a * 11 + 6 * r) * 3 - 2, 0, 1) * np.exp(-((r - .030) / .012) ** 2) * (np.abs(a) < 1.0)
    f = f + w(r - .0205, .0011) * (a < -.3) * .8 + w(r - .0245, .0010) * (a < -.5) * .5
    f = f + w(ax - (.018 + (s.nose[1] - y) * .46), .0016) * np.clip((s.nose[1] + .004 - y) / .006, 0, 1) * np.clip((y - mo[1] + .016) / .008, 0, 1) * 1.2
    f = f + np.clip(np.sin(ax * 2 * np.pi / .0042) * 3 - 1.9, 0, 1) * np.exp(-((y - mo[1] - .010) / .0045) ** 2) * (ax < .022) * .7
    f = f + w(np.sin((y + .3 * ax) * 2 * np.pi / .017), .22) * (P[:, 1] < mo[1] - .055) * (P[:, 1] > mo[1] - .12) * (ax < .05) * .5
    return np.clip(f, 0, 1.3) * front


def old(s, c, i):
    f = furrows(s, i) * i.get("age", 1)
    return spots(s, c, i) * (1 - np.clip(f, 0, 1) * .34)[:, None]


def weathered(s, c, i):
    """Sun, frost, drink and pox."""
    P = s.P
    raw = np.clip(s.near(s.nose, [.020, .016, .02]) + s.near([s.eye[0] + .012, s.nose[1] + .008, s.eye[2]], [.032, .020, .05]), 0, 1) * np.clip(.75 + .6 * i["mid"], 0, 1)
    c = c * (1 + (np.array([1.05, .66, .58]) - 1) * (raw * .30)[:, None])
    d1, _, idn = cells(P, 175, 71)
    pox = np.clip((.40 - d1) * 6, 0, 1) * (idn > .62) * s.near([.045, s.nose[1] - .004, s.eye[2] - .01], [.030, .030, .05])
    c = c * (1 - .18 * pox)[:, None]
    q = P - [.047, s.nose[1] + .012, 0]; t = q[:, 1] * .93 + q[:, 0] * .37; d = np.abs(q[:, 0] * .93 - q[:, 1] * .37 + .0012 * i["mid"])
    scar = np.exp(-(d / .0016) ** 2) * np.clip(1.4 - np.abs(t) / .020, 0, 1) * (P[:, 2] > s.eye[2] - .06)
    c = c * (1 - scar[:, None] * .5) + np.array([.66, .40, .34]) * scar[:, None] * .5
    return c * (1 - np.clip(furrows(s, i), 0, 1) * .16)[:, None]


def pocked(s, i):
    d1, _, idn = cells(s.P, 175, 71)
    return -2.4 * np.clip((.40 - d1) * 4, 0, 1) * (idn > .62) * s.near([.045, s.nose[1] - .004, s.eye[2] - .01], [.030, .030, .05]) - 1.6 * furrows(s, i)


OLD = dict(base=(.60, .455, .385), age=.7, dirt=.45, beard=.25, freckles=.5, blood=.85, pattern=old, height=lambda s, i: -4.2 * furrows(s, i) + .5 * i["small"], lips=(.47, .30, .27))
WEATHERED = dict(base=(.545, .385, .30), age=.6, dirt=.85, beard=.7, freckles=.7, blood=.85, pattern=weathered, height=pocked)


def paint(sex, part, r=HUMAN, N=2048, seed=3):
    s = surface(sex, part, N)
    P, Nn = s.P, s.Nn
    rig = s.rig
    male = sex == "Male"
    c = np.tile(np.array(r["base"], np.float32), (len(P), 1))

    def mul(k, col):
        nonlocal c
        c *= 1 + (np.array(col, np.float32) - 1) * np.clip(k, 0, 1)[:, None]

    big, mid, small = fbm(P, 9, 4, seed), fbm(P, 45, 4, seed + 11), fbm(P, 260, 3, seed + 23)
    fine = fbm(P, 1300, 2, seed + 31)
    # the pack's own shading: only its light and dark, softened, so its orange paint doesn't show
    L = grey(s.paint)
    Lb = ndimage.gaussian_filter(np.where(s.ok, L, 0), N / 14) / np.maximum(ndimage.gaussian_filter(s.ok.astype(np.float32), N / 14), 1e-3)
    sh = np.clip(L / np.maximum(Lb, .05), .55, 1.35)[s.ok]
    sh = np.where(s.lips > .3, 1, sh)
    c *= (sh ** .55)[:, None]
    # blood under the skin
    b = r["blood"]
    eye, nose, mouth = s.eye, s.nose, s.mouth
    headish = np.clip((P[:, 1] - rig.pack["neck_01"][1, 3]) / .06, 0, 1).astype(np.float32)
    ear = np.clip((np.abs(P[:, 0]) - .078) / .01, 0, 1) * headish * (P[:, 1] < eye[1] + .03)
    red = .55 * s.near(nose + [0, -.004, 0], [.017, .013, .02]) + .24 * s.near([eye[0] + .012, nose[1] + .006, eye[2]], [.030, .022, .05]) * (1 + .7 * mid) + .5 * ear + .3 * s.near([0, mouth[1] - .028, mouth[2]], [.018, .012, .03])
    knuck = np.zeros(len(P), np.float32)
    for n in rig.pack:
        if n.endswith("_l") and n.split("_")[0] in ("index", "middle", "ring", "pinky", "thumb") and "_leaf" not in n:
            knuck = np.maximum(knuck, s.near(rig.pack[n][:3, 3], .012) * (.8 if "_01" in n else .55))
    red = red + .6 * knuck + .10 * np.clip(big + .2, 0, 1) + .22 * np.clip(mid - .35, 0, 1)
    mul(red * b, (1.10, .70, .64))
    # thin skin round the eyes, hollow and bruised
    lid = np.linalg.norm((np.abs(P[:, :2] * [1, 1]) - eye[:2]) / [.024, .017], axis=1)
    sock = np.exp(-lid ** 2) * headish * (P[:, 2] > eye[2] - .03)
    bag = s.near([eye[0] - .002, eye[1] - .0165, eye[2] + .01], [.016, .0065, .03])
    mul(.60 * sock, (.80, .66, .66)); mul(.55 * bag, (.80, .70, .74))
    # yellow and grey patches: weather, age, bad food
    mul(.5 * np.clip(-big, 0, 1), (1.0, .95, .84)); mul(.35 * np.clip(fbm(P, 24, 3, seed + 5), 0, 1), (.90, .92, .95))
    c *= (1 + .085 * mid + .075 * small + .05 * fine + .05 * big)[:, None]
    # freckles, moles, sun spots
    d1, _, ident = cells(P, 210, seed + 2)
    where = np.clip(.35 + s.near([.03, nose[1] + .01, nose[2]], [.04, .025, .05]) + .5 * fbm(P, 14, 2, seed + 8), 0, 1)
    fr = np.clip(1 - d1 / (.16 + .22 * ident), 0, 1) * (ident > 1 - .55 * r["freckles"]) * where
    mul(fr * .55, (.70, .52, .42))
    d1, _, ident = cells(P, 34, seed + 3)
    mul(np.clip((.034 * ident + .008 - d1) * 70, 0, 1) * (ident > .76), (.48, .34, .29))
    # veins on hands and forearms
    v = 1 - np.abs(fbm(P * [1, .8, .8], 38, 2, seed + 40)) * 9
    out = np.clip((np.abs(P[:, 0]) - rig.pack["lowerarm_l"][0, 3]) / .1, 0, 1)
    mul(np.clip(v, 0, 1) * out * .28, (.80, .90, .95))
    # stubble and the shadow of a shaved beard
    if male and r["beard"] > 0:
        line = np.interp(np.abs(P[:, 0]), [0, .02, .034, .055, .075, .09], [mouth[1] + .017, mouth[1] + .017, mouth[1] + .000, mouth[1] + .012, mouth[1] + .036, mouth[1] + .05])
        jaw = np.clip((line - P[:, 1]) / .008 + .5 * mid, 0, 1) * np.clip((P[:, 1] - (mouth[1] - .085)) / .02, 0, 1) * (P[:, 2] > eye[2] - .115) * headish * (1 - np.clip(s.lips * 3, 0, 1))
        mul(jaw * r["beard"] * .8, (.70, .72, .74))
        d1, _, ident = cells(P, 950, seed + 4)
        mul(jaw * r["beard"] * np.clip((.30 - d1) * 9, 0, 1), (.34, .30, .28))
    # lips
    lip = np.clip(s.lips * 1.2, 0, 1)
    lc = np.array(r.get("lips", (.47, .255, .225) if male else (.52, .25, .235)), np.float32) * (1 + .12 * small + .10 * fbm(P * [3.2, .4, 1], 320, 2, seed + 9))[:, None]
    c = c * (1 - lip[:, None] * .82) + lc * lip[:, None] * .82
    c *= np.where((lip > .1) & (P[:, 1] > mouth[1]), .86, 1)[:, None]
    # hollows from the pack's normal map: where dirt sits
    nm = s.normal * 2 - 1
    h = -(ndimage.sobel(nm[..., 0], 1) - ndimage.sobel(nm[..., 1], 0))
    hollow = np.clip(ndimage.gaussian_filter(np.where(s.ok, h, 0), N / 700)[s.ok] * -1.5, 0, 1)
    mul(hollow * .55, (.60, .48, .42))
    if r["age"] > 0:   # lines across the brow, crow's feet
        q = P.copy(); q[:, 1] += .0025 * np.sin(P[:, 0] * 60) + .0012 * mid
        brow = s.near([0, eye[1] + .052, eye[2]], [.05, .02, .06]) * np.clip(np.sin(q[:, 1] * 2 * np.pi / .0098) * 2.2 - 1.3, 0, 1)
        ang = np.arctan2(q[:, 1] - eye[1], np.abs(q[:, 0]) - eye[0]); rad = np.hypot(q[:, 1] - eye[1], np.abs(q[:, 0]) - eye[0])
        crow = np.clip(np.sin(ang * 13) * 2 - 1, 0, 1) * np.exp(-((rad - .026) / .008) ** 2) * (np.abs(ang) < .8) * headish
        lines = np.clip(brow + crow, 0, 1) * r["age"]
        mul(lines * .7, (.72, .60, .55))
    else:
        lines = np.zeros(len(P), np.float32)
    # dirt: in hollows, at the jaw and neck, under the nails, and smeared where hands go
    smear = np.clip(fbm(P * [1, .55, 1], 20, 5, seed + 60) * 1.5 - .25, 0, 1)
    low = .35 + .4 * (1 - headish) + .5 * np.clip((np.abs(P[:, 0]) - .5) / .2, 0, 1) + .3 * np.clip((mouth[1] - P[:, 1]) / .05, 0, 1) * headish
    k = np.clip(smear * low + hollow * .5 + .12 * np.clip(small, 0, 1), 0, 1) * r["dirt"]
    mul(k * .85, (.42, .35, .30))
    if "pattern" in r:
        c = r["pattern"](s, c, dict(big=big, mid=mid, small=small, fine=fine, headish=headish, seed=seed, lip=lip))
    alb = s.image(np.clip(c, .01, 1))
    # surface: the pack's folds, plus pores and lines of our own
    d1, _, _ = cells(P, 780, seed + 70)
    zone = .45 + .55 * np.clip(s.near(nose, [.035, .03, .04]) + s.near([0, eye[1] + .05, eye[2]], [.05, .025, .06]), 0, 1)
    height = -np.clip(.34 - d1, 0, 1) * 1.5 * zone + .22 * fbm(P, 700, 2, seed + 80) + .10 * small - lines * .9 + .16 * lip * fbm(P * [3.2, .4, 1], 320, 2, seed + 9)
    if "height" in r:
        height = height * r.get("pores", 1) + r["height"](s, dict(big=big, mid=mid, small=small, fine=fine, headish=headish, seed=seed, lip=lip))
    H = s.image(height.astype(np.float32))
    sl = tangent_normal(H, .30 * N / 2048 if part == "head" else .16)
    pk = s.normal * 2 - 1
    pk[..., :2] *= r.get("folds", .9)
    n = np.stack([pk[..., 0] + sl[..., 0], pk[..., 1] - sl[..., 1], np.maximum(pk[..., 2], .3)], -1)
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    nrm = spread(n * .5 + .5, s.ok)
    oil = np.clip(s.near(nose, [.022, .03, .04]) + .7 * s.near([0, eye[1] + .045, eye[2]], [.035, .02, .05]) + .5 * lip, 0, 1)
    ro = .60 - .17 * oil + .10 * small + .06 * fine + .12 * k + .05 * mid
    rgh = s.image(np.clip(ro * r.get("gloss", 1), .15, 1).astype(np.float32))
    return alb, nrm, rgh


def save(img, path, q=92):
    a = (np.clip(img, 0, 1) * 255 + .5).astype(np.uint8)
    Image.fromarray(a).save(path, quality=q, method=4)


def glow(sex, part, f, N):
    s = surface(sex, part, N)
    return s.image(f(s).astype(np.float32))


if __name__ == "__main__":
    import sys, time
    from body import OUT
    import hides
    KINDS = dict(Human=HUMAN, Old=OLD, Weathered=WEATHERED, **hides.RECIPES)
    t = time.time()
    for kind in sys.argv[1:] or KINDS:
        for sex in ("Male", "Female"):
            for part, N in (("head", 2048), ("body", 2048)):
                a, n, r = paint(sex, part, KINDS[kind], N)
                base = "%s/tex/Skin_%s_%s_%s" % (OUT, kind, sex, part)
                half = lambda im: im.reshape(N // 2, 2, N // 2, 2, -1).mean((1, 3)).squeeze()
                save(a if part == "head" else half(a), base + ".webp", 94)
                save(half(n), base + "_normal.webp", 94)
                save(half(r), base + "_rough.webp")
                if "glow" in KINDS[kind]:
                    save(half(glow(sex, part, KINDS[kind]["glow"], N)), base + "_glow.webp")
        print(kind, round(time.time() - t, 1), flush=True)
