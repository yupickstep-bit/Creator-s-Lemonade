"""Sparse signed-distance sculpting for Batch 3 (people). New code for the Godot pack.
A sculpt is an ordered list of operations (smooth add / smooth cut) of primitives (ellipsoid, capsule, box).
Evaluation is block-sparse: a coarse pass finds the blocks near the surface, only those are evaluated finely, and
each block is meshed with marching cubes and welded, so a 2 mm whole body fits in little memory."""
import numpy as np
from skimage.measure import marching_cubes

def _ell(P, c, r):
    q = (P - c) / r; k0 = np.linalg.norm(q, axis=-1); k1 = np.linalg.norm(q / r, axis=-1)
    return k0 * (k0 - 1) / np.maximum(k1, 1e-9)
def _cap(P, a, b, r1, r2):
    ba = b - a; t = np.clip(((P - a) @ ba) / float(ba @ ba), 0, 1)
    return np.linalg.norm(P - (a + t[..., None] * ba), axis=-1) - (r1 + (r2 - r1) * t)
def _box(P, c, h, r):
    q = np.abs(P - c) - (h - r)
    return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - r
def smin(a, b, k):
    if k <= 0: return np.minimum(a, b)
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1); return b + (a - b) * h - k * h * (1 - h)

class Sculpt:
    def __init__(s): s.ops = []
    def _push(s, kind, f, ctr, rad, k, tag):
        s.ops.append((kind, f, np.asarray(ctr, np.float32), float(rad), float(k), tag))
    # primitives: c centre, r radii (x, y, z); a, b capsule ends; h half-size
    def ell(s, c, r, k=0.01, tag=None, cut=False):
        c = np.asarray(c, np.float32); r = np.asarray(r, np.float32)
        s._push("cut" if cut else "add", lambda P, c=c, r=r: _ell(P, c, r), c, float(r.max()), k, tag)
    def cap(s, a, b, r1, r2=None, k=0.01, tag=None, cut=False):
        a = np.asarray(a, np.float32); b = np.asarray(b, np.float32); r2 = r1 if r2 is None else r2
        s._push("cut" if cut else "add", lambda P, a=a, b=b, r1=r1, r2=r2: _cap(P, a, b, r1, r2), (a + b) / 2, float(np.linalg.norm(b - a) / 2 + max(r1, r2)), k, tag)
    def box(s, c, h, r=0.005, k=0.01, tag=None, cut=False):
        c = np.asarray(c, np.float32); h = np.asarray(h, np.float32)
        s._push("cut" if cut else "add", lambda P, c=c, h=h, r=r: _box(P, c, h, r), c, float(np.linalg.norm(h)), k, tag)

    def eval(s, P, ctr=None, rad=None):
        """distance at points P (..., 3); ctr/rad: bounding sphere of P to skip far primitives"""
        d = np.full(P.shape[:-1], 1.0, np.float32)
        for kind, f, c, r, k, tag in s.ops:
            if ctr is not None and np.linalg.norm(c - ctr) > r + rad + k + 0.12: continue
            v = f(P).astype(np.float32)
            d = smin(d, v, k) if kind == "add" else -smin(-d, v, k)
        return d

    def tags(s, P, width=0.004):
        """which tagged primitive (last one wins) each point lies in or on: for painting regions"""
        out = np.zeros(P.shape[:-1], np.int32); names = [None]
        for kind, f, c, r, k, tag in s.ops:
            if tag is None: continue
            if tag not in names: names.append(tag)
            out[f(P) < width] = names.index(tag)
        return out, names

    def mesh(s, lo, hi, h, block=48):
        """marching cubes over the box lo..hi at voxel size h, only in blocks near the surface"""
        lo = np.asarray(lo, np.float32); hi = np.asarray(hi, np.float32)
        n = np.ceil((hi - lo) / h).astype(int) + 1
        V, F, off = [], [], 0
        for i0 in range(0, n[0] - 1, block):
            for j0 in range(0, n[1] - 1, block):
                for k0 in range(0, n[2] - 1, block):
                    i1, j1, k1 = min(i0 + block, n[0] - 1), min(j0 + block, n[1] - 1), min(k0 + block, n[2] - 1)
                    a = lo + np.array([i0, j0, k0]) * h; b = lo + np.array([i1, j1, k1]) * h
                    ctr = (a + b) / 2; rad = float(np.linalg.norm(b - a) / 2)
                    if abs(float(s.eval(ctr[None], ctr, 0.0)[0])) > rad * 1.6 + 0.04: continue   # block far from the surface
                    xs = lo[0] + np.arange(i0, i1 + 1) * h; ys = lo[1] + np.arange(j0, j1 + 1) * h; zs = lo[2] + np.arange(k0, k1 + 1) * h
                    X, Y, Z = np.meshgrid(xs, ys, zs, indexing="ij"); G = s.eval(np.stack([X, Y, Z], -1), ctr, rad)   # culled; tiny seam differences are welded below
                    if G.min() > 0 or G.max() < 0: continue
                    try: v, f, _, _ = marching_cubes(G, 0.0, spacing=(h, h, h))
                    except RuntimeError: continue
                    V.append(v + a); F.append(f + off); off += len(v)
        V = np.concatenate(V); F = np.concatenate(F)
        # weld the copies of vertices on shared block faces
        from scipy.spatial import cKDTree
        pairs = cKDTree(V).query_pairs(h * 0.08, output_type="ndarray")
        parent = np.arange(len(V))
        def find(a):
            while parent[a] != a: parent[a] = parent[parent[a]]; a = parent[a]
            return a
        for a, b in pairs:
            ra, rb = find(a), find(b)
            if ra != rb: parent[max(ra, rb)] = min(ra, rb)
        root = np.array([find(i) for i in range(len(V))])
        uniq, inv = np.unique(root, return_inverse=True)
        V = V[uniq]; F = inv[F]
        F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])]
        return V.astype(np.float32), F.astype(np.int32)

    def project(s, V, iters=4):
        """move points onto this sculpt's surface along its gradient (for shape keys with the base topology)"""
        V = V.copy(); e = 0.0008
        for _ in range(iters):
            d = s.eval(V)
            g = np.stack([s.eval(V + [e, 0, 0]) - s.eval(V - [e, 0, 0]), s.eval(V + [0, e, 0]) - s.eval(V - [0, e, 0]), s.eval(V + [0, 0, e]) - s.eval(V - [0, 0, e])], 1) / (2 * e)
            g /= np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-6)
            V -= g * np.clip(d, -0.03, 0.03)[:, None]
        return V
