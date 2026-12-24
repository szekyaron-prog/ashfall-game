"""Heavy, dark gear: spiked and lamed plate, full helms, torn surcoats and cloaks, deep hoods, relics.
Wear_War_{Sex}.glb, cut on the same bodies and with the same tools as gear.py."""
import sys
import numpy as np
import mesh as M
from body import OUT
from shapes import *
from gear import Tailor, sm, band, buckle, pouch
from noise3 import fbm

PL = .35          # metres of plate per tile


# ------------------------------------------------ tearing
def tatter(u, seed, deep=.40, count=14, jag=.05, wide=.035, least=.0):
    """How far down (0 to 1) every column of a cloth still hangs: a frayed hem with slits torn up into it."""
    r = np.random.default_rng(seed); u = np.linspace(0, 1, u); t = 1 - least - jag * r.random(len(u)) - .10 * np.clip(fbm(np.stack([u * 5, u * 0 + seed, u * 0], 1), 1.5, 3, seed) + .2, 0, 1)
    for c, d, w in zip(r.random(count), r.uniform(.25, 1, count) * deep, r.uniform(.3, 1, count) * wide):
        t = np.minimum(t, 1 - d * np.clip(1 - np.abs(u - c) / w, 0, 1) ** .8)
    return t


def tear(d, n, at):
    """Cuts a hanging grid of n rows along at (one height per column) without squeezing its weave."""
    m = len(d["v"]) // n; at = np.interp(np.linspace(0, 1, m), np.linspace(0, 1, len(at)), at) if len(at) != m else at
    k = np.minimum(np.linspace(0, 1, n)[:, None], at[None]) * (n - 1); i = np.minimum(k.astype(int), n - 2); f = (k - i)[..., None]; j = np.arange(m)[None]
    def pick(a, near=False):
        g = a.reshape(n, m, -1); return (g[np.round(k).astype(int), j] if near else g[i, j] * (1 - f) + g[i + 1, j] * f).reshape(n * m, -1)
    e = dict(d, v=pick(d["v"]), uv=pick(d["uv"]))
    if "c" in d: e["c"] = pick(d["c"])
    for x in ("j", "w"):
        if x in d: e[x] = pick(d[x], True).astype(d[x].dtype)
    p = e["v"][d["f"]]; e["f"] = d["f"][np.linalg.norm(np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]), axis=1) > 1e-9]
    used = np.unique(e["f"]); re = np.zeros(n * m, int); re[used] = np.arange(len(used)); e["f"] = re[e["f"]]
    for x in ("v", "uv", "c", "j", "w"):
        if x in e: e[x] = e[x][used]
    e["n"] = M.normals(e["v"], e["f"]); return e


def blood(d, seed=3, much=.5):
    v = d["v"] * [1, .45, 1]; k = sm(fbm(v, 6, 2, seed) + .25 * fbm(v, 17, 1, seed + 1), .34 - much * .5, .52 - much * .5)[:, None] * (.62 + .38 * np.clip(fbm(v, 30, 2, 9) + .5, 0, 1))[:, None]
    d["c"] = d["c"].copy(); d["c"][:, :3] = d["c"][:, :3] * (1 - k) + np.array([.24, .016, .012]) * k * d["c"][:, :3].max(1, keepdims=True); return d


# ------------------------------------------------ metal
def turn(d, c):
    if ((d["n"] * (d["v"] - c)).sum(1)).mean() < 0: d["f"] = d["f"][:, ::-1]; d["n"] = -d["n"]
    return d


def plate(V, uv, c, rim=.0036, trim="Plate", mat="Plate", sides=True):
    """A bent sheet with a raised edge."""
    d = turn(grid(V, uv, mat), np.asarray(c)); out = [d]
    s = np.linspace(0, 1, V.shape[0])[:, None, None] * .4 + .6; d["c"] = np.concatenate([np.broadcast_to(s, V.shape), np.ones(V.shape[:2] + (1,))], -1).reshape(-1, 4) * 1.0
    if rim:
        e = [V[-1]] + ([V[:, 0], V[:, -1]] if sides else []); out += [tube(p, [rim, rim], trim, 7, PL if trim == "Plate" else .1) for p in e]
    return out


def spike(at, way, L, r, mat="Plate", bend=0.0):
    at, way = np.asarray(at, float), norm(np.asarray(way, float)); t = np.linspace(0, 1, 6)[:, None]
    p = at - way * .006 + way * L * t + np.array([0, 1.0, 0]) * bend * L * t ** 2
    return [tube(p, [r, r * .74, r * .46, r * .22, .0004], mat, 8, PL), lathe_on(at, way, [[r * 1.7, -.004], [r * 1.65, .003], [r * 1.1, .006], [.0, .006]], mat)]


def lathe_on(at, way, prof, mat, seg=12):
    d = lathe([0, 0, 0], np.maximum(np.array(prof), [1e-4, -1]), mat, seg, PL); y = norm(np.asarray(way, float)); x = norm(np.cross(y, [.31, .2, .9])); B = np.stack([x, y, np.cross(x, y)])
    d["v"] = d["v"] @ B + at; d["n"] = M.normals(d["v"], d["f"])
    if (d["n"] @ y).mean() < 0: d["f"] = d["f"][:, ::-1]; d["n"] = -d["n"]
    return d


def rivets(P, N, mat="Brass", r=.0042):
    return [lathe_on(p, n, [[r, 0], [r * .9, r * .5], [r * .5, r * .85], [0, r]], mat, 8) for p, n in zip(P, N)]


