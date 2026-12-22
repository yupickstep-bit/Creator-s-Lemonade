"""Lay the long hair on top of the clothes: hair_long's ends hung 0-4 mm around a robe's shoulders, half of them under it, and
showed through in jagged patches. Every point nearer than LIFT to a garment (or under it) moves out along the cloth.
Edits assets/models/people/parts/hair_long_{male,female}.glb in place; run it ONCE on the original part.
  python3 tools/art_kit/scripts/hair_over_cloth.py"""
import json, os, struct
import numpy as np
from scipy.spatial import cKDTree

D = os.path.join(os.path.dirname(__file__), "../../../assets/models/people/parts/"); LIFT = 0.007; MOST = 0.02   # deeper than MOST: hair inside a collar, left there


def read(p):
    b = bytearray(open(p, "rb").read()); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); out = []
    def at(i): a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; assert a["componentType"] == 5126 and "byteStride" not in v; return 28 + n + v.get("byteOffset", 0) + a.get("byteOffset", 0), a
    for m in j["meshes"]:
        for pr in m["primitives"]:
            (o, a), (q, _) = at(pr["attributes"]["POSITION"]), at(pr["attributes"]["NORMAL"]); c = a["count"]
            out.append((o, np.frombuffer(b, "<f4", c * 3, o).reshape(-1, 3).astype(float), np.frombuffer(b, "<f4", c * 3, q).reshape(-1, 3).astype(float)))
    return b, out


for sex in ("male", "female"):
    p = D + "hair_long_%s.glb" % sex; b, H = read(p); C = [q for g in ("shirt", "tunic", "gambeson", "dress", "robe", "robe_divine") for q in read(D + "%s_%s.glb" % (g, sex))[1]]
    for o, P, _ in H:
        P0 = P.copy()
        for _ in range(3):
            for _, Q, N in C: d, i = cKDTree(Q).query(P); s = ((P - Q[i]) * N[i]).sum(1); P += N[i] * (np.maximum(0, LIFT - s) * ((d < 0.03) & (s > LIFT - MOST)))[:, None]
        far = np.linalg.norm(P - P0, axis=1); P = P0 + (P - P0) * np.minimum(1, MOST / np.maximum(far, 1e-9))[:, None]
        mv = np.linalg.norm(P - P0, axis=1); print(sex, "moved", int((mv > 1e-4).sum()), "of", len(P), "by up to %.1f mm" % (mv.max() * 1000)); b[o:o + P.size * 4] = P.astype("<f4").tobytes()
    open(p, "wb").write(b)
