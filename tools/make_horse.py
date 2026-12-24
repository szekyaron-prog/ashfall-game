"""Turns the galloping horse statue ("Horse running" by verena stabel, CC BY 4.0) into a light, calm, breathing horse.
blender --background --factory-startup --python make_horse.py -- HORSE_LOW.blend TEXTURE_DIR OUT_DIR [preview.png]
HORSE_LOW.blend holds the parts of the original, thinned out, without the plinth."""
import bpy, sys, math
import numpy as np
from mathutils import Vector as V, Matrix, Quaternion as Q

A = [a.replace("\\", "/") for a in sys.argv[sys.argv.index("--") + 1:]]
bpy.ops.wm.open_mainfile(filepath=A[0])
D = bpy.data.objects
P = {"body": D["horsi_all2.004"], "mane": D["horsi_all2.005"], "tail": D["horsi_all2.002"], "ears": D["horsi_all2.003"], "eyes": D["horsi_all2"]}
body = P["body"]
for o in P.values():
    o.data.validate()
co = np.empty(len(body.data.vertices) * 3, np.float32)
body.data.vertices.foreach_get("co", co)
co = co.reshape(-1, 3)


def side(y, z, s):
    """How far out the leg is at this height."""
    k = (np.hypot(co[:, 1] - y, co[:, 2] - z) < 0.22) & (co[:, 0] * s > 0.02)
    return float(np.median(co[k, 0])) if k.any() else 0.45 * s


J = {"hl": [(-5.8, 4.3), (-5.55, 2.85), (-6.05, 1.1), (-5.0, -0.12), (-4.2, -0.6)], "hr": [(-6.2, 4.2), (-6.5, 2.4), (-8.1, 1.4), (-8.95, 0.12), (-9.55, -0.5)],
     "fl": [(-0.95, 4.6), (-0.9, 3.35), (0.95, 2.85), (1.5, 1.85), (1.72, 1.1)], "fr": [(-0.95, 4.6), (-0.9, 3.35), (1.05, 2.55), (2.1, 1.8), (2.65, 1.3)]}
# where those joints are when the horse stands and rests (lengths are kept from the statue)
STAND = {"hl": [(0.12, -1), (-0.42, -1), (0.03, -1), (0.62, -1)], "hr": [(0.02, -1), (-0.5, -1), (-0.06, -1), (0.55, -1)],
         "fl": [(0.03, -1), (0.03, -1), (0.0, -1), (0.5, -1)], "fr": [(-0.02, -1), (0.1, -1), (0.06, -1), (0.55, -1)]}
arm = bpy.data.armatures.new("Horse")
rig = bpy.data.objects.new("Horse", arm)
bpy.context.scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="EDIT")


def bone(n, a, b, parent=None, join=False):
    e = arm.edit_bones.new(n)
    e.head, e.tail = a, b
    e.roll = 0
    if parent:
        e.parent = arm.edit_bones[parent]
        e.use_connect = join
    return e


bone("root", (0, -5.9, 4.7), (0, -4.0, 4.7))
bone("loin", (0, -4.0, 4.7), (0, -1.6, 4.9), "root", True)
bone("chest", (0, -1.6, 4.9), (0, -0.6, 5.1), "loin", True)
bone("neck1", (0, -0.6, 5.1), (0, 0.6, 6.0), "chest", True)
bone("neck2", (0, 0.6, 6.0), (0, 1.75, 6.65), "neck1", True)
bone("head", (0, 1.75, 6.65), (0, 2.75, 5.0), "neck2", True)
bone("tail1", (0, -7.25, 4.95), (-0.1, -8.6, 4.5), "root")
bone("tail2", (-0.1, -8.6, 4.5), (-0.15, -10.3, 3.5), "tail1", True)
for k, js in J.items():
    s = 1 if k[1] == "l" else -1
    pts = [V((side(y, z, s) if i else 0.62 * s, y, z)) for i, (y, z) in enumerate(js)]
    for i in range(4):
        bone("%s%d" % (k, i), pts[i], pts[i + 1], ("root" if k[0] == "h" else "chest") if i == 0 else "%s%d" % (k, i - 1), i > 0)
