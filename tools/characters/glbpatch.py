import json, struct, sys
def patch(path, fn, out=None):
    d = open(path, 'rb').read(); n = struct.unpack('<I', d[12:16])[0]; j = json.loads(d[20:20 + n]); rest = d[20 + n:]
    fn(j); s = json.dumps(j, separators=(',', ':')).encode(); s += b' ' * ((4 - len(s) % 4) % 4)
    body = struct.pack('<II', len(s), 0x4E4F534A) + s + rest
    open(out or path, 'wb').write(struct.pack('<III', 0x46546C67, 2, 12 + len(body)) + body)
def hair_mask(j, cut=.35):
    for m in j['materials']:
        if m.get('alphaMode') == 'BLEND' and 'Hair' in m['name']: m['alphaMode'] = 'MASK'; m['alphaCutoff'] = cut
if __name__ == '__main__':
    patch(sys.argv[1], hair_mask)
