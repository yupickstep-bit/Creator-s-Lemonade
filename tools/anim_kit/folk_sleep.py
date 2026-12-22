#!/usr/bin/env python3
"""Writes data/folk_sleep.json: how each body lies in each sleeping clip (data/folk_clips.json, run folk_clips.py first).
The clip is laid on the real skinned body (assets/models/people/body_*.glb) and measured, in the standing body's own
metres (x = its left, up, front): "head" the head's middle, "under" how far back its back (or side) reaches: the
mattress; "cover" a blanket draped over it: heights above the mattress on a grid, cloth held up by the body and pulled
down between. scripts/folk.gd draws it.  Run: python3 tools/anim_kit/folk_sleep.py   (needs numpy)"""
import json, os, struct
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.join(HERE, "..", "..")
CLIPS = ["sleep_back", "sleep_side", "sleep_curl"]
CELL = 0.02; W = 0.58; TOP = 1.27; FOOT = -0.46     # the cover: half width (the bed's, about the head), its edge under the arms, the foot of the bed (Folk._cover fits it to each)
NX = 17; NU = 28                                    # points across and along
THICK = 0.045                                       # over the skin: a nightshirt and a wool blanket


def glb(path):
    b = open(path, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; J = json.loads(b[20:20 + n]); B = b[28 + n:]
    T = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}; C = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}

    def acc(i):
        a = J["accessors"][i]; v = J["bufferViews"][a["bufferView"]]; t = np.dtype(T[a["componentType"]]); c = C[a["type"]]; w = t.itemsize * c
        o = v.get("byteOffset", 0) + a.get("byteOffset", 0); s = v.get("byteStride", 0) or w; N = a["count"]
        raw = np.frombuffer(B, np.uint8, (N - 1) * s + w, o)
        return raw[np.arange(N)[:, None] * s + np.arange(w)].copy().view(t).reshape(N, c)
    return J, acc


def blender(v): return np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1)     # glTF axes -> the clips' (left, back, up)


def mat(q):
    x, y, z, w = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - w * z), 2 * (x * z + w * y)], [2 * (x * y + w * z), 1 - 2 * (x * x + z * z), 2 * (y * z - w * x)], [2 * (x * z - w * y), 2 * (y * z + w * x), 1 - 2 * (x * x + y * y)]])


