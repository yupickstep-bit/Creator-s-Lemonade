"""Batch 1: shops and town. Run: python3 b1_shops.py KEY [KEY...]"""
import sys
sys.path.insert(0, "/home/claude/scripts")
from texlib import *

def timber(rot=False, seed=0):
    """dark old timber: rough_wood scan, graded"""
    s = ph("rough_wood")
    col, h, r, nrm = s["col"], s["h"], s["rough"], s["nrm"]
    if rot:
        col, h, r, nrm = rot90(col), rot90(h), rot90(r), rot90(nrm)[..., [1, 0, 2]] * np.array([-1, 1, 1], np.float32)
    col = grade(col, sat=0.8, dark=0.34, tint=(1.0, 0.86, 0.7))
    return col, h, r, nrm

def frame_mask():
    """timber frame measured from the original (512 units): 16-wide edge posts and rails
    (they pair up across tiles), a 32-wide middle post, 24-wide X braces in each bay"""
    S = 4; n = R * S; k = n / 512
    m = np.zeros((n, n), np.uint8)
    def rect(x0, y0, x1, y1): cv2.rectangle(m, (int(x0 * k), int(y0 * k)), (int(x1 * k) - 1, int(y1 * k) - 1), 255, -1)
    rect(0, 0, 16, 512); rect(496, 0, 512, 512); rect(0, 0, 512, 16); rect(0, 496, 512, 512); rect(240, 0, 272, 512)
    for x0 in (16, 272):
        x1 = x0 + 224
        for a, b in (((x0, 16), (x1, 496)), ((x1, 16), (x0, 496))):
            cv2.line(m, (int(a[0] * k), int(a[1] * k)), (int(b[0] * k), int(b[1] * k)), 255, int(24 * k), cv2.LINE_AA)
    return cv2.resize(m.astype(np.float32) / 255, (R, R), interpolation=cv2.INTER_AREA)

def plaster():
    beam = frame_mask()
    bv = bevel(beam, 7)
    p = ph("worn_mossy_plasterwall")
    pc = grade(p["col"], sat=0.55, dark=1.4, tint=(1.0, 0.92, 0.78))
    pc = pc * (pc.mean() ** -0.25 * 0.62 ** 0.25) ** 0  # keep the scan's own contrast
    # grime collects against the timbers and runs down from them
    near = blur(beam, 10); runs = blur(shift(beam, 0, 18), 14) * tnoise(40, 3, seed=3)
    grime = np.clip(near * 0.6 + runs * 0.8, 0, 1) * (1 - beam)
    pc = mix(pc, pc * np.array([0.5, 0.46, 0.4], np.float32), grime * 0.75)
    tc, th, tr, tn = timber()
    col = mix(pc, tc, beam)
    h = (p["h"] * 0.35) * (1 - beam) + (0.55 + 0.35 * bv + th * 0.25) * beam
    rough = mix(p["rough"] * 0.9 + 0.08, tr * 0.85 + 0.12, beam)
    det = mix(p["nrm"], tn, beam)
    return write_world("plaster", col, h, rough, nstr=7, ndetail=det, dk=0.5, ao=p["ao"])

def wood():
    grain = ph("rough_wood")
    P = planks(orig("blender/tex/wood/c.webp"), 0.07, grain, seed=5, gap_px=3, bev=6)
    col = grade(P["col"], sat=0.8, dark=0.62, tint=(1.0, 0.88, 0.72))
    dirt = tnoise(3, 4, seed=11); low = smooth(0.6, 1.0, np.linspace(0, 1, R, dtype=np.float32))[:, None]
    col = col * (0.82 + 0.3 * dirt)[..., None]
    return write_world("wood", col, P["h"], P["rough"], nstr=7, ndetail=P["nrm"], dk=0.55)

def iron(seed=0):
    m = ph("rusty_metal_04")
    c = m["col"]; rust = smooth(0.95, 1.2, (c[..., 0] - c[..., 2]) / (c.mean(2) + 0.02))
    blackiron = np.array([0.028, 0.028, 0.03], np.float32) * (0.6 + 0.9 * norm01(lum(c)))[..., None]
    rustc = np.array([0.16, 0.06, 0.025], np.float32) * (0.5 + 0.8 * norm01(lum(c)))[..., None]
    col = mix(blackiron, rustc, rust * 0.85)
    rough = np.clip(0.45 + 0.5 * rust, 0, 1)
    return col, m["h"], rough, m["nrm"]

