"""Headless Blender: groom guide strands on the game body (video method: comb() + clumps)
and turn them into textured strand cards skinned to the body rig. Exports Hair_*.glb.
Run: /tmp/bv/bin/python build_hair.py STYLE"""
import bpy, sys, math, json, numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

REPO = "/home/user/ashfall-game/assets/characters/"
ATLAS = "/home/user/hair/hair_strands.png"

def norm(v): return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)

def load_body(sex):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=REPO + f"Body_Human_{sex}.glb")
    arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
    body = next(o for o in bpy.data.objects if o.name.startswith("Body"))
    eyes = next(o for o in bpy.data.objects if o.name.startswith("Eyes"))
    for o in list(bpy.data.objects):
        if o.type == 'MESH' and o.parent is None: bpy.data.objects.remove(o)
    return arm, body, eyes

def mesh_np(o):
    d = bpy.context.evaluated_depsgraph_get(); e = o.evaluated_get(d); m = e.to_mesh()
    V = np.array([o.matrix_world @ v.co for v in m.vertices]); F = [tuple(p.vertices) for p in m.polygons]; e.to_mesh_clear(); return V, F

def sample(V, F, n, rng, keep):
    T = np.array([(f[0], f[i], f[i + 1]) for f in F for i in range(1, len(f) - 1)]); A, B, C = V[T[:, 0]], V[T[:, 1]], V[T[:, 2]]
    k = keep((A + B + C) / 3); A, B, C = A[k], B[k], C[k]; cr = np.cross(B - A, C - A); ar = np.linalg.norm(cr, axis=1)
    i = rng.choice(len(ar), n, p=ar / ar.sum()); u, v = rng.random((2, n)); s = u + v > 1; u[s], v[s] = 1 - u[s], 1 - v[s]
    return A[i] + (B - A)[i] * u[:, None] + (C - A)[i] * v[:, None], norm(cr[i])

def comb(P, Nn, field, L, steps, bvh, clear, stiff, lift=.5, hug=None, hugk=.85):
    n = len(P); out = np.zeros((n, steps, 3)); out[:, 0] = P - Nn * .004; d = norm(Nn * lift + field(P, 0)); p = P.copy(); h = (L / (steps - 1))[:, None]
    for k in range(1, steps):
        s = k / (steps - 1); d = norm(d * (1 - stiff) + norm(field(p, s)) * stiff); q = p + d * h
        for i in range(n):
            loc, nr, _, dist = bvh.find_nearest(Vector(q[i]))
            if loc is None: continue
            c = (clear if np.isscalar(clear) else clear[i]) * min(1, s * 3); sg = (Vector(q[i]) - loc).dot(nr)
            if sg < c: q[i] = np.array(loc + nr * c)
            elif hug is not None and q[i][2] > hug and sg > c + .003: q[i] += (np.array(loc + nr * (c + .003)) - q[i]) * (hugk if np.isscalar(hugk) else hugk[i])
        d = norm(q - p); p = q; out[:, k] = p
    return out

class Cards:
    def __init__(s): s.V, s.UV, s.F, s.W = [], [], [], []
    def strip(s, pts, side, w0, w1, col, rng, root_w=1.):
        """One card along pts (k,3); side = unit width direction per point."""
        k = len(pts); base = len(s.V); seg = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]; t = seg / max(seg[-1], 1e-6)
        u0, u1 = col / 4 + .004, (col + 1) / 4 - .004
        for i in range(k):
            w = (w0 + (w1 - w0) * t[i]) * (root_w if i == 0 else 1) / 2
            for j, sg in enumerate((-1, 1)):
                s.V.append(pts[i] + side[i] * w * sg); s.UV.append((u0 if sg < 0 else u1, 1 - t[i])); s.W.append(t[i])
        for i in range(k - 1):
            a = base + 2 * i; s.F.append((a, a + 1, a + 3, a + 2))
    def obj(s, name, mat):
        m = bpy.data.meshes.new(name); m.from_pydata([tuple(v) for v in s.V], [], s.F); m.update()
        uv = m.uv_layers.new(name="UVMap"); ix = np.empty(len(m.loops), int); m.loops.foreach_get("vertex_index", ix)
        uv.data.foreach_set("uv", np.asarray(s.UV, np.float32)[ix].ravel())
        m.polygons.foreach_set("use_smooth", [True] * len(m.polygons)); m.materials.append(mat)
        o = bpy.data.objects.new(name, m); bpy.context.scene.collection.objects.link(o); return o

