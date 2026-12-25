"""Soft unions of simple solids, turned into meshes: used by make_bones.py and make_goats.py."""
import bpy, math
import numpy as np
import openvdb as vdb

rng = np.random.default_rng(5)
V = lambda *a: np.array(a, float)


def ball(c, r):
    c, r = V(*c), V(*r) if np.ndim(r) else V(r, r, r)
    def f(p):
        q = np.linalg.norm((p - c) / r, axis=-1); g = np.linalg.norm((p - c) / r ** 2, axis=-1)
        return q * (q - 1) / np.maximum(g, 1e-9)
    return f


def stick(a, b, ra, rb):
    a, b = V(*a), V(*b)
    def f(p):
        t = np.clip(((p - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1)
        return np.linalg.norm(p - a - t[..., None] * (b - a), axis=-1) - (ra + (rb - ra) * t)
    return f


def solid(add, cut=(), k=.01):
    """add: (shape, softness) one after another, then the hollows."""
    def f(p):
        d = None
        for s, q in add:
            e = s(p)
            if d is None: d = e; continue
            h = np.clip(.5 + .5 * (e - d) / q, 0, 1); d = e * (1 - h) + d * h - q * h * (1 - h)
        for s in cut:
            e = -s(p); h = np.clip(.5 + .5 * (d - e) / k, 0, 1); d = e * (1 - h) + d * h + k * h * (1 - h)
        return d + .0011 * np.sin(p[..., 0] * 210 + 3 * np.sin(p[..., 1] * 90)) * np.sin(p[..., 2] * 170 + p[..., 1] * 130)
    return f


def build(name, f, lo, hi, vox, tris, dark=1.0):
    lo, hi = V(*lo), V(*hi); n = np.ceil((hi - lo) / vox).astype(int)
    g = np.stack(np.meshgrid(*[lo[i] + vox * np.arange(n[i]) for i in range(3)], indexing="ij"), -1)
    grid = vdb.FloatGrid(); grid.copyFromArray(f(g).astype(np.float32))
    pts, _, quads = grid.convertToPolygons(isovalue=0.0, adaptivity=0.0)
    pts = pts * vox + lo; me = bpy.data.meshes.new(name); me.from_pydata(pts.tolist(), [], quads.tolist())
    ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob); bpy.context.view_layer.objects.active = ob
    q = np.asarray(quads); vol = np.einsum("ij,ij->i", pts[q[:, 0]], np.cross(pts[q[:, 1]], pts[q[:, 2]])).sum()
    if vol < 0: me.flip_normals()
    m = ob.modifiers.new("d", "DECIMATE"); m.ratio = min(1, tris / (2 * len(quads))); bpy.ops.object.modifier_apply(modifier="d")
    me = ob.data; me.shade_smooth()
    p = np.array([v.co[:] for v in me.vertices]); nn = np.array([v.normal[:] for v in me.vertices]); size = (hi - lo).max()
    hole = np.clip(1 - np.minimum(f(p + nn * size * .035) / (size * .035), f(p + nn * size * .08) / (size * .08)), 0, 1)   # how shut in it is
    spot = .5 + .5 * np.sin(p[:, 0] * 41 + 2 * np.sin(p[:, 1] * 33)) * np.sin(p[:, 2] * 37 + p[:, 1] * 29)
    c = V(.50, .43, .31) * (1 - .3 * spot[:, None]) * (.93 + .14 * rng.random((len(p), 1)))
    c = c * (1 - np.clip(hole * 1.5, 0, 1)[:, None] ** 1.3 * V(.86, .89, .92) * dark)
    a = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT"); a.data.foreach_set("color", np.hstack((c, np.ones((len(p), 1)))).astype(np.float32).ravel())
    me.color_attributes.active_color = a
    print("BONE", name, len(me.vertices), "points", len(me.polygons), "faces", "size", np.ptp(p, 0).round(3)); return ob
