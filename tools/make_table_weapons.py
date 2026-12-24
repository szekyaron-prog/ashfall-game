"""Makes what the people of the Table carry, each in the hand of the skeleton that the other weapons were made for:
the Host's crook (a root pulled up whole, hung with the skulls of birds) and the carving knife they call Grace.
python3 tools/make_table_weapons.py -- assets/characters        (bpy, or blender -b -P)"""
import bpy, bmesh, sys, math, os
import numpy as np
from mathutils import Vector, Matrix, noise

OUT = sys.argv[sys.argv.index('--') + 1]
V = Vector
WOOD, PALE, BONE, HIDE, IRON, CORD, RED = (.075, .050, .034), (.17, .12, .078), (.52, .46, .35), (.060, .036, .024), (.13, .125, .12), (.15, .11, .065), (.16, .012, .008)


class Work:
    def __init__(self):
        self.bm = bmesh.new(); self.col = self.bm.loops.layers.float_color.new('Color')

    def face(self, vs, cs, smooth=True):
        f = self.bm.faces.new(vs); f.smooth = smooth
        for l, c in zip(f.loops, cs): l[self.col] = (*c, 1)

    def rod(self, pts, rad, ink, seg=14, flat=1.0, up=V((0, 0, 1))):
        """rad(t, angle) metres, ink(t, angle, point) colour."""
        n = len(pts); rows = []
        for i, p in enumerate(pts):
            d = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized(); s = (up - d * up.dot(d))
            s = s.normalized() if s.length > .05 else d.orthogonal().normalized(); q = d.cross(s); row = []; t = i / (n - 1)
            for k in range(seg):
                a = math.tau * k / seg; v = p + (s * math.cos(a) * flat + q * math.sin(a)) * rad(t, a); row.append((self.bm.verts.new(v), ink(t, a, v)))
            rows.append(row)
        for a, b in zip(rows, rows[1:]):
            for k in range(seg):
                z = (a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]); self.face([e[0] for e in z], [e[1] for e in z])
        for r in (rows[0][::-1], rows[-1]): self.face([e[0] for e in r], [e[1] for e in r])

    def lump(self, at, size, rot, shape, ink, div=4):
        """A ball pushed about: shape(unit vector) -> length."""
        o = bmesh.new(); bmesh.ops.create_icosphere(o, subdivisions=div, radius=1); o.verts.ensure_lookup_table(); new = []
        for v in o.verts:
            u = v.co.copy(); new.append((self.bm.verts.new(at + rot @ V([u[i] * size[i] * shape(u) for i in range(3)])), ink(u)))
        for f in o.faces: self.face([new[v.index][0] for v in f.verts], [new[v.index][1] for v in f.verts])
        o.free()


mix = lambda a, b, k: tuple(x + (y - x) * min(1, max(0, k)) for x, y in zip(a, b))
curve = lambda pts, n: [V(p) for p in spline(np.array(pts, float), n)]


def spline(p, n):
    p = np.concatenate([2 * p[:1] - p[1:2], p, 2 * p[-1:] - p[-2:-1]]); t = np.linspace(0, len(p) - 3 - 1e-6, n); i = t.astype(int); u = (t - i)[:, None]
    a, b, c, d = p[i], p[i + 1], p[i + 2], p[i + 3]
    return .5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u ** 2 + (3 * b - a - 3 * c + d) * u ** 3)


def bark(t, a, v):
    g = noise.noise(V((v.x * 55 + math.cos(a) * 2, v.y * 6, v.z * 55 + math.sin(a) * 2))); k = noise.noise(v * 9)
    return mix(mix(WOOD, PALE, .45 + .7 * k), (.012, .009, .007), 2.2 * (g - .12))


def bird(w, at, yaw, s):
    """A crow's skull, beak down."""
    R = Matrix.Rotation(yaw, 3, 'Y')
    hole = lambda u: math.exp(-(((abs(u.x) - .75) / .34) ** 2 + ((u.y - .02) / .36) ** 2 + ((u.z - .42) / .4) ** 2) ** 2)
    w.lump(at, (.020 * s, .023 * s, .026 * s), R, lambda u: 1 - .38 * hole(u), lambda u: mix(mix(BONE, (.26, .20, .13), .5 - .6 * u.y), (.01, .008, .007), 1.2 * hole(u)))
    b = [at + R @ V(q) * s for q in ((0, -.010, .012), (0, -.030, .022), (0, -.055, .023), (0, -.078, .013))]
    w.rod(curve(b, 14), lambda t, a: s * (.0125 * (1 - t) ** .8 + .0008), lambda t, a, v: mix(BONE, (.09, .075, .06), t * 1.3), 10, .7)


