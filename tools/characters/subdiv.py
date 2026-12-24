"""High-detail faces that keep their shapes: Catmull-Clark the body and eye meshes once
(after joining the glTF triangles back into quads), carrying every face shape key along.
Run: python subdiv.py in.glb out.glb"""
import bpy, bmesh, sys, numpy as np
a = sys.argv[sys.argv.index('--') + 1:]; src, dst = a[0], a[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src, merge_vertices=True)
def subdivide(ob, levels=1):
    me = ob.data; keys = me.shape_keys.key_blocks if me.shape_keys else []
    names = [k.name for k in keys]; rel = [k.relative_key.name for k in keys]
    co = [np.array([v.co[:] for v in k.data]) for k in keys] if keys else [np.array([v.co[:] for v in me.vertices])]
    vals = [k.value for k in keys]
    # topology work on the basis only
    if keys: ob.shape_key_clear()
    bpy.context.view_layer.objects.active = ob; ob.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.mesh.tris_convert_to_quads(face_threshold=0.70, shape_threshold=0.70, uvs=True, seam=True)
    bpy.ops.object.mode_set(mode='OBJECT')
    def subdiv_positions(P):
        for v, p in zip(me.vertices, P): v.co = p
        m = ob.modifiers.new('s', 'SUBSURF'); m.levels = levels; m.uv_smooth = 'PRESERVE_BOUNDARIES'; m.boundary_smooth = 'PRESERVE_CORNERS'
        dg = bpy.context.evaluated_depsgraph_get(); ev = ob.evaluated_get(dg); em = ev.to_mesh()
        out = np.array([v.co[:] for v in em.vertices]); ev.to_mesh_clear(); ob.modifiers.remove(m)
        return out
    newco = [subdiv_positions(P) for P in co]
    for v, p in zip(me.vertices, co[0]): v.co = p
    m = ob.modifiers.new('s', 'SUBSURF'); m.levels = levels; m.uv_smooth = 'PRESERVE_BOUNDARIES'; m.boundary_smooth = 'PRESERVE_CORNERS'
    bpy.ops.object.modifier_apply(modifier='s')
    assert len(me.vertices) == len(newco[0]), (len(me.vertices), len(newco[0]))
    if keys:
        for i, n in enumerate(names):
            k = ob.shape_key_add(name=n, from_mix=False)
            k.data.foreach_set('co', newco[i].astype(np.float32).ravel())
        for i, n in enumerate(names):
            kb = me.shape_keys.key_blocks[n]; kb.relative_key = me.shape_keys.key_blocks[rel[i]]; kb.value = vals[i]
    for p in me.polygons: p.use_smooth = True
    ob.select_set(False)
    print(ob.name, 'verts', len(me.vertices), 'keys', len(names))
for ob in [o for o in bpy.data.objects if o.type == 'MESH']:
    n = ob.name.lower()
    if n.startswith('body'):
        subdivide(ob)
for o in bpy.data.objects: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=dst, export_animations=True, export_skins=True, export_morph=True, export_morph_normal=False,
                          export_image_format='WEBP', export_yup=True, export_force_sampling=False)
