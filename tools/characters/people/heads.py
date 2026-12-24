"""The head of one sex: the pack's head one step smoother, with a shape key for every face slider and
for every ancestry (Race_*), grown brows, and the affine that carries hair to each ancestry's skull."""
import numpy as np
from scipy.spatial import cKDTree
import mesh as M
import races
from body import load, pieces

FACE = ["Cheekbones_High", "Cheeks_Hollow", "Cheeks_Full", "Jaw_Wide", "Chin_Prominent", "Chin_Cleft", "Nose_Hump", "Nose_Long", "Nose_Wide",
        "Nose_Upturned", "Lips_Full", "Mouth_Wide", "Brow_Heavy", "Eyes_Large", "Eyes_Upturned", "Ears_Pointed", "Ears_Large", "Face_Aged"]
norm = lambda a: a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-9)


class Face:
    """Landmarks of one head and the soft brushes the shapes are made with."""

    def __init__(self, v, n, eyes, sex):
        self.v, self.n, self.eyes, self.sex = v, n, eyes, sex
        e = eyes[eyes[:, 0] > 0]
        self.eye = (e.min(0) + e.max(0)) / 2
        self.R = (e[:, 1].max() - e[:, 1].min()) / 2
        mid = np.abs(v[:, 0]) < .006
        a = mid & (v[:, 1] < self.eye[1] - .01) & (v[:, 1] > self.eye[1] - .055)
        self.nose = np.r_[0, v[a][np.argmax(v[a][:, 2])][1:]]
        self.mouth = self.nose + [0, -.032 if sex == "Male" else -.030, -.014]
        c = mid & (v[:, 1] < self.mouth[1] - .022) & (v[:, 1] > self.mouth[1] - .05)
        self.chin = np.r_[0, v[c][np.argmax(v[c][:, 2])][1:]]
        self.jaw = np.array([.058, self.mouth[1] - .008, self.eye[2] - .068])
        self.ear0 = np.array([.076, self.eye[1] - .012, self.eye[2] - .085])
        self.top = v[:, 1].max()
        self.side = np.sign(v[:, 0:1])

    def m(self, c):
        return np.c_[np.abs(self.v[:, 0]), self.v[:, 1:]] - c

    def g(self, c, r):
        return np.exp(-((self.m(np.asarray(c)) / r) ** 2).sum(1))[:, None]

    def push(self, c, r, d):
        """Move what is near c by d (x outwards, mirrored)."""
        return self.g(c, r) * np.array(d) * np.c_[self.side, np.ones((len(self.v), 2))]

    def swell(self, c, r, k):
        return self.g(c, r) * self.n * k

    def scale(self, c, r, k):
        """Scale by k (one number per axis) about c."""
        return self.g(c, r) * self.m(np.asarray(c)) * (np.array(k) - 1) * np.c_[self.side, np.ones((len(self.v), 2))]

    def ear(self, soft=.007):
        """1 on the ears."""
        w = np.clip((np.abs(self.v[:, 0]) - .0735) / soft, 0, 1) * np.clip(1 - np.abs(self.v[:, 1] - self.ear0[1]) / .055, 0, 1) ** .3 * np.clip((self.eye[2] - .05 - self.v[:, 2]) / .01, 0, 1)
        return w[:, None]


def carry(p, v, keys, k=5):
    """How points near the head move with its shapes."""
    d, i = cKDTree(v).query(p, k)
    w = 1 / (d + 1e-4) ** 2
    w /= w.sum(1, keepdims=True)
    return {n: (x[i] * w[..., None]).sum(1) for n, x in keys.items()}


