"""Builds the opening's models with Blender running hidden:
  blender --background --factory-startup --python tools/blender/models.py -- [name ...]
Writes assets/props/*.glb. Surfaces are named (bark, fir, leaves, fur ...); the game puts its own materials on them."""
import bpy, os, sys, math
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "assets", "props")
V = lambda *a: np.array(a, float)


class Geo:
    """Collects vertices, UVs and faces per material."""
    def __init__(self):
        self.v, self.uv, self.f, self.m, self.mats, self.n = [], [], [], [], [], 0

    def add(self, verts, uvs, faces, mat):
        if mat not in self.mats:
            self.mats.append(mat)
        k = self.mats.index(mat)
        self.v += [tuple(p) for p in verts]
        self.uv += [tuple(p) for p in uvs]
        self.f += [tuple(i + self.n for i in q) for q in faces]
        self.m += [k] * len(faces)
        self.n += len(verts)

    def tube(self, pts, rad, seg=10, mat="bark", tile=1.1, flare=None, cap=True):
        pts = [np.asarray(p, float) for p in pts]
        n = len(pts)
        t0 = pts[1] - pts[0]
        up = V(1, 0, 0) if abs(t0[0]) < 0.8 * np.linalg.norm(t0) else V(0, 1, 0)
        verts, uvs, dist = [], [], 0.0
        reps = max(1, round(2 * math.pi * max(rad) / tile))
        for i, p in enumerate(pts):
            t = pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]
            t = t / (np.linalg.norm(t) + 1e-9)
            a = up - t * up.dot(t)
            a /= np.linalg.norm(a) + 1e-9
            up = a
            b = np.cross(t, a)
            if i:
                dist += np.linalg.norm(p - pts[i - 1])
            for s in range(seg + 1):
                th = 2 * math.pi * s / seg
                r = rad[i] * (flare(i / (n - 1), th % (2 * math.pi)) if flare else 1)
                verts.append(p + (a * math.cos(th) + b * math.sin(th)) * r)
                uvs.append((s / seg * reps, dist / tile))
        faces = []
        w = seg + 1
        for i in range(n - 1):
            for s in range(seg):
                q = i * w + s
                faces.append((q, q + 1, q + w + 1, q + w))
        self.add(verts, uvs, faces, mat)
        if cap:
            for i, c in ((0, pts[0]), (n - 1, pts[-1])):
                ring = verts[i * w:i * w + seg]
                fs = [(seg, (s + 1) % seg, s) if i == 0 else (seg, s, (s + 1) % seg) for s in range(seg)]
                self.add(ring + [c], [(0.5 + 0.4 * math.cos(2 * math.pi * s / seg), 0.5 + 0.4 * math.sin(2 * math.pi * s / seg)) for s in range(seg)] + [(0.5, 0.5)], fs, "cut")

    def card(self, base, d, side, L, W, droop, mat, segs=4, cup=0.0):
        """A bent strip carrying one foliage texture; V runs base (0) to tip (1)."""
        d = d / np.linalg.norm(d)
        side = side - d * side.dot(d)
        side /= np.linalg.norm(side) + 1e-9
        nrm = np.cross(side, d)
        vs, us, p, dd = [], [], np.array(base, float), d.copy()
        cols = (-1, 0, 1) if cup else (-1, 1)
        for i in range(segs + 1):
            for c in cols:
                vs.append(p + side * c * W / 2 - nrm * (abs(c) * cup * W))
                us.append((0.5 + c / 2, i / segs))
            dd = dd + V(0, 0, -droop / segs)
            dd /= np.linalg.norm(dd)
            p = p + dd * L / segs
        w = len(cols)
        fs = [(i * w + c, i * w + c + 1, (i + 1) * w + c + 1, (i + 1) * w + c) for i in range(segs) for c in range(w - 1)]
        self.add(vs, us, fs, mat)

    def obj(self, name, smooth=True):
        me = bpy.data.meshes.new(name)
        me.from_pydata(self.v, [], self.f)
        for m in self.mats:
            me.materials.append(bpy.data.materials.get(m) or bpy.data.materials.new(m))
        me.polygons.foreach_set("material_index", self.m)
        me.polygons.foreach_set("use_smooth", [smooth] * len(self.f))
        lay = me.uv_layers.new(name="UVMap")
        idx = np.empty(len(me.loops), int)
        me.loops.foreach_get("vertex_index", idx)
        lay.data.foreach_set("uv", np.array(self.uv, float)[idx].ravel())
        me.update()
        o = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(o)
        return o


