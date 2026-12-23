"""What a character with nothing on wears: a rough loincloth that hangs, and a rope belt (owner: "the loincloth doesn't
show, so your character looks naked"). The first loincloth (b3_clothes.py) is a 4 mm shell of the body with one small tile
in front: right under a cuirass, but from behind it is tight shorts. This one is cloth: a wrap that falls straight from the
widest part of the hips, so no body shows through it, a long panel before and behind, ragged hems, and close-fitting cloth
underneath for when you ride. The rope is its own part, so it can have its own colour; the woman's goes over her shift.
Under armour worn without trousers goes a close one (`close`, in place of the first): its two long ends hang out below the hem.
Writes assets/models/people/parts/loincloth_rough_male.glb, rope_belt_{male,female}.glb and loincloth_{male,female}.glb.
  python3 tools/art_kit/scripts/loincloth_rope.py     (numpy and scipy; safe to run again, then let Godot import)"""
import json, os, struct
import numpy as np
from scipy.ndimage import gaussian_filter, gaussian_filter1d
from scipy.spatial import ConvexHull, cKDTree

D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../assets/models/people/")
KEYS = ["build_thin", "build_heavy", "build_muscular", "age_elder", "age_teen"]
CT = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}; NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
ZC = 0.02                                  # the hips' middle, front to back
NT = 240; TH = np.arange(NT) * 2 * np.pi / NT; Y0, DY = 0.50, 0.005; YS = np.arange(Y0, 1.12, DY)
R = 0.0105                                 # the rope, metres
rng = np.random.default_rng(7)


class Glb:
    def __init__(s, path):
        s.b = open(path, "rb").read(); n = struct.unpack("<I", s.b[12:16])[0]; s.j = json.loads(s.b[20:20 + n]); s.base = 28 + n
        s.bones = [s.j["nodes"][k]["name"] for k in s.j["skins"][0]["joints"]]

    def raw(s, view, off, ct, count, nc):
        return np.frombuffer(s.b, CT[ct], count * nc, s.base + s.j["bufferViews"][view].get("byteOffset", 0) + off).reshape(-1, nc)

    def acc(s, i):
        a = s.j["accessors"][i]; nc = NC[a["type"]]
        x = s.raw(a["bufferView"], a.get("byteOffset", 0), a["componentType"], a["count"], nc).astype(float) if "bufferView" in a else np.zeros((a["count"], nc))
        if "sparse" in a:
            q = a["sparse"]; k = s.raw(q["indices"]["bufferView"], q["indices"].get("byteOffset", 0), q["indices"]["componentType"], q["count"], 1)[:, 0]
            x[k] = s.raw(q["values"]["bufferView"], q["values"].get("byteOffset", 0), a["componentType"], q["count"], nc)
        return x


class Body:
    """the hips and legs of one body: points, skin weights by bone, shape keys, and the outline a hanging cloth takes"""
    def __init__(s, sex):
        g = Glb(D + "body_%s.glb" % sex); m = next(m for m in g.j["meshes"] if m["name"] == "body"); pr = m["primitives"][0]
        P, N = g.acc(pr["attributes"]["POSITION"]), g.acc(pr["attributes"]["NORMAL"]); T = g.acc(pr["indices"]).astype(int).reshape(-1, 3)
        W = np.zeros((len(P), len(g.bones))); J = g.acc(pr["attributes"]["JOINTS_0"]).astype(int); w = g.acc(pr["attributes"]["WEIGHTS_0"])
        for k in range(4): np.add.at(W, (np.arange(len(P)), J[:, k]), w[:, k])
        near = (abs(P[:, 0]) < 0.3) & (P[:, 1] > 0.4) & (P[:, 1] < 1.2)        # the hands hang at hip height, 0.4 m out
        new = np.full(len(P), -1); new[near] = np.arange(near.sum()); T = new[T[near[T].all(1)]]
        s.bones = g.bones; s.P, s.N, s.T, s.W = P[near], N[near], T, W[near] / W[near].sum(1, keepdims=True)
        names = m["extras"]["targetNames"]; s.K = {k: g.acc(pr["targets"][names.index(k)]["POSITION"])[near] for k in KEYS}
        s.tree = cKDTree(s.P); s.out = outline(s.P, T); s.env = hang(s.out)

    def follow(s, V):
        """bone weights and shape-key moves for points near the body, from the skin around them"""
        d, i = s.tree.query(V, 16); w = np.exp(-((d - d[:, :1]) / 0.02) ** 2); w /= w.sum(1, keepdims=True)
        return (s.W[i] * w[..., None]).sum(1), {k: (s.K[k][i] * w[..., None]).sum(1) for k in KEYS}


