"""Read skinned glb parts in the rest pose and write them back as small new glbs."""
import copy, sys
import numpy as np
sys.path.insert(0, __file__.rsplit('/', 1)[0])
import glbfix as G
from fit_outfit import acc, rest_world


class Rig:
    """The skeleton of a glb: joint names, rest matrices and the bind matrices the game expects."""
    def __init__(self, path):
        self.j, self.b = G.rd(path); j = self.j
        self.mesh_node = next(i for i, n in enumerate(j['nodes']) if 'mesh' in n and 'skin' in n)
        self.skin = j['skins'][j['nodes'][self.mesh_node]['skin']]
        self.names = [j['nodes'][n]['name'].split(':')[-1].replace('mixamorig_', '') for n in self.skin['joints']]
        self.ibm = acc(j, self.b, self.skin['inverseBindMatrices'])[0].reshape(-1, 4, 4).transpose(0, 2, 1).astype(np.float64)
        MW = rest_world(j); self.world = np.stack([MW[n] for n in self.skin['joints']])
        self.S = np.einsum('kij,kjl->kil', self.world, self.ibm)
        self.at = {n: self.world[i][:3, 3] for i, n in enumerate(self.names)}


def parts(path):
    """Every primitive as rest-pose arrays: V, N, UV, W (dense weights by joint name), T, material, image bytes."""
    r = Rig(path); j, b = r.j, r.b; out = []
    for p in j['meshes'][j['nodes'][r.mesh_node]['mesh']]['primitives']:
        a = p['attributes']; g = lambda k: acc(j, b, a[k])[0]
        P = g('POSITION').astype(np.float64); J = g('JOINTS_0').astype(int); W = g('WEIGHTS_0').astype(np.float64); W /= np.maximum(W.sum(1, keepdims=True), 1e-9)
        D = np.zeros((len(P), len(r.names))); np.add.at(D, (np.repeat(np.arange(len(P)), 4), J.ravel()), W.ravel())
        M = np.einsum('vk,kij->vij', D, r.S)
        V = np.einsum('vij,vj->vi', M, np.c_[P, np.ones(len(P))])[:, :3]
        N = np.einsum('vij,vj->vi', M[:, :3, :3], g('NORMAL').astype(np.float64)); N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
        T = acc(j, b, p['indices'])[0].reshape(-1, 3).astype(int)
        mat = copy.deepcopy(j['materials'][p['material']]); imgs = {}
        def tex(d):
            if isinstance(d, dict):
                for k, v in d.items():
                    if k.endswith('Texture') and isinstance(v, dict) and 'index' in v:
                        t = j['textures'][v['index']]; src = t.get('source', t.get('extensions', {}).get('EXT_texture_webp', {}).get('source'))
                        im = j['images'][src]; bv = j['bufferViews'][im['bufferView']]
                        imgs[im['name']] = (im['mimeType'], b[bv.get('byteOffset', 0):bv.get('byteOffset', 0) + bv['byteLength']]); v['image'] = im['name']
                    else: tex(v)
        tex(mat)
        out.append(dict(V=V, N=N, UV=g('TEXCOORD_0').astype(np.float64), W=D, names=r.names, T=T, mat=mat, imgs=imgs))
    return out


def normals(V, T, key=None):
    """Smooth normals, averaged over vertices that share a position."""
    f = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    u, inv = np.unique(np.round(V, 5), axis=0, return_inverse=True); inv = inv.ravel()
    n = np.zeros_like(u)
    for c in range(3): np.add.at(n, inv[T[:, c]], f)
    n = n[inv]; return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


def keep(p, tri):
    """The part with only the chosen triangles."""
    T = p['T'][tri]; u, inv = np.unique(T, return_inverse=True)
    q = dict(p); q['T'] = inv.reshape(-1, 3)
    for k in ('V', 'N', 'UV', 'W'): q[k] = p[k][u]
    return q


