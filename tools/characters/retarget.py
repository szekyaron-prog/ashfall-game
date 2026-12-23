"""Retarget CMU BVH motion capture onto the Ashfall rigs and inject the clips into body glbs.

World-orientation retarget: for every mapped bone, the source's rotation change from its
T-pose (BVH frame 0) is applied to our bone's T-pose orientation (our rest bone rotated so it
points where the source T-pose bone points).
"""
import json, struct, sys, re
import numpy as np
from scipy.spatial.transform import Rotation as R, Slerp

sys.path.insert(0, '/home/user')
import glbfix as G

# ---------------------------------------------------------------- BVH
def read_bvh(path):
    txt = open(path).read().split()
    i = 0; joints = []; stack = []; chans = []
    while txt[i] != 'MOTION':
        t = txt[i]
        if t in ('ROOT', 'JOINT'):
            joints.append({'name': txt[i + 1], 'parent': stack[-1] if stack else -1, 'chan': []}); i += 2
        elif t == 'End':
            joints.append({'name': '_end', 'parent': stack[-1], 'chan': []}); i += 2
        elif t == '{':
            stack.append(len(joints) - 1); i += 1
        elif t == '}':
            stack.pop(); i += 1
        elif t == 'OFFSET':
            joints[stack[-1]]['off'] = np.array([float(x) for x in txt[i + 1:i + 4]]); i += 4
        elif t == 'CHANNELS':
            n = int(txt[i + 1]); joints[stack[-1]]['chan'] = txt[i + 2:i + 2 + n]; i += 2 + n
        else:
            i += 1
    nf = int(txt[i + 2]); ft = float(txt[i + 5]); data = np.array(txt[i + 6:], dtype=float)
    nch = sum(len(j['chan']) for j in joints)
    data = data[:nf * nch].reshape(nf, nch)
    # FK
    col = 0; W = [None] * len(joints); P = [None] * len(joints)
    for k, j in enumerate(joints):
        ch = j['chan']; vals = data[:, col:col + len(ch)]; col += len(ch)
        loc = np.zeros((nf, 3)); rot = R.identity(nf)
        rc = [c for c in ch if c.endswith('rotation')]
        if rc:
            order = ''.join(c[0] for c in rc)
            ang = np.stack([vals[:, ch.index(c)] for c in rc], 1)
            rot = R.from_euler(order.upper(), ang, degrees=True)
        for a, c in enumerate('XYZ'):
            if c + 'position' in ch: loc[:, a] = vals[:, ch.index(c + 'position')]
        if j['parent'] < 0:
            W[k] = rot; P[k] = loc + j['off']
        else:
            pw = W[j['parent']]
            W[k] = pw * rot; P[k] = P[j['parent']] + pw.apply(np.tile(j['off'], (nf, 1)))
    names = [j['name'] for j in joints]
    return {'names': names, 'W': W, 'P': P, 'dt': ft, 'nf': nf, 'parent': [j['parent'] for j in joints]}

# ---------------------------------------------------------------- target rig from glb
def read_rig(glb):
    j, b = G.rd(glb)
    nodes = j['nodes']; par = {}
    for i, n in enumerate(nodes):
        for c in n.get('children', []): par[c] = i
    idx = {n.get('name'): i for i, n in enumerate(nodes)}
    joints = j['skins'][0]['joints']
    def local(i):
        n = nodes[i]
        return np.array(n.get('translation', [0, 0, 0]), float), R.from_quat(n.get('rotation', [0, 0, 0, 1]))
    # world rest (ignore root/scene scale: everything is relative to the rig node)
    Wr = {}; Pr = {}
    def world(i):
        if i in Wr: return Wr[i], Pr[i]
        t, r = local(i)
        if i in par and par[i] in joints:
            pw, pp = world(par[i]); Wr[i] = pw * r; Pr[i] = pp + pw.apply(t)
        else:
            Wr[i] = r; Pr[i] = t
        return Wr[i], Pr[i]
    for i in joints: world(i)
    return {'json': j, 'bin': b, 'idx': idx, 'par': par, 'joints': joints, 'Wr': Wr, 'Pr': Pr, 'local': local}

