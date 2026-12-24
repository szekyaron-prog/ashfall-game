import bpy, sys
a = sys.argv[sys.argv.index('--') + 1:]; src, dst, N = a[0], a[1], int(a[2])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
for o in bpy.data.objects:
    if o.type == 'ARMATURE':
        o.data.pose_position = 'REST'
        if o.animation_data: o.animation_data.action = None
body = [o for o in bpy.data.objects if o.type == 'MESH' and o.name.lower().startswith('body')][0]
for o in bpy.data.objects:
    if o.type == 'MESH' and o is not body and not o.name.lower().startswith('eyes'):
        o.hide_render = True
sc = bpy.context.scene; w = bpy.data.worlds.new('w'); sc.world = w; w.light_settings.distance = float(a[3]) if len(a) > 3 else 0.04; sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 48
sc.render.bake.margin = 8
img = bpy.data.images.new('ao', N, N, float_buffer=False)
for m in body.data.materials:
    nt = m.node_tree; n = nt.nodes.new('ShaderNodeTexImage'); n.image = img; nt.nodes.active = n
[o.select_set(False) for o in bpy.data.objects]; bpy.context.view_layer.objects.active = body; body.select_set(True)
bpy.ops.object.bake(type='AO', use_selected_to_active=False)
img.filepath_raw = dst; img.file_format = 'PNG'; img.save()
print('baked', dst)
