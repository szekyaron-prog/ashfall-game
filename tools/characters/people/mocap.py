"""Motion capture for the people of the game: recordings of Carnegie Mellon University's motion capture
database (mocap.cs.cmu.edu; free for any use) in Bruce Hahne's BVH edition, carried onto the game's
skeleton. Standing about, stances and gestures are cut into loops that close by themselves; walks keep
one place. Needs a clone of github.com/una-dinosauria/cmu-mocap in $MOCAP. Writes Stands_{Sex}.glb.
    python3 mocap.py [find FILE SECONDS]"""
import os, sys
import numpy as np
import clips
from gltf import Gltf, quat_mat, mat_quat
from rig import Rig, P, TAIL, turn

DATA = os.environ.get("MOCAP", "/home/user/una-dinosauria/cmu-mocap") + "/data"
SCALE = .0564      # their units in metres
# our bone: theirs. Their neck starts in the chest and the collarbones do not move
BONES = {"Hips": "Hips", "Spine": "LowerBack", "Spine1": "Spine", "Spine2": "Spine1", "Neck": "Neck1", "Head": "Head"}
for S in ("Left", "Right"):
    BONES.update({S + b: S + b for b in ("Shoulder", "Arm", "ForeArm", "Hand", "UpLeg", "Leg", "Foot", "ToeBase")})


class Bvh:
    def __init__(self, name):
        sub, _ = name.split("_")
        text = open("%s/%s/%s.bvh" % (DATA, sub.zfill(3), name)).read()
        head, tail = text.split("MOTION")
        self.names, self.parent, self.off, stack, chan = [], [], [], [], []
        end = False
        for ln in head.split("\n"):
            w = ln.split()
            if not w:
                continue
            if w[0] in ("ROOT", "JOINT"):
                self.names.append(w[1]); self.parent.append(stack[-1] if stack else -1); cur = len(self.names) - 1
            elif w[0] == "End":
                end = True
            elif w[0] == "{":
                stack.append(-9 if end else cur)
            elif w[0] == "}":
                end = False if stack.pop() == -9 else end
            elif w[0] == "OFFSET" and not end:
                self.off.append([float(x) for x in w[1:]])
            elif w[0] == "CHANNELS":
                chan.append(int(w[1]))
        rows = tail.strip().split("\n")[2:]
        m = np.array([r.split() for r in rows if r.strip()], float)
        self.off = np.array(self.off) * SCALE
        self.root = m[:, :3] * SCALE
        self.ang = np.radians(np.concatenate([m[:, 3:6], m[:, 6:]], 1).reshape(len(m), -1, 3))      # z y x of every joint
        self.n = len(m)

    def pose(self, frames):
        """World turns and places of all joints at these frames."""
        a = self.ang[frames]
        c, s = np.cos(a), np.sin(a)
        z, y, x = 0, 1, 2
        R = np.zeros(a.shape[:2] + (3, 3))
        R[..., 0, 0] = c[..., z] * c[..., y]; R[..., 0, 1] = c[..., z] * s[..., y] * s[..., x] - s[..., z] * c[..., x]; R[..., 0, 2] = c[..., z] * s[..., y] * c[..., x] + s[..., z] * s[..., x]
        R[..., 1, 0] = s[..., z] * c[..., y]; R[..., 1, 1] = s[..., z] * s[..., y] * s[..., x] + c[..., z] * c[..., x]; R[..., 1, 2] = s[..., z] * s[..., y] * c[..., x] - c[..., z] * s[..., x]
        R[..., 2, 0] = -s[..., y]; R[..., 2, 1] = c[..., y] * s[..., x]; R[..., 2, 2] = c[..., y] * c[..., x]
        W = np.zeros_like(R); at = np.zeros(a.shape[:2] + (3,))
        for i, p in enumerate(self.parent):
            if p < 0:
                W[:, i], at[:, i] = R[:, i], self.root[frames]
            else:
                W[:, i] = W[:, p] @ R[:, i]
                at[:, i] = at[:, p] + np.einsum("nab,b->na", W[:, p], self.off[i])
        return W, at


