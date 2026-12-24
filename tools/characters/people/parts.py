"""What grows on the other ancestries: horns, ears, tusks, crests, wings, shells, tails, fur.
Parts_{Ancestry}_{Sex}.glb, made on that ancestry's own head."""
import sys
import numpy as np
from scipy.spatial import cKDTree
import mesh as M, heads, races, hair
from body import load, cut, OUT
from shapes import *
from noise3 import fbm

sm = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))


class Build:
    def __init__(self, sex, race):
        g, rig, ms = load(sex)
        self.rig, self.sex, self.race = rig, sex, race
        whole, kind = cut(ms["body"], rig)
        self.body = whole
        h = M.compact(whole, np.isin(kind, ["Head", "Neck"]))
        F = heads.Face(h["v"], h["n"], ms["eyes"]["v"], sex)
        F.sliders = heads.face_keys(F)
        rim = np.clip((F.v[:, 1] - F.v[:, 1].min() - .012) / .05, 0, 1)[:, None]
        dv = races.shape(race, F) + F.sliders["Eyes_Large"] * races.EYES.get(race, -.55)
        dv, eo = heads.settle(F, dv * rim)
        self.h = dict(h, v=h["v"] + dv); self.h["n"] = M.normals(self.h["v"], h["f"])
        self.old = F
        ev = ms["eyes"]["v"] + eo
        self.F = heads.Face(self.h["v"], self.h["n"], ev, sex)
        self.eye = self.F.eye; self.tree = cKDTree(self.h["v"])
        self.out = []
        self.rng = np.random.default_rng(11)

    def on(self, x, y, z, off=0.0):
        """The skin nearest to a point, and which way it faces."""
        i = self.tree.query([x, y, z], 6)[1]
        n = norm(self.h["n"][i].mean(0)); return self.h["v"][i].mean(0) + n * off, n

    def ray(self, d, off=0.0):
        """Skin of the skull in direction d from its middle."""
        c = np.array([0, self.eye[1] + .018, self.eye[2] - .085]); d = norm(np.asarray(d, float))
        q = self.h["v"] - c; k = np.argsort(-(norm(q) @ d))[:4]
        n = norm(self.h["n"][k].mean(0)); return self.h["v"][k].mean(0) + n * off, n

    def add(self, ds, bone="Head", both=False, w=None):
        for d in ds if isinstance(ds, list) else [ds]:
            for e in (d, mirror(d)) if both else (d,):
                n = len(e["v"])
                if w is None:
                    e["j"] = np.zeros((n, 4), int); e["j"][:, 0] = self.rig.index[bone]; e["w"] = np.tile([1., 0, 0, 0], (n, 1))
                else:
                    e["j"], e["w"] = w(e["v"])
                e.setdefault("c", np.ones((n, 4))); e["keys"] = {}
                self.out.append(e)

    # ---------------- shared pieces
    def horn(self, at, path, r, mat="Horn", ridges=0, seg=14, both=True, depth=.14, twist=0.0):
        p, _ = self.ray(at) if len(at) == 3 else at
        pts = spline(np.asarray(path) + p, 34)
        b = (lambda t, a: 1 - depth * (np.sin(t * ridges * 2 * np.pi + twist * a) * .5 + .5) ** 2 * (1 - t * .7)) if ridges else None
        self.add(tube(pts, r, mat, seg, .07, bump=b), both=both)

    def tail(self, r, mat, path=None, tip=None, n=40, tuft=None, **k):
        """Along the five tail bones and on past them."""
        b = np.array([self.rig.rest["Tail%d" % (i + 1)][:3, 3] for i in range(5)])
        end = b[-1] + np.array([0, -.10, -.09])
        pts = spline(np.r_[b[:1] + [0, .01, .05], b, [end]] if path is None else path(b), n)
        def w(v):
            t = np.argmin(np.linalg.norm(v[:, None] - pts[None], axis=2), 1) / (n - 1)
            x = np.clip(t * 6 - 1, 0, 4 - 1e-6); i = x.astype(int); u = x - i
            j = np.zeros((len(v), 4), int); ww = np.zeros((len(v), 4))
            j[:, 0] = [self.rig.index["Tail%d" % (a + 1)] for a in i]; j[:, 1] = [self.rig.index["Tail%d" % (a + 2)] for a in i]
            ww[:, 0] = 1 - u; ww[:, 1] = u
            return j, ww
        self.w_tail = w
        self.add(tube(pts, r, mat, 14, .10, up=np.array([1.0, 0, 0]), **k), w=w)
        return pts, w

    def cards(self, C, mat, bone="Head", w=None):
        v = np.concatenate(C.V)
        self.add(dict(v=v, n=norm(np.concatenate(C.N)), uv=np.concatenate(C.U), f=np.concatenate(C.F), mat=mat,
                      c=np.c_[np.clip(np.concatenate(C.C), 0, 1), np.ones(len(v))]), bone, w=w)

    def fur_tail(self, pts, w, r, L, n, mat="Fur"):
        C = hair.Cards(); rng = self.rng; k = len(pts)
        t = rng.random(n); i = np.clip((t * (k - 1)).astype(int), 0, k - 2); tg = norm(pts[i + 1] - pts[i])
        a = rng.random(n) * 2 * np.pi; x = np.array([1.0, 0, 0]); y = norm(np.cross(tg, x)); o = np.cos(a)[:, None] * x + np.sin(a)[:, None] * y
        rr = np.interp(t, np.linspace(0, 1, len(r)), r)[:, None]; ll = np.interp(t, np.linspace(0, 1, len(L)), L)[:, None] * rng.uniform(.7, 1.2, (n, 1))
        p0 = pts[i] + o * rr * .9; s = np.linspace(0, 1, 5)[None, :, None]
        G = p0[:, None] + (tg * ll)[:, None] * s + (o * ll * .38)[:, None] * s * (1 - .45 * s) + np.array([0, -.010, 0]) * s ** 2
        C.strips(G, .010, .006, np.where(rng.random(n) < .5, 3, rng.integers(0, 3, n)), None, rng, .2, .04, np.repeat(o[:, None], 5, 1), (.45, 1.0))
        self.cards(C, mat, w=w)

    def fur(self, length, n=3600, w=.0050, mess=.13, down=1.0, lift=.25, mat="Fur", layers=((.0005, 1.0), (.003, .7))):
        """Short hair all over the head, as long as length(points) says (0: none)."""
        H = hair.Head.__new__(hair.Head)
        H.rig, H.sex, H.eye = self.rig, self.sex, self.eye; H.c = np.array([0, -9.0, 0])
        fine = M.subdivide(self.h, len(self.rig.names)); H.v, H.n = fine["v"], fine["n"]; H.tree = cKDTree(H.v); H.h = self.h
        c = np.array([0, self.eye[1] - .004, self.eye[2] + .02])      # the middle of the face, where the lie of the fur starts
        C = hair.Cards()
        for li, (clr, frac) in enumerate(layers):
            P, N, L = hair.sample(self.h, length, int(n * frac), self.rng, .0022)
            def field(p, s, _):
                r = p - c; d = norm(r * [1, .8, .8]) + np.array([0, -.75 * down, -.55]) * (.55 + .45 * s)
                q = self.h["n"][self.tree.query(p)[1]]
                d = d - q * (d * q).sum(1, keepdims=True) * .85
                return norm(d + self.rng.normal(0, mess, d.shape))
            G = hair.comb(H, P, N, field, L * self.rng.uniform(.75, 1.2, len(P)), 5, clr + self.rng.uniform(.0004, .0014, len(P)), .5, lift, .1)
            ww = np.minimum(w, .30 * L + .0012) * self.rng.uniform(.75, 1.25, len(P))
            C.strips(G, ww, ww * .6, np.where(self.rng.random(len(P)) < (.75 if li == 0 else .3), 3, self.rng.integers(0, 3, len(P))), c, self.rng, .15, .06, None, ((.82, 1.0), (.88, 1.08))[li])
        self.cards(C, mat)

    def bare(self, p, eye=.021, nose=(.016, .013, .022), mouth=(.026, .009, .03)):
        """How far from the parts of a face without fur (0 on them)."""
        F = self.F; q = np.c_[np.abs(p[:, 0]), p[:, 1:]]
        e = np.linalg.norm((q - F.eye) / [1.15, .85, 1.6], axis=1) / eye
        a = np.linalg.norm((q - self.nose) / nose, axis=1); b = np.linalg.norm((q - self.lips) / mouth, axis=1)
        return np.clip(np.minimum(np.minimum(e, a), b) - 1, 0, 1)

    @property
    def nose(self):
        return self.moved(self.old.nose)

    @property
    def lips(self):
        return self.moved(self.old.mouth)

    def moved(self, p):
        i = cKDTree(self.old.v).query(p, 5)[1]
        return p + (self.h["v"][i] - self.old.v[i]).mean(0) * [0, 1, 1]

    def wing(self, side_bone, feathers, mat, root, out, scale):
        """Folded wings: rows of feathers fanned from the shoulder down the back."""
        rng = self.rng
        for row, (n, L, w, lift, a0, a1) in enumerate(feathers):
            for i in range(n):
                t = i / (n - 1)
                a = a0 + (a1 - a0) * t
                s = np.asarray(root) + np.asarray(out) * t * scale + np.array([0, -.03 * t, 0])
                d = np.array([np.sin(a), -np.cos(a), -.16 + .10 * t])
                ln = L * (.72 + .5 * np.sin(np.pi * min(1, .25 + .75 * (1 - t)))) * rng.uniform(.93, 1.05) * scale
                b = s + np.array([0, 0, -lift]) + rng.normal(0, .002, 3)
                self.add(leaf(b, b + norm(d) * ln, np.cross(norm(d), [0, .15, -1.0]), [0, .15, -1.0], lambda x: w * scale * (np.sin(np.pi * min(1, x * .86 + .14)) ** .45) * (1 if x < .8 else 1.0 - .55 * ((x - .8) / .2) ** 2), mat,
                              .22, -.03 * ln, 8, 3, .0012), side_bone, True)

    def save(self):
        o = self.rig.start(); by = {}
        for d in self.out:
            by.setdefault(d["mat"], []).append(d)
        o.mesh("Parts", [M.join([dict(e) for e in v]) | {"c": np.concatenate([e["c"] for e in v]), "keys": {}} for v in by.values()], self.rig.binds())
        o.save("%s/Parts_%s_%s.glb" % (OUT, self.race, self.sex))
        print(self.race, self.sex, {k: sum(len(e["f"]) for e in v) for k, v in by.items()}, flush=True)


