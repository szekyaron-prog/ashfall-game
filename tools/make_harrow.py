"""Models of the Harrow Wood and Dunmarrow's ranch: the castle ruin, windmill, hunter's shack, bandit camp, stable, two more houses,
and the flowers, ivy and wheat. Built with the parts of make_village.py and make_plants.py next to this file.
blender --background --factory-startup --python make_harrow.py -- VILLAGE_MODEL_DIR CARD_DIR PLANT_MODEL_DIR [names...]"""
import sys, os

_a = sys.argv[sys.argv.index("--") + 1:]
VIL, CARD, PLANT, WANT = _a[0], _a[1], _a[2], _a[3:]
_here = os.path.dirname(os.path.abspath(__file__))
_keep = sys.argv
sys.argv = ["x", "--", VIL, "nothing"]
exec(compile(open(f"{_here}/make_village.py", encoding="utf-8").read(), "make_village", "exec"))
sys.argv = _keep


# ---------------- old walls ----------------
def rstone(m, c, x, n, w, h, d, tint=None):
    """A big worn block, fewer corners than the village's stones."""
    c, x, n = V(c), V(x), V(n)
    seg = 6
    rings = []
    j = [u(0.88, 1.06) for _ in range(seg)]
    ph = u(-0.15, 0.15)
    for dep, k in ((-0.1, 1.0), (d * 0.6, 1.0), (d, 0.7)):
        r = []
        for i in range(seg):
            a = math.tau * (i + 0.5) / seg + ph
            q = 1.0 / max(abs(math.cos(a)) * 1.08, abs(math.sin(a)) * 1.08) ** 0.75
            r.append(c + n * (dep + u(-0.012, 0.012)) + x * math.cos(a) * q * w / 2 * k * j[i] + UP * math.sin(a) * q * h / 2 * k * j[i])
        rings.append(r)
    g = tint or u(0.5, 1.15)
    wm = u(0, 1)
    m.sweep(rings, "stone", None, (g, g * (1 - 0.06 * wm), g * (1 - 0.17 * wm)), (False, True), (1.3, 1.3))


def arch(c, w, spring, low=0.0, point=1.0):
    """An opening: from low up to spring, and a (pointed) arch on it."""
    def f(a, y):
        k = abs(a - c) / (w / 2)
        return k < 1 and low < y < spring + (w / 2) * point * math.sqrt(max(0.0, 1 - k ** 1.7))
    f.c, f.w, f.spring, f.low, f.point = c, w, spring, low, point
    return f


def ruin_wall(m, a, b, thick, top, holes=(), y0=-0.7, big=1.0, ivy=0.0, inner=True):
    """A thick wall from a to b (x, z). top(s): how high it still stands s metres along."""
    a, b = V((a[0], 0, a[1])), V((b[0], 0, b[1]))
    dx = b - a
    L = dx.length
    dx /= L
    n = UP.cross(dx)
    hit = lambda s, y, g=0.0: any(h(s + g, y) or h(s - g, y) for h in holes)
    y = y0
    peak = max(top(L * i / 60) for i in range(61))
    while y < peak:
        t = u(0.27, 0.44) * big
        for side in ((1, -1) if inner else (1,)):
            s = -u(0, 0.2)
            while s < L:
                w = u(0.36, 0.8) * big
                c = s + w / 2
                if y + t * 0.6 < top(max(0, min(L, c))) and not hit(c, y + t / 2, w * 0.3):
                    rstone(m, a + dx * c + n * side * (thick / 2 - 0.05) + UP * (y + t / 2), dx * side, n * side, w * 0.99, t * 0.99, u(0.06, 0.15) * (1.5 if R.random() < 0.08 else 1))
                s += w
        # the fill behind the faces
        run = None
        q = 0.0
        while q <= L + 0.26:
            on = q < L and y + t * 0.7 < top(min(q, L)) and not hit(q, y + t / 2, 0.08)
            if on and run is None:
                run = q
            if not on and run is not None:
                e = min(q, L)
                m.board(a + dx * run + UP * (y + t / 2), a + dx * e + UP * (y + t / 2), t * 1.02, thick * 0.93, n, "stone", u(0.3, 0.5), twist=0)
                run = None
            q += 0.25
        y += t
    s = 0.2         # loose stones along the broken top
    while s < L:
        h = top(s)
        if not hit(s, h - 0.25) and h > y0 + 0.5:
            for k in (-0.28, 0.28):
                m.blob(a + dx * (s + u(-0.1, 0.1)) + n * k * thick + UP * (h + u(-0.14, 0.02)), (u(0.2, 0.36), u(0.12, 0.2), u(0.18, 0.3)), "stone", u(0.55, 1.05), 7, 0.16, 0.7, 1.3)
        s += u(0.4, 0.7)
    for h in holes:      # dressed stones round the openings
        k = 11 if h.w > 1.3 else 8
        pts = []
        if h.spring < peak:
            for i in range(k + 1):
                an = math.pi * i / k
                x = -math.cos(an)
                pts.append((h.c + x * h.w / 2, h.spring + (h.w / 2) * h.point * math.sqrt(max(0.0, 1 - abs(x) ** 1.7))))
            for i in range(k):
                p, q = pts[i], pts[i + 1]
                c = ((p[0] + q[0]) / 2, (p[1] + q[1]) / 2)
                if c[1] < top(max(0, min(L, c[0]))) + 0.1:
                    d = V((c[0] - h.c, c[1] - h.spring + 0.3)).normalized() * 0.13
                    m.board(a + dx * (p[0] + d.x) + UP * (p[1] + d.y), a + dx * (q[0] + d.x) + UP * (q[1] + d.y), 0.3, thick + 0.2, n, "stone", u(0.75, 1.2), twist=0)
        for e in (-1, 1):
            y = max(h.low, y0)
            while y < h.spring:
                t = min(u(0.3, 0.45), h.spring - y + 0.05)
                m.box(a + dx * (h.c + e * (h.w / 2 + 0.12)) + UP * (y + t / 2), (0.32 if abs(dx.x) > 0.5 else thick + 0.18, t * 0.97, thick + 0.18 if abs(dx.x) > 0.5 else 0.32), "stone", u(0.7, 1.15))
                y += t
        if h.low > 0:
            m.board(a + dx * (h.c - h.w / 2 - 0.25) + UP * (h.low - 0.06), a + dx * (h.c + h.w / 2 + 0.25) + UP * (h.low - 0.06), 0.18, thick + 0.3, n, "stone", 0.95, twist=0)
    if ivy > 0:
        creepers(m, a, dx, n, L, thick, top, hit, ivy)


