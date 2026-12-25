"""Severed goat heads to hang from a rope, all made from nothing: three of them, each with its hair as a second mesh.
  blender --background --factory-startup --python tools/make_goats.py [-- PICTURE.png]
The knot of the rope is at the origin, the head looks to -Y here, which is +Z in the game. See scripts/world/goat_head.gd."""
import bpy, math, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from solids import *

KNOT = V(0, .012, .15)
TAGS = ("hide", "wet", "horn", "bone", "eye", "rope", "hair")
MATS = {k: bpy.data.materials.new(k) for k in TAGS}


def flat(shape, by):
    """The same solid, made wider or narrower."""
    by = V(*by)
    return lambda p: shape(p / by) * by.min()


def head(q):
    """q: which cheek has rotted away."""
    add = [(ball((0, 0, 0), (.050, .068, .055)), .01), (ball((0, -.055, .008), (.049, .046, .038)), .02)]
    for i in range(9):
        t = i / 8; add.append((ball((0, -.07 - .112 * t, -.010 - .046 * t), (.038 - .0145 * t, .03, .045 - .0165 * t)), .018))
    add += [(ball((0, -.191, -.056), (.0245, .0165, .0205)), .012), (ball((0, -.186, -.074), (.0205, .0165, .0105)), .009)]
    for i in range(8):                                       # the lower jaw, hanging open
        t = i / 7; add.append((ball((0, -.035 - .127 * t, -.063 - .046 * t), (.033 - .0165 * t, .026, .027 - .0145 * t)), .013))
    for i in range(7):                                       # the neck
        t = i / 6; add.append((ball((0, .028 + .06 * t, -.03 - .2 * t), (.050 + .016 * t, .064 + .012 * t, .05)), .03))
    for s in (-1, 1):
        add += [(ball((s * .036, -.05, .024), (.014, .026, .010)), .01), (ball((s * .0385, -.056, .007), (.0165, .0185, .0165)), .006), (ball((s * .034, -.078, -.022), (.011, .038, .014)), .014), (stick((s * .022, .0, .035), (s * .026, .004, .062), .021, .019), .012)]
        for i in range(18):                                  # ears, hanging
            t = i / 17; add.append((ball((s * (.044 + .082 * t), .020 + .008 * t, .014 - .05 * t - .045 * t * t), (.009, .010 + .0165 * math.sin(math.pi * min(1, .16 + t * .82)), .009)), .009))
    whole = solid(add)
    cut = [flat(stick((0, -.108, -.0785), (0, -.23, -.0925), .0028, .0082), (3, 1, 1)), ball((q * .040, -.102, -.060), (.0165, .027, .0135)), ball((-q * .062, .07, -.13), (.018, .02, .03))]
    for s in (-1, 1):
        cut += [ball((s * .056, -.058, .0062), (.0165, .0125, .0058)), ball((s * .0135, -.206, -.052), (.0042, .0075, .0052))]
        cut += [ball((s * (.053 + .068 * t), .007 + .008 * t, .010 - .043 * t - .034 * t * t), (.009, .0085, .008)) for t in np.linspace(0, 1, 12)]
    skin = solid(add, cut, .0035)

    def f(p):                                                # torn off, not sawn
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        rag = .013 * np.sin(x * 95 + 1.3) * np.sin(y * 80) + .008 * np.sin(x * 210 + y * 170) + .006 * np.sin(y * 310 + 2)
        stump = -.178 + rag + .35 * (y - .07) + np.clip(.05 - np.hypot(x, y - .078), 0, 1) * .55 - z
        return np.maximum(skin(p), stump)
    return whole, f


