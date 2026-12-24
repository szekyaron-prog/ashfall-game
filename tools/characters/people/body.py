"""The pack's male or female body in pieces the clothes can cover: head, chest, arms, forearms,
hands, legs, feet. Writes Body_{Sex}.glb and Moves_{Sex}.glb."""
import os, sys
import numpy as np
from gltf import Gltf
from rig import Rig, P
import mesh as M, clips

PACK = os.environ.get("PACKS", "/tmp/packs")
OUT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../assets/characters"))


def find(name, part=""):
    for r, _, fs in os.walk(PACK):
        if name in fs and part in r and "Origin at 0" not in r:
            return os.path.join(r, name)
    raise FileNotFoundError(name)


def load(sex):
    g = Gltf(find("Superhero_%s_FullBody.gltf" % sex))
    rig = Rig(sex, g)
    ms = {}
    for d in g.meshes():
        mat = d["mat"]["name"]
        d["j"], d["w"] = rig.weights(d)
        ms["eyes" if "Eye" in mat else "brows" if "Hair" in mat else "body"] = d
    return g, rig, ms


def pieces(d, rig):
    """Which triangle belongs to which piece."""
    W = M.dense(d["j"], d["w"], len(rig.names))
    own = lambda *names: W[:, [i for i, n in enumerate(rig.names) if any(n == x or (x.endswith("*") and n.startswith(x[:-1])) for x in names)]].sum(1)
    v, c = d["v"], d["v"][d["f"]].mean(1)
    f = d["f"]
    tri = lambda a: a[f].mean(1)
    neck = rig.pack["neck_01"][1, 3]
    head = tri(own("Head", "Neck")) > .5
    chest = ~head & (c[:, 1] > neck - .16) & (np.abs(c[:, 0]) < rig.pack["upperarm_l"][0, 3] + .02)   # what an open collar can show
    x = np.abs(c[:, 0])
    elbow, wrist = rig.pack["lowerarm_l"][0, 3], rig.pack["hand_l"][0, 3]
    up = c[:, 1] > neck - .25
    hand = up & (x > wrist - .035)
    fore = up & ~hand & (x > elbow - .03)
    arm = up & ~hand & ~fore & ~chest & ~head & (x > rig.pack["upperarm_l"][0, 3] - .01)
    foot = c[:, 1] < rig.pack["foot_l"][1, 3] + .06
    leg = ~foot & (c[:, 1] < rig.pack["pelvis"][1, 3] - .02) & (tri(own("LeftUpLeg", "RightUpLeg", "LeftLeg", "RightLeg")) > .4)
    kind = np.full(len(f), "Trunk", dtype=object)
    for n, k in (("Leg", leg), ("Foot", foot), ("Arm", arm), ("Fore", fore), ("Hand", hand), ("Chest", chest), ("Head", head)):
        kind[k] = n
    return kind


def cut(d, rig):
    """The whole body one Loop step smoother, and the piece of every triangle. The part of the neck
    whose texture lies outside the head's corner of the atlas is a piece of its own."""
    kind = pieces(d, rig)
    uv = d["uv"][d["f"]]
    kind[(kind == "Head") & ((uv > .5).any((1, 2)))] = "Neck"
    big = M.subdivide(d, len(rig.names))
    return big, np.tile(kind, 4)


if __name__ == "__main__":
    import json, heads
    what = sys.argv[1:] or ["body", "head", "moves"]
    fits = {}
    for sex in ("Male", "Female"):
        g, rig, ms = load(sex)
        ibm = rig.binds()
        whole, kind = cut(ms["body"], rig)
        if "body" in what:
            out = rig.start()
            for k in ("Chest", "Arm", "Fore", "Hand", "Trunk", "Leg", "Foot"):
                p = M.compact(whole, kind == k)
                p["mat"] = "Skin"
                out.mesh(k, [p], ibm)
            out.save(OUT + "/Body_%s.glb" % sex)
        if "head" in what:
            out = rig.start()
            F, _, fits[sex] = heads.build(sex, rig, whole, kind, ms, out, ibm)
            out.save(OUT + "/Head_%s.glb" % sex)
        if "moves" in what:
            mv = rig.start()
            tiny = M.compact(ms["eyes"], np.arange(1)); tiny["mat"] = "None"; mv.mesh("None", [tiny], ibm)
            clips.from_library(Gltf(find("UAL1_Standard.glb")), rig, mv)
            old = "/tmp/oldchars/"
            clips.from_old(Gltf(old + "Body_Human_%s.glb" % sex), rig, mv, {"MeleeAttack": "Swing", "CastSpell": "Cast_Old", "Idle": "Idle_Old1", "Walk": "Walk_Old", "Run": "Run_Old"})
            clips.from_old(Gltf(old + "Anims_%s.glb" % sex), rig, mv, {"Talk": "Talk_Old", "Sneak": "Sneak_Old"})
            mv.save(OUT + "/Moves_%s.glb" % sex)
        v = rig.posed(ms["body"]["v"], ms["body"]["j"], ms["body"]["w"], ibm)
        print(sex, "feet", v[:, 1].min().round(3), "top", v[:, 1].max().round(3))
    if fits:
        json.dump(fits, open(OUT + "/head_fits.json", "w"), separators=(",", ":"))
