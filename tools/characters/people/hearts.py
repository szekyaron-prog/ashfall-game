"""What Ilka and Sabeth wear besides the pack's cloth: a laced corset and a torn gown, long gloves,
a fighter's jerkin, and the wrapped linen Ilka trains in. Wear_Hearts_Female.glb, made like gear.py."""
import numpy as np
import mesh as M
from shapes import *
from gear import Tailor, sm, band
from arms import front, tatter, tear


def on_front(T, P, off, side=1):
    """Points (x, y) laid on the draped chest or back."""
    P = np.asarray(P, float); return np.stack([P[:, 0], P[:, 1], front(T, P[:, 0], P[:, 1], off, side)], 1)


def follow(T, d, src):
    """Moves with the nearest part of the garment it is sewn to."""
    from scipy.spatial import cKDTree
    k = cKDTree(src["v"]).query(d["v"])[1]; d["j"], d["w"] = src["j"][k], src["w"][k]; return d


def lacing(T, src, x, y0, y1, n, off, side=1, mat="Leather"):
    """A cord crossing between two rows of holes, with a bow's ends at the bottom."""
    y = np.linspace(y0, y1, n); out = []
    for s in (1, -1):
        p = np.stack([np.where(np.arange(n) % 2 == 0, s, -s) * x, y], 1)
        q = np.concatenate([np.linspace(p[i], p[i + 1], 5)[:-1] for i in range(n - 1)] + [p[-1:]])
        out.append(tube(on_front(T, q, off + .003 + .0012 * s, side), [.0019, .0019], mat, 6, .1))
        e = np.array([[s * x * .3, y1], [s * x * 1.2, y1 - .035], [s * x * .9, y1 - .085]])
        out.append(tube(spline(on_front(T, e, off + .005, side), 12), [.0019, .0019], mat, 6, .1))
    return [follow(T, d, src) for d in out]


