"""King Haldor's two pieces of dress, reshaped from finished parts (their skins and shape keys come along):
  beard_long_male.glb   the full beard drawn down to the breastbone in tapering locks, clear of the chest
  mantle_male.glb       the hood's shoulder cape without its hood, thick and shaggy (worn with the people/fur set)
  python3 tools/art_kit/scripts/ruler_parts.py        reads and writes assets/models/people/parts"""
import json, os, struct
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__)); PARTS = os.path.join(HERE, "../../../assets/models/people/parts/")
CT = {5121: ("u1", 1), 5123: ("<u2", 2), 5125: ("<u4", 4), 5126: ("<f4", 4)}; NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def read(path):
    b = open(path, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); bn = b[28 + n:]
    def view(v, off, t, c, w):
        o = j["bufferViews"][v].get("byteOffset", 0) + off; return np.frombuffer(bn, dtype=t, count=c * w, offset=o).reshape(c, w)
    def acc(i):
        a = j["accessors"][i]; t = CT[a["componentType"]][0]; w = NC[a["type"]]
        out = view(a["bufferView"], a.get("byteOffset", 0), t, a["count"], w).copy() if "bufferView" in a else np.zeros((a["count"], w), t)
        if "sparse" in a:
            s = a["sparse"]; I = view(s["indices"]["bufferView"], s["indices"].get("byteOffset", 0), CT[s["indices"]["componentType"]][0], s["count"], 1)[:, 0]
            out[I] = view(s["values"]["bufferView"], s["values"].get("byteOffset", 0), t, s["count"], w)
        return out
    p = j["meshes"][0]["primitives"][0]
    return j, {k: acc(i) for k, i in p["attributes"].items()}, [{k: acc(i) for k, i in t.items()} for t in p["targets"]], acc(p["indices"])[:, 0].reshape(-1, 3).astype(np.uint32), acc(j["skins"][0]["inverseBindMatrices"])


