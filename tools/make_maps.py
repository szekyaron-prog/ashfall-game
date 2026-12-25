"""Draws the in-game maps as ink on parchment, from what tools/map_dump.gd measured.
python3 tools/make_maps.py /tmp/maps assets/ui"""
import json, math, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import distance_transform_edt, gaussian_filter, zoom

SRC, OUT = sys.argv[1], sys.argv[2]
SS = 2                                        # drawn at twice the size, then shrunk
PPM = {"shore": 10, "lair": 14, "village": 12, "hollow": 12, "burrow": 18, "greatwood": 7, "cult": 16}  # pixels to a metre
INK = np.array([46, 30, 20], np.float32)
rng = np.random.default_rng(7)


def cloud(h, w, size, seed):
    r = np.random.default_rng(seed)
    g = r.random((int(h / size) + 4, int(w / size) + 4), np.float32)
    return zoom(g, size, order=3)[:h, :w]


def parchment(h, w, seed):
    a = cloud(h, w, 190, seed) * 0.5 + cloud(h, w, 61, seed + 1) * 0.3 + cloud(h, w, 17, seed + 2) * 0.2
    fibre = gaussian_filter(rng.random((h, w), np.float32), (0.6, 3.5)) - 0.5
    v = np.clip(0.80 + (a - 0.5) * 0.34 + fibre * 0.35, 0, 1)[..., None]
    base = np.array([196, 170, 126], np.float32) * v + np.array([16, 8, 0], np.float32)
    stain = np.clip((cloud(h, w, 240, seed + 5) - 0.62) * 5, 0, 1)[..., None]
    return base * (1 - 0.18 * stain)