M = 'mixamorig:'
# source joint -> (target bone, target child for direction, source child for direction)
MAP = [('Hips', 'Hips', None, None),
       ('LowerBack', 'Spine', 'Spine1', 'Spine'),
       ('Spine', 'Spine1', 'Spine2', 'Spine1'),
       ('Spine1', 'Spine2', 'Neck', 'Neck1'),
       ('Neck', 'Neck', 'Head', 'Head'),
       ('Head', 'Head', None, None)]
for s in ('Left', 'Right'):
    MAP += [(s + 'Shoulder', s + 'Shoulder', s + 'Arm', s + 'Arm'),
            (s + 'Arm', s + 'Arm', s + 'ForeArm', s + 'ForeArm'),
            (s + 'ForeArm', s + 'ForeArm', s + 'Hand', s + 'Hand'),
            (s + 'Hand', s + 'Hand', s + 'HandMiddle1', s + 'HandIndex1'),
            (s + 'UpLeg', s + 'UpLeg', s + 'Leg', s + 'Leg'),
            (s + 'Leg', s + 'Leg', s + 'Foot', s + 'Foot'),
            (s + 'Foot', s + 'Foot', s + 'ToeBase', s + 'ToeBase'),
            (s + 'ToeBase', s + 'ToeBase', None, None)]

def min_rot(a, b):
    a = a / np.linalg.norm(a); b = b / np.linalg.norm(b)
    v = np.cross(a, b); s = np.linalg.norm(v); c = np.dot(a, b)
    if s < 1e-8: return R.identity()
    return R.from_rotvec(v / s * np.arctan2(s, c))

