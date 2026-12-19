"""Write a texture set the way the Godot pack expects it (see godot_pack/scripts/quality/texture_set.gd):
<set>/high (2048) and <set>/medium (1024): albedo.png (sRGB), normal.png (OpenGL, Y+), orm.png (R AO, G rough, B metal)
<set>/low (256): albedo.png with light and shade painted in (Low has no normal or orm maps)
<set>/set.json: uv_metres, triplanar, alpha, emission and notes."""
import os, json, numpy as np, cv2
from PIL import Image
PACK = "/home/claude/godot_pack/assets/textures"

def _srgb(lin): return np.clip(np.clip(lin, 0, 1) ** (1 / 2.2), 0, 1)
def _u8(x): return (np.clip(x, 0, 1) * 255 + 0.5).astype(np.uint8)
def _rs(a, n): return cv2.resize(a, (n, n), interpolation=cv2.INTER_AREA) if a.shape[0] != n else a
def _png(path, arr):
    """high/ and medium/ maps are saved as WebP (q90, q95 for normals) to keep the pack small; low/ stays PNG"""
    os.makedirs(os.path.dirname(path), exist_ok=True)
    if "/low/" in path: Image.fromarray(arr).save(path, compress_level=6); return
    path = path[:-4] + ".webp"; Image.fromarray(arr).save(path, quality=95 if "normal" in path else 90, method=4)

def write_set(rel, col_lin, nrm, rough, ao, metal=None, alpha=None, emission=None, uv_metres=2.5, triplanar=False, notes="", low_rough=None, emission_energy=1.5):
    """col_lin HxWx3 linear; nrm HxWx3 in -1..1 (OpenGL: +Y up); rough/ao/metal HxW 0..1; alpha HxW; emission HxWx3 linear"""
    root = os.path.join(PACK, rel); N = col_lin.shape[0]
    metal = np.zeros_like(rough) if metal is None else metal
    for tier, n in (("high", 2048), ("medium", 1024)):
        if N < n: n = N
        c = _srgb(_rs(col_lin, n)); rgb = _u8(c)
        if alpha is not None: rgb = np.dstack([rgb, _u8(_rs(alpha, n))])
        _png(f"{root}/{tier}/albedo.png", rgb)
        nn = _rs(nrm, n); nn = nn / np.maximum(np.linalg.norm(nn, axis=2, keepdims=True), 1e-6)
        _png(f"{root}/{tier}/normal.png", _u8(nn * 0.5 + 0.5))
        _png(f"{root}/{tier}/orm.png", _u8(np.dstack([_rs(ao, n), _rs(rough, n), _rs(metal, n)])))
        if emission is not None: _png(f"{root}/{tier}/emission.png", _u8(_srgb(_rs(emission, n))))
    # Low: light from the upper left, ambient occlusion and a touch of shine painted into the colour
    n = 256; L = np.array([-0.45, 0.5, 0.74], np.float32); L /= np.linalg.norm(L)
    nn = _rs(nrm, n); nn = nn / np.maximum(np.linalg.norm(nn, axis=2, keepdims=True), 1e-6)
    lam = np.clip(nn @ L, 0, 1); sh = 0.62 + 0.5 * lam
    lit = _rs(col_lin, n) * (sh * (0.55 + 0.45 * _rs(ao, n)))[..., None]
    if emission is not None: lit = lit + _rs(emission, n)
    rgb = _u8(_srgb(lit))
    if alpha is not None: rgb = np.dstack([rgb, _u8(_rs(alpha, n))])
    _png(f"{root}/low/albedo.png", rgb)
    if emission is not None: _png(f"{root}/low/emission.png", _u8(_srgb(_rs(emission, n))))
    info = {"uv_metres": uv_metres, "triplanar": triplanar, "alpha_scissor": alpha is not None, "notes": notes,
            "low_roughness": float(low_rough if low_rough is not None else np.clip(rough.mean(), 0.3, 1))}
    if emission is not None: info["emission_energy"] = emission_energy
    json.dump(info, open(f"{root}/set.json", "w"), indent=1)
    return root

def preview(rel, size=256):
    """a lit sphere-free swatch: high albedo shaded by its normal, for contact sheets"""
    root = os.path.join(PACK, rel)
    a = np.asarray(Image.open(f"{root}/high/albedo.webp").convert("RGB")).astype(np.float32) / 255
    nm = np.asarray(Image.open(f"{root}/high/normal.webp").convert("RGB")).astype(np.float32) / 255 * 2 - 1
    o = np.asarray(Image.open(f"{root}/high/orm.webp").convert("RGB")).astype(np.float32) / 255
    a, nm, o = _rs(a, size * 2), _rs(nm, size * 2), _rs(o, size * 2)
    L = np.array([-0.5, 0.55, 0.67], np.float32); L /= np.linalg.norm(L)
    lam = np.clip(nm @ L, 0, 1); H = (L + np.array([0, 0, 1], np.float32)); H /= np.linalg.norm(H)
    spec = np.clip(nm @ H, 0, 1) ** (4 + 60 * (1 - o[..., 1]) ** 2) * (1 - o[..., 1]) * 0.6
    lin = (a ** 2.2) * (0.35 + 0.9 * lam)[..., None] * o[..., 0:1] + spec[..., None] * (0.04 + 0.96 * o[..., 2:3] * a ** 2.2)
    return _u8(_srgb(lin))[:size, :size]