def face_keys(F):
    e, n, mo, ch = F.eye, F.nose, F.mouth, F.chin
    v = F.v
    K = {}
    K["Cheekbones_High"] = F.swell([e[0] + .022, e[1] - .030, e[2] - .012], [.018, .012, .03], .0085) + F.swell([.052, mo[1] + .008, mo[2] - .04], [.016, .018, .03], -.004)
    K["Cheeks_Hollow"] = F.swell([.049, mo[1] + .010, mo[2] - .040], [.019, .024, .035], -.0125) + F.swell([.062, e[1] + .02, e[2] - .02], [.015, .02, .03], -.004)
    K["Cheeks_Full"] = F.swell([.048, mo[1] + .012, mo[2] - .036], [.024, .026, .04], .012) + F.swell([0, ch[1] - .018, ch[2] - .035], [.04, .014, .03], .008)
    K["Jaw_Wide"] = F.push(F.jaw, [.03, .03, .05], [.012, -.002, 0]) + F.push([.03, ch[1], ch[2] - .015], [.02, .02, .03], [.005, 0, 0])
    K["Chin_Prominent"] = F.push(ch, [.024, .020, .03], [0, -.004, .011])
    K["Chin_Cleft"] = F.push([0, ch[1] - .002, ch[2]], [.0045, .012, .02], [0, 0, -.0042]) + F.push([.010, ch[1], ch[2]], [.007, .012, .02], [.001, 0, .0015])
    K["Nose_Hump"] = F.push([0, n[1] + .020, n[2] - .010], [.009, .010, .02], [0, 0, .0068])
    K["Nose_Long"] = F.push(n, [.016, .018, .022], [0, -.0085, .0055])
    K["Nose_Wide"] = F.scale([0, n[1], n[2] - .012], [.024, .018, .03], [1.42, 1, 1]) + F.scale([0, n[1] + .02, n[2] - .015], [.014, .018, .02], [1.3, 1, 1])
    K["Nose_Upturned"] = F.push([0, n[1] - .002, n[2]], [.014, .011, .016], [0, .0085, -.001])
    lip = F.g(mo, [.028, .012, .02])
    K["Lips_Full"] = lip * F.n * .0038 + lip * np.c_[0 * v[:, 0], np.tanh((v[:, 1] - mo[1]) / .004) * .0028, 0 * v[:, 0]]
    K["Mouth_Wide"] = F.scale(mo, [.034, .016, .035], [1.30, 1, 1])
    K["Brow_Heavy"] = F.push([.022, e[1] + .021, e[2] + .012], [.026, .010, .022], [0, -.0028, .0078]) + F.push([0, e[1] + .022, e[2] + .015], [.012, .012, .02], [0, -.001, .005])
    big = np.clip(1.7 - np.linalg.norm(F.m(e) / [1.35, 1, 1.3], axis=1) / F.R / 1.0, 0, 1)[:, None]
    big = big * big * (3 - 2 * big)
    K["Eyes_Large"] = big * F.m(e) * .20 * np.c_[F.side, np.ones((len(v), 2))]
    K["Eyes_Upturned"] = F.push([e[0] + .016, e[1], e[2]], [.011, .012, .02], [.001, .0052, 0]) + F.push([e[0] - .014, e[1], e[2]], [.007, .009, .02], [0, -.0014, 0])
    ear = F.ear()
    up = np.clip((v[:, 1:2] - F.ear0[1]) / .032, 0, 1.3)
    K["Ears_Pointed"] = ear * up ** 2 * np.array([.006, .030, -.016]) * np.c_[F.side, np.ones((len(v), 2))] + ear * up * np.c_[0 * v[:, :2], -(v[:, 2] - F.ear0[2] + .008) * .55]
    K["Ears_Large"] = ear * F.m(F.ear0) * .38 * np.c_[F.side, np.ones((len(v), 2))]
    fold = lambda x: -.0042 * np.exp(-(x / .0028) ** 2) + .0030 * np.exp(-((x - .0065) / .0055) ** 2)
    sx = np.abs(v[:, 0]) - (.019 + (n[1] - v[:, 1]) * .42)    # the crease from the nose to the mouth's corner
    crease = fold(sx) * np.clip((n[1] + .003 - v[:, 1]) / .006, 0, 1) * np.clip((v[:, 1] - mo[1] + .012) / .008, 0, 1) * (v[:, 2] > mo[2] - .045)
    bag = fold(-(v[:, 1] - (e[1] - F.R * .92 - 9 * (np.abs(v[:, 0]) - e[0]) ** 2 * -1)) + .001) * .7 * (np.abs(np.abs(v[:, 0]) - e[0]) < .017) * (v[:, 2] > e[2]) * 1.0
    K["Face_Aged"] = (crease + bag)[:, None] * F.n + F.push([.050, ch[1] + .012, ch[2] - .035], [.018, .016, .03], [.004, -.007, .001]) \
        + F.swell([.052, mo[1] + .018, mo[2] - .03], [.016, .018, .03], -.0055) + F.swell([.064, e[1] + .022, e[2] - .02], [.014, .020, .03], -.0045) \
        + F.push([e[0] + .012, e[1] + .013, e[2] + .01], [.014, .006, .02], [0, -.0032, .001]) + F.push(n, [.012, .012, .02], [0, -.0035, .001]) + ear * F.m(F.ear0) * .12 * np.c_[F.side, np.ones((len(v), 2))]
    return K


