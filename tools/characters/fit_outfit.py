"""Pull a skinned outfit in toward the skeleton: flatten a humped back, drop puffed-up
shoulders, close a collar that stands away from the neck.  Works in the rest pose
(skin applied with the bind matrices) and writes the vertices back in mesh space.
Run: python3 fit_outfit.py in.glb out.glb"""
import sys, numpy as np
sys.path.insert(0, __file__.rsplit('/', 1)[0]); sys.path.insert(0, '/home/user/mocap')
import glbfix as G
from scipy.spatial.transform import Rotation as R

def acc(j, b, i, writable=False):
    a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]
    n = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}[a['type']]
    dt = {5126: np.float32, 5125: np.uint32, 5123: np.uint16, 5121: np.uint8}[a['componentType']]
    off = v.get('byteOffset', 0) + a.get('byteOffset', 0)
    x = np.frombuffer(b, dt, a['count'] * n, off).reshape(a['count'], n)
    return x, off

def rest_world(j):
    nodes = j['nodes']; par = {}
    for i, n in enumerate(nodes):
        for c in n.get('children', []): par[c] = i
    M = {}
    def w(i):
        if i in M: return M[i]
        n = nodes[i]; m = np.eye(4)
        if 'matrix' in n: m = np.array(n['matrix']).reshape(4, 4).T
        else:
            s = np.diag(list(n.get('scale', [1, 1, 1])) + [1])
            r = np.eye(4); r[:3, :3] = R.from_quat(n.get('rotation', [0, 0, 0, 1])).as_matrix()
            t = np.eye(4); t[:3, 3] = n.get('translation', [0, 0, 0]); m = t @ r @ s
        M[i] = (w(par[i]) @ m) if i in par else m
        return M[i]
    for i in range(len(nodes)): w(i)
    return M

def skinned_rest(j, b, mi=0):
    prim = j['meshes'][mi]['primitives'][0]; skin = j['skins'][0]
    P, _ = acc(j, b, prim['attributes']['POSITION']); P = P.astype(np.float64)
    J, _ = acc(j, b, prim['attributes']['JOINTS_0']); Wt, _ = acc(j, b, prim['attributes']['WEIGHTS_0'])
    IBM, _ = acc(j, b, skin['inverseBindMatrices']); IBM = IBM.reshape(-1, 4, 4).transpose(0, 2, 1)
    MW = rest_world(j)
    S = np.stack([MW[jn] @ IBM[k] for k, jn in enumerate(skin['joints'])])
    Mv = np.einsum('vk,vkij->vij', Wt.astype(np.float64), S[J.astype(int)])
    V = np.einsum('vij,vj->vi', Mv, np.c_[P, np.ones(len(P))])[:, :3]
    names = {j['nodes'][jn]['name'].split(':')[-1].split('_')[-1]: MW[jn][:3, 3] for jn in skin['joints']}
    return V, names


