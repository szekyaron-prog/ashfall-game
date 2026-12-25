"""Hair and beards as strand cards, groomed on the pack's heads: guide strands grow out of the
pack's own hairline (its buzz cut and beard shapes), are combed step by step along a field, keep
off the skull, and become textured cards. Hair_{Sex}_{Style}.glb, Beard_Male_{Style}.glb."""
import sys
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree
from gltf import Gltf
from noise3 import fbm
import mesh as M
from body import find, load, cut, OUT

norm = lambda v: v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
sm = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))


class Head:
    def __init__(self, sex):
        g, rig, ms = load(sex)
        self.rig, self.sex = rig, sex
        whole, kind = cut(ms["body"], rig)
        near = np.isin(kind, ["Head", "Neck", "Chest", "Arm", "Trunk"])
        h = M.compact(whole, near)
        self.h = M.compact(whole, np.isin(kind, ["Head", "Neck"]))
        fine = M.subdivide(h, len(rig.names))
        self.v, self.n = fine["v"], fine["n"]
        self.tree = cKDTree(self.v)
        e = ms["eyes"]["v"]; e = e[e[:, 0] > 0]
        self.eye = (e.min(0) + e.max(0)) / 2
        self.c = np.array([0, self.eye[1] + .018, self.eye[2] - .085])     # middle of the skull
        self.region = {}
        for nm, f in (("scalp", "Hair_Buzzed%s.gltf" % ("" if sex == "Male" else "Female")), ("beard", "Hair_Beard.gltf")):
            d = Gltf(find(f, "Rigged")).meshes()[0]
            v, fc = d["v"], d["f"]
            if sex == "Female" and nm == "beard":
                continue
            first, ids = M.weld(v)
            e2 = np.sort(np.concatenate([ids[fc[:, [0, 1]]], ids[fc[:, [1, 2]]], ids[fc[:, [2, 0]]]]), 1)
            u, c = np.unique(e2, axis=0, return_counts=True)
            rim = v[first][np.unique(u[c == 1])]
            r2 = np.concatenate([(v[first][a] * (1 - t) + v[first][b] * t) for a, b in u[c == 1] for t in (.0, .25, .5, .75)]).reshape(-1, 3)
            tri = v[fc]
            pts = np.concatenate([tri.mean(1), v] + [(tri * np.array(w)[None, :, None]).sum(1) for w in [(a / 6, b / 6, (6 - a - b) / 6) for a in range(7) for b in range(7 - a)]])
            pts, r2 = self.on_skin(pts), self.on_skin(r2)      # the caps float a few millimetres off the head
            dt, dr = cKDTree(pts).query(self.v)[0], cKDTree(r2).query(self.v)[0]      # outside, the nearest bit of the cap is its rim
            on = (dt < .022) & (dt < dr - .0004)
            first, ids = M.weld(self.v)
            ed = np.concatenate([ids[fine["f"][:, [0, 1]]], ids[fine["f"][:, [1, 2]]], ids[fine["f"][:, [2, 0]]]])
            on, dr = on[first], dr[first]
            for want in (True, False):          # one patch, without islands and holes
                k = (on[ed] == want).all(1)
                lab = connected_components(coo_matrix((np.ones(k.sum()), ed[k].T), shape=(len(on),) * 2), False)[1]
                size = np.bincount(lab); on = np.where((on == want) & (size[lab] < 400), not want, on)
            e = np.where(on, dr, -dr)
            A = coo_matrix((np.ones(len(ed) * 2), np.r_[ed, ed[:, ::-1]].T), shape=(len(on),) * 2).tocsr()
            deg = np.maximum(np.asarray(A.sum(1)).ravel(), 1)
            for _ in range(4):
                e = .5 * e + .5 * (A @ e) / deg
            self.region[nm] = e[ids]

    def on_skin(self, p):
        i = self.tree.query(p)[1]
        return p - self.n[i] * ((p - self.v[i]) * self.n[i]).sum(1, keepdims=True)

    def inside(self, p, region):
        """Distance from the hairline: positive within the hair."""
        d, i = self.tree.query(p, 4)
        w = 1 / (d + 2e-4)
        return (self.region[region][i] * w).sum(1) / w.sum(1)

    def push(self, q, clear, hug):
        d, i = self.tree.query(q, 3)
        w = 1 / (d + 1e-4); w /= w.sum(1, keepdims=True)
        c, n = (self.v[i] * w[..., None]).sum(1), norm((self.n[i] * w[..., None]).sum(1))
        s = ((q - c) * n).sum(1)
        out = q + n * np.maximum(clear - s, 0)[:, None]
        far = np.maximum(s - clear - .003, 0) * (d[:, 0] < .06)
        return out - n * far[:, None] * np.asarray(hug).reshape(-1, 1)


