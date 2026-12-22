"""Give the horses a mane in their finished files: they had two dark blobs behind the ears. The blobs are pressed down to
the neck's line, and locks of hair grow from the crest (poll to withers): long ones falling to the right, short ones to the
left, a forelock between the ears. They wear the tail's painted hair (same picture, no new texture) and move with the neck
(each point takes the weights of the skin beside it). Works on the horse body at any size (the great beasts are 3.4 times as big).
  python3 horse_mane.py <model.glb> [...]      edits the .glb. Run ONCE on a model."""
import io, json, os, struct, sys
import numpy as np
from PIL import Image, ImageDraw

CT = {5121: ("u1", 1), 5123: ("<u2", 2), 5125: ("<u4", 4), 5126: ("<f4", 4)}
NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def hair_box(im, uv, tri, tw, lim=None):
    """the largest clean patch of the tail's painted hair: [u, v, width, height]"""
    N = 512; m = Image.new("L", (N, N)); d = ImageDraw.Draw(m)
    for q in tri[(tw[tri] > 0.75).all(1)]: d.polygon([(uv[v][0] * N, uv[v][1] * N) for v in q], fill=1)
    m = np.array(m, float); px = np.array(im.resize((N, N), Image.BOX)).astype(float); lum = px.mean(2); red = px[..., 0] - px[..., 2]
    lim = np.percentile(red[m > 0], 60) + 5 if lim is None else lim; ok = ((m > 0) & (red < lim)).astype(int); I = np.pad(ok.cumsum(0).cumsum(1), ((1, 0), (1, 0)))
    best = None
    for w, h in ((16, 120), (14, 100), (12, 90), (10, 80), (8, 70)):
        s = I[h:, w:] - I[:-h, w:] - I[h:, :-w] + I[:-h, :-w]; k = np.unravel_index(s.argmax(), s.shape)
        if s[k] >= w * h * 0.995: best = [k[1] / N, k[0] / N, w / N, h / N]; break
    print("  hair patch", best, "light", lum[int(best[1] * N) + 5, int(best[0] * N) + 3]); return best