def outline(P, T):
    """how far out the skin reaches at every height and all round, as a cloth stretched over it would lie (the convex hull)"""
    out = np.zeros((len(YS), NT)); d = np.stack([np.sin(TH), np.cos(TH)], 1); tri = P[T]
    for n, y in enumerate(YS):
        q = []
        for a, b in ((0, 1), (1, 2), (2, 0)):
            p, r = tri[:, a], tri[:, b]; m = (p[:, 1] - y) * (r[:, 1] - y) < 0; p, r = p[m], r[m]; q.append(p + (r - p) * ((y - p[:, 1]) / (r[:, 1] - p[:, 1]))[:, None])
        q = np.concatenate(q)[:, [0, 2]] - [0, ZC]
        if len(q) < 9: continue            # past the garment's own end
        H = ConvexHull(q); den = d @ H.equations[:, :2].T; out[n] = np.where(den > 1e-6, -H.equations[:, 2] / np.where(den > 1e-6, den, 1), 9).min(1)
    ok = np.flatnonzero(out[:, 0]); return out[ok[abs(ok[None] - np.arange(len(YS))[:, None]).argmin(1)]]


def hang(O):
    """cloth falls straight down from the widest place above it"""
    E = np.maximum.accumulate(O[::-1], 0)[::-1]
    return gaussian_filter(np.maximum(E, O), (2, 4), mode=("nearest", "wrap"))


def at(F, th, y):
    """read a height-and-angle table between its lines"""
    a = (th % (2 * np.pi)) / (2 * np.pi) * NT; b = np.clip((y - Y0) / DY, 0, len(YS) - 1.001); i, j = np.floor(b).astype(int), np.floor(a).astype(int); u, v = b - i, a - j; j %= NT; k = (j + 1) % NT
    return (F[i, j] * (1 - v) + F[i, k] * v) * (1 - u) + (F[i + 1, j] * (1 - v) + F[i + 1, k] * v) * u


def ring(th, y, r): return np.stack([r * np.sin(th), y, ZC + r * np.cos(th)], -1)