bpy.ops.object.mode_set(mode="OBJECT")
bpy.ops.object.select_all(action="DESELECT")
body.select_set(True)
rig.select_set(True)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.parent_set(type="ARMATURE_AUTO")
bare = sum(1 for v in body.data.vertices if not v.groups)
print("## no weight", bare, "of", len(body.data.vertices))


def rigid(o, weights):
    """weights: vertex position -> {bone: weight}."""
    for v in o.data.vertices:
        for b, w in weights(v.co).items():
            g = o.vertex_groups.get(b) or o.vertex_groups.new(name=b)
            g.add([v.index], w, "REPLACE")
    m = o.modifiers.new("rig", "ARMATURE")
    m.object = rig
    o.parent = rig


step = lambda x, a, b: max(0.0, min(1.0, (x - a) / (b - a)))
# the mane was flying: lay it down along the neck
crest = [V((0, -2.3, 5.95)), V((0, -0.9, 6.15)), V((0, 0.3, 6.45)), V((0, 1.2, 6.85)), V((0, 1.9, 7.0))]
for v in P["mane"].data.vertices:
    best = None
    for a, b in zip(crest, crest[1:]):
        t = max(0.0, min(1.0, (v.co - a).dot(b - a) / (b - a).length_squared))
        c = a + (b - a) * t
        d = (V((0, v.co.y, v.co.z)) - c).length
        if best is None or d < best[0]:
            best = (d, c)
    d, c = best
    if v.co.y > 1.95:      # the forelock stays
        continue
    c = c + V((0, step(d, 0.1, 0.7) * 0.45, 0))
    out = 0.12 + 0.50 * step(d, 0.0, 0.42) + 0.08 * v.co.x
    v.co = V((out, c.y + (v.co.y - c.y) * 0.6, c.z + 0.12 - d * 1.1))
rigid(P["mane"], lambda c: {"head": 1.0} if c.y > 1.75 else ({"neck2": step(c.y, 0.2, 0.9), "neck1": 1 - step(c.y, 0.2, 0.9)} if c.y > -0.7 else {"neck1": step(c.y, -1.6, -0.7), "chest": 1 - step(c.y, -1.6, -0.7)}))
rigid(P["ears"], lambda c: {"head": 1.0})
rigid(P["eyes"], lambda c: {"head": 1.0})
rigid(P["tail"], lambda c: {"tail1": step(c.y, -9.3, -8.0), "tail2": 1 - step(c.y, -9.3, -8.0)})

# ---------------- pose ----------------
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="POSE")
pb = rig.pose.bones


def aim(n, d):
    """Turns a bone so that it points along d (in the horse's space), keeping its place on its parent."""
    bpy.context.view_layer.update()
    b = pb[n]
    m = b.matrix.copy()
    q = (m.to_3x3() @ V((0, 1, 0))).rotation_difference(V(d).normalized())
    b.matrix = Matrix.Translation(m.translation) @ q.to_matrix().to_4x4() @ m.to_3x3().to_4x4()


def pose(t):
    """The resting horse at t in 0..1 of its idle loop."""
    for b in pb:
        b.matrix_basis = Matrix()
    w = lambda n, p=0.0: math.sin(TAU * (n * t + p))
    aim("root", (0, 1, -0.185))   # a horse at rest carries its back level
    aim("neck1", (0, 1, 0.42 + 0.035 * w(1)))
    aim("neck2", (0.05 * w(1, 0.2), 1, 0.30 + 0.05 * w(1, 0.1)))
    aim("head", (0.06 * w(1, 0.25), 0.62 + 0.05 * w(2, 0.3), -1))
    aim("tail1", (0.10 * w(2), -0.62, -1))
    aim("tail2", (0.22 * w(2, -0.12), -0.08, -1))
    for k, ds in STAND.items():
        for i, (y, z) in enumerate(ds):
            aim("%s%d" % (k, i), (0.02 if k[1] == "l" else -0.02, y, z))
    bpy.context.view_layer.update()