def mane(path):
    S = 3.43 if os.path.basename(path).startswith("gb_") else 1.0; b = open(path, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); base = 28 + n
    V = [bytes(b[base + v.get("byteOffset", 0): base + v.get("byteOffset", 0) + v["byteLength"]]) for v in j["bufferViews"]]
    def acc(i):
        a = j["accessors"][i]; t, s = CT[a["componentType"]]; c = NC[a["type"]]
        return np.frombuffer(V[a["bufferView"]], dtype=t, count=a["count"] * c, offset=a.get("byteOffset", 0)).reshape(-1, c)
    pr = j["meshes"][0]["primitives"][0]; A = {k: acc(i).copy() for k, i in pr["attributes"].items()}; tri = acc(pr["indices"]).reshape(-1, 3).astype(np.uint32)
    P = A["POSITION"].astype(float) / S; names = [j["nodes"][k]["name"] for k in j["skins"][0]["joints"]]
    W = A["WEIGHTS_0"].astype(float); W /= W.sum(1, keepdims=True); on = lambda pre: (np.isin(A["JOINTS_0"], [i for i, x in enumerate(names) if x.startswith(pre)]) * W).sum(1)
    img = next(i for i in j["images"] if i["name"].endswith("albedo")); im = Image.open(io.BytesIO(V[img["bufferView"]])).convert("RGB")
    U = hair_box(im, A["TEXCOORD_0"], tri, on("tail"), 999 if "duskmane" in path else None)   # its violet strands are clean hair all over
    # ---- the crest: the neck's top line from the poll (just behind the ears) to the withers, with the blobs left out
    ear = P[(on("ear") > 0.5) & (np.abs(P[:, 0]) > 0.05)]; poll = ear[ear[:, 1] > ear[:, 1].max() - 0.1][:, 2].min() if "duskmane" not in path else np.float64(1.10); ne = on("neck") + on("head") + on("spine_03") + on("ear");   # from the ears' tips: the warhorse's whole crown moves with its ears; the Duskmane has horns there, swept far back
    top = lambda z, w=0.035: P[(ne > 0.4) & (np.abs(P[:, 0]) < w) & (np.abs(P[:, 2] - z) < 0.025)][:, 1].max(initial=-1)
    zs = np.arange(poll - 0.64, poll + 0.05, 0.02); ys = np.array([top(z) for z in zs])
    med = np.array([np.median(ys[max(0, i - 3): i + 4]) for i in range(len(ys))]); good = np.abs(ys - med) < 0.09; ys = np.interp(zs, zs[good], ys[good])
    b0, b1 = zs < poll - 0.2, zs > poll + 0.03; mid = ~b0 & ~b1; ys[mid] = np.interp(zs[mid], [zs[b0][-1], zs[b1][0]], [ys[b0][-1], ys[b1][0]]) + 0.02 * np.sin((zs[mid] - zs[b0][-1]) / (zs[b1][0] - zs[b0][-1]) * np.pi)   # under the blobs
    ys = np.convolve(np.pad(ys, 2, "edge"), [0.1, 0.2, 0.4, 0.2, 0.1], "valid"); crest = lambda z: np.interp(z, zs, ys)
    blob = (np.abs(P[:, 0]) < 0.075) & (P[:, 2] > poll - 0.2) & (P[:, 2] < poll + 0.045) & ((on("ear") < 0.2) | (np.abs(P[:, 0]) < 0.03)) & (ne > 0.4); over = P[:, 1] - (crest(P[:, 2]) + 0.004 - 2.5 * P[:, 0] ** 2)
    hit = blob & (over > 0); P[hit, 1] -= over[hit]
    print("  crest", zs[0].round(2), crest(zs[0]).round(2), "->", poll.round(2), crest(poll).round(2), "blob points", int(hit.sum()))
    side = lambda y, z, s: max(0.02, (s * P[(ne > 0.4) & (np.abs(P[:, 1] - y) < 0.045) & (np.abs(P[:, 2] - z) < 0.045)][:, 0]).max(initial=0.02))
    # ---- the locks
    R = np.random.default_rng(3); vp, vuv, vt = [], [], []; K = 5
    def lock(path, wide, thick, face, u0=None):
        """a tapering strand along path [(x, y, z)]; face: which way its flat side looks"""
        path = np.array(path)
        for _ in range(2): path[1:-1] = (path[:-2] + 2 * path[1:-1] + path[2:]) / 4      # no kinks where it turns over the crest
        m = len(path); o = len(vp); u0 = R.uniform(0, 0.6) if u0 is None else u0
        for i, p in enumerate(path):
            t = path[min(i + 1, m - 1)] - path[max(i - 1, 0)]; t /= np.linalg.norm(t); f = face - t * (face @ t); f /= np.linalg.norm(f); a = np.cross(t, f); s = i / (m - 1)
            k = (0.75 + 0.55 * np.sin(min(s * 1.6, 1) * np.pi * 0.6)) * (1 - s ** 2.6) + 0.04
            for q in range(K):
                g = q * 2 * np.pi / K; vp.append(p + a * np.cos(g) * wide * k + f * np.sin(g) * thick * k); vuv.append([U[0] + U[2] * (u0 + 0.38 * (0.5 - 0.5 * np.cos(g))), U[1] + U[3] * (0.02 + 0.94 * s)])
        for i in range(m - 1):
            for q in range(K): a0, a1 = o + i * K + q, o + i * K + (q + 1) % K; vt.extend([[a0, a0 + K, a1], [a1, a0 + K, a1 + K]])
        for q in range(1, K - 1): vt.append([o, o + q, o + q + 1]); e = o + (m - 1) * K; vt.append([e, e + q + 1, e + q])
    L = 0.60; face_r = np.array([-0.8, 0.6, 0])
    for i in range(44):                                                   # short hair to the left, over the roots: close together, or they look like stripes
        f = (i + R.uniform(-0.4, 0.4)) / 43; z0 = poll + 0.005 - f * (L - 0.03); ln = R.uniform(0.04, 0.085) * (1 - 0.3 * f); sw = R.uniform(-0.04, 0.0); pts = [(-0.012, crest(z0) - 0.01, z0), (0.004, crest(z0) + 0.016, z0 + sw * 0.1)]
        for q in range(1, 5): d = q / 4 * ln; zz = z0 + sw * q / 4; y = crest(zz) + 0.014 - d * (0.35 + 0.65 * q / 4); pts.append((min(side(y, zz, 1), 0.014 + d * 1.4) + 0.006, y, zz))
        lock(pts, 0.02, 0.006, np.array([0.7, 0.7, 0]))
    for lay, n1 in ((0, 36), (1, 36)):                                    # the long fall, to the horse's right: two layers, no two locks alike
        for i in range(n1):
            f = np.clip((i + 0.5 * lay + R.uniform(-0.4, 0.4)) / (n1 - 1), 0, 1); z0 = poll + 0.018 - f * L; ln = np.interp(f, [0, 0.15, 0.6, 1], [0.19, 0.27, 0.27, 0.12]) * R.uniform(0.7, 1.15); back = R.uniform(-0.11, 0.035) * (1 - 0.6 * f); wv = R.uniform(0, 6.28); lift = 0.026 + 0.009 * lay - 0.01 * f + R.uniform(-0.003, 0.004)
            r0 = R.uniform(-0.008, 0.034); pts = [(r0 + 0.012, crest(z0) - 0.02, z0 + 0.006), (r0 + 0.008, crest(z0) + lift * 0.45, z0 + 0.003), (r0 * 0.5 - 0.002, crest(z0) + lift, z0)]
            for q in range(1, 9):
                d = q / 8 * ln; zz = z0 + back * (q / 8) ** 1.2 + 0.008 * np.sin(wv + q * 0.9); y = crest(zz) + lift - d * (0.4 + 0.6 * min(1, d / 0.09)); pts.append((-(min(side(y, zz, -1), 0.012 + d * 1.35) + 0.008 + 0.008 * lay + 0.003 * np.sin(wv * 2 + q)), y, zz))
            lock(pts, R.uniform(0.018, 0.03), R.uniform(0.004, 0.0065), face_r)
    fz = np.arange(poll + 0.01, poll + 0.2, 0.01); fy = np.array([top(z) for z in fz]); fg = fy > crest(poll) - 0.22; brow = lambda z: np.interp(z, fz[fg], np.minimum.accumulate(fy[fg]))   # the forehead's own height there
    for i in range(6):                                                    # the forelock
        x = (i - 2.5) * 0.011; z0 = poll + 0.02; ln = R.uniform(0.12, 0.17); pts = [(x * 0.6, crest(poll) + 0.004, z0 - 0.03), (x * 0.8, crest(z0) + 0.016, z0)]
        for q in range(1, 7): zz = z0 + q / 6 * ln * 0.8; pts.append((x * (1 + q * 0.14), brow(zz) + 0.012 - 0.0015 * q, zz))
        lock(pts, 0.016, 0.006, np.array([0, 0.8, 0.6]))
    Q = np.array(vp); t2 = np.array(vt, np.uint32)
    N = np.zeros_like(Q); fn = np.cross(Q[t2[:, 1]] - Q[t2[:, 0]], Q[t2[:, 2]] - Q[t2[:, 0]]); [np.add.at(N, t2[:, k], fn) for k in range(3)]; N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-12
    near = np.array([np.where(on("ear") + on("jaw") > 0.1, 9, ((P - q) ** 2).sum(1)).argmin() for q in Q])
    o = len(P); new = {"POSITION": (np.vstack([P, Q]) * S).astype("<f4"), "NORMAL": np.vstack([A["NORMAL"], N]).astype("<f4"), "TEXCOORD_0": np.vstack([A["TEXCOORD_0"], np.array(vuv)]).astype("<f4"),
        "JOINTS_0": np.vstack([A["JOINTS_0"], A["JOINTS_0"][near]]), "WEIGHTS_0": np.vstack([A["WEIGHTS_0"], A["WEIGHTS_0"][near]])}
    assert o + len(Q) < 65535
    for k, i in list(pr["attributes"].items()) + [("i", pr["indices"])]:
        a = j["accessors"][i]; x = np.vstack([tri, t2 + o]).reshape(-1, 1).astype("<u2") if k == "i" else new[k]
        j["bufferViews"].append({"buffer": 0, "byteLength": x.nbytes, "target": 34963 if k == "i" else 34962}); V[a["bufferView"]] = b"" if sum(q.get("bufferView") == a["bufferView"] for q in j["accessors"]) == 1 else V[a["bufferView"]]
        V.append(x.tobytes()); a["bufferView"] = len(V) - 1; a.pop("byteOffset", None); a["count"] = len(x)
        if "min" in a: a["min"] = x.min(0).tolist(); a["max"] = x.max(0).tolist()
    keep = [i for i, v in enumerate(V) if v]; ren = {o2: k for k, o2 in enumerate(keep)}; j["bufferViews"] = [j["bufferViews"][i] for i in keep]; V = [V[i] for i in keep]
    for a in j["accessors"] + j["images"]:
        if "bufferView" in a: a["bufferView"] = ren[a["bufferView"]]
    buf = bytearray()
    for v, data in zip(j["bufferViews"], V):
        while len(buf) % 4: buf += b"\0"
        v["byteOffset"] = len(buf); v["byteLength"] = len(data); buf += data
    while len(buf) % 4: buf += b"\0"
    j["buffers"][0]["byteLength"] = len(buf); js = json.dumps(j, separators=(",", ":")).encode(); js += b" " * (-len(js) % 4)
    open(path, "wb").write(b"glTF" + struct.pack("<II", 2, 28 + len(js) + len(buf)) + struct.pack("<I", len(js)) + b"JSON" + js + struct.pack("<I", len(buf)) + b"BIN\0" + bytes(buf))
    print(os.path.basename(path), "+%d points, +%d triangles" % (len(Q), len(t2)), "file %.1f MB" % (os.path.getsize(path) / 1e6))


for f in sys.argv[1:]: mane(f)
