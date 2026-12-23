"""Ragged prisoner clothes: re-texture a base outfit as filthy, torn linen.
Each texel is placed in 3D (UV rasterisation) so dirt, stains and holes are continuous
across the outfit's UV islands.  Run: python3 ragged.py Outfit_Ranger_Male.glb Outfit_Ragged_Male.glb"""
import sys, io, json, struct
import numpy as np
from PIL import Image
sys.path.insert(0, __file__.rsplit('/', 1)[0])
import glbfix as G

N = 1024

def acc(j, b, i):
    a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]
    n = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]
    dt = {5126: np.float32, 5125: np.uint32, 5123: np.uint16, 5121: np.uint8}[a['componentType']]
    off = v.get('byteOffset', 0) + a.get('byteOffset', 0)
    return np.frombuffer(b, dt, a['count'] * n, off).reshape(a['count'], n) if n > 1 else np.frombuffer(b, dt, a['count'], off)

def image(j, b, idx):
    v = j['bufferViews'][j['images'][idx]['bufferView']]
    return Image.open(io.BytesIO(b[v.get('byteOffset', 0):v.get('byteOffset', 0) + v['byteLength']]))

def tex_image_index(j, tex):
    t = j['textures'][tex]
    return t.get('source', t.get('extensions', {}).get('EXT_texture_webp', {}).get('source'))

def rasterize(P, UV, T):
    """Per texel 3D position (nan where no triangle)."""
    pos = np.full((N, N, 3), np.nan, np.float32)
    uvp = UV * N - .5
    for tri in T:
        a, b_, c = uvp[tri]
        x0, x1 = int(max(0, np.floor(min(a[0], b_[0], c[0])))), int(min(N - 1, np.ceil(max(a[0], b_[0], c[0]))))
        y0, y1 = int(max(0, np.floor(min(a[1], b_[1], c[1])))), int(min(N - 1, np.ceil(max(a[1], b_[1], c[1]))))
        if x1 < x0 or y1 < y0: continue
        xs, ys = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        d = (b_[1] - c[1]) * (a[0] - c[0]) + (c[0] - b_[0]) * (a[1] - c[1])
        if abs(d) < 1e-12: continue
        w0 = ((b_[1] - c[1]) * (xs - c[0]) + (c[0] - b_[0]) * (ys - c[1])) / d
        w1 = ((c[1] - a[1]) * (xs - c[0]) + (a[0] - c[0]) * (ys - c[1])) / d
        w2 = 1 - w0 - w1
        m = (w0 >= -.02) & (w1 >= -.02) & (w2 >= -.02)
        if not m.any(): continue
        p = w0[m, None] * P[tri[0]] + w1[m, None] * P[tri[1]] + w2[m, None] * P[tri[2]]
        pos[ys[m], xs[m]] = p
    return pos

def vnoise(p, scale, seed):
    """Smooth 3D value noise at points p (n,3)."""
    rng = np.random.default_rng(seed); g = rng.random((64, 64, 64)).astype(np.float32)
    q = p * scale; i = np.floor(q).astype(int); f = q - i; f = f * f * (3 - 2 * f)
    out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (f[:, 0] if dx else 1 - f[:, 0]) * (f[:, 1] if dy else 1 - f[:, 1]) * (f[:, 2] if dz else 1 - f[:, 2])
                out = out + w * g[(i[:, 0] + dx) % 64, (i[:, 1] + dy) % 64, (i[:, 2] + dz) % 64]
    return out

def fbm(p, scale, seed, oct=4):
    s, a, t = 0, 1, 0
    for k in range(oct):
        s = s + a * vnoise(p, scale * 2 ** k, seed + k); t += a; a *= .5
    return s / t

