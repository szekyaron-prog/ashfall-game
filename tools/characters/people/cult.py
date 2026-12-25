"""What the people of the Table wear on their heads: the skull of a ram, tied on over a deep hood.
Wear_Cult_{Sex}.glb with GoatSkull (mask and horns), GoatSkullOld (one horn broken off) and RagHood (torn, down over the shoulders)."""
import sys
import numpy as np
from gear import Tailor, sm
from shapes import *
from noise3 import fbm
from arms import hood, tear, tatter, turn


def paint(d, k):
    """k: 1 clean bone, 0 black."""
    v = d["v"]; k = np.clip(k * (.95 + .25 * fbm(v, 19, 4, 3) - .55 * sm(fbm(v, 55, 3, 8), .16, .5)), .02, 1)
    d["c"] = np.c_[k, k * (.90 + .08 * k), k * (.72 + .18 * k), np.ones(len(k))]
    return d


def dim(d, g):
    d["c"] = np.r_[g, g, g, 1.0][None].repeat(len(d["v"]), 0)
    return d


def ram(T, broken=False):
    """The skull hangs from the brow and hides the face down to the collar."""
    s = 1 if T.male else .95; o = T.eye + [0, .070 * s, .016]          # the root of the snout, between the horns
    ax = norm(np.array([0, -.965, .262])); fw = norm(np.array([0, .262, .965]))     # down the nose, and out of it
    n, m = 90, 121; t = np.linspace(0, 1, n); a = np.linspace(-np.pi, np.pi, m); L = .335 * s
    P = lambda *q: np.interp(t, *zip(*q))
    wide = P((0, .030), (.05, .058), (.16, .078), (.27, .092), (.36, .086), (.47, .058), (.62, .043), (.80, .035), (.92, .031), (.98, .020), (1, .004)) * s
    front = P((0, .012), (.08, .046), (.22, .062), (.36, .060), (.55, .050), (.75, .040), (.90, .028), (1, .006)) * s
    back = P((0, .010), (.10, .020), (.30, .012), (.45, .024), (.70, .030), (.92, .022), (1, .004)) * s
    c = np.cos(a)[None]; x = np.sign(np.sin(a))[None] * np.abs(np.sin(a))[None] ** .80 * wide[:, None]
    z = np.where(c > 0, np.abs(c) ** .85 * front[:, None], -np.abs(c) * back[:, None]); tt = np.broadcast_to(t[:, None], z.shape); aa = np.broadcast_to(np.abs(a)[None], z.shape)
    at = lambda t0, a0, rt, ra, p=2: np.exp(-(((tt - t0) / rt) ** 2 + ((aa - a0) / ra) ** 2) ** p)
    eye = at(.315, 1.02, .072, .40); rim = at(.315, 1.02, .112, .62) - eye; nose = at(.80, .36, .125, .30); split = np.exp(-(aa / .07) ** 2) * (tt > .35) * (tt < .93); cheek = at(.52, 1.25, .10, .3)
    z = z - .040 * eye * s + .007 * rim - .026 * nose * s - .0025 * split - .010 * cheek; x = x * (1 - .34 * eye - .22 * nose - .10 * cheek + .04 * rim)
    lump = .0022 * fbm(np.stack([x, tt * L, z], -1).reshape(-1, 3), 38, 4, 6).reshape(x.shape)
    V = o + ax * (tt * L)[..., None] + fw * (z + lump)[..., None] + np.array([1., 0, 0]) * (x * (1 + lump * 6))[..., None]
    d = turn(grid(V, np.stack([a[None] * .4 + 0 * tt, tt * 1.6], -1), "Tusk"), o + ax * L * .45 - fw * .004)
    crack = np.exp(-((aa - .16 - .05 * np.sin(tt * 40)) / .022) ** 2) * (tt < .34) * (np.broadcast_to(a[None], tt.shape) > 0)
    k = (1 - .97 * np.clip(eye * 1.25, 0, 1)) * (1 - .95 * np.clip(nose * 1.2, 0, 1)) * (1 - .55 * split) * (1 - .8 * crack) * (1 - .45 * sm(tt, .86, 1)) * (.72 + .28 * sm(np.cos(aa), -.2, .7))
    paint(d, k.reshape(-1)); red = np.exp(-((aa - .10) / .16) ** 2) * np.exp(-((tt - .13) / .09) ** 2) * (fbm(d["v"], 60, 3, 2).reshape(tt.shape) > -.15); r = red.reshape(-1, 1) * .8
    d["c"][:, :3] = d["c"][:, :3] * (1 - r) + np.array([.30, .035, .02]) * r; out = [d]
    for sx in (1, -1):                                       # a row of teeth on either side
        for i in range(6):
            q = .60 + .052 * i; w = np.interp(q, t, wide); b = np.interp(q, t, back); p = o + ax * q * L + np.array([sx * w * .72, 0, 0]) - fw * b * .75
            out.append(tube([p, p + ax * .002 - fw * .009, p + ax * .004 - fw * .017], [.0062, .0054, .0026], "Tusk", 7, .05))
        # the horns: up and out, round and down, and out again at the tips
        H = np.array([[.026, .000, -.002], [.052, .052, -.012], [.108, .092, -.030], [.172, .086, -.042], [.216, .036, -.036], [.226, -.026, -.012], [.246, -.070, .022], [.292, -.084, .046], [.334, -.066, .056]]) * s
        cut = broken and sx < 0; H = H[:5] if cut else H; path = spline(o + [0, -.012, .012] + H * [sx, 1, 1], 60 if cut else 110)
        r = [.034, .036, .034, .031, .027] if cut else [.034, .036, .034, .031, .027, .022, .016, .009, .0025]; LL = .31 if cut else .56
        ridge = lambda t_, b_, LL=LL: 1 + .085 * np.abs(np.sin(t_ * LL * 185)) ** .6 * (1 - .75 * t_ * (not cut)) + .05 * np.sin(b_ * 2 + 1)
        h = tube(path, np.array(r) * s, "Horn", 18, .10, bump=ridge); v = h["v"]; tt_ = np.repeat(np.linspace(0, 1, len(path)), 19)
        g = np.clip((.92 - .40 * tt_ ** 2) * (.62 + .38 * np.abs(np.sin(tt_ * LL * 185)) ** .5), .1, 1); h["c"] = np.c_[g, g * .93, g * .82, np.ones(len(g))]; out.append(h)
        if cut: out.append(rock(path[-1], [.026 * s, .020 * s, .026 * s], 5, "Tusk"))
    # leather that ties it on, and a cord with little bones beside the jaw
    for q, y in ((.10, .020), (.46, -.020)):
        w = np.interp(q, t, wide); p = o + ax * q * L; y0 = p[1]
        for sx in (1, -1): out.append(dim(tube(spline([p + [sx * w * .92, 0, .004], [sx * .102 * s, y0 + y * .5, T.eye[2] - .020], [sx * .108 * s, y0 + y, T.eye[2] - .075]], 16), [.0055, .0055], "Leather", 8, flat=.4), .16))
    p = o + ax * .42 * L + np.array([.056, 0, -.004])
    out.append(dim(tube(spline([p, p + [.012, -.05, .004], p + [.010, -.115, .006]], 14), [.0018, .0018], "Straw", 6), .3))
    for i, y in enumerate((-.055, -.085, -.112)): out.append(tube([p + [.004 + .004 * i, y, .006], p + [.018 - .010 * (i % 2), y - .034, .008]], [.0030, .0021, .0034], "Tusk", 7, .05))
    for e in out: e["j"], e["w"] = T.w(len(e["v"]), ("Head", 1.0))
    return out


def make(sex):
    T = Tailor(sex); J = T.J
    for name, broken in (("GoatSkull", False), ("GoatSkullOld", True)):
        for d in ram(T, broken): T.add(name, d)
    for d in hood(T, 5):                                     # roomier than the one people wear: the skull has to go in
        c = np.array([0, T.eye[1] - .02, T.eye[2] - .06]); up = sm(d["v"][:, 1], J["neck_01"][1] + .02, T.eye[1])[:, None]
        d["v"] = c + (d["v"] - c) * (1 + (np.array([.17, .13, .02])) * up); T.add("RagHood", d)
    for i, (drop, grow, deep) in enumerate(((.27, .030, .50), (.15, .040, .45))):       # two layers over the shoulders, in rags
        d = T.mantle(drop, "Wool", .030 + .012 * i, .040, grow, 9, .02); T.add("RagHood", tear(d, 18, tatter(81, 31 + i, deep, 13, .12, .05)))
    T.save("Cult")


if __name__ == "__main__":
    for s in (sys.argv[1:] or ("Male", "Female")): make(s)
