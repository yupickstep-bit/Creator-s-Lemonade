"""Gate-theme monsters: 6 themes x 4 kinds (thrall biped, hound, crawler, floater) + an elder version of each.
Written against the Sculpt API and run as Blender metaballs by bl_gate.py (same pipeline as the remodelled animals).
Tags: G = the theme's glowing / soft parts (kelp, molten seams, rime light, fungus, grave-light, rift shards),
      B = hard parts (barnacles, iron plates, ice, thorns, bone, crystal), eye.
Rigs: thrall = generic 'insectoid' template (2 legs + 2 clawed arms), hound = quadruped rig,
      crawler = 'arachnid', floater = 'floating'. Clips: idle, walk, attack, hit, die."""
import numpy as np
import anatomy
V3 = lambda *a: np.array(a, np.float64)
Sculpt = None
THEMES = ("drowned", "foundry", "rime", "roots", "ossuary", "rift")
KINDS = ("thrall", "hound", "crawler", "floater")
NAMES = {("drowned", "thrall"): "Drowned Thrall", ("drowned", "hound"): "Bilge Hound", ("drowned", "crawler"): "Crypt Crab", ("drowned", "floater"): "Lantern Wisp",
         ("foundry", "thrall"): "Slag Thrall", ("foundry", "hound"): "Cinder Hound", ("foundry", "crawler"): "Forge Scuttler", ("foundry", "floater"): "Ember Skull",
         ("rime", "thrall"): "Rime Ghoul", ("rime", "hound"): "Hoarfrost Wolf", ("rime", "crawler"): "Ice Weaver", ("rime", "floater"): "Frost Wraith",
         ("roots", "thrall"): "Root Husk", ("roots", "hound"): "Bramble Boar", ("roots", "crawler"): "Warren Tick", ("roots", "floater"): "Spore Pod",
         ("ossuary", "thrall"): "Ossuary Ghoul", ("ossuary", "hound"): "Bone Hound", ("ossuary", "crawler"): "Skull Crawler", ("ossuary", "floater"): "Grave Choir",
         ("rift", "thrall"): "Shardling", ("rift", "hound"): "Rift Stalker", ("rift", "crawler"): "Breach Skitter", ("rift", "floater"): "Watching Eye"}
def mid(theme, kind, elder=False): return f"gm_{theme}_{kind}" + ("_elder" if elder else "")

def rnd(seed): return np.random.default_rng(seed)
def adorn(S, theme, pts, u, elder=False, seed=1):
    """theme dressing at surface points: pts = [(position, outward direction, local size)]"""
    r = rnd(seed); n_ = lambda v: v / (np.linalg.norm(v) + 1e-9)
    for p, d, sz in pts:
        d = n_(d); s = sz * (2.3 if elder else 1.9); p = p + d * 0.12 * s      # big enough to stand proud of the body
        if theme == "drowned":
            for i in range(3): S.ell(p + r.normal(0, 0.35, 3) * s, V3(0.22, 0.18, 0.22) * s, k=0.05 * s, tag="B")          # barnacles
            q = [p + d * s * 0.2 + V3(0, -0.5 * t, 0) * s * 2 + d * 0.15 * s * np.sin(t * 5) for t in np.linspace(0, 1, 4)]
            for i in range(3): S.cap(q[i], q[i + 1], 0.09 * s, 0.06 * s, k=0.03 * s, tag="G")                                # hanging kelp
        elif theme == "foundry":
            S.ell(p + d * 0.1 * s, V3(0.5, 0.14, 0.42) * s if abs(d[1]) > 0.6 else V3(0.14, 0.45, 0.42) * s, k=0.04 * s, tag="B")   # riveted plate
            S.cap(p - d * 0.05 * s + V3(0.3, 0, 0.3) * s, p - d * 0.05 * s - V3(0.3, 0, 0.3) * s, 0.07 * s, k=0.02 * s, tag="G")  # molten seam
        elif theme == "rime":
            for i in range(2 if not elder else 3):
                dd = n_(d + r.normal(0, 0.35, 3)); S.cap(p, p + dd * s * (1.2 + 0.6 * r.random()), 0.2 * s, 0.01 * s, k=0.03 * s, tag="B" if i else "G")   # ice spikes
        elif theme == "roots":
            dd = n_(d + r.normal(0, 0.3, 3)); S.cap(p, p + dd * s * 1.1, 0.12 * s, 0.015 * s, k=0.03 * s, tag="B")              # thorn
            S.ell(p + d * 0.15 * s + r.normal(0, 0.2, 3) * s, V3(0.3, 0.1, 0.3) * s, k=0.03 * s, tag="G")                      # shelf fungus
        elif theme == "ossuary":
            S.cap(p - V3(0.4, 0, 0) * s, p + V3(0.4, 0, 0) * s + d * 0.25 * s, 0.09 * s, 0.07 * s, k=0.02 * s, tag="B")        # rib / bone
            S.ell(p + d * 0.2 * s, V3(0.12, 0.12, 0.12) * s, k=0.02 * s, tag="G")                                              # grave-light
        elif theme == "rift":
            for i in range(2 if not elder else 3):
                dd = n_(d + r.normal(0, 0.4, 3)); S.cap(p - dd * 0.1 * s, p + dd * s * (1.0 + 0.8 * r.random()), 0.16 * s, 0.0, k=0.01 * s, tag="G" if i == 0 else "B")   # shards