def hair_material(name, rough=.5, img=ATLAS):
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; b = nt.nodes["Principled BSDF"]
    t = nt.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(img, check_existing=True)
    nt.links.new(t.outputs["Color"], b.inputs["Base Color"]); nt.links.new(t.outputs["Alpha"], b.inputs["Alpha"])
    b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = 0.
    m.blend_method = 'CLIP' if hasattr(m, "blend_method") else None
    try: m.surface_render_method = 'DITHERED'
    except Exception: pass
    m.use_backface_culling = False; m["alpha_cut"] = .4
    return m

def skin(o, arm, groups):
    """groups: list of (bone, weights array per vertex)."""
    for bn, w in groups:
        g = o.vertex_groups.new(name=bn)
        for i, x in enumerate(w):
            if x > .001: g.add([i], float(x), 'REPLACE')
    o.parent = arm; md = o.modifiers.new("Armature", 'ARMATURE'); md.object = arm

def beard(S, V, F, E, yc, HC, bvh, arm, rng, style):
    M = np.array([E[0], E[1], E[2] - .0685]); mz = M[2] - E[2]; bl = S["beard"]
    def face(Cc, grow=0.):
        r = Cc - np.array([E[0], yc, E[2]]); x = abs(r[:, 0]); z = r[:, 2]
        line = np.interp(x, [0, .022, .036, .055, .068, .08], [mz + .017, mz + .017, mz - .002, mz + .020, mz + .050, .0]) + grow
        lip = (x / .027) ** 2 + ((z - mz) / .008) ** 2 < 1
        return (z < line) & (z > mz - .085 - grow) & (r[:, 1] < -.004 + grow) & ~lip
    # the comb pushes strands out of the head but the beard sits on the jaw/neck: same BVH works
    C = Cards()
    for li, (clr, frac) in enumerate([(.0, 1.), (.004, .8), (.008, .5)]):
        ng = int(S.get("beard_ng", 900) * frac); GP, GN = sample(V, F, ng, rng, face)
        mu = (GP[:, 2] > M[2] + .004) & (abs(GP[:, 0] - E[0]) < .034)
        def bf(p, s_):
            sx = np.sign(p[:, 0] - E[0])
            return np.stack([np.where(mu, sx * .7, -sx * .22 * s_), np.where(mu, -.25, -.28 + .1 * s_), np.where(mu, -1.0 - .5 * s_, -1.)], 1) + rng.normal(0, .08 * (1 + li), (len(p), 3))
        cx = np.clip(1 - abs(GP[:, 0] - E[0]) / .075, .3, 1); lo = np.clip((M[2] + .03 - GP[:, 2]) / .06, .35, 1)
        L = np.where(mu, .016, bl * cx * lo * 1.25) * rng.uniform(.8, 1.1, ng) * (1 + .12 * li)
        G = comb(GP, GN, bf, L, 7, bvh, .002 + clr, .45, .35)
        for i in range(ng):
            pts = G[i]; tg = norm(np.gradient(pts, axis=0)); out = norm(pts - np.array([E[0], yc, M[2]]))
            side = norm(np.cross(tg, out)); w = (.009 if mu[i] else .016) * rng.uniform(.8, 1.2)
            C.strip(pts, side, w, w * .6, int(rng.integers(0, 3)) if li else 3, rng)
    bm = hair_material("M_HairBeard_" + style, .55)
    b = C.obj("Beard_" + style, bm); skin(b, arm, [("mixamorig:Head", np.ones(len(C.V)))])
    # stubble/shadow layer under the beard, fading out at its edge
    T = [f for f in F if face(V[list(f)].mean(0)[None], .008)[0]]
    us = sorted({i for f in T for i in f}); mp = {j: i for i, j in enumerate(us)}
    cv = V[us] + norm(V[us] - np.array([E[0], yc, M[2]])) * .0008
    inside = np.array([face(V[[u]], -.006)[0] for u in us], float)
    cuv = np.stack([(cv[:, 0] - E[0]) * 20, 1 - np.clip(.25 + .75 * inside, 0, 1)], 1)
    cm = bpy.data.meshes.new("Stubble_" + style); cm.from_pydata([tuple(v) for v in cv], [], [tuple(mp[i] for i in f) for f in T]); cm.update()
    l = cm.uv_layers.new(name="UVMap"); ix = np.empty(len(cm.loops), int); cm.loops.foreach_get("vertex_index", ix); l.data.foreach_set("uv", cuv[ix].astype(np.float32).ravel())
    cm.polygons.foreach_set("use_smooth", [True] * len(cm.polygons)); cm.materials.append(hair_material("M_HairStubble_" + style, .7, "/home/user/hair/hair_cap.png"))
    st = bpy.data.objects.new("Stubble_" + style, cm); bpy.context.scene.collection.objects.link(st); skin(st, arm, [("mixamorig:Head", np.ones(len(cv)))])
    print("beard cards", len(C.F))
    return [b, st]

