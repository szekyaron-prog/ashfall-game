"""Fill the unpainted (black) parts of a body's skin texture, so the neck, chest and feet from
underbody.py have skin to show: tone spread from the painted neck and hands, with mottling, redder
toes and knees left to the shader.  Also flattens the normal map and roughness there.
Run: python3 skin_fill.py Body.glb [...]"""
import io, sys
import numpy as np
from PIL import Image
from scipy.ndimage import binary_dilation, gaussian_filter, zoom
sys.path.insert(0, __file__.rsplit('/', 1)[0])
import glbfix as G


def noise(n, cells, rng):
    a = rng.random((cells + 3, cells + 3)); return zoom(a, n / cells, order=3)[:n, :n] - .5


def fill(path):
    j, b = G.rd(path); node = next(n for n in j['nodes'] if 'mesh' in n and 'skin' in n)
    m = j['materials'][j['meshes'][node['mesh']]['primitives'][0]['material']]; pbr = m['pbrMetallicRoughness']
    if 'baseColorTexture' not in pbr: print(path.split('/')[-1], 'plain colour, left alone'); return
    def src(t): t = j['textures'][t['index']]; return t.get('source', t.get('extensions', {}).get('EXT_texture_webp', {}).get('source'))
    def img(i): v = j['bufferViews'][j['images'][i]['bufferView']]; o = v.get('byteOffset', 0); return Image.open(io.BytesIO(b[o:o + v['byteLength']]))
    new = {}; ci = src(pbr['baseColorTexture']); im = img(ci); C = np.asarray(im.convert('RGB')).astype(np.float32); n = C.shape[0]
    hole = gaussian_filter((C.max(2) < 26).astype(np.float32), 2) > .55   # leaves nostrils and lashes alone only if tiny
    from scipy.ndimage import label
    lb, k = label(hole); size = np.bincount(lb.ravel()); hole = (size[lb] > n * n * .0015) & (lb > 0)
    if hole.mean() < .02: print(path.split('/')[-1], 'nothing to fill'); return
    grow = binary_dilation(hole, iterations=max(2, n // 340)); ok = ~grow
    med = np.median(C[ok & (C.max(2) > 60)], axis=0)
    # spread the painted tones outward, falling back on the overall skin tone far from paint
    out = np.zeros_like(C); wt = np.zeros((n, n), np.float32)
    s = 256; f = n // s
    lo = (C * ok[..., None])[:s * f, :s * f].reshape(s, f, s, f, 3).mean((1, 3)); lw = ok[:s * f, :s * f].astype(np.float32).reshape(s, f, s, f).mean((1, 3))
    acc_ = np.zeros((s, s, 3)); aw = np.zeros((s, s))
    for sg, k in ((3, 1), (9, .1), (24, .01)):
        acc_ += np.stack([gaussian_filter(lo[..., c], sg) for c in range(3)], 2) * k; aw += gaussian_filter(lw, sg) * k
    acc_ += med * .004; aw += .004
    base = np.stack([zoom(acc_[..., c] / aw, f, order=1) for c in range(3)], 2)
    base = .5 * base + .5 * med if base.shape[:2] == (n, n) else np.broadcast_to(med, C.shape).copy()
    rng = np.random.default_rng(7)
    mott = noise(n, 14, rng) * .10 + noise(n, 60, rng) * .08 + noise(n, 220, rng) * .06
    red = np.clip(noise(n, 26, rng) * 2, 0, 1)[..., None] * np.array([6, -7, -7])
    F = np.clip(base * (1 + mott[..., None]) + red, 0, 255)
    a = gaussian_filter(grow.astype(np.float32), max(1, n // 700))[..., None]; a = np.where(hole[..., None], 1, a)
    new[ci] = Image.fromarray((C * (1 - a) + F * a).astype(np.uint8))
    def flat(t, val, chan=None):
        i = src(t); I = np.asarray(img(i).convert('RGB')).copy(); h = np.asarray(Image.fromarray(hole).resize(I.shape[1::-1]))
        I[h] = val; new[i] = Image.fromarray(I)
    if 'normalTexture' in m: flat(m['normalTexture'], (128, 128, 255))
    if 'metallicRoughnessTexture' in pbr: flat(pbr['metallicRoughnessTexture'], (255, 150, 0))
    views = j['bufferViews']; data = [b[v.get('byteOffset', 0):v.get('byteOffset', 0) + v['byteLength']] for v in views]
    for i, I in new.items():
        o = io.BytesIO(); I.save(o, 'WEBP', quality=88, method=4); data[j['images'][i]['bufferView']] = o.getvalue(); j['images'][i]['mimeType'] = 'image/webp'
    nb = bytearray()
    for v, d in zip(views, data):
        while len(nb) % 4: nb.append(0)
        v['byteOffset'] = len(nb); v['byteLength'] = len(d); nb += d
    j['buffers'][0]['byteLength'] = len(nb); G.wr(path, j, bytes(nb)); print(path.split('/')[-1], '%d%% filled' % (hole.mean() * 100))


if __name__ == '__main__':
    for p in sys.argv[1:]: fill(p)
