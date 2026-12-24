"""High-detail heads that keep the game's face shapes.

The game's human bodies came from MakeHuman and still use its UV layout, but their heads were
decimated to ~1.9k vertices (no nostrils, eyelids or lip shape).  This puts the full MakeHuman hm08
head (CC0, 7k+ quads, real lips, nostrils, eyelids and ears) back on:
  1. similarity ICP of the hm08 head onto the game head,
  2. dense correspondence through the shared UVs: each hm08 vertex finds the game-head point with
     the same UV; the smoothed offset moves it there (game face shape, hm08 fine detail),
  3. skin weights, vertex colours and all face shape keys interpolated from that same point,
  4. the old head triangles are replaced, hands and the rest stay as they were.
Run: python3 head_hd.py base.obj Body_in.glb Body_out.glb
base.obj: github.com/makehumancommunity/mpfb2 src/mpfb/data/3dobjs/base.obj (CC0)."""
import sys, struct
import numpy as np, trimesh, scipy.sparse as sp
from scipy.spatial import cKDTree
sys.path.insert(0, __file__.rsplit('/', 1)[0])
import glbfix as G
from fit_outfit import acc as _acc, rest_world


def acc(j, b, i):
    """Accessor as an array, sparse accessors (morph targets) included."""
    a = j['accessors'][i]
    if a['type'] == 'MAT4':
        v = j['bufferViews'][a['bufferView']]
        return np.frombuffer(b, np.float32, a['count'] * 16, v.get('byteOffset', 0) + a.get('byteOffset', 0)).astype(np.float64), None
    n = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]
    if 'bufferView' in a:
        out = np.array(_acc(j, b, i)[0], dtype=np.float64 if a['componentType'] == 5126 else None)
    else:
        out = np.zeros((a['count'], n) if n > 1 else a['count'])
    sp_ = a.get('sparse')
    if sp_:
        it = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32}[sp_['indices']['componentType']]
        iv = j['bufferViews'][sp_['indices']['bufferView']]; vv = j['bufferViews'][sp_['values']['bufferView']]
        ii = np.frombuffer(b, it, sp_['count'], iv.get('byteOffset', 0) + sp_['indices'].get('byteOffset', 0))
        vals = np.frombuffer(b, np.float32, sp_['count'] * n, vv.get('byteOffset', 0) + sp_['values'].get('byteOffset', 0)).reshape(sp_['count'], n)
        out = out.astype(np.float64); out[ii.astype(int)] = vals
    return out, None


def read_obj(path):
    V, VT, F, FT, g = [], [], [], [], None
    for l in open(path):
        if l.startswith('v '): V.append([float(x) for x in l.split()[1:4]])
        elif l.startswith('vt '): VT.append([float(x) for x in l.split()[1:3]])
        elif l.startswith('g '): g = l[2:].strip()
        elif l.startswith('f ') and g == 'body':
            c = [[int(y) for y in x.split('/')[:2]] for x in l.split()[1:]]
            if len(c) == 4:
                F.append([a[0] - 1 for a in c]); FT.append([a[1] - 1 for a in c])
    return np.array(V) * 0.1, np.array(VT), np.array(F), np.array(FT)


def umeyama(A, B):
    ma, mb = A.mean(0), B.mean(0); A0, B0 = A - ma, B - mb
    U, S, Vt = np.linalg.svd(B0.T @ A0 / len(A)); D = np.eye(3); D[2, 2] = np.sign(np.linalg.det(U @ Vt))
    R = U @ D @ Vt; s = (S * np.diag(D)).sum() / A0.var(0).sum(); return s, R, mb - s * R @ ma


def skin_mats(j, b, prim):
    skin = j['skins'][0]
    IBM = acc(j, b, skin['inverseBindMatrices'])[0].reshape(-1, 4, 4).transpose(0, 2, 1)
    MW = rest_world(j)
    return np.stack([MW[jn] @ IBM[k] for k, jn in enumerate(skin['joints'])])


