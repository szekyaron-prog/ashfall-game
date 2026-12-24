"""Prepares the Stag (assets/props/stag.glb and its textures) from "The Human Deer" by ceeleste,
Sketchfab, CC Attribution. Stands the creature in its own first pose, swells the belly around what it
swallowed, marks the hide that will tear, and builds what is inside.

blender -b --factory-startup -P tools/make_stag.py -- <fbx> <texture folder> <assets/props>
"""
import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector, noise

FBX, TEX, OUT = sys.argv[-3:]
K = 0.0262                               # metres for each unit of the source: 2.9 m to the antler tips
FLOOR = -85.4
MID = Vector((1.6, -50.0, 0.0))
BELLY, RAD = Vector((1.5, -52.5, -20.0)), Vector((14.0, 21.5, 22.5))
RENAME = {"C_Hip_J": "hips", "C_spine_01_J": "spine", "C_spine_02_J": "spine2", "C_spine_03_J": "chest", "C_spine_04_J": "chest2",
          "C_Neck_J": "neck", "C_Head_J": "head", "C_Top_skull_J": "skull", "C_jaw__J": "jaw", "C_base_tail_J": "tail1", "C_tail_01_J": "tail2", "C_tail_02_J": "tail3"}
for s in "LR":
    RENAME.update({s + "_shoulder_J": "arm" + s, s + "_elbow_J": "fore" + s, s + "_wrist_J": "wrist" + s, s + "_hand_J": "paw" + s,
                   s + "_upper_leg_J": "thigh" + s, s + "_knee_J": "shin" + s, s + "_ankle_J": "hock" + s, s + "_heel_J": "foot" + s, s + "_feet_J": "ball" + s, s + "_toe_J": "toe" + s})
for i in range(1, 7):
    RENAME["C_Tongue_0%d_J" % i] = "tongue%d" % i
for i in range(1, 15):
    RENAME["C_Bone_tail_%02d_J" % i] = "bone%d" % i


def smooth(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=FBX)
scene = bpy.context.scene
scene.frame_set(1)
arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")


def active(o, more=()):
    bpy.ops.object.select_all(action="DESELECT")
    for x in more:
        x.select_set(True)
    o.select_set(True)
    bpy.context.view_layer.objects.active = o


# ---- the first pose becomes the rest pose
meshes = [o for o in bpy.data.objects if o.type == "MESH"]
for o in meshes:
    active(o)
    for m in list(o.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)
active(arm)
bpy.ops.object.mode_set(mode="POSE")
bpy.ops.pose.armature_apply(selected=False)
bpy.ops.object.mode_set(mode="OBJECT")
arm.animation_data_clear()
for o in meshes:
    mw = o.matrix_world.copy()
    o.parent = None
    o.matrix_world = mw
arm.parent = None
for o in meshes + [arm]:
    active(o)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
for o in [o for o in bpy.data.objects if o.type not in ("MESH", "ARMATURE")]:
    bpy.data.objects.remove(o)

body = bpy.data.objects["Body_low"]
near = {}
kd = __import__("mathutils").kdtree.KDTree(len(body.data.vertices))
for v in body.data.vertices:
    kd.insert(v.co, v.index)
kd.balance()
for o in meshes:                         # loose pieces ride on the hide next to them
    if not o.vertex_groups:
        for v in o.data.vertices:
            _, i, _ = kd.find(v.co)
            for g in body.data.vertices[i].groups:
                n = body.vertex_groups[g.group].name
                (o.vertex_groups.get(n) or o.vertex_groups.new(name=n)).add([v.index], g.weight, "REPLACE")


# ---- the belly
def torn(p):
    """0 to 1: how surely this bit of hide goes when the belly bursts."""
    n = Vector((p.x - BELLY.x, p.y - BELLY.y, p.z - BELLY.z))
    n = Vector((n.x / RAD.x, n.y / RAD.y, n.z / RAD.z))
    if n.length < 0.6:
        return 0.0
    n.normalize()
    return smooth(0.05, 0.95, -n.z) * smooth(0.98, 0.55, abs(n.y))


LUMPS = [((-0.75, 0.25, -0.65), 0.30, 2.6), ((0.8, -0.1, -0.6), 0.27, 2.8), ((0.45, 0.5, -0.75), 0.2, 1.8), ((-0.5, -0.45, -0.75), 0.24, 2.2), ((0.05, 0.1, -1.0), 0.34, 2.0)]