def ragged(n, much, wrap):
    """a torn hem: small teeth and a few deep nicks, metres up from the hem line"""
    a = gaussian_filter1d(rng.random(n), 0.7, mode="wrap" if wrap else "nearest") * much
    for k in rng.choice(np.arange(3, n - 3), max(2, n // 16), replace=False): a[k] += much * rng.uniform(1.0, 2.2); a[k - 1] += much * 0.5; a[k + 1] += much * 0.4
    return a


class Piece:
    """points and triangles of one part while it is put together"""
    def __init__(s, body): s.body = body; s.V, s.W, s.T = [], [], []; s.K = {k: [] for k in KEYS}; s.n = 0

    def add(s, V, T, W, K):
        s.V.append(V); s.W.append(W); s.T.append(np.asarray(T) + s.n); s.n += len(V)
        for k in KEYS: s.K[k].append(K[k])

    def sheet(s, G, wrap, thick):
        """a cloth from a grid of points (rows down, columns round): two sides joined at the hems, moving with the skin beneath"""
        nr, nc, _ = G.shape; W, K = s.body.follow(G.reshape(-1, 3))
        even = lambda x: gaussian_filter1d(gaussian_filter1d(x.reshape(nr, nc, -1), 2.5, axis=1, mode="wrap" if wrap else "nearest"), 1.0, axis=0, mode="nearest").reshape(nr * nc, -1)
        W = even(W); K = {k: even(v) for k, v in K.items()}
        c = G - [0, 0, ZC]; c[..., 1] = 0; inner = G - c / np.linalg.norm(c, axis=-1, keepdims=True) * thick
        I = np.arange(nr * nc).reshape(nr, nc); J = I + nr * nc
        if wrap: I = np.hstack([I, I[:, :1]]); J = np.hstack([J, J[:, :1]])
        quad = lambda a, b, c_, d: np.concatenate([np.stack([a, b, c_], -1).reshape(-1, 3), np.stack([a, c_, d], -1).reshape(-1, 3)])
        T = [quad(I[:-1, :-1], I[1:, :-1], I[1:, 1:], I[:-1, 1:]), quad(J[:-1, :-1], J[:-1, 1:], J[1:, 1:], J[1:, :-1]),
             quad(I[-1, :-1], J[-1, :-1], J[-1, 1:], I[-1, 1:]), quad(I[0, :-1], I[0, 1:], J[0, 1:], J[0, :-1])]
        if not wrap: T += [quad(I[:-1, 0], J[:-1, 0], J[1:, 0], I[1:, 0]), quad(I[:-1, -1], I[1:, -1], J[1:, -1], J[:-1, -1])]
        s.add(np.concatenate([G.reshape(-1, 3), inner.reshape(-1, 3)]), np.concatenate(T), np.tile(W, (2, 1)), {k: np.tile(v, (2, 1)) for k, v in K.items()})

    def rope(s, C, turns, swell=None):
        """a three-strand rope along the points C (closed at its ends), moving as its middle line does"""
        n, m = len(C), 12; t = np.gradient(C, axis=0); t /= np.linalg.norm(t, axis=1, keepdims=True)
        up = np.array([0, 1.0, 0]) if abs(t[:, 1]).mean() < 0.7 else np.array([0, 0, 1.0])
        a = np.cross(t, up); a /= np.linalg.norm(a, axis=1, keepdims=True); b = np.cross(a, t)
        ph = np.arange(m) * 2 * np.pi / m; e = R / 2.1547; off = (ph + np.pi / 3) % (2 * np.pi / 3) - np.pi / 3        # three round strands side by side
        rad = 1.1547 * e * np.cos(off) + np.sqrt(np.maximum(e * e - (1.1547 * e * np.sin(off)) ** 2, 0)); rad = np.maximum(rad, 0.5 * R)
        ang = ph[None] + (np.arange(n) / (n - 1) * turns * 2 * np.pi)[:, None]; k = (np.ones(n) if swell is None else swell)[:, None] * rad[None]
        V = C[:, None] + a[:, None] * (np.cos(ang) * k)[..., None] + b[:, None] * (np.sin(ang) * k)[..., None]
        I = np.arange(n * m).reshape(n, m); I = np.hstack([I, I[:, :1]]); q = [I[:-1, :-1], I[:-1, 1:], I[1:, 1:], I[1:, :-1]]
        T = np.concatenate([np.stack([q[0], q[1], q[2]], -1).reshape(-1, 3), np.stack([q[0], q[2], q[3]], -1).reshape(-1, 3)])
        ends = [[n * m, I[0, i + 1], I[0, i]] for i in range(m)] + [[n * m + 1, I[-1, i], I[-1, i + 1]] for i in range(m)]
        W, K = s.body.follow(C); W = gaussian_filter1d(W, 2, axis=0, mode="nearest"); K = {k_: gaussian_filter1d(v, 2, axis=0, mode="nearest") for k_, v in K.items()}
        spread = lambda x: np.concatenate([np.repeat(x, m, 0), x[[0, -1]]])
        s.add(np.concatenate([V.reshape(-1, 3), C[[0, -1]]]), np.concatenate([T, ends]), spread(W), {k_: spread(v) for k_, v in K.items()})

    def write(s, name, sex):
        """same skeleton, layout and rest-space coordinates as the other parts (taken from the first loincloth's file)"""
        g = Glb(D + "parts/loincloth_%s.glb" % sex); V, T = np.concatenate(s.V), np.concatenate(s.T); W = np.concatenate(s.W); order = [s.body.bones.index(b) for b in g.bones]
        top = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, top, 1); w[w < 0.01] = 0; w /= w.sum(1, keepdims=True); back = np.argsort(order); J = back[top]
        def normals(P):
            f = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); n = np.zeros_like(P)
            for k in range(3): np.add.at(n, T[:, k], f)
            return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
        blob, views, accs = bytearray(), [], []
        def put(x, ct, ty, target=None, span=False):
            x = np.asarray(x, CT[ct]); v = {"buffer": 0, "byteOffset": len(blob), "byteLength": x.nbytes}
            if target: v["target"] = target
            views.append(v); blob.extend(x.tobytes()); blob.extend(b"\0" * (-len(blob) % 4)); a = {"bufferView": len(views) - 1, "componentType": ct, "count": len(x), "type": ty}
            if span: a["min"], a["max"] = x.min(0).tolist(), x.max(0).tolist()
            accs.append(a); return len(accs) - 1
        n0 = normals(V); A = {"POSITION": put(V, 5126, "VEC3", 34962, True), "NORMAL": put(n0, 5126, "VEC3", 34962), "TEXCOORD_0": put(np.stack([V[:, 0], 1 - V[:, 1]], 1), 5126, "VEC2", 34962),
             "TEXCOORD_1": put(np.stack([V[:, 2], np.ones(len(V))], 1), 5126, "VEC2", 34962), "JOINTS_0": put(J, 5121, "VEC4", 34962), "WEIGHTS_0": put(w, 5126, "VEC4", 34962)}
        idx = put(T.reshape(-1, 1), 5123 if len(V) < 65536 else 5125, "SCALAR", 34963); tg = []
        for k in KEYS: d = np.concatenate(s.K[k]); tg.append({"POSITION": put(d, 5126, "VEC3", 34962, True), "NORMAL": put(normals(V + d) - n0, 5126, "VEC3", 34962)})
        j = g.j; j["skins"][0]["inverseBindMatrices"] = put(g.acc(j["skins"][0]["inverseBindMatrices"]), 5126, "MAT4"); j["accessors"], j["bufferViews"] = accs, views; j["buffers"] = [{"byteLength": len(blob)}]
        j["meshes"] = [{"name": name, "extras": {"targetNames": KEYS}, "weights": [0] * len(KEYS), "primitives": [{"attributes": A, "indices": idx, "material": 0, "targets": tg}]}]
        j["materials"][0]["name"] = name; j["asset"] = {"version": "2.0", "generator": "loincloth_rope.py"}
        for nd in j["nodes"]:
            if "mesh" in nd: nd["name"] = name
        js = json.dumps(j, separators=(",", ":")).encode(); js += b" " * (-len(js) % 4); out = D + "parts/%s_%s.glb" % (name, sex)
        open(out, "wb").write(b"glTF" + struct.pack("<II", 2, 28 + len(js) + len(blob)) + struct.pack("<I", len(js)) + b"JSON" + js + struct.pack("<I", len(blob)) + b"BIN\0" + blob)
        print(os.path.basename(out), len(V), "points", len(T), "triangles", os.path.getsize(out) // 1024, "KB, y %.2f to %.2f" % (V[:, 1].min(), V[:, 1].max()))


def waves(th, seed, ks):
    """soft folds that never repeat: a few waves round the body with their own sizes and places"""
    r = np.random.default_rng(seed); return sum(r.uniform(0.5, 1.0) * np.sin(k * th + r.uniform(0, 6.28)) for k in ks) / len(ks) ** 0.5


BELT = {"male": 0.985, "female": 1.055}


def wrap_r(B, th, y):
    """how far out the hip wrap lies: drawn in under the rope, looser and folded towards the hem"""
    low = np.clip((BELT["male"] - y) / 0.2, 0, 1.6); pleat = 0.0022 * waves(th, 3, [34, 41, 47]) * np.exp(-((y - BELT["male"]) / 0.05) ** 2)
    return at(B.env, th, y) + 0.0075 + 0.009 * low + 0.0045 * low * waves(th, 1, [7, 11, 13, 17]) + pleat


def panel_r(B, th, y): return wrap_r(B, th, y) + 0.005 + 0.004 * np.clip((0.86 - y) / 0.2, 0, 1) * (1 + waves(th, 5, [9, 14, 19]))


def under(B, L):
    """close-fitting cloth, the skin's own points pushed out: it can never part from the body"""
    on = (B.P[:, 1] > 0.795) & (B.P[:, 1] < 0.985); T = B.T[on[B.T].all(1)]; use = np.unique(T); L.add(B.P[use] + B.N[use] * 0.0035, np.searchsorted(use, T), B.W[use], {k: B.K[k][use] for k in KEYS})


def close(sex):
    """under a cuirass, a jerkin or mail: a band drawn tight round the hips, and two long ends that hang free only below the hem"""
    B = Body(sex); L = Piece(B); under(B, L); top = 0.855         # below the hem of the shortest cuirass
    F = np.where(YS[:, None] < 0.80, B.out[np.searchsorted(YS, 0.80)][None], B.out) - 0.013 * np.exp(-(np.sin(TH) / 0.35) ** 2) * (np.cos(TH) < 0)      # mail dips between the buttocks, and so must this
    nc, nr = 120, 9; th = np.arange(nc) * 2 * np.pi / nc; hem = 0.775 + ragged(nc, 0.006, True); y = top + (hem[None] - top) * np.linspace(0, 1, nr)[:, None]; t2 = np.tile(th, (nr, 1))
    L.sheet(ring(t2, y, at(F, t2, y) + 0.0045 + 0.0008 * waves(t2, 1, [17, 23, 29])), True, 0.003)
    for mid, bottom in ((0.0, 0.67), (np.pi, 0.685)):          # just above the hem of her shift and of a mail shirt, so they don't fringe them
        nc, nr = 26, 18; u = np.linspace(-1, 1, nc); hem = bottom + 0.014 * u ** 2 + ragged(nc, 0.012, False); y = top + 0.003 + (hem[None] - top - 0.003) * np.linspace(0, 1, nr)[:, None]
        th = mid + u[None] * (0.62 + 0.03 * np.sin(y * 31 + mid)); free = np.clip((0.80 - y) / 0.2, 0, 1); L.sheet(ring(th, y, at(F, th, y) + 0.0075 + 0.010 * free + 0.005 * free * waves(th, 5, [9, 14, 19])), False, 0.003)
    L.write("loincloth", sex)


def loincloth(sex):
    B = Body(sex); L = Piece(B); top = BELT[sex] + 0.017
    under(B, L)
    # the wrap round the hips
    nc, nr = 144, 15; th = np.arange(nc) * 2 * np.pi / nc; hem = 0.775 - 0.012 * np.cos(2 * th) + ragged(nc, 0.012, True); y = top + (hem[None] - top) * (np.linspace(0, 1, nr) ** 0.9)[:, None]
    L.sheet(ring(np.tile(th, (nr, 1)), y, wrap_r(B, np.tile(th, (nr, 1)), y)), True, 0.004)
    # the long panels, before and behind
    for mid, bottom in ((0.0, 0.595), (np.pi, 0.615)):
        nc, nr = 34, 24; u = np.linspace(-1, 1, nc); hem = bottom + 0.018 * u ** 2 + ragged(nc, 0.014, False); y = top + 0.003 + (hem[None] - top - 0.003) * np.linspace(0, 1, nr)[:, None]
        half = 0.80 + 0.03 * np.sin(y * 31 + mid); th = mid + u[None] * half; L.sheet(ring(th, y, panel_r(B, th, y)), False, 0.004)
    L.write("loincloth_rough", sex)


def belt(sex):
    B = Body(sex); L = Piece(B); yb = BELT[sex]
    if sex == "male":                      # over the loincloth, whose panels lie under it before and behind
        over = lambda th, y: np.where(abs(np.sin(th)) < np.sin(0.86), panel_r(B, th, y), wrap_r(B, th, y))
    else:                                  # over her shift
        g = Glb(D + "parts/tunic_sleeveless_female.glb"); pr = g.j["meshes"][0]["primitives"][0]; P = g.acc(pr["attributes"]["POSITION"]); T = g.acc(pr["indices"]).astype(int).reshape(-1, 3)
        S = gaussian_filter(outline(P, T[(abs(P[:, 0]) < 0.3)[T].all(1)]), (2, 3), mode=("nearest", "wrap")); over = lambda th, y: at(S, th, y)
    k0 = 0.42; n = 400; t = np.linspace(0, 2, n); th = k0 + t * 2 * np.pi; step = np.clip((t - 0.96) / 0.08, 0, 1); y = yb + R * 0.97 - 2 * R * 0.97 * step * step * (3 - 2 * step)
    full = np.linspace(0, 2 * np.pi, 400, endpoint=False); lie = gaussian_filter1d(over(full, np.full(400, yb)), 5, mode="wrap")
    out = lambda a: np.interp(a % (2 * np.pi), full, lie, period=2 * np.pi)
    L.rope(ring(th, y, out(th) + 0.8 * R), 30)
    # the knot: a turn round both coils, then two ends hanging down the cloth
    a = np.linspace(-0.6 * np.pi, 1.6 * np.pi, 40); r0 = out(k0) + 0.8 * R; L.rope(ring(k0 + 0.012 * a / np.pi / r0 * 2, yb + 2.5 * R * np.sin(a), r0 + 1.75 * R * np.cos(a)), 3)
    a = np.linspace(0, 2 * np.pi, 30); L.rope(ring(k0 + 1.5 * R * np.cos(a) / r0, yb + 1.1 * R * np.sin(a), r0 + 2.0 * R + 0.5 * R * np.sin(2 * a)), 2)
    for side, long in ((-1, 0.20), (1, 0.165)):
        s = np.linspace(0, 1, 44); y = yb - 1.4 * R - long * s; th = k0 + side * (0.05 + 0.075 * s ** 0.7); r = np.maximum(over(th, y), at(gaussian_filter1d(np.tile(lie, (len(YS), 1))[:, ::1], 1, axis=1)[:, np.linspace(0, 399, NT).astype(int)], th, y) - 0.004) + 0.95 * R + 0.8 * R * (1 - s) ** 3
        fat = np.interp(s, [0, 0.80, 0.835, 0.87, 0.90, 0.93, 1.0], [1, 1, 1.55, 1.55, 0.95, 1.1, 1.7]); L.rope(ring(th, y, r), 5, fat)     # a stopping knot, and the strands frayed below it
    L.write("rope_belt", sex)


if __name__ == "__main__":
    loincloth("male")
    for sx in ("male", "female"): belt(sx); close(sx)
