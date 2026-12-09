"""Tiny mesh toolkit: primitives + affine transforms, baked into one
interleaved float array (position, normal, color). Pure Python, no numpy."""
import math
from array import array


# ---------- 3x4 affine matrices as flat lists [r00 r01 r02 tx, r10 ... ] ----------
def ident():
    return [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0]


def mul(a, b):
    """a * b (apply b first, then a)."""
    o = [0.0] * 12
    for r in range(3):
        for c in range(4):
            v = a[r * 4] * b[c] + a[r * 4 + 1] * b[4 + c] + a[r * 4 + 2] * b[8 + c]
            if c == 3:
                v += a[r * 4 + 3]
            o[r * 4 + c] = v
    return o


def T(x, y, z):
    return [1, 0, 0, x, 0, 1, 0, y, 0, 0, 1, z]


def S(x, y=None, z=None):
    y = x if y is None else y
    z = x if z is None else z
    return [x, 0, 0, 0, 0, y, 0, 0, 0, 0, z, 0]


def RX(a):
    c, s = math.cos(a), math.sin(a)
    return [1, 0, 0, 0, 0, c, -s, 0, 0, s, c, 0]


def RY(a):
    c, s = math.cos(a), math.sin(a)
    return [c, 0, s, 0, 0, 1, 0, 0, -s, 0, c, 0]


def RZ(a):
    c, s = math.cos(a), math.sin(a)
    return [c, -s, 0, 0, s, c, 0, 0, 0, 0, 1, 0]


def chain(*ms):
    """chain(A, B, C) = A*B*C : C applied first."""
    out = ident()
    for m in ms:
        out = mul(out, m)
    return out


def align_y(dx, dy, dz):
    """Rotation taking +Y onto direction d."""
    l = math.sqrt(dx * dx + dy * dy + dz * dz) or 1.0
    dx, dy, dz = dx / l, dy / l, dz / l
    # axis = y x d, angle = acos(y.d)
    ax, ay, az = dz, 0.0, -dx
    s = math.sqrt(ax * ax + az * az)
    c = dy
    if s < 1e-6:
        return ident() if c > 0 else RX(math.pi)
    ax, az = ax / s, az / s
    t = 1 - c
    return [t * ax * ax + c, -az * s, t * ax * az, 0,
            az * s, c, -ax * s, 0,
            t * ax * az, ax * s, t * az * az + c, 0]


def _normal_matrix(m):
    a, b, c, d, e, f, g, h, i = m[0], m[1], m[2], m[4], m[5], m[6], m[8], m[9], m[10]
    A, B, C = e * i - f * h, -(d * i - f * g), d * h - e * g
    D, E, F = -(b * i - c * h), a * i - c * g, -(a * h - b * g)
    G, H, I = b * f - c * e, -(a * f - c * d), a * e - b * d
    # inverse-transpose == cofactor matrix / det ; sign of det keeps orientation
    det = a * A + b * B + c * C
    sg = 1 if det >= 0 else -1
    return [A * sg, B * sg, C * sg, D * sg, E * sg, F * sg, G * sg, H * sg, I * sg]


def hexcol(h):
    h = h.lstrip('#')
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))