def loops(b, secs, best=4, fps=15):
    """The calmest stretches of about this length whose end is most like their beginning."""
    st = 120 // fps
    fr = np.arange(121, b.n - 60, st)
    W, at = b.pose(fr)
    ix = [b.names.index(n) for n in ("LeftFoot", "RightFoot", "LeftToeBase", "RightToeBase", "Hips", "Head", "LeftHand", "RightHand", "LeftForeArm", "RightForeArm")]
    q = at[:, ix] * np.array([3, 3, 3, 3, 2, 1, 1, 1, 1, 1])[None, :, None]
    v = np.gradient(at[:, ix], axis=0) * fps * .3
    q = np.concatenate([q, v], 1).reshape(len(fr), -1)
    feet = at[:, ix[:2]]
    out = []
    lo, hi = int(secs * .75 * fps), int(secs * 1.25 * fps)
    for i in range(fps, len(fr) - lo, 3):
        js = np.arange(i + lo, min(i + hi, len(fr)))
        d = np.linalg.norm(q[js] - q[i], axis=1)
        j = js[np.argmin(d)]
        walk = np.ptp(feet[i:j, :, [0, 2]], axis=0).max()
        out.append((d.min() + walk * 1.0, d.min(), walk, fr[i], fr[j]))
    out.sort()
    keep = []
    for o in out:
        if all(o[4] < k[3] or o[3] > k[4] for k in keep):
            keep.append(o)
        if len(keep) == best:
            break
    return keep


# name: recording, from, to (frames of 120 a second; the best loop near these is found), seconds
STANDS = {
    "Stand_Plain": ("18_08", 121, 1100, 7), "Stand_Easy": ("111_28", 481, 1850, 9), "Stand_Shift": ("113_21", 181, 1320, 9),
    "Stand_Straight": ("82_08", 181, 1000, 6), "Stand_Proud": ("137_41", 181, 1000, 6), "Stand_Strong": ("137_41", 4100, 5190, 8),
    "Stand_Hips": ("137_28", 1500, 2600, 8), "Stand_Hip": ("137_37", 2950, 4000, 8), "Stand_Graceful": ("137_23", 2650, 4100, 9),
    "Stand_Old": ("137_32", 2700, 3850, 9), "Stand_Drunk": ("137_15", 400, 1500, 8), "Stand_Cold": ("79_68", 280, 1100, 6), "Stand_Wait": ("40_10", 2400, 3100, 5),
}
TALKS = {"Talk_Explain": ("18_08", 1100, 2000, 7), "Talk_Lively": ("19_08", 200, 1700, 10), "Talk_Tell": ("27_09", 241, 1150, 7), "Talk_Story": ("26_05", 2000, 2900, 7)}
GUARDS = {"Guard_Long": ("144_14", 380, 900, 3), "Guard_Fists": ("144_13", 330, 860, 3)}
# a pair of steps out of someone's walk, made to go on the spot; the game plays it as fast as they move
WALKS = {"Walk_Plain": "07_01", "Walk_Easy": "35_01", "Walk_Slow": "16_15", "Walk_Graceful": "137_24", "Walk_Proud": "137_42",
         "Walk_Stern": "104_28", "Walk_Old": "137_33", "Walk_Drunk": "137_16", "Walk_Sad": "142_05",
         "Run_Easy": "35_18", "Run_Long": "35_22", "Run_Jog": "16_35"}
# how much of a bent back stays (1: all), where the eyes go (degrees above level)
BACK = {"Walk_Old": .6, "Walk_Drunk": .7, "Walk_Sad": .6, "Stand_Old": .55, "Stand_Cold": .35, "Stand_Drunk": .7}
EYES = {"Walk_Old": -10, "Walk_Drunk": -10, "Walk_Sad": -14, "Stand_Old": -10, "Stand_Cold": -14, "Stand_Drunk": -14, "Stand_Proud": 2, "Stand_Shift": -9, "Stand_Strong": -4, "Guard_Long": -5, "Guard_Fists": -5}
FINGERS = {"Index": .22, "Middle": .32, "Ring": .40, "Pinky": .46, "Thumb": .30}


def yaw(b, W, T):
    f = (W[:, 0] @ T[0].T)[:, :, 2]
    return np.arctan2(f[:, 0].mean(), f[:, 2].mean())


def about_y(a):
    c, s = np.cos(a), np.sin(a)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


def rx(a):
    return np.array([[1, 0, 0], [0, np.cos(a), -np.sin(a)], [0, np.sin(a), np.cos(a)]])