def fit(src, dst, back_keep=.25, shoulder_keep=.1, neck_keep=.35):
    j, b = G.rd(src); b = bytearray(b)
    prim = j['meshes'][0]['primitives'][0]; skin = j['skins'][0]
    P, poff = acc(j, b, prim['attributes']['POSITION']); P = P.astype(np.float64)
    J, _ = acc(j, b, prim['attributes']['JOINTS_0']); Wt, _ = acc(j, b, prim['attributes']['WEIGHTS_0'])
    IBM, _ = acc(j, b, skin['inverseBindMatrices']); IBM = IBM.reshape(-1, 4, 4).transpose(0, 2, 1)
    MW = rest_world(j)
    S = np.stack([MW[jn] @ IBM[k] for k, jn in enumerate(skin['joints'])])        # skin matrices
    Mv = np.einsum('vk,vkij->vij', Wt.astype(np.float64), S[J.astype(int)])        # per-vertex blend
    V = np.einsum('vij,vj->vi', Mv, np.c_[P, np.ones(len(P))])[:, :3]
    names = {j['nodes'][jn]['name'].split(':')[-1].split('_')[-1]: MW[jn][:3, 3] for jn in skin['joints']}
    g = lambda k: names[k]
    chain = np.array([g('Hips'), g('Spine'), g('Spine1'), g('Spine2'), g('Neck'), g('Head')])
    y = V[:, 1]
    sz = np.interp(y, chain[:, 1], chain[:, 2]); sx = np.interp(y, chain[:, 1], chain[:, 0])
    hips, neck, head = g('Hips')[1], g('Neck')[1], g('Head')[1]
    tall = head - g('Hips')[1]
    # --- back: limit how far behind the spine line the cloth may sit (glTF: face +Z, back -Z)
    behind = sz - V[:, 2]
    up = np.clip((y - (hips + .15 * tall)) / (.25 * tall), 0, 1) * np.clip((neck + .02 - y) / (.05 * tall), 0, 1)
    lim = .085 * tall / .58
    central = np.clip(1 - (np.abs(V[:, 0] - sx) - .10 * tall / .58) / (.08 * tall / .58), 0, 1)
    ex = np.clip(behind - lim, 0, None) * up * central
    V[:, 2] += ex * (1 - back_keep)
    # --- shoulders: cloth above the line neck-base -> upper-arm joint
    for side in ('Left', 'Right'):
        a = g(side + 'Arm'); n0 = g('Neck')
        sgn = np.sign(a[0] - n0[0])
        t = np.clip((V[:, 0] - n0[0]) / (a[0] - n0[0]), 0, 1.2)
        on = (np.sign(V[:, 0] - n0[0]) == sgn) & (t > .1)
        line = n0[1] + (a[1] - n0[1]) * np.clip(t, 0, 1) + .035 * tall / .58
        over = np.clip(V[:, 1] - line, 0, None) * on * np.clip((1.15 - t) / .3, 0, 1)
        V[:, 1] -= over * (1 - shoulder_keep)
    # --- collar: radial distance from the neck axis near neck height
    nk = g('Neck'); r = V[:, [0, 2]] - nk[[0, 2]]; rad = np.linalg.norm(r, axis=1)
    band = np.clip(1 - np.abs(y - (nk[1] + .01)) / (.06 * tall / .58), 0, 1)
    rmax = .075 * tall / .58
    far = np.clip(rad - rmax, 0, None) * band
    V[:, [0, 2]] -= (r / np.maximum(rad, 1e-6)[:, None]) * (far * (1 - neck_keep))[:, None]
    # back to mesh space
    Pn = np.einsum('vij,vj->vi', np.linalg.inv(Mv), np.c_[V, np.ones(len(V))])[:, :3].astype(np.float32)
    b[poff:poff + Pn.nbytes] = Pn.tobytes()
    a = j['accessors'][prim['attributes']['POSITION']]; a['min'] = Pn.min(0).tolist(); a['max'] = Pn.max(0).tolist()
    G.wr(dst, j, bytes(b))
    print(dst, 'moved: back %.0f, shoulders/collar adjusted, max back cut %.3f m' % ((ex > .005).sum(), ex.max()))
    return V