def ear(b, at, dirv, L, w, mat="Fur", inner="Flesh", cup=.5, face=(.35, .1, 1.0), curl=0.0, pointed=1.0):
    p, n = b.ray(at, -.004)
    d = norm(np.asarray(dirv, float)); f = norm(np.asarray(face, float)); f = norm(f - d * (f @ d))
    b.add(leaf(p, p + d * L, np.cross(d, f), f, lambda t: w * (np.sin(np.pi * (.16 + .84 * t) ** .8) ** .7 if pointed else np.sin(np.pi * (.12 + .86 * t)) ** .5), "Hide" if mat == "Fur" else mat, cup, curl, 14, 11, .004, .05, inner), both=True)
    if mat == "Fur":      # furred back and rim
        C = hair.Cards(); rng = b.rng; m = 420
        t = rng.random(m) ** .8; s = rng.uniform(-1, 1, m)
        W = np.array([w * np.sin(np.pi * (.16 + .84 * x) ** .8) ** .7 for x in t])[:, None]; side = np.cross(d, f)
        q = p + d * L * t[:, None] + side * s[:, None] * W + f * (cup * s ** 2 * W[:, 0] + curl * t ** 2)[:, None] - f * .003
        g = norm(d * .9 + side * s[:, None] * .55 - f * .35 + rng.normal(0, .12, (m, 3)))
        G = q[:, None] + g[:, None] * (np.linspace(0, 1, 4)[None, :, None]) * (L * .17 + .004) * rng.uniform(.7, 1.3, (m, 1, 1))
        C.strips(G, .0058, .003, rng.integers(0, 4, m), None, rng, .2, .05, np.repeat(np.broadcast_to(-f, (m, 3))[:, None], 4, 1), (.5, 1.0))
        k = np.arange(180); G2 = p + d * L * (.08 + .5 * rng.random((180, 1))) + side * rng.uniform(-.8, .8, (180, 1)) * w * .8 + f * .002     # tufts inside
        G2 = G2[:, None] + (norm(d * .8 + f * .55 + rng.normal(0, .18, (180, 3))))[:, None] * np.linspace(0, 1, 4)[None, :, None] * L * .32
        C.strips(G2, .0045, .002, rng.integers(0, 3, 180), None, rng, .3, .05, np.repeat(np.broadcast_to(f, (180, 3))[:, None], 4, 1), (.7, 1.2))
        v = [x.copy() for x in C.V]
        b.cards(C, "Fur")
        e = b.out[-1]; b.out.append(dict(mirror(e)))


