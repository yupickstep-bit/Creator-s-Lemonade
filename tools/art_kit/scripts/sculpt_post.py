"""Taubin-smooth the raw sculpt meshes (removes the seams where primitives meet, keeps volume)."""
import sys, numpy as np, scipy.sparse as sp
D = "/home/claude/chars/sculpt_raw"
def taubin(V, F, it=12, lam=0.5, mu=-0.53):
    n = len(V); i = np.concatenate([F[:, 0], F[:, 1], F[:, 2], F[:, 1], F[:, 2], F[:, 0]]); j = np.concatenate([F[:, 1], F[:, 2], F[:, 0], F[:, 0], F[:, 1], F[:, 2]])
    A = sp.csr_matrix((np.ones(len(i), np.float32), (i, j)), shape=(n, n)); A.data[:] = 1
    deg = np.asarray(A.sum(1)).ravel(); Dinv = sp.diags(1 / np.maximum(deg, 1))
    L = Dinv @ A
    for _ in range(it):
        V = V + lam * (L @ V - V); V = V + mu * (L @ V - V)
    return V
for nm in sys.argv[1:]:
    d = np.load(f"{D}/{nm}.npz"); V, F = d["v"].astype(np.float64), d["f"]
    V = taubin(V, F, it=6 if nm != "hand" else 5)
    np.savez_compressed(f"{D}/{nm}.npz", v=V.astype(np.float32), f=F); print(nm, "smoothed")
