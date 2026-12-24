"""Makes the reaper's scythe that comes out of the Stag, in the hand of the same skeleton as the other weapons.
blender -b --factory-startup --python-exit-code 1 -P tools/make_scythe.py -- assets/characters/Weapon_battleaxe.glb assets/characters/Weapon_scythe.glb [picture.png]"""
import bpy, bmesh, sys, math, os, tempfile
import numpy as np
from mathutils import Vector, Matrix

A = sys.argv[sys.argv.index('--') + 1:]
rng = np.random.default_rng(9)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=A[0])
rig = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
axe = next(o for o in bpy.data.objects if o.type == 'MESH' and 'Weapon' in o.name)
for o in list(bpy.data.objects):
    if o not in (rig, axe):
        bpy.data.objects.remove(o)

# where the axe lies: along its haft, across its blade
P = np.array([(axe.matrix_world @ v.co)[:] for v in axe.data.vertices])
c = P.mean(0)
vt = np.linalg.svd(P - c, full_matrices=False)[2]
up, across = vt[0], vt[1]
t = (P - c) @ up
if np.ptp((P[t > t.max() - .15] - c) @ across) < np.ptp((P[t < t.min() + .15] - c) @ across):
    up = -up; t = -t
low = P[(t > t.min() + .1) & (t < t.min() + .45)]          # the bare haft
mid = low.mean(0)
if abs(((P - mid) @ across).max()) < abs(((P - mid) @ across).min()):
    across = -across
hand = np.array((rig.matrix_world @ rig.data.bones['mixamorig:RightHand'].tail_local)[:])
grip = mid + up * ((hand - mid) @ up) + up * 0.05
Y = Vector(up).normalized(); X = Vector(across); X = (X - Y * X.dot(Y)).normalized(); Z = X.cross(Y)
place = Matrix((X, Y, Z)).transposed().to_4x4(); place.translation = Vector(grip)

bm = bmesh.new()
uvl = bm.loops.layers.uv.new('UVMap')


def face(vs, uvs):
    f = bm.faces.new(vs)
    f.smooth = True
    for l, q in zip(f.loops, uvs):
        l[uvl].uv = q


def tube(pts, rad, seg, u0, u1, v0, v1, cap=True):
    """A round rod through points; rad(i, angle) in metres."""
    n = len(pts); rows = []
    side = Vector((0, 0, 1))
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
        s = (side - d * side.dot(d)).normalized(); q = d.cross(s)
        rows.append([bm.verts.new(p + (s * math.cos(a) + q * math.sin(a)) * rad(i, a)) for a in [math.tau * k / seg for k in range(seg)]])
    for i in range(n - 1):
        for k in range(seg):
            a, b = u0 + (u1 - u0) * k / seg, u0 + (u1 - u0) * (k + 1) / seg
            y0, y1 = v0 + (v1 - v0) * i / (n - 1), v0 + (v1 - v0) * (i + 1) / (n - 1)
            face([rows[i][k], rows[i][(k + 1) % seg], rows[i + 1][(k + 1) % seg], rows[i + 1][k]], [(a, y0), (b, y0), (b, y1), (a, y1)])
    if cap:
        for r, y in ((list(reversed(rows[0])), v0), (rows[-1], v1)):
            face(r, [((u0 + u1) / 2 + (u1 - u0) * .3 * math.cos(math.tau * k / seg), y + .01 * math.sin(math.tau * k / seg)) for k in range(seg)])


def haft(y):
    return Vector((0.05 * math.sin(2.5 * y), y, 0.006 * math.sin(6 * y)))


wob = [rng.uniform(.93, 1.07) for _ in range(80)]
knots = [(-.55, .5, .004), (-.18, 3.2, .003), (.42, 1.2, .005), (.71, 4.4, .004)]
ys = np.linspace(-.8, 1.02, 80)


def wood(i, a):
    r = (.0148 + .0035 * abs(ys[i] - .1)) * (.9 + .1 * wob[i])
    for y, k, h in knots:
        r += h * math.exp(-((ys[i] - y) / .025) ** 2) * max(0, math.cos(a - k)) ** 2
    return r


