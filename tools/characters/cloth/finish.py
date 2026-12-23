import bpy, bmesh, sys, math, random
from mathutils import Vector, noise
sex = sys.argv[sys.argv.index('--') + 1]
bpy.ops.wm.open_mainfile(filepath=f"/tmp/cloth_{sex}_shirt.blend")
arm = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
man = bpy.data.objects['Mannequin']; sh = bpy.data.objects['Shirt']
F = sex == 'Female'; w = 0.85 if F else 1.0
def H(n): return arm.matrix_world @ arm.data.bones['mixamorig:' + n].head_local
hips, sp = H('Hips'), H('Spine')
sc = bpy.context.scene
def apply_all(ob):
    bpy.context.view_layer.objects.active = ob
    for m in list(ob.modifiers): bpy.ops.object.modifier_apply(modifier=m.name)
# ---- trousers: a skin-modifier tube over the hips and legs, cut at the shins
k = 1.3 * 1.2
waist = (hips + sp) * .5 + Vector((0, 0, .0))
pts = [(waist, .16*w*k, .12*k), (hips, .165*w*k*(1.1 if F else 1), .12*k)]
ed = [(0, 1)]
for s in ('Left', 'Right'):
    b = len(pts); ft = H(s+'Foot')
    pts += [(H(s+'UpLeg'), .095*k, .095*k), (H(s+'Leg'), .062*k, .062*k), (ft + Vector((0, 0, .04)), .058*k, .058*k)]
    ed += [(1, b), (b, b+1), (b+1, b+2)]
me = bpy.data.meshes.new('Trousers'); me.from_pydata([p for p, _, _ in pts], ed, [])
tr = bpy.data.objects.new('Trousers', me); sc.collection.objects.link(tr)
tr.modifiers.new('skin', 'SKIN')
for i, (_, rx, ry) in enumerate(pts): me.skin_vertices[0].data[i].radius = (rx, ry)
me.skin_vertices[0].data[0].use_root = True
tr.modifiers.new('sub', 'SUBSURF').levels = 3
apply_all(tr)
bm = bmesh.new(); bm.from_mesh(tr.data); print('tr z', min(v.co.z for v in bm.verts), max(v.co.z for v in bm.verts), 'waist', waist.z)
kill = [f for f in bm.faces if f.calc_center_median().z > hips.z - .06 or f.calc_center_median().z < H('LeftFoot').z + .07]
bmesh.ops.delete(bm, geom=kill, context='FACES'); bm.to_mesh(tr.data); bm.free()
pin = tr.vertex_groups.new(name='pin'); ring = []
ztop = max(v.co.z for v in tr.data.vertices)
for v in tr.data.vertices:
    if v.co.z > ztop - .025:
        d = Vector((v.co.x - waist.x, v.co.y - waist.y, 0))
        tgt = Vector((.165*w*(1.1 if F else 1)*1.3*1.03, .12*1.3*1.05, 0)); ang = math.atan2(d.y / tgt.y, d.x / tgt.x)
        v.co.x = waist.x + math.cos(ang) * tgt.x; v.co.y = waist.y + math.sin(ang) * tgt.y; ring.append(v.index)
pin.add(ring, 1.0, 'REPLACE'); print('trouser ring', len(ring), len(tr.data.vertices))
man.collision.thickness_outer = .008; man.collision.cloth_friction = 40
cl = tr.modifiers.new('cloth', 'CLOTH'); st = cl.settings
st.quality = 6; st.mass = .3; st.tension_stiffness = 15; st.compression_stiffness = 1; st.bending_stiffness = .08
st.shrink_min = 0; st.vertex_group_mass = 'pin'; st.air_damping = 2
cl.collision_settings.distance_min = .006
cl.point_cache.frame_start = 1; cl.point_cache.frame_end = 90; sc.frame_end = 90
for f in range(1, 91): sc.frame_set(f)
bpy.context.view_layer.objects.active = tr; bpy.ops.object.modifier_apply(modifier='cloth')
for p in tr.data.polygons: p.use_smooth = True
# ---- rope belt: a thin tube following the shirt's pinned ring
bw = (hips + sp) * .5 + Vector((0, 0, .03))
curve = bpy.data.curves.new('Rope', 'CURVE'); curve.dimensions = '3D'; curve.bevel_depth = .009; curve.bevel_resolution = 2
spl = curve.splines.new('POLY'); n = 40; spl.points.add(n - 1)
for i in range(n):
    a = i / n * 2 * math.pi
    spl.points[i].co = (bw.x + math.cos(a) * .15*w*1.3*1.07, bw.y + math.sin(a) * .11*1.3*1.1, bw.z + .004 * math.sin(a * 3), 1)
spl.use_cyclic_u = True
rope = bpy.data.objects.new('Rope', curve); sc.collection.objects.link(rope)
bpy.context.view_layer.objects.active = rope; rope.select_set(True); bpy.ops.object.convert(target='MESH')
# ---- torn edges: chew the hem, cuffs and trouser ends with noise
def tear(ob, edges, depth, seed):
    bm = bmesh.new(); bm.from_mesh(ob.data)
    for _ in range(3):
        bnd = {v for e in bm.edges if e.is_boundary for v in e.verts}
        kill = []
        for f in bm.faces:
            if not any(v in bnd for v in f.verts): continue
            c = f.calc_center_median()
            hem = c.z < H('Hips').z - .12 and ob.name == 'Shirt'
            cuff = min((c - H('LeftHand')).length, (c - H('RightHand')).length) < .14
            shin = ob.name == 'Trousers' and c.z < H('LeftLeg').z
            if not (hem or cuff or shin): continue
            n = noise.noise(c * 28 + Vector((seed, 0, 0)))
            if n > .15: kill.append(f)
        bmesh.ops.delete(bm, geom=kill, context='FACES')
    # drop loose bits
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
    bm.to_mesh(ob.data); bm.free()
