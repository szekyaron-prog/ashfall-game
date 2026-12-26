"""Muscle relief for a strong build (build["muscle"]): heights worked out per point in 3D on the plain
bodies, baked into a normal map and a picture of shadows that lie over any skin.
Everything is placed on the female body; the male one is measured onto it first.
Writes tex/Muscle_{Sex}_normal.webp and tex/Muscle_{Sex}_shade.webp (alpha: how much of the relief shows)."""
import numpy as np
from PIL import Image
from scipy import ndimage
from body import OUT
from noise3 import fbm
from skin import surface, paint, save, HUMAN
from uvmap import spread

ALONG_Y = ["foot_l", "calf_l", "thigh_l", "spine_01", "spine_02", "spine_03", "neck_01"]
ALONG_X = ["clavicle_l", "upperarm_l", "lowerarm_l", "hand_l"]
FEMALE_Y = [.071, .535, .944, 1.055, 1.164, 1.291, 1.485]
FEMALE_X = [.029, .152, .392, .641]
smooth = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
turned = lambda a: (a + np.pi) % (2 * np.pi) - np.pi


def dome(u, v, p=2.4, k=3.0):
    """A muscle belly: 1 in the middle, 0 at the rim of the rounded box |u|, |v| < 1."""
    r = (np.abs(u) ** p + np.abs(v) ** p) ** (1 / p)
    return np.clip(1 - r ** k, 0, 1) ** .8


def swell(u, v):
    """A long muscle: flows out into what is round it, so only where two meet is there a furrow."""
    return np.clip(1 - u * u - v * v, 0, 1) ** 1.35


def slab(u, v, cu, cv, hu, hv, tilt=0.0, soft=False, **how):
    c, s = np.cos(tilt), np.sin(tilt)
    a, b = u - cu, v - cv
    if soft:      # reaches further, to meet its neighbours
        return swell((a * c + b * s) / hu / 1.45, (-a * s + b * c) / hv / 1.25)
    return dome((a * c + b * s) / hu, (-a * s + b * c) / hv, **how)


def line(u, v, a, b, w):
    """1 along the line from a to b, gone w beside it."""
    a, b = np.array(a), np.array(b)
    d = b - a
    t = np.clip(((u - a[0]) * d[0] + (v - a[1]) * d[1]) / (d @ d), 0, 1)
    return np.exp(-(((u - a[0] - t * d[0]) ** 2 + (v - a[1] - t * d[1]) ** 2) / w ** 2))


