"""The people's belt was cut out of the body at waist height, where the hands hang: it also left a band round each hand.
Takes those triangles out of the index list (points, weights and blend shapes stay as they are).
  python3 belt_waist.py assets/models/people/parts/belt_female.glb assets/models/people/parts/belt_male.glb     safe to run again"""
import json, struct, sys
import numpy as np

CT = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}; NC = {"SCALAR": 1, "VEC4": 4}
for path in sys.argv[1:]:
    b = bytearray(open(path, "rb").read()); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); base = 28 + n
    def acc(i):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; o = base + v.get("byteOffset", 0) + a.get("byteOffset", 0)
        return np.frombuffer(b, CT[a["componentType"]], a["count"] * NC[a["type"]], o).reshape(-1, NC[a["type"]]).copy(), o
    names = [j["nodes"][k]["name"] for k in j["skins"][0]["joints"]]; arm = [i for i, x in enumerate(names) if x.split(".")[0] in ("forearm", "hand", "fingers", "thumb")]
    pr = j["meshes"][0]["primitives"][0]; W = acc(pr["attributes"]["WEIGHTS_0"])[0].astype(float); J = acc(pr["attributes"]["JOINTS_0"])[0]; T, o = acc(pr["indices"]); T = T.reshape(-1, 3)
    on = (np.isin(J, arm) * W).sum(1) / W.sum(1); keep = T[on[T].mean(1) < 0.5]; print(path, len(T), "->", len(keep), "triangles")
    b[o:o + keep.nbytes] = keep.tobytes(); j["accessors"][pr["indices"]]["count"] = keep.size
    js = json.dumps(j, separators=(",", ":")).encode(); js += b" " * (-len(js) % 4); body = bytes(b[base:])
    open(path, "wb").write(b"glTF" + struct.pack("<II", 2, 28 + len(js) + len(body)) + struct.pack("<I", len(js)) + b"JSON" + js + struct.pack("<I", len(body)) + b"BIN\0" + body)
