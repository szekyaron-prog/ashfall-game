"""The pack's two outfits as wardrobe pieces, and their painted cloth turned into worn, dirty, woven
cloth and leather. Wear_{Kind}_{Sex}.glb holds the pieces; T_{Kind}_*.webp the shared textures."""
import sys
import numpy as np
from PIL import Image
from scipy import ndimage
from gltf import Gltf
from rig import rest_of
import mesh as M
from uvmap import raster, spread
from noise3 import fbm, cells
from numba import njit, prange
from body import find, load, cut, OUT

LEG = "Legacy"


def outfit(sex, kind):
    g = Gltf(find("%s_%s.gltf" % (sex, kind), LEG))
    out = []
    for d in g.meshes():
        if "Regular" in d["mat"]["name"]:
            continue
        nm = d["name"].split(kind + "_")[1].split(".")
        d["piece"] = {"Body_Belt_1": "Belt", "Body_Belt_2": "Belt2", "Feet_Boots": "Feet", "Arms_Bracer": "Bracer", "Acc_Pauldron": "Pauldron", "Acc_Pauldrons": "Pauldron", "Head_Hood": "Hood"}.get(nm[0], nm[0]) + ("2" if len(nm) > 1 else "")
        out.append(d)
    return g, out


@njit(parallel=True, fastmath=True)
def _hit(o, d, a, e1, e2, far):
    """Is there cloth within far of each point, looking along d?"""
    out = np.zeros(len(o), np.bool_)
    for i in prange(len(o)):
        for t in range(len(a)):
            px = d[i, 1] * e2[t, 2] - d[i, 2] * e2[t, 1]; py = d[i, 2] * e2[t, 0] - d[i, 0] * e2[t, 2]; pz = d[i, 0] * e2[t, 1] - d[i, 1] * e2[t, 0]
            det = e1[t, 0] * px + e1[t, 1] * py + e1[t, 2] * pz
            if abs(det) < 1e-14:
                continue
            tx, ty, tz = o[i, 0] - a[t, 0], o[i, 1] - a[t, 1], o[i, 2] - a[t, 2]
            u = (tx * px + ty * py + tz * pz) / det
            if u < 0 or u > 1:
                continue
            qx = ty * e1[t, 2] - tz * e1[t, 1]; qy = tz * e1[t, 0] - tx * e1[t, 2]; qz = tx * e1[t, 1] - ty * e1[t, 0]
            v = (d[i, 0] * qx + d[i, 1] * qy + d[i, 2] * qz) / det
            if v < 0 or u + v > 1:
                continue
            w = (e2[t, 0] * qx + e2[t, 1] * qy + e2[t, 2] * qz) / det
            if 0 <= w <= far:
                out[i] = True
                break
    return out


def covered(v, n, cloth, back=.045, far=.085):
    t = np.concatenate([d["v"][d["f"]] for d in cloth]).astype(float)
    return _hit(v - n * back, n, t[:, 0], t[:, 1] - t[:, 0], t[:, 2] - t[:, 0], far + back)


def showing(body, keep, cloth):
    """The skin in keep that these clothes leave bare, with a rim tucked in under them."""
    d = M.compact(body, keep)
    limb = np.abs(d["v"][:, 0]) > .2        # thin parts: not so far in that the other side is met
    c = np.where(limb, np.where(np.abs(d["v"][:, 0]) < .46, covered(d["v"], d["n"], cloth, .042), covered(d["v"], d["n"], cloth, .026)), covered(d["v"], d["n"], cloth, .055))
    first, ids = M.weld(d["v"])
    out = ~c
    for _ in range(2):          # two rings under the cloth
        w = np.zeros(len(first), bool); w[ids[out]] = True
        tri = w[ids[d["f"]]].any(1); w[ids[d["f"][tri]].ravel()] = True; out = w[ids]
    tri = out[d["f"]].all(1)
    if not (~c).any() or not tri.any():
        return None
    d["v"] = d["v"] - d["n"] * (.007 * c)[:, None]
    return M.compact(d, tri)


SKIN = {"Body": ("Trunk", "Chest"), "Arms": ("Arm", "Fore"), "Legs": ("Leg",)}