def carry(b, frames, rig, straight=.985):
    """World turns of the rig's bones and the place of its hips, over the recording's frames."""
    W, at = b.pose(frames)
    T, at0 = b.pose(np.array([0])); T, at0 = T[0], at0[0]
    face = about_y(-yaw(b, W, T))
    W, at = face @ W, at @ face.T
    back = {v: k for k, v in __import__("rig").MAP.items()}
    ix = {n: b.names.index(m) for n, m in BONES.items()}
    kid = {"UpLeg": "Leg", "Leg": "Foot", "Arm": "ForeArm", "ForeArm": "Hand"}
    G = {}
    for n in BONES:
        pk = back[n]
        fix = np.eye(3)
        for a, z in kid.items():
            if n.endswith(a) and n[:-len(a)] in ("Left", "Right"):      # the limb points where theirs did
                S = n[:-len(a)]
                theirs = at0[ix[S + z]] - at0[ix[n]]
                ours = rig.pack[back[S + z]][:3, 3] - rig.pack[pk][:3, 3]
                fix = turn(ours, theirs)
        G[n] = W[:, ix[n]] @ T[ix[n]].T @ fix @ rig.turned[pk].T @ rig.rest[n][:3, :3]
    for S in ("Left", "Right"):      # collarbones: at rest on the chest
        G[S + "Shoulder"] = G["Spine2"] @ rig.rest["Spine2"][:3, :3].T @ rig.rest[S + "Shoulder"][:3, :3]
    leg = lambda q, a, c, d: np.linalg.norm(q[a] - q[c]) + np.linalg.norm(q[c] - q[d])
    k = leg({n: rig.rest[n][:3, 3] for n in rig.rest}, "LeftUpLeg", "LeftLeg", "LeftFoot") / leg(at0, ix["LeftUpLeg"], ix["LeftLeg"], ix["LeftFoot"])
    hips = at[:, ix["Hips"]] * k
    hips[:, [0, 2]] -= hips[:, [0, 2]].mean(0)
    foot = {S: at[:, ix[S + "Foot"]] * k - at[:, ix["Hips"]] * k + hips for S in ("Left", "Right")}
    return G, hips, foot


def around(v, a):
    k = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + np.sin(a) * k + (1 - np.cos(a)) * k @ k


def about_z(a):
    return around([0, 0, 1], a)


def slerped(A, B, t):
    """Turns A taken the part t of the way to B."""
    a, b = np.array([mat_quat(x) for x in A]), np.array([mat_quat(x) for x in B])
    return np.array([quat_mat(x) for x in clips.slerp(a, b, np.full((len(a), 1), t))])


def tilt(rig, G):
    """How far the head leans to a shoulder, about the way it looks."""
    H = np.array([g @ rig.rest["Head"][:3, :3].T for g in G["Head"]])
    up = np.array([0, 1, 0]) - H[:, :, 2] * H[:, 1, 2][:, None]; up /= np.linalg.norm(up, axis=1)[:, None]
    return np.arctan2((np.cross(up, H[:, :, 1]) * H[:, :, 2]).sum(1), (up * H[:, :, 1]).sum(1))