tube([haft(y) for y in ys], wood, 14, .01, .39, 0, 1)
# leather where the hands go
for y0, y1 in ((-.075, .085), (-.5, -.36)):
    yy = np.linspace(y0, y1, 34)
    tube([haft(y) for y in yy], lambda i, a: .0188 + .0014 * (abs(((yy[i] - y0) / .017 + a / math.tau) % 1 - .5) < .4), 14, .41, .49, 0, 1)
# two handles, each the tine of an antler
for y, sgn, L in ((-.3, -1, .13), (.33, -1, .12)):
    p = haft(y); pts = []
    for k in range(12):
        s = k / 11
        pts.append(p + Vector((sgn * L * s, .055 * s * s, .02 * math.sin(s * 2.4))))
    tube(pts, lambda i, a: .0125 * (1 - (i / 11) ** 2.4) ** .6 + .0015, 10, .91, .99, 0, .5)
    tube([haft(y + d) for d in np.linspace(-.022, .022, 8)], lambda i, a: .0205, 14, .41, .49, .1, .3)

# the blade: up and over, then down like a beak
N = 70; L = .84
pos = haft(.985) + Vector((-.012, .0, 0)); pts = []; dirs = []
for i in range(N + 1):
    s = i / N
    h = math.radians(16 - 88 * s ** 1.25)
    d = Vector((math.cos(h), math.sin(h), 0)); pts.append(pos.copy()); dirs.append(d); pos = pos + d * (L / N)
nick = np.zeros(N + 1)
for k in (13, 24, 25, 38, 47, 55):
    nick[k] = rng.uniform(.005, .012)
rows = []
for i in range(N + 1):
    s = i / N; d = dirs[i]; dn = Vector((d.y, -d.x, 0))      # towards the edge, the inside of the curve
    wide = (.098 * (1 - s ** 2.6) ** .75 * (.72 + .28 * min(1, s * 6))) + .0015
    thick = .0042 * (1 - s) + .0009
    e = wide - nick[i]
    prof = [(-.004, 0), (0, thick * 1.5), (.012, thick * 1.5), (.02, thick * .75), (e * .72, thick * .5), (e, 0), (e * .72, -thick * .5), (.02, -thick * .75), (.012, -thick * 1.5), (0, -thick * 1.5)]
    prof = [(min(a, e), z) for a, z in prof]
    rows.append(([bm.verts.new(pts[i] + dn * a + Vector((0, 0, z))) for a, z in prof], [a / .102 for a, z in prof]))
for i in range(N):
    for k in range(10):
        k2 = (k + 1) % 10
        a, b = rows[i][1][k], rows[i][1][k2]
        u = lambda q: .51 + .38 * min(1, max(0, q))
        face([rows[i][0][k], rows[i][0][k2], rows[i + 1][0][k2], rows[i + 1][0][k]], [(u(a), i / N), (u(b), i / N), (u(rows[i + 1][1][k2]), (i + 1) / N), (u(rows[i + 1][1][k]), (i + 1) / N)])
face(list(reversed(rows[0][0])), [(.52, 0)] * 10); face(rows[-1][0], [(.52, 1)] * 10)
# iron rings that hold it to the haft
for y in (.93, .985):
    tube([haft(y + d) for d in np.linspace(-.014, .014, 6)], lambda i, a: .0245 + .002 * (i in (0, 5)), 16, .51, .56, .02, .12)
bm.normal_update()
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
me = bpy.data.meshes.new('Weapon_scythe'); bm.to_mesh(me); bm.free()
me.transform(axe.matrix_world.inverted() @ place)

# ---------------- what it is made of ----------------
S = 1024


