"""Grows the plants of the forest floor: draws every leaf as a shape, photographs them onto cards, and bends the cards into plants.
blender --background --factory-startup --python make_plants.py -- CARD_DIR MODEL_DIR"""
import bpy, sys, math, random
import numpy as np
from mathutils import Vector as V, Matrix

CARDS, MODELS = sys.argv[sys.argv.index("--") + 1:][:2]
R = random.Random(5)
u = R.uniform


# ---------------- flat drawings ----------------
class Draw:
    def __init__(s):
        s.v, s.f, s.c, s.z = [], [], [], 0.0

    def poly(s, pts, col, z=None):
        s.z += 0.0004
        o = len(s.v)
        s.v += [(p[0], -(s.z if z is None else z), p[1]) for p in pts]
        s.f.append(tuple(range(o, o + len(pts))))
        s.c.append(col)

    def line(s, pts, w0, w1, col):
        n = len(pts)
        for i in range(n - 1):
            a, b = V(pts[i]), V(pts[i + 1])
            d = (b - a)
            if d.length < 1e-6:
                continue
            d = V((-d.y, d.x)).normalized()
            wa, wb = w0 + (w1 - w0) * i / (n - 1), w0 + (w1 - w0) * (i + 1) / (n - 1)
            s.poly([a + d * wa, b + d * wb, b - d * wb, a - d * wa], col)

    def leaf(s, at, ang, L, W, col, teeth=0, belly=0.38, tip=1.0, veins=5, curl=0.0):
        """One leaf: two halves catching the light differently, a rib and side veins."""
        at = V(at)
        d, x = V((math.cos(ang), math.sin(ang))), V((-math.sin(ang), math.cos(ang)))
        k = 14 if teeth == 0 else teeth * 2
        mid = [at + d * L * i / k + x * curl * L * (i / k) ** 2 for i in range(k + 1)]
        wide = lambda t: W * (math.sin(math.pi * min(1, t / belly) / 2) if t < belly else math.cos(math.pi / 2 * ((t - belly) / (1 - belly)) ** tip))
        for side, li in ((1, u(1.0, 1.14)), (-1, u(0.74, 0.9))):
            for i in range(k):
                a, b = i / k, (i + 1) / k
                wa, wb = wide(a), wide(b)
                if teeth:
                    wa *= 1.0 if i % 2 else 0.84
                    wb *= 0.84 if i % 2 else 1.0
                g = li * u(0.94, 1.06) * (0.86 + 0.2 * a)
                s.poly([mid[i], mid[i + 1], mid[i + 1] + x * side * wb, mid[i] + x * side * wa], [c * g for c in col], s.z)
            s.z += 0.0004
        rib = [c * 1.35 + 0.02 for c in col]
        s.line(mid, W * 0.05, W * 0.015, rib)
        for i in range(veins):
            t = 0.12 + 0.7 * i / max(1, veins)
            p = at + d * L * t + x * curl * L * t * t
            for side in (-1, 1):
                q = wide(min(0.96, t + 0.12)) * 0.86
                s.line([p, p + d * L * 0.12 + x * side * q], W * 0.022, W * 0.01, [c * 0.72 for c in col])

    def shoot(s, name, w=1.0, h=1.0, px=(512, 512)):
        me = bpy.data.meshes.new(name)
        me.from_pydata(s.v, [], s.f)
        ca = me.color_attributes.new(name="Color", type="FLOAT_COLOR", domain="CORNER")
        ca.data.foreach_set("color", [c for f, col in zip(s.f, s.c) for _ in f for c in (*[max(0, min(1, q)) for q in col], 1)])
        ob = bpy.data.objects.new(name, me)
        sc = bpy.context.scene
        sc.collection.objects.link(ob)
        m = bpy.data.materials.new("e")
        m.use_nodes = True
        nt = m.node_tree
        nt.nodes.clear()
        at, em, out = nt.nodes.new("ShaderNodeVertexColor"), nt.nodes.new("ShaderNodeEmission"), nt.nodes.new("ShaderNodeOutputMaterial")
        at.layer_name = "Color"
        nt.links.new(at.outputs[0], em.inputs[0])
        nt.links.new(em.outputs[0], out.inputs[0])
        me.materials.append(m)
        cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
        cam.data.type = "ORTHO"
        cam.data.ortho_scale = max(w, h)
        cam.location = (0, -20, h / 2)
        cam.rotation_euler = (math.pi / 2, 0, 0)
        sc.collection.objects.link(cam)
        sc.camera = cam
        sc.render.engine = "CYCLES"
        sc.cycles.device = "CPU"
        sc.cycles.samples = 24
        sc.cycles.max_bounces = 0
        sc.cycles.use_denoising = False
        sc.render.threads_mode = "FIXED"
        sc.render.threads = 5
        sc.render.film_transparent = True
        sc.view_settings.view_transform = "Standard"
        sc.render.resolution_x, sc.render.resolution_y = px
        sc.render.image_settings.file_format = "PNG"
        sc.render.image_settings.color_mode = "RGBA"
        f = f"{CARDS}/{name}.png"
        sc.render.filepath = f
        bpy.ops.render.render(write_still=True)
        # let the leaf colour run out under the clear parts, so far-off leaves get no dark rims
        im = bpy.data.images.load(f)
        a = np.array(im.pixels[:], dtype=np.float32).reshape(px[1], px[0], 4)
        rgb, al = a[..., :3] * a[..., 3:], a[..., 3:].copy()
        acc, wt = rgb.copy(), al.copy()
        size = 1
        for _ in range(9):
            for ax in (0, 1):
                acc = acc + np.roll(acc, size, ax) + np.roll(acc, -size, ax)
                wt = wt + np.roll(wt, size, ax) + np.roll(wt, -size, ax)
            k = np.where(wt > 1e-5, acc / np.maximum(wt, 1e-5), 0)
            miss = al < 0.02
            a[..., :3] = np.where(miss & (a[..., :3].sum(-1, keepdims=True) < 0.02), k, a[..., :3])
            acc, wt = k * (wt > 1e-5), (wt > 1e-5).astype(np.float32)
            size = min(size * 2, 64)
        im.pixels.foreach_set(a.ravel())
        im.save()
        print("CARD", name, round(float(al.mean()), 2), flush=True)
        bpy.data.objects.remove(ob)
        bpy.data.objects.remove(cam)


