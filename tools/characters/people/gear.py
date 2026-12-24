"""Clothes the pack doesn't have, cut on its bodies: plate, mail, robes, skirts, cloaks, mantles, hats.
Wear_Gear_{Sex}.glb, one mesh per piece, materials by name (stuff.py), coloured by the dye of the outfit."""
import sys
import numpy as np
from scipy import ndimage
from scipy.spatial import cKDTree
import mesh as M, hair
from body import load, cut, OUT
from shapes import *
from cloth import outfit, covered
from noise3 import fbm

sm = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))


class Tailor:
    def __init__(self, sex):
        g, self.rig, ms = load(sex)
        self.sex, self.male = sex, sex == "Male"
        self.b, self.kind = cut(ms["body"], self.rig)
        self.J = {k: v[:3, 3] for k, v in self.rig.pack.items()}
        v = self.b["v"]; self.v, self.n = v, self.b["n"]
        trunk = np.abs(v[:, 0]) < self.J["upperarm_l"][0] + .015
        self.tv = v[trunk]; self.tree = cKDTree(self.tv); self.tn = self.n[trunk]
        self.head = v[v[:, 1] > self.J["Head"][1]]
        self.eye = np.r_[0, [(ms["eyes"]["v"][:, i].min() + ms["eyes"]["v"][:, i].max()) / 2 for i in (1, 2)]]
        self.out = {}; self.sheet = {s: self.drape(s) for s in (1, -1)}

    def w(self, n, *pairs):
        """pairs: (bone, weights)."""
        j = np.zeros((n, 4), int); w = np.zeros((n, 4))
        for i, (b, x) in enumerate(pairs):
            j[:, i] = self.rig.index[b]; w[:, i] = x
        return j, w / np.maximum(w.sum(1, keepdims=True), 1e-6)

    def add(self, piece, ds, jw=None, shade=None):
        for d in ds if isinstance(ds, list) else [ds]:
            if jw is not None:
                d["j"], d["w"] = jw(d["v"]) if callable(jw) else jw
            d.setdefault("c", np.ones((len(d["v"]), 4))); d["keys"] = {}
            if shade is not None:
                d["c"] = np.c_[np.repeat(np.clip(shade(d["v"]), 0, 1)[:, None], 3, 1), np.ones(len(d["v"]))]
            if d["mat"] in ("Wool", "Leather", "Hide", "Straw"):       # stains and mud over the whole garment, not in the weave
                v = d["v"]; st = sm(fbm(v + len(piece), 7, 5, 9), .05, .55) * .42 + sm(fbm(v, 21, 3, 4), .25, .6) * .22
                mud = np.clip((.40 - v[:, 1]) / .34 + .5 * fbm(v, 15, 4, 2), 0, 1) * .72 * (v[:, 1] < .8)
                d["c"] = d["c"].copy(); d["c"][:, :3] *= (1 - st)[:, None]; d["c"][:, :3] = d["c"][:, :3] * (1 - mud[:, None]) + np.array([.20, .16, .12]) * mud[:, None]
            self.out.setdefault(piece, []).append(d)

    # ------------------------------------------------ second skins
    def drape(self, side):
        """Front (1) or back (-1) of the trunk as cloth lies on it: it spans from high point to high point
        and falls straight from the chest, it doesn't follow every hollow. Heights over x and y."""
        x, y = np.linspace(-.20, .20, 81), np.linspace(self.J["spine_01"][1] - .06, self.J["neck_01"][1] + .02, 91)
        q = self.tv[(self.tn[:, 2] * side > -.1)]; X, Y = np.meshgrid(x, y)
        d, i = cKDTree(q[:, :2]).query(np.stack([X, Y], -1).reshape(-1, 2), 3); w = 1 / (d + 1e-3)
        z = ((q[i][..., 2] * side) * w).sum(1) / w.sum(1); z = np.where(d[:, 0] > .02, np.nan, z).reshape(X.shape)
        def hull(row, t):
            ok = np.flatnonzero(~np.isnan(row)); out = row.copy()
            if len(ok) < 3: return out
            h = []
            for k in ok:
                while len(h) > 1 and (row[h[-1]] - row[h[-2]]) * (t[k] - t[h[-1]]) <= (row[k] - row[h[-1]]) * (t[h[-1]] - t[h[-2]]): h.pop()
                h.append(k)
            out[ok] = np.interp(t[ok], t[h], row[h]); return out
        a = np.stack([hull(v, x) for v in z]); b = np.stack([hull(v, y) for v in a.T], 1)
        z = np.where(np.isnan(a), -1, a * .35 + b * .65); ok = ~np.isnan(a)
        g = ndimage.gaussian_filter(np.where(ok, z, 0), 2.5) / np.maximum(ndimage.gaussian_filter(ok.astype(float), 2.5), 1e-3)
        return ndimage.map_coordinates, np.where(ok, np.maximum(g, z - .004), -1), x, y

    def draped(self, Q, off):
        """Push points of a garment out to that surface."""
        for side in (1, -1):
            f, z, x, y = self.sheet[side]
            at = f(z, [np.interp(Q[:, 1], y, np.arange(len(y))), np.interp(Q[:, 0], x, np.arange(len(x)))], order=1, mode="nearest")
            mid = self.J["spine_02"][2]; k = sm((Q[:, 2] - mid) * side, .02, .06) * sm(.170 - np.abs(Q[:, 0]), 0, .05) * (Q[:, 1] > y[0]) * (Q[:, 1] < y[-1]) * (at > -.5)
            Q[:, 2] += side * np.maximum(at + off - Q[:, 2] * side, 0) * k
        return Q

    def shell(self, where, off, mat, smooth=6, hem=.0045, hemmat=None, scale=.12, wrinkle=0.0, axis=None, drape=False):
        """The body's own surface where where(points, normals), smoothed and pushed out, with a rolled hem."""
        c = self.v[self.b["f"]].mean(1)
        d = M.compact(self.b, where(c)); d = {k: d[k] for k in ("v", "n", "uv", "f", "j", "w")}
        first, ids = M.weld(d["v"]); wf = ids[d["f"]]; P = d["v"][first].copy()
        e = np.concatenate([wf[:, [0, 1]], wf[:, [1, 2]], wf[:, [2, 0]]]); es = np.sort(e, 1)
        u, cnt = np.unique(es, axis=0, return_counts=True); rim = u[cnt == 1]
        deg = np.bincount(u.ravel(), minlength=len(P))[:, None]
        fix = np.zeros(len(P), bool); fix[rim.ravel()] = True
        nn = d["n"][first]; Q = P + nn * off
        for _ in range(smooth):
            s = np.zeros_like(Q); np.add.at(s, u[:, 0], Q[u[:, 1]]); np.add.at(s, u[:, 1], Q[u[:, 0]]); a = s / np.maximum(deg, 1)
            r = np.zeros_like(Q); rd = np.zeros((len(Q), 1)); np.add.at(r, rim[:, 0], Q[rim[:, 1]]); np.add.at(r, rim[:, 1], Q[rim[:, 0]]); np.add.at(rd, rim.ravel(), 1)
            a[fix] = (r / np.maximum(rd, 1))[fix]
            Q = Q * .4 + a * .6
            short = off * .85 - ((Q - P) * nn).sum(1); Q += nn * np.maximum(short, 0)[:, None]
        if drape:
            Q = self.draped(Q, off)
        if wrinkle:
            Q += nn * (wrinkle * fbm(P * [1, .5, 1], 26, 3, 5))[:, None]
        d["v"] = Q[ids]; d["n"] = M.normals(d["v"], d["f"]); d["mat"] = mat
        d["uv"] = self.unroll(d["v"], d["f"], axis) / scale
        out = [d]
        if hem:
            nxt = {}
            for a, b in rim:
                nxt.setdefault(a, []).append(b); nxt.setdefault(b, []).append(a)
            seen = set()
            for s in nxt:
                if s in seen:
                    continue
                loop, prev, cur = [s], None, s; seen.add(s)
                while True:
                    n = [x for x in nxt[cur] if x != prev and (x not in seen or (x == s and len(loop) > 2))]
                    if not n or n[0] == s:
                        break
                    prev, cur = cur, n[0]; seen.add(cur); loop.append(cur)
                if len(loop) < 8:
                    continue
                pts = Q[loop + [loop[0]]]
                for _ in range(3):
                    pts[1:-1] = pts[1:-1] * .5 + (pts[:-2] + pts[2:]) * .25
                t = tube(pts, [hem, hem], hemmat or mat, 8, scale)
                k = cKDTree(d["v"]).query(t["v"])[1]; t["j"], t["w"] = d["j"][k], d["w"][k]; out.append(t)
        return out

    def unroll(self, v, f, axis=None):
        """Metres across and along, wound round the trunk, the arms and the legs."""
        x, y, z = v.T; ax = np.abs(x)
        arm = (ax > self.J["upperarm_l"][0] - .01) & (y > self.J["pelvis"][1] + .2) if axis is None else np.full(len(v), axis == "arm")
        leg = (y < self.J["pelvis"][1] - .02) & ~arm if axis is None else np.full(len(v), axis == "leg")
        a = np.where(arm, np.arctan2(z - self.J["upperarm_l"][2], y - self.J["upperarm_l"][1]), np.where(leg, np.arctan2(ax - self.J["calf_l"][0], z - self.J["calf_l"][2]), np.arctan2(x, z - self.J["spine_02"][2])))
        r = np.where(arm, .05, np.where(leg, .065, .15))
        return np.stack([a * r, np.where(arm, ax, -y)], 1)

    # ------------------------------------------------ hanging things
    def ring(self, y, grow=0.0, band=.03):
        """The body's outline (legs together) at a height: half width, front, back."""
        q = self.tv[np.abs(self.tv[:, 1] - y) < band]
        return np.abs(q[:, 0]).max() + grow, q[:, 2].max() + grow, q[:, 2].min() - grow

    def skirt(self, y0, y1, mat, flare=.10, folds=13, deep=.10, slit=0.0, grow=.022, n=22, m=96, ragged=.0, parts=None, seed=2, scale=.12, cut=None):
        """From the waist down. slit: how far the front opens, parts: angles (from, to) of a panel instead of all round."""
        t = np.linspace(0, 1, n)[:, None]
        a = np.linspace(-np.pi, np.pi, m + 1)[None] if parts is None else np.linspace(parts[0], parts[1], m + 1)[None]
        w0 = self.ring(y0, grow); hip = self.ring(self.J["thigh_l"][1] - .02, grow)
        th = np.clip((y0 - self.J["thigh_l"][1] + .02) / (y0 - y1), .05, 1)
        k = np.minimum(t / th, 1); k = k * k * (3 - 2 * k)
        prof = [w0[i] * (1 - k) + hip[i] * k + np.sign([1, 1, -1][i]) * flare * np.maximum(t - th, 0) / max(1e-3, 1 - th) for i in range(3)]
        rng = np.random.default_rng(seed); ph = rng.uniform(0, 6, 3)
        fo = (np.sin(a * folds + ph[0] + .8 * np.sin(a * 2 + ph[1])) * .6 + np.sin(a * folds * 1.63 + ph[2]) * .4)
        fr = 1 + deep * t ** 1.2 * fo
        z0 = (prof[1] + prof[2]) / 2; dz = (prof[1] - prof[2]) / 2
        hem = y1 + ragged * (fbm(np.stack([np.sin(a[0]), np.cos(a[0]), a[0] * 0], 1), 4, 3, seed)[None] - .3) if ragged else y1
        V = np.stack([np.sin(a) * prof[0] * fr, y0 + (hem - y0) * t + 0 * a, z0 + np.cos(a) * dz * fr], -1)
        if slit:
            V[..., 0] += np.sign(np.sin(a)) * slit * t * np.exp(-(a / .5) ** 2)
        L = np.stack(np.broadcast_arrays(a * .20 / scale, (y0 - V[..., 1]) / scale), -1)
        if parts is None or grow > .03:
            V = self.out_of_body(V, np.broadcast_to(grow * .8 * np.clip(1.3 - t, 0, 1), V.shape[:2]), 2)
        fo = np.broadcast_to(fo, V.shape[:2]); t = np.broadcast_to(t, V.shape[:2])
        if cut is not None:        # the upper part of a longer skirt
            k = V[:, V.shape[1] // 2, 1] > cut; V, L, t, fo = V[k], L[k], t[k], fo[k]
        d = grid(V, L, mat)
        if ((d["n"][:, [0, 2]] * (d["v"] - [0, 0, self.J["pelvis"][2]])[:, [0, 2]]).sum(1)).mean() < 0:
            d["f"] = d["f"][:, ::-1]; d["n"] = -d["n"]
        g = .62 + .38 * np.clip(.5 + .8 * fo * t ** .5, 0, 1); d["c"] = np.c_[np.repeat(np.broadcast_to(g, V.shape[:2]).reshape(-1, 1), 3, 1), np.ones(V.shape[0] * V.shape[1])]
        d["j"], d["w"] = self.leg_weights(d["v"], y0)
        return d

    def leg_weights(self, v, y0):
        s = sm(v[:, 0], -.10, .10); hipy = self.J["thigh_l"][1]
        down = sm(hipy + .06 - v[:, 1], 0, .30) * .80
        return self.w(len(v), ("Hips", 1 - down), ("LeftUpLeg", down * s), ("RightUpLeg", down * (1 - s)))

    def out_of_body(self, V, off, tries=3):
        for _ in range(tries):
            d, i = self.tree.query(V.reshape(-1, 3), 4); w = 1 / (d + 1e-3); w /= w.sum(1, keepdims=True)
            c = (self.tv[i] * w[..., None]).sum(1); n = norm((self.tn[i] * w[..., None]).sum(1))
            s = ((V.reshape(-1, 3) - c) * n).sum(1); V = V + (n * np.maximum(np.asarray(off).reshape(-1) - s, 0)[:, None] * (d[:, :1] < .12)).reshape(V.shape)
        return V

    def cloak(self, y1, mat, wide=.34, off=.045, seed=3, ragged=.03, collar=True, folds=9, deep=.030):
        """Hangs from the shoulders down the back."""
        nk = self.J["neck_01"]; sx = self.J["upperarm_l"][0]
        n, m = 40, 72; t = np.linspace(0, 1, n)[:, None]; u = np.linspace(-1, 1, m)[None]
        top = nk[1] + .012
        a = u * 2.25                                              # round the neck, open in front
        neck = np.stack([np.sin(a) * .092, 0 * a + top - .010 * np.cos(a) - .018 * np.abs(u) ** 2, nk[2] - .012 - np.cos(a) * .088], -1)
        sh = np.stack([np.sin(a * .80) * (sx + .055), 0 * a + top - .075 - .015 * np.cos(a), nk[2] - .035 - np.cos(a * .80) * .125], -1)
        rng = np.random.default_rng(seed); ph = rng.uniform(0, 6, 3)
        fo = np.sin(u * folds * 1.6 + ph[0] + np.sin(u * 3 + ph[1])) * .6 + np.sin(u * folds * 2.7 + ph[2]) * .4
        hem = y1 + ragged * (fbm(np.stack([u[0] * 3, u[0] * 0, u[0] * 0 + seed], 1), 1.7, 3, seed)[None] - .2)
        k = np.clip(t / .16, 0, 1); q = np.clip((t - .16) / .84, 0, 1)
        A = neck[0][None] * (1 - k[..., None]) + sh[0][None] * k[..., None]; A[..., 1] += .030 * np.sin(k * np.pi) * np.abs(u) ** .5
        B = sh[0][None].repeat(n, 0).copy()
        B[..., 0] = sh[0][None, :, 0] * (1 - q) + u * wide * q + 0; B[..., 1] = sh[0][None, :, 1] * (1 - q) + hem * q
        B[..., 2] = sh[0][None, :, 2] * (1 - q ** .8) + (nk[2] - .185 - .07 * q + .10 * u ** 2) * q ** .8 + deep * fo * np.sqrt(q)
        V = np.where((t < .16)[..., None], A, B); V = self.out_of_body(V, np.full(V.shape[:2], off))
        d = grid(V, np.stack(np.broadcast_arrays(u * .36 / .12, t * 1.25 / .12), -1), mat)
        if d["n"][:, 2].mean() > 0:
            d["f"] = d["f"][:, ::-1]; d["n"] = -d["n"]
        g = .60 + .40 * np.clip(.5 - .8 * fo * np.sqrt(q), 0, 1); d["c"] = np.c_[np.repeat(np.broadcast_to(g, V.shape[:2]).reshape(-1, 1), 3, 1), np.ones(n * m)]
        y = d["v"][:, 1]; low = sm(self.J["spine_02"][1] + .05 - y, 0, .30); lw = sm(self.J["pelvis"][1] - y, 0, .5) * .30; s = sm(d["v"][:, 0], -.15, .15)
        d["j"], d["w"] = self.w(len(y), ("Spine2", 1 - low), ("Hips", low * (1 - lw)), ("LeftUpLeg", low * lw * s), ("RightUpLeg", low * lw * (1 - s)))
        out = [d]
        if collar:
            c = tube(spline(neck[0][4:-4:4] + [0, .004, 0], 40), [.004, .010, .012, .013, .012, .010, .004], mat, 10, .12)
            c["j"], c["w"] = self.w(len(c["v"]), ("Spine2", 1.0)); out.append(c)
            for s in (1, -1):
                r = rock(neck[0][2 if s < 0 else -3] + [0, -.012, .010], [.014, .014, .006], 5, "Brass"); r["j"], r["w"] = self.w(len(r["v"]), ("Spine2", 1.0)); out.append(r)
        return out

    def mantle(self, drop, mat, off=.030, wide=.075, deep=.010, seed=5, ragged=.012, front=1.0, shade=True):
        """A short cape over both shoulders, closed all round."""
        nk = self.J["neck_01"]; sx = self.J["upperarm_l"][0]
        n, m = 18, 80; t = np.linspace(0, 1, n)[:, None]; a = np.linspace(-np.pi, np.pi, m + 1)[None]
        k = np.clip(t / .55, 0, 1); q = np.clip((t - .55) / .45, 0, 1); f = np.maximum(np.cos(a), 0)
        rx = .075 + (sx + wide - .075) * k ** .8 + .012 * q; rz = .072 + (.125 + .03 * f - .072) * k ** .9 + .015 * q
        fo = np.sin(a * 11 + seed) * .6 + np.sin(a * 17.3 + seed * 2) * .4
        y = nk[1] + .030 - .020 * f - .055 * k ** 1.6 - drop * q - (.02 * f * k) * front + ragged * fbm(np.stack([np.sin(a[0]), np.cos(a[0]), a[0] * 0], 1), 3, 3, seed)[None] * q
        V = np.stack([np.sin(a) * (rx + deep * fo * k), y + 0 * a, nk[2] - .004 + .012 * f * k + np.cos(a) * (rz + deep * fo * k)], -1)
        V = self.out_of_body(V, np.broadcast_to(off, V.shape[:2]))
        d = grid(V, np.stack(np.broadcast_arrays(a * .20 / .12, t * .30 / .12), -1), mat)
        if ((d["n"] * (d["v"] - nk + [0, .1, 0])).sum(1)).mean() < 0:
            d["f"] = d["f"][:, ::-1]; d["n"] = -d["n"]
        g = .62 + .38 * np.clip(.5 + .7 * fo * k, 0, 1); d["c"] = np.c_[np.repeat(np.broadcast_to(g, V.shape[:2]).reshape(-1, 1), 3, 1), np.ones(V.shape[0] * V.shape[1])]
        x = d["v"][:, 0]; s = sm(np.abs(x), sx - .04, sx + .07) * .45
        d["j"], d["w"] = self.w(len(x), ("Spine2", 1 - s), ("LeftShoulder", s * (x > 0)), ("RightShoulder", s * (x <= 0)))
        return d

    def on_head(self, prof, mat, y, z, seg=48, **k):
        d = lathe([0, y, z], prof, mat, seg, .10, **k); d["j"], d["w"] = self.w(len(d["v"]), ("Head", 1.0)); return d

    def save(self, name="Gear"):
        o = self.rig.start(); ibm = self.rig.binds()
        for piece, ds in self.out.items():
            by = {}
            for d in ds:
                by.setdefault(d["mat"], []).append(d)
            o.mesh(piece, [M.join([dict(e) for e in v]) | {"c": np.concatenate([e["c"] for e in v]), "keys": {}} for v in by.values()], ibm)
        o.save(OUT + "/Wear_%s_%s.glb" % (name, self.sex))
        print(self.sex, {k: sum(len(e["f"]) for e in v) for k, v in self.out.items()})


def make(sex):
    T = Tailor(sex); J, male = T.J, T.male
    sx, neck, waist, hip = J["upperarm_l"][0], J["neck_01"][1], J["spine_01"][1], J["thigh_l"][1]
    elbow, wrist = J["lowerarm_l"][0], J["hand_l"][0]; knee, ankle = J["calf_l"][1], J["foot_l"][1]
    ax = lambda c: np.abs(c[:, 0]); armside = lambda c: (ax(c) > sx - .02) & (c[:, 1] > waist)
    collar = lambda c: c[:, 1] < neck + .012 - .055 * sm(c[:, 2], -.02, .09)       # a neckline, lower in front

    # ---- armour
    T.add("Cuirass", T.shell(lambda c: (ax(c) < sx - .012) & (c[:, 1] > waist - .005) & collar(c) & ~((c[:, 1] > neck - .10) & (ax(c) > sx - .030)), .021, "Plate", 26, .0058, scale=.35, drape=True))
    for d in T.out["Cuirass"][:1]:       # keel and waist line
        q = d["v"]; f = np.exp(-(q[:, 0] / .022) ** 2) * (q[:, 2] > 0) * sm(q[:, 1], waist, waist + .08) * sm(neck - .05 - q[:, 1], 0, .06); q[:, 2] += .011 * f; d["n"] = M.normals(q, d["f"])
    for i in range(3):                  # hoops below it
        y = waist + .012 - .042 * i; s = T.skirt(y, y - .058, "Plate", .012, 1, 0, grow=.030 + .006 * i, n=6, m=64, scale=.35); T.add("Cuirass", s)
        w = T.ring(y - .055, .030 + .006 * i)
    def cop(x0, r, y, z, squash, L, tilt):      # a pauldron: domed lames down the upper arm
        out = []
        for i in range(4):
            a = np.linspace(-1.95, 1.75, 30)[None]; t = np.linspace(0, 1, 9)[:, None]
            R = r * (1.06 - .055 * i) + .012 * np.sin(t * np.pi * .5) - (.030 * (1 - t) ** 2 if i == 0 else 0)
            X = x0 + (.052 * i - .055 * (i == 0)) + t * (.105 if i == 0 else .062)
            V = np.stack([X + 0 * a, y + np.cos(a) * R * squash + .010 - .010 * i, z + np.sin(a) * R], -1)
            d = grid(V, np.stack(np.broadcast_arrays(a * r / .35, X / .35), -1), "Plate"); c = np.array([x0, y, z])
            if ((d["n"] * (d["v"] - c)).sum(1)).mean() < 0: d["f"] = d["f"][:, ::-1]; d["n"] = -d["n"]
            e = tube(V[-1], [.0040, .0040], "Plate", 7, .35); out += [d, e]
        return out
    uy, uz = J["upperarm_l"][1], J["upperarm_l"][2]
    for d in cop(sx + .015, .098 if male else .080, uy, uz, 1.0, .2, 0):
        k = sm(d["v"][:, 0], sx + .02, sx + .12) * .75 + .15
        for s in (1, -1):
            e = d if s > 0 else mirror(d); e = dict(e); S = "Left" if s > 0 else "Right"
            T.add("Pauldrons", e, T.w(len(d["v"]), (S + "Arm", k), (S + "Shoulder", 1 - k)))
    T.add("Vambraces", T.shell(lambda c: armside(c) & (ax(c) > elbow + .025) & (ax(c) < wrist - .025), .013, "Plate", 14, .0045, scale=.35))
    T.add("Vambraces", T.shell(lambda c: armside(c) & (ax(c) > elbow - .042) & (ax(c) < elbow + .040), .022, "Plate", 10, .004, scale=.35))
    T.add("Greaves", T.shell(lambda c: (c[:, 1] < knee - .035) & (c[:, 1] > ankle + .035), .034, "Plate", 16, .0048, scale=.35))
    T.add("Greaves", T.shell(lambda c: (c[:, 1] < knee + .070) & (c[:, 1] > knee - .055) & (c[:, 2] > J["calf_l"][2] - .015), .040, "Plate", 12, .0048, scale=.35))
    T.add("Cuisses", T.shell(lambda c: (c[:, 1] > knee + .055) & (c[:, 1] < hip - .10) & ((c[:, 2] > J["calf_l"][2] - .02) | (ax(c) > J["thigh_l"][0] + .03)), .026, "Plate", 14, .0048, scale=.35))
    T.add("Gloves", T.shell(lambda c: armside(c) & (ax(c) > wrist - .055), .0034, "Leather", 1, .0, scale=.10))
    T.add("Gloves", T.shell(lambda c: armside(c) & (ax(c) > wrist - .100) & (ax(c) < wrist - .004), .011, "Leather", 8, .0035, scale=.10))
    mail = lambda c: ((ax(c) < sx + .14) & (c[:, 1] > waist - .02) & collar(c))
    T.add("Mail", T.shell(mail, .013, "Mail", 10, .0035, scale=.085, wrinkle=.002, drape=True)); T.add("Mail", T.skirt(waist + .01, hip - .20, "Mail", .035, 9, .05, grow=.016, scale=.085))
    # ---- cloth
    T.add("Tunic", T.shell(lambda c: (ax(c) < sx + .175) & (c[:, 1] > waist - .02) & collar(c), .013, "Wool", 12, .004, wrinkle=.004, drape=True)); T.add("Tunic", T.skirt(waist + .02, hip - .17, "Wool", .05, 11, .09, grow=.017, slit=.02, ragged=.02))
    T.add("Robe", T.shell(lambda c: (ax(c) < wrist - .025) & (c[:, 1] > waist - .02) & collar(c), .015, "Wool", 14, .0045, wrinkle=.004, drape=True))
    T.add("Robe", T.skirt(waist + .02, ankle + .03, "Wool", .115, 12, .13, grow=.019, n=34, ragged=.03, slit=.0))
    for s in (1, -1):              # wide sleeves
        n, m = 20, 34; t = np.linspace(0, 1, n)[:, None]; a = np.linspace(-np.pi, np.pi, m + 1)[None]; x = sx + .14 + t * (wrist + .012 - sx - .14); r = np.interp(t, [0, .35, 1], [.060, .066, .115]) if male else np.interp(t, [0, .35, 1], [.050, .057, .110])
        fo = 1 + .06 * t * np.sin(a * 6 + 1 + s)
        yy = np.interp(x[:, 0], [J["upperarm_l"][0], elbow, wrist], [J[k][1] for k in ("upperarm_l", "lowerarm_l", "hand_l")])[:, None]; zz = np.interp(x[:, 0], [J["upperarm_l"][0], elbow, wrist], [J[k][2] for k in ("upperarm_l", "lowerarm_l", "hand_l")])[:, None]
        lowr = 1 + .75 * t ** 2 * np.maximum(-np.cos(a - np.pi * 0), 0)
        V = np.stack([s * (x + 0 * a), yy + np.cos(a) * r * fo * .92, zz - .35 * r * t ** 2 + np.sin(a) * r * fo], -1)
        # the sleeve hangs: in the T-pose that is towards the back of the arm's own frame, so it is only made wide
        d = grid(V, np.stack(np.broadcast_arrays(a * .09 / .12, x / .12), -1), "Wool"); c = np.stack([d["v"][:, 0], np.interp(np.abs(d["v"][:, 0]), x[:, 0], yy[:, 0]), np.interp(np.abs(d["v"][:, 0]), x[:, 0], zz[:, 0])], 1)
        if ((d["n"] * (d["v"] - c)).sum(1)).mean() < 0: d["f"] = d["f"][:, ::-1]; d["n"] = -d["n"]
        S = "Left" if s > 0 else "Right"; k = sm(np.abs(d["v"][:, 0]), elbow - .06, elbow + .06); T.add("Robe", d, T.w(len(k), (S + "Arm", 1 - k), (S + "ForeArm", k)))
    T.add("Skirt", T.skirt(waist + .035, ankle + .05, "Wool", .125, 13, .13, grow=.021, n=34, ragged=.025))
    T.add("Kilt", T.skirt(waist + .02, knee + .06, "Wool", .055, 14, .11, grow=.022, n=22, ragged=.03, seed=6))
    T.add("Tabard", [T.skirt(waist + .02, knee - .05, "Wool", .050, 5, .05, grow=.036, m=30, parts=p, ragged=.03, seed=8) for p in ((-.62, .62), (np.pi - .62, np.pi + .62))])
    T.add("Tabard", T.shell(lambda c: (ax(c) < .105) & (c[:, 1] > waist - .01) & collar(c), .030, "Wool", 14, .0045, drape=True))
    T.add("Apron", T.skirt(waist + .03, knee - .02, "Leather", .030, 4, .05, grow=.036, m=36, parts=(-1.05, 1.05), ragged=.015))
    T.add("Apron", T.shell(lambda c: (ax(c) < .095) & (c[:, 1] > waist + .01) & (c[:, 1] < neck - .115) & (c[:, 2] > 0), .030, "Leather", 12, .004, drape=True))
    T.add("ApronWide", T.skirt(waist + .038, ankle + .05, "Leather", .135, 13, .10, grow=.040, n=40, m=36, parts=(-.95, .95), cut=knee - .03)); T.out["ApronWide"] += T.out["Apron"][1:]
    T.add("ApronWide", band(T, waist + .035, .040, .014, "Leather"))
    T.add("Apron", band(T, waist + .035, .040, .012, "Leather"))
    T.add("Cloak", T.cloak(ankle + .10, "Wool")); T.add("HalfCloak", T.cloak(hip - .02, "Wool", .27, seed=6, folds=7, deep=.022))
    T.add("Mantle", T.mantle(.10, "Wool")); T.add("Shawl", T.mantle(.17, "Wool", .034, .060, .014, 9, .03)); T.add("FurMantle", T.mantle(.06, "Hide", .034, .085)); furry(T)
    T.add("Sash", band(T, waist + .015, .046, .017, "Wool")); T.add("Sash", hanging(T, waist - .01, .28, .034, "Wool", 1.05))
    T.add("Belt", band(T, waist + .005, .040, .0215, "Leather")); T.add("Belt", buckle(T, waist + .005, .0215)); T.add("Belt", pouch(T, waist - .045, 1.25, .040)); T.add("Belt", pouch(T, waist - .040, -1.55, .032))
    nk = J["neck_01"]; a = np.linspace(-np.pi, np.pi, 50)
    for i, (r, y, h) in enumerate(((.078, .040, .023), (.084, .018, .025), (.080, .058, .018))):
        T.add("Scarf", tube(np.stack([np.sin(a) * r * (1 if male else .88), nk[1] + y - .020 * np.cos(a) + .006 * np.sin(a * 2 + i), nk[2] + .008 + np.cos(a) * r * .95], 1), [h, h * .85, h * 1.1, h * .9, h], "Wool", 12, .12, bump=lambda t, b: 1 + .10 * np.sin(b * 5 + t * 9)), lambda v: T.w(len(v), ("Neck", .5), ("Spine2", .5)))
    T.add("Collar", collar_up(T))
    # ---- hats; they sit on every ancestry's skull the way hair does
    e = T.eye; hy, hz = e[1] + .040, e[2] - .082; R = np.array([.0905, .112]) if male else np.array([.0885, .109]); sq = (R[0] / R.mean(), R[1] / R.mean()); r = R.mean()
    top = T.head[:, 1].max() - hy
    T.add("HatKettle", T.on_head(spline(np.c_[np.array([[.0001, top + .030], [r * .55, top + .018], [r * .95, top * .55], [r * 1.04, .022], [r * 1.06, .010], [r * 1.35, -.002], [r * 1.80, -.026], [r * 1.80, -.030], [r * 1.3, -.006], [r * 1.0, .0]]), np.zeros(10)], 40)[:, :2].clip(1e-4), "Plate", hy, hz, squash=sq))
    T.add("HatBrim", T.on_head(spline(np.c_[np.array([[.0001, top + .042], [r * .45, top + .040], [r * .86, top + .018], [r * 1.02, .030], [r * 1.05, .012], [r * 1.5, .004], [r * 2.05, .020], [r * 2.07, .014], [r * 1.5, -.004], [r * 1.0, .004]]), np.zeros(10)], 40)[:, :2].clip(1e-4), "Leather", hy, hz, wobble=.10, squash=sq))
    T.add("HatStraw", T.on_head(spline(np.c_[np.array([[.0001, top + .030], [r * .60, top + .026], [r * .98, top * .6], [r * 1.05, .020], [r * 1.10, .008], [r * 1.7, -.012], [r * 2.35, -.034], [r * 2.35, -.038], [r * 1.6, -.018], [r * 1.0, .0]]), np.zeros(10)], 40)[:, :2].clip(1e-4), "Straw", hy, hz, wobble=.07, squash=sq))
    T.add("HatFelt", T.on_head(spline(np.c_[np.array([[.0001, top + .020], [r * .55, top + .017], [r * .92, top * .72], [r * 1.03, .030], [r * 1.09, .012], [r * 1.16, .014], [r * 1.17, -.010], [r * 1.05, -.012], [r * 1.0, .0]]), np.zeros(9)], 34)[:, :2].clip(1e-4), "Wool", hy, hz, wobble=.09, squash=sq))
    scalp = lambda c: (c[:, 1] > e[1] + .042 - .75 * np.clip(e[2] - .02 - c[:, 2], 0, .10)) & (c[:, 1] > nk[1] + .05)
    T.add("Kerchief", T.shell(scalp, .013, "Wool", 10, .005, wrinkle=.003)); T.add("Kerchief", knot(T, [0, e[1] - .035, e[2] - .19]))
    T.add("Coif", T.shell(lambda c: (c[:, 1] > nk[1] - .01) & (np.linalg.norm((c - [0, e[1] - .035, e[2] + .015]) / [.058, .092, .09], axis=1) > 1), .011, "Mail", 12, .004, scale=.07))
    T.add("Bandage", [dict(b) for b in bandage(T, e)])
    a = np.linspace(-np.pi, np.pi, 41); P = np.stack([np.sin(a) * .0835, e[1] + .012 + .020 * np.sin(a), hz + .002 + np.cos(a) * .1055], 1)
    T.add("Eyepatch", patch(T, e))
    T.save()


def band(T, y, h, grow, mat):
    """A strip round the waist."""
    w = T.ring(y, grow); a = np.linspace(-np.pi, np.pi, 73)[None]; t = np.linspace(0, 1, 7)[:, None]
    b = .003 * np.sin(t * np.pi); z0, dz = (w[1] + w[2]) / 2, (w[1] - w[2]) / 2
    V = np.stack([np.sin(a) * (w[0] + b), y + h / 2 - h * t + 0 * a, z0 + np.cos(a) * (dz + b)], -1)
    V = np.concatenate([V[:1] * [.96, 1, .96], V, V[-1:] * [.96, 1, .96]]); t = np.linspace(0, 1, 9)[:, None]
    d = grid(V, np.stack(np.broadcast_arrays(a * .16 / .12, t * h / .12), -1), mat)
    if ((d["n"] * (d["v"] * [1, 0, 1])).sum(1)).mean() < 0: d["f"] = d["f"][:, ::-1]; d["n"] = -d["n"]
    d["j"], d["w"] = T.w(len(d["v"]), ("Hips", .6), ("Spine", .4)); return d


def buckle(T, y, grow):
    w = T.ring(y, grow); a = np.linspace(0, 2 * np.pi, 5) + np.pi / 4; a = np.repeat(a, 2)[1:-1]
    p = np.stack([np.cos(np.linspace(0, 2 * np.pi, 41)), np.sin(np.linspace(0, 2 * np.pi, 41))], 1); p = np.sign(p) * np.abs(p) ** .45
    d = tube(np.c_[p[:, 0] * .024, y + p[:, 1] * .025, np.full(41, w[1] + .005)], [.0038, .0038], "Brass", 8)
    d["j"], d["w"] = T.w(len(d["v"]), ("Hips", .6), ("Spine", .4)); return d


def pouch(T, y, ang, s):
    w = T.ring(y + .03, .030); c = np.array([np.sin(ang) * w[0], y, (w[1] + w[2]) / 2 + np.cos(ang) * (w[1] - w[2]) / 2])
    a, b = np.meshgrid(np.linspace(0, np.pi, 13), np.linspace(0, 2 * np.pi, 25), indexing="ij"); q = np.stack([np.sin(a) * np.cos(b), np.cos(a), np.sin(a) * np.sin(b)], -1); q = np.sign(q) * np.abs(q) ** .7
    o = np.array([np.sin(ang), 0, np.cos(ang)]); x = np.array([np.cos(ang), 0, -np.sin(ang)])
    V = c + q[..., :1] * x * s + q[..., 1:2] * [0, s * 1.15, 0] + q[..., 2:] * o * s * .55; V[..., 1] -= .10 * s * (q[..., 1] < 0)
    d = grid(V, np.stack([b * .3, a * .4], -1), "Leather")
    if ((d["n"] * (d["v"] - c)).sum(1)).mean() < 0: d["f"] = d["f"][:, ::-1]; d["n"] = -d["n"]
    f = grid(c + (q[:8] * 1.0)[..., :1] * x * s * 1.04 + q[:8][..., 1:2] * [0, s * 1.2, 0] + q[:8][..., 2:] * o * s * .64 + [0, s * .10, 0], np.stack([b[:8] * .3, a[:8] * .4 + .3], -1), "Leather")
    f["c"] = np.full((len(f["v"]), 4), .75); f["c"][:, 3] = 1
    for e in (d, f): e["j"], e["w"] = T.w(len(e["v"]), ("Hips", 1.0))
    return [d, f]


def hanging(T, y, L, w, mat, ang):
    r = T.ring(y, .026); c = np.array([np.sin(ang) * r[0], y, (r[1] + r[2]) / 2 + np.cos(ang) * (r[1] - r[2]) / 2]); o = norm(np.array([np.sin(ang), .0, np.cos(ang)])); out = []
    for i, k in enumerate((1.0, .82)):
        x = np.array([np.cos(ang), 0, -np.sin(ang)]); t = np.linspace(0, 1, 14)[:, None]; s = np.linspace(-1, 1, 7)[None]
        V = c + (x * (.012 * (i * 2 - 1)))[None, None] + x * (s * w * (.45 + .55 * t ** .6))[..., None] + np.array([0, -1.0, 0]) * (t * L * k + 0 * s)[..., None] + o * (.012 + .03 * t + .006 * np.sin(s * 5 + i + t * 2) * t)[..., None]
        d = grid(V, np.stack(np.broadcast_arrays(s * .3, t * L / .12), -1), mat); d["j"], d["w"] = T.leg_weights(d["v"], y); out.append(d)
    return out


def knot(T, c):
    out = []
    for s, a in ((1, .5), (-1, .35), (.3, .1)):
        c = np.asarray(c, float); d = tube(spline([c + [0, .02, .02], c, c + [s * .018, -.035, -.012], c + [s * .030, -.085, -.010]], 14), [.008, .013, .017, .010], "Wool", 10, .12, flat=.45)
        d["j"], d["w"] = T.w(len(d["v"]), ("Head", 1.0)); out.append(d)
    return out


def bandage(T, e):
    out = []
    a = np.linspace(-np.pi, np.pi, 61); hv = T.head; c = np.array([0, e[1] + .03, e[2] - .085]); tr = cKDTree(norm(hv - c))
    for i, (tilt, up) in enumerate(((.10, .022), (-.16, .030), (.22, .012), (.02, .040))):
        D = norm(np.stack([np.sin(a), up * 10 + tilt * np.sin(a) * 1.0 - .05 * np.cos(a) + .16, np.cos(a)], 1)); r = np.linalg.norm(hv[tr.query(D, 4)[1]] - c, axis=2).mean(1) + .0045 + .0015 * i
        p = c + D * r[:, None]; up3 = np.array([0, 1.0, 0]); t = np.linspace(-1, 1, 5)
        V = np.stack([p + up3 * .0115 * k + norm(p - c) * (.0018 * (1 - k * k)) for k in t]); d = grid(V, np.stack(np.broadcast_arrays(a[None] * .7, t[:, None] * .1), -1), "Wool")
        if ((d["n"] * (d["v"] - c)).sum(1)).mean() < 0: d["f"] = d["f"][:, ::-1]; d["n"] = -d["n"]
        d["j"], d["w"] = T.w(len(d["v"]), ("Head", 1.0)); out.append(d)
    return out


def patch(T, e):
    hv = T.head; c = np.array([0, e[1] + .03, e[2] - .085]); tr = cKDTree(norm(hv - c)); out = []
    def at(D, off): return c + D * (np.linalg.norm(hv[tr.query(D, 4)[1]] - c, axis=-1).mean(-1) + off)[..., None]
    a = np.linspace(-np.pi, np.pi, 61); D = norm(np.stack([np.sin(a), .02 - .38 * np.sin(a + .55), np.cos(a)], 1)); D[:, 1] += .02
    t = tube(at(norm(D), .0030), [.0028, .0028], "Leather", 6, .1, flat=.6); out.append(t)
    x, y = np.meshgrid(np.linspace(-1, 1, 11), np.linspace(-1, 1, 11)); q = np.stack([x * np.sqrt(1 - y * y / 2), y * np.sqrt(1 - x * x / 2)], -1)
    ex = .0315 if T.male else .030; P = np.stack([ex + q[..., 0] * .0215, e[1] - .001 + q[..., 1] * .0185 - .004 * q[..., 0], 0 * x], -1); P[..., 2] = np.interp(np.abs(P[..., 0]), [0, .02, .035, .055], [e[2] + .031, e[2] + .024, e[2] + .017, e[2] + .000]) + .006 * (1 - (q ** 2).sum(-1).clip(0, 1))
    d = grid(P, q * .2, "Leather")
    if d["n"][:, 2].mean() < 0: d["f"] = d["f"][:, ::-1]; d["n"] = -d["n"]
    out.append(d)
    for d in out: d["j"], d["w"] = T.w(len(d["v"]), ("Head", 1.0))
    return out


def collar_up(T):
    """A stiff high collar standing round the back of the head."""
    nk = T.J["neck_01"]; a = np.linspace(-2.25, 2.25, 49)[None]; t = np.linspace(0, 1, 9)[:, None]; h = .125 * (np.cos(a * .62) ** .7) + .02
    V = np.stack([np.sin(a) * (.088 + .050 * t), nk[1] + .004 + h * t - .02 * (1 - np.cos(a)) * .4, nk[2] - .010 - np.cos(a) * (.082 + .055 * t)], -1)
    out = []
    for s, m in ((0, "Wool"), (.0035, "Leather")):
        d = grid(V * [1 - s * 3, 1, 1] + [0, 0, s], np.stack(np.broadcast_arrays(a * .8, t), -1), m); d["j"], d["w"] = T.w(len(d["v"]), ("Spine2", .85), ("Neck", .15)); out.append(d)
    e = tube(V[-1], [.0036, .0036], "Brass", 7); e["j"], e["w"] = T.w(len(e["v"]), ("Spine2", .85), ("Neck", .15)); return out + [e]


def furry(T):
    d = T.out["FurMantle"][0]; rng = np.random.default_rng(4); n = 3000
    tri = d["v"][d["f"]]; a = np.linalg.norm(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]), axis=1); i = rng.choice(len(a), n, p=a / a.sum()); r1, r2 = rng.random((2, n)); r1 = np.sqrt(r1)
    b = np.stack([1 - r1, r1 * (1 - r2), r1 * r2], 1)[..., None]; P = (tri[i] * b).sum(1); N = norm((d["n"][d["f"][i]] * b).sum(1))
    c = np.array([0, T.J["neck_01"][1] + .05, T.J["neck_01"][2]]); g = norm(P - c) * [1, .5, 1] + [0, -.9, 0]; g = norm(g - N * (g * N).sum(1, keepdims=True) * .7 + N * .25 + rng.normal(0, .16, (n, 3)))
    L = rng.uniform(.030, .062, (n, 1)); s = np.linspace(0, 1, 5)[None, :, None]; G = P[:, None] + g[:, None] * L[:, None] * s + np.array([0, -.014, 0]) * s ** 2
    C = hair.Cards(); C.strips(G, .013, .007, np.where(rng.random(n) < .5, 3, rng.integers(0, 3, n)), None, rng, .2, .05, np.repeat(N[:, None], 5, 1), (.38, 1.0)); v = np.concatenate(C.V)
    near = cKDTree(d["v"]).query(v)[1]
    T.add("FurMantle", dict(v=v, n=norm(np.concatenate(C.N)), uv=np.concatenate(C.U), f=np.concatenate(C.F), mat="Fur", c=np.c_[np.clip(np.concatenate(C.C), 0, 1), np.ones(len(v))]), (d["j"][near], d["w"][near]))


if __name__ == "__main__":
    for s in ("Male", "Female"):
        make(s)