TAU = math.tau
N = 240
act = bpy.data.actions.new("Idle")
rig.animation_data_create().action = act
for b in pb:
    b.rotation_mode = "QUATERNION"
for f in range(0, N + 1, 12):
    pose(f / N)
    br = 1.0 + 0.012 * math.sin(TAU * 4 * f / N)
    pb["loin"].scale = (br, 1, br)
    for b in pb:
        b.keyframe_insert("rotation_quaternion", frame=f + 1)
        b.keyframe_insert("location", frame=f + 1)
        b.keyframe_insert("scale", frame=f + 1)
sc = bpy.context.scene
sc.frame_start, sc.frame_end = 1, N + 1
sc.render.fps = 30
sc.frame_set(1)
bpy.ops.object.mode_set(mode="OBJECT")
bpy.context.view_layer.update()
dg = bpy.context.evaluated_depsgraph_get()
ev = body.evaluated_get(dg).to_mesh()
z = np.array([v.co.z for v in ev.vertices])
y = np.array([v.co.y for v in ev.vertices])
fore, hind = z[(y > -2)].min(), z[(y < -4)].min()
print("## hooves fore %.2f hind %.2f height at withers %.2f" % (fore, hind, z[(y > -2.2) & (y < -1.2)].max() - fore))

# ---------------- looks ----------------


def shrink(src, name, w):
    im = bpy.data.images.load(A[1] + "/" + src)
    im.colorspace_settings.name = "Non-Color"
    im.scale(w, w)
    im.filepath_raw = A[2] + "/" + name + ".png"
    im.file_format = "PNG"
    im.save()
    return im


maps = {"horse": shrink("horse_albedo.png", "horse", 2048), "horse_n": shrink("Horse_high_n.png", "horse_n", 2048)}
for k, o in P.items():
    o.data.materials.clear()
    m = bpy.data.materials.new({"body": "horse", "mane": "horsehair", "tail": "horsehair", "ears": "horsehair", "eyes": "horseeye"}[k])
    m.use_nodes = True
    n = m.node_tree.nodes["Principled BSDF"]
    if k == "body":
        t = m.node_tree.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(A[2] + "/horse.png")
        m.node_tree.links.new(t.outputs[0], n.inputs["Base Color"])
    else:
        n.inputs["Base Color"].default_value = (0.02, 0.015, 0.012, 1)
    n.inputs["Roughness"].default_value = 0.6
    o.data.materials.append(m)
    for p in o.data.polygons:
        p.use_smooth = True
S = 1.62 / (z[(y > -2.2) & (y < -1.2)].max() - fore)
rig.scale = (S, S, S)
rig.location = (0, 3.0 * S, -min(fore, hind) * S)
if len(A) > 3:
    cam = D.new("c", bpy.data.cameras.new("c"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.lens = 50
    s = D.new("s", bpy.data.lights.new("s", "SUN"))
    s.data.energy = 3
    s.rotation_euler = (0.7, 0.6, 0)
    sc.collection.objects.link(s)
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.5, 0.5, 0.5, 1)
    sc.world = w
    bpy.ops.mesh.primitive_plane_add(size=12)
    floor = bpy.context.object
    sc.render.engine = "BLENDER_EEVEE"
    sc.render.resolution_x, sc.render.resolution_y = 1000, 800
    for i, at in enumerate([(5.2, 0, 1.2), (3.6, 3.8, 1.6), (-3.4, -3.8, 1.6)]):
        cam.location = at
        cam.rotation_euler = (V((0, 0, 0.95)) - V(at)).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = A[3].replace(".png", "%d.png" % i)
        bpy.ops.render.render(write_still=True)
    D.remove(floor)
bpy.ops.object.select_all(action="DESELECT")
for o in list(P.values()) + [rig]:
    o.select_set(True)
bpy.context.view_layer.objects.active = rig
bpy.ops.export_scene.gltf(filepath=A[2] + "/horse.glb", use_selection=True, export_format="GLB", export_image_format="NONE", export_animations=True, export_anim_single_armature=True)
print("## DONE")
