"""Shared NPC/extra animations -> Anims_{Sex}.glb (merged into every body by hero_model.gd)."""
import sys, json, numpy as np
sys.path.insert(0, '/home/user/mocap'); sys.path.insert(0, '/home/user')
import retarget as T, glbfix as G
LOOPS = {  # name: (clip, (win0, win1), lmin, lmax)
    'Idle_Alert': ('139_01', (1.0, 9.0), 3, 6), 'Idle_ShiftWeight': ('139_02', (1.0, 7.7), 3, 6),
    'Idle_Relaxed': ('140_06', (2.0, 28.0), 4, 8), 'Idle_Old': ('137_32', (4.0, 40.0), 4, 8),
    'Idle_Graceful': ('137_23', (2.0, 36.0), 4, 8), 'Idle_Ready': ('77_03', (2.0, 8.0), 2, 4),
    'Talk': ('138_11', (0.3, 3.6), 2, 3.2), 'Sneak': ('139_29', (2.0, 17.0), 1.0, 2.2),
    'Walk_Back': ('141_31', (0.4, 2.0), .8, 1.4), 'Walk_Strafe': ('141_32', (1.5, 4.6), .8, 1.6),
    'Walk_Drunk': ('137_16', (3.0, 8.0), 1.0, 2.2),
}
ONCE = {'Stretch_Yawn': ('141_13', 0.5, 3.0), 'Shrug': ('141_21', 0.3, 2.3), 'Get_Up': ('140_08', 0.5, 7.0), 'Stagger': ('22_12', 0.2, 2.5)}
CALIB = {'140_08': '140_06'}

def compact(j, b):
    used_acc = set(); used_bv = set()
    for m in j.get('meshes', []):
        for p in m['primitives']:
            used_acc |= set(p['attributes'].values()); used_acc |= {p['indices']} if 'indices' in p else set()
            for t in p.get('targets', []): used_acc |= set(t.values())
    for s in j.get('skins', []):
        if 'inverseBindMatrices' in s: used_acc.add(s['inverseBindMatrices'])
    for a in j.get('animations', []):
        for sm in a['samplers']: used_acc |= {sm['input'], sm['output']}
    used_img = set()
    for t in j.get('textures', []): used_img.add(t['source'])
    for i in used_img: used_bv.add(j['images'][i]['bufferView'])
    for a in used_acc: used_bv.add(j['accessors'][a]['bufferView'])
    bvmap = {}; nb = b''
    for k in sorted(used_bv):
        v = j['bufferViews'][k]; chunk = b[v.get('byteOffset', 0):v.get('byteOffset', 0) + v['byteLength']]
        nb += b'\0' * ((4 - len(nb) % 4) % 4); nv = dict(v); nv['byteOffset'] = len(nb); nb += chunk; bvmap[k] = nv
    order = sorted(used_bv); bvi = {k: i for i, k in enumerate(order)}
    j['bufferViews'] = [bvmap[k] for k in order]
    amap = {a: i for i, a in enumerate(sorted(used_acc))}
    accs = []
    for a in sorted(used_acc):
        x = dict(j['accessors'][a]); x['bufferView'] = bvi[x['bufferView']]; accs.append(x)
    j['accessors'] = accs
    for im in j.get('images', []):
        if 'bufferView' in im and im['bufferView'] in bvi: im['bufferView'] = bvi[im['bufferView']]
    for m in j.get('meshes', []):
        for p in m['primitives']:
            p['attributes'] = {k: amap[v] for k, v in p['attributes'].items()}
            if 'indices' in p: p['indices'] = amap[p['indices']]
            if 'targets' in p: p['targets'] = [{k: amap[v] for k, v in t.items()} for t in p['targets']]
    for s in j.get('skins', []):
        if 'inverseBindMatrices' in s: s['inverseBindMatrices'] = amap[s['inverseBindMatrices']]
    for a in j.get('animations', []):
        for sm in a['samplers']: sm['input'] = amap[sm['input']]; sm['output'] = amap[sm['output']]
    j['buffers'][0]['byteLength'] = len(nb)
    return j, nb

def build(sex, out):
    rig = T.read_rig(f'/home/user/ashfall-game/assets/characters/Body_Human_{sex}.glb'); j, b = rig['json'], rig['bin']
    fingers = T.const_from(j, b, 'Idle', lambda n: 'Hand' in n and any(f in n for f in ('Thumb', 'Index', 'Middle', 'Ring', 'Pinky')))
    j['animations'] = []
    hips = j['nodes'][rig['idx']['mixamorig:Hips']]['name']
    for name, (clip, (w0, w1), lmin, lmax) in LOOPS.items():
        bvh = T.read_bvh(f'/tmp/mocap/{clip}.bvh'); w1 = min(w1, (bvh['nf'] - 3) / 120)
        s, e, c = T.best_loop(bvh, rig, int(w0 * 120), int(w1 * 120), lmin, lmax)
        times, q, tr, hi = T.retarget(bvh, rig, s, e, fps=30); times, q, tr = T.make_loop(times, q, tr, blend=5)
        b = T.set_anim(j, b, name, times, {j['nodes'][k]['name']: v for k, v in q.items()}, tr, hips, fingers)
        print(name, clip, round(s / 120, 2), round(e / 120, 2), round(c, 2))
    for name, (clip, t0, t1) in ONCE.items():
        bvh = T.read_bvh(f'/tmp/mocap/{clip}.bvh'); t1 = min(t1, (bvh['nf'] - 3) / 120)
        cb = T.read_bvh(f'/tmp/mocap/{CALIB[clip]}.bvh') if clip in CALIB else None
        times, q, tr, hi = T.retarget(bvh, rig, t0 * 120, t1 * 120, fps=30, inplace=True, calib=cb)
        b = T.set_anim(j, b, name, times, {j['nodes'][k]['name']: v for k, v in q.items()}, tr, hips, fingers)
        print(name, clip, t0, t1)
    # keep only the eyes mesh so the importer still builds the skeleton
    keep = None
    for n in j['nodes']:
        if 'mesh' in n:
            if n['name'].startswith('Eyes') and keep is None: keep = n['mesh']
            else: n.pop('mesh'); n.pop('skin', None)
    j['meshes'] = [j['meshes'][keep]]
    for n in j['nodes']:
        if 'mesh' in n: n['mesh'] = 0
    for p in j['meshes'][0]['primitives']: p.pop('targets', None); p.pop('material', None)
    j['meshes'][0].pop('weights', None); j['meshes'][0].pop('extras', None)
    for k in ('materials', 'textures', 'images', 'samplers'): j.pop(k, None)
    j, b = compact(j, b)
    G.wr(out, j, b)
if __name__ == '__main__':
    build(sys.argv[1], sys.argv[2])
