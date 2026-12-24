"""Carves the village out of single logs, boards, shingles and stones, and saves it as models.
blender --background --factory-startup --python make_village.py -- OUT_DIR [names...]
Everything is written in the game's axes (y up, front towards +z) and turned on export."""
import bpy, sys, math, random
from mathutils import Vector as V, Matrix
from mathutils.bvhtree import BVHTree

args = sys.argv[sys.argv.index("--") + 1:]
OUT, ONLY = args[0], args[1:]
UP = V((0, 1, 0))
R = random.Random(1)
u = R.uniform


class Mesh:
    def __init__(s):
        s.v, s.f, s.m, s.uv, s.c, s.mats = [], [], [], [], [], []
        s.warp = None
        s.xf = Matrix.Identity(4)

    def mat(s, n):
        if n not in s.mats:
            s.mats.append(n)
        return s.mats.index(n)

    def add(s, vs, fs, uvs, mat, tint=1.0):
        o = len(s.v)
        s.v += [s.xf @ V(p) for p in vs]
        k = s.mat(mat)
        col = tint if isinstance(tint, tuple) else (tint, tint, tint)
        for f, t in zip(fs, uvs):
            s.f.append([o + i for i in f])
            s.m.append(k)
            s.uv.append(t)
            s.c.append(col)

    def sweep(s, rings, mat, cap=None, tint=1.0, caps=(True, True), tile=(0.7, 2.0)):
        """Joins closed loops of points into a solid."""
        n = len(rings[0])
        vs = [p for r in rings for p in r]
        fs, uv = [], []
        ou, ov = u(0, 1), u(0, 1)
        per = [0.0]
        for i in range(n):
            per.append(per[-1] + (rings[0][(i + 1) % n] - rings[0][i]).length)
        wide = max(per[-1], max(sum((r[(i + 1) % n] - r[i]).length for i in range(n)) for r in rings))
        k = wide / max(per[-1], 1e-6)
        al = 0.0
        for j in range(len(rings) - 1):
            step = (sum(rings[j + 1], V()) - sum(rings[j], V())).length / n
            for i in range(n):
                a, b = j * n + i, j * n + (i + 1) % n
                fs.append((a, b, b + n, a + n))
                ua, ub = ou + per[i] * k / tile[0], ou + per[i + 1] * k / tile[0]
                uv.append(((ua, ov + al / tile[1]), (ub, ov + al / tile[1]), (ub, ov + (al + step) / tile[1]), (ua, ov + (al + step) / tile[1])))
            al += step
        s.add(vs, fs, uv, mat, tint)
        for e, r, flip in ((caps[0], rings[0], True), (caps[1], rings[-1], False)):
            if not e:
                continue
            c = sum(r, V()) / n
            x = (r[0] - c).normalized()
            nr = (r[1] - r[0]).cross(r[2] - r[1])
            if nr.length < 1e-9:
                nr = (r[0] - c).cross(r[n // 3] - c)
            y = nr.normalized().cross(x)
            big = max((p - c).length for p in r) or 1.0
            idx = list(range(n))
            q = [((p - c).dot(x) / big * 0.46 + 0.5, (p - c).dot(y) / big * 0.46 + 0.5) for p in r]
            if not cap:
                q = [(ou + (p - c).dot(x) / tile[0], ov + (p - c).dot(y) / tile[1]) for p in r]
            if flip:
                idx.reverse()
            s.add(r, [idx], [[q[i] for i in idx]], cap or mat, tint)

    def log(s, a, b, r, mat="timber", cap="endgrain", tint=None, seg=9, r2=None, rough=0.06, bow=0.0):
        a, b = V(a), V(b)
        d = (b - a)
        L = d.length
        d = d / L
        x = d.cross(UP if abs(d.y) < 0.9 else V((1, 0, 0))).normalized()
        y = d.cross(x)
        n = max(1, min(6, int(L / 0.7)))
        ph = u(0, 6.28)
        lump = [u(1 - rough, 1 + rough) for _ in range(seg)]
        rings = []
        for j in range(n + 1):
            t = j / n
            c = a + d * L * t + y * bow * math.sin(math.pi * t) + (x * u(-1, 1) + y * u(-1, 1)) * r * rough * 0.5
            q = (r if r2 is None else r + (r2 - r) * t) * u(1 - rough * 0.6, 1 + rough * 0.6)
            rings.append([c + (x * math.cos(ph - math.tau * i / seg) + y * math.sin(ph - math.tau * i / seg)) * q * lump[i] for i in range(seg)])
        s.sweep(rings, mat, cap, tint or u(0.75, 1.15))

    def board(s, a, b, w, t, face, mat="timber", tint=None, bow=0.0, twist=0.02, ragged=0.0):
        """A plank from a to b; face: the way its broad side looks."""
        a, b = V(a), V(b)
        d = b - a
        L = d.length
        if L < 0.02:
            return
        d /= L
        nr = (V(face) - d * V(face).dot(d)).normalized()
        x = d.cross(nr)
        ch = min(t, w) * 0.16
        prof = [(-w / 2 + ch, -t / 2), (w / 2 - ch, -t / 2), (w / 2, -t / 2 + ch), (w / 2, t / 2 - ch), (w / 2 - ch, t / 2), (-w / 2 + ch, t / 2), (-w / 2, t / 2 - ch), (-w / 2, -t / 2 + ch)]
        n = 2 if L > 1.2 else 1
        tw = u(-twist, twist)
        rings = []
        for j in range(n + 1):
            k = j / n
            c = a + d * L * k + nr * bow * math.sin(math.pi * k) + x * u(-1, 1) * 0.004
            ca, sa = math.cos(tw * k), math.sin(tw * k)
            nz = u(-ragged, ragged) if j in (0, n) else 0
            rings.append([c + x * (px * ca - py * sa) + nr * (px * sa + py * ca) + d * nz * px / w * 2 for px, py in reversed(prof)])
        s.sweep(rings, mat, None, tint or u(0.7, 1.2))

    def box(s, c, size, mat="timber", tint=None, rot=(0, 0, 0)):
        c = V(c)
        m = Matrix.Rotation(rot[1], 3, "Y") @ Matrix.Rotation(rot[0], 3, "X") @ Matrix.Rotation(rot[2], 3, "Z")
        i = max(range(3), key=lambda k: size[k])
        ax = [m @ V((1, 0, 0)), m @ V((0, 1, 0)), m @ V((0, 0, 1))]
        o = [k for k in range(3) if k != i]
        s.board(c - ax[i] * size[i] / 2, c + ax[i] * size[i] / 2, size[o[0]], size[o[1]], ax[o[1]], mat, tint or u(0.8, 1.15), twist=0)

    def stone(s, c, x, y, n, w, h, d, tint=None, seg=8):
        """A rounded block sitting in a wall: c on the wall face, n out of the wall."""
        c, x, y, n = V(c), V(x), V(y), V(n)
        j = [u(0.86, 1.06) for _ in range(seg)]
        ph = u(-0.12, 0.12)
        rings = []
        for dep, k in ((-0.08, 0.99), (d * 0.55, 1.0), (d * 0.92, 0.84), (d * u(1.0, 1.12), 0.5)):
            r = []
            for i in range(seg):
                a = math.tau * (i + 0.5) / seg + ph
                ca, sa = math.cos(a), math.sin(a)
                q = 1.0 / max(abs(ca), abs(sa)) ** 0.62
                r.append(c + n * (dep + u(-0.008, 0.008)) + x * ca * q * w / 2 * k * j[i] + y * sa * q * h / 2 * k * j[i])
            rings.append(r)
        g = tint or u(0.6, 1.25)
        wm = u(0, 1)
        s.sweep(rings, "stone", None, (g, g * (1 - 0.05 * wm), g * (1 - 0.14 * wm)), (False, True), (1.1, 1.1))

    def blob(s, c, size, mat, tint=1.0, seg=10, rough=0.08, sharp=1.0, tile=1.2):
        """A lumpy ball: sacks, loaves, heads of straw."""
        c = V(c)
        rings = []
        n = seg // 2 + 1
        for j in range(n + 1):
            th = math.pi * (0.04 + 0.92 * j / n)
            r = []
            for i in range(seg):
                a = -math.tau * i / seg
                k = u(1 - rough, 1 + rough)
                r.append(c + V((math.sin(th) ** sharp * math.cos(a) * size[0] * k, -math.cos(th) * size[1] * k, math.sin(th) ** sharp * math.sin(a) * size[2] * k)))
            rings.append(r)
        s.sweep(rings, mat, None, tint, tile=(tile, tile))

    def turned(s, c, prof, mat="timber", seg=14, tint=1.0, cap=None, caps=(True, True), axis=UP):
        """A round thing from (height, radius) pairs."""
        c, axis = V(c), V(axis).normalized()
        x = axis.cross(V((0, 0, 1)) if abs(axis.z) < 0.9 else V((1, 0, 0))).normalized()
        y = axis.cross(x)
        s.sweep([[c + axis * h + (x * math.cos(-math.tau * i / seg) + y * math.sin(-math.tau * i / seg)) * r for i in range(seg)] for h, r in prof], mat, cap, tint, caps)

    def tuft(s, c, d, n, L, spread, r=0.006, mat="straw", tint=(0.6, 1.1)):
        """Straws or stems fanning out from a tie."""
        c, d = V(c), V(d).normalized()
        for _ in range(n):
            q = (d + V((u(-1, 1), u(-1, 1), u(-1, 1))) * spread).normalized()
            l = L * u(0.6, 1.1)
            a = c + V((u(-1, 1), u(-1, 1), u(-1, 1))) * 0.02
            side = q.cross(V((u(-1, 1), u(-1, 1), u(-1, 1)))).normalized() * r
            m = a + q * l * 0.5
            e = a + q * l + V((0, -0.12 * l, 0))
            s.add([a - side * 0.5, a + side * 0.5, m + side, m - side, e], [(0, 1, 2, 3), (3, 2, 4)], [((0, 0), (0.02, 0), (0.02, 0.1), (0, 0.1)), ((0, 0.1), (0.02, 0.1), (0.01, 0.2))], mat, u(*tint))

    # ---------------- out ----------------
    def save(s, name, shade=True, ground=True):
        vs = [s.warp(p) for p in s.v] if s.warp else s.v
        me = bpy.data.meshes.new(name)
        me.from_pydata([(p.x, -p.z, p.y) for p in vs], [], s.f)
        for m in s.mats:
            me.materials.append(bpy.data.materials.get(m) or bpy.data.materials.new(m))
        me.polygons.foreach_set("material_index", s.m)
        me.uv_layers.new(name="UVMap").data.foreach_set("uv", [c for f in s.uv for t in f for c in t])
        ao = [1.0] * len(vs)
        if shade:
            me.update()
            tree = BVHTree.FromPolygons([tuple(p) for p in vs], s.f)
            nrm = [V((n.vector.x, n.vector.z, -n.vector.y)) for n in me.vertex_normals]
            rr = random.Random(3)
            dirs = [V((rr.gauss(0, 1), rr.gauss(0, 1), rr.gauss(0, 1))).normalized() for _ in range(14)]
            seen = {}
            for i, p in enumerate(vs):
                key = (round(p.x * 25), round(p.y * 25), round(p.z * 25), round(nrm[i].x * 2), round(nrm[i].y * 2), round(nrm[i].z * 2))
                if key in seen:
                    ao[i] = seen[key]
                    continue
                o = p + nrm[i] * 0.02
                hit = 0.0
                for d in dirs:
                    q = (d + nrm[i] * 1.02).normalized()
                    if ground and q.y < -0.05 and p.y > 0 and p.y / -q.y < 1.1:
                        hit += 0.7
                        continue
                    h = tree.ray_cast(o, q, 1.1)
                    if h[0]:
                        hit += 1.0 - 0.75 * h[3] / 1.1
                ao[i] = seen[key] = max(0.12, 1.0 - hit / len(dirs))
        ca = me.color_attributes.new(name="Color", type="BYTE_COLOR", domain="CORNER")
        out = []
        for f, c in zip(s.f, s.c):
            for i in f:
                out += [min(1.0, c[0] * 0.62), min(1.0, c[1] * 0.62), min(1.0, c[2] * 0.62), ao[i]]
        ca.data.foreach_set("color", out)
        me.color_attributes.active_color = ca
        me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
        me.set_sharp_from_angle(angle=math.radians(42))
        me.validate()
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        bpy.ops.object.select_all(action="DESELECT")
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
        bpy.ops.export_scene.gltf(filepath=f"{OUT}/{name}.glb", use_selection=True, export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_materials="EXPORT", export_animations=False, export_tangents=False)
        print("SAVED", name, len(vs), "points", sum(len(f) - 2 for f in s.f), "triangles", flush=True)
        bpy.data.objects.remove(ob)


# ---------------- walls ----------------
def cut(a, b, holes):
    """What is left of the stretch a..b after the holes."""
    out = [(a, b)]
    for h0, h1 in holes:
        nxt = []
        for x0, x1 in out:
            if h1 <= x0 or h0 >= x1:
                nxt.append((x0, x1))
                continue
            if h0 - x0 > 0.03:
                nxt.append((x0, h0))
            if x1 - h1 > 0.03:
                nxt.append((h1, x1))
        out = nxt
    return out


def log_wall(m, p0, dx, L, n, y0, h, r, holes, odd, proud=0.24):
    p0, dx, n = V(p0), V(dx), V(n)
    rows = max(1, round(h / (r * 1.86)))
    st = h / rows
    for k in range(rows + (1 if odd else 0)):
        y = y0 + st * (k + (0.0 if odd else 0.5))
        rr = st / 1.86
        if odd and k == 0:
            rr *= 0.9
        hs = [(a, b) for a, b, c, d in holes if c < y + rr * 0.6 and d > y - rr * 0.6]
        for a, b in cut(0, L, hs):
            a -= proud * u(0.75, 1.2) if a == 0 else 0
            b += proud * u(0.75, 1.2) if b == L else 0
            q = (p0 + dx * a + UP * y, p0 + dx * b + UP * y)
            if R.random() < 0.5:
                q = (q[1], q[0])
            m.log(q[0], q[1], rr * 1.04, r2=rr * 0.94, seg=10, tint=u(0.6, 1.1))


def board_wall(m, p0, dx, L, n, y0, top, holes, wide=(0.15, 0.27), gap=0.006, low=None, tint=(0.55, 1.15)):
    """Upright boards; top(a): how high they go at a."""
    p0, dx, n = V(p0), V(dx), V(n)
    a = 0.0
    while a < L - 0.02:
        w = min(u(*wide), L - a)
        c = a + w / 2
        hs = [(h2, h3) for h0, h1, h2, h3 in holes if h0 < c < h1]
        yb = (y0 if low is None else low(c)) + u(-0.05, 0.02)
        for b, t in cut(yb, top(c) + u(-0.02, 0.01), hs):
            off = n * u(0.0, 0.022)
            m.board(p0 + dx * c + UP * b + off, p0 + dx * (c + u(-0.012, 0.012)) + UP * t + off, w - gap, 0.032, n, tint=u(*tint), bow=u(-0.004, 0.012), ragged=0.012)
        a += w


def stone_wall(m, p0, dx, L, n, y0, h, holes, big=1.0, deep=0.07):
    p0, dx, n = V(p0), V(dx), V(n)
    y = y0
    while y < y0 + h - 0.05:
        t = min(u(0.17, 0.3) * big, y0 + h - y)
        a = -u(0, 0.12)
        while a < L + 0.05:
            w = u(0.22, 0.52) * big
            c = a + w / 2
            if not any(h0 - w * 0.3 < c < h1 + w * 0.3 and h2 < y + t / 2 < h3 for h0, h1, h2, h3 in holes):
                m.stone(p0 + dx * c + UP * (y + t / 2 + u(-0.012, 0.012)), dx, UP, n, w * 1.0, t * 1.02, deep * u(0.7, 1.5))
            a += w
        y += t


def walls(m, kind, w, d, y0, h, holes, tops=None, r=0.13):
    """Four walls round a w by d floor. holes: per side (front, back, left, right): (from, to, low, high)."""
    sides = [((-w / 2, 0, d / 2), (1, 0, 0), w, (0, 0, 1)), ((w / 2, 0, -d / 2), (-1, 0, 0), w, (0, 0, -1)), ((-w / 2, 0, -d / 2), (0, 0, 1), d, (-1, 0, 0)), ((w / 2, 0, d / 2), (0, 0, -1), d, (1, 0, 0))]
    for i, (p, dx, L, n) in enumerate(sides):
        hs = holes.get(i, [])
        if kind == "log":
            log_wall(m, V(p) - V(n) * 0.02, dx, L, n, y0, h, r, hs, i > 1)
        elif kind == "stone":
            stone_wall(m, V(p) + V(n) * 0.0, dx, L, n, y0, h, hs)
        else:
            board_wall(m, V(p) + V(n) * 0.06, dx, L, n, y0, lambda a: y0 + h, hs)
            for a in (0.0, L):
                m.box(V(p) + V(dx) * a + V(n) * 0.05 + UP * (y0 + h / 2), (0.17, h + 0.1, 0.17))
    return sides


def shingle(m, c, down, out, w, L, t, tint):
    x = down.cross(out).normalized()
    a, b = c - down * L / 2, c + down * L / 2
    h = w / 2
    k = u(-0.012, 0.012)
    vs = [a - x * h, a + x * h, b + x * h + down * k, b - x * h - down * k]
    vs += [p + out * (t * 0.5 if i < 2 else t) for i, p in enumerate(vs)]
    ou, ov = u(0, 1), u(0, 1)
    q = lambda f: [(ou + (vs[i] - c).dot(x) / 0.6, ov + (vs[i] - c).dot(down) / 1.3 + (0.03 if i > 3 else 0)) for i in f]
    fs = [(4, 7, 6, 5), (3, 2, 6, 7), (0, 3, 7, 4), (2, 1, 5, 6)]
    m.add(vs, fs, [q(f) for f in fs], "shingle", tint)


def roof(m, length, span, top, rise, over=0.5, eave=0.45, along_z=False, holes=(), row=0.29, sag=0.1, bare=False, gable_cross=True):
    """Shingles on a pitched frame. The ridge runs along x, or along z."""
    old = m.xf
    if along_z:
        m.xf = old @ Matrix.Rotation(math.pi / 2, 4, "Y")
    half = span / 2 + 0.08
    ln = math.hypot(half, rise)
    LL = length / 2 + over
    for s in (-1, 1):
        down = V((0, -rise / ln, s * half / ln))
        out = V((0, half / ln, s * rise / ln))
        ridge = V((0, top + rise, 0))
        full = ln + eave
        dip = lambda x: UP * (-sag * (1 - (x / LL) ** 2))
        # boards underneath
        x = -LL + 0.03
        while x < LL - 0.05:
            w = min(u(0.25, 0.4), LL - 0.03 - x)
            c = x + w / 2
            gone = [(h1, h2) for hs, hx0, hx1, h1, h2 in holes if hs == s and hx0 < c < hx1]
            for a, b in cut(0.0, full - 0.04, gone):
                m.board(ridge + V((c, 0, 0)) + dip(c) + down * a, ridge + V((c, 0, 0)) + dip(c) + down * b, w - 0.004, 0.03, out, tint=u(0.35, 0.6))
            x += w
        # rafters, seen under the eaves and through the holes
        k = max(3, int(length / 0.8))
        for i in range(k + 1):
            x = -length / 2 + length * i / k
            m.board(ridge + V((x, 0, 0)) + dip(x) - out * 0.09 + down * 0.05, ridge + V((x, 0, 0)) + dip(x) - out * 0.09 + down * (full - 0.12), 0.09, 0.12, out, tint=u(0.5, 0.8))
        rows = int(full / row) + 1
        for r in range(rows):
            along = full + 0.05 - r * row
            x = -LL - u(0, 0.08)
            while x < LL:
                w = u(0.11, 0.24)
                c = x + w / 2
                x += w
                at = along - 0.21
                if at < 0.0:
                    at = 0.1
                if any(hs == s and hx0 < c < hx1 and h1 < at < h2 for hs, hx0, hx1, h1, h2 in holes) or R.random() < 0.012:
                    continue
                q = u(0.55, 1.15)
                yaw = u(-0.05, 0.05) if R.random() < 0.93 else u(-0.3, 0.3)
                dn = (down + V((yaw, 0, 0))).normalized()
                lift = 0.03 + (0.014 if R.random() < 0.9 else u(0.02, 0.05))
                shingle(m, ridge + V((c, 0, 0)) + dip(c) + down * (at + u(-0.025, 0.025)) + out * lift, dn, (out + down * 0.055).normalized(), w - 0.008, 0.46, u(0.018, 0.03), q)
        for e in (-1, 1):       # barge boards
            m.board(ridge + V((e * (LL - 0.02), 0, 0)) + out * 0.02 - down * (0.22 if gable_cross else 0.0), ridge + V((e * (LL - 0.02), 0, 0)) + down * (full + 0.05) + out * 0.02, 0.2, 0.045, (1, 0, 0), tint=u(0.6, 1.0))
        # poles that weigh the roof down
        for i in range(max(2, int(length / 2.4))):
            x = -length / 2 + length * (i + 0.5) / max(2, int(length / 2.4)) + u(-0.3, 0.3)
            if not any(hs == s and hx0 - 0.2 < x < hx1 + 0.2 for hs, hx0, hx1, h1, h2 in holes):
                m.log(ridge + V((x, 0.09, 0)) + dip(x) - down * 0.2, ridge + V((x + u(-0.1, 0.1), 0, 0)) + dip(x) + down * (full + 0.1) + out * 0.1, 0.035, seg=6, tint=u(0.6, 0.9))
    n = max(3, int(LL / 0.6))
    for i in range(n):
        a, b = -LL + 2 * LL * i / n, -LL + 2 * LL * (i + 1) / n
        for s in (-1, 1):
            q = V((0, top + rise + 0.045, s * 0.09))
            m.board(q + V((a - 0.03, 0, 0)) + dip(a), q + V((b + 0.03, 0, 0)) + dip(b), 0.2, 0.03, (0, half / ln, s * rise / ln), tint=u(0.6, 1.0))
    m.xf = old


def gables(m, w, d, top, rise, along_z, holes=()):
    """Upright boards in the triangles under the ridge."""
    sides = [((-w / 2, 0, d / 2), (1, 0, 0), w, (0, 0, 1)), ((w / 2, 0, -d / 2), (-1, 0, 0), w, (0, 0, -1))] if along_z else [((-w / 2, 0, -d / 2), (0, 0, 1), d, (-1, 0, 0)), ((w / 2, 0, d / 2), (0, 0, -1), d, (1, 0, 0))]
    for i, (p, dx, L, n) in enumerate(sides):
        p, dx, n = V(p), V(dx), V(n)
        f = lambda a: top + rise * (1 - abs(2 * a / L - 1)) - 0.02
        board_wall(m, p + n * 0.05, dx, L, n, top - 0.12, f, holes if i == 0 else [])
        m.board(p + n * 0.1 - dx * 0.2 + UP * (top - 0.04), p + n * 0.1 + dx * (L + 0.2) + UP * (top - 0.04), 0.2, 0.12, n, tint=0.7)
        for s in (0.25, 0.75):      # ends of the long timbers
            q = p + dx * L * s + UP * (f(L * s) - 0.16)
            m.log(q - n * 0.2, q + n * u(0.28, 0.42), 0.075, seg=8, tint=0.8)
        q = p + dx * L / 2 + UP * (top + rise - 0.2)
        m.log(q - n * 0.2, q + n * 0.44, 0.085, seg=8, tint=0.8)


# ---------------- things on walls ----------------
RUNES = ["|/\\", "|>", "/\\|", "|-<", "X|", "|/|", "\\|/", "<>", "||", "|\\-"]


def runes(m, at, dx, n, count, size, step):
    """Chalk marks against what walks at night."""
    at, dx, n = V(at), V(dx), V(n)
    for i in range(count):
        c = at + V(step) * i
        for ch in R.choice(RUNES):
            q = {"|": ((0, -1), (0, 1)), "/": ((-0.5, -0.9), (0.5, 0.6)), "\\": ((-0.5, 0.7), (0.5, -0.8)), "-": ((-0.6, 0), (0.6, 0.1)), ">": ((-0.1, 0.9), (0.6, 0.2)), "<": ((0.5, 0.8), (-0.4, 0.1)), "X": ((-0.6, -0.9), (0.6, 0.9))}[ch]
            o = u(-0.25, 0.25)
            a, b = [c + dx * (p[0] + o) * size + UP * p[1] * size for p in q]
            m.board(a, b, size * 0.24, 0.006, n, "chalk", u(0.6, 1.0))


def door(m, at, dx, n, w=1.0, h=1.75, marks=True):
    at, dx, n = V(at), V(dx), V(n)
    a = -w / 2
    while a < w / 2 - 0.02:
        q = min(u(0.15, 0.24), w / 2 - a)
        m.board(at + dx * (a + q / 2) + n * u(0, 0.012), at + dx * (a + q / 2) + n * u(0, 0.012) + UP * h, q - 0.006, 0.045, n, tint=u(0.45, 0.75))
        a += q
    for s in (-1, 1):
        m.board(at + dx * s * (w / 2 + 0.08) + n * 0.05 - UP * 0.1, at + dx * s * (w / 2 + 0.08) + n * 0.05 + UP * (h + 0.12), 0.17, 0.12, n, tint=0.85)
        if marks:
            runes(m, at + dx * s * (w / 2 + 0.08) + n * 0.114 + UP * 0.45, dx, n, 6, 0.042, (0, 0.2, 0))
    m.board(at - dx * (w / 2 + 0.26) + n * 0.06 + UP * (h + 0.12), at + dx * (w / 2 + 0.26) + n * 0.06 + UP * (h + 0.12), 0.2, 0.15, n, tint=0.85)
    if marks:
        runes(m, at - dx * w * 0.4 + n * 0.14 + UP * (h + 0.12), dx, n, 6, 0.045, dx * w * 0.16)
    for y in (0.35, h - 0.4):
        m.board(at - dx * w * 0.47 + n * 0.03 + UP * y, at + dx * w * 0.3 + n * 0.03 + UP * y, 0.05, 0.012, n, "iron", 1.0)
        for k in range(4):
            m.turned(at + dx * w * (-0.4 + k * 0.2) + n * 0.036 + UP * y, [(0, 0.012), (0.012, 0.006)], "iron", 6, axis=n)
    m.turned(at + dx * w * 0.36 + n * 0.03 + UP * h * 0.5, [(0, 0.05), (0.015, 0.05)], "iron", 10, axis=n)
    m.log(at + dx * w * 0.36 + n * 0.06 + UP * (h * 0.5 + 0.03), at + dx * w * 0.36 + n * 0.06 + UP * (h * 0.5 - 0.09), 0.009, "iron", None, 1.0, 6)


def window(m, at, dx, n, w=0.5, h=0.46, shutter=True):
    """A small lit pane behind crossed bars; at is its middle, on the wall."""
    at, dx, n = V(at), V(dx), V(n)
    m.board(at - UP * h / 2 - n * 0.02, at + UP * h / 2 - n * 0.02, w, 0.02, n, "glow", 1.0, twist=0)
    for s in (-1, 1):
        m.board(at + dx * s * (w / 2 + 0.03) + n * 0.05 - UP * (h / 2 + 0.05), at + dx * s * (w / 2 + 0.03) + n * 0.05 + UP * (h / 2 + 0.05), 0.09, 0.12, n, tint=0.75)
    m.board(at - dx * (w / 2 + 0.16) + n * 0.06 + UP * (h / 2 + 0.07), at + dx * (w / 2 + 0.16) + n * 0.06 + UP * (h / 2 + 0.07), 0.11, 0.15, n, tint=0.75)
    m.board(at - dx * (w / 2 + 0.14) + n * 0.1 - UP * (h / 2 + 0.05), at + dx * (w / 2 + 0.14) + n * 0.1 - UP * (h / 2 + 0.05), 0.07, 0.24, n, tint=0.8)
    for k in (-0.17, 0.17):
        m.board(at + dx * k * w - UP * h / 2 + n * 0.02, at + dx * k * w + UP * h / 2 + n * 0.02, 0.03, 0.03, n, tint=0.6)
    for k in (-0.16, 0.18):
        m.board(at - dx * w / 2 + UP * k * h + n * 0.02, at + dx * w / 2 + UP * k * h + n * 0.02, 0.03, 0.03, n, tint=0.6)
    if shutter:
        for s in (-1, 1):
            c = at + dx * s * (w + 0.1) + n * 0.09
            tilt = 0.0 if R.random() < 0.7 else u(-0.14, 0.14)
            for k in (-0.5, 0.5):
                q = c + dx * k * w * 0.46
                m.board(q - UP * (h / 2 + 0.03) - dx * tilt * h / 2, q + UP * (h / 2 + 0.03) + dx * tilt * h / 2, w * 0.45, 0.03, n, tint=u(0.6, 0.95))
            m.board(c - dx * w * 0.42 + UP * h * 0.25 + n * 0.025, c + dx * w * 0.42 + UP * h * 0.25 + n * 0.025, 0.06, 0.02, n, tint=0.7)


def herbs(m, at, L=0.42, n=26):
    """A dried bunch hung upside down."""
    at = V(at)
    m.log(at, at - UP * 0.1, 0.008, "rope", None, 1.0, 5)
    m.tuft(at - UP * 0.1, (0, -1, 0), n, L, 0.24, 0.012, "herb", (0.5, 1.2))
    m.turned(at - UP * 0.14, [(0, 0.03), (0.03, 0.035)], "rope", 8)


def garland(m, a, b, sag=0.22):
    """Thorn twigs tied over a door."""
    a, b = V(a), V(b)
    for k in range(9):
        p = [a.lerp(b, t) + UP * (-sag * math.sin(math.pi * t) + u(-0.05, 0.05)) + V((0, 0, u(-0.02, 0.05))) for t in (0, 0.25, 0.5, 0.75, 1.0)]
        i = R.randrange(3)
        for q0, q1 in zip(p[i:], p[i + 1:]):
            m.log(q0, q1 + (q1 - q0) * 0.1, u(0.006, 0.013), "timber", None, u(0.35, 0.7), 5)
        q = R.choice(p[1:4])
        for _ in range(4):
            m.log(q, q + V((u(-0.2, 0.2), u(-0.2, 0.16), u(0, 0.08))), 0.005, "timber", None, 0.45, 4)


def chimney(m, x, z, y0, y1, w=0.72):
    for y in range(int((y1 - y0) / 0.2) + 1):
        yy = y0 + y * 0.2
        k = w * (1 - 0.12 * (yy - y0) / max(0.1, y1 - y0)) * u(0.97, 1.03)
        for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n = V((dx, 0, dz))
            t = V((-dz, 0, dx))
            a = -k / 2
            while a < k / 2 - 0.05:
                s = min(u(0.2, 0.36), k / 2 - a)
                m.stone(V((x, yy + 0.1, z)) + n * (k / 2 - 0.05) + t * (a + s / 2), UP.cross(n), UP, n, s, 0.21, 0.07)
                a += s
    m.box((x, (y0 + y1) / 2, z), (w * 0.8, y1 - y0 + 0.15, w * 0.8), "mortar", 1.0)
    for i in range(6):
        a = math.tau * i / 6
        m.stone(V((x + math.cos(a) * w * 0.36, y1 + 0.18, z + math.sin(a) * w * 0.36)), (math.sin(a), 0, -math.cos(a)), UP, (math.cos(a), 0, math.sin(a)), 0.32, 0.14, 0.1)


def woodpile(m, c, dx, L, h, depth=0.42, ends=True):
    """Split logs, cut ends to the front. c: the middle of its foot, dx: the way it runs."""
    c, dx = V(c), V(dx).normalized()
    n = dx.cross(UP)
    y = 0.05
    row = 0
    while y < h:
        a = -L / 2 + u(0, 0.06) + (row % 2) * 0.05
        crest = h * (0.93 + 0.07 * math.sin(row))
        while a < L / 2:
            w = u(0.09, 0.17)
            kind = R.randrange(3)
            sd = {0: 7, 1: 4, 2: 5}[kind]
            ph = u(0, 6.28)
            r = w * 0.56
            pr = [(math.cos(ph - math.tau * i / sd) * r * u(0.8, 1.1), math.sin(ph - math.tau * i / sd) * r * u(0.8, 1.05)) for i in range(sd)]
            o = c + dx * (a + w / 2) + UP * (y + 0.05 + u(-0.015, 0.015)) + n * u(-0.03, 0.03)
            q = u(0.65, 1.15)
            m.sweep([[o + n * e * depth / 2 + dx * px + UP * py for px, py in pr] for e in (-1, 1)], "timber", "endgrain", q)
            a += w * 0.97
        y += 0.118
        row += 1
    if ends:
        for s in (-1, 1):
            for e in (-1, 1):
                q = c + dx * s * (L / 2 + 0.07) + n * e * depth * 0.34
                m.log(q - UP * 0.2, q + UP * (h + u(0.1, 0.25)) + dx * s * 0.05, 0.04, seg=7)


# ---------------- houses ----------------
def house(name, w, d, kind, front, t, pitch, base=0.42, chim=None, windows=(-0.31, 0.31), seed=1, extra=None, lean=(0.0, 0.0), side_win=True):
    """front: 'gable' has the ridge running to the door, 'eave' has it across."""
    R.seed(seed)
    m = Mesh()
    top = base + t
    az = front == "gable"
    span, length = (w, d) if az else (d, w)
    rise = span * pitch
    z = d / 2
    dh = 1.74
    hol = {0: [(w / 2 - 0.62, w / 2 + 0.62, 0.0, base - 0.08 + dh + 0.2)]}
    for x in windows:
        hol[0].append((w / 2 + x * w - 0.34, w / 2 + x * w + 0.34, 1.16, 1.78))
    if side_win:
        hol[3] = [(d * 0.5 - 0.34, d * 0.5 + 0.34, 1.16, 1.78)]
    # the foot
    stone_wall_all = [((-w / 2 - 0.1, 0, z + 0.06), (1, 0, 0), w + 0.2, (0, 0, 1)), ((w / 2 + 0.1, 0, -z - 0.06), (-1, 0, 0), w + 0.2, (0, 0, -1)), ((-w / 2 - 0.06, 0, -z - 0.1), (0, 0, 1), d + 0.2, (-1, 0, 0)), ((w / 2 + 0.06, 0, z + 0.1), (0, 0, -1), d + 0.2, (1, 0, 0))]
    for p, dx, L, n in stone_wall_all:
        stone_wall(m, V(p) - UP * 0.5, dx, L, n, -0.0, base + 0.5, [], 1.15, 0.1)
    core = 0.04
    m.box((0, top / 2 - 0.2, 0), (w - core, top + 0.35, d - core), "mortar", 1.0)
    half = 1.05
    if kind == "mixed":
        stone_wall(m, (-w / 2, 0, z), (1, 0, 0), w, (0, 0, 1), base, t, hol[0])
        for s in ((1, "x"), (-1, "x")):
            q = V((s[0] * w / 2, 0, z * s[0]))
            stone_wall(m, q, (0, 0, -s[0]), d, (s[0], 0, 0), base, half, hol.get(3, []) if s[0] > 0 else [])
            board_wall(m, q + V((s[0] * 0.07, 0, 0)), (0, 0, -s[0]), d, (s[0], 0, 0), base + half, lambda a: top, hol.get(3, []) if s[0] > 0 else [])
        stone_wall(m, (w / 2, 0, -z), (-1, 0, 0), w, (0, 0, -1), base, t, [])
    else:
        walls(m, kind, w, d, base, t, hol)
    gables(m, w, d, top, rise, az, [(w / 2 - 0.16, w / 2 + 0.16, top + rise * 0.42, top + rise * 0.42 + 0.3)] if az else [])
    roof(m, length, span, top, rise, 0.55 if az else 0.45, 0.4 if az else 0.34, az, sag=0.13)
    door(m, (0, base - 0.08, z + 0.02), (1, 0, 0), (0, 0, 1), 1.02, dh)
    m.stone((0, base - 0.2, z + 0.1), (1, 0, 0), (0, 0, -1), UP, 1.5, 0.9, 0.1, 0.9)
    m.stone((0.1, base - 0.38, z + 0.75), (1, 0, 0), (0, 0, -1), UP, 1.3, 0.7, 0.1, 0.8)
    for x in windows:
        window(m, (x * w, 1.47, z + 0.03), (1, 0, 0), (0, 0, 1))
    if side_win:
        window(m, (w / 2 + 0.03, 1.47, 0), (0, 0, -1), (1, 0, 0))
    y = base + dh + 0.42
    if az:
        garland(m, (-1.5, y + 0.25, z + 0.16), (1.5, y + 0.3, z + 0.16))
        for x in (-1.25, 1.2):
            herbs(m, (x, y + 0.2, z + 0.18), u(0.4, 0.6))
    for s in (-1, 1):
        herbs(m, (s * 0.82, base + dh - 0.05, z + 0.2), u(0.25, 0.35), 16)
    if chim:
        chimney(m, chim[0], chim[1], top + rise * chim[2] - 0.35, top + rise * chim[2] + chim[3])
    if extra:
        extra(m, w, d, top, rise, base)
    m.warp = lambda p: V((p.x + lean[0] * max(0, p.y - 0.4), p.y, p.z + lean[1] * max(0, p.y - 0.4)))
    m.save(name)


def side_pile(m, w, d, *_):
    woodpile(m, (w / 2 + 0.42, 0.0, -0.25), (0, 0, 1), 1.5, 1.15)


def smithy(m, w, d, top, rise, base):
    """A lean-to with a forge on the left wall."""
    side_pile(m, w, d)
    x = -w / 2 - 1.75
    for z in (-1.5, 1.6):
        m.log((x, -0.4, z), (x, 1.95, z), 0.09, seg=9)
    m.log((x, 1.95, -1.9), (x, 1.95, 2.0), 0.08, seg=8)
    for i in range(9):
        z = -1.85 + i * 0.46
        m.board((x - 0.35, 1.92, z), (-w / 2 + 0.1, 2.42, z), 0.42, 0.035, (-0.2, 1, 0), tint=u(0.5, 0.9))
    for i in range(16):
        for j in range(5):
            shingle(m, V((x - 0.25 + j * 0.44, 1.99 + j * 0.106, -1.8 + i * 0.25)), V((-0.97, -0.235, u(-0.05, 0.05))).normalized(), V((-0.21, 0.97, 0)).normalized(), 0.23, 0.55, 0.025, u(0.5, 1.1))
    stone_wall(m, (-w / 2 - 1.15, 0, 0.9), (0, 0, -1), 1.3, (1, 0, 0), -0.1, 0.0, [])
    for p, dx, L, n in (((-w / 2 - 1.2, 0, -1.2), (0, 0, 1), 1.5, (-1, 0, 0)), ((-w / 2 - 1.2, 0, 0.3), (1, 0, 0), 1.0, (0, 0, 1))):
        stone_wall(m, p, dx, L, n, -0.2, 1.05, [], 0.9)
    m.box((-w / 2 - 0.65, 0.4, -0.45), (1.05, 0.85, 1.4), "mortar", 0.5)


def carter(m, w, d, *_):
    side_pile(m, w, d)
    wheel(m, (-w / 2 - 0.28, 0.5, 0.9), (1, 0.16, 0), 0.52)
    ladder(m, (-w / 2 - 0.55, -0.1, -1.2), (-w / 2 - 0.15, 2.6, -1.0), (0, 0, 1))


def baker(m, w, d, top, rise, base):
    side_pile(m, w, d)
    rings = []
    for h, r in ((-0.3, 1.0), (0.5, 1.0), (0.95, 0.88), (1.3, 0.6), (1.5, 0.25)):
        rings.append((h, r))
    m.turned((-w / 2 - 0.55, 0, -0.6), rings, "mortar", 16, 1.6)
    for y in range(4):
        for i in range(11):
            a = math.pi * 0.5 + math.pi * (i + 0.5 * (y % 2)) / 11
            n = V((math.cos(a), 0, math.sin(a)))
            m.stone(V((-w / 2 - 0.55, -0.1 + y * 0.22, -0.6)) + n * 0.98, UP.cross(n), UP, n, 0.33, 0.22, 0.06)


def longhouse():
    """Open inside: the frame matches the game's own table, hearth and beds."""
    R.seed(21)
    m = Mesh()
    w, d, t, ft = 13.0, 6.6, 2.4, 0.26
    rise = d * 0.5
    gap = (w / 2 - 0.72, w / 2 + 0.72, -0.5, 2.22)
    hol = {0: [gap] + [(w / 2 + x - 0.34, w / 2 + x + 0.34, 1.16, 1.78) for x in (-4.4, 4.4)]}
    walls(m, "log", w + ft - 0.1, d + ft - 0.1, -0.12, t + 0.12, {0: [(a + 0.08, b + 0.08, c, e) for a, b, c, e in hol[0]]}, r=0.145)
    k = 0.09
    for x0, x1 in ((-w / 2, -0.76), (0.76, w / 2)):
        m.box(((x0 + x1) / 2, t / 2, d / 2 - 0.02), (x1 - x0, t, k), "mortar", 1.0)
    m.box((0, t / 2, -d / 2 + 0.02), (w, t, k), "mortar", 1.0)
    for s in (-1, 1):
        m.box((s * (w / 2 - 0.02), t / 2, 0), (k, t, d), "mortar", 1.0)
    for p, dx, L, n in (((-w / 2 - 0.2, 0, d / 2 + 0.14), (1, 0, 0), w + 0.4, (0, 0, 1)), ((w / 2 + 0.2, 0, -d / 2 - 0.14), (-1, 0, 0), w + 0.4, (0, 0, -1)), ((-w / 2 - 0.14, 0, -d / 2 - 0.2), (0, 0, 1), d + 0.4, (-1, 0, 0)), ((w / 2 + 0.14, 0, d / 2 + 0.2), (0, 0, -1), d + 0.4, (1, 0, 0))):
        stone_wall(m, V(p) - UP * 0.5, dx, L, n, 0, 0.72, [(w / 2 + 0.2 - 0.8, w / 2 + 0.2 + 0.8, 0.3, 2)] if n[2] == 1 else [], 1.2, 0.1)
    gables(m, w, d, t, rise, False)
    gables(m, w - 0.3, d, t, rise, False)
    roof(m, w, d, t, rise, 0.75, 0.55, False, sag=0.2)
    for s in (-1, 1):
        m.board((s * 0.82, -0.1, d / 2), (s * 0.82, 2.35, d / 2), 0.2, 0.44, (0, 0, 1), tint=0.8)
        runes(m, (s * 0.82, 0.5, d / 2 + 0.226), (1, 0, 0), (0, 0, 1), 7, 0.05, (0, 0.22, 0))
    m.board((-1.05, 2.3, d / 2), (1.05, 2.3, d / 2), 0.22, 0.46, (0, 0, 1), tint=0.8)
    # the door stands open
    for i in range(6):
        m.board((0.95 + 0.004 * i, 0.06, d / 2 + 0.2 + i * 0.2), (0.95 + 0.004 * i, 2.06, d / 2 + 0.2 + i * 0.2), 0.19, 0.05, (1, 0, 0), tint=u(0.5, 0.8))
    for x in (-4.4, 4.4):
        window(m, (x, 1.47, d / 2 + 0.17), (1, 0, 0), (0, 0, 1))
    # floor boards, worn pale down the middle
    x = -w / 2
    while x < w / 2:
        q = u(0.2, 0.32)
        m.board((x + q / 2, 0.05, -d / 2 + 0.1), (x + q / 2, 0.05, d / 2 - 0.02), q - 0.008, 0.05, UP, tint=u(0.55, 0.95))
        x += q
    garland(m, (-1.7, 2.75, d / 2 + 0.24), (1.7, 2.75, d / 2 + 0.24))
    for x in (-1.6, 1.6, -2.6, 2.7):
        herbs(m, (x, 2.5, d / 2 + 0.3), 0.45)
    woodpile(m, (-4.2, 0.02, d / 2 + 0.5), (1, 0, 0), 2.3, 1.05)
    chimney(m, 2.6, 0.0, t + rise - 0.25, t + rise + 0.75, 0.9)
    m.save("v_longhouse")


def chapel():
    """Boards, a leaning belfry and a roof the rain comes through. Door to +z."""
    R.seed(31)
    m = Mesh()
    w, z0, z1 = 5.6, -5.6, 2.4
    d = z1 - z0
    zc = (z0 + z1) / 2
    t, base = 2.7, 0.45
    top = base + t
    rise = 2.9
    m.xf = Matrix.Translation((0, 0, zc))
    for p, dx, L, n in (((-w / 2 - 0.1, 0, d / 2 + 0.08), (1, 0, 0), w + 0.2, (0, 0, 1)), ((w / 2 + 0.1, 0, -d / 2 - 0.08), (-1, 0, 0), w + 0.2, (0, 0, -1)), ((-w / 2 - 0.08, 0, -d / 2 - 0.1), (0, 0, 1), d + 0.2, (-1, 0, 0)), ((w / 2 + 0.08, 0, d / 2 + 0.1), (0, 0, -1), d + 0.2, (1, 0, 0))):
        stone_wall(m, V(p) - UP * 0.5, dx, L, n, 0, base + 0.5, [], 1.2, 0.1)
    m.box((0, top / 2, 0), (w - 0.1, top - 0.05, d - 0.1), "mortar", 0.5)
    wins = [2.0, 4.0, 6.0]
    hol = {2: [(a - 0.3, a + 0.3, 1.2, 2.72) for a in wins], 3: [(a - 0.3, a + 0.3, 1.2, 2.72) for a in wins]}
    # lap boards, lying
    for i, (p, dx, L, n) in enumerate((((-w / 2, 0, d / 2), (1, 0, 0), w, (0, 0, 1)), ((w / 2, 0, -d / 2), (-1, 0, 0), w, (0, 0, -1)), ((-w / 2, 0, -d / 2), (0, 0, 1), d, (-1, 0, 0)), ((w / 2, 0, d / 2), (0, 0, -1), d, (1, 0, 0)))):
        p, dx, n = V(p), V(dx), V(n)
        y = base
        while y < top:
            q = u(0.19, 0.26)
            hs = [(a, b) for a, b, c, e in hol.get(i, []) if c < y + q / 2 < e]
            for a, b in cut(0, L, hs + ([(L * 0.5 + u(-0.8, 0.8), L * 0.5 + u(0.81, 0.83))] if R.random() < 0.1 else [])):
                sl = u(-0.02, 0.02)
                m.board(p + dx * a + UP * (y + q / 2 - sl) + n * 0.05, p + dx * b + UP * (y + q / 2 + sl) + n * 0.05, q + 0.05, 0.03, (n + UP * 0.16), tint=u(0.5, 1.05))
            y += q
        for a in (0, L):
            m.box(p + dx * a + n * 0.05 + UP * (base + t / 2), (0.2, t + 0.1, 0.2), tint=0.7)
        for a, b, c, e in hol.get(i, []):      # pointed windows
            mid = p + dx * (a + b) / 2 + n * 0.02
            pts = [(-0.24, 1.25), (0.24, 1.25), (0.24, 2.2), (0.13, 2.45), (0.0, 2.66), (-0.13, 2.45), (-0.24, 2.2)]
            vs = [mid + dx * x + UP * y for x, y in pts]
            m.add(vs, [tuple(range(7))], [[(x, y) for x, y in pts]], "glow", 1.0)
            for (x0, y0), (x1, y1) in zip(pts, pts[1:] + pts[:1]):
                m.board(mid + dx * x0 * 1.2 + UP * y0 + n * 0.07, mid + dx * x1 * 1.2 + UP * y1 + n * 0.07, 0.12, 0.14, n, tint=0.7)
            m.log(mid + UP * 1.25 + n * 0.03, mid + UP * 2.62 + n * 0.03, 0.014, "iron", None, 1.0, 6)
            for y in (1.55, 1.85, 2.15):
                m.log(mid - dx * 0.24 + UP * y + n * 0.03, mid + dx * 0.24 + UP * y + n * 0.03, 0.01, "iron", None, 1.0, 6)
    gables(m, w, d, top, rise, True)
    # torn open on the side the weather comes from (roof frame: x runs along the nave)
    roof(m, d, w, top, rise, 0.35, 0.4, True, [(1, -1.2, 0.5, 0.7, 2.2), (1, -0.3, 0.9, 1.6, 2.7), (-1, 1.6, 2.5, 1.2, 2.3)], sag=0.22)
    m.xf = Matrix.Identity(4)
    # the tower
    k, tz, hh = 1.18, 2.2, 6.3
    for sx in (-1, 1):
        for sz in (-1, 1):
            m.log((sx * k, -0.3, tz + sz * k), (sx * k * 0.94, 8.3, tz + sz * k * 0.94), 0.12, seg=8, tint=0.75)
    for p, dx, n in (((-k, 0, tz + k), (1, 0, 0), (0, 0, 1)), ((k, 0, tz - k), (-1, 0, 0), (0, 0, -1)), ((-k, 0, tz - k), (0, 0, 1), (-1, 0, 0)), ((k, 0, tz + k), (0, 0, -1), (1, 0, 0))):
        p, dx, n = V(p), V(dx), V(n)
        y = 0.3
        while y < hh:
            q = u(0.2, 0.28)
            for a, b in cut(0, 2 * k, [(k - 0.68, k + 0.68)] if n.z > 0 and y < 2.3 else ([(k - 0.2, k + 0.2)] if 4.3 < y < 5.0 else [])):
                sl = u(-0.02, 0.02)
                m.board(p + dx * a + UP * (y + q / 2 - sl) + n * 0.1, p + dx * b + UP * (y + q / 2 + sl) + n * 0.1, q + 0.05, 0.03, n + UP * 0.16, tint=u(0.45, 1.0))
            y += q
        m.board(p + n * 0.16 + UP * hh - dx * 0.16, p + n * 0.16 + dx * (2 * k + 0.16) + UP * hh, 0.22, 0.14, n, tint=0.8)
        m.board(p + n * 0.1 + UP * 7.05, p + n * 0.1 + dx * 2 * k + UP * 7.05, 0.14, 0.08, n, tint=0.8)
        for s in (0, 1):
            e = p + dx * (0.05 + s * (2 * k - 0.1)) + n * 0.02
            m.log(e + UP * 7.75, e + dx * (0.5 - s) * 1.0 + UP * 8.25, 0.045, seg=6, tint=0.8)
        # spire, one face
        ap = V((0, 11.0, tz))
        ey = 8.05
        c0 = V((0, ey, tz)) + n * 1.78
        dn = (c0 - ap).normalized()
        ou = dx.cross(-dn).normalized()
        if ou.y < 0:
            ou = -ou
        ln = (c0 - ap).length
        m.add([ap, c0 - dx * 1.78, c0 + dx * 1.78], [(0, 1, 2)], [[(0, 0), (0, 1), (1, 1)]], "timber", 0.4)
        m.add([V((0, ey, tz)), c0 - dx * 1.78, c0 + dx * 1.78], [(0, 2, 1)], [[(0, 0), (0, 1), (1, 1)]], "timber", 0.4)
        r = ln + 0.06
        while r > 0.3:
            half = 1.78 * r / ln
            a = -half - 0.03
            while a < half:
                q = u(0.12, 0.22)
                if R.random() > 0.02:
                    shingle(m, ap + dn * (r - 0.2) + dx * (a + q / 2) * (r - 0.2) / r + ou * 0.035, (dn + dx * u(-0.05, 0.05)).normalized(), (ou + dn * 0.05).normalized(), q - 0.008, 0.44, 0.024, u(0.5, 1.1))
                a += q
            r -= 0.27
    m.box((0, 5.9, tz), (2 * k - 0.1, 0.1, 2 * k - 0.1), tint=0.4)
    m.box((0, 3.0, tz), (2 * k - 0.05, 5.6, 2 * k - 0.05), "mortar", 0.3)
    # the bell
    m.log((-1.1, 7.95, tz), (1.1, 7.95, tz), 0.07, seg=8)
    m.turned((0, 7.15, tz), [(0, 0.44), (0.05, 0.42), (0.2, 0.31), (0.45, 0.24), (0.6, 0.19), (0.68, 0.06)], "iron", 18, 1.3)
    # its cross has been turned to face south
    m.log((0, 10.8, tz), (0.05, 12.25, tz), 0.035, "iron", None, 1.0, 7)
    m.log((0.03, 11.85, tz - 0.36), (0.03, 11.85, tz + 0.36), 0.03, "iron", None, 1.0, 7)
    # porch
    door(m, (0, 0.3, tz + k + 0.1), (1, 0, 0), (0, 0, 1), 1.25, 2.05)
    pz = tz + k + 1.0
    for s in (-1, 1):
        m.log((s * 1.0, -0.3, pz), (s * 1.0, 2.35, pz), 0.08, seg=8, tint=0.8)
        m.log((s * 1.0, 2.3, tz + k), (s * 1.0, 2.3, pz + 0.25), 0.07, seg=8, tint=0.8)
        for i in range(5):
            m.board((s * 1.0, 0.95 - 0.5, tz + k + 0.15 + i * 0.19), (s * 1.0, 0.95, tz + k + 0.15 + i * 0.19), 0.15, 0.03, (1, 0, 0), tint=u(0.6, 0.9))
        dn = V((s * 1.25, -0.85, 0)).normalized()
        ou = V((s * 0.85, 1.25, 0)).normalized()
        for i in range(5):
            m.board(V((0, 3.2, tz + k + 0.12 + i * 0.25)), V((0, 3.2, tz + k + 0.12 + i * 0.25)) + dn * 1.6, 0.245, 0.03, ou, tint=0.5)
        for r in range(6):
            z = tz + k + 0.02
            while z < pz + 0.3:
                q = u(0.12, 0.22)
                shingle(m, V((0, 3.2, z + q / 2)) + dn * (0.12 + r * 0.27) + ou * 0.035, dn, (ou + dn * 0.05).normalized(), q - 0.008, 0.4, 0.024, u(0.5, 1.1))
                z += q
    board_wall(m, (-1.05, 0, pz + 0.1), (1, 0, 0), 2.1, (0, 0, 1), 2.35, lambda a: 2.35 + 0.72 * (1 - abs(2 * a / 2.1 - 1)), [])
    for i in range(3):
        m.stone((u(-0.1, 0.1), 0.1 - i * 0.14, tz + k + 0.4 + i * 0.42), (1, 0, 0), (0, 0, -1), UP, 1.9, 0.5, 0.14, u(0.7, 1.0))
    herbs(m, (-0.75, 2.3, pz + 0.05), 0.4)
    herbs(m, (0.75, 2.3, pz + 0.05), 0.5)
    # props against the lean
    m.log((2.0, -0.2, 3.9), (1.15, 4.2, 2.9), 0.09, seg=8)
    m.log((w / 2 + 1.3, -0.2, -2.5), (w / 2 + 0.05, 2.6, -2.5), 0.09, seg=8)

    def warp(p):
        k = max(0.0, p.y - 0.5)
        tw = max(0.0, p.y - 3.0) if p.z > 0.9 else 0.0
        return V((p.x + 0.018 * k - 0.05 * tw - 0.003 * tw * tw, p.y, p.z + 0.012 * tw))
    m.warp = warp
    m.save("v_chapel")


def barn():
    R.seed(41)
    m = Mesh()
    w, d, t = 9.0, 6.0, 3.0
    for p, dx, L, n in (((-w / 2 - 0.1, 0, d / 2 + 0.03), (1, 0, 0), w + 0.2, (0, 0, 1)), ((w / 2 + 0.1, 0, -d / 2 - 0.05), (-1, 0, 0), w + 0.2, (0, 0, -1)), ((-w / 2 - 0.05, 0, -d / 2 - 0.1), (0, 0, 1), d + 0.2, (-1, 0, 0)), ((w / 2 + 0.05, 0, d / 2 + 0.1), (0, 0, -1), d + 0.2, (1, 0, 0))):
        stone_wall(m, V(p) - UP * 0.5, dx, L, n, 0, 0.65, [(w / 2 - 1.5, w / 2 + 1.7, 0.4, 3)] if n[2] == 1 else [], 1.2, 0.08)
    m.box((0, t / 2, 0), (w - 0.1, t, d - 0.1), "mortar", 0.35)
    walls(m, "board", w, d, 0.05, t - 0.05, {0: [(w / 2 - 1.5, w / 2 + 1.5, 0, 2.7)]})
    for i in range(7):
        x = -w / 2 + w * i / 6
        if abs(x) > 1.3:
            m.board((x, 0, d / 2 + 0.12), (x, t, d / 2 + 0.12), 0.17, 0.09, (0, 0, 1), tint=0.7)
    m.board((-w / 2, 2.85, d / 2 + 0.13), (w / 2, 2.85, d / 2 + 0.13), 0.2, 0.1, (0, 0, 1), tint=0.7)
    gables(m, w, d, t, 3.1, False)
    roof(m, w, d, t, 3.1, 0.6, 0.5, False, [(1, -3.4, -2.6, 1.0, 1.9)], sag=0.28)
    for x in (-2.6, 3.2):
        m.log((x + 0.4, -0.2, d / 2 + 1.5), (x, 2.4, d / 2 + 0.1), 0.085, seg=8)
    m.save("v_barn")


def mill():
    R.seed(51)
    m = Mesh()
    w, d = 6.4, 5.6
    for p, dx, L, n in (((-w / 2, 0, d / 2), (1, 0, 0), w, (0, 0, 1)), ((w / 2, 0, -d / 2), (-1, 0, 0), w, (0, 0, -1)), ((-w / 2, 0, -d / 2), (0, 0, 1), d, (-1, 0, 0)), ((w / 2, 0, d / 2), (0, 0, -1), d, (1, 0, 0))):
        stone_wall(m, V(p), dx, L, n, -0.9, 3.2, [(w / 2 + 0.6 - 0.62, w / 2 + 0.6 + 0.62, 0, 2.35)] if n[2] == 1 else [], 1.15, 0.08)
    m.box((0, 0.9, 0), (w - 0.04, 3.2, d - 0.04), "mortar", 0.8)
    m.box((0, 3.3, 0), (w - 0.2, 2.2, d - 0.2), "mortar", 0.4)
    board_wall(m, (-w / 2, 0, d / 2 + 0.04), (1, 0, 0), w, (0, 0, 1), 2.25, lambda a: 4.4, [(w / 2 + x - 0.34, w / 2 + x + 0.34, 3.0, 3.6) for x in (-1.8, 1.8)])
    board_wall(m, (w / 2, 0, -d / 2 - 0.04), (-1, 0, 0), w, (0, 0, -1), 2.25, lambda a: 4.4, [])
    board_wall(m, (-w / 2 - 0.04, 0, -d / 2), (0, 0, 1), d, (-1, 0, 0), 2.25, lambda a: 4.4, [])
    board_wall(m, (w / 2 + 0.04, 0, d / 2), (0, 0, -1), d, (1, 0, 0), 2.25, lambda a: 4.4, [])
    for x in (-w / 2, w / 2):
        for z in (-d / 2, d / 2):
            m.box((x, 3.3, z), (0.2, 2.2, 0.2), tint=0.7)
    m.board((-w / 2 - 0.1, 2.3, d / 2 + 0.1), (w / 2 + 0.1, 2.3, d / 2 + 0.1), 0.22, 0.14, (0, 0, 1), tint=0.7)
    gables(m, w, d, 4.4, 2.9, False)
    roof(m, w, d, 4.4, 2.9, 0.5, 0.45, False, sag=0.16)
    door(m, (0.6, 0.15, d / 2 + 0.02), (1, 0, 0), (0, 0, 1), 1.08, 1.95, False)
    for x in (-1.8, 1.8):
        window(m, (x, 3.3, d / 2 + 0.05), (1, 0, 0), (0, 0, 1))
    herbs(m, (-0.1, 2.05, d / 2 + 0.2), 0.35)
    m.save("v_mill")


# ---------------- props ----------------
def wheel(m, c, ax, r):
    c, ax = V(c), V(ax).normalized()
    x = ax.cross(UP if abs(ax.y) < 0.9 else V((1, 0, 0))).normalized()
    y = ax.cross(x)
    p = lambda a, k: c + (x * math.cos(a) + y * math.sin(a)) * k
    for i in range(12):
        a0, a1 = math.tau * i / 12, math.tau * (i + 1) / 12
        m.board(p(a0, r - 0.04), p(a1, r - 0.04), 0.085, 0.07, ax, tint=u(0.65, 0.95))
        m.board(p(a0, r + 0.005), p(a1, r + 0.005), 0.06, 0.012, (x * math.cos((a0 + a1) / 2) + y * math.sin((a0 + a1) / 2)), "iron", 1.0)
        if i % 2 == 0:
            m.log(p(a0, 0.05), p(a0, r - 0.05), 0.022, "timber", None, u(0.7, 1.0), 6)
    m.turned(c - ax * 0.12, [(0, 0.05), (0.04, 0.08), (0.2, 0.08), (0.24, 0.05)], "timber", 12, 0.8, axis=ax)


def ladder(m, a, b, side):
    a, b, side = V(a), V(b), V(side)
    for s in (-1, 1):
        m.log(a + side * s * 0.2, b + side * s * 0.17, 0.03, "timber", None, 0.9, 7)
    n = int((b - a).length / 0.3)
    for i in range(1, n):
        c = a.lerp(b, i / n)
        m.log(c - side * 0.23, c + side * 0.23, 0.018, "timber", None, u(0.8, 1.1), 6)


def barrel(m, c, r=0.3, h=0.85, lid=True):
    c = V(c)
    n = 16
    pr = [(0, 0.84), (0.2, 0.95), (0.5, 1.0), (0.8, 0.95), (1.0, 0.84)]
    for i in range(n):
        a0, a1 = math.tau * i / n + 0.012, math.tau * (i + 1) / n - 0.012
        rings = []
        for t, k in pr:
            q = [(a0, r * k), (a1, r * k), (a1, r * k - 0.03), (a0, r * k - 0.03)]
            rings.append([c + V((math.cos(a) * rr, t * h, math.sin(a) * rr)) for a, rr in reversed(q)])
        m.sweep(rings, "timber", None, u(0.55, 0.95))
    for t in (0.06, 0.26, 0.74, 0.94):
        k = 0.84 + 0.16 * math.sin(math.pi * t) + 0.012
        m.turned(c + UP * (t * h - 0.022), [(0, r * k + 0.002), (0.0, r * k + 0.01), (0.044, r * k + 0.01), (0.044, r * k + 0.002)], "iron", 20, 1.0, caps=(False, False))
    m.turned(c + UP * (h * (0.95 if lid else 0.8)), [(0, r * 0.8), (0.02, r * 0.8)], "timber" if lid else "water", 16, 0.6)


def fence(m, L, h, lean=0.12, gap=0.07, props=True):
    """Split pales, no two alike, held by a rail."""
    x = -L / 2
    while x < L / 2:
        w = u(0.07, 0.15)
        hh = h * u(0.72, 1.12)
        dx, dz = u(-lean, lean) * 0.7, u(-lean, lean) * 0.5
        a = V((x + w / 2, -0.25, 0.0))
        b = a + V((dx * hh, hh + 0.25, dz * hh))
        rings = []
        sd = 6
        ph = u(0, 6.28)
        sh = [u(0.75, 1.1) for _ in range(sd)]
        for t, k in ((0, 1.0), (0.5, 0.96), (0.86, 0.9), (1.0, 0.12)):
            c = a.lerp(b, t)
            rings.append([c + V((math.cos(ph - math.tau * i / sd) * w * 0.55 * k * sh[i], 0, math.sin(ph - math.tau * i / sd) * w * 0.38 * k * sh[i])) for i in range(sd)])
        rings.reverse()
        m.sweep(rings, "timber", None, u(0.5, 1.15))
        x += w + u(0.0, gap)
    for y in (h * 0.28, h * 0.68):
        m.log((-L / 2 - 0.05, y + u(-0.05, 0.05), -0.08), (L / 2 + 0.05, y + u(-0.05, 0.05), -0.08), 0.032, seg=7)
    if props:
        m.log((u(-0.6, 0.6), -0.2, -0.95), (u(-0.3, 0.3), h * 0.85, -0.08), 0.045, seg=7)


def rail(m, L):
    for x in (-L / 2, L / 2):
        m.log((x, -0.4, 0), (x + u(-0.04, 0.04), 1.05, u(-0.05, 0.05)), 0.075, seg=7)
    for y in (0.45, 0.86):
        m.log((-L / 2 - 0.15, y + u(-0.08, 0.08), 0.06), (L / 2 + 0.15, y + u(-0.08, 0.08), 0.06), 0.045, seg=7, bow=-0.05)


def wattle(m, L, h):
    n = 9
    for i in range(n):
        x = -L / 2 + L * i / (n - 1)
        m.log((x, -0.25, 0), (x + u(-0.03, 0.03), h + u(0.02, 0.18), 0), 0.024, seg=6)
    y = 0.04
    r = 0
    while y < h:
        k = 0.012 * u(0.8, 1.2)
        pts = [V((-L / 2 + L * j / (2 * n - 2), y + u(-0.008, 0.008), (0.034 if ((j // 2) + r) % 2 else -0.034) if j % 2 == 0 else 0.0)) for j in range(2 * n - 1)]
        ring = []
        for p in pts:
            ring.append([p + V((0, math.cos(-math.tau * i / 5) * k, math.sin(-math.tau * i / 5) * k)) for i in range(5)])
        m.sweep(ring, "timber", None, u(0.5, 1.2))
        y += k * 2.0
        r += 1


def basket(m, c, r=0.22, h=0.26, fill=None):
    c = V(c)
    n = 18
    for j in range(int(h / 0.022)):
        k = r * (0.78 + 0.22 * j * 0.022 / h)
        ring = []
        for i in range(n + 1):
            a = math.tau * i / n
            q = k + (0.008 if (i + j) % 2 else -0.008)
            p = c + V((math.cos(a) * q, 0.011 + j * 0.022, math.sin(a) * q))
            o = V((math.cos(a), 0, math.sin(a)))
            ring.append([p + o * 0.011 * math.cos(math.tau * e / 4) + UP * 0.012 * math.sin(math.tau * e / 4) for e in range(4)])
        m.sweep(ring, "straw", None, u(0.5, 0.95), (False, False))
    m.turned(c, [(0, r * 0.76), (0.015, r * 0.76)], "straw", 14, 0.4)
    if fill:
        for i in range(16):
            a, q = u(0, 6.28), r * 0.75 * math.sqrt(u(0, 1))
            m.blob(c + V((math.cos(a) * q, h * 0.8 + u(0, 0.05), math.sin(a) * q)), (0.05, 0.045, 0.05), fill, u(0.6, 1.1), 7)


def crate(m, c, w, h, d, yaw=0.0):
    old = m.xf
    m.xf = old @ Matrix.Translation(V(c)) @ Matrix.Rotation(yaw, 4, "Y")
    n = 4
    for s in (-1, 1):
        for i in range(n):
            y = h * (i + 0.5) / n
            m.board((-w / 2, y, s * d / 2), (w / 2, y, s * d / 2), h / n - 0.012, 0.022, (0, 0, 1), tint=u(0.55, 1.05))
            m.board((s * w / 2, y, -d / 2), (s * w / 2, y, d / 2), h / n - 0.012, 0.022, (1, 0, 0), tint=u(0.55, 1.05))
        for x in (-1, 1):
            m.box((x * (w / 2 - 0.03), h / 2, s * (d / 2 + 0.02)), (0.06, h, 0.025), tint=0.7)
    m.box((0, 0.03, 0), (w - 0.03, 0.03, d - 0.03), tint=0.4)
    m.xf = old


def sack(m, c, s=1.0, lie=False):
    c = V(c)
    if lie:
        m.blob(c + V((0, 0.13 * s, 0)), (0.33 * s, 0.14 * s, 0.2 * s), "cloth", u(0.8, 1.2), 12, 0.06, 0.8)
        return
    m.turned(c, [(0, 0.17 * s), (0.05 * s, 0.22 * s), (0.22 * s, 0.24 * s), (0.4 * s, 0.17 * s), (0.47 * s, 0.05 * s), (0.5 * s, 0.045 * s), (0.58 * s, 0.09 * s)], "cloth", 12, u(0.8, 1.2))
    m.turned(c + UP * 0.46 * s, [(0, 0.055 * s), (0.03 * s, 0.055 * s)], "rope", 10)


def cart(m, load=True):
    """Two wheels, shafts on the ground, half a load of wood."""
    for s in (-1, 1):
        wheel(m, (0.1, 0.56, s * 0.78), (0, 0, 1), 0.56)
        m.log((-1.2, 0.86, s * 0.42), (2.5, 0.06, s * 0.36), 0.045, seg=8)
        for i in range(3):
            m.board((-1.2, 0.98 + i * 0.17, s * 0.6), (0.95, 0.98 - 0.42 * 0.45 + i * 0.17 + 0.02, s * 0.6), 0.155, 0.03, (0, 0, 1), tint=u(0.6, 1.0))
        for x in (-1.1, -0.1, 0.85):
            m.log((x, 0.82 - (x + 1.2) * 0.2, s * 0.64), (x, 1.5 - (x + 1.2) * 0.2, s * 0.66), 0.03, seg=6)
    m.log((0.1, 0.56, -0.85), (0.1, 0.56, 0.85), 0.045, seg=8)
    for i in range(6):
        z = -0.5 + i * 0.2
        m.board((-1.25, 0.92, z), (1.0, 0.47, z), 0.19, 0.03, (0.2, 1, 0), tint=u(0.6, 1.0))
    for i in range(26 if load else 0):
        x, z = u(-0.8, 0.5), u(-0.4, 0.4)
        y = 0.92 - (x + 1.25) * 0.2 + 0.07 + 0.12 * (i // 9)
        an = u(-0.25, 0.25)
        m.log((x - 0.3 * math.cos(an), y + 0.06, z - 0.3 * math.sin(an)), (x + 0.3 * math.cos(an), y - 0.06, z + 0.3 * math.sin(an)), u(0.04, 0.07), seg=7)


def haystack(m):
    m.log((0, -0.2, 0), (0.04, 2.6, 0), 0.05, seg=7)
    m.turned((0, 0, 0), [(0, 1.15), (0.5, 1.2), (1.1, 0.95), (1.7, 0.55), (2.15, 0.2), (2.3, 0.06)], "straw", 18, 0.55)
    for i in range(1500):
        h = u(0, 1) ** 1.2 * 2.2
        r = 1.2 - 0.12 * h - 0.18 * h * h if h > 0.3 else 1.18
        a = u(0, 6.28)
        c = V((math.cos(a) * r, h, math.sin(a) * r))
        d = V((math.cos(a) * 0.35, -1, math.sin(a) * 0.35)) + V((u(-0.5, 0.5), 0, u(-0.5, 0.5)))
        m.tuft(c, d, 2, u(0.25, 0.5), 0.2, 0.009, "straw", (0.55, 1.2))
    m.log((0.95, 0.05, 0.9), (0.45, 1.5, 0.45), 0.02, "timber", None, 1.0, 6)
    for s in (-1, 0, 1):
        m.log((0.45 + s * 0.06, 1.5, 0.45), (0.33 + s * 0.09, 1.85, 0.33), 0.009, "timber", None, 0.9, 5)


def chopping(m):
    m.log((0, -0.1, 0), (0.02, 0.5, 0), 0.27, r2=0.25, seg=13, tint=0.8)
    m.log((0.08, 0.46, 0.02), (0.62, 0.86, 0.1), 0.018, "timber", None, 1.1, 7)
    m.sweep([[V((0.02, 0.44, 0.02 + s * 0.012)), V((0.1, 0.62, 0.02 + s * 0.02)), V((0.21, 0.54, 0.02 + s * 0.02)), V((0.16, 0.43, 0.02 + s * 0.01))] for s in (1, -1)], "iron", None, 1.2)
    for i in range(22):
        a, r = u(0, 6.28), u(0.35, 1.3)
        c = V((math.cos(a) * r, 0.05, math.sin(a) * r))
        d = V((u(-1, 1), u(-0.1, 0.1), u(-1, 1))).normalized() * 0.21
        sd = R.choice((3, 4, 5))
        k = u(0.05, 0.085)
        x = d.normalized().cross(UP).normalized()
        y = d.normalized().cross(x)
        ph = u(0, 6)
        m.sweep([[c + d * e + (x * math.cos(ph - math.tau * j / sd) + y * math.sin(ph - math.tau * j / sd)) * k for j in range(sd)] for e in (-1, 1)], "pale", "endgrain", u(0.7, 1.1))
    for i in range(130):
        a, r = u(0, 6.28), abs(R.gauss(0.2, 0.5))
        c = V((math.cos(a) * r, 0.012, math.sin(a) * r))
        m.box(c, (u(0.02, 0.06), 0.006, u(0.01, 0.03)), "pale", u(0.7, 1.2), (u(-0.3, 0.3), u(0, 3), 0))


def rack(m):
    """Poles for drying: herbs, fish and a hide."""
    for x in (-1.2, 1.2):
        for s in (-1, 1):
            m.log((x, -0.15, s * 0.5), (x + 0.02, 1.95, -s * 0.06), 0.035, seg=7)
    m.log((-1.45, 1.82, 0), (1.45, 1.84, 0), 0.032, seg=7)
    for i in range(5):
        herbs(m, (-1.0 + i * 0.22, 1.8, 0), u(0.3, 0.5), 22)
    for i in range(7):
        x = 0.15 + i * 0.09
        m.log((x, 1.8, 0), (x, 1.68, 0), 0.004, "rope", None, 1.0, 4)
        m.sweep([[V((x + math.cos(-math.tau * k / 6) * w * 0.4, y, math.sin(-math.tau * k / 6) * w)) for k in range(6)] for y, w in ((1.36, 0.045), (1.4, 0.015), (1.5, 0.04), (1.6, 0.045), (1.68, 0.012))], "bone", None, u(0.35, 0.6))
    vs, fs, uv = [], [], []
    for j in range(7):
        for i in range(7):
            w = 0.24 * (1 + 0.25 * math.sin(j * 1.4))
            vs.append(V((1.0 + (i / 3 - 1) * w, 1.8 - j * 0.16, 0.03 + 0.03 * math.sin(i * 1.3 + j))))
    for j in range(6):
        for i in range(6):
            a = j * 7 + i
            fs.append((a, a + 7, a + 8, a + 1))
            uv.append([(i / 6, j / 6), (i / 6, (j + 1) / 6), ((i + 1) / 6, (j + 1) / 6), ((i + 1) / 6, j / 6)])
    m.add(vs, fs, uv, "cloth", 0.8)


def well(m):
    """Matches the game's old well: 0.8 m wide, posts at x 0.95."""
    for r in range(4):
        for i in range(12):
            a = math.tau * (i + r * 0.5) / 12
            n = V((math.cos(a), 0, math.sin(a)))
            for q, s in ((0.86, 1), (0.6, -1)):
                m.stone(V((0, 0.05 + r * 0.21, 0)) + n * q, UP.cross(n) * s, UP, n * s, 0.46 if s > 0 else 0.34, 0.22, 0.07)
    for i in range(11):
        a = math.tau * i / 11
        n = V((math.cos(a), 0, math.sin(a)))
        m.stone(V((0, 0.8, 0)) + n * 0.76, UP.cross(n), n * -1.0, UP, 0.42, 0.4, 0.08)
    m.turned((0, 0.25, 0), [(0, 0.62), (0.01, 0.62)], "water", 16, 1.0)
    for x in (-0.98, 0.98):
        m.log((x, -0.3, 0), (x * 0.98, 2.15, 0), 0.075, seg=8)
        m.log((x, 1.6, 0), (x * 0.98, 2.1, 0.45), 0.035, seg=6)
        m.log((x, 1.6, 0), (x * 0.98, 2.1, -0.45), 0.035, seg=6)
    m.log((-1.15, 1.62, 0), (1.2, 1.62, 0), 0.085, seg=9)
    for i in range(9):
        m.turned((-0.12 + i * 0.03, 1.62, 0), [(0, 0.09), (0.0, 0.104), (0.028, 0.104), (0.028, 0.09)], "rope", 12, u(0.7, 1.0), axis=(1, 0, 0), caps=(False, False))
    m.log((1.2, 1.62, 0), (1.22, 1.3, 0.1), 0.02, seg=6)
    m.log((0.1, 1.55, 0.09), (0.1, 1.22, 0.05), 0.011, "rope", None, 1.0, 5)
    m.turned((0.1, 0.92, 0.05), [(0, 0.1), (0.24, 0.135), (0.24, 0.12), (0.05, 0.09)], "timber", 12, 0.75)
    m.log((-0.03, 1.15, 0.05), (0.1, 1.27, 0.05), 0.006, "iron", None, 1.0, 5)
    m.log((0.23, 1.15, 0.05), (0.1, 1.27, 0.05), 0.006, "iron", None, 1.0, 5)
    roof(m, 2.0, 1.5, 2.12, 0.6, 0.25, 0.12, False, sag=0.03, row=0.22, gable_cross=False)
    runes(m, (-0.8, 0.98, 0.0), (1, 0, 0), (0, 0, 1), 1, 0.03, (0, 0, 0))


def grindstone(m):
    m.turned((-0.05, 0.62, 0), [(0, 0.3), (0.1, 0.3)], "stone", 22, 0.9, axis=(1, 0, 0))
    m.log((-0.4, 0.62, 0), (0.45, 0.62, 0), 0.02, "iron", None, 1.0, 7)
    m.log((0.45, 0.62, 0), (0.45, 0.4, 0.06), 0.016, "iron", None, 1.0, 6)
    for x in (-0.3, 0.3):
        m.log((x, -0.1, -0.35), (x, 0.66, 0.02), 0.035, seg=6)
        m.log((x, -0.1, 0.35), (x, 0.66, -0.02), 0.035, seg=6)
    m.box((0, 0.2, 0), (0.24, 0.12, 0.7), tint=0.7)


def scarecrow(m):
    """Bread mouth, sheepskin shoulders: one more of the straw figures."""
    m.log((0, -0.3, 0), (0.05, 2.15, 0), 0.045, seg=7)
    m.log((-0.8, 1.55, 0), (0.8, 1.62, 0), 0.035, seg=7)
    m.blob((0.03, 1.25, 0), (0.24, 0.4, 0.16), "cloth", 0.8, 12, 0.1)
    m.blob((0.04, 1.93, 0.02), (0.13, 0.17, 0.13), "straw", 0.8, 10, 0.08)
    for s in (-1, 1):
        for i in range(7):
            q = V((s * (0.2 + i * 0.075), 1.58, 0))
            m.tuft(q, (s * 0.4, -1, 0), 9, 0.34, 0.25, 0.012, "cloth", (0.4, 0.9))
        m.tuft((s * 0.8, 1.6, 0), (s, -0.3, 0), 20, 0.22, 0.3, 0.007)
    m.tuft((0.03, 0.9, 0), (0, -1, 0), 70, 0.6, 0.28, 0.013, "cloth", (0.35, 0.85))
    m.tuft((0.04, 1.8, 0), (0, -1, 0), 24, 0.2, 0.7, 0.007)
    m.tuft((0.04, 2.05, 0), (0, 1, 0), 16, 0.2, 0.7, 0.007)


def trough(m):
    for s in (-1, 1):
        m.board((-0.85, 0.32, s * 0.24), (0.85, 0.32, s * 0.24), 0.32, 0.05, (0, 0.25, s), tint=u(0.6, 0.9))
        m.board((s * 0.85, 0.32, -0.26), (s * 0.85, 0.32, 0.26), 0.36, 0.05, (1, 0, 0), tint=0.8)
        m.box((s * 0.6, 0.08, 0), (0.12, 0.18, 0.62), tint=0.6)
    m.box((0, 0.18, 0), (1.7, 0.04, 0.44), tint=0.5)
    m.box((0, 0.38, 0), (1.64, 0.02, 0.44), "water", 1.0)


def garden(m):
    """Turned earth and what is left of the cabbages."""
    for j in range(4):
        z = -1.05 + j * 0.7
        rings = [[V((x, max(-0.1, math.sin(math.pi * k / 6) * 0.17 * u(0.8, 1.15) - 0.05), z + math.cos(math.pi * k / 6) * 0.3)) for k in range(7)] for x in [-1.8 + i * 0.3 for i in range(13)]]
        m.sweep([list(reversed(r)) for r in rings], "mortar", None, 0.9, tile=(1, 1))
        for i in range(8):
            if R.random() < 0.3:
                continue
            c = V((-1.65 + i * 0.47 + u(-0.05, 0.05), 0.11, z + u(-0.04, 0.04)))
            sz = u(0.7, 1.15)
            for ring, (n, r, up) in enumerate(((7, 0.2, 0.05), (6, 0.15, 0.12), (4, 0.09, 0.17))):
                for k in range(n):
                    a = math.tau * k / n + ring + u(-0.2, 0.2)
                    d = V((math.cos(a), 0, math.sin(a)))
                    x = V((-d.z, 0, d.x)) * 0.085 * sz
                    p = [c, c + d * r * 0.55 * sz - x + UP * up * sz, c + d * r * sz + UP * (up * 1.1 + u(-0.04, 0.03)) * sz, c + d * r * 0.55 * sz + x + UP * up * sz]
                    m.add(p, [(0, 1, 2, 3)], [((0.5, 0), (0, 0.5), (0.5, 1), (1, 0.5))], "leaf", u(0.6, 1.2))
    wd = 2.05
    for x0, z0, x1, z1 in ((-wd, -1.5, wd, -1.5), (-wd, 1.5, wd, 1.5)):
        n = 6
        for i in range(n):
            x = x0 + (x1 - x0) * i / (n - 1)
            m.log((x, -0.2, z0), (x, u(0.3, 0.45), z0), 0.022, seg=5)


def shrine(m):
    """A roofed post at the crossroads, with bowls left at its foot."""
    m.log((0, -0.4, 0), (0, 1.9, 0), 0.09, seg=9)
    m.box((0, 1.35, 0.02), (0.5, 0.05, 0.34))
    for s in (-1, 1):
        m.board((s * 0.24, 1.36, -0.02), (s * 0.24, 1.85, -0.02), 0.3, 0.025, (1, 0, 0), tint=0.8)
        m.board((0, 2.12, 0), (s * 0.42, 1.78, 0), 0.5, 0.03, (s * 0.6, 1, 0), tint=0.7)
        for r in range(3):
            for k in range(4):
                shingle(m, V((s * (0.07 + r * 0.14), 2.1 - r * 0.113, -0.19 + k * 0.127)), V((s * 0.78, -0.63, 0)), V((s * 0.63, 0.78, 0)), 0.12, 0.22, 0.018, u(0.6, 1.1))
    m.board((0, 1.38, -0.13), (0, 1.95, -0.13), 0.46, 0.02, (0, 0, 1), tint=0.6)
    m.blob((0, 1.47, 0.0), (0.06, 0.08, 0.05), "straw", 0.8, 8)
    m.blob((0, 1.6, 0.0), (0.045, 0.055, 0.045), "straw", 0.9, 8)
    runes(m, (0, 0.6, 0.09), (1, 0, 0), (0, 0, 1), 5, 0.045, (0, 0.14, 0))
    for i in range(4):
        a = 0.5 + i * 0.7
        m.turned((math.cos(a) * 0.42, 0.0, math.sin(a) * 0.42), [(0, 0.05), (0.06, 0.1), (0.06, 0.09), (0.02, 0.045)], "timber", 12, 1.2)
    herbs(m, (0.3, 1.8, 0.12), 0.3, 14)
    herbs(m, (-0.3, 1.8, 0.12), 0.25, 14)


def cross(m):
    m.board((0, -0.3, 0), (0.03, 0.85, 0), 0.085, 0.05, (0, 0, 1), tint=u(0.6, 1.0))
    m.board((-0.24, 0.56, 0.04), (0.24, 0.6, 0.04), 0.075, 0.035, (0, 0, 1), tint=u(0.6, 1.0))
    m.turned((0.015, 0.545, 0), [(0, 0.055), (0.0, 0.066), (0.07, 0.066), (0.07, 0.055)], "rope", 8, 0.8)


def lamp_post(m):
    m.log((0, -0.5, 0), (0.05, 2.62, 0), 0.075, r2=0.055, seg=9)
    m.log((-0.12, 2.42, 0), (0.55, 2.46, 0), 0.034, seg=7)
    m.log((0.03, 1.95, 0), (0.36, 2.42, 0), 0.026, seg=6)
    m.log((0.43, 2.44, 0), (0.43, 2.38, 0), 0.006, "iron", None, 1.0, 5)
    runes(m, (0.02, 1.0, 0.076), (1, 0, 0), (0, 0, 1), 3, 0.035, (0, 0.14, 0))


def lantern(m):
    k = 0.085
    for x in (-k, k):
        for z in (-k, k):
            m.log((x, -0.13, z), (x * 0.9, 0.12, z * 0.9), 0.009, "iron", None, 1.0, 5)
    for y, r in ((-0.15, 0.12), (0.12, 0.115)):
        m.turned((0, y, 0), [(0, r), (0.022, r)], "iron", 8, 1.0)
    m.turned((0, 0.14, 0), [(0, 0.12), (0.07, 0.05), (0.1, 0.045)], "iron", 8, 1.0)
    m.log((0, 0.24, 0), (0, 0.3, 0), 0.008, "iron", None, 1.0, 5)
    for s in (-1, 1):
        m.log((s * k, 0.0, -k), (s * k, 0.0, k), 0.005, "iron", None, 1.0, 4)
        m.log((-k, 0.0, s * k), (k, 0.0, s * k), 0.005, "iron", None, 1.0, 4)
    m.turned((0, -0.13, 0), [(0, 0.03), (0.09, 0.026)], "bone", 9, 1.3)


def stake(i):
    def f(m):
        r = u(0.095, 0.13)
        b = u(-0.05, 0.05)
        sd = 8
        ph = u(0, 6)
        lump = [u(0.88, 1.08) for _ in range(sd)]
        ring = []
        for y, k in ((-0.3, 1.0), (0.9, 0.98), (1.9, 0.93), (2.35, 0.9), (2.72, 0.12)):
            ring.append([V((b * math.sin(y) + math.cos(ph - math.tau * j / sd) * r * k * lump[j], y, math.sin(ph - math.tau * j / sd) * r * k * lump[j])) for j in range(sd)])
        ring.reverse()
        m.sweep(ring[1:], "timber", None, u(0.6, 0.95))
        m.sweep(ring[:2], "pale", None, u(0.45, 0.65))
    return f


def pile(L, h):
    return lambda m: woodpile(m, (0, 0, 0), (1, 0, 0), L, h)


def goods(m):
    """A cluster to stand against a wall: barrel, crates, sacks, basket."""
    barrel(m, (-0.55, 0, 0))
    crate(m, (0.15, 0, -0.05), 0.55, 0.42, 0.45, 0.1)
    crate(m, (0.12, 0.44, -0.05), 0.42, 0.32, 0.36, -0.25)
    sack(m, (0.68, 0, 0.05))
    sack(m, (0.62, 0, 0.45), 0.85, True)
    basket(m, (-0.15, 0, 0.52), 0.2, 0.22, "root")


def goods2(m):
    barrel(m, (0, 0, 0), 0.32, 0.85, False)
    m.turned((0.55, 0, 0.15), [(0, 0.12), (0.26, 0.15), (0.26, 0.135), (0.04, 0.1)], "timber", 14, 0.8)
    m.log((0.42, 0.24, 0.15), (0.55, 0.4, 0.15), 0.007, "iron", None, 1.0, 5)
    m.log((0.68, 0.24, 0.15), (0.55, 0.4, 0.15), 0.007, "iron", None, 1.0, 5)
    basket(m, (-0.52, 0, 0.12), 0.23, 0.28, "root")
    for i in range(3):
        m.log((-0.3 + i * 0.12, 0.0, -0.32), (-0.42 + i * 0.16, 1.55 + i * 0.1, -0.42), 0.018, "timber", None, 1.0, 6)
    m.board((0.02, 1.68, -0.43), (0.03, 1.95, -0.45), 0.17, 0.012, (0, 0, 1), "iron", 1.0)


def bench(m):
    m.board((-0.75, 0.46, 0), (0.75, 0.45, 0), 0.32, 0.06, UP)
    for x in (-0.55, 0.55):
        for s in (-1, 1):
            m.log((x, 0.44, s * 0.08), (x * 1.1, -0.05, s * 0.17), 0.028, seg=6)


def anvil(m):
    m.log((0, -0.1, 0), (0, 0.52, 0), 0.24, seg=12, tint=0.7)
    m.box((0, 0.57, 0), (0.3, 0.1, 0.18), "iron", 1.2)
    m.box((0, 0.65, 0), (0.18, 0.08, 0.1), "iron", 1.2)
    m.box((-0.02, 0.74, 0), (0.42, 0.1, 0.13), "iron", 1.4)
    m.log((0.18, 0.745, 0), (0.44, 0.76, 0), 0.05, "iron", None, 1.4, 9, 0.008, 0.0)
    m.log((-0.12, 0.81, 0.05), (0.2, 0.83, -0.1), 0.014, "timber", None, 1.0, 6)


THINGS = {
    "v_bett": lambda: house("v_bett", 8.0, 5.2, "log", "gable", 2.0, 0.4, chim=(-2.2, -0.6, 0.45, 1.15), seed=2, extra=side_pile),
    "v_weaver": lambda: house("v_weaver", 6.4, 4.6, "mixed", "eave", 2.3, 0.58, chim=(-1.7, -0.3, 0.85, 0.9), seed=3, extra=side_pile),
    "v_smith": lambda: house("v_smith", 6.8, 4.8, "log", "eave", 2.35, 0.56, chim=(-2.4, -0.4, 0.82, 1.1), seed=4, extra=smithy, lean=(0.012, 0.0)),
    "v_carter": lambda: house("v_carter", 6.0, 4.6, "board", "gable", 1.95, 0.46, chim=(-1.5, -0.8, 0.5, 1.2), seed=5, extra=carter, lean=(-0.02, 0.0)),
    "v_old": lambda: house("v_old", 6.2, 4.4, "log", "gable", 1.85, 0.47, chim=(1.4, -0.9, 0.52, 1.1), seed=6, extra=side_pile, lean=(0.035, 0.01)),
    "v_baker": lambda: house("v_baker", 5.8, 4.4, "mixed", "gable", 1.95, 0.5, chim=(-1.9, -0.6, 0.35, 1.7), seed=7, extra=baker),
    "v_longhouse": longhouse, "v_chapel": chapel, "v_barn": barn, "v_mill": mill,
}
PROPS = {
    "p_pile_a": pile(2.3, 1.1), "p_pile_b": pile(1.4, 0.85), "p_fence_a": lambda m: fence(m, 2.4, 1.25), "p_fence_b": lambda m: fence(m, 2.4, 1.15, 0.2, 0.1, False), "p_fence_c": lambda m: fence(m, 2.4, 1.35, 0.1),
    "p_rail": lambda m: rail(m, 2.6), "p_wattle": lambda m: wattle(m, 2.0, 0.85), "p_cart": cart, "p_cart_b": lambda m: cart(m, False), "p_hay": haystack, "p_chop": chopping, "p_rack": rack, "p_well": well, "p_grind": grindstone, "p_crow": scarecrow,
    "p_trough": trough, "p_garden": garden, "p_shrine": shrine, "p_cross": cross, "p_post": lamp_post, "p_lantern": lantern, "p_goods": goods, "p_goods_b": goods2, "p_bench": bench, "p_anvil": anvil,
    "p_stake_a": stake(0), "p_stake_b": stake(1), "p_stake_c": stake(2), "p_stake_d": stake(3),
    "p_wheel": lambda m: wheel(m, (0, 0.5, 0), (0.25, 0, 1), 0.5), "p_ladder": lambda m: ladder(m, (0, -0.1, 0.7), (0, 2.8, 0), (1, 0, 0)),
}
for k, f in THINGS.items():
    if not ONLY or k in ONLY or "houses" in ONLY:
        f()
for k, f in PROPS.items():
    if not ONLY or k in ONLY or "props" in ONLY:
        R.seed(sum(map(ord, k)) * 7)
        m = Mesh()
        f(m)
        m.save(k)
print("VILLAGE DONE", flush=True)
