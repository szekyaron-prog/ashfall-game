"""Mesh helpers: welding, normals, Loop subdivision that carries UVs, weights and shapes."""
import numpy as np


def weld(v, tol=1e-5):
    _, first, inv = np.unique(np.round(v / tol).astype(np.int64), axis=0, return_index=True, return_inverse=True)
    return first, inv.reshape(-1)


def normals(v, f, ids=None):
    """Smooth normals, shared across UV seams."""
    if ids is None:
        ids = weld(v)[1]
    n = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    acc = np.zeros((ids.max() + 1, 3))
    for k in range(3):
        a, b = v[f[:, (k + 1) % 3]] - v[f[:, k]], v[f[:, (k + 2) % 3]] - v[f[:, k]]
        ang = np.arccos(np.clip((a * b).sum(1) / np.maximum(np.linalg.norm(a, axis=1) * np.linalg.norm(b, axis=1), 1e-12), -1, 1))
        np.add.at(acc, ids[f[:, k]], n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12) * ang[:, None])
    acc /= np.maximum(np.linalg.norm(acc, axis=1, keepdims=True), 1e-9)
    return acc[ids]


def compact(d, keep):
    """Only the triangles in keep, and only the vertices they use."""
    f = d["f"][keep]
    used, inv = np.unique(f, return_inverse=True)
    out = dict(d, f=inv.reshape(-1, 3))
    for k in ("v", "n", "uv", "j", "w"):
        out[k] = d[k][used]
    out["keys"] = {k: a[used] for k, a in d.get("keys", {}).items()}
    return out


def join(ds):
    out, base = dict(ds[0]), 0
    fs = []
    for d in ds:
        fs.append(d["f"] + base); base += len(d["v"])
    out["f"] = np.concatenate(fs)
    for k in ("v", "n", "uv", "j", "w"):
        out[k] = np.concatenate([d[k] for d in ds])
    names = [k for d in ds for k in d.get("keys", {})]
    out["keys"] = {k: np.concatenate([d.get("keys", {}).get(k, np.zeros_like(d["v"])) for d in ds]) for k in dict.fromkeys(names)}
    return out


def dense(j, w, nb):
    W = np.zeros((len(j), nb))
    np.add.at(W, (np.arange(len(j))[:, None], j), w)
    return W


def sparse(W):
    j = np.argsort(-W, 1)[:, :4]
    w = np.take_along_axis(W, j, 1)
    return j, w / np.maximum(w.sum(1, keepdims=True), 1e-9)


def subdivide(d, nb, smooth=True):
    """One Loop step. Positions (and shapes) are smoothed on the welded surface, UVs stay on their islands."""
    f, first, ids = d["f"], *weld(d["v"])
    nv = len(d["v"])
    e = np.sort(np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), 1)
    ue, ei = np.unique(e, axis=0, return_inverse=True)
    ei = ei.reshape(3, -1).T + nv
    a, b, c = f.T
    nf = np.concatenate([np.stack([a, ei[:, 0], ei[:, 2]], 1), np.stack([ei[:, 0], b, ei[:, 1]], 1), np.stack([ei[:, 2], ei[:, 1], c], 1), ei[:, [0, 1, 2]]])
    mid = lambda x: np.concatenate([x, (x[ue[:, 0]] + x[ue[:, 1]]) / 2])
    out = dict(d, f=nf, uv=mid(d["uv"]))
    out["j"], out["w"] = sparse(mid(dense(d["j"], d["w"], nb)))
    if not smooth:
        out["v"] = mid(d["v"]); out["n"] = mid(d["n"]); out["keys"] = {k: mid(x) for k, x in d.get("keys", {}).items()}
        return out
    # welded topology
    wf = ids[f]; m = ids.max() + 1
    we = np.sort(np.concatenate([wf[:, [0, 1]], wf[:, [1, 2]], wf[:, [2, 0]]]), 1)
    opp = np.concatenate([wf[:, 2], wf[:, 0], wf[:, 1]])
    good = we[:, 0] != we[:, 1]
    u, inv, cnt = np.unique(we[good], axis=0, return_inverse=True, return_counts=True)
    inv = inv.reshape(-1)
    border = cnt != 2
    bv = np.zeros(m, bool); bv[u[border]] = True
    deg = np.zeros(m); np.add.at(deg, u[:, 0], 1); np.add.at(deg, u[:, 1], 1)
    beta = np.where(deg == 3, 3 / 16, 3 / (8 * np.maximum(deg, 1)))
    lut = {(int(p), int(q)): i for i, (p, q) in enumerate(u)}
    pick = np.array([lut.get((min(p, q), max(p, q)), -1) for p, q in ids[ue]])

    def loop(X):
        x = X[first]
        s = np.zeros((m, 3)); np.add.at(s, u[:, 0], x[u[:, 1]]); np.add.at(s, u[:, 1], x[u[:, 0]])
        nx = x * (1 - deg * beta)[:, None] + s * beta[:, None]
        bs, bc = np.zeros((m, 3)), np.zeros(m)
        for p, q in ((0, 1), (1, 0)):
            np.add.at(bs, u[border][:, p], x[u[border][:, q]]); np.add.at(bc, u[border][:, p], 1)
        two = bv & (bc == 2)
        nx[bv] = x[bv]; nx[two] = x[two] * .75 + bs[two] / 8
        o = np.zeros((len(u), 3)); np.add.at(o, inv, x[opp[good]])
        me = (x[u[:, 0]] + x[u[:, 1]]) / 2
        mv = np.where(border[:, None], me, me * .75 + o / 8)
        edge = np.where((pick >= 0)[:, None], mv[pick], (X[ue[:, 0]] + X[ue[:, 1]]) / 2)
        return np.concatenate([nx[ids], edge])
    out["v"] = loop(d["v"])
    out["keys"] = {k: loop(x) for k, x in d.get("keys", {}).items()}
    out["n"] = normals(out["v"], nf)
    return out
