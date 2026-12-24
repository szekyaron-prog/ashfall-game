"""Bakes the engraved relief of the dice, the tray and the roll frame (all original art).

    python3 tools/dice/bake_dice.py            # writes assets/dice/*.png

Every texture packs: R, G = normal (OpenGL, +Y up), B = raised metal or enamel, A = occlusion.
A dice atlas is 5 x 4 cells: 0-11 the faces 1-12 of the d12, 12-17 the faces 1-6 of the d6.
Colours are not baked: shaders/dice.gdshader paints them, so one relief serves many styles.
"""
import math
import os
import sys
from multiprocessing import Pool

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
OUT = os.path.join(ROOT, "assets", "dice")
FONTS = os.path.join(ROOT, "assets", "fonts")
CELL = 512
SS = 3            # drawn larger, then shrunk
FIT = 0.95        # corner of the face, as a part of half a cell (die_mesh.gd uses the same)


class Pen:
    """Draws in face units: the middle is 0,0, the top corner 0,1, y up."""

    def __init__(self, px, fit):
        self.n = px * SS
        self.k = self.n / 2 * fit
        self.im = Image.new("L", (self.n, self.n), 0)
        self.d = ImageDraw.Draw(self.im)

    def p(self, x, y):
        return (self.n / 2 + x * self.k, self.n / 2 - y * self.k)

    def stroke(self, pts, w, taper=0.0, ink=255):
        """Round brush along the points. taper: how thin it ends (0 keeps the width)."""
        pts = [np.array(q, float) for q in pts]
        n = len(pts)
        for i in range(n - 1):
            a, b = pts[i], pts[i + 1]
            steps = max(1, int(np.hypot(*(b - a)) * self.k / 2))
            for s in range(steps):
                f = (i + s / steps) / max(1, n - 1)
                x, y = self.p(*(a + (b - a) * s / steps))
                r = w * self.k / 2 * (1 - taper * f)
                self.d.ellipse((x - r, y - r, x + r, y + r), fill=ink)

    def poly(self, pts, ink=255):
        self.d.polygon([self.p(*q) for q in pts], fill=ink)

    def disc(self, x, y, r, ink=255):
        x, y = self.p(x, y)
        r *= self.k
        self.d.ellipse((x - r, y - r, x + r, y + r), fill=ink)

    def ring(self, r, w):
        self.disc(0, 0, r + w / 2)
        self.disc(0, 0, r - w / 2, 0)


def turn(pts, a):
    c, s = math.cos(a), math.sin(a)
    return [(x * c - y * s, x * s + y * c) for x, y in pts]


def ngon(n, r):
    return turn([(-math.sin(math.tau * i / n) * r, math.cos(math.tau * i / n) * r) for i in range(n)], 0)


def spiral(cx, cy, r, a0, turns, side):
    out = []
    for i in range(46):
        f = i / 45
        a = a0 + side * f * turns * math.tau
        q = r * (1 - f) ** 0.8 + 0.012
        out.append((cx + math.cos(a) * q, cy + math.sin(a) * q))
    return out


def around(n, draw):
    """Repeats a motif at each corner, with its mirror image."""
    for i in range(n):
        for m in (1, -1):
            draw(lambda pts: turn([(x * m, y) for x, y in pts], math.tau * i / n), m)


def frame(pen, n, outer, width):
    pen.poly(ngon(n, outer))
    pen.poly(ngon(n, outer - width / math.cos(math.pi / n)), 0)