def lay(sex, key):
    """the body's points in a pose, as (left, up, front), and each point's bone"""
    J, acc = glb(os.path.join(ROOT, "assets/models/people/body_%s.glb" % sex))
    jn = J["skins"][0]["joints"]; name = [J["nodes"][j]["name"] for j in jn]
    A = [m for m in J["meshes"] if m["name"] == "body"][0]["primitives"][0]["attributes"]
    V = blender(acc(A["POSITION"]).astype(float)); Wt = acc(A["WEIGHTS_0"]).astype(float); Wt /= Wt.sum(1, keepdims=True); Jo = acc(A["JOINTS_0"])
    O = blender(np.linalg.inv(acc(J["skins"][0]["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1))[:, :3, 3])
    par = {c: i for i, n in enumerate(J["nodes"]) for c in n.get("children", [])}
    M = {}; At = {}

    def go(i):
        if i in M: return
        p = jn.index(par[jn[i]]) if par.get(jn[i]) in jn else -1; R = mat(key["q"].get(name[i], [0, 0, 0, 1]))
        if p < 0: M[i] = R; At[i] = O[i]
        else: go(p); M[i] = M[p] @ R; At[i] = At[p] + M[p] @ (O[i] - O[p])
        if name[i] == "hips": At[i] = At[i] + np.array(key.get("hips", [0, 0, 0]))
    for i in range(len(jn)): go(i)
    Ms = np.array([M[i] for i in range(len(jn))]); As = np.array([At[i] for i in range(len(jn))]); out = np.zeros_like(V)
    for k in range(4): j = Jo[:, k]; out += Wt[:, k:k + 1] * (np.einsum("nij,nj->ni", Ms[j], V - O[j]) + As[j])
    return np.stack([out[:, 0], out[:, 2], -out[:, 1]], 1), np.array(name)[Jo[np.arange(len(V)), Wt.argmax(1)]]


def drape(P, under, cx):
    """a cloth over the points, as wide as the bed (its middle at cx): heights over the mattress on a fine grid, pulled down
    between what holds it up"""
    P = P - np.array([cx, 0, 0])
    nx = int(2 * W / CELL) + 1; nu = int((TOP - FOOT) / CELL) + 1; H = np.zeros((nu, nx))
    Q = P[(P[:, 1] < TOP + CELL) & (P[:, 1] > FOOT) & (np.abs(P[:, 0]) < W)]
    i = np.round((TOP - Q[:, 1]) / CELL).astype(int).clip(0, nu - 1); j = np.round((Q[:, 0] + W) / CELL).astype(int)
    np.maximum.at(H, (i, j), Q[:, 2] - under + THICK)
    u = np.arange(nu)[:, None] * CELL; x = np.arange(nx)[None] * CELL - W      # where no one lies the bedding still bunches in soft folds (it lay flat as a board past drawn-up feet)
    fold = 0.105 + 0.032 * np.sin(9.0 * u + 3.0 * x + 1.2 * np.sin(5 * x)) + 0.018 * np.sin(17.0 * u - 8.0 * x)
    H = np.maximum(H, fold * np.clip((W - np.abs(x)) / 0.16, 0, 1) ** 0.6 * np.clip((TOP - FOOT - u) / 0.14, 0, 1) ** 0.6 * np.clip((u - 0.25) / 0.2, 0, 1))
    for _ in range(2):                                        # close the gaps between points, and cloth is no needle
        E = np.pad(H, 1); H = np.max([E[1 + a:nu + 1 + a, 1 + b:nx + 1 + b] for a in (-1, 0, 1) for b in (-1, 0, 1)], 0)
    body = H.copy(); h = H.copy(); pull = 0.0014 + 0.006 * np.exp(-np.arange(nu)[:, None] * CELL / 0.05)   # its free edge falls in close
    for _ in range(900):
        E = np.pad(h, 1, mode="edge"); avg = (E[:-2, 1:-1] + E[2:, 1:-1] + E[1:-1, :-2] + E[1:-1, 2:]) / 4
        h = np.maximum(body, avg - pull); h[:, 0] = h[:, -1] = 0; h[-1] = 0; h = np.maximum(h, 0)
    E = np.pad(h, 1, mode="edge"); h = np.maximum(body - 0.012, (E[:-2, 1:-1] + E[2:, 1:-1] + E[1:-1, :-2] + E[1:-1, 2:] + 2 * h) / 6)
    gi = np.linspace(0, nu - 1, NU); gj = np.linspace(0, nx - 1, NX); out = np.zeros((NU, NX))
    for a, u in enumerate(gi):                                # each point of the cover's own grid: the highest near it
        for b, x in enumerate(gj):
            c = h[max(0, int(u) - 1):int(u) + 3, max(0, int(x) - 1):int(x) + 3]; out[a, b] = 0.5 * c.max() + 0.5 * c.mean()
    return out


def main():
    C = json.load(open(os.path.join(ROOT, "data/folk_clips.json")))["clips"]; D = {}
    for clip in CLIPS:
        D[clip] = {}
        for sex in ("male", "female"):
            P, bone = lay(sex, C[clip]["keys"][0]); H = P[bone == "head"]; B = P[bone != "head"]
            under = float(np.percentile(P[np.isin(bone, ["hips", "spine", "chest", "thigh.L", "thigh.R"]), 2], 1.5)); head = (H.min(0) + H.max(0)) / 2
            D[clip][sex] = {"head": [round(float(v), 3) for v in head], "head_low": round(float(H[:, 2].min()) - under, 3), "under": round(under, 3),
                            "h": [round(float(v), 3) for v in drape(B, under, head[0]).ravel()]}
            print(clip, sex, "head", D[clip][sex]["head"], "over the mattress", D[clip][sex]["head_low"], "under", D[clip][sex]["under"], "highest", max(D[clip][sex]["h"]))
    doc = {"_doc": "How each body lies asleep and the blanket over it, measured by tools/anim_kit/folk_sleep.py (edit that, not this).", "w": W, "top": TOP, "foot": FOOT, "nx": NX, "nu": NU, "clips": D}
    json.dump(doc, open(os.path.join(ROOT, "data/folk_sleep.json"), "w"), separators=(",", ":"))


if __name__ == "__main__": main()
