"""Tidy the hair and beard pieces: drop the crumbs (a chip of beard floated under every bearded man's nose, slivers stuck out
at the ears) and smooth the long hair where it had taken the ear's own shape and stood out as a knob on each side.
Edits assets/models/people/parts/{hair_*,beard_*}.glb in place. Crumbs may be dropped again and again; the ears only ONCE
(--ears), after hair_over_cloth.py.
  python3 tools/art_kit/scripts/hair_tidy.py [--ears]"""
import glob, json, os, struct, sys
import numpy as np
from scipy.sparse import coo_matrix, diags
from scipy.sparse.csgraph import connected_components

D = os.path.join(os.path.dirname(__file__), "../../../assets/models/people/parts/"); CRUMB = 60
KIND = {5123: "<u2", 5125: "<u4"}

for p in sorted(glob.glob(D + "hair_*.glb") + glob.glob(D + "beard_*.glb")):
    b = bytearray(open(p, "rb").read()); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); name = os.path.basename(p)
    def at(i): a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; assert "byteStride" not in v; return 28 + n + v.get("byteOffset", 0) + a.get("byteOffset", 0), a
    for pr in (pr for m in j["meshes"] for pr in m["primitives"]):
        (o, a), (q, qa) = at(pr["attributes"]["POSITION"]), at(pr["indices"]); P = np.frombuffer(b, "<f4", a["count"] * 3, o).reshape(-1, 3).astype(float)
        I = np.frombuffer(b, KIND[qa["componentType"]], qa["count"], q).reshape(-1, 3).copy()
        W = np.unique(np.round(P, 5), axis=0, return_inverse=True)[1].ravel(); F = W[I.astype(int)]; F = F[(F[:, 0] != F[:, 1]) | (F[:, 1] != F[:, 2])]; N = W.max() + 1
        G = coo_matrix((np.ones(len(F) * 3), (np.r_[F[:, 0], F[:, 1], F[:, 2]], np.r_[F[:, 1], F[:, 2], F[:, 0]])), shape=(N, N)).tocsr(); G = ((G + G.T) > 0).astype(float)
        lab = connected_components(G, directed=False)[1][W[I[:, 0].astype(int)]]; size = np.bincount(lab); real = (I[:, 0] != I[:, 1]) | (I[:, 1] != I[:, 2]); bad = real & (size[lab] < CRUMB)
        if bad.any(): I[bad] = I[bad][:, :1]; b[q:q + I.size * I.itemsize] = I.tobytes(); print(name, "crumbs dropped:", int(bad.sum()), "triangles")   # drawn as nothing; the file's layout stays
        if "--ears" in sys.argv and name.startswith("hair_long"):
            U = np.zeros((N, 3)); U[W] = P; d = np.linalg.norm((np.c_[np.abs(U[:, 0]), U[:, 1:]] - [0.08, 1.645, 0.008]) / [0.05, 0.062, 0.055], axis=1)
            w = np.clip(1.6 - 1.6 * d, 0, 1)[:, None]; mean = diags(1 / np.maximum(np.asarray(G.sum(1)).ravel(), 1)) @ G; V = U.copy()
            for _ in range(120): V += 0.6 * w * (mean @ V - V)
            print(name, "ears: moved", int((np.linalg.norm(V - U, axis=1) > 1e-4).sum()), "points by up to %.1f mm" % (np.linalg.norm(V - U, axis=1).max() * 1000)); b[o:o + P.size * 4] = V[W].astype("<f4").tobytes()
    open(p, "wb").write(b)
