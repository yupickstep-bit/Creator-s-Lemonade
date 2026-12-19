"""Anelse Blades: one model per blade in data/items_catalog.json (82), built from its design text.
Profile (12 kinds) x Choir motif (10) x name feature x state (Silent/Fallen, Wakeful/Waking, Anelse/Feather, Tenfold/Last Light).
Blade = rasterised outline with holes -> thickness from the distance to the edge (edge bevel, spine, fullers) -> marching cubes.
Hilt = guard, grip and pommel per Choir (SDF). Writes b4v2/anelse/<id>_parts.npz + textures; anelse_export.py makes the .glb.
python3 anelse.py [old_id ...]"""
import sys, os, json, re, math, numpy as np, cv2
sys.path.insert(0, "/home/claude/scripts")
from skimage.measure import marching_cubes
from b3_sdf import Sculpt
import gate_tex as G
V3 = lambda *a: np.array(a, np.float32)
OUT = "/home/claude/b4v2/anelse"; os.makedirs(OUT, exist_ok=True)
CAT = json.load(open("/home/claude/godot_pack/data/items_catalog.json")); IT = CAT["items"]; IT = list(IT.values()) if isinstance(IT, dict) else IT
BL = [x for x in IT if x["cat"] == "anelse_blade"]
PX = 0.0008                       # 0.8 mm per pixel in the blade plane
def hx(h): h = h.lstrip("#"); return [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]

def widths(kind, t):
    """half-widths (edge A = +x, edge B = -x) in metres along t (0 guard .. 1 tip)"""
    tip = np.clip((1 - t) / 0.12, 0, 1) ** 0.8
    if "waisted" in kind: w = 0.026 - 0.008 * np.sin(np.pi * np.clip(t / 0.6, 0, 1)) + 0.012 * np.clip((t - 0.55) / 0.35, 0, 1); return w * tip, w * tip
    if "ricasso" in kind: w = np.where(t < 0.12, 0.016, 0.026); return w * tip, w * tip
    if "curved single" in kind: return 0.03 * tip ** 0.6, 0.012 + 0.0 * t
    if "sickle" in kind: a = 0.024 * np.ones_like(t); a = np.where(t > 0.75, 0.024 + 0.05 * ((t - 0.75) / 0.25) ** 1.5, a); return a * np.clip((1 - t) / 0.06, 0, 1) ** 0.5, 0.02 * tip
    if "double-fullered" in kind: w = 0.022 * tip; return w, w
    if "hooked" in kind: w = 0.018 * tip; b = w + 0.03 * np.exp(-((t - 0.82) / 0.035) ** 2); return w, b
    if "stepped" in kind: w = 0.024 + 0.008 * (np.floor(np.clip(0.3 - t, 0, 0.3) / 0.06)); return w * tip, w * tip
    if "spear" in kind: w = 0.03 * np.clip(1 - t, 0, 1) ** 0.8 + 0.004; return w * tip, w * tip
    if "leaf" in kind: w = 0.018 + 0.02 * np.sin(np.pi * np.clip(t / 0.95, 0, 1) ** 1.5); return w * tip, w * tip
    if "needle" in kind: w = 0.02 * (1 - t) ** 1.2 + 0.002; return w, w
    if "asymmetric" in kind: return 0.028 * tip, 0.02 * np.clip((0.9 - t) / 0.15, 0, 1)
    if "broad" in kind: w = 0.036 * np.ones_like(t); clip = np.clip((1 - t) / 0.07, 0, 1); return w * clip, w * np.clip((1 - t) / 0.16, 0, 1)
    return 0.025 * tip, 0.025 * tip

