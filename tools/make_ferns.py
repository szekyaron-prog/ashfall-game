"""The ferns of the wood: dead bracken on stalks, and dull wood fern. Drawn, photographed onto cards and bent like make_plants.py does it.
blender --background --factory-startup --python make_ferns.py -- CARD_DIR MODEL_DIR"""
import os
here = os.path.dirname(os.path.abspath(__file__))
exec(open(os.path.join(here, "make_plants.py"), encoding="utf-8").read().split("for ob in list(bpy.data.objects):")[0])      # its Draw, Plant, mix, u and R
R.seed(23)
MOLD, UMBER, FOX, PALE, BLACK = (.040, .050, .024), (.070, .043, .022), (.115, .058, .024), (.150, .108, .058), (.022, .017, .012)


def photo(d, *a):
    """Thousands of leaves lie on top of each other: press them flat, or the last ones end up behind the camera."""
    k = 8 / max(1, d.z); d.v = [(p[0], p[1] * k, p[2]) for p in d.v]; d.shoot(*a)


def lobe(d, p, a, L, W, col):
    """One little leaf: blunt, toothed, a lit and a dark half."""
    f, x = V((math.cos(a), math.sin(a))), V((-math.sin(a), math.cos(a)))
    out = ((0, .92), (.22, 1.0), (.3, .84), (.5, .9), (.57, .68), (.76, .64), (.82, .4), (.95, .22))
    bend = u(-.16, .16)
    P = lambda t, w: p + f * L * t + x * (w * W + bend * L * t * t)
    for sd, li in ((1, u(1.0, 1.25)), (-1, u(.6, .8))):
        for (t0, w0), (t1, w1) in zip(out, out[1:]):
            d.poly([P(t0, 0), P(t1, 0), P(t1, sd * w1 * u(.85, 1.05)), P(t0, sd * w0)], [c * li * u(.88, 1.1) * (1 - .25 * t0) for c in col], d.z)
        d.z += .0003
    d.line([P(0, 0), P(.5, 0), P(.9, 0)], W * .09, W * .03, [c * 1.5 for c in col])


def feather(d, p, a, L, W, col, dead, curl, twice=False):
    """A side frond: lobes all along it, long at the stalk and running out to a tip. Returns nothing; d is drawn on."""
    n = max(7, int(L / (.0125 if not twice else .03)))
    pts = []
    for j in range(n + 1):
        q = j / n; b = a + curl * q ** 1.5
        pts.append(p.copy()); p = p + V((math.cos(b), math.sin(b))) * L / n
    stop = n if R.random() > .22 * dead else int(n * u(.45, .9))        # some have broken off
    for j in range(stop):
        q = j / n; dv = pts[j + 1] - pts[j]; b = math.atan2(dv.y, dv.x)
        w = W * (1 - q) ** .8 * (.55 + .45 * min(1, q * 7)) + .0035
        for sd in (-1, 1):
            if R.random() < .05 + .12 * dead: continue                  # and some lobes are gone
            c = mix(col, R.choice((UMBER, FOX, PALE, BLACK)), min(1, max(0, u(-.5, .75) * (.45 + .7 * q) + .25 * dead)))
            at = pts[j] + dv * (.5 if sd > 0 else 0)
            if twice and w > .03: feather(d, at, b + sd * u(.95, 1.2), w, w * .24 + .003, c, dead, -sd * u(0, .35))
            else: lobe(d, at, b + sd * u(.98, 1.25), w * u(.86, 1.1), (L / n) * (.52 if not twice else .3), c)
    d.line(pts[:stop + 1], .0030 if twice else .0022, .0007, mix(col, UMBER, .7))


def bracken():
    d = Draw(); S = lambda t: V((.5 * .06 * math.sin(t * 4), t * .985))
    for i in range(15):
        t = (i / 15) ** .92; L = (.47 * (1 - t) ** .82 + .02) * u(.86, 1.06)
        for sd in (-1, 1):
            if R.random() < .06: continue
            feather(d, S(t + u(-.008, .008)), math.pi / 2 - sd * (1.32 - .55 * t + u(-.09, .09)), L, L * .27 + .006, mix(UMBER, R.choice((FOX, MOLD, FOX)), u(0, .8)), .75, -sd * u(-.05, .4), L > .2)
    d.line([S(t) for t in np.linspace(0, 1, 18)], .0075, .0015, mix(UMBER, FOX, .4))
    photo(d, "bracken", 1, 1, (1024, 1024))