def filigree(pen, n):
    ap = math.cos(math.pi / n)
    frame(pen, n, 0.95, 0.035)
    c = 0.665 if n == 5 else 0.70

    def motif(put, m):
        # a pair of volutes under the corner, a leaf between them, a tendril toward the next corner
        pen.stroke(put(spiral(0.115, c - 0.015, 0.088, math.pi * 0.75, 1.35, -1)), 0.036, 0.35)
        pen.stroke(put([(0.0, c + 0.17), (0.028, c + 0.12), (0.053, c + 0.047)]), 0.034)
        a1 = math.pi / n
        tail = []
        for i in range(24):
            f = i / 23
            a = 0.27 + (a1 - 0.33) * f
            r = 0.60 + 0.032 * math.sin(f * math.pi * 1.0) + (ap * 0.86 - 0.62) * f * 0.7
            tail.append((math.sin(a) * r, math.cos(a) * r))
        pen.stroke(put(tail), 0.03, 0.4)
        e = put([(math.sin(a1 - 0.0) * (ap * 0.5 + 0.275), math.cos(a1 - 0.0) * (ap * 0.5 + 0.275))])[0]
        pen.disc(e[0], e[1], 0.024)
    around(n, motif)
    for i in range(n):
        leaf = turn([(0, c - 0.12), (0.03, c - 0.045), (0, c + 0.05), (-0.03, c - 0.045)], math.tau * i / n)
        pen.poly(leaf)
    pen.ring(0.475, 0.04)
    return 0.43


def thorns(pen, n):
    frame(pen, n, 0.95, 0.022)
    # two briars woven around the number
    for s in range(2):
        pts, k = [], 2 * n
        for i in range(361):
            a = math.tau * i / 360
            r = 0.585 + 0.062 * math.sin(k * a + s * math.pi) + 0.02 * math.cos(n * a)
            pts.append((math.sin(a) * r, math.cos(a) * r))
        pen.stroke(pts, 0.036)
        for j in range(k * 2):
            i = int((j + 0.25) * 360 / (k * 2))
            a = math.tau * i / 360
            r = math.hypot(*pts[i])
            out = 1 if math.sin(k * a + s * math.pi) > 0 else -1
            b = a + 0.07
            pen.poly([(math.sin(a - 0.035) * r, math.cos(a - 0.035) * r), (math.sin(a + 0.045) * r, math.cos(a + 0.045) * r),
                      (math.sin(b) * (r + out * 0.1), math.cos(b) * (r + out * 0.1))])
    for i in range(n):  # a long thorn into each corner
        pen.poly(turn([(-0.045, 0.70), (0.045, 0.70), (0.0, 0.88)], math.tau * i / n))
        pen.poly(turn([(-0.012, 0.70), (0.16, 0.655), (0.03, 0.735)], math.tau * i / n))
        pen.poly(turn([(0.012, 0.70), (-0.16, 0.655), (-0.03, 0.735)], math.tau * i / n))
    return 0.47


def runes(pen, n):
    ap = math.cos(math.pi / n)
    frame(pen, n, 0.95, 0.028)
    pen.poly(ngon(n, 0.70), 255)
    pen.poly(ngon(n, 0.665), 0)
    r = np.random.default_rng(7)
    mid = ap * 0.81
    side = 0.70 * math.sin(math.pi / n)
    for i in range(n):
        # invented letters: a stave with one or two slanted twigs
        cnt = 5
        for j in range(cnt):
            x = (j - (cnt - 1) / 2) * side * 0.36
            h = 0.042
            marks = [[(x, mid - h), (x, mid + h)]]
            for _ in range(r.integers(1, 3)):
                y0 = r.uniform(-h, h * 0.6)
                w = r.choice([-1, 1]) * 0.036
                marks.append([(x, mid + y0), (x + w, mid + y0 + r.choice([-1, 1]) * 0.032)])
            for s in marks:
                pen.stroke(turn(s, math.tau * (i + 0.5) / n), 0.017)
        pen.poly(turn([(0, 0.88), (0.03, 0.81), (0, 0.74), (-0.03, 0.81)], math.tau * i / n))
    return 0.47


def plain(pen, n):
    frame(pen, n, 0.93, 0.02)
    return 0.62


PATTERNS = {"filigree": filigree, "thorns": thorns, "runes": runes, "plain": plain}