# ------------------------------------------------------------ styles
STYLES = {
    # gritty male: short, messy, swept back with loose strands falling forward
    "Male_Rough": dict(sex="Male", len=.11, ng=1500, layers=[(0., 1.), (.004, .9), (.008, .6)], w=(.013, .008), part=.0, back=.6, fwd_loose=.10, mess=.07, beard=None),
    "Male_Rough_Beard": dict(sex="Male", len=.085, ng=1500, layers=[(0., 1.), (.004, .9), (.008, .6)], w=(.013, .008), part=.0, back=.6, fwd_loose=.10, mess=.07, beard=.045, beard_ng=1500),
    # long, centre-parted, hanging past the jaw (the video's look, made filthy and tangled)
    "Male_Long": dict(sex="Male", mode="fall", len=.26, ng=1250, layers=[(0., 1.), (.004, .9), (.008, .7)], w=(.014, .008), fwd_loose=.0, mess=.09, beard=None),
    "Male_Long_Beard": dict(sex="Male", mode="fall", len=.26, ng=1250, layers=[(0., 1.), (.004, .9), (.008, .7)], w=(.014, .008), fwd_loose=.0, mess=.09, beard=.075, beard_ng=1800),
    # prison crop: a dark shaved cap and a few millimetres of stubble
    "Male_Shaved": dict(sex="Male", len=.006, ng=900, layers=[(0., 1.)], w=(.004, .003), fwd_loose=0, mess=.02, beard=None),
    "Female_Long": dict(sex="Female", mode="fall", len=.32, ng=1300, layers=[(0., 1.), (.004, .9), (.008, .7)], w=(.014, .008), fwd_loose=.0, mess=.05, beard=None),
    "Female_Short": dict(sex="Female", mode="fall", len=.13, ng=1600, layers=[(0., 1.), (.004, .9), (.008, .7)], w=(.013, .008), fwd_loose=.0, mess=.07, beard=None),
    "Female_Shaved": dict(sex="Female", len=.006, ng=900, layers=[(0., 1.)], w=(.004, .003), fwd_loose=0, mess=.02, beard=None),
}

