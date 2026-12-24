"""Softens the reddish square under the nose that is painted into the older male skins.
Run: python3 nose.py Body_*_Male.glb   (once: the skin inside each file is changed)"""
import io, json, struct, sys
import cv2, numpy as np
from PIL import Image


def run(path):
    d = open(path, 'rb').read(); L = struct.unpack('<I', d[12:16])[0]
    j = json.loads(d[20:20 + L]); b = d[28 + L:]
    views = [b[v.get('byteOffset', 0):v.get('byteOffset', 0) + v['byteLength']] for v in j['bufferViews']]
    for im in j['images']:
        if not im.get('name', '').startswith('skin_') or 'normal' in im['name']:
            continue
        x = Image.open(io.BytesIO(views[im['bufferView']])); fmt = x.format
        a = np.asarray(x.convert('RGB')).copy(); s = a.shape[0] / 1024
        y0, y1, x0, x1 = (int(v * s) for v in (510, 550, 868, 902))     # nostrils and the tip
        big = a[y0 - 40:y1 + 40, x0 - 40:x1 + 40]
        mask = np.zeros(big.shape[:2], np.uint8); mask[40:-40, 40:-40] = 255
        fill = cv2.inpaint(big, mask, 9, cv2.INPAINT_TELEA)
        w = cv2.GaussianBlur(mask, (0, 0), 7 * s)[..., None] / 255 * .72
        a[y0 - 40:y1 + 40, x0 - 40:x1 + 40] = (big * (1 - w) + fill * w).round().astype(np.uint8)
        f = io.BytesIO(); Image.fromarray(a).save(f, fmt, quality=95); views[im['bufferView']] = f.getvalue()
        print(path.rsplit('/', 1)[-1], im['name'], fmt)
    out = b''
    for v, c in zip(j['bufferViews'], views):
        v['byteOffset'] = len(out); v['byteLength'] = len(c); out += c + b'\0' * (-len(c) % 4)
    j['buffers'][0]['byteLength'] = len(out)
    js = json.dumps(j, separators=(',', ':')).encode(); js += b' ' * (-len(js) % 4)
    open(path, 'wb').write(struct.pack('<III', 0x46546C67, 2, 28 + len(js) + len(out)) + struct.pack('<II', len(js), 0x4E4F534A) + js + struct.pack('<II', len(out), 0x004E4942) + out)


for p in sys.argv[1:]:
    run(p)
