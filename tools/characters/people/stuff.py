"""Tiling pictures for what grows on people and what they wear besides the pack's cloth: M_{Name}.webp
with _normal and _orm (occlusion, roughness, metal)."""
import sys
import numpy as np
from PIL import Image
from scipy import ndimage
from noise3 import fbm, cells

N = 512
y, x = np.mgrid[0:N, 0:N].astype(np.float32) / N
sm = lambda a, lo, hi: (lambda t: t * t * (3 - 2 * t))(np.clip((a - lo) / (hi - lo), 0, 1))
col = lambda *c: np.array(c, np.float32)


def tile(f):
    """f(x, y) -> picture; made to repeat by fading into itself moved by one tile."""
    a = f(x, y); wx, wy = sm(x, .75, 1.0), sm(y, .75, 1.0)
    e = (lambda w: w[..., None]) if a.ndim == 3 else (lambda w: w)
    top = a * (1 - e(wx)) + f(x - 1, y) * e(wx); bot = f(x, y - 1) * (1 - e(wx)) + f(x - 1, y - 1) * e(wx)
    return top * (1 - e(wy)) + bot * e(wy)


def n2(f, seed=0, sx=1.0, sy=1.0, oct=4):
    return tile(lambda a, b: fbm(np.stack([a * sx, b * sy, a * 0 + seed * 3.7], -1).reshape(-1, 3), f, oct, seed).reshape(N, N))


def c2(f, seed=0, sx=1.0, sy=1.0):
    """Tiling cells: distance to the nearest, gap to the second, number."""
    rng = np.random.default_rng(seed); kx, ky = max(1, int(f * sx)), max(1, int(f * sy))
    P = (np.stack(np.meshgrid(np.arange(kx), np.arange(ky)), -1).reshape(-1, 2) + rng.uniform(.12, .88, (kx * ky, 2))) / [kx, ky]
    from scipy.spatial import cKDTree
    Q = np.concatenate([P + [i, j] for i in (-1, 0, 1) for j in (-1, 0, 1)]) * [kx, ky]
    d, i = cKDTree(Q).query(np.stack([x * kx, y * ky], -1).reshape(-1, 2), 2)
    return d[:, 0].reshape(N, N), (d[:, 1] - d[:, 0]).reshape(N, N), rng.random(kx * ky)[i[:, 0] % (kx * ky)].reshape(N, N)


def scale_rows(k):
    """Overlapping scales in rows. Returns height, how near the edge, number."""
    best = np.full((N, N), -9.0); num = np.zeros((N, N)); rng = np.random.default_rng(k)
    R = rng.random((2 * k + 4, k + 2))
    for row in range(-1, 2 * k + 2):
        off = .5 * (row % 2); cy = row / (2 * k)
        u = x * k + off; c = np.floor(u); dx = u - c - .5; dy = (y - cy) * k
        r = np.hypot(dx * 1.05, dy * .80); inside = (r < .56) & (dy > -.62)
        h = np.where(inside, row * 1.0 + dy * .5, -9); m = h > best
        best = np.where(m, h, best); num = np.where(m, R[row % (2 * k), c.astype(int) % k], num)
        if row == -1: near = np.zeros((N, N))
        near = np.where(m, r / .56, near)
    return near, num


def put(name, c, h, rough, metal=0.0, ao=None, bump=1.0, alpha=None):
    d = sys.argv[1]
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * bump * 6; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * bump * 6
    n = np.stack([-gx, gy, np.ones_like(gx)], -1); n /= np.linalg.norm(n, axis=2, keepdims=True)
    f = lambda a: (np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)
    c = np.broadcast_to(c, (N, N, 3))
    im = f(c) if alpha is None else np.dstack([f(c), f(alpha)])
    Image.fromarray(im).save("%s/M_%s.webp" % (d, name), quality=93, exact=True)
    Image.fromarray(f(n * .5 + .5)).save("%s/M_%s_normal.webp" % (d, name), quality=93)
    o = np.stack(np.broadcast_arrays(np.ones((N, N)) if ao is None else ao, rough, metal), -1)
    Image.fromarray(f(o)).save("%s/M_%s_orm.webp" % (d, name), quality=90)


E3 = lambda a: np.asarray(a)[..., None]


def horn(name, a, b, dirt):
    lines = n2(5, 1, 6, .5); big = n2(3, 2); fine = n2(40, 3, 1, .3, 3); crack = 1 - sm(c2(9, 4, 1, .4)[1], 0, .05)
    k = sm(big + .5 * lines, -.5, .7)
    c = col(*a) * (1 - E3(k)) + col(*b) * E3(k)
    c = c * E3(.85 + .22 * lines + .16 * fine) * (1 - .55 * E3(crack))
    g = sm(n2(4, 5) - .3 * lines, .0, .6); c = c * (1 - .6 * E3(g)) + col(*dirt) * .6 * E3(g)
    put(name, c, .5 * lines + .35 * fine - .8 * crack, .55 + .15 * g + .08 * fine)