def door():
    k = R / 512
    gm = np.zeros((R, R), np.uint8)
    for x in (0, 105.5, 213.5, 312, 407, 512):
        cv2.line(gm, (int(x * k), 0), (int(x * k), R - 1), 1, int(7 * k))
    grain = ph("rough_wood")
    P = planks(None, 0, grain, seed=9, bev=7, vary=0.18, gap_mask=gm)
    wcol = grade(P["col"], sat=0.9, dark=0.56, tint=(1.0, 0.84, 0.66))
    # iron: two bands with rivets, a back plate and a ring
    S = 4; big = np.zeros((R * S, R * S), np.uint8); kk = k * S
    for y0, y1 in ((78, 126), (386, 433)):
        cv2.rectangle(big, (0, int(y0 * kk)), (R * S, int(y1 * kk)), 255, -1)
    cv2.circle(big, (int(408 * kk), int(226 * kk)), int(19 * kk), 255, -1, cv2.LINE_AA)
    band = cv2.resize(big.astype(np.float32) / 255, (R, R), interpolation=cv2.INTER_AREA)
    ringm = np.zeros((R * S, R * S), np.uint8)
    cv2.circle(ringm, (int(408 * kk), int(268 * kk)), int(30 * kk), 255, int(11 * kk), cv2.LINE_AA)
    ringm = cv2.resize(ringm.astype(np.float32) / 255, (R, R), interpolation=cv2.INTER_AREA)
    yy, xx = np.mgrid[0:R, 0:R].astype(np.float32)
    riv = np.zeros((R, R), np.float32)
    for yc in ((78 + 126) / 2, (386 + 433) / 2):
        for xc in np.arange(26, 512, 51.2):
            d = np.sqrt((xx - xc * k) ** 2 + (yy - yc * k) ** 2) / (8 * k)
            riv = np.maximum(riv, np.sqrt(np.clip(1 - d * d, 0, 1)))
    ic, ih, ir, inn = iron()
    metal = np.clip(band + ringm, 0, 1)
    bb = bevel(band, 4); rb = blur(ringm, 2.5)
    h = P["h"] * 0.6 * (1 - metal) + (0.55 + 0.06 * bb + 0.04 * ih) * band + 0.3 * riv * band + (0.45 + 0.35 * rb) * ringm * (1 - band)
    h = np.clip(h, 0, 1)
    col = mix(wcol, ic * (1 + 0.6 * riv)[..., None], metal)
    # rust stains bleed down from the bands into the wood
    stain = blur(shift(band, 0, 14), 9) * (1 - metal) * tnoise(30, 3, seed=4)
    col = mix(col, col * np.array([0.75, 0.45, 0.28], np.float32) * 1.2, np.clip(stain * 1.2, 0, 0.6))
    rough = mix(P["rough"], ir * 0.9, metal)
    det = mix(P["nrm"], inn, metal)
    return write_world("door", col, h, rough, nstr=8, ndetail=det, dk=0.5, metal=metal * (1 - ir) * 0.8)

def window():
    oc = orig("blender/tex/window/c.webp"); og = orig("blender/tex/window/g.webp")
    glass_area = mask_from(lum(og), 0.12, 0.03, pre_blur=1.5)            # panes incl. their lead
    ga = (glass_area > 0.5).astype(np.uint8); pk = 13
    ga = cv2.morphologyEx(cv2.copyMakeBorder(ga, pk, pk, pk, pk, W), cv2.MORPH_CLOSE, np.ones((pk, pk), np.uint8))[pk:-pk, pk:-pk]
    glass_area = (blur(ga.astype(np.float32), 1.5) > 0.5).astype(np.float32)
    lead = mask_from(lum(og), 0.2, 0.06, invert=True, pre_blur=0.5) * glass_area
    lead = wdilate((lead > 0.5).astype(np.uint8), 3).astype(np.float32)
    lead = np.clip(blur(lead, 0.8), 0, 1) * glass_area
    frame = 1 - glass_area
    g = np.random.default_rng(21)
    cells = wrap_labels((glass_area > 0.5) & (lead < 0.5))
    tone = 1 + g.uniform(-0.18, 0.18, cells.max() + 1).astype(np.float32); tone[0] = 1
    hue = g.uniform(-1, 1, cells.max() + 1).astype(np.float32)
    amber = np.array([0.36, 0.17, 0.04], np.float32); greenish = np.array([0.2, 0.18, 0.06], np.float32)
    t = (hue[cells] * 0.5 + 0.5)[..., None]
    wav = tnoise(18, 3, seed=31); bub = smooth(0.82, 0.9, tnoise(140, 1, seed=32))
    glass = (amber * (1 - t) + greenish * t) * tone[cells][..., None] * (0.75 + 0.45 * wav)[..., None]
    grime = blur(lead + frame, 6) * 0.7 + 0.25 * tnoise(6, 3, seed=33)
    glass = glass * (1 - 0.6 * np.clip(grime, 0, 1))[..., None] + 0.04 * bub[..., None]
    leadc = np.array([0.03, 0.03, 0.032], np.float32) * (0.7 + 0.6 * tnoise(60, 2, seed=34))[..., None]
    tc, th, tr, tn = timber()
    bv = bevel(frame, 9)
    col = tc * frame[..., None] + glass * (glass_area * (1 - lead))[..., None] + leadc * lead[..., None]
    h = frame * (0.55 + 0.3 * bv + 0.15 * th) + glass_area * (0.15 + 0.05 * wav + 0.25 * blur(lead, 1.2))
    rough = frame * (tr * 0.85 + 0.12) + glass_area * (1 - lead) * (0.12 + 0.5 * np.clip(grime, 0, 1)) + lead * 0.55
    det = tn * frame[..., None] + np.dstack([np.zeros_like(wav)] * 3)
    glow = glass * (glass_area * (1 - lead))[..., None] * 1.1
    return write_world("window", col, h, rough, nstr=8, ndetail=det, dk=0.5, glow=np.clip(glow, 0, 1))

