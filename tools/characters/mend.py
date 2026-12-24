"""Last step of the outfit chain: what the generated outfits got wrong and no reshaping can cure.
  skin:   bare arms painted on the outfit become real skin (the body's own material and tint, see hero_model.gd)
  repaint: the torn, unpainted back of the bard's coat
  cowl:   a wool shoulder cowl over the ragged necklines, fitted over each outfit
Run: python3 mend.py mh_folder characters_folder"""
import io, sys
import cv2
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, gaussian_filter1d, maximum_filter
from scipy.spatial import cKDTree
sys.path.insert(0, __file__.rsplit('/', 1)[0])
import refbody as RB, skinned as K

SKIN_MAT = {'name': 'Bare_skin', 'pbrMetallicRoughness': {'baseColorFactor': [.8, .62, .5, 1], 'metallicFactor': 0, 'roughnessFactor': .6}}
BARE = [('Seraph', 'Male'), ('Druid', 'Male'), ('Guardian', 'Male'), ('Ranger', 'Male'), ('Druid', 'Female'), ('Seraph', 'Female'), ('Bard', 'Female')]
# sRGB wool colour, how far the cowl reaches down (m)
COWL = {'Bard': ((58, 40, 34), .165), 'Guardian': ((52, 51, 52), .125), 'Ranger': ((58, 54, 38), .15), 'Rogue': ((38, 36, 36), .165),
        'Seraph': ((98, 88, 74), .165), 'Warrior': ((66, 52, 40), .125), 'Wizard': ((42, 47, 54), .17)}
LOW_BACK = {('Guardian', 'Female'): .75, ('Rogue', 'Female'): .4, ('Seraph', 'Female'): .4, ('Warrior', 'Female'): .7, ('Wizard', 'Female'): .4}
wsum = lambda p, f: p['W'][:, [i for i, n in enumerate(p['names']) if f(n)]].sum(1)
sm = lambda x: np.clip(x, 0, 1) ** 2 * (3 - 2 * np.clip(x, 0, 1))


def base_image(p):
    n = p['mat']['pbrMetallicRoughness']['baseColorTexture']['image']
    return n, np.array(Image.open(io.BytesIO(p['imgs'][n][1])).convert('RGB'))


def tri_colour(p, im):
    uv = p['UV'][p['T']]; h, w = im.shape[:2]; c = np.zeros((len(uv), 3))
    B = np.array([[1, 1, 1], [4, 1, 1], [1, 4, 1], [1, 1, 4]], float); B /= B.sum(1, keepdims=True)
    for b in B:
        q = (uv * b[None, :, None]).sum(1) % 1; c += im[np.minimum((q[:, 1] * h).astype(int), h - 1), np.minimum((q[:, 0] * w).astype(int), w - 1)]
    return c / len(B)