def creepers(m, a, dx, n, L, thick, top, hit, much):
    """Ivy in curtains that hang from the broken tops and thin out below."""
    ph = [u(0, 6.28) for _ in range(3)]
    for side in (1, -1):
        for _ in range(int(L * 13 * much)):
            s = u(0, L)
            k = math.sin(s * 0.9 + ph[0] + side) + 0.6 * math.sin(s * 2.3 + ph[1]) + 0.3
            if k < u(-0.2, 1.2):
                continue
            h = top(s)
            y = h + 0.15 - abs(R.gauss(0, 0.42)) * h * min(1.0, 0.5 + 0.4 * k)
            if y < 0.2 or hit(s, y - 0.3, 0.2):
                continue
            leaf_card(m, a + dx * s + n * side * (thick / 2 + 0.1 + u(0, 0.1)) + UP * y, n * side, u(0.55, 1.0))
    for _ in range(int(L * 4 * much)):
        s = u(0, L)
        if not hit(s, top(s) - 0.2):
            leaf_card(m, a + dx * s + UP * (top(s) + 0.12) + n * u(-0.3, 0.3) * thick, UP + n * u(-0.5, 0.5), u(0.5, 0.9))


def leaf_card(m, at, n, size):
    n = V(n).normalized()
    d = (V((0, -1, 0)) + V((u(-0.5, 0.5), u(-0.1, 0.1), u(-0.5, 0.5)))).normalized() if abs(n.y) < 0.8 else V((u(-1, 1), 0, u(-1, 1))).normalized()
    x = d.cross(n).normalized() * size / 2
    out = d.cross(x).normalized()
    out = out if out.dot(n) > 0 else -out
    p = [at - x, at + x, at + x + d * size * 0.5 + out * 0.13, at - x + d * size * 0.5 + out * 0.13, at + x * 0.9 + d * size + out * 0.03, at - x * 0.9 + d * size + out * 0.03]
    m.add(p, [(0, 1, 2, 3), (3, 2, 4, 5)], [((0, 0), (1, 0), (1, 0.5), (0, 0.5)), ((0, 0.5), (1, 0.5), (1, 1), (0, 1))], "ivy")


def ragged(base, amp, seed, *slopes):
    """A broken wall top. slopes: (from, to, height) stretches that stand otherwise."""
    r = random.Random(seed)
    k = [(r.uniform(0.5, 3.5), r.uniform(0, 6.3), r.uniform(0.3, 1.0)) for _ in range(5)]
    def f(s):
        h = base
        for x0, x1, hh in slopes:
            e = max(0.0, min(1.0, 0.5 + min(s - x0, x1 - s) / 1.4))
            h = h + (hh - h) * e
        q = h + amp * sum(math.sin(s * a + b) * c for a, b, c in k) / 2.4
        return round(q / 0.33) * 0.33
    return f


def ruin_gate():
    """The south wall with the gateway, and what is left of the east wall."""
    R.seed(71)
    m = Mesh()
    ruin_wall(m, (-16, 13), (16, 13), 1.3, ragged(3.6, 0.8, 3, (12.5, 19.5, 5.4), (3.0, 7.5, 0.3), (24, 28, 1.6)), [arch(16, 3.0, 2.3)], ivy=1.0)
    for x in (-2.7, 2.7):          # buttresses at the gate
        for i in range(9):
            w = 0.95 - i * 0.05
            m.box((x + u(-0.03, 0.03), -0.5 + i * 0.46, 13.75 - i * 0.04), (w, 0.45, 0.9 - i * 0.05), "stone", u(0.6, 1.1), (0, u(-0.05, 0.05), 0))
    for i in range(7):             # what is left of the grille
        x = -1.2 + i * 0.4
        m.board((x, 3.6, 13), (x + u(-0.03, 0.03), u(2.5, 3.0), 13), 0.07, 0.07, (0, 0, 1), "iron", 0.8)
    m.board((-1.4, 3.05, 13), (1.4, 3.1, 13), 0.08, 0.05, (0, 0, 1), "iron", 0.8)
    m.save("r_gate")


def ruin_east():
    R.seed(72)
    m = Mesh()
    ruin_wall(m, (16, 13), (16, -4), 1.3, ragged(2.9, 1.1, 5, (6.0, 9.5, 1.0)), [arch(12.5, 1.1, 1.7, 0.9)], ivy=0.8)
    ruin_wall(m, (-16, -13), (-9, -13), 1.2, ragged(2.4, 0.9, 6), ivy=0.8)
    ruin_wall(m, (5.4, -13), (8.0, -13), 1.2, ragged(3.2, 0.7, 8), ivy=0.8)
    m.save("r_east")


def ruin_stairs():
    """The west wall, a stair up to what is left of its walk, and two arches under it."""
    R.seed(73)
    m = Mesh()
    ruin_wall(m, (-16, -13), (-16, 13), 1.2, ragged(3.7, 0.35, 9, (0, 4.2, 1.6), (18.5, 26, 1.9)), ivy=0.8)
    # the walk stands on arches: x from -15.4 to -13.2, z from -8 to 0
    ruin_wall(m, (-13.4, 0.2), (-13.4, -8.2), 0.5, lambda s: 3.12, [arch(2.2, 2.3, 1.2), arch(6.0, 2.3, 1.2)], ivy=0.3)
    ruin_wall(m, (-15.4, -8.1), (-13.4, -8.1), 0.5, lambda s: 3.12)
    z = -8.2
    while z < 0.0:
        w = u(0.5, 0.8)
        x = -15.5
        while x < -13.0:
            q = u(0.5, 0.9)
            m.box((x + q / 2, 3.17, z + w / 2), (q * 0.97, 0.2, w * 0.97), "stone", u(0.7, 1.2), (u(-0.02, 0.02), u(-0.04, 0.04), u(-0.02, 0.02)))
            x += q
        z += w
    n = 15
    for i in range(n):             # steps from z 7.5 up to z 0
        y = 3.27 * (n - i) / n
        z0 = 0.5 * i
        for k in range(3):
            m.box((-15.0 + k * 0.72, y - 0.13, z0 + 0.27), (0.75, 0.26, 0.6), "stone", u(0.65, 1.15), (u(-0.02, 0.02), u(-0.05, 0.05), u(-0.03, 0.03)))
        m.box((-14.3, y / 2 - 0.45, z0 + 0.25), (2.0, y + 0.4, 0.52), "stone", 0.45)
        t = 0.2
        while t < y - 0.1:         # the open side
            rstone(m, V((-13.28, t, z0 + 0.25)), V((0, 0, -1)), V((1, 0, 0)), 0.52, 0.36, 0.1)
            t += 0.35
        if i % 2 == 0:             # what stands of the side wall
            m.blob((-13.2, y + 0.14, z0 + 0.3), (0.2, u(0.15, 0.36), 0.27), "stone", u(0.7, 1.1), 7, 0.12, 0.6)
    m.save("r_stairs")


