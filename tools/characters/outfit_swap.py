"""Mend outfits whose mesh is beyond straightening.
  transfer: refit an outfit from one sex to the other through the shared MakeHuman body
  graft:    replace the shins and boots with those of another outfit
  loosen:   (rags) take the balloon out of the cloth, keep its folds
Run: python3 outfit_swap.py mh_folder characters_folder   (straightened outfits in, results over them)"""
import sys
import numpy as np
from scipy.spatial import cKDTree
sys.path.insert(0, __file__.rsplit('/', 1)[0])
import refbody as RB, skinned as K

sm = lambda x: np.clip(x, 0, 1) ** 2 * (3 - 2 * np.clip(x, 0, 1))
wsum = lambda p, f: p['W'][:, [i for i, n in enumerate(p['names']) if f(n)]].sum(1)
is_arm = lambda n: 'ForeArm' in n or 'Hand' in n or n.endswith('Arm')
is_low = lambda n: n.endswith(('Leg', 'Foot', 'ToeBase')) and 'Up' not in n


def transfer(mh, chars, prims, a, b):
    ra, rb = K.Rig(f'{chars}/Body_Human_{a}.glb'), K.Rig(f'{chars}/Body_Human_{b}.glb')
    A, F, *_ = RB.build(mh, a, ra.at); B = RB.build(mh, b, rb.at)[0]
    body = np.unique(F); body = body[np.abs(A[body, 0]) < ra.at['LeftArm'][0]]
    tree = cKDTree(A[body]); D = B[body] - A[body]
    out = []
    for p in prims:
        d, i = tree.query(p['V'], 24); w = np.exp(-(d / (d[:, :1] + .02)) ** 2); w /= w.sum(1, keepdims=True)
        V1 = p['V'] + (D[i] * w[..., None]).sum(1)
        V2 = np.zeros_like(V1); tot = np.zeros(len(V1))
        for k, n in enumerate(p['names']):   # sleeves follow their own bones
            if not is_arm(n) or n not in rb.names: continue
            X = rb.world[rb.names.index(n)] @ np.linalg.inv(ra.world[ra.names.index(n)])
            s = p['W'][:, k]; V2 += s[:, None] * (np.c_[p['V'], np.ones(len(V1))] @ X.T)[:, :3]; tot += s
        t = sm(tot / .9)[:, None]; V = V1 * (1 - t) + V2 / np.maximum(tot, 1e-6)[:, None] * t
        q = dict(p); q['V'] = V; q['N'] = K.normals(V, p['T']); out.append(q)
    return out


def graft(prims, donor, cut):
    """Legs below `cut` go; the donor's legs below cut + 6 cm come in under the hem."""
    out = []
    for p in prims:
        leg = wsum(p, is_low); y = p['V'][:, 1]
        gone = ((leg > .5) & (y < cut)) | (y < .16)
        out.append(K.keep(p, ~gone[p['T']].any(1)))
    for p in donor:
        ok = (p['V'][:, 1] < cut + .06) & (wsum(p, is_low) > .3)
        out.append(K.keep(p, ok[p['T']].all(1)))
    return out


def loosen(prims, rig, ref, F, amount):
    body = np.unique(F); T4 = np.r_[F[:, [0, 1, 2]], F[:, [0, 2, 3]]]; tree = cKDTree(ref[body])
    for p in prims:
        V = p['V']; arm = sm(wsum(p, is_arm) / .7)
        d, i = tree.query(V, 6); near = ref[body][i].mean(1)
        off = V - near; L = np.linalg.norm(off, axis=1, keepdims=True)
        want = .016 + np.maximum(L - .016, 0) * amount
        body_v = near + off * np.minimum(want / np.maximum(L, 1e-6), 1)
        arm_v = V.copy()
        for s in ('Left', 'Right'):   # sleeves: closer round the arm bones
            pts = [rig.at[s + n] for n in ('Arm', 'ForeArm', 'Hand')]
            m = np.sign(V[:, 0]) == np.sign(pts[0][0]); best = np.full(len(V), 9.); base = V.copy()
            for a, b in zip(pts, pts[1:]):
                t = np.clip(((V - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1); c = a + t[:, None] * (b - a); r = np.linalg.norm(V - c, axis=1)
                k = r < best; base[k] = c[k]; best[k] = r[k]
            r = np.maximum(best, 1e-6); rw = np.minimum(r, .045 + np.maximum(r - .045, 0) * .45)
            arm_v[m] = (base + (V - base) * (rw / r)[:, None])[m]
        new = body_v * (1 - arm[:, None]) + arm_v * arm[:, None]
        # sleeve and shirt are separate pieces: leave the armholes where they meet alone
        sh = np.minimum(*[np.linalg.norm(V - (rig.at[s + 'Arm'] - [.03 * np.sign(rig.at[s + 'Arm'][0]), .11, 0]), axis=1) for s in ('Left', 'Right')])
        t = sm((sh - .08) / .09)[:, None]
        V = V + (new - V) * t
        # and the web between them stays outside the skin
        N = K.normals(ref, T4); d, i = tree.query(V, 6); w = 1 / (d + 1e-4); w /= w.sum(1, keepdims=True); i = body[i]
        depth = (((V[:, None] - ref[i]) * N[i]).sum(2) * w).sum(1); n = (N[i] * w[..., None]).sum(1); n /= np.linalg.norm(n, axis=1, keepdims=True)
        up = sm((V[:, 1] - 1.0) / .1) * (1 - sm((wsum(p, lambda n: 'ForeArm' in n) - .2) / .3))
        p['V'] = V + n * (np.clip(.012 - depth, 0, .05) * up)[:, None]
        p['N'] = K.normals(p['V'], p['T'])
    return prims


if __name__ == '__main__':
    mh, ch = sys.argv[1:3]; f = lambda c, s: f'{ch}/Outfit_{c}_{s}.glb'
    q = transfer(mh, ch, K.parts(f('Sorcerer', 'Male')), 'Male', 'Female')
    K.write(f('Sorcerer', 'Female'), f'{ch}/Body_Human_Female.glb', q, 'Outfit_Sorcerer_Female'); print('sorcerer refitted')
    boots = transfer(mh, ch, K.parts(f('Druid', 'Male')), 'Male', 'Female')
    K.write(f('Druid', 'Female'), f'{ch}/Body_Human_Female.glb', graft(K.parts(f('Druid', 'Female')), boots, .44), 'Outfit_Druid_Female'); print('druid boots replaced')
    for s in ('Male', 'Female'):
        r = K.Rig(f'{ch}/Body_Human_{s}.glb'); M, F, *_ = RB.build(mh, s, r.at)
        K.write(f('Ragged', s), f'{ch}/Body_Human_{s}.glb', loosen(K.parts(f('Ragged', s)), r, M, F, .5), f'Outfit_Ragged_{s}')
    print('rags taken in')