def upright(rig, G, name):
    """The recordings' own idea of upright is a guess (their first frame): the back's mean lean goes, all but what
    belongs to the clip, and the mean of the look is levelled. Arms keep hanging where they hang."""
    up = np.mean([(g @ rig.rest["Spine2"][:3, :3].T)[:, 1] for g in G["Spine2"]], 0)
    lean = np.arctan2(up[2], up[1])
    a = -lean * (1 - BACK.get(name, .3))
    for n, w in (("Spine", .35), ("Spine1", .7), ("Spine2", 1), ("LeftShoulder", 1), ("RightShoulder", 1), ("Neck", 1), ("Head", 1)):
        G[n] = rx(a * w) @ G[n]
    see = np.mean([(g @ rig.rest["Head"][:3, :3].T)[:, 2] for g in G["Head"]], 0)
    b = np.arctan2(see[1], np.hypot(see[0], see[2])) - np.radians(EYES.get(name, -2))
    for n, w in (("Neck", .45), ("Head", 1)):
        G[n] = rx(b * w) @ G[n]
    see = np.array([(g @ rig.rest["Head"][:3, :3].T)[:, 2] for g in G["Head"]])      # and never a chin in the air
    high = np.maximum(np.arcsin(np.clip(see[:, 1], -1, 1)) - np.radians(EYES.get(name, -2) + 1), 0) * .85
    side = np.cross(see, [0, 1, 0]); side /= np.linalg.norm(side, axis=1)[:, None]
    for f in range(len(see)):
        for n, w in (("Neck", .4), ("Head", 1)):
            G[n][f] = around(side[f], -high[f] * w) @ G[n][f]
    keep = .8 if name.endswith("Drunk") else .35      # nor one hung on the shoulder
    roll = tilt(rig, G)
    for f in range(len(roll)):
        axis = (G["Head"][f] @ rig.rest["Head"][:3, :3].T)[:, 2]
        for n, w in (("Neck", .4), ("Head", 1)):
            G[n][f] = around(axis, -roll[f] * (1 - keep) * w) @ G[n][f]
    for S, m in (("Left", -1), ("Right", 1)):      # a hanging hand has its palm to the thigh, not to the back
        for f in range(len(G[S + "Hand"])):
            R = G[S + "ForeArm"][f] @ rig.rest[S + "ForeArm"][:3, :3].T @ rig.turned["lowerarm_" + S[0].lower()]
            along, palm = R @ [-m, 0, 0], R @ [0, -1, 0]
            hang = np.clip((-along[1] - .80) / .15, 0, 1)
            if hang <= 0:
                continue
            out = about_z(np.radians(-m * (5.0 if rig.sex == "Female" else 3.0) * hang))      # clear of the hip
            for n in ("Arm", "ForeArm", "Hand"):
                G[S + n][f] = out @ G[S + n][f]
            want = np.array([m, 0, -.45]); want -= along * (want @ along); want /= np.linalg.norm(want)
            a = np.arctan2(np.cross(palm, want) @ along, palm @ want) * .8 * hang
            for n, w in (("ForeArm", .5), ("Hand", 1)):
                G[S + n][f] = around(along, a * w) @ G[S + n][f]
    for S in ("Left", "Right"):      # wrists were hard to record: mostly in line with the arm
        line = G[S + "ForeArm"] @ rig.rest[S + "ForeArm"][:3, :3].T @ rig.rest[S + "Hand"][:3, :3]
        G[S + "Hand"] = slerped(G[S + "Hand"], line, .6)


def fk(rig, G, hips):
    pos = {"Hips": hips}
    for n in rig.names:
        if n in pos or n not in G:
            continue
        p = rig.names[rig.parents[rig.index[n]]]
        off = rig.rest[p][:3, :3].T @ (rig.rest[n][:3, 3] - rig.rest[p][:3, 3])
        pos[n] = pos[p] + np.einsum("nab,b->na", G[p], off)
    return pos


def smooth(x, n):
    if n < 2:
        return x
    w = np.hanning(n + 2)[1:-1]; w /= w.sum()
    p = np.concatenate([np.repeat(x[:1], n, 0), x, np.repeat(x[-1:], n, 0)])
    return np.apply_along_axis(lambda c: np.convolve(c, w, "same"), 0, p)[n:-n]


