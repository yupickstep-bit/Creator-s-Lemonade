"""A bridle of straps for the four ridden horses (tack_bridle.glb beside each model): crown strap and throat latch, brow band,
noseband, cheek straps, bit rings. The one they shared was a leather shell over the whole face, with a lump of it standing out
of the neck. Each strap is laid on that horse's own head (its mesh cut by a plane) and goes with the head bone.
Colours: R leather, B iron (data/mounts.json gear); UVs in metres.
  python3 tools/art_kit/scripts/bridle.py"""
import json, os, struct
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import ConvexHull, cKDTree

ROOT = os.path.join(os.path.dirname(__file__), "../../../assets/models/creatures/")
CT = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}; NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def head_of(path):
    """the horse's skin (no mane, no ears) in its head bone's frame (x left, y to the nose, z to the jaw), and the bone's rest"""
    b = open(path, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n])
    def acc(i):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; c = NC[a["type"]]
        return np.frombuffer(b, CT[a["componentType"]], a["count"] * c, 28 + n + v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, c)
    pr = j["meshes"][0]["primitives"][0]; at = pr["attributes"]; P = acc(at["POSITION"]).astype(float); F = acc(pr["indices"]).reshape(-1, 3).astype(int); sk = j["skins"][0]; names = [j["nodes"][k]["name"] for k in sk["joints"]]
    W = acc(at["WEIGHTS_0"]).astype(float); W /= W.sum(1, keepdims=True); J = acc(at["JOINTS_0"]); on = lambda pre: (np.isin(J, [i for i, x in enumerate(names) if x.startswith(pre)]) * W).sum(1)
    e = np.vstack([F[:, :2], F[:, 1:], np.array(list(cKDTree(P).query_pairs(1e-5))).reshape(-1, 2)]); lab = connected_components(coo_matrix((np.ones(len(e)), e.T), (len(P),) * 2), directed=False)[1]
    inv = acc(sk["inverseBindMatrices"])[names.index("head")].reshape(4, 4).T.astype(float)
    L = (inv[:3, :3] @ P.T).T + inv[:3, 3]; big = np.bincount(lab)[lab] > 1000; top = L[big & (np.abs(P[:, 0]) < 0.03) & (np.abs(L[:, 1] + 0.055) < 0.05)][:, 2].min()
    ears = (on("ear") > 0.5) & (np.abs(P[:, 0]) > 0.035) & (L[:, 2] < top + 0.012); return L, F[(big & ~ears)[F].all(1)], np.linalg.inv(inv)   # only what stands over the poll: the warhorse's whole crown moves with its ears


def cut(L, F, y0, z0, slope):
    """the outline (convex, as a strap spans it) of the head cut by the plane y = y0 + slope (z - z0), from the crown round"""
    d = L[:, 1] - y0 - slope * (L[:, 2] - z0); pts = []
    for a, b in ((0, 1), (1, 2), (2, 0)):
        i, k = F[:, a], F[:, b]; m = d[i] * d[k] < 0; t = (d[i[m]] / (d[i[m]] - d[k[m]]))[:, None]; pts.append(L[i[m]] * (1 - t) + L[k[m]] * t)
    q = np.vstack(pts); q = q[(np.abs(q[:, 0]) < 0.16) & (q[:, 2] < 0.2) & (q[:, 2] > -0.25)]; h = ConvexHull(q[:, [0, 2]]); q = q[h.vertices]
    q = np.vstack([q, q[:1]]); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]; r = np.stack([np.interp(np.linspace(0, s[-1], 61)[:-1], s, q[:, k]) for k in range(3)], 1)
    for _ in range(3): r = (np.roll(r, 1, 0) + 2 * r + np.roll(r, -1, 0)) / 4
    c = r.mean(0); n = r - c; n[:, 1] = 0; tn = np.roll(r, -1, 0) - np.roll(r, 1, 0); n = np.stack([tn[:, 2], 0 * n[:, 0], -tn[:, 0]], 1); n *= np.sign((n * (r - c)).sum(1))[:, None]; n /= np.linalg.norm(n, axis=1, keepdims=True)
    k = r[:, 2].argmin(); return np.roll(r, -k, 0), np.roll(n, -k, 0)


