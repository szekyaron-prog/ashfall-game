"""Bare skin the game's bodies lack: the neck, shoulders and upper chest under collars (Skin_Neck_{Sex}.glb)
and the feet and ankles of people without boots (Skin_Feet_{Sex}.glb).  MakeHuman geometry and weights (CC0),
fitted to the rig by refbody.py; the UVs are MakeHuman's, so hero_model.gd gives them the body's own skin material.
Run: python3 underbody.py mh_folder characters_folder {Sex}   (mh_folder also holds weights.mixamo.json)"""
import json, sys
import numpy as np
sys.path.insert(0, __file__.rsplit('/', 1)[0])
import refbody as RB, skinned as K


def run(folder, chars, sex):
    body = f'{chars}/Body_Human_{sex}.glb'; rig = RB.rig_joints(body)
    M, F, VT, FT, _ = RB.build(folder, sex, rig)
    ws = json.load(open(folder + '/weights.mixamo.json'))['weights']; names = [n.split(':')[-1] for n in ws]
    W = np.zeros((len(M), len(names)))
    for i, n in enumerate(ws):
        a = np.array(ws[n]); W[a[:, 0].astype(int), i] = a[:, 1]
    T4 = np.r_[F[:, [0, 1, 2]], F[:, [0, 2, 3]]]
    N = K.normals(M, T4)
    mat = {'name': 'Under_skin', 'pbrMetallicRoughness': {'baseColorFactor': [.8, .62, .5, 1], 'metallicFactor': 0, 'roughnessFactor': .6}}
    c = M[F].mean(1); arm = rig['LeftArm']; neck = rig['Neck'][1]
    y, ax = c[:, 1], np.abs(c[:, 0])
    # over the collarbones and shoulders, down to the breastbone, up inside the neck
    low = np.where(c[:, 2] > .03, neck - .13, neck - .22) + .5 * np.clip(ax - .10, 0, None)
    pick = (y > low) & (y < rig['Head'][1] + .035) & (ax < arm[0] * .93) & (c[:, 2] < .115 if sex == 'Male' else c[:, 2] < .11)
    def part(sel, inset):
        f, ft = F[sel], FT[sel]
        key = np.stack([f.ravel(), ft.ravel()], 1); u, inv = np.unique(key, axis=0, return_inverse=True); q = inv.reshape(-1, 4)
        V = M[u[:, 0]]; n = N[u[:, 0]]
        uv = VT[u[:, 1]].copy(); uv[:, 1] = 1 - uv[:, 1]
        V = V - n * inset(V)[:, None]
        return dict(V=V, N=n, UV=uv, W=W[u[:, 0]], names=names, T=np.r_[q[:, [0, 1, 2]], q[:, [0, 2, 3]]], mat=mat, imgs={})
    # deep under the cloth lower down: when the arms move the shirt slides, and skin must never come through it
    p = part(pick, lambda V: np.interp(V[:, 1], [neck - .16, neck - .09, neck - .045, neck - .02, neck + .02, neck + .05], [.055, .04, .014, .005, .0015, .006]))
    K.write(f'{chars}/Skin_Neck_{sex}.glb', body, [p], f'Skin_Neck_{sex}'); print('neck', len(p['V']), 'verts', len(p['T']), 'tris')
    p = part(y < rig['LeftFoot'][1] + .20, lambda V: np.zeros(len(V)))
    K.write(f'{chars}/Skin_Feet_{sex}.glb', body, [p], f'Skin_Feet_{sex}'); print('feet', len(p['V']), 'verts', len(p['T']), 'tris', 'lowest', p['V'][:, 1].min().round(3))


def trim(path):
    """Drop leftover slivers of the old body: at the shoulders (Skin_Neck covers them) and on the floor."""
    import glbfix as G
    from fit_outfit import acc
    p = K.parts(path)[0]; r = K.Rig(path); j, b = G.rd(path); b = bytearray(b)
    V, T = p['V'], p['T']; arm = p['W'][:, [i for i, n in enumerate(p['names']) if 'ForeArm' in n or 'Hand' in n]].sum(1)
    ax = np.abs(V[:, 0]); ny = r.at['Neck'][1]
    bad = ((ax > .075) & (V[:, 1] < ny + .03) & (arm < .3)) | ((V[:, 1] < .5) & (arm < .3))
    T2 = T[~bad[T].any(1)]
    if len(T2) == len(T): return
    prim = j['meshes'][j['nodes'][r.mesh_node]['mesh']]['primitives'][0]
    a = j['accessors'][prim['indices']]; _, off = acc(j, bytes(b), prim['indices'])
    d = T2.astype({5123: np.uint16, 5125: np.uint32}[a['componentType']]).ravel().tobytes(); b[off:off + len(d)] = d; a['count'] = T2.size
    G.wr(path, j, bytes(b)); print(path.split('/')[-1], 'slivers removed:', len(T) - len(T2))


if __name__ == '__main__':
    run(*sys.argv[1:4]); trim(f'{sys.argv[2]}/Body_Human_{sys.argv[3]}.glb')