def plant(rig, G, hips, still=True, straight=.990):
    """Feet on the ground, legs as straight as they are when someone stands, arms clear of the hips."""
    pos = fk(rig, G, hips)
    sole = rig.rest["LeftFoot"][1, 3]
    low = np.minimum(pos["LeftFoot"][:, 1], pos["RightFoot"][:, 1])
    if still:
        low = np.full(len(low), np.percentile(low, 20))
    hips = hips.copy(); hips[:, 1] += sole - low
    pos = fk(rig, G, hips)
    foot = {S: pos[S + "Foot"].copy() for S in ("Left", "Right")}
    if still:      # a foot that stays, stays
        for S in foot:
            foot[S] = smooth(foot[S], 9)
        L = {S: np.linalg.norm(rig.rest[S + "UpLeg"][:3, 3] - rig.rest[S + "Leg"][:3, 3]) + np.linalg.norm(rig.rest[S + "Leg"][:3, 3] - rig.rest[S + "Foot"][:3, 3]) for S in foot}
        up = []
        for S in foot:
            d = pos[S + "UpLeg"] - foot[S]
            up.append(np.sqrt(np.maximum((L[S] * straight) ** 2 - d[:, 0] ** 2 - d[:, 2] ** 2, 0)) - d[:, 1])
        hips[:, 1] += smooth(np.clip(np.min(up, 0), -.05, .12)[:, None], 21)[:, 0]
        pos = fk(rig, G, hips)
    for S in foot:
        a, m, e = pos[S + "UpLeg"], pos[S + "Leg"], pos[S + "Foot"]
        l1, l2 = np.linalg.norm(m - a, axis=1), np.linalg.norm(e - m, axis=1)
        d = foot[S] - a; D = np.clip(np.linalg.norm(d, axis=1), .1, (l1 + l2) * .9995); u = d / np.linalg.norm(d, axis=1)[:, None]
        h = (m - a) + np.array([0, 0, .06]); h -= u * (h * u).sum(1)[:, None]; h /= np.linalg.norm(h, axis=1)[:, None]
        x = (l1 ** 2 - l2 ** 2 + D ** 2) / (2 * D); y = np.sqrt(np.maximum(l1 ** 2 - x ** 2, 0))
        knee = a + u * x[:, None] + h * y[:, None]
        for f in range(len(a)):
            G[S + "UpLeg"][f] = turn(m[f] - a[f], knee[f] - a[f]) @ G[S + "UpLeg"][f]
            G[S + "Leg"][f] = turn(e[f] - m[f], a[f] + u[f] * D[f] - knee[f]) @ G[S + "Leg"][f]
        if still:      # soles flat
            for n in ("Foot", "ToeBase"):
                R = rig.rest[S + n][:3, :3]
                w = np.array([(q @ R.T)[:, 2] for q in G[S + n]])
                t = np.median(np.arctan2(w[:, 0], w[:, 2]))
                G[S + n][:] = about_y(t) @ R
    return hips


def on_hips(rig, G, hips):
    """Hands that rest on the hips rest on these hips: this body's are not where the actor's were."""
    pos = fk(rig, G, hips)
    side, up, fro = (.163, .085, .012) if rig.sex == "Female" else (.168, .10, .015)
    for S, m in (("Left", 1), ("Right", -1)):
        H = np.array([g @ rig.rest["Hips"][:3, :3].T for g in G["Hips"]])
        to = pos["Hips"] + H @ np.array([m * side, up, fro])
        a, b, c = pos[S + "Arm"], pos[S + "ForeArm"], pos[S + "Hand"]
        d = np.linalg.norm(c - to, axis=1)
        w = np.clip((.26 - d) / .10, 0, 1); w = smooth((w * w * (3 - 2 * w))[:, None], 7)[:, 0]
        if w.max() < .05:
            continue
        for f in range(len(a)):
            t = c[f] * (1 - w[f]) + to[f] * w[f]
            l1, l2 = np.linalg.norm(b[f] - a[f]), np.linalg.norm(c[f] - b[f])
            D = np.clip(np.linalg.norm(t - a[f]), .1, (l1 + l2) * .998); u = (t - a[f]) / np.linalg.norm(t - a[f])
            h = b[f] - a[f] + w[f] * np.array([m * .10, 0, -.04]); h -= u * (h @ u); h /= np.linalg.norm(h)
            x = (l1 ** 2 - l2 ** 2 + D ** 2) / (2 * D); e = a[f] + u * x + h * np.sqrt(max(l1 ** 2 - x ** 2, 0))
            G[S + "Arm"][f] = turn(b[f] - a[f], e - a[f]) @ G[S + "Arm"][f]
            G[S + "ForeArm"][f] = turn(c[f] - b[f], a[f] + u * D - e) @ G[S + "ForeArm"][f]
            y = H[f] @ np.array([-m * .30, -.52, .80]); y /= np.linalg.norm(y)      # fingers forward and down, palm on the hip
            z = H[f] @ np.array([-m, -.1, 0.0]); z -= y * (z @ y); z /= np.linalg.norm(z)
            G[S + "Hand"][f] = slerped(G[S + "Hand"][f:f + 1], np.stack([np.cross(y, z), y, z], 1)[None], w[f])[0]


def local(rig, G):
    out = {}
    for n in G:
        i = rig.index[n]; p = rig.parents[i]
        L = G[n] if p < 0 else np.transpose(G[rig.names[p]], (0, 2, 1)) @ G[n]
        q = np.array([mat_quat(x) for x in L])
        for f in range(1, len(q)):
            if q[f] @ q[f - 1] < 0:
                q[f] = -q[f]
        out[i] = q
    return out