def crown(S, theme, c, up, r, elder):
    if not elder: return
    for i in range(6):
        a = i * np.pi / 3; d = V3(np.cos(a), 0, np.sin(a))
        S.cap(c + d * r * 0.7, c + d * r * 1.0 + up * r * 1.5, r * 0.2, 0.0, k=0.01 * r, tag="G" if theme in ("rime", "rift", "foundry") else "B")

# ------------------------------------------------------------------ thrall (biped, long clawed arms) -> insectoid template
THR = {"drowned": dict(H=1.9, fat=1.35, head=1.0), "foundry": dict(H=2.1, fat=1.25, head=0.85), "rime": dict(H=2.0, fat=0.8, head=1.0),
       "roots": dict(H=2.2, fat=0.9, head=0.9), "ossuary": dict(H=1.9, fat=0.6, head=1.1), "rift": dict(H=1.7, fat=0.7, head=0.8)}
def thrall(theme, elder=False):
    P = THR[theme]; H = P["H"] * (1.3 if elder else 1.0); u = H / 2.0; f = P["fat"]; S = Sculpt(); bones = []
    def b(n, a, c, p=None): bones.append([n, list(map(float, a)), list(map(float, c)), p])
    hip = V3(0, 0.95, 0) * u; chest = V3(0, 1.45, 0.12) * u; neck = V3(0, 1.62, 0.26) * u; hd = neck + V3(0, 0.1, 0.16) * u
    S.ell(hip, V3(0.2 * f, 0.18, 0.16 * f) * u, k=0.08 * u)
    S.ell((hip + chest) / 2 + V3(0, 0, 0.03) * u, V3(0.19 * f, 0.26, 0.17 * f) * u, k=0.1 * u)                      # belly
    S.ell(chest, V3(0.26 * f ** 0.6, 0.22, 0.19 * f ** 0.6) * u, k=0.1 * u)                                             # rib cage, hunched
    S.ell(chest + V3(0, 0.12, -0.1) * u, V3(0.2, 0.14, 0.14) * u, k=0.08 * u)                                           # hump
    S.cap(chest + V3(0, 0.15, 0.05) * u, hd, 0.08 * u, 0.07 * u, k=0.05 * u)
    hs = P["head"] * u * 1.25
    S.ell(hd, V3(0.11, 0.12, 0.13) * hs, k=0.04 * hs, tag="B" if theme == "ossuary" else None); S.cap(hd + V3(0, -0.04, 0.08) * hs, hd + V3(0, -0.1, 0.17) * hs, 0.075 * hs, 0.05 * hs, k=0.03 * hs)   # skull + jaw
    S.cap(hd + V3(-0.06, -0.085, 0.13) * hs, hd + V3(0.06, -0.085, 0.13) * hs, 0.012 * hs, k=0.01 * hs, cut=True)
    for s in (1, -1):
        S.ell(hd + V3(0.045 * s, 0.02, 0.1) * hs, V3(0.022, 0.02, 0.018) * hs, k=0.004 * hs, tag="eye"); S.ell(hd + V3(0.05 * s, 0.025, 0.105) * hs, V3(0.032, 0.028, 0.03) * hs, k=0.008 * hs, cut=True)
        for i in range(3): S.cap(hd + V3(0.02 * s * (i + 0.5), -0.075, 0.15) * hs, hd + V3(0.02 * s * (i + 0.5), -0.11, 0.15) * hs, 0.008 * hs, 0.001, k=0.002, tag="B")   # teeth
        sh = chest + V3(0.27 * s * f ** 0.5, 0.08, 0.0) * u; el = sh + V3(0.1 * s, -0.42, 0.08) * u; wr = el + V3(0.0, -0.42, 0.2) * u
        S.ell(sh, V3(0.1, 0.1, 0.1) * u, k=0.05 * u); S.cap(sh, el, 0.075 * u, 0.055 * u, k=0.04 * u); S.cap(el, wr, 0.055 * u, 0.04 * u, k=0.03 * u)
        S.ell(wr + V3(0, -0.04, 0.03) * u, V3(0.06, 0.05, 0.07) * u, k=0.03 * u)
        for c in (-1, 0, 1): S.cap(wr + V3(0.03 * c, -0.05, 0.06) * u, wr + V3(0.04 * c, -0.2, 0.14) * u, 0.02 * u, 0.002 * u, k=0.006 * u, tag="B")   # claws
        L_ = "L" if s > 0 else "R"; b(f"claw_{L_}_1", sh, el, "body"); b(f"claw_{L_}_2", el, wr + V3(0, -0.15, 0.1) * u, f"claw_{L_}_1")
        hp = hip + V3(0.11 * s * f ** 0.5, -0.05, 0) * u; kn = V3(0.14 * s, 0.5, 0.1) * u; an = V3(0.13 * s, 0.1, -0.02) * u; ft = V3(0.13 * s, 0.03, 0.12) * u
        S.cap(hp, kn, 0.1 * u * f ** 0.4, 0.07 * u, k=0.05 * u); S.cap(kn, an, 0.065 * u, 0.045 * u, k=0.03 * u); S.cap(an, ft, 0.05 * u, 0.04 * u, k=0.03 * u); S.ell(ft + V3(0, 0, 0.03) * u, V3(0.065, 0.04, 0.1) * u, k=0.03 * u)
        b(f"leg_{L_}1_1", hp, kn, "body"); b(f"leg_{L_}1_2", kn, an, f"leg_{L_}1_1")
    for i in range(7):                                                                                                  # spine knobs
        t = i / 6; q = hip * (1 - t) + (chest + V3(0, 0.2, 0) * u) * t + V3(0, 0, -(0.15 + 0.07 * np.sin(t * 3.1)) * f ** 0.5) * u
        S.ell(q, V3(0.035, 0.04, 0.04) * u, k=0.02 * u, tag="B" if theme in ("ossuary", "rime") else None)
    bony = f < 1.0
    for s in (1, -1):
        for i in range(4 if bony else 0):                                                                               # ribs
            y0 = chest + V3(0, 0.08 - 0.075 * i, 0) * u
            S.cap(y0 + V3(0.22 * s * f ** 0.6, 0, 0.05) * u, y0 + V3(0.06 * s, -0.04, 0.185 * f ** 0.6) * u, 0.022 * u, 0.018 * u, k=0.012 * u, tag="B" if theme == "ossuary" else None)
        S.cap(chest + V3(0.03 * s, 0.17, 0.13) * u, chest + V3(0.24 * s * f ** 0.5, 0.14, 0.04) * u, 0.025 * u, k=0.015 * u)   # collarbone
        S.ell(V3(0.14 * s, 0.5, 0.15) * u, V3(0.05, 0.06, 0.04) * u, k=0.02 * u)                                          # kneecap
        S.ell(chest + V3((0.27 * f ** 0.5 + 0.1) * s, -0.34, 0.05) * u, V3(0.05, 0.05, 0.05) * u, k=0.02 * u)             # elbow
    if theme == "foundry":
        S.ell(hd + V3(0, 0.05, 0) * hs, V3(0.14, 0.11, 0.155) * hs, k=0.02 * hs, tag="B"); S.cap(hd + V3(-0.08, 0.02, 0.135) * hs, hd + V3(0.08, 0.02, 0.135) * hs, 0.02 * hs, k=0.005 * hs, tag="G")
    elif theme == "drowned":
        for i in range(5): x = (i - 2) * 0.03; S.cap(hd + V3(x, -0.1, 0.14) * hs, hd + V3(x * 1.6, -0.3 - 0.05 * (i % 2), 0.16) * hs, 0.016 * hs, 0.006 * hs, k=0.008 * hs, tag="G")
    elif theme == "roots":
        for s in (1, -1):
            a0 = hd + V3(0.07 * s, 0.09, 0) * hs; a1 = a0 + V3(0.12 * s, 0.2, -0.04) * hs
            S.cap(a0, a1, 0.03 * hs, 0.02 * hs, k=0.01 * hs, tag="B"); S.cap(a1, a1 + V3(0.12 * s, 0.14, 0.03) * hs, 0.02 * hs, 0.004 * hs, k=0.008 * hs, tag="B"); S.cap(a1, a1 + V3(-0.03 * s, 0.17, 0.05) * hs, 0.018 * hs, 0.004 * hs, k=0.008 * hs, tag="B")
    elif theme == "rime":
        for i in range(4): x = (i - 1.5) * 0.035; S.cap(hd + V3(x, -0.12, 0.13) * hs, hd + V3(x, -0.27 - 0.05 * (i % 2), 0.15) * hs, 0.02 * hs, 0.002 * hs, k=0.006 * hs, tag="B")
    elif theme == "rift":
        for s in (1, -1): S.cap(hd + V3(0.07 * s, 0.06, -0.02) * hs, hd + V3(0.16 * s, 0.3, -0.12) * hs, 0.04 * hs, 0.0, k=0.008 * hs, tag="G")
    pts = [(chest + V3(0.2 * s, 0.18, -0.08) * u, V3(s * 0.5, 1, -0.3), 0.13 * u) for s in (1, -1)] + [(chest + V3(0, 0.2, -0.2) * u, V3(0, 1, -1), 0.15 * u), (hip + V3(0, 0.05, -0.15) * u, V3(0, 0.3, -1), 0.12 * u)]
    if elder: pts += [(chest + V3(0.15 * s, -0.1, 0.17) * u, V3(s * 0.3, 0, 1), 0.11 * u) for s in (1, -1)]
    adorn(S, theme, pts, u, elder, 11)
    crown(S, theme, hd + V3(0, 0.08, 0) * hs, V3(0, 1, 0), 0.1 * hs, elder)
    if theme == "foundry": S.ell(chest + V3(0, -0.02, 0.17) * u, V3(0.09, 0.1, 0.05) * u, k=0.02 * u, tag="G")          # furnace heart
    if theme == "rift": S.ell(chest + V3(0, 0.0, 0.16) * u, V3(0.05, 0.12, 0.04) * u, k=0.02 * u, tag="G")
    bones[:0] = [["root", [0, 0, 0], [0, 0.3 * u, 0], None], ["body", list(hip), list(chest + V3(0, 0.1, 0) * u), "root"], ["head", list(neck), list(hd + V3(0, 0.05, 0.15) * hs), "body"]]
    return S, {"template": "insectoid", "bones": bones, "meta": {"H": float(H)}}, "gen"

