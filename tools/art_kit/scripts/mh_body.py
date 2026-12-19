"""Batch 3 v2: people bodies from the MakeHuman base mesh (CC0).
Builds b3/{m,f}_built.npz (+ joints json, weights) in the same layout the rest of the pipeline uses:
Y-up metres, facing +Z, +X = the character's left, A-pose with arms 38 degrees out, landmark heights shared
with the clothing code. Shape keys come from MakeHuman's own targets."""
import json, os, re, sys, numpy as np
from scipy.spatial import cKDTree
MH = "/home/claude/makehumancommunity/makehuman/makehuman/data"
OUT = "/home/claude/b3"
ARM = np.radians(38)

# ---------------- load ----------------
def load_obj():
    V = []; F = []; grp = None; FG = []
    for ln in open(f"{MH}/3dobjs/base.obj"):
        if ln.startswith("v "): V.append([float(x) for x in ln.split()[1:4]])
        elif ln.startswith("g "): grp = ln.split()[1]
        elif ln.startswith("f "):
            F.append([int(t.split("/")[0]) - 1 for t in ln.split()[1:]]); FG.append(grp)
    return np.array(V, np.float64), F, FG
BASE, FACES, FGROUP = load_obj()
GROUPV = {}
for f, g in zip(FACES, FGROUP): GROUPV.setdefault(g, set()).update(f)
_tc = {}
def target(path):
    if path in _tc: return _tc[path]
    D = np.zeros_like(BASE)
    for ln in open(f"{MH}/targets/{path}"):
        if ln[0] in "#\n": continue
        p = ln.split(); D[int(p[0])] = [float(x) for x in p[1:4]]
    _tc[path] = D; return D

def _lerp3(x):   # value 0..1 -> weights for (min, average, max)
    return {"min": max(0, (0.5 - x) * 2), "average": 1 - abs(x - 0.5) * 2, "max": max(0, (x - 0.5) * 2)}
def _age(a):     # 0..1 (0.1875 child, 0.5 young, 1 old) -> weights
    if a < 0.1875: return {"baby": 1 - a / 0.1875, "child": a / 0.1875}
    if a < 0.5: t = (a - 0.1875) / 0.3125; return {"child": 1 - t, "young": t}
    t = (a - 0.5) / 0.5; return {"young": 1 - t, "old": t}

def compose(g=1.0, age=0.5, mus=0.5, wt=0.5, height=0.5, prop=0.5, race=(1 / 3, 1 / 3, 1 / 3)):
    """MakeHuman's macro model: mixes its universal, race, height and proportion targets"""
    V = BASE.copy(); G = {"female": 1 - g, "male": g}; A = _age(age); M = _lerp3(mus); W = _lerp3(wt)
    for gn, gw in G.items():
        if gw <= 0: continue
        for an, aw in A.items():
            if aw <= 0: continue
            for rn, rw in zip(("caucasian", "african", "asian"), race):
                if rw > 0: V += target(f"macrodetails/{rn}-{gn}-{an}.target") * gw * aw * rw
            for mn, mw in M.items():
                if mw <= 0: continue
                for wn, ww in W.items():
                    if ww <= 0: continue
                    k = gw * aw * mw * ww
                    V += target(f"macrodetails/universal-{gn}-{an}-{mn}muscle-{wn}weight.target") * k
                    if height != 0.5 and an != "baby":
                        hv, hk = ("maxheight", (height - 0.5) * 2) if height > 0.5 else ("minheight", (0.5 - height) * 2)
                        V += target(f"macrodetails/height/{gn}-{an}-{mn}muscle-{wn}weight-{hv}.target") * k * hk
                    if prop != 0.5 and an != "baby":
                        pv, pk = ("idealproportions", (prop - 0.5) * 2) if prop > 0.5 else ("uncommonproportions", (0.5 - prop) * 2)
                        V += target(f"macrodetails/proportions/{gn}-{an}-{mn}muscle-{wn}weight-{pv}.target") * k * pk
    return V

