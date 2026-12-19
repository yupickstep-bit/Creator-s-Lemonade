"""Batch 3: surface textures for people (tiling detail sets, tinted in Godot): skin, linen, wool, leather,
fur, bone, chainmail, scales, hair. Written with godot_tex.write_set into assets/textures/people/."""
import sys, numpy as np, cv2
sys.path.insert(0, "/home/claude/scripts")
import texlib as T
from godot_tex import write_set
from b2a_world import scan, N

def grey(col):   # tintable: keep the detail, take most of the colour out (the tint comes from Godot)
    l = T.lum(col)[..., None]; return np.clip(l + (col - l) * 0.25, 0, 1) / max(float(l.mean()), 1e-3) * 0.5

def skin():
    n = N; h = 0.5 * T.tnoise(60, n=n, seed=1) + 0.3 * T.tnoise(20, n=n, seed=2) + 0.2 * T.tnoise(6, n=n, seed=3)
    pores = np.zeros((n, n), np.float32); rng = np.random.default_rng(4)
    for _ in range(26000): cv2.circle(pores, (int(rng.uniform(0, n)), int(rng.uniform(0, n))), 1, 1.0, -1)
    h = T.norm01(h) - cv2.GaussianBlur(pores, (0, 0), 0.8) * 0.4
    col = np.dstack([0.5 + 0.04 * (h - 0.5), 0.5 + 0.02 * (h - 0.5), 0.5 + 0.0 * h]) * (0.92 + 0.16 * T.tnoise(8, n=n, seed=5)[..., None])
    rough = np.clip(0.5 + 0.15 * T.tnoise(10, n=n, seed=6), 0, 1)
    write_set("people/skin", col, T.normal_from_h(h, 2.5), rough, np.clip(0.85 + 0.15 * h, 0, 1), uv_metres=0.12,
              notes="Skin detail (pores, fine texture). Grey around 0.5: multiply by the skin tone in the shader.")

def chainmail():
    n = N; yy, xx = np.mgrid[0:n, 0:n].astype(np.float32); cell = n / 32
    gx = (xx % cell) / cell - 0.5; gy = (yy % cell) / cell - 0.5; row = (yy // cell) % 2; gx2 = ((xx + cell / 2) % cell) / cell - 0.5
    rings = np.where(row > 0, np.hypot(gx2, gy * 1.2), np.hypot(gx, gy * 1.2))
    h = np.clip(1 - np.abs(rings - 0.33) / 0.09, 0, 1) ** 0.6
    col = np.dstack([h * 0.5 + 0.02] * 3); col = col * (0.85 + 0.3 * T.tnoise(6, n=n, seed=7)[..., None])
    write_set("people/chainmail", col, T.normal_from_h(h, 10), np.clip(0.35 + 0.4 * (1 - h), 0, 1), np.clip(0.3 + 0.7 * h, 0, 1), metal=np.clip(h * 1.5, 0, 1), uv_metres=0.25,
              notes="Riveted mail rings (metal). Tint with the metal colour.")

def scales():
    n = N; yy, xx = np.mgrid[0:n, 0:n].astype(np.float32); cell = n / 16
    row = (yy // (cell * 0.7)).astype(int); off = (row % 2) * cell / 2
    gx = ((xx + off) % cell) / cell - 0.5; gy = (yy % (cell * 0.7)) / (cell * 0.7)
    d = np.hypot(gx, (gy - 0.15) * 0.9); h = np.clip(1 - d / 0.62, 0, 1) ** 0.5 * (0.6 + 0.4 * gy)
    col = np.dstack([h * 0.5 + 0.05] * 3) * (0.9 + 0.2 * T.tnoise(5, n=n, seed=8)[..., None])
    write_set("people/scales", col, T.normal_from_h(h, 8), np.clip(0.3 + 0.4 * (1 - h), 0, 1), np.clip(0.4 + 0.6 * h, 0, 1), metal=np.clip(h, 0, 1) * 0.7, uv_metres=0.3,
              notes="Overlapping scales (dragonscale, scale mail, serpent armour). Tint as needed.")

def hair():
    n = N; rng = np.random.default_rng(9); h = np.zeros((n, n), np.float32)
    for _ in range(7000):
        x0 = rng.uniform(0, n); L = rng.uniform(80, 400); y0 = rng.uniform(0, n); w = rng.uniform(0.6, 1.6); b = rng.uniform(0.3, 1)
        cv2.line(h, (int(x0), int(y0)), (int(x0 + rng.normal(0, 8)), int(y0 + L)), float(b), max(1, int(w)), cv2.LINE_AA)
        cv2.line(h, (int(x0), int(y0 - n)), (int(x0 + rng.normal(0, 8)), int(y0 + L - n)), float(b), max(1, int(w)), cv2.LINE_AA)
    h = np.clip(cv2.GaussianBlur(h, (0, 0), 0.7), 0, 1)
    col = np.dstack([0.35 + 0.3 * h] * 3)
    write_set("people/hair", col, T.normal_from_h(h, 4), np.clip(0.55 - 0.25 * h, 0, 1), np.clip(0.6 + 0.4 * h, 0, 1), uv_metres=0.15,
              notes="Hair strands running down (V). Grey: multiply by the hair colour.")

def scanned(name, asset, uvm, note, keepcol=False, **g):
    col, nrm, rough, ao, hgt = scan(asset, **g)
    write_set(f"people/{name}", col if keepcol else grey(col), nrm, rough, ao, uv_metres=uvm, notes=note + f" Source: Poly Haven '{asset}' (CC0).")

if __name__ == "__main__":
    skin(); print("skin", flush=True); chainmail(); print("mail", flush=True); scales(); print("scales", flush=True); hair(); print("hair", flush=True)
    scanned("linen", "rough_linen", 0.4, "Coarse linen (shirts, tunics, robes, dresses). Grey: tint per outfit."); print("linen", flush=True)
    scanned("wool", "wool_boucle", 0.4, "Rough wool (cloaks, hoods, trews). Grey: tint per outfit."); print("wool", flush=True)
    scanned("burlap", "hessian_230", 0.4, "Burlap / sackcloth (poor clothes, loincloth). Grey: tint."); print("burlap", flush=True)
    scanned("leather", "brown_leather", 0.5, "Leather (boots, belts, jerkins, straps). Grey: tint."); print("leather", flush=True)
    scanned("fur", "curly_teddy_natural", 0.3, "Fur (fur boots, wolf hood, mantles). Grey: tint."); print("fur", flush=True)
    scanned("bone", "marble_rock_03", 0.5, "Bone (bone armour, masks, trinkets). Light colour kept.", keepcol=True, sat=0.3, dark=1.1, tint=(1.05, 1.0, 0.9)); print("bone", flush=True)