def ruin_hall():
    """The great hall: a gable with a tall window in the north, broken sides, open to the south."""
    R.seed(74)
    m = Mesh()
    gable = lambda s: min(8.6, 5.2 + 3.6 * (1 - abs(s - 7) / 7) + 0.25 * math.sin(s * 3.1)) if s < 9.5 else 5.6 - 0.5 * (s - 9.5) + 0.3 * math.sin(s * 4)
    ruin_wall(m, (-9, -13), (5, -13), 1.1, gable, [arch(7, 3.0, 3.6, 1.5, 1.35), arch(2.6, 1.0, 2.4, 1.3, 1.4), arch(11.4, 1.0, 2.4, 1.3, 1.4)], ivy=1.0)
    for x in (-1.5, -0.5):                     # stone bars in the tall window
        m.log((x - 1.0 + 0.0, 1.45, -13), (x - 1.0, 4.4, -13), 0.09, "stone", None, 1.0, 8)
        for e in (-1, 1):
            q = [V((x - 1.0 + e * 0.5 * math.sin(t * 1.35), 4.3 + 0.95 * math.sin(t * 1.5), -13)) for t in (0, 0.25, 0.5, 0.75, 1)]
            for a, b in zip(q, q[1:]):
                m.log(a, b, 0.07, "stone", None, 1.0, 7)
    ruin_wall(m, (5, -13), (5, -2.4), 1.0, ragged(4.4, 0.6, 12, (6.6, 10.6, 2.2)), [arch(3.0, 1.2, 2.3, 1.2, 1.5), arch(6.2, 1.2, 2.3, 1.2, 1.5)], ivy=1.0)
    ruin_wall(m, (-9, -13), (-9, -2.4), 1.0, ragged(2.7, 0.9, 13, (8.6, 11, 0.8)), [arch(6.6, 1.7, 2.0)], ivy=0.9)
    for z in (-5.2, -8.8):                     # stumps of the pillars
        for x in (-5.4, 1.4):
            h = u(0.7, 2.7)
            m.turned((x, -0.3, z), [(0, 0.52), (0.5, 0.52), (0.55, 0.38), (h, 0.36), (h + 0.05, 0.3)], "stone", 10, u(0.75, 1.0))
    for _ in range(330):                       # flags of the floor, between them grass
        x, z = u(-8.3, 4.3), u(-12.3, -1.0)
        if R.random() < 0.75:
            m.box((x, u(-0.05, 0.0), z), (u(0.5, 0.95), 0.12, u(0.45, 0.8)), "stone", u(0.5, 1.0), (u(-0.02, 0.02), R.choice((0, 0.03, -0.04)), u(-0.02, 0.02)))
    # the lord's seat under the window
    m.box((-2, 0.12, -11.4), (4.4, 0.3, 1.9), "stone", 0.8)
    m.box((-2, 0.62, -11.6), (1.0, 0.7, 0.8), "stone", 1.0)
    m.box((-2, 1.3, -11.95), (1.0, 1.5, 0.2), "stone", 0.95, (-0.05, 0, 0.03))
    for s in (-0.5, 0.5):
        m.box((-2 + s, 1.05, -11.6), (0.18, 0.3, 0.75), "stone", 1.0)
    m.save("r_hall")


def ruin_tower():
    """Square, with battlements and little roofs on its corners. One can go in from the south."""
    R.seed(75)
    m = Mesh()
    cx, cz, h = 11.5, -8.5, 3.7
    H = 11.4
    top = lambda s: H + 0.22 * math.sin(s * 2)
    c = [(cx - h, cz + h), (cx + h, cz + h), (cx + h, cz - h), (cx - h, cz - h)]
    hol = [[arch(h, 1.7, 1.9, -1, 1.2), arch(h, 1.3, 7.4, 5.9, 1.4)], [arch(h, 1.3, 7.4, 5.9, 1.4), arch(h, 0.35, 3.2, 2.2)], [arch(h, 1.3, 7.4, 5.9, 1.4)], [arch(h, 1.3, 7.4, 5.9, 1.4), arch(h, 0.35, 3.2, 2.2)]]
    broke = lambda s: H - 3.2 * max(0.0, 1 - abs(s - 6.0) / 2.4) + 0.2 * math.sin(s * 3)
    for i in range(4):
        ruin_wall(m, c[i], c[(i + 1) % 4], 1.0, broke if i == 1 else top, hol[i], ivy=0.55 if i in (0, 3) else 0.3)
    for i in range(4):                         # corbels, a ledge and merlons
        a, b = V((c[i][0], 0, c[i][1])), V((c[(i + 1) % 4][0], 0, c[(i + 1) % 4][1]))
        d = (b - a).normalized()
        n = UP.cross(d)
        for k in range(12):
            s = 0.4 + k * 0.6
            if i == 1 and 3.6 < s < 8:
                continue
            p = a + d * s + n * 0.62
            m.box(p + UP * (H - 0.75), (0.26, 0.5, 0.26), "stone", u(0.7, 1.1))
            m.box(p + UP * (H - 0.32) + n * 0.06, (0.62 if abs(d.x) > 0.5 else 0.42, 0.3, 0.42 if abs(d.x) > 0.5 else 0.62), "stone", u(0.7, 1.1))
            if k % 2 == 0 or R.random() < 0.15:
                m.box(p + UP * (H + 0.4) - n * 0.1, (0.62 if abs(d.x) > 0.5 else 0.4, u(0.75, 1.15), 0.4 if abs(d.x) > 0.5 else 0.62), "stone", u(0.7, 1.1))
    for i, (x, z) in enumerate(c):             # corner turrets
        if i == 2:
            continue
        x += 0.35 * (1 if x > cx else -1)
        z += 0.35 * (1 if z > cz else -1)
        for row in range(9):
            y = H - 1.5 + row * 0.33
            r = 0.72 * min(1.0, 0.35 + row * 0.28)
            for k in range(9):
                an = math.tau * (k + 0.5 * (row % 2)) / 9
                if row in (6, 7) and k % 3 == 0:
                    continue
                m.box((x + math.cos(an) * r, y, z + math.sin(an) * r), (0.24, 0.32, 0.54 * min(1.0, 0.45 + row * 0.2)), "stone", u(0.65, 1.1), (0, -an, 0))
        for row in range(8 if i != 1 else 4):
            y = H + 1.4 + row * 0.3
            r = 0.82 * (1 - row / 8.3)
            m.turned((x, y, z), [(0, r + 0.05), (0.08, r + 0.05), (0.3, max(0.05, r - 0.1))], "stone", 10, u(0.6, 0.9))
        if i != 1:
            m.turned((x, H + 3.75, z), [(0, 0.05), (0.12, 0.1), (0.24, 0.07), (0.34, 0.01)], "stone", 8, 0.9)
    for y in (4.7,):                           # burnt ends of the upper floor
        for k in range(5):
            z = cz - 2.6 + k * 1.3
            m.log((cx - 3.3, y, z), (cx - 3.3 + u(0.5, 2.6), y - u(0, 0.35), z), 0.13, "timber", None, 0.25, 8, 0.07, 0.15)
    m.log((cx + 2.6, 0.1, cz - 2.4), (cx - 1.0, 3.6, cz - 1.2), 0.15, "timber", None, 0.3, 8)
    for _ in range(40):
        x, z = cx + R.gauss(1.3, 0.9), cz + R.gauss(-1.4, 0.8)
        if abs(x - cx) < 2.8 and abs(z - cz) < 2.8:
            m.blob((x, u(0, 0.35), z), (u(0.15, 0.4), u(0.12, 0.25), u(0.15, 0.35)), "stone", u(0.5, 0.9), 7, 0.15, 0.7)
    m.save("r_tower")


