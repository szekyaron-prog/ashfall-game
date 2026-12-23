"""Bakes the tiling ground, bark, rock and leaf textures of the opening with numpy only.
Each surface is a height field first; colour, normal, roughness and occlusion all follow from it.
Run: python tools/blender/textures.py [name ...]   -> assets/textures/{name}_{albedo,normal,orm}.png"""
import os, sys, zlib, struct
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "assets", "textures")
N = 1024
yy, xx = np.meshgrid(np.arange(N) / N, np.arange(N) / N, indexing="ij")


def png(path, a):
    a = np.clip(a * 255 + 0.5, 0, 255).astype(np.uint8)
    h, w, c = a.shape
    raw = np.concatenate([np.zeros((h, 1), np.uint8), a.reshape(h, w * c)], 1).tobytes()
    ch = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + ch(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, {3: 2, 4: 6}[c], 0, 0, 0)) + ch(b"IDAT", zlib.compress(raw, 6)) + ch(b"IEND", b""))


def spec(seed, beta, lo=1, hi=512, sx=1.0, sy=1.0):
    """Tiling fractal noise; sx, sy stretch it. Normalised to 0..1 by its own spread."""
    r = np.random.default_rng(seed)
    f = np.fft.rfft2(r.standard_normal((N, N)))
    ky = np.fft.fftfreq(N, 1 / N)[:, None] * sy
    kx = np.fft.rfftfreq(N, 1 / N)[None, :] * sx
    k = np.sqrt(kx * kx + ky * ky)
    amp = np.where((k >= lo) & (k <= hi), np.maximum(k, 1e-3) ** (-beta), 0)
    v = np.fft.irfft2(f * amp, (N, N))
    v = v / (v.std() + 1e-9)
    return np.clip(0.5 + v / 5.0, 0, 1)


def cells(seed, nx, ny, warp=None, amt=0.0):
    """Tiling Worley noise: distance to nearest and second nearest points, and the cell's own random value."""
    r = np.random.default_rng(seed)
    px = r.random((ny, nx))
    py = r.random((ny, nx))
    pid = r.random((ny, nx))
    u, v = xx * nx, yy * ny
    if warp is not None:
        u = u + (warp[0] - 0.5) * amt
        v = v + (warp[1] - 0.5) * amt
    iu, iv = np.floor(u).astype(int), np.floor(v).astype(int)
    d1 = np.full((N, N), 9.0)
    d2 = d1.copy()
    cid = np.zeros((N, N))
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            cx, cy = iu + dx, iv + dy
            d = np.hypot(cx + px[cy % ny, cx % nx] - u, cy + py[cy % ny, cx % nx] - v)
            near = d < d1
            d2 = np.where(near, d1, np.minimum(d2, d))
            cid = np.where(near, pid[cy % ny, cx % nx], cid)
            d1 = np.where(near, d, d1)
    return d1, d2, cid


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    t = np.asarray(t)[..., None]
    return np.asarray(a) * (1 - t) + np.asarray(b) * t


def blur(h, s):
    k = np.fft.fftfreq(N)[:, None] ** 2 + np.fft.rfftfreq(N)[None, :] ** 2
    return np.fft.irfft2(np.fft.rfft2(h) * np.exp(-2 * (np.pi * s) ** 2 * k), (N, N))