tear(sh, None, 0, 3); tear(tr, None, 0, 7)
# ---- folds: linen sags in vertical folds on the body and bunches into rings on the sleeves and shins
def folds(ob, seed):
    ob.data.update(); bm = bmesh.new(); bm.from_mesh(ob.data); bm.normal_update()
    arms = [(H(s+'Arm'), (H(s+'Hand') - H(s+'Arm')).normalized()) for s in ('Left', 'Right')]
    for v in bm.verts:
        p = v.co; disp = 0
        best = min(arms, key=lambda a: (p - a[0] - a[1] * (p - a[0]).dot(a[1])).length)
        t = (p - best[0]).dot(best[1]); radial = (p - best[0] - best[1] * t).length
        on_arm = ob.name == 'Shirt' and t > .02 and radial < .12
        if on_arm:
            disp = .011 * (1 - abs(noise.noise(Vector((t * 22, p.z * 4, seed))))) ** 3 - .004 + .003 * noise.noise(Vector((t * 70, p.x * 8, seed + 3)))
        else:
            bz = abs(p.z - (H('Hips').z + H('Spine').z) * .5)
            amp = .016 if bz < .12 else .01
            disp = amp * (1 - abs(noise.noise(Vector((p.x * 16, p.y * 16, p.z * 3 + seed))))) ** 3 - amp * .3 + .003 * noise.noise(Vector((p.x * 60, p.y * 60, p.z * 12 + seed)))
            if ob.name == 'Trousers' and p.z < H('LeftLeg').z:  # bunched at the ankles
                disp += .004 * noise.noise(Vector((p.z * 40, p.x * 6, seed + 5)))
        v.co += v.normal * disp
    bm.to_mesh(ob.data); bm.free()

# ---- skin weights from the mannequin (heat weights), then copied onto the clothes
apply_all(man)
bpy.ops.object.select_all(action='DESELECT'); man.select_set(True); arm.select_set(True); bpy.context.view_layer.objects.active = arm
bpy.ops.object.parent_set(type='ARMATURE_AUTO')
cloth = [sh, tr, rope]
for ob in cloth:
    bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); bpy.context.view_layer.objects.active = ob
    dt = ob.modifiers.new('dt', 'DATA_TRANSFER'); dt.object = man; dt.use_vert_data = True
    dt.data_types_verts = {'VGROUP_WEIGHTS'}; dt.vert_mapping = 'POLYINTERP_NEAREST'
    bpy.ops.object.datalayout_transfer(modifier='dt'); bpy.ops.object.modifier_apply(modifier='dt')
    for g in list(ob.vertex_groups):
        if g.name == 'pin': ob.vertex_groups.remove(g)
# the shirt's skirt hangs from the hips: mostly Hips weight, a little leg so it still follows a stride
hg = sh.vertex_groups.get('mixamorig:Hips')
legs = [g for g in sh.vertex_groups if 'UpLeg' in g.name or g.name.endswith('Leg')]
for v in sh.data.vertices:
    if v.co.z < hips.z + .02:
        k = min(1.0, (hips.z + .02 - v.co.z) / .08) * .75
        for ge in v.groups:
            g = sh.vertex_groups[ge.group]
            if g in legs: g.add([v.index], ge.weight * (1 - k), 'REPLACE')
        hg.add([v.index], k, 'ADD')
bpy.ops.object.select_all(action='DESELECT')
for ob in cloth: ob.select_set(True)
bpy.context.view_layer.objects.active = sh; bpy.ops.object.join(); out = sh; out.name = 'Outfit_Ragged'
dec = out.modifiers.new('dec', 'DECIMATE'); dec.ratio = .7; bpy.ops.object.modifier_apply(modifier='dec')
# limit to 4 influences, normalise
bpy.ops.object.vertex_group_limit_total(limit=4); bpy.ops.object.vertex_group_normalize_all(lock_active=False)
# UVs + a plain material (ragged.py paints the texture)
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=.006); bpy.ops.object.mode_set(mode='OBJECT')
img = bpy.data.images.new('Ragged', 64, 64); img.pixels = [.6] * (64 * 64 * 4)
mat = bpy.data.materials.new('Ragged'); mat.use_nodes = True; mat.use_backface_culling = False
nt = mat.node_tree; tex = nt.nodes.new('ShaderNodeTexImage'); tex.image = img
img.filepath_raw = '/tmp/ragged_plain.png'; img.file_format = 'PNG'; img.save()
nt.links.new(tex.outputs['Color'], nt.nodes['Principled BSDF'].inputs['Base Color'])
out.data.materials.clear(); out.data.materials.append(mat)
mod = out.modifiers.new('arm', 'ARMATURE'); mod.object = arm; out.parent = arm
print('tris', sum(len(p.vertices) - 2 for p in out.data.polygons))
bpy.ops.wm.save_as_mainfile(filepath=f"/tmp/cloth_{sex}_final.blend")
# export only armature + outfit
for o in bpy.data.objects: o.select_set(o in (arm, out))
bpy.ops.export_scene.gltf(filepath=f"/tmp/Outfit_RaggedSim_{sex}.glb", use_selection=True, export_animations=False, export_morph=False, export_skins=True, export_image_format='WEBP')
