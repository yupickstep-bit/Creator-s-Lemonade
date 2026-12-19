"""Batch 3a step 3: shape keys, paint and extra data for the decimated bodies -> b3/<sex>_built.npz
shape keys: body builds, ages and face shapes (projected onto re-sculpted surfaces, same topology),
and expressions (blink, mouth open, smile, frown, brows up, brows angry) made by moving face regions.
COLOR: skin multiplier (lips, nails, palms, knees). UV: rest-pose x, y; UV2: rest-pose z, region code
(0 skin, 1 lips, 2 nails, 3 brows, 4 scalp, 5 beard), for a triplanar skin shader that does not swim."""
import sys, json, numpy as np
sys.path.insert(0, "/home/claude/scripts")
from b3_body import body, KEYS

def smooth01(x): x = np.clip(x, 0, 1); return x * x * (3 - 2 * x)

def build(sx):
    d = np.load(f"/home/claude/b3/{sx}_dec.npz"); V, F = d["v"].astype(np.float32), d["f"]
    S0, J = body(sx)
    keys = {}
    for k, v in KEYS.items():
        Sk, _ = body(sx, v); P = Sk.project(V)
        delta = P - V
        # face keys only move the head; body keys never move the face's fine features much
        if k.startswith(("face", "nose", "lips")): delta *= smooth01((V[:, 1] - 1.53) / 0.04)[:, None]
        keys[k] = delta.astype(np.float32); print(sx, k, float(np.abs(delta).max()), flush=True)
    x, y, z = V[:, 0], V[:, 1], V[:, 2]; front = z > 0.0
    # ---- expressions ----
    for s, nm in ((1, "blink_L"), (-1, "blink_R")):   # glTF/Godot left = +x
        ex, ey, ez = 0.031 * s, 1.666, 0.0745
        w = smooth01(1 - np.hypot((x - ex) / 0.02, (y - (ey + 0.008)) / 0.012)) * (z > 0.06) * (y > ey - 0.002)
        D = np.zeros_like(V); D[:, 1] = -w * 0.0125; D[:, 2] = w * 0.002; keys[nm] = D
    jaw = np.array([0, 1.622, 0.0]); ang = np.radians(14)
    wj = smooth01((1.597 - y) / 0.008) * smooth01((z - 0.0) / 0.05) * smooth01((1.52 - np.abs(y - 1.56) * 0 - (1.545 - y)) * 1)
    wj = smooth01((1.598 - y) / 0.006) * smooth01((y - 1.5) / 0.03) * smooth01(z / 0.045) * smooth01((0.07 - np.abs(x)) / 0.03)
    r = V - jaw; ry = r[:, 1] * np.cos(ang) - r[:, 2] * np.sin(ang); rz = r[:, 1] * np.sin(ang) + r[:, 2] * np.cos(ang)
    D = np.zeros_like(V); D[:, 1] = (ry - r[:, 1]) * wj; D[:, 2] = (rz - r[:, 2]) * wj; keys["mouth_open"] = D
    wc = sum(smooth01(1 - np.hypot((x - s * 0.021) / 0.016, (y - 1.599) / 0.012)) for s in (1, -1)) * (z > 0.05)
    D = np.zeros_like(V); D[:, 0] = np.sign(x) * wc * 0.003; D[:, 1] = wc * 0.004; D[:, 2] = -wc * 0.002; keys["smile"] = D
    D = np.zeros_like(V); D[:, 1] = -wc * 0.004; keys["frown"] = D
    wb = smooth01(1 - np.hypot((np.abs(x) - 0.03) / 0.03, (y - 1.689) / 0.012)) * (z > 0.05)
    D = np.zeros_like(V); D[:, 1] = wb * 0.005; keys["brows_up"] = D
    D = np.zeros_like(V); D[:, 1] = -wb * 0.004 * smooth01((0.04 - np.abs(x)) / 0.03); D[:, 2] = wb * 0.002; keys["brows_angry"] = D
    # ---- regions and paint ----
    tag, names = S0.tags(V, 0.004); region = np.zeros(len(V), np.float32); col = np.ones((len(V), 3), np.float32)
    def is_(n): return tag == names.index(n) if n in names else np.zeros(len(V), bool)
    lips = is_("lips"); region[lips] = 1; col[lips] = [0.86, 0.62, 0.6]
    nails = is_("nail"); region[nails] = 2; col[nails] = [1.08, 0.98, 0.96]
    brows = (np.abs(np.abs(x) - 0.032) < 0.024) & (np.abs(y - (1.69 + 0.004 * np.cos((np.abs(x) - 0.032) * 40))) < 0.0055) & (z > 0.06)
    region[brows] = 3
    scalp = (y > 1.69 - (z < 0) * 0.05) & ~((z > 0.055) & (y < 1.735)) & (np.abs(x) < 0.1) | ((y > 1.62) & (z < -0.03) & (np.abs(x) < 0.085))
    region[scalp & ~brows] = 4
    beard = (y < 1.625) & (y > 1.54) & (z > 0.015) & (np.abs(x) < 0.075) & ~lips & ~((y > 1.605) & (np.abs(x) < 0.03))
    if sx == "m": region[beard] = 5
    # warmer, redder where blood is close to the skin; palms and soles lighter
    for k, c in (("ear", [1.0, 0.88, 0.86]), ("nose", [1.0, 0.9, 0.88])): col[is_(k)] *= c
    knees = sum(smooth01(1 - np.hypot(x - s * 0.088, (y - 0.5)) / 0.05) for s in (1, -1)) * front
    col *= (1 - 0.06 * knees[:, None] * np.array([0, 1, 1]))
    uv = np.stack([x, y], 1).astype(np.float32); uv2 = np.stack([z, region], 1).astype(np.float32)
    np.savez(f"/home/claude/b3/{sx}_built.npz", v=V, f=F, col=col.astype(np.float32), uv=uv, uv2=uv2, keynames=np.array(list(keys)), **{"k_" + k: v for k, v in keys.items()})
    json.dump({k: [float(a) for a in v] for k, v in J.items()}, open(f"/home/claude/b3/{sx}_joints.json", "w"))

for sx in sys.argv[1:] or "mf": build(sx)