def pictures(kind, variant, N, seed=1):
    """Albedo, normal, roughness. Everything that is grime or weave is laid out in 3D on the garment."""
    ds = outfit("Male", kind)[1] + outfit("Female", kind)[1]
    suffix = "" if variant == 1 else "_%d" % variant
    im = lambda n: np.asarray(Image.open(find(n)).convert("RGB").resize((N, N), Image.LANCZOS), np.float32) / 255
    alb, nrm, orm = im("T_%s%s_BaseColor.png" % (kind, suffix)), im("T_%s_Normal.png" % kind), im("T_%s_ORM.png" % kind)
    pos = np.full((N, N, 3), np.nan, np.float32); nor = np.zeros((N, N, 3), np.float32)
    for d in ds:
        p, n = raster(d, N)
        ok = ~np.isnan(p[..., 0]) & np.isnan(pos[..., 0])
        pos[ok], nor[ok] = p[ok], n[ok]
    ok = ~np.isnan(pos[..., 0])
    pos, nor = spread(pos, ok), spread(nor, ok)
    P = pos.reshape(-1, 3)
    f = lambda *a, **k: fbm(P, *a, **k).reshape(N, N)
    big, mid, small = f(6, 4, seed), f(30, 4, seed + 9), f(170, 3, seed + 19)
    sat = alb.max(2) - alb.min(2)
    metal = np.clip((orm[..., 2] - .5) * 4, 0, 1)
    lum = alb @ np.array([.3, .59, .11], np.float32)
    # leather is brown and warm, cloth is anything else: they get different grain
    warm = np.clip((alb[..., 0] - alb[..., 2]) / np.maximum(lum, .03) * 1.6 - .75, 0, 1)
    leather = ndimage.gaussian_filter(warm * (lum < .42), 1.5) * (1 - metal)
    cloth = (1 - leather) * (1 - metal)
    # edges and folds out of the normal map
    nm = nrm * 2 - 1
    h = ndimage.sobel(nm[..., 0], 1) - ndimage.sobel(nm[..., 1], 0)
    edge = np.clip(ndimage.gaussian_filter(h, N / 1500) * 1.1, 0, 1); fold = np.clip(-ndimage.gaussian_filter(h, N / 1000) * 1.3, 0, 1)
    ao = orm[..., 0]
    grey = lum[..., None]
    c = grey + (alb - grey) * .50                   # the paint is too clean and too colourful
    c = c * (.98 + .13 * big + .13 * mid + .07 * small)[..., None]
    # weave: warp and weft in the texture's own directions
    y, x = np.mgrid[0:N, 0:N].astype(np.float32) * (2048 / N)
    wob = 1.3 * mid
    a, b = np.sin((x + wob) * 2 * np.pi / 5.2), np.sin((y + wob) * 2 * np.pi / 5.2)
    weave = np.where(np.sin((x + y) * np.pi / 5.2) * np.sin((x - y) * np.pi / 5.2) > 0, a, b)
    slub = fbm(np.stack([x / 700, y / 40, x * 0], -1).reshape(-1, 3), 3, 3, 5).reshape(N, N) + fbm(np.stack([x / 40, y / 700, x * 0 + 4], -1).reshape(-1, 3), 3, 3, 6).reshape(N, N)
    c = c * (1 + cloth * (.10 * weave + .12 * slub))[..., None]
    d1, d2, ident = cells(P, 330, seed + 3)
    crack = np.clip(1 - (d2 - d1).reshape(N, N) * 5, 0, 1)
    d3, d4, _ = cells(P + .0004 * mid.reshape(-1, 1), 85, seed + 4)
    crease = np.clip(1 - (d4 - d3).reshape(N, N) * 14, 0, 1) * np.clip(mid + .2, 0, 1)
    c = c * (1 - leather * (.22 * crack + .40 * crease))[..., None]
    # bleached and rubbed where it sticks out, black where it doesn't
    rub = edge * np.clip(.65 + .8 * mid, 0, 1)
    c = c * (1 - rub[..., None]) + (c * 1.45 + np.array([.075, .065, .05]) * (1 - metal[..., None] * .4)) * rub[..., None]
    c = c * (1 - .62 * fold[..., None]) * (.45 + .55 * ao[..., None])
    # stains: sweat, old blood, grease; tide marks at their edges
    st = f(11, 5, seed + 31)
    stain = np.clip(st * 2.2 - .5, 0, 1); tide = np.exp(-((st - .27) / .035) ** 2)
    c = c * (1 - .45 * stain[..., None] * np.array([.75, .95, 1.1])) * (1 - .22 * tide[..., None])
    # mud from below, in splashes
    hgt = pos[..., 1]
    mud = np.clip((.52 - hgt) / .42 + .55 * mid + .35 * big, 0, 1) * np.clip((.75 - hgt) / .1, 0, 1)
    d5, _, idn = cells(P, 48, seed + 8)
    drop = np.clip((.10 + .16 * idn - d5) * 14, 0, 1).reshape(N, N) * np.clip((1.15 - hgt) / .7, 0, 1) * (idn.reshape(N, N) > .45)
    mud = np.clip(mud * .85 + drop * .8, 0, 1)
    mc = np.array([.115, .088, .062]) * (1 + .5 * small + .35 * mid)[..., None]
    c = c * (1 - .82 * mud[..., None]) + mc * .82 * mud[..., None]
    # rust
    rust = metal * np.clip(.35 + mid + .5 * small, 0, 1)
    c = c * (1 - .7 * rust[..., None]) + np.array([.16, .075, .035]) * (1 + .4 * small)[..., None] * .7 * rust[..., None]
    H = cloth * (.30 * weave + .35 * slub) + leather * (-.8 * crack - 1.4 * crease + .25 * small) + mud * (.8 * small + .5) + metal * .5 * small
    k = .30 * N / 2048
    n = np.stack([nm[..., 0] * 1.1 - ndimage.sobel(H, 1) * k, nm[..., 1] * 1.1 + ndimage.sobel(H, 0) * k, np.maximum(nm[..., 2], .25)], -1)
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    ro = cloth * .90 + leather * (.58 + .16 * crease - .12 * rub) + metal * (.42 + .45 * rust)
    ro = np.clip(ro + .06 * mid + .10 * mud - .10 * stain * leather, .2, 1)
    mt = metal * (1 - rust * .9) * (1 - mud)
    return np.clip(c, 0, 1), n * .5 + .5, np.stack([np.clip(ao, 0, 1), ro, mt], -1)


