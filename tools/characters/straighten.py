"""Stand an outfit up straight on the real body (refbody.py).

The generated outfits were built on a slouching figure: humped backs, coats leaning back, shins off
the leg bones, boots pointing up with the heels under the floor.  This compares each height of the
outfit with the body's own profile and moves it back over the body, flattens what bulges off the
back, brings each shin over its leg bones and turns the boots until the soles lie on the floor.
Only positions change: weights, UVs and textures stay.
Run: python3 straighten.py mh_folder Body_Human_{Sex}.glb Outfit_in.glb Outfit_out.glb {Sex}"""
import sys
import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.spatial import cKDTree
sys.path.insert(0, __file__.rsplit('/', 1)[0])
import glbfix as G, refbody as RB, skinned as SK
from fit_outfit import acc, rest_world

STEP = .02
sm = lambda x: np.clip(x, 0, 1) ** 2 * (3 - 2 * np.clip(x, 0, 1))


def profile(y, z, ys, lo=4, hi=96, half=.02, least=8):
    """Front and back of a cloud of points at each height (nan where there is too little)."""
    a = np.full((len(ys), 2), np.nan)
    for i, h in enumerate(ys):
        q = z[np.abs(y - h) < half]
        if len(q) >= least: a[i] = np.percentile(q, [lo, hi])
    return a


def fill(a, ys, s):
    """Fill gaps and smooth along the height."""
    out = np.empty_like(a)
    for c in range(a.shape[1]):
        ok = ~np.isnan(a[:, c]); out[:, c] = np.interp(ys, ys[ok], a[ok, c])
    return gaussian_filter1d(out, s / STEP, axis=0, mode='nearest')