def swell(p):
    d = p - BELLY
    n = Vector((d.x / RAD.x, d.y / RAD.y, d.z / RAD.z))
    r = n.length
    if r < 1e-4:
        return p.copy()
    q = BELLY + d / r if r < 1.0 else p.copy()
    if r < 1.25:                         # knees, an elbow, a skull, pressing out
        u = n.normalized()
        for at, w, h in LUMPS:
            q += u * h * math.exp(-((u - Vector(at).normalized()).length / w) ** 2)
        q += u * 0.5 * noise.noise(p * 0.3) * smooth(0.2, -0.4, u.z)
    return q


LIMBS = {"L_shoulder_J", "R_shoulder_J", "L_knee_J", "R_knee_J", "C_base_tail_J"}


def flank(p):
    """The armpits and groin belong to the belly too, though the limbs pull on them."""
    return smooth(9.0, 6.0, abs(p.x - 1.5)) * smooth(-34.0, -28.0, p.z)


core = {"C_Hip_J", "C_spine_01_J", "C_spine_02_J", "C_spine_03_J", "C_spine_04_J"}
for o in meshes:
    ids = {g.index for g in o.vertex_groups if g.name in core}
    if not ids:
        continue
    bm = bmesh.new()
    bm.from_mesh(o.data)
    dl = bm.verts.layers.deform.verify()
    limb = {g.index for g in o.vertex_groups if g.name in LIMBS}
    trunk = lambda v: sum(w * (1.0 if i in ids else flank(v.co)) for i, w in v[dl].items() if i in ids or i in limb)
    if o == body:
        inside = {v for v in bm.verts if trunk(v) > 0.4 and v.co.z < -6 and -76 < v.co.y < -26}
        bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if e.verts[0] in inside and e.verts[1] in inside], cuts=1, use_grid_fill=True, smooth=0.0)
    for v in bm.verts:
        w = smooth(0.35, 0.9, trunk(v)) * smooth(-84, -72, v.co.y)
        if w > 0:
            v.co = v.co.lerp(swell(v.co), w)
    if o == body:                        # ease the folds the push left behind
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        soft = [v for v in bm.verts if trunk(v) > 0.5 and torn(v.co) > 0.02]
        for _ in range(3):
            bmesh.ops.smooth_vert(bm, verts=soft, factor=0.4, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    if o == body:
        lost = [v for v in bm.verts if Vector(((v.co.x - BELLY.x) / RAD.x, (v.co.y - BELLY.y) / RAD.y, (v.co.z - BELLY.z) / RAD.z)).length < 0.93]
        print("STAG hide inside the belly:", len(lost), [([round(c, 1) for c in v.co], {body.vertex_groups[i].name: round(w, 2) for i, w in v[dl].items()}) for v in lost[::max(1, len(lost) // 6)]])
    bm.to_mesh(o.data)
    bm.free()


def paint(o, f):
    a = o.data.color_attributes.get("mask") or o.data.color_attributes.new("mask", "FLOAT_COLOR", "POINT")
    for v in o.data.vertices:
        a.data[v.index].color = f(v)
    o.data.color_attributes.active_color = a


for o in meshes:
    ids = {g.index for g in o.vertex_groups if g.name in core}

    def side(v):                         # after the push the hide lies on the ellipsoid
        n = v.co - BELLY
        return 1.0 if Vector((n.x / RAD.x, n.y / RAD.y, n.z / RAD.z)).length < 1.2 and v.co.z < -16 and abs(n.x) < 12 and n.y > -8 else 0.0

    def shade(v, ids=ids, side=side):
        w = sum(g.weight * (1.0 if g.group in ids else side(v)) for g in v.groups)
        t = torn(v.co) * smooth(0.5, 0.95, w)
        n = v.co - BELLY
        r = Vector((n.x / RAD.x, n.y / RAD.y, n.z / RAD.z))
        round_it = smooth(0.35, -0.5, r.normalized().z) * smooth(0.5, 0.95, w) * smooth(1.35, 1.1, r.length)
        return (t, round_it, 0.0, 1.0)
    paint(o, shade)

# ---- what is inside
Y = [("C_Hip_J", -68.0), ("C_spine_01_J", -56.0), ("C_spine_02_J", -46.0), ("C_spine_03_J", -36.0), ("C_spine_04_J", -28.0)]


def weigh(o):
    for v in o.data.vertices:
        y = v.co.y
        k = 0
        while k < len(Y) - 2 and y > Y[k + 1][1]:
            k += 1
        t = max(0.0, min(1.0, (y - Y[k][1]) / (Y[k + 1][1] - Y[k][1])))
        for n, w in ((Y[k][0], 1 - t), (Y[k + 1][0], t)):
            if w > 0:
                (o.vertex_groups.get(n) or o.vertex_groups.new(name=n)).add([v.index], w, "REPLACE")


def make(name, mat, verts, faces, uvs):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.materials.append(bpy.data.materials.get(mat) or bpy.data.materials.new(mat))
    layer = me.uv_layers.new(name="map1")
    for l in me.loops:
        layer.data[l.index].uv = uvs[l.vertex_index]
    for p in me.polygons:
        p.use_smooth = True
    o = bpy.data.objects.new(name, me)
    scene.collection.objects.link(o)
    weigh(o)
    paint(o, lambda v: (0, 0, 0, 1))
    return o


def tube(path, girth, sides=9):
    vs, fs, uv = [], [], []
    for i, p in enumerate(path):
        t = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        a = t.cross(Vector((0.3, 1, 0.2))).normalized()
        b = t.cross(a)
        for k in range(sides):
            c = math.tau * k / sides
            vs.append(p + (a * math.cos(c) + b * math.sin(c)) * girth(i / (len(path) - 1), c))
            uv.append((k / sides, i * 0.25))
    for i in range(len(path) - 1):
        for k in range(sides):
            a, b = i * sides + k, i * sides + (k + 1) % sides
            fs.append((a, a + sides, b + sides, b))
    for base in (0, (len(path) - 1) * sides):
        fs.append(tuple(range(base, base + sides)) if base else tuple(reversed(range(sides))))
    return vs, fs, uv


vs, fs, uv = [], [], []
RI, SE = 22, 30
for i in range(RI + 1):
    a = math.pi * i / RI
    for k in range(SE):
        c = math.tau * k / SE
        n = Vector((math.sin(a) * math.cos(c), math.cos(a), math.sin(a) * math.sin(c)))
        f = 0.9 + 0.05 * noise.noise(n * 2.6) - 0.03 * abs(math.sin(a * 11))
        vs.append(BELLY + Vector((n.x * RAD.x, n.y * RAD.y, n.z * RAD.z)) * f)
        uv.append((k / SE * 3, i / RI * 3))
for i in range(RI):
    for k in range(SE):
        a, b = i * SE + k, i * SE + (k + 1) % SE
        c = sum((Vector(vs[x]) for x in (a, b, a + SE, b + SE)), Vector()) / 4
        if torn(c) < 0.42:               # open where the hide will be gone
            fs.append((a, b, b + SE, a + SE))
new = [make("Cavity", "cavity", vs, fs, uv)]
bm = bmesh.new()
bm.from_mesh(new[0].data)
bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
for f in bm.faces:
    if f.normal.dot(BELLY - f.calc_center_median()) < 0:
        f.normal_flip()
bm.to_mesh(new[0].data)
bm.free()
for i, y in enumerate((-0.62, -0.38, -0.14, 0.1, 0.34, 0.58)):
    for side in (-1, 1):
        r = math.sqrt(1 - y * y)
        end = 2.35 + 0.28 * math.sin(i * 2.3 + side)
        path = []
        for j in range(15):
            a = 0.25 + (end - 0.25) * j / 14
            out = 0.84 + 0.22 * smooth(0.7, 1.0, j / 14)      # the broken ends stand outward
            path.append(BELLY + Vector((side * math.sin(a) * r * RAD.x * out, (y + 0.05 * math.sin(a * 2)) * RAD.y, math.cos(a) * r * RAD.z * out)))
        new.append(make("Rib", "rib", *tube(path, lambda t, c: 0.75 * (1 - 0.75 * smooth(0.86, 1.0, t)) * (1 + 0.25 * math.cos(2 * c)), 8)))
for i, (x, y, drop) in enumerate(((-3, -58, 15), (4, -46, 20), (0, -53, 9))):
    path = []
    for j in range(46):
        t = j / 45
        a = t * (13 + i * 2)
        path.append(BELLY + Vector((x + math.sin(a) * 5 * (1 - 0.4 * t), y - BELLY.y + math.cos(a * 0.73 + i) * 6, 4 - (22 + drop) * t + 1.6 * math.sin(a * 2.1))))
    new.append(make("Gut", "gut", *tube(path, lambda t, c: 1.15 * (1 + 0.22 * math.sin(t * 90)) * (1 - 0.5 * smooth(0.9, 1, t)), 9)))

# ---- into the game's space: metres, floor at zero, facing the game's forward
M = Matrix.Rotation(math.pi, 4, "Z") @ Matrix.Scale(K, 4) @ Matrix.Translation(Vector((-MID.x, -MID.y, -FLOOR)))
for o in meshes + new:
    o.data.transform(M)
arm.data.transform(M)
for b in arm.data.bones:
    b.name = RENAME.get(b.name, b.name)
for o in meshes + new:
    for g in o.vertex_groups:
        g.name = RENAME.get(g.name, g.name)

names = {"Deer_body1": "stag_body", "Deer_head1": "stag_head", "Hair_cards": "stag_hair", "hair_cards_v2": "stag_strands"}
for m in bpy.data.materials:
    m.name = names.get(m.name, m.name)
    m.use_nodes = True
    for n in list(m.node_tree.nodes):
        if n.type == "TEX_IMAGE":
            m.node_tree.nodes.remove(n)


def join(name, some):
    active(some[0], some)
    bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.name = o.data.name = name
    o.parent = arm
    md = o.modifiers.new("arm", "ARMATURE")
    md.object = arm
    for p in o.data.polygons:
        p.use_smooth = True
    return o


for o in meshes:
    bpy.context.view_layer.objects.active = o
hide = join("Stag", [body] + [o for o in meshes if o != body])
gore = join("Inside", new)
arm.name = arm.data.name = "Rig"
active(arm, [hide, gore])
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "stag.glb"), use_selection=True, export_animations=False, export_yup=True, export_image_format="NONE",
                          export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_tangents=False, export_def_bones=False, export_rest_position_armature=True)
print("STAG", len(hide.data.polygons), "faces,", len(hide.data.materials), [m.name for m in hide.data.materials])
for n in ("hips", "head", "armL", "wristL", "thighL", "footL", "ballL", "tail3"):
    print("BONE", n, [round(x, 2) for x in arm.data.bones[n].head_local])


# ---- textures
def pixels(name, size):
    i = bpy.data.images.load(os.path.join(TEX, name))
    i.colorspace_settings.name = "Non-Color"
    if i.size[0] != size:
        i.scale(size, size)
    a = np.empty(size * size * 4, np.float32)
    i.pixels.foreach_get(a)
    bpy.data.images.remove(i)
    return a.reshape(size, size, 4)


def save(name, a, quality=88):
    a[..., 3] = 1.0
    i = bpy.data.images.new(name, a.shape[1], a.shape[0], alpha=False)
    i.colorspace_settings.name = "Non-Color"
    i.pixels.foreach_set(a.ravel())
    i.filepath_raw = os.path.join(OUT, name + ".webp")
    i.file_format = "WEBP"
    i.save(quality=quality)


for part, pre, ao in (("body", "deer_body_12_Deer_body_", "deer_body_12-Deer_body-AO.png"), ("head", "deer_head_12.6_Deer_head_", "deer_head_12.6-Deer_head-AO.png")):
    save("stag_%s_c" % part, pixels(pre + "BaseColor.png", 2048))
    save("stag_%s_n" % part, pixels(pre + "Normal.png", 2048), 92)
    r = pixels(pre + "Roughness.png", 1024)
    o = pixels(ao, 1024)
    r[..., 0], r[..., 2] = o[..., 0], 0.0
    save("stag_%s_r" % part, r)
save("stag_hair", pixels("e5461b095dd2c30c57e303d39b2354ee07185b77.jpeg", 1024))
save("stag_strands", pixels("e8a18a34423c1a56737aa4c33dbca350.png", 512))