def rubble():
    R.seed(76)
    m = Mesh()
    for _ in range(26):
        q = abs(R.gauss(0, 0.8))
        an = u(0, 6.28)
        m.box((math.cos(an) * q, max(0.0, 0.42 - q * 0.36) + u(-0.05, 0.05), math.sin(an) * q), (u(0.35, 0.75), u(0.22, 0.4), u(0.3, 0.55)), "stone", u(0.55, 1.1), (u(-0.5, 0.5), u(0, 6), u(-0.5, 0.5)))
    for _ in range(10):
        leaf_card(m, V((u(-0.9, 0.9), u(0.25, 0.5), u(-0.9, 0.9))), V((u(-0.4, 0.4), 1, u(-0.4, 0.4))), u(0.5, 0.8))
    m.save("r_rubble")


# ---------------- windmill ----------------
def windmill():
    R.seed(81)
    m = Mesh()
    H = 7.0
    rad = lambda y: 2.9 - 0.85 * max(0, y) / H
    y = -0.7
    while y < H:
        t = u(0.24, 0.34)
        r = rad(y)
        an = u(0, 1)
        end = an + math.tau
        while an < end - 0.03:
            w = min(u(0.32, 0.66), (end - an) * r)
            c = an + w / r / 2
            p = V((math.sin(c), 0, math.cos(c)))
            door_ = p.z > 0 and abs(p.x * r) < 0.62 and y < 1.95
            win = p.z > 0 and abs(p.x * r) < 0.3 and 3.9 < y < 4.5
            if not door_ and not win:
                rstone(m, p * (r - 0.03) + UP * (y + t / 2), V((p.z, 0, -p.x)), p, w * 1.02, t * 1.02, u(0.06, 0.12))
            an += w / r
        y += t
    m.turned((0, -0.6, 0), [(0, 2.88), (0.6, 2.86), (H + 0.6, 2.02)], "mortar", 22, 0.7)
    door(m, (0, 0.1, 2.93), (1, 0, 0), (0, 0, 1), 1.1, 1.85, True)
    window(m, (0, 4.25, 2.5), (1, 0, 0), (0, 0, 1), 0.44, 0.44)
    # the cap
    for row in range(11):
        k = row / 11
        r = 2.55 * (1 - k) + 0.12
        n_ = max(6, int(math.tau * r / 0.24))
        for i in range(n_):
            an = math.tau * (i + 0.5 * (row % 2)) / n_
            p = V((math.sin(an), 0, math.cos(an)))
            dn = (p * 2.55 - UP * 2.3).normalized()
            shingle(m, p * (r - 0.1) + UP * (H + 2.35 * k + 0.12), dn, (p * 2.3 + UP * 2.55).normalized(), 0.25, 0.5, 0.028, u(0.5, 1.1))
    m.turned((0, H - 0.05, 0), [(0, 2.25), (0.1, 2.4), (2.35, 0.06)], "timber", 18, 0.35)
    m.turned((0, H + 2.3, 0), [(0, 0.14), (0.3, 0.09), (0.5, 0.02)], "timber", 8, 0.6)
    m.box((0, H + 0.62, 1.8), (1.0, 0.95, 1.5), "timber", 0.55)
    m.log((0, H + 0.62, 1.0), (0, H + 0.62, 3.05), 0.17, "timber", "endgrain", 0.7, 10)
    sack(m, (1.5, 0, 3.0))
    sack(m, (1.95, 0, 2.7), 0.9, True)
    millstone = [(0, 0.62), (0.03, 0.66), (0.2, 0.66), (0.23, 0.62)]
    m.turned((-1.75, 0.55, 2.75), millstone, "stone", 18, 0.85, axis=(-0.45, 0.25, 0.86))
    m.save("h_windmill")
    m = Mesh()                                 # the sails, round their hub; they turn on z
    m.turned((0, 0, -0.2), [(0, 0.26), (0.4, 0.26), (0.5, 0.14)], "timber", 12, 0.6, axis=(0, 0, 1))
    for k in range(4):
        m.xf = Matrix.Rotation(math.pi / 2 * k + 0.35, 4, "Z")
        L = 5.0 if k != 2 else 3.3
        m.log((0, 0, 0), (0, L, 0.02), 0.1, "timber", "endgrain", 0.8, 8, 0.05)
        for i in range(int((L - 0.9) / 0.42)):
            y = 1.0 + i * 0.42
            m.board((-0.12, y, 0.05), (0.95 * u(0.9, 1.05), y + u(-0.03, 0.03), 0.05 - 0.12), 0.05, 0.03, (0, 0, 1), tint=u(0.6, 1.0))
        for x in (0.45, 0.92):
            m.board((x, 0.95, 0.05 - 0.12 * x), (x, L - 0.15, 0.05 - 0.12 * x), 0.05, 0.03, (0, 0, 1), tint=0.75)
        if k != 2:                             # torn cloth
            n_ = 8
            y0, y1 = 1.0, L - 0.3
            pts, fs, uv = [], [], []
            for i in range(n_ + 1):
                y = y0 + (y1 - y0) * i / n_
                w = 0.92 - (0.0 if R.random() < 0.6 else u(0.15, 0.6))
                pts += [(0.05, y, 0.1), (0.05 + w, y, 0.12 - 0.12 * w)]
            for i in range(n_):
                if (i + k * 3) % 7 == 5:
                    continue
                a = i * 2
                fs.append((a, a + 1, a + 3, a + 2))
                uv.append(((0, i * 0.25), (0.5, i * 0.25), (0.5, i * 0.25 + 0.25), (0, i * 0.25 + 0.25)))
            m.add(pts, fs, uv, "canvas", 1.0)
    m.xf = Matrix.Identity(4)
    m.save("h_sails", ground=False)


