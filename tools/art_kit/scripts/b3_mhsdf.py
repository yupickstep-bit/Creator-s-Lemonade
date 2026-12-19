"""Signed distance to the MakeHuman body mesh (b3/<sex>_built.npz), with the same eval() the clothing code uses,
plus region fields read from the body (scalp, beard) and the joints, so clothes fit the new bodies."""
import json, numpy as np
from scipy.spatial import cKDTree

class MeshSDF:
    def __init__(s, V, F, spacing=0.003, seed=0):
        F = np.asarray(F)
        if F.shape[1] == 4: F = np.concatenate([F[:, [0, 1, 2]], F[:, [0, 2, 3]]])
        A, B, C = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]
        N = np.cross(B - A, C - A); area = np.linalg.norm(N, axis=1) / 2; N /= np.maximum(2 * area[:, None], 1e-12)
        n = np.maximum(1, np.round(area / spacing ** 2)).astype(int)
        fi = np.repeat(np.arange(len(F)), n); rng = np.random.default_rng(seed)
        u = rng.random(len(fi)); v = rng.random(len(fi)); m = u + v > 1; u[m] = 1 - u[m]; v[m] = 1 - v[m]
        P = A[fi] + (B[fi] - A[fi]) * u[:, None] + (C[fi] - A[fi]) * v[:, None]
        P = np.concatenate([P, V]); fi = np.concatenate([fi, -np.ones(len(V), int)])
        # vertex normals for the vertex samples
        VN = np.zeros_like(V); np.add.at(VN, F[:, 0], N * area[:, None]); np.add.at(VN, F[:, 1], N * area[:, None]); np.add.at(VN, F[:, 2], N * area[:, None])
        VN /= np.maximum(np.linalg.norm(VN, axis=1, keepdims=True), 1e-12)
        s.P = P.astype(np.float32); s.N = np.where(fi[:, None] >= 0, N[np.maximum(fi, 0)], np.concatenate([np.zeros((len(fi) - len(V), 3)), VN])).astype(np.float32)
        s.T = cKDTree(s.P); s.Tv = cKDTree(V.astype(np.float32)); s.VN = VN.astype(np.float32); s.V = V.astype(np.float32)
    def eval(s, P, ctr=None, rad=None):
        sh = P.shape[:-1]; Q = P.reshape(-1, 3)
        out = np.empty(len(Q), np.float32)
        # far from the body: the coarse vertex tree is plenty
        dv, iv = s.Tv.query(Q, workers=-1)
        far = dv > 0.03
        if far.any():
            sg = np.sign(np.einsum("nj,nj->n", Q[far] - s.V[iv[far]], s.VN[iv[far]])); out[far] = sg * dv[far]
        near = ~far
        if near.any():
            Qn = Q[near]; d, i = s.T.query(Qn, k=4, workers=-1)
            # average the plane distances of the 4 nearest samples (smooth offset surfaces), signed by the normals
            D = Qn[:, None, :] - s.P[i]; plane = np.einsum("nkj,nkj->nk", D, s.N[i])
            w = 1.0 / (d + 1e-4); pl = (plane * w).sum(1) / w.sum(1)
            out[near] = np.where(d[:, 0] > 0.012, np.sign(pl) * d[:, 0], pl)
        return out.reshape(sh)

class RegionField:
    """negative inside a body region (scalp, beard), positive outside, with a smooth edge:
    the region mask is smoothed over the mesh, then read at the nearest vertices"""
    def __init__(s, V, F, mask, iters=5):
        F = np.asarray(F); n = len(V)
        E = np.concatenate([F[:, [i, (i + 1) % F.shape[1]]] for i in range(F.shape[1])])
        E = np.concatenate([E, E[:, ::-1]])
        from scipy.sparse import coo_matrix
        A = coo_matrix((np.ones(len(E)), (E[:, 0], E[:, 1])), shape=(n, n)).tocsr(); A.data[:] = 1
        deg = np.asarray(A.sum(1)).ravel()
        f = np.where(mask, 1.0, -1.0)
        for _ in range(iters): f = 0.5 * f + 0.5 * (A @ f) / np.maximum(deg, 1)
        s.f = f.astype(np.float32); s.T = cKDTree(V)
    def __call__(s, P, grow=0.0):
        sh = P.shape[:-1]; Q = P.reshape(-1, 3)
        d, i = s.T.query(Q, k=6, workers=-1); w = 1 / (d + 1e-3)
        v = (s.f[i] * w).sum(1) / w.sum(1)
        return ((-v - grow / 0.06) * 0.012).reshape(sh).astype(np.float32)   # grow in metres-ish: 0.03 moves the edge about half the blend width

_cache = {}
def body(sx, v=None):
    if sx in _cache: return _cache[sx]
    d = np.load(f"/home/claude/b3/{sx}_built.npz"); V = d["v"].astype(np.float64)
    J = {k: np.array(x) for k, x in json.load(open(f"/home/claude/b3/{sx}_joints.json")).items()}
    S = MeshSDF(V, d["f"])
    reg = d["uv2"][:, 1].astype(int)
    S.scalp = RegionField(V, d["f"], reg == 4)
    S.beard = RegionField(V, d["f"], reg == 5) if (reg == 5).any() else None
    S.J = J
    _cache[sx] = (S, J); return S, J

# where the old sculpted head sat; head-relative shapes in the catalogue are moved by the difference
OLD_EYE = np.array([0.031, 1.666, 0.068])
def head_offset(sx):
    J = body(sx)[1]; e = J["eye_1"].copy(); e[0] = OLD_EYE[0]; return (e - OLD_EYE).astype(np.float32)