def split_skin(p, M, F, VT, FT, bright=False, fur=False):
    """Painted bare arms out of an outfit part: (cloth, skin or None). The skin gets the body's UVs, triangle by triangle."""
    _, im = base_image(p); hsv = cv2.cvtColor((tri_colour(p, im)[None]).astype(np.uint8), cv2.COLOR_RGB2HSV)[0].astype(float)
    arm = wsum(p, lambda n: n.endswith('Arm'))[p['T']].mean(1); T = p['T']; c = p['V'][T].mean(1)
    like = (((hsv[:, 0] < 19) | (hsv[:, 0] > 168)) & (hsv[:, 1] > (38 if fur else 50)) & (hsv[:, 1] < 225) & (hsv[:, 2] > (100 if bright else 135))).astype(float)
    tree = cKDTree(c); _, nb = tree.query(c, 14)
    for _ in range(3): like = like[nb].mean(1)
    pick = (like > (.3 if bright or fur else .5)) & (arm > (.2 if bright else .35))
    if fur:   # fur over the shoulders is not skin, the open chest is
        top = M[F[:, 0]][:, 1].max() * .80; ax = np.abs(c[:, 0]); pick &= ax > .27 * top / 1.44; pick &= c[:, 1] < top - .10
        chest = (like > .3) & (arm < .1) & (ax < .10) & (c[:, 2] > .02) & (c[:, 1] > top - .28); pick |= chest
    if pick.sum() < 60: return p, None
    cloth, skin = K.keep(p, ~pick), K.keep(p, pick)
    V = skin['V'][skin['T']].reshape(-1, 3); n = skin['N'][skin['T']].reshape(-1, 3); W = skin['W'][skin['T']].reshape(len(V), -1)
    q = np.r_[F[:, [0, 1, 2]], F[:, [0, 2, 3]]]; qt = np.r_[FT[:, [0, 1, 2]], FT[:, [0, 2, 3]]]; fc = M[q].mean(1)
    _, f = cKDTree(fc).query(V.reshape(-1, 3, 3).mean(1)); a, b, d = (M[q[f, i]] for i in range(3))
    e1, e2 = b - a, d - a; r = V.reshape(-1, 3, 3) - a[:, None]
    g11, g12, g22 = (e1 * e1).sum(1), (e1 * e2).sum(1), (e2 * e2).sum(1); det = g11 * g22 - g12 ** 2
    d1, d2 = (r * e1[:, None]).sum(2), (r * e2[:, None]).sum(2)
    u = (g22[:, None] * d1 - g12[:, None] * d2) / det[:, None]; v = (g11[:, None] * d2 - g12[:, None] * d1) / det[:, None]
    t = VT[qt[f]]; uv = (t[:, None, 0] + u[..., None] * (t[:, None, 1] - t[:, None, 0]) + v[..., None] * (t[:, None, 2] - t[:, None, 0])).reshape(-1, 2)
    uv[:, 1] = 1 - uv[:, 1]
    return cloth, dict(V=V, N=n, UV=uv, W=W, names=p['names'], T=np.arange(len(V)).reshape(-1, 3), mat=SKIN_MAT, imgs={})


def repaint_back(p, lo, hi):
    """Texels on the back of a red coat that are not red take the colour around them."""
    name, im = base_image(p); h, w = im.shape[:2]; T = p['T']; c = p['V'][T].mean(1); nz = p['N'][T].mean(1)[:, 2]
    sel = (nz < -.1) & (c[:, 1] > lo) & (c[:, 1] < hi) & (wsum(p, lambda n: 'Arm' in n)[T].mean(1) < .3)
    m = np.zeros((h, w), np.uint8)
    for t in (p['UV'][T[sel]] % 1) * [w, h]: cv2.fillConvexPoly(m, np.round(t).astype(np.int32), 1)
    f = im.astype(int); bad = (m > 0) & ~((f[..., 0] > 55) & (f[..., 0] > 1.9 * f[..., 1]))
    bad = cv2.dilate(bad.astype(np.uint8), np.ones((5, 5), np.uint8)) & m
    good = (m > 0) & (bad == 0); fill = np.zeros_like(im, float); ww = gaussian_filter(good.astype(float), 25) + 1e-6
    for k in range(3): fill[..., k] = gaussian_filter(im[..., k] * good.astype(float), 25) / ww
    grain = gaussian_filter(np.random.default_rng(1).normal(size=(h, w)), 1.2); grain = 1 + .09 * grain / grain.std()
    a = gaussian_filter(bad.astype(float), 1.0)[..., None] * (bad[..., None] > 0); out = im * (1 - a) + np.clip(fill * grain[..., None], 0, 255) * a
    buf = io.BytesIO(); Image.fromarray(out.astype(np.uint8)).save(buf, 'WEBP', quality=90)
    p['imgs'] = dict(p['imgs']); p['imgs'][name] = ('image/webp', buf.getvalue()); print('  repainted', int(bad.sum()), 'texels')