# ------------------------------------------------------------------ the ancestries
def katari(b):
    F = b.F
    def length(p):
        k = b.bare(p); r = p - F.eye * [0, 1, 1]
        cheek = np.exp(-((np.abs(p[:, 0]) - .060) / .022) ** 2 - ((p[:, 1] - F.eye[1] + .055) / .032) ** 2)
        neck = sm(-(r[:, 1]), .06, .11)
        return k * (.0058 + .026 * cheek + .030 * neck + .007 * sm(-r[:, 2], .06, .12)) * (p[:, 1] > F.v[:, 1].min() + .018)
    b.fur(length, 5200)
    ear(b, (.50, .80, -.02), (.42, 1.0, -.06), .074, .031, cup=.62, face=(.42, .05, 1.0))
    C = hair.Cards(); n = 14; G = []
    for s in (1, -1):
        for i in range(n):
            q = b.lips + [s * .017, .008 + .0035 * (i % 4), -.002]; d = norm([s * 1.0, .10 - .10 * (i % 4), .10 - .03 * i / n]); L = b.rng.uniform(.05, .085)
            G.append([q + d * L * t + np.array([0, -.016 * t * t, -.012 * t * t]) for t in np.linspace(0, 1, 6)])
    C.strips(np.array(G), .0006, .0002, 3, None, b.rng, .1, .3, np.tile([0, .3, 1.0], (2 * n, 6, 1)), (1.4, 1.4)); b.cards(C, "Whisker")
    pts, w = b.tail([.017, .016, .014, .012, .008], "Hide", lambda q: np.r_[q[:1] + [0, .01, .05], q[:3], q[3:4] + [0, .01, -.05], q[4:5] + [0, .10, -.09], q[4:5] + [.02, .22, -.10]])
    b.fur_tail(pts, w, [.017, .016, .014, .012, .009], [.026, .028, .03, .03, .026], 1500)