def crook(w):
    line = curve([(.03, -1.02, 0), (-.012, -.72, .012), (.014, -.38, -.008), (0, 0, 0), (-.010, .30, .010), (.018, .58, -.006), (0, .80, .004), (.022, .93, 0)], 150)
    knots = [(.09, .4, .008), (.24, 2.2, .006), (.37, 4.4, .005), (.66, 1.0, .008), (.80, 3.4, .009), (.88, 5.3, .008)]
    def r(t, a):
        q = .0150 + .0055 * t ** 2 + .003 * (1 - t); q *= 1 + .07 * math.sin(a * 3 + t * 13) + .06 * noise.noise(V((math.cos(a), math.sin(a), t * 24)))
        return q * (.35 + .65 * min(1, t / .03)) + sum(h * math.exp(-((t - y) / .014) ** 2) * max(0, math.cos(a - k)) for y, k, h in knots)
    w.rod(line, r, bark, 18)
    top = line[-1]
    # the root itself: a fist of wood, one long bent finger and three short ones
    w.lump(top + V((.010, .012, 0)), (.036, .034, .030), Matrix(), lambda u: 1 + .32 * noise.noise(u * 2.1 + V((3, 1, 0))), lambda u: bark(0, 0, u * .1), 4)
    for pts, r0, r1 in (([(0, 0, 0), (-.070, .058, .008), (-.150, .070, .0), (-.205, .030, -.010), (-.222, -.034, -.006), (-.196, -.076, .004)], .024, .006), ([(0, 0, 0), (.050, .055, -.010), (.092, .082, -.004), (.130, .070, .012)], .020, .005),
                        ([(0, .01, 0), (.010, .070, .020), (-.004, .122, .030), (.012, .160, .022)], .016, .004), ([(.010, 0, 0), (.036, -.006, .040), (.062, .020, .070)], .013, .004)):
        c = curve([top + V(q) for q in pts], 40); w.rod(c, lambda t, a, r0=r0, r1=r1: (r0 + (r1 - r0) * t ** .7) * (1 + .13 * math.sin(a * 3 + t * 17)), bark, 12)
    # hide where the hand goes, cord below the root
    for t0, t1, c, fat in ((.44, .575, HIDE, .0035), (.86, .925, CORD, .004)):
        seg = line[int(t0 * 149):int(t1 * 149)]; n = len(seg) * 6
        fine = curve([q[:] for q in seg], n)
        w.rod(fine, lambda t, a, t0=t0, t1=t1, fat=fat: r(t0 + (t1 - t0) * t, a) + fat * (.7 + .5 * abs(math.sin(math.pi * (t * (t1 - t0) * 110 + a / math.tau)))), lambda t, a, v, c=c, t0=t0, t1=t1: mix(c, (.01, .008, .006), 1 - abs(math.sin(math.pi * (t * (t1 - t0) * 110 + a / math.tau))) * 1.6), 16)
    def hung(a, L, s, yaw, what):
        b = a + V((.004, -L, .003)); w.rod(curve([a, a + V((.006, -L * .5, .004)), b], 8), lambda t, _: .0014, lambda t, _, v: CORD, 6)
        if what == 'bird': bird(w, b + V((0, -.012 * s, 0)), yaw, s)
        else: w.rod(curve([b, b + V((.004, -.05, 0)), b + V((-.002, -.10 * s, .004))], 12), lambda t, a_: .0045 * s * (1.5 - 1.6 * math.sin(math.pi * min(1, t * 1.02)) ** .5 * .6), lambda t, a_, v: mix(BONE, (.2, .15, .1), noise.noise(v * 60) + .3), 8)
    hung(top + V((-.150, .056, 0)), .055, 1.15, .4, 'bird'); hung(top + V((-.196, -.070, .004)), .02, 1.0, -.5, 'bird'); hung(top + V((.090, .066, 0)), .05, 1.0, 1.1, 'bird')
    for x, L in ((-.100, .05), (-.172, .045), (.052, .06), (.118, .03)): hung(top + V((x, .045, 0)), L, .75, 0, 'bone')


