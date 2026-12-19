"""Material icon shapes (18) sculpted as small props, saved as meshes (godot_pack/assets/models/items/materials/<shape>.glb is made
by icon_render.py) -> b4v2/icons/<shape>.npz. Grey, detailed, lit by the renderer; colour is applied per item later."""
import sys, os, numpy as np
sys.path.insert(0, "/home/claude/scripts")
from b3_sdf import Sculpt, _ell, _cap
import v2_detail as DT
V3 = lambda *a: np.array(a, np.float32)
OUT = "/home/claude/b4v2/icons"; os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(3)

def shape(name):
    S = Sculpt(); bump = 0.0
    if name == "gem":
        for i in range(8):
            a = i * np.pi / 4; S.box(V3(0, 0, 0), V3(0.3, 0.42, 0.3), r=0.0, k=0.0) if i == 0 else None
        S.ops.clear()
        S._push("add", lambda P: np.maximum.reduce([np.abs(P @ np.array(d, np.float32)) - w for d, w in
                 [((1, 0, 0), 0.3), ((0, 0, 1), 0.3), ((0.707, 0, 0.707), 0.3), ((0.707, 0, -0.707), 0.3), ((0, 1, 0), 0.42),
                  ((0.6, 0.55, 0), 0.38), ((-0.6, 0.55, 0), 0.38), ((0, 0.55, 0.6), 0.38), ((0, 0.55, -0.6), 0.38),
                  ((0.6, -0.65, 0), 0.32), ((-0.6, -0.65, 0), 0.32), ((0, -0.65, 0.6), 0.32), ((0, -0.65, -0.6), 0.32)]]), V3(0, 0, 0), 0.6, 0.0, None)
    elif name == "mote":
        S.ell(V3(0, 0, 0), V3(0.22, 0.22, 0.22), k=0.05)
        for i in range(6): a = i * 1.05; S.ell(V3(0.32 * np.cos(a), 0.3 * np.sin(a * 1.3), 0.25 * np.sin(a)), V3(0.05, 0.05, 0.05), k=0.02)
    elif name in ("rock", "nugget"):
        for i in range(5 if name == "rock" else 3):
            c = rng.normal(0, 0.12, 3).astype(np.float32); S.ell(c, V3(*(0.22 + 0.1 * rng.random(3))) * (1 if name == "rock" else 0.7), k=0.08)
        bump = 0.025
    elif name == "shard":
        S.cap(V3(0, -0.4, 0), V3(0.05, 0.45, 0.02), 0.14, 0.0, k=0.0)
        S.cap(V3(0.12, -0.35, 0.05), V3(0.28, 0.15, 0.08), 0.08, 0.0, k=0.02); S.cap(V3(-0.1, -0.38, -0.05), V3(-0.25, 0.05, -0.05), 0.07, 0.0, k=0.02)
    elif name == "log":
        S.cap(V3(-0.42, 0, 0), V3(0.42, 0.02, 0), 0.17, 0.16, k=0.0); S.cap(V3(0.1, 0.05, 0), V3(0.25, 0.3, 0.05), 0.05, 0.02, k=0.04)
        bump = 0.012
    elif name == "coil":
        pts = [V3(0.25 * np.cos(t), -0.3 + 0.6 * t / (4 * np.pi), 0.25 * np.sin(t)) for t in np.linspace(0, 4 * np.pi, 40)]
        for i in range(39): S.cap(pts[i], pts[i + 1], 0.06, 0.06, k=0.01)
    elif name == "shell":
        for i in range(9):
            a = (i / 8 - 0.5) * 2.2; S.cap(V3(0, -0.3, 0), V3(0.42 * np.sin(a), 0.2 + 0.1 * np.cos(a), 0.12 * np.cos(a)), 0.07, 0.11, k=0.05)
    elif name == "horn":
        pts = [V3(-0.3 + 0.5 * u, -0.35 + 0.75 * u - 0.3 * u * u, 0) for u in np.linspace(0, 1, 10)]
        for i in range(9): S.cap(pts[i], pts[i + 1], 0.13 * (1 - i / 9) + 0.01, 0.13 * (1 - (i + 1) / 9) + 0.008, k=0.01)
        bump = 0.008
    elif name == "blob":
        S.ell(V3(0, -0.05, 0), V3(0.36, 0.26, 0.32), k=0.08); S.ell(V3(0.12, 0.12, 0.05), V3(0.16, 0.16, 0.16), k=0.12); S.ell(V3(-0.15, -0.25, 0.1), V3(0.12, 0.1, 0.12), k=0.1)
    elif name == "feather":
        S.cap(V3(0, -0.45, 0), V3(0.05, 0.45, 0), 0.012, 0.005, k=0.0)
        S._push("add", lambda P: np.maximum(np.abs(P[..., 2]) - 0.012, _ell(P, V3(0.03, 0.08, 0), V3(0.17, 0.38, 1.0))), V3(0, 0, 0), 0.5, 0.0, None)
    elif name == "bone":
        S.cap(V3(-0.35, 0, 0), V3(0.35, 0, 0), 0.07, 0.07, k=0.0)
        for sx in (-1, 1):
            for sy in (-1, 1): S.ell(V3(0.38 * sx, 0.07 * sy, 0), V3(0.1, 0.09, 0.09), k=0.05)
        bump = 0.006
    elif name == "ring":
        S._push("add", lambda P: np.hypot(np.hypot(P[..., 0], P[..., 1]) - 0.3, P[..., 2]) - 0.07, V3(0, 0, 0), 0.4, 0.0, None)
        S.ell(V3(0, 0.36, 0.0), V3(0.09, 0.07, 0.09), k=0.02)
    elif name == "flower":
        S.ell(V3(0, 0, 0.05), V3(0.09, 0.09, 0.07), k=0.02)
        for i in range(6): a = i * np.pi / 3; S.ell(V3(0.22 * np.cos(a), 0.22 * np.sin(a), 0), V3(0.16, 0.08, 0.03) if abs(np.cos(a)) > 0.5 else V3(0.08, 0.16, 0.03), k=0.03)
        S.cap(V3(0, -0.05, -0.05), V3(0.05, -0.5, -0.1), 0.02, 0.015, k=0.02)
    elif name == "pelt":
        S._push("add", lambda P: np.maximum(np.abs(P[..., 2] - 0.03 * np.sin(P[..., 0] * 9) * np.cos(P[..., 1] * 7)) - 0.03, _ell(P, V3(0, 0, 0), V3(0.42, 0.34, 1.0)) + 0.05 * np.sin(np.arctan2(P[..., 1], P[..., 0]) * 5)), V3(0, 0, 0), 0.5, 0.0, None)
        bump = 0.01
    elif name == "leaf":
        S._push("add", lambda P: np.maximum(np.abs(P[..., 2] - 0.06 * P[..., 0] ** 2) - 0.012, _ell(P, V3(0, 0.02, 0), V3(0.2, 0.42, 1.0))), V3(0, 0, 0), 0.5, 0.0, None)
        S.cap(V3(0, -0.45, 0), V3(0, 0.35, 0.01), 0.012, 0.005, k=0.005)
    elif name == "thorn":
        S.cap(V3(-0.4, -0.2, 0), V3(0.4, 0.2, 0), 0.05, 0.04, k=0.0)
        for t in (-0.25, 0.0, 0.25): c = V3(t * 1.6, t * 0.8, 0); S.cap(c, c + V3(0.05, 0.18, 0.05), 0.04, 0.0, k=0.01)
    elif name == "ingot":
        S.box(V3(0, 0, 0), V3(0.4, 0.12, 0.18), r=0.03, k=0.0); S.box(V3(0, 0.1, 0), V3(0.34, 0.04, 0.13), r=0.02, k=0.02)
    return S, bump

if __name__ == "__main__":
    names = sys.argv[1:] or ["gem", "mote", "rock", "nugget", "shard", "log", "coil", "shell", "horn", "blob", "feather", "bone", "ring", "flower", "pelt", "leaf", "thorn", "ingot"]
    for n in names:
        S, bump = shape(n)
        V, F = S.mesh(np.array([-0.6, -0.6, -0.6], np.float32), np.array([0.6, 0.6, 0.6], np.float32), 0.006, block=40)
        if bump:
            Nn = np.zeros_like(V); np.add.at(Nn, F[:, 0], np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]))
            for k in (1, 2): np.add.at(Nn, F[:, k], np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]))
            Nn /= np.maximum(np.linalg.norm(Nn, axis=1, keepdims=True), 1e-9); V = V + Nn * (bump * DT.fbm(V, 9, 3, 5))[:, None]
        np.savez(f"{OUT}/{n}.npz", v=V, f=F); print(n, len(V), flush=True)
