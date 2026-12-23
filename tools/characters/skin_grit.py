"""Weathered, gritty skin: local contrast, mottling, freckles and grime on the body skin texture
inside each Body_*.glb.  Run: python3 skin_grit.py Body_*.glb  (idempotent marker in material extras)"""
import sys, io
import numpy as np
from PIL import Image, ImageFilter
sys.path.insert(0, __file__.rsplit('/', 1)[0])
import glbfix as G

def noise(shape, scale, seed):
    rng = np.random.default_rng(seed)
    h, w = shape; g = rng.random((int(h / scale) + 3, int(w / scale) + 3)).astype(np.float32)
    im = Image.fromarray((g * 255).astype(np.uint8)).resize((w + int(2 * scale), h + int(2 * scale)), Image.BICUBIC)
    return np.asarray(im, np.float32)[:h, :w] / 255

def fbm(shape, scale, seed, oct=4):
    s, a, t = 0, 1, 0
    for k in range(oct):
        s = s + a * noise(shape, max(scale / 2 ** k, 1), seed + k); t += a; a *= .5
    return s / t

def grit(img, seed=3, face=None):
    a = np.asarray(img.convert('RGB'), np.float32) / 255; h, w, _ = a.shape
    if face is not None:
        a = face(a); img = Image.fromarray((a * 255).astype(np.uint8))
    # local contrast (pulls out pores, creases and wrinkles already in the texture)
    blur = np.asarray(img.convert('RGB').filter(ImageFilter.GaussianBlur(w / 160)), np.float32) / 255
    a = np.clip(a + (a - blur) * .8, 0, 1)
    # weathering: blotchy redness and sallow patches, broken veins, freckles
    m = fbm((h, w), w / 24, seed)
    red = np.array([1.06, .93, .90]); sallow = np.array([.97, .98, .90])
    k = np.clip((m - .5) * 2.5, -1, 1)[..., None]
    a = a * np.where(k > 0, 1 + (red - 1) * k, 1 + (sallow - 1) * -k)
    fr = noise((h, w), 2.5, seed + 9); fr = np.clip((fr - .80) * 6, 0, 1) * np.clip((fbm((h, w), w / 10, seed + 4) - .45) * 3, 0, 1)
    a = a * (1 - .12 * fr[..., None] * np.array([.6, .9, 1.1]))
    # grime: soot and dirt, low-frequency, plus darker in creases
    g = np.clip((fbm((h, w), w / 18, seed + 17) - .5) * 1.4, 0, 1)[..., None]
    crease = np.clip((blur.mean(-1) - a.mean(-1)) * 6, 0, 1)[..., None]
    dirt = np.array([.42, .34, .27])
    a = a * (1 - .18 * g) + dirt * a * .18 * g
    a = a * (1 - .2 * crease)
    # slightly darker and less saturated overall: a hard life, little sun, no baths
    lum = (a @ np.array([.3, .59, .11]))[..., None]
    a = (lum + (a - lum) * .85) * .9
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))

def process(path):
    j, b = G.rd(path)
    mats = [m for m in j['materials'] if any(s in m['name'].lower() for s in ('body', 'skin'))]
    targets = set()
    for m in mats:
        if m.get('extras', {}).get('grit'): continue
        t = m.get('pbrMetallicRoughness', {}).get('baseColorTexture')
        if t is None: continue
        tx = j['textures'][t['index']]
        src = tx.get('source', tx.get('extensions', {}).get('EXT_texture_webp', {}).get('source'))
        targets.add(src); m.setdefault('extras', {})['grit'] = 1
    if not targets: return False
    views = j['bufferViews']; data = []
    imgview = {im['bufferView']: k for k, im in enumerate(j['images'])}
    for k, v in enumerate(views):
        chunk = b[v.get('byteOffset', 0):v.get('byteOffset', 0) + v['byteLength']]
        if k in imgview and imgview[k] in targets:
            im = Image.open(io.BytesIO(chunk))
            fn = None
            try:
                import skin_face as SF
                pos, bones, E = SF.face_maps(j, b, im.size[0])
                male = 'Male' in path.rsplit('/', 1)[-1]
                fn = lambda a: SF.face(a, pos, bones, E, male)
            except Exception as e:
                print('  face pass skipped:', e)
            out = grit(im, seed=hash(path) % 1000, face=fn)
            bio = io.BytesIO(); out.save(bio, 'WEBP', quality=82, method=6); chunk = bio.getvalue()
        data.append(chunk)
    nb = b''
    for k, v in enumerate(views):
        nb += b'\0' * ((4 - len(nb) % 4) % 4); v['byteOffset'] = len(nb); v['byteLength'] = len(data[k]); nb += data[k]
    j['buffers'][0]['byteLength'] = len(nb)
    G.wr(path, j, nb)
    return True

if __name__ == '__main__':
    for p in sys.argv[1:]:
        print(p, process(p))