def simiah(b):
    F = b.F
    def length(p):
        y = p[:, 1] - F.eye[1]; x = np.abs(p[:, 0]); z = p[:, 2] - F.eye[2]
        mask = np.linalg.norm(np.c_[x / .056, (y + .022) / .062, (z - .02) / .055], axis=1)     # the bare face
        k = np.clip((mask - 1) * 3, 0, 1) * (1 - F.ear(.006)[:, 0][b.tree.query(p)[1]])
        return k * (.012 + .016 * sm(y, .04, .10) + .026 * np.exp(-((y + .05) / .04) ** 2) * (x > .045) + .02 * sm(-y, .07, .12)) * (p[:, 1] > F.v[:, 1].min() + .018)
    b.fur(length, 4800, .0075, .16)
    pts, w = b.tail([.015, .014, .012, .010, .007], "Hide", lambda q: np.r_[q[:1] + [0, .01, .05], q[:4], q[4:5] + [0, .03, -.05], q[4:5] + [.0, .13, -.10], q[4:5] + [.0, .20, -.04]])
    b.fur_tail(pts, w, [.015, .014, .012, .010, .008], [.018, .02, .02, .018, .014], 1200)


def firbolg(b):
    F = b.F
    def length(p):
        y = p[:, 1] - F.eye[1]; x = np.abs(p[:, 0])
        k = b.bare(p, .020, (.028, .020, .03), (.034, .010, .03))
        return k * (.0060 + .010 * sm(x, .045, .07) + .036 * sm(-y, .055, .11) + .012 * sm(y, .04, .09)) * (p[:, 1] > F.v[:, 1].min() + .018)
    b.fur(length, 5000, .0068, .12)
    ear(b, (1.0, .28, -.10), (1.0, -.22, -.12), .125, .034, cup=.75, face=(.15, .25, 1.0), curl=.018)
    b.horn((.72, .74, .02), [[0, 0, 0], [.045, .018, .004], [.075, .055, .016], [.072, .100, .030]], [.0185, .0165, .012, .003], ridges=9, depth=.10)
    pts, w = b.tail([.013, .011, .009, .007, .005], "Hide")
    b.fur_tail(pts, w, [.013, .011, .009, .007, .007], [.012, .012, .014, .05, .09], 900)


def faun(b):
    ear(b, (1.0, .26, -.12), (1.0, .10, -.22), .092, .024, cup=.75, face=(.25, .2, 1.0), curl=.008)
    if b.sex == "Male":
        a = np.linspace(0, 1, 9); th = a * 4.6
        path = np.stack([.012 + .040 * a + .010 * np.sin(th), .026 * np.sin(th * .9 + .3) + .012, -.045 * (1 - np.cos(th)) * .9], 1); path -= path[0]
        b.horn((.40, .86, .22), path, [.0195, .0185, .015, .010, .0035], ridges=17, depth=.20)
    else:
        b.horn((.34, .88, .26), [[0, 0, 0], [.010, .038, -.010], [.022, .070, -.036], [.036, .088, -.072]], [.0135, .012, .008, .002], ridges=11, depth=.18)
    pts, w = b.tail([.012, .014, .010], "Hide", lambda q: np.r_[q[:1] + [0, .01, .05], q[:1], q[:1] + [0, .0, -.05], q[:1] + [0, -.05, -.10]], n=16)
    b.fur_tail(pts, w, [.012, .014, .012], [.03, .045, .055], 420)


def infernis(b):
    k = 1.0 if b.sex == "Male" else .82
    b.horn((.42, .84, .30), np.array([[0, 0, 0], [.022, .045, .010], [.052, .085, -.020], [.062, .125, -.070], [.050, .150, -.105]]) * k, [.0190 * k, .0175 * k, .014 * k, .009 * k, .002], "HornDark", 13, depth=.16, twist=1)
    for i, z in enumerate((.62, .50, .36)):
        b.horn((.28 + .09 * i, .74, z + .12), np.array([[0, 0, 0], [.003, .008, .004], [.006, .016, .002]]) * (1.0 - .15 * i), [.0050, .0036, .0008], "HornDark")
    pts, w = b.tail([.020, .016, .012, .009, .006, .004], "Hide")
    e = pts[-1]; d = norm(pts[-1] - pts[-3])
    b.add(leaf(e - d * .012, e + d * .085, [1, 0, 0], [0, .8, -.6], lambda t: .034 * (np.sin(np.pi * min(1, t * 1.15 + .02)) ** .8 if t < .85 else (1 - t) / .15 * .30), "Hide", .15, 0, 10, 7, .010), w=w)


