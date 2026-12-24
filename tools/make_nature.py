"""Turns downloaded nature models into light game models and textures (see assets/nature/CREDITS.md for who made them).
blender --background --factory-startup --python make_nature.py -- SOURCE_DIR OUT_DIR [part,part]
SOURCE_DIR holds one unpacked folder per model: fir, maple, trees, oldtree, daisy, mud."""
import bpy, bmesh, sys, os, math
import numpy as np
from mathutils import Vector as V, Matrix

A = sys.argv[sys.argv.index("--") + 1:]
SRC, OUT = A[0].replace("\\", "/"), A[1].replace("\\", "/")
PARTS = A[2].split(",") if len(A) > 2 else ["fir", "maple", "trees", "oldtree", "daisy", "mud"]
os.makedirs(OUT, exist_ok=True)


def fresh():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def load(path, data=True):
    im = bpy.data.images.load(SRC + "/" + path)
    if data:
        im.colorspace_settings.name = "Non-Color"   # keep the numbers as they are in the file
    return im


def pixels(im):
    a = np.empty(im.size[0] * im.size[1] * 4, np.float32)
    im.pixels.foreach_get(a)
    return a.reshape(im.size[1], im.size[0], 4)


def save(a, name):
    h, w = a.shape[:2]
    im = bpy.data.images.new(name, w, h, alpha=True)
    im.colorspace_settings.name = "Non-Color"
    im.alpha_mode = "CHANNEL_PACKED"
    im.pixels.foreach_set(np.ascontiguousarray(a, np.float32).ravel())
    im.filepath_raw = OUT + "/" + name + ".png"
    im.file_format = "PNG"
    im.save()


def shrink(a, w):
    """Averages down to width w, colours weighted by how solid they are."""
    while a.shape[1] > w:
        al = a[..., 3:4]
        c = a[..., :3] * np.maximum(al, 1e-3)
        f = lambda q: (q[0::2, 0::2] + q[1::2, 0::2] + q[0::2, 1::2] + q[1::2, 1::2]) / 4
        al2, k = f(al), f(np.maximum(al, 1e-3))
        a = np.concatenate([f(c) / k, al2], -1)
    return a


def bleed(a, turns=24):
    """Spreads leaf colour into the empty space so edges have no dark rim."""
    c, m = a[..., :3].copy(), (a[..., 3] > 0.4)
    for _ in range(turns):
        s, n = np.zeros_like(c), np.zeros(m.shape, np.float32)
        for ax, d in ((0, 1), (0, -1), (1, 1), (1, -1)):
            r = np.roll(m, d, ax)
            s += np.roll(c, d, ax) * r[..., None]
            n += r
        new = (~m) & (n > 0)
        c[new] = s[new] / n[new][:, None]
        m |= new
    return np.concatenate([c, a[..., 3:4]], -1)