def write(path, rig_glb, prims, name):
    """prims (rest pose, dense weights with names) onto the skeleton of rig_glb."""
    r = Rig(rig_glb); src = r.j
    j = {'asset': {'version': '2.0', 'generator': 'ashfall tools'}, 'scene': 0, 'scenes': copy.deepcopy(src['scenes'][:1]), 'nodes': copy.deepcopy(src['nodes'])}
    drop = [i for i, n in enumerate(j['nodes']) if 'mesh' in n and i != r.mesh_node]
    for n in j['nodes']:
        if 'children' in n:
            n['children'] = [c for c in n['children'] if c not in drop]
            if not n['children']: del n['children']
    for i in drop: j['nodes'][i].pop('mesh', None); j['nodes'][i].pop('skin', None)
    # unused nodes would still be imported when listed in the scene
    for s in j['scenes']: s['nodes'] = [n for n in s['nodes'] if n not in drop]
    buf = bytearray(); views, accs = [], []
    def view(data, tgt=None):
        while len(buf) % 4: buf.append(0)
        views.append({'buffer': 0, 'byteOffset': len(buf), 'byteLength': len(data), **({'target': tgt} if tgt else {})}); buf.extend(data); return len(views) - 1
    def put(a, ct, ty, tgt=None, mm=False):
        d = {'bufferView': view(a.tobytes(), tgt), 'componentType': ct, 'count': len(a), 'type': ty}
        if mm: d['min'] = a.min(0).tolist(); d['max'] = a.max(0).tolist()
        accs.append(d); return len(accs) - 1
    out, mats, images, textures, seen = [], [], [], [], {}
    for p in prims:
        idx = [p['names'].index(n) if n in p['names'] else -1 for n in r.names]
        D = np.where(np.array(idx) >= 0, p['W'][:, idx], 0.0)
        top = np.argsort(-D, axis=1)[:, :4]; w = np.take_along_axis(D, top, 1); w /= np.maximum(w.sum(1, keepdims=True), 1e-9)
        M = np.einsum('vk,vkij->vij', w, r.S[top]); Mi = np.linalg.inv(M)
        P = np.einsum('vij,vj->vi', Mi, np.c_[p['V'], np.ones(len(p['V']))])[:, :3].astype(np.float32)
        N = np.einsum('vij,vj->vi', Mi[:, :3, :3], p['N']); N = (N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)).astype(np.float32)
        top = np.where(w > 0, top, 0)
        at = {'POSITION': put(P, 5126, 'VEC3', 34962, True), 'NORMAL': put(N, 5126, 'VEC3', 34962), 'TEXCOORD_0': put(p['UV'].astype(np.float32), 5126, 'VEC2', 34962),
              'JOINTS_0': put(top.astype(np.uint16), 5123, 'VEC4', 34962), 'WEIGHTS_0': put(w.astype(np.float32), 5126, 'VEC4', 34962)}
        mat = copy.deepcopy(p['mat'])
        def tex(d):
            for k, v in list(d.items()):
                if isinstance(v, dict) and 'image' in v:
                    nm = v.pop('image')
                    if nm not in seen:
                        mt, data = p['imgs'][nm]; images.append({'name': nm, 'mimeType': mt, 'bufferView': view(data)})
                        textures.append({'extensions': {'EXT_texture_webp': {'source': len(images) - 1}}} if mt == 'image/webp' else {'source': len(images) - 1}); seen[nm] = len(textures) - 1
                    v['index'] = seen[nm]
                elif isinstance(v, dict): tex(v)
        tex(mat); mats.append(mat)
        out.append({'attributes': at, 'indices': put(p['T'].astype(np.uint32).ravel(), 5125, 'SCALAR', 34963), 'material': len(mats) - 1})
    sk = copy.deepcopy(r.skin); sk['inverseBindMatrices'] = put(r.ibm.transpose(0, 2, 1).reshape(-1, 16).astype(np.float32), 5126, 'MAT4')
    j['skins'] = [sk]; j['meshes'] = [{'name': name, 'primitives': out}]; n = j['nodes'][r.mesh_node]; n['mesh'] = 0; n['skin'] = 0; n['name'] = name; n.pop('weights', None)
    j['materials'] = mats
    if images: j['images'] = images; j['textures'] = textures
    if any(m == 'image/webp' for m in (i['mimeType'] for i in images)): j['extensionsUsed'] = ['EXT_texture_webp']; j['extensionsRequired'] = ['EXT_texture_webp']
    ex = set()
    def walk(o):
        if isinstance(o, dict):
            for k, v in o.items():
                if k == 'extensions': ex.update(v)
                walk(v)
        elif isinstance(o, list):
            for v in o: walk(v)
    walk(j['materials']); j['extensionsUsed'] = sorted(set(j.get('extensionsUsed', [])) | ex)
    if not j['extensionsUsed']: del j['extensionsUsed']
    j['bufferViews'] = views; j['accessors'] = accs; j['buffers'] = [{'byteLength': len(buf)}]
    G.wr(path, j, bytes(buf))