def write(path, j, A, T, tri, ibm, name):
    used = np.unique(tri); back = np.zeros(len(A["POSITION"]), np.uint32); back[used] = np.arange(len(used)); tri = back[tri]
    A = {k: v[used] for k, v in A.items()}; T = [{k: v[used] for k, v in t.items()} for t in T]
    buf = bytearray(); views = []; accs = []
    def put(a, mm=False, tgt=None, sparse=False):
        ty = {1: "SCALAR", 2: "VEC2", 3: "VEC3", 4: "VEC4", 16: "MAT4"}[a.shape[1]]; ct = {"uint8": 5121, "uint16": 5123, "uint32": 5125, "float32": 5126}[a.dtype.name]
        def raw(x, t=None):
            while len(buf) % 4: buf.append(0)
            views.append({"buffer": 0, "byteOffset": len(buf), "byteLength": x.nbytes, **({"target": t} if t else {})}); buf.extend(x.tobytes()); return len(views) - 1
        d = {"componentType": ct, "count": len(a), "type": ty}
        if mm: d["min"] = a.min(0).tolist(); d["max"] = a.max(0).tolist()
        nz = np.nonzero(np.abs(a).max(1) > 1e-6)[0].astype(np.uint16) if sparse else None
        if sparse and len(nz) < len(a) * 0.7:
            if len(nz) == 0: nz = np.zeros(1, np.uint16)
            d["sparse"] = {"count": len(nz), "indices": {"bufferView": raw(nz), "componentType": 5123}, "values": {"bufferView": raw(a[nz])}}
        else: d["bufferView"] = raw(a, tgt)
        accs.append(d); return len(accs) - 1
    j = json.loads(json.dumps(j)); p = j["meshes"][0]["primitives"][0]
    p["attributes"] = {k: put(v, k == "POSITION", 34962) for k, v in A.items()}
    p["targets"] = [{k: put(v, k == "POSITION", None, True) for k, v in t.items()} for t in T]
    p["indices"] = put(tri.reshape(-1, 1).astype(np.uint16), False, 34963); j["skins"][0]["inverseBindMatrices"] = put(ibm)
    while len(buf) % 4: buf.append(0)
    old = j["meshes"][0]["name"]; j["meshes"][0]["name"] = name; j["materials"][0]["name"] = name
    for nd in j["nodes"]:
        if nd.get("mesh") == 0: nd["name"] = name
    j["bufferViews"] = views; j["accessors"] = accs; j["buffers"] = [{"byteLength": len(buf)}]; js = json.dumps(j, separators=(",", ":")).encode(); js += b" " * (-len(js) % 4)
    open(path, "wb").write(b"glTF" + struct.pack("<II", 2, 28 + len(js) + len(buf)) + struct.pack("<I", len(js)) + b"JSON" + js + struct.pack("<I", len(buf)) + b"BIN\0" + bytes(buf))
    print(os.path.basename(path), "from", old, len(used), "points", len(tri), "tris", os.path.getsize(path) // 1024, "KB", A["POSITION"].min(0).round(2), A["POSITION"].max(0).round(2))


def normals(P, tri):
    key = {}; w = np.array([key.setdefault(tuple(q), len(key)) for q in np.round(P, 5).tolist()])     # seams share one normal
    n = np.cross(P[tri[:, 1]] - P[tri[:, 0]], P[tri[:, 2]] - P[tri[:, 0]]); s = np.zeros((len(key), 3))
    for c in range(3): np.add.at(s, w[tri[:, c]], n)
    s /= np.linalg.norm(s, axis=1, keepdims=True) + 1e-12
    return s[w].astype(np.float32)


def front(name, ys, half=0.06):
    """how far out the front of a part stands at each height, near the middle"""
    P = read(PARTS + name)[1]["POSITION"]; P = P[(np.abs(P[:, 0]) < half) & (P[:, 2] > 0)]
    return np.array([P[np.abs(P[:, 1] - y) < 0.03][:, 2].max(initial=0.1) for y in ys])


def beard():
    j, A, T, tri, ibm = read(PARTS + "beard_full_male.glb"); P = A["POSITION"]; Y0 = 1.615; low = P[:, 1].min(); LEN = 0.40
    f = np.clip((Y0 - P[:, 1]) / (Y0 - low), 0, 1); g = f ** 1.25; new = P.copy()
    new[:, 1] = np.where(f > 0, Y0 - g * LEN, P[:, 1])
    bins = np.linspace(0, 1, 15); zc = np.interp(f, bins, [P[np.abs(f - b) < 0.06][:, 2].mean() for b in bins]); hw = np.interp(f, bins, [np.abs(P[np.abs(f - b) < 0.06][:, 0]).max() for b in bins])
    ys = np.linspace(1.15, 1.6, 40); out = np.maximum(np.interp(new[:, 1], ys, np.maximum(front("robe_male.glb", ys), front("tunic_male.glb", ys))), 0.09)
    u = P[:, 0] / hw                                                                                   # -1..1 across
    wide = np.interp(f, [0, 0.25, 0.5, 0.8, 1], [hw.max() * 0.95, 0.082, 0.078, 0.052, 0.014])
    lock = 1 + 0.16 * np.sin(u * 9 + f * 4) * f; s = np.clip(f / 0.3, 0, 1); s = s * s * (3 - 2 * s)
    new[:, 0] = P[:, 0] * (1 - s) + (u * wide * lock + 0.012 * np.sin(f * 7) * f) * s
    thick = np.interp(f, [0, 0.3, 0.7, 1], [1, 0.95, 0.7, 0.25]); th = 0.03
    dz = np.clip((P[:, 2] - zc) / 0.045, -1, 1) * th * thick * (1 + 0.45 * np.cos(u * 11 + f * 5) * f)
    new[:, 2] = P[:, 2] * (1 - s) + (np.maximum(out + 0.012, 0.112) + th * thick + dz * np.sqrt(np.clip(1 - 0.7 * u * u, 0.1, 1)) ) * s
    A["POSITION"] = new.astype(np.float32); A["NORMAL"] = normals(new, tri)
    # the locks lie on the chest: they turn less with the head the lower they hang
    names = [j["nodes"][k]["name"] for k in j["skins"][0]["joints"]]; J = A["JOINTS_0"].copy(); W = A["WEIGHTS_0"].copy(); c = 0.65 * np.clip((f - 0.3) / 0.6, 0, 1)
    m = c > 0; J[m] = [names.index("head"), names.index("chest"), 0, 0]; W[m] = np.stack([1 - c[m], c[m], 0 * c[m], 0 * c[m]], 1); A["JOINTS_0"] = J; A["WEIGHTS_0"] = W
    write(PARTS + "beard_long_male.glb", j, A, T, tri, ibm, "beard_long")


def mantle():
    j, A, T, tri, ibm = read(PARTS + "hood_male.glb"); P = A["POSITION"]; N = normals(P, tri)
    tri = tri[(P[tri][:, :, 1] < 1.565).all(1)]
    low = P[:, 1].min(); h = np.clip((P[:, 1] - low) / (1.565 - low), 0, 1); a = np.arctan2(P[:, 0], P[:, 2]); q = np.round(P, 4)
    tuft = np.sin(a * 23 + P[:, 1] * 60) * 0.5 + np.sin(a * 41 - P[:, 1] * 95 + 1.3) * 0.3 + np.sin(a * 13 + P[:, 1] * 140) * 0.3
    k = 0.022 + 0.022 * np.sin(np.clip(h, 0, 1) * np.pi) + 0.009 * tuft; new = P + N * k[:, None]
    new[:, 1] -= (1 - h) ** 2 * (0.075 + 0.022 * np.sin(a * 31) + 0.016 * np.sin(a * 17 + 1)); new[:, [0, 2]] *= (1 + 0.05 * (1 - h) ** 2)[:, None]
    A["POSITION"] = new.astype(np.float32); A["NORMAL"] = normals(new, tri)
    write(PARTS + "mantle_male.glb", j, A, T, tri, ibm, "mantle")


beard(); mantle()