class Sheet:
    def __init__(self, id):
        self.o = json.load(open(f"{SRC}/{id}.json"))
        x, z, w, h = self.o["rect"]
        self.k = PPM[id] * SS
        self.org = (x, z)
        self.size = (int(w * self.k), int(h * self.k))
        n = self.o["w"] * self.o["h"]
        raw = np.fromfile(f"{SRC}/{id}.bin", np.float32).reshape(3, self.o["h"], self.o["w"])
        f = (self.size[1] / self.o["h"], self.size[0] / self.o["w"])
        self.high, self.lane, self.shut = [zoom(a, f, order=1) for a in raw]
        self.lane += (cloud(self.size[1], self.size[0], int(self.k * 2.4), 11) - 0.5) * 1.3   # nobody paved it straight
        self.ink = Image.new("L", self.size, 0)     # how much ink lies where
        self.d = ImageDraw.Draw(self.ink)
        self.wash = np.zeros(self.size[::-1] + (4,), np.float32)   # colour washes, rgb + strength

    def p(self, x, z):
        return ((x - self.org[0]) * self.k, (z - self.org[1]) * self.k)

    def at(self, a, x, z):
        i, j = self.p(x, z)
        return a[min(a.shape[0] - 1, max(0, int(j))), min(a.shape[1] - 1, max(0, int(i)))]

    def tint(self, mask, col, k):
        a = (mask * k)[..., None]
        self.wash[..., :3] = self.wash[..., :3] * (1 - a) + np.array(col, np.float32) * a
        self.wash[..., 3:] = self.wash[..., 3:] * (1 - a) + a

    def line(self, pts, width, v=220, wob=0.05, step=0.5):
        """A hand-drawn line through points in metres."""
        out = []
        for (ax, az), (bx, bz) in zip(pts, pts[1:]):
            n = max(1, int(math.hypot(bx - ax, bz - az) / step))
            for i in range(n):
                t = i / n
                out.append((ax + (bx - ax) * t + rng.normal(0, wob), az + (bz - az) * t + rng.normal(0, wob)))
        out.append(pts[-1])
        self.d.line([self.p(*q) for q in out], fill=v, width=max(1, round(width * self.k)), joint="curve")

    def relief(self):
        g = gaussian_filter(self.high, self.k * 0.5)
        gz, gx = np.gradient(g, 1.0 / self.k)
        shade = np.clip(-(gx * 0.7 + gz * 0.7), -1.2, 1.2)
        self.tint(np.clip(shade, 0, 1), (70, 46, 28), 0.5)
        self.tint(np.clip(-shade, 0, 1), (236, 214, 170), 0.4)
        # hachures: short strokes down the steep places
        w, h = self.size
        for _ in range(int(w * h / (self.k * self.k) * 2.2)):
            x, y = rng.random() * w, rng.random() * h
            sx, sz = gx[int(y), int(x)], gz[int(y), int(x)]
            s = math.hypot(sx, sz)
            if s < 0.42:
                continue
            L = self.k * min(1.3, 0.35 + s * 0.6)
            self.d.line([(x, y), (x - sx / s * L, y - sz / s * L)], fill=int(min(150, 60 + s * 60)), width=max(1, round(self.k * 0.05)))

    def path(self, half):
        k = np.clip((half - self.lane) / 0.7 + 0.5, 0, 1)
        self.tint(gaussian_filter(k, self.k * 0.12), (222, 196, 148), 0.7)
        edge = np.exp(-((self.lane - half) / 0.12) ** 2) * (cloud(*self.lane.shape, int(self.k * 0.9), 3) > 0.42)
        self._add(edge * 130)

    def road(self, file, x, z, w, h):
        """The trodden road from the ground's own road map: r is height, g standing water, b mud."""
        im = Image.open(file).convert("RGB")
        k = im.size[0] / w
        a = [self.org[0], self.org[1], self.o["rect"][2], self.o["rect"][3]]
        cut = im.crop([round(q) for q in ((a[0] - x) * k, (a[1] - z) * k, (a[0] - x + a[2]) * k, (a[1] - z + a[3]) * k)])
        # outside the road map the crop is black: level ground there
        level = Image.new("L", cut.size, 0)
        level.paste(255, [round(q) for q in ((x - a[0]) * k, (z - a[1]) * k, (x - a[0] + w) * k, (z - a[1] + h) * k)])
        flat = np.median(np.asarray(im)[..., 0])
        r, g, b = [np.asarray(c.resize(self.size, Image.BILINEAR), np.float32) for c in cut.split()]
        r = np.where(np.asarray(level.resize(self.size)) > 250, r, flat)
        mud = gaussian_filter(b / 255, self.k * 0.55)
        self.lane = np.minimum(self.lane, distance_transform_edt(mud < 0.42) / self.k)   # trees keep off it
        self.tint(np.clip((mud - 0.3) / 0.25, 0, 1), (206, 176, 124), 0.75)
        self._add(np.exp(-((mud - 0.42) / 0.05) ** 2) * (cloud(*mud.shape, int(self.k * 0.9), 3) > 0.36) * 150)
        rut = np.clip((flat - gaussian_filter(r, self.k * 0.05) - 9) / 22, 0, 1) * (mud > 0.45)
        self._add(gaussian_filter(rut, self.k * 0.05) * 120)
        self.tint(np.clip(gaussian_filter((g > 90).astype(np.float32), self.k * 0.2) * 4 - 1.6, 0, 1), (112, 128, 126), 0.5)

    def props(self):
        for id, x, z, yaw, s in self.o.get("props", []):
            u = (math.cos(yaw), -math.sin(yaw))
            v = (-u[1], u[0])
            f = lambda a, b: (x + u[0] * a + v[0] * b, z + u[1] * a + v[1] * b)
            if id.startswith("p_fence") or id == "p_wattle":
                a = 1.1 * s
                self.line([f(-a, 0), f(a, 0)], 0.07, 175, 0.02)
                for i in range(4):
                    q = f(-a + (i + .5) * a / 2, 0)
                    self.line([(q[0], q[1] + .18), (q[0], q[1] - .42)], 0.09, 200, 0.02)
            elif id == "p_rail":
                self.line([f(-1.3, 0), f(1.3, 0)], 0.09, 190, 0.02)
                self.line([f(-1.3, .25), f(-1.3, -.5)], 0.12, 215, 0.01)
            elif id == "p_garden":
                box = [f(-1.9, -1.4), f(1.9, -1.4), f(1.9, 1.4), f(-1.9, 1.4)]
                self.d.polygon([self.p(*q) for q in box], fill=45)
                for i in range(6):
                    self.line([f(-1.6 + i * .64, -1.2), f(-1.6 + i * .64, 1.2)], 0.12, 165, 0.05)
            elif id == "p_hay":
                c, r = self.p(x, z), 1.25 * self.k
                self.d.pieslice([c[0] - r, c[1] - r * 1.3, c[0] + r, c[1] + r * .7], 180, 360, fill=60, outline=225, width=max(2, round(.1 * self.k)))
                for i in range(5):
                    self.line([(x, z - 1.1), (x - 1 + i * .5, z - .4)], 0.05, 150, 0.03)
            elif id == "p_shrine":
                self.line([(x, z + .4), (x, z - 1.1)], 0.13, 235, 0.01)
                self.line([(x - .55, z - .75), (x, z - 1.3), (x + .55, z - .75)], 0.13, 235, 0.01)

    def _add(self, a):
        self.ink = Image.fromarray(np.maximum(np.asarray(self.ink), a.astype(np.uint8)))
        self.d = ImageDraw.Draw(self.ink)

    def tree(self, x, z, s, kind=0):
        j = lambda q: rng.normal(0, q)
        if kind == 0:   # fir: a stack of strokes
            self.d.polygon([self.p(x - 0.62 * s, z), self.p(x + 0.62 * s, z), self.p(x + j(.05), z - 2.1 * s)], fill=28)
            for i in range(4):
                t = i / 4
                r = 0.75 * s * (1 - t * 0.8)
                y = z - 1.75 * s * t
                self.line([(x - r, y + 0.1 * s), (x - r * 0.2, y - 0.22 * s + j(.04)), (x + r, y + 0.12 * s)], 0.09, 205, 0.02, 0.4)
            self.line([(x, z - 0.1), (x + j(.03), z - 2.2 * s)], 0.08, 215, 0.015)
            self.line([(x, z), (x, z + 0.35 * s)], 0.13, 215, 0.01)
            for i in range(4):
                self.line([(x + 0.1 * s + i * .12 * s, z - 0.05 - i * .1), (x + 0.42 * s, z - 0.55 * s - i * .25 * s)], 0.05, 120, 0.01)
        else:           # bare tree
            self.line([(x, z), (x + j(.1), z - 1.2 * s), (x + j(.25), z - 2.0 * s)], 0.11, 200, 0.03)
            for i in range(4):
                a, y = (-1) ** i * (0.5 + rng.random() * 0.5), z - (0.8 + 0.3 * i) * s
                self.line([(x, y), (x + a * s, y - 0.6 * s)], 0.06, 185, 0.03)

    def rock(self, x, z, r):
        pts = [(x + math.cos(a) * r * rng.uniform(.75, 1.1), z + math.sin(a) * r * .75 * rng.uniform(.75, 1.1)) for a in np.linspace(0, math.tau, 9)[:-1]]
        self.d.polygon([self.p(*q) for q in pts], fill=20)
        self.line(pts + [pts[0]], 0.09, 200, 0.02)
        self.line([pts[1], (x, z)], 0.05, 130, 0.02)

    def house(self, x, z, yaw, w, d, chim=True):
        c, s = math.cos(-yaw), math.sin(-yaw)
        f = lambda u, v: (x + u * c - v * s, z + u * s + v * c)
        a, b = w / 2 + 0.4, d / 2 + 0.5
        box = [f(-a, -b), f(a, -b), f(a, b), f(-a, b)]
        sh = [(q[0] + 0.55, q[1] + 0.6) for q in box]
        self.d.polygon([self.p(*q) for q in sh], fill=95)
        im = Image.new("L", self.size, 0)
        ImageDraw.Draw(im).polygon([self.p(*q) for q in box], fill=255)
        m = np.asarray(im, np.float32) / 255
        self._add(np.zeros(m.shape))
        keep = np.asarray(self.ink).copy(); keep[m > 0.5] = 0
        self.ink = Image.fromarray(keep); self.d = ImageDraw.Draw(self.ink)
        self.tint(m, (150, 108, 68), 0.85)
        for i in range(int(w / 0.34)):   # thatch, darker on the far slope
            u = -a + (i + 0.5) * 2 * a / int(w / 0.34)
            self.line([f(u, 0.1), f(u + rng.normal(0, .05), b)], 0.045, 95, 0.02, 2)
            self.line([f(u, -0.1), f(u + rng.normal(0, .05), -b)], 0.07, 165, 0.02, 2)
        self.line(box + [box[0]], 0.13, 235, 0.03)
        self.line([f(-a, 0), f(a, 0)], 0.13, 235, 0.03)
        if chim:
            q = f(a * 0.55, -b * 0.25)
            self.d.rectangle([self.p(q[0] - .4, q[1] - .4), self.p(q[0] + .4, q[1] + .4)], fill=230)

    def water(self, mask, col=(96, 116, 118), seed=9):
        m = gaussian_filter(mask.astype(np.float32), self.k * 0.12)
        self.tint(m, col, 0.72)
        rim = np.exp(-((m - 0.5) / 0.16) ** 2)
        self._add(rim * 210)
        w, h = self.size
        for _ in range(int(m.sum() / (self.k * self.k) * 0.9)):
            x, y = rng.random() * w, rng.random() * h
            if m[int(y), int(x)] > 0.95:
                L = self.k * rng.uniform(0.4, 1.4)
                self.d.line([(x - L, y), (x - L * .3, y - 2 * SS), (x + L * .3, y + SS), (x + L, y)], fill=105, width=SS)

    def scatter(self, n, ok, seed, gap=1.6, size=(0.8, 1.25), bare=0.12):
        r = np.random.default_rng(seed)
        x0, z0, w, h = self.o["rect"]
        got = []
        for _ in range(n):
            x, z = x0 + r.random() * w, z0 + r.random() * h
            if ok(x, z) and all((x - a) ** 2 + (z - b) ** 2 > gap * gap for a, b in got):
                got.append((x, z))
        for x, z in sorted(got, key=lambda q: q[1]):
            self.tree(x, z, r.uniform(*size), int(r.random() < bare))

    def save(self, id, seed):
        w, h = self.size
        im = parchment(h, w, seed)
        a = self.wash[..., 3:]
        im = im * (1 - a) + (self.wash[..., :3] * 0.75 + im * 0.25) * a
        ink = np.asarray(self.ink.filter(ImageFilter.GaussianBlur(0.7)), np.float32)[..., None] / 255
        ink = ink * (0.72 + 0.4 * cloud(h, w, 9, seed + 20)[..., None])
        im = im * (1 - np.clip(ink, 0, 1)) + INK * np.clip(ink, 0, 1)
        # the drawing thins out towards the edge of the sheet, and the edge is dark and handled
        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
        e = np.minimum(np.minimum(xx, w - xx), np.minimum(yy, h - yy)) / (self.k * 3.2) + (cloud(h, w, 70, seed + 30) - 0.5) * 1.1
        t = np.clip(e, 0, 1)[..., None]
        im = parchment(h, w, seed) * (1 - t) + im * t
        d = np.minimum(np.minimum(xx, w - xx), np.minimum(yy, h - yy)) / (self.k * 4.0)
        im *= (0.55 + 0.45 * np.clip(d + (cloud(h, w, 50, seed + 31) - .5) * .5, 0, 1))[..., None]
        Image.fromarray(np.clip(im, 0, 255).astype(np.uint8)).resize((w // SS, h // SS), Image.LANCZOS).save(f"{OUT}/map_{id}.webp", quality=88, method=4)
        print(id, w // SS, h // SS)


def village():
    s = Sheet("village")
    s.relief()
    st = s.o["stream"]
    line = Image.new("L", s.size, 0)
    ImageDraw.Draw(line).line([s.p(*q) for q in st], fill=255, width=int(4.4 * s.k), joint="curve")
    s.water(np.asarray(line) > 127)
    if s.o.get("props"):
        s.road("assets/textures/village_road.png", -60, -32, 144, 92)
    else:
        s.path(0.0)
    s.props()
    f, gaps = s.o["fence"], s.o["gaps"]
    for i in range(len(f)):
        if i in gaps:
            continue
        a, b = f[i], f[(i + 1) % len(f)]
        n = max(1, int(math.hypot(b[0] - a[0], b[1] - a[1]) / 0.75))
        s.line([a, b], 0.08, 190)
        for k in range(n):
            x, z = a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n
            s.line([(x, z + 0.35), (x + rng.normal(0, .06), z - 0.95)], 0.17, 225, 0.02)
    # the bridge
    x = st[int(2 - st[0][1])][0]
    s.d.polygon([s.p(x - 3.2, .4), s.p(x + 3.2, 1), s.p(x + 3.2, 3.6), s.p(x - 3.2, 3)], fill=40)
    for k in range(14):
        u = x - 3.2 + k * 6.4 / 13
        s.line([(u, .5 + (u - x + 3.2) * .1), (u, 3.0 + (u - x + 3.2) * .1)], 0.1, 215, 0.02)
    things = [("h", q) for q in s.o["house"]] + [("c", s.o["chapel"])]
    for kind, q in sorted(things, key=lambda t: t[1][1]):
        if kind == "h":
            s.house(*q)
        else:
            s.house(q[0], q[1], math.pi / 2, 7, 5, False)
            s.d.rectangle([s.p(q[0] - 4.6, q[1] - 1.7), s.p(q[0] - 1.4, q[1] + 1.7)], fill=60)
            s.line([(q[0] - 4.6, q[1] - 1.7), (q[0] - 1.4, q[1] - 1.7), (q[0] - 1.4, q[1] + 1.7), (q[0] - 4.6, q[1] + 1.7), (q[0] - 4.6, q[1] - 1.7)], .15, 240, .02)
            s.line([(q[0] - 3, q[1] - 5), (q[0] - 3, q[1] + .6)], .22, 250, .01)
            s.line([(q[0] - 4.2, q[1] - 3.6), (q[0] - 1.8, q[1] - 3.6)], .22, 250, .01)
    for i in range(41):   # the old graves
        gx, gz = 41.2 + (i % 7) * 1.25, -4.6 + (i // 7) * 1.55
        s.line([(gx, gz - .45), (gx, gz + .45)], .09, 220, .01)
        s.line([(gx - .27, gz - .18), (gx + .27, gz - .18)], .09, 220, .01)
    # the well
    c = s.p(-1.5, .5); r = 1.0 * s.k
    s.d.ellipse([c[0] - r, c[1] - r, c[0] + r, c[1] + r], fill=70, outline=240, width=5)
    s.d.ellipse([c[0] - r * .5, c[1] - r * .5, c[0] + r * .5, c[1] + r * .5], fill=230)
    s.scatter(9000, lambda x, z: s.at(s.shut, x, z) > 2.6 and s.at(s.lane, x, z) > 2.6 and abs(x - st[int(max(0, min(len(st) - 1, z - st[0][1])))][0]) > 4.2 and math.hypot(x - 33, z - 36) > 8, 3)
    s.save("village", 40)


def shore():
    s = Sheet("shore")
    real = s.high
    s.high = gaussian_filter(real, (s.k * 2.0, s.k * 0.4))   # the land steps at z = -20, a map should not
    s.relief()
    s.high = real
    h, w = s.high.shape
    zz = np.linspace(s.org[1], s.org[1] + s.o["rect"][3], h)[:, None]
    xx = np.linspace(s.org[0], s.org[0] + s.o["rect"][2], w)[None, :]
    s.water((s.high < 0.34) & (zz > 0), (88, 112, 120))
    s.water((s.high < 6.4) & (zz < -52) & (zz > -72))
    if os.path.exists("assets/textures/forest_road.png"):
        s.road("assets/textures/forest_road.png", -30, -126, 60, 124)
    else:
        s.path(1.1)
    # the wreck
    s.line([(-20, 15), (-17, 18.2), (-8, 18.6), (-3.5, 15.5), (-8, 13.4), (-17, 13.2), (-20, 15)], .2, 235, .06)
    for u in range(-17, -5, 2):
        s.line([(u, 13.3), (u + .5, 18.4)], .12, 200, .06)
    s.line([(-11, 16), (-6, 9)], .2, 235, .05)
    s.scatter(9000, lambda x, z: z < -12 and s.at(s.shut, x, z) > 1.4 and s.at(s.lane, x, z) > 3 and abs(z + 62) > 7 and math.hypot(x, z + 119) > 9, 5, 1.9)
    for q in s.o["blocks"]:
        if -9 < q[1] < 12 and q[2] > .5:
            s.rock(q[0], q[1], q[2] * 1.2)
    for a in range(4):   # the four stones round the clearing
        t = a * math.pi / 2 + .8
        s.rock(math.cos(t) * 8, -84 + math.sin(t) * 7, 1.0)
    # the den's mouth
    c, r = s.p(0, -116), 3.2 * s.k
    s.d.pieslice([c[0] - r, c[1] - r, c[0] + r, c[1] + r], 180, 360, fill=245)
    s.save("shore", 60)


def cave(s):
    """Rock all round, and the open floor."""
    m = gaussian_filter(np.clip(-s.shut / .5 + .5, 0, 1), s.k * .15)
    s.tint(1 - m, (74, 54, 38), .8)
    s.tint(m, (214, 188, 142), .4)
    s._add(np.exp(-((m - .5) / .2) ** 2) * 230)
    w, h = s.size
    gz, gx = np.gradient(gaussian_filter(s.shut, s.k * .4))
    for _ in range(9000):   # hatching round the rock
        x, y = rng.random() * w, rng.random() * h
        o = s.shut[int(y), int(x)]
        if .1 < o < 2.6 and rng.random() < 1.2 - o * .4:
            g = math.hypot(gx[int(y), int(x)], gz[int(y), int(x)]) + 1e-6
            L = s.k * rng.uniform(.3, .8)
            s.d.line([(x, y), (x + gx[int(y), int(x)] / g * L, y + gz[int(y), int(x)] / g * L)], fill=150, width=SS)


def lair():
    s = Sheet("lair")
    cave(s)
    for q in s.o["blocks"]:
        s.rock(q[0], q[1], q[2] * 1.3)
    for i in range(5):   # the dam
        s.line([(-2.5, -458 - i * .6), (3, -458.4 - i * .5)], .3, 235, .1)
    for _ in range(26):
        x, z = rng.normal(0, 4), -447 + rng.normal(0, 4)
        a = rng.random() * 6.3
        s.line([(x, z), (x + math.cos(a) * .7, z + math.sin(a) * .7)], .12, 170, .02)
    s.save("lair", 80)


def antler(s, x, z, a, r):
    f = lambda u, v: (x + math.cos(a) * u - math.sin(a) * v, z + math.sin(a) * u + math.cos(a) * v)
    s.line([f(0, 0), f(r * .5, r * .12), f(r, -r * .1)], .1, 225, .02)
    for t in (.3, .55, .8):
        s.line([f(r * t, r * .1), f(r * (t + .18), -r * .38)], .07, 215, .02)


def hollow():
    """The wood above the village: a sunken way, a camp, a tree scraped bare, a clearing and a hole."""
    s = Sheet("hollow")
    s.relief()
    s.path(1.0)
    glade = np.clip(-(s.shut + 1.0), 0, 1) * (np.abs(np.linspace(s.org[1], s.org[1] + s.o["rect"][3], s.size[1])[:, None] + 62) < 13)
    s.tint(gaussian_filter(glade, s.k * .6), (214, 190, 146), .45)
    r = np.random.default_rng(21)
    s.scatter(9000, lambda x, z: s.at(s.shut, x, z) > 1.3 and s.at(s.lane, x, z) > 2.6 and math.hypot(x - 301, z + 88) > 6, 31, 1.75, (.85, 1.4), .34)
    for i in range(26):   # what lies about under the scraped tree
        a, d = r.random() * math.tau, r.uniform(1.0, 3.2)
        antler(s, 285.5 + math.cos(a) * d, -21 + math.sin(a) * d, r.random() * math.tau, r.uniform(.7, 1.2))
    s.tree(285.5, -20.6, 2.0, 1)
    for u in (-1, 1):     # two bedrolls and a fire
        s.line([(313 + u * 1.7, -35.2), (313 + u * 1.9, -33.2)], .5, 120, .03)
        s.line([(313 + u * 1.45, -35.2), (313 + u * 1.65, -33.2), (313 + u * 2.15, -33.2), (313 + u * 1.95, -35.2), (313 + u * 1.45, -35.2)], .08, 225, .02)
    for a in range(5):
        s.line([(313, -34), (313 + math.cos(a * 1.257) * .6, -34 + math.sin(a * 1.257) * .6)], .11, 235, .02)
    c, q = s.p(301, -84.6), 2.4 * s.k   # the hole under the roots
    s.d.pieslice([c[0] - q, c[1] - q, c[0] + q, c[1] + q], 180, 360, fill=245)
    for i in range(9):
        u = 301 - 2.6 + i * .65
        s.line([(u, -87.4 - math.sin(i / 8 * math.pi) * .6), (u + r.normal(0, .2), -85.0 + r.uniform(-.6, .5))], .12, 235, .06)
    for i in range(7):    # seven pairs of boots
        for u in (0, .22):
            s.line([(303.0 + i * .5 + u, -72.8), (303.0 + i * .5 + u, -72.35)], .1, 235, .01)
    s.save("hollow", 100)


def burrow():
    s = Sheet("burrow")
    # what was measured is where one can walk: the walls are further out, and nobody dug them straight
    s.shut += -.95 + (cloud(s.size[1], s.size[0], int(s.k * 2.2), 14) - .5) * 1.5 + (cloud(s.size[1], s.size[0], int(s.k * .8), 15) - .5) * .7
    cave(s)
    for i in range(70):   # the nest
        a = math.tau * i / 70 + rng.normal(0, .06)
        d = rng.uniform(1.1, 1.9)
        x, z, L = 298.4 + math.cos(a) * d, -427 + math.sin(a) * d, rng.uniform(.4, .8)
        s.line([(x + math.sin(a) * L, z - math.cos(a) * L), (x - math.sin(a) * L, z + math.cos(a) * L)], .07, 205, .03)
    for i in range(7):
        a = math.tau * i / 7
        antler(s, 298.4 + math.cos(a) * 2.0, -427 + math.sin(a) * 2.0, a, .9)
    for _ in range(26):   # bones
        x, z, a = 300 + rng.normal(0, 2.6), -424 + rng.normal(0, 2.6), rng.random() * 6.3
        if s.at(s.shut, x, z) < -.4 and math.hypot(x - 298.4, z + 427) > 2.4:
            s.line([(x, z), (x + math.cos(a) * .4, z + math.sin(a) * .4)], .09, 180, .02)
    s.save("burrow", 120)


def cult():
    """The cave of the Table: one long table, the cells, the larder, the stone and the old room."""
    s = Sheet("cult")
    s.shut += -.7 + (cloud(s.size[1], s.size[0], int(s.k * 2.2), 24) - .5) * 1.1 + (cloud(s.size[1], s.size[0], int(s.k * .8), 25) - .5) * .5
    cave(s)
    box = lambda x, z, w, d: s.line([(x - w, z - d), (x + w, z - d), (x + w, z + d), (x - w, z + d), (x - w, z - d)], .1, 235, .02)
    box(598.8, -29.5, .55, 5)
    for u in (-1, 1):
        s.line([(598.8 + u * 1.05, -34.4), (598.8 + u * 1.05, -24.6)], .14, 170, .02)
    for i in range(9):    # nine bowls a side, and one at the end
        for u in (-.3, .3):
            s.line([(598.8 + u, -33.9 + i * 1.08), (598.95 + u, -33.9 + i * 1.08)], .16, 215, .02)
    for c in (-20, -27, -34):
        for i in range(8):
            s.line([(600 + c - .75 + i * .21, -33.5), (600 + c - .75 + i * .21, -32.9)], .09, 240, .01)
    for i in range(6):    # what hangs in the larder
        a = -1.15 + .52 * i
        x, z = 620.0 + math.cos(a) * 3.0, -27.0 + math.sin(a) * 3.0
        s.line([(x, z), (x, z + .75)], .3, 200, .05)
    box(600, -64, .55, 1.1)
    for r in (2.6, 2.85):
        s.line([(600 + math.cos(i / 40 * math.tau) * r, -64 + math.sin(i / 40 * math.tau) * r) for i in range(41)], .08, 190, .02)
    for i in range(14):
        a = math.pi / 2 + .42 + (math.tau - .84) * i / 13
        s.line([(600 + math.cos(a) * 7.2, -64 + math.sin(a) * 6.8), (600 + math.cos(a) * 7.2, -64.3 + math.sin(a) * 6.8)], .16, 235, .01)
    for u in (-1, 1):     # horns
        s.line([(600 + u * .2, -70.6), (600 + u * .9, -71.4), (600 + u * 1.5, -70.9), (600 + u * 1.3, -70.2)], .2, 240, .02)
    box(623.4, -70, .5, 1.0)
    s.save("cult", 130)


def greatwood():
    """The Harrow Wood. The hidden place is not on it, and nobody drew the last trail to its end."""
    s = Sheet("greatwood")
    s.relief()
    line = Image.new("L", s.size, 0)
    d = ImageDraw.Draw(line)
    d.line([s.p(*q) for q in s.o["stream"]], fill=255, width=int(4.2 * s.k), joint="curve")
    c, r = s.p(926, 86), 6.0 * s.k
    d.ellipse([c[0] - r, c[1] - r, c[0] + r, c[1] + r], fill=255)
    s.water(np.asarray(line) > 127)
    s.road("assets/textures/harrow_road.png", 850, -126, 290, 232)
    r = np.random.default_rng(5)
    # the field: ears in rows, and the meadow's flowers
    s.tint(gaussian_filter(np.asarray(_box(s, 1029, 68, 1069, 100), np.float32) / 255, s.k * .4), (214, 176, 96), .55)
    for z in np.arange(69.5, 100, 2.2):
        for x in np.arange(1030.5, 1069, 1.9):
            if math.hypot(x - 1052, z - 86) > 3.4 and math.hypot(x - 1040, z - 78) > 1.6:
                u, v = x + r.normal(0, .15), z + r.normal(0, .15)
                s.line([(u, v + .6), (u, v - .7)], .16, 150, .02)
                s.line([(u - .45, v - .9), (u, v - .3), (u + .45, v - .9)], .16, 165, .02)
    s.line([(1040, 79.5), (1040, 75.5)], .35, 235, .02)
    s.line([(1038.3, 76.8), (1041.7, 76.8)], .35, 235, .02)
    for _ in range(150):
        a, q = r.random() * math.tau, 24 * math.sqrt(r.random())
        x, z = 938 + math.cos(a) * q, 78 + math.sin(a) * q
        if math.hypot(x - 926, z - 86) > 8 and s.at(s.lane, x, z) < -1.2:
            s.line([(x, z + .8), (x, z)], .14, 130, .02)
            for k in range(3):
                b = k * 2.1 + r.random()
                s.line([(x, z), (x + math.cos(b) * .55, z + math.sin(b) * .55)], .22, 175, .01)
    # trees: everywhere but there
    s.scatter(15000, lambda x, z: s.at(s.lane, x, z) > 2.4 and s.at(s.shut, x, z) < 16, 41, 4.3, (1.9, 2.9), .2)
    # the keep
    for ax, az, bx, bz, t in s.o["walls"]:
        if t < .3:
            continue
        s.line([(ax, az), (bx, bz)], 1.5, 240, .08, .8)
        s.line([(ax, az), (bx, bz)], .6, 60, .05, .8)
    # the windmill
    s.d.polygon([s.p(1016.8, 77), s.p(1023.2, 77), s.p(1021.9, 69), s.p(1018.1, 69)], fill=70)
    s.line([(1016.8, 77), (1018.1, 69), (1020, 66.6), (1021.9, 69), (1023.2, 77), (1016.8, 77)], .4, 240, .03)
    for k in range(4):
        a = .5 + k * math.pi / 2
        e = (1020 + math.cos(a) * 7, 69 + math.sin(a) * 7)
        s.line([(1020, 69), e], .35, 245, .03)
        n = (-math.sin(a) * 1.4, math.cos(a) * 1.4)
        s.line([(1020 + math.cos(a) * 2, 69 + math.sin(a) * 2), (1020 + math.cos(a) * 2 + n[0], 69 + math.sin(a) * 2 + n[1]), (e[0] + n[0], e[1] + n[1]), e], .2, 215, .03)
    s.house(912, -52, .64, 7.5, 5.6)
    # tents, stakes and a fire
    for x, z in ((1085.5, 32.5), (1090.5, 36.4), (1100.6, 27.5)):
        s.d.polygon([s.p(x - 2.6, z + 1.8), s.p(x + 2.6, z + 1.8), s.p(x, z - 2.4)], fill=60)
        s.line([(x - 2.6, z + 1.8), (x, z - 2.4), (x + 2.6, z + 1.8), (x - 2.6, z + 1.8)], .35, 240, .03)
        s.line([(x, z - 2.4), (x - .5, z + 1.8)], .22, 220, .03)
    for a in range(5):
        s.line([(1092, 28.5), (1092 + math.cos(-.4 - a * .58) * 1.5, 28.5 + math.sin(-.4 - a * .58) * 1.9)], .3, 240, .02)
    # the bridge
    x = [q[0] for q in s.o["stream"] if int(q[1]) == 7][0]
    for k in range(9):
        s.line([(x - 3.4 + k * .85, 5.3), (x - 3.4 + k * .85, 8.7)], .35, 225, .03)
    s.save("greatwood", 140)


def _box(s, x0, z0, x1, z1):
    im = Image.new("L", s.size, 0)
    ImageDraw.Draw(im).polygon([s.p(x0, z0), s.p(x1, z0), s.p(x1, z1), s.p(x0, z1)], fill=255)
    return im


for f in (village, shore, lair, hollow, burrow, cult, greatwood):
    if len(sys.argv) < 4 or f.__name__ in sys.argv[3]:
        f()