def drakona(b):
    F = b.F
    b.horn((.52, .74, -.30), [[0, 0, 0], [.022, .022, -.040], [.036, .030, -.095], [.030, .058, -.150]], [.0215, .019, .013, .002], ridges=12, depth=.16)
    b.horn((.86, .30, -.32), [[0, 0, 0], [.022, .004, -.024], [.032, .012, -.062]], [.0125, .009, .0015], ridges=6)
    b.horn((.95, -.18, -.10), [[0, 0, 0], [.016, -.004, -.018], [.022, -.002, -.044]], [.0095, .007, .001], ridges=4)
    for i in range(8):        # a crest down the skull and neck
        a = .30 + i * .245
        p, n = b.ray((0, np.cos(a), .75 * -np.sin(a) + .16)) if i < 6 else b.on(0, b.eye[1] - .03 - .034 * (i - 5), b.eye[2] - .20)
        L = .034 * np.sin(np.pi * (i + 1.6) / 10)
        b.add(tube(spline([p - n * .006, p + n * L * .6 + [0, 0, -.004], p + n * L + [0, .002, -.020]], 8), [.0085, .006, .001], "Horn", 8, .07, flat=1.9, up=np.array([1.0, 0, 0])))
    for i in range(5):        # brow scales
        p, n = b.on(.014 + .0095 * i, b.eye[1] + .022 + .003 * i - .0012 * i * i, b.eye[2] + .025)
        b.horn((p, n), [[0, 0, -.003], n * .009 + [0, .002, -.003], n * .013 + [.002, .008, -.010]], [.0055, .0042, .0006], "Horn", seg=8)
    pts, w = b.tail([.052, .050, .040, .030, .020, .009, .002], "ScaleTile", n=56, bump=lambda t, a: 1 + .05 * np.cos(a * 2))
    for i in range(15):
        t = .10 + .78 * i / 14; q = pts[int(t * 55)]; d = norm(pts[int(t * 55) + 1] - q); u = norm(np.cross([1.0, 0, 0], d)); u = u if u[2] < 0 or u[1] > 0 else -u
        r = np.interp(t, np.linspace(0, 1, 7), [.052, .050, .040, .030, .020, .009, .002]); L = .040 * (1 - .6 * t)
        b.add(tube(spline([q + u * (r - .006), q + u * (r + L * .6) + d * L * .3, q + u * (r + L * .8) + d * L], 7), [.0095 * (1 - .5 * t), .006 * (1 - .5 * t), .0008], "Horn", 8, .07, flat=2.0, up=np.array([1.0, 0, 0])), w=w)


def orc(b):
    s = 1.0 if b.sex == "Male" else .70
    p = b.lips + np.array([.0195, -.0065, -.0045])
    b.horn((p, None), np.array([[0, -.004, -.004], [.002, .006, .004], [.004, .018, .0055], [.003, .030, .001]]) * s, [.0056 * s, .0054 * s, .0042 * s, .0009], "Tusk", seg=12)


def goblin(b):      # iron rings through the ears
    i = np.argmax(b.h["v"][:, 0]); t = b.h["v"][i]; r0 = np.array([.078, b.F.ear0[1] + .006, b.F.ear0[2] - .004])
    for k in (.36, .47):
        c = r0 * (1 - k) + t * k + np.array([0, -.012 - .01 * (1 - k), 0]); a = np.linspace(0, 2 * np.pi, 22); R = .0088
        b.add(tube(c + np.stack([a * 0, np.cos(a) * R, np.sin(a) * R], 1), [.0013, .0013], "Iron", 8), both=k < .4)


