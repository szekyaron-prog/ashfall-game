"""Carves caves and grows what hangs in them. Nothing here is downloaded.
blender --background --factory-startup --python make_cave.py -- OUT_DIR parts|den|... 
parts: stalactites, stalagmites, columns and rubble (cave_parts.glb). Any other word is a cave from PLANS (cave_NAME.glb).
Plans are in the game's own directions: x, height, z. The floor is at 0. Walls only ever bulge away from where feet can go."""
import bpy, bmesh, sys, math, random
import numpy as np
from mathutils import Vector as V, Matrix, noise

A = sys.argv[sys.argv.index("--") + 1:]
OUT = A[0].replace("\\", "/")
# tunnels: middle line, half width, height. halls: centre, radius, height. holes: x, z, radius, top (where light falls in)
PLANS = {"den": {
    "tunnels": [([(0, 3.5), (0, 0), (-3, -9), (2, -19), (0, -30), (0, -40)], 2.15, 3.0), ([(0, -54), (4, -65), (2, -74), (2, -82)], 2.15, 3.2)],
    "halls": [((0, -47), 12.3, 7.0)],
    "holes": [(1.5, -46.0, 1.0, 13.0), (-7.5, -53.0, .7, 11.0)],
    "walk": 1.35, "walk_hall": 10.5, "seed": 4}}


def bend(pts, step=.42):
    """The same soft line as Hollow.line() in the game."""
    out = []
    for i in range(len(pts) - 1):
        a, b, p, q = pts[i], pts[i + 1], pts[max(i - 1, 0)], pts[min(i + 2, len(pts) - 1)]
        n = max(2, int(math.dist(a, b) / step))
        for k in range(n):
            t = k / n
            out.append(tuple(.5 * (2 * a[j] + (b[j] - p[j]) * t + (2 * p[j] - 5 * a[j] + 4 * b[j] - q[j]) * t * t + (3 * a[j] - p[j] - 3 * b[j] + q[j]) * t ** 3) for j in (0, 1)))
    return out


# calm: x, z, radius where the wall is worn smoother (the letters clawed into it)
PLANS["stag"] = {
    "tunnels": [([(0, 3.4)] + bend([(0, 1.5), (0, 0), (-1.6, -6), (1.2, -12), (0, -18), (0, -26)])[:-14], 1.5, 2.75)],
    "halls": [((0, -26), 5.95, 4.7)],
    "holes": [(3.0, -29.3, .45, 8.5), (-2.6, -26.2, .4, 8.0)],
    "calm": [(-4.4, -30.0, 2.6)],
    "walk": .7, "walk_hall": 5.1, "seed": 12, "faces": 60000, "voxel": .125}


# the Table: a way in, a room to eat in, cells to the left of it, a larder to the right, the stone at the end and an older room behind
PLANS["cult"] = {
    "tunnels": [([(0, 3.4)] + bend([(0, 1.5), (0, 0), (-2, -7), (1, -14), (0, -22)]), 1.75, 2.9), ([(-7, -29), (-13, -31), (-20, -31), (-36, -31)], 1.75, 2.9), ([(7, -29), (13, -27), (19, -26)], 1.6, 2.8),
                ([(0, -36), (-2, -42), (1, -48), (0, -55)], 1.75, 3.1), ([(8, -67), (15, -69), (19, -68)], 1.4, 2.6)] + [([(x, -31), (x, -36)], 1.35, 2.6) for x in (-20, -27, -34)],
    "halls": [((0, -29), 9., 5.2), ((22, -26), 4.7, 4.0), ((0, -64), 10.6, 8.2), ((22, -68), 4.3, 3.6)] + [((x, -36.6), 2.6, 3.4) for x in (-20, -27, -34)],
    "hall_walk": [7.9, 3.8, 9.3, 3.4, 1.9, 1.9, 1.9],
    "holes": [(-1.5, -66.0, .9, 15.0), (3.2, -26.5, .4, 10.0)],
    "walk": .85, "seed": 21, "faces": 170000, "voxel": .15}


def reach(q):
    """Every hall with how far from its middle feet can go."""
    return [(c, w) for (c, _, _), w in zip(q["halls"], q.get("hall_walk") or [q["walk_hall"]] * len(q["halls"]))]