def units(name, race=(1 / 3, 1 / 3, 1 / 3)):
    D = 0
    for rn, rw in zip(("caucasian", "african", "asian"), race): D = D + target(f"expression/units/{rn}/{name}.target") * rw
    return D

SK = json.load(open(f"{MH}/rigs/default.mhskel"))
MHW = json.load(open(f"{MH}/rigs/default_weights.mhw"))["weights"]
def jpos(V, name): return V[SK["joints"][name]].mean(0)
def bone_head(V, b): return jpos(V, SK["bones"][b]["head"])
def bone_tail(V, b): return jpos(V, SK["bones"][b]["tail"])

# MakeHuman bones -> the game's bones
def our_bone(b):
    s = ".L" if b.endswith(".L") else ".R" if b.endswith(".R") else ""
    n = b[:-2] if s else b
    if n in ("root", "spine05", "pelvis"): return "hips"
    if n in ("spine04", "spine03"): return "spine"
    if n in ("spine02", "spine01", "breast"): return "chest"
    if n.startswith("neck"): return "neck"
    if n in ("clavicle", "shoulder01"): return "clavicle" + s
    if n.startswith("upperarm"): return "upper_arm" + s
    if n.startswith("lowerarm"): return "forearm" + s
    if n in ("wrist",) or n.startswith("metacarpal"): return "hand" + s
    if n.startswith("finger1"): return "thumb" + s
    if n.startswith("finger"): return "fingers" + s
    if n.startswith("upperleg"): return "thigh" + s
    if n.startswith("lowerleg"): return "shin" + s
    if n == "foot": return "foot" + s
    if n.startswith("toe"): return "toe" + s
    return "head"      # face, eyes, jaw, tongue
BONES = sorted({our_bone(b) for b in SK["bones"]})
WT = np.zeros((len(BASE), len(BONES)), np.float32)
for b, lst in MHW.items():
    j = BONES.index(our_bone(b))
    for i, w in lst: WT[i, j] += w
WT /= np.maximum(WT.sum(1, keepdims=True), 1e-6)
ARMSET = {s: [BONES.index(n + s) for n in ("upper_arm", "forearm", "hand", "fingers", "thumb")] for s in (".L", ".R")}

def to_metres(V):
    V = V * 0.1
    return V

def rot_z(a):
    c, s = np.cos(a), np.sin(a); return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])

def rodrigues(axis, a):
    k = axis / max(np.linalg.norm(axis), 1e-9); K = np.array([[0, -k[2], k[1]], [k[2], 0, -k[0]], [-k[1], k[0], 0]])
    return np.eye(3) + np.sin(a) * K + (1 - np.cos(a)) * K @ K
LEGSET = {s: [BONES.index(n + s) for n in ("thigh", "shin", "foot", "toe")] for s in (".L", ".R")}
FORESET = {s: [BONES.index(n + s) for n in ("forearm", "hand", "fingers", "thumb")] for s in (".L", ".R")}
def _rot(V, centre, R, w):
    return V + w[:, None] * ((V - centre) @ R.T + centre - V)