def scan_mat(key, asset, k=1, sat=0.7, dark=0.8, tint=(0.95, 0.96, 1.0), nstr=6, moss=0.0, seed=0, rot=False):
    s = ph(asset)
    col, h, r, nrm, ao = (rep(s[x], k) for x in ("col", "h", "rough", "nrm", "ao"))
    if rot:
        col, h, r, ao = rot90(col), rot90(h), rot90(r), rot90(ao); nrm = rot90(nrm)[..., [1, 0, 2]] * np.array([-1, 1, 1], np.float32)
    col = grade(col, sat, dark, tint)
    if moss:
        cav = 1 - cavity(h, 2, 10)
        mm = smooth(0.5, 0.75, tnoise(4, 4, seed=seed) * 0.7 + cav * 0.6) * moss
        mc = np.array([0.03, 0.04, 0.015], np.float32) * (0.6 + 0.8 * tnoise(40, 2, seed=seed + 1))[..., None]
        col = mix(col, mc, mm); r = np.maximum(r, mm * 0.95)
    return write_world(key, col, h, r, nstr=nstr, ndetail=nrm, dk=0.6, ao=ao)

def roof():
    """clay pantiles: 8 columns x 4 courses like the original; each tile a half-barrel,
    thicker at its lower lip, tone and wear per tile, moss in the valleys"""
    G = tile_grid(8, 4, stagger=0.0, seed=51)
    sc = ph("clay_plaster")
    u, v, rnd = G["u"], G["v"], G["rnd"][G["cid"]]
    barrel = np.sqrt(np.clip(1 - (2 * u - 1) ** 2, 0, 1))
    lip = smooth(0.80, 0.97, v); valley = 1 - barrel
    h = 0.15 + 0.55 * barrel * (0.55 + 0.45 * v) + 0.12 * lip * barrel - 0.25 * smooth(0.97, 1.0, v)
    h = h + 0.08 * sample_scan(sc, G, "h")
    base = np.array([0.30, 0.10, 0.05], np.float32) * (0.75 + 0.5 * rnd[..., 2:3])
    surf = norm01(lum(sample_scan(sc, G, "col")))
    col = base * (0.7 + 0.5 * surf)[..., None]
    col = grade(col, sat=0.7, dark=0.62, tint=(0.95, 0.9, 0.88))
    soot = tnoise(3, 4, seed=52); col = col * (0.7 + 0.45 * soot)[..., None]
    cav = smooth(0.4, 0.9, valley) * smooth(0.0, 0.5, v)
    mm = smooth(0.45, 0.7, tnoise(5, 4, seed=53) * 0.6 + cav * 0.6) * 0.8
    mc = np.array([0.03, 0.04, 0.015], np.float32) * (0.6 + 0.8 * tnoise(50, 2, seed=54))[..., None]
    col = mix(col, mc, mm)
    col = col * (0.22 + 0.78 * barrel ** 0.7)[..., None] * (1 + 0.35 * smooth(0.55, 0.95, barrel) * smooth(0.3, 0.7, u))[..., None]
    col = col * (0.55 + 0.45 * smooth(0.0, 0.25, v))[..., None]
    rough = np.clip(0.7 + 0.25 * mm + 0.1 * surf, 0, 1)
    return write_world("roof", col, h, rough, nstr=28)