def tex(path, name, w, alpha=None, solid=False, ao=None):
    a = pixels(load(path))
    if alpha:
        al = pixels(load(alpha))
        if al.shape != a.shape:
            k = al.shape[0] // a.shape[0]
            al = al[::k, ::k] if k > 1 else al.repeat(a.shape[0] // al.shape[0], 0).repeat(a.shape[1] // al.shape[1], 1)
        a[..., 3] = al[..., 0]
    if solid:
        a[..., 3] = 1
    a = shrink(a, w)
    save(bleed(a) if not solid else a, name)


def mat(name):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    return m


def flat(ob, names, origin=None):
    """Bakes position and turn into the mesh and names its materials."""
    me = ob.data
    if me.users > 1:
        ob.data = me = me.copy()
    m = ob.matrix_world.copy()
    if origin is not None:
        m = Matrix.Translation(-V(origin)) @ m
    me.transform(m)
    if m.determinant() < 0:
        me.flip_normals()
    ob.parent = None
    ob.matrix_world = Matrix()
    for i, x in enumerate(list(me.materials)):
        me.materials[i] = mat(names(x.name if x else ""))
    while len(me.uv_layers) > 1:
        me.uv_layers.remove(me.uv_layers[-1])
    while len(me.color_attributes):
        me.color_attributes.remove(me.color_attributes[0])
    return ob


def join(obs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        for l in o.data.uv_layers:
            l.name = "UVMap"
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.join()
    return obs[0]


def slim(ob, tris):
    n = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    if n > tris:
        d = ob.modifiers.new("d", "DECIMATE")
        d.ratio = tris / n
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.modifier_apply(modifier="d")
    return ob


def out(ob, name):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    ob.data.name = name
    bpy.ops.export_scene.gltf(filepath=OUT + "/" + name + ".glb", use_selection=True, export_format="GLB", export_yup=True,
                              export_materials="EXPORT", export_image_format="NONE", export_animations=False, export_tangents=False)
    d = ob.dimensions
    print("##", name, sum(len(p.vertices) - 2 for p in ob.data.polygons), [round(x, 2) for x in d], "low", round(min(v.co.z for v in ob.data.vertices), 2))


def copy(ob):
    o = ob.copy()
    o.data = ob.data.copy()
    bpy.context.scene.collection.objects.link(o)
    return o


if "fir" in PARTS:
    fresh()
    bpy.ops.import_scene.fbx(filepath=SRC + "/fir/source/Christmass trees pack.fbx")
    obs = {o.name: o for o in bpy.data.objects if o.type == "MESH"}
    for nm, o in obs.items():
        stem, lod = nm.rsplit("_LOD", 1)
        k = stem.split("_")[1] if "_" in stem else "1"
        if lod == "0" and k in "123456":
            continue
        flat(o, lambda x: "nbark" if "Bark" in x else ("needles" if "Brunches" in x else "bill"), o.matrix_world.translation.copy())
        if lod == "3":
            continue
        out(o, "fir%s_%s" % (k, lod if k in "123456" else int(lod) + 1))
    tex("fir/textures/BrunchesAlbedo.png", "needles", 2048)
    tex("fir/textures/Brunches_normal.png", "needles_n", 1024, solid=True)
    tex("fir/textures/BarkAlbedo.png", "nbark", 512, solid=True)
    tex("fir/textures/Bark_normal.png", "nbark_n", 512, solid=True)

if "maple" in PARTS:
    fresh()
    bpy.ops.import_scene.fbx(filepath=SRC + "/maple/source/Acer tree pack.fbx")
    pick = {"Acer_medium_1": "maple1", "Acer_medium_2": "maple2", "Acer_small_1": "maple3", "Acer_small_2": "maple4", "Acer_Sapling_1": "sapling1", "Acer_Sapling_2": "sapling2", "Acer_Sapling_3": "sapling3"}
    for o in [o for o in bpy.data.objects if o.type == "MESH"]:
        stem, lod = (o.name.rsplit("_LOD", 1) + [""])[:2]
        if stem not in pick or lod not in "12":
            continue
        flat(o, lambda x: "mbark" if "Bark" in x else "maple", o.matrix_world.translation.copy())
        out(o, pick[stem] + "_" + lod)
    tex("maple/textures/Cluster_albedo.png", "maple", 1024, "maple/textures/Cluster_Opacity.png")
    tex("maple/textures/Cluster_Normal.png", "maple_n", 1024, solid=True)
    tex("maple/textures/bark_basecolor.png", "mbark", 1024, solid=True)
    tex("maple/textures/bark_normal.png", "mbark_n", 1024, solid=True)

if "trees" in PARTS:
    fresh()
    bpy.ops.import_scene.fbx(filepath=SRC + "/trees/source/trees.fbx")
    trunks = [o for o in bpy.data.objects if o.name.startswith("tree")]
    for o in trunks:
        at = o.matrix_world.translation.copy()
        kids = [c for c in o.children if c.type == "MESH"]
        for c in kids + [o]:
            flat(c, lambda x: "twigs" if "branch" in x else "dbark", at)
        n = o.name[-1]
        far = join([slim(copy(o), 700 if n in "156" else 400)] + [copy(k) for k in kids])   # from afar: a plainer trunk, the twigs as they are
        out(far, "wither%s_2" % n)
        out(join([o] + kids), "wither%s_1" % n)
    tex("trees/textures/bark1Color.png", "dbark", 1024, solid=True)
    tex("trees/textures/bark1Normal.png", "dbark_n", 1024, solid=True)
    tex("trees/textures/branch1Color.png", "twigs", 1024)

if "oldtree" in PARTS:
    fresh()
    bpy.ops.import_scene.gltf(filepath=SRC + "/oldtree/source/old treee.glb")
    o = [o for o in bpy.data.objects if o.type == "MESH"][0]
    flat(o, lambda x: "witch")
    me = o.data
    bm = bmesh.new()      # the file has every seam cut open: sew it up, or thinning it out tears holes
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bm.to_mesh(me)
    bm.free()
    co = np.empty(len(me.vertices) * 3, np.float32)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    lo, hi = co[:, 2].min(), co[:, 2].max()
    H = 10.5 / (hi - lo)
    ring = co[(co[:, 2] > lo + 0.3 * (hi - lo)) & (co[:, 2] < lo + 0.34 * (hi - lo))]
    c = ring.mean(0)
    me.transform(Matrix.Scale(H, 4) @ Matrix.Translation((-c[0], -c[1], -(lo + 0.035 * (hi - lo)))))
    base = copy(o)
    out(slim(copy(o), 26000), "witchtree_1")
    out(slim(copy(o), 11000), "witchtree_2")
    # a stump: the foot of the same tree, broken off
    bm = bmesh.new()
    bm.from_mesh(base.data)
    r = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 2.15), plane_no=(0.22, 0.1, 1), clear_outer=True)
    rim = [e for e in r["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
    seen, best = set(), []
    for e in rim:   # the longest loop is the trunk, the others are stray boughs
        if e in seen:
            continue
        group, todo = [], [e]
        while todo:
            q = todo.pop()
            if q in seen:
                continue
            seen.add(q)
            group.append(q)
            for v in q.verts:
                todo += [x for x in v.link_edges if x in rim and x not in seen]
        if len(group) > len(best):
            best = group
    vs = list({v for e in best for v in e.verts})
    mid = sum((v.co for v in vs), V()) / len(vs)
    hollow = bm.verts.new(mid - V((0, 0, 0.75)))
    uv = bm.loops.layers.uv.active
    bm.faces.ensure_lookup_table()
    for e in best:
        f = bm.faces.new((e.verts[0], e.verts[1], hollow))
        f.material_index = 1
        for l in f.loops:
            d = l.vert.co - mid
            l[uv].uv = (0.5 + d.x * 0.4, 0.5 + d.y * 0.4)
        f.normal_update()
        if f.normal.z < 0:
            f.normal_flip()
    # drop pieces that no longer hang on the trunk
    keep, todo = set(), [hollow]
    while todo:
        v = todo.pop()
        if v in keep:
            continue
        keep.add(v)
        todo += [e.other_vert(v) for e in v.link_edges]
    if len(keep) > 2000:
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if v not in keep], context="VERTS")
    bm.to_mesh(base.data)
    base.data.materials.append(mat("rotten"))
    base.data.transform(Matrix.Scale(0.42, 4))
    out(slim(copy(base), 5000), "witchstump_1")
    out(slim(base, 1100), "witchstump_2")
    im = [i for i in bpy.data.images if i.size[0] > 0]
    print("##", [(i.name, tuple(i.size)) for i in im])
    tex("oldtree/textures/Image_0_1.jpeg", "witch", 2048, solid=True)
    # the normal map that came with it is almost flat: read the grooves from the light and dark of the bark instead
    a = shrink(pixels(load("oldtree/textures/Image_0_1.jpeg")), 1024)
    g = a[..., :3].mean(-1)
    soft = (g + np.roll(g, 1, 0) + np.roll(g, -1, 0) + np.roll(g, 1, 1) + np.roll(g, -1, 1)) / 5
    dx, dy = (np.roll(soft, -1, 1) - np.roll(soft, 1, 1)) * 3.2, (np.roll(soft, -1, 0) - np.roll(soft, 1, 0)) * 3.2
    v = np.stack([-dx, -dy, np.ones_like(dx)], -1)
    v /= np.linalg.norm(v, axis=-1, keepdims=True)
    save(np.concatenate([v * 0.5 + 0.5, np.ones_like(g)[..., None]], -1), "witch_n")