def run(obj, src, dst):
    j, b = G.rd(src)
    prim = j['meshes'][0]['primitives'][0]; at = prim['attributes']
    raw = acc(j, b, at['POSITION'])[0].astype(np.float64)
    T = acc(j, b, prim['indices'])[0].reshape(-1, 3).astype(np.int64)
    UV = acc(j, b, at['TEXCOORD_0'])[0].astype(np.float64)
    J = acc(j, b, at['JOINTS_0'])[0].astype(int); Wt = acc(j, b, at['WEIGHTS_0'])[0].astype(np.float64)
    S = skin_mats(j, b, prim); nj = len(S)
    dense = np.zeros((len(raw), nj)); np.add.at(dense, (np.repeat(np.arange(len(raw)), 4), J.ravel()), Wt.ravel())
    Mv = np.einsum('vk,kij->vij', dense, S)
    P = np.einsum('vij,vj->vi', Mv, np.c_[raw, np.ones(len(raw))])[:, :3]
    cols = {k: acc(j, b, at[k])[0].astype(np.float64) for k in at if k.startswith('COLOR_')}
    tg = [{k: acc(j, b, t[k])[0].astype(np.float64) for k in t} for t in prim.get('targets', [])]
    # game head
    headv = (np.abs(P[:, 0]) < 0.2) & (P[:, 1] > 1.3); ycut = P[headv, 1].min()
    ht = headv[T].all(1); HT = T[ht]
    ours = trimesh.Trimesh(P, HT, process=False)
    # hm08 head, similarity ICP
    V, VT, F, FT = read_obj(obj)
    used = np.unique(F); Hm = V[used]; hmh = Hm[Hm[:, 1] > Hm[:, 1].max() - 0.26]; oh = P[headv & (P[:, 1] > P[headv, 1].max() - 0.3)]
    s = (oh[:, 1].max() - oh[:, 1].min()) / (hmh[:, 1].max() - hmh[:, 1].min())
    X = hmh * s; X += oh.mean(0) - X.mean(0); tree = cKDTree(oh)
    for _ in range(40):
        dd, ii = tree.query(X); m = dd < np.percentile(dd, 90)
        s2, R, t = umeyama(X[m], oh[ii[m]]); X = (s2 * (R @ X.T)).T + t
    s, R, t = umeyama(hmh, X); V = (s * (R @ V.T)).T + t
    # dense UV correspondence
    vuv = np.full((len(V), 2), np.nan); vuv[F.ravel()] = VT[FT.ravel()]; vuv[:, 1] = 1 - vuv[:, 1]
    sel = np.zeros(len(V), bool); sel[used] = True; sel &= (V[:, 1] > ycut - 0.005) & (np.abs(V[:, 0]) < 0.2)
    keep = sel[F].all(1); fq, fqt = F[keep], FT[keep]
    idx = np.unique(fq); remap = -np.ones(len(V), int); remap[idx] = np.arange(len(idx))
    H = V[idx].copy(); Q = remap[fq]
    uvm = trimesh.Trimesh(np.c_[UV, np.zeros(len(UV))], HT, process=False)
    C, dist, fi = trimesh.proximity.closest_point(uvm, np.c_[vuv[idx], np.zeros(len(idx))])
    tri = HT[fi]; bc = trimesh.triangles.points_to_barycentric(uvm.triangles[fi], C)
    Tgt = (P[tri] * bc[:, :, None]).sum(1); w = (dist < 0.002).astype(float)
    e = np.concatenate([Q[:, [0, 1]], Q[:, [1, 2]], Q[:, [2, 3]], Q[:, [3, 0]]]); e = np.concatenate([e, e[:, ::-1]])
    A = sp.coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), shape=(len(H),) * 2).tocsr(); A.data[:] = 1
    Wn = sp.diags(1 / np.asarray(A.sum(1)).ravel()) @ A
    def wsmooth(Xv, wv, n):
        num = Xv * wv[:, None]; den = wv.copy()
        for _ in range(n): num = 0.5 * num + 0.5 * (Wn @ num); den = 0.5 * den + 0.5 * (Wn @ den)
        return num / np.maximum(den, 1e-9)[:, None]
    for n in [400, 120, 40, 12]:
        H = H + wsmooth(Tgt - H, w, n)
    print('  fit: %.0f%% matched by UV, mean %.2f mm' % (w.mean() * 100, np.linalg.norm(Tgt - H, axis=1)[w > 0].mean() * 1000))
    # where the UVs found nothing (mouth inside, seams): nearest point on the game head in 3D
    if (w == 0).any():
        C3, _, f3 = trimesh.proximity.closest_point(ours, H[w == 0])
        tri[w == 0] = HT[f3]; bc[w == 0] = trimesh.triangles.points_to_barycentric(ours.triangles[f3], C3)
    def interp(arr):
        return (arr[tri] * bc[:, :, None]).sum(1)
    dn = np.clip(interp(dense), 0, None)
    top = np.argsort(-dn, 1)[:, :4]; tw = np.take_along_axis(dn, top, 1); tw /= tw.sum(1, keepdims=True)
    dn2 = np.zeros_like(dn); np.put_along_axis(dn2, top, tw, 1)
    Mn = np.einsum('vk,kij->vij', dn2, S)
    rawH = np.einsum('vij,vj->vi', np.linalg.inv(Mn), np.c_[H, np.ones(len(H))])[:, :3]
    nrm = trimesh.Trimesh(rawH, np.concatenate([Q[:, [0, 1, 2]], Q[:, [0, 2, 3]]]), process=False).vertex_normals
    # split corners by UV
    pairs = np.stack([Q.ravel(), fqt.ravel()], 1)
    up, inv = np.unique(pairs, axis=0, return_inverse=True); inv = inv.ravel()
    hv = up[:, 0]; nuv = VT[up[:, 1]].copy(); nuv[:, 1] = 1 - nuv[:, 1]
    q2 = inv.reshape(-1, 4); ntri = np.concatenate([q2[:, [0, 1, 2]], q2[:, [0, 2, 3]]])
    # old mesh minus head
    ok = np.ones(len(raw), bool); ok[np.unique(HT)] = False; ok[np.unique(T[~ht])] = True
    om = -np.ones(len(raw), int); om[ok] = np.arange(ok.sum()); OT = om[T[~ht]]
    no = ok.sum()
    out = {
        'POSITION': np.concatenate([raw[ok], rawH[hv]]).astype(np.float32),
        'NORMAL': np.concatenate([acc(j, b, at['NORMAL'])[0][ok], nrm[hv]]).astype(np.float32),
        'TEXCOORD_0': np.concatenate([UV[ok], nuv]).astype(np.float32),
        'JOINTS_0': np.concatenate([J[ok], top[hv]]).astype(np.uint8),
        'WEIGHTS_0': np.concatenate([Wt[ok], tw[hv]]).astype(np.float32)}
    for k, c in cols.items():
        out[k] = np.concatenate([c[ok], interp(c)[hv]]).astype(np.float32)
    targets = [{k: np.concatenate([t[k][ok], interp(t[k])[hv]]).astype(np.float32) for k in t} for t in tg]
    ind = np.concatenate([OT, ntri + no]).astype(np.uint32)
    print('  verts %d -> %d, tris %d -> %d' % (len(raw), len(out['POSITION']), len(T), len(ind) // 3 if ind.ndim == 1 else len(ind)))
    write(j, b, prim, out, targets, ind.ravel(), dst)


def write(j, b, prim, out, targets, ind, dst):
    blobs = []
    def add(arr, ctype, typ, target=None, minmax=False):
        a = {'bufferView': len(j['bufferViews']) + len(blobs), 'componentType': ctype, 'count': len(arr), 'type': typ}
        if minmax: a['min'] = arr.min(0).tolist(); a['max'] = arr.max(0).tolist()
        v = {'buffer': 0, 'byteLength': arr.nbytes}
        if target: v['target'] = target
        blobs.append((v, arr.tobytes())); j['accessors'].append(a); return len(j['accessors']) - 1
    typ = {1: 'SCALAR', 2: 'VEC2', 3: 'VEC3', 4: 'VEC4'}
    ct = {np.float32: 5126, np.uint8: 5121, np.uint16: 5123, np.uint32: 5125}
    for k, arr in out.items():
        prim['attributes'][k] = add(arr, ct[arr.dtype.type], typ[arr.shape[1]], 34962, k == 'POSITION')
    prim['targets'] = [{k: add(t[k], 5126, 'VEC3', 34962, k == 'POSITION') for k in t} for t in targets]
    prim['indices'] = add(ind, 5125, 'SCALAR', 34963)
    for v, _ in blobs: j['bufferViews'].append(v)
    data = []
    for k, v in enumerate(j['bufferViews']):
        if k < len(j['bufferViews']) - len(blobs): data.append(b[v.get('byteOffset', 0):v.get('byteOffset', 0) + v['byteLength']])
    data += [d for _, d in blobs]
    # drop views nobody uses any more
    live = {a['bufferView'] for a in j['accessors'] if 'bufferView' in a} | {im['bufferView'] for im in j.get('images', []) if 'bufferView' in im}
    for a in j['accessors']:
        if 'sparse' in a: live |= {a['sparse']['indices']['bufferView'], a['sparse']['values']['bufferView']}
    newidx = {}; nv = []; nd = []
    for k, v in enumerate(j['bufferViews']):
        if k in live: newidx[k] = len(nv); nv.append(v); nd.append(data[k])
    for a in j['accessors']:
        if 'bufferView' in a: a['bufferView'] = newidx[a['bufferView']]
        if 'sparse' in a:
            for kk in ('indices', 'values'): a['sparse'][kk]['bufferView'] = newidx[a['sparse'][kk]['bufferView']]
    for im in j.get('images', []):
        if 'bufferView' in im: im['bufferView'] = newidx[im['bufferView']]
    j['bufferViews'] = nv
    nb = b''
    for k, v in enumerate(nv):
        nb += b'\0' * ((4 - len(nb) % 4) % 4); v['byteOffset'] = len(nb); v['byteLength'] = len(nd[k]); nb += nd[k]
    j['buffers'][0]['byteLength'] = len(nb)
    G.wr(dst, j, nb)


if __name__ == '__main__':
    run(*sys.argv[1:4])