def settle(F, dv, eyes_too=True):
    """Round an eye the head and the eyeball move as one, so lids keep fitting. Returns (head, eyes)."""
    ev = F.eyes
    out = dv.copy(); eo = np.zeros_like(ev)
    for s in (1, -1):
        c = F.eye * [s, 1, 1]
        d = np.linalg.norm((F.v - c) / [1.45, 1.15, 1.2], axis=1) / F.R
        near = (d < 1.35) & (F.v[:, 2] > c[2] - .004)
        A = np.c_[F.v[near] - c, np.ones(near.sum())]
        w = np.exp(-d[near] ** 2)[:, None]
        reg = np.eye(4) * w.sum() * np.array([1, 1, 1, 0]) * 2e-5
        X = np.linalg.solve(A.T @ (A * w) + reg, A.T @ (dv[near] * w))     # best similar motion
        S = (X[:3] + X[:3].T) / 2; X[:3] = np.eye(3) * np.trace(S) / 3
        k = np.clip(1.75 - d, 0, 1)[:, None] * (F.v[:, 2:3] > c[2] - .012); k = k * k * (3 - 2 * k)
        out = out * (1 - k) + (np.c_[F.v - c, np.ones(len(F.v))] @ X) * k
        q = np.sign(ev[:, 0]) == s
        eo[q] = np.c_[ev[q] - c, np.ones(q.sum())] @ X
    return out, eo


def brows(d, F, rng, dense):
    """Hairs where the pack paints brows, and lashes where it paints a lash line."""
    t = cKDTree(F.v)
    v, f = d["v"], d["f"]
    V, U, T = [], [], []

    def hair(q, dr, nn, L, w, curl, col):
        side = norm(np.cross(dr, nn)); base = len(V); u0 = col + rng.uniform(.06, .60)
        for k in range(4):
            z = k / 3
            pt = q + dr * L * z + curl * z * z
            ww = w * (1 - .55 * z)
            for j in (0, 1):
                V.append(pt + side * ww * (j - .5)); U.append(((u0 + .30 * j) / 4, .16 + .80 * z))
            if k:
                b = base + 2 * k; T.extend([(b - 2, b - 1, b + 1), (b - 2, b + 1, b)])

    c = v[f].mean(1)
    lash = c[:, 1] < F.eye[1] + F.R * 1.02
    for s in (1, -1):
        for part in (0, 1):
            tri = v[f][(np.sign(c[:, 0]) == s) & (lash == (part == 1))]
            if not len(tri):
                continue
            a = np.linalg.norm(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]), axis=1)
            n = dense if part == 0 else (46 if F.sex == "Male" else 80)
            i = rng.choice(len(a), n, p=a / a.sum())
            r1, r2 = rng.random((2, n)); r1 = np.sqrt(r1)
            p = tri[i, 0] * (1 - r1)[:, None] + tri[i, 1] * (r1 * (1 - r2))[:, None] + tri[i, 2] * (r1 * r2)[:, None]
            u = (np.abs(p[:, 0]) - np.abs(p[:, 0]).min()) / np.ptp(np.abs(p[:, 0]))
            line = np.poly1d(np.polyfit(u, p[:, 1], 2))(u)
            for q, uu, off in zip(p, u, p[:, 1] - line):
                _, near = t.query(q, 4)
                nn = norm(F.n[near].mean(0)); cc = F.v[near].mean(0)
                if part == 0:
                    q = q + [0, -.15 * off - .0015, 0]
                    q = q - nn * ((q - cc) @ nn) + nn * .0002
                    dr = np.array([s * (.55 + .75 * uu), .85 - 1.15 * uu - off * 80, -.25 * uu]) + rng.normal(0, .15, 3); dr = norm(dr - nn * (dr @ nn))
                    hair(q, dr, nn, rng.uniform(.007, .0105) * (.75 + .5 * uu), rng.uniform(.0016, .0024), nn * .0010 + np.array([0, -.0012, 0]), rng.integers(0, 3))
                else:
                    o = norm(q - F.eye * [s, 1, 1])
                    dr = norm(np.array([s * (uu - .35) * .9, .10, 1.0]) + o * .35 + rng.normal(0, .10, 3))
                    hair(np.array([q[0], q[1] - .0004, q[2] + .0004]), dr, np.array([0, 1.0, 0]), rng.uniform(.005, .0075) * (.8 + .4 * uu) * (.8 if F.sex == "Male" else 1), .0014, np.array([s * .0008 * uu, .0030, 0]), rng.integers(0, 3))
    V = np.array(V); T = np.array(T)
    return dict(v=V, uv=np.array(U), f=T, n=F.n[t.query(V)[1]])


