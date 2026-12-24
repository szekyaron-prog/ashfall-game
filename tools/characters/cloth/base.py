import bpy, bmesh, sys, math
from mathutils import Vector
sex = sys.argv[sys.argv.index('--') + 1]
R = "/home/user/ashfall-game/assets/characters/"
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=R + f"Body_Human_{sex}.glb")
arm = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
for a in bpy.data.actions: pass
arm.animation_data_clear() if arm.animation_data else None
bpy.context.scene.frame_set(0)
def H(n): return arm.matrix_world @ arm.data.bones['mixamorig:' + n].head_local
def T(n): return arm.matrix_world @ arm.data.bones['mixamorig:' + n].tail_local
F = sex == 'Female'
def skinned(name, chain, extra=0.0, scale=1.0):
    """chain: list of (point, rx, ry) per joint plus edges"""
    me = bpy.data.meshes.new(name); verts = []; edges = []
    pts, ed = chain
    me.from_pydata([p for p, _, _ in pts], ed, [])
    ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob)
    m = ob.modifiers.new('skin', 'SKIN'); m.use_smooth_shade = True
    for i, (_, rx, ry) in enumerate(pts):
        me.skin_vertices[0].data[i].radius = ((rx + extra) * scale, (ry + extra) * scale)
    me.skin_vertices[0].data[0].use_root = True
    s = ob.modifiers.new('sub', 'SUBSURF'); s.levels = 2
    return ob
w = 0.85 if F else 1.0
hips, sp, sp1, sp2, nk = H('Hips'), H('Spine'), H('Spine1'), H('Spine2'), H('Neck')
pts = [(hips, .165*w*(1.1 if F else 1), .12), (sp, .15*w, .11), (sp1, .155*w, .115), (sp2, .16*w, .12), (nk, .06, .06), (H('Head'), .055, .06)]
ed = [(0,1),(1,2),(2,3),(3,4),(4,5)]
for s in ('Left', 'Right'):
    base = len(pts)
    pts += [(H(s+'Shoulder'), .05, .05), (H(s+'Arm'), .055, .055), (H(s+'ForeArm'), .045, .045), (H(s+'Hand'), .035, .03)]
    ed += [(3, base), (base, base+1), (base+1, base+2), (base+2, base+3)]
for s in ('Left', 'Right'):
    base = len(pts)
    pts += [(H(s+'UpLeg'), .085, .085), (H(s+'Leg'), .055, .055), (H(s+'Foot'), .04, .045)]
    ed += [(0, base), (base, base+1), (base+1, base+2)]
man = skinned('Mannequin', (pts, ed))
bpy.ops.wm.save_as_mainfile(filepath=f"/tmp/cloth_{sex}.blend")
# preview with workbench
sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'; sc.render.resolution_x = 600; sc.render.resolution_y = 800
cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); sc.collection.objects.link(cam); sc.camera = cam
cam.location = (1.2, -3.2, 1.2); cam.rotation_euler = (math.radians(88), 0, math.radians(20)); cam.data.lens = 50
sc.render.filepath = f"/tmp/cloth_{sex}_man.png"; bpy.ops.render.render(write_still=True)
print('ok', [round(v,3) for v in hips], [round(v,3) for v in nk])
