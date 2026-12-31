"""Builds the wolf of the Harrow Wood from round shapes melted together, lean and long in the leg. Nothing here is downloaded.
python make_wolf.py OUT_DIR      (needs bpy; or blender -b --factory-startup -P make_wolf.py -- OUT_DIR)
It faces -Y in Blender, which is +Z in the game. The bones have the names of beast.gd, which moves it.
Rest positions go into the UVs for shaders/wolf.gdshader."""
import bpy, bmesh, sys, math
from mathutils import Vector as V, Matrix

OUT = sys.argv[-1].replace("\\", "/")
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
# (forward, up, side, radius, tallness)
CH = {
    "torso": [(.31, .61, 0, .125, 1.4), (.19, .585, 0, .142, 1.45), (.05, .60, 0, .135, 1.3), (-.10, .645, 0, .108, 1.1), (-.24, .672, 0, .092, 1.05), (-.36, .675, 0, .098, 1.05), (-.47, .65, 0, .09, 1.0)],
    "neck": [(.25, .70, 0, .135, 1.1), (.38, .775, 0, .112, 1.1), (.49, .84, 0, .09, 1.0)],
    "skull": [(.49, .868, 0, .084, .95), (.555, .872, 0, .080, .88), (.612, .852, 0, .057, .95)],
    "cheek": [(.53, .84, .045, .044, 1.0), (.53, .84, -.045, .044, 1.0)],
    "muzzle": [(.60, .838, 0, .053, .85), (.69, .826, 0, .042, .85), (.768, .818, 0, .033, .85)],
    "tail": [(-.51, .665, 0, .038, 1), (-.60, .56, 0, .05, 1), (-.655, .42, 0, .052, 1), (-.67, .27, 0, .024, 1)]}
for s in (-1, 1):
    CH["shoulder%d" % s] = [(.25, .66, .072 * s, .088, 1.35), (.285, .50, .096 * s, .064, 1.25)]
    CH["fore%d" % s] = [(.265, .47, .100 * s, .055, 1), (.215, .40, .103 * s, .044, 1), (.235, .20, .097 * s, .028, 1), (.24, .078, .097 * s, .026, 1), (.28, .037, .099 * s, .039, .8), (.325, .029, .100 * s, .033, .75)]
    CH["thigh%d" % s] = [(-.43, .61, .065 * s, .100, 1.2), (-.375, .48, .090 * s, .080, 1.25), (-.315, .37, .100 * s, .050, 1)]
    CH["shin%d" % s] = [(-.315, .37, .100 * s, .050, 1), (-.475, .235, .097 * s, .029, 1), (-.515, .20, .097 * s, .029, 1), (-.48, .065, .097 * s, .025, 1), (-.44, .035, .098 * s, .037, .8), (-.395, .028, .099 * s, .031, .75)]


def melt(name, chains, extra=()):
    bm = bmesh.new()
    for pts in chains:
        for p, q in zip(pts, pts[1:]):
            n = max(2, int((V(p[:3]) - V(q[:3])).length / 0.014))
            for i in range(n + 1):
                f, u, x, r, t = [a + (b - a) * i / n for a, b in zip(p, q)]
                bmesh.ops.create_icosphere(bm, subdivisions=2, radius=r, matrix=Matrix.Translation((x, -f, u)) @ Matrix.Diagonal((1, 1, t, 1)))
    for m in extra:
        bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1, matrix=m)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    sc.collection.objects.link(o)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    for kind, v in (("REMESH", {"mode": "VOXEL", "voxel_size": .0075 if name == "wolf" else .004}), ("SMOOTH", {"factor": .5, "iterations": 8 if name == "wolf" else 3}), ("DECIMATE", {"ratio": .2})):
        m = o.modifiers.new(kind, kind)
        for k, x in v.items():
            setattr(m, k, x)
        bpy.ops.object.modifier_apply(modifier=kind)
    a, b = o.data.uv_layers.new(name="rest_xy"), o.data.uv_layers.new(name="rest_z")
    for l in o.data.loops:
        c = o.data.vertices[l.vertex_index].co
        a.data[l.index].uv = (c.x, c.y)
        b.data[l.index].uv = (c.z, 0)
    for p in o.data.polygons:
        p.use_smooth = True
    return o


ears = []
for s in (-1, 1):
    for i in range(16):
        k = i / 15
        w = .046 * (1 - k) ** .62 + .004
        ears.append(Matrix.Translation((s * (.052 + .02 * k), -(.505 - .02 * k), .918 + .095 * k)) @ Matrix.Rotation(s * -.4, 4, "Z") @ Matrix.Diagonal((w, max(.010, w * .42), .013, 1)))
wolf = melt("wolf", CH.values(), ears)
jaw = melt("jaw", [[(.575, .800, 0, .034, .7), (.66, .788, 0, .027, .7), (.738, .783, 0, .018, .7)]])
print("## wolf", len(wolf.data.polygons), [round(x, 2) for x in wolf.dimensions])


def mat(n, c):
    m = bpy.data.materials.new(n)
    m.diffuse_color = c + (1,)
    return m


fur = mat("fur", (.1, .09, .08))
wolf.data.materials.append(fur)
jaw.data.materials.append(fur)
bits = [(jaw, "jaw")]