def thumb_in(rig, S):
    """How the first joint of the thumb turns to lay it along the forefinger."""
    h = rig.rest[S + "Hand"]
    at = lambda b: rig.rest[S + "Hand" + b][:3, 3]
    m = 1 if S == "Right" else -1
    tip = at("Thumb3") + (at("Thumb3") - at("Thumb2")) * .9 - at("Thumb1")
    palm = np.cross(at("Pinky1") - at("Index1"), at("Middle1") - h[:3, 3]); palm *= m / np.linalg.norm(palm)
    to = at("Index1") * .45 + at("Index2") * .55 + palm * .020 - at("Thumb1")
    v = np.cross(tip, to); a = np.arctan2(np.linalg.norm(v), tip @ to) * .75
    w = around(v / np.linalg.norm(v), a)      # in the world of the rest pose
    p = rig.rest[S + "Hand"][:3, :3]
    return p.T @ w @ rig.rest[S + "HandThumb1"][:3, :3]


def fingers(rig, n):
    out = {}
    for S in ("Left", "Right"):
        for f, a in FINGERS.items():
            for j, w in enumerate((1.0, 1.25, .8)):
                b = "%sHand%s%d" % (S, f, j + 1)
                i = rig.index[b]
                p = rig.names[rig.parents[i]]
                q = mat_quat(rig.rest[p][:3, :3].T @ rig.rest[b][:3, :3] @ rx(a * w))
                if f == "Thumb" and j == 0:
                    q = mat_quat(thumb_in(rig, S))
                out[i] = np.tile(q, (n, 1))
    return out


def closed(rots, hips, n):
    """The first n frames were taken before the loop: the end flows into them."""
    w = (np.arange(1, n + 1) / (n + 1))[:, None]; w = w * w * (3 - 2 * w)
    for i, q in rots.items():
        a, z = q[:n], q[-n:]
        a = np.where((a * z).sum(1, keepdims=True) < 0, -a, a)
        rots[i] = np.concatenate([q[n:-n], clips.slerp(z, a, w)])
        rots[i] = np.concatenate([rots[i], rots[i][:1] * np.sign((rots[i][:1] * rots[i][-1:]).sum())])
    h = np.concatenate([hips[n:-n], hips[-n:] * (1 - w) + hips[:n] * w])
    return rots, np.concatenate([h, h[:1]])


FPS = 15


def cut(b, lo, hi, secs):
    """The best loop inside the frames given."""
    st = 120 // FPS
    c = Bvh.__new__(Bvh); c.__dict__.update(b.__dict__)
    lo, hi = max(lo, 121), min(hi, b.n - 1)
    keep = [o for o in loops(b, secs, best=60) if o[3] >= lo and o[4] <= hi] or loops(b, secs, best=1)
    return int(keep[0][3]), int(keep[0][4]), keep[0]


def stand(out, rig, name, what):
    b = bvh(what[0])
    i, j, how = cut(b, *what[1:])
    n = int(1.2 * FPS)
    fr = np.clip(np.arange(i - n * 8, j, 8), 1, b.n - 1)
    G, hips, _ = carry(b, fr, rig)
    for k in G:      # recordings tremble a little
        G[k] = tidy(G[k])
    upright(rig, G, name)
    hips = plant(rig, G, smooth(hips, 5), straight=.965 if name.startswith("Guard") else .990)
    if name in ("Stand_Hip", "Stand_Hips", "Stand_Strong"):
        on_hips(rig, G, hips)
    rots, hips = closed(local(rig, G), hips, n)
    m = len(hips)
    rots.update(fingers(rig, m))
    out.clip(name, np.arange(m) / FPS, rots, hips)
    print("  %-15s %s %5d-%5d %.1f s  ends %.2f apart, feet move %.2f m" % (name, what[0], i, j, (j - i) / 120, how[1], how[2]))