def build(sex, rig, whole, kind, ms, out, ibm):
    nb = len(rig.names)
    is_head = (kind == "Head") | (kind == "Neck")
    h = M.compact(whole, is_head)
    F = Face(h["v"], h["n"], ms["eyes"]["v"], sex)
    keys, ekeys = {}, {}
    F.sliders = face_keys(F)
    for k, dv in F.sliders.items():
        if k == "Eyes_Large":
            keys[k], ekeys[k] = dv, np.concatenate([(ms["eyes"]["v"] - F.eye * [np.sign(x), 1, 1])[None, i] * .20 for i, x in enumerate(ms["eyes"]["v"][:, 0])])
        else:
            keys[k], ekeys[k] = settle(F, dv) if k in ("Brow_Heavy",) else (dv, np.zeros_like(ms["eyes"]["v"]))
    rim = np.clip((F.v[:, 1] - F.v[:, 1].min() - .012) / .05, 0, 1)[:, None]    # the cut edge stays on the body
    fits, raw = {}, {}
    for r in races.NAMES:
        dv = races.shape(r, F)
        # real eyes are smaller than the pack's
        dv = dv + keys["Eyes_Large"] * (races.EYES.get(r, -.55) if sex == "Male" else races.EYES.get(r, -.45))
        a, b = settle(F, dv * rim)
        keys["Race_" + r], ekeys["Race_" + r] = a, b
    # hair follows the skull: one affine per ancestry (scalp) and one for beards (jaw)
    sc = (F.v[:, 1] > F.eye[1] + .03) & (np.abs(F.v[:, 0]) < .08)
    jw = (F.v[:, 1] < F.nose[1]) & (F.v[:, 2] > F.eye[2] - .09)
    for r in races.NAMES:
        for nm, q in (("hair", sc), ("beard", jw)):
            A = np.c_[F.v[q], np.ones(q.sum())]
            X = np.linalg.lstsq(A, F.v[q] + keys["Race_" + r][q], rcond=None)[0]
            fits.setdefault(r, {})[nm] = np.round(X.T, 5).tolist()     # 3 x 4
    names = list(keys)
    h["keys"] = keys
    h["nkeys"] = {k: M.normals(h["v"] + x, h["f"]) - M.normals(h["v"], h["f"]) for k, x in keys.items()}
    hk = kind[is_head]
    def cut(sel, mat, uvk):
        p = M.compact(h, sel); used = np.unique(h["f"][sel])
        p["nkeys"] = {k: x[used] for k, x in h["nkeys"].items()}
        p["uv"] = p["uv"] * uvk; p["mat"] = mat
        return p
    out.mesh("Head", [cut(hk == "Head", "SkinHead", 2.0), cut(hk == "Neck", "Skin", 1.0)], ibm)
    e = dict(ms["eyes"], keys=ekeys, mat="Eyes")
    out.mesh("Eyes", [e], ibm)
    b = brows(ms["brows"], F, np.random.default_rng(4), 330 if sex == "Male" else 230)
    b["keys"] = carry(b["v"], F.v, {k: keys[k] for k in names})
    b["j"] = np.zeros((len(b["v"]), 4), int); b["j"][:, 0] = rig.index["Head"]; b["w"] = np.tile([1., 0, 0, 0], (len(b["v"]), 1)); b["mat"] = "HairBrow"; b["c"] = np.ones((len(b["v"]), 4)) * np.r_[np.full(3, .8), 1]
    out.mesh("Brows", [b], ibm)
    return F, h, fits
