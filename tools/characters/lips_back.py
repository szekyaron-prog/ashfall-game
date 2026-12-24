"""Slim the lips of a head_hd.py head: the hm08 lips came out puffy on the game faces.
Lip points (found from the redder lip paint through the UVs) move back into the face.
Run: python3 lips_back.py Body.glb out.glb [mm]"""
import sys, io
import numpy as np
from PIL import Image
sys.path.insert(0, __file__.rsplit('/', 1)[0])
import glbfix as G, head_hd as HH, ragged as Rg
from fit_outfit import skinned_rest

def run(src, dst, mm=2.5):
    j, b = G.rd(src); prim = j['meshes'][0]['primitives'][0]; at = prim['attributes']
    raw = HH.acc(j, b, at['POSITION'])[0]; UV = HH.acc(j, b, at['TEXCOORD_0'])[0]
    P, bones = skinned_rest(j, b)
    mat = [m for m in j['materials'] if 'body' in m['name'].lower()][0]
    im = np.asarray(Rg.image(j, b, Rg.tex_image_index(j, mat['pbrMetallicRoughness']['baseColorTexture']['index'])).convert('RGB'), np.float32) / 255
    n = im.shape[0]; px = np.clip((UV * n).astype(int), 0, n - 1); col = im[px[:, 1], px[:, 0]]
    red = col[:, 0] / np.maximum(col[:, 1], 1e-3)
    mi = [i for i, m in enumerate(j['meshes']) if m['name'].startswith('low-poly')][0]
    E, _ = skinned_rest(j, b, mi); eye = E.mean(0)
    near = (np.abs(P[:, 0]) < .035) & (P[:, 1] < eye[1] - .05) & (P[:, 1] > eye[1] - .11) & (P[:, 2] > eye[2] - .03)
    thr = np.percentile(red[near], 75); lip = near & (red > thr)
    c = P[lip].mean(0); w = np.exp(-(((P[:, 0] - c[0]) / .028) ** 2 + ((P[:, 1] - c[1]) / .013) ** 2 + ((P[:, 2] - P[lip, 2].max()) / .012) ** 2))
    w *= near
    raw = raw.copy(); raw[:, 2] -= w * mm / 1000      # rest pose: the head is upright, +z forward
    print('  lips: %d points moved, up to %.1f mm' % ((w > .05).sum(), w.max() * mm))
    # write back in place
    a = j['accessors'][at['POSITION']]; v = j['bufferViews'][a['bufferView']]; off = v.get('byteOffset', 0) + a.get('byteOffset', 0)
    bb = bytearray(b); bb[off:off + raw.astype(np.float32).nbytes] = raw.astype(np.float32).tobytes()
    a['min'] = raw.min(0).tolist(); a['max'] = raw.max(0).tolist()
    G.wr(dst, j, bytes(bb))

if __name__ == '__main__':
    run(sys.argv[1], sys.argv[2], float(sys.argv[3]) if len(sys.argv) > 3 else 2.5)