def new(name, bm):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return o


def apply(o, kind, **k):
    bpy.context.view_layer.objects.active = o
    m = o.modifiers.new(kind, kind)
    for a, b in k.items():
        setattr(m, a, b)
    bpy.ops.object.modifier_apply(modifier=m.name)


def seg_d(p, a, b):
    ab = b - a
    t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
    return np.linalg.norm(p - a - t[:, None] * ab, axis=1)


def shell(name):
    q = PLANS[name]
    r = random.Random(q["seed"])
    bm = bmesh.new()

    def blob(x, y, z, sx, sy, sz):       # game directions
        bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1, matrix=Matrix.Translation((x, -z, y)) @ Matrix.Diagonal((sx, sz, sy, 1)))
    for pts, wide, tall in q["tunnels"]:
        k, u = 0, wide / 2.15
        for a, b in zip(pts, pts[1:]):
            n = max(1, int(math.dist(a, b) / .7))
            for i in range(n + 1):
                x, z = [e + (f - e) * i / n for e, f in zip(a, b)]
                h = tall * (1 + .22 * noise.noise((x * .3, z * .22, 7)))
                blob(x, h * .36, z, wide, h * .64, wide)
                k += 1
                if k % 4 == 0:          # alcoves, clefts going up and shelves
                    w = r.choice((-1, 1))
                    if r.random() < .5:
                        blob(x + w * r.uniform(1.0, 1.7) * u, r.uniform(.8, 1.9) * u, z, r.uniform(1.2, 1.8) * u, r.uniform(.8, 1.3) * u, r.uniform(.8, 1.4) * u)
                    else:
                        blob(x + r.uniform(-.6, .6), h * .95, z, r.uniform(.5, .9), r.uniform(1.0, 1.9), r.uniform(.8, 1.5))
    for (cx, cz), R, h in q["halls"]:
        blob(cx, h * .22, cz, R, h * .78, R)
        u = min(1., R / 12.3 * 1.15)
        for i in range(26):
            a = r.uniform(0, math.tau)
            d = R * r.uniform(.62, .95)
            blob(cx + math.cos(a) * d, r.uniform(1.0, 4.6) * u, cz + math.sin(a) * d, r.uniform(2, 3.6) * u, r.uniform(1.3, 2.8) * u, r.uniform(2, 3.6) * u)
    for x, z, R, top in q["holes"]:
        for i in range(12):
            y = min(5.0, top - 5.0) + (top - min(5.0, top - 5.0)) * i / 11
            blob(x + .35 * math.sin(i * .9), y, z + .3 * math.cos(i * .7), R * r.uniform(.8, 1.35), 1.1, R * r.uniform(.8, 1.35))
    o = new("cave", bm)
    apply(o, "REMESH", mode="VOXEL", voxel_size=q.get("voxel", .17))
    apply(o, "SMOOTH", factor=.5, iterations=3)
    # cut everything flat at the floor
    bm = bmesh.new()
    bm.from_mesh(o.data)
    n = len(bm.verts)
    co = np.array([v.co for v in bm.verts])
    no = np.array([v.normal for v in bm.verts])
    p = np.stack([co[:, 0], -co[:, 1]], 1)
    walk = np.full(n, 1e9)
    for pts, _, _ in q["tunnels"]:
        for a, b in zip(pts, pts[1:]):
            walk = np.minimum(walk, seg_d(p, np.array(a, float), np.array(b, float)) - q["walk"])
    for c, w in reach(q):
        walk = np.minimum(walk, np.linalg.norm(p - np.array(c), axis=1) - w)
    for i, v in enumerate(bm.verts):
        x, y, z = v.co
        out = V(no[i])                     # points into the rock
        low = noise.fractal(v.co * .55, 1, 2, 4)
        d, _ = noise.voronoi(v.co * .8 + V((low, 0, low)) * .5)
        chip = d[1] - d[0]                   # 0 in the cracks between blocks
        d2, _ = noise.voronoi(v.co * 2.3)
        t = z * 1.25 + noise.noise(v.co * .35) * 2.2      # layers of stone, each standing a little further out
        ledge = (t - math.floor(t)) ** 2
        push = .30 + .34 * low + .30 * (.32 - min(chip, .6)) + .12 * (.3 - min(d2[1] - d2[0], .5)) + .26 * (ledge - .3) * (1 - abs(out.z))
        for hx, hz, hr in q.get("calm", []):
            push = .25 + (push - .25) * min(1., max(.2, math.dist((x, -y), (hx, hz)) / hr))
        if z > -.2:
            c = v.co + out * max(-.12, push)
        else:
            c = v.co.copy()
        far = min(1., max(0., walk[i] / 1.1))
        if z < .3 and out.z < .2:             # the floor: flat enough for feet, broken and rising at the foot of the walls
            f = noise.fractal(V((x, y, 3)) * 1.1, 1, 2, 3)
            g = noise.voronoi(V((x, y, 0)) * 1.6)[0]
            c = V((x, y, -.02 + .035 * f - .05 * max(0., .12 - (g[1] - g[0])) / .12 + far * far * (.28 + .3 * max(0., f) + .25 * min(.6, g[1] - g[0]))))
        v.co = c
    bm.normal_update()
    bmesh.ops.reverse_faces(bm, faces=bm.faces)        # we stand inside
    bm.to_mesh(o.data)
    bm.free()
    apply(o, "DECIMATE", ratio=min(1., q.get("faces", 105000) / (2. * len(o.data.polygons))))
    c = np.array([v.co for v in o.data.vertices])
    p = np.stack([c[:, 0], -c[:, 1]], 1)
    w = np.full(len(c), 1e9)
    for pts, _, _ in q["tunnels"]:
        for a, b in zip(pts, pts[1:]):
            w = np.minimum(w, seg_d(p, np.array(a, float), np.array(b, float)) - q["walk"])
    for k, far in reach(q):
        w = np.minimum(w, np.linalg.norm(p - np.array(k), axis=1) - far)
    bad = (w < .2) & (c[:, 2] > .16) & (c[:, 2] < 2.15)
    print("## shell", name, len(o.data.polygons), "in the way:", int(bad.sum()), "highest", round(c[:, 2].max(), 1), "floor", round(c[w < 0][c[w < 0][:, 2] < 1][:, 2].min(), 2), round(c[w < 0][c[w < 0][:, 2] < 1][:, 2].max(), 2))
    for i in np.where(bad)[0][:5]:
        print("##   ", c[i].round(2), w[i].round(2))
    save([o], "cave_" + name)