def number(pen, s, room):
    size = int(pen.k * room * (1.75 if len(s) == 1 else 1.5))
    f = ImageFont.truetype(os.path.join(FONTS, "cormorant_bold.ttf"), size)
    f_dot = s in ("6", "9")
    x0, y0, x1, y1 = pen.d.textbbox((0, 0), s, font=f, features=["lnum"])
    lift = -0.045 * pen.k * room / 0.45 if f_dot else 0
    at = (pen.n / 2 - (x0 + x1) / 2, pen.n / 2 - (y0 + y1) / 2 + lift)
    pen.d.text(at, s, font=f, fill=255, features=["lnum"], stroke_width=int(pen.k * 0.008), stroke_fill=255)
    if f_dot:  # tells 6 from 9
        y = pen.n / 2 + (y1 - y0) / 2 + lift + pen.k * 0.05
        w = (x1 - x0) * 0.42
        pen.d.rounded_rectangle((pen.n / 2 - w, y, pen.n / 2 + w, y + pen.k * 0.03), pen.k * 0.015, fill=255)


def relief(ink, slope, depth, rough=0.0, seed=1):
    """Ink (0-1, supersampled) to packed normal, mask and occlusion."""
    inside = nd.distance_transform_edt(ink > 0.5) - nd.distance_transform_edt(ink <= 0.5)
    h = np.clip(inside / (slope * SS) * 0.5 + 0.5, 0, 1)
    h = h * h * (3 - 2 * h)
    # a soft crown, so wide strokes are rounded and not flat
    h += 0.28 * (1 - np.exp(-np.maximum(inside, 0) / (slope * SS * 2.2)))
    H = h.shape[0] // SS
    small = h.reshape(H, SS, H, SS).mean((1, 3))
    if rough:
        r = np.random.default_rng(seed)
        small = small + rough * nd.gaussian_filter(r.standard_normal((H, H)), 1.2) + rough * 3 * nd.gaussian_filter(r.standard_normal((H, H)), 5)
    small = nd.gaussian_filter(small, 0.6)
    gy, gx = np.gradient(small * depth)
    nx, ny = -gx, gy
    l = np.sqrt(nx * nx + ny * ny + 1)
    mask = np.clip(ink, 0, 1).reshape(H, SS, H, SS).mean((1, 3))
    ao = np.clip(1 - 1.5 * np.maximum(0, nd.gaussian_filter(small, 5) - small), 0, 1) * np.clip(1 - 0.8 * np.maximum(0, nd.gaussian_filter(small, 14) - small), 0, 1)
    out = np.stack([nx / l * 0.5 + 0.5, ny / l * 0.5 + 0.5, mask, ao], -1)
    return (out * 255 + 0.5).astype(np.uint8)


def atlas(name):
    im = np.zeros((CELL * 4, CELL * 5, 4), np.uint8)
    im[:] = (128, 128, 0, 255)
    for i in range(18):
        n, s = (5, str(i + 1)) if i < 12 else (4, str(i - 11))
        pen = Pen(CELL, FIT)
        room = PATTERNS[name](pen, n)
        number(pen, s, room)
        a = np.asarray(pen.im, np.float32) / 255
        r, c = i // 5, i % 5
        im[r * CELL:(r + 1) * CELL, c * CELL:(c + 1) * CELL] = relief(a, 3.5, 5.0)
    Image.fromarray(im, "RGBA").save(os.path.join(OUT, "relief_%s.png" % name))