def conform(src, dst, keep=.2):
    """Pull every vertex that sits outside a simple body envelope back toward it:
    an elliptical torso around the spine, cylinders around the arm bones.
    keep = how much of the excess survives (0 = flat on the envelope)."""
    j, b = G.rd(src); b = bytearray(b)
    prim = j['meshes'][0]['primitives'][0]; skin = j['skins'][0]
    P, poff = acc(j, b, prim['attributes']['POSITION'])
    J, _ = acc(j, b, prim['attributes']['JOINTS_0']); Wt, _ = acc(j, b, prim['attributes']['WEIGHTS_0'])
    IBM, _ = acc(j, b, skin['inverseBindMatrices']); IBM = IBM.reshape(-1, 4, 4).transpose(0, 2, 1)
    MW = rest_world(j)
    S = np.stack([MW[jn] @ IBM[k] for k, jn in enumerate(skin['joints'])])
    Mv = np.einsum('vk,vkij->vij', Wt.astype(np.float64), S[J.astype(int)])
    V = np.einsum('vij,vj->vi', Mv, np.c_[P.astype(np.float64), np.ones(len(P))])[:, :3]
    jn = [j['nodes'][k]['name'].split(':')[-1].split('_')[-1] for k in skin['joints']]
    g = {n: MW[k][:3, 3] for n, k in zip(jn, skin['joints'])}
    dom = np.array(jn)[J[np.arange(len(J)), Wt.argmax(1)].astype(int)]
    hips, neck = g['Hips'][1], g['Neck'][1]
    span = neck - hips; wsc = .5 + .5 * abs(g['LeftArm'][0]) / .24
    # torso profile: t 0 hips .. 1 neck -> half width, front depth, back depth (male metres)
    T = np.array([0, .3, .65, .85, 1.0, 1.1])
    HW = np.array([.19, .165, .18, .17, .09, .075]) * wsc
    FD = np.array([.13, .12, .13, .11, .07, .065])
    BD = np.array([.12, .095, .105, .10, .075, .065])
    out = V.copy()
    arm = np.array([('Arm' in d or 'Hand' in d) and 'Shoulder' not in d for d in dom])
    leg = np.array(['Leg' in d or 'Foot' in d or 'Toe' in d for d in dom])
    tor = ~arm & ~leg
    t = (V[:, 1] - hips) / span
    ax = np.interp(V[:, 1], [g['Hips'][1], g['Spine1'][1], g['Spine2'][1], neck], [g['Hips'][2], g['Spine1'][2], g['Spine2'][2], g['Neck'][2]])
    hw = np.interp(t, T, HW); fd = np.interp(t, T, FD); bd = np.interp(t, T, BD)
    dz = V[:, 2] - ax; dep = np.where(dz > 0, fd, bd)
    # shoulder caps: near the arm root the torso widens toward the arm joint
    for side in ('Left', 'Right'):
        a = g[side + 'Arm']; sgn = np.sign(a[0])
        near = tor & (np.sign(V[:, 0]) == sgn) & (t > .6)
        hw = np.where(near, np.maximum(hw, (abs(a[0]) + .02) * np.clip(1 - (V[:, 1] - a[1]) / .09, 0, 1)), hw)
    d = np.sqrt((V[:, 0] / hw) ** 2 + (dz / dep) ** 2)
    f = np.where(d > 1, (1 + (d - 1) * keep) / d, 1.0)
    m = tor & (t > .05) & (t < 1.15)
    out[m, 0] = V[m, 0] * f[m]; out[m, 2] = ax[m] + dz[m] * f[m]
    # shoulder top: no cloth higher than a line from the neck base out to the arm joint + margin
    for side in ('Left', 'Right'):
        a = g[side + 'Arm']; n0 = g['Neck']
        s = np.clip((out[:, 0] - n0[0]) / (a[0] - n0[0]), 0, 1.3)
        line = n0[1] - .015 + (a[1] - n0[1]) * np.minimum(s, 1) + .04
        on = (np.sign(out[:, 0]) == np.sign(a[0])) & (s > .15) & ~leg
        ex = np.clip(out[:, 1] - line, 0, None) * on
        out[:, 1] -= ex * (1 - keep)
    # deltoid: round the shoulder corner, cloth above/outside the arm joint stays within a ball
    for side in ('Left', 'Right'):
        a = g[side + 'Arm']; sgn = np.sign(a[0])
        zone = (np.sign(out[:, 0]) == sgn) & (np.abs(out[:, 0]) > abs(a[0]) - .07) & (out[:, 1] > a[1] - .02) & ~leg
        dv = out - a; r = np.linalg.norm(dv, axis=1); rm = .085
        f = np.where(zone & (r > rm), (rm + (r - rm) * keep) / np.maximum(r, 1e-6), 1)
        out = a + dv * f[:, None]
    # arms: radius around the bone segments
    segs = []
    for side in ('Left', 'Right'):
        segs += [(g[side + 'Arm'], g[side + 'ForeArm'], .075), (g[side + 'ForeArm'], g[side + 'Hand'], .06)]
    A = np.array([s[0] for s in segs]); B = np.array([s[1] for s in segs]); Rr = np.array([s[2] for s in segs])
    idx = np.where(arm)[0]; X = out[idx]
    ab = B - A; tt = np.clip(np.einsum('vsk,sk->vs', X[:, None] - A, ab) / (ab ** 2).sum(1), 0, 1)
    C = A + tt[..., None] * ab; dist = np.linalg.norm(X[:, None] - C, axis=2); k = dist.argmin(1)
    c = C[np.arange(len(idx)), k]; r = dist[np.arange(len(idx)), k]; rm = Rr[k]
    fr = np.where(r > rm, (rm + (r - rm) * keep) / np.maximum(r, 1e-6), 1)
    out[idx] = c + (X - c) * fr[:, None]
    mv = np.linalg.norm(out - V, axis=1)
    Pn = np.einsum('vij,vj->vi', np.linalg.inv(Mv), np.c_[out, np.ones(len(out))])[:, :3].astype(np.float32)
    b[poff:poff + Pn.nbytes] = Pn.tobytes()
    a = j['accessors'][prim['attributes']['POSITION']]; a['min'] = Pn.min(0).tolist(); a['max'] = Pn.max(0).tolist()
    G.wr(dst, j, bytes(b))
    print(dst, 'moved %d verts, mean %.3f max %.3f' % ((mv > .005).sum(), mv.mean(), mv.max()))

if __name__ == '__main__':
    (conform if "--conform" in sys.argv else fit)(sys.argv[1], sys.argv[2])