def save(os, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in os:
        for p in o.data.polygons:
            p.use_smooth = True
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=OUT + "/" + name + ".glb", use_selection=True, export_format="GLB", export_animations=False, export_materials="NONE", export_texcoords=False)


def spike(bm, r, at, L, R, up, bend=.0, rough=.12, seg=14, tipr=.012):
    """One drip stone. L long, R thick at the root. up: grows from the floor."""
    n = max(9, int(L * 13))
    sd = r.uniform(0, 99)
    rings = []
    dx, dy = r.uniform(-1, 1) * bend, r.uniform(-1, 1) * bend
    for i in range(n + 1):
        t = i / n
        if up:
            rad = R * ((1 - t) ** .55 * .72 + .28 * (1 - t) ** 3) + (.02 if t < 1 else 0)
        else:
            rad = R * ((1 - t) ** 1.25 * .62 + .38 * math.exp(-t * 7)) + tipr
        rad *= 1 + rough * math.sin(t * L * 15 + sd + 2 * noise.noise((t * 6, sd, 0)))      # rings where the water paused
        ring = []
        for k in range(seg):
            a = math.tau * k / seg
            f = 1 + .3 * noise.noise((math.cos(a) * 1.3 + sd, math.sin(a) * 1.3, t * L * 1.4)) + .09 * math.sin(a * 5 + sd + t * 2)
            z = t * L * (1 if up else -1)
            ring.append(bm.verts.new((at[0] + dx * t * t * L + math.cos(a) * rad * f, at[1] + dy * t * t * L + math.sin(a) * rad * f, at[2] + z)))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for k in range(seg):
            q = (a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k])
            bm.faces.new(q if up else q[::-1])
    c = bm.verts.new(sum((v.co for v in rings[-1]), V()) / seg + V((0, 0, .015 if up else -.02)))
    for k in range(seg):
        q = (rings[-1][k], rings[-1][(k + 1) % seg], c)
        bm.faces.new(q if up else q[::-1])