def retarget(bvh, rig, f0, f1, fps=30, inplace=True, heading=None, arm_down=0.0, calib=None):
    """Returns times, {node_index: quats (n,4)}, hips translations (n,3).
    calib: another take of the same actor whose frame 0 is a T-pose (when this one has none)."""
    S = bvh; si = {n: k for k, n in enumerate(S['names'])}
    C = calib or S
    T = 0  # T-pose frame
    # target T orientations
    RtT = {}
    for src, tgt, tch, sch in MAP:
        ti = rig['idx'][M + tgt]; Wr = rig['Wr'][ti]
        if tch is None:
            RtT[src] = Wr
        else:
            d_tgt = rig['Pr'][rig['idx'][M + tch]] - rig['Pr'][ti]
            d_src = C['P'][si[sch]][T] - C['P'][si[src]][T]
            RtT[src] = min_rot(d_tgt, d_src) * Wr
    # time sampling (source runs at 120 fps)
    src_fps = 1.0 / S['dt']
    n = int(round((f1 - f0) / src_fps * fps)) + 1
    tf = np.linspace(f0, f1, n)
    def sample_rot(rots):
        return Slerp(np.arange(S['nf']), rots)(tf)
    hips = S['P'][si['Hips']]
    hp = np.stack([np.interp(tf, np.arange(S['nf']), hips[:, a]) for a in range(3)], 1)
    # heading: rotate about Y so the walking direction (or average facing) is +Z
    if heading is None:
        d = hp[-1] - hp[0]; d[1] = 0
        if np.linalg.norm(d) > 0.3 * (C['P'][si['Head']][T][1] - C['P'][si['LeftFoot']][T][1]):
            yaw = np.arctan2(d[0], d[2])
        else:
            fw = (sample_rot(S['W'][si['Hips']]) * C['W'][si['Hips']][T].inv()).apply(np.tile([0, 0, 1.], (n, 1))).mean(0)
            yaw = np.arctan2(fw[0], fw[2])
    else:
        yaw = heading
    H = R.from_rotvec([0, -yaw, 0])
    out = {}
    W = {}
    for src, tgt, tch, sch in MAP:
        D = sample_rot(S['W'][si[src]]) * C['W'][si[src]][T].inv()
        W[tgt] = H * D * RtT[src]
    # optional: lower the arms a bit (CMU T-pose arms are slightly raised in many takes)
    # local rotations: local = parent_world^-1 * world, walking down the target hierarchy
    tw = {}
    def tworld(i):
        if i in tw: return tw[i]
        name = rig['json']['nodes'][i]['name']; base = name.replace(M, '')
        p = rig['par'].get(i)
        if base in W and name.startswith(M):
            tw[i] = W[base]
        else:
            t, r = rig['local'](i)
            pw = tworld(p) if (p is not None and p in rig['joints']) else R.identity(n)
            tw[i] = pw * r
        return tw[i]
    for i in rig['joints']:
        name = rig['json']['nodes'][i]['name']
        if not name.startswith(M): continue
        base = name.replace(M, '')
        if base not in W: continue
        p = rig['par'].get(i)
        pw = tworld(p) if (p is not None and p in rig['joints']) else R.identity(n)
        loc = pw.inv() * tworld(i)
        if base in ('Spine', 'Spine1', 'Spine2', 'Neck', 'Head'):
            # source head calibration is often tilted: keep the motion, centre it on our upright rest
            _, rr = rig['local'](i)
            loc = rr * loc.mean().inv() * loc
        out[i] = loc.as_quat()
    # hips translation
    hi = rig['idx'][M + 'Hips']
    rest_t, _ = rig['local'](hi)
    chips = C['P'][si['Hips']]
    scale = rig['Pr'][hi][1] / (chips[T][1] - min(C['P'][si['LeftToeBase']][T][1], C['P'][si['RightToeBase']][T][1]))
    rel = H.apply((hp - hp[0]) * scale)
    if inplace:
        k = np.arange(n) / max(n - 1, 1)
        for a in (0, 2):
            rel[:, a] -= rel[0, a] + (rel[-1, a] - rel[0, a]) * k
        rel[:, [0, 2]] -= rel[:, [0, 2]].mean(0)
    # standing height: source hips at the clip vs T-pose
    rel[:, 1] = (hp[:, 1] - chips[T][1]) * scale
    trans = rest_t + rel
    times = np.arange(n) / fps
    return times, out, trans, hi

# ---------------------------------------------------------------- loops
def qdist(a, b):
    return 2 * np.arccos(np.clip(np.abs(np.sum(a * b, -1)), 0, 1))

def best_loop(bvh, rig, start, end, lmin, lmax, step=4):
    """Find (s, e) in source frames where the pose at e best matches s."""
    times, q, tr, hi = retarget(bvh, rig, start, end, fps=30)
    keys = sorted(q)
    F = np.stack([q[k] for k in keys], 1)  # n, J, 4
    n = F.shape[0]; best = None
    a0, a1 = int(lmin * 30), int(lmax * 30)
    for s in range(0, n - a0, 1):
        for L in range(a0, min(a1, n - s - 2) + 1):
            e = s + L
            c = qdist(F[s], F[e]).sum() + 0.5 * qdist(F[s + 1] , F[e + 1]).sum() + 20 * abs(tr[s, 1] - tr[e, 1])
            if best is None or c < best[0]: best = (c, s, e)
    c, s, e = best
    src = lambda k: start + k * (1 / 30) * (1 / bvh['dt'])
    return src(s), src(e), c

def make_loop(times, q, tr, blend=6):
    """Cross-fade the last frames into the first so the clip loops; returns (times, q, tr) where
    the last sample equals the first."""
    n = len(times)
    for k, v in q.items():
        out = v.copy()
        for i in range(blend):
            w = (i + 1) / (blend + 1)
            a = R.from_quat(v[n - blend - 1 + i]); b = R.from_quat(v[i] if False else v[0])
            out[n - blend - 1 + i] = Slerp([0, 1], R.concatenate([a, b]))(w).as_quat()
        out[-1] = v[0]
        q[k] = out
    tr = tr.copy()
    for i in range(blend):
        w = (i + 1) / (blend + 1)
        tr[n - blend - 1 + i] = tr[n - blend - 1 + i] * (1 - w) + tr[0] * w
    tr[-1] = tr[0]
    return times, q, tr

