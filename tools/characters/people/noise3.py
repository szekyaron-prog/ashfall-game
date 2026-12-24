"""3D noise at arbitrary points, so patterns run across UV seams."""
import numpy as np
from numba import njit, prange


@njit(inline="always")
def _h(x, y, z, seed):
    n = (x * 374761393 + y * 668265263 + z * 1440662683 + seed * 1274126177) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    n = ((n ^ (n >> 16)) * 1911520717) & 0xFFFFFFFF
    return ((n ^ (n >> 15)) & 0xFFFF) / 65535.0


@njit(inline="always")
def _value(x, y, z, seed):
    ix, iy, iz = int(np.floor(x)), int(np.floor(y)), int(np.floor(z))
    u, v, w = x - ix, y - iy, z - iz
    u, v, w = u * u * (3 - 2 * u), v * v * (3 - 2 * v), w * w * (3 - 2 * w)
    a = _h(ix, iy, iz, seed) * (1 - u) + _h(ix + 1, iy, iz, seed) * u
    b = _h(ix, iy + 1, iz, seed) * (1 - u) + _h(ix + 1, iy + 1, iz, seed) * u
    c = _h(ix, iy, iz + 1, seed) * (1 - u) + _h(ix + 1, iy, iz + 1, seed) * u
    d = _h(ix, iy + 1, iz + 1, seed) * (1 - u) + _h(ix + 1, iy + 1, iz + 1, seed) * u
    return ((a * (1 - v) + b * v) * (1 - w) + (c * (1 - v) + d * v) * w) * 2 - 1


@njit(parallel=True, fastmath=True)
def _fbm(p, freq, octaves, seed, gain):
    out = np.empty(len(p), np.float32)
    for i in prange(len(p)):
        s, a, t, f = 0.0, 1.0, 0.0, freq
        for o in range(octaves):
            s += a * _value(p[i, 0] * f + 17.3 * o, p[i, 1] * f + 5.1 * o, p[i, 2] * f + 9.7 * o, seed + o)
            t += a; a *= gain; f *= 2.0
        out[i] = s / t * 1.6
    return out


def fbm(p, freq, oct=4, seed=0, gain=.5):
    return _fbm(np.ascontiguousarray(p, np.float64), float(freq), oct, seed, gain)


@njit(parallel=True, fastmath=True)
def _cells(p, freq, seed, jitter):
    n = len(p)
    A, B, C = np.empty(n, np.float32), np.empty(n, np.float32), np.empty(n, np.float32)
    lo = (1 - jitter) / 2
    for i in prange(n):
        x, y, z = p[i, 0] * freq, p[i, 1] * freq, p[i, 2] * freq
        ix, iy, iz = int(np.floor(x)), int(np.floor(y)), int(np.floor(z))
        d1, d2, who = 9.0, 9.0, 0.0
        for a in range(ix - 1, ix + 2):
            for b in range(iy - 1, iy + 2):
                for c in range(iz - 1, iz + 2):
                    dx = a + _h(a, b, c, seed) * jitter + lo - x
                    dy = b + _h(a, b, c, seed + 7) * jitter + lo - y
                    dz = c + _h(a, b, c, seed + 13) * jitter + lo - z
                    d = np.sqrt(dx * dx + dy * dy + dz * dz)
                    if d < d1:
                        d2 = d1; d1 = d; who = _h(a, b, c, seed + 29)
                    elif d < d2:
                        d2 = d
        A[i], B[i], C[i] = d1, d2, who
    return A, B, C


def cells(p, freq, seed=0, jitter=.9):
    """Distance to the nearest and second nearest scattered point, and a random number per cell."""
    return _cells(np.ascontiguousarray(p, np.float64), float(freq), seed, jitter)