def galapa(b):
    rig = b.rig; q = rig.pack
    top, low = q["neck_01"][1, 3] - .005, q["pelvis"][1, 3] - .04
    c = np.array([0, (top + low) / 2, q["spine_02"][2, 3] - .055]); H = (top - low) / 2 * 1.16; W = .232 if b.sex == "Male" else .205; D = .165
    a = np.linspace(0, np.pi / 2, 24)[:, None]; t = np.linspace(0, 2 * np.pi, 61)[None]
    def pt(a, t, k=1.0):
        r = np.sin(a) ** .85; bulge = np.cos(a) ** .9
        return np.stack([r * np.cos(t) * W, r * np.sin(t) * H, -bulge * D * k - .012 * 0 + 0 * t], -1)
    V = pt(a, t)
    # scutes: a row of big plates down the middle, more on the sides, a rim of small ones
    P = V[..., :2] / [W, H]
    ctr = [(0, y) for y in (-.72, -.36, 0, .36, .72)] + [(s * .50, y) for s in (1, -1) for y in (-.56, -.19, .19, .56)] + [(np.cos(x) * .97, np.sin(x) * .97) for x in np.linspace(0, 2 * np.pi, 23)[:-1]]
    ctr = np.array(ctr); d = np.linalg.norm(P[..., None, :] - ctr, axis=-1) + np.r_[np.zeros(13), np.full(22, .05)]
    s = np.sort(d, -1); edge = sm(s[..., 1] - s[..., 0], 0, .11); peak = np.clip(1 - s[..., 0] / .28, 0, 1)
    nn = norm(V / [W * W, H * H, D * D]); nn[..., 2] = -np.abs(nn[..., 2])
    rings = .5 + .5 * np.sin(s[..., 0] * 70)
    V = V + nn * (.016 * edge + .016 * peak ** 1.4 + .0022 * rings * edge)[..., None]
    uv = np.stack([P[..., 0] * 1.5, P[..., 1] * 2], -1)
    d = grid(V + c, uv, "Shell"); g = np.clip(.42 + .58 * edge.reshape(-1) + .10 * peak.reshape(-1), 0, 1); d["c"] = np.c_[g, g, g, np.ones(len(g))]
    if d["n"][:, 2].mean() > 0:
        d["f"] = d["f"][:, ::-1]; d["n"] = -d["n"]
    def w(v):
        y = np.clip((v[:, 1] - q["spine_01"][1, 3]) / (q["spine_03"][1, 3] - q["spine_01"][1, 3]), 0, 1)
        j = np.zeros((len(v), 4), int); ww = np.zeros((len(v), 4)); j[:, 0], j[:, 1] = rig.index["Spine2"], rig.index["Spine1"]; ww[:, 0] = .5 + .5 * y; ww[:, 1] = .5 - .5 * y
        return j, ww
    b.add(d, w=w)
    rim = pt(np.pi / 2, t[0]) + c; rim[:, 2] += .004
    b.add(tube(rim, [.020, .020], "Shell", 10, .12, flat=.75), w=w)
    a2 = np.linspace(0, 1, 8)[:, None]; inn = np.stack([a2 * np.cos(t) * W, a2 * np.sin(t) * H, a2 * 0 * t + .004], -1) + c
    under = grid(inn, np.stack([inn[..., 0], inn[..., 1]], -1) * 6, "Shell"); b.add(under, w=w)
    b.tail([.022, .018, .010, .003], "Hide", lambda z: np.r_[z[:1] + [0, .01, .05], z[:1], z[:1] + [0, -.05, -.05], z[:1] + [0, -.11, -.075]], n=16)


def fungril(b):
    e = b.eye; R = .185 if b.sex == "Male" else .165; y = e[1] + .040; z = e[2] - .075
    prof = [[.0001, .118], [.35, .112], [.62, .092], [.84, .058], [.97, .018], [1.0, -.006], [.965, -.022], [.90, -.020]]
    p = np.array(prof) * [R, 1.0]; p = spline(np.c_[p, p[:, :1] * 0], 26)[:, :2]; p[0, 0] = 1e-4
    cap = lathe([0, y, z], p, "Cap", 64, .14, .16, 4, (1.0, .98)); b.add(cap)
    under = lathe([0, y, z], spline(np.c_[np.array([[.90, -.020], [.70, .004], [.45, .016], [.30, .010]]) * [R, 1], np.zeros((4, 1))], 10)[:, :2], "Gills", 64, .10, .16, 4, (1.0, .98))
    n = 64; under["uv"] = np.stack([np.tile(np.linspace(0, 10, n + 1), 10), np.repeat(np.linspace(0, 1, 10), n + 1)], 1); b.add(under)
    rng = b.rng
    for i in range(16):      # warts of the torn veil
        a, r = rng.uniform(0, 2 * np.pi), rng.uniform(.12, .86); h = np.interp(r * R, p[:14, 0], p[:14, 1])
        b.add(rock([np.sin(a) * r * R, y + h + .002, z + np.cos(a) * r * R * .98], np.array([1, .45, 1]) * rng.uniform(.006, .015), i, "Veil"))
    for s, (h, r, x) in enumerate(((.050, .020, .060), (.034, .013, .078), (.026, .010, .040))):      # little ones on the shoulder
        q = np.array([x + .075, b.rig.pack["neck_01"][1, 3] + .008 - .10 * x, b.rig.pack["neck_01"][2, 3] - .05 + .012 * s])
        b.add(tube(spline([q - [0, .02, 0], q + [.002, h * .5, 0], q + [.004, h, -.002]], 8), [.0040, .0032, .0030], "Veil", 8), "LeftShoulder")
        b.add(lathe(q + [.004, h - .004, -.002], [[1e-4, r * .55], [r * .6, r * .42], [r, 0], [r * .9, -.002], [.002, .001]], "Cap", 18), "LeftShoulder")