def pose_arms(V, ang=None):
    """rest pose for the game: forearms nearly straight, arms ARM radians out from straight down, legs straight under the hips"""
    V = V.copy(); out = {} if ang is None else ang
    for s, sg in ((".L", 1), (".R", -1)):
        # 1. straighten the elbow (keep 8 degrees of bend)
        sh = bone_head(V, "upperarm01" + s); el = bone_head(V, "lowerarm01" + s); wr = bone_head(V, "wrist" + s)
        if ang is None:
            a = (el - sh) / np.linalg.norm(el - sh); b = (wr - el) / np.linalg.norm(wr - el)
            ax = np.cross(b, a); th = np.arccos(np.clip(a @ b, -1, 1)) - np.radians(8)
            out["fore" + s] = (ax, max(th, 0.0))
        ax, th = out["fore" + s]
        V = _rot(V, el, rodrigues(ax, th), WT[:, FORESET[s]].sum(1))
        # 2. swing the whole arm in the frontal plane
        sh = bone_head(V, "upperarm01" + s); wr = bone_head(V, "wrist" + s)
        if ang is None:
            d = wr - sh; cur = np.arctan2(abs(d[0]), -d[1]); out["arm" + s] = (ARM - cur) * sg
        V = _rot(V, sh, rot_z(out["arm" + s]), WT[:, ARMSET[s]].sum(1))
        # 3. legs straight down under the hip joints
        hp = bone_head(V, "upperleg01" + s); an = bone_head(V, "foot" + s)
        if ang is None:
            out["leg" + s] = -np.arctan2(an[0] - hp[0] - 0.004 * sg, hp[1] - an[1])
        V = _rot(V, hp, rot_z(out["leg" + s]), WT[:, LEGSET[s]].sum(1))
    return V, out

# landmark heights shared with the clothes and armour code (old body): ankle, knee, hips, shoulder, eye, top
LAND_Y = dict(ankle=0.085, knee=0.5, hip=0.91, shoulder=1.445, eye=1.666)
def landmarks(V):
    return dict(ankle=bone_head(V, "foot.L")[1], knee=bone_head(V, "lowerleg01.L")[1], hip=bone_head(V, "upperleg01.L")[1],
                shoulder=bone_head(V, "upperarm01.L")[1], eye=V[sorted(GROUPV["joint-l-eye"])].mean(0)[1])
def make_warp(V):
    L = landmarks(V); src = [L[k] for k in LAND_Y]; dst = list(LAND_Y.values())
    src = [V[:, 1].min()] + src + [V[:, 1].max()]; dst = [0.0] + dst + [dst[-1] + (src[-1] - src[-2])]
    def f(Y): return np.interp(Y, src, dst, left=None, right=None) + np.where(Y > src[-1], Y - src[-1], 0) + np.where(Y < src[0], Y - src[0], 0)
    return f

def finish(V, warp, x0):
    V = V.copy(); V[:, 1] = warp(V[:, 1]); V[:, 0] -= x0; return V