def heights(s):
    """Metres of relief at every point of the surface."""
    P, N, pack = s.P, s.Nn, s.rig.pack
    male = s.sex == "Male"
    X = np.abs(P[:, 0]); Y = P[:, 1]
    x = np.interp(X, [0] + [pack[n][0, 3] for n in ALONG_X] + [1.2], [0] + FEMALE_X + [1.2])
    y = np.interp(Y, [-.1] + [pack[n][1, 3] for n in ALONG_Y] + [2], [-.1] + FEMALE_Y + [2])
    W = s.weight
    H = np.zeros(len(P))

    # ---- trunk: a runs round the body from the middle of the front (0) to the spine (about .35)
    mid = np.interp(Y, [pack["pelvis"][1, 3], pack["spine_02"][1, 3], pack["spine_03"][1, 3]], [-.03, .015, .0])
    a = np.arctan2(X, P[:, 2] - mid) * .112
    T = np.zeros(len(P))
    put = lambda h, d: np.maximum(T, h * d)
    half = np.interp(y, [.93, 1.06, 1.12, 1.22], [.028, .050, .054, .055])      # half of the straight muscle
    u = (a - .003 - half / 2) / (half / 2)
    for lo, hi, h in ((1.168, 1.212, .0042), (1.118, 1.166, .0050), (1.066, 1.116, .0046), (.925, 1.063, .0030)):
        wob = .0040 * np.sin(P[:, 0] * 42 + lo * 90) - .10 * X      # never quite level, never quite even
        T = put(h, dome(u, (y + wob - (lo + hi) / 2) / ((hi - lo) / 2) / 1.06, 2.5, 2.2))
    T = put(.0036, slab(a, y, .092, 1.098, .029, .062, -.18, soft=True))      # outer oblique
    T = put(.0030, slab(a, y, .100, 1.020, .030, .030, .5, soft=True))
    for k in range(4):      # fingers of the serratus on the ribs
        T = put(.0034, slab(a, y, .098 + .009 * k, 1.178 + .026 * k, .026, .0115, .55))
    T = T - .0030 * line(a, y, (.118, 1.022), (.040, .915), .011)      # the line from hip to groin
    T = T - .0022 * line(a, y, (.0, 1.215), (.0, .96), .0045) - .0024 * np.exp(-((a / .006) ** 2 + ((y - 1.064) / .006) ** 2))
    T = T - .0016 * line(a, y, (.062, 1.20), (.052, 1.0), .008)
    if male:
        T = put(.0055, slab(a, y, .062, 1.310, .060, .052, .12, p=2.8, k=4))
    T = T + .0024 * line(a, y, (.020, 1.418), (.140, 1.436), .010) * (P[:, 2] > -.03)      # collarbone
    # back
    back = N[:, 2] < .25
    B = np.zeros(len(P))
    bx = X
    low = lambda h, d: np.maximum(B, h * d)
    B = low(.0050, slab(bx, y, .030, 1.075, .021, .115, soft=True))      # the two cords beside the spine
    B = low(.0046, slab(bx, y, .098, 1.215, .055, .095, .38, soft=True))      # lats
    B = low(.0044, slab(bx, y, .052, 1.300, .050, .075, -.35, soft=True))     # lower trapezius
    B = low(.0050, slab(bx, y, .108, 1.335, .042, .034, -.35, soft=True))     # over the shoulder blade
    B = low(.0046, slab(bx, y, .118, 1.292, .036, .018, .35, soft=True))
    B = low(.0050, slab(bx, y, .070, 1.418, .070, .036, -.12, soft=True))      # upper trapezius
    B = B - .0036 * np.exp(-(bx / .007) ** 2) * smooth(.98, 1.03, y) * smooth(1.47, 1.42, y)
    side = smooth(.35, -.15, N[:, 2])
    trunk = np.clip(W["trunk"], 0, 1)
    H += trunk * (T * (1 - side) + B * side)

    # ---- arms, held out sideways: 0 forwards (the crook of the elbow), 90 up, 180 back
    cy = np.interp(X, [pack[n][0, 3] for n in ALONG_X[1:]], [pack[n][1, 3] for n in ALONG_X[1:]]) - .004
    cz = np.interp(X, [pack[n][0, 3] for n in ALONG_X[1:]], [pack[n][2, 3] for n in ALONG_X[1:]])
    f = np.arctan2(Y - cy, P[:, 2] - cz)
    R = .043 if not male else .058
    A = np.zeros(len(P))
    def arm(h, x0, x1, deg, wide, tilt=0.0):
        nonlocal A
        d = slab(x, turned(f - np.radians(deg)) * R, (x0 + x1) / 2, 0, (x1 - x0) / 2, wide, tilt, soft=True)
        A = np.maximum(A, h * d)
    arm(.0062, .118, .268, 78, .040, .0)      # shoulder: middle, front and back part
    arm(.0054, .115, .245, 18, .024, .15)
    arm(.0054, .115, .245, 138, .024, -.15)
    arm(.0068, .238, .376, -4, .024, .06)      # biceps
    arm(.0040, .285, .388, 52, .012, -.05)
    arm(.0060, .215, .330, 158, .023, .10)      # triceps
    arm(.0060, .200, .335, 214, .023, -.06)
    arm(.0036, .300, .385, 186, .020)
    arm(.0052, .362, .500, 42, .016, -.13)      # forearm
    arm(.0042, .395, .560, 100, .016, .03)
    arm(.0040, .400, .565, 146, .015, .0)
    arm(.0048, .385, .530, -52, .022, .06)
    arm(.0034, .400, .560, 204, .016)
    H += W["arm"] * A

    # ---- legs: 0 forwards, 90 outside, -90 inside, 180 back
    lx = np.interp(Y, [pack[n][1, 3] for n in ("foot_l", "calf_l", "thigh_l")], [pack[n][0, 3] for n in ("foot_l", "calf_l", "thigh_l")])
    lz = np.interp(Y, [pack[n][1, 3] for n in ("foot_l", "calf_l", "thigh_l")], [pack[n][2, 3] for n in ("foot_l", "calf_l", "thigh_l")])
    g = np.arctan2(X - lx, P[:, 2] - lz)
    L = np.zeros(len(P))
    def leg(h, y0, y1, deg, wide, r, tilt=0.0):
        nonlocal L
        d = slab(turned(g - np.radians(deg)) * r, y, 0, (y0 + y1) / 2, wide, (y1 - y0) / 2, tilt, soft=True)
        L = np.maximum(L, h * d)
    leg(.0062, .610, .900, 4, .036, .080, .05)      # thigh, front
    leg(.0060, .585, .880, 62, .040, .080, -.04)
    leg(.0066, .570, .710, -46, .030, .068, .18)      # the drop above the knee
    leg(.0040, .680, .900, -72, .030, .080, .25)
    leg(.0050, .570, .840, 146, .030, .075, .03)     # thigh, back
    leg(.0050, .570, .840, -150, .032, .075, -.03)
    leg(.0070, .335, .505, -148, .031, .052, .08)     # calf
    leg(.0062, .365, .505, 150, .027, .052, -.08)
    leg(.0040, .170, .400, 100, .020, .045)
    leg(.0038, .200, .480, 26, .016, .048, .05)
    H += W["leg"] * L
    return H * (1 + .10 * fbm(P, 30, 2, 5))