def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def export(name, **kw):
    os.makedirs(OUT, exist_ok=True)
    tris = sum(len(p.vertices) - 2 for o in bpy.data.objects if o.type == "MESH" for p in o.data.polygons)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_yup=True, export_animations=False, export_apply=False, **kw)
    print("MODEL", name, tris, "tris", flush=True)


M = {}


def model(f):
    M[f.__name__] = f
    return f


def rot(v, axis, a):
    axis = axis / np.linalg.norm(axis)
    return v * math.cos(a) + np.cross(axis, v) * math.sin(a) + axis * axis.dot(v) * (1 - math.cos(a))


def roots(seed, n, depth):
    r = np.random.default_rng(seed)
    ph = r.random(n) * 0.7 + np.arange(n) * 2 * math.pi / n
    am = r.uniform(0.5, 1.2, n)
    def f(t, th):
        k = max(0.0, 1 - t / depth)
        lobe = sum(a * math.exp(-(((th - p + math.pi) % (2 * math.pi) - math.pi) / 0.3) ** 2) for a, p in zip(am, ph))
        return 1 + k ** 2.4 * (0.25 + 1.25 * lobe)
    return f


def fir_tree(g, seed, H, R, bare, spread, count):
    r = np.random.default_rng(seed)
    n = 26
    lean = r.normal(0, 0.018, 2)
    pts, rad = [], []
    for i in range(n):
        t = (i / (n - 1)) ** 1.5
        z = t * H - 0.35
        pts.append(V(lean[0] * z + 0.12 * math.sin(z * 0.23 + seed), lean[1] * z + 0.1 * math.cos(z * 0.19), z))
        rad.append(R * (1 - t) ** 0.75 + 0.025)
    g.tube(pts, rad, 16, flare=roots(seed, 6, 0.1))
    P = np.array(pts)
    at = lambda z: np.array([np.interp(z, P[:, 2], P[:, k]) for k in range(3)])
    # root fingers creeping over the ground
    for i in range(6):
        a = r.uniform(0, 6.3)
        L = r.uniform(0.9, 2.1)
        path = [V(math.cos(a + 0.35 * k * r.normal()) * (R * 0.8 + L * k / 5), math.sin(a) * (R * 0.8 + L * k / 5), 0.2 * (1 - k / 5) ** 1.5 - 0.07) for k in range(6)]
        g.tube(path, [0.15 * R / 0.5 * (1 - k / 6.5) for k in range(6)], 7, cap=False)
    # dead snags on the bare trunk
    for i in range(int(13 * bare / 9)):
        z = r.uniform(1.8, bare + 2)
        a = r.uniform(0, 6.3)
        d = V(math.cos(a), math.sin(a), r.uniform(-0.35, 0.15))
        L = r.uniform(0.4, 2.2)
        b = at(z)
        g.tube([b, b + d * L * 0.5 + V(0, 0, r.normal(0, 0.06)), b + d * L + V(0, 0, -0.22 * L)], [0.035, 0.022, 0.006], 5, cap=False)
    for i in range(count):
        u = (i + r.random()) / count
        z = bare + (H - bare - 0.4) * u
        a = i * 2.399 + r.normal(0, 0.3)
        L = spread * (1 - u) ** 0.72 * r.uniform(0.75, 1.15) * min(1, 0.55 + u * 3) + 0.5
        d = V(math.cos(a), math.sin(a), 0.22 - 0.4 * (1 - u) + 0.6 * u * u)
        b = at(z)
        side = np.cross(d, V(0, 0, 1))
        g.tube([b, b + d * L * 0.4 + V(0, 0, -0.03 * L)], [0.05 * (1 - u) + 0.012, 0.012], 4, cap=False)
        w = L * r.uniform(0.6, 0.8)
        g.card(b + d * 0.1 * L, d, rot(side, d, r.normal(0, 0.25)), L, w, 0.62, "fir", 4, 0.13)
        g.card(b + d * 0.22 * L + V(0, 0, -0.08), d + V(0, 0, -0.22), rot(side, d, 0.9 * (1 if i % 2 else -1)), L * 0.78, w * 0.8, 0.8, "fir", 3, 0.1)


