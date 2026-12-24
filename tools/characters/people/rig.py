"""Puts the Quaternius characters (CC0) on the game's own skeleton: the same bone names and bone
axes the game's clips, poses and weapons were made for, at the proportions of the pack's bodies.
Nothing is bent into shape: the meshes stay as modelled and only their bind matrices change."""
import json, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gltf import Gltf, Glb, quat_mat, mat_quat

HERE = os.path.dirname(os.path.abspath(__file__))
P = "mixamorig_"
MAP = {"pelvis": "Hips", "spine_01": "Spine", "spine_02": "Spine1", "spine_03": "Spine2", "neck_01": "Neck", "Head": "Head"}
for s, S in (("l", "Left"), ("r", "Right")):
    MAP.update({"clavicle_" + s: S + "Shoulder", "upperarm_" + s: S + "Arm", "lowerarm_" + s: S + "ForeArm", "hand_" + s: S + "Hand",
                "thigh_" + s: S + "UpLeg", "calf_" + s: S + "Leg", "foot_" + s: S + "Foot", "ball_" + s: S + "ToeBase"})
    for f, F in (("thumb", "Thumb"), ("index", "Index"), ("middle", "Middle"), ("ring", "Ring"), ("pinky", "Pinky")):
        for k in (1, 2, 3):
            MAP["%s_0%d_%s" % (f, k, s)] = "%sHand%s%d" % (S, F, k)
SAME = {"root": "pelvis"}   # bones the game doesn't have: whose movement they follow
for s in "lr":
    SAME["ball_leaf_" + s] = "ball_" + s
    for f in ("thumb", "index", "middle", "ring", "pinky"):
        SAME["%s_04_leaf_%s" % (f, s)] = "%s_03_%s" % (f, s)
TAIL = ["Tail1", "Tail2", "Tail3", "Tail4", "Tail5"]
norm = lambda v: v / np.linalg.norm(v)


def turn(a, b):
    """Shortest rotation taking direction a to b."""
    a, b = norm(a), norm(b)
    v, c = np.cross(a, b), float(a @ b)
    k = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + k + k @ k / (1 + c)


def frame(y, x):
    y = norm(y); z = norm(np.cross(x, y))
    return np.stack([np.cross(y, z), y, z], 1)


