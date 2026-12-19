"""Creatures v2, humanoid monsters: real anatomy from the MakeHuman base mesh (CC0), shaped by MakeHuman's own
targets pushed past human limits plus region scaling (head, hands, arms, legs, hunch), in the game's A-pose.
Keeps MakeHuman's quad topology, UVs and skin weights, so the high-detail sculpt can be baked onto it.
Writes b4v2/<id>_base.npz (v, quads, uv per corner, weights, bones, regions) and b4v2/<id>_joints.json.
Run: python3 v2_mhmon.py goblin orc troll"""
import sys, json, os, numpy as np
sys.path.insert(0, "/home/claude/scripts")
import mh_body as M
OUT = "/home/claude/b4v2"; os.makedirs(OUT, exist_ok=True)

def T(*pairs):
    """sum of MakeHuman targets, each (path without .target, weight); 'l-'/'r-' pairs with 'lr-'"""
    D = 0
    for p, w in pairs:
        if "lr-" in p:
            for s in ("l-", "r-"): D = D + M.target(p.replace("lr-", s) + ".target") * w
        else: D = D + M.target(p + ".target") * w
    return D

SPEC = {
 "goblin": dict(height=1.15, macro=dict(g=1.0, age=0.62, mus=0.25, wt=0.25, prop=0.1),
   targets=[("ears/lr-ear-shape-pointed", 3.0), ("ears/lr-ear-scale-incr", 2.8), ("ears/lr-ear-wing-incr", 1.1), ("ears/lr-ear-trans-up", 0.5),
            ("ears/lr-ear-rot-backward", 0.6),
            ("nose/nose-scale-vert-incr", 1.4), ("nose/nose-hump-incr", 2.2), ("nose/nose-point-width-decr", 0.3), ("nose/nose-trans-down", 0.6), ("nose/nose-scale-depth-incr", 1.6), ("nose/nose-point-down", 1.4),
            ("nose/nose-curve-convex", 1.2), ("nose/nose-flaring-incr", 0.6),
            ("mouth/mouth-scale-horiz-incr", 1.4), ("mouth/mouth-lowerlip-volume-decr", 0.4), ("mouth/mouth-angles-down", 0.7),
            ("chin/chin-prognathism-incr", 0.9), ("chin/chin-width-decr", 0.8), ("chin/chin-triangle", 1.0),
            ("eyes/lr-eye-scale-incr", 1.6), ("eyes/lr-eye-bag-incr", 1.2), ("eyes/lr-eye-corner1-up", 0.6), ("eyes/lr-eye-corner2-up", 0.9),
            ("forehead/forehead-trans-backward", 0.7), ("forehead/forehead-temple-incr", 0.6), ("cheek/lr-cheek-bones-incr", 0.9),
            ("cheek/lr-cheek-volume-decr", 0.9), ("head/head-age-incr", 1.0),
            ("stomach/stomach-pregnant-incr", 0.75), ("armslegs/lr-hand-scale-incr", 0.9), ("armslegs/lr-hand-fingers-length-incr", 1.2),
            ("armslegs/lr-foot-scale-incr", 0.8), ("armslegs/lr-upperarm-muscle-decr", 0.6), ("armslegs/lr-lowerleg-muscle-decr", 0.6)],
   scale=dict(head=1.5, hands=1.2, legs=0.82, arms=1.1), hunch=22, skin="goblin"),
 "orc": dict(height=1.95, macro=dict(g=1.0, age=0.55, mus=1.0, wt=0.7, prop=0.9),
   targets=[("ears/lr-ear-shape-pointed", 1.2), ("ears/lr-ear-scale-incr", 0.8), ("ears/lr-ear-trans-up", 0.3),
            ("nose/nose-scale-horiz-incr", 1.2), ("nose/nose-flaring-incr", 1.5), ("nose/nose-base-up", 0.8), ("nose/nose-compression-compress", 1.0),
            ("nose/nose-greek-decr", 0.6), ("mouth/mouth-scale-horiz-incr", 1.3), ("mouth/mouth-lowerlip-volume-incr", 1.0), ("mouth/mouth-trans-forward", 1.0),
            ("chin/chin-prognathism-incr", 1.8), ("chin/chin-width-incr", 1.5), ("chin/chin-bones-incr", 1.2), ("chin/chin-height-incr", 0.5),
            ("eyes/lr-eye-scale-decr", 0.5), ("eyes/lr-eye-bag-incr", 0.7), ("forehead/forehead-trans-forward", 0.6), ("head/head-scale-vert-decr", 0.6), ("head/head-square", 1.0),
            ("cheek/lr-cheek-bones-incr", 1.0), ("head/head-scale-horiz-incr", 0.4), ("neck/neck-scale-horiz-incr", 1.2), ("neck/neck-scale-depth-incr", 1.0),
            ("armslegs/lr-upperarm-muscle-incr", 0.8), ("armslegs/lr-lowerarm-muscle-incr", 0.8), ("armslegs/lr-upperarm-shoulder-muscle-incr", 1.0),
            ("armslegs/lr-hand-scale-incr", 0.8), ("armslegs/lr-hand-fingers-diameter-incr", 1.0)],
   scale=dict(head=1.0, hands=1.1, legs=0.95, arms=1.06), hunch=8, skin="orc"),
 "troll": dict(height=2.7, macro=dict(g=1.0, age=0.8, mus=0.9, wt=0.6, prop=0.0),
   targets=[("ears/lr-ear-scale-incr", 1.4), ("ears/lr-ear-flap-incr", 1.0), ("ears/lr-ear-lobe-incr", 1.5), ("ears/lr-ear-wing-incr", 1.0),
            ("nose/nose-scale-vert-incr", 2.4), ("nose/nose-scale-horiz-incr", 2.0), ("nose/nose-scale-depth-incr", 2.0), ("nose/nose-point-width-incr", 1.8),
            ("nose/nose-trans-down", 1.2), ("nose/nose-hump-incr", 0.8), ("mouth/mouth-scale-horiz-incr", 1.6), ("mouth/mouth-lowerlip-volume-incr", 1.4),
            ("mouth/mouth-angles-down", 1.0), ("chin/chin-prognathism-incr", 1.2), ("chin/chin-jaw-drop-incr", 1.0), ("chin/chin-width-incr", 1.4),
            ("eyes/lr-eye-scale-decr", 0.8), ("eyes/lr-eye-bag-incr", 1.6), ("eyes/lr-eye-eyefold-down", 1.0), ("head/head-scale-vert-decr", 0.8), ("head/head-square", 0.8),
            ("forehead/forehead-trans-forward", 1.0), ("head/head-fat-incr", 1.0), ("head/head-age-incr", 1.5), ("cheek/lr-cheek-volume-incr", 1.0),
            ("neck/neck-scale-horiz-incr", 1.6), ("neck/neck-scale-depth-incr", 1.4), ("stomach/stomach-pregnant-incr", 0.6),
            ("armslegs/lr-hand-scale-incr", 1.0), ("armslegs/lr-hand-fingers-diameter-incr", 1.2), ("armslegs/lr-foot-scale-incr", 1.2),
            ("armslegs/lr-lowerarm-muscle-incr", 1.0), ("armslegs/lr-upperarm-fat-incr", 0.8), ("armslegs/lr-lowerleg-fat-incr", 0.8)],
   scale=dict(head=0.95, hands=1.12, legs=0.82, arms=1.18), hunch=34, skin="troll"),

 "gnome": dict(height=0.95, macro=dict(g=1.0, age=0.95, mus=0.3, wt=0.8, prop=0.0),
   targets=[("nose/nose-scale-vert-incr", 1.6), ("nose/nose-scale-horiz-incr", 1.6), ("nose/nose-point-width-incr", 1.6), ("nose/nose-scale-depth-incr", 1.4),
            ("ears/lr-ear-scale-incr", 1.4), ("ears/lr-ear-shape-pointed", 1.2), ("eyes/lr-eye-bag-incr", 1.0), ("cheek/lr-cheek-volume-incr", 1.2),
            ("head/head-fat-incr", 0.6), ("stomach/stomach-pregnant-incr", 0.8), ("armslegs/lr-hand-scale-incr", 0.6)],
   scale=dict(head=1.45, hands=1.2, legs=0.72, arms=0.95), hunch=10, skin="gnome", beard=True),
 "ogre": dict(height=2.9, macro=dict(g=1.0, age=0.6, mus=0.7, wt=1.0, prop=0.0),
   targets=[("chin/chin-width-incr", 1.8), ("chin/chin-jaw-drop-incr", 1.0), ("chin/chin-prognathism-incr", 1.0), ("mouth/mouth-scale-horiz-incr", 1.4),
            ("mouth/mouth-lowerlip-volume-incr", 1.4), ("nose/nose-scale-horiz-incr", 1.5), ("nose/nose-flaring-incr", 1.4), ("nose/nose-compression-compress", 1.0),
            ("eyes/lr-eye-scale-decr", 0.8), ("eyes/lr-eye-bag-incr", 1.2), ("head/head-fat-incr", 1.4), ("head/head-scale-vert-decr", 0.6),
            ("neck/neck-scale-horiz-incr", 2.0), ("neck/neck-scale-depth-incr", 1.6), ("stomach/stomach-pregnant-incr", 1.4),
            ("armslegs/lr-upperarm-fat-incr", 1.0), ("armslegs/lr-lowerarm-muscle-incr", 1.0), ("armslegs/lr-hand-scale-incr", 1.0), ("armslegs/lr-foot-scale-incr", 1.0)],
   scale=dict(head=0.9, hands=1.15, legs=0.85, arms=1.1), hunch=16, skin="ogre"),
 "imp": dict(height=1.0, macro=dict(g=1.0, age=0.5, mus=0.6, wt=0.1, prop=0.3),
   targets=[("ears/lr-ear-shape-pointed", 2.6), ("ears/lr-ear-scale-incr", 2.0), ("ears/lr-ear-trans-up", 0.6), ("nose/nose-point-width-decr", 1.0),
            ("nose/nose-curve-convex", 1.0), ("chin/chin-triangle", 1.5), ("chin/chin-prognathism-incr", 0.6), ("eyes/lr-eye-scale-incr", 1.4),
            ("eyes/lr-eye-corner2-up", 1.4), ("cheek/lr-cheek-bones-incr", 1.4), ("cheek/lr-cheek-volume-decr", 1.4), ("mouth/mouth-scale-horiz-incr", 1.2),
            ("mouth/mouth-angles-up", 1.0), ("armslegs/lr-hand-fingers-length-incr", 1.4)],
   scale=dict(head=1.3, hands=1.15, legs=0.9, arms=1.05), hunch=12, skin="imp", horns=[(0.035, 0.09, 0.02, 0.0, 1.0, -0.4, 0.07, 0.012)]),
}