@model
def fir_a():
    g = Geo(); fir_tree(g, 1, 27, 0.52, 8.5, 4.6, 84); g.obj("fir_a")


@model
def fir_b():
    g = Geo(); fir_tree(g, 2, 32, 0.68, 11, 5.0, 88); g.obj("fir_b")


@model
def fir_c():
    g = Geo(); fir_tree(g, 3, 22, 0.36, 6.5, 3.7, 74); g.obj("fir_c")


@model
def fir_young():
    g = Geo(); fir_tree(g, 4, 5.2, 0.075, 0.35, 1.75, 46); g.obj("fir_young")


def gnarled(seed, trunk_h, R, limbs, leafy):
    g = Geo()
    r = np.random.default_rng(seed)

    def grow(p, d, L, rad, depth):
        n = 9 if depth else 11
        pts, rs = [p], [rad]
        for i in range(1, n):
            wob = r.normal(0, 0.2, 3)
            pull = V(0, 0, 0.10 if depth else 0.05) + wob * 0.65
            d = d + pull
            d = d / np.linalg.norm(d)
            p = p + d * L / (n - 1)
            pts.append(p)
            rs.append(rad * (1 - 0.55 * i / (n - 1)) * (1 + 0.1 * r.normal()))
        g.tube(pts, rs, max(5, 14 - depth * 3), flare=roots(seed, 5, 0.32) if depth == 0 else None, cap=depth == 0)
        if depth >= 3 or rad < 0.018:
            if leafy:
                for _ in range(2):
                    dd = d + r.normal(0, 0.5, 3)
                    g.card(p, dd, r.normal(0, 1, 3), r.uniform(0.7, 1.2), r.uniform(0.6, 1.0), 0.5, "leaves", 3, 0.1)
            return
        k = limbs if depth == 0 else r.integers(2, 4)
        for j in range(k):
            q = n - 1 if j < 2 else r.integers(n // 2, n - 1)
            a = r.uniform(0, 6.3) if depth else 2 * math.pi * j / k + r.normal(0, 0.3)
            side = V(math.cos(a), math.sin(a), r.uniform(0.1, 0.7))
            grow(pts[q], d * 0.45 + side * r.uniform(0.7, 1.15), L * r.uniform(0.72, 1.05), rs[q] * r.uniform(0.52, 0.75), depth + 1)

    grow(V(0, 0, -0.25), V(r.normal(0, 0.18), r.normal(0, 0.18), 1), trunk_h, R, 0)
    return g


@model
def gnarl_a():
    gnarled(11, 2.6, 0.5, 4, True).obj("gnarl_a")


@model
def gnarl_b():
    gnarled(17, 3.6, 0.42, 3, True).obj("gnarl_b")


@model
def dead_tree():
    gnarled(23, 4.4, 0.36, 3, False).obj("dead_tree")


@model
def log():
    g = Geo()
    r = np.random.default_rng(5)
    pts = [V(-4.6 + i * 0.7, 0.12 * math.sin(i * 0.7), 0.44 + 0.04 * math.sin(i * 1.7)) for i in range(14)]
    g.tube(pts, [0.5 - i * 0.012 + 0.02 * r.normal() for i in range(14)], 16, flare=lambda t, th: 1 + 0.05 * math.sin(th * 5 + t * 9))
    for i in range(7):
        k = r.integers(1, 12); a = r.uniform(-0.4, 3.5); L = r.uniform(0.3, 1.1)
        d = V(r.normal(0, 0.3), math.cos(a), abs(math.sin(a)))
        g.tube([pts[k], pts[k] + d * (0.5 + L * 0.5), pts[k] + d * (0.5 + L)], [0.09, 0.055, 0.02], 6)
    g.obj("log")


@model
def stump():
    g = Geo()
    g.tube([V(0, 0, z) for z in (-0.3, 0, 0.15, 0.35, 0.6, 0.85)], [0.62, 0.6, 0.55, 0.5, 0.47, 0.46], 20, flare=roots(9, 6, 0.8))
    g.obj("stump")


@model
def fern():
    g = Geo()
    r = np.random.default_rng(8)
    for i in range(13):
        a = i * 2.399 + r.normal(0, 0.2)
        el = r.uniform(0.75, 1.5)
        d = V(math.cos(a), math.sin(a), el)
        L = r.uniform(0.75, 1.15)
        g.card(V(0.03 * math.cos(a), 0.03 * math.sin(a), 0), d, np.cross(d, V(0, 0, 1)), L, L * 0.44, 1.9, "fern", 6, 0.09)
    g.obj("fern")


@model
def bush():
    g = Geo()
    r = np.random.default_rng(6)
    for i in range(11):
        a = i * 2.399
        d = V(math.cos(a) * 0.65, math.sin(a) * 0.65, r.uniform(0.7, 1.5))
        L = r.uniform(0.9, 1.5)
        g.card(V(0.12 * math.cos(a), 0.12 * math.sin(a), 0), d, np.cross(d, V(0, 0, 1)) + r.normal(0, 0.3, 3), L, L * 0.95, 0.7, "leaves", 3, 0.12)
    g.obj("bush")


@model
def grass():
    g = Geo()
    r = np.random.default_rng(7)
    for i in range(5):
        a = math.pi * i / 5 + r.normal(0, 0.2)
        g.card(V(r.normal(0, 0.1), r.normal(0, 0.1), -0.02), V(r.normal(0, 0.15), r.normal(0, 0.15), 1), V(math.cos(a), math.sin(a), 0), r.uniform(0.35, 0.55), 0.6, 0.25, "grass", 2)
    g.obj("grass")


@model
def roots_hang():
    """Bare roots spilling down a cut bank and out over the sand."""
    g = Geo()
    r = np.random.default_rng(31)

    def go(p, d, rad, n, depth):
        pts, rs = [p], [rad]
        for i in range(n):
            d = d + r.normal(0, 0.24, 3) + V(0, -0.10, -0.12 if p[2] > 0.12 else 0)
            if p[2] < 0.1:
                d[2] = max(d[2], (0.05 - p[2]) * 1.2)
                d[2] = min(d[2], 0.05)
            d /= np.linalg.norm(d)
            p = p + d * 0.3
            pts.append(p); rs.append(rad * (1 - i / (n + 0.6)) + 0.004)
            if depth < 2 and r.random() < 0.24:
                go(p, d + r.normal(0, 0.7, 3), rs[-1] * 0.65, max(4, n - i - 2), depth + 1)
        g.tube(pts, rs, 8 - depth * 2, tile=0.8, cap=False)

    for i in range(17):
        go(V(r.uniform(-3.4, 3.4), r.uniform(0.1, 0.7), r.uniform(1.7, 2.7)), V(r.normal(0, 0.35), -0.75, -0.2), r.uniform(0.05, 0.15), r.integers(11, 24), 0)
    g.obj("roots_hang")


# ---------------- the beast ----------------
def surface_nets(f, lo, hi, s):
    ax = [np.arange(a, b, s) for a, b in zip(lo, hi)]
    X, Y, Z = np.meshgrid(*ax, indexing="ij")
    D = f(np.stack([X, Y, Z], -1))
    nx, ny, nz = D.shape
    ins = D < 0
    cnt = np.zeros((nx - 1, ny - 1, nz - 1), int)
    acc = np.zeros((nx - 1, ny - 1, nz - 1, 3))
    sl = lambda o, n: slice(o, n - 1 + o)
    cs = [(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)]
    for a in cs:
        for d in range(3):
            if a[d] == 0:
                b = list(a); b[d] = 1
                A = D[sl(a[0], nx), sl(a[1], ny), sl(a[2], nz)]
                B = D[sl(b[0], nx), sl(b[1], ny), sl(b[2], nz)]
                c = (A < 0) != (B < 0)
                t = np.where(c, A / np.where(c, A - B, 1), 0)
                p = np.broadcast_to(np.array(a, float), acc.shape).copy()
                p[..., d] += t
                acc += p * c[..., None]
                cnt += c
    act = cnt > 0
    ids = np.full(cnt.shape, -1)
    ids[act] = np.arange(act.sum())
    cell = np.argwhere(act)
    vs = (cell + acc[act] / cnt[act][:, None]) * s + np.array([a[0] for a in ax])
    fs = []
    for d in range(3):
        u, w = [(1, 2), (2, 0), (0, 1)][d]
        hi_ = [slice(None)] * 3; lo_ = [slice(None)] * 3
        hi_[d] = slice(1, None); lo_[d] = slice(None, -1)
        ch = ins[tuple(lo_)] != ins[tuple(hi_)]
        for e in np.argwhere(ch):
            if e[u] == 0 or e[w] == 0 or e[u] >= D.shape[u] - 1 or e[w] >= D.shape[w] - 1:
                continue
            q = []
            for du, dw in ((0, 0), (1, 0), (1, 1), (0, 1)):
                c = e.copy(); c[u] -= 1 - du; c[w] -= 1 - dw
                q.append(ids[tuple(c)])
            fs.append(q if ins[tuple(e)] else q[::-1])
    return vs, fs


def cap(p, a, b, r0, r1, flat=(1, 1, 1)):
    a, b, k = np.array(a, float), np.array(b, float), np.array(flat, float)
    ab = (b - a)
    t = np.clip(((p - a) @ ab) / (ab @ ab + 1e-9), 0, 1)
    q = (p - a - t[..., None] * ab) * k
    return np.sqrt((q * q).sum(-1)) - (r0 + (r1 - r0) * t)


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def vnoise(p, f, seed):
    g = np.random.default_rng(seed).random((32, 32, 32))
    q = p * f + 100
    i = np.floor(q).astype(int)
    u = q - i
    u = u * u * (3 - 2 * u)
    out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (u[..., 0] if dx else 1 - u[..., 0]) * (u[..., 1] if dy else 1 - u[..., 1]) * (u[..., 2] if dz else 1 - u[..., 2])
                out = out + w * g[(i[..., 0] + dx) % 32, (i[..., 1] + dy) % 32, (i[..., 2] + dz) % 32]
    return out - 0.5


BONES = {  # name: (head, tail, parent, influence radius)
    "hips": ((0, 0.95, 1.15), (0, 0.45, 1.15), None, 0.5),
    "spine": ((0, 0.45, 1.15), (0, -0.15, 1.18), "hips", 0.52),
    "chest": ((0, -0.15, 1.18), (0, -0.9, 1.3), "spine", 0.5),
    "neck": ((0, -0.9, 1.3), (0, -1.38, 1.32), "chest", 0.33),
    "head": ((0, -1.38, 1.32), (0, -2.0, 1.2), "neck", 0.25),
    "jaw": ((0, -1.5, 1.14), (0, -1.95, 1.02), "head", 0.08),
    "tail1": ((0, 1.2, 1.02), (0, 1.7, 0.86), "hips", 0.16),
    "tail2": ((0, 1.7, 0.86), (0, 2.25, 0.68), "tail1", 0.2),
    "tail3": ((0, 2.25, 0.68), (0, 2.85, 0.52), "tail2", 0.2),
}
for S, s in (("L", 1), ("R", -1)):
    BONES["arm" + S] = ((s * .36, -.70, 1.18), (s * .42, -.56, .68), "chest", .22)
    BONES["fore" + S] = ((s * .42, -.56, .68), (s * .42, -.70, .2), "arm" + S, .15)
    BONES["paw" + S] = ((s * .42, -.70, .2), (s * .42, -1.0, .08), "fore" + S, .13)
    BONES["thigh" + S] = ((s * .33, .88, 1.05), (s * .41, .58, .6), "hips", .26)
    BONES["shin" + S] = ((s * .41, .58, .6), (s * .40, .98, .24), "thigh" + S, .14)
    BONES["foot" + S] = ((s * .40, .98, .24), (s * .40, .68, .08), "shin" + S, .12)


def beast_sdf(p):
    d = cap(p, (0, .9, 1.13), (0, 0, 1.07), .50, .55)
    d = smin(d, cap(p, (0, 0, 1.07), (0, -.72, 1.26), .55, .47), .15)
    d = smin(d, cap(p, (0, -.42, 1.57), (0, -.78, 1.58), .27, .25), .22)      # shoulder hump
    d = smin(d, cap(p, (0, -.85, 1.32), (0, -1.4, 1.34), .37, .27), .16)
    d = smin(d, cap(p, (0, -1.46, 1.37), (0, -1.6, 1.36), .25, .20), .08)     # skull
    d = smin(d, cap(p, (0, -1.62, 1.29), (0, -1.96, 1.2), .165, .118), .07)   # muzzle
    for s in (-1, 1):
        d = smin(d, cap(p, (s * .15, -1.44, 1.26), (s * .11, -1.6, 1.2), .15, .11), .07)
        d = smin(d, cap(p, (s * .05, -1.68, 1.475), (s * .15, -1.60, 1.44), .045, .05), .05)  # angry brow
        d = np.maximum(d, -cap(p, (s * .118, -1.745, 1.375), (s * .125, -1.73, 1.375), .032, .032))
        d = smin(d, cap(p, (s * .2, -1.36, 1.56), (s * .245, -1.34, 1.65), .07, .06, (1, 1.8, 1)), .05)
        d = smin(d, cap(p, (s * .33, -.68, 1.25), (s * .41, -.57, .72), .27, .165), .12)
        d = smin(d, cap(p, (s * .41, -.57, .72), (s * .42, -.70, .22), .165, .12), .07)
        d = smin(d, cap(p, (s * .42, -.72, .13), (s * .42, -.92, .115), .135, .125, (.85, 1, 1.15)), .06)
        d = smin(d, cap(p, (s * .30, .85, 1.05), (s * .41, .6, .62), .35, .19), .13)
        d = smin(d, cap(p, (s * .41, .58, .62), (s * .40, .98, .26), .175, .10), .07)
        d = smin(d, cap(p, (s * .40, .96, .13), (s * .40, .70, .105), .11, .12, (.85, 1, 1.15)), .06)
        for k in range(4):   # toes
            tx = s * .42 + (k - 1.5) * .072
            d = smin(d, cap(p, (tx, -.94, .09), (tx, -1.02, .065), .055, .045), .025)
            tx = s * .40 + (k - 1.5) * .066
            d = smin(d, cap(p, (tx, .68, .085), (tx, .61, .06), .05, .04), .025)
    d = smin(d, cap(p, (0, 1.2, 1.06), (0, 1.5, .93), .24, .13), .1)
    jaw = cap(p, (0, -1.52, 1.12), (0, -1.9, 1.03), .105, .068)
    d = np.minimum(d, jaw)
    d = d - 0.05 * vnoise(p, 3.1, 1) - 0.035 * vnoise(p * V(1.6, .7, 1.2), 8.0, 2)
    return np.maximum(d, .012 - p[..., 2])


def bone_weights(p):
    W = np.zeros((len(p), len(BONES)))
    for j, (n, (a, b, _, r)) in enumerate(BONES.items()):
        d = np.maximum(0, cap(p, a, b, r * .72, r * .72)) / r
        W[:, j] = np.exp(-(d * 3.2) ** 2) + 1e-7
        if n == "jaw":
            low = np.clip((1.165 - p[:, 2]) / .03, 0, 1) * np.clip((-1.45 - p[:, 1]) / .08, 0, 1)
            W[:, j] = low * 60
    if True:  # nothing below the lip line belongs to the skull
        names = list(BONES)
        jaw = W[:, names.index("jaw")] > 1
        W[jaw] = 0
        W[jaw, names.index("jaw")] = 1
    top = np.sort(W, 1)[:, -4][:, None]
    W = np.where(W >= top, W, 0)
    return W / W.sum(1, keepdims=True)


@model
def beast():
    vs, fs = surface_nets(beast_sdf, (-1.0, -2.3, -.06), (1.0, 1.75, 2.05), .031)
    arm = bpy.data.objects.new("Rig", bpy.data.armatures.new("Rig"))
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for n, (a, b, par, _) in BONES.items():
        e = arm.data.edit_bones.new(n)
        e.head, e.tail = a, b
        if par:
            e.parent = arm.data.edit_bones[par]
    bpy.ops.object.mode_set(mode="OBJECT")

    def skin(o, W):
        names = list(BONES)
        for j, n in enumerate(names):
            idx = np.nonzero(W[:, j] > .002)[0]
            if len(idx):
                g = o.vertex_groups.new(name=n)
                for i in idx:
                    g.add([int(i)], float(W[i, j]), "REPLACE")
        o.modifiers.new("Rig", "ARMATURE").object = arm
        o.parent = arm

    def solid(name, verts, faces, mat, bone=None, smooth=True, W=None, uv=None):
        me = bpy.data.meshes.new(name)
        me.from_pydata([tuple(v) for v in verts], [], [tuple(map(int, f)) for f in faces])
        me.materials.append(bpy.data.materials.get(mat) or bpy.data.materials.new(mat))
        me.polygons.foreach_set("use_smooth", [smooth] * len(me.polygons))
        verts = np.array(verts, float)
        idx = np.empty(len(me.loops), int)
        me.loops.foreach_get("vertex_index", idx)
        # the rest position rides along in two UV sets, so fur and scales stick to the moving skin
        a = verts[:, :2] if uv is None else np.array(uv)
        me.uv_layers.new(name="UVMap").data.foreach_set("uv", a[idx].ravel())
        me.uv_layers.new(name="Rest").data.foreach_set("uv", np.stack([verts[:, 2], np.zeros(len(verts))], 1)[idx].ravel())
        me.update()
        o = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(o)
        if W is None:
            W = np.zeros((len(verts), len(BONES)))
            W[:, list(BONES).index(bone)] = 1
        skin(o, W)
        return o

    solid("Body", vs, fs, "fur", W=bone_weights(vs))

    # the paddle: a beaver's tail, long as a man
    nu, nv, tv, tuv = 26, 44, [], []
    for i in range(nv + 1):
        t = i / nv
        y = 1.36 + 1.56 * t
        z = 0.97 - 0.52 * t + 0.07 * math.sin(t * 3)
        w = (0.13 + 0.34 * math.sin(min(1, t * 1.25) * math.pi * 0.5) ** 1.4) * math.sqrt(max(0, 1 - max(0, (t - .72) / .28) ** 2.4)) + .004
        for j in range(nu):
            a = 2 * math.pi * j / nu
            th = (0.105 - 0.055 * t) * min(1, w / .1)
            row = i * .5
            sc = 0.010 * abs(math.sin(math.pi * i * .5)) * (abs(math.cos(math.pi * (j * .5 + row)))) if 0.08 < t < .97 else 0
            tv.append((math.cos(a) * (w + sc), y, z + math.sin(a) * (th + sc)))
            tuv.append((math.cos(a) * w * 6, t * 9))
    tf = [(i * nu + j, i * nu + (j + 1) % nu, (i + 1) * nu + (j + 1) % nu, (i + 1) * nu + j) for i in range(nv) for j in range(nu)]
    tf = [f[::-1] for f in tf]
    # weights along its length only, so the wide edges move with the middle
    TW = np.zeros((len(tv), len(BONES)))
    ty = np.array(tv)[:, 1]
    knots, at = ["hips", "tail1", "tail2", "tail3"], [1.2, 1.5, 1.98, 2.5]
    for k, n in enumerate(knots):
        TW[:, list(BONES).index(n)] = np.interp(ty, at, [1.0 if i == k else 0.0 for i in range(4)])
    solid("Tail", tv, tf, "tail", W=TW, uv=tuv)

    def ell(c, r, n=14):
        v = [(c[0] + r[0] * math.sin(math.pi * i / n) * math.cos(2 * math.pi * j / n), c[1] + r[1] * math.sin(math.pi * i / n) * math.sin(2 * math.pi * j / n), c[2] + r[2] * math.cos(math.pi * i / n)) for i in range(n + 1) for j in range(n)]
        return v, [(i * n + j, (i + 1) * n + j, (i + 1) * n + (j + 1) % n, i * n + (j + 1) % n) for i in range(n) for j in range(n)]

    def spike(base, tip, r, bend, seg=8, n=6, flat=1.0):
        base, tip, bend = map(lambda q: np.array(q, float), (base, tip, bend))
        d = (tip - base) / np.linalg.norm(tip - base)
        a = np.cross(d, V(1, 0, 0) if abs(d[0]) < .8 else V(0, 1, 0)); a /= np.linalg.norm(a)
        b = np.cross(d, a)
        v = []
        for i in range(n + 1):
            t = i / n
            c = base + (tip - base) * t + bend * math.sin(t * math.pi)
            for j in range(seg):
                th = 2 * math.pi * j / seg
                v.append(c + (a * math.cos(th) * flat + b * math.sin(th)) * r * (1 - t) ** .6)
        return v, [(i * seg + j, i * seg + (j + 1) % seg, (i + 1) * seg + (j + 1) % seg, (i + 1) * seg + j) for i in range(n) for j in range(seg)]

    def many(name, parts, mat, bone):
        v, f = [], []
        for pv, pf in parts:
            f += [tuple(i + len(v) for i in q) for q in pf]
            v += list(pv)
        solid(name, v, f, mat, bone)

    def chisel(x, y, z0, z1, w, t):   # incisor: a long curved chisel
        v = []
        for i in range(9):
            u = i / 8
            zz = z0 + (z1 - z0) * u
            yy = y - 0.05 * math.sin(u * 2.0) + 0.03 * u
            ww, tt = w * (1 - .12 * u), t * (1 - .75 * u)
            v += [(x - ww, yy - tt, zz), (x + ww, yy - tt, zz), (x + ww, yy + tt, zz), (x - ww, yy + tt, zz)]
        f = [(i * 4 + j, i * 4 + (j + 1) % 4, i * 4 + 4 + (j + 1) % 4, i * 4 + 4 + j) for i in range(8) for j in range(4)] + [(32, 33, 34, 35)]
        return v, f

    many("Incisors", [chisel(s * .040, -1.985, 1.17, .93, .036, .026) for s in (-1, 1)], "incisor", "head")
    many("LowerIncisors", [chisel(s * .030, -1.90, 1.03, 1.15, .027, .02) for s in (-1, 1)], "incisor", "jaw")
    many("Fangs", [spike((s * .09, -1.9 + k * .085, 1.13), (s * .092, -1.9 + k * .085, 1.045 + .012 * k), .021, (0, 0, 0)) for s in (-1, 1) for k in range(4)], "tooth", "head")
    many("Gums", [ell((0, -1.74, 1.125), (.088, .2, .032))], "mouth", "head")
    many("Tongue", [ell((0, -1.73, 1.095), (.055, .17, .022))], "mouth", "jaw")
    many("Nose", [ell((0, -2.075, 1.235), (.062, .04, .042))], "nose", "head")
    many("Eyes", [ell((s * .115, -1.735, 1.375), (.034, .034, .034)) for s in (-1, 1)], "eye", "head")
    for S, s in (("L", 1), ("R", -1)):
        many("Claws" + S, [spike((s * .42 + (k - 1.5) * .072, -1.03, .075), (s * .42 + (k - 1.5) * .082, -1.19, .012), .021, (0, -.012, .035)) for k in range(4)], "claw", "paw" + S)
        many("HindClaws" + S, [spike((s * .40 + (k - 1.5) * .066, .60, .065), (s * .40 + (k - 1.5) * .072, .50, .012), .017, (0, -.01, .02)) for k in range(4)], "claw", "foot" + S)


@model
def cave():
    """The beast's den: a gnawed tunnel, a domed lair and a flooded way out. Inward runs along +Y (the game's -Z)."""
    def f(p):
        way = [(0, -2), (0, 1), (-3, 9), (2, 19), (0, 30), (0, 40)]
        d = None
        for a, b in zip(way, way[1:]):
            c = cap(p, (a[0], a[1], 1.0), (b[0], b[1], 1.0), 2.15, 2.15, (1, 1, .85))
            d = c if d is None else smin(d, c, .8)
        for a, b in zip([(0, 54), (4, 65), (2, 74)], [(4, 65), (2, 74), (2, 82)]):
            d = smin(d, cap(p, (a[0], a[1], 1.0), (b[0], b[1], 1.0), 2.3, 2.4, (1, 1, .85)), .8)
        q = (p - V(0, 47, 0)) / V(14, 14, 7.8)
        dome = (np.sqrt((q * q).sum(-1)) - 1) * 7.8
        d = smin(d, dome, 1.2)
        d = d + 1.5 * vnoise(p, .33, 4) + .55 * vnoise(p, 1.05, 5) + .16 * vnoise(p, 2.9, 6)
        return np.maximum(d, 0.10 * vnoise(p * V(1, 1, 0), .5, 7) + .05 * vnoise(p * V(1, 1, 0), 1.9, 8) - p[..., 2])
    vs, fs = surface_nets(f, (-17, -1.5, -.8), (17, 80, 9.5), .36)
    g = Geo()
    g.add(vs, [(v[0] * .3, v[1] * .3) for v in vs], [tuple(map(int, q[::-1])) for q in fs], "cave")
    g.obj("cave")


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for k in (args or list(M)):
        clear()
        M[k]()
        export(k)
