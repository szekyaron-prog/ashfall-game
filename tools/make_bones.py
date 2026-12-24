"""Bones for the stag's burrow: a shed antler, a long bone and a rib, all made from nothing.
  blender --background --factory-startup --python tools/make_bones.py [-- PICTURE.png]
Each is a soft union of simple solids, turned into a mesh; dirt in the hollows is painted on the vertices."""
import bpy, math, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from solids import *


def antler(at, h, side, r):
    """A bent beam with tines in front. Up is z, the tines point to -x * side."""
    pts = [V(at[0] + side * h * x, at[1] + h * y, at[2] + h * z) for x, y, z in [(0, 0, 0), (.12, .05, .16), (.26, .07, .36), (.33, .03, .58), (.29, -.04, .8), (.2, -.09, 1.0)]]
    out = [(ball(pts[0], (r * 1.6, r * 1.6, r * .8)), r * .5)]
    out += [(stick(pts[i], pts[i + 1], r * (1 - i * .15), r * (1 - (i + 1) * .15)), r * .4) for i in range(5)]
    for i, (L, up) in enumerate([(.2, .13), (.26, .2), (.23, .22), (.15, .16)]):
        a = pts[i + 1]; b = a + V(-side * L * .5 * h, -L * .75 * h, up * .6 * h); c = b + V(-side * L * .12 * h, -L * .1 * h, up * .8 * h)
        out += [(stick(a, b, r * .62, r * .42), r * .5), (stick(b, c, r * .42, r * .12), r * .3)]
    return out


build("antler", solid(antler((0, 0, .015), .8, 1, .021)), (-.12, -.36, -.03), (.34, .14, .86), .0075, 620, .7)

L = [(stick((0, 0, .06), (.012, 0, .3), .021, .0165), .02), (stick((.012, 0, .3), (.012, 0, .7), .0165, .0165), .02), (stick((.012, 0, .7), (0, 0, .95), .0165, .024), .02),
     (ball((-.033, 0, .045), (.03, .03, .036)), .022), (ball((.03, .008, .035), (.027, .029, .033)), .018), (ball((-.03, -.006, .962), (.028, .032, .034)), .02), (ball((.027, .006, .966), (.027, .034, .036)), .016)]
build("bone", solid(L, [ball((0, .036, .03), (.012, .02, .03)), ball((0, -.04, .975), (.011, .02, .03))], .012), (-.09, -.07, -.03), (.09, .07, 1.04), .0085, 420, .8)

P = [V(.42 * math.sin(a) - .0, 0, .5 - .5 * math.cos(a)) for a in np.linspace(.05, math.pi * .93, 9)]
R = [(ball(P[0], (.034, .024, .028)), .02)] + [(stick(P[i], P[i + 1], .021 - .0008 * i, .021 - .0008 * (i + 1)), .012) for i in range(8)]
build("rib", solid(R), (-.08, -.06, -.06), (.5, .06, 1.06), .0095, 240, .6)

m = bpy.data.materials.new("bone")
for o in bpy.context.collection.objects:
    if o.type == "MESH" and o.name in ("antler", "bone", "rib"): o.data.materials.append(m); o.select_set(True)
    else: o.select_set(False)
bpy.ops.export_scene.gltf(filepath=os.path.join(HERE, "..", "assets", "props", "bones.glb"), use_selection=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_yup=True)
print("BONES", os.path.getsize(os.path.join(HERE, "..", "assets", "props", "bones.glb")) // 1024, "KB")
if "--" in sys.argv:
    n = m.node_tree if m.node_tree else None
    m.use_nodes = True; n = m.node_tree; v = n.nodes.new("ShaderNodeVertexColor"); v.layer_name = "Color"; n.links.new(v.outputs[0], n.nodes["Principled BSDF"].inputs["Base Color"]); n.nodes["Principled BSDF"].inputs["Roughness"].default_value = .7
    D = bpy.data.objects
    for o in list(D):
        if o.name in ("Cube", "Light", "Camera"): D.remove(o)
    D["antler"].location = (.95, 0, 0); D["bone"].location = (1.6, 0, 0); D["rib"].location = (1.85, 0, 0)
    for at, e in (((-1, -2.5, 2.5), 90), ((3, -2, 1), 25)):
        l = D.new("l", bpy.data.lights.new("l", "AREA")); l.data.energy = e; l.data.size = .8; l.location = at; bpy.context.collection.objects.link(l)
        l.rotation_euler = (__import__("mathutils").Vector((.8, 0, .4)) - l.location).to_track_quat("-Z", "Y").to_euler()
    c = D.new("c", bpy.data.cameras.new("c")); bpy.context.collection.objects.link(c); c.location = (.85, -4, .7); c.rotation_euler = (math.radians(87), 0, 0); c.data.lens = 48
    s = bpy.context.scene; s.camera = c; s.render.engine = "CYCLES"; s.cycles.samples = 24; s.cycles.device = "CPU"; s.render.resolution_x, s.render.resolution_y = 1300, 720; s.render.filepath = sys.argv[-1]; bpy.ops.render.render(write_still=True)