def pauldron(T, lames=5, r=.112, trim="Plate", spikes=(), guard=.0, point=.018, down=.0):
    """One big shoulder (the left): lames that lap over each other down the arm, each with a point in the middle."""
    J = T.J; s = 1 if T.male else .84; r *= s; x0, y, z = J["upperarm_l"][0] + .012 * s, J["upperarm_l"][1], J["upperarm_l"][2]; out = []; at = []
    for i in range(lames):
        a = np.linspace(-2.05, 1.85, 41)[None]; t = np.linspace(0, 1, 10)[:, None]; first = i == 0
        R = (r * (1.08 - .050 * i) + .016 * t ** 1.6 - (.040 * (1 - t) ** 2 if first else 0)) * (1 + .03 * np.cos(a) ** 2)
        X = x0 + (-.070 if first else -.012 + .046 * i) * s + t * ((.115 if first else .064) * s + point * np.clip(np.cos(a * .8), 0, 1) ** 3)
        V = np.stack([X + 0 * a, y + np.cos(a) * R * 1.02 + .016 - (.010 + down) * i, z + np.sin(a) * R * .98], -1)
        out += plate(V, np.stack(np.broadcast_arrays(a * r / PL, X / PL), -1), [x0, y - .02, z], .0042, trim); at.append((a[0], V))
        if first:
            k = [6, 13, 27, 34]; q = V[-2, k]; out += rivets(q, norm(q - [q[0, 0] - .05, y, z]))
    for i, ang, L in spikes:
        a, V = at[i]; j = np.abs(a - ang).argmin(); p = V[6, j]; o = norm(p - [p[0] - .06, y, z]); out += spike(p, o + [.25, .1, 0], L * s, .0105 * s)
    if guard:            # a plate that stands up against a cut at the neck
        a = np.linspace(-1.25, 1.25, 25)[None]; t = np.linspace(0, 1, 7)[:, None]; R = r * 1.0
        V = np.stack([x0 - .040 * s - .012 * t + 0 * a, y + np.cos(a) * R + guard * t * np.cos(a * .9) ** .6 + .014, z + np.sin(a) * R * (1 + .06 * t)], -1)
        out += plate(V, np.stack(np.broadcast_arrays(a * r / PL, t * guard / PL), -1), [x0 + .1, y, z], .0042, trim)
    x = lambda d: np.abs(d["v"][:, 0]); res = []
    for sg, S in ((1, "Left"), (-1, "Right")):
        for d in out:
            e = dict(d) if sg > 0 else mirror(d); k = sm(x(d), x0 - .01, x0 + .11) * .75 + .12; e["j"], e["w"] = T.w(len(k), (S + "Arm", k), (S + "Shoulder", 1 - k)); res.append((sg, e))
    return res


def front(T, x, y, off, side=1):
    """The height of the draped chest at x, y."""
    f, z, X, Y = T.sheet[side]; w = X[-1] - .045
    at = f(z, [np.interp(y, Y, np.arange(len(Y))), np.interp(np.clip(x, -w, w), X, np.arange(len(X)))], order=1, mode="nearest")
    return side * (at + off)


def trunk_w(T, v):
    y = v[:, 1]; J = T.J; k = sm(y, J["spine_01"][1], J["spine_03"][1]); return T.w(len(y), ("Spine", 1 - k), ("Spine2", k * k), ("Spine1", k * (1 - k) * 1.0 + 1e-4))


def belly(T, trim="Plate", n=4, boss=True):
    """Lames across the belly, pointed in the middle, and a boss on the breast."""
    J = T.J; w0 = .128 if T.male else .108; top, low = J["spine_02"][1] + .035, J["spine_01"][1] - .035; out = []
    for i in range(n):
        y0 = top + (low - top) * i / n; h = (top - low) / n * 1.30; x = np.linspace(-1, 1, 37)[None]; t = np.linspace(0, 1, 7)[:, None]; w = w0 * (1 - .05 * i)
        X = x * w + 0 * t; Yt = y0 + .030 * np.abs(x); Y = Yt - h * t * (1 + 0 * x) - .028 * (1 - np.abs(x)) ** 1.3 * t
        V = np.stack([X, Y, front(T, X, Y, .037 - .002 * i + .007 * t - .030 * np.abs(x) ** 4) + .006 * np.exp(-(X / .02) ** 2)], -1)
        for d in plate(V, np.stack([X / PL, -Y / PL], -1), [0, y0, J["spine_02"][2]], .0036, trim, sides=False): out.append(d)
    if boss:
        y = J["spine_03"][1] + .070; h, w = .062, .036; p = np.array([[0, h], [w * .28, h * .30], [w, 0.0], [w * .28, -h * .30], [0, -h * 1.5], [-w * .28, -h * .30], [-w, 0.0], [-w * .28, h * .30], [0, h]])
        q = np.concatenate([np.linspace(p[i], p[i + 1], 6)[:-1] for i in range(8)] + [p[-1:]]); k = np.linspace(0, 1, 6)[:, None, None]; Q = q[None] * k
        V = np.stack([Q[..., 0], y + Q[..., 1], front(T, Q[..., 0], y + Q[..., 1], .030 + .014 * (1 - k[..., 0]))], -1); out += plate(V, Q / .1, [0, y, 0], .0026, "Brass", "Brass", sides=False)
    for d in out: d["j"], d["w"] = trunk_w(T, d["v"])
    return out