def side(L, F, y, z, s):
    """how far out the skin is at (y, z) on the side s"""
    T = L[F]; a, b, c = T[:, 0, 1:], T[:, 1, 1:], T[:, 2, 1:]; p = np.array([y, z]); v0, v1, v2 = b - a, c - a, p - a; den = v0[:, 0] * v1[:, 1] - v1[:, 0] * v0[:, 1]; den[np.abs(den) < 1e-12] = 1e-12
    u = (v2[:, 0] * v1[:, 1] - v1[:, 0] * v2[:, 1]) / den; v = (v0[:, 0] * v2[:, 1] - v2[:, 0] * v0[:, 1]) / den; m = (u >= 0) & (v >= 0) & (u + v <= 1); x = s * (T[m, 0, 0] * (1 - u[m] - v[m]) + T[m, 1, 0] * u[m] + T[m, 2, 0] * v[m])
    return x.max(initial=0.0)


class Mesh:
    def __init__(s): s.P, s.N, s.U, s.C, s.F = [], [], [], [], []
    def quads(s, G, N, col):
        """a grid of points [rows][cols] with normals"""
        o = len(s.P); R, K = G.shape[:2]; v = np.r_[0, np.cumsum(np.linalg.norm(np.diff(G[:, 0], axis=0), axis=1))]; u = np.r_[0, np.cumsum(np.linalg.norm(np.diff(G[0], axis=0), axis=1))]
        s.P += list(G.reshape(-1, 3)); s.N += list(N.reshape(-1, 3)); s.U += [(u[c], v[r]) for r in range(R) for c in range(K)]; s.C += [col] * (R * K)
        for r in range(R - 1):
            for c in range(K - 1):
                a, b, d, e = o + r * K + c, o + r * K + c + 1, o + (r + 1) * K + c, o + (r + 1) * K + c + 1
                f = np.cross(s.P[b] - s.P[a], s.P[d] - s.P[a]); s.F += [(a, b, d), (b, e, d)] if f @ s.N[a] > 0 else [(a, d, b), (b, d, e)]
    def strap(s, p, n, w, th=0.006, lift=0.003, loop=False):
        if loop: p = np.vstack([p, p[:1]]); n = np.vstack([n, n[:1]])
        t = np.gradient(p, axis=0)
        if loop: t[0] = t[-1] = p[1] - p[-2]
        t /= np.linalg.norm(t, axis=1, keepdims=True); n = n - t * (n * t).sum(1, keepdims=True); n /= np.linalg.norm(n, axis=1, keepdims=True); b = np.cross(n, t); at = lambda x, h: p + b * x + n * (lift + h)
        s.quads(np.stack([at(-w / 2, th), at(0, th * 1.3), at(w / 2, th)], 1), np.stack([n - b * 0.25, n, n + b * 0.25], 1), (1, 0, 0, 1))
        for g in (-1, 1): s.quads(np.stack([at(g * w / 2, th), at(g * w / 2, -0.004)], 1), np.stack([b * g, b * g], 1), (1, 0, 0, 1))
    def ring(s, c, R, r, col=(0, 0, 1, 1)):
        """a ring facing the side"""
        a = np.linspace(0, 2 * np.pi, 21)[:, None]; q = np.linspace(0, 2 * np.pi, 9)[None]; N = np.stack([np.broadcast_to(np.sin(q), (21, 9)), np.cos(a) * np.cos(q), np.sin(a) * np.cos(q)], 2)
        s.quads(np.array(c) + N * r + np.stack([0 * a, np.cos(a), np.sin(a)], 2) * R, N, col)
    def stud(s, c, R, sx, col=(0, 0, 1, 1)):
        a = np.linspace(0, 2 * np.pi, 15)[:, None]; q = np.linspace(0, np.pi / 2, 5)[None]; N = np.stack([np.broadcast_to(np.sin(q) * sx, (15, 5)), np.cos(a) * np.cos(q), np.sin(a) * np.cos(q)], 2)
        s.quads(np.array(c) + N * np.array([R * 0.45, R, R]), N, col)