def parts():
    r = random.Random(11)
    os = []
    for i, (n, L, R) in enumerate([(1, 1.0, .17), (4, 1.0, .13), (7, .8, .10), (12, .62, .035)]):      # hang: 1 long
        bm = bmesh.new()
        for k in range(n):
            s = 1 if k == 0 else r.uniform(.3, .75)
            a, d = r.uniform(0, math.tau), 0 if k == 0 else r.uniform(.12, .2 + .03 * n)
            spike(bm, r, (math.cos(a) * d, math.sin(a) * d, .06), L * s, R * (.45 + .55 * s), False, .06, seg=14 if n < 5 else 9)
        os.append(new("hang%d" % (i + 1), bm))
    bm = bmesh.new()             # a curtain of stone, folded
    w = []
    for i in range(34):
        t = i / 33
        x = (t - .5) * 1.5
        y = .13 * math.sin(t * 13) + .06 * math.sin(t * 31)
        L = (.35 + .55 * math.sin(t * math.pi)) * (1 + .22 * math.sin(t * 21))
        w.append([[bm.verts.new((x, y * (.3 + .9 * k / 9) + s * .035 * (1 - .7 * k / 9), .06 - L * k / 9)) for k in range(10)] for s in (-1, 1)])
    for a, b in zip(w, w[1:]):
        for k in range(9):
            bm.faces.new((a[0][k], a[0][k + 1], b[0][k + 1], b[0][k]))
            bm.faces.new((a[1][k], b[1][k], b[1][k + 1], a[1][k + 1]))
        bm.faces.new((a[0][9], a[1][9], b[1][9], b[0][9]))
    os.append(new("hang5", bm))
    for i, (n, R) in enumerate([(1, .24), (3, .2), (6, .15)]):
        bm = bmesh.new()
        for k in range(n):
            s = 1 if k == 0 else r.uniform(.25, .65)
            a, d = r.uniform(0, math.tau), 0 if k == 0 else r.uniform(.2, .45)
            spike(bm, r, (math.cos(a) * d, math.sin(a) * d, -.08), s * 1.05, R * (.5 + .5 * s), True, .04, .07)
        os.append(new("grow%d" % (i + 1), bm))
    for i in range(2):          # from floor to roof, 1 high, thinner in the middle
        bm = bmesh.new()
        n, seg, sd = 44, 20, r.uniform(0, 99)
        rings = []
        for j in range(n + 1):
            t = j / n
            rad = .055 + .10 * math.exp(-t * 6) + .12 * math.exp(-(1 - t) * 6) + .006 * math.sin(t * 95)
            rings.append([bm.verts.new((math.cos(a) * rad * f, math.sin(a) * rad * f, t * 1.04 - .02)) for a in [math.tau * k / seg for k in range(seg)] for f in [1 + .4 * noise.noise((math.cos(a) * 1.6 + sd, math.sin(a) * 1.6, t * 3)) + .1 * math.sin(a * 6 + sd)]])
        for a, b in zip(rings, rings[1:]):
            for k in range(seg):
                bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
        os.append(new("column%d" % (i + 1), bm))
    for i in range(4):          # fallen blocks
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=4, radius=.5)
        cuts = [(V((r.gauss(0, 1), r.gauss(0, 1), r.gauss(0, 1))).normalized(), r.uniform(.24, .4)) for _ in range(11)]
        for v in bm.verts:
            for nn, d in cuts:
                e = v.co.dot(nn) - d
                if e > 0:
                    v.co -= nn * e * .94
            v.co *= 1 + .07 * noise.fractal(v.co * 4 + V((i * 9, 0, 0)), 1, 2, 3)
            v.co.z *= .75
        o = new("block%d" % (i + 1), bm)
        apply(o, "DECIMATE", ratio=.35)
        os.append(o)
    for o in os:
        print("##", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons), [round(x, 2) for x in o.dimensions])
    save(os, "cave_parts")


bpy.ops.wm.read_factory_settings(use_empty=True)
for w in A[1:]:
    parts() if w == "parts" else shell(w)
print("## DONE")