def mix(a, b, t):
    return [x + (y - x) * t for x, y in zip(a, b)]


GREEN, DARK, OLIVE, RUST, STRAW = (0.1, 0.17, 0.045), (0.045, 0.09, 0.03), (0.17, 0.18, 0.05), (0.26, 0.12, 0.04), (0.42, 0.32, 0.15)


def bracken():
    d = Draw()
    stem = [(0.015 * math.sin(t * 5), t * 0.98) for t in np.linspace(0, 1, 16)]
    n = 15
    for i in range(n):
        t = 0.16 + 0.82 * i / n
        c0 = V((0.015 * math.sin(t * 5), t * 0.98))
        L = 0.46 * math.sin(math.pi * min(1, (1 - t) * 1.15 + 0.03) / 2) ** 0.85 * u(0.9, 1.08)
        for sd in (-1, 1):
            an = math.pi / 2 - sd * (1.18 - 0.35 * t + u(-0.05, 0.05))
            droop = -sd * -0.12
            m = max(5, int(L / 0.022))
            brown = max(0, u(-1.2, 1.0))
            for j in range(m):
                q = j / m
                p = c0 + V((math.cos(an + droop * q), math.sin(an + droop * q))) * L * q
                l = 0.062 * (1 - q) ** 0.7 * (0.6 + L) + 0.006
                for s2 in (-1, 1):
                    col = mix(mix(GREEN, OLIVE, u(0, 1)), RUST, min(1, brown * (0.4 + q) + (0.8 if R.random() < 0.05 else 0)))
                    d.leaf(p, an + s2 * 1.2, l * u(0.85, 1.1), l * 0.19, col, 0, 0.3, 1.0, 0)
            d.line([c0, c0 + V((math.cos(an + droop), math.sin(an + droop))) * L], 0.0032, 0.001, mix(OLIVE, RUST, 0.4))
    d.line(stem, 0.008, 0.002, mix(OLIVE, RUST, 0.5))
    d.shoot("bracken", 1, 1)