# ---------------------------------------------------------------- glb writing
def add_acc(j, b, arr, typ):
    arr = np.ascontiguousarray(arr, dtype=np.float32)
    pad = (4 - len(b) % 4) % 4; b += b'\0' * pad
    bv = {'buffer': 0, 'byteOffset': len(b), 'byteLength': arr.nbytes}
    b += arr.tobytes(); j['bufferViews'].append(bv)
    acc = {'bufferView': len(j['bufferViews']) - 1, 'componentType': 5126, 'count': int(arr.shape[0]), 'type': typ}
    if typ == 'SCALAR': acc['min'] = [float(arr.min())]; acc['max'] = [float(arr.max())]
    j['accessors'].append(acc)
    return len(j['accessors']) - 1, b

def set_anim(j, b, name, times, qn, trans, hips_name, extra_const=None):
    """qn: {node_name: quats}; replaces/creates animation `name`."""
    idx = {n.get('name'): i for i, n in enumerate(j['nodes'])}
    anim = {'name': name, 'channels': [], 'samplers': []}
    ti, b = add_acc(j, b, times, 'SCALAR')
    for nm, qs in qn.items():
        if nm not in idx: continue
        qs = np.array(qs)
        # keep quaternion hemisphere continuous
        for k in range(1, len(qs)):
            if np.dot(qs[k], qs[k - 1]) < 0: qs[k] = -qs[k]
        oi, b = add_acc(j, b, qs, 'VEC4')
        anim['samplers'].append({'input': ti, 'output': oi, 'interpolation': 'LINEAR'})
        anim['channels'].append({'sampler': len(anim['samplers']) - 1, 'target': {'node': idx[nm], 'path': 'rotation'}})
    if trans is not None and hips_name in idx:
        oi, b = add_acc(j, b, trans, 'VEC3')
        anim['samplers'].append({'input': ti, 'output': oi, 'interpolation': 'LINEAR'})
        anim['channels'].append({'sampler': len(anim['samplers']) - 1, 'target': {'node': idx[hips_name], 'path': 'translation'}})
    if extra_const:
        t2, b = add_acc(j, b, np.array([0.0, times[-1]]), 'SCALAR')
        for nm, q in extra_const.items():
            if nm not in idx: continue
            oi, b = add_acc(j, b, np.array([q, q]), 'VEC4')
            anim['samplers'].append({'input': t2, 'output': oi, 'interpolation': 'LINEAR'})
            anim['channels'].append({'sampler': len(anim['samplers']) - 1, 'target': {'node': idx[nm], 'path': 'rotation'}})
    anims = j.setdefault('animations', [])
    for k, a in enumerate(anims):
        if a['name'] == name: anims[k] = anim; break
    else:
        anims.append(anim)
    j['buffers'][0]['byteLength'] = len(b)
    return b

def const_from(j, b, anim_name, prefix_filter):
    """First-frame rotation of nodes in an existing animation (e.g. relaxed fingers from old Idle)."""
    out = {}
    for a in j.get('animations', []):
        if a['name'] != anim_name: continue
        for c in a['channels']:
            if c['target']['path'] != 'rotation': continue
            nm = j['nodes'][c['target']['node']]['name']
            if not prefix_filter(nm): continue
            acc = j['accessors'][a['samplers'][c['sampler']]['output']]
            bv = j['bufferViews'][acc['bufferView']]
            off = bv.get('byteOffset', 0) + acc.get('byteOffset', 0)
            out[nm] = list(np.frombuffer(b, np.float32, 4, off))
    return out