def rest_of(g):
    s = g.j["skins"][0]
    ib = g.acc(s["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1).astype(float)
    return {g.j["nodes"][i]["name"]: np.linalg.inv(m) for i, m in zip(s["joints"], ib)}


class Rig:
    """The game skeleton for one sex. rest[name]: global 4x4. turned[pack bone]: how that part of the
    body is turned between the pack's T-pose and the game's rest pose."""

    def __init__(self, sex, body):
        old = json.load(open(HERE + "/rest_%s.json" % sex.lower()))
        self.old = {k: np.array(v) for k, v in old.items()}
        self.pack = rest_of(body)
        self.sex = sex
        o = lambda n: self.old[n][:3, 3]
        k = lambda n: self.pack[n][:3, 3]
        D = {n: np.eye(3) for n in MAP}
        for s, S in (("l", "Left"), ("r", "Right")):
            up, lo = o(S + "ForeArm") - o(S + "Arm"), o(S + "Hand") - o(S + "ForeArm")
            hinge = np.cross(up, lo)
            pu, pl = k("lowerarm_" + s) - k("upperarm_" + s), k("hand_" + s) - k("lowerarm_" + s)
            ph = np.cross(pu, [0, 0, 1.0])
            D["upperarm_" + s] = frame(up, hinge) @ frame(pu, ph).T
            D["lowerarm_" + s] = frame(lo, hinge) @ frame(pl, ph).T
            D["hand_" + s] = frame(o(S + "HandMiddle1") - o(S + "Hand"), o(S + "HandPinky1") - o(S + "HandIndex1")) @ \
                frame(k("middle_01_" + s) - k("hand_" + s), k("pinky_01_" + s) - k("index_01_" + s)).T
            for f in ("thumb", "index", "middle", "ring", "pinky"):
                was = D["hand_" + s]
                for i in (1, 2, 3):
                    b = "%s_0%d_%s" % (f, i, s)
                    if i < 3:
                        d0 = k("%s_0%d_%s" % (f, i + 1, s)) - k(b)
                        d1 = o(MAP["%s_0%d_%s" % (f, i + 1, s)]) - o(MAP[b])
                        was = turn(was @ d0, d1) @ was
                    D[b] = was
            D["thigh_" + s] = turn(k("calf_" + s) - k("thigh_" + s), o(S + "Leg") - o(S + "UpLeg"))
            t = D["thigh_" + s]
            D["calf_" + s] = turn(t @ (k("foot_" + s) - k("calf_" + s)), o(S + "Foot") - o(S + "Leg")) @ t
        self.turned = D
        # joint positions by walking down the chain
        self.names, self.parents, self.rest = [], [], {}
        par = {body.j["nodes"][c]["name"]: body.j["nodes"][p]["name"] for c, p in body.parent.items()}
        at = {}
        for n in [body.j["nodes"][i]["name"] for i in body.j["skins"][0]["joints"]]:
            if n not in MAP:
                continue
            p = par[n]
            if p in MAP:
                at[n] = at[p] + D[p] @ (k(n) - k(p))
                self.parents.append(self.names.index(MAP[p]))
            else:
                at[n] = k(n).copy()
                self.parents.append(-1)
            self.names.append(MAP[n])
            m = np.eye(4)
            m[:3, :3], m[:3, 3] = self.old[MAP[n]][:3, :3], at[n]
            self.rest[MAP[n]] = m
        drop = k("foot_l")[1] - at["foot_l"][1]   # the legs stand a little apart: back down to the ground
        for n in self.names:
            self.rest[n][1, 3] += drop
        self.at = {n: a + [0, drop, 0] for n, a in at.items()}
        for i, n in enumerate(TAIL):
            m = np.eye(4)
            b = self.rest["Hips"][:3, 3]
            m[:3, :3] = frame(np.array([0, -.75, -.66]) if i == 0 else np.array([0, -.9, -.44]), np.array([1.0, 0, 0]))
            m[:3, 3] = b + [0, .04, -.075] + np.array([0, -.105, -.07]) * i
            self.rest[n] = m
            self.names.append(n)
            self.parents.append(0 if i == 0 else len(self.names) - 2)
        self.index = {n: i for i, n in enumerate(self.names)}

    def bind(self, pack_bone, own_rest=None):
        """Matrix from a mesh as modelled to the game bone's space."""
        r = (own_rest or self.pack)[pack_bone]
        m = np.eye(4)
        g = self.rest[MAP[pack_bone]][:3, :3]
        m[:3, :3] = g.T @ self.turned[pack_bone]
        m[:3, 3] = -m[:3, :3] @ r[:3, 3]
        return m

    def binds(self, own_rest=None):
        back = {v: k for k, v in MAP.items()}
        return np.array([self.bind(back[n], own_rest) if n in back else np.linalg.inv(self.rest[n]) for n in self.names])

    def weights(self, d):
        """The mesh's joints and weights in game bones."""
        lut = np.array([self.index[MAP[SAME.get(n, n)]] for n in d["joints"]])
        return lut[d["j"]], d["w"]

    def posed(self, v, j, w, ibm):
        """Where the vertices are in the game's rest pose (for looking and fitting)."""
        M = np.array([self.rest[n] for n in self.names]) @ ibm
        vh = np.c_[v, np.ones(len(v))]
        return np.einsum("nk,nkab,nb->na", w, M[j], vh)[:, :3]

    def start(self):
        g = Glb()
        g.skeleton([n if n in TAIL else P + n for n in self.names], self.parents, [self.rest[n] for n in self.names])
        return g
