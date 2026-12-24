"""Small glTF reader and GLB writer (numpy only) for the character build."""
import base64, io, json, os, struct
import numpy as np

CT = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def quat_mat(q):
    x, y, z, w = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def mat_quat(m):
    m = np.asarray(m, float)
    t = np.trace(m)
    if t > 0:
        s = np.sqrt(t + 1) * 2
        q = [(m[2, 1] - m[1, 2]) / s, (m[0, 2] - m[2, 0]) / s, (m[1, 0] - m[0, 1]) / s, s / 4]
    else:
        i = int(np.argmax(np.diag(m)))
        j, k = (i + 1) % 3, (i + 2) % 3
        s = np.sqrt(max(1e-12, 1 + m[i, i] - m[j, j] - m[k, k])) * 2
        q = [0, 0, 0, (m[k, j] - m[j, k]) / s]
        q[i], q[j], q[k] = s / 4, (m[j, i] + m[i, j]) / s, (m[k, i] + m[i, k]) / s
    q = np.array(q)
    return q / np.linalg.norm(q)


class Gltf:
    def __init__(self, path):
        self.dir = os.path.dirname(path)
        raw = open(path, "rb").read()
        if raw[:4] == b"glTF":
            n = struct.unpack("<I", raw[12:16])[0]
            self.j = json.loads(raw[20:20 + n])
            self.bufs = [raw[28 + n:]]
        else:
            self.j = json.loads(raw)
            self.bufs = [base64.b64decode(b["uri"].split(",")[1]) if b["uri"].startswith("data:")
                         else open(os.path.join(self.dir, b["uri"].replace("%20", " ")), "rb").read() for b in self.j["buffers"]]
        self.parent = {}
        for i, n in enumerate(self.j["nodes"]):
            for c in n.get("children", []):
                self.parent[c] = i

    def acc(self, i):
        a = self.j["accessors"][i]
        dt, nc = np.dtype(CT[a["componentType"]]), NC[a["type"]]
        out = np.zeros((a["count"], nc), dt)
        if "bufferView" in a:
            out = self._view(a["bufferView"], a.get("byteOffset", 0), a["count"], dt, nc).copy()
        if "sparse" in a:
            s = a["sparse"]
            ix = self._view(s["indices"]["bufferView"], s["indices"].get("byteOffset", 0), s["count"], np.dtype(CT[s["indices"]["componentType"]]), 1)[:, 0]
            out[ix] = self._view(s["values"]["bufferView"], s["values"].get("byteOffset", 0), s["count"], dt, nc)
        if a.get("normalized"):
            out = out.astype(np.float64) / np.iinfo(dt).max
        return out

    def _view(self, v, off, count, dt, nc):
        b = self.j["bufferViews"][v]
        o = b.get("byteOffset", 0) + off
        st = b.get("byteStride", 0) or dt.itemsize * nc
        raw = np.frombuffer(self.bufs[b.get("buffer", 0)], np.uint8, count=st * (count - 1) + dt.itemsize * nc, offset=o)
        ix = np.arange(count)[:, None] * st + np.arange(dt.itemsize * nc)[None]
        return raw[ix].reshape(-1).view(dt).reshape(count, nc)

    def local(self, i):
        n = self.j["nodes"][i]
        if "matrix" in n:
            return np.array(n["matrix"], float).reshape(4, 4).T
        m = np.eye(4)
        m[:3, :3] = quat_mat(n.get("rotation", [0, 0, 0, 1])) * np.array(n.get("scale", [1, 1, 1]))[None]
        m[:3, 3] = n.get("translation", [0, 0, 0])
        return m

    def world(self, i):
        m = self.local(i)
        return self.world(self.parent[i]) @ m if i in self.parent else m

    def image(self, i):
        from PIL import Image
        im = self.j["images"][i]
        if "uri" in im:
            return Image.open(os.path.join(self.dir, im["uri"].replace("%20", " ")))
        b = self.j["bufferViews"][im["bufferView"]]
        o = b.get("byteOffset", 0)
        return Image.open(io.BytesIO(self.bufs[0][o:o + b["byteLength"]]))

    def meshes(self):
        """Every mesh primitive as a dict: name, mat, v, n, uv, f, joints (names), j (n,4), w (n,4), keys {name: dv}, ibm {name: 4x4}."""
        out = []
        for ni, node in enumerate(self.j["nodes"]):
            if "mesh" not in node:
                continue
            me = self.j["meshes"][node["mesh"]]
            names = (me.get("extras") or {}).get("targetNames", [])
            for p in me["primitives"]:
                at = p["attributes"]
                d = {"name": me["name"], "node": node.get("name", me["name"]), "v": self.acc(at["POSITION"]).astype(float), "f": self.acc(p["indices"]).reshape(-1, 3).astype(int)}
                d["n"] = self.acc(at["NORMAL"]).astype(float) if "NORMAL" in at else None
                d["uv"] = self.acc(at["TEXCOORD_0"]).astype(float) if "TEXCOORD_0" in at else np.zeros((len(d["v"]), 2))
                d["mat"] = self.j["materials"][p["material"]] if "material" in p else {"name": "none"}
                d["keys"] = {(names[k] if k < len(names) else "key%d" % k): self.acc(t["POSITION"]).astype(float) for k, t in enumerate(p.get("targets", []))}
                if "skin" in node:
                    sk = self.j["skins"][node["skin"]]
                    ib = self.acc(sk["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1).astype(float)
                    d["joints"] = [self.j["nodes"][i]["name"] for i in sk["joints"]]
                    d["ibm"] = ib
                    jj, ww = [self.acc(at["JOINTS_0"]).astype(int)], [self.acc(at["WEIGHTS_0"]).astype(float)]
                    if "JOINTS_1" in at:
                        jj.append(self.acc(at["JOINTS_1"]).astype(int)); ww.append(self.acc(at["WEIGHTS_1"]).astype(float))
                    jj, ww = np.concatenate(jj, 1), np.concatenate(ww, 1)
                    o = np.argsort(-ww, 1)[:, :4]
                    d["j"], d["w"] = np.take_along_axis(jj, o, 1), np.take_along_axis(ww, o, 1)
                    d["w"] /= np.maximum(d["w"].sum(1, keepdims=True), 1e-9)
                else:
                    m = self.world(ni)
                    d["v"] = d["v"] @ m[:3, :3].T + m[:3, 3]
                out.append(d)
        return out


class Glb:
    """Writes one skinned character file: a skeleton, meshes with face shapes, and clips."""

    def __init__(self):
        self.bin = bytearray()
        self.j = {"asset": {"version": "2.0", "generator": "ashfall people"}, "scene": 0, "scenes": [{"nodes": []}], "nodes": [],
                  "accessors": [], "bufferViews": [], "meshes": [], "materials": [], "skins": [], "animations": []}
        self.mats = {}

    def acc(self, a, kind, target=None, minmax=False):
        a = np.ascontiguousarray(a)
        while len(self.bin) % 4:
            self.bin.append(0)
        v = {"buffer": 0, "byteOffset": len(self.bin), "byteLength": a.nbytes}
        if target:
            v["target"] = target
        self.bin += a.tobytes()
        self.j["bufferViews"].append(v)
        ct = {np.dtype(t): c for c, t in CT.items()}[a.dtype]
        d = {"bufferView": len(self.j["bufferViews"]) - 1, "componentType": ct, "count": len(a), "type": kind}
        if minmax:
            d["min"], d["max"] = np.atleast_1d(a.min(0)).tolist(), np.atleast_1d(a.max(0)).tolist()
        self.j["accessors"].append(d)
        return len(self.j["accessors"]) - 1

    def skeleton(self, names, parents, rest):
        """rest: global 4x4 per bone."""
        self.names, base = names, len(self.j["nodes"])
        self.bone0 = base
        for i, n in enumerate(names):
            loc = rest[i] if parents[i] < 0 else np.linalg.inv(rest[parents[i]]) @ rest[i]
            self.j["nodes"].append({"name": n, "translation": loc[:3, 3].tolist(), "rotation": mat_quat(loc[:3, :3]).tolist()})
        for i, p in enumerate(parents):
            if p >= 0:
                self.j["nodes"][base + p].setdefault("children", []).append(base + i)
        roots = [base + i for i, p in enumerate(parents) if p < 0]
        self.j["nodes"].append({"name": "Rig", "children": roots})
        self.rig = len(self.j["nodes"]) - 1
        self.j["scenes"][0]["nodes"].append(self.rig)

    def mesh(self, name, prims, ibm):
        """prims: dicts with v n uv f j w mat, keys {name: dv}; ibm (bones,4,4)."""
        sk = {"joints": [self.bone0 + i for i in range(len(self.names))], "skeleton": self.bone0,
              "inverseBindMatrices": self.acc(np.asarray(ibm, np.float32).transpose(0, 2, 1).reshape(-1, 16), "MAT4")}
        self.j["skins"].append(sk)
        out, keys = [], []
        for p in prims:
            if p["mat"] not in self.mats:
                self.mats[p["mat"]] = len(self.j["materials"])
                self.j["materials"].append({"name": p["mat"], "pbrMetallicRoughness": {"metallicFactor": 0.0, "roughnessFactor": 0.8}})
            w = p["w"] / p["w"].sum(1, keepdims=True)
            q = {"attributes": {"POSITION": self.acc(p["v"].astype(np.float32), "VEC3", 34962, True), "NORMAL": self.acc(p["n"].astype(np.float32), "VEC3", 34962),
                 "TEXCOORD_0": self.acc(p["uv"].astype(np.float32), "VEC2", 34962), "JOINTS_0": self.acc(p["j"].astype(np.uint8), "VEC4", 34962),
                 "WEIGHTS_0": self.acc(w.astype(np.float32), "VEC4", 34962)}, "material": self.mats[p["mat"]], "mode": 4,
                 "indices": self.acc(p["f"].astype(np.uint32).ravel(), "SCALAR", 34963)}
            if "c" in p:
                q["attributes"]["COLOR_0"] = self.acc(p["c"].astype(np.float32), "VEC4", 34962)
            keys = list(p.get("keys", {}))
            if keys:
                q["targets"] = []
                for k in keys:
                    t = {"POSITION": self.acc(p["keys"][k].astype(np.float32), "VEC3", None, True)}
                    if "nkeys" in p:
                        t["NORMAL"] = self.acc(p["nkeys"][k].astype(np.float32), "VEC3")
                    q["targets"].append(t)
            out.append(q)
        me = {"name": name, "primitives": out}
        if keys:
            me["extras"], me["weights"] = {"targetNames": keys}, [0.0] * len(keys)
        self.j["meshes"].append(me)
        self.j["nodes"].append({"name": name, "mesh": len(self.j["meshes"]) - 1, "skin": len(self.j["skins"]) - 1})
        self.j["scenes"][0]["nodes"].append(len(self.j["nodes"]) - 1)

    def clip(self, name, times, rots, hips=None):
        """rots {bone index: (n,4)}, hips (n,3) for bone 0."""
        t = self.acc(np.asarray(times, np.float32), "SCALAR", None, True)
        a = {"name": name, "samplers": [], "channels": []}
        def add(i, path, arr, kind):
            a["samplers"].append({"input": t, "output": self.acc(arr.astype(np.float32), kind), "interpolation": "LINEAR"})
            a["channels"].append({"sampler": len(a["samplers"]) - 1, "target": {"node": self.bone0 + i, "path": path}})
        for i, q in rots.items():
            add(i, "rotation", q, "VEC4")
        if hips is not None:
            add(0, "translation", hips, "VEC3")
        self.j["animations"].append(a)

    def save(self, path):
        while len(self.bin) % 4:
            self.bin.append(0)
        j = {k: v for k, v in self.j.items() if v != []}
        j["buffers"] = [{"byteLength": len(self.bin)}]
        s = json.dumps(j, separators=(",", ":")).encode()
        s += b" " * (-len(s) % 4)
        open(path, "wb").write(struct.pack("<4sII", b"glTF", 2, 28 + len(s) + len(self.bin)) + struct.pack("<I4s", len(s), b"JSON") + s + struct.pack("<I4s", len(self.bin), b"BIN\0") + bytes(self.bin))