def make(sex="Female"):
    T = Tailor(sex); J = T.J
    sx, neck, waist, hip = J["upperarm_l"][0], J["neck_01"][1], J["spine_01"][1], J["thigh_l"][1]
    elbow, wrist, knee, ankle = J["lowerarm_l"][0], J["hand_l"][0], J["calf_l"][1], J["foot_l"][1]
    ax = lambda c: np.abs(c[:, 0]); arm = lambda c: (ax(c) > sx - .02) & (c[:, 1] > waist)
    fr = T.tv[(np.abs(T.tv[:, 0]) < .11) & (T.tv[:, 1] > waist) & (T.tv[:, 1] < neck - .06)]
    bust = fr[fr[:, 2].argmax(), 1]; under = bust - .075
    print("waist %.3f bust %.3f neck %.3f sx %.3f" % (waist, bust, neck, sx))

    # ---- Sabeth
    line = lambda c: np.where(c[:, 2] > 0, bust + .062 + .22 * np.clip(ax(c) - .03, 0, .10) - .010 * np.exp(-(c[:, 0] / .016) ** 2), bust + .060)
    strap = lambda c: (ax(c) > sx - .072) & (ax(c) < sx - .030)
    body = T.shell(lambda c: (ax(c) < sx - .012) & (c[:, 1] > waist - .03) & (((c[:, 1] < line(c)) & ~((ax(c) > sx - .020) & (c[:, 1] > bust + .055))) | strap(c)), .010, "Wool", 10, .0035, wrinkle=.0012, drape=True)
    T.add("Bodice", body)
    top = lambda c: under + .012 - .040 * np.exp(-(c[:, 0] / .045) ** 2) * (c[:, 2] > 0)
    low = lambda c: waist - .055 - .060 * np.exp(-(c[:, 0] / .060) ** 2) * (c[:, 2] > 0) + .02 * np.clip(ax(c) - .06, 0, .06) / .06
    cor = T.shell(lambda c: (ax(c) < sx) & (c[:, 1] < top(c)) & (c[:, 1] > low(c)), .021, "Leather", 14, .0042, scale=.10, drape=True); T.add("Corset", cor)
    lo, hi = waist - .055, under - .008
    for x in (.022, .055, .088):                       # whalebone
        for s in (1, -1):
            for side in (1, -1):
                y = np.linspace(hi - (.028 if x < .03 else .008), lo + .008, 14); p = np.stack([s * (x - .012 * np.exp(-((y - waist - .03) / .06) ** 2)), y], 1)
                T.add("Corset", follow(T, tube(on_front(T, p, .0225, side), [.0010, .0026, .0026, .0010], "Leather", 6, .1), cor[0]))
    T.add("Corset", lacing(T, cor[0], .013, under - .030, waist - .050, 11, .024, -1))
    for y in np.linspace(under - .045, waist - .060, 5):  # clasps down the front
        for s in (1, -1):
            c = on_front(T, [[s * .007, y]], .024)[0]; T.add("Corset", follow(T, rock(c, [.0055, .0042, .0026], 5, "Plate"), cor[0]))
    n, m = 64, 150
    for i, (y1, flare, grow, deep, cnt) in enumerate(((ankle + .02, .150, .013, .10, 14), (knee - .06, .115, .017, .42, 22))):
        d = T.skirt(waist - .010 - .012 * i, y1, "Wool", flare, 13 - 2 * i, .13, grow=grow, n=n, m=m, seed=12 + i, parts=None if i == 0 else (.50, 2 * np.pi - .50)); T.add("Gown", tear(d, n, tatter(m + 1, 90 + i, deep, cnt, .05, .02)))
    T.add("LongGloves", T.shell(lambda c: arm(c) & (ax(c) > elbow - .115), .0036, "Leather", 1, .0, scale=.10))
    T.add("LongGloves", T.shell(lambda c: arm(c) & (ax(c) > elbow - .130) & (ax(c) < elbow - .085), .0060, "Leather", 4, .0030, scale=.10))

    cloak = T.cloak(ankle + .16, "Wool", .30, off=.040, seed=17, folds=11, deep=.040); d = cloak[0]; v = d["v"]      # close to the shoulders, narrower than a man's
    k = sm(v[:, 1], waist - .05, neck - .06)[:, None]; x = v[:, 0]; v[:, :1] = v[:, :1] * (1 - k) + (np.sign(x) * np.minimum(np.abs(x), .105 + .060 * np.tanh(np.maximum(np.abs(x) - .105, 0) / .060)))[:, None] * k
    v[:, 1] -= .050 * sm(np.abs(v[:, 0]), .07, .16) * k[:, 0]
    for e in cloak[2:]: e["mat"] = "Plate"
    d["n"] = M.normals(v, d["f"]); d["n"] *= -np.sign(d["n"][:, 2].mean()); T.add("Cloak", [tear(d, 40, tatter(72, 41, .38, 20))] + cloak[1:])

    # ---- Ilka
    collar = lambda c: c[:, 1] < neck + .010 - .070 * sm(c[:, 2], -.02, .09) * np.exp(-(c[:, 0] / .05) ** 2)
    jer = T.shell(lambda c: (ax(c) < sx - .004) & (c[:, 1] > waist - .02) & collar(c), .013, "Leather", 14, .0045, scale=.14, drape=True); T.add("Jerkin", jer)
    T.add("Jerkin", lacing(T, jer[0], .014, bust + .050, waist + .03, 9, .015))
    for s in (1, -1):                                  # seams that follow the body
        y = np.linspace(neck - .075, waist, 26); p = np.stack([s * (.070 - .022 * np.exp(-((y - waist - .04) / .07) ** 2)), y], 1)
        T.add("Jerkin", follow(T, tube(on_front(T, p, .0135), [.0016, .0016], "Leather", 6, .1), jer[0]))
    T.add("Jerkin", T.skirt(waist + .002, hip - .075, "Leather", .022, 4, .02, grow=.014, slit=.012, ragged=.008, scale=.14))
    ring = lambda c, a, b: (ax(c) < sx) & (c[:, 1] > a) & (c[:, 1] < b)
    belt = T.shell(lambda c: ring(c, waist - .026, waist + .022), .021, "Leather", 10, .0030, scale=.10, drape=True); T.add("Belt", belt)
    c = on_front(T, [[0, waist]], .027)[0]; q = np.linspace(0, 2 * np.pi, 41); p = np.stack([np.cos(q), np.sin(q)], 1); p = np.sign(p) * np.abs(p) ** .45
    T.add("Belt", follow(T, tube(np.c_[p[:, 0] * .024, c[1] + p[:, 1] * .027, np.full(41, c[2])], [.0036, .0036], "Brass", 8), belt[0]))
    T.add("Hips", T.skirt(waist - .040, hip - .062, "Wool", .030, 5, .03, grow=.030, n=14, ragged=.012, seed=4)); T.add("Hips", T.skirt(waist - .040, hip - .125, "Wool", .036, 3, .05, grow=.035, n=16, m=40, parts=(.75, 1.75), ragged=.02, seed=9))       # a cloth wound round the hips, over the top of the trousers
    low = T.shell(lambda c: ring(c, waist - .098, waist - .036), .036, "Leather", 8, .0028, scale=.10); T.add("Hips", low)
    z = low[0]["v"]; z = z[(np.abs(z[:, 0]) < .02)][:, 2].max() + .003
    T.add("Hips", follow(T, tube(np.c_[p[:, 0] * .022, waist - .067 + p[:, 1] * .024, np.full(41, z)], [.0034, .0034], "Brass", 8), low[0]))
    chest = lambda c: (ax(c) < sx - .010) & (c[:, 1] > under - .012) & (c[:, 1] < bust + .058 + .12 * np.clip(ax(c) - .04, 0, .1)) & ~((ax(c) > sx - .018) & (c[:, 1] > bust + .05))
    wrap = T.shell(lambda c: chest(c) | ((ax(c) > sx - .075) & (ax(c) < sx - .032) & (c[:, 1] > bust)), .0085, "Wool", 8, .0030, wrinkle=.001, drape=True)
    d = wrap[0]; v = d["v"]; k = v[:, 1] + .22 * v[:, 0] * np.sign(v[:, 2]); f = (k / .021) % 1        # wound round and round
    d["v"] = v + d["n"] * (.0028 * f)[:, None]; d["n"] = M.normals(d["v"], d["f"]); g = .60 + .40 * sm(f, 0, .22); d["c"] = np.c_[g, g, g, np.ones(len(g))]
    T.add("Wrap", wrap)
    for piece, a, b in (("HandWraps", wrist - .125, wrist + .075),):
        h = T.shell(lambda c: arm(c) & (ax(c) > a) & (ax(c) < b), .0034, "Wool", 1, .0022, scale=.10)
        d = h[0]; v = d["v"]; f = ((np.abs(v[:, 0]) + .35 * (v[:, 2] - J["hand_l"][2])) / .017) % 1
        d["v"] = v + d["n"] * (.0016 * f)[:, None]; d["n"] = M.normals(d["v"], d["f"]); g = .60 + .40 * sm(f, 0, .22); d["c"] = np.c_[g, g, g, np.ones(len(g))]; T.add(piece, h)
    T.save("Hearts")


if __name__ == "__main__":
    make()