def slate_tiles(key, tint, seed):
    """slates: 4 across x 6 courses, staggered; each slate tilts out at its lower edge, chipped corners"""
    G = tile_grid(4, 6, stagger=0.5, seed=seed)
    sc = ph("dark_rock")
    u, v, rnd = G["u"], G["v"], G["rnd"][G["cid"]]
    chip = tnoise(60, 3, seed=seed + 1)
    edge = np.minimum(np.minimum(u, 1 - u) * 4, 1) * smooth(0.0, 0.04, 1 - v + (chip - 0.5) * 0.06)
    gapx = smooth(0.0, 0.012, np.minimum(u, 1 - u) + (chip - 0.5) * 0.01)
    h = (0.25 + 0.5 * v + 0.12 * sample_scan(sc, G, "h")) * gapx
    h = h + 0.05 * (rnd[..., 3:4][..., 0] - 0.5)
    tone = 0.7 + 0.6 * rnd[..., 2:3]
    surf = norm01(lum(sample_scan(sc, G, "col")))
    col = np.array([0.075, 0.08, 0.085], np.float32) * np.array(tint, np.float32) * (0.55 + 0.9 * surf)[..., None] * tone
    col = col * (0.4 + 0.6 * gapx)[..., None] * (0.75 + 0.25 * v)[..., None]
    lichen = smooth(0.7, 0.85, tnoise(24, 3, seed=seed + 2) * 0.7 + tnoise(4, 3, seed=seed + 4) * 0.3) * 0.45
    col = mix(col, np.array([0.09, 0.095, 0.06], np.float32) * (0.6 + 0.6 * chip)[..., None], lichen)
    wet = tnoise(3, 3, seed=seed + 3)
    rough = np.clip(sample_scan(sc, G, "rough") * 0.8 + 0.1 - 0.25 * smooth(0.55, 0.8, wet) + 0.3 * lichen, 0.1, 1)
    return write_world(key, col, h, rough, nstr=10, ndetail=sample_scan(sc, G, "nrm"), dk=0.5)

def slate():  return slate_tiles("slate", (0.92, 0.97, 1.02), 61)
def violet(): return slate_tiles("violet", (0.95, 0.82, 1.12), 71)

def stone_surface(G_or_P, sc, tone_rng=0.25, base=(0.16, 0.155, 0.145)):
    return None

def trim():
    """dressed stone blocks along the original mortar lines; soot and damp in the joints"""
    sc = ph("dark_rock")
    P = planks(orig("blender/tex/trim/c.webp"), 0.2, sc, seed=81, gap_px=5, bev=10, vary=0.2)
    surf = norm01(lum(P["col"]))
    col = np.array([0.15, 0.145, 0.135], np.float32) * (0.55 + 0.8 * surf)[..., None]
    col = col * (0.4 + 0.6 * smooth(0, 0.6, bevel(P["solid"], 10)))[..., None]
    mortar = 1 - P["solid"]
    col = mix(col, np.array([0.03, 0.032, 0.025], np.float32), mortar)
    damp = smooth(0.55, 0.8, tnoise(4, 4, seed=82)); col = col * (1 - 0.35 * damp)[..., None]
    moss = blur(mortar, 3) * smooth(0.5, 0.7, tnoise(10, 3, seed=83)) * 0.8
    col = mix(col, np.array([0.03, 0.04, 0.015], np.float32), np.clip(moss, 0, 1))
    rough = np.clip(P["rough"] * 0.6 + 0.35 - 0.25 * damp, 0, 1)
    return write_world("trim", col, P["h"], rough, nstr=10, ndetail=P["nrm"], dk=0.5)

def plaza():
    return scan_mat("plaza", "cobblestone_floor_07", 1, sat=0.45, dark=0.7, tint=(0.94, 0.96, 1.0), nstr=8, moss=0.35, seed=91)

def ladder():
    oc = orig("blender/tex/ladder/c.webp")
    a = smooth(0.4, 0.6, up(oc[..., 3] if oc.shape[2] == 4 else np.ones(oc.shape[:2], np.float32)))
    a = (a > 0.5).astype(np.float32)
    # rails are the full-height columns, rungs the rest
    colsolid = (a.mean(0) > 0.9)[None, :].repeat(R, 0)
    rail = a * colsolid; rung = a * (1 - colsolid)
    tc, th, tr, tn = timber(); rc, rh, rr, rn = timber(rot=True)
    col = tc * rail[..., None] + rc * rung[..., None]
    bv = bevel(a, 8)
    col = col * (0.45 + 0.55 * smooth(0, 0.7, bv))[..., None]
    h = a * (0.4 + 0.4 * bv + 0.2 * (th * rail + rh * rung))
    rough = tr * rail + rr * rung + (1 - a) * 0.9
    det = tn * rail[..., None] + rn * rung[..., None]
    return write_world("ladder", col, h, rough, nstr=8, ndetail=det, dk=0.5, alpha=a)

if __name__ == "__main__":
    for k in sys.argv[1:]:
        print(k, globals()[k]())
