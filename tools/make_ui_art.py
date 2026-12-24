"""Carves the metal, parchment and brush pieces of the interface: height fields lit like bronze.
python3 tools/make_ui_art.py assets/ui"""
import math, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import gaussian_filter, zoom, distance_transform_edt

OUT = sys.argv[1]
SS = 4
rng = np.random.default_rng(3)


def cloud(h, w, size, seed):
    r = np.random.default_rng(seed)
    return zoom(r.random((int(h / size) + 4, int(w / size) + 4), np.float32), size, order=3)[:h, :w]


def mask(w, h, draw):
    im = Image.new("L", (w * SS, h * SS), 0)
    draw(ImageDraw.Draw(im), SS)
    return np.asarray(im, np.float32) / 255


def dome(m, r):
    """Height of a shape whose edges are rounded off over r pixels."""
    d = np.clip(distance_transform_edt(m > 0.5) / (r * SS), 0, 1)
    return np.sqrt(1 - (1 - d) ** 2) * r * SS


def light(high, alpha, base=(128, 92, 48), seed=1, wear=1.0, shine=1.0):
    """Lights a height field from the upper left; dirt stays in the hollows, edges are rubbed bright."""
    h, w = high.shape
    rough = cloud(h, w, 9, seed) * 1.6 + cloud(h, w, 3, seed + 1) * 0.7
    hf = high + rough * 1.1 * wear
    gy, gx = np.gradient(gaussian_filter(hf, 1.2))
    n = np.dstack([-gx, -gy, np.full_like(gx, 1.1)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    L = np.array([-0.45, -0.68, 0.58]); L /= np.linalg.norm(L)
    H = L + np.array([0, 0, 1]); H /= np.linalg.norm(H)
    dif = np.clip(n @ L, 0, 1)
    spec = np.clip(n @ H, 0, 1) ** 26 * 0.75 * shine
    hollow = np.clip((gaussian_filter(high, 5 * SS / 4) - high) / (3.0 * SS) + 0.35, 0, 1)
    patina = np.clip(cloud(h, w, 46, seed + 2) * 1.2 - 0.25, 0, 1)
    col = np.array(base, np.float32) * (0.75 + 0.4 * patina[..., None])
    col = col * (1 - 0.72 * hollow[..., None] * wear) + np.array([14, 10, 8]) * 0.5 * hollow[..., None]
    out = col * (0.24 + 1.15 * dif[..., None]) + np.array([255, 222, 160]) * spec[..., None]
    return np.dstack([np.clip(out, 0, 255), alpha * 255])


def save(name, rgba, shadow=0):
    h, w = rgba.shape[:2]
    im = Image.fromarray(np.clip(rgba, 0, 255).astype(np.uint8), "RGBA")
    # premultiplied shrink, so no dark fringe
    a = np.asarray(im, np.float32); a[..., :3] *= a[..., 3:] / 255
    small = [np.asarray(Image.fromarray(a[..., i]).resize((w // SS, h // SS), Image.BOX)) for i in range(4)]
    s = np.dstack(small); s[..., :3] /= np.maximum(s[..., 3:] / 255, 1e-3)
    if shadow:
        sh = gaussian_filter(np.roll(s[..., 3], 2, 0), shadow) * 0.8
        A = s[..., 3] / 255; B = sh / 255 * (1 - A)
        s = np.dstack([s[..., :3] * (A / np.maximum(A + B, 1e-3))[..., None], (A + B) * 255])
    Image.fromarray(np.clip(s, 0, 255).astype(np.uint8), "RGBA").save(f"{OUT}/{name}.png")
    print(name, w // SS, h // SS)


def curl(d, s, cx, cy, r, turns, a0, dirn, w0, w1):
    n = 90
    for i in range(n):
        t = i / n
        a = a0 + dirn * turns * math.tau * t
        q = r * (1 - t) ** 0.85
        x, y, w = cx + math.cos(a) * q, cy + math.sin(a) * q, w0 + (w1 - w0) * t
        d.ellipse([(x - w) * s, (y - w) * s, (x + w) * s, (y + w) * s], fill=255)


def rail(name, w, h, rows, end=46):
    """A long carved frame with windows in it: rows = [(y0, y1)], curls and a boss at both ends."""
    pad = 10
    x0, x1, y0, y1 = end, w - end, pad, h - pad

    def body(d, s):
        d.rounded_rectangle([x0 * s, y0 * s, x1 * s, y1 * s], 7 * s, fill=255)
        for sx in (0, 1):
            f = (lambda x: x) if sx == 0 else (lambda x: w - x)
            m = h / 2
            pts = [(f(x0 + 10), y0), (f(x0 - 14), y0 + 5), (f(x0 - 30), m - 7), (f(x0 - 40), m), (f(x0 - 30), m + 7), (f(x0 - 14), y1 - 5), (f(x0 + 10), y1)]
            d.polygon([(a * s, b * s) for a, b in pts], fill=255)

    def holes(d, s):
        for a, b in rows:
            d.rounded_rectangle([(x0 + 14) * s, a * s, (x1 - 14) * s, b * s], 3 * s, fill=255)

    def orn(d, s):
        for sx in (0, 1):
            f = (lambda x: x) if sx == 0 else (lambda x: w - x)
            q = 1 if sx == 0 else -1
            curl(d, s, f(x0 - 3), h * 0.33, 10, 1.4, 0 if q > 0 else math.pi, -q, 2.6, 1.0)
            curl(d, s, f(x0 - 3), h * 0.67, 10, 1.4, 0 if q > 0 else math.pi, q, 2.6, 1.0)
            d.ellipse([(f(x0 - 26) - 5) * s, (h / 2 - 5) * s, (f(x0 - 26) + 5) * s, (h / 2 + 5) * s], fill=255)
        x = x0 + 30
        while x < x1 - 26:   # beading along both edges
            for y in (y0 + 3.6, y1 - 3.6):
                d.ellipse([(x - 1.7) * s, (y - 1.7) * s, (x + 1.7) * s, (y + 1.7) * s], fill=255)
            x += 9

    b, o, r = mask(w, h, body), mask(w, h, holes), mask(w, h, orn)
    solid = b * (1 - o)
    high = dome(solid, 6) + dome(r, 2.4) * 1.5
    img = light(high, solid, seed=len(name))
    # the windows get a dark sunken floor
    ins = distance_transform_edt(o > 0.5) / SS
    floor = np.dstack([np.full_like(b, v) for v in (15, 11, 10)]) * (0.45 + 0.55 * np.clip(ins / 5, 0, 1))[..., None]
    k = o[..., None]
    img = np.dstack([img[..., :3] * (1 - k) + floor * k, np.maximum(solid, o * 0.86) * 255])
    save(name, img, 3)


def ring(name, d_, inner, teeth=0):
    c = d_ / 2

    def body(d, s):
        d.ellipse([8 * s, 8 * s, (d_ - 8) * s, (d_ - 8) * s], fill=255)

    def hole(d, s):
        d.ellipse([(c - inner) * s, (c - inner) * s, (c + inner) * s, (c + inner) * s], fill=255)

    def orn(d, s):
        for i in range(teeth):
            a = math.tau * i / teeth
            r = (inner + c - 8) / 2
            x, y = c + math.cos(a) * r, c + math.sin(a) * r
            d.ellipse([(x - 1.5) * s, (y - 1.5) * s, (x + 1.5) * s, (y + 1.5) * s], fill=255)

    b, o, r = mask(d_, d_, body), mask(d_, d_, hole), mask(d_, d_, orn)
    solid = b * (1 - o)
    img = light(dome(solid, 4) + dome(r, 1.6) * 1.2, solid, seed=d_)
    yy, xx = np.mgrid[0:d_ * SS, 0:d_ * SS] / SS - c
    f = np.clip(1.15 - np.hypot(xx + inner * .3, yy + inner * .35) / inner * .8, .1, 1)
    floor = np.array([52, 38, 30])[None, None] * f[..., None]
    k = o[..., None]
    save(name, np.dstack([img[..., :3] * (1 - k) + floor * k, b * 255]), 3)


def gem(name, size, socket):
    """Point of Hope or Stress. The stone is light grey, the game tints it."""
    c = size / 2

    def dia(r):
        return lambda d, s: d.polygon([(c * s, (c - r) * s), ((c + r * .82) * s, c * s), (c * s, (c + r) * s), ((c - r * .82) * s, c * s)], fill=255)
    if socket:
        b, o = mask(size, size, dia(c - 5)), mask(size, size, dia(c - 10.5))
        solid = b * (1 - o)
        img = light(dome(solid, 2.4), solid, seed=5)
        k = o[..., None]
        save(name, np.dstack([img[..., :3] * (1 - k) + np.array([10, 8, 8]) * k, b * 255]), 2)
        return
    m = mask(size, size, dia(c - 10.5))
    yy, xx = np.mgrid[0:size * SS, 0:size * SS] / SS - c
    r = c - 10.5
    # four facets round a small flat table
    face = np.where(yy < 0, np.where(xx < 0, 1.0, .74), np.where(xx < 0, .56, .36))
    table = (np.abs(xx) / .82 + np.abs(yy)) < r * .45
    face = np.where(table, .82, face)
    edge = np.abs((np.abs(xx) / .82 + np.abs(yy)) - r * .45) < .5
    face = np.where(edge, 1.0, face)
    glint = np.exp(-(((xx + r * .28) / 1.7) ** 2 + ((yy + r * .34) / 1.5) ** 2))
    v = np.clip(face * 225 + glint * 120, 0, 255)
    save(name, np.dstack([v, v, v, m * 255]))


def brush():
    """One dry stroke of white paint: the chosen line in the menu."""
    w, h = 560, 72
    W, H = w * 2, h * 2
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    hair = gaussian_filter(np.random.default_rng(1).random((H, W), np.float32), (0.9, 60))
    hair = (hair - hair.mean()) / hair.std()
    u, v = xx / W, (yy - H / 2) / (H / 2)
    row = np.random.default_rng(2).random(H)
    row = gaussian_filter(row, 1.6); row = (row - row.min()) / (row.max() - row.min())
    left, right = 0.02 + 0.055 * row, 0.985 - 0.10 * gaussian_filter(np.random.default_rng(4).random(H), 1.4)
    body = np.clip((u - left[:, None]) * 60, 0, 1) * np.clip((right[:, None] - u) * 60, 0, 1)
    wavy = (cloud(H, W, 60, 6) - .5) * .22
    edge = np.clip((0.80 + wavy - np.abs(v)) * 9, 0, 1)
    dry = np.clip(1.35 + hair * .55 - np.clip((u - .55) * 1.7, 0, 1) - np.clip(np.abs(v) * 1.1 - .45, 0, 1), 0, 1)
    a = body * edge * dry
    im = np.dstack([np.full_like(a, 238), np.full_like(a, 231), np.full_like(a, 217), a * 245])
    Image.fromarray(im.astype(np.uint8), "RGBA").resize((w, h), Image.LANCZOS).save(f"{OUT}/brush.png")
    print("brush")


def page():
    """The sheet the journal is written on."""
    w, h = 1180, 850
    a = cloud(h, w, 190, 1) * .5 + cloud(h, w, 61, 2) * .3 + cloud(h, w, 17, 3) * .2
    fibre = gaussian_filter(rng.random((h, w), np.float32), (.6, 3.5)) - .5
    v = np.clip(.86 + (a - .5) * .26 + fibre * .3, 0, 1)[..., None]
    im = np.array([200, 176, 134], np.float32) * v + np.array([14, 8, 0], np.float32)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    d = np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, h - 1 - yy))
    torn = d - 9 - (cloud(h, w, 26, 8) - .5) * 14 - (cloud(h, w, 7, 9) - .5) * 5
    im *= (.5 + .5 * np.clip(torn / 58 + (cloud(h, w, 50, 10) - .5) * .4, 0, 1))[..., None]
    im += (np.exp(-((torn - 1.2) / 1.4) ** 2) * 34)[..., None]
    al = np.clip(torn + .5, 0, 1) * 255
    Image.fromarray(np.dstack([np.clip(im, 0, 255), al]).astype(np.uint8), "RGBA").save(f"{OUT}/page.webp", quality=88, method=4)
    print("page")


def slot():
    """An empty place for a thing: dark leather in a thin worn frame."""
    w, h = 96, 96
    b = mask(w, h, lambda d, s: d.rounded_rectangle([2 * s, 2 * s, (w - 2) * s, (h - 2) * s], 5 * s, fill=255))
    o = mask(w, h, lambda d, s: d.rounded_rectangle([5.2 * s, 5.2 * s, (w - 5.2) * s, (h - 5.2) * s], 3 * s, fill=255))
    solid = b * (1 - o)
    img = light(dome(solid, 1.8), solid, (112, 92, 66), 12)
    ins = distance_transform_edt(o > .5) / SS
    grain = cloud(h * SS, w * SS, 7, 14) * .5 + cloud(h * SS, w * SS, 22, 15) * .5
    f = np.dstack([np.full_like(b, q) for q in (31, 25, 22)]) * ((.35 + .65 * np.clip(ins / 16, 0, 1)) * (.7 + .6 * grain))[..., None]
    k = o[..., None]
    save("slot", np.dstack([img[..., :3] * (1 - k) + f * k, np.maximum(solid, o * .93) * 255]))


rail("gauge", 660, 86, [(19, 37), (43, 67)])
rail("compass", 640, 64, [(18, 46)])
ring("medal", 86, 29, 28)
gem("gem", 36, False)
gem("socket", 36, True)
brush(); page(); slot()
