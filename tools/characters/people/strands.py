"""The picture hair is made of. Strands.webp: four columns of strands gathered in locks, roots at the
top, bold enough to still read as hair from a few steps away. Roots.webp: the shadow of roots on skin."""
import sys
import numpy as np, cv2
from PIL import Image
from noise3 import fbm

W, H, S = 256, 1024, 2


def column(rng, locks, per, dense):
    col = np.zeros((H * S, W * S), np.float32); al = col.copy()
    order = []
    for k in range(locks):
        c0 = (k + .5 + rng.uniform(-.3, .3)) / locks * .90 + .05
        end = rng.uniform(.72, 1.0); tone = rng.uniform(.45, 1.0); drift = rng.uniform(-.05, .05)
        for _ in range(per):
            order.append((c0, end * rng.uniform(.82, 1.0), tone * rng.uniform(.45, 1.15), drift, rng.normal(0, .5) / locks))
    rng.shuffle(order)
    t = np.linspace(0, 1, 60)
    for c0, end, tone, drift, off in order:
        gather = 1 - .75 * t ** 1.4                                   # a lock comes together at its tip
        x = c0 + off * gather + drift * t + .008 * np.sin(t * rng.uniform(5, 14) + rng.uniform(0, 6)) + rng.normal(0, .003)
        x = np.clip(x, .02, .98) * W * S; y = (np.clip(rng.uniform(0, .10), 0, 1) * (1 - t) + t * end * .985) * H * S
        p = np.stack([x, y], 1)
        w0 = rng.uniform(3.2, 6.0) * S / 2
        for i in range(len(t) - 1):
            w = max(1, int(round(w0 * (1 - .75 * t[i] ** 2))))
            l = tone * (.50 + .50 * min(1, t[i] * 3.2)) * (1 + .10 * np.sin(i * .9 + c0 * 40))
            a, b = tuple(np.int32(p[i] * 8)), tuple(np.int32(p[i + 1] * 8))
            cv2.line(col, a, b, float(l), w, cv2.LINE_AA, 3); cv2.line(al, a, b, 1.0, w, cv2.LINE_AA, 3)
    if dense:
        y = np.linspace(0, 1, H * S)[:, None]; x = np.linspace(0, 1, W * S)[None]
        n = fbm(np.stack(np.broadcast_arrays(x * 34, y * 1.2, x * 0), -1).reshape(-1, 3), 1, 3, 3).reshape(H * S, W * S)
        fill = np.clip((.62 + .3 * n - y) * 6, 0, 1) * np.clip((y - .07 - .07 * n) * 30, 0, 1) * np.clip(np.minimum(x, 1 - x) * 14 - .3, 0, 1)
        col = np.where(al > .2, col, .30 * (1 + .9 * n)); al = np.maximum(al, fill)
    f = lambda a: cv2.resize(a, (W, H), interpolation=cv2.INTER_AREA)
    a = f(al); c = f(col * al) / np.maximum(a, .02)
    return c, a


if __name__ == "__main__":
    out = sys.argv[1]; rng = np.random.default_rng(5)
    cs, as_ = zip(column(rng, 4, 9, False), column(rng, 5, 10, False), column(rng, 3, 8, False), column(rng, 6, 12, True))
    c, a = np.concatenate(cs, 1), np.concatenate(as_, 1)
    c = np.where(a > .02, c, cv2.blur(c, (31, 31)))
    rgb = np.clip(c, 0, 1)[..., None] * np.array([1.0, .97, .93])
    Image.fromarray((np.dstack([rgb, a]) * 255).astype(np.uint8)).save(out + "/Strands.webp", quality=95, exact=True)
    n = 512
    y, x = np.mgrid[0:n, 0:n] / n
    p = np.stack([np.cos(x * 2 * np.pi) * 9, np.sin(x * 2 * np.pi) * 9, y * 1.5], -1).reshape(-1, 3)
    st = fbm(p, 1.6, 4, 8).reshape(n, n)
    a = np.clip(y * 1.25 + .28 * st * (1 - y) * np.clip(y * 6, 0, 1), 0, 1) ** 1.2 * .93
    g = np.clip(.55 + .3 * st, .1, 1)
    Image.fromarray((np.dstack([g, g * .97, g * .94, a]) * 255).astype(np.uint8)).save(out + "/Roots.webp", quality=95, exact=True)