def knife(w):
    grip = curve([(0, -.078, 0), (.006, -.035, 0), (0, .01, 0), (-.004, .046, 0)], 40)
    w.rod(grip, lambda t, a: .0118 + .004 * (2 * t - 1) ** 4 + .0011 * math.sin(a * 2 + t * 7), lambda t, a, v: mix(mix(BONE, (.20, .14, .09), .35 + noise.noise(v * 80)), (.03, .015, .010), 3 * max(0, .05 - min(abs(t - q) for q in (.25, .5, .75)))/.05 * .4), 16, .74)
    w.rod(curve([(0, .040, 0), (-.001, .052, 0)], 6), lambda t, a: .0165, lambda t, a, v: IRON, 16, .8)
    n = 60; rows = []
    for i in range(n + 1):
        t = i / n; y = .048 + .285 * t; back = -.0120 + .012 * t ** 3; edge = (.020 + .016 * math.sin(math.pi * min(1, t * 1.15) ** .9)) * (1 - t ** 5) ** .6
        edge = max(edge, back + .001); edge -= .0022 * max(0, noise.noise(V((t * 34, 1, 0)))) * (t < .95); th = .0021 * (1 - t) + .0004
        prof = ((back, th), (edge * .45, th * .8), (edge, 0), (edge * .45, -th * .8), (back, -th)); row = []
        for k, (x, z) in enumerate(prof):
            q = noise.noise(V((x * 60, y * 40, 3))); c = mix(mix(IRON, (.055, .045, .04), .5 + q), (.46, .45, .43), .9 if k == 2 else 0); c = mix(c, RED, (noise.noise(V((x * 30, y * 16, 8))) + .15) * 2.2 * (1 - t * .3)); row.append((self_v(w, x, y, z), c))
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for k in range(5):
            z = (a[k], a[(k + 1) % 5], b[(k + 1) % 5], b[k]); w.face([e[0] for e in z], [e[1] for e in z], False)
    for r in (rows[0][::-1], rows[-1]): w.face([e[0] for e in r], [e[1] for e in r])


self_v = lambda w, x, y, z: w.bm.verts.new(V((x, y, z)))

for name, like, draw, shift in (('crook', 'battleaxe', crook, .05), ('grace', 'dagger', knife, 0.)):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath='%s/Weapon_%s.glb' % (OUT, like))
    rig = next(o for o in bpy.data.objects if o.type == 'ARMATURE'); old = next(o for o in bpy.data.objects if o.type == 'MESH' and 'Weapon' in o.name)
    for o in list(bpy.data.objects):
        if o not in (rig, old): bpy.data.objects.remove(o)
    # where the old one lies: along its haft, across its blade
    P = np.array([(old.matrix_world @ v.co)[:] for v in old.data.vertices]); c = P.mean(0); vt = np.linalg.svd(P - c, full_matrices=False)[2]; up, across = vt[0], vt[1]
    hand = np.array((rig.matrix_world @ rig.data.bones['mixamorig:RightHand'].tail_local)[:]); t = (P - c) @ up
    if like == 'dagger':
        if (c - hand) @ up < 0: up = -up; t = -t
        low = P[t < t.min() + .10]
    else:
        if np.ptp((P[t > t.max() - .15] - c) @ across) < np.ptp((P[t < t.min() + .15] - c) @ across): up = -up; t = -t
        low = P[(t > t.min() + .1) & (t < t.min() + .45)]
    mid = low.mean(0)
    if abs(((P - mid) @ across).max()) < abs(((P - mid) @ across).min()): across = -across
    grip = mid + up * ((hand - mid) @ up) + up * shift
    if like == 'dagger': grip = mid                                  # the middle of its own handle
    Y = V(up).normalized(); X = V(across); X = (X - Y * X.dot(Y)).normalized(); Z = X.cross(Y)
    place = Matrix((X, Y, Z)).transposed().to_4x4(); place.translation = V(grip)
    w = Work(); draw(w); bmesh.ops.recalc_face_normals(w.bm, faces=w.bm.faces)
    me = bpy.data.meshes.new('Weapon_' + name); w.bm.to_mesh(me); w.bm.free(); me.transform(old.matrix_world.inverted() @ place)
    m = bpy.data.materials.new(name.capitalize()); m.use_nodes = True; bs = m.node_tree.nodes['Principled BSDF']
    vc = m.node_tree.nodes.new('ShaderNodeVertexColor'); vc.layer_name = 'Color'; m.node_tree.links.new(vc.outputs[0], bs.inputs['Base Color']); bs.inputs['Roughness'].default_value = .62 if name == 'crook' else .42
    me.color_attributes.active_color_index = 0; me.color_attributes.render_color_index = 0; me.materials.append(m); groups = [g.name for g in old.vertex_groups]; old.data = me; old.name = 'Weapon_' + name; old.vertex_groups.clear()
    for g in groups: old.vertex_groups.new(name=g)
    old.vertex_groups['mixamorig:RightHand'].add(range(len(me.vertices)), 1.0, 'REPLACE')
    bpy.ops.object.select_all(action='SELECT'); f = '%s/Weapon_%s.glb' % (OUT, name)
    bpy.ops.export_scene.gltf(filepath=f, export_format='GLB', use_selection=True, export_animations=False, export_vertex_color='ACTIVE', export_all_vertex_colors=False)
    print('##', name, len(me.vertices), 'grip', np.round(grip, 3), os.path.getsize(f) // 1024, 'KB')
