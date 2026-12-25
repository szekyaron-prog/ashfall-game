"""Builds the village dog, a shaggy shepherd, from round shapes melted together. Nothing here is downloaded.
blender --background --factory-startup --python make_dog.py -- OUT_DIR [preview.png]
The dog faces -Y in Blender, which is +Z in the game. Rest positions go into the UVs for the fur shader."""
import bpy, bmesh, sys, math
from mathutils import Vector as V, Matrix

A = [a.replace("\\", "/") for a in sys.argv[sys.argv.index("--") + 1:]]
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
# (forward, up, side, radius, tallness)
CH = {
    "torso": [(.23, .47, 0, .105, 1.2), (.14, .455, 0, .13, 1.22), (.0, .465, 0, .128, 1.12), (-.13, .495, 0, .105, 1.0), (-.25, .515, 0, .095, 1.0), (-.36, .50, 0, .095, 1.0)],
    "neck": [(.19, .54, 0, .105, 1.1), (.30, .62, 0, .085, 1.1), (.385, .70, 0, .07, 1.0)],
    "skull": [(.385, .725, 0, .066, .95), (.44, .73, 0, .064, .92), (.485, .715, 0, .046, .95)],
    "muzzle": [(.47, .70, 0, .044, .95), (.535, .692, 0, .034, .95), (.585, .688, 0, .026, .95)],
    "jaw": [(.45, .668, 0, .032, .8), (.56, .658, 0, .018, .8)],
    "tail": [(-.40, .52, 0, .035, 1), (-.49, .42, 0, .042, 1), (-.53, .28, 0, .042, 1), (-.52, .17, 0, .022, 1)]}
for s in (-1, 1):
    CH["shoulder%d" % s] = [(.20, .50, .055 * s, .075, 1.3), (.21, .40, .078 * s, .058, 1.2)]
    CH["fore%d" % s] = [(.19, .37, .082 * s, .050, 1), (.165, .31, .085 * s, .038, 1), (.18, .15, .080 * s, .024, 1), (.185, .06, .080 * s, .023, 1), (.215, .03, .082 * s, .030, .8), (.245, .024, .083 * s, .026, .75)]
    CH["thigh%d" % s] = [(-.33, .47, .055 * s, .092, 1.15), (-.29, .37, .075 * s, .074, 1.2), (-.245, .29, .085 * s, .045, 1)]
    CH["shin%d" % s] = [(-.245, .29, .085 * s, .045, 1), (-.37, .18, .082 * s, .025, 1), (-.40, .155, .082 * s, .024, 1), (-.375, .05, .082 * s, .021, 1), (-.345, .028, .083 * s, .029, .8), (-.31, .022, .084 * s, .025, .75)]
bm = bmesh.new()
for pts in CH.values():
    for p, q in zip(pts, pts[1:]):
        n = max(2, int((V(p[:3]) - V(q[:3])).length / 0.012))
        for i in range(n + 1):
            f, u, x, r, t = [a + (b - a) * i / n for a, b in zip(p, q)]
            bmesh.ops.create_icosphere(bm, subdivisions=2, radius=r, matrix=Matrix.Translation((x, -f, u)) @ Matrix.Diagonal((1, 1, t, 1)))
for s in (-1, 1):       # upright ears, thin and cupped forward
    for i in range(16):
        k = i / 15
        w = .044 * (1 - k) ** .62 + .004
        bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1, matrix=Matrix.Translation((s * (.040 + .018 * k), -(.405 - .012 * k), .762 + .095 * k)) @ Matrix.Rotation(s * -.35, 4, "Z") @ Matrix.Diagonal((w, max(.010, w * .42), .012, 1)))
me = bpy.data.meshes.new("dog")
bm.to_mesh(me)
bm.free()
dog = bpy.data.objects.new("dog", me)
sc.collection.objects.link(dog)
bpy.context.view_layer.objects.active = dog
dog.select_set(True)
for kind, o in (("REMESH", {"mode": "VOXEL", "voxel_size": .0065}), ("SMOOTH", {"factor": .5, "iterations": 9}), ("DECIMATE", {"ratio": .16})):
    m = dog.modifiers.new(kind, kind)
    for k, v in o.items():
        setattr(m, k, v)
    bpy.ops.object.modifier_apply(modifier=kind)