def build(sx):
    g = 1.0 if sx == "m" else 0.0
    cfg = dict(g=g, age=0.5, mus=0.62 if sx == "m" else 0.5, wt=0.45 if sx == "m" else 0.42, prop=0.65)      # a little leaner than MakeHuman's average
    # a finer, more classically beautiful face for the women (smaller mouth, larger eyes, finer nose and jaw)
    REFINE = {"f": [("mouth/mouth-scale-horiz-decr", 0.35), ("mouth/mouth-scale-vert-decr", 0.2), ("mouth/mouth-lowerlip-volume-decr", 0.3),
                    ("mouth/mouth-upperlip-volume-decr", 0.15), ("eyes/l-eye-scale-incr", 0.35), ("eyes/r-eye-scale-incr", 0.35),
                    ("nose/nose-scale-horiz-decr", 0.35), ("nose/nose-point-width-decr", 0.3), ("nose/nose-nostrils-width-decr", 0.3),
                    ("chin/chin-bones-decr", 0.3), ("cheek/l-cheek-bones-incr", 0.3), ("cheek/r-cheek-bones-incr", 0.3)],
              "m": [("mouth/mouth-scale-horiz-decr", 0.15), ("chin/chin-bones-incr", 0.2)]}
    def body_at(**kw):
        c = dict(cfg); c.update(kw); V = compose(**c)
        for t, w in REFINE[sx]: V = V + target(t + ".target") * w
        return to_metres(V)
    B0 = body_at(); B0, ang = pose_arms(B0)
    warp = make_warp(B0); x0 = bone_head(B0, "root")[0]
    Vb = finish(B0, warp, x0)
    keys = {}
    variants = {"build_thin": dict(wt=0.0), "build_heavy": dict(wt=1.0), "build_muscular": dict(mus=1.0), "age_elder": dict(age=0.95),
                "age_teen": dict(age=0.3)}
    for k, kw in variants.items():
        Vk = finish(pose_arms(body_at(**kw), ang)[0], warp, x0)
        if k == "age_teen":   # keep the teen's own (shorter) size: scale about the feet instead of the adult warp
            Vk = finish(pose_arms(body_at(**kw), ang)[0], lambda y: y * 1.0, x0); Vk[:, 1] -= Vk[:, 1].min()
        keys[k] = Vk - Vb
    # faces: MakeHuman detail targets, scaled to metres and posed (head does not move with the arms)
    def det(path, k=1.0): return target(path) * 0.1 * k
    face = {"face_broad": det("head/head-scale-horiz-incr.target"), "face_narrow": det("head/head-scale-horiz-decr.target"),
            "face_soft": det("head/head-fat-incr.target") if os.path.exists(f"{MH}/targets/head/head-fat-incr.target") else det("cheek/l-cheek-volume-incr.target") + det("cheek/r-cheek-volume-incr.target"),
            "nose_big": det("nose/nose-scale-horiz-incr.target") + det("nose/nose-scale-vert-incr.target") * 0.6,
            "lips_full": det("mouth/mouth-lowerlip-volume-incr.target") + det("mouth/mouth-upperlip-volume-incr.target")}
    expr = {"blink_L": units("eye-left-closure"), "blink_R": units("eye-right-closure"), "mouth_open": units("mouth-open"),
            "smile": units("mouth-corner-puller") + units("mouth-elevation") * 0.3, "frown": units("mouth-depression"),
            "brows_up": units("eyebrows-left-up") + units("eyebrows-right-up"), "brows_angry": units("eyebrows-left-down") + units("eyebrows-right-down") + units("nose-compression") * 0.5}
    for k, D in face.items(): keys[k] = D
    for k, D in expr.items(): keys[k] = D * 0.1
    # mesh: body faces only, compacted
    LASH = [i for i, gname in enumerate(FGROUP) if gname and "eyelashes" in gname]
    bodyF = [f for f, gname in zip(FACES, FGROUP) if gname == "body"] + [FACES[i] for i in LASH]
    used = sorted({i for f in bodyF for i in f}); remap = -np.ones(len(BASE), np.int64); remap[used] = np.arange(len(used))
    F = np.array([[remap[i] for i in f] for f in bodyF], np.int64)
    V = Vb[used].astype(np.float32)
    # joints in the old layout
    def jp(b, tail=False): p = (bone_tail if tail else bone_head)(B0, b).copy(); p[1] = warp(np.array([p[1]]))[0]; p[0] -= x0; return [float(x) for x in p]
    eyeL = finish(B0[sorted(GROUPV["helper-l-eye"])], warp, x0); eyeR = finish(B0[sorted(GROUPV["helper-r-eye"])], warp, x0)
    J = {"hips": jp("spine05"), "spine": jp("spine03"), "chest": jp("spine01"), "neck": jp("neck01"), "head": jp("head"), "head_top": jp("head", True),
         "jaw": jp("jaw")}
    for s, n in ((".L", "1"), (".R", "-1")):
        J["clav_" + n] = jp("clavicle" + s); J["shoulder_" + n] = jp("upperarm01" + s); J["elbow_" + n] = jp("lowerarm01" + s); J["wrist_" + n] = jp("wrist" + s)
        J["hand_end_" + n] = jp("finger3-3" + s, True); J["thumb_" + n] = jp("finger1-1" + s); J["fingers_" + n] = jp("finger3-1" + s)
        J["thigh_" + n] = jp("upperleg01" + s); J["knee_" + n] = jp("lowerleg01" + s); J["ankle_" + n] = jp("foot" + s); J["toe_" + n] = jp("toe3-1" + s)
        J["toe_end_" + n] = jp("toe3-3" + s, True)
        e = eyeL if s == ".L" else eyeR
        c = (e.max(0) + e.min(0)) / 2; J["eye_" + n] = [float(x) for x in c]; J["eye_r_" + n] = float(np.linalg.norm(e - c, axis=1).max()) * 0.97
    # left/right check: MakeHuman's .L is on +X (the character's left when facing +Z)
    assert J["shoulder_1"][0] > 0, "left/right flipped"
    json.dump(J, open(f"{OUT}/{sx}_joints.json", "w"), indent=1)
    # regions and paint (skin multipliers) from MakeHuman's face bones
    def w_of(*names):
        idx = [i for i, b in enumerate(SK["bones"]) if any(b.startswith(n) for n in names)]
        acc = np.zeros(len(BASE), np.float32)
        for b in [list(SK["bones"])[i] for i in idx]:
            for i, w in MHW.get(b, []): acc[i] += w
        return acc[used]
    region = np.zeros(len(V), np.float32); col = np.ones((len(V), 3), np.float32)
    lashv = sorted({remap[i] for k in LASH for i in FACES[k]}); region[lashv] = 6; col[lashv] = [0.15, 0.12, 0.1]
    lips = w_of("oris") > 0.45; region[lips] = 1; col[lips] = [0.86, 0.62, 0.6]
    tips = w_of("finger1-2", "finger2-3", "finger3-3", "finger4-3", "finger5-3") > 0.8
    hn = np.zeros(len(V), np.float32)
    nails = tips & (V[:, 1] > 0)    # refined below by facing direction
    brows = w_of("orbicularis03", "orbicularis04") > 0.5; region[brows] = 3
    ey = J["eye_1"][1]; ez = J["eye_1"][2]; dz = ez - V[:, 2]          # dz: how far behind the eyes
    headv = WT[used][:, BONES.index("head")] > 0.6
    hw = np.abs(V[headv, 0]).max()
    ear = (np.abs(V[:, 0]) > hw * 0.8) & (V[:, 1] < ey + 0.025) & (V[:, 1] > ey - 0.06) & (dz > 0.06) & (dz < 0.14)
    scalp = headv & ~ear & (((V[:, 1] > ey + 0.068)) | ((V[:, 1] > ey + 0.04 - (dz - 0.05) * 0.7) & (dz > 0.05)) | ((V[:, 1] > ey - 0.075) & (dz > 0.115)))
    region[scalp & ~brows] = 4
    if sx == "m":   # beard and sideburns
        beard = headv & ~lips & ~ear & (((V[:, 1] < ey - 0.045) & (dz < 0.1)) | ((V[:, 1] < ey + 0.01) & (dz > 0.06) & (dz < 0.1) & (np.abs(V[:, 0]) > hw * 0.75)))
        beard &= V[:, 1] > ey - 0.16
        region[beard] = 5
    region[lashv] = 6; col[lashv] = [0.15, 0.12, 0.1]      # eyelashes win over any other region
    # palms and knuckles a little lighter, knees a touch darker
    x = V[:, 0]; y = V[:, 1]; z = V[:, 2]
    uv = np.stack([x, y], 1).astype(np.float32); uv2 = np.stack([z, region], 1).astype(np.float32)
    np.savez(f"{OUT}/{sx}_built.npz", v=V, f=F, col=col, uv=uv, uv2=uv2, keynames=np.array(list(keys)), weights=WT[used], bones=np.array(BONES),
             **{"k_" + k: D[used].astype(np.float32) for k, D in keys.items()})
    print(sx, len(V), "verts", len(F), "faces", "height", round(float(V[:, 1].max()), 3), "keys", list(keys), flush=True)

if __name__ == "__main__":
    for sx in (sys.argv[1:] or ["m", "f"]): build(sx)