def fbm(sx, sy, seed):
    r = np.random.default_rng(seed); out = np.zeros((S, S)); amp = 1
    for o in range(5):
        gx, gy = max(2, int(sx * 2 ** o)), max(2, int(sy * 2 ** o))
        g = r.random((gy + 1, gx + 1)); g[:, -1] = g[:, 0]
        x = np.linspace(0, gx, S, endpoint=False); y = np.linspace(0, gy, S, endpoint=False)
        xi, yi = x.astype(int), y.astype(int); fx = x - xi; fy = (y - yi)[:, None]
        fx = fx * fx * (3 - 2 * fx); fy = fy * fy * (3 - 2 * fy)
        out += amp * ((g[yi][:, xi] * (1 - fx) + g[yi][:, xi + 1] * fx) * (1 - fy) + (g[yi + 1][:, xi] * (1 - fx) + g[yi + 1][:, xi + 1] * fx) * fy); amp *= .5
    return out / 1.9375


u = (np.arange(S) + .5) / S; U, V = np.meshgrid(u, u)
col = np.zeros((S, S, 3)); hgt = np.zeros((S, S)); rough = np.ones((S, S)); metal = np.zeros((S, S))
g1, g2, g3, g4 = fbm(60, 3, 1), fbm(6, 6, 2), fbm(24, 24, 3), fbm(90, 90, 4)
smooth = lambda a, b, x: np.clip((x - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((x - a) / (b - a), 0, 1))
mix = lambda a, b, k: a + (np.asarray(b) - a) * k[..., None]
W = U < .4
cr = smooth(.56, .7, g1)
wc = mix(np.ones((S, S, 3)) * (.085, .058, .04), (.19, .135, .09), g1 * .5 + g2 * .5); wc = mix(wc, (.02, .014, .011), cr)
wc = mix(wc, (.07, .012, .008), smooth(.55, .7, fbm(3, 5, 7)) * .7)
col[W] = wc[W]; hgt[W] = (g1 * .7 - cr * .6)[W]; rough[W] = (.62 + .25 * g3)[W]
Q = (U >= .4) & (U < .5)
tw = np.abs(((V * 9.4 + (U - .4) * 10) % 1) - .5)
lc = mix(np.ones((S, S, 3)) * (.055, .035, .024), (.12, .075, .048), g3 * smooth(.05, .3, tw))
col[Q] = lc[Q]; hgt[Q] = (smooth(0, .2, tw) * 1.2 + g4 * .3)[Q]; rough[Q] = (.55 + .3 * g3)[Q]
B = (U >= .5) & (U < .9)
x = (U - .51) / .38                                   # 0 the back, 1 the edge
hone = smooth(.6, .74, x + (g3 - .5) * .1)
pit = smooth(.58, .68, g3 * .6 + g4 * .4)
bc = mix(np.ones((S, S, 3)) * (.075, .072, .074), (.17, .16, .155), g2)
bc = mix(bc, (.5, .49, .47), hone * (.6 + .4 * g4)); bc = mix(bc, (.11, .048, .024), pit * (1 - hone * .8) * .85)
bl = smooth(.52, .66, fbm(5, 8, 11)) * (.35 + .65 * x.clip(0, 1)); bc = mix(bc, (.075, .006, .004), bl * .85)
# a row of cuts along the back: one for each harvest
marks = np.zeros((S, S)); r = np.random.default_rng(3)
for k in range(41):
    y0 = .1 + k * .0165; ln = r.uniform(-.004, .004)
    marks = np.maximum(marks, smooth(.0024, .0009, np.abs(V - y0 - (x - .3) * .03 - ln)) * (x > .235) * (x < r.uniform(.43, .5)))
bc = mix(bc, (.02, .016, .014), marks)
col[B] = bc[B]; hgt[B] = (g4 * .25 - pit * .6 - marks * 1.4 + hone * .1)[B]; rough[B] = np.clip(.5 - hone * .22 + pit * .4 - bl * .2, .12, 1)[B]; metal[B] = np.clip(1 - pit * .8 - bl * .9, 0, 1)[B]
K = U >= .9
bn = mix(np.ones((S, S, 3)) * (.36, .29, .19), (.12, .08, .05), smooth(.45, .75, g1)); col[K] = bn[K]; hgt[K] = (-g1 * .7)[K]; rough[K] = .5
gx = np.roll(hgt, -1, 1) - np.roll(hgt, 1, 1); gy = np.roll(hgt, -1, 0) - np.roll(hgt, 1, 0)
nrm = np.dstack([-gx * 5, -gy * 5, np.ones((S, S))]); nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
tmp = tempfile.mkdtemp()


def picture(name, a, data):
    im = bpy.data.images.new(name, S, S, alpha=False)
    if data:
        im.colorspace_settings.name = 'Non-Color'
    else:                                             # what is in a picture is brighter than what it stands for
        a = np.where(a <= .0031308, a * 12.92, 1.055 * np.clip(a, 1e-6, 1) ** (1 / 2.4) - .055)
    im.pixels.foreach_set(np.dstack([a, np.ones((S, S))]).astype(np.float32).ravel())
    im.filepath_raw = os.path.join(tmp, name + '.png'); im.file_format = 'PNG'; im.save(); im.source = 'FILE'
    return im


m = bpy.data.materials.new('Scythe'); m.use_nodes = True
nt = m.node_tree; bs = nt.nodes['Principled BSDF']
tx = {}
for n, a, d in (('scythe_c', col, False), ('scythe_orm', np.dstack([np.ones((S, S)), rough, metal]), True), ('scythe_n', nrm * .5 + .5, True)):
    tx[n] = nt.nodes.new('ShaderNodeTexImage'); tx[n].image = picture(n, a, d)
nt.links.new(tx['scythe_c'].outputs[0], bs.inputs['Base Color'])
sp = nt.nodes.new('ShaderNodeSeparateColor'); nt.links.new(tx['scythe_orm'].outputs[0], sp.inputs[0])
nt.links.new(sp.outputs[1], bs.inputs['Roughness']); nt.links.new(sp.outputs[2], bs.inputs['Metallic'])
nm = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(tx['scythe_n'].outputs[0], nm.inputs['Color']); nt.links.new(nm.outputs[0], bs.inputs['Normal'])
me.materials.append(m)
old = axe.data; groups = [g.name for g in axe.vertex_groups]
axe.data = me; axe.name = 'Weapon_scythe'
axe.vertex_groups.clear()
for n in groups:
    axe.vertex_groups.new(name=n)
g = axe.vertex_groups['mixamorig:RightHand']
g.add(range(len(me.vertices)), 1.0, 'REPLACE')
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=A[1], export_format='GLB', use_selection=True, export_animations=False, export_image_format='WEBP', export_image_quality=88, export_tangents=False)
print('SCYTHE', len(me.vertices), 'grip', grip.round(3), 'KB', os.path.getsize(A[1]) // 1024)

if len(A) > 2:
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'; sc.cycles.samples = 24; sc.cycles.device = 'CPU'; sc.render.threads_mode = 'FIXED'; sc.render.threads = 6
    sc.render.resolution_x, sc.render.resolution_y = 900, 900
    cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera = cam
    look = place @ Vector((.3, .15, 0)); at = place @ Vector((.3, .15, 2.6))
    z = (at - look).normalized(); yy = (Y - z * Y.dot(z)).normalized(); mt = Matrix((yy.cross(z), yy, z)).transposed().to_4x4(); mt.translation = at; cam.matrix_world = mt
    for q, e in (((1.5, 2, 2), 90), ((-2, 1, 1.5), 40)):
        l = bpy.data.objects.new('l', bpy.data.lights.new('l', 'AREA')); l.data.energy = e; l.data.size = 1.5; sc.collection.objects.link(l)
        p = place @ Vector(q); l.matrix_world = Matrix.Translation(p) @ (look - p).to_track_quat('-Z', 'Y').to_matrix().to_4x4()
    sc.world = bpy.data.worlds.new('w'); sc.world.color = (.05, .05, .06)
    sc.render.filepath = A[2]; bpy.ops.render.render(write_still=True)