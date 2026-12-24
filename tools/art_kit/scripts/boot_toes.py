"""boot_toes.py <in.glb> <out.glb>: a toe-cap for boots and shoes.

The pack's boots are moulded on a bare foot, so every toe shows through the leather. This draws a smooth cap over the front of each
foot: the toes' own hull, its edges rounded off, in every body shape (morph target) too. Points, triangles, UVs and weights stay as
they are, only positions and normals from the ball of the foot forward change. Run it once, on the original model (a second run
changes next to nothing). Needs numpy and scipy, no Blender.
"""
import json
import struct
import sys

import numpy as np
from scipy.spatial import ConvexHull

BALL, FULL = 0.56, 0.74     # along the foot from the heel: the cap begins here, and is all cap from here on
OUT = 1.03                  # leather has some thickness
SOFT = 0.24                 # radians: how round its edges are
TYPES = {5121: "u1", 5123: "u2", 5125: "u4", 5126: "f4"}
SIZE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def read(path):
    b = open(path, "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    return json.loads(b[20:20 + n]), b[28 + n:]


def view(j, blob, i, off, typ, count, n):
    v = j["bufferViews"][i]
    dt = np.dtype("<" + TYPES[typ])
    start = v.get("byteOffset", 0) + off
    step = v.get("byteStride", n * dt.itemsize)
    return np.array([np.frombuffer(blob, dt, n, start + k * step) for k in range(count)])


def dense(j, blob, i):
    a = j["accessors"][i]
    n = SIZE[a["type"]]
    out = view(j, blob, a["bufferView"], a.get("byteOffset", 0), a["componentType"], a["count"], n).astype(float) if "bufferView" in a else np.zeros((a["count"], n))
    if "sparse" in a:
        s = a["sparse"]
        at = view(j, blob, s["indices"]["bufferView"], s["indices"].get("byteOffset", 0), s["indices"]["componentType"], s["count"], 1)[:, 0]
        out[at] = view(j, blob, s["values"]["bufferView"], s["values"].get("byteOffset", 0), a["componentType"], s["count"], n)
    return out


def cone():
    """directions about +Z (as offsets in its two cross axes) and their weights: what rounds the hull's edges off"""
    k = np.arange(48) + 0.5
    r = SOFT * 1.7 * np.sqrt(k / 48.0)
    a = k * np.pi * (3.0 - np.sqrt(5.0))
    w = np.exp(-0.5 * (r / SOFT) ** 2)
    return np.stack([r * np.cos(a), r * np.sin(a)], 1), w / w.sum()


def reach(d, planes, C):
    """how far the rounded hull lies from C in each direction d"""
    d = d / np.linalg.norm(d, axis=1, keepdims=True)
    side = np.cross(d, [0.0, 1.0, 0.0])
    side /= np.linalg.norm(side, axis=1, keepdims=True) + 1e-9
    up = np.cross(side, d)
    off, w = cone()
    gap = -(planes[:, :3] @ C + planes[:, 3])        # from C to each face of the hull
    r = np.zeros(len(d))
    for (a, b), k in zip(off, w):
        q = d + side * a + up * b
        q /= np.linalg.norm(q, axis=1, keepdims=True)
        along = q @ planes[:, :3].T
        r += k * np.where(along > 1e-4, gap / np.maximum(along, 1e-4), 1e9).min(1)
    return r * OUT


def cap(P, foot, k, at_ball):
    """positions and normals of the cap for the points `foot` of the shape P"""
    F = P[foot]
    front = F[k > 0.0]
    planes = ConvexHull(F[at_ball]).equations
    C = np.array([(front[:, 0].min() + front[:, 0].max()) / 2.0, (front[:, 1].min() + front[:, 1].max()) / 2.0, front[:, 2].min() - 0.01])
    d = F - C
    d[:, 2] = np.maximum(d[:, 2], 1e-3)
    unit = d / np.linalg.norm(d, axis=1, keepdims=True)
    r = reach(unit, planes, C)
    e = 1e-3
    grad = np.zeros_like(d)
    pos = unit * r[:, None]
    for x in range(3):                               # the cap's own normals: how |p| - reach(p) changes about each point
        s = np.zeros(3)
        s[x] = e
        up, dn = pos + s, pos - s
        grad[:, x] = ((np.linalg.norm(up, axis=1) - reach(up, planes, C)) - (np.linalg.norm(dn, axis=1) - reach(dn, planes, C))) / (2.0 * e)
    return C + pos, grad / np.linalg.norm(grad, axis=1, keepdims=True)


def shaped(P, N, feet):
    P2, N2 = P.copy(), N.copy()
    for foot, k, at_ball in feet:
        on = k > 0.0
        p, n = cap(P, foot, k, at_ball)
        w = k[on][:, None]
        P2[foot[on]] = P[foot[on]] * (1.0 - w) + p[on] * w
        m = N[foot[on]] * (1.0 - w) + n[on] * w
        N2[foot[on]] = m / (np.linalg.norm(m, axis=1, keepdims=True) + 1e-9)
    return P2, N2


def save(j, blob, new, dst):
    """writes the model again with these accessors' numbers ({index: array}) in place of its own"""
    out, views, moved = bytearray(), [], {}

    def put(data, old):
        while len(out) % 4:
            out.append(0)
        views.append(dict({k: v for k, v in old.items() if k in ("target", "byteStride")}, buffer=0, byteOffset=len(out), byteLength=len(data)))
        out.extend(data)
        return len(views) - 1

    def keep(i):
        if i not in moved:
            v = j["bufferViews"][i]
            at = v.get("byteOffset", 0)
            moved[i] = put(blob[at:at + v["byteLength"]], v)
        return moved[i]

    for i, a in enumerate(j["accessors"]):
        if i in new:
            d = new[i].astype("<f4")
            a.pop("sparse", None)
            a.pop("byteOffset", None)
            a["bufferView"] = put(d.tobytes(), {"target": 34962})
            if "min" in a:
                a["min"], a["max"] = [float(x) for x in d.min(0)], [float(x) for x in d.max(0)]
            continue
        if "bufferView" in a:
            a["bufferView"] = keep(a["bufferView"])
        if "sparse" in a:
            for part in ("indices", "values"):
                a["sparse"][part]["bufferView"] = keep(a["sparse"][part]["bufferView"])
    for im in j.get("images", []):
        if "bufferView" in im:
            im["bufferView"] = keep(im["bufferView"])
    while len(out) % 4:
        out.append(0)
    j["bufferViews"], j["buffers"] = views, [{"byteLength": len(out)}]
    text = json.dumps(j, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    open(dst, "wb").write(struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(out)) + struct.pack("<II", len(text), 0x4E4F534A) + text
                          + struct.pack("<II", len(out), 0x004E4942) + bytes(out))
    print(dst, len(out))


def main(src, dst):
    j, blob = read(src)
    new = {}
    for mesh in j["meshes"]:
        for prim in mesh["primitives"]:
            A = prim["attributes"]
            P, N = dense(j, blob, A["POSITION"]), dense(j, blob, A["NORMAL"])
            feet = []
            for side in (1, -1):
                low = np.where((P[:, 0] * side > 0) & (P[:, 1] < 0.1))[0]
                z0, z1 = P[low, 2].min(), P[low, 2].max()
                t = (P[low, 2] - z0) / (z1 - z0)
                k = np.clip((t - BALL) / (FULL - BALL), 0.0, 1.0)
                feet.append((low, k * k * (3.0 - 2.0 * k), t > BALL - 0.12))
            P2, N2 = shaped(P, N, feet)
            new[A["POSITION"]], new[A["NORMAL"]] = P2, N2
            for t in prim.get("targets", []):
                dP, dN = dense(j, blob, t["POSITION"]), dense(j, blob, t["NORMAL"])
                if abs(dP[P[:, 1] < 0.1]).max() < 1e-5:
                    continue                         # (a shape of the face: nothing moves down here)
                p, n = shaped(P + dP, N + dN, feet)
                new[t["POSITION"]], new[t["NORMAL"]] = p - P2, n - N2
    save(j, blob, new, dst)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