def tint(p, n, whole, coat, q):
    """Colours of the skin, and which of it is raw."""
    noise = lambda k, s: .5 + .5 * np.sin(p[:, 0] * k + s + 2 * np.sin(p[:, 1] * k * .7)) * np.sin(p[:, 2] * k * .9 + 1.7 * np.sin(p[:, 0] * k * .6 + s))
    x, y, z = p.T
    deep = whole(p) < -.0035
    socket = np.hypot(y + .057, z - .006) < .0175
    c = np.tile(V(*coat), (len(p), 1)) * (.65 + .5 * noise(60, 0)[:, None]) * (.85 + .3 * rng.random((len(p), 1)))
    snout = np.clip((-y - .165) / .025, 0, 1)[:, None]
    c = c * (1 - .75 * snout) + V(.035, .024, .022) * .75 * snout
    blood = np.clip((-.115 - z + .035 * noise(70, 2) - .02) / .035, 0, 1) * (y > -.01)
    blood = np.maximum(blood, np.clip(1 - np.hypot(y + .165, z + .092) / .035, 0, 1) * (.4 + .6 * noise(120, 1)))
    blood = np.maximum(blood, .9 * (np.abs(y + .058 + .004 * np.sin(z * 200)) < .006) * (z < .0) * (z > -.07) * (np.abs(x) > .02))      # it has wept
    blood = np.maximum(blood, np.clip(1 - np.linalg.norm(p - V(q * .040, -.102, -.060), axis=1) / .036, 0, 1))
    c = c * (1 - .9 * blood[:, None]) + V(.075, .006, .004) * .9 * blood[:, None]
    meat = V(.20, .018, .014) * (1 - noise(150, 3)[:, None]) + V(.055, .006, .008) * noise(150, 3)[:, None]
    fat = noise(230, 5)[:, None] > .86
    meat = np.where(fat, V(.30, .19, .12), meat)
    c = np.where((deep & ~socket)[:, None], meat, c)
    c = np.where((deep & socket)[:, None], V(.05, .012, .01), c)
    ear = (np.abs(x) > .056) & deep & (z > -.08) & (y < .05) & (y > -.03)
    c = np.where(ear[:, None], V(.09, .045, .04), c)
    return c, (deep & ~ear) | (blood > .8), blood


def paint(ob, cols, tags):
    me = ob.data
    a = me.color_attributes.get("Color") or me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    a.data.foreach_set("color", np.hstack((np.clip(cols, 0, 1), np.ones((len(cols), 1)))).astype(np.float32).ravel()); me.color_attributes.active_color = a
    used = sorted(set(tags)); me.materials.clear()
    for k in used: me.materials.append(MATS[k])
    me.polygons.foreach_set("material_index", [used.index(k) for k in tags]); me.shade_smooth()
    return ob


def raw_mesh(name, pts, faces, cols, tag):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(p) for p in pts], [], faces); me.update()
    ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob)
    return paint(ob, np.array(cols), [tag] * len(faces))


def tube(name, line, radii, cols, tag, seg=10, oval=1.0):
    """A tube along a line, closed at its end."""
    line = np.array(line); pts, faces, cc = [], [], []; side = V(1, 0, 0)
    for i, c in enumerate(line):
        d = line[min(i + 1, len(line) - 1)] - line[max(i - 1, 0)]; d /= np.linalg.norm(d)
        side = side - d * (side @ d); side /= np.linalg.norm(side); up = np.cross(d, side)
        for k in range(seg):
            a = 2 * math.pi * k / seg; pts.append(c + radii[i] * (side * math.cos(a) * oval + up * math.sin(a))); cc.append(cols[i])
    for i in range(len(line) - 1):
        for k in range(seg): faces.append((i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k))
    faces += [tuple(range(seg - 1, -1, -1)), tuple((len(line) - 1) * seg + k for k in range(seg))]
    return raw_mesh(name, pts, faces, cc, tag)


def horn(s, kind, snapped):
    """kind: how far it bends back, out, how much it twists, and its length."""
    back, wide, twist, L = kind; n = 64; p = V(s * .026, .004, .055); line, rr, cc = [], [], []
    for i in range(n):
        t = i / (n - 1)
        e = math.radians(78 - back * t); o = math.radians(wide + twist * math.sin(t * 5))
        line.append(p.copy()); p = p + V(s * math.sin(o) * .9, math.cos(e) * math.cos(o), math.sin(e) * math.cos(o)) * L / n
        ridge = (t * 24) % 1; r = .0275 * (1 - t) ** .8 + .002
        rr.append(r * (1 + (.13 * ridge - .05) * (1 - t))); cc.append(V(.075, .06, .045) * (.45 + .8 * ridge) * (1 - .45 * t))
        if snapped and t > .42: rr[-1] *= .75; break
    ob = tube("horn", line, rr, cc, "horn", 11, .78)
    return ob, line


