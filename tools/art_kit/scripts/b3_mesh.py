"""Batch 3a step 1: sculpt the base bodies at 3 mm, smooth them. Writes b3/<sex>_raw.npz"""
import sys, numpy as np, scipy.sparse as sp
sys.path.insert(0, "/home/claude/scripts")
from b3_body import body
def taubin(V, F, it=6, lam=0.5, mu=-0.53):
    n = len(V); i = np.concatenate([F[:, 0], F[:, 1], F[:, 2], F[:, 1], F[:, 2], F[:, 0]]); j = np.concatenate([F[:, 1], F[:, 2], F[:, 0], F[:, 0], F[:, 1], F[:, 2]])
    A = sp.csr_matrix((np.ones(len(i), np.float32), (i, j)), shape=(n, n)); A.data[:] = 1
    L = sp.diags(1 / np.maximum(np.asarray(A.sum(1)).ravel(), 1)) @ A
    for _ in range(it): V = V + lam * (L @ V - V); V = V + mu * (L @ V - V)
    return V
for sx in sys.argv[1:] or "mf":
    S, J = body(sx); V, F = S.mesh([-0.7, -0.02, -0.17], [0.7, 1.8, 0.21], 0.0025, block=40)
    V = taubin(V.astype(np.float64), F).astype(np.float32)
    np.savez(f"/home/claude/b3/{sx}_raw.npz", v=V, f=F); print(sx, len(V), len(F), flush=True)