# ------------------------------------------------------------------ hound (quadruped rig)
HND = {"drowned": ("dog", dict(H=0.85, W=1.3, BS=1.25, LT=1.2, HS=1.4, ML=0.9, MW=1.2, ruff=0.0, tail="plain")),
       "foundry": ("dog", dict(H=0.95, W=1.2, BS=1.1, LT=1.3, HS=1.45, ML=0.9, MW=1.25, ruff=0.0, tail="plain")),
       "rime": ("dog", dict(H=1.0, W=1.05, BS=1.05, LT=1.1, HS=1.3, ML=1.1, MW=1.0, ruff=0.0, tail="plain")),
       "roots": ("boar", dict(H=1.0)),
       "ossuary": ("dog", dict(H=0.9, W=0.75, BS=0.7, LT=0.7, HS=1.35, ML=1.0, MW=0.9, ruff=0.0, tail="plain")),
       "rift": ("cat", dict(H=0.9, W=0.85, BS=0.85, LT=0.85, HS=1.2, ML=0.7, MW=0.8, ruff=0.0, tail="long"))}
def hound(theme, elder=False):
    base, prm = HND[theme]; sid = mid(theme, "hound", elder)
    if base == "boar":
        anatomy.UNG[sid] = dict(anatomy.UNG["boar"]); anatomy.Sculpt = Sculpt; S, J = anatomy.ungulate(sid, prm["H"] * (1.3 if elder else 1.0)); k = J["meta"]["H"] / 1.6
    else:
        P = dict(anatomy.CARN[base]); P.update(prm); anatomy.CARN[sid] = P; anatomy.Sculpt = Sculpt
        S, J = anatomy.carnivore(sid, P["H"] * (1.3 if elder else 1.0)); k = J["meta"]["H"] / 0.85 * 0.55
    sp = [np.array(p) for p in J["spine"]]; H = J["meta"]["H"]; u = H * 0.9
    pts = [(p + V3(0, 0.12, 0) * u, V3(0, 1, -0.2), 0.11 * u) for p in sp] + [((sp[0] + sp[1]) / 2 + V3(0, 0.12, 0) * u, V3(0, 1, 0), 0.1 * u), ((sp[2] + sp[3]) / 2 + V3(0, 0.14, 0) * u, V3(0, 1, 0), 0.1 * u)]
    if elder: pts += [(sp[1] + V3(0.14 * s, 0.02, 0) * u, V3(s, 0.4, 0), 0.1 * u) for s in (1, -1)]
    adorn(S, theme, pts, u, elder, 23)
    if theme == "ossuary":                                                                                             # bare ribs along the flanks
        for s in (1, -1):
            for i in range(5):
                t = 0.1 + 0.2 * i; q = sp[1] * (1 - t) + sp[2] * t if len(sp) > 2 else sp[0]
                S.cap(q + V3(0.03 * s, 0.09, 0) * u, q + V3(0.15 * s, -0.1, 0) * u, 0.013 * u, 0.011 * u, k=0.004 * u, tag="B")
    if theme == "drowned":                                                                                             # dorsal fin ridge
        for i in range(len(sp) - 1):
            for t in (0.25, 0.75): q = sp[i] * (1 - t) + sp[i + 1] * t; S.cap(q + V3(0, 0.1, 0) * u, q + V3(0, 0.3, -0.08) * u, 0.05 * u, 0.004 * u, k=0.02 * u, tag="G")
    hd = np.array(J["head"][0]); crown(S, theme, hd + V3(0, 0.1, 0) * u, V3(0, 1, -0.3), 0.09 * u, elder)
    return S, J, "quad"