def straighten(folder, body, src, dst, sex, report=True):
    j, b = G.rd(src); b = bytearray(b)
    prim = j['meshes'][0]['primitives'][0]; at = prim['attributes']; skin = j['skins'][0]
    P, off = acc(j, b, at['POSITION']); Jt, _ = acc(j, b, at['JOINTS_0']); Wt, _ = acc(j, b, at['WEIGHTS_0'])
    Wt = Wt.astype(np.float64)
    if j['accessors'][at['WEIGHTS_0']]['componentType'] != 5126: Wt /= np.maximum(Wt.sum(1, keepdims=True), 1)
    IBM = acc(j, b, skin['inverseBindMatrices'])[0].reshape(-1, 4, 4).transpose(0, 2, 1); MW = rest_world(j)
    S = np.stack([MW[n] @ IBM[k] for k, n in enumerate(skin['joints'])])
    Mv = np.einsum('vk,vkij->vij', Wt, S[Jt.astype(int)])
    V = np.einsum('vij,vj->vi', Mv, np.c_[P.astype(np.float64), np.ones(len(P))])[:, :3]
    nm = [j['nodes'][n]['name'].split(':')[-1].split('_')[-1] for n in skin['joints']]
    dense = np.zeros((len(V), len(nm))); np.add.at(dense, (np.repeat(np.arange(len(V)), 4), Jt.astype(int).ravel()), Wt.ravel())
    grp = lambda f: dense[:, [i for i, n in enumerate(nm) if f(n)]].sum(1)
    arm = grp(lambda n: 'ForeArm' in n or 'Hand' in n or n.endswith('Arm'))
    rig = RB.rig_joints(body)
    M, F, _, _, _ = RB.build(folder, sex, rig)
    R = M[np.unique(F)]; R = R[np.abs(R[:, 0]) < rig['LeftArm'][0] * .95]
    ys = np.arange(-.12, rig['Head'][1] + .1, STEP)
    hip, neck, knee = rig['LeftUpLeg'][1], rig['Neck'][1], rig['LeftLeg'][1]

    # 1. the whole figure back over the body, height by height
    free = 1 - sm(arm / .6)
    trunk = arm < .25
    o = fill(profile(V[trunk, 1], V[trunk, 2], ys), ys, .035)
    r = fill(profile(R[:, 1], R[:, 2], ys, 1, 99), ys, .02)
    r_mid = r.mean(1); o_mid = o.mean(1)
    # below the hips the body tapers but cloth hangs: aim for the hips' own line, easing to the legs'
    line = np.interp(hip, ys, r_mid)
    r_mid = np.where(ys < hip, line + (r_mid - line) * sm((hip - ys) / (hip - knee)), r_mid)
    dep_o = np.maximum(o[:, 1] - o[:, 0], .02); dep_r = r[:, 1] - r[:, 0]
    room = np.interp(ys, [knee, hip - .1, hip + .12, neck - .12, neck + .05], [.20, .14, .065, .055, .05])
    hipd = np.interp(hip, ys, dep_r)
    want = np.where(ys < hip, np.maximum(hipd, dep_r), dep_r) + room
    k = np.clip(want / dep_o, .55, 1)
    k = np.where(ys < knee, 1 + (k - 1) * np.clip(1 - (knee - ys) / .1, 0, 1), k)
    k = gaussian_filter1d(k, 1.5, mode='nearest')
    y = V[:, 1]
    f = lambda a: np.interp(y, ys, a)
    # cloth lies closer on the back than on the front
    aim = r_mid + np.interp(ys, [hip, hip + .15, neck - .1, neck], [0, .006, .006, 0])
    nz = f(aim) + (V[:, 2] - f(o_mid)) * f(k)
    V[:, 2] += (nz - V[:, 2]) * free
    # nothing may stand far off the back even where the percentiles missed it
    lim = np.interp(ys, [hip - .05, hip + .1, neck - .05, neck + .1], [.12, .04, .032, .05])
    beh = (f(r[:, 0]) - f(lim)) - V[:, 2]
    up = sm((y - hip + .05) / .12) * free
    V[:, 2] += np.clip(beh, 0, None) * .8 * up

    # corners of cloth sticking out sideways at the waist and hips
    for sg in (-1, 1):
        w = R[np.sign(R[:, 0]) == sg]
        rx = gaussian_filter1d(np.array([np.abs(w[np.abs(w[:, 1] - h) < .02, 0]).max(initial=0) for h in ys]), 1.5)
        lim = f(rx) + np.interp(y, [knee, hip, hip + .15, neck - .15], [.12, .085, .05, .08])
        ex = np.clip(np.abs(V[:, 0]) - lim, 0, None) * (np.sign(V[:, 0]) == sg) * free * sm((neck - .1 - y) / .1) * sm((y - knee) / .15)
        V[:, 0] -= sg * ex * .8
    # the body must fit inside the chest and shoulders
    body_t = np.unique(F); body_t = body_t[(M[body_t, 1] > hip) & (np.abs(M[body_t, 0]) < rig['LeftArm'][0])]
    T4 = np.r_[F[:, [0, 1, 2]], F[:, [0, 2, 3]]]; Nb = SK.normals(M, T4)[body_t]; tree = cKDTree(M[body_t])
    d, i = tree.query(V, 5); q = 1 / (d + 1e-4) ** 2; q /= q.sum(1, keepdims=True)
    c0 = (M[body_t][i] * q[..., None]).sum(1); nn = (Nb[i] * q[..., None]).sum(1); nn /= np.linalg.norm(nn, axis=1, keepdims=True)
    gap = ((V - c0) * nn).sum(1); push = np.clip(.012 - gap, 0, .06) * free * sm((y - hip) / .1) * sm((neck + .02 - y) / .05)
    V += nn * push[:, None]

    # 2. shins over the leg bones, 3. soles on the floor
    tilt = {}
    for s in ('Left', 'Right'):
        own = grp(lambda n: n.startswith(s) and ('Leg' in n or 'Foot' in n or 'Toe' in n))
        low = grp(lambda n: n in (s + 'Leg', s + 'Foot', s + 'ToeBase', s + 'Toe_End', s + 'End'))
        foot = grp(lambda n: n.startswith(s) and ('Foot' in n or 'Toe' in n))
        A, K, T = rig[s + 'Foot'], rig[s + 'Leg'], rig[s + 'ToeBase']
        sel = (low > .5) & (y > A[1] + .07) & (y < K[1] - .04)
        if sel.sum() < 40: continue
        h = np.linspace(A[1] + .09, K[1] - .06, 9); c = []
        for q in h:
            m = sel & (np.abs(y - q) < .03)
            if m.sum() > 6: c.append([q, *((np.percentile(V[m][:, a], 5) + np.percentile(V[m][:, a], 95)) / 2 for a in (0, 2))])
        c = np.array(c)
        px, pz = np.polyfit(c[:, 0], c[:, 1], 1), np.polyfit(c[:, 0], c[:, 2], 1)
        L = M[np.unique(F)]; L = L[(np.sign(L[:, 0]) == np.sign(A[0]))]
        g = []
        for q in (h[0], h[-1]):
            m = np.abs(L[:, 1] - q) < .02; m &= np.abs(L[:, 0]) < .4
            g.append([(L[m][:, a].min() + L[m][:, a].max()) / 2 for a in (0, 2)])
        g = np.array(g); gx, gz = np.polyfit([h[0], h[-1]], g[:, 0], 1), np.polyfit([h[0], h[-1]], g[:, 1], 1)
        yc = np.clip(y, A[1] - .02, K[1])
        ease = sm((hip - .08 - y) / max(.05, hip - .08 - K[1])) * np.clip(own, 0, 1) ** .7
        V[:, 0] += (np.polyval(gx, yc) - np.polyval(px, yc)) * ease
        V[:, 2] += (np.polyval(gz, yc) - np.polyval(pz, yc)) * ease
        # the boot: turn it about the ankle until toe and heel touch the floor together
        ft = (foot > .35) & (V[:, 1] < A[1] + .09)
        if ft.sum() < 30: continue
        d = V[ft][:, [0, 2]] - A[[0, 2]]
        far = d[np.linalg.norm(d, axis=1) > np.percentile(np.linalg.norm(d, axis=1), 80)].mean(0)
        ang = np.arctan2(far[0], far[1]); out = np.radians(8) * np.sign(A[0])   # heel to toe seen from above
        turn = np.clip(out - ang, -1.4, 1.4) if abs(ang - out) > np.radians(14) else 0.0
        w = sm((A[1] + .13 - y) / .12) * np.clip(foot * 1.6, 0, 1)
        def rot(V, a, ax):
            X = V - A; cs, sn = np.cos(a), np.sin(a); Y = X.copy()
            if ax == 'y': Y[:, 0] = X[:, 0] * cs + X[:, 2] * sn; Y[:, 2] = -X[:, 0] * sn + X[:, 2] * cs
            else: Y[:, 1] = X[:, 1] * cs - X[:, 2] * sn; Y[:, 2] = X[:, 1] * sn + X[:, 2] * cs
            return Y + A
        V = rot(V, turn * w, 'y')
        best = None
        for deg in np.arange(-15, 50, .5):   # the angle where the sole is flattest
            Y = rot(V[ft], np.full(ft.sum(), np.radians(deg)), 'x')
            z0, z1 = np.percentile(Y[:, 2], [4, 96]); e = (z1 - z0) / 6
            lows = [Y[(Y[:, 2] >= z0 + i * e) & (Y[:, 2] < z0 + (i + 1) * e), 1] for i in (0, 1, 3, 4)]
            lows = [np.percentile(q, 5) for q in lows if len(q) > 3]
            if len(lows) < 3: continue
            sc = np.std(lows)
            if best is None or sc < best[0]: best = (sc, deg)
        a = np.radians(best[1]) if best else 0.0
        V = rot(V, a * w, 'x')
        sole = np.percentile(V[ft][:, 1], 1.5)
        # shorten or lengthen the shin so the sole rests at zero
        V[:, 1] -= sole * sm((K[1] - y) / (K[1] - A[1])) * np.clip(own, 0, 1)
        tilt[s] = (round(np.degrees(turn)), best[1] if best else 0, round(sole, 3))

    Pn = np.einsum('vij,vj->vi', np.linalg.inv(Mv), np.c_[V, np.ones(len(V))])[:, :3].astype(np.float32)
    b[off:off + Pn.nbytes] = Pn.tobytes()
    a = j['accessors'][at['POSITION']]; a['min'] = Pn.min(0).tolist(); a['max'] = Pn.max(0).tolist()
    G.wr(dst, j, bytes(b))
    if report: print(dst.split('/')[-1], 'lean up to %.3f m, depth down to %d%%, boots (turn, tilt, sole) %s' % (np.abs(o_mid - r_mid)[(ys > 0) & (ys < neck)].max(), k.min() * 100, tilt))
    return V


if __name__ == '__main__':
    straighten(*sys.argv[1:6])
