"""Draws the village and road textures (numpy only): timber, end grain, field stones, mud,
and the two road maps with cart ruts, hoof prints and puddles.
python make_village_textures.py OUT_DIR [names...]"""
import sys, zlib, struct, numpy as np

OUT = sys.argv[1]
ONLY = sys.argv[2:]


def png(name, a):
    a = np.clip(a * 255 + 0.5, 0, 255).astype(np.uint8)
    h, w = a.shape[:2]
    c = 1 if a.ndim == 2 else a.shape[2]
    raw = np.zeros((h, w * c + 1), np.uint8)
    flat = a.reshape(h, w * c).astype(np.int16)
    raw[0, 1:] = flat[0]
    raw[1:, 0] = 2                       # filter: up
    raw[1:, 1:] = (flat[1:] - flat[:-1]) & 255
    ch = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    with open(f"{OUT}/{name}.png", "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + ch(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, {1: 0, 3: 2, 4: 6}[c], 0, 0, 0)) + ch(b"IDAT", zlib.compress(raw.tobytes(), 7)) + ch(b"IEND", b""))
    print(name, a.shape, flush=True)


def noise(h, w, fy, fx, seed, slope=1.8):
    """Seamless noise; fy, fx: the lowest frequencies, in waves over the picture."""
    r = np.random.default_rng(seed)
    f = np.fft.rfft2(r.standard_normal((h, w)))
    y = np.fft.fftfreq(h, 1 / h)[:, None] / fy
    x = np.fft.rfftfreq(w, 1 / w)[None, :] / fx
    d = np.sqrt(y * y + x * x)
    n = np.fft.irfft2(f * np.where(d < 0.7, 0, 1 / np.maximum(d, 0.7) ** slope), (h, w))
    return (n / n.std()).astype(np.float32)


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def normal(h, k):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k
    n = np.stack([-dx, dy, np.ones_like(h)], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True) * 0.5 + 0.5


def col(*c):
    return np.array(c, np.float32)


def mix(a, b, t):
    return a + (b - a) * t[..., None]


def timber():
    """Grain runs down the picture (V along the wood)."""
    N = 1024
    r = np.random.default_rng(3)
    v, u = np.mgrid[0:N, 0:N].astype(np.float32) / N
    uw = u + 0.012 * noise(N, N, 1, 2, 5)
    knot = np.zeros((N, N), np.float32)
    for i in range(9):
        cu, cv, s = r.random(), r.random(), r.uniform(0.012, 0.028)
        du = (u - cu + 0.5) % 1 - 0.5
        dv = (v - cv + 0.5) % 1 - 0.5
        e = np.exp(-(dv / (s * 4.5)) ** 2)
        uw += e * np.tanh(du / s) * s * 0.9 * np.exp(-np.abs(du) / (s * 5))
        d = np.sqrt((du / s) ** 2 + (dv / (s * 1.5)) ** 2)
        knot = np.maximum(knot, 1 - ss(0.6, 1.15, d + 0.1 * np.sin(d * 14)))
    p = noise(1, 4096, 1, 14, 7, 0.9)[0]
    at = lambda x: p[(x * 4096).astype(np.int32) % 4096]
    ring = at(uw)
    fib = noise(N, N, 3, 90, 11, 0.8)
    crack = np.abs(noise(N, N, 1.2, 22, 13, 2.6))
    gate = ss(0.2, 1.4, noise(N, N, 3, 5, 14))
    crack = (1 - ss(0.02, 0.09, crack)) * gate
    blot = noise(N, N, 2, 3, 17)
    h = 0.5 + 0.1 * ring + 0.07 * fib - 0.55 * crack - 0.15 * knot + 0.03 * blot
    t = np.clip(0.5 + 0.24 * ring + 0.14 * fib + 0.1 * blot, 0, 1)
    a = mix(col(0.23, 0.185, 0.145), col(0.56, 0.5, 0.42), t)
    grey = ss(-0.8, 1.2, noise(N, N, 2, 6, 19))
    a = mix(a, a.mean(-1, keepdims=True) * col(1.0, 1.0, 1.02), 0.65 * grey)
    a = mix(a, col(0.13, 0.085, 0.055), 0.75 * knot)
    a = mix(a, col(0.05, 0.042, 0.036), 0.9 * crack)
    png("timber_albedo", a)
    png("timber_normal", normal(h, 5.0))
    png("timber_rough", np.clip(0.78 + 0.1 * fib + 0.12 * crack - 0.05 * ring, 0.4, 1))


def endgrain():
    N = 512
    y, x = (np.mgrid[0:N, 0:N].astype(np.float32) + 0.5) / N * 2 - 1
    an = np.arctan2(y, x)
    n = noise(N, N, 2, 2, 31)
    d = np.sqrt((x + 0.06) ** 2 + (y - 0.04) ** 2) * (1 + 0.035 * n)
    p = noise(1, 2048, 1, 40, 32, 0.6)[0]
    ring = p[(d * 900).astype(int) % 2048]
    a = mix(col(0.3, 0.2, 0.115), col(0.62, 0.47, 0.3), np.clip(0.5 + 0.22 * ring + 0.07 * noise(N, N, 60, 60, 33, 0.5), 0, 1))
    r = np.random.default_rng(5)
    ck = np.zeros((N, N))
    for i in range(7):
        t = r.uniform(-np.pi, np.pi)
        w = np.abs((an - t + 0.05 * n + np.pi) % (2 * np.pi) - np.pi) * d
        ck = np.maximum(ck, (1 - ss(0.004, 0.022, w)) * ss(r.uniform(0.0, 0.5), 1.0, d + 0.2))
    a = mix(a, col(0.07, 0.045, 0.03), 0.85 * ck)
    a = mix(a, col(0.12, 0.09, 0.065), ss(0.86, 0.95, d))
    a *= (0.85 + 0.1 * noise(N, N, 2, 2, 35))[..., None]
    png("endgrain_albedo", a)
    png("endgrain_normal", normal(0.12 * ring - 0.8 * ck, 2.0))


def stones(name, count, seed, joint, sizes=(1.0, 1.0)):
    """Seamless field of stones from a warped cell pattern."""
    N = 1024
    r = np.random.default_rng(seed)
    g = int(np.sqrt(count))
    pts = (np.stack(np.meshgrid(np.arange(g), np.arange(g)), -1).reshape(-1, 2) + r.uniform(0.12, 0.88, (g * g, 2))) / g
    pts[:, 0] += ((pts[:, 1] * g).astype(int) % 2) * 0.5 / g
    y, x = np.mgrid[0:N, 0:N].astype(np.float32) / N
    x = x + 0.010 * noise(N, N, 5, 5, seed + 1)
    y = y + 0.010 * noise(N, N, 5, 5, seed + 2)
    d1 = np.full((N, N), 9.0, np.float32)
    d2 = d1.copy()
    idx = np.zeros((N, N), int)
    for i, (px, py) in enumerate(pts):
        dx = ((x - px + 0.5) % 1 - 0.5) * sizes[0]
        dy = ((y - py + 0.5) % 1 - 0.5) * sizes[1]
        d = np.sqrt(dx * dx + dy * dy)
        near = d < d1
        d2 = np.where(near, d1, np.minimum(d2, d))
        idx = np.where(near, i, idx)
        d1 = np.where(near, d, d1)
    e = (d2 - d1) * g
    n = noise(N, N, 9, 9, seed + 3, 1.3)
    fine = noise(N, N, 40, 40, seed + 4, 0.9)
    up = ss(joint, joint + 0.42, e + 0.03 * n)
    lift = r.uniform(0.6, 1.0, g * g)[idx]
    tilt = ((x * r.uniform(-1, 1, g * g)[idx] + y * r.uniform(-1, 1, g * g)[idx]) * g) % 1 * 0.0
    h = up * lift + 0.05 * n * up + 0.035 * fine + tilt
    warm = r.random(g * g)[idx]
    c = mix(col(0.36, 0.355, 0.34), col(0.36, 0.31, 0.25), warm) * r.uniform(0.6, 1.25, g * g)[idx][..., None]
    c = c * (1 + 0.13 * n + 0.1 * fine)[..., None]
    lich = ss(1.0, 1.9, noise(N, N, 14, 14, seed + 5, 1.2)) * up
    c = mix(c, col(0.42, 0.43, 0.36), 0.6 * lich)
    c = mix(col(0.1, 0.085, 0.068) * (1 + 0.2 * fine)[..., None], c, ss(0.05, 0.3, up))
    png(name + "_albedo", c)
    png(name + "_normal", normal(h, 9.0))


def mud():
    """Churned, sticky earth: clods, small stones, straw."""
    N = 1024
    r = np.random.default_rng(41)
    a1 = noise(N, N, 5, 5, 42, 1.7)
    a2 = noise(N, N, 22, 22, 43, 1.4)
    a3 = noise(N, N, 70, 70, 44, 0.8)
    clod = np.abs(noise(N, N, 13, 13, 45, 1.6))
    h = 0.35 * a1 + 0.22 * a2 + 0.06 * a3 - 0.4 * (1 - ss(0.0, 0.5, clod))
    t = np.clip(0.5 + 0.2 * h + 0.09 * a3, 0, 1)
    c = mix(col(0.1, 0.076, 0.055), col(0.3, 0.235, 0.175), t)
    y, x = np.mgrid[0:N, 0:N].astype(np.float32)
    for i in range(240):       # stones trodden in
        s = r.uniform(3, 13) * r.uniform(0.6, 1)
        cx, cy = r.integers(0, N, 2)
        R = int(s * 1.8) + 2
        yy, xx = np.mgrid[-R:R + 1, -R:R + 1].astype(np.float32)
        an = r.uniform(0, 6.3)
        q = np.sqrt(((xx * np.cos(an) + yy * np.sin(an)) / s) ** 2 + ((yy * np.cos(an) - xx * np.sin(an)) / (s * r.uniform(0.55, 0.9))) ** 2)
        m = 1 - ss(0.8, 1.05, q + 0.12 * a3[:2 * R + 1, :2 * R + 1])
        iy, ix = np.ix_((np.arange(-R, R + 1) + cy) % N, (np.arange(-R, R + 1) + cx) % N)
        k = r.uniform(0.12, 0.3)
        c[iy, ix] = mix(c[iy, ix], col(k, k * 0.96, k * 0.88), m * 0.85)
        h[iy, ix] = h[iy, ix] + m * 0.9 * np.sqrt(np.clip(1 - q * q, 0, 1))
    for i in range(420):       # straw and twigs
        L = r.uniform(14, 60)
        an = r.uniform(0, np.pi)
        bend = r.uniform(-0.008, 0.008)
        k = np.arange(0, L, 0.5)
        px = (r.uniform(0, N) + np.cos(an + bend * k) * k).astype(int) % N
        py = (r.uniform(0, N) + np.sin(an + bend * k) * k).astype(int) % N
        cc = col(0.36, 0.28, 0.16) * r.uniform(0.35, 1.0)
        for o in (0, 1):
            c[py, (px + o) % N] = c[py, (px + o) % N] * 0.35 + cc * 0.65
            h[py, (px + o) % N] += 0.35
    png("mud_albedo", c)
    png("mud_normal", normal(h, 3.2))


# ---------------- road maps ----------------
def smooth(pts, n=3):
    p = np.array(pts, float)
    for _ in range(n):
        q = [p[0]]
        for a, b in zip(p[:-1], p[1:]):
            q += [a * 0.75 + b * 0.25, a * 0.25 + b * 0.75]
        p = np.array(q + [p[-1]])
    seg = np.linalg.norm(np.diff(p, axis=0), axis=1)
    s = np.r_[0, np.cumsum(seg)]
    t = np.arange(0, s[-1], 0.25)
    return np.stack([np.interp(t, s, p[:, 0]), np.interp(t, s, p[:, 1])], 1)


def lateral(X, Z, line):
    """Nearest point on a line: signed offset and distance along it."""
    best = np.full(X.shape, 1e9, np.float32)
    lat = np.zeros_like(best)
    along = np.zeros_like(best)
    for i in range(0, len(line) - 1, 2):
        a, b = line[i], line[min(i + 2, len(line) - 1)]
        d = b - a
        L = np.hypot(*d)
        if L < 1e-6:
            continue
        d = d / L
        x0, x1 = min(a[0], b[0]) - 5, max(a[0], b[0]) + 5
        z0, z1 = min(a[1], b[1]) - 5, max(a[1], b[1]) + 5
        i0, i1 = np.searchsorted(X[0], [x0, x1])
        j0, j1 = np.searchsorted(Z[:, 0], [z0, z1])
        sl = np.s_[j0:j1, i0:i1]
        px, pz = X[sl] - a[0], Z[sl] - a[1]
        t = np.clip(px * d[0] + pz * d[1], 0, L)
        dx, dz = px - d[0] * t, pz - d[1] * t
        q = np.hypot(dx, dz)
        m = q < best[sl]
        best[sl] = np.where(m, q, best[sl])
        lat[sl] = np.where(m, np.sign(px * d[1] - pz * d[0]) * q, lat[sl])
        along[sl] = np.where(m, i * 0.25 + t, along[sl])
    return best, lat, along


def road(name, rect, routes, yards, wild, seed, px=16, rut=1.0):
    """routes: [points, half width, cart passes, how deep]. Red: height, green: water, blue: mud."""
    x0, z0, x1, z1 = rect
    w, h = int((x1 - x0) * px), int((z1 - z0) * px)
    Z, X = np.mgrid[0:h, 0:w].astype(np.float32)
    X = X / px + x0
    Z = Z / px + z0
    r = np.random.default_rng(seed)
    per = lambda metres: ((z1 - z0) / metres, (x1 - x0) / metres)
    n_big = noise(h, w, *per(9), seed + 1, 2.2)
    n_mid = noise(h, w, *per(2.2), seed + 2, 1.7)
    n_fine = noise(h, w, *per(0.45), seed + 3, 1.2)
    mudm = np.zeros((h, w), np.float32)
    H = np.zeros((h, w), np.float32)
    wear = np.zeros((h, w), np.float32)
    for pts, half, passes, deep in routes:
        d, lat, al = lateral(X, Z, smooth(pts))
        mudm = np.maximum(mudm, 1 - ss(half * 0.75, half + 1.5, d + 0.45 * n_mid + 0.35 * n_big))
        inside = 1 - ss(half * 0.7, half * 1.25, d)
        wear = np.maximum(wear, inside)
        for k in range(passes):
            f = r.uniform(0.05, 0.12, 3)
            ph = r.uniform(0, 6.3, 3)
            off = r.uniform(-0.45, 0.45) * max(half - 0.8, 0.2) + 0.28 * half * (np.sin(al * f[0] + ph[0]) + 0.5 * np.sin(al * f[1] * 2.3 + ph[1]) + 0.12 * np.sin(al * 1.7 + ph[2]))
            g = 0.68 if half > 1.0 else 0.0
            for side in ((-1, 1) if g else (0,)):
                q = lat - off - side * g + 0.02 * n_mid
                wide = (r.uniform(0.07, 0.12) if g else 0.28) * rut
                dep = deep * r.uniform(0.5, 1.0) * ss(-1.2, 0.8, np.sin(al * 0.13 + ph[1] + k) + 0.5 * n_mid)
                H = np.minimum(H, -dep * np.exp(-(q / wide) ** 4) * inside) + 0.35 * dep * np.exp(-((np.abs(q) - wide * 1.75) / (wide * 0.5)) ** 2) * inside
    for cx, cz, rad in yards:
        d = np.hypot(X - cx, Z - cz)
        mudm = np.maximum(mudm, 0.95 * (1 - ss(rad * 0.6, rad * 1.2, d + 0.5 * n_mid + 0.5 * n_big)))
    # feet and hooves
    want = r.integers(0, h * w, int(h * w / px / px * 2.6))
    for c in want:
        j, i = divmod(int(c), w)
        if mudm[j, i] < 0.55 or r.random() < 0.25 or j < 9 or i < 9 or j > h - 10 or i > w - 10:
            continue
        an = r.uniform(0, 6.3)
        yy, xx = np.mgrid[-6:7, -6:7] / px
        a, b = xx * np.cos(an) + yy * np.sin(an), yy * np.cos(an) - xx * np.sin(an)
        hoof = r.random() < 0.45
        q = np.sqrt((a / (0.075 if hoof else 0.15)) ** 2 + (b / (0.065 if hoof else 0.06)) ** 2)
        H[j - 6:j + 7, i - 6:i + 7] += -r.uniform(0.02, 0.045) * (1 - ss(0.6, 1.0, q)) + 0.012 * np.exp(-((q - 1.35) / 0.3) ** 2)
    H = H + (0.011 * n_mid + 0.006 * n_fine) * mudm
    level = -0.034 + 0.02 * n_big
    water = ss(0.0, 0.012, level - (H + 0.017 * n_mid)) * ss(0.5, 0.8, mudm) * ss(0.05, 0.5, wear + 0.25 * mudm + 0.2 * n_big)
    H = np.where(water > 0.5, np.maximum(H, level - 0.02), H)
    png(name, np.stack([np.clip((H + 0.14) / 0.22, 0, 1), water, np.clip(mudm, 0, 1)], -1))
    print("  water %.1f%% of the mud" % (100 * (water > 0.5).sum() / max(1, (mudm > 0.5).sum())))


def village_road():
    routes = [
        [[(-58, -9), (-42, 1.5), (-24, 3), (4, 1), (24, 3), (38, 8)], 2.3, 5, 0.085],
        [[(-8, 2.2), (4, 1), (14, -10)], 1.7, 3, 0.07],
        [[(-10, 2.4), (4, 1), (12, 14), (29.7, 20), (32, 31), (32, 33)], 1.5, 3, 0.075],
        [[(31, 29), (36, 31.2), (46, 31.5), (60, 34), (84, 40)], 1.6, 4, 0.08],
        [[(57, 33), (57, 27)], 1.6, 2, 0.05],
        [[(24, 3), (22, -6), (33.4, -9.2)], 0.6, 1, 0.03],
        [[(50, 32.5), (48, 39)], 0.7, 1, 0.03],
        [[(-2, 1), (-2, -26)], 1.2, 2, 0.05],
        [[(-9.5, -17), (-4, -12), (-2, -7)], 0.7, 1, 0.03],
        [[(-14, -8.8), (-12, -3), (-9, 2.4)], 0.7, 1, 0.03],
        [[(-14, 11), (-12, 6), (-10, 2.5)], 0.7, 1, 0.03],
        [[(-24, 7), (-20, 4), (-16, 2.8)], 1.3, 2, 0.05],
    ]
    yards = [(-1.5, 12.0, 3.4), (-12.9, -8.6, 3.0), (-13.4, 11.6, 3.4), (7.2, -17.0, 3.0), (20.0, 8.3, 2.8), (-9.2, -17.0, 2.8), (-1.5, 0.5, 3.2), (-9, 4.5, 3.0), (22.6, 1, 3.2), (38, 9.5, 3.4), (13.2, -11.4, 3.2), (33, 31, 4.5), (23.4, 29.5, 4.0), (-25.0, 7.6, 3.0), (57, 28.5, 5.5), (47.6, 39.6, 3.0), (34.2, -9.6, 2.4), (68.6, 31, 2.6), (58.5, 42.5, 3.0)]
    road("village_road", (-60, -32, 84, 60), routes, yards, 0, 61)


def forest_road():
    path = [(2, -3), (0, -16), (1, -30), (-7, -44), (-3, -60), (5, -70), (0, -84), (0, -104), (0, -113)]
    routes = [[path, 1.1, 2, 0.05], [[(-5, -52), (-22, -52)], 0.5, 1, 0.025], [[(2, -66), (19, -66)], 0.5, 1, 0.025], [[(4, -88), (16, -92)], 0.5, 1, 0.025], [[(-4, -88), (-17, -92)], 0.5, 1, 0.025], [[(-3, -36), (13, -38)], 0.5, 1, 0.025]]
    road("forest_road", (-30, -126, 30, -2), routes, [(0, -84, 4.0)], 0, 71)


def harrow_road():
    """The big forest. The same lines as ROADS in scripts/world/greatwood.gd."""
    cart = [[(852, 30), (890, 28), (915, 25), (940, 22), (975, 16), (1010, 10), (1040, 7), (1062, 7), (1076, 17), (1092, 26)],
        [(1010, 10), (1012, 30), (1016, 50), (1023, 63)], [(975, 16), (985, -8), (996, -30), (1008, -50), (1010, -66)]]
    foot = [[(940, 22), (944, 40), (941, 56), (938, 70), (931, 81)], [(938, 70), (960, 76), (985, 71), (1012, 67)], [(915, 25), (912, 0), (906, -25), (914, -46)],
        [(914, -46), (945, -58), (975, -56), (1005, -46)], [(996, -30), (1030, -38), (1052, -44), (1066, -54), (1072, -66)]]
    routes = [[c, 1.5, 3, 0.08] for c in cart] + [[f, 0.55, 1, 0.03] for f in foot]
    yards = [(940, 22, 4), (1021, 66, 6), (1092, 28, 9), (914, -46, 4), (1010, -68, 4), (1010, -80, 5)]
    road("harrow_road", (850, -126, 1140, 106), routes, yards, 0, 81, 9, 1.8)


JOBS = {"harrow_road": harrow_road, "timber": timber, "endgrain": endgrain, "fieldstone": lambda: stones("fieldstone", 110, 51, 0.1, (0.8, 1.15)), "mud": mud, "village_road": village_road, "forest_road": forest_road}
for k in JOBS:
    if not ONLY or k in ONLY:
        JOBS[k]()