def sample(h, inside, n, rng, lo=0.0):
    v, f = h["v"], h["f"]
    c = v[f].mean(1)
    k = inside(c) > lo - .004
    t, nn = v[f[k]], h["n"][f[k]]
    a = np.linalg.norm(np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]), axis=1)
    i = rng.choice(len(a), n * 2, p=a / a.sum())
    u, w = rng.random((2, n * 2)); s = u + w > 1; u[s], w[s] = 1 - u[s], 1 - w[s]
    b = np.stack([1 - u - w, u, w], 1)[..., None]
    p, nn = (t[i] * b).sum(1), norm((nn[i] * b).sum(1))
    e = inside(p); k = np.flatnonzero(e > lo)[:n]
    return p[k], nn[k], e[k]


def comb(H, P, N, field, L, steps, clear, stiff=.5, lift=.2, hug=.5):
    out = np.zeros((len(P), steps, 3)); out[:, 0] = P + N * .0003
    d, p, h = norm(N * lift + field(P, 0, N)), P.copy(), L[:, None]
    r = np.minimum(np.arange(1, steps) * .4, 1); r = r / r.sum()          # short steps near the root, to follow the skull
    for k in range(1, steps):
        s = k / (steps - 1)
        d = norm(d * (1 - stiff) + norm(field(p, s, N)) * stiff)
        q = p + d * h * r[k - 1]; q = H.push(q, clear + .034 * sm(H.c[1] - .105 - q[:, 1], 0, .05) * (L > .06), hug * (1 - .97 * sm(H.c[1] - .045 - q[:, 1], 0, .05)[:, None] * (h > (.11 if H.loose else .19))))      # over the clothes
        d = norm(q - p); p = q; out[:, k] = p
    return out