def blade(it):
    d = it["design"]; L = float(it.get("length_m", 1.5)) * 0.72         # blade part (the rest is hilt)
    m = re.search(r"Blade profile: ([^;]+);", d); kind = m.group(1) if m else "straight"
    choir = it.get("choir") or ""; nl = int(L / PX); nw = int(0.16 / PX)
    t = np.arange(nl) / nl; wa, wb = widths(kind, t)
    if "curved" in kind or "sickle" in kind: bend = 0.06 * t ** 2
    else: bend = np.zeros_like(t)
    y, x = np.mgrid[0:nl, 0:nw]; xc = (x - nw / 2) * PX - bend[:, None]
    mask = ((xc < wa[:, None]) & (xc > -wb[:, None])).astype(np.uint8)
    fuller = np.zeros(mask.shape, np.float32); glow = np.zeros(mask.shape, np.float32)
    def hole(cx, cy, rx, ry, angle=0):
        cv2.ellipse(mask, (int(nw / 2 + cx / PX), int(cy / PX)), (max(1, int(rx / PX)), max(1, int(ry / PX))), angle, 0, 360, 0, -1)
    # fullers
    nf = 2 if "double" in kind or "double" in d.lower() else 1
    for k in range(nf):
        off = 0 if nf == 1 else (k - 0.5) * 0.016
        cv2.line(fuller, (int(nw / 2 + off / PX), int(0.03 / PX)), (int(nw / 2 + off / PX), int(L * 0.75 / PX)), 1.0, max(2, int(0.006 / PX)))
    fuller = cv2.GaussianBlur(fuller, (0, 0), 3)
    # choir motifs
    if "Kestrel" in choir:
        for i in range(5): hole(-0.012, (0.25 + i * 0.09) * L, 0.004, 0.022, 20)
    if "Reed" in choir:
        for i in range(int(L / 0.09)): cv2.line(fuller, (0, int(i * 0.09 / PX)), (nw, int(i * 0.09 / PX)), -1.0, 3)
    if "Lantern" in choir:
        for i in range(3): hole(0, (0.3 + 0.17 * i) * L, 0.005, 0.012); cv2.ellipse(glow, (nw // 2, int((0.3 + 0.17 * i) * L / PX)), (int(0.008 / PX), int(0.016 / PX)), 0, 0, 360, 1.0, -1)
    if "Threshold" in choir: hole(0, 0.09 * L, 0.006, 0.006); cv2.rectangle(mask, (nw // 2 - int(0.003 / PX), int(0.09 * L / PX)), (nw // 2 + int(0.003 / PX), int((0.09 * L + 0.02) / PX)), 0, -1)
    if "Wayfarer" in choir:
        for i in range(8): cv2.line(fuller, (0, int((0.05 + i * 0.09) * L / PX)), (nw, int((0.09 + i * 0.09) * L / PX)), -0.6, 2)
    if "Knot" in choir:
        for i in range(int(L / 0.03)): cv2.circle(glow, (nw // 2 + int(0.012 * math.sin(i * 1.3) / PX), int(i * 0.03 / PX)), int(0.005 / PX), 0.6, 2)
    # name features (keywords)
    dl = d.lower()
    if "tear-shaped piercing" in dl: hole(0, 0.88 * L, 0.004, 0.01)
    if "window" in dl: cv2.rectangle(mask, (nw // 2 - int(0.004 / PX), int(0.2 * L / PX)), (nw // 2 + int(0.004 / PX), int(0.6 * L / PX)), 0, -1)
    if "notch" in dl or "serrat" in dl:
        for i in range(6): hole(-wb[int(0.2 * nl)] - 0.001, (0.15 + 0.03 * i) * L, 0.004, 0.004)
    # crackle (Kiln, Silent cracks)
    st = it["old_kind"]
    vo = None
    if "Kiln" in choir or st == "dead":
        G.N = 512; _, ed, _ = G.voronoi(512, 14, hash(it["old_id"]) % 999); ed = cv2.resize(ed, (nw, nl))
        crack = np.clip(1 - ed / (0.05 if "Kiln" in choir else 0.025), 0, 1); vo = crack
        if "Kiln" in choir: glow = np.maximum(glow, crack * 0.8)
    # thickness from the distance to the edge, a spine on single-edged blades, minus the fullers
    dt = cv2.distanceTransform(mask, cv2.DIST_L2, 5) * PX
    spine = 0.0055 if "single" in kind or "curved" in kind else 0.0045
    th = np.minimum(dt * 0.35, spine)
    if "single" in kind or "curved" in kind: th = th + np.clip(-xc - 0.0, 0, 0.012) * 0.15 * mask
    if "diamond" in kind: th = np.minimum(dt * 0.6, 0.009)
    th = th - fuller.clip(0, 1) * 0.0018 + np.clip(-fuller, 0, 1) * 0.0008
    th = np.where(mask > 0, np.maximum(th, 0.0006), 0)
    # voxelise (x across, y along, z thickness) and mesh
    step = 2; thc = th[::step, ::step]; nz = 28; zz = (np.arange(nz) - nz / 2 + 0.5) * 0.0005
    vol = np.abs(zz[None, None, :]) - thc[:, :, None] / 2
    vol = np.pad(vol, 1, constant_values=0.01)
    v, f, _, _ = marching_cubes(vol, 0.0, spacing=(PX * step, PX * step, 0.0005))
    v -= [PX * step, PX * step, 0.0005]; v[:, 2] -= (nz / 2) * 0.0005
    ys = v[:, 0]; xs = v[:, 1] - nw / 2 * PX + np.interp(ys / L, t, bend); zs = v[:, 2]
    V = np.stack([xs, ys + 0.0, zs], 1).astype(np.float32)
    UV = np.stack([np.clip(v[:, 1] / (nw * PX), 0, 1), np.clip(ys / L, 0, 1)], 1).astype(np.float32)
    return V, f[:, ::-1].copy(), UV, mask, fuller, glow, vo, kind, L

STATE = {"dead": dict(steel=(0.42, 0.42, 0.44), rough=0.75, glow=0.0, metal=0.85, line=(0.35, 0.45, 0.6)),
         "living": dict(steel=(0.7, 0.72, 0.76), rough=0.3, glow=0.35, metal=1.0, line=None),
         "honor": dict(steel=(0.85, 0.83, 0.78), rough=0.18, glow=0.8, metal=1.0, line=(1.0, 0.9, 0.6)),
         "one": dict(steel=(0.95, 0.95, 0.98), rough=0.08, glow=1.2, metal=1.0, line=None)}

def textures(it, mask, fuller, glow, crack, L):
    st = STATE[it["old_kind"]]; gem = hx(it["heart_stone"]["color"]) if it.get("heart_stone") else [0.8, 0.8, 0.9]
    nl, nw = mask.shape; tex = (1024, 128)
    def rs(a): return cv2.resize(a.astype(np.float32), (tex[1], tex[0]), interpolation=cv2.INTER_AREA)
    m = rs(mask); fu = rs(np.clip(fuller, 0, 1)); gl = rs(glow); cr = rs(crack) if crack is not None else np.zeros_like(m)
    G.N = 1024; n1 = cv2.resize(G.pnoise(1024, 40, hash(it["old_id"]) % 777, 3), (tex[1], tex[0]))
    col = np.ones(tex + (3,), np.float32) * np.array(st["steel"]) * (0.9 + 0.1 * n1[..., None])
    col *= (1 - 0.25 * fu)[..., None]; col *= (1 - 0.6 * cr)[..., None]
    em = np.zeros(tex + (3,), np.float32)
    k = it["old_kind"]
    if k == "dead":
        line = np.exp(-((np.arange(tex[1]) - tex[1] / 2) / 1.5) ** 2)[None, :] * np.clip(np.arange(tex[0])[:, None] / tex[0] * 1.3, 0, 1)
        em += np.array(st["line"]) * line[..., None] * 0.25
    elif k == "living":
        veins = np.clip(1 - np.abs(cv2.resize(G.pnoise(1024, 10, hash(it["name"]) % 555, 3), (tex[1], tex[0]))) * 8, 0, 1)
        em += np.array(gem) * (veins * 0.6 + gl)[..., None] * st["glow"]
    elif k == "honor":
        em += np.array(st["line"]) * fu[..., None] * 1.2 + np.array(gem) * gl[..., None]
    else:   # Tenfold: prism light splitting along the length
        hue = np.arange(tex[0])[:, None] / tex[0] * 6.28 * 1.5 + np.zeros((1, tex[1]))
        prism = np.stack([0.5 + 0.5 * np.sin(hue), 0.5 + 0.5 * np.sin(hue + 2.1), 0.5 + 0.5 * np.sin(hue + 4.2)], -1)
        em += prism * (0.35 + 0.65 * fu[..., None]); col = col * 0.7 + prism * 0.3
    em += np.array(gem) * gl[..., None] * 0.6
    rough = np.clip(st["rough"] + 0.15 * cr + 0.05 * n1, 0, 1)
    d = f"{OUT}/{it['old_id']}"; os.makedirs(d, exist_ok=True)
    def sv(n, a): cv2.imwrite(f"{d}/{n}.png", (np.clip(a, 0, 1) * 255).astype(np.uint8)[..., ::-1] if a.ndim == 3 else (np.clip(a, 0, 1) * 255).astype(np.uint8))
    sv("albedo", col ** (1 / 2.2)); sv("emission", em ** (1 / 2.2)); sv("rough", rough)
    return gem

def hilt(it, L):
    """guard, grip, pommel and heart-stone per Choir (SDF), returned as separate tagged meshes"""
    ch = it.get("choir") or ""; d = it["design"].lower(); S = Sculpt(); Sg = Sculpt()
    if "Gavel" in ch:
        S.cap(V3(-0.13, 0, 0), V3(0.13, 0, 0), 0.012, k=0.004, tag="m")
        for sx in (-1, 1):
            S.cap(V3(0.12 * sx, 0, 0), V3(0.12 * sx, -0.06, 0), 0.003, k=0.002, tag="m"); S.ell(V3(0.12 * sx, -0.07, 0), V3(0.03, 0.008, 0.03), k=0.003, tag="m")
    elif "Threshold" in ch:
        for sx in (-1, 1): S.box(V3(0.045 * sx, 0.03, 0), V3(0.008, 0.04, 0.012), r=0.002, k=0.003, tag="m")
        S.box(V3(0, 0.072, 0), V3(0.055, 0.006, 0.012), r=0.002, k=0.003, tag="m"); S.box(V3(0, -0.006, 0), V3(0.06, 0.006, 0.014), r=0.002, k=0.003, tag="m")
    elif "Cairn" in ch:
        for i in range(4): S.box(V3(0.003 * (i % 2), 0.012 + i * 0.022, 0), V3(0.04 - i * 0.004, 0.009, 0.011), r=0.003, k=0.002, tag="s")
        S.box(V3(0, -0.004, 0), V3(0.07, 0.006, 0.014), r=0.002, k=0.003, tag="m")
    elif "Knot" in ch:
        for i in range(12): a = i * 0.52; S.cap(V3(0.06 * math.cos(a), 0.012 * math.sin(a * 2), 0.012 * math.sin(a)), V3(0.06 * math.cos(a + 0.52), 0.012 * math.sin(a * 2 + 1.04), 0.012 * math.sin(a + 0.52)), 0.005, k=0.003, tag="m")
    elif "Kestrel" in ch:
        for sx in (-1, 1):
            for i in range(4): S.cap(V3(0.01 * sx, 0, 0), V3((0.05 + 0.025 * i) * sx, 0.03 - 0.012 * i, 0), 0.006 - 0.001 * i, 0.002, k=0.004, tag="m")
    elif "crab" in d:
        for sx in (-1, 1): S.cap(V3(0.01 * sx, 0, 0), V3(0.08 * sx, 0.06, 0), 0.016, 0.004, k=0.006, tag="m")
    elif "serpent" in d:
        for i in range(16): a = i * 0.45; S.ell(V3(0.055 * math.cos(a), 0.008 * math.sin(i), 0.018 * math.sin(a)), V3(0.012, 0.01, 0.012), k=0.006, tag="m")
    else:
        S.cap(V3(-0.1, 0.0, 0), V3(0.1, 0.0, 0), 0.01, 0.006, k=0.004, tag="m")
        for sx in (-1, 1): S.ell(V3(0.1 * sx, 0.006, 0), V3(0.014, 0.014, 0.014), k=0.004, tag="m")
    gl = 0.24 if it.get("length_m", 1.5) >= 1.5 else 0.2
    S.cap(V3(0, -0.01, 0), V3(0, -gl, 0), 0.016, 0.015, k=0.003, tag="g")                     # grip
    for i in range(int(gl / 0.018)): S._push("add", (lambda yy: (lambda P: np.maximum(np.hypot(P[..., 0], P[..., 2]) - 0.0175, np.abs(P[..., 1] - yy) - 0.003)))(-0.02 - i * 0.018), V3(0, -0.02 - i * 0.018, 0), 0.02, 0.0015, "g")
    if "Wayfarer" in ch:
        for i in range(8): a = i * math.pi / 4; S.cap(V3(0, -gl - 0.025, 0), V3(0.035 * math.cos(a), -gl - 0.025 + 0.035 * math.sin(a), 0), 0.006, 0.001, k=0.003, tag="m")
    S.ell(V3(0, -gl - 0.022, 0), V3(0.026, 0.03, 0.026), k=0.006, tag="m")                    # pommel
    Sg.ell(V3(0, 0.012, 0.0), V3(0.013, 0.016, 0.009), k=0.002)                                   # heart-stone where blade meets guard
    if "pommel" in d and "heart-stone in the pommel" in d: Sg.ell(V3(0, -gl - 0.022, 0.02), V3(0.012, 0.012, 0.008), k=0.002)
    if it["old_kind"] == "one":
        for i in range(10): Sg.ell(V3(0, 0.08 + i * 0.09, 0.0045), V3(0.004, 0.004, 0.002), k=0.001)
    Vh, Fh = S.mesh(V3(-0.16, -gl - 0.07, -0.05), V3(0.16, 0.12, 0.05), 0.0012, block=40)
    tag, names = S.tags(Vh, 0.0015)
    Vg, Fg = Sg.mesh(V3(-0.03, -gl - 0.05, -0.03), V3(0.03, 1.0, 0.03), 0.001, block=40)
    return Vh, Fh, tag, names, Vg, Fg

if __name__ == "__main__":
    ids = sys.argv[1:] or [x["old_id"] for x in BL]
    for it in BL:
        if it["old_id"] not in ids: continue
        V, F, UV, mask, fuller, glow, crack, kind, L = blade(it)
        gem = textures(it, mask, fuller, glow, crack, L)
        Vh, Fh, tag, names, Vg, Fg = hilt(it, L)
        np.savez(f"{OUT}/{it['old_id']}_parts.npz", bv=V, bf=F, buv=UV, hv=Vh, hf=Fh, htag=tag, hnames=np.array([str(n) for n in names]), gv=Vg, gf=Fg, gem=np.array(gem))
        print(it["old_id"], it["name"], kind, len(V), len(Vh), flush=True)