def calm_orange(p):
    """What is left of the painted arms at the sleeve edges: sunburnt orange down to skin in shadow."""
    name, im = base_image(p); h = cv2.cvtColor(im, cv2.COLOR_RGB2HSV).astype(float); m = gaussian_filter(((h[..., 0] < 22) & (h[..., 1] > 120) & (h[..., 2] > 110)).astype(float), 1)
    h[..., 1] *= 1 - .45 * m; h[..., 2] *= 1 - .12 * m; b = io.BytesIO(); Image.fromarray(cv2.cvtColor(h.astype(np.uint8), cv2.COLOR_HSV2RGB)).save(b, 'WEBP', quality=90)
    p['imgs'] = dict(p['imgs']); p['imgs'][name] = ('image/webp', b.getvalue())


def wool(rgb, seed, stains=.20, size=512):
    """Coarse, dirty wool that tiles: colour and normal map."""
    r = np.random.default_rng(seed); y, x = np.mgrid[:size, :size]
    def cloud(s):
        g = gaussian_filter(r.normal(size=(size, size)), s, mode='wrap'); return g / g.std()
    wob = cloud(20) * 1.2
    weave = np.sin((x + y + wob) * 2 * np.pi * 64 / size) * .5 + np.sin((x - y + wob) * 2 * np.pi * 64 / size) * .5
    h = weave * .5 + cloud(1.0) * .5 + cloud(4) * .25
    shade = 1 + .10 * weave + .07 * cloud(1.0) + .07 * cloud(14) - stains * sm((cloud(30) - .5) / 1.2)
    col = np.clip(np.array(rgb)[None, None] * shade[..., None] * (1 + np.array([.02, 0, -.03]) * cloud(24)[..., None]), 0, 255).astype(np.uint8)
    gx, gy = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * .55, (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * .55
    n = np.stack([-gx, gy, np.ones_like(h)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True)
    out = []
    for a in (col, ((n * .5 + .5) * 255).astype(np.uint8)):
        b = io.BytesIO(); Image.fromarray(a).save(b, 'WEBP', quality=88); out.append(('image/webp', b.getvalue()))
    return out


def cowl(prims, rig, M, F, W, names, cls, seed, back=.10):
    rgb, reach = COWL[cls]; neck = rig['Neck']; C = np.array([0, neck[1] - .11, neck[2] + .01]); nt, nf = 72, 60
    ph = np.radians(np.linspace(8, 125, nf)); th = np.arange(nt) / nt * 2 * np.pi
    def polar(P):
        d = P - C; r = np.linalg.norm(d, axis=1); return np.arctan2(d[:, 0], d[:, 2]) % (2 * np.pi), np.arccos(np.clip(d[:, 1] / np.maximum(r, 1e-9), -1, 1)), r
    def cloud(V, T, ok):
        T = T[ok]; g = np.array([[a, b, 7 - a - b] for a in range(8) for b in range(8 - a)]) / 7; return np.einsum('gk,tkc->tgc', g, V[T]).reshape(-1, 3)
    def field(P):
        t, f, r = polar(P); R = np.zeros((nt, nf)); i = np.round(t / (2 * np.pi) * nt).astype(int) % nt; j = np.round((f - ph[0]) / (ph[1] - ph[0])).astype(int); k = (j >= 0) & (j < nf)
        np.maximum.at(R, (i[k], j[k]), r[k]); return R
    def patch(R):   # empty cells take their neighbours
        for _ in range(60):
            e = R <= 0
            if not e.any(): break
            up = np.stack([np.roll(R, 1, 0), np.roll(R, -1, 0), np.c_[R[:, 1:], R[:, -1:]], np.c_[R[:, :1], R[:, :-1]]]); n = (up > 0).sum(0); R = np.where(e & (n > 0), up.sum(0) / np.maximum(n, 1), R)
        return R
    T4 = np.r_[F[:, [0, 1, 2]], F[:, [0, 2, 3]]]; mc = M[T4].mean(1)
    body = patch(field(cloud(M, T4, (mc[:, 1] < neck[1] + .05) & (np.abs(mc[:, 0]) < rig['LeftArm'][0] + .05) & (mc[:, 1] > neck[1] - .4))))
    top = np.zeros((nt, nf))
    for p in prims:
        c = p['V'][p['T']].mean(1); top = np.maximum(top, field(cloud(p['V'], p['T'], (np.abs(c[:, 0]) < rig['LeftArm'][0] + .06) & (c[:, 1] > neck[1] - .4) & (np.linalg.norm(c - C, axis=1) < .36))))
    R = np.maximum(body + .006, np.minimum(top, body + .055)); R = maximum_filter(R, (3, 3), mode=('wrap', 'nearest')); R = gaussian_filter(R, (2.2, 1.6), mode=('wrap', 'nearest'))
    R = np.maximum(R, gaussian_filter(maximum_filter(body, (5, 5), mode=('wrap', 'nearest')), 1, mode=('wrap', 'nearest')) + np.interp(ph, np.radians([25, 48]), [.018, .004])) + .008
    # from a ring round the neck, down over the shoulders, `reach` along the cloth
    D = lambda t, f: np.stack(np.broadcast_arrays(np.sin(f) * np.sin(t), np.cos(f), np.sin(f) * np.cos(t)), -1)
    line = C + D(th[:, None], ph[None]) * R[..., None]; rng = np.random.default_rng(seed); rows = 26
    start = gaussian_filter1d(np.array([ph[np.argmax(l[:, 1] < neck[1] + .040 - .022 * max(0, np.cos(t)))] for l, t in zip(line, th)]), 2, mode='wrap')
    noise = lambda s: (lambda g: g / g.std())(gaussian_filter1d(rng.normal(size=nt), s, mode='wrap'))
    L = reach * (1 + .22 * np.sin(th) ** 2 + back * np.maximum(0, -np.cos(th)) ** 2) + .008 * noise(3) + .0035 * noise(.7)
    P = np.zeros((nt, rows, 3)); A = np.zeros((nt, rows)); wob = noise(5); wob2 = noise(4)
    for i in range(nt):
        f = np.linspace(start[i], ph[-1], 200); r = np.interp(f, ph, R[i]); q = C + D(th[i], f) * r[:, None]
        s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]; a = np.linspace(0, L[i], rows); u = a / L[i]
        g = np.stack([np.interp(a, s, q[:, k]) for k in range(3)], 1); out = g - C; out /= np.linalg.norm(out, axis=1, keepdims=True)
        rings = .005 * (1 + np.sin(a / .036 * 2 * np.pi + .9 * wob[i] + 1.3 * np.cos(th[i]))) * (1 - sm((u - .35) / .5)) * sm(u / .08)
        flute = .006 * (np.sin(th[i] * 9 + 1.1 * wob2[i]) + .4 * np.sin(th[i] * 17 + wob[i])) * sm((u - .3) / .7)
        P[i] = g + out * (rings + flute + .004 * u)[:, None]; A[i] = a
    # a rolled edge at the neck, and the hem turned under
    head = P[:, 0]; axis = np.array([0, neck[1], neck[2] + .012]); inw = axis - head; inw[:, 1] = 0; inw /= np.linalg.norm(inw, axis=1, keepdims=True); up = np.array([0, 1., 0])
    roll = np.stack([head + inw * .016 - up * .045, head + inw * .013 - up * .008, head + inw * .010 + up * .006, head + inw * .004 + up * .009], 1)
    hem = P[:, -1:] - (P[:, -1:] - C) / np.linalg.norm(P[:, -1:] - C, axis=2, keepdims=True) * .010
    G = np.concatenate([roll, P, hem], 1); A = np.concatenate([np.tile([-.08, -.03, -.015, -.007], (nt, 1)), A, A[:, -1:] + .01], 1)
    G = np.concatenate([G, G[:1]]); A = np.concatenate([A, A[:1]]); n1, n2 = G.shape[:2]
    UV = np.stack([np.repeat(np.arange(n1) / nt * 5, n2), A.ravel() / .24], 1); idx = np.arange(n1 * n2).reshape(n1, n2)
    a, b, c, d = idx[:-1, :-1].ravel(), idx[1:, :-1].ravel(), idx[1:, 1:].ravel(), idx[:-1, 1:].ravel(); T = np.r_[np.c_[a, c, b], np.c_[a, d, c]]
    V = G.reshape(-1, 3); N = K.normals(V, T)
    if ((V - C) * N).sum() < 0: T = T[:, ::-1]; N = -N
    dist, k = cKDTree(M[np.unique(F)]).query(V, 24); ids = np.unique(F)[k]; w = np.exp(-(dist / .05) ** 2) + 1e-9; WW = (W[ids] * w[..., None]).sum(1) / w.sum(1, keepdims=True)
    WW[:, [i for i, n in enumerate(names) if n == 'Head' or 'Hand' in n or 'ForeArm' in n]] = 0; WW[:, names.index('Neck')] = WW[:, names.index('Neck')] * .7 + 1e-4; WW /= WW.sum(1, keepdims=True)
    # whatever pokes through is tucked under
    ft = np.r_[start, start[:1]]; endf = np.array([np.arccos(np.clip((P[i, -1] - C)[1] / np.linalg.norm(P[i, -1] - C), -1, 1)) for i in range(nt)]); endf = np.r_[endf, endf[:1]]; tt = np.r_[th, 2 * np.pi]
    from scipy.interpolate import RegularGridInterpolator as RGI
    Rw = np.concatenate([R, R[:1]]); look = RGI((tt, ph), Rw, bounds_error=False, fill_value=None)
    for p in prims:
        t, f, r = polar(p['V']); f0 = np.interp(t, tt, ft); f1 = np.interp(t, tt, endf); arm = wsum(p, lambda n: 'ForeArm' in n or 'Hand' in n)
        near = (f < f1 - np.radians(3)) & (arm < .2) & (r < .45); f2 = np.maximum(f, f0 + np.radians(4)); lim = look(np.c_[t, np.clip(f2, ph[0], ph[-1])]) - .016
        poke = near & ((r > lim) | (f < f0)); p['V'] = p['V'].copy(); r2 = np.minimum(r, lim); p['V'][poke] = C + D(t[poke], f2[poke]) * r2[poke][:, None]; p['N'] = np.where(poke[:, None], K.normals(p['V'], p['T']), p['N'])
    col, nor = wool(rgb, seed); nm = f'wool_{cls.lower()}'
    mat = {'name': 'Cowl_wool', 'doubleSided': True, 'normalTexture': {'image': nm + '_n'}, 'pbrMetallicRoughness': {'baseColorTexture': {'image': nm}, 'metallicFactor': 0, 'roughnessFactor': .95}}
    return dict(V=V, N=N, UV=UV, W=WW, names=names, T=T, mat=mat, imgs={nm: col, nm + '_n': nor})


def coat_tail(p, rig, rgb, y0, y1, seed=3):
    """A whole back for a coat skirt that came out torn: a hanging panel just outside it, tucked in at the sides."""
    hip = rig['Hips']; n1, n2 = 48, 22; th = np.linspace(np.radians(80), np.radians(280), n1); ys = np.linspace(y0, y1, n2)
    c = p['V'][p['T']].mean(1); T = p['T'][(wsum(p, lambda n: 'Arm' in n or 'Hand' in n)[p['T']].mean(1) < .1) & (c[:, 1] < y0 + .03) & (c[:, 1] > y1 - .03)]
    g = np.array([[a, b, 7 - a - b] for a in range(8) for b in range(8 - a)]) / 7; Q = np.einsum('gk,tkc->tgc', g, p['V'][T]).reshape(-1, 3)
    d = Q[:, [0, 2]] - [0, hip[2]]; t = np.arctan2(d[:, 0], d[:, 1]) % (2 * np.pi); r = np.linalg.norm(d, axis=1)
    i = np.round((t - th[0]) / (th[-1] - th[0]) * (n1 - 1)).astype(int); j = np.round((Q[:, 1] - y0) / (y1 - y0) * (n2 - 1)).astype(int); k = (i >= 0) & (i < n1) & (j >= 0) & (j < n2)
    R = np.zeros((n1, n2)); np.maximum.at(R, (i[k], j[k]), r[k]); med = np.median(R[R > 0]); R[R <= 0] = med
    R = gaussian_filter(maximum_filter(R, 5), (3, 2.5)) + .012
    s = np.linspace(0, 1, n2)[None]; R += .010 * s * np.sin(th * 13 + .8)[:, None] + .004 * s ** 2
    R -= .06 * (sm((np.radians(100) - th) / .35) + sm((th - np.radians(260)) / .35))[:, None]; R[:, 0] -= .02; R[:, 1] -= .004
    rng = np.random.default_rng(seed); hemn = gaussian_filter1d(rng.normal(size=n1), .8); Y = ys[None] + hemn[:, None] * .012 * s ** 6
    V = np.stack([R * np.sin(th)[:, None], Y, hip[2] + R * np.cos(th)[:, None]], -1).reshape(-1, 3); idx = np.arange(n1 * n2).reshape(n1, n2)
    a, b, cc, dd = idx[:-1, :-1].ravel(), idx[1:, :-1].ravel(), idx[1:, 1:].ravel(), idx[:-1, 1:].ravel(); T = np.r_[np.c_[a, cc, b], np.c_[a, dd, cc]]
    N = K.normals(V, T)
    if ((V - hip) * N).sum() < 0: T = T[:, ::-1]; N = -N
    _, k = cKDTree(p['V']).query(V, 12); W = p['W'][k].mean(1); W[:, [i for i, n in enumerate(p['names']) if 'Arm' in n or 'Hand' in n]] = 0; W /= W.sum(1, keepdims=True)
    UV = np.stack([np.repeat(np.linspace(0, 3, n1), n2), np.tile(np.linspace(0, abs(y0 - y1) / .24, n2), n1)], 1); col, nor = wool(rgb, seed, .05)
    mat = {'name': 'Coat_tail', 'doubleSided': True, 'normalTexture': {'image': 'tail_n'}, 'pbrMetallicRoughness': {'baseColorTexture': {'image': 'tail'}, 'metallicFactor': 0, 'roughnessFactor': .85}}
    return dict(V=V, N=N, UV=UV, W=W, names=p['names'], T=T, mat=mat, imgs={'tail': col, 'tail_n': nor})


if __name__ == '__main__':
    import json
    mh, ch = sys.argv[1:3]; ws = json.load(open(mh + '/weights.mixamo.json'))['weights']; names = [n.split(':')[-1] for n in ws]
    for sex in ('Male', 'Female'):
        body = f'{ch}/Body_Human_{sex}.glb'; rig = RB.rig_joints(body); M, F, VT, FT, _ = RB.build(mh, sex, rig)
        W = np.zeros((len(M), len(names)))
        for i, n in enumerate(ws): a = np.array(ws[n]); W[a[:, 0].astype(int), i] = a[:, 1]
        for cls in ('Bard', 'Druid', 'Guardian', 'Ranger', 'Rogue', 'Seraph', 'Warrior', 'Wizard'):
            path = f'{ch}/Outfit_{cls}_{sex}.glb'; prims = K.parts(path); print(cls, sex)
            if (cls, sex) == ('Bard', 'Male'): repaint_back(prims[0], .72, 1.30)
            extra = [coat_tail(prims[0], rig, (62, 13, 19), 1.17, .76)] if (cls, sex) == ('Bard', 'Male') else []
            if (cls, sex) in BARE:
                for i, p in enumerate(prims):
                    prims[i], s = split_skin(p, M, F, VT, FT, (cls, sex) == ('Seraph', 'Male'), cls == 'Druid')
                    if s: extra.append(s); print('  bare skin', len(s['T']), 'tris')
            if (cls, sex) == ('Seraph', 'Male'): calm_orange(prims[0])
            if cls in COWL: extra.append(cowl(prims, rig, M, F, W, names, cls, 7, LOW_BACK.get((cls, sex), .10)))
            K.write(path, body, prims + extra, f'Outfit_{cls}_{sex}')