class Mesh:
    def __init__(self):
        self.data = array('f')
        self.stack = [ident()]

    # transform stack
    def push(self, m):
        self.stack.append(mul(self.stack[-1], m))

    def pop(self):
        self.stack.pop()

    def _emit(self, tris, color, m):
        M = mul(self.stack[-1], m)
        N = _normal_matrix(M)
        r, g, b = color
        d = self.data
        for (p, n) in tris:
            x, y, z = p
            nx, ny, nz = n
            px = M[0] * x + M[1] * y + M[2] * z + M[3]
            py = M[4] * x + M[5] * y + M[6] * z + M[7]
            pz = M[8] * x + M[9] * y + M[10] * z + M[11]
            qx = N[0] * nx + N[1] * ny + N[2] * nz
            qy = N[3] * nx + N[4] * ny + N[5] * nz
            qz = N[6] * nx + N[7] * ny + N[8] * nz
            l = math.sqrt(qx * qx + qy * qy + qz * qz) or 1.0
            d.extend((px, py, pz, qx / l, qy / l, qz / l, r, g, b))

    @property
    def vertex_count(self):
        return len(self.data) // 9

    # ---------- primitive generators (local space) ----------
    def add(self, prim, color, m=None):
        self._emit(prim, color if isinstance(color, tuple) else hexcol(color), m or ident())

    def limb(self, a, b, r, color, rz=1.0):
        """Capsule from point a to b."""
        dx, dy, dz = b[0] - a[0], b[1] - a[1], b[2] - a[2]
        L = math.sqrt(dx * dx + dy * dy + dz * dz)
        m = chain(T((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2), align_y(dx, dy, dz), S(1, 1, rz))
        self.add(capsule(r, L), color, m)


_cache = {}


def _cached(key, fn):
    if key not in _cache:
        _cache[key] = fn()
    return _cache[key]


def _grid(fu, _unused, nu, nv):
    """Parametric surface -> triangle list. f(u,v) -> (pos, normal)."""
    tris = []
    pts = [[fu(i / nu, j / nv) for i in range(nu + 1)] for j in range(nv + 1)]
    for j in range(nv):
        for i in range(nu):
            a, b, c, d = pts[j][i], pts[j][i + 1], pts[j + 1][i], pts[j + 1][i + 1]
            tris += [a, c, b, b, c, d]
    return tris


def sphere(r=1.0, nu=18, nv=12, phi_len=math.pi * 2, theta_len=math.pi):
    def f(u, v):
        ph, th = u * phi_len, v * theta_len
        n = (-math.cos(ph) * math.sin(th), math.cos(th), math.sin(ph) * math.sin(th))
        return ((n[0] * r, n[1] * r, n[2] * r), n)
    return _cached(('s', r, nu, nv, phi_len, theta_len), lambda: _grid(f, f, nu, nv))


def capsule(r, length, nu=12, nv=12):
    h = length / 2

    def f(u, v):
        ph = u * math.pi * 2
        # v: 0..1 over bottom cap, cylinder, top cap
        if v < 0.4:
            th = math.pi - (v / 0.4) * (math.pi / 2)
            cy = -h
        elif v > 0.6:
            th = (1 - (v - 0.6) / 0.4) * (math.pi / 2)
            cy = h
        else:
            th = math.pi / 2
            cy = -h + (v - 0.4) / 0.2 * length
        n = (math.cos(ph) * math.sin(th), math.cos(th), -math.sin(ph) * math.sin(th))
        return ((n[0] * r, n[1] * r + cy, n[2] * r), n)
    return _cached(('c', round(r, 4), round(length, 4)), lambda: _grid(f, f, nu, nv + 2))


def cylinder(r1, r2, h, n=16, capped=True, arc=math.pi * 2, arc_start=0.0):
    def build():
        tris = []
        slope = (r2 - r1) / h if h else 0
        for i in range(n):
            a0, a1 = arc_start + arc * i / n, arc_start + arc * (i + 1) / n
            def P(a, r, y):
                return (math.cos(a) * r, y, math.sin(a) * r)
            def Nn(a):
                l = math.sqrt(1 + slope * slope)
                return (math.cos(a) / l, -slope / l, math.sin(a) / l)
            p00, p10 = (P(a0, r1, -h / 2), Nn(a0)), (P(a1, r1, -h / 2), Nn(a1))
            p01, p11 = (P(a0, r2, h / 2), Nn(a0)), (P(a1, r2, h / 2), Nn(a1))
            tris += [p00, p01, p10, p10, p01, p11]
            if capped:
                if r2 > 0:
                    tris += [((0, h / 2, 0), (0, 1, 0)), (P(a1, r2, h / 2), (0, 1, 0)), (P(a0, r2, h / 2), (0, 1, 0))]
                if r1 > 0:
                    tris += [((0, -h / 2, 0), (0, -1, 0)), (P(a0, r1, -h / 2), (0, -1, 0)), (P(a1, r1, -h / 2), (0, -1, 0))]
        return tris
    return _cached(('cy', r1, r2, h, n, capped, arc, arc_start), build)


def cone(r, h, n=12):
    return cylinder(r, 0.0, h, n)


def box(w, h, d):
    def build():
        x, y, z = w / 2, h / 2, d / 2
        faces = [((1, 0, 0), [(x, -y, -z), (x, y, -z), (x, y, z), (x, -y, z)]),
                 ((-1, 0, 0), [(-x, -y, z), (-x, y, z), (-x, y, -z), (-x, -y, -z)]),
                 ((0, 1, 0), [(-x, y, -z), (-x, y, z), (x, y, z), (x, y, -z)]),
                 ((0, -1, 0), [(-x, -y, z), (-x, -y, -z), (x, -y, -z), (x, -y, z)]),
                 ((0, 0, 1), [(-x, -y, z), (x, -y, z), (x, y, z), (-x, y, z)]),
                 ((0, 0, -1), [(x, -y, -z), (-x, -y, -z), (-x, y, -z), (x, y, -z)])]
        tris = []
        for n, (p0, p1, p2, p3) in faces:
            tris += [(p0, n), (p1, n), (p2, n), (p0, n), (p2, n), (p3, n)]
        return tris
    return _cached(('b', w, h, d), build)


def torus(R, r, nu=24, nv=8, arc=math.pi * 2):
    """Torus in the XY plane (like three.js TorusGeometry)."""
    def f(u, v):
        a, b = u * arc, v * math.pi * 2
        cx, cy = math.cos(a) * R, math.sin(a) * R
        n = (math.cos(a) * math.cos(b), math.sin(a) * math.cos(b), math.sin(b))
        return ((cx + n[0] * r, cy + n[1] * r, n[2] * r), n)
    return _cached(('t', R, r, nu, nv, arc), lambda: _grid(f, f, nu, nv))


def disc(r, n=32, r_inner=0.0):
    """Flat ring/disc in XZ plane facing +Y."""
    def build():
        tris = []
        up = (0, 1, 0)
        for i in range(n):
            a0, a1 = math.pi * 2 * i / n, math.pi * 2 * (i + 1) / n
            o0, o1 = (math.cos(a0) * r, 0, math.sin(a0) * r), (math.cos(a1) * r, 0, math.sin(a1) * r)
            if r_inner:
                i0, i1 = (math.cos(a0) * r_inner, 0, math.sin(a0) * r_inner), (math.cos(a1) * r_inner, 0, math.sin(a1) * r_inner)
                tris += [(i0, up), (o1, up), (o0, up), (i0, up), (i1, up), (o1, up)]
            else:
                tris += [((0, 0, 0), up), (o1, up), (o0, up)]
        # double sided
        return tris + [(p, (0, -1, 0)) for p, _ in reversed(tris)]
    return _cached(('d', r, n, r_inner), build)


def tube(points, r, n=8, taper=0.0):
    """Tube along a polyline (list of xyz), optional taper toward the end."""
    tris = []
    rings = []
    m = len(points)
    for i, p in enumerate(points):
        a = points[max(i - 1, 0)]
        b = points[min(i + 1, m - 1)]
        tx, ty, tz = b[0] - a[0], b[1] - a[1], b[2] - a[2]
        R = align_y(tx, ty, tz)
        rr = r * (1 - taper * i / (m - 1))
        ring = []
        for k in range(n):
            ang = math.pi * 2 * k / n
            lx, lz = math.cos(ang), math.sin(ang)
            nx = R[0] * lx + R[2] * lz
            ny = R[4] * lx + R[6] * lz
            nz = R[8] * lx + R[10] * lz
            ring.append(((p[0] + nx * rr, p[1] + ny * rr, p[2] + nz * rr), (nx, ny, nz)))
        rings.append(ring)
    for i in range(m - 1):
        for k in range(n):
            a, b = rings[i][k], rings[i][(k + 1) % n]
            c, d = rings[i + 1][k], rings[i + 1][(k + 1) % n]
            tris += [a, b, c, b, d, c]
    return tris


def ellipse_plane(rx, ry, n=24):
    """Double-sided flat ellipse in XY plane."""
    def build():
        tris = []
        for i in range(n):
            a0, a1 = math.pi * 2 * i / n, math.pi * 2 * (i + 1) / n
            p0, p1 = (math.cos(a0) * rx, math.sin(a0) * ry, 0), (math.cos(a1) * rx, math.sin(a1) * ry, 0)
            tris += [((0, 0, 0), (0, 0, 1)), (p0, (0, 0, 1)), (p1, (0, 0, 1))]
            tris += [((0, 0, 0), (0, 0, -1)), (p1, (0, 0, -1)), (p0, (0, 0, -1))]
        return tris
    return _cached(('e', rx, ry, n), build)
