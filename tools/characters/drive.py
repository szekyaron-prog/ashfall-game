import sys, numpy as np
sys.path.insert(0, '/home/user/mocap'); sys.path.insert(0, '/home/user')
import retarget as T, glbfix as G
CLIPS = {'Idle': ('137_41', 3.0, 5.0, (3.7, 10.0)), 'Walk': ('91_29', .95, 1.3, (4.5, 7.5)), 'Run': ('09_01', .6, .85, (0.03, 1.2))}
def apply(src, dst, clips=CLIPS):
    rig = T.read_rig(src); j, b = rig['json'], rig['bin']
    fingers = T.const_from(j, b, 'Idle', lambda n: 'Hand' in n and any(f in n for f in ('Thumb', 'Index', 'Middle', 'Ring', 'Pinky')))
    for name, (clip, lmin, lmax, _) in clips.items():
        bvh = T.read_bvh(f'/tmp/mocap/{clip}.bvh')
        st, end = int(_[0] * 120), min(bvh['nf'] - 2, int(_[1] * 120))
        s, e, c = T.best_loop(bvh, rig, st, end, lmin, lmax)
        times, q, tr, hi = T.retarget(bvh, rig, s, e, fps=30)
        times, q, tr = T.make_loop(times, q, tr, blend=4)
        qn = {j['nodes'][k]['name']: v for k, v in q.items()}
        b = T.set_anim(j, b, name, times, qn, tr, j['nodes'][hi]['name'], fingers)
        print(name, clip, 'loop', round(s / 120, 2), round(e / 120, 2), 'cost', round(c, 2), len(times))
    G.wr(dst, j, b)
if __name__ == '__main__':
    apply(sys.argv[1], sys.argv[2])
