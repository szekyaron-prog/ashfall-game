"""Procedural skin for the human bodies (the video's method: layered colour variation, freckles,
veins, stubble and dirt, worked out per point in 3D and baked into the texture), made dark and
dirty for the game.  Replaces the old painted albedo; the old texture is kept only as a faint
guide for where the lips are.  Run before skin_hd.py:  python3 skin_proc.py Body.glb Male|Female"""
import sys, io
import numpy as np
from PIL import Image
sys.path.insert(0, __file__.rsplit('/', 1)[0])
import glbfix as G
import ragged as Rg
import skin_face as SF


def landmarks(pos, ok, bones, E):
    y, z = np.nan_to_num(pos[..., 1], nan=-9), np.nan_to_num(pos[..., 2], nan=-9)
    eye = E.mean(0); ex = np.abs(E[:, 0]).max() * 0.62
    fm = ok & (y < eye[1] - .01) & (y > eye[1] - .07) & (np.abs(np.nan_to_num(pos[..., 0])) < .02)
    nose = pos.reshape(-1, 3)[np.argmax(np.where(fm, z, -9))]
    return eye, ex, nose


def run(path, sex, N=2048, seed=4):
    male = sex.lower().startswith('m')
    j, b = G.rd(path)
    mat = [m for m in j['materials'] if 'body' in m['name'].lower() or 'skin' in m['name'].lower()][0]
    di = Rg.tex_image_index(j, mat['pbrMetallicRoughness']['baseColorTexture']['index'])
    old = np.asarray(Rg.image(j, b, di).convert('RGB').resize((N, N), Image.LANCZOS), np.float32) / 255
    pos, bones, E = SF.face_maps(j, b, N)
    ok = ~np.isnan(pos[..., 0]); P = pos[ok]
    eye, ex, nose = landmarks(pos, ok, bones, E)
    neck = bones['Neck']
    g = lambda c, r: SF.gauss(P, np.asarray(c, float), r)
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    head = np.clip((y - neck[1] + .02) / .04, 0, 1)
    # lips: the old paint is redder there; refine the mouth centre from it
    mguess = nose + np.array([0, -.032, -.012])
    o = old[ok]; red = o[:, 0] / np.maximum(o[:, 1], 1e-3)
    near = g(mguess, .03) > .3
    thr = np.percentile(red[near], 80)
    lipm = (red > thr) & near
    mouth = P[lipm].mean(0) if lipm.sum() > 50 else mguess
    mw = np.percentile(np.abs(P[lipm, 0] - mouth[0]), 97) if lipm.sum() > 50 else .024
    dxl = (x - mouth[0]) / (mw * 1.05); dyl = (y - mouth[1]) / .0115
    lips = np.clip((1.0 - np.sqrt(dxl ** 2 + dyl ** 2 * (1 + 1.5 * dxl ** 2))) * 4, 0, 1) * (z > mouth[2] - .02)
    # base tone: weathered, little sun, unwashed
    base = np.array([.66, .50, .41]) if male else np.array([.70, .54, .45])
    c = np.tile(base, (len(P), 1))
    def mul(k, col):
        nonlocal c
        c = c * (1 + (np.array(col) - 1) * k[:, None])
    f1 = Rg.fbm(P, 9, seed, 3); f2 = Rg.fbm(P, 38, seed + 3, 3); f3 = Rg.fbm(P, 140, seed + 7, 2)
    mul(np.clip((f1 - .5) * 2.4, 0, 1), [1.07, .95, .92]); mul(np.clip((.5 - f1) * 2.4, 0, 1), [.95, .97, .92])
    mul(np.clip((f2 - .5) * 3, -1, 1) * .5 + .5, [1.0, .965, .955])
    c *= (0.95 + 0.1 * f3)[:, None]
    # warm, blood-close zones: cheeks, nose, ears, chin, knuckles
    for sx in (-1, 1):
        mul(g([sx * (ex + .016), eye[1] - .03, eye[2] - .01], .026), [1.10, .9, .88])
        mul(g([sx * (np.nanmax(np.abs(x[head > .5])) - .005), eye[1] - .01, eye[2] - .085], .03), [1.12, .88, .86])
        # eye sockets: thin, bruised, tired
        mul(g([sx * ex, eye[1] - .012, eye[2] + .004], .012), [.80, .74, .80])
        mul(g([sx * ex, eye[1] + .008, eye[2] + .002], .012), [.88, .83, .86])
    mul(g(nose, .018), [1.12, .9, .88]); mul(g(nose + np.array([0, -.075, -.005]), .02), [1.05, .95, .93])
    hands = (np.abs(x) > .3).astype(float)
    mul(hands * np.clip((f2 - .45) * 3, 0, 1), [1.08, .92, .9])
    # lips: dry, darker, slightly purple, with cracks
    crack = np.clip((Rg.vnoise(P * np.array([6, 1, 6]), 900, seed + 11) - .7) * 4, 0, 1)
    lipc = (np.array([.60, .38, .37]) if male else np.array([.62, .42, .40])) * (1 - .25 * crack[:, None])
    c = c * (1 - lips[:, None]) + lipc * lips[:, None] * (0.9 + 0.2 * f2[:, None])
    # inside of the mouth (the lips stay a little parted): dark, so the gap reads as a shadow
    inner = g(mouth, .03) * np.clip((mouth[2] - .004 - z) / .004, 0, 1) * (np.abs(y - mouth[1]) < .02)
    c = c * (1 - inner[:, None]) + np.array([.10, .045, .04]) * inner[:, None]
    # stubble and beard shadow (men): blue-grey cast and dark dots below the cheekbones
    if male:
        jaw = np.clip((eye[1] - .045 - y) / .02, 0, 1) * np.clip((y - (neck[1] + .005)) / .03, 0, 1)
        side = np.clip((np.abs(x) - (np.nanmax(np.abs(x[head > .5])) - .03)) / -.02, 0, 1)
        beard = jaw * side * np.clip((z - (eye[2] - .11)) / .02, 0, 1) * (1 - lips * 1.0)
        mous = g(nose + np.array([0, -.022, -.004]), .02) * (1 - lips)
        beard = np.clip(np.maximum(beard, mous), 0, 1)
        dots = np.clip((Rg.vnoise(P, 2600, seed + 13) - .55) * 5, 0, 1)
        mul(beard * .8, [.80, .80, .84]); mul(beard * dots, [.55, .52, .52])
    # freckles, moles, broken veins
    fr = np.clip((Rg.vnoise(P, 520, seed + 17) - .78) * 7, 0, 1) * np.clip((f1 - .4) * 3, 0, 1)
    mul(fr * .7, [.80, .70, .64])
    mole = np.clip((Rg.vnoise(P, 260, seed + 19) - .965) * 40, 0, 1)
    mul(mole, [.55, .42, .38])
    vein = np.clip(1 - np.abs(Rg.fbm(P * np.array([1, 2.5, 1]), 70, seed + 23, 3) - .5) * 40, 0, 1) * (g(eye + np.array([0, .06, 0]), .05) * .5 + hands)
    mul(vein * .5, [.9, .92, 1.04])
    # dirt: soot and mud, more on hands, hairline and down the sides of the face
    dirt = np.clip((Rg.fbm(P, 16, seed + 29, 4) - .48) * 2.2, 0, 1)
    dirt *= (0.5 + 0.8 * hands + 0.5 * np.clip((y - eye[1] - .05) / .03, 0, 1) + 0.4 * np.clip((np.abs(x) - .05) / .03, 0, 1))
    c = c * (1 - .35 * dirt[:, None]) + np.array([.24, .19, .15]) * .35 * dirt[:, None]
    smear = np.clip((Rg.fbm(P * np.array([3, 1, 3]), 25, seed + 31, 3) - .62) * 4, 0, 1)
    c = c * (1 - .3 * smear[:, None]) + np.array([.16, .13, .11]) * .3 * smear[:, None]
    # eyebrows: keep the old painted brows (the brow cards alone are too thin)
    brow = np.zeros(len(P))
    for sx in (-1, 1):
        brow = np.maximum(brow, SF.gauss(P * np.array([1, 2.2, 1]), np.array([sx * ex, eye[1] + .02, eye[2] + .006]) * np.array([1, 2.2, 1]), .03))
    dark = np.clip((np.median(o.mean(1)) - o.mean(1)) * 5, 0, 1) * np.clip((brow - .2) * 2, 0, 1)
    c = c * (1 - dark[:, None]) + o * .8 * dark[:, None]
    # a little of the old texture's detail (painted creases) on top
    lo = o.mean(1); c = c * (1 + np.clip((lo - np.median(lo)) * .35, -.15, .15))[:, None]
    out = old.copy(); out[ok] = np.clip(c, 0, 1)
    # bleed out of the UV islands so mips don't pull in the old paint at the seams
    import cv2
    m = ok.astype(np.float32)
    for _ in range(10):
        num = cv2.boxFilter(out * m[..., None], -1, (3, 3), normalize=False); den = cv2.boxFilter(m, -1, (3, 3), normalize=False)
        fill = (m == 0) & (den > 0); out[fill] = num[fill] / den[fill][:, None]; m = np.where(fill, 1, m).astype(np.float32)
    bio = io.BytesIO(); Image.fromarray((out * 255).astype(np.uint8)).save(bio, 'WEBP', quality=88, method=6)
    # put it in place of the old diffuse
    views = j['bufferViews']; iv = {im['bufferView']: k for k, im in enumerate(j['images'])}; data = []
    for k, v in enumerate(views):
        ch = b[v.get('byteOffset', 0):v.get('byteOffset', 0) + v['byteLength']]
        if k in iv and iv[k] == di: ch = bio.getvalue()
        data.append(ch)
    nb = b''
    for k, v in enumerate(views):
        nb += b'\0' * ((4 - len(nb) % 4) % 4); v['byteOffset'] = len(nb); v['byteLength'] = len(data[k]); nb += data[k]
    j['buffers'][0]['byteLength'] = len(nb); G.wr(path, j, nb)
    print('  procedural skin: lips %d texels, mouth %s' % (lipm.sum(), np.round(mouth, 3)))


if __name__ == '__main__':
    run(sys.argv[1], sys.argv[2])