# ------------------------------------------------------------------ crawler (8 legs) -> arachnid template
CRW = {"drowned": dict(H=0.9, flat=0.6, legs=4, thick=1.5, claws=True), "foundry": dict(H=0.9, flat=0.8, legs=3, thick=1.3, claws=True), "rime": dict(H=1.1, flat=1.0, legs=4, thick=0.7),
       "roots": dict(H=0.8, flat=1.3, legs=4, thick=1.0), "ossuary": dict(H=1.0, flat=0.9, legs=4, thick=0.8, skull=True), "rift": dict(H=0.9, flat=0.7, legs=3, thick=0.6)}
def crawler(theme, elder=False):
    P = CRW[theme]; H = P["H"] * (1.3 if elder else 1.0); u = H; S = Sculpt(); bones = []
    def b(n, a, c, p=None): bones.append([n, list(map(float, a)), list(map(float, c)), p])
    c = V3(0, 0.45, -0.05) * u; fl = P["flat"]
    S.ell(c + V3(0, 0, -0.25) * u, V3(0.3, 0.22 * fl, 0.36) * u, k=0.08 * u)                          # abdomen
    S.ell(c + V3(0, -0.02, 0.2) * u, V3(0.22, 0.15 * fl ** 0.5, 0.22) * u, k=0.08 * u)               # thorax
    h = c + V3(0, -0.02, 0.44) * u
    if P.get("skull"):
        S.ell(h + V3(0, 0.05, 0) * u, V3(0.15, 0.16, 0.17) * u, k=0.03 * u, tag="B"); S.ell(h + V3(0, -0.06, 0.08) * u, V3(0.1, 0.06, 0.1) * u, k=0.03 * u, tag="B")
        for s in (1, -1): S.ell(h + V3(0.06 * s, 0.06, 0.14) * u, V3(0.045, 0.04, 0.04) * u, k=0.006 * u, cut=True); S.ell(h + V3(0.06 * s, 0.06, 0.11) * u, V3(0.025, 0.025, 0.025) * u, k=0.004 * u, tag="eye")
    else:
        S.ell(h, V3(0.13, 0.1, 0.13) * u, k=0.04 * u)
        for i in range(6):
            a = (i - 2.5) * 0.3; S.ell(h + V3(0.1 * np.sin(a), 0.05 + 0.02 * (i % 2), 0.1 * np.cos(a)) * u, V3(0.02, 0.02, 0.02) * u, k=0.003 * u, tag="eye")
    for s, L_ in ((1, "L"), (-1, "R")):
        f0 = h + V3(0.05 * s, -0.06, 0.1) * u; f1 = f0 + V3(0.02 * s, -0.14, 0.08) * u; S.cap(f0, f1, 0.03 * u, 0.006 * u, k=0.008 * u, tag="B"); b(f"fang.{L_}", f0, f1, "head")
        if P.get("claws"):   # big pincers
            p0 = c + V3(0.2 * s, 0, 0.3) * u; p1 = p0 + V3(0.2 * s, 0.05, 0.25) * u; p2 = p1 + V3(-0.02 * s, 0.0, 0.25) * u
            S.cap(p0, p1, 0.06 * u, 0.07 * u, k=0.03 * u); S.ell(p2 - V3(0, 0, 0.08) * u, V3(0.1, 0.07, 0.15) * u, k=0.03 * u, tag="B")
            S.cap(p2, p2 + V3(-0.04 * s, 0.0, 0.16) * u, 0.035 * u, 0.004 * u, k=0.008 * u, tag="B"); S.cap(p2 + V3(0.05 * s, 0, 0) * u, p2 + V3(0.04 * s, 0.0, 0.15) * u, 0.03 * u, 0.004 * u, k=0.008 * u, tag="B")
        n = P["legs"]; span = 1.9 * u; th = 0.045 * u * P["thick"]
        for i in range(n):
            a = np.radians(-50 + 100 * i / max(n - 1, 1)); d = V3(s * np.cos(a * 0.9), 0, -np.sin(a * 0.9))
            p0 = c + V3(0, 0, 0.1) * u + d * 0.2 * u; knee = p0 + d * span * 0.22 + V3(0, span * 0.17, 0); ank = p0 + d * span * 0.42 + V3(0, span * 0.05, 0); foot = p0 + d * span * 0.5; foot[1] = 0.01
            pts = [p0, knee, ank, foot]
            for j in range(3): S.cap(pts[j], pts[j + 1], th * (1 - 0.25 * j), th * (0.75 - 0.22 * j), k=0.01 * u, tag="B" if theme in ("ossuary", "rime", "rift") else None)
            S.ell(knee, V3(1, 1, 1) * th * 1.25, k=0.01 * u)
            for j in range(3): b(f"leg_{L_}{i + 1}_{j + 1}", pts[j], pts[j + 1], "body" if j == 0 else f"leg_{L_}{i + 1}_{j}")
    pts = [(c + V3(0.12 * s, 0.2 * fl, -0.25 + 0.2 * i) * u, V3(s * 0.4, 1, 0), 0.1 * u) for s in (1, -1) for i in range(2)] + [(c + V3(0, 0.22 * fl, -0.4) * u, V3(0, 1, -0.5), 0.12 * u)]
    if elder: pts += [(c + V3(0, 0.22 * fl, 0.0) * u, V3(0, 1, 0), 0.13 * u), (c + V3(0, 0.15, -0.6) * u, V3(0, 0.5, -1), 0.12 * u)]
    adorn(S, theme, pts, u, elder, 37)
    crown(S, theme, h + V3(0, 0.12, 0) * u, V3(0, 1, 0), 0.08 * u, elder)
    bones[:0] = [["root", [0, 0, 0], [0, 0.2 * u, 0], None], ["body", list(c + V3(0, 0, -0.3) * u), list(c + V3(0, 0, 0.3) * u), "root"], ["head", list(c + V3(0, 0, 0.3) * u), list(h + V3(0, 0, 0.14) * u), "body"]]
    return S, {"template": "arachnid", "bones": bones, "meta": {"H": float(H * 0.9)}}, "gen"