def nettle():
    d = Draw()
    for k in range(5):
        x0 = -0.32 + k * 0.16 + u(-0.03, 0.03)
        H = u(0.66, 0.97)
        ln = u(-0.1, 0.1)
        P = lambda t: V((x0 + ln * t * t, H * t))
        d.line([P(t) for t in np.linspace(0, 1, 10)], 0.0055, 0.002, mix(OLIVE, RUST, 0.35))
        n = int(H / 0.085)
        for i in range(2, n + 1):
            t = i / n
            L = 0.15 * (1.12 - t * 0.75) * min(1, t * 2.4)
            for sd in (-1, 1):
                col = mix(DARK, GREEN, u(0.1, 1.0) * (0.4 + 0.6 * t))
                if R.random() < 0.12:
                    col = mix(col, STRAW, 0.6)
                d.leaf(P(t), math.pi / 2 - sd * u(1.15, 1.95), L * u(0.85, 1.15), L * u(0.2, 0.27), col, 8, 0.3, 1.0, 5, sd * u(0, 0.18))
    d.shoot("nettle")


def tallgrass():
    d = Draw()
    for i in range(150):
        x0 = R.gauss(0, 0.085)
        H = u(0.35, 0.95)
        ln = x0 * u(0.8, 2.0) + u(-0.1, 0.1)
        P = [(max(-0.49, min(0.49, x0 + ln * t ** 2)), H * (t - 0.16 * abs(ln) * t ** 3)) for t in np.linspace(0, 1, 11)]
        col = mix(mix(STRAW, OLIVE, max(0, u(-0.4, 1.0))), DARK, u(0, 0.35))
        col = [c * u(0.6, 1.05) for c in col]
        d.line(P, u(0.0025, 0.0055), 0.0006, col)
        if H > 0.72 and R.random() < 0.5:     # seed heads
            for j in range(26):
                t = 0.8 + 0.2 * j / 26
                q = V((max(-0.48, min(0.48, x0 + ln * t * t)), H * (t - 0.16 * abs(ln) * t ** 3)))
                d.leaf(q, math.pi / 2 + (-1) ** j * u(0.2, 0.7), 0.026, 0.0035, mix(STRAW, RUST, u(0, 0.5)), 0, 0.4, 1, 0)
    d.shoot("tallgrass")


def hazel():
    d = Draw()
    def twig(p, an, L, dep):
        p = V(p)
        n = 9
        pts = [p + V((math.cos(an + 0.25 * t), math.sin(an + 0.25 * t))) * L * t for t in np.linspace(0, 1, n)]
        d.line(pts, 0.007 / (dep + 1), 0.0015, (0.075, 0.055, 0.035))
        for i in range(1, n):
            sd = (-1) ** i
            a = an + sd * u(0.5, 1.2)
            if dep < 1 and i in (2, 3, 4, 5, 6):
                twig(pts[i], an + sd * u(0.5, 0.95), L * (0.78 - i * 0.07), dep + 1)
            else:
                l = u(0.09, 0.15)
                col = mix(mix(DARK, GREEN, u(0.1, 1)), R.choice((OLIVE, RUST, STRAW)), max(0, u(-0.9, 0.9)))
                d.leaf(pts[i], a, l, l * u(0.34, 0.42), col, 7, 0.45, 0.8, 5, u(-0.15, 0.15))
        d.leaf(pts[-1], an + 0.25, 0.12, 0.045, mix(GREEN, OLIVE, u(0, 1)), 7, 0.45, 0.8, 5)
    twig((0, 0), math.pi / 2 - 0.12, 0.78, 0)
    d.shoot("hazel")