class Cards:
    def __init__(self):
        self.V, self.U, self.N, self.F, self.C, self.n = [], [], [], [], [], 0

    def strips(self, G, w0, w1, col, center, rng, twist=.1, v0=0.0, outward=None, shade=(.55, 1.0)):
        """G (n,k,3) strands -> one card each."""
        n, k = G.shape[:2]
        t = np.r_[0, np.cumsum(np.linalg.norm(np.diff(G, axis=1), axis=2).mean(0))]; t = t / t[-1]
        tg = norm(np.gradient(G, axis=1)); out = norm(G - center) if outward is None else outward
        side = norm(np.cross(tg, out)); side = norm(side + out * rng.normal(0, twist, (n, 1, 1)))
        w = (np.asarray(w0).reshape(-1, 1) * (1 - t) + np.asarray(w1).reshape(-1, 1) * t)[..., None] / 2
        nr = norm(np.cross(side, tg)); nr *= np.sign((nr * out).sum(-1, keepdims=True) + 1e-9)
        nr = norm(nr * .35 + out * .65)
        V = np.stack([G - side * w, G + side * w], 2).reshape(-1, 3)
        col = np.asarray(col).reshape(-1, 1) * np.ones((n, k))
        U = np.stack([np.stack([(col / 4 + .006), np.broadcast_to(v0 + (1 - v0) * t, col.shape)], -1), np.stack([((col + 1) / 4 - .006), np.broadcast_to(v0 + (1 - v0) * t, col.shape)], -1)], 2).reshape(-1, 2)
        g = (shade[0] + (shade[1] - shade[0]) * np.clip(t * 1.6, 0, 1)) * rng.uniform(.72, 1.18, (n, 1))      # dark at the roots and deep inside
        self.C.append(np.repeat(g.reshape(-1, 1), 2, 0) * np.ones((1, 3)))
        b = self.n + (np.arange(n)[:, None] * k + np.arange(k - 1)) * 2; b = b.reshape(-1)
        self.F.append(np.concatenate([np.stack([b, b + 1, b + 3], 1), np.stack([b, b + 3, b + 2], 1)]))
        self.V.append(V); self.U.append(U); self.N.append(np.repeat(nr.reshape(-1, 3), 2, 0)); self.n += len(V)

    def rope(self, path, radius, n, rng, w=.010, turns=.0, flat=1.0, loose=.0015, seg=None):
        """A tied lock: cards lying on a tube along path."""
        path = np.asarray(path, float); k = seg or max(6, len(path))
        s = np.linspace(0, len(path) - 1, k); path = np.stack([np.interp(s, np.arange(len(path)), path[:, i]) for i in range(3)], 1)
        t = np.linspace(0, 1, k); r = np.interp(t, np.linspace(0, 1, len(radius)), radius)
        tg = norm(np.gradient(path, axis=0)); a = norm(np.cross(tg, np.array([.3, .1, 1.0]))); b = np.cross(tg, a)
        for layer, q in ((0, .55), (1, .85), (2, 1.0)):
            m = n // 3
            an = (rng.random((m, 1)) + turns * t) * 2 * np.pi
            rr = r * q * rng.uniform(.92, 1.08, (m, 1))
            o = np.cos(an)[..., None] * a + np.sin(an)[..., None] * b * flat
            G = path + o * rr[..., None] + rng.normal(0, loose, (m, 1, 3)) * t[None, :, None]
            self.strips(G, w * rng.uniform(.8, 1.3, m), w * .6, 3 if layer == 0 else rng.integers(0, 4, m), None, rng, .12, .0, norm(o), ((.4, .5), (.6, .8), (.8, 1.1))[layer])

    def braid(self, path, radius, n, rng, turns=6):
        path = np.asarray(path, float); k = 14 * turns // 2
        s = np.linspace(0, len(path) - 1, k); path = np.stack([np.interp(s, np.arange(len(path)), path[:, i]) for i in range(3)], 1)
        t = np.linspace(0, 1, k); r = np.interp(t, np.linspace(0, 1, len(radius)), radius)
        tg = norm(np.gradient(path, axis=0)); out = norm(path - np.array([0, path[0, 1], -.03])); a = norm(np.cross(tg, out)); b = np.cross(a, tg)
        for j in range(3):
            ph = 2 * np.pi * (t * turns + j / 3)
            p = path + a * (np.sin(ph) * r * .75)[:, None] + b * (np.sin(2 * ph) * r * .42)[:, None]
            self.rope(p, r * .62, n // 3, rng, .008, 1.2, 1.0, .0008, k)
        self.rope(path[-3:] + [[0, 0, 0], [0, -.012, 0], [0, -.045, .002]], [r[-1] * .7, r[-1] * .9, r[-1] * .5], 18, rng, .008, .3)

    def mesh(self, H, mat):
        v = np.concatenate(self.V)
        j = np.zeros((len(v), 4), int); j[:, 0] = H.rig.index["Head"]
        w = np.tile([1., 0, 0, 0], (len(v), 1))
        low = np.clip((H.c[1] - .125 - v[:, 1]) / .09, 0, 1) * .85      # what lies on the shoulders goes with them
        j[:, 1] = H.rig.index["Spine2"]; w[:, 1] = low; w[:, 0] = 1 - low
        return dict(v=v, n=norm(np.concatenate(self.N)), uv=np.concatenate(self.U), f=np.concatenate(self.F), j=j, w=w, mat=mat, c=np.c_[np.clip(np.concatenate(self.C), 0, 1), np.ones(len(v))])


def cap(H, region, grow, mat, fade=.014, off=.0010):
    """The root shadow: the skin's own triangles just off the skin, fading out at the hairline."""
    h = H.h
    e = H.inside(h["v"], region)
    keep = (e[h["f"]] > -grow).any(1)
    d = M.compact(h, keep); e = H.inside(d["v"], region)
    r = d["v"] - H.c
    d["v"] = d["v"] + d["n"] * off
    d["uv"] = np.stack([np.arctan2(r[:, 0], r[:, 2]) * 2.5, np.clip((e + grow) / (fade + grow), 0, 1) * .97 + .01], 1)
    d["keys"] = {}; d["mat"] = mat; d["c"] = np.ones((len(d["v"]), 4))
    return d


def field(kind, H, rng, mess):
    def f(p, s, N):
        r = p - H.c; nr = norm(r); n = len(p)
        top = sm(r[:, 1], .015, .07)[:, None]; front = sm(r[:, 2], .0, .07)[:, None]
        side = np.sign(np.where(np.abs(r[:, 0]) < .003, rng.normal(size=n), r[:, 0]))[:, None]
        X, Y, Z = np.eye(3)
        if kind == "back":       # combed back, down at the sides and nape
            d = -Z * (1.3 * top + .6 * front + .35) + Y * front * .7 * (1 - s) - Y * (1 - top) * (.9 + .5 * s)
        elif kind == "fall":     # parted in the middle, hanging
            d = X * side * (1.3 * top + 1.2 * front) * (1 - s * .7) ** 2 - Z * (.35 + .3 * (r[:, 2:3] < 0)) * (1 - .5 * front) - Y * (.25 + 1.7 * s)
            d = d + X * np.clip(r[:, 0:1] / .06, -1, 1) * .55 * s * (r[:, 2:3] < .02)        # it hangs from where it grows, not all down one line at the nape
        elif kind == "side":     # parted on one side, over the brow
            d = X * (1.5 * top + .5 * front) * (1 - .6 * s) * np.where(r[:, 0:1] < -.030, -1, 1) - Y * (.2 + 1.3 * s) + Z * (.25 * front) - Z * .4 * (1 - front)
        elif kind == "crop":     # short and forward
            d = Y * front * (1.1 - .3 * s) + Z * top * .55 * (1 - front) - Y * (.9 * (1 - top)) * (1 - front) - Z * .35 * (1 - top) * (1 - front) + X * side * .12
        elif kind == "wild":     # stands off in all directions
            d = nr * (.9 - .7 * s) + X * side * .5 - Z * .3 - Y * (.1 + .9 * s)
        elif kind == "tied":     # drawn to a knot at the back
            k = np.array([0, H.c[1] + KNOT[H.tie][0], H.c[2] + KNOT[H.tie][1]])
            d = norm(k - p) + (Y * .25 * top + X * side * .12) * (1 - s)
        elif kind == "bangs":    # curtains that part over the brow and sweep to the temples
            d = X * side * (.75 - .25 * s) - Y * (.35 + 1.1 * s) + Z * (.55 - 1.0 * s)
        elif kind == "moustache":
            d = X * side * (.8 + .5 * s) - Y * (.9 - .1 * s) + Z * .1
        elif kind == "beard":
            d = -Y * 1.0 + Z * (.28 - .30 * s) - X * side * .30 * s * (np.abs(r[:, 0:1]) > .012)
        if kind in ("fall", "side", "back", "wild", "bangs"):       # below the skull "off the head" is sideways, hair hangs
            nr = norm(r * np.stack([np.ones(n), 1 - sm(-r[:, 1], .02, .07), np.ones(n)], 1))
        d = d - nr * (d * nr).sum(1, keepdims=True) * (.9 if kind not in ("wild", "beard") else .35)
        return norm(d + rng.normal(0, mess, d.shape) * (s > .25))
    return f


HAIR = {
    "Male": {
        "Rough": dict(f="back", L=.095, n=1500, mess=.10), "Cropped": dict(f="crop", L=.030, n=4200, mess=.10, w=.0062), "Long": dict(f="fall", L=.25, n=1200, mess=.08),
        "Swept": dict(f="side", L=.115, n=1500, mess=.08), "Wild": dict(f="wild", L=.12, n=1500, mess=.22), "Tied_Back": dict(f="tied", L=.16, n=1500, mess=.03, tie="low", tail=.13),
        "Topknot": dict(f="tied", L=.14, n=1500, mess=.03, tie="high", bun=.021), "Shaved": dict(shave=True), "Balding": dict(f="back", L=.055, n=1100, mess=.12, bald=True),
        "Half_Up": dict(parts=[dict(f="fall", L=.20, n=620, mess=.08, where="under"), dict(f="tied", L=.14, n=850, mess=.03, tie="back", bun=.018, where="crown")]),
    },
    "Female": {
        "Long": dict(f="fall", L=.42, n=1300, mess=.06), "Short": dict(f="fall", L=.135, n=1500, mess=.08), "Swept": dict(f="side", L=.17, n=1500, mess=.08),
        "Rough": dict(f="back", L=.10, n=1500, mess=.11), "Wild": dict(f="wild", L=.20, n=1500, mess=.20), "Tied_Back": dict(f="tied", L=.16, n=1600, mess=.03, tie="low", tail=.26),
        "Bun": dict(f="tied", L=.14, n=1600, mess=.03, tie="high", bun=.027), "Braid": dict(f="tied", L=.16, n=1600, mess=.03, tie="low", braid=.30), "Shaved": dict(shave=True),
        "Half_Up": dict(parts=[dict(f="fall", L=.27, n=700, mess=.07, where="under"), dict(f="tied", L=.14, n=850, mess=.03, tie="back", bun=.022, where="crown"), dict(f="bangs", L=.135, n=750, mess=.07, where="brow", w=.0085)]),
        "Curtain": dict(parts=[dict(f="fall", L=.34, n=850, mess=.06), dict(f="bangs", L=.125, n=750, mess=.07, where="brow", w=.0085)]),
        "Loose_Bun": dict(parts=[dict(f="tied", L=.16, n=1000, mess=.05, tie="low", bun=.030), dict(f="bangs", L=.15, n=600, mess=.10, where="brow", w=.0085)]),
    },
}
KNOT = {"low": (.012, -.112), "high": (.085, -.078), "back": (.052, -.108), None: (.085, -.078)}


def where(H, name):
    """Parts of the scalp, positive inside, for styles made of more than one kind of hair."""
    c = H.c; line = lambda p: c[1] + .012 + .35 * (p[:, 2] - c[2])         # from the temples back over the ears
    return {"under": lambda p: line(p) + .012 - p[:, 1], "crown": lambda p: p[:, 1] - line(p) + .006,
            "brow": lambda p: np.minimum(.030 - H.inside(p, "scalp"), np.minimum(p[:, 2] - c[2] - .030, p[:, 1] - H.eye[1] - .030))}[name]
BEARD = {"Full": dict(L=.036, n=2000), "Long": dict(L=.105, n=2000), "Short": dict(L=.012, n=3600, w=.0044), "Moustache": dict(L=.03, w=.009, n=800, only="lip"),
         "Goatee": dict(L=.045, n=700, only="chin"), "Braided": dict(L=.075, n=1300, braid=.10)}


def groom(H, S, rng, C=None):
    if "parts" in S:
        C = Cards()
        for part in S["parts"]: ms = groom(H, part, rng, C)
        return ms
    H.loose = C is not None and S["f"] == "fall"; share = .45 if C is not None else 1; C = C or Cards(); H.tie = S.get("tie")
    f = S["f"]; tied = f == "tied"
    knot = np.array([0, H.c[1] + KNOT[H.tie][0], H.c[2] + KNOT[H.tie][1]])
    ins = lambda p: H.inside(p, "scalp") if not S.get("bald") else np.minimum(H.inside(p, "scalp"), (H.c[1] + .040 - .55 * np.clip(p[:, 2] - H.c[2], 0, 1) - p[:, 1]))
    line = ins; low = H.eye[1] - .008
    ins = lambda p: np.where(p[:, 2] > H.c[2] + .016, np.minimum(line(p), (p[:, 1] - low) * .6), line(p)) + .0030 * fbm(p, 95, 3, 5) + .0016 * fbm(p, 420, 2, 6)      # no straight edge
    if S.get("where"):
        whole, zone = ins, where(H, S["where"]); ins = lambda p: np.where(zone(p) > 0, whole(p), -1)
    w = S.get("w", .0115)
    for li, (clr, frac) in enumerate(((.0015, .62), (.0045, .75), (.0085, .55))):
        if tied and li == 2:
            continue
        P, N, e = sample(H.h, ins, int(S["n"] * frac * 1.15), rng, .0003 + .001 * li)
        if True:
            keep = rng.random(len(e)) < np.clip(e / .008, .12, 1); P, N, e = P[keep], N[keep], e[keep]
        edge = np.clip(e / .016, 0, 1)
        r = P - H.c; top = sm(r[:, 1], 0, .06)
        L = S["L"] * rng.uniform(.78, 1.12, len(P)) * (1 + .12 * li)
        if tied:
            L = np.linalg.norm(P - knot, axis=1) * 1.12
        elif f == "fall":
            L *= .82 + .18 * top
        else:
            L *= (.50 + .50 * top)
        L *= .55 + .45 * edge if not tied else 1
        steps = 5 if S["L"] < .05 else (10 if S["L"] < .15 else 14)
        G = comb(H, P, N, field(f, H, rng, S["mess"] * (1 + .6 * li)), L, steps, rng.uniform(.001, .0025, len(P)) + clr, .55, .3 if f == "wild" else .10, .75 - .2 * li if f != "wild" else .15)
        if tied:
            t = np.linspace(0, 1, steps)[None, :, None] ** 4
            G = G * (1 - t) + (knot + rng.normal(0, .006, (len(P), 1, 3))) * t
        if f != "wild" and not tied:      # no strand stands off by itself
            near = H.tree.query(G.reshape(-1, 3))[0].reshape(G.shape[:2])
            keep = (near * (G[..., 1] > H.c[1] - .10)).max(1) < .045; G, edge, P = G[keep], edge[keep], P[keep]
        ww = w * rng.uniform(.7, 1.25, len(P)) * (.20 + .80 * edge) * (1.55 if li == 0 else 1.08)
        C.strips(G, ww, ww * .75, np.where(edge < .9, rng.integers(0, 3, len(P)), 3 if li == 0 else rng.integers(0, 4, len(P))), H.c, rng, .08, v0=np.where(edge < .9, .0, .075 if S["L"] > .13 else .05)[:, None], shade=((.40, .62), (.50, .85), (.60, 1.1))[li])
    P, N, e = sample(H.h, ins, int(S["n"] * (.13 if not tied else .06)), rng, .001)     # flyaways
    G = comb(H, P, N, field("wild" if tied else f, H, rng, S["mess"] * 3 + .08), min(S["L"], .20) * (rng.uniform(.6, 1.1, len(P)) if not tied else rng.uniform(.15, .4, len(P))), 9, rng.uniform(.008, .015, len(P)), .5, .15, .2)
    if f != "wild":      # none that stands off by itself
        G = G[(H.tree.query(G.reshape(-1, 3))[0].reshape(G.shape[:2]).max(1) < .040)]
    C.strips(G, .0045, .003, 0, H.c, rng, .3)
    P, N, e = sample(H.h, lambda p: np.where(ins(p) < .016, ins(p), -1), int(2400 * share), rng, -.0022)     # fine hairs soften the hairline
    G = comb(H, P, N, field(f, H, rng, S["mess"] + .10), np.minimum(S["L"], .045) * rng.uniform(.3, 1.0, len(P)) * (.40 + 40 * np.clip(e, 0, .015)), 6, rng.uniform(.0006, .0016, len(P)), .5, .12, .6)
    C.strips(G, .0034, .0018, rng.integers(0, 3, len(P)), H.c, rng, .10, v0=.0, shade=(.50, .80))
    if tied:
        k = knot.copy(); q = H.h["v"]; q = q[(np.abs(q[:, 0]) < .02) & (np.abs(q[:, 1] - k[1]) < .012) & (q[:, 2] < H.c[2])]
        if H.tie != "high" and len(q): k[2] = q[:, 2].min() - .010         # on the skull, wherever that is
        C.rope([k + [0, 0, .012], k, k + [0, -.002, -.008]], [.012, .015, .011], 40, rng, .012, .2)
        if S.get("bun"):
            b = S["bun"]; a = np.linspace(0, 2 * np.pi * 1.9, 26); up = norm(np.array([0, .75, -.65]) if H.tie == "high" else np.array([0, 0, -1.0]))
            e1 = np.array([1.0, 0, 0]); e2 = np.cross(up, e1)
            pth = [k + up * (b * (.55 if H.tie == "high" else .30) + .010 * i / 25) + (e1 * np.cos(x) + e2 * np.sin(x)) * b * (.85 - .45 * i / 25) for i, x in enumerate(a)]
            C.rope(pth, [b * .5, b * .55, b * .5, b * .4], 110, rng, .011, 1.0, 1, .002, 26)
        tail = S.get("tail") or S.get("braid")
        if tail:
            pth = [k + [0, 0, -.004]]
            for i in range(1, 10):
                q = pth[-1] + norm(np.array([0, -1.0, -.75 * max(0, 1 - i / 2.5)])) * tail / 9
                q = H.push(q[None], np.array([.016]), np.array([.8]))[0]; pth.append(q)
            if S.get("braid"):
                C.braid(pth, [.015, .016, .012, .008], 170, rng, 7)
            else:
                C.rope(pth, [.010, .019, .020, .010], 130, rng, .012, .15, .8, .010)
    ms = [cap(H, "scalp", .004, "HairCap", .024)]
    if S.get("bald"):
        d = ms[0]; k = ins(d["v"]); d["uv"][:, 1] = np.minimum(d["uv"][:, 1], np.clip((k + .010) / .022, 0, 1) * .97 + .01)
    return ms + [C.mesh(H, "Hair")]


def beard(H, S, rng):
    C = Cards(); c = np.array([0, H.eye[1] - .055, H.eye[2] - .055])
    mo = np.array([0, H.eye[1] - .070, 0]); lipy = H.lip
    def ins(p):
        e = H.inside(p, "beard") + .0026 * fbm(p, 110, 3, 5) + .0012 * fbm(p, 450, 2, 6)
        x = np.abs(p[:, 0])
        y, front = p[:, 1] - lipy, np.where(p[:, 2] > H.eye[2] - .035, 0, -1)
        e = np.where((x < .024) & (y > 0), np.minimum(e, .0155 - .1 * x - y), e)                          # not up the nose
        e = np.maximum(e, np.minimum(np.minimum(y + .004 + .35 * x, .0150 - .20 * x - y), .042 - x) * 1.3 + front)     # moustache, down round the mouth
        e = np.maximum(e, np.minimum(np.minimum(-.014 - y, .034 - x), y + .06) + front)                   # chin
        e = np.minimum(e, (np.hypot(x / .031, (y + .0075) / .0085) - 1) * .012 + (p[:, 2] < H.eye[2] - .02))     # nor on the lips
        e = np.minimum(e, .046 - y)            # no whiskers up to the temples
        if S.get("only") == "lip":
            e = np.minimum(e, np.minimum(np.minimum(p[:, 1] - lipy - .002, .034 - x), lipy + .0145 - .18 * x - p[:, 1]))
        elif S.get("only") == "chin":
            e = np.minimum(e, np.minimum(.030 - x, lipy + .02 - p[:, 1] + .004))
        return e
    w = S.get("w", .0115)
    for li, (clr, frac) in enumerate(((.0008, .8), (.004, .7), (.008, .45))):
        P, N, e = sample(H.h, ins, int(S["n"] * frac), rng, .0004 + .0015 * li)
        if S.get("only") != "chin":      # the moustache is small: give it hairs of its own
            P2, N2, e2 = sample(H.h, lambda p: np.where((p[:, 1] > lipy) & (np.abs(p[:, 0]) < .036), ins(p), -1), int(700 * frac), rng, .0004)
            P, N, e = np.r_[P, P2], np.r_[N, N2], np.r_[e, e2 * 2.2]
        keep = rng.random(len(e)) < np.clip(e / .007, 0, 1) ** 1.5       # thins out towards its edge
        P, N, e = P[keep], N[keep], e[keep]
        edge = np.clip(e / .012, 0, 1); x = np.abs(P[:, 0])
        lip = (P[:, 1] > lipy) & (x < .036) & (P[:, 2] > H.eye[2] - .03)
        chin = np.clip(1 - x / .085, .30 if S["L"] > .02 else .6, 1) * np.clip((lipy + .045 - P[:, 1]) / .06, .25, 1)
        for q, k in ((lip, "moustache"), (~lip, "beard")):
            if q.sum() < 3:
                continue
            L = np.where(lip, min(.014, S["L"]), S["L"] * chin * 1.2)[q] * rng.uniform(.75, 1.15, q.sum()) * (.5 + .5 * edge[q]) * (1 + .1 * li)
            G = comb(H, P[q], N[q], field(k, H, rng, .07 + .07 * li), L, 6 if S["L"] < .06 else 9, rng.uniform(.0008, .002, q.sum()) + clr, .5, .45, .12)
            ww = (w * (.6 if k == "moustache" else 1)) * rng.uniform(.7, 1.25, q.sum()) * (.35 + .65 * edge[q])
            C.strips(G, ww, ww * .6, np.where((edge[q] < .9) | (k == "moustache"), rng.integers(0, 3, q.sum()), 3 if li == 0 else rng.integers(0, 4, q.sum())), c, rng, .12, shade=((.40, .65), (.50, .85), (.60, 1.1))[li])
    P, N, e = sample(H.h, lambda p: np.where(ins(p) < .012, ins(p), -1), 1100 if S.get("only") is None else 600, rng, -.0016)
    keep = rng.random(len(e)) < .30 + 75 * np.clip(e, 0, .01); P, N, e = P[keep], N[keep], e[keep]
    for q, k in (((P[:, 1] > lipy) & (np.abs(P[:, 0]) < .036), "moustache"), (~((P[:, 1] > lipy) & (np.abs(P[:, 0]) < .036)), "beard")):
        if q.sum() > 3:
            G = comb(H, P[q], N[q], field(k, H, rng, .16), rng.uniform(.004, .009, q.sum()) * (.7 + 60 * np.clip(e[q], 0, .012)), 5, rng.uniform(.0003, .001, q.sum()), .5, .25, .3)
            C.strips(G, .0042, .0026, rng.integers(0, 3, q.sum()), c, rng, .12, v0=.07, shade=(.55, .85))
    if S.get("braid"):
        ch = H.chin
        C.braid([ch + [0, -.018, -.004], ch + [0, -.05, .004], ch + [0, -.09, .002], ch + [0, -.125, -.006]], [.013, .013, .009, .006], 120, rng, 4)
    d = cap(H, "beard", .006, "HairCap", .010, .0007)
    k = ins(d["v"])
    d["uv"][:, 1] = np.minimum(d["uv"][:, 1], np.clip((k + .004) / .012, 0, 1) * .97 + .01)
    return [d, C.mesh(H, "Hair")]


def write(H, ms, path):
    out = H.rig.start(); ibm = H.rig.binds()
    keep = {"Head", "Spine2"}
    for d in ms:
        if d["mat"] == "HairCap":
            d["j"] = np.zeros_like(d["j"]); d["j"][:, 0] = H.rig.index["Head"]; d["w"] = np.tile([1., 0, 0, 0], (len(d["v"]), 1))
        d.setdefault("keys", {})
    out.mesh("Hair", ms, ibm)
    out.save(path)


if __name__ == "__main__":
    only = sys.argv[1:]
    for sex in ("Male", "Female"):
        H = Head(sex)
        v = H.v; mid = (np.abs(v[:, 0]) < .006) & (v[:, 2] > H.eye[2])
        a = mid & (v[:, 1] < H.eye[1] - .01) & (v[:, 1] > H.eye[1] - .055); nose = v[a][np.argmax(v[a][:, 2])]
        H.lip = nose[1] - .030
        b = mid & (v[:, 1] < H.lip - .02) & (v[:, 1] > H.lip - .05); H.chin = v[b][np.argmax(v[b][:, 2])] * [0, 1, 1]
        for nm, S in HAIR[sex].items():
            if only and nm not in only:
                continue
            ms = [cap(H, "scalp", .006, "HairCap")] if S.get("shave") else groom(H, S, np.random.default_rng(7))
            write(H, ms, "%s/Hair_%s_%s.glb" % (OUT, sex, nm)); print(sex, nm, sum(len(m["f"]) for m in ms))
        if sex == "Male":
            for nm, S in BEARD.items():
                if only and nm not in only:
                    continue
                ms = beard(H, S, np.random.default_rng(9))
                write(H, ms, "%s/Beard_Male_%s.glb" % (OUT, nm)); print("beard", nm, sum(len(m["f"]) for m in ms))
