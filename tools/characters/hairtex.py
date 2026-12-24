"""Strand-card atlas: 4 columns of clumped hair strands, V = root (0) to tip (1).
Columns 0-2: card clumps of different density, column 3: dense cap/fill."""
import numpy as np
from PIL import Image

def atlas(size=1024, seed=3, out="/home/user/hair/hair_strands.png", flow_out=None):
    rng = np.random.default_rng(seed)
    W = size // 4; H = size
    A = np.zeros((H, size), np.float32)      # coverage
    L = np.zeros((H, size), np.float32)      # luminance (weighted)
    v = np.arange(H) / (H - 1)
    for col, (n, wid, wav) in enumerate([(55, 1.0, 1.0), (85, .9, .8), (40, 1.15, 1.4), (150, .8, .6)]):
        x0 = col * W
        for k in range(n):
            cx = rng.uniform(.06, .94) * W
            ln = rng.uniform(.55, 1.0) if col < 3 else rng.uniform(.8, 1.0)
            st = rng.uniform(0, .3) ** 1.3 if col < 3 else 0.
            drift = rng.normal(0, .06) * W
            amp = rng.uniform(.2, 1.6) * wav; fr = rng.uniform(1.5, 4.5); ph = rng.uniform(0, 6.3)
            sig = rng.uniform(.55, 1.05) * wid * size / 1024
            lum = rng.uniform(.55, 1.0) ** 1.3
            xs = cx + drift * v ** 1.5 + amp * np.sin(v * fr * 6.28 + ph) * (W / 64)
            # converge toward the clump centre at the tip (clumping)
            xs = xs + (W / 2 - xs) * .25 * v ** 2
            fade = np.clip((ln - v) / .12, 0, 1) * np.clip((v - st) / .08, 0, 1)
            taper = sig * (1 - .45 * np.clip(v / ln, 0, 1))
            for dx in range(-4, 5):
                px = np.floor(xs).astype(int) + dx
                d = px + .5 - xs
                a = np.exp(-.5 * (d / taper) ** 2) * fade
                ok = (px >= 0) & (px < W) & (a > .01)
                rows = np.nonzero(ok)[0]; cols = x0 + px[ok]
                cur = A[rows, cols]; na = a[ok]
                A[rows, cols] = cur + na * (1 - cur)
                L[rows, cols] += na * lum
    lum = np.where(A > 1e-4, L / np.maximum(A, 1e-4), 0)
    lum = np.clip(lum, 0, 1)
    # root darker (depth), slightly lighter, sun-bleached tips
    shade = (.55 + .45 * np.clip(v / .35, 0, 1))[:, None] * (1 + .08 * v[:, None])
    g = np.clip(lum * shade, 0, 1)
    rgb = np.stack([g * .80, g * .76, g * .72], -1)
    a = np.clip(A * 1.15, 0, 1)
    # bleed colour into transparent texels so mip-mapping doesn't fringe dark
    from scipy.ndimage import grey_dilation, uniform_filter
    filled = rgb.copy()
    m = a > .05
    blur = np.stack([uniform_filter(rgb[..., i] * m, 9) for i in range(3)], -1) / np.maximum(uniform_filter(m.astype(np.float32), 9), 1e-3)[..., None]
    filled[~m] = blur[~m]
    filled[uniform_filter(m.astype(np.float32), 9) < 1e-3] = .55
    img = np.dstack([filled, a])
    Image.fromarray((img * 255).astype(np.uint8), "RGBA").save(out)
    return out

if __name__ == "__main__":
    atlas()

def cap(size=512, seed=5, out="/home/user/hair/hair_cap.png"):
    """Scalp layer: fine strands along V; V=0 at the hairline (transparent) -> V=1 inside (dense)."""
    rng = np.random.default_rng(seed); H = W = size
    A = np.zeros((H, W), np.float32); v = np.arange(H) / (H - 1)
    for k in range(420):
        cx = rng.uniform(0, W); st = rng.uniform(0, .5) ** 1.5; sig = rng.uniform(.5, .9)
        xs = cx + np.sin(v * rng.uniform(2, 5) + rng.uniform(0, 6)) * 2
        fade = np.clip((v - st) / .1, 0, 1)
        for dx in range(-3, 4):
            px = np.floor(xs).astype(int) + dx; d = px + .5 - xs; a = np.exp(-.5 * (d / sig) ** 2) * fade
            px %= W; cur = A[np.arange(H), px]; A[np.arange(H), px] = cur + a * (1 - cur)
    base = np.clip((v - .35) / .4, 0, 1)[:, None]          # solid fill well inside the hairline
    a = np.clip(np.maximum(A * 1.2, base), 0, 1)
    g = (.45 + .25 * A) * (.8 + .2 * v[:, None])
    rgb = np.stack([g * .80, g * .76, g * .72], -1)
    Image.fromarray((np.dstack([rgb, a]) * 255).astype(np.uint8), "RGBA").save(out); return out
if __name__ == "__main__":
    cap()