def hairs(name, me, whole, coat, q, count):
    """Clumps of coarse hair, combed back and down, long on the neck and under the chin."""
    V3 = np.array([v.co[:] for v in me.vertices]); N3 = np.array([v.normal[:] for v in me.vertices]); C3 = np.array([d.color[:3] for d in me.color_attributes["Color"].data])
    tri = np.array([f.vertices[:3] for f in me.polygons]); area = np.array([f.area for f in me.polygons])
    x, y, z = V3[tri].mean(1).T
    neck = np.clip((y + .005) / .04, 0, 1) * np.clip((-.0 - z) / .05, 0, 1)
    beard = (y < -.118) & (y > -.168) & (z < -.112) & (np.abs(x) < .013)
    fore = (np.abs(x) < .026) & (z > .035) & (y < .0) & (y > -.075)
    dense = area * (1 + 1.2 * neck + 16 * beard + 4 * fore) * (y > -.192)
    pick = rng.choice(len(tri), count, p=dense / dense.sum())
    w = rng.dirichlet((1, 1, 1), count)[..., None]; p = (V3[tri[pick]] * w).sum(1); n = (N3[tri[pick]] * w).sum(1); n /= np.linalg.norm(n, axis=1, keepdims=True); base = (C3[tri[pick]] * w).sum(1)
    ok = (whole(p) > -.002) & ((np.hypot(p[:, 1] + .057, (p[:, 2] - .0062) * 1.5) > .0135) | (np.abs(p[:, 0]) < .03)); p, n, base, pick = p[ok], n[ok], base[ok], pick[ok]
    far = (neck + beard + fore)[pick].clip(0, 1)[:, None]; L = (.0105 + .036 * neck + .068 * beard + .026 * fore)[pick] * rng.uniform(.55, 1.35, len(p))
    comb = np.stack((0 * L, .75 - 1.2 * beard[pick] - 1.6 * fore[pick] - .55 * neck[pick], -.35 - 1.2 * neck[pick] - 2 * beard[pick] - .3 * fore[pick]), 1) + rng.normal(0, 1, (len(p), 3)) * (.17 + .12 * far * (1 - .85 * beard[pick][:, None]))
    comb[:, 0] -= 9 * p[:, 0] * beard[pick]
    loose = 1 - .8 * beard[pick][:, None]; comb -= loose * n * (comb * n).sum(1)[:, None]; comb /= np.linalg.norm(comb, axis=1, keepdims=True)
    side = np.cross(comb, n); side = side * np.cos(a := rng.uniform(-.9, .9, len(p)))[:, None] + n * np.sin(a)[:, None]
    half = (rng.uniform(.0005, .0011, len(p)) * (1 + 14 * L))[:, None]; L = L[:, None]
    lift = (.13 + .15 * far) * loose; m = p + (comb * .95 + n * lift) * L * .5; e = p + (comb * 1.05 + n * lift * .6) * L + V(0, 0, -1) * L * .28
    r = p - n * .0012; pts = np.stack((r - side * half, r + side * half, m - side * half * .8, m + side * half * .8, e), 1).reshape(-1, 3)
    shade = rng.uniform(.6, 1.5, (len(p), 1)); cols = np.stack((base * .5, base * .5, base * shade * .9, base * shade * .9, base * shade * 1.3), 1).reshape(-1, 3)
    faces = [f for i in range(len(p)) for f in ((5 * i, 5 * i + 1, 5 * i + 3, 5 * i + 2), (5 * i + 2, 5 * i + 3, 5 * i + 4))]
    ob = raw_mesh(name, pts, faces, cols, "hair")
    soft = n + comb * .25 + rng.normal(0, .16, n.shape); soft /= np.linalg.norm(soft, axis=1, keepdims=True)
    ob.data.normals_split_custom_set_from_vertices(np.repeat(soft, 5, 0).tolist()); return ob