def clank(b):
    e = b.eye; x = np.array([1.0, 0, 0])
    p = np.array([.071, b.F.ear0[1] + .008, b.F.ear0[2] - .004])
    turn = lambda d: dict(d, v=(d["v"] - p)[:, [1, 0, 2]] * [1, 1, 1] + p, n=d["n"][:, [1, 0, 2]], f=d["f"][:, ::-1])
    b.add(turn(lathe(p, [[1e-4, .020], [.006, .020], [.008, .016], [.017, .015], [.019, .011], [.025, .010], [.026, .0], [.026, -.004]], "Brass", 32)), both=True)
    for i in range(8):
        a = i * np.pi / 4; q = p + [.0125, np.cos(a) * .0215, np.sin(a) * .0215]; b.add(rock(q, [.003, .003, .003], 2, "Iron"), both=True)
    nk = b.rig.pack["neck_01"][:3, 3]
    for i in range(4):       # rings round the throat
        t = np.linspace(0, 2 * np.pi, 41); y = nk[1] + .020 + .019 * i; r = .066 - .0028 * i if b.sex == "Male" else .053 - .0026 * i
        b.add(tube(np.stack([np.cos(t) * r, y + .010 * np.sin(t + np.pi), np.sin(t) * r + nk[2] + .012 + .004 * i], 1), [.0068, .0068], "Iron" if i % 2 else "Brass", 10), "Neck")
    ridge = [b.ray((0, np.cos(a), -np.sin(a) + .1), .001)[0] for a in np.linspace(-.75, 1.7, 12)]
    b.add(tube(spline(ridge, 30), [.004, .0085, .0085, .004], "Brass", 10, flat=.8, up=np.array([1.0, 0, 0])))
    k = b.rig.pack["spine_03"][:3, 3] + np.array([0, .03, -.165])     # the key in the back
    b.add([tube([k + [0, 0, .06], k, k + [0, 0, -.05]], [.011, .011, .009], "Iron", 12)], "Spine2")
    t = np.linspace(0, 2 * np.pi, 25)
    for s in (1, -1):
        b.add(tube(k + np.stack([s * (.030 + .022 * np.cos(t)), .028 * np.sin(t), t * 0 - .052], 1), [.0058, .0058], "Brass", 10), "Spine2")


def earthkin(b):
    rng = b.rng; sh = b.rig.pack["upperarm_l"][:3, 3]
    for i in range(9):
        a = rng.uniform(-1, 1); o = np.array([sh[0] - .035 + .012 * i * 0 + rng.uniform(-.05, .035), sh[1] + .055 + rng.uniform(-.012, .012) - .02 * a * a, sh[2] - .03 + .055 * a])
        b.add(rock(o, np.array([1, .8, 1]) * rng.uniform(.022, .042), i, "RockTile", .12), "LeftShoulder" if i % 9 else "LeftShoulder", False)
        e = b.out[-1]; m = mirror(e); m["j"] = e["j"].copy(); m["j"][:, 0] = b.rig.index["RightShoulder"]; m["v"] = m["v"] + rng.normal(0, .004, 3); b.out.append(m)
    for i in range(11):      # a crown of broken slate
        a = -.95 + 1.9 * i / 10
        p, n = b.ray((np.sin(a) * .9, .82, np.cos(a) * .30 - .22))
        L = rng.uniform(.018, .040)
        b.add(rock(p + n * L * .3, [.011, L, .010], 20 + i, "RockTile"))
    for i in range(5):
        p, n = b.on((-1) ** i * (.050 + .006 * (i % 3)), b.eye[1] - .040 - .013 * i, b.eye[2] - .035); b.add(rock(p, [.011, .011, .010], 40 + i, "RockTile"))


def emberkin(b):
    rng = b.rng
    for i in range(13):
        a = -.80 + 1.6 * i / 12; p, n = b.ray((np.sin(a) * .85, .62 + .20 * np.cos(a), np.cos(a) * .62 + .03))
        L = rng.uniform(.010, .026) * (.6 + .8 * np.abs(np.sin(a))); d = norm(n + [0, .7, -.5])
        b.add(tube(spline([p - n * .004, p + d * L * .6, p + d * L + [0, .002, -.004]], 6), [.0062, .0045, .0008], "Coal", 6))
    for s in (1, -1):
        for i in range(4):
            q = b.rig.pack["upperarm_l"][:3, 3] * [s, 1, 1] + np.array([s * (-.05 + .03 * i), .062 - .008 * i, -.02]); d = norm([s * .5, 1.0, -.45]); L = rng.uniform(.022, .042)
            b.add(tube(spline([q - d * .02, q + d * L * .5, q + d * L], 6), [.012, .009, .001], "Coal", 6), "LeftShoulder" if s > 0 else "RightShoulder")


def feather_fan(b, root, n, d0, d1, L, w, mat, wide_n, bone="Head"):
    for i in range(n):
        t = i / max(1, n - 1); d = norm(np.asarray(d0, float) * (1 - t) + np.asarray(d1, float) * t); ln = L * (.75 + .45 * np.sin(np.pi * (.2 + .7 * t))); f = norm(np.asarray(wide_n, float))
        r = np.asarray(root) + np.array([0, -.010 * t, -.008 * t])
        b.add(leaf(r, r + d * ln, np.cross(d, f), f, lambda x: w * np.sin(np.pi * min(1, x * .85 + .15)) ** .5, mat, .20, .006, 9, 3, .0010), bone, True)