# ---------------- the hunter's shack ----------------
def shack():
    R.seed(82)
    m = Mesh()
    w, d, t = 5.6, 4.4, 2.0
    z = d / 2
    b = 0.16
    for p, dx, L, n in (((-w / 2 - 0.1, 0, z + 0.06), (1, 0, 0), w + 0.2, (0, 0, 1)), ((w / 2 + 0.1, 0, -z - 0.06), (-1, 0, 0), w + 0.2, (0, 0, -1)), ((-w / 2 - 0.06, 0, -z - 0.1), (0, 0, 1), d + 0.2, (-1, 0, 0)), ((w / 2 + 0.06, 0, z + 0.1), (0, 0, -1), d + 0.2, (1, 0, 0))):
        stone_wall(m, V(p) - UP * 0.45, dx, L, n, 0, 0.55, [(w / 2 - 0.55, w / 2 + 0.75, 0, 3)] if n[2] == 1 else [], 1.1, 0.1)
    hol = {0: [(w / 2 - 0.5, w / 2 + 0.5, 0, 1.98), (w / 2 - 2.05, w / 2 - 1.5, 1.05, 1.55)], 3: [(d / 2 - 0.3, d / 2 + 0.3, 1.05, 1.55)]}
    walls(m, "log", w, d, b, t, hol, r=0.12)
    a = -w / 2 + 0.06
    while a < w / 2 - 0.05:                    # floor
        q = u(0.18, 0.3)
        m.board((a + q / 2, b - 0.02, -z + 0.05), (a + q / 2, b - 0.02, z + 0.02), q - 0.008, 0.05, UP, tint=u(0.45, 0.8), bow=0.0)
        a += q
    gables(m, w, d, b + t, 1.5, False)
    roof(m, w, d, b + t, 1.5, 0.5, 0.5, False, [(-1, 1.2, 1.9, 0.7, 1.2)], sag=0.16)
    for s in (-0.6, 0.6):                      # door frame, and the door standing open
        m.board((s, 0.05, z + 0.02), (s, b + 1.95, z + 0.02), 0.16, 0.3, (0, 0, 1), tint=0.7)
    m.board((-0.85, b + 1.95, z + 0.02), (0.85, b + 1.95, z + 0.02), 0.18, 0.3, (0, 0, 1), tint=0.7)
    m.xf = Matrix.Translation(V((0.55, b, z + 0.2))) @ Matrix.Rotation(-0.55, 4, "Y")
    door(m, (0.55, 0.02, 0), (1, 0, 0), (0, 0, 1), 0.95, 1.8, False)
    m.xf = Matrix.Identity(4)
    m.stone((0, 0.02, z + 0.65), (1, 0, 0), (0, 0, -1), UP, 1.4, 0.8, 0.12, 0.9)
    for s in ((-1.78, 1.3, z - 0.03, (1, 0, 0), (0, 0, 1)), (w / 2 - 0.03, 1.3, 0, (0, 0, -1), (1, 0, 0))):
        at, dx, n = V(s[:3]), V(s[3]), V(s[4])
        for e in (-1, 1):
            m.board(at + dx * e * 0.31 - UP * 0.32, at + dx * e * 0.31 + UP * 0.32, 0.1, 0.3, n, tint=0.7)
            m.board(at - dx * 0.4 + UP * e * 0.29, at + dx * 0.4 + UP * e * 0.29, 0.1, 0.3, n, tint=0.7)
        m.board(at - UP * 0.27, at + UP * 0.27, 0.035, 0.035, n, tint=0.6)
        m.board(at - dx * 0.29, at + dx * 0.29, 0.035, 0.035, n, tint=0.6)
    # hearth in the west wall
    x = -w / 2 + 0.42
    for e in (-1, 1):
        stone_wall(m, (x + 0.38, 0, e * 0.62 - 0.17), (0, 0, 1), 0.34, (1, 0, 0), b, 1.15, [], 0.9, 0.08)
        m.box((x - 0.02, b + 0.55, e * 0.62), (0.72, 1.15, 0.34), "mortar", 0.7)
    m.box((x, b + 1.25, 0), (0.95, 0.2, 1.75), "stone", 0.9)
    m.box((x - 0.35, b + 0.6, 0), (0.12, 1.2, 1.0), "mortar", 0.2)
    m.box((x - 0.1, b + 1.6, 0), (0.6, 0.6, 1.1), "mortar", 0.6)
    chimney(m, x - 0.1, 0, b + 1.4, b + t + 1.95, 0.7)
    for i in range(6):
        m.log((x + 0.1 + u(-0.1, 0.1), b + 0.06, -0.3 + i * 0.1), (x - 0.1 + u(-0.1, 0.1), b + 0.14 + 0.05 * (i % 2), -0.15 + i * 0.08), 0.045, "timber", "endgrain", 0.25, 7)
    # bed along the back wall
    m.box((1.65, b + 0.22, -z + 0.62), (1.95, 0.1, 0.9), "timber", 0.6)
    for sx in (0.75, 2.55):
        for sz in (0.2, 1.04):
            m.box((sx, b + 0.25, -z + sz), (0.1, 0.5, 0.1), "timber", 0.7)
    m.blob((1.65, b + 0.34, -z + 0.62), (0.95, 0.11, 0.42), "straw", 0.6, 12, 0.05, 0.4)
    m.blob((1.45, b + 0.42, -z + 0.62), (0.72, 0.09, 0.45), "canvas", 1.0, 12, 0.07, 0.4)
    # table and stool by the window
    m.board((-0.35 - 1.0, b + 0.74, -z + 0.55), (0.2, b + 0.74, -z + 0.55), 0.62, 0.05, UP, tint=0.85)
    for sx in (-1.25, 0.1):
        for sz in (0.32, 0.78):
            m.log((sx, b, -z + sz), (sx, b + 0.73, -z + sz), 0.035, seg=7)
    m.turned((-0.6, b, -z + 1.3), [(0.4, 0.17), (0.45, 0.17)], "timber", 10, 0.9)
    for i in range(3):
        an = i * 2.1
        m.log((-0.6 + 0.1 * math.cos(an), b + 0.41, -z + 1.3 + 0.1 * math.sin(an)), (-0.6 + 0.17 * math.cos(an), b, -z + 1.3 + 0.17 * math.sin(an)), 0.018, seg=6)
    m.turned((-0.95, b + 0.77, -z + 0.5), [(0, 0.05), (0.03, 0.09), (0.07, 0.11)], "root", 12, 0.6)
    m.turned((0.0, b + 0.77, -z + 0.45), [(0, 0.028), (0.11, 0.024)], "bone", 8, 1.0)
    # shelf with jars, herbs and snares under the beams
    m.board((0.6, b + 1.45, -z + 0.22), (2.5, b + 1.45, -z + 0.22), 0.24, 0.035, UP, tint=0.7)
    for i in range(7):
        m.turned((0.75 + i * 0.26, b + 1.47, -z + 0.22), [(0, 0.06), (0.09, 0.075), (0.14, 0.05), (0.17, 0.055)], R.choice(("root", "mortar", "timber")), 9, u(0.6, 1.1))
    for i in range(6):
        herbs(m, (-1.5 + i * 0.7, b + t + 0.15, u(-0.8, 0.9)), u(0.25, 0.4), 16)
    for x in (-2, 0, 2):
        m.log((x, b + t, -z), (x, b + t, z), 0.08, seg=8, tint=0.6)
    # antlers over the door
    for e in (-1, 1):
        c = V((e * 0.06, b + 2.12, z + 0.32))
        pts = [c, c + V((e * 0.2, 0.1, 0.1)), c + V((e * 0.36, 0.32, 0.12)), c + V((e * 0.36, 0.6, 0.06))]
        for p, q, r_ in zip(pts, pts[1:], (0.022, 0.018, 0.013)):
            m.log(p, q, r_, "bone", None, 0.8, 6)
        for p, q in ((pts[1], (e * 0.02, 0.2, 0.12)), (pts[2], (e * 0.2, 0.14, 0.1)), (pts[2], (-e * 0.08, 0.2, 0.08))):
            m.log(p, p + V(q), 0.012, "bone", None, 0.8, 5, 0.004)
    m.blob((0, b + 2.1, z + 0.28), (0.07, 0.1, 0.06), "bone", 0.8, 8)
    woodpile(m, (w / 2 + 0.42, 0.0, -0.9), (0, 0, 1), 1.9, 1.25)
    m.save("h_shack")