def bramble():
    d = Draw()
    pts = [(0.03 * math.sin(t * 6), t * 0.97) for t in np.linspace(0, 1, 20)]
    d.line(pts, 0.009, 0.003, (0.16, 0.05, 0.045))
    for i in range(60):
        t = u(0.02, 0.95)
        s = R.choice((-1, 1))
        p = V((0.03 * math.sin(t * 6) + s * 0.007, t * 0.97))
        d.poly([p, p + V((0, 0.008)), p + V((s * 0.012, -0.003))], (0.2, 0.09, 0.06))
    for i in range(12):
        t = 0.06 + 0.92 * i / 12
        p = V((0.03 * math.sin(t * 6), t * 0.97))
        s = (-1) ** i
        a = math.pi / 2 - s * u(0.75, 1.25)
        q = p + V((math.cos(a), math.sin(a))) * u(0.08, 0.13)
        d.line([p, q], 0.003, 0.002, (0.13, 0.07, 0.04))
        aut = max(0, u(-0.8, 1.0))
        for k, da in ((0.85, -1.15), (0.85, 1.15), (1.15, 0)):
            l = u(0.12, 0.155) * k
            col = mix(mix(DARK, GREEN, u(0, 0.9)), R.choice((RUST, (0.2, 0.05, 0.03), OLIVE)), aut)
            d.leaf(q, a + da, l, l * 0.34, col, 8, 0.42, 0.9, 6, u(-0.1, 0.1))
    d.shoot("bramble")


def dock():
    d = Draw()
    col = mix(GREEN, OLIVE, 0.3)
    n = 40
    for side, li in ((1, 1.05), (-1, 0.84)):
        for i in range(n):
            a, b = i / n, (i + 1) / n
            w = lambda t: 0.0 if t < 0.12 else 0.3 * math.sin(math.pi * min(1, (t - 0.12) / 0.88)) ** 0.6 * (1 - 0.45 * t) * (1 + 0.07 * math.sin(t * 46 + side))
            g = li * (0.8 + 0.3 * a) * u(0.93, 1.07)
            c = mix([q * g for q in col], RUST, max(0, a - 0.72) * 2.2)
            d.poly([(0, a), (0, b), (side * w(b), b * 0.985), (side * w(a), a * 0.985)], c, 0.0)
    d.z = 0.01
    for i in range(12):
        t = 0.16 + 0.06 * i
        for s in (-1, 1):
            d.line([(0, t), (s * 0.09, t + 0.045), (s * 0.165 * (1 - (t - 0.45) ** 2 * 2.2), t + 0.06)], 0.004, 0.001, [c * 0.66 for c in col])
    d.line([(0, t) for t in np.linspace(0, 0.97, 9)], 0.014, 0.003, (0.24, 0.13, 0.08))
    for i in range(26):      # eaten by snails
        x, y, r = u(-0.18, 0.18), u(0.25, 0.85), u(0.004, 0.013)
        d.poly([(x + math.cos(k) * r, y + math.sin(k) * r * 1.3) for k in np.arange(0, 6.2, 0.7)], (0.2, 0.13, 0.06))
    d.shoot("dock", 1, 1, (256, 256))