def save(a, path, q=90):
    Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).save(path, quality=q, method=4)


if __name__ == "__main__":
    what = sys.argv[1:] or ["mesh", "tex"]
    for kind in ("Peasant", "Ranger"):
        if "mesh" in what:
            for sex in ("Male", "Female"):
                _, rig, ms = load(sex)
                whole, where = cut(ms["body"], rig); ibm0 = rig.binds()
                g, ds = outfit(sex, kind)
                out = rig.start(); ibm = rig.binds(rest_of(g))
                for d in ds:
                    d["j"], d["w"] = rig.weights(d); d["mat"] = kind
                    out.mesh(d["piece"], [d], ibm)
                for pc, on in SKIN.items():
                    s = showing(whole, np.isin(where, on), [d for d in ds if d["piece"] in SKIN])
                    if s is not None:
                        s["mat"] = "Skin"; ps = [s]
                        if pc == "Body":        # below the belt that is a shirt tail, not skin
                            low = s["v"][s["f"]].mean(1)[:, 1] < rig.pack["spine_01"][1, 3] + .02
                            ps = [M.compact(s, k) | {"mat": m} for k, m in ((~low, "Skin"), (low, "Wool")) if k.any()]
                            for e in ps:
                                if e["mat"] == "Wool": e["uv"] = e["uv"] * 14; e["v"] = e["v"] + e["n"] * .003
                        out.mesh(pc + "_Skin", ps, ibm0); print(pc, "bare", len(s["f"]))
                out.save(OUT + "/Wear_%s_%s.glb" % (kind, sex)); print(sex, kind, [d["piece"] for d in ds])
        if "tex" in what:
            for v in (1, 2, 3):
                a, n, r = pictures(kind, v, 2048)
                save(a, OUT + "/tex/%s_%d.webp" % (kind, v))
                if v == 1:
                    save(n, OUT + "/tex/%s_normal.webp" % kind, 93); save(r, OUT + "/tex/%s_orm.webp" % kind)