def write(path, m, rest):
    P = np.array(m.P); P = (rest[:3, :3] @ P.T).T + rest[:3, 3]; N = np.array(m.N); N = (rest[:3, :3] @ (N / np.linalg.norm(N, axis=1, keepdims=True)).T).T; c = len(P); buf = bytearray(); V = []; A = []
    def put(a, ty, ct, **k):
        while len(buf) % 4: buf.append(0)
        V.append({"buffer": 0, "byteOffset": len(buf), "byteLength": a.nbytes}); buf.extend(a.tobytes()); A.append({"bufferView": len(V) - 1, "componentType": ct, "count": len(a), "type": ty, **k}); return len(A) - 1
    f4 = lambda x: np.ascontiguousarray(x, "<f4"); J = np.zeros((c, 4), "u1"); W = np.zeros((c, 4)); W[:, 0] = 1
    at = {"POSITION": put(f4(P), "VEC3", 5126, min=P.min(0).tolist(), max=P.max(0).tolist()), "NORMAL": put(f4(N), "VEC3", 5126), "TEXCOORD_0": put(f4(m.U), "VEC2", 5126), "TEXCOORD_1": put(f4([(0, 1)] * c), "VEC2", 5126), "COLOR_0": put(f4(m.C), "VEC4", 5126), "JOINTS_0": put(J, "VEC4", 5121), "WEIGHTS_0": put(f4(W), "VEC4", 5126)}
    idx = put(np.array(m.F, "<u2").reshape(-1), "SCALAR", 5123); ibm = put(f4(np.linalg.inv(rest).T.reshape(1, 16)), "MAT4", 5126)
    j = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"name": "rig", "children": [1, 2]}, {"name": "head", "matrix": rest.T.reshape(-1).tolist()}, {"name": "tack_bridle", "mesh": 0, "skin": 0}],
         "skins": [{"joints": [1], "inverseBindMatrices": ibm}], "materials": [{"name": "gear"}], "meshes": [{"name": "tack_bridle", "primitives": [{"attributes": at, "indices": idx, "material": 0}]}], "accessors": A, "bufferViews": V, "buffers": [{"byteLength": len(buf)}]}
    while len(buf) % 4: buf.append(0)
    j["buffers"][0]["byteLength"] = len(buf); js = json.dumps(j, separators=(",", ":")).encode(); js += b" " * (-len(js) % 4)
    open(path, "wb").write(b"glTF" + struct.pack("<II", 2, 28 + len(js) + len(buf)) + struct.pack("<I", len(js)) + b"JSON" + js + struct.pack("<I", len(buf)) + b"BIN\0" + bytes(buf)); print(path.split("creatures/")[1], c, "points", len(m.F), "tris", os.path.getsize(path) // 1024, "KB")


BIT = np.array([0.1, 0.42, 0.05])    # the corner of the mouth; the reins are tied at the ring's lower edge (harness.json horse.bit)
for name in ("mount_horse", "mount_courser", "mount_warhorse", "mount_duskmane"):
    L, F, rest = head_of(ROOT + "%s/%s.glb" % (name, name)); m = Mesh()
    p, n = cut(L, F, -0.055, -0.1, 0.62); m.strap(p, n, 0.026, loop=True)                                       # crown strap and throat latch
    up = (p[:, 2] < 0.0); sd = [p[up & (p[:, 0] * g > 0)][np.abs(p[up & (p[:, 0] * g > 0)][:, 2] + 0.03).argmin()] for g in (1, -1)]      # where the brow band and cheek straps meet it
    q, w = cut(L, F, sd[0][1] + 0.004, -0.03, -0.55); q = np.roll(q, 30, 0); w = np.roll(w, 30, 0); k = q[:, 2] < -0.028; m.strap(q[k], w[k], 0.022)   # brow band, before the ears
    q, w = cut(L, F, 0.3, 0.0, 0.1); m.strap(q, w, 0.026, loop=True)                                            # noseband
    for g, a in zip((1, -1), sd):
        t = np.linspace(0, 1, 15); yy = a[1] + (BIT[1] - 0.035 - a[1]) * t; zz = a[2] + (BIT[2] - a[2]) * t; x = np.array([side(L, F, y, z, g) for y, z in zip(yy, zz)]); x = np.maximum(x, np.convolve(np.pad(x, 1, "edge"), [0.25, 0.5, 0.25], "valid"))
        x = np.maximum(x, x.max() * 0.55); m.strap(np.stack([g * x, yy, zz], 1), np.tile([g, 0, 0], (15, 1)).astype(float), 0.022, lift=0.007)
        m.stud((g * (abs(a[0]) + 0.012), a[1], a[2]), 0.018, g); m.ring((g * max(side(L, F, BIT[1], BIT[2], g) + 0.008, BIT[0] * 0.75), BIT[1], BIT[2]), 0.034, 0.0055)
    write(ROOT + name + "/tack_bridle.glb", m, rest)
