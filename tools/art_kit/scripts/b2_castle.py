"""Batch 2: castle and dungeon."""
import sys
sys.path.insert(0, "/home/claude/scripts")
from texlib import *
from b1_shops import scan_mat

def blockwall(key, thr, base, sat_tint, seed, damp_k, moss_k, soot_k, salt_k):
    sc = ph("rock_face_03")
    P = planks(orig(f"blender/tex/{key}/c.webp"), thr, sc, seed=seed, gap_px=5, bev=12, vary=0.22)
    surf = norm01(lum(P["col"]))
    col = np.array(base, np.float32) * np.array(sat_tint, np.float32) * (0.5 + 0.85 * surf)[..., None]
    bv = bevel(P["solid"], 12)
    col = col * (0.45 + 0.55 * smooth(0, 0.6, bv))[..., None]
    mortar = 1 - P["solid"]
    col = mix(col, np.array([0.025, 0.026, 0.022], np.float32), mortar)
    yy = np.linspace(0, 1, R, dtype=np.float32)[:, None] * np.ones((1, R), np.float32)
    streak = blur(tnoise(40, 2, seed=seed + 1), 1) ** 2
    vert = cv2.resize(cv2.resize(tnoise(30, 3, seed=seed + 2), (R, 32)), (R, R), interpolation=cv2.INTER_CUBIC)
    damp = smooth(0.5, 0.8, tnoise(3, 4, seed=seed + 3) * 0.6 + vert * 0.5) * damp_k
    col = col * (1 - 0.45 * damp)[..., None]
    moss = np.clip(blur(mortar, 4) * 1.5, 0, 1) * smooth(0.45, 0.7, tnoise(8, 3, seed=seed + 4)) * moss_k
    moss = np.maximum(moss, smooth(0.6, 0.85, vert * streak * 2) * moss_k * 0.5)
    col = mix(col, np.array([0.028, 0.038, 0.014], np.float32) * (0.6 + 0.8 * streak)[..., None], np.clip(moss, 0, 1))
    soot = smooth(0.55, 0.85, tnoise(5, 4, seed=seed + 5)) * soot_k
    col = col * (1 - 0.6 * soot)[..., None]
    salt = smooth(0.7, 0.9, vert) * smooth(0.4, 0.8, streak) * salt_k
    col = mix(col, np.array([0.3, 0.3, 0.27], np.float32), salt * 0.6)
    rough = np.clip(P["rough"] * 0.5 + 0.45 - 0.35 * damp + 0.2 * moss, 0.08, 1)
    return write_world(key, col, P["h"], rough, nstr=10, ndetail=P["nrm"], dk=0.55)

def castle():
    return blockwall("castle", 0.2, (0.2, 0.2, 0.19), (0.97, 1.0, 0.96), 201, damp_k=0.6, moss_k=0.8, soot_k=0.3, salt_k=0.0)

def dwall():
    return blockwall("dwall", 0.2, (0.175, 0.168, 0.158), (1.0, 0.97, 0.93), 211, damp_k=0.8, moss_k=0.35, soot_k=0.45, salt_k=0.8)

def dfloor():
    s = ph("monastery_stone_floor")
    col, h, r, nrm, ao = s["col"], s["h"], s["rough"], s["nrm"], s["ao"]
    hn = h; local = hn - blur(hn, 24)
    crev = np.maximum(smooth(-0.02, -0.12, local) * smooth(0.9, 0.5, ao), smooth(np.percentile(hn, 30), np.percentile(hn, 12), hn))
    tops = smooth(0.03, 0.12, local)
    damp = smooth(0.48, 0.72, tnoise(3, 3, seed=221) * 0.7 + tnoise(10, 4, seed=222) * 0.3)
    l = lum(col)[..., None]; col = l + (col - l) * 0.65
    col = 0.72 * col ** 1.12 / (np.percentile(col, 50) ** 0.12) * np.array([0.92, 0.95, 1.0], np.float32)
    col = mix(col, np.array([0.018, 0.015, 0.012], np.float32), crev * 0.7)
    col = col * (1 - 0.35 * damp)[..., None] * (1 + 0.18 * tops)[..., None]
    mid = tnoise(10, 4, seed=223); moss = crev * smooth(0.42, 0.62, mid) * 0.8
    col = mix(col, np.array([0.035, 0.045, 0.018], np.float32), moss)
    r = np.clip(np.maximum(r * (1 - 0.45 * damp) * (1 - 0.25 * tops), crev * 0.92), 0.08, 1)
    return write_world("dfloor", col, h, r, nstr=8, ndetail=nrm, dk=0.6, ao=ao)

def dceil():
    s = ph("rock_face_03")
    col = np.array([0.125, 0.122, 0.116], np.float32) * (0.45 + 0.9 * norm01(lum(s["col"])))[..., None]
    soot = smooth(0.45, 0.8, tnoise(3, 4, seed=231)); col = col * (1 - 0.55 * soot)[..., None]
    wet = smooth(0.55, 0.8, tnoise(6, 4, seed=232))
    drip = smooth(0.8, 0.95, tnoise(90, 1, seed=233)) * wet
    col = col * (1 - 0.3 * wet)[..., None] + 0.03 * drip[..., None]
    r = np.clip(s["rough"] * 0.7 + 0.3 - 0.45 * wet, 0.06, 1)
    return write_world("dceil", col, s["h"], r, nstr=9, ndetail=s["nrm"], dk=0.6, ao=s["ao"])

def cfloor():
    return scan_mat("cfloor", "rocks_ground_02", 1, sat=0.6, dark=0.7, tint=(0.97, 0.95, 0.92), nstr=8, moss=0.15, seed=241)

if __name__ == "__main__":
    for k in sys.argv[1:]: print(k, globals()[k]())
