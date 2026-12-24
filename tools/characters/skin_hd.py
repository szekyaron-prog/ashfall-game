"""High-detail skin for the human bodies: 2048 textures, baked crease shadows (Cycles AO from
bake_ao.py), pores and fine wrinkles in the normal map, and a roughness map with a shinier nose,
forehead and lips.  Noise is placed in 3D through the UVs, so it runs across UV seams.
Run: python3 skin_hd.py Body.glb ao.png [N]   (rewrites Body.glb; marker in material extras)"""
import sys, io
import numpy as np
from PIL import Image
sys.path.insert(0, __file__.rsplit('/', 1)[0])
import glbfix as G
import ragged as Rg
import skin_face as SF


def views_of(j):
    return {im['bufferView']: k for k, im in enumerate(j['images'])}


def run(path, ao_path, N=2048):
    j, b = G.rd(path)
    mat = [m for m in j['materials'] if 'body' in m['name'].lower() or 'skin' in m['name'].lower()][0]
    if mat.get('extras', {}).get('skin_hd'):
        print('already done'); return
    pbr = mat['pbrMetallicRoughness']
    di = Rg.tex_image_index(j, pbr['baseColorTexture']['index'])
    ni = Rg.tex_image_index(j, mat['normalTexture']['index'])
    A = np.asarray(Rg.image(j, b, di).convert('RGB').resize((N, N), Image.LANCZOS), np.float32) / 255
    Nm = np.asarray(Rg.image(j, b, ni).convert('RGB').resize((N, N), Image.LANCZOS), np.float32) / 255 * 2 - 1
    ao = np.asarray(Image.open(ao_path).convert('L').resize((N, N), Image.LANCZOS), np.float32) / 255
    pos, bones, E = SF.face_maps(j, b, N)
    ok = ~np.isnan(pos[..., 0]); P = pos[ok]
    import cv2
    # the old maps bleed black past their UV islands: refill a border band from the inside
    core = cv2.erode(ok.astype(np.uint8), np.ones((7, 7), np.uint8)).astype(np.float32)
    def bleed(img, m, it=12):
        img = img * m[..., None]
        for _ in range(it):
            num = cv2.boxFilter(img, -1, (3, 3), normalize=False); den = cv2.boxFilter(m, -1, (3, 3), normalize=False)
            fill = (m == 0) & (den > 0)
            img[fill] = num[fill] / den[fill][:, None]; m = np.where(fill, 1, m).astype(np.float32)
        return img
    A = bleed(A, core.copy()); Nm = bleed(Nm, core.copy())
    head = bones['Head']; neck = bones['Neck']
    eye = E.mean(0); y, z = pos[..., 1], pos[..., 2]
    headm = ok & (np.nan_to_num(y, nan=-9) > neck[1] + .03)
    fm = headm & (np.nan_to_num(y, nan=9) < eye[1]) & (np.nan_to_num(y, nan=-9) > eye[1] - .06)
    nose = pos.reshape(-1, 3)[np.argmax(np.where(fm, np.nan_to_num(z, nan=-9), -9))]
    def field(vals):
        out = np.zeros((N, N), np.float32); out[ok] = vals; return out
    # pores: small pits, denser and deeper on the nose and cheeks; fine crossing wrinkles
    print('  noise'); 
    pit = np.clip((Rg.vnoise(P, 1400, 5) - .66) * 3.5, 0, 1) ** 1.5
    pit2 = np.clip((Rg.vnoise(P, 2300, 6) - .66) * 4, 0, 1) ** 1.5
    wr = Rg.fbm(P * np.array([1, 3, 1]), 260, 9, 3)
    blot = Rg.fbm(P, 45, 12, 3)
    face_k = np.clip(SF.gauss(P, nose, .05) * 1.4 + .55, 0, 1.3)
    h = field(-(pit * .9 + pit2 * .5) * face_k + (wr - .5) * .3)
    # crease shadows: tinted, stronger in deep spots (eye corners, nostrils, lips, ears)
    aoc = np.clip(ao, 0, 1) ** 1.6
    A = A * (aoc[..., None] + (1 - aoc[..., None]) * np.array([.62, .42, .38]))
    # tiny colour life: pores slightly darker, blotchy redness
    pitf = field(pit)
    A = A * (1 - .07 * pitf[..., None])
    bl = field(np.clip((blot - .5) * 2.2, -1, 1))[..., None]
    A = A * np.where(bl > 0, 1 + np.array([.05, -.03, -.04]) * bl, 1 + np.array([.02, .02, -.02]) * -bl)
    # normal: add the height gradient to the baked normal (whiteout blend)
    inner = cv2.erode(ok.astype(np.uint8), np.ones((5, 5), np.uint8)).astype(bool)
    gy, gx = np.gradient(h); gx[~inner] = 0; gy[~inner] = 0
    s = 1.1
    nx = Nm[..., 0] - gx * s; ny = Nm[..., 1] + gy * s; nz = Nm[..., 2]
    L = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    Nn = np.stack([nx / L, ny / L, nz / L], -1)
    # roughness (glTF: green channel); shine on T-zone and lips, rough in creases and pores
    Pt = np.nan_to_num(pos, nan=-9.0)
    r = np.full((N, N), .62, np.float32)
    r -= .16 * SF.gauss(Pt, nose, .025)
    r -= .12 * SF.gauss(Pt, np.array([0, eye[1] + .05, eye[2] + .005]), .04)
    r -= .2 * SF.gauss(Pt, nose + np.array([0, -.035, -.012]), .016)
    r += .15 * (1 - aoc) + .08 * pitf
    r = np.clip(r, .25, .9)
    orm = np.stack([np.ones_like(r), r, np.zeros_like(r)], -1)
    # write back: replace diffuse and normal images, add a roughness image
    def enc(arr, q=85):
        bio = io.BytesIO(); Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8)).save(bio, 'WEBP', quality=q, method=6); return bio.getvalue()
    new = {di: enc(A), ni: enc(Nn * .5 + .5, 90)}
    views = j['bufferViews']; iv = views_of(j); data = []
    for k, v in enumerate(views):
        chunk = b[v.get('byteOffset', 0):v.get('byteOffset', 0) + v['byteLength']]
        if k in iv and iv[k] in new: chunk = new[iv[k]]
        data.append(chunk)
    data.append(enc(orm, 85)); views.append({'buffer': 0, 'byteLength': 0})
    j['images'].append({'name': j['images'][di].get('name', 'body') + '_rough', 'mimeType': 'image/webp', 'bufferView': len(views) - 1})
    tex = dict(j['textures'][pbr['baseColorTexture']['index']])
    if 'extensions' in tex: tex = {'sampler': tex.get('sampler', 0), 'extensions': {'EXT_texture_webp': {'source': len(j['images']) - 1}}}
    else: tex['source'] = len(j['images']) - 1
    j['textures'].append(tex)
    pbr['metallicRoughnessTexture'] = {'index': len(j['textures']) - 1}
    pbr['roughnessFactor'] = 1.0; pbr['metallicFactor'] = 0.0
    mat.setdefault('extras', {})['skin_hd'] = 1
    nb = b''
    for k, v in enumerate(views):
        nb += b'\0' * ((4 - len(nb) % 4) % 4); v['byteOffset'] = len(nb); v['byteLength'] = len(data[k]); nb += data[k]
    j['buffers'][0]['byteLength'] = len(nb)
    G.wr(path, j, nb); print('  wrote', path, len(nb) // 1024, 'KB')


if __name__ == '__main__':
    run(sys.argv[1], sys.argv[2], int(sys.argv[3]) if len(sys.argv) > 3 else 2048)
