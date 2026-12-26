"""Eyes: a wet, slightly bloodshot white and a fibrous iris, one picture per colour. The pack's eye
mesh shows the iris at the middle of the picture, .104 of its width in radius."""
import sys
import numpy as np
from PIL import Image
from scipy import ndimage
from noise3 import fbm

KINDS = {   # outer ring, middle, by the pupil, pupil shape
    "brown": ((.06, .035, .02), (.20, .11, .05), (.30, .16, .06), "round"), "hazel": ((.08, .06, .035), (.26, .20, .10), (.36, .22, .08), "round"),
    "green": ((.05, .07, .05), (.19, .26, .16), (.34, .27, .11), "round"), "blue": ((.05, .07, .10), (.24, .32, .38), (.38, .40, .36), "round"),
    "grey": ((.06, .065, .07), (.30, .32, .33), (.40, .38, .33), "round"), "amber": ((.16, .07, .015), (.55, .30, .05), (.72, .46, .10), "round"),
    "black": ((.02, .015, .012), (.045, .03, .022), (.06, .04, .03), "round"), "red": ((.12, .01, .01), (.45, .05, .03), (.70, .16, .05), "round"),
    "cat": ((.14, .10, .02), (.50, .42, .10), (.62, .56, .20), "slit"), "goat": ((.14, .09, .03), (.48, .34, .13), (.60, .46, .22), "bar"),
    "lizard": ((.18, .06, .01), (.62, .30, .04), (.80, .55, .10), "slit"), "frog": ((.12, .10, .03), (.60, .46, .10), (.75, .60, .20), "bar"),
    "pale": ((.40, .44, .46), (.62, .66, .68), (.70, .74, .74), "round"), "violet": ((.08, .05, .11), (.30, .22, .38), (.44, .34, .44), "round"),
    "infernal": ((.10, .004, .05), (.70, .03, .38), (1.0, .10, .52), "round"), "infernal_red": ((.12, .004, .004), (.75, .05, .03), (1.0, .22, .06), "round"),   # in a black eye; the game makes the iris glow
}


def eye(kind, N=512, white=(.60, .56, .50), big=1.0):
    ring, middle, inner, pupil = KINDS[kind]
    y, x = (np.mgrid[0:N, 0:N] + .5) / N - .5
    r = np.hypot(x, y) / (.104 * big); a = np.arctan2(y, x)
    p = np.stack([x, y, x * 0], -1).reshape(-1, 3)
    w = np.array(white, np.float32) * (1 + .05 * fbm(p, 9, 3).reshape(N, N))[..., None]
    corner = np.clip((np.hypot(x * 1.0, y * 1.25) - .13) / .17, 0, 1)
    w = w * (1 - corner[..., None] * (1 - np.array([.80, .50, .44])))          # pink and dark towards the lids
    q = np.stack([a * 2.2 + .35 * fbm(p, 14, 3, 5).reshape(N, N), np.hypot(x, y) * 3, x * 0], -1).reshape(-1, 3)
    vein = np.clip(1 - np.abs(fbm(q, 2.4, 3, 3).reshape(N, N)) * 16, 0, 1) * np.clip((r - 1.25) / .8, 0, 1)
    w = w * (1 - vein[..., None] * np.array([.12, .42, .42]))
    fib = np.stack([np.cos(a) * 9, np.sin(a) * 9, r * .8], -1).reshape(-1, 3)
    f = fbm(fib, 1.6, 4, 9).reshape(N, N)
    t = np.clip(r, 0, 1)
    c = np.where((t < .55)[..., None], np.array(inner) * (1 - (t / .55)[..., None]) + np.array(middle) * (t / .55)[..., None],
                 np.array(middle) * (1 - ((t - .55) / .45)[..., None]) + np.array(ring) * ((t - .55) / .45)[..., None])
    c = c * (1 + .75 * f)[..., None] * (1 - .35 * np.clip(-y / .104 / big, 0, 1))[..., None]   # the upper lid's shadow
    hole = {"round": r / .40, "slit": np.hypot(x / .017, y / .085) / big, "bar": np.hypot(x / .062, y / .026) / big}[pupil]
    c = c * np.clip((hole - .92) / .16, 0, 1)[..., None]
    k = np.clip((1.04 - r) / .10, 0, 1)[..., None]
    k = k * k * (3 - 2 * k)
    if kind.startswith("infernal"):
        w = np.array((.012, .008, .012)) * (1 + 1.5 * vein[..., None] * np.array((6, 0, 2)))
    out = np.clip(w * (1 - k) + c * k, .004, 1)
    return ndimage.gaussian_filter(out, (.6, .6, 0))


if __name__ == "__main__":
    for kd in sys.argv[2:] or KINDS:
        im = eye(kd, white=(.30, .27, .24) if kd in ("cat", "lizard", "frog", "goat") else (.60, .56, .50), big=1.45 if kd in ("cat", "lizard", "frog", "goat") else 1.0)
        Image.fromarray((im * 255).astype(np.uint8)).save("%s/Eye_%s.webp" % (sys.argv[1], kd), quality=92)
