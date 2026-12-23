"""Face pass on a body skin texture, placed in 3D through the mesh UVs: paints out the painted
scalp hair and the black nostril blobs, shades a shaved scalp, warms nose, cheeks and ears,
darkens under the eyes.  Used by skin_grit.py before the weathering pass."""
import sys
import numpy as np
sys.path.insert(0, __file__.rsplit('/', 1)[0])
from fit_outfit import skinned_rest, acc
import ragged as Rg


def face_maps(j, b, n):
    prim = j['meshes'][0]['primitives'][0]
    UV = acc(j, b, prim['attributes']['TEXCOORD_0'])[0].astype(np.float64)
    T = acc(j, b, prim['indices'])[0].reshape(-1, 3)
    P, bones = skinned_rest(j, b)
    Rg.N = n
    pos = Rg.rasterize(P, UV, T)
    eye_mi = [i for i, m in enumerate(j['meshes']) if m['name'].lower().startswith('low-poly') or 'eye' == m['name'].lower()[:3] and 'brow' not in m['name'].lower() and 'lash' not in m['name'].lower()]
    E, _ = skinned_rest(j, b, eye_mi[0]) if eye_mi else (None, None)
    return pos, bones, E


def gauss(pos, c, r):
    d = np.linalg.norm(pos - c, axis=-1)
    return np.nan_to_num(np.exp(-(d / r) ** 2))


def face(a, pos, bones, E, male):
    """a: float image (h,w,3) 0..1, modified copy returned."""
    import cv2
    h, w, _ = a.shape
    ok = ~np.isnan(pos[..., 0])
    neck = bones['Neck']; head = bones['Head']
    eye = E.mean(0) if E is not None else head + np.array([0, .07, .08])
    ew = np.abs(E[:, 0]).max() * .55 if E is not None else .032
    y, z, x = (np.nan_to_num(pos[..., i], nan=-9.0) for i in (1, 2, 0))
    headm = ok & (y > neck[1] + .03)
    lum = a @ np.array([.3, .59, .11])
    skin_med = np.median(lum[headm & (z > eye[2] - .02) & (np.abs(y - eye[1] + .03) < .02)])
    # front of the face: nose tip = most forward head point near/below eye level
    fm = headm & (y < eye[1]) & (y > eye[1] - .06)
    zi = np.argmax(np.where(fm, z, -9)); nose = pos.reshape(-1, 3)[zi]
    fix = np.zeros((h, w), bool)
    if male:
        scalp = headm & ((y > eye[1] + .045) | ((z < eye[2] - .06) & (y > eye[1] - .045)))
        fix |= scalp & (lum < skin_med * .9)
    nostril = (gauss(pos, nose + np.array([0, -.012, -.008]), .028) > .25) & (lum < skin_med * .72)
    fix |= nostril
    m8 = cv2.dilate(fix.astype(np.uint8) * 255, np.ones((5, 5), np.uint8))
    img = (np.clip(a, 0, 1) * 255).astype(np.uint8)
    a = cv2.inpaint(img, m8, 9, cv2.INPAINT_TELEA).astype(np.float32) / 255
    print('  face: repainted %.1f%% of the texture' % (fix.mean() * 100))
    if male:
        # even out what the inpaint left, then a shaved, slightly blue-grey scalp
        sz = np.clip(((y - (eye[1] + .045)) / .02), 0, 1) * headm
        sz = np.maximum(sz, np.clip(((eye[2] - .06) - z) / .02, 0, 1) * headm * np.clip((y - (eye[1] - .045)) / .015, 0, 1))
        sz = cv2.GaussianBlur(sz.astype(np.float32), (0, 0), 3)
        blur = cv2.GaussianBlur(a, (0, 0), 14)
        a = a * (1 - sz[..., None]) + blur * sz[..., None]
        a = a * (1 - sz[..., None] * (1 - np.array([.86, .84, .84])))
    # colour zones
    def tint(mask, col, k=1.0):
        nonlocal a
        a = a * (1 + (np.array(col) - 1) * (mask * k)[..., None])
    tint(gauss(pos, nose, .022), [1.10, .93, .90])
    for sx in (-1, 1):
        tint(gauss(pos, np.array([sx * (ew + .012), eye[1] - .03, eye[2] - .005]), .028), [1.07, .95, .93])
        tint(gauss(pos, np.array([sx * ew * .95, eye[1] - .014, eye[2] + .002]), .011), [.88, .85, .90])
        ear = np.array([sx * (np.nanmax(np.where(headm, np.abs(x), 0))), eye[1] - .01, eye[2] - .08])
        tint(gauss(pos, ear, .03), [1.09, .91, .88])
    return np.clip(a, 0, 1)