def bw(names, used=None):
    idx = [M.BONES.index(n) for n in names if n in M.BONES]
    return M.WT[:, idx].sum(1)

def region_scale(V, w, c, s):
    """scale the weighted region about c (smoothly through the weights)"""
    return V + w[:, None] * (s - 1.0) * (V - c)

def build(mid):
    sp = SPEC[mid]
    V = M.compose(**sp["macro"])
    for p, w in sp["targets"]:
        try: V = V + T((p, w))
        except FileNotFoundError: print("  no target", p)
    V = M.to_metres(V)
    # proportions: head, hands, arms (about the shoulders), legs (about the hips, feet stay on the ground)
    sc = sp["scale"]
    hb = bw(["head"]); hc = M.bone_head(V, "head")
    V = region_scale(V, hb, hc, sc["head"])
    for s in (".L", ".R"):
        hw = bw(["hand" + s, "fingers" + s, "thumb" + s]); V = region_scale(V, hw, M.bone_head(V, "wrist" + s), sc["hands"])
        aw = bw(["upper_arm" + s, "forearm" + s, "hand" + s, "fingers" + s, "thumb" + s]); sh = M.bone_head(V, "upperarm01" + s)
        V = V + aw[:, None] * (sc["arms"] - 1) * (V - sh)
    lw = bw(["thigh.L", "shin.L", "foot.L", "toe.L", "thigh.R", "shin.R", "foot.R", "toe.R"]); hp = M.bone_head(V, "upperleg01.L")[1]
    V[:, 1] = V[:, 1] + lw * (sc["legs"] - 1) * (V[:, 1] - hp)
    # hunch: bend the upper body forward about the lower spine, more towards the neck
    upper = bw(["chest", "neck", "head", "clavicle.L", "clavicle.R", "upper_arm.L", "upper_arm.R", "forearm.L", "forearm.R", "hand.L", "hand.R",
                "fingers.L", "fingers.R", "thumb.L", "thumb.R"]) + 0.5 * bw(["spine"])
    piv = M.bone_head(V, "spine03"); a = np.radians(sp["hunch"])
    R = np.array([[1, 0, 0], [0, np.cos(a), -np.sin(a)], [0, np.sin(a), np.cos(a)]])     # +x axis: top leans to +z (forward)
    V = V + np.clip(upper, 0, 1)[:, None] * ((V - piv) @ R.T + piv - V)
    # head back up to look forward
    hcen = M.bone_head(V, "neck01"); a2 = -np.radians(sp["hunch"] * 0.8)
    R2 = np.array([[1, 0, 0], [0, np.cos(a2), -np.sin(a2)], [0, np.sin(a2), np.cos(a2)]])
    V = V + hb[:, None] * ((V - hcen) @ R2.T + hcen - V)
    V, ang = M.pose_arms(V)
    # ground, centre and height
    V[:, 1] -= V[:, 1].min(); V[:, 0] -= M.bone_head(V, "root")[0]
    k = sp["height"] / V[:, 1].max(); V *= k
    # mesh: body faces (quads) with their UVs; eyes kept as separate helper spheres
    VT = []; FT = []
    for ln in open(f"{M.MH}/3dobjs/base.obj"):
        if ln.startswith("vt "): VT.append([float(x) for x in ln.split()[1:3]])
        elif ln.startswith("f "): FT.append([int(t.split("/")[1]) - 1 for t in ln.split()[1:]])
    VT = np.array(VT, np.float32)
    keep = [i for i, g in enumerate(M.FGROUP) if g == "body"]
    used = sorted({v for i in keep for v in M.FACES[i]}); remap = -np.ones(len(V), np.int64); remap[used] = np.arange(len(used))
    Q = np.array([[remap[v] for v in M.FACES[i]] for i in keep], np.int64)
    UV = np.array([[VT[t] for t in FT[i]] for i in keep], np.float32)
    J = {}
    def jp(b, tail=False): return [float(x) for x in (M.bone_tail if tail else M.bone_head)(V, b)]
    J = {"hips": jp("spine05"), "spine": jp("spine03"), "chest": jp("spine01"), "neck": jp("neck01"), "head": jp("head"), "head_top": jp("head", True), "jaw": jp("jaw")}
    for s, n in ((".L", "1"), (".R", "-1")):
        J["clav_" + n] = jp("clavicle" + s); J["shoulder_" + n] = jp("upperarm01" + s); J["elbow_" + n] = jp("lowerarm01" + s); J["wrist_" + n] = jp("wrist" + s)
        J["hand_end_" + n] = jp("finger3-3" + s, True); J["thumb_" + n] = jp("finger1-1" + s); J["fingers_" + n] = jp("finger3-1" + s)
        J["thigh_" + n] = jp("upperleg01" + s); J["knee_" + n] = jp("lowerleg01" + s); J["ankle_" + n] = jp("foot" + s); J["toe_" + n] = jp("toe3-1" + s)
        J["toe_end_" + n] = jp("toe3-3" + s, True)
        e = V[sorted(M.GROUPV["helper-l-eye" if s == ".L" else "helper-r-eye"])]; c = (e.max(0) + e.min(0)) / 2
        J["eye_" + n] = [float(x) for x in c]; J["eye_r_" + n] = float(np.linalg.norm(e - c, axis=1).max())
    J["meta"] = dict(height=sp["height"], skin=sp["skin"], horns=sp.get("horns", []), beard=sp.get("beard", False))
    # regions from MakeHuman's face and hand bones (for painting)
    def mw(*names):
        acc = np.zeros(len(V), np.float32)
        for b in M.SK["bones"]:
            if any(b.startswith(n) for n in names):
                for i, w in M.MHW.get(b, []): acc[i] += w
        return acc[used]
    reg = dict(lips=mw("oris"), brows=mw("orbicularis03", "orbicularis04"), eyelids=mw("orbicularis", "eye"), nose=mw("nose"),
               ears=mw("ear"), fingers_tip=mw("finger1-3", "finger2-3", "finger3-3", "finger4-3", "finger5-3"),
               toes_tip=mw("toe1-2", "toe2-3", "toe3-3", "toe4-3", "toe5-3"), head=M.WT[used][:, M.BONES.index("head")])
    np.savez(f"{OUT}/{mid}_base.npz", v=V[used].astype(np.float32), q=Q, uv=UV, weights=M.WT[used], bones=np.array(M.BONES),
             **{"r_" + k: v.astype(np.float32) for k, v in reg.items()})
    json.dump(J, open(f"{OUT}/{mid}_joints.json", "w"), indent=1)
    print(mid, len(used), "verts", len(Q), "quads", "height", round(float(V[:, 1].max()), 3), flush=True)

if __name__ == "__main__":
    for m in sys.argv[1:]: build(m)