# ---------------- bending them into plants ----------------
class Plant:
    def __init__(s):
        s.v, s.f, s.uv, s.m, s.mats = [], [], [], [], []

    def mat(s, n):
        if n not in s.mats:
            s.mats.append(n)
        return s.mats.index(n)

    def card(s, base, yaw, L, W, rise, bend, mat, n=4, fold=0.0, roll=0.0, crop=(0.0, 1.0)):
        """A strip that starts at angle rise (90 is straight up) and bends down along its way."""
        d = V((math.cos(yaw), 0, math.sin(yaw)))
        x = V((-d.z, 0, d.x))
        p = V(base)
        k = s.mat(mat)
        o = len(s.v)
        cols = 3 if fold else 2
        for i in range(n + 1):
            t = i / n
            a = math.radians(rise - bend * t)
            f = d * math.cos(a) + V((0, 1, 0)) * math.sin(a)
            nr = f.cross(x)
            xx = (x * math.cos(roll) + nr * math.sin(roll))
            for c in range(cols):
                q = c / (cols - 1)
                s.v.append(p + xx * (q - 0.5) * W + (nr * fold * W * (1 - abs(2 * q - 1)) if fold else V()))
            p = p + f * L / n
        for i in range(n):
            for c in range(cols - 1):
                a = o + i * cols + c
                s.f.append((a, a + 1, a + cols + 1, a + cols))
                h = crop[1] - crop[0]
                q0, q1 = c / (cols - 1), (c + 1) / (cols - 1)
                s.uv.append(((q0, crop[0] + h * i / n), (q1, crop[0] + h * i / n), (q1, crop[0] + h * (i + 1) / n), (q0, crop[0] + h * (i + 1) / n)))
                s.m.append(k)

    def tube(s, pts, r, mat, seg=6, cap=False):
        o = len(s.v)
        k = s.mat(mat)
        for i, p in enumerate(pts):
            p = V(p)
            d = (V(pts[min(i + 1, len(pts) - 1)]) - V(pts[max(i - 1, 0)])).normalized()
            x = d.cross(V((0, 1, 0)) if abs(d.y) < 0.9 else V((1, 0, 0))).normalized()
            y = d.cross(x)
            q = r[i] if isinstance(r, (list, tuple)) else r
            s.v += [p + (x * math.cos(math.tau * j / seg) + y * math.sin(math.tau * j / seg)) * q for j in range(seg)]
        for i in range(len(pts) - 1):
            for j in range(seg):
                a, b = o + i * seg + j, o + i * seg + (j + 1) % seg
                s.f.append((a, a + seg, b + seg, b))
                s.uv.append(((j / seg, i * 0.3), (j / seg, i * 0.3 + 0.3), ((j + 1) / seg, i * 0.3 + 0.3), ((j + 1) / seg, i * 0.3)))
                s.m.append(k)

    def save(s, name):
        me = bpy.data.meshes.new(name)
        me.from_pydata([(p.x, -p.z, p.y) for p in s.v], [], s.f)
        for m in s.mats:
            me.materials.append(bpy.data.materials.get(m) or bpy.data.materials.new(m))
        me.polygons.foreach_set("material_index", s.m)
        me.uv_layers.new(name="UVMap").data.foreach_set("uv", [c for f in s.uv for t in f for c in t])
        me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        bpy.ops.object.select_all(action="DESELECT")
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
        bpy.ops.export_scene.gltf(filepath=f"{MODELS}/{name}.glb", use_selection=True, export_yup=True, export_materials="EXPORT", export_animations=False)
        print("PLANT", name, sum(len(f) - 2 for f in s.f), "triangles", flush=True)
        bpy.data.objects.remove(ob)


