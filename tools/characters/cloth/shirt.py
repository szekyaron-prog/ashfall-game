import bpy, bmesh, sys, math, random
from mathutils import Vector
sex = sys.argv[sys.argv.index('--') + 1]
bpy.ops.wm.open_mainfile(filepath=f"/tmp/cloth_{sex}.blend")
arm = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
man = bpy.data.objects['Mannequin']
F = sex == 'Female'
def H(n): return arm.matrix_world @ arm.data.bones['mixamorig:' + n].head_local
# fatter collider
for d in man.data.skin_vertices[0].data: d.radius = (d.radius[0] * 1.3, d.radius[1] * 1.3)
w = 0.85 if F else 1.0
hips, sp, sp1, sp2, nk = H('Hips'), H('Spine'), H('Spine1'), H('Spine2'), H('Neck')
def skin_obj(name, pts, ed, levels=2):
    me = bpy.data.meshes.new(name); me.from_pydata([p for p, _, _ in pts], ed, [])
    ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob)
    ob.modifiers.new('skin', 'SKIN')
    for i, (_, rx, ry) in enumerate(pts): me.skin_vertices[0].data[i].radius = (rx, ry)
    me.skin_vertices[0].data[0].use_root = True
    s = ob.modifiers.new('sub', 'SUBSURF'); s.levels = levels
    bpy.context.view_layer.objects.active = ob
    for m in list(ob.modifiers): bpy.ops.object.modifier_apply(modifier=m.name)
    return ob
k = 1.3 * 1.22  # loose: gravity makes the folds
ka = 1.3 * 1.25
hem = hips + Vector((0, 0, -.32))
pts = [(hem, .17*w*k, .13*k), (hips, .165*w*k*(1.1 if F else 1), .12*k), (sp, .15*w*k, .11*k), (sp1, .155*w*k, .115*k), (sp2, .16*w*k, .12*k), (nk + Vector((0,0,.02)), .07*k, .07*k)]
ed = [(0,1),(1,2),(2,3),(3,4),(4,5)]
for s in ('Left', 'Right'):
    b = len(pts)
    pts += [(H(s+'Shoulder'), .045*k, .045*k), (H(s+'Arm'), .056*ka, .056*ka), (H(s+'ForeArm'), .047*ka, .047*ka), (H(s+'Hand') + (H(s+'Hand')-H(s+'ForeArm')).normalized()*.03, .045*ka, .045*ka)]
    ed += [(4, b), (b, b+1), (b+1, b+2), (b+2, b+3)]
sh = skin_obj('Shirt', pts, ed, levels=3)
# open the neck, wrists and hem: delete faces past the end joints
bm = bmesh.new(); bm.from_mesh(sh.data)
ends = [(nk + Vector((0,0,.0)), Vector((0,0,1)))]
for s in ('Left','Right'):
    a, f = H(s+'ForeArm'), H(s+'Hand')
    ends.append((f - (f-a).normalized()*.01, (f-a).normalized()))
ends.append((hem + Vector((0,0,.05)), Vector((0,0,-1))))
kill = [f for f in bm.faces if any((f.calc_center_median() - p).dot(d) > 0 and (f.calc_center_median() - p).length < .35 for p, d in ends)]
bmesh.ops.delete(bm, geom=kill, context='FACES')
bm.to_mesh(sh.data); bm.free()
print('shirt verts', len(sh.data.vertices))
# extra length: sleeves 18% longer along the arm, body 10% longer below the chest, so gravity
# and friction bunch the linen into creases instead of a smooth shell
for v in sh.data.vertices:
    p = v.co
    for s in ('Left', 'Right'):
        a = H(s+'Arm'); d = (H(s+'Hand') - a).normalized()
        if (p.x - nk.x) * (a.x - nk.x) > 0 and abs(p.x) > abs(a.x) - .02:
            t = (p - a).dot(d)
            if t > 0: v.co = p + d * t * .18
# rope belt and collar: pull rings in to the body and pin them
waist = (hips + sp) * .5 + Vector((0, 0, .03))
pin = sh.vertex_groups.new(name='pin')
belt = []; collar = []
for v in sh.data.vertices:
    p = v.co
    if abs(p.z - waist.z) < .022 and abs(p.x) < .3:
        d = Vector((p.x - waist.x, p.y - waist.y, 0)); r = d.length
        tgt = Vector((.15*w*1.3*1.02, .11*1.3*1.05, 0))  # ellipse on the collider
        ang = math.atan2(d.y / tgt.y, d.x / tgt.x)
        v.co.x = waist.x + math.cos(ang) * tgt.x; v.co.y = waist.y + math.sin(ang) * tgt.y
        belt.append(v.index)
    elif p.z > nk.z - .03 and abs(p.x) < .14:
        collar.append(v.index)
cuffs = []
for v in sh.data.vertices:
    for s in ('Left', 'Right'):
        a = H(s+'ForeArm'); hnd = H(s+'Hand'); d = (hnd - a).normalized()
        if (v.co - a).dot(d) > (hnd - a).length * 1.18 - .03:
            v.co = v.co - d * ((hnd - a).length * .18); cuffs.append(v.index)
pin.add(belt, 1.0, 'REPLACE'); pin.add(collar, .6, 'REPLACE'); pin.add(cuffs, .8, 'REPLACE')
# collision + cloth
c = man.modifiers.new('col', 'COLLISION'); man.collision.thickness_outer = .008; man.collision.cloth_friction = 40
body = [o for o in bpy.data.objects if o.type == 'MESH' and o.name.startswith('Body')]
cl = sh.modifiers.new('cloth', 'CLOTH'); st = cl.settings
st.quality = 6; st.mass = .25; st.tension_stiffness = 15; st.compression_stiffness = 1; st.bending_stiffness = .05
st.shrink_min = 0; st.vertex_group_mass = 'pin'; st.pin_stiffness = 1; st.air_damping = 2
cl.collision_settings.distance_min = .006; cl.collision_settings.use_self_collision = True; cl.collision_settings.self_distance_min = .004
cl.point_cache.frame_start = 1; cl.point_cache.frame_end = 120
sc = bpy.context.scene; sc.frame_start = 1; sc.frame_end = 120
for f in range(1, 121): sc.frame_set(f)
bpy.context.view_layer.objects.active = sh
bpy.ops.object.modifier_apply(modifier='cloth')
for p in sh.data.polygons: p.use_smooth = True
bpy.ops.wm.save_as_mainfile(filepath=f"/tmp/cloth_{sex}_shirt.blend")
man.hide_render = True
sc.render.engine = 'BLENDER_WORKBENCH'; sc.render.resolution_x = 600; sc.render.resolution_y = 800
sc.display.shading.light = 'STUDIO'; sc.display.shading.color_type = 'SINGLE'
cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); sc.collection.objects.link(cam); sc.camera = cam; cam.data.lens = 50
for i, (loc, rz) in enumerate([((1.2, -3.2, 1.2), 20), ((-1.4, 3.1, 1.2), 200)]):
    cam = sc.camera; cam.location = loc; cam.rotation_euler = (math.radians(88), 0, math.radians(rz))
    sc.render.filepath = f"/tmp/cloth_{sex}_shirt{i}.png"; bpy.ops.render.render(write_still=True)