def main():
    horn("Horn", (.30, .235, .165), (.52, .44, .32), (.12, .09, .06)); horn("HornDark", (.10, .080, .072), (.21, .165, .14), (.06, .045, .035)); horn("Tusk", (.55, .47, .33), (.72, .66, .52), (.30, .20, .10))
    a, b, m = n2(26, 7, 1, .16, 3), n2(8, 8, 1, .2), n2(5, 9)
    put("Hide", col(.43, .373, .317) * E3(.80 + .30 * a + .16 * b + .14 * m), a + .5 * b, .85)
    put("Flesh", col(.46, .27, .235) * E3(.85 + .2 * m + .12 * n2(20, 10)), .3 * n2(20, 10), .55 + .08 * m)
    near, num = scale_rows(9)
    put("ScaleTile", col(.428, .386, .331) * E3((.62 + .45 * num) * (.35 + .65 * sm(1 - near, 0, .35)) * (1 + .15 * m)), 1.6 * sm(1 - near, 0, .6), .50 + .12 * m, bump=.8)
    d, g, i = c2(5, 11); f = n2(30, 12); moss = sm(n2(4, 13, oct=5), .10, .45)
    c = col(.428, .40, .352) * E3(.75 + .35 * i + .16 * f + .12 * m) * (1 - .7 * E3(1 - sm(g, 0, .07)))
    put("RockTile", c * (1 - .7 * E3(moss)) + col(.17, .21, .09) * E3((1 + .4 * f) * .7 * moss), 1.2 * sm(g, 0, .1) + .5 * f, .92)
    hot = sm(n2(6, 14) + .4 * n2(24, 15), .25, .6)
    put("Coal", col(.055, .046, .042) * E3(1 + .6 * f) + col(.62, .16, .025) * E3(hot), f - hot, .85)
    r = sm(n2(5, 16, oct=5), .05, .45); s = n2(30, 17, 1, .1)
    put("Iron", col(.25, .245, .24) * E3(.8 + .25 * m + .15 * s) * (1 - E3(r)) + col(.21, .105, .05) * E3(r * (1 + .4 * f)), .5 * f * r + .2 * s, .46 + .35 * r, .95 * (1 - .8 * r))
    put("Brass", col(.46, .33, .15) * E3(.75 + .25 * m + .15 * s) * (1 - E3(r)) + col(.13, .19, .15) * E3(r * (1 + .4 * f)), .4 * f * r + .2 * s, .42 + .30 * r, .95 * (1 - .7 * r))
    w = n2(20, 18, 1, 1); gr = n2(4, 19, oct=5)
    put("Shell", col(.27, .205, .125) * E3(.8 + .3 * n2(9, 20, .5, 1) + .14 * w) * (1 - .55 * E3(sm(gr, .1, .5))) + col(.10, .12, .055) * .5 * E3(sm(gr, .1, .5)), .5 * w + .4 * n2(9, 20, .5, 1), .62 + .2 * sm(gr, .1, .5))
    d, g, i = c2(7, 21); sp = sm(.40 * i + .05 - d, 0, .06) * (i > .4); fib = n2(30, 22, 1, .15)
    put("Cap", (col(.40, .245, .19) * E3(.8 + .22 * fib + .2 * m)) * (1 - E3(sp) * .8) + col(.60, .53, .42) * .8 * E3(sp), .4 * fib + 1.2 * sp, .60 + .15 * m)
    ln = np.abs(np.sin(x * np.pi * 10)) ** .6
    put("Gills", col(.44, .345, .275) * E3(.25 + .75 * ln) * E3(.85 + .2 * m), 2 * ln, .85, bump=1.5)
    put("Veil", col(.58, .52, .42) * E3(.8 + .2 * f + .15 * m), .6 * f, .85)
    barb = np.sin((y * 46 - np.abs(x - .5) * 26) * 2 * np.pi) * .5 + .5; q = np.exp(-((x - .5) / .035) ** 2); tipd = sm(y, .5, 1.0)
    c = col(.47, .435, .385) * E3((.78 + .22 * barb + .22 * m) * (1 - .62 * tipd)) * (1 - .35 * E3(q)) + .10 * E3(q)
    split = sm(n2(7, 23, .3, 1.6), .42, .5) * sm(np.abs(x - .5), .15, .4)
    put("Feather", c * (1 - .5 * E3(split)), .5 * barb + 1.4 * q, .80)
    d, g, i = c2(7, 24, .8, 1.3); vein = 1 - sm(g, .02, .09); vein = np.maximum(vein, np.exp(-((x - .5) / .02) ** 2)); rimm = np.maximum(sm(np.abs(x - .5), .44, .49), 0)
    vv = np.maximum(vein, rimm); tear = sm(n2(5, 25), .45, .5)
    c = col(.42, .43, .33) * (1 - E3(vv)) + col(.10, .075, .055) * E3(vv) + col(.10, .02, .12) * E3(sm(n2(3, 26), 0, .5))
    put("Gossamer", c, vv, .28, alpha=np.clip(.30 + .62 * vv + .12 * m, 0, 1) * (1 - tear * .9))
    ray = np.abs(np.sin((x - .5) * np.pi * 9)) ** 8; ray = 1 - (1 - np.abs(np.cos((x - .5) * np.pi * 9)) ** 10)
    put("Fin", (col(.36, .46, .49) * E3(.55 + .45 * (1 - y) + .15 * m)) * (1 - .35 * E3(ray)) + col(.35, .10, .10) * E3(sm(y, .55, 1) * .35), 1.6 * ray, .42)
    put("Halo", col(.50, .37, .16) * E3(.8 + .3 * m + .2 * s), .5 * f, .40 + .2 * r, .95)
    put("Whisker", np.ones((N, N, 3), np.float32) * .5, x * 0, .5)
    # what clothes are made of
    u1, v1 = (x * 14) % 1, (y * 14) % 1; ov = np.sin(x * np.pi * 14) * np.sin(y * np.pi * 14) > 0; hh = np.where(ov, np.sin(v1 * np.pi), np.sin(u1 * np.pi)) ** .5; st = np.where(ov, np.sin(x * 2 * np.pi * 70), np.sin(y * 2 * np.pi * 70))
    put("Straw", col(.46, .36, .19) * E3((.35 + .65 * hh) * (.85 + .18 * st + .2 * m)), hh + .2 * st, .85)
    p = N / 64; wa, we = np.sin(x * 2 * np.pi * 64), np.sin(y * 2 * np.pi * 64); chk = np.sin(x * np.pi * 64) * np.sin(y * np.pi * 64)
    weave = np.where(chk > 0, np.abs(np.sin(x * np.pi * 64)), np.abs(np.sin(y * np.pi * 64))); slub = n2(60, 30, .12, 1, 3) + n2(60, 31, 1, .12, 3)
    st = sm(n2(3, 32, oct=5), .05, .5)
    put("Wool", E3(.62 * (.62 + .25 * weave + .14 * slub + .04 * m)) * col(1, .98, .95), .8 * weave + .5 * slub, .95, bump=.8)
    d, g, i = c2(34, 33); wr = 1 - sm(c2(7, 34)[1], 0, .10)
    put("Leather", E3(.60 * (.75 + .25 * sm(g, 0, .25) + .16 * m + .10 * f) * (1 - .35 * wr * sm(m, -.2, .4))) * col(1, .97, .93), .8 * sm(g, 0, .3) - 1.0 * wr * sm(m, -.2, .4), .60 + .12 * m + .1 * st)
    ding = c2(6, 35)[0]; scr = sm(1 - np.abs(n2(18, 36, 1, .15)) * 9, 0, 1)
    put("Plate", E3(.40 * (.85 + .18 * m + .10 * s + .25 * scr)) * col(1, .985, .96) * (1 - .60 * E3(r)) + col(.19, .10, .05) * E3(r * .55 * (1 + .5 * f)), .6 * sm(ding, 0, .4) + .3 * f * r - .2 * scr, .50 + .30 * r + .06 * m, .85 * (1 - .75 * r), bump=.7)
    k = 16; a1 = np.zeros((N, N)); 
    for ox, oy in ((0, 0), (.5, .5)):
        u, v = (x * k + ox) % 1 - .5, (y * k + oy) % 1 - .5; rr = np.hypot(u, v * 1.0); a1 = np.maximum(a1, np.exp(-((rr - .36) / .085) ** 2) * (1 + .25 * np.sin(np.arctan2(v, u) + ox * 6)))
    put("Mail", E3(.55 * (.10 + .95 * a1) * (.85 + .2 * m)) * (1 - .55 * E3(r)) + col(.17, .085, .04) * E3(r * .55 * a1), 1.8 * a1, .52 + .25 * r, .8 * (1 - .6 * r), ao=.3 + .7 * a1)


main()
