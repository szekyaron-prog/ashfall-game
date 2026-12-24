"""Simple solids with UVs: tubes, leaves, domes, rocks. Everything returns dicts of v, n, uv, f."""
import numpy as np
import mesh as M
from noise3 import fbm, cells

norm = lambda a: a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-9)


def spline(pts, n):
    """A smooth line through the points."""
    p = np.asarray(pts, float); p = np.concatenate([2 * p[:1] - p[1:2], p, 2 * p[-1:] - p[-2:-1]])
    t = np.linspace(0, len(p) - 3 - 1e-6, n); i = t.astype(int); u = (t - i)[:, None]
    a, b, c, d = p[i], p[i + 1], p[i + 2], p[i + 3]
    return .5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u ** 2 + (3 * b - a - 3 * c + d) * u ** 3)


def grid(V, uv, mat, flip=False):
    """(a, b, 3) points -> a surface."""
    a, b = V.shape[:2]
    i = (np.arange(a - 1)[:, None] * b + np.arange(b - 1)).reshape(-1)
    f = np.concatenate([np.stack([i, i + 1, i + b + 1], 1), np.stack([i, i + b + 1, i + b], 1)])
    if flip:
        f = f[:, ::-1]
    v = V.reshape(-1, 3)
    return dict(v=v, n=M.normals(v, f), uv=uv.reshape(-1, 2), f=f, mat=mat)


def tube(path, r, mat, seg=14, scale=.10, flat=1.0, up=None, bump=None):
    """r: radius along the path. bump(t, angle, path point) scales it."""
    path = np.asarray(path, float); n = len(path); r = np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(r)), r)
    tg = norm(np.gradient(path, axis=0)); a = np.zeros_like(tg)
    a[0] = norm(np.cross(tg[0], [0, 0, 1.0] if up is None else up))
    for i in range(1, n):
        a[i] = norm(a[i - 1] - tg[i] * (a[i - 1] @ tg[i]))
    b = np.cross(tg, a)
    an = np.linspace(0, 2 * np.pi, seg + 1)
    k = np.ones((n, seg + 1)) if bump is None else bump(np.linspace(0, 1, n)[:, None], an[None])
    V = path[:, None] + (np.cos(an)[None, :, None] * a[:, None] + flat * np.sin(an)[None, :, None] * b[:, None]) * (r[:, None] * k)[..., None]
    L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]
    uv = np.stack(np.broadcast_arrays(an[None] / (2 * np.pi) * max(1, round(2 * np.pi * r.max() / scale)), L[:, None] / scale), -1)
    d = grid(V, uv, mat)
    c = path.repeat(seg + 1, 0)
    if ((d["n"] * (d["v"] - c)).sum(1)).mean() < 0:
        d["f"] = d["f"][:, ::-1]; d["n"] = -d["n"]
    return d


def leaf(base, tip, wide, normal, width, mat, cup=.0, curl=0.0, na=12, nb=9, thick=.0025, edge=0.0, inner=None):
    """A pointed ear or a feather: width(t) is its half width along the way, cup bends the sides forward."""
    base, tip = np.asarray(base, float), np.asarray(tip, float)
    t = np.linspace(0, 1, na)[:, None]; s = np.linspace(-1, 1, nb)[None]
    w = norm(np.asarray(wide, float)); nn = norm(np.asarray(normal, float))
    W = np.array([width(x) for x in t[:, 0]])[:, None]
    mid = base + (tip - base) * t
    P = mid[:, None] + (w * (s * W)[..., None]) + nn * (cup * s ** 2 * W + curl * t ** 2)[..., None]
    if edge:
        P += nn * (edge * np.sin(t * 23 + 3 * s) * np.abs(s) ** 2 * W)[..., None]
    L = np.linalg.norm(tip - base)
    uv = np.stack(np.broadcast_arrays((s * .5 + .5), t), -1)
    front = grid(P + nn * thick / 2, uv, inner or mat)
    if (front["n"] @ nn).mean() < 0:
        front["f"] = front["f"][:, ::-1]; front["n"] = -front["n"]
    k = (1 - np.abs(s) ** 4) * thick
    back = grid(P - nn * k[..., None] / 2, uv, mat)
    if (back["n"] @ nn).mean() > 0:
        back["f"] = back["f"][:, ::-1]; back["n"] = -back["n"]
    return [front, back]


def rock(c, r, seed, mat, scale=.12):
    """A broken stone: a ball cut by planes."""
    a, b = np.meshgrid(np.linspace(0, np.pi, 13), np.linspace(0, 2 * np.pi, 21), indexing="ij")
    D = np.stack([np.sin(a) * np.cos(b), np.cos(a), np.sin(a) * np.sin(b)], -1)
    rng = np.random.default_rng(seed); q = norm(rng.normal(size=(22, 3))); h = rng.uniform(.72, 1.0, 22)
    k = np.min(np.where(D @ q.T > .05, h / np.maximum(D @ q.T, .05), 9), -1)
    V = np.asarray(c) + D * np.minimum(k, 1.35)[..., None] * np.asarray(r)
    d = grid(V, np.stack([b * .16, a * .3], -1) * (np.mean(r) / .05), mat)
    if ((d["n"] * (d["v"] - np.asarray(c))).sum(1)).mean() < 0:
        d["f"] = d["f"][:, ::-1]; d["n"] = -d["n"]
    # facets
    v = d["v"][d["f"]].reshape(-1, 3); f = np.arange(len(v)).reshape(-1, 3); fn = norm(np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]))
    return dict(v=v, uv=d["uv"][d["f"]].reshape(-1, 2), f=f, n=norm(np.repeat(fn, 3, 0) * .8 + d["n"][d["f"]].reshape(-1, 3) * .2), mat=mat)


def lathe(c, prof, mat, seg=40, scale=.12, wobble=0.0, seed=1, squash=(1, 1)):
    """prof: [radius, height] around the y axis at c."""
    p = np.asarray(prof, float); an = np.linspace(0, 2 * np.pi, seg + 1)
    V = np.stack([p[:, 0:1] * np.sin(an) * squash[0], np.broadcast_to(p[:, 1:2], (len(p), seg + 1)), p[:, 0:1] * np.cos(an) * squash[1]], -1)
    if wobble:
        k = fbm(np.stack([np.sin(an), np.cos(an), an * 0], -1) * 1.0, 1.3, 3, seed)[None, :] * wobble; k[..., -1] = k[..., 0]
        V[..., 0] *= 1 + k; V[..., 2] *= 1 + k; V[..., 1] += p[:, 0:1] * k * .5
    L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
    uv = np.stack(np.broadcast_arrays(an[None] / (2 * np.pi) * 4, L[:, None] / scale), -1)
    return grid(V + np.asarray(c), uv, mat)


def mirror(d):
    e = dict(d, v=d["v"] * [-1, 1, 1], n=d["n"] * [-1, 1, 1], f=d["f"][:, ::-1])
    return e
