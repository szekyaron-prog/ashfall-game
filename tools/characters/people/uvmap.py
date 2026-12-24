"""Which point of the surface every texel of the atlas shows."""
import numpy as np
from numba import njit
from scipy import ndimage


@njit
def _fill(uv, v, n, f, N, pos, nor):
    for t in range(len(f)):
        i, j, k = f[t]
        ax, ay, bx, by, cx, cy = uv[i, 0], uv[i, 1], uv[j, 0], uv[j, 1], uv[k, 0], uv[k, 1]
        den = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
        if abs(den) < 1e-9:
            continue
        x0, x1 = max(int(np.floor(min(ax, bx, cx))), 0), min(int(np.ceil(max(ax, bx, cx))), N - 1)
        y0, y1 = max(int(np.floor(min(ay, by, cy))), 0), min(int(np.ceil(max(ay, by, cy))), N - 1)
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                a = ((by - cy) * (x - cx) + (cx - bx) * (y - cy)) / den
                b = ((cy - ay) * (x - cx) + (ax - cx) * (y - cy)) / den
                c = 1 - a - b
                if a > -.02 and b > -.02 and c > -.02:
                    for q in range(3):
                        pos[y, x, q] = a * v[i, q] + b * v[j, q] + c * v[k, q]
                        nor[y, x, q] = a * n[i, q] + b * n[j, q] + c * n[k, q]


def raster(d, N, box=(0, 0, 1, 1)):
    """box: the part of the atlas (u0, v0, u1, v1) that fills the N x N picture. Returns positions and normals."""
    uv = (d["uv"] - [box[0], box[1]]) / [box[2] - box[0], box[3] - box[1]] * N - .5
    pos = np.full((N, N, 3), np.nan, np.float32); nor = np.zeros((N, N, 3), np.float32)
    _fill(uv.astype(float), d["v"].astype(float), d["n"].astype(float), d["f"], N, pos, nor)
    return pos, nor / np.maximum(np.linalg.norm(nor, axis=2, keepdims=True), 1e-6)


def spread(img, ok):
    """Fill the empty texels from the nearest painted one."""
    ix = ndimage.distance_transform_edt(~ok, return_distances=False, return_indices=True)
    return img[ix[0], ix[1]]