def fern():
    d = Draw(); S = lambda t: V((.03 * math.sin(t * 5), t * .985)); n = 27
    for i in range(n):
        t = .07 + .92 * i / n; L = .235 * min(1, .35 + t * 3.2) * (1 - max(0, t - .3) / .7) ** .75 * u(.88, 1.08) + .012
        for sd in (-1, 1):
            if R.random() < .05: continue
            old = 1 if R.random() < .16 else 0
            feather(d, S(t + sd * .006), math.pi / 2 - sd * (1.36 - .5 * t + u(-.07, .07)), L, L * .13 + .006, mix(MOLD, UMBER, u(0, .45) + .5 * old), .15 + .6 * old, sd * u(-.12, .3))
    d.line([S(t) for t in np.linspace(0, 1, 18)], .0055, .0012, mix(UMBER, BLACK, .3))
    photo(d, "fern", .5, 1, (512, 1024))


def frond(p, base, yaw, L, W, rise, bend, mat, n, sag, roll, wave):
    """A frond whose sides hang down from its rib, and which twists a little on its way."""
    dr = V((math.cos(yaw), 0, math.sin(yaw))); x = V((-dr.z, 0, dr.x)); at = V(base); k = p.mat(mat); o = len(p.v); cols = 5; ph = u(0, 6)
    for i in range(n + 1):
        t = i / n; a = math.radians(rise - bend * t ** 1.2); f = dr * math.cos(a) + V((0, 1, 0)) * math.sin(a); nr = f.cross(x)
        if nr.y < 0 and rise < 90: nr = -nr
        r = roll * t + wave * math.sin(t * 6 + ph); xx = x * math.cos(r) + nr * math.sin(r)
        for c in range(cols):
            q = c / (cols - 1) * 2 - 1
            p.v.append(at + xx * q * .5 * W * (1 - .12 * sag * abs(q)) - (nr * .55 + V((0, .45, 0))) * sag * W * .5 * abs(q) ** 1.6 + nr * wave * .10 * W * math.sin(t * 9 + q * 3 + ph))
        at = at + f * L / n
    for i in range(n):
        for c in range(cols - 1):
            a = o + i * cols + c; p.f.append((a, a + 1, a + cols + 1, a + cols)); q0, q1 = c / (cols - 1), (c + 1) / (cols - 1)
            p.uv.append(((q0, i / n), (q1, i / n), (q1, (i + 1) / n), (q0, (i + 1) / n))); p.m.append(k)


def ferns():
    p = Plant()                                   # bracken: a few stalks, each with its frond bent over, two of them fallen
    for i in range(6):
        yaw = math.tau * i / 6 + u(-.4, .4); low = i in (2, 5); H = u(.16, .28) if low else u(.4, .72); r = u(.05, .2); lean = u(.10, .24)
        b = V((math.cos(yaw) * r, -.04, math.sin(yaw) * r)); top = b + V((math.cos(yaw) * lean, H, math.sin(yaw) * lean))
        p.tube([b, b.lerp(top, .5) + V((0, .03, 0)), top], [.0075, .006, .005], "bark", 4)
        L = u(.62, .92); frond(p, top, yaw + u(-.3, .3), L, L * .98, u(8, 24) if low else u(28, 58), u(40, 60) if low else u(70, 115), "bracken", 6, u(.35, .75), u(-.5, .5), u(.08, .22))
    p.save("bracken")
    p = Plant()                                   # wood fern: a ring of narrow fronds, the oldest lying down
    for i in range(11):
        yaw = math.tau * i * .382 + u(-.2, .2); old = i >= 8; L = u(.62, .8) if old else u(.6, .95)
        frond(p, (math.cos(yaw) * .03, -.02, math.sin(yaw) * .03), yaw, L, L * .46, u(18, 34) if old else u(52, 78), u(38, 55) if old else u(65, 118), "fern", 6, u(.3, .6), u(-.45, .45), u(.05, .16))
    p.save("fern")


for ob in list(bpy.data.objects): bpy.data.objects.remove(ob)
bracken(); fern(); ferns()
print("FERNS DONE", flush=True)