# ---------------- the camp ----------------
def sheet(m, a, b, c, d, sag, n=6, mat="canvas"):
    """Cloth between four corners, a-b on top, d-c at the bottom."""
    a, b, c, d = map(V, (a, b, c, d))
    nr = (b - a).cross(d - a).normalized()
    pts, fs, uv = [], [], []
    for j in range(n + 1):
        for i in range(n + 1):
            s, t = i / n, j / n
            p = a.lerp(b, s).lerp(d.lerp(c, s), t)
            pts.append(p - nr * sag * math.sin(math.pi * s) * math.sin(math.pi * t) + UP * (u(-0.02, 0.02) if 0 < j else -0.05 * math.sin(math.pi * s)))
    for j in range(n):
        for i in range(n):
            k = j * (n + 1) + i
            fs.append((k, k + 1, k + n + 2, k + n + 1))
            uv.append(((i / n * 2, j / n * 1.5), ((i + 1) / n * 2, j / n * 1.5), ((i + 1) / n * 2, (j + 1) / n * 1.5), (i / n * 2, (j + 1) / n * 1.5)))
    m.add(pts, fs, uv, mat, 1.0)


def tent(m):
    L, w, h = 2.9, 1.35, 1.75
    for z in (-L / 2, L / 2):
        for s in (-1, 1):
            m.log((s * (w + 0.12), -0.1, z), (-s * 0.12, h + 0.25, z), 0.035, seg=7)
    m.log((0, h + 0.05, -L / 2 - 0.25), (0, h + 0.05, L / 2 + 0.3), 0.04, seg=7)
    for s in (-1, 1):
        sheet(m, (0, h + 0.1, -L / 2 - 0.1), (0, h + 0.1, L / 2 + 0.12), (s * w * 1.12, 0.06, L / 2 + 0.1), (s * w * 1.12, 0.06, -L / 2 - 0.1), 0.12 * s)
        for z in (-1.2, 0, 1.2):
            m.log((s * w * 1.1, 0.12, z), (s * (w + 0.6), -0.05, z + u(-0.1, 0.1)), 0.008, "rope", None, 0.9, 4)
            m.log((s * (w + 0.55), 0.18, z), (s * (w + 0.62), -0.15, z), 0.022, seg=5)
    sheet(m, (0, h, -L / 2), (0.02, h, -L / 2), (w, 0.05, -L / 2), (-w, 0.05, -L / 2), 0.06)
    m.blob((-0.45, 0.1, -0.2), (0.4, 0.1, 0.95), "canvas", 1.0, 12, 0.06, 0.4)
    m.blob((0.55, 0.16, -0.9), (0.24, 0.17, 0.2), "canvas", 1.0, 10, 0.1, 0.7)


def leanto(m):
    for x in (-1.5, 1.5):
        m.log((x, -0.1, 0.9), (x, 2.0, 0.85), 0.055, seg=7)
    m.log((-1.75, 1.95, 0.85), (1.75, 1.98, 0.85), 0.05, seg=7)
    for i in range(6):
        x = -1.5 + i * 0.6
        m.log((x, 2.05, 1.0), (x + u(-0.1, 0.1), 0.02, -1.2), 0.03, seg=6)
    sheet(m, (-1.7, 2.1, 1.05), (1.7, 2.1, 1.05), (1.75, 0.08, -1.3), (-1.75, 0.08, -1.3), 0.12)
    m.blob((-0.6, 0.12, -0.2), (0.42, 0.11, 0.85), "canvas", 1.0, 12, 0.07, 0.4)
    crate(m, (1.0, 0, -0.1), 0.6, 0.42, 0.45, 0.2)
    sack(m, (0.95, 0.42, -0.1), 0.7, True)


def spikes(m):
    m.log((-1.5, 0.55, 0), (1.5, 0.5, 0), 0.09, seg=8)
    for i in range(13):
        x = -1.4 + i * 0.235
        s = 1 if i % 2 else -1
        a, b = V((x, -0.15, -s * 0.55)), V((x + u(-0.08, 0.08), 1.25 + u(-0.1, 0.15), s * 0.62))
        m.log(a, b, 0.045, seg=7, tint=u(0.6, 1.0))
        m.log(b, b + (b - a).normalized() * 0.22, 0.042, "pale", None, 0.9, 7, 0.004)


def lookout(m):
    h = 3.4
    for x in (-0.95, 0.95):
        for z in (-0.95, 0.95):
            m.log((x * 1.25, -0.2, z * 1.25), (x, h + 0.95, z), 0.085, seg=8)
    for y in (0.9, 2.3):
        for s in (-1, 1):
            k = 1.25 - 0.25 * y / h
            m.log((-k, y, s * k), (k, y + 0.7, s * k), 0.04, seg=6)
            m.log((s * k, y + 0.7, -k), (s * k, y, k), 0.04, seg=6)
    for i in range(9):
        x = -1.05 + i * 0.26
        m.board((x, h, -1.2), (x, h, 1.2), 0.25, 0.05, UP, tint=u(0.6, 1.0))
    for s in (-1, 1):
        for y in (0.45, 0.88):
            m.log((-1.05, h + y, s * 0.96), (1.05, h + y, s * 0.96), 0.035, seg=6)
            if s < 0:
                m.log((s * 0.96, h + y, -1.05), (s * 0.96, h + y, 1.05), 0.035, seg=6)
    ladder(m, (1.75, -0.1, 0), (1.05, h + 0.5, 0), (0, 0, 1))
    m.log((-0.95, h + 0.9, -0.95), (-0.95, h + 2.3, -0.95), 0.03, seg=6)
    sheet(m, (-0.93, h + 2.2, -0.95), (-0.93, h + 1.45, -0.95), (0.05, h + 1.55, -1.0), (-0.05, h + 2.1, -0.85), 0.1, 5)