print("## dog", len(dog.data.polygons), [round(x, 2) for x in dog.dimensions])
me = dog.data
a, b = me.uv_layers.new(name="rest_xy"), me.uv_layers.new(name="rest_z")
for l in me.loops:
    c = me.vertices[l.vertex_index].co
    a.data[l.index].uv = (c.x, c.y)
    b.data[l.index].uv = (c.z, 0)
for p in me.polygons:
    p.use_smooth = True


def mat(n, c):
    m = bpy.data.materials.new(n)
    m.diffuse_color = c + (1,)
    m.use_nodes = True
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = c + (1,)
    return m


me.materials.append(mat("fur", (.16, .1, .05)))
bits = []


def ball(n, m, at, size):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=10, radius=1, location=at)
    o = bpy.context.object
    o.scale = size
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    o.data.materials.append(m)
    for p in o.data.polygons:
        p.use_smooth = True
    bits.append(o)


ball("nose", mat("nose", (.01, .01, .01)), (0, -.606, .697), (.017, .013, .013))
em = mat("eye", (.03, .012, .004))
for s in (-1, 1):
    ball("eye", em, (s * .036, -.487, .738), (.0105, .0105, .0105))
# bones: body, neck, head, tail
arm = bpy.data.armatures.new("Dog")
rig = bpy.data.objects.new("Dog", arm)
sc.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="EDIT")
for n, p, q, par in (("body", (0, .3, .5), (0, -.16, .5), None), ("neck", (0, -.16, .53), (0, -.37, .69), "body"), ("head", (0, -.37, .69), (0, -.62, .69), "neck"), ("tail1", (0, .38, .53), (0, .50, .38), "body"), ("tail2", (0, .50, .38), (0, .52, .15), "tail1")):
    e = arm.edit_bones.new(n)
    e.head, e.tail = p, q
    if par:
        e.parent = arm.edit_bones[par]
bpy.ops.object.mode_set(mode="OBJECT")
ss = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(max(0., min(1., (x - a) / (b - a))))


def weigh(c):
    f, u = -c.y, c.z
    along = f * .8 + (u - .5) * .6          # up the neck
    n = ss(along, .13, .30) if u > .42 else 0.
    h = ss(along, .37, .45)
    t = ss(-f, .37, .43) * ss(u, .1, .16) if abs(c.x) < .05 else 0.
    if u < .33 and f > -.46:
        t = 0.
    t2 = ss(.43 - u, 0., .1)
    return {"head": h, "neck": n * (1 - h), "tail2": t * t2, "tail1": t * (1 - t2), "body": max(0., 1 - max(n, h) - t)}


for o in [dog] + bits:
    for v in o.data.vertices:
        w = weigh(v.co) if o is dog else {"head": 1.}
        for k, x in w.items():
            if x > 0:
                (o.vertex_groups.get(k) or o.vertex_groups.new(name=k)).add([v.index], x, "REPLACE")
    o.modifiers.new("rig", "ARMATURE").object = rig
    o.parent = rig
bpy.ops.object.select_all(action="DESELECT")
for o in [dog, rig] + bits:
    o.select_set(True)
bpy.context.view_layer.objects.active = rig
bpy.ops.export_scene.gltf(filepath=A[0] + "/dog.glb", use_selection=True, export_format="GLB", export_animations=False)
if len(A) > 1:
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    l = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN"))
    l.data.energy = 3
    l.rotation_euler = (.7, .6, 0)
    sc.collection.objects.link(l)
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (.4, .4, .4, 1)
    sc.world = w
    sc.render.engine = "BLENDER_EEVEE"
    sc.render.resolution_x, sc.render.resolution_y = 800, 600
    for i, at in enumerate([(2.4, -.05, .6), (1.3, -1.9, .8)]):
        cam.location = at
        cam.rotation_euler = (V((0, -.05, .42)) - V(at)).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = A[1].replace(".png", "%d.png" % i)
        bpy.ops.render.render(write_still=True)
print("## DONE")