# ------------------------------------------------------------------ floater -> floating template (core, jaw, stalks, tail)
def floater(theme, elder=False):
    H0 = {"drowned": 1.5, "foundry": 1.2, "rime": 2.0, "roots": 1.3, "ossuary": 1.5, "rift": 1.3}[theme]; H = H0 * (1.3 if elder else 1.0); u = H / 1.5
    S = Sculpt(); bones = []; y = 1.15 * u
    def b(n, a, c, p=None): bones.append([n, list(map(float, a)), list(map(float, c)), p])
    c = V3(0, y, 0); stalks = []; jaw = (c, c + V3(0, -0.2, 0.2) * u)
    if theme == "drowned":       # jellyfish lantern: bell, glowing core, trailing tentacles
        S.ell(c + V3(0, 0.1, 0) * u, V3(0.34, 0.26, 0.34) * u, k=0.06 * u); S.ell(c + V3(0, -0.08, 0) * u, V3(0.3, 0.14, 0.3) * u, k=0.05 * u, cut=True)
        S.ell(c + V3(0, 0.0, 0) * u, V3(0.14, 0.16, 0.14) * u, k=0.03 * u, tag="G")
        for i in range(6):
            a = i * np.pi / 3; p0 = c + V3(0.25 * np.cos(a), -0.05, 0.25 * np.sin(a)) * u; p1 = p0 + V3(0.05 * np.cos(a), -0.45, 0.05 * np.sin(a)) * u; p2 = p1 + V3(-0.04 * np.cos(a), -0.45, -0.04 * np.sin(a)) * u
            S.cap(p0, p1, 0.035 * u, 0.025 * u, k=0.02 * u, tag="G" if i % 2 else None); S.cap(p1, p2, 0.025 * u, 0.008 * u, k=0.01 * u, tag="G" if i % 2 else None); stalks.append((p0, p1, p2))
    elif theme in ("foundry", "ossuary"):   # floating skull (ember skull) / cluster of skulls (grave choir)
        heads = [V3(0, 0, 0)] if theme == "foundry" else [V3(0, 0.05, 0.05), V3(0.26, -0.1, -0.05), V3(-0.26, -0.1, -0.05), V3(0, 0.3, -0.12)]
        for hi_, o in enumerate(heads):
            hc = c + o * u; sc = (1.0 if theme == "foundry" else 0.62) * u
            S.ell(hc, V3(0.26, 0.27, 0.3) * sc, k=0.04 * sc, tag="B"); S.ell(hc + V3(0, -0.2, 0.12) * sc, V3(0.17, 0.1, 0.17) * sc, k=0.04 * sc, tag="B")
            for s in (1, -1):
                S.ell(hc + V3(0.1 * s, 0.03, 0.24) * sc, V3(0.075, 0.07, 0.07) * sc, k=0.01 * sc, cut=True); S.ell(hc + V3(0.1 * s, 0.03, 0.19) * sc, V3(0.045, 0.045, 0.045) * sc, k=0.006 * sc, tag="eye")
            S.ell(hc + V3(0, -0.06, 0.28) * sc, V3(0.03, 0.05, 0.03) * sc, k=0.008 * sc, cut=True)
            for i in range(6): S.cap(hc + V3(-0.1 + 0.04 * i, -0.24, 0.24) * sc, hc + V3(-0.1 + 0.04 * i, -0.31, 0.24) * sc, 0.016 * sc, 0.012 * sc, k=0.003 * sc, tag="B")
            if hi_ == 0: jaw = (hc + V3(0, -0.2, 0) * sc, hc + V3(0, -0.3, 0.26) * sc)
        for i in range(5 if theme == "foundry" else 6):   # flame tongues / spirit wisps
            a = i * 2 * np.pi / 5; p0 = c + V3(0.2 * np.cos(a), 0.12 if theme == "foundry" else -0.2, -0.1 + 0.2 * np.sin(a)) * u
            up = 1 if theme == "foundry" else -1; p1 = p0 + V3(0.04 * np.cos(a), 0.28 * up, -0.08) * u; p2 = p1 + V3(-0.03 * np.cos(a), 0.26 * up, -0.06) * u
            S.cap(p0, p1, 0.07 * u, 0.045 * u, k=0.03 * u, tag="G"); S.cap(p1, p2, 0.045 * u, 0.004 * u, k=0.02 * u, tag="G"); stalks.append((p0, p1, p2))
    elif theme == "rime":        # frost wraith: hooded torso tapering to nothing, long arms
        S.cap(c + V3(0, -0.45, 0) * u, c + V3(0, 0.1, 0) * u, 0.11 * u, 0.17 * u, k=0.06 * u); S.ell(c + V3(0, 0.17, 0) * u, V3(0.27, 0.12, 0.15) * u, k=0.06 * u)
        for i in range(4):
            a = i * np.pi / 2 + 0.4; S.cap(c + V3(0.06 * np.cos(a), -0.4, 0.06 * np.sin(a)) * u, c + V3(0.16 * np.cos(a), -0.95 - 0.1 * (i % 2), 0.16 * np.sin(a) - 0.1) * u, 0.07 * u, 0.005 * u, k=0.04 * u)
        hc = c + V3(0, 0.42, 0.06) * u; S.ell(hc, V3(0.17, 0.21, 0.19) * u, k=0.04 * u); S.cap(hc + V3(0, 0.15, -0.05) * u, hc + V3(0, 0.34, -0.16) * u, 0.09 * u, 0.01 * u, k=0.04 * u); S.ell(hc + V3(0, -0.03, 0.14) * u, V3(0.12, 0.15, 0.12) * u, k=0.02 * u, cut=True)   # hood
        S.ell(hc + V3(0, -0.02, 0.03) * u, V3(0.09, 0.11, 0.07) * u, k=0.02 * u, tag="B")
        for s in (1, -1):
            S.ell(hc + V3(0.035 * s, 0.0, 0.09) * u, V3(0.018, 0.012, 0.012) * u, k=0.002 * u, tag="eye")
            sh = c + V3(0.2 * s, 0.15, 0) * u; el = sh + V3(0.16 * s, -0.3, 0.12) * u; hn = el + V3(0.02 * s, -0.25, 0.28) * u
            S.cap(sh, el, 0.07 * u, 0.045 * u, k=0.03 * u); S.cap(el, hn, 0.045 * u, 0.03 * u, k=0.02 * u)
            for k_ in range(4): S.cap(hn, hn + V3((k_ - 1.5) * 0.03 * s, -0.12, 0.12) * u, 0.014 * u, 0.002 * u, k=0.005 * u, tag="B")
            stalks.append((sh, el, hn))
        jaw = (hc, hc + V3(0, -0.12, 0.1) * u)
    elif theme == "roots":       # spore pod: gas bag with fungal gills and dangling rootlets
        S.ell(c + V3(0, 0.1, 0) * u, V3(0.36, 0.3, 0.36) * u, k=0.06 * u)
        for i in range(8): a = i * np.pi / 4; S.ell(c + V3(0.3 * np.cos(a), 0.2 + 0.08 * (i % 2), 0.3 * np.sin(a)) * u, V3(0.1, 0.08, 0.1) * u, k=0.03 * u, tag="G")
        S.ell(c + V3(0, -0.15, 0) * u, V3(0.2, 0.08, 0.2) * u, k=0.03 * u, tag="G")
        for i in range(5):
            a = i * 2 * np.pi / 5; p0 = c + V3(0.15 * np.cos(a), -0.18, 0.15 * np.sin(a)) * u; p1 = p0 + V3(0.06 * np.cos(a), -0.4, 0.06 * np.sin(a)) * u; p2 = p1 + V3(0.02, -0.35, 0.0) * u
            S.cap(p0, p1, 0.04 * u, 0.025 * u, k=0.02 * u); S.cap(p1, p2, 0.025 * u, 0.006 * u, k=0.01 * u); stalks.append((p0, p1, p2))
        for s in (1, -1): S.ell(c + V3(0.12 * s, 0.05, 0.33) * u, V3(0.03, 0.03, 0.02) * u, k=0.004 * u, tag="eye")
    else:                         # rift: watching eye in a ring of shards, optic stalks
        S.ell(c, V3(0.3, 0.3, 0.3) * u, k=0.05 * u); S.ell(c + V3(0, 0, 0.26) * u, V3(0.16, 0.16, 0.08) * u, k=0.01 * u, tag="eye")
        S.ell(c + V3(0, 0.08, 0.2) * u, V3(0.24, 0.1, 0.16) * u, k=0.04 * u); S.ell(c + V3(0, -0.08, 0.2) * u, V3(0.24, 0.1, 0.16) * u, k=0.04 * u)     # lids
        for i in range(6):
            a = i * np.pi / 3 + 0.3; p0 = c + V3(0.26 * np.cos(a), 0.26 * np.sin(a), -0.05) * u; p1 = p0 + V3(0.2 * np.cos(a), 0.2 * np.sin(a), -0.05) * u; p2 = p1 + V3(0.18 * np.cos(a), 0.18 * np.sin(a), 0.1) * u
            S.cap(p0, p1, 0.05 * u, 0.035 * u, k=0.02 * u); S.cap(p1, p2, 0.05 * u, 0.0, k=0.01 * u, tag="G"); stalks.append((p0, p1, p2))
    pts = [(c + V3(0.2 * s, 0.25, -0.15) * u, V3(s * 0.5, 1, -0.4), 0.1 * u) for s in (1, -1)]
    if elder: pts += [(c + V3(0, 0.33, 0) * u, V3(0, 1, 0), 0.12 * u), (c + V3(0, 0.1, -0.33) * u, V3(0, 0.2, -1), 0.12 * u)]
    if theme not in ("drowned",): adorn(S, theme, pts, u, elder, 51)
    crown(S, theme, c + V3(0, 0.36 if theme != "rime" else 0.62, 0) * u, V3(0, 1, 0), 0.12 * u, elder)
    b("root", [0, 0, 0], [0, 0.4 * u, 0]); b("core", c + V3(0, -0.25, 0) * u, c + V3(0, 0.3, 0) * u, "root"); b("jaw", jaw[0], jaw[1], "core")
    for i, (p0, p1, p2) in enumerate(stalks): b(f"stalk_{i + 1:02d}_1", p0, p1, "core"); b(f"stalk_{i + 1:02d}_2", p1, p2, f"stalk_{i + 1:02d}_1")
    b("tail_1", c + V3(0, -0.25, 0) * u, c + V3(0, -0.6, -0.05) * u, "core"); b("tail_2", c + V3(0, -0.6, -0.05) * u, c + V3(0, -1.0, -0.1) * u, "tail_1")
    return S, {"template": "floating", "bones": bones, "meta": {"H": float(H)}}, "gen"