def cage(m):
    """A crow cage of iron bands, hung from a gibbet."""
    m.log((0, -0.4, 0), (0, 3.7, 0), 0.12, seg=8)
    m.log((-0.1, 3.5, 0), (1.45, 3.55, 0), 0.085, seg=8)
    m.log((0, 2.6, 0), (0.75, 3.5, 0), 0.05, seg=7)
    c = V((1.25, 0, 0))
    m.log(c + UP * 3.5, c + UP * 2.95, 0.012, "iron", None, 1.0, 5)
    prof = [(1.05, 0.2), (1.15, 0.34), (1.7, 0.38), (2.3, 0.34), (2.7, 0.2), (2.95, 0.03)]
    for i in range(9):
        an = math.tau * i / 9
        q = [c + UP * h + V((math.cos(an) * r, 0, math.sin(an) * r)) for h, r in prof]
        for a, b in zip(q, q[1:]):
            m.log(a, b, 0.013, "iron", None, 1.0, 5)
    for h, r in prof[:5]:
        for i in range(12):
            a, b = math.tau * i / 12, math.tau * (i + 1) / 12
            m.log(c + UP * h + V((math.cos(a) * r, 0, math.sin(a) * r)), c + UP * h + V((math.cos(b) * r, 0, math.sin(b) * r)), 0.013, "iron", None, 1.0, 4)
    for _ in range(14):
        a = c + V((u(-0.18, 0.18), 1.12 + u(0, 0.12), u(-0.18, 0.18)))
        m.log(a, a + V((u(-0.2, 0.2), u(-0.02, 0.1), u(-0.2, 0.2))), 0.02, "bone", None, u(0.6, 1.0), 6)
    m.blob(c + V((0.05, 1.32, 0.08)), (0.1, 0.11, 0.12), "bone", 0.9, 10, 0.05)


def signpost(m):
    m.log((0, -0.5, 0), (0.04, 2.3, 0), 0.085, seg=8)
    for y, an, L in ((2.05, 0.0, 1.0), (1.76, 2.3, 0.9), (1.47, 4.1, 0.95)):
        d = V((math.cos(an), 0, math.sin(an)))
        n = UP.cross(d)
        a, b = UP * y - d * 0.15, UP * (y + u(-0.05, 0.05)) + d * L
        m.board(a + n * 0.1, b + n * 0.1, 0.2, 0.035, n, tint=u(0.8, 1.1))
        runes(m, a + n * 0.122 + d * 0.3, d, n, 5, 0.04, d * 0.13)
        m.board(b + n * 0.1 - UP * 0.06, b + n * 0.1 + UP * 0.06 + d * 0.13, 0.12, 0.034, n, tint=0.9)


def stable():
    R.seed(84)
    m = Mesh()
    w, d, t = 10.5, 4.4, 2.5
    z = d / 2
    board_wall(m, (w / 2, 0, -z), (-1, 0, 0), w, (0, 0, -1), 0.0, lambda a: t, [])
    for s in (-1, 1):
        board_wall(m, (s * w / 2, 0, z * s), (0, 0, -s), d, (s, 0, 0), 0.0, lambda a: t, [])
    for i in range(6):
        x = -w / 2 + i * w / 5
        for zz in (-z, z):
            m.log((x, -0.4, zz), (x, t + 0.05, zz), 0.11, seg=9)
        if 0 < i < 5:
            for y in (0.45, 0.85, 1.25):
                m.board((x, y, -z), (x, y + u(-0.03, 0.03), z - 0.6), 0.26, 0.045, (1, 0, 0), tint=u(0.6, 0.95))
    m.log((-w / 2 - 0.2, t, z), (w / 2 + 0.2, t, z), 0.11, seg=9)
    gables(m, w, d, t, 1.7, False)
    roof(m, w, d, t, 1.7, 0.5, 0.55, False, [(1, 2.0, 2.7, 1.1, 1.7)], sag=0.2)
    for i in range(5):
        x = -w / 2 + (i + 0.5) * w / 5
        m.box((x, 0.75, -z + 0.35), (1.5, 0.4, 0.42), "timber", 0.65)
        m.tuft((x, 0.85, -z + 0.35), (0, 1, 0.2), 60, 0.45, 0.9, 0.008)
        for _ in range(60):
            q = V((x + u(-0.8, 0.8), 0.03, u(-z + 0.5, z - 0.1)))
            m.log(q, q + V((u(-0.3, 0.3), 0.01, u(-0.3, 0.3))), 0.007, "straw", None, u(0.5, 1.0), 3)
    for k in range(3):          # tack on the outer wall
        x = w / 2 + 0.12
        m.log((x, 1.75, -1.2 + k), (x + 0.16, 1.8, -1.2 + k), 0.02, seg=6)
        for a in range(10):
            p = lambda q: V((x + 0.1, 1.55 + 0.2 * math.cos(q), -1.2 + k + 0.15 * math.sin(q)))
            m.log(p(math.tau * a / 10), p(math.tau * (a + 1) / 10), 0.02, "rope", None, 0.5, 5)
    m.save("v_stable")


def gatepost(m):
    for x in (-1.9, 1.9):
        m.log((x, -0.5, 0), (x, 2.9, 0), 0.14, seg=9)
    m.log((-2.4, 2.8, 0), (2.4, 2.85, 0), 0.11, seg=9)
    wheel(m, (0, 2.35, 0), (0, 0, 1), 0.38)
    m.board((-0.35, 2.75, 0.14), (0.35, 2.75, 0.14), 0.05, 0.02, (0, 0, 1), "iron", 1.0)