def steps(b, secs=(.8, 2.0), first=121):
    """The two steps, from left to left, that end most as they began, straight on and at a pace."""
    fr = np.arange(first, b.n - 4, 4)      # 30 a second
    W, at = b.pose(fr)
    ix = [b.names.index(n) for n in ("LeftFoot", "RightFoot", "LeftToeBase", "RightToeBase", "LeftHand", "RightHand", "Head", "LeftLeg", "RightLeg", "Hips")]
    hip = at[:, ix[-1]]
    q = at[:, ix] - hip[:, None] * [1, 0, 1]
    q = np.concatenate([q, np.gradient(q, axis=0) * 30 * .15], 1)
    best = []
    for i in range(1 if first < 121 else 6, len(fr) - int(secs[0] * 30)):
        for j in range(i + int(secs[0] * 30), min(i + int(secs[1] * 30), len(fr) - 1)):
            d = hip[j] - hip[i]; far = np.hypot(d[0], d[2]); v = far / (j - i) * 30
            if v < .3:
                continue
            mid = hip[i:j] - hip[i]; off = np.abs(mid[:, 0] * d[2] - mid[:, 2] * d[0]).max() / far
            z = (q[i:j, 0] - q[i:j, 1])[:, [0, 2]] @ (d[[0, 2]] / far)      # one foot before the other, and the other before the one
            if min(z.max(), -z.min()) < .12 * hip[i, 1]:
                continue
            best.append((np.linalg.norm(q[j] - q[i], axis=1).mean() + max(off - .03 * hip[i, 1], 0) * 1.5, i, j))
    if not best:
        return None
    s, i, j = min(best)
    return int(fr[i]), int(fr[j]), s


def walk(out, rig, name, rec):
    b = bvh(rec)
    run = name.startswith("Run")
    i, j, how = steps(b, (.55, .95), 9) if run else steps(b)
    n, st, fps = 7, 4, 30
    fr = np.clip(np.arange(i - n * st, j, st), 1, b.n - 1)
    G, hips, _ = carry(b, fr, rig)
    d = (hips[-1] - hips[n]) / (len(hips) - 1 - n) * [1, 0, 1]      # what they go forward in a frame
    R = about_y(-np.arctan2(d[0], d[2]))
    for k in G:
        G[k] = R @ tidy(G[k])
    hips = (hips - np.arange(len(hips))[:, None] * d) @ R.T
    hips[:, [0, 2]] -= hips[n:, [0, 2]].mean(0)
    upright(rig, G, name)
    pos = fk(rig, G, hips)
    toe = rig.rest["LeftToeBase"][1, 3]
    low = np.min([pos[S + "ToeBase"][:, 1] for S in ("Left", "Right")], 0) - toe
    heel = np.min([pos[S + "Foot"][:, 1] for S in ("Left", "Right")], 0) - rig.rest["LeftFoot"][1, 3]
    low = np.minimum(low, heel)      # a walk always has a foot down, a run flies between
    hips[:, 1] -= np.percentile(low, 5) if run else smooth(low[:, None], 5)[:, 0]
    rots, hips = closed(local(rig, G), hips, n)
    m = len(hips)
    rots.update(fingers(rig, m))
    out.clip(name, np.arange(m) / fps, rots, hips)
    print("  %-15s %s %5d-%5d %.2f s, %.2f m/s, ends %.3f apart" % (name, rec, i, j, (m - 1) / fps, np.hypot(d[0], d[2]) * fps, how))
    return round(float(np.hypot(d[0], d[2]) * fps), 2)


def tidy(G, n=3):
    U = smooth(G.reshape(len(G), 9), n).reshape(-1, 3, 3)
    u, _, v = np.linalg.svd(U)
    return u @ v


_b = {}


def bvh(n):
    if n not in _b:
        _b[n] = Bvh(n)
    return _b[n]


def build(sex, only=None):
    import mesh as M
    from body import load, OUT
    _, rig, ms = load(sex)
    out = rig.start()
    tiny = M.compact(ms["eyes"], np.arange(1)); tiny["mat"] = "None"      # a mesh, or no skeleton comes in
    out.mesh("None", [tiny], rig.binds())
    print(sex)
    for name, what in {**STANDS, **TALKS, **GUARDS}.items():
        stand(out, rig, name, what)
    print("  paces", {name: walk(out, rig, name, rec) for name, rec in WALKS.items()})
    out.save("%s/Stands_%s.glb" % (OUT, sex))


if __name__ == "__main__":
    if sys.argv[1:2] == ["find"]:
        for name in sys.argv[3:]:
            b = Bvh(name)
            for o in loops(b, float(sys.argv[2])):
                print("%s  %6d %6d  %.1fs  score %.3f close %.3f feet %.2f" % (name, o[3], o[4], (o[4] - o[3]) / 120, *o[:3]))
        sys.exit()
    for sex in ("Female", "Male"):
        build(sex)