def gorget(T, trim="Plate"):
    nk = T.J["neck_01"]; s = 1 if T.male else .9; out = []
    for i, (r0, r1, y0, y1) in enumerate(((.122, .096, -.030, .004), (.100, .086, -.004, .040), (.090, .092, .030, .066))):
        a = np.linspace(-np.pi, np.pi, 57)[None]; t = np.linspace(0, 1, 6)[:, None]; r = (r0 + (r1 - r0) * t ** .7) * s; low = .030 * np.clip(np.cos(a), 0, 1) ** 2 * (1 - t) + .014 * (1 + np.cos(a)) * .5
        V = np.stack([np.sin(a) * r * 1.08, nk[1] + y0 + (y1 - y0) * t - low, nk[2] - .002 + np.cos(a) * (r * 1.02 + .012 * (np.cos(a) > 0) * np.cos(a) * (1 - t))], -1)[::-1]
        out += plate(V[::-1], np.stack(np.broadcast_arrays(a * .1 / PL, t * .05 / PL), -1), nk + [0, y0, 0], .0036, trim, sides=False)
    for d in out:
        k = sm(d["v"][:, 1], nk[1] + .01, nk[1] + .07) * .5; d["j"], d["w"] = T.w(len(k), ("Spine2", 1 - k), ("Neck", k))
    return out


def tasset(T, y0, y1, mid, half, trim="Plate", n=3, grow=.034, mat="Plate"):
    """Lapping plates that hang from the belt over the thigh."""
    out = []; h = (y0 - y1) / n
    for i in range(n):
        g = grow + .004 * i; d = T.skirt(y0, y1, mat, .045, 1, 0, grow=g, n=41, m=26, parts=(mid - half, mid + half), scale=PL); V = d["v"].reshape(41, 27, 3); L = d["uv"].reshape(41, 27, 2)
        a, b = int(40 * i / n), min(40, int(40 * (i + 1.35) / n)); s = np.linspace(-1, 1, 27); r = np.linspace(0, 1, 8)[:, None] * ((b - a) - 5 * np.abs(s) ** 1.6 * (1 if i == n - 1 else .5) - 2)[None] + a; k = np.minimum(r.astype(int), 39); f = (r - k)[..., None]; c = np.arange(27)[None]
        P = V[k, c] * (1 - f) + V[k + 1, c] * f; o = norm(P * [1, 0, 1] - [0, 0, T.J["pelvis"][2]] * np.array([0, 0, 1.0])); P = P + o * (.007 * np.linspace(0, 1, 8)[:, None, None] - .010 * np.abs(s)[None, :, None] ** 3)
        for e in plate(P, L[k, c], [0, P[..., 1].mean(), T.J["pelvis"][2]], .0036, trim, mat): e["j"], e["w"] = T.leg_weights(e["v"], y0); out.append(e)
        if i == 0: 
            q = P[1, [4, 22]]; 
            for e in rivets(q, norm(q * [1, 0, 1])): e["j"], e["w"] = T.leg_weights(e["v"], y0); out.append(e)
    return out


def gauntlets(T, trim="Plate", spiked=False):
    J = T.J; s = 1 if T.male else .84; wr, el = J["hand_l"], J["lowerarm_l"]; L = wr[0] - el[0]; res = []; parts = []
    at = lambda x: np.array([np.interp(x, [el[0], wr[0]], [el[i], wr[i]]) for i in (1, 2)])
    for x0, x1, r0, r1 in ((wr[0] - .125 * s, wr[0] - .008, .074, .046), (wr[0] - .200 * s, wr[0] - .100 * s, .078, .066)):      # the cuffs, open to the elbow
        a = np.linspace(-np.pi, np.pi, 41)[None]; t = np.linspace(0, 1, 8)[:, None]; x = x1 + (x0 - x1) * t; r = (r1 + (r0 - r1) * t ** 1.5) * s; c = np.array([at(q) for q in x[:, 0]])
        V = np.stack([x + 0 * a - .022 * np.cos(a) * t, c[:, :1] + np.cos(a) * r, c[:, 1:] + np.sin(a) * r * 1.08], -1); parts += plate(V, np.stack(np.broadcast_arrays(a * .06 / PL, x / PL), -1), [0, el[1], el[2]] + np.array([x0, 0, 0]), .0038, trim, sides=False)
        if spiked:
            for j in (14, 20, 26): p = V[4, j]; parts += spike(p, norm(p - [p[0] + .02, *at(p[0])]), .034 * s, .0068 * s)
    for d in parts: res.append((d, ("ForeArm",)))
    up = lambda c: None
    f = T.b["f"]; fn = norm(T.n[f].mean(1)); cc = T.v[f].mean(1); ok = (cc[:, 0] > wr[0] - .004) & (fn[:, 1] > .10)
    d = T.shell(lambda c: ok, .0062, "Plate", 3, .0016, scale=PL)
    out = d + [dict(mirror(e), j=np.array(T.other)[e["j"]], w=e["w"]) for e in d]
    for d, (b,) in res:
        for sg, S in ((1, "Left"), (-1, "Right")):
            e = dict(d) if sg > 0 else mirror(d); e["j"], e["w"] = T.w(len(e["v"]), (S + b, 1.0)); out.append(e)
    return out