def save(name, col, h, strength, rough, metal=0.0):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    n = np.stack([-gx, gy, np.ones_like(h)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    ao = np.clip(1 - 3.2 * np.maximum(0, blur(h, 9) - h) - 1.6 * np.maximum(0, blur(h, 30) - h), 0.12, 1)
    col = np.clip(col, 0, 1) * (0.45 + 0.55 * ao[..., None])
    os.makedirs(OUT, exist_ok=True)
    png(os.path.join(OUT, name + "_albedo.png"), col ** (1 / 2.2))
    png(os.path.join(OUT, name + "_normal.png"), n * 0.5 + 0.5)
    png(os.path.join(OUT, name + "_orm.png"), np.stack([ao, np.broadcast_to(np.clip(rough, 0, 1), h.shape), np.full_like(h, metal)], -1))
    print("texture", name, flush=True)


T = {}


def tex(f):
    T[f.__name__] = f
    return f


@tex
def bark():
    """Old conifer: long broken plates between deep, dark furrows. Trunk runs along V."""
    w = (spec(1, 1.6, 1, 60), spec(2, 1.6, 1, 60))
    d1, d2, cid = cells(3, 9, 3, w, 1.5)
    e1, e2, cid2 = cells(4, 22, 8, w, 1.6)
    plate = ss(0.02, 0.42, d2 - d1)
    small = ss(0.0, 0.3, e2 - e1)
    fib = spec(5, 0.9, 6, 420, 1.0, 9.0)
    fine = spec(6, 0.7, 40, 512)
    h = plate * (0.5 + 0.2 * cid) + 0.2 * small * plate + 0.24 * fib * (0.35 + 0.65 * plate) + 0.07 * fine
    c = mix([0.018, 0.013, 0.010], [0.105, 0.078, 0.058], ss(0.15, 0.95, h))
    c = mix(c, [0.155, 0.135, 0.115], 0.55 * ss(0.55, 0.95, fib) * plate)
    c = mix(c, [0.085, 0.045, 0.028], 0.4 * ss(0.55, 0.9, cid) * plate)
    lich = ss(0.6, 0.72, spec(7, 1.2, 3, 120)) * plate
    c = mix(c, [0.115, 0.13, 0.10], 0.55 * lich)
    save("bark", c, h, 20, 0.93 - 0.12 * fib)


@tex
def moss():
    clump = 1 - np.clip(cells(11, 26, 26, (spec(12, 1.3, 2, 90), spec(13, 1.3, 2, 90)), 1.2)[0], 0, 1)
    fuzz = spec(14, 0.35, 60, 512)
    tuft = spec(15, 0.8, 20, 300)
    h = 0.5 * clump ** 1.3 + 0.32 * tuft + 0.3 * fuzz
    c = mix([0.010, 0.016, 0.004], [0.075, 0.115, 0.022], ss(0.3, 0.85, h))
    c = mix(c, [0.15, 0.175, 0.045], 0.6 * ss(0.62, 0.9, fuzz * 0.6 + clump * 0.4))
    c = mix(c, [0.075, 0.05, 0.022], 0.5 * ss(0.6, 0.75, spec(16, 1.4, 2, 60)))
    save("moss", c, h, 15, 0.97)


@tex
def rock():
    """Slate-dark coastal rock: tilted strata, cracks and salt."""
    w = (spec(21, 1.7, 1, 40), spec(22, 1.7, 1, 40))
    warp = (w[0] - 0.5) * 0.28
    band = 0.5 + 0.5 * np.sin(2 * np.pi * (yy * 9 + xx * 2 + warp * 9))
    band2 = 0.5 + 0.5 * np.sin(2 * np.pi * (yy * 27 + xx * 6 + warp * 27 + 0.6 * w[1]))
    d1, d2, cid = cells(23, 6, 11, w, 2.2)
    crack = ss(0.0, 0.07, d2 - d1)
    grit = spec(24, 0.9, 12, 512)
    h = 0.34 * band ** 0.6 + 0.14 * band2 + 0.2 * cid + 0.24 * spec(25, 1.5, 2, 200) + 0.16 * grit
    h = h * (0.45 + 0.55 * crack)
    c = mix([0.022, 0.023, 0.026], [0.13, 0.128, 0.125], ss(0.2, 0.95, h))
    c = mix(c, [0.115, 0.085, 0.06], 0.45 * ss(0.55, 0.75, spec(26, 1.6, 1, 50)))
    c = mix(c, [0.24, 0.24, 0.235], 0.4 * ss(0.68, 0.85, grit) * ss(0.5, 0.8, band))
    save("rock", c, h, 17, 0.78 - 0.25 * ss(0.5, 0.8, spec(27, 1.5, 1, 40)))


@tex
def sand():
    """Cold volcanic sand, wind ripples, grit and pebbles."""
    w = (spec(31, 1.8, 1, 30), spec(32, 1.8, 1, 30))
    rip = 0.5 + 0.5 * np.sin(2 * np.pi * (yy * 14 + 3.2 * w[0]))
    grain = spec(33, 0.15, 90, 512)
    d1, _, cid = cells(34, 38, 38, w, 0.8)
    peb = ss(0.30, 0.05, d1) * (cid > 0.86)
    d3, _, cid3 = cells(35, 13, 13, w, 0.8)
    peb2 = ss(0.24, 0.04, d3) * (cid3 > 0.86)
    h = 0.12 * rip * ss(0.35, 0.65, w[1]) + 0.18 * spec(36, 1.5, 2, 90) + 0.11 * grain + 0.32 * peb + 0.5 * peb2
    c = mix([0.075, 0.063, 0.051], [0.175, 0.15, 0.12], 0.35 * rip + 0.65 * grain)
    c = mix(c, [0.045, 0.04, 0.037], 0.55 * ss(0.5, 0.75, spec(37, 1.6, 1, 40)))
    pc = mix([0.05, 0.05, 0.053], [0.23, 0.215, 0.20], (cid * 7.3) % 1)
    c = mix(c, pc, np.maximum(peb, peb2) > 0.25)
    save("sand", c, h, 13, 0.95 - 0.3 * np.maximum(peb, peb2))


@tex
def litter():
    """Forest floor: dark soil under layers of dead leaves, needles and twigs."""
    r = np.random.default_rng(41)
    soil = spec(42, 1.1, 3, 512)
    h = 0.22 * soil + 0.18 * spec(43, 1.7, 1, 30)
    c = mix([0.012, 0.009, 0.007], [0.06, 0.043, 0.03], soil)
    tones = np.array([[0.16, 0.075, 0.03], [0.115, 0.06, 0.03], [0.20, 0.115, 0.045], [0.075, 0.045, 0.028], [0.13, 0.05, 0.026], [0.095, 0.085, 0.04], [0.055, 0.035, 0.024]])

    def stamp(cx, cy, size, ang, lift, col, kind):
        nonlocal h, c
        s = int(size * 1.15) + 2
        iy, ix = np.mgrid[-s:s + 1, -s:s + 1]
        ca, sa = np.cos(ang), np.sin(ang)
        a = (ix * ca + iy * sa) / size
        b = (-ix * sa + iy * ca) / size
        if kind == 0:      # leaf blade with midrib and veins
            half = 0.46 * np.sqrt(np.clip(1 - a * a, 0, 1)) * (1 - 0.35 * a) * (1 + 0.12 * np.sin(a * 24))
            m = np.abs(b) < half
            curl = 0.5 + 0.5 * np.cos(b / 0.5 * 2 + ang)
            vein = np.exp(-(b / 0.03) ** 2) + 0.5 * np.exp(-(((a * 6 - np.abs(b) * 7) % 1 - 0.5) / 0.12) ** 2)
            hh = lift + 0.12 * curl - 0.045 * vein
            shade = 0.6 + 0.55 * curl - 0.25 * vein
        else:              # needle or twig
            m = (np.abs(b) < (0.022 if kind == 1 else 0.06)) & (np.abs(a) < 1)
            hh = lift + 0.08 * np.ones_like(a)
            shade = 0.9 + 0.2 * np.sin(a * 30)
        Y, X = (iy + cy) % N, (ix + cx) % N
        cur = h[Y, X]
        m &= hh > cur - 0.06
        h[Y, X] = np.where(m, hh, cur)
        c[Y, X] = np.where(m[..., None], col * shade[..., None], c[Y, X])

    for layer in range(5):
        for _ in range(300):
            stamp(r.integers(N), r.integers(N), r.uniform(17, 40), r.uniform(0, 7), 0.18 + layer * 0.1 + r.uniform(0, 0.08), tones[r.integers(7)] * r.uniform(0.5, 1.15) * (0.55 + layer * 0.12), 0)
        for _ in range(420):
            stamp(r.integers(N), r.integers(N), r.uniform(12, 26), r.uniform(0, 7), 0.2 + layer * 0.1, np.array([0.12, 0.07, 0.035]) * r.uniform(0.5, 1.3), 1)
        for _ in range(9):
            stamp(r.integers(N), r.integers(N), r.uniform(40, 100), r.uniform(0, 7), 0.3 + layer * 0.1, np.array([0.05, 0.038, 0.028]) * r.uniform(0.6, 1.4), 2)
    save("litter", c, h, 9, 0.9 - 0.18 * ss(0.5, 0.8, spec(44, 1.6, 1, 30)))


@tex
def earth():
    """Trodden mud with roots and stones."""
    w = (spec(51, 1.7, 1, 40), spec(52, 1.7, 1, 40))
    d1, d2, cid = cells(53, 15, 15, w, 1.0)
    stone = ss(0.34, 0.12, d1) * (cid > 0.7)
    clod = spec(54, 1.15, 3, 400)
    root = ss(0.045, 0.0, np.abs(spec(55, 1.9, 1, 14) - 0.5))
    h = 0.4 * clod + 0.3 * stone + 0.26 * root + 0.08 * spec(56, 0.4, 60, 512)
    c = mix([0.017, 0.012, 0.009], [0.085, 0.06, 0.042], clod)
    c = mix(c, mix([0.04, 0.04, 0.04], [0.14, 0.135, 0.125], (cid * 9) % 1), stone > 0.3)
    c = mix(c, [0.075, 0.052, 0.036], 0.7 * root)
    save("earth", c, h, 16, 0.92 - 0.5 * ss(0.52, 0.7, spec(57, 1.8, 1, 20)) * (stone < 0.3))


@tex
def fur():
    """Wet, matted fur combed along V."""
    comb = spec(61, 0.55, 8, 512, 1.0, 14.0)
    comb2 = spec(62, 0.8, 5, 300, 1.0, 6.0)
    d1, _, cid = cells(63, 16, 7, (spec(64, 1.5, 2, 60), spec(65, 1.5, 2, 60)), 2.0)
    clump = 1 - np.clip(d1, 0, 1)
    h = 0.42 * comb + 0.25 * comb2 + 0.4 * clump
    c = mix([0.012, 0.008, 0.006], [0.105, 0.066, 0.040], ss(0.25, 0.85, h))
    c = mix(c, [0.19, 0.135, 0.085], 0.5 * ss(0.62, 0.85, comb) * clump)
    save("fur", c, h, 14, 0.62 + 0.3 * comb)


# ---------------- foliage cards (own alpha) ----------------
def card(name, w, h_, draw, ss_=2):
    W, H = w * ss_, h_ * ss_
    col = np.zeros((H, W, 3))
    al = np.zeros((H, W))
    z = np.zeros((H, W))

    def blade(x0, y0, x1, y1, width, tone, bend=0.0, lift=0.5, tip=1.0):
        """One leaflet from base to tip in 0..1 card space (y down)."""
        a = np.array([x0 * W, y0 * H])
        b = np.array([x1 * W, y1 * H])
        L = np.hypot(*(b - a)) + 1e-6
        r = int(L * 0.65 + width * W + 4)
        cx, cy = ((a + b) / 2).astype(int)
        Y0, Y1, X0, X1 = max(0, cy - r), min(H, cy + r), max(0, cx - r), min(W, cx + r)
        if Y1 <= Y0 or X1 <= X0:
            return
        iy, ix = np.mgrid[Y0:Y1, X0:X1]
        d = (b - a) / L
        t = ((ix - a[0]) * d[0] + (iy - a[1]) * d[1]) / L
        s = (-(ix - a[0]) * d[1] + (iy - a[1]) * d[0]) / (width * W)
        s = s - bend * np.sin(np.clip(t, 0, 1) * np.pi)
        prof = np.sqrt(np.clip(t * 5, 0, 1)) * np.clip((1 - t) * 1.7, 0, 1) ** (0.6 * tip)
        m = (np.abs(s) < prof) & (t > 0) & (t < 1)
        up = lift > z[Y0:Y1, X0:X1] - 0.12
        m &= up
        shade = 0.72 + 0.33 * (s > 0) - 0.35 * np.exp(-(s / 0.09) ** 2) + 0.12 * np.sin(t * 40)
        col[Y0:Y1, X0:X1] = np.where(m[..., None], np.asarray(tone) * shade[..., None], col[Y0:Y1, X0:X1])
        z[Y0:Y1, X0:X1] = np.where(m, lift, z[Y0:Y1, X0:X1])
        al[Y0:Y1, X0:X1] = np.maximum(al[Y0:Y1, X0:X1], m)

    draw(blade, np.random.default_rng(len(name) * 31 + w))
    acc = al[..., None]
    for _ in range(26):  # bleed colour outwards so mipmaps keep dark edges, not black ones
        s_c = sum(np.roll(col * acc, d, ax) for d in (1, -1) for ax in (0, 1))
        s_a = sum(np.roll(acc, d, ax) for d in (1, -1) for ax in (0, 1))
        col = np.where(acc > 0, col, s_c / np.maximum(s_a, 1e-6))
        acc = np.where(acc > 0, acc, (s_a > 0) * 1.0)
    f = lambda a: a.reshape(h_, ss_, w, ss_, -1).mean((1, 3))
    out = np.concatenate([np.clip(f(col), 0, 1) ** (1 / 2.2), f(al[..., None])], -1)
    os.makedirs(OUT, exist_ok=True)
    png(os.path.join(OUT, name + ".png"), out)
    print("card", name, flush=True)


@tex
def fern():
    def d(blade, r):
        # one frond: stem up the middle, leaflets shrinking to the tip, each with its own teeth
        for i in range(44):
            t = i / 44
            y = 0.985 - 0.95 * t
            L = 0.47 * (np.sin(np.pi * min(1, t * 1.05 + 0.2)) ** 0.75) * (1 - 0.25 * t)
            for s in (-1, 1):
                tone = np.array([0.06, 0.125, 0.032]) * r.uniform(0.7, 1.35)
                if r.random() < 0.05:
                    tone = np.array([0.12, 0.075, 0.03])
                x1, y1 = 0.5 + s * L, y - 0.055 - 0.03 * r.random()
                n = max(5, int(16 * L / 0.47))
                for k in range(n):
                    u = (k + 0.6) / n
                    px, py = 0.5 + s * L * u, y + (y1 - y) * u
                    q = 0.05 * (1 - u * 0.75) * (0.5 + L)
                    for v in (-1, 1):
                        blade(px, py, px + s * q * 0.5, py + v * q * 0.42, 0.010, tone * r.uniform(0.85, 1.15), 0, 0.5 + 0.2 * r.random())
                blade(0.5, y, x1, y1, 0.0035, tone * 0.6, 0, 0.9)
        blade(0.5, 1.0, 0.5, 0.01, 0.009, (0.07, 0.05, 0.022), 0, 0.95, 0.3)
    card("fern", 512, 1024, d)


@tex
def fir():
    def d(blade, r):
        # a drooping conifer branch: side twigs, each lined with needles
        def twig(x0, y0, x1, y1, n, ln):
            blade(x0, y0, x1, y1, 0.0032, (0.05, 0.034, 0.024), 0, 0.92, 0.3)
            ang = np.arctan2(y1 - y0, x1 - x0)
            for k in range(n):
                u = (k + r.random()) / n
                px, py = x0 + (x1 - x0) * u, y0 + (y1 - y0) * u
                for s in (-1, 1):
                    a = ang + s * r.uniform(0.55, 1.0)
                    l = ln * (1 - 0.45 * u) * r.uniform(0.75, 1.15)
                    tone = np.array([0.032, 0.066, 0.034]) * r.uniform(0.55, 1.5)
                    blade(px, py, px + np.cos(a) * l, py + np.sin(a) * l, 0.0042, tone, 0, 0.4 + 0.5 * r.random(), 0.7)
        twig(0.5, 1.0, 0.5, 0.03, 95, 0.075)
        for i in range(25):
            t = (i + 0.5) / 25
            y = 0.95 - 0.88 * t
            L = 0.46 * (1 - t) ** 0.65 * (0.65 + 0.35 * np.sin(min(1, t * 6) * np.pi / 2)) * r.uniform(0.8, 1.05)
            for s in (-1, 1):
                x1, y1 = 0.5 + s * L, y - L * r.uniform(0.35, 0.6)
                twig(0.5, y, x1, y1, int(18 + 95 * L), 0.058)
                if L > 0.2:
                    for q in (0.4, 0.65):
                        bx, by = 0.5 + s * L * q, y + (y1 - y) * q
                        twig(bx, by, bx + s * L * 0.18, by - L * 0.34, 16, 0.044)
    card("fir", 1024, 1024, d)


@tex
def leaves():
    def d(blade, r):
        # a broadleaf spray for bushes and undergrowth
        for i in range(13):
            a = np.pi * (0.08 + 0.84 * (i + 0.5) / 13) + r.uniform(-0.1, 0.1)
            L = r.uniform(0.55, 0.92) * (0.62 if abs(a - np.pi / 2) > 1 else 1)
            x1, y1 = 0.5 + np.cos(a) * L * 0.52, 0.98 - np.sin(a) * L
            blade(0.5, 0.99, x1, y1, 0.0045, (0.05, 0.035, 0.022), 0.4, 0.35, 0.3)
            n = 7
            for k in range(2, n + 1):
                u = k / n
                px, py = 0.5 + (x1 - 0.5) * u, 0.99 + (y1 - 0.99) * u
                for s in (-1, 1):
                    b = -a + s * r.uniform(0.5, 1.1)
                    l = r.uniform(0.08, 0.14) * (1.1 - 0.3 * u)
                    tone = np.array([0.045, 0.092, 0.026]) * r.uniform(0.5, 1.6)
                    if r.random() < 0.07:
                        tone = np.array([0.13, 0.085, 0.022])
                    blade(px, py, px + np.cos(b) * l, py + np.sin(b) * l, 0.026, tone, r.uniform(-0.2, 0.2), 0.4 + 0.6 * r.random())
    card("leaves", 1024, 1024, d)


@tex
def grass():
    def d(blade, r):
        for i in range(105):
            x = 0.5 + r.normal(0, 0.15)
            x1 = x + (x - 0.5) * r.uniform(0.4, 1.4) + r.normal(0, 0.06)
            tone = np.array([0.066, 0.1, 0.032]) * r.uniform(0.45, 1.5)
            if r.random() < 0.22:
                tone = np.array([0.14, 0.11, 0.055]) * r.uniform(0.6, 1.2)
            blade(x, 1.0, np.clip(x1, 0.03, 0.97), r.uniform(0.05, 0.6), 0.010, tone, r.uniform(-1.6, 1.6), r.random(), 1.1)
    card("grass", 512, 512, d)


if __name__ == "__main__":
    for k in (sys.argv[1:] or list(T)):
        T[k]()