def build(style):
    S = STYLES[style]; sex = S["sex"]; rng = np.random.default_rng(7)
    arm, body, eyes = load_body(sex)
    V, F = mesh_np(body); EV, _ = mesh_np(eyes)
    E = np.array([EV[:, 0].mean(), EV[:, 1].min() + .012, EV[:, 2].mean()]); yc = E[1] + .085
    HC = np.array([E[0], yc, E[2] + .01])
    bvh = BVHTree.FromPolygons([Vector(v) for v in V], F)
    HA = np.array([0, .45, .8, 1.05, 1.3, 1.55, 1.9, 2.4, 3.2]); HZ = np.array([.066, .064, .050, .028, -.005, .000, -.015, -.055, -.075])
    def scalp(C, grow=0.):
        r = C - np.array([E[0], yc, E[2]]); az = abs(np.arctan2(r[:, 0], -r[:, 1]))
        return (r[:, 2] > np.interp(az, HA, HZ) - grow) & (abs(r[:, 0]) < .09) & (r[:, 2] < .2)
    hm = hair_material("M_Hair_" + style)
    C = Cards(); ws = []
    # fill (cap) cards first: short dense cards lying flat on the scalp, column 3
    def field(p, s, mess):
        r = p - HC; nr = norm(r); n = len(p)
        top = np.clip((r[:, 2] - .015) / .05, 0, 1)[:, None]
        front = np.clip(-r[:, 1] / .06, 0, 1)[:, None]
        side = np.clip((np.abs(r[:, 0]) - .03) / .05, 0, 1)[:, None]
        back = np.stack([np.zeros(n), np.ones(n), np.zeros(n)], 1)
        down = np.tile([0, 0, -1.], (n, 1))
        out = np.stack([np.sign(r[:, 0]), np.zeros(n), np.zeros(n)], 1)
        up = np.tile([0, 0, 1.], (n, 1))
        # front/top swept back (and up a little at the hairline), sides back-and-down, nape down
        if S.get("mode") == "fall":
            sx = np.where(np.abs(r[:, 0]) < .004, np.sign(rng.normal(size=n)), np.sign(r[:, 0]))
            part = np.stack([sx, np.zeros(n), np.zeros(n)], 1)
            d = part * (1.3 * top + 1.6 * front) * (1 - s * .7) ** 2 + back * (.25 + .35 * (r[:, 1] > 0)[:, None]) * (1 - .5 * front) + down * (.25 + 1.6 * s)
        else:
            d = (back * (1.2 * top + .5) + up * front * .6 * (1 - s) + down * (1 - top) * 1.1 + out * side * .25) 
        d = d - nr * (d * nr).sum(1, keepdims=True) * .9
        return norm(d + rng.normal(0, mess, d.shape) * (s > .3))
    def length(GP):
        r = GP - HC; top = np.clip((r[:, 2] - .0) / .06, 0, 1)
        if S.get("mode") == "fall": return S["len"] * (.8 + .2 * top)
        return S["len"] * (.45 + .55 * top)
    for li, (clr, frac) in enumerate(S["layers"]):
        ng = int(S["ng"] * frac)
        GP, GN = sample(V, F, ng, rng, lambda c: scalp(c, .004 * li))
        rr = GP - np.array([E[0], yc, E[2]]); edge = np.clip((rr[:, 2] - np.interp(abs(np.arctan2(rr[:, 0], -rr[:, 1])), HA, HZ)) / .02, 0, 1)
        L = length(GP) * rng.uniform(.8, 1.1, ng) * (1 + .15 * li) * (.5 + .5 * edge)
        loose = rng.random(ng) < S["fwd_loose"] * (li == 2)
        steps = 8 if S["len"] < .15 else 11
        G = comb(GP, GN, lambda p, s: field(p, s, S["mess"] * (1 + li * .7)), L, steps, bvh, rng.uniform(.0015, .003, ng) + clr, .55, .12, hug=-9, hugk=np.where(loose, .1, .7 - .2 * li))
        for i in range(ng):
            pts = G[i]; tg = norm(np.gradient(pts, axis=0)); out = norm(pts - HC)
            side = norm(np.cross(tg, out)); twist = rng.normal(0, .08)
            side = norm(side + out * twist)
            col = 3 if li == 0 else int(rng.integers(0, 3))
            w0, w1 = S["w"]; sc = rng.uniform(.8, 1.25) * (1.25 if li == 0 else 1)
            sc *= .45 + .55 * edge[i]
            C.strip(pts, side, w0 * sc, w1 * sc, col, rng)
    # flyaways: a sparse outer layer of thin, messier strands so the outline isn't a hard shell
    nf = int(S["ng"] * .14)
    GP, GN = sample(V, F, nf, rng, lambda c: scalp(c, .004))
    L = length(GP) * rng.uniform(.9, 1.2, nf)
    G = comb(GP, GN, lambda p, s: field(p, s, S["mess"] * 3.2), L, 8 if S["len"] < .15 else 11, bvh, rng.uniform(.010, .016, nf), .55, .12, hug=-9, hugk=np.full(nf, .25))
    for i in range(nf):
        pts = G[i]; tg = norm(np.gradient(pts, axis=0)); out = norm(pts - HC); side = norm(np.cross(tg, out))
        w0, w1 = S["w"]; C.strip(pts, side, w0 * .35, w1 * .3, 0, rng)
    hair = C.obj("Hair_" + style, hm)
    nv = len(C.V); skin(hair, arm, [("mixamorig:Head", np.ones(nv))])
    objs = [hair]
    # scalp tint: a dark cap just above the skin so gaps never show bald skin
    cap_m = hair_material("M_HairCap_" + style, .7, "/home/user/hair/hair_cap.png")
    T = [f for f in F if scalp(V[list(f)].mean(0)[None], .014)[0]]
    us = sorted({i for f in T for i in f}); mp = {j: i for i, j in enumerate(us)}
    cv = V[us] + norm(V[us] - HC) * .0012
    r = cv - np.array([E[0], yc, E[2]]); az = np.arctan2(r[:, 0], -r[:, 1]); dh = r[:, 2] - np.interp(abs(az), HA, HZ)
    cuv = np.stack([az * 2.5, 1 - np.clip((dh + .010) / .035, 0, 1)], 1)
    cm = bpy.data.meshes.new("HairCap_" + style); cm.from_pydata([tuple(v) for v in cv], [], [tuple(mp[i] for i in f) for f in T]); cm.update()
    l = cm.uv_layers.new(name="UVMap"); ix = np.empty(len(cm.loops), int); cm.loops.foreach_get("vertex_index", ix); l.data.foreach_set("uv", cuv[ix].astype(np.float32).ravel())
    cm.polygons.foreach_set("use_smooth", [True] * len(cm.polygons)); cm.materials.append(cap_m)
    cap = bpy.data.objects.new("HairCap_" + style, cm); bpy.context.scene.collection.objects.link(cap)
    skin(cap, arm, [("mixamorig:Head", np.ones(len(cv)))]); objs.append(cap)
    if S.get("beard"):
        objs += beard(S, V, F, E, yc, HC, bvh, arm, rng, style)
    print(style, "cards", len(C.F), "quads", "verts", nv)
    return arm, objs

def export(style, arm, objs):
    for o in bpy.data.objects: o.select_set(False)
    for o in objs + [arm]: o.select_set(True)
    for o in bpy.data.objects:
        if o.type == 'MESH' and o not in objs: o.hide_set(True); o.hide_render = True
    out = f"/home/user/hair/out/Hair_{style}.glb"
    bpy.ops.export_scene.gltf(filepath=out, use_selection=True, export_animations=False, export_skins=True, export_morph=False,
                              export_image_format='WEBP', export_tangents=True, export_yup=True)
    print("wrote", out)

if __name__ == "__main__":
    import os; os.makedirs("/home/user/hair/out", exist_ok=True)
    st = sys.argv[-1]; arm, objs = build(st); export(st, arm, objs)