def weigh(s):
    """How much of each point is trunk, arm, leg."""
    P, pack = s.P, s.rig.pack
    X, Y = np.abs(P[:, 0]), P[:, 1]
    sh, wrist = pack["upperarm_l"][0, 3], pack["hand_l"][0, 3]
    high = smooth(pack["spine_03"][1, 3] - .02, pack["spine_03"][1, 3] + .06, Y)
    arm = high * smooth(sh - .035, sh + .015, X) * smooth(wrist - .02, wrist - .08, X)
    leg = smooth(pack["thigh_l"][1, 3] - .02, pack["thigh_l"][1, 3] - .09, Y) * smooth(pack["foot_l"][1, 3] + .03, pack["foot_l"][1, 3] + .10, Y) * (X < .30)
    neck = pack["neck_01"][1, 3]
    trunk = smooth(pack["thigh_l"][1, 3] - .06, pack["thigh_l"][1, 3] + .01, Y) * smooth(neck + .01, neck - .03, Y) * smooth(sh + .02, sh - .03, X)
    s.weight = dict(trunk=trunk, arm=arm, leg=leg)


def bake(sex, N=2048):
    s = surface(sex, "body", N)
    weigh(s)
    H = s.image(heights(s).astype(np.float32))
    H = ndimage.gaussian_filter(H, N / 900)
    # slope: metres of height for each metre along the surface, both ways across the picture
    pos = spread(np.nan_to_num(s.pos), s.ok)
    step = [np.maximum(ndimage.gaussian_filter(np.linalg.norm(np.gradient(pos, axis=k), axis=2), 4), 1e-4) for k in (1, 0)]
    dx = np.clip(np.gradient(H, axis=1) / step[0], -1.6, 1.6)
    dy = np.clip(np.gradient(H, axis=0) / step[1], -1.6, 1.6)
    for d in (dx, dy):      # nothing across a seam
        d[~ndimage.binary_erosion(s.ok, iterations=2)] = 0
    k = 1.25
    _, plain, _ = paint(sex, "body", HUMAN, N)
    n = plain * 2 - 1
    n = np.stack([n[..., 0] - dx * k, n[..., 1] + dy * k, np.maximum(n[..., 2], .3)], -1)
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    # shadows gather in the furrows
    full = lambda q: ndimage.gaussian_filter(H * s.ok, q) / np.maximum(ndimage.gaussian_filter(s.ok.astype(np.float32), q), 1e-3)
    deep = np.clip((full(N / 130) - H) / .0020, 0, 1.2)
    dark = deep[..., None]
    shade = 1 - dark * [.24, .31, .33]
    show = np.zeros(s.ok.shape, np.float32)
    show[s.ok] = np.clip(sum(s.weight.values()), 0, 1)
    half = lambda im: im.reshape(N // 2, 2, N // 2, 2, -1).mean((1, 3)).squeeze()
    save(half(n * .5 + .5), "%s/tex/Muscle_%s_normal.webp" % (OUT, sex), 94)
    rgba = np.concatenate([half(spread(shade, s.ok)), half(spread(show, s.ok))[..., None]], 2)
    Image.fromarray((np.clip(rgba, 0, 1) * 255 + .5).astype(np.uint8)).save("%s/tex/Muscle_%s_shade.webp" % (OUT, sex), quality=90, method=4)


if __name__ == "__main__":
    for sex in ("Female", "Male"):
        bake(sex)
