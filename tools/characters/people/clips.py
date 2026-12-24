"""The movements: the pack's Universal Animation Library carried onto the game's skeleton, next to
the class stances and motion capture the game already had. Writes Moves_{Sex}.glb."""
import sys
import numpy as np
from gltf import Gltf, quat_mat, mat_quat
from rig import MAP, P, TAIL, rest_of

# the pack's clips under the names the game asks for
NAMES = {"Idle_Loop": "Idle", "Walk_Loop": "Walk", "Jog_Fwd_Loop": "Run", "Sprint_Loop": "Sprint", "Sword_Attack": "Attack", "Sword_Idle": "Sword_Idle",
         "Spell_Simple_Shoot": "Cast", "Spell_Simple_Idle_Loop": "Spell_Idle", "Idle_Talking_Loop": "Talk", "Sitting_Idle_Loop": "Sit", "Sitting_Talking_Loop": "Sit_Talk",
         "Crouch_Idle_Loop": "Crouch", "Crouch_Fwd_Loop": "Sneak", "Hit_Chest": "Hit", "Hit_Head": "Hit_Head", "Death01": "Death", "Interact": "Interact",
         "PickUp_Table": "Pick_Up", "Fixing_Kneeling": "Kneel_Work", "Idle_Torch_Loop": "Torch", "Walk_Formal_Loop": "Walk_Proud", "Push_Loop": "Push", "Punch_Cross": "Punch",
         "Punch_Jab": "Jab", "Roll": "Roll", "Dance_Loop": "Dance", "Jump_Start": "Jump", "Jump_Loop": "Fall", "Jump_Land": "Land"}
FPS = 30.0


def slerp(a, b, t):
    d = (a * b).sum(-1, keepdims=True)
    b = np.where(d < 0, -b, b); d = np.abs(d).clip(0, 1)
    th = np.arccos(d); s = np.sin(th)
    k = np.where(s < 1e-5, 1, s)
    q = np.where(s < 1e-5, a * (1 - t) + b * t, (a * np.sin((1 - t) * th) + b * np.sin(t * th)) / k)
    return q / np.linalg.norm(q, axis=-1, keepdims=True)


def sample(t, times, vals, quat):
    i = np.clip(np.searchsorted(times, t) - 1, 0, max(len(times) - 2, 0))
    n = np.minimum(i + 1, len(times) - 1)
    w = np.clip((t - times[i]) / np.maximum(times[n] - times[i], 1e-9), 0, 1)[:, None]
    return slerp(vals[i], vals[n], w) if quat else vals[i] * (1 - w) + vals[n] * w


def from_library(g, rig, out):
    j = g.j
    rest = rest_of(g)
    order = [i for i in range(len(j["nodes"]))]
    idx = {n["name"]: i for i, n in enumerate(j["nodes"])}
    k = rig.rest["Hips"][1, 3] / rest["pelvis"][1, 3]
    for a in j["animations"]:
        if a["name"] not in NAMES:
            continue
        tr = {}
        end = 0
        for c in a["channels"]:
            s = a["samplers"][c["sampler"]]
            tm = g.acc(s["input"])[:, 0].astype(float)
            tr[(c["target"]["node"], c["target"]["path"])] = (tm, g.acc(s["output"]).astype(float))
            end = max(end, tm[-1])
        t = np.linspace(0, end, max(2, int(round(end * FPS)) + 1))
        world = {}

        def glob(i):
            if i in world:
                return world[i]
            m = np.tile(np.eye(4), (len(t), 1, 1))
            n = j["nodes"][i]
            q = sample(t, *tr[(i, "rotation")], True) if (i, "rotation") in tr else np.tile(n.get("rotation", [0, 0, 0, 1]), (len(t), 1))
            p = sample(t, *tr[(i, "translation")], False) if (i, "translation") in tr else np.tile(n.get("translation", [0, 0, 0]), (len(t), 1))
            m[:, :3, :3] = np.array([quat_mat(x) for x in q]); m[:, :3, 3] = p
            world[i] = glob(g.parent[i]) @ m if i in g.parent else m
            return world[i]
        G = {}
        for b, n in MAP.items():
            M = glob(idx[b])[:, :3, :3] @ rest[b][:3, :3].T          # how that part of the body is turned from the T-pose
            G[n] = M @ rig.turned[b].T @ rig.rest[n][:3, :3]
        rots = {}
        for n in MAP.values():
            i = rig.index[n]; p = rig.parents[i]
            L = G[n] if p < 0 else np.transpose(G[rig.names[p]], (0, 2, 1)) @ G[n]
            q = np.array([mat_quat(x) for x in L])
            for f in range(1, len(q)):
                if q[f] @ q[f - 1] < 0:
                    q[f] = -q[f]
            rots[i] = q
        hips = rig.rest["Hips"][:3, 3] + (glob(idx["pelvis"])[:, :3, 3] - rest["pelvis"][:3, 3]) * k
        out.clip(NAMES[a["name"]], t, rots, hips)


def from_old(g, rig, out, rename, only=None):
    """Clips made for the same bones: turns copied, the hips moved in proportion."""
    j = g.j
    k = rig.rest["Hips"][1, 3] / rig.old["Hips"][1, 3]
    for a in j["animations"]:
        name = rename.get(a["name"], a["name"])
        if "Sway" in name or name in [x["name"] for x in out.j["animations"]]:
            continue
        rots, hips, t = {}, None, None
        for c in a["channels"]:
            b = j["nodes"][c["target"]["node"]]["name"].replace("mixamorig:", "")
            if b not in rig.index or b in TAIL:
                continue
            s = a["samplers"][c["sampler"]]
            tm, v = g.acc(s["input"])[:, 0].astype(float), g.acc(s["output"]).astype(float)
            if s.get("interpolation") == "CUBICSPLINE":
                v = v.reshape(len(tm), 3, -1)[:, 1]
            if t is None or tm[-1] > t[-1] + 1e-4:
                t = np.linspace(tm[0], tm[-1], max(2, int(round((tm[-1] - tm[0]) * FPS)) + 1))
            if c["target"]["path"] == "rotation":
                rots[rig.index[b]] = (tm, v)
            elif c["target"]["path"] == "translation" and b == "Hips":
                hips = (tm, v)
        # a still stance needs no thirty frames a second
        moving = any(np.ptp(v, 0).max() > 1e-4 for _, v in rots.values())
        tt = t if moving else np.array([t[0], t[0] + .1])
        r = {i: sample(tt, tm, v / np.linalg.norm(v, axis=1, keepdims=True), True) for i, (tm, v) in rots.items()}
        h = rig.rest["Hips"][:3, 3] + (sample(tt, *hips, False) - rig.old["Hips"][:3, 3]) * k if hips else None
        out.clip(name, tt - tt[0], r, h)