def tray():
    """Tooled leather: a sun on Hope's side, a thorned moon on Fear's, a ring of thorns around both."""
    pen = Pen(1024, 0.98)
    for r, w in ((0.955, 0.012), (0.925, 0.005), (0.78, 0.005), (0.755, 0.01)):
        t = Pen(1024, 0.98)
        t.ring(r, w)
        pen.im.paste(255, mask=t.im)
    pts = [(math.sin(a) * (0.852 + 0.028 * math.sin(a * 24)), math.cos(a) * (0.852 + 0.028 * math.sin(a * 24))) for a in np.linspace(0, math.tau, 1441)]
    pen.stroke(pts, 0.012)
    for j in range(48):
        a = math.tau * (j + 0.5) / 48
        out = 1 if math.sin(a * 24) > 0 else -1
        r = 0.852 + 0.028 * math.sin(a * 24)
        pen.poly([(math.sin(a - 0.014) * r, math.cos(a - 0.014) * r), (math.sin(a + 0.014) * r, math.cos(a + 0.014) * r), (math.sin(a + 0.03) * (r + out * 0.036), math.cos(a + 0.03) * (r + out * 0.036))])
    for cx, moon in ((-0.36, False), (0.36, True)):
        t = Pen(1024, 0.98)
        t.disc(cx, 0, 0.268)
        t.disc(cx, 0, 0.258, 0)
        if moon:
            t.disc(cx, 0, 0.15)
            t.disc(cx + 0.055, 0.035, 0.125, 0)
        else:
            t.disc(cx, 0, 0.085)
            t.disc(cx, 0, 0.07, 0)
            t.disc(cx, 0, 0.03)
        for j in range(16):
            a = math.tau * j / 16
            lo, hi = (0.175, 0.24) if moon else (0.105, 0.24 if j % 2 == 0 else 0.18)
            w = 0.05 if moon else 0.09
            tip = a + (0.12 if moon else 0.0)
            t.poly([(cx + math.sin(a - w) * lo, math.cos(a - w) * lo), (cx + math.sin(a + w) * lo, math.cos(a + w) * lo), (cx + math.sin(tip) * hi, math.cos(tip) * hi)])
        pen.im.paste(255, mask=t.im)
    ink = 1 - np.asarray(pen.im, np.float32) / 255   # pressed in, not raised
    out = relief(ink, 2.5, 4.0, 0.10, 99)
    out[..., 2] = 255 - out[..., 2]
    Image.fromarray(out, "RGBA").save(os.path.join(OUT, "tray.png"))


# ---------------- the roll frame ----------------
W, H = 900, 1000      # design size; baked at K times that
K = 1.5