if "daisy" in PARTS:
    fresh()
    bpy.ops.import_scene.fbx(filepath=SRC + "/daisy/source/Daisy pack.fbx")
    for i, n in enumerate(["Daisy_patch_small_1", "Daisy_patch_small_2", "Daisy_patch_big_3"]):
        o = bpy.data.objects[n + "_LOD1"]
        flat(o, lambda x: "daisy", o.matrix_world.translation.copy())
        out(o, "daisy%d" % (i + 1))
    tex("daisy/textures/Daisy_BaseColor_1.jpg", "daisy", 512, "daisy/textures/Daisy_Alpha_1.jpg")

if "mud" in PARTS:
    fresh()
    bpy.ops.import_scene.fbx(filepath=SRC + "/mud/source/ground_close_11.zip_x/ground_close_11.FBX")
    g = bpy.data.objects["ground_close_11"]
    for o in list(bpy.data.objects):
        if o != g:
            bpy.data.objects.remove(o)
    lo = [min((g.matrix_world @ V(c))[i] for c in g.bound_box) for i in range(3)]
    hi = [max((g.matrix_world @ V(c))[i] for c in g.bound_box) for i in range(3)]
    sc = bpy.context.scene
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.type = "ORTHO"
    side = 0.66 * min(hi[0] - lo[0], hi[1] - lo[1])
    cam.data.ortho_scale = side
    cam.location = ((lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, hi[2] + 1)
    sc.render.engine = "BLENDER_EEVEE"
    sc.render.resolution_x = sc.render.resolution_y = 1280
    sc.view_settings.view_transform = "Raw"
    sc.render.image_settings.file_format = "PNG"
    m = bpy.data.materials.new("m")
    m.use_nodes = True
    nt = m.node_tree
    g.data.materials.clear()
    g.data.materials.append(m)
    em, ou = nt.nodes.new("ShaderNodeEmission"), nt.nodes["Material Output"]
    nt.links.new(em.outputs[0], ou.inputs["Surface"])
    ti = nt.nodes.new("ShaderNodeTexImage")
    ti.image = load("mud/textures/ground_close_11_albedo.jpeg")
    tn = nt.nodes.new("ShaderNodeTexImage")
    tn.image = load("mud/textures/ground_close_11_NormalsMap.jpeg")
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(tn.outputs[0], nm.inputs["Color"])
    ma, ad = nt.nodes.new("ShaderNodeVectorMath"), nt.nodes.new("ShaderNodeVectorMath")
    ma.operation = "SCALE"
    ma.inputs["Scale"].default_value = 0.5
    ad.operation = "ADD"
    ad.inputs[1].default_value = (0.5, 0.5, 0.5)
    nt.links.new(nm.outputs[0], ma.inputs[0])
    nt.links.new(ma.outputs[0], ad.inputs[0])
    got = {}
    for key, sock in (("a", ti.outputs[0]), ("n", ad.outputs[0])):
        nt.links.new(sock, em.inputs[0])
        sc.render.filepath = OUT + "/_%s.png" % key
        bpy.ops.render.render(write_still=True)
        im = bpy.data.images.load(sc.render.filepath)
        im.colorspace_settings.name = "Non-Color"
        got[key] = pixels(im)
        os.remove(sc.render.filepath)

    def tile(a, n=1024):
        """Folds the overlapping rim over so that the picture repeats without a seam."""
        r = a.shape[0] - n
        for ax in (0, 1):
            a = np.moveaxis(a, ax, 0)
            t = np.linspace(0, 1, r, dtype=np.float32)[:, None, None]
            t = t * t * (3 - 2 * t)
            b = a[:n].copy()
            b[:r] = a[:r] * t + a[n:] * (1 - t)
            a = np.moveaxis(b, 0, ax)
        return a
    a = tile(got["a"])
    low = np.fft.fft2(a[..., :3].mean(-1))      # evens out large light and dark patches, which would show the repeat
    fx, fy = np.fft.fftfreq(1024)[:, None] * 1024, np.fft.fftfreq(1024)[None] * 1024
    lo_ = np.fft.ifft2(low * np.exp(-(fx ** 2 + fy ** 2) / 8.0)).real
    a[..., :3] *= (lo_.mean() / np.maximum(lo_, 0.02))[..., None]
    a[..., 3] = 1
    save(np.clip(a, 0, 1), "wood_floor")
    b = tile(got["n"])
    v = b[..., :3] * 2 - 1
    v /= np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-4)
    b[..., :3] = v * 0.5 + 0.5
    b[..., 3] = 1
    save(b, "wood_floor_n")
print("## DONE")