def ragged(src, dst, seed=11):
    j, b = G.rd(src)
    prim = j['meshes'][0]['primitives'][0]
    P = acc(j, b, prim['attributes']['POSITION']).astype(np.float64)
    UV = acc(j, b, prim['attributes']['TEXCOORD_0']).astype(np.float64)
    T = acc(j, b, prim['indices']).reshape(-1, 3)
    pos = rasterize(P, UV, T)
    ok = ~np.isnan(pos[..., 0])
    mat = j['materials'][0]
    bi = tex_image_index(j, mat['pbrMetallicRoughness']['baseColorTexture']['index'])
    base = np.asarray(image(j, b, bi).convert('RGB').resize((N, N), Image.LANCZOS), np.float32) / 255
    lum = base @ np.array([.3, .59, .11], np.float32)
    p = pos[ok]
    y = p[:, 1]; ymin, ymax = np.nanmin(y), np.nanmax(y); h = (y - ymin) / max(ymax - ymin, 1e-6)
    # cloth: undyed linen up top, darker sackcloth below; keep the original's folds and seams as value
    l = lum[ok]; ln = np.clip(l / max(np.percentile(l, 90), 1e-3), 0, 1.3)
    linen = np.array([.50, .45, .37]); sack = np.array([.27, .22, .17])
    k = np.clip((l - np.percentile(l, 30)) / max(np.percentile(l, 60) - np.percentile(l, 30), 1e-3), 0, 1)[:, None]
    k = k * k * (3 - 2 * k)
    cloth = (sack * (1 - k) + linen * k) * (.6 + .4 * ln[:, None]) * .82
    # dirt: soot and mud, heavier toward the hems and the ground
    dirt = .6 * fbm(p, 16., seed) + .4 * fbm(p, 60., seed + 3, 2); grime = np.clip((dirt - .38) * 2.0, 0, 1) * (.35 + .65 * (1 - h)) ** 1.3
    mud = np.array([.16, .12, .08]); cloth = cloth * (1 - .65 * grime[:, None]) + mud * .65 * grime[:, None] * .4
    stain = np.clip((fbm(p, 11., seed + 7, 3) - .64) * 5, 0, 1)
    cloth = cloth * (1 - .35 * stain[:, None])
    blood = np.clip((fbm(p, 9., seed + 13, 3) - .74) * 7, 0, 1) * (h > .45)
    cloth = cloth * (1 - .5 * blood[:, None]) + np.array([.18, .04, .03]) * .5 * blood[:, None]
    # weave
    u = np.nonzero(ok); weave = .93 + .07 * np.sin(u[1] * 2.1) * np.sin(u[0] * 2.1)
    cloth = cloth * weave[:, None]
    # holes and frayed, darker rims; more of them low down
    hn = fbm(p, 22., seed + 21, 3) + .06 * (1 - h)
    hole = hn > .765
    rim = np.clip((hn - .71) / .055, 0, 1) * (~hole)
    cloth = cloth * (1 - .5 * rim[:, None])
    # painted holes: a dark gap with a little skin showing (there is no body under the clothes)
    gap = np.array([.10, .065, .05]) * (.8 + .6 * fbm(p, 80., seed + 5, 2)[:, None])
    cloth = np.where(hole[:, None], gap, cloth)
    out = np.zeros((N, N, 4), np.float32); out[..., :3] = .3; out[..., 3] = 1
    out[ok, :3] = np.clip(cloth, 0, 1)
    # bleed colour past island edges so mipmaps don't fringe
    from scipy.ndimage import distance_transform_edt
    idx = distance_transform_edt(~ok, return_distances=False, return_indices=True)
    out[~ok] = out[idx[0][~ok], idx[1][~ok]]
    col = Image.fromarray((out[..., :3] * 255).astype(np.uint8), 'RGB')
    rough = Image.new('RGB', (64, 64), (0, 235, 0))
    # write the new images in place of the old ones
    ri = tex_image_index(j, mat['pbrMetallicRoughness']['metallicRoughnessTexture']['index']) if 'metallicRoughnessTexture' in mat['pbrMetallicRoughness'] else None
    repl = {bi: col}
    if ri is not None: repl[ri] = rough
    views = j['bufferViews']; data = []
    imgview = {im['bufferView']: k for k, im in enumerate(j['images'])}
    for k, v in enumerate(views):
        chunk = b[v.get('byteOffset', 0):v.get('byteOffset', 0) + v['byteLength']]
        if k in imgview and imgview[k] in repl:
            bio = io.BytesIO(); repl[imgview[k]].save(bio, 'WEBP', quality=86, method=6); chunk = bio.getvalue()
            j['images'][imgview[k]]['mimeType'] = 'image/webp'
        data.append(chunk)
    nb = b''
    for k, v in enumerate(views):
        nb += b'\0' * ((4 - len(nb) % 4) % 4); v['byteOffset'] = len(nb); v['byteLength'] = len(data[k]); nb += data[k]
    j['buffers'][0]['byteLength'] = len(nb)
    mat.pop('alphaMode', None); mat['doubleSided'] = True
    mat['name'] = 'Ragged_Linen'; mat['pbrMetallicRoughness']['roughnessFactor'] = 1.0; mat['pbrMetallicRoughness']['metallicFactor'] = 0.0
    for im in j['images']:
        if 'name' in im: im['name'] = im['name'].replace('Image_0', 'Ragged').replace('Image_1', 'RaggedRough')
    j['meshes'][0]['name'] = dst.rsplit('/', 1)[-1][:-4]
    for nd in j['nodes']:
        if nd.get('mesh') == 0: nd['name'] = j['meshes'][0]['name']
    G.wr(dst, j, nb)
    Image.fromarray((out[..., :3] * 255).astype(np.uint8)).resize((512, 512)).save('/tmp/ragged_' + dst.rsplit('/', 1)[-1] + '.png')

if __name__ == '__main__':
    ragged(sys.argv[1], sys.argv[2])