def shape(kind, m, bone, at, size, turn=(0, 0, 0)):
    if kind == "ball":
        bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=9, radius=1, location=at, rotation=turn)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=7, radius1=1, radius2=0, depth=2, location=at, rotation=turn)
    o = bpy.context.object
    o.scale = size
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    o.data.materials.append(m)
    for p in o.data.polygons:
        p.use_smooth = True
    bits.append((o, bone))


black, eye, tooth, mouth, claw = mat("nose", (.01, .01, .01)), mat("eye", (.5, .3, .05)), mat("tooth", (.6, .55, .4)), mat("mouth", (.2, .03, .03)), mat("claw", (.04, .035, .03))
shape("ball", black, "head", (0, -.797, .828), (.020, .015, .015))
shape("ball", mouth, "jaw", (0, -.665, .800), (.021, .078, .010))      # the tongue
shape("ball", mouth, "head", (0, -.665, .808), (.027, .085, .012))
for s in (-1, 1):
    shape("ball", eye, "head", (s * .050, -.603, .876), (.0125, .0125, .0125))
    shape("cone", tooth, "head", (s * .024, -.752, .789), (.0055, .0055, .018), (math.pi, 0, 0))
    shape("cone", tooth, "jaw", (s * .017, -.732, .806), (.0045, .0045, .013))
    for i in range(6):
        y = -.725 + i * .021
        shape("cone", tooth, "head", (s * (.026 + i * .0018), y, .797), (.004, .006, .008), (math.pi, 0, 0))
        shape("cone", tooth, "jaw", (s * (.018 + i * .0018), y + .008, .801), (.0035, .005, .007))
    for f, x0, bone in ((.352, .100, "paw"), (-.368, .099, "foot")):
        for i in range(4):
            shape("cone", claw, bone + ("L" if s > 0 else "R"), (s * x0 + (i - 1.5) * .016, -f - .004 - .006 * (1 - abs(i - 1.5) / 1.5), .016), (.005, .005, .013), (math.pi * .62, 0, 0))

arm = bpy.data.armatures.new("Wolf")
rig = bpy.data.objects.new("Wolf", arm)
sc.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="EDIT")
B = [("hips", (-.46, .65), (-.24, .67), None, 0), ("spine", (-.24, .67), (.02, .62), "hips", 0), ("chest", (.02, .62), (.28, .66), "spine", 0), ("neck", (.28, .70), (.49, .85), "chest", 0),
     ("head", (.49, .85), (.76, .83), "neck", 0), ("jaw", (.555, .806), (.74, .784), "head", 0), ("tail1", (-.50, .665), (-.60, .56), "hips", 0), ("tail2", (-.60, .56), (-.655, .42), "tail1", 0), ("tail3", (-.655, .42), (-.67, .27), "tail2", 0)]
for s in (-1, 1):
    n = "L" if s > 0 else "R"
    B += [("arm" + n, (.26, .64), (.215, .41), "chest", .095 * s), ("fore" + n, (.215, .41), (.24, .09), "arm" + n, .10 * s), ("paw" + n, (.24, .09), (.33, .03), "fore" + n, .099 * s),
          ("thigh" + n, (-.42, .62), (-.32, .37), "hips", .085 * s), ("shin" + n, (-.32, .37), (-.51, .205), "thigh" + n, .098 * s), ("foot" + n, (-.51, .205), (-.41, .03), "shin" + n, .098 * s)]
for n, p, q, par, x in B:
    e = arm.edit_bones.new(n)
    e.head, e.tail = (x, -p[0], p[1]), (x, -q[0], q[1])
    if par:
        e.parent = arm.edit_bones[par]
arm.edit_bones["jaw"].use_deform = False
bpy.ops.object.mode_set(mode="OBJECT")
bpy.ops.object.select_all(action="DESELECT")
wolf.select_set(True)
rig.select_set(True)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.parent_set(type="ARMATURE_AUTO")
arm.bones["jaw"].use_deform = True
bare = sum(1 for v in wolf.data.vertices if sum(g.weight for g in v.groups) < .5)
print("## vertices without a bone:", bare)
assert bare < 5
for o, bone in bits:
    g = o.vertex_groups.new(name=bone)
    g.add(range(len(o.data.vertices)), 1.0, "REPLACE")
    o.modifiers.new("rig", "ARMATURE").object = rig
    o.parent = rig
# one mesh with several materials
bpy.ops.object.select_all(action="DESELECT")
for o in [wolf] + [b[0] for b in bits]:
    if not o.data.uv_layers.get("rest_xy"):
        while o.data.uv_layers:
            o.data.uv_layers.remove(o.data.uv_layers[0])
        o.data.uv_layers.new(name="rest_xy")
        o.data.uv_layers.new(name="rest_z")
    o.select_set(True)
bpy.context.view_layer.objects.active = wolf
bpy.ops.object.join()
rig.select_set(True)
wolf.data.validate()
bpy.ops.export_scene.gltf(filepath=OUT + "/wolf.glb", use_selection=True, export_format="GLB", export_animations=False)
print("## done", len(wolf.data.polygons))