def goat(name, coat, kinds, q, snapped=0):
    whole, f = head(q)
    ob = build("skin", f, (-.17, -.27, -.27), (.17, .19, .1), .0026, 9000)
    me = ob.data; p = np.array([v.co[:] for v in me.vertices]); n = np.array([v.normal[:] for v in me.vertices])
    c, raw, _ = tint(p, n, whole, coat, q)
    paint(ob, c, ["wet" if raw[list(g.vertices)].mean() > .5 else "hide" for g in me.polygons])
    hair = hairs(name + "_hair", me, whole, coat, q, 13000)
    parts = [ob]
    for s, k in ((-1, kinds[0]), (1, kinds[1])):
        h, line = horn(s, k, snapped == s); parts.append(h)
        # the rope: twice round the horn, and up to the knot
        d = line[7] - line[3]; d /= np.linalg.norm(d); a = np.cross(d, V(0, 1, 0)); a /= np.linalg.norm(a); b = np.cross(d, a)
        loop = [line[5] + d * (.013 * t - .008) + (a * math.cos(t * 4 * math.pi) + b * math.sin(t * 4 * math.pi)) * .0285 for t in np.linspace(0, 1, 26)]
        loop += [loop[-1] * (1 - t) + KNOT * t for t in (.25, .6, 1)]
        parts.append(tube("rope", loop, [.0042] * len(loop), [V(.10, .075, .045) * (.6 + .5 * (i % 2)) for i in range(len(loop))], "rope", 5))
        bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=24, radius=.0138, location=(s * .0385, -.0575, .0062)); e = bpy.context.object
        bpy.ops.object.transform_apply(); ev = np.array([v.co[:] for v in e.data.vertices]) - V(s * .0385, -.0575, .0062)
        pupil = (np.abs(ev[:, 2] + .001) < .0026) & (np.abs(ev[:, 1]) < .0078); iris = np.hypot(ev[:, 1], ev[:, 2]) < .0105
        parts.append(paint(e, np.where(pupil[:, None], V(.03, .032, .036), np.where(iris[:, None], V(.17, .15, .095), V(.12, .05, .04))), ["eye"] * len(e.data.polygons)))
        for i in range(12 if s == q else 0):                 # the back teeth, where the cheek is gone
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=1, location=(s * (.0262 - .0008 * (i % 6)), -.081 - .0085 * (i % 6), -.0545 - .002 * (i % 6) - .0125 * (i // 6))); e = bpy.context.object
            e.scale = (.0045, .0043, .0068); bpy.ops.object.transform_apply(); parts.append(paint(e, np.tile(V(.34, .27, .15) * rng.uniform(.6, 1), (len(e.data.vertices), 1)), ["bone"] * len(e.data.polygons)))
    for i in range(6):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=1, location=((i - 2.5) * .0046, -.172 + abs(i - 2.5) * .0025, -.0965)); e = bpy.context.object
        e.scale = (.0023, .002, .0055); bpy.ops.object.transform_apply(); parts.append(paint(e, np.tile(V(.36, .29, .17), (len(e.data.vertices), 1)), ["bone"] * len(e.data.polygons)))
    lick = [V(0, -.10, -.079), V(.002, -.125, -.084), V(q * .006, -.152, -.0885), V(q * .015, -.170, -.094), V(q * .023, -.174, -.108), V(q * .0265, -.170, -.126), V(q * .027, -.166, -.140)]
    line = [lick[i] * (1 - t) + lick[i + 1] * t for i in range(6) for t in (0, .33, .66)] + [lick[-1]]
    parts.append(tube("tongue", line, [.0050 * min(1, 1.25 * math.sin(math.pi * (.35 + .62 * i / 18)) + .15) for i in range(19)], [V(.20, .055, .06) * (1 - .5 * i / 18) for i in range(19)], "wet", 10, 2.1))
    spine = [V(0, .078, -.13 - .012 * i) + V(.002 * math.sin(i), .0015 * i, 0) for i in range(9)]
    parts.append(tube("spine", spine, [.0125 + .004 * (i % 3 == 0) for i in range(9)], [V(.30, .2, .13) * (1 - .06 * i) - V(0, .05, .05) for i in range(9)], "bone", 9))
    parts.append(tube("pipe", [V(.006, .036, -.12), V(.006, .037, -.17), V(.008, .036, -.207)], [.011, .011, .0125], [V(.28, .10, .08)] * 3, "wet", 10))
    for i in range(13):                                      # what hangs out of it
        a = rng.uniform(0, 2 * math.pi); r = rng.uniform(.012, .052); p0 = V(r * math.cos(a), .08 + r * math.sin(a), -.15); L = rng.uniform(.05, .13)
        ln = [p0 + V(.007 * math.sin(3 * t + i), .007 * math.sin(4 * t + 2 * i), -L * t) for t in np.linspace(0, 1, 7)]
        parts.append(tube("rag", ln, [rng.uniform(.003, .0065) * (1 - .75 * t) for t in np.linspace(0, 1, 7)], [V(.15, .012, .01) * (1 - .5 * t) for t in np.linspace(0, 1, 7)], "wet", 5, rng.uniform(1, 2.2)))
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts: o.select_set(True)
    bpy.context.view_layer.objects.active = ob; bpy.ops.object.join(); ob.name = ob.data.name = name; ob.data.validate()
    for o in (ob, hair): o.data.transform(__import__("mathutils").Matrix.Translation(-KNOT))
    print("GOAT", name, len(ob.data.vertices), "points", sum(len(g.vertices) - 2 for g in ob.data.polygons), "tris, hair", sum(len(g.vertices) - 2 for g in hair.data.polygons)); return ob, hair


for o in list(bpy.data.objects): bpy.data.objects.remove(o)
A = (150, 10, 0, .46); B = (105, 26, 16, .40); C = (185, 20, 6, .52)
out = [goat("goat_a", (.030, .024, .021), (A, A), 1), goat("goat_b", (.21, .17, .125), (B, B), -1), goat("goat_c", (.085, .046, .024), (C, C), 1, 1)]
path = os.path.join(HERE, "..", "assets", "props", "goat_heads.glb")
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_yup=True)
print("GOATS", os.path.getsize(path) // 1024, "KB")
if "--" in sys.argv:
    rough = {"hide": .8, "wet": .22, "horn": .5, "bone": .45, "eye": .12, "rope": .95, "hair": .55}
    for k, m in MATS.items():
        m.use_nodes = True; n = m.node_tree; v = n.nodes.new("ShaderNodeVertexColor"); v.layer_name = "Color"; b = n.nodes["Principled BSDF"]
        n.links.new(v.outputs[0], b.inputs["Base Color"]); b.inputs["Roughness"].default_value = rough[k]
    for i, pair in enumerate(out):
        for o in pair: o.location = ((i - 1) * .52, 0, 0); o.rotation_euler = (.25, 0, (-1.0, .5, 1.2)[i])
    vec = __import__("mathutils").Vector; D = bpy.data
    for at, e, col in (((-1.2, -1.6, 1.2), 34, (1, .95, .9)), ((1.8, .8, .8), 40, (.6, .75, 1)), ((0, -2, -1), 5, (1, 1, 1))):
        l = D.objects.new("l", D.lights.new("l", "AREA")); l.data.energy = e; l.data.size = .6; l.data.color = col; l.location = at; bpy.context.collection.objects.link(l); l.rotation_euler = (vec((0, 0, -.1)) - l.location).to_track_quat("-Z", "Y").to_euler()
    c = D.objects.new("c", D.cameras.new("c")); bpy.context.collection.objects.link(c); c.location = (0, -1.75, -.07); c.rotation_euler = (math.radians(89), 0, 0); c.data.lens = 44
    s = bpy.context.scene; s.camera = c; s.render.engine = "CYCLES"; s.cycles.samples = 40; s.cycles.device = "CPU"; s.render.resolution_x, s.render.resolution_y = 1700, 900; s.render.filepath = sys.argv[-1]; bpy.ops.render.render(write_still=True)