# ---------------- flowers, wheat, ivy ----------------
def plants_too(want):
    src = open(f"{_here}/make_plants.py", encoding="utf-8").read().split("for ob in list(bpy.data.objects)")[0]
    keep = sys.argv
    sys.argv = ["x", "--", CARD, PLANT]
    g = {"__name__": "plants"}
    exec(compile(src, "make_plants", "exec"), g)
    sys.argv = keep
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)
    Draw, Plant, mix, GREEN, DARK, OLIVE, RUST, STRAW, np, r = (g[k] for k in ("Draw", "Plant", "mix", "GREEN", "DARK", "OLIVE", "RUST", "STRAW", "np", "R"))
    u = r.uniform

    def stalks(name, n, col, bloom, wide=0.1, leaves=14):
        d = Draw()
        for i in range(leaves * 3):
            x0 = r.gauss(0, 0.16)
            H = u(0.25, 0.55)
            ln = x0 * u(0.5, 1.6)
            d.line([(max(-0.49, min(0.49, x0 + ln * t * t)), H * (t - 0.2 * t ** 3)) for t in np.linspace(0, 1, 8)], u(0.005, 0.009), 0.001, [c * u(0.7, 1.1) for c in mix(GREEN, OLIVE, u(0, 0.7))])
        for i in range(n):
            x0 = -0.36 + 0.72 * (i + 0.5) / n + u(-0.03, 0.03)
            H = u(0.62, 0.96)
            ln = u(-0.06, 0.06)
            P = lambda t: V((x0 + ln * t * t, H * t))
            d.line([P(t) for t in np.linspace(0, 1, 8)], 0.005, 0.003, mix(GREEN, OLIVE, 0.4))
            bloom(d, P, H)
        d.shoot(name)

    def lupin(d, P, H):
        for k in range(26):
            t = 0.5 + 0.5 * k / 26
            s = 0.05 * (1.15 - (k / 26)) + 0.008
            for e in (-1, 0, 1):
                c = mix((0.13, 0.11, 0.42), (0.32, 0.27, 0.6), u(0, 1))
                d.leaf(P(t), math.pi / 2 - e * u(0.9, 1.5), s, s * 0.38, c, 0, 0.6, 0.6, 0)

    def bluebell(d, P, H):
        for k in range(8):
            t = 0.6 + 0.4 * k / 8
            e = -1 if k % 3 == 0 else 1
            q = P(t) + V((e * 0.035, -0.005))
            d.line([P(t), q], 0.002, 0.002, (0.1, 0.1, 0.2))
            c = mix((0.1, 0.11, 0.42), (0.22, 0.2, 0.55), u(0, 1))
            for a in (-0.35, 0, 0.35):
                d.leaf(q, -math.pi / 2 + a, 0.055, 0.013, c, 0, 0.5, 0.5, 0)

    def daisy(d, P, H):
        c = P(1.0)
        for k in range(13):
            d.leaf(c, math.tau * k / 13, 0.042, 0.009, [q * u(0.85, 1.1) for q in (0.62, 0.61, 0.55)], 0, 0.6, 0.5, 0)
        d.poly([c + V((math.cos(a) * 0.014, math.sin(a) * 0.012)) for a in np.arange(0, 6.2, 0.7)], (0.5, 0.33, 0.04))

    def poppy(d, P, H):
        c = P(1.0)
        for k in range(5):
            a = math.tau * k / 5 + 0.3
            d.leaf(c, a, 0.058, 0.036, mix((0.36, 0.035, 0.02), (0.5, 0.1, 0.03), u(0, 1)), 0, 0.75, 0.4, 0)
        d.poly([c + V((math.cos(a) * 0.012, math.sin(a) * 0.012)) for a in np.arange(0, 6.2, 0.7)], (0.02, 0.02, 0.015))

    if "flowers" in want or not want:
        stalks("lupin", 6, GREEN, lupin)
        stalks("bluebell", 8, GREEN, bluebell)
        stalks("oxeye", 11, GREEN, daisy)
        stalks("poppy", 8, GREEN, poppy)
        d = Draw()                             # wheat
        for i in range(64):
            x0 = -0.44 + 0.88 * i / 64 + u(-0.02, 0.02)
            H = u(0.72, 0.97)
            ln = u(-0.07, 0.07)
            P = lambda t: V((max(-0.48, min(0.48, x0 + ln * t * t)), H * t))
            col = [c * u(0.6, 1.05) for c in mix(STRAW, OLIVE, max(0, u(-0.6, 0.6)))]
            d.line([P(t) for t in np.linspace(0, 1, 8)], 0.0032, 0.002, col)
            if r.random() < 0.5:
                d.leaf(P(u(0.2, 0.6)), math.pi / 2 + r.choice((-1, 1)) * u(0.3, 0.8), u(0.15, 0.28), 0.008, col, 0, 0.3, 1, 0)
            for k in range(9):
                t = 1 - 0.13 * k / 9
                for e in (-1, 1):
                    d.leaf(P(t), math.pi / 2 - e * 0.35, 0.034, 0.0065, [c * u(0.8, 1.2) for c in (0.46, 0.33, 0.13)], 0, 0.5, 0.8, 0)
                    d.line([P(t), P(t) + V((e * 0.022, 0.075))], 0.0009, 0.0004, (0.42, 0.33, 0.16))
        d.shoot("wheat")
        d = Draw()                             # reeds
        for i in range(34):
            x0 = r.gauss(0, 0.13)
            H = u(0.5, 0.97)
            ln = x0 * u(0.3, 1.0) + u(-0.05, 0.05)
            P = lambda t: V((max(-0.48, min(0.48, x0 + ln * t * t)), H * t))
            d.line([P(t) for t in np.linspace(0, 1, 9)], u(0.005, 0.01), 0.0012, [c * u(0.7, 1.1) for c in mix(GREEN, STRAW, max(0, u(-0.3, 0.9)))])
            if i % 5 == 0:
                d.line([P(0.84), P(0.96)], 0.013, 0.013, (0.12, 0.06, 0.03))
        d.shoot("reed")
        d = Draw()                             # ivy, a mat of leaves with vines under it
        for i in range(8):
            x0 = -0.35 + 0.1 * i
            d.line([(x0 + 0.05 * math.sin(t * 6 + i), t * u(0.95, 1.0)) for t in np.linspace(0, 1, 9)], 0.006, 0.002, (0.07, 0.05, 0.03))
        for i in range(230):
            y = u(0.0, 0.93)
            x = u(-0.43, 0.43) * (1 - 0.55 * y ** 3)
            c = mix(mix(DARK, GREEN, u(0, 0.9)), RUST, max(0, u(-3.0, 0.8)))
            s = u(0.035, 0.06)
            a = math.pi / 2 + u(-1.0, 1.0)
            for e, k in ((-0.95, 0.8), (0.95, 0.8), (0, 1.15)):
                d.leaf((x, y), a + e, s * k, s * 0.42 * k, c, 0, 0.42, 0.8, 1)
        d.shoot("ivy")
        for name, n, H, W in (("lupin", 6, (0.7, 0.95), 0.7), ("bluebell", 6, (0.34, 0.48), 0.42), ("oxeye", 6, (0.45, 0.65), 0.6), ("poppy", 5, (0.45, 0.62), 0.55), ("wheat", 5, (0.95, 1.12), 0.95), ("reed", 6, (1.3, 1.9), 0.8)):
            p = Plant()
            for i in range(n):
                p.card((u(-0.18, 0.18) * W, -0.03, u(-0.18, 0.18) * W), math.pi * i / n * 2 + u(-0.3, 0.3), u(*H), W, u(80, 92), u(-3, 13), name, 2)
            p.save(name)


JOBS = {"r_gate": ruin_gate, "r_east": ruin_east, "r_stairs": ruin_stairs, "r_hall": ruin_hall, "r_tower": ruin_tower, "r_rubble": rubble, "h_windmill": windmill, "h_shack": shack, "v_stable": stable,
    "v_ranch": lambda: house("v_ranch", 8.4, 5.0, "log", "eave", 2.2, 0.55, chim=(-2.6, -0.4, 0.8, 1.0), seed=21, extra=side_pile),
    "v_widow": lambda: house("v_widow", 5.4, 4.4, "mixed", "gable", 1.9, 0.52, chim=(1.3, -0.7, 0.5, 1.2), seed=23, extra=side_pile, lean=(-0.025, 0.012))}
SMALL_ONES = {"h_tent": tent, "h_leanto": leanto, "h_spikes": spikes, "h_lookout": lookout, "h_cage": cage, "h_sign": signpost, "v_gatepost": gatepost}
for k, f in JOBS.items():
    if not WANT or k in WANT:
        f()
for k, f in SMALL_ONES.items():
    if not WANT or k in WANT or "small" in WANT:
        R.seed(sum(map(ord, k)) * 7)
        _m = Mesh()
        f(_m)
        _m.save(k)
if not WANT or "flowers" in WANT:
    plants_too(WANT)
print("HARROW DONE", flush=True)