# ------------------------------------------------ helms
def helm(T, kind, trim="Plate"):
    e = T.eye; hy, hz = e[1], e[2] - .080; s = 1 if T.male else .955; topy = T.head[:, 1].max() - hy + .016; low = -.128
    n, m = 84, 144; a = np.linspace(-np.pi, np.pi, m + 1)[None]; t = np.linspace(0, 1, n)[:, None]; y = topy + (low - topy) * t; f = np.clip(np.cos(a), 0, 1); q = np.clip((y - .035) / (topy - .035), 0, 1)
    if kind == "great":
        k = np.where(q > 0, (1 - np.clip(q, 0, 1) ** 5 * .999) ** .30, 1); r = k * (1.0 + .03 * (y < 0)); keel = .020 * f ** 6
    elif kind == "barbute":
        k = np.sqrt(np.maximum(1 - q ** 1.7, 0)); r = k * (1 - .05 * sm(-y, .02, .12)); y = y + .030 * q ** 5; keel = .026 * f ** 8
    else:
        k = np.sqrt(np.maximum(1 - q ** 2.2, 0)); r = k * (1 - .07 * sm(-y, .02, .13)); keel = .018 * f ** 5 * (1 - q)
    rx, rz = .1005 * s, .1235 * s; jaw = 1 - .16 * sm(-y, .03, .13) * f ** 2 if kind != "great" else 1
    V = np.stack([np.sin(a) * rx * r, hy + y + 0 * a - (.028 * f ** 2 * t ** 6), hz + np.cos(a) * rz * r * jaw + keel * np.minimum(k * 2, 1)], -1)
    uv = np.stack(np.broadcast_arrays(a * .1 / PL, -y / PL), -1); d = turn(grid(V, uv, "Plate"), [0, hy, hz])
    A = np.broadcast_to(a, V.shape[:2]).reshape(-1)[d["f"]].mean(1); Y = np.broadcast_to(y, V.shape[:2]).reshape(-1)[d["f"]].mean(1); ab = np.abs(A)
    if kind == "great":
        hole = (ab > .10) & (ab < .86) & (np.abs(Y - .004) < .0085); 
        for i in range(4): hole |= (np.abs(ab - .30 - .16 * i) < .022) & (np.abs(Y + .058 - .012 * i) < .022)
    elif kind == "barbute":
        hole = ((ab > .05) & (ab < .80) & (np.abs(Y - .002 - .010 * (ab - .4)) < .0100)) | ((ab < .055) & (Y < -.040) & (Y > -.115))
    else:
        hole = ((ab > .13) & (ab < .80) & (Y < .016 + .020 * (ab - .4)) & (Y > -.012 + .026 * (ab - .4))) | ((ab < .10) & (Y < -.055) & (Y > -.125))
    low_ = hole & (Y < -.030); deep = np.unique(d["f"][low_]); d["f"] = d["f"][~(hole & ~low_)]; out = [d]         # eye slits are open, the breaths are only black
    c = np.ones((n, m + 1)); c *= .72 + .28 * sm(np.abs(y - .004), .008, .035); d["c"] = np.c_[np.repeat(c.reshape(-1, 1), 3, 1), np.ones(c.size)]; d["c"][deep, :3] = .015
    out.append(tube(V[-1], [.0050, .0050], trim, 8, .1))
    row = lambda yy: np.array([V[np.abs(y[:, 0] - yy).argmin(), j] for j in range(m + 1)]); col = lambda j, y0, y1: V[(y[:, 0] < y0) & (y[:, 0] > y1), j]
    grow = lambda P, o: P + norm(P - [0, 0, hz] - np.array([0, 1, 0]) * P[:, 1:2]) * o
    if kind == "great":
        for yy in (.030, -.022): out.append(tube(grow(row(yy), .001), [.0052, .0052], trim, 8, .1))
        out.append(tube(grow(col(m // 2, .030, -.126), .002), [.0064, .0064], trim, 8, .1))
        for j in range(12):          # the crown
            i = int(j * m / 12); p = V[np.abs(y[:, 0] - (topy - .030)).argmin(), i]; big = 1 if j % 2 == 0 else .62; o = norm(p * [1, 0, 1] - [0, 0, hz]); w = np.cross(o, [0, 1, 0])
            out += leaf(p - [0, .024, 0] + o * .004, p + np.array([0, .072 * big, 0]) + o * .012, w, o, lambda x, b=big: .0135 * (1 - x) ** .8 * (.7 + .3 * b), "Plate", thick=.006)
        for j in range(12): p = V[np.abs(y[:, 0] - .030).argmin(), int((j + .5) * m / 12)]; out += rivets([p], [norm(p * [1, 0, 1] - [0, 0, hz])])
    elif kind == "barbute":
        out.append(tube(grow(np.concatenate([V[:4:-1, 0], V[5:44, m // 2]]) if False else V[6:40, m // 2], .001), [.0030, .0056, .0040], trim, 8, .1))
        for sg in (1, -1):
            for j in range(5): p = V[int(n * (.42 + .10 * j)), m // 2 + sg * int(m * .27)]; out += rivets([p], [norm(p * [1, 0, 1] - [0, 0, hz])])
        b = row(.026); out.append(tube(grow(b, .0015), [.0048, .0048], trim, 8, .1))
    else:
        b = np.abs(np.linspace(-1, 1, 33)); j = (m // 2 + np.linspace(-.17, .17, 33) * m).round().astype(int); yy = .024 + .030 * b - .012 * np.exp(-(b / .12) ** 2)       # angry brows
        P = np.array([V[np.abs(y[:, 0] - v_).argmin(), i] for v_, i in zip(yy, j)]); P[1:-1] = P[1:-1] * .5 + (P[:-2] + P[2:]) * .25; out.append(tube(grow(P, .003), [.0030, .0085, .0095, .0085, .0030], trim, 9, .1))
        out.append(tube(grow(V[4:44, m // 2], .001), [.0020, .0060, .0070, .0050], trim, 8, .1))
        for sg in (1, -1):
            p = np.array([sg * .086 * s, hy + .062, hz + .008]); H = spline([p, p + [sg * .070, .012, .006], p + [sg * .118, .070, .012], p + [sg * .112, .150, .010], p + [sg * .070, .215, .022]], 34)
            out.append(tube(H, [.0250, .0240, .0215, .0170, .0110, .0010], "HornDark", 14, .10, bump=lambda tt, b_: 1 + .045 * np.sin(tt * 70) * (1 - tt)))
            out.append(tube(H[:3], [.0300, .0285], trim, 14, .1)); 
        for j in range(5): p = V[max(2, int(n * (.05 + .075 * j))), m // 2 if j else 0]
    for d in out: d["j"], d["w"] = T.w(len(d["v"]), ("Head", 1.0))
    return out


def hood(T, seed=2):
    """A deep hood: the face lies in its shadow."""
    e = T.eye; nk = T.J["neck_01"]; s = 1 if T.male else .95; n, m = 34, 61; t = np.linspace(0, 1, n)[:, None]; b = np.linspace(-1, 1, m)[None]; g = b * 2.55
    zc = e[2] + .052 - .245 * t ** .9; grow = 1 - .45 * np.clip((t - .55) / .45, 0, 1) ** 2.0
    rx = (.098 + .016 * np.sin(np.clip(t * 1.6, 0, 1) * np.pi)) * grow * s; ry = (.128 + .012 * np.sin(t * np.pi)) * (1 - .52 * np.clip((t - .5) / .5, 0, 1) ** 2) * s
    yc = e[1] + .008 - .040 * t ** 2; X = np.sin(g) * rx; Y = yc + np.cos(g) * ry; under = np.cos(g) < 0
    Y = np.where(under, yc + np.cos(g) * (yc - nk[1] + .010) / .84, Y); X = np.where(under, np.sin(g) * rx * (1 + .10 * np.cos(g)), X)
    peak = np.exp(-(g / .75) ** 2); Z = zc + .050 * peak * (1 - t) ** 2 - .030 * np.clip(-np.cos(g), 0, 1) * (1 - t); Y = Y - .034 * peak * (1 - t) ** 3; X = X * (1 - .10 * (1 - t) ** 2)
    fo = .0045 * np.sin(g * 5 + t * 9 + seed) * np.sin(np.pi * np.clip(t * 1.1, 0, 1)); V = np.stack([X * (1 + fo * 8), Y + fo, Z], -1); V[-1, :, 0] = 0; V[-2, :, 0] *= .45; 
    d = turn(grid(V, np.stack(np.broadcast_arrays(g * .11 / .12, t * .30 / .12), -1), "Wool"), [0, e[1], e[2] - .06]); rim = tube(V[0], [.0062, .0062], "Wool", 8)
    inner = grid(V * [.965, 1, 1] - [0, .004, 0], np.stack(np.broadcast_arrays(g, t), -1), "Wool"); 
    if ((inner["n"] * (inner["v"] - np.array([0, e[1], e[2] - .06]))).sum(1)).mean() > 0: inner["f"] = inner["f"][:, ::-1]; inner["n"] = -inner["n"]
    inner["c"] = np.full((len(inner["v"]), 4), .16); inner["c"][:, 3] = 1; out = [d, rim, inner]
    for q in out: k = sm(q["v"][:, 1], nk[1] + .015, nk[1] + .085); q["j"], q["w"] = T.w(len(k), ("Head", k), ("Neck", (1 - k) * .5), ("Spine2", (1 - k) * .5))
    return out


def sack(T):
    """A headsman's hood: a leather bag to the shoulders, laced down the front, with two holes to see through."""
    e = T.eye; nk = T.J["neck_01"]; hy, hz = e[1], e[2] - .080; s = 1 if T.male else .955; topy = T.head[:, 1].max() - hy + .050; low = nk[1] - .070 - hy
    n, m = 96, 150; a = np.linspace(-np.pi, np.pi, m + 1)[None]; t = np.linspace(0, 1, n)[:, None]; y = topy + (low - topy) * t; f = np.clip(np.cos(a), 0, 1); q = np.clip((y - .03) / (topy - .03), 0, 1)
    d0 = sm(-y, .09, -low); k = np.sqrt(np.maximum(1 - q ** 1.35, 0)); fold = (np.sin(a * 7 + 1.3) * .6 + np.sin(a * 12 + y * 20) * .4) * (.015 + .075 * d0 ** 1.2) + .012 * np.sin(y * 95 + a * 2) * (1 - q)
    rx = (.0985 + .062 * d0 ** 1.3) * s * k * (1 + fold); rz = (.1230 + .020 * d0) * s * k * (1 + fold); V = np.stack([np.sin(a) * rx, hy + y + 0 * a - .035 * f ** 2 * t ** 8, hz + np.cos(a) * rz + .010 * f ** 6 * np.minimum(k * 2, 1) - .030 * q ** 2 - .050 * d0 * np.clip(-np.cos(a), 0, 1) ** .5], -1)
    d = turn(grid(V, np.stack(np.broadcast_arrays(a * .1 / .12, -y / .12), -1), "Leather"), [0, hy, hz]); c = V.reshape(-1, 3)[d["f"]].mean(1); ex = .0315 if T.male else .030
    r = np.hypot((np.abs(c[:, 0]) - ex) / .0190, (c[:, 1] - e[1] - .001) / .0105); d["f"] = d["f"][~((r < 1) & (c[:, 2] > hz))]
    v = d["v"]; r = np.hypot((np.abs(v[:, 0]) - ex) / .0190, (v[:, 1] - e[1] - .001) / .0105); g = .30 + .70 * sm(r, .9, 1.9); g = np.where(v[:, 2] > hz, g, 1) * (.75 + .25 * np.clip(.5 + 9 * fold.reshape(-1), 0, 1)); d["c"] = np.c_[np.repeat(g[:, None], 3, 1), np.ones(len(g))]; out = [d, tube(V[-1], [.0040, .0040], "Leather", 8)]
    mid = lambda yy, aa=0: V[np.abs(y[:, 0] - yy).argmin(), m // 2 + aa]
    out.append(tube(spline([mid(x) + [0, 0, .0015] for x in np.linspace(topy * .75, low + .02, 14)], 60), [.0022, .0022], "Leather", 6))
    for x in np.arange(.075, low + .05, -.021):          # the lacing
        for sg in (1, -1): out.append(tube([mid(x + .007, -4 * sg) + [0, 0, .002], mid(x) + [0, 0, .005], mid(x - .007, 4 * sg) + [0, 0, .002]], [.0016, .0016], "Straw", 6))
    cord = np.array([V[np.abs(y[:, 0] + .118).argmin(), j] for j in range(0, m + 1, 3)]); out.append(tube((cord - [0, 0, hz]) * [1.03, 1, 1.03] + [0, 0, hz], [.0050, .0050], "Straw", 9, .08, bump=lambda tt, b: 1 + .2 * np.abs(np.sin(b * 1.5 + tt * 90))))
    for d in out: k = sm(d["v"][:, 1], nk[1] - .01, nk[1] + .06); d["j"], d["w"] = T.w(len(k), ("Head", k), ("Spine2", (1 - k) * .7), ("Neck", (1 - k) * .3))
    return out


# ------------------------------------------------ odds and ends of the dead
def skull(T, y, ang, s, grow=.050):
    w = T.ring(y + .03, grow); at = np.array([np.sin(ang) * w[0], y, (w[1] + w[2]) / 2 + np.cos(ang) * (w[1] - w[2]) / 2]); th, ph = np.meshgrid(np.linspace(0, np.pi, 33), np.linspace(-np.pi, np.pi, 45), indexing="ij")
    D = np.stack([np.sin(th) * np.sin(ph), np.cos(th), np.sin(th) * np.cos(ph)], -1); P = D * [.80, .95, 1.0]; lo = np.clip(-D[..., 1], 0, 1); P[..., 0] *= 1 - .42 * lo; P[..., 1] -= .28 * lo * (D[..., 2] > 0) * D[..., 2]; P[..., 2] *= 1 - .22 * lo * (D[..., 2] < 0)
    hole = lambda x, y_, rx, ry: np.exp(-(((np.abs(D[..., 0]) - x) / rx) ** 2 + ((D[..., 1] - y_) / ry) ** 2) ** 2) * (D[..., 2] > 0)
    k = np.clip(hole(.36, -.08, .19, .17) + hole(.0, -.38, .09, .11) + .7 * hole(.0, -.78, .30, .035), 0, 1); P *= (1 - .30 * k)[..., None]
    o = np.array([np.sin(ang), 0, np.cos(ang)]); x = np.array([np.cos(ang), 0, -np.sin(ang)]); V = at + s * (P[..., :1] * x + P[..., 1:2] * [0, 1.0, 0] + P[..., 2:] * o)
    d = turn(grid(V, np.stack([ph * .3, th * .4], -1), "Tusk"), at); d["c"] = np.c_[np.repeat((1 - .93 * k).reshape(-1, 1), 3, 1), np.ones(k.size)]; d["j"], d["w"] = T.w(len(d["v"]), ("Hips", 1.0)); return d


def chain(T, P, r=.0085, w=.0021, mat="Iron", bones=(("Hips", 1.0),)):
    """Links along a line."""
    P = np.asarray(P, float); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; n = max(2, int(L[-1] / (r * 1.75))); out = []; tt = np.linspace(0, L[-1], n + 1); q = np.stack([np.interp(tt, L, P[:, i]) for i in range(3)], 1); a = np.linspace(0, 2 * np.pi, 15)
    for i in range(n):
        c = (q[i] + q[i + 1]) / 2; u = norm(q[i + 1] - q[i]); x = norm(np.cross(u, [.2, .1, 1.0])); x = x if i % 2 else np.cross(u, x)
        out.append(tube(c + np.outer(np.cos(a), u) * r * 1.35 + np.outer(np.sin(a), x) * r * .8, [w, w], mat, 6, .1, up=np.cross(u, x)))
    for d in out: d["j"], d["w"] = T.w(len(d["v"]), *bones)
    return out


def swag(T, y, a0, a1, drop, grow=.046):
    a = np.linspace(a0, a1, 40); t = np.linspace(0, 1, 40); w = T.ring(y, grow); return np.stack([np.sin(a) * w[0], y - drop * 4 * t * (1 - t), (w[1] + w[2]) / 2 + np.cos(a) * (w[1] - w[2]) / 2 + .010 * np.sin(t * np.pi)], 1)


def rope(T, y, grow=.034, r=.011):
    w = T.ring(y, grow); a = np.linspace(-np.pi, np.pi, 91); P = np.stack([np.sin(a) * w[0], y + .006 * np.sin(a * 2), (w[1] + w[2]) / 2 + np.cos(a) * (w[1] - w[2]) / 2], 1); out = []
    tw = lambda t, b: 1 + .22 * np.abs(np.sin(b * 1.5 + t * 160)); out.append(tube(P, [r, r], "Straw", 12, .08, bump=tw))
    c = np.array([.018, y, w[1] + .004]); out.append(rock(c, [r * 2.0, r * 1.7, r * 1.5], 4, "Straw"))
    for dx, L in ((.012, .26), (.034, .20)): out.append(tube(spline([c, c + [dx, -.05, .014], c + [dx * 1.4, -L * .6, .018], c + [dx, -L, .010]], 26), [r * .85, r * .8, r * 1.3], "Straw", 10, .08, bump=lambda t, b: 1 + .22 * np.abs(np.sin(b * 1.5 + t * 45))))
    for d in out: d["j"], d["w"] = T.leg_weights(d["v"], y + .02)
    return out


def strap(T, side=1, mat="Leather", w=.021):
    """Across the chest from one shoulder to the other hip, front and back."""
    J = T.J; out = []; x0, x1 = side * (J["upperarm_l"][0] - .070), -side * (.125 if T.male else .105); y0, y1 = J["neck_01"][1] - .030, J["spine_01"][1] + .015; t = np.linspace(0, 1, 40)[None]; s = np.linspace(-1, 1, 6)[:, None]; u = norm(np.array([x1 - x0, y1 - y0])); p = np.array([-u[1], u[0]])
    for z in (1, -1):
        X = x0 + (x1 - x0) * t + p[0] * s * w; Y = y0 + (y1 - y0) * t + p[1] * s * w; V = np.stack([X, Y, front(T, X, Y, .044 + .003 * (1 - s * s), z)], -1); d = turn(grid(V, np.stack(np.broadcast_arrays(s * .2, t * 3), -1), mat), [0, (y0 + y1) / 2, J["spine_02"][2]]); out.append(d)
        if z > 0:
            q = V[2:4, 4:-4:5].mean(0); out += rivets(q, np.tile([0, 0, 1.0], (len(q), 1)))
    for d in out: d["j"], d["w"] = trunk_w(T, d["v"])
    return out


def make(sex):
    T = Tailor(sex); J = T.J; nm = {i: b for b, i in T.rig.index.items()}
    T.other = [T.rig.index[(nm[i].replace("Left", "Right") if "Left" in nm[i] else nm[i])] for i in range(len(nm))]
    waist, hip, knee, ankle, neck = J["spine_01"][1], J["thigh_l"][1], J["calf_l"][1], J["foot_l"][1], J["neck_01"][1]
    many = lambda piece, ds: [T.add(piece, d, None, None) for d in ds]
    # ---- plate
    for name, kw in (("PauldronSpiked", dict(lames=5, r=.118, guard=.0, spikes=[(0, -.85, .080), (0, -.1, .125), (0, .65, .080), (1, -.50, .085), (1, .35, .085), (2, -.1, .075), (3, -.1, .060)])),
                     ("PauldronGreat", dict(lames=5, r=.124, trim="Brass", guard=.052, point=.030)), ("PauldronRound", dict(lames=4, r=.112, guard=.040))):
        both = pauldron(T, **kw)
        for sg, d in both: T.add(name, d)
        if name == "PauldronSpiked":
            for sg, d in both:
                if sg > 0: T.add("PauldronOne", dict(d))
    many("Belly", belly(T)); many("BellyGilt", belly(T, "Brass", 5)); many("Gorget", gorget(T)); many("GorgetGilt", gorget(T, "Brass"))
    for piece, trim in (("Tassets", "Plate"), ("TassetsGilt", "Brass")):
        for mid, half, y1 in ((.68, .40, knee + .10), (-.68, .40, knee + .10), (1.60, .42, knee + .16), (-1.60, .42, knee + .16)): many(piece, tasset(T, waist + .012, y1, mid, half, trim, grow=.046 if abs(mid) == 1.60 else .042))
    many("Gauntlets", gauntlets(T)); many("GauntletsSpiked", gauntlets(T, spiked=True)); many("GauntletsGilt", gauntlets(T, "Brass"))
    for k, n in (("great", "HelmCrown"), ("barbute", "HelmBarbute"), ("horn", "HelmHorned"), ("barbute", "HelmGilt")): many(n, helm(T, k, "Brass" if n in ("HelmCrown", "HelmGilt") else "Plate"))
    # ---- torn cloth
    def hang(piece, y0, y1, seed, deep=.45, count=9, red=0, **k):
        n = 60; m = k.pop("m", 120); d = T.skirt(y0, y1, k.pop("mat", "Wool"), k.pop("flare", .07), k.pop("folds", 9), k.pop("deep_", .08), n=n, m=m, seed=seed, **k); d = tear(d, n, tatter(m + 1, seed, deep, count)); T.add(piece, blood(d, seed, red) if red else d)
    for red, piece in ((0, "Surcoat"), (.42, "SurcoatBlood")):
        for p, s in (((-.60, .60), 8), ((np.pi - .75, np.pi + .75), 9)): hang(piece, waist + .02, ankle + .16, s, .30, 8, red, parts=p, grow=.040, folds=5, m=70)
        for p, s in (((.52, 1.25), 10), ((-1.25, -.52), 11)): hang(piece, waist + .02, knee - .02, s, .55, 6, red, parts=p, grow=.030, folds=6, m=44)
        q = T.shell(lambda c: (np.abs(c[:, 0]) < .125) & (c[:, 1] > waist - .01) & (c[:, 1] < neck + .012 - .055 * sm(c[:, 2], -.02, .09)), .030, "Wool", 14, .0045, drape=True)
        T.add(piece, q)
        if red: T.out[piece] = [blood(d, 5, red * .7) if d["mat"] == "Wool" else d for d in T.out[piece]]
    for i, (p, y1) in enumerate((((-.42, .42), knee - .10), ((.35, 1.15), knee - .02), ((-1.15, -.35), knee - .06), ((1.0, 2.0), knee - .10), ((-2.0, -1.0), knee + .02), ((1.9, 2.75), knee - .06), ((-2.75, -1.9), knee - .12), ((2.65, 3.65), knee - .02))): hang("Strips", waist + .02, y1 - .06 * (i % 3), 20 + i, .82, 7, parts=p, grow=.047 + .006 * (i % 2), folds=15, deep_=.15, flare=.060, m=64)
    for i, (y0, y1, g, fl) in enumerate(((waist + .02, ankle - .005, .020, .165 if T.male else .085), (waist + .02, knee - .13, .030, .110 if T.male else .055), (waist + .02, knee + .10, .038, .060 if T.male else .03))): hang("RobeTorn", y0, y1, 40 + i, .42, 22, grow=g if T.male else .015 + .004 * i, flare=fl, folds=15, deep_=.18 if T.male else .11, m=240)
    T.add("RobeTorn", T.shell(lambda c: (np.abs(c[:, 0]) < J["hand_l"][0] - .025) & (c[:, 1] > waist - .02) & (c[:, 1] < neck + .012 - .045 * sm(c[:, 2], -.02, .09)), .015, "Wool", 14, .0045, wrinkle=.004, drape=True))
    for i, s in enumerate((1, -1)):
        n, m = 30, 90; t = np.linspace(0, 1, n)[:, None]; a = np.linspace(-np.pi, np.pi, m + 1)[None]; xa, xb = J["upperarm_l"][0] + .10, J["hand_l"][0] + .075; x = xa + t * (xb - xa); k = 1 if T.male else .88; r = np.interp(t, [0, .35, 1], [.064, .072, .150]) * k
        at = [np.interp(x[:, 0], [J[b][0] for b in ("upperarm_l", "lowerarm_l", "hand_l")], [J[b][c] for b in ("upperarm_l", "lowerarm_l", "hand_l")])[:, None] for c in (1, 2)]; fo = 1 + .09 * t * np.sin(a * 7 + s) + .05 * t * np.sin(a * 12)
        V = np.stack([s * (x + 0 * a), at[0] + np.cos(a) * r * fo * .92, at[1] - .35 * r * t ** 2 + np.sin(a) * r * fo], -1); d = grid(V, np.stack(np.broadcast_arrays(a * .09 / .12, x / .12), -1), "Wool")
        c = np.stack([d["v"][:, 0], np.interp(np.abs(d["v"][:, 0]), x[:, 0], at[0][:, 0]), np.interp(np.abs(d["v"][:, 0]), x[:, 0], at[1][:, 0])], 1); d = turn(d, c); d["c"] = np.c_[np.repeat(np.clip(.8 + (fo - 1) * 3 * np.ones_like(V[..., 0]), .4, 1).reshape(-1, 1), 3, 1), np.ones(V[..., 0].size)]
        S = "Left" if s > 0 else "Right"; el = J["lowerarm_l"][0]; k = sm(np.abs(d["v"][:, 0]), el - .06, el + .06); d["j"], d["w"] = T.w(len(k), (S + "Arm", 1 - k), (S + "ForeArm", k)); T.add("RobeTorn", tear(d, n, tatter(m + 1, 50 + i, .50, 9)))
    for piece, y1, wide, seed, deep in (("CloakTorn", ankle + .02, .40, 3, .50), ("CapeTorn", hip - .16, .30, 7, .55)):
        ds = T.cloak(y1, "Wool", wide, off=.062, seed=seed, folds=11, deep=.042); T.add(piece, [tear(ds[0], 40, tatter(72 * 3, seed + 60, deep, 20)[1::3] if False else tatter(72, seed + 60, deep, 13, .06, .05))] + ds[1:])
    d = T.mantle(.17, "Wool", .026, .036, .020, 9, .02); T.add("Cowl", tear(d, 18, tatter(81, 71, .40, 9, .10, .05)))
    many("DeepHood", hood(T))
    many("Mask", sack(T))
    many("Rope", rope(T, waist + .012)); many("Strap", strap(T)); many("StrapCross", strap(T) + strap(T, -1))
    many("Relics", [skull(T, waist - .085, -.95, .034), skull(T, waist - .115, -1.32, .029)]); many("Relics", chain(T, swag(T, waist + .000, -.5, -1.9, .085))); many("Relics", chain(T, swag(T, waist - .005, .35, 1.5, .11)))
    many("Relics", [d for a_ in (.95,) for d in pouch(T, waist - .060, a_, .040)])
    nk = J["neck_01"]; a = np.linspace(-np.pi, np.pi, 60); Q = np.stack([np.sin(a) * .115, nk[1] - .035 - .085 * np.clip(np.cos(a), 0, 1) ** 1.5 + .075 * np.clip(-np.cos(a), 0, 1), 0 * a], 1); Q[:, 2] = np.where(np.cos(a) > .1, front(T, Q[:, 0], Q[:, 1], .040), nk[2] + np.cos(a) * .11); many("Chains", chain(T, Q, .011, .0028, bones=(("Spine2", 1.0),)))
    T.save("War")


if __name__ == "__main__":
    for s in (sys.argv[1:] or ("Male", "Female")): make(s)