def outline(grow):
    """Mask of the panel: straight sides, a wide lobe above and below, bites out of the corners."""
    s = 2
    w, h = int(W * K * s), int(H * K * s)
    im = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(im)
    u = K * s

    def disc(x, y, r, ink):
        d.ellipse(((x - r) * u, (y - r) * u, (x + r) * u, (y + r) * u), fill=ink)
    d.rectangle(((50 - grow) * u, (130 - grow) * u, (850 + grow) * u, (870 + grow) * u), fill=255)
    for x in (50, 850):
        for y in (130, 870):
            disc(x, y, 62 - grow, 0)
    for sgn, yb in ((1, 130), (-1, 870)):
        r = 400
        cy = yb + sgn * (r - 104)
        lobe = Image.new("L", (w, h), 0)
        ld = ImageDraw.Draw(lobe)
        g = r + grow
        ld.ellipse(((450 - g) * u, (cy - g) * u, (450 + g) * u, (cy + g) * u), fill=255)
        top = (0, 0, w, int((yb + 2) * u)) if sgn > 0 else (0, int((yb - 2) * u), w, h)
        im.paste(255, (top[0], top[1]), lobe.crop(top))
    return np.asarray(im.resize((w // s, h // s), Image.BOX), np.float32) / 255


def gold(height, mask, seed=3):
    """Lights a height map as old gold: warm from above left, dark in the hollows."""
    r = np.random.default_rng(seed)
    grain = nd.gaussian_filter(r.standard_normal(height.shape), 1.0) * 0.10 + nd.gaussian_filter(r.standard_normal(height.shape), 14) * 1.6
    gy, gx = np.gradient(height + grain * 0.35)
    n = np.stack([-gx, -gy, np.full_like(gx, 0.75)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    key = np.clip(n @ (np.array([-0.45, -0.75, 0.55]) / 1.034), 0, 1)
    back = np.clip(n @ (np.array([0.5, 0.75, 0.3]) / 0.95), 0, 1)
    base = np.array([0.56, 0.39, 0.17])
    c = base * (0.16 + 0.95 * key[..., None]) + np.array([1.0, 0.83, 0.52]) * (key[..., None] ** 9) * 0.75 + np.array([0.35, 0.08, 0.05]) * back[..., None] * 0.35
    c *= (0.86 + 0.5 * np.clip(grain, -0.4, 0.4))[..., None]
    return np.clip(c, 0, 1), mask


def bake_frame():
    h, w = int(H * K), int(W * K)
    big = outline(0)
    sd = (nd.distance_transform_edt(big > 0.5) - nd.distance_transform_edt(big <= 0.5)) / K   # + inside
    # night-blue to plum ground, darker toward the rim
    yy, xx = np.mgrid[0:h, 0:w]
    r = np.random.default_rng(5)
    cloud = nd.gaussian_filter(r.standard_normal((h // 4, w // 4)), 14)
    cloud = nd.zoom(cloud / np.abs(cloud).max(), 4, order=1)[:h, :w]
    cloud = np.pad(cloud, ((0, h - cloud.shape[0]), (0, w - cloud.shape[1])), mode="edge")
    f = (yy / h)[..., None]
    ground = np.array([12, 11, 17]) / 255 * (1 - f) + np.array([22, 11, 17]) / 255 * f
    ground = ground * (0.8 + 0.45 * cloud[..., None]) * np.clip(0.45 + sd / 130, 0, 1)[..., None]
    # faint engraved star behind the difficulty
    im = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(im)
    cx, cy = 450 * K, 172 * K
    for q in (112, 118, 196):
        d.ellipse((cx - q * K, cy - q * K, cx + q * K, cy + q * K), outline=255, width=2)
    for j in range(24):
        a = math.tau * j / 24
        lo, hi = 118 * K, (196 if j % 2 == 0 else 150) * K
        d.line((cx + math.sin(a) * lo, cy - math.cos(a) * lo, cx + math.sin(a) * hi, cy - math.cos(a) * hi), fill=255, width=2)
    star = np.asarray(im, np.float32)[..., None] / 255 * (sd > 14)[..., None]
    ground = ground + star * np.array([0.10, 0.075, 0.045])

    # metal: a rounded outer rail, a thin inner wire
    metal = np.zeros((h, w), np.float32)

    def rail(dist, width, tall):
        t = np.clip(1 - (dist / (width / 2)) ** 2, 0, 1)
        return np.sqrt(t) * tall * K
    metal = np.maximum(metal, rail(sd - 3.5, 7, 4.2))
    metal = np.maximum(metal, rail(sd - 12.5, 2.4, 1.6))

    pen = Image.new("L", (w * 2, h * 2), 0)
    d = ImageDraw.Draw(pen)
    u = K * 2

    def brush(pts, wd, taper=0.0):
        n = len(pts)
        for i in range(n - 1):
            (x0, y0), (x1, y1) = pts[i], pts[i + 1]
            st = max(1, int(math.hypot(x1 - x0, y1 - y0) * u / 2))
            for s in range(st):
                q = (i + s / st) / (n - 1)
                x, y = (x0 + (x1 - x0) * s / st) * u, (y0 + (y1 - y0) * s / st) * u
                rr = wd * u / 2 * (1 - taper * q)
                d.ellipse((x - rr, y - rr, x + rr, y + rr), fill=255)
    # thorned hooks that stand off the corners
    for mx in (1, -1):
        for my in (1, -1):
            def P(x, y):
                return (450 + mx * (x - 450), 500 + my * (y - 500))
            arc = [P(50 + 86 * math.cos(a), 130 - 86 * math.sin(a)) for a in np.linspace(-0.05, math.pi / 2 + 0.05, 40)]
            # the rail's own bite is concave; this one mirrors it further out
            out = [P(18 + 0 * t, 330 - 150 * t) for t in np.linspace(0, 1, 20)] + [P(18 + 62 * (1 - math.cos(a)), 180 - 74 * math.sin(a)) for a in np.linspace(0, math.pi / 2, 24)]
            brush(out, 5, 0.55)
            out2 = [P(250 - 150 * t, 34 + 2 * math.sin(t * 3)) for t in np.linspace(0, 1, 20)] + [P(100 - 60 * math.sin(a), 34 + 58 * (1 - math.cos(a))) for a in np.linspace(0, math.pi / 2, 24)]
            brush(out2, 5, 0.55)
            brush([P(18, 330), P(9, 352), P(18, 374), P(27, 352), P(18, 330)], 3)
            brush([P(18, 262), P(4, 244)], 6, 0.9)
            brush([P(18, 222), P(33, 206)], 6, 0.9)
            brush([P(196, 35), P(178, 20)], 6, 0.9)
            brush([P(158, 35), P(142, 50)], 6, 0.9)
            sp = [P(44 + 15 * (1 - t) * math.cos(t * 8.6), 98 + 15 * (1 - t) * math.sin(t * 8.6)) for t in np.linspace(0, 0.95, 50)]
            brush(sp, 4, 0.4)
    # the bar under the difficulty: a braid between two spear ends, a boss in the middle
    y = 372
    for s in (0, math.pi):
        brush([(70 + 760 * t, y + 6 * math.sin(t * 760 / 15 + s)) for t in np.linspace(0, 1, 1200)], 4)
    for yy2 in (y - 13, y + 13):
        brush([(62, yy2), (838, yy2)], 3)
    for mx in (1, -1):
        def Q(x, yv):
            return (450 + mx * (x - 450), yv)
        d.polygon([tuple(np.array(Q(*p)) * u) for p in ((30, y), (56, y - 22), (74, y), (56, y + 22))], fill=255)
        brush([Q(56, y - 22), Q(66, y - 34)], 6, 0.8)
        brush([Q(56, y + 22), Q(66, y + 34)], 6, 0.8)
    d.polygon([tuple(np.array(p) * u) for p in ((416, y), (450, y - 30), (484, y), (450, y + 30))], fill=255)
    ink = np.asarray(pen.resize((w, h), Image.BOX), np.float32) / 255
    dist = nd.distance_transform_edt(np.asarray(pen) > 127)
    dist = dist.reshape(h, 2, w, 2).mean((1, 3)) / 2
    orn = np.sqrt(np.clip(dist / (4.5 * K), 0, 1)) * 5.0 * K
    metal = np.maximum(metal, orn)
    cover = np.clip(np.maximum(np.clip(metal / 1.2, 0, 1) * (np.abs(sd - 7) < 9), ink), 0, 1)
    c, _ = gold(nd.gaussian_filter(metal, 0.7), cover)
    # a red stone in the boss
    g = Image.new("L", (w * 2, h * 2), 0)
    ImageDraw.Draw(g).polygon([tuple(np.array(p) * u) for p in ((428, y), (450, y - 19), (472, y), (450, y + 19))], fill=255)
    gem = np.asarray(g.resize((w, h), Image.BOX), np.float32)[..., None] / 255
    lit = np.clip(1.1 - ((xx / K - 443) ** 2 + (yy / K - (y - 6)) ** 2) / 300, 0.12, 1)[..., None]
    c = c * (1 - gem) + gem * np.array([0.62, 0.05, 0.05]) * lit + gem * (lit > 0.98) * 0.25

    shade = nd.gaussian_filter(cover, 4)
    a_ground = np.clip(sd + 0.5, 0, 1) * 0.965
    # a soft-edged window: the 3D table is drawn under the frame and shows through here
    px = np.abs(xx / K - 450) / 388
    py = np.abs(yy / K - 602) / 214
    win = np.clip((px ** 5 + py ** 5) ** 0.2, 0, 1)
    win = np.clip((1 - win) / 0.17, 0, 1)
    a_ground *= 1 - win * win * (3 - 2 * win)
    rgb = ground * (1 - 0.6 * shade[..., None])
    a_ground = np.maximum(a_ground, np.clip(shade * 1.3, 0, 0.8) * (sd > 0))
    a = cover + a_ground * (1 - cover)
    halo = nd.gaussian_filter(np.maximum(np.clip(sd, 0, 1), cover), 9) * 0.75 * np.clip(1 - sd, 0, 1)      # a soft dark shadow around it all
    rgb = (c * cover[..., None] + rgb * (a_ground * (1 - cover))[..., None]) / np.maximum(a, 1e-4)[..., None]
    a2 = a + halo * (1 - a)
    rgb = rgb * (a / np.maximum(a2, 1e-4))[..., None]
    out = np.concatenate([rgb, a2[..., None]], -1)
    Image.fromarray((np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(OUT, "frame.png"))


def bake(name):
    if name == "tray":
        tray()
    elif name == "frame":
        bake_frame()
    else:
        atlas(name)
    return name


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    want = sys.argv[1:] or list(PATTERNS) + ["tray", "frame"]
    with Pool(min(len(want), os.cpu_count())) as pool:
        for w_ in pool.imap_unordered(bake, want):
            print("baked", w_)