BUILD = {"thrall": thrall, "hound": hound, "crawler": crawler, "floater": floater}
# paint recipes per theme: coat, belly, saddle (dark), keratin (hard parts), long_col (glow / soft parts), eye, glow, detail
PAINT = {"drowned": dict(coat=[0.2, 0.26, 0.22], belly=[0.34, 0.38, 0.32], saddle=[0.06, 0.1, 0.09], keratin=[0.55, 0.56, 0.48], long_col=[0.12, 0.3, 0.22], eye=[0.5, 1.0, 0.85], glow=[0.25, 0.9, 0.7], detail="hide", rough=0.5),
         "foundry": dict(coat=[0.11, 0.09, 0.08], belly=[0.16, 0.12, 0.1], saddle=[0.04, 0.035, 0.03], keratin=[0.22, 0.22, 0.24], long_col=[1.0, 0.4, 0.08], eye=[1.0, 0.6, 0.2], glow=[1.0, 0.42, 0.06], detail="bone", rough=0.75),
         "rime": dict(coat=[0.5, 0.58, 0.66], belly=[0.74, 0.8, 0.84], saddle=[0.2, 0.27, 0.36], keratin=[0.8, 0.9, 0.96], long_col=[0.6, 0.85, 1.0], eye=[0.5, 0.85, 1.0], glow=[0.4, 0.75, 1.0], detail="bone", rough=0.45),
         "roots": dict(coat=[0.2, 0.15, 0.09], belly=[0.27, 0.21, 0.13], saddle=[0.09, 0.07, 0.04], keratin=[0.1, 0.07, 0.04], long_col=[0.55, 0.75, 0.3], eye=[0.8, 1.0, 0.4], glow=[0.5, 0.95, 0.3], detail="hide", rough=0.9),
         "ossuary": dict(coat=[0.42, 0.38, 0.32], belly=[0.55, 0.5, 0.42], saddle=[0.2, 0.17, 0.14], keratin=[0.78, 0.74, 0.64], long_col=[0.4, 1.0, 0.6], eye=[0.4, 1.0, 0.6], glow=[0.3, 1.0, 0.5], detail="bone", rough=0.8),
         "rift": dict(coat=[0.07, 0.05, 0.1], belly=[0.12, 0.09, 0.16], saddle=[0.02, 0.02, 0.04], keratin=[0.22, 0.16, 0.32], long_col=[0.95, 0.2, 0.3], eye=[1.0, 0.25, 0.3], glow=[0.95, 0.15, 0.25], detail="chitin", rough=0.35)}
