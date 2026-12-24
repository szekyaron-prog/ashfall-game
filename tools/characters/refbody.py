"""A whole MakeHuman body (CC0) fitted to the game rig's rest pose: what the clothes should sit on.
The game's own bodies are only a head and forearms, so this is the reference for straightening outfits
(straighten.py) and the source of the bare feet and the neck and shoulders under collars (underbody.py).
Needs base.obj and the macro targets from github.com/makehumancommunity/mpfb2 (CC0) in one folder:
  caucasian-{sex}-young.target.gz, universal-{sex}-young-*.target.gz, {sex}-young-...-idealproportions.target.gz"""
import gzip, sys
import numpy as np
from scipy.optimize import lsq_linear
sys.path.insert(0, __file__.rsplit('/', 1)[0])
import glbfix as G
from fit_outfit import rest_world

JOINTS = {'l-ankle': 'LeftFoot', 'r-ankle': 'RightFoot', 'l-knee': 'LeftLeg', 'r-knee': 'RightLeg',
          'l-upper-leg': 'LeftUpLeg', 'r-upper-leg': 'RightUpLeg', 'l-shoulder': 'LeftArm', 'r-shoulder': 'RightArm'}


def load_obj(path):
    V, VT, F, FT, joints, g = [], [], [], [], {}, None
    for l in open(path):
        if l.startswith('v '): V.append([float(x) for x in l.split()[1:4]])
        elif l.startswith('vt '): VT.append([float(x) for x in l.split()[1:3]])
        elif l.startswith('g '): g = l[2:].strip()
        elif l.startswith('f '):
            c = [[int(y) for y in x.split('/')[:2]] for x in l.split()[1:]]
            if g == 'body' and len(c) == 4:
                F.append([a[0] - 1 for a in c]); FT.append([a[1] - 1 for a in c])
            elif g.startswith('joint-'):
                joints.setdefault(g[6:], set()).update(a[0] - 1 for a in c)
    return np.array(V) * .1, np.array(VT), np.array(F), np.array(FT), {k: sorted(v) for k, v in joints.items()}


def target(path, n):
    D = np.zeros((n, 3))
    for l in gzip.open(path, 'rt'):
        c = l.split()
        if len(c) == 4 and c[0] != '#': D[int(c[0])] = [float(x) * .1 for x in c[1:]]
    return D


def rig_joints(body_glb):
    j, b = G.rd(body_glb); MW = rest_world(j)
    return {j['nodes'][i]['name'].split(':')[-1].split('_')[-1]: MW[i][:3, 3] for i in j['skins'][0]['joints']}


def build(folder, sex, rig):
    s = sex.lower()
    V, VT, F, FT, jn = load_obj(folder + '/base.obj')
    B = V + target(f'{folder}/caucasian-{s}-young.target.gz', len(V))
    T = [target(f'{folder}/universal-{s}-young-{m}.target.gz', len(V)) for m in ('averagemuscle-minweight', 'maxmuscle-averageweight')]
    T.append(target(f'{folder}/{s}-young-averagemuscle-averageweight-idealproportions.target.gz', len(V)))
    want = np.array([rig[JOINTS[k]] for k in JOINTS])
    at = lambda X: np.array([X[jn[k]].mean(0) for k in JOINTS])
    # unknowns: scale, scale*w_i, translation (all linear)
    A = [at(B).ravel()] + [at(t).ravel() for t in T] + [np.tile(e, len(JOINTS)) for e in np.eye(3)]
    A = np.array(A).T
    r = lsq_linear(A, want.ravel(), bounds=([.5, 0, 0, 0, -3, -3, -3], [1.5, .5, .7, 1, 3, 3, 3]))
    x = r.x
    M = B * x[0] + sum(t * w for t, w in zip(T, x[1:4])) + x[4:7]
    print(sex, 'scale %.3f, targets %s, worst joint %.3f m' % (x[0], (x[1:4] / x[0]).round(2), np.linalg.norm(at(M) - want, axis=1).max()))
    # stretch heights piecewise so hips, knees, ankles and shoulders meet the rig exactly
    ys = np.array([0, at(M)[0:2, 1].mean(), at(M)[2:4, 1].mean(), at(M)[4:6, 1].mean(), at(M)[6:8, 1].mean()])
    yt = np.array([0, want[0:2, 1].mean(), want[2:4, 1].mean(), want[4:6, 1].mean(), want[6:8, 1].mean()])
    body = np.unique(F)
    ys[0] = M[body, 1].min()
    y = M[:, 1]
    M[:, 1] = np.where(y > ys[-1], y - ys[-1] + yt[-1], np.interp(y, ys, yt))
    return M, F, VT, FT, {k: M[v].mean(0) for k, v in jn.items()}