def skykin(b):
    p, n = b.ray((1.0, .42, -.22), .001)
    feather_fan(b, p, 6, (.45, .85, -.75), (.55, -.25, -.95), .105, .011, "Feather", (1.0, .25, .35))
    feather_fan(b, p + [.003, .002, .006], 5, (.4, .75, -.6), (.5, -.1, -.8), .055, .009, "Feather", (1.0, .25, .45))
    for i in range(5):       # brow feathers
        q, m = b.on(.016 + .012 * i, b.eye[1] + .026 + .002 * i, b.eye[2] + .02); d = norm([.55 + .1 * i, .55, -.45])
        b.add(leaf(q + m * .001, q + d * .026, np.cross(d, m), m, lambda x: .0042 * np.sin(np.pi * min(1, x * .85 + .15)) ** .5, "Feather", .2, 0, 6, 3, .0008), both=True)


def aetheris(b):
    q = b.rig.pack["spine_03"][:3, 3]; s = 1.0 if b.sex == "Male" else .92
    b.wing("Spine2", [(11, .66, .034, .030, .50, -.04), (10, .42, .032, .022, .62, .02), (10, .26, .028, .013, .78, .06), (10, .15, .024, .005, .95, .12)], "Feather", q + [.040, .070, -.155], [.145, .055, .012], s)
    c = np.array([0, b.eye[1] + .055, b.eye[2] - .150]); R = .150                   # a halo, broken
    for a0, a1 in ((-.15, .75), (.88, 1.9), (2.02, 2.35), (2.5, 3.32)):
        a = np.linspace(a0, a1, int(26 * (a1 - a0)) + 4)
        b.add(tube(c + np.stack([np.cos(a) * R, np.sin(a) * R, a * 0], 1), [.0045, .0050, .0045], "Halo", 8, flat=.55))


def faerie(b):
    q = b.rig.pack["spine_03"][:3, 3] + np.array([.018, .035, -.135])
    for (dx, dy, dz), L, w, dn in (((.62, .80, -.55), .56, .105, 0), ((.80, -.35, -.50), .40, .085, -.05)):
        d = norm([dx, dy, dz]); f = norm(np.cross(d, np.cross([.35, 0, 1.0], d)))
        b.add(leaf(q + [0, dn, 0], q + [0, dn, 0] + d * L, np.cross(d, f), f, lambda x: w * (np.sin(np.pi * min(1, x ** .75 * .93 + .03)) ** .6), "Gossamer", .10, -.05, 18, 9, .0008, .05), "Spine2", True)
    for s in (1, -1):
        p, n = b.ray((s * .24, .84, .46)); pts = spline([p, p + [s * .012, .040, .022], p + [s * .034, .072, .050], p + [s * .056, .080, .086]], 16)
        b.add(tube(pts, [.0020, .0014, .0010, .0010], "HornDark", 7)); b.add(rock(pts[-1], [.0036, .0036, .0036], 3, "HornDark"))


def tidekin(b):
    p, n = b.ray((1.0, .14, -.10), -.002)
    for L, w, f, dy in ((.085, .046, (.55, .15, 1.0), 0), (.052, .030, (.6, .1, 1.0), -.030)):
        d = norm([.72, .32 if dy == 0 else -.25, -.62]); f = norm(np.array(f)); f = norm(f - d * (f @ d))
        b.add(leaf(p + [0, dy, 0], p + [0, dy, 0] + d * L, np.cross(d, f), f, lambda t: w * (.25 + .75 * np.sin(np.pi * .5 * min(1, t * 1.35))) * (1 if t < .75 else 1 - .30 * ((t - .75) / .25) ** 2), "Fin", .12, 0, 10, 15, .0012, .10), both=True)
    ridge = [b.ray((0, np.cos(a), -np.sin(a) + .1), -.002)[0] for a in np.linspace(-.30, 1.65, 14)]; r = spline(ridge, 26); c = np.array([0, b.eye[1] + .018, b.eye[2] - .085])
    t = np.linspace(0, 1, 26); h = .040 * np.sin(np.pi * t) ** .6 * (1 - .22 * np.abs(np.sin(t * 22)))
    V = np.stack([r + norm(r - c) * (h * k)[:, None] + np.array([0, 0, -.010 * k]) for k in np.linspace(0, 1, 5)], 1)
    for s in (1, -1):
        g = grid(V + [s * .0006, 0, 0], np.stack(np.broadcast_arrays(t[:, None] * 2, np.linspace(0, 1, 5)[None]), -1), "Fin", s < 0); b.add(g)


def ribbet(b):
    pass


DO = {k.__name__.capitalize(): k for k in (katari, simiah, firbolg, faun, infernis, drakona, orc, goblin, galapa, fungril, clank, earthkin, emberkin, skykin, aetheris, faerie, tidekin)}

if __name__ == "__main__":
    for r in sys.argv[1:] or DO:
        for sex in ("Male", "Female"):
            b = Build(sex, r)
            DO[r](b)
            b.save()