def plants():
    p = Plant()
    for i in range(8):
        p.card((u(-0.05, 0.05), -0.02, u(-0.05, 0.05)), math.tau * i / 8 + u(-0.25, 0.25), u(0.85, 1.2), u(0.75, 0.95), u(62, 84), u(55, 105), "bracken", 5, 0.05, u(-0.2, 0.2))
    p.save("bracken")
    p = Plant()
    for i in range(7):
        p.card((u(-0.32, 0.32), -0.03, u(-0.32, 0.32)), math.pi * i / 3.5 + u(-0.3, 0.3), u(0.75, 1.1), u(0.7, 0.95), u(80, 92), u(-4, 14), "nettle", 2)
    p.save("nettle")
    p = Plant()
    for i in range(6):
        a = math.tau * i / 6 + u(-0.2, 0.2)
        p.card((math.cos(a) * 0.07, -0.03, math.sin(a) * 0.07), a, u(0.8, 1.05), 0.95, u(74, 86), u(8, 34), "tallgrass", 3)
    p.save("tallgrass")
    p = Plant()
    for i in range(6):
        a = math.tau * i / 6 + u(-0.3, 0.3)
        H = u(1.3, 2.2)
        q = [V((math.cos(a) * H * 0.42 * t ** 1.5, H * t - 0.1, math.sin(a) * H * 0.42 * t ** 1.5)) for t in (0, 0.3, 0.6, 0.85, 1.0)]
        p.tube(q, [0.02, 0.017, 0.012, 0.008, 0.004], "bark", 5)
        for k in range(6):
            t = 0.35 + 0.13 * k
            at = V((math.cos(a) * H * 0.42 * t ** 1.5, H * t - 0.1, math.sin(a) * H * 0.42 * t ** 1.5))
            p.card(at, a + k * 2.4 + u(-0.4, 0.4), u(0.55, 0.85), u(0.6, 0.85), u(10, 50), u(10, 45), "hazel", 2, 0.0, u(-0.5, 0.5))
    p.save("hazel")
    p = Plant()
    for i in range(10):
        a = math.tau * i / 10 + u(-0.3, 0.3)
        p.card((u(-0.25, 0.25), -0.03, u(-0.25, 0.25)), a, u(1.1, 1.8), u(0.42, 0.55), u(48, 78), u(95, 140), "bramble", 6, 0.04, u(-0.3, 0.3))
    p.save("bramble")
    p = Plant()
    for i in range(9):
        p.card((0, -0.01, 0), i * 2.4 + u(-0.2, 0.2), u(0.22, 0.42), u(0.2, 0.3), u(30, 70), u(30, 80), "dock", 3, 0.09)
    p.save("dock")
    p = Plant()      # fallen branch
    q = [V((-1.1 + 2.2 * t, 0.04 + 0.1 * math.sin(t * 5), 0.18 * math.sin(t * 7))) for t in np.linspace(0, 1, 9)]
    p.tube(q, [0.045, 0.042, 0.038, 0.034, 0.03, 0.024, 0.018, 0.012, 0.004], "bark", 7)
    for i in (2, 3, 4, 5, 6, 7):
        d = V((u(0.3, 0.8), u(0.1, 0.6), R.choice((-1, 1)) * u(0.4, 0.9))) * u(0.4, 0.8)
        p.tube([q[i], q[i] + d * 0.5 + V((0, 0.03, 0)), q[i] + d], [0.017, 0.011, 0.003], "bark", 5)
        p.tube([q[i] + d * 0.5 + V((0, 0.03, 0)), q[i] + d * 0.7 + V((u(-0.1, 0.1), 0.1, u(-0.15, 0.15)))], [0.008, 0.002], "bark", 4)
    p.save("branch")
    p = Plant()      # toadstools
    for i in range(9):
        x, z, h = R.gauss(0, 0.13), R.gauss(0, 0.13), u(0.05, 0.13)
        r = h * u(0.35, 0.55)
        p.tube([(x, -0.02, z), (x + 0.004, h * 0.6, z), (x + 0.008, h, z)], [r * 0.24, r * 0.2, r * 0.18], "cut", 6)
        p.tube([(x + 0.008, h * 0.86, z), (x + 0.008, h * 0.88, z), (x + 0.008, h * 1.05, z), (x + 0.008, h * 1.17, z), (x + 0.008, h * 1.2, z)], [r * 0.3, r, r * 0.82, r * 0.4, 0.001], "cut", 9)
    p.save("toadstool")


for ob in list(bpy.data.objects):      # the start-up cube would stand in the picture
    bpy.data.objects.remove(ob)
for f in (bracken, nettle, tallgrass, hazel, bramble, dock):
    f()
plants()
print("PLANTS DONE", flush=True)
