"""The two crowns of the Yornlands, made from models we have (their colours: data/armour_items.json).
varrow_crown: Queen Ysenne's, the Storm Crown in iron. saelith_circlet: High King Edric's, the band of the Sunlit Circlet
without the halo that stands over it, widened to lie over a man's brow and hair.
Run again after a change of those two:   python3 tools/art_kit/scripts/yorn_crowns.py   (then --import)"""
import json, os, shutil, struct
import numpy as np

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../.."))
STORM, IRON, SRC, OUT = [f"{ROOT}/assets/models/armour/{n}.glb" for n in ("stormcrown", "varrow_crown", "sunhalo", "saelith_circlet")]
shutil.copyfile(STORM, IRON)
HALO = 1.78   # metres: everything over this is the halo
WIDER, LONGER, MID = 1.085, 1.175, 0.0425   # across, and from brow to nape round the middle of the head
TYPE = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}

raw = open(SRC, "rb").read()
n = struct.unpack("<I", raw[12:16])[0]
J = json.loads(raw[20:20 + n]); B = raw[28 + n:]

def view(o, typ, k, count): return np.frombuffer(B, TYPE[typ], count * k, J["bufferViews"][o["bufferView"]].get("byteOffset", 0) + o.get("byteOffset", 0)).reshape(-1, k)
def read(i):
    a = J["accessors"][i]; k = WIDE[a["type"]]
    d = view(a, a["componentType"], k, a["count"]) if "bufferView" in a else np.zeros((a["count"], k), TYPE[a["componentType"]])
    q = a.pop("sparse", None)   # (a shape key that moves few points names only those)
    if q: d = d.copy(); d[view(q["indices"], q["indices"]["componentType"], 1, q["count"])[:, 0]] = view(q["values"], a["componentType"], k, q["count"])
    return d

data = {i: read(i) for i in range(len(J["accessors"]))}
for m in J["meshes"]:
    m["name"] = "saelith_circlet"
    for p in m["primitives"]:
        at = p["attributes"]; tri = data[p["indices"]].reshape(-1, 3)
        tri = tri[(data[at["POSITION"]][tri][:, :, 1] < HALO).all(1)]
        keep, new = np.unique(tri, return_inverse=True)
        data[p["indices"]] = new.reshape(-1, 1).astype(TYPE[J["accessors"][p["indices"]]["componentType"]])
        for i in {*at.values(), *(k for t in p.get("targets", []) for k in t.values())}: data[i] = data[i][keep]
        P = data[at["POSITION"]] = data[at["POSITION"]].copy(); P[:, 0] *= WIDER; P[:, 2] = MID + (P[:, 2] - MID) * LONGER
for q in J["nodes"]:
    if q.get("name") == "sunhalo": q["name"] = "saelith_circlet"

out = b""; J["bufferViews"] = [{"buffer": 0} for a in J["accessors"]]
for i, a in enumerate(J["accessors"]):   # one view each
    d = data[i]; a["count"] = len(d); a["bufferView"] = i; a.pop("byteOffset", None)
    if "min" in a: a["min"], a["max"] = d.min(0).tolist(), d.max(0).tolist()
    out += b"\0" * (-len(out) % 4); J["bufferViews"][i].update(byteOffset=len(out), byteLength=d.nbytes); out += d.tobytes()
out += b"\0" * (-len(out) % 4); J["buffers"] = [{"byteLength": len(out)}]
head = json.dumps(J, separators=(",", ":")).encode(); head += b" " * (-len(head) % 4)
with open(OUT, "wb") as f:
    f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(head) + len(out)) + struct.pack("<II", len(head), 0x4E4F534A) + head + struct.pack("<II", len(out), 0x004E4942) + out)
print(OUT, os.path.getsize(OUT))
