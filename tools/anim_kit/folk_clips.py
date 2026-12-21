#!/usr/bin/env python3
"""Writes data/folk_clips.json: the townsfolk's own clips (read by scripts/people/folk_clips.gd, class FolkClips).

The body glbs (assets/models/people/body_*.glb) carry 23 clips made by tools/art_kit/scripts/b3_rig.py. That script
cannot be run again (its source meshes are gone), so new clips are made here as data and built into an
AnimationLibrary "folk" at runtime, on the same 25-bone skeleton.

Notation (the same as b3_rig.py's key()): a pose is {bone: [(axis, degrees), ...]}, rotations about the armature's
axes AT REST (Blender: x = the body's left, y = back, z = up), applied in list order. A bone's rotation is applied in
its rest frame and then carried by its parents, so:
  forward swing of a hanging arm or leg = ("x", -deg); knee bend = ("x", +deg); elbow bend = forearm ("x", -deg);
  lean the chest forward = ("x", +deg); turn head or chest to its left = ("z", +deg);
  raise the LEFT arm sideways = upper_arm.L ("y", -deg); the RIGHT arm = upper_arm.R ("y", +deg).
The short form (x, y, z) applies y, then z, then x. Hips moves are metres in the same axes (x left, y back, z up).

Each key is written as one quaternion per bone in those axes (scripts/people/folk_clips.gd maps them to Godot's:
x -> x, y -> -z, z -> y), plus the hips' move. Keys are played with cubic interpolation (loops wrap), so a clip
flows through its keys: give each move anticipation, a strike, a follow-through and a settle.
wave and work_hammer are also written (as "check_wave", "check_hammer") exactly as b3_rig.py made them, so
--folkanimtest can prove the axis mapping against the imported clips.
Run: python3 tools/anim_kit/folk_clips.py
"""
import json, math, os

FPS = 30.0
BONES = ["root", "hips", "spine", "chest", "clavicle.L", "upper_arm.L", "forearm.L", "hand.L", "fingers.L", "thumb.L",
         "clavicle.R", "upper_arm.R", "forearm.R", "hand.R", "fingers.R", "thumb.R", "neck", "head",
         "thigh.L", "shin.L", "foot.L", "toe.L", "thigh.R", "shin.R", "foot.R", "toe.R"]
SHORT = {"rt": "root", "hp": "hips", "sp": "spine", "ch": "chest", "nk": "neck", "hd": "head",
         "clL": "clavicle.L", "uaL": "upper_arm.L", "faL": "forearm.L", "hL": "hand.L", "fgL": "fingers.L", "tmL": "thumb.L",
         "clR": "clavicle.R", "uaR": "upper_arm.R", "faR": "forearm.R", "hR": "hand.R", "fgR": "fingers.R", "tmR": "thumb.R",
         "thL": "thigh.L", "shL": "shin.L", "ftL": "foot.L", "toL": "toe.L", "thR": "thigh.R", "shR": "shin.R", "ftR": "foot.R", "toR": "toe.R"}
ARM_DOWN = 30.0
S = math.sin; C = math.cos; TAU = math.tau


# ------------------------------------------------------------------ quaternions (w, x, y, z)
def qmul(a, b):
    aw, ax, ay, az = a; bw, bx, by, bz = b
    return (aw * bw - ax * bx - ay * by - az * bz, aw * bx + ax * bw + ay * bz - az * by,
            aw * by - ax * bz + ay * bw + az * bx, aw * bz + ax * by - ay * bx + az * bw)


def qaxis(ax, deg):
    h = math.radians(deg) * 0.5; s = math.sin(h)
    return (math.cos(h), s if ax == "x" else 0.0, s if ax == "y" else 0.0, s if ax == "z" else 0.0)


def norm_rots(v):
    """a bone's entry: a list of (axis, deg) or the short (x, y, z) form"""
    if isinstance(v, tuple) and len(v) == 3 and not isinstance(v[0], str):
        return [("y", v[1]), ("z", v[2]), ("x", v[0])]
    return list(v)


def P(d=None, **kw):
    """a pose from short names: P(uaR=(-60, 0, 0), ch=[("x", 5)]) -> {"upper_arm.R": [...], ...}"""
    out = {}
    for src in (d or {}), kw:
        for k, v in src.items():
            b = SHORT.get(k, k)
            out[b] = out.get(b, []) + norm_rots(v)
    return out


def add(*poses):
    out = {}
    for p in poses:
        for b, r in (p or {}).items(): out[b] = out.get(b, []) + list(r)
    return out


def base(extra=None, arms=True):
    """relaxed standing pose (arms down from the A-pose), as b3_rig.base()"""
    p = {}
    if arms:
        p["upper_arm.L"] = [("y", ARM_DOWN)]; p["upper_arm.R"] = [("y", -ARM_DOWN)]
        p["forearm.L"] = [("x", -8)]; p["forearm.R"] = [("x", -8)]
        p["fingers.L"] = [("x", -15)]; p["fingers.R"] = [("x", -15)]
    return add(p, extra)


def B(**kw):
    return base(P(**kw))


def mirror(pose):
    """left <-> right: names swapped, y and z rotations negated"""
    out = {}
    for b, rots in pose.items():
        nb = b.replace(".L", ".#").replace(".R", ".L").replace(".#", ".R")
        out[nb] = [(a, d if a == "x" else -d) for a, d in rots]
    return out


def mloc(loc):
    return None if loc is None else {k: (-v[0], v[1], v[2]) for k, v in loc.items()}


ADDUCT = 0.0   # set after the check clips: bent elbows also turn the forearm in toward the body


def _adduct(pose):
    """The arms rest in an A-pose, so a forearm bent about x alone points forward AND out, and every reach in front
    looks splayed (hands wide of the body, crossed arms that do not cross). Turn a bent forearm in about z by a share
    of its bend, so hands come in front of the body."""
    if not ADDUCT: return pose
    out = dict(pose)
    for side, sg in (("L", -1.0), ("R", 1.0)):
        b = "forearm." + side
        bend = -sum(d for a, d in pose.get(b, []) if a == "x")
        if bend > 20.0:
            out[b] = list(pose[b]) + [("z", sg * ADDUCT * (bend - 20.0))]
    return out


def to_q(pose):
    pose = _adduct(pose)
    Q = {}
    for b, rots in pose.items():
        q = (1.0, 0.0, 0.0, 0.0)
        for ax, deg in rots:
            if deg: q = qmul(qaxis(ax, deg), q)
        if abs(q[0]) < 0.999999:
            Q[b] = [round(q[1], 5), round(q[2], 5), round(q[3], 5), round(q[0], 5)]   # x, y, z, w
    return Q


CLIPS = {}


def clip(name, keys, loop, length, note="", prop=None, prop2=None, tags=None):
    """keys: [(time_s, pose, hips_loc or None)]"""
    ks = []
    for t, pose, loc in keys:
        k = {"t": round(t, 4), "q": to_q(pose)}
        if loc: k["hips"] = [round(v, 4) for v in loc]
        ks.append(k)
    CLIPS[name] = {"len": round(length, 4), "loop": loop, "keys": ks, "note": note}
    if prop: CLIPS[name]["prop"] = prop
    if prop2: CLIPS[name]["prop2"] = prop2
    if tags: CLIPS[name]["tags"] = tags


def cyc(name, period, n, f, note="", **kw):
    """a loop sampled n times from f(t in 0..1) -> (pose, hips loc)"""
    keys = []
    for i in range(n):
        t = i / n; pose, loc = f(t)
        keys.append((t * period, pose, loc))
    clip(name, keys, True, period, note, **kw)


def shot(name, frames, note="", loop=False, **kw):
    """keys by frame (30 fps, from 0): [(frame, pose, hips)]; a loop's last frame is its length (wraps to the first key)"""
    if loop:
        clip(name, [(f / FPS, p, l) for f, p, l in frames[:-1]], True, frames[-1][0] / FPS, note, **kw)
    else:
        clip(name, [(f / FPS, p, l) for f, p, l in frames], False, frames[-1][0] / FPS, note, **kw)


def mirror_clip(src, name, note=""):
    c = json.loads(json.dumps(CLIPS[src]))
    CLIPS[name] = c; c["note"] = note
    c["keys"] = []
    for k in _SRC[src]:
        t, pose, loc = k
        kk = {"t": round(t, 4), "q": to_q(mirror(pose))}
        if loc: kk["hips"] = [round(-loc[0], 4), round(loc[1], 4), round(loc[2], 4)]
        c["keys"].append(kk)


_SRC = {}
_clip0 = clip


def clip(name, keys, loop, length, note="", **kw):   # keep the source poses for mirroring
    _SRC[name] = keys
    _clip0(name, keys, loop, length, note, **kw)


# ------------------------------------------------------------------ pieces
GRIP_R = P(fgR=[("x", -75)], tmR=[("x", -25)])     # a closed hand round a handle (fingers curl with -x, as base's -15)
GRIP_L = P(fgL=[("x", -75)], tmL=[("x", -25)])
H0 = (0.0, 0.0, 0.0)


def ease(a, b, u):
    u = u * u * (3 - 2 * u); return a + (b - a) * u


def breathe(t, k=1.0):
    return P(ch=[("x", -1.2 * k * S(t * TAU))], clL=[("y", -0.8 * k * S(t * TAU))], clR=[("y", 0.8 * k * S(t * TAU))])


def stand(shift=0.0):
    """weight on one leg: shift +1 = onto the left leg (hips move left, right knee eases)"""
    s = shift
    return add(
        P(hp=[("y", -3 * s)], ch=[("y", 2.5 * s)], hd=[("y", -1.5 * s)]),
        P(thL=[("y", 2.5 * s)], thR=[("y", 2.5 * s)]),
        P(thR=[("x", -5 * max(0, s))], shR=[("x", 10 * max(0, s))], ftR=[("x", -5 * max(0, s))]),
        P(thL=[("x", -5 * max(0, -s))], shL=[("x", 10 * max(0, -s))], ftL=[("x", -5 * max(0, -s))]))


def shift_loc(s, down=0.0):
    return (0.025 * s, 0.0, -0.006 * abs(s) - down)


# ------------------------------------------------------------------ the two checks (copies of b3_rig.py)
cyc("check_wave", 40 / FPS, 40, lambda t: (base({"upper_arm.R": [("y", 30), ("z", 0), ("x", -150)], "forearm.R": [("z", 25 * S(t * 12.566))]}), None),
    "b3_rig's wave, for --folkanimtest's axis check")


def _hammer(t):
    u = (t * 2) % 1; up = 1 - abs(u * 2 - 1) if u < 0.7 else 0
    return base({"upper_arm.R": [("x", -60 - 70 * up)], "forearm.R": [("x", -50 + 30 * up)], "chest": [("x", 8 - 6 * up)], "head": [("x", 12)],
                 "upper_arm.L": [("x", -35)], "forearm.L": [("x", -45)]}), None


cyc("check_hammer", 48 / FPS, 48, _hammer, "b3_rig's work_hammer, for the axis check")
ADDUCT = 0.5


# ------------------------------------------------------------------ walking
LEG = 0.83          # hip to ankle, metres (the bodies' thigh + shin)
WALK_V = {}         # clip -> ground speed at speed 1 (written to folk_clips.json, read by folk_motion.gd)


def leg(u, A, k, sf=0.5, lift=1.0, fa=1.0):
    """one leg at phase u (0..1): planted for the first sf of the cycle, the foot sliding back from +A to -A in a straight
    line at an even speed (so the body moves at an even speed over it); swung forward again for the rest. fa < 1 lands
    the foot nearer under the body (a run), the step reaching further back instead.
    Returns (thigh deg forward, knee deg, foot deg, hip drop m or None in the air)"""
    if u < sf:
        s = u / sf
        z = A * fa - 2.0 * A * s
        th = math.degrees(math.asin(z / LEG))
        knee = 5 + (7 if sf >= 0.5 else 22) * S(math.pi * s) ** 2 * (1 - s * 0.5)   # a soft knee as the weight comes on
        foot = th - 14 * max(0.0, s - 0.75) / 0.25             # flat on the ground, the heel peeling up at the end
        bend = math.radians(knee - 5)
        return th, knee, foot, LEG * (math.cos(math.radians(th)) - 1.0) - 0.45 * LEG * (1 - math.cos(bend)) - 0.008 * S(math.pi * s)
    s = (u - sf) / (1.0 - sf)
    # the swing: the foot's front-back place as a Hermite curve that leaves and lands moving back at the ground's speed
    # (no stop-and-snap at toe-off or heel strike)
    zb = A * fa - 2.0 * A; zf = A * fa; m = -2.0 * A * (1.0 - sf) / sf
    s2 = s * s; s3 = s2 * s
    z = (2 * s3 - 3 * s2 + 1) * zb + (s3 - 2 * s2 + s) * m + (-2 * s3 + 3 * s2) * zf + (s3 - s2) * m
    th = math.degrees(math.asin(max(-0.95, min(0.95, z / LEG))))
    knee = 5 + k * lift * S(math.pi * min(1.0, s * (1.15 if sf >= 0.5 else 1.0)))   # a run keeps the knee up until it lands
    foot = th * 0.3 + 10 * S(math.pi * s)
    return th, knee, foot, None


def step_pose(t, A=0.3, k=40, arm=18, lean=3, el=12, sway=5, extra=None, arms_on=True, hop=0.0, shift=0.02, sf=0.5, fly=0.0, fa=1.0, cap=0.045):
    """a walk (sf 0.5) or a run (sf < 0.5: both feet off the ground between steps, the hips rising by fly m) with
    planted feet (see leg()): t 0..1 is one full cycle, the left foot lands at t = 0. The hips drop at most cap m:
    past that the planted heel lifts (heel strike, toe-off) rather than the body sinking on a straight leg"""
    thL, kL, fL, dL = leg(t % 1.0, A, k, sf, 1.0, fa)
    thR, kR, fR, dR = leg((t + 0.5) % 1.0, A, k, sf, 1.0, fa)
    if dL is not None or dR is not None:
        drop = dL if dL is not None else dR
    else:   # in the air between two steps
        q = ((t % 0.5) - sf) / (0.5 - sf)
        drop = fly * S(math.pi * q) + leg(0.0, A, k, sf, 1.0, fa)[3]   # pushed off: up from the landing height
    drop = max(drop, -cap)
    side = 1.0 if dL is not None else -1.0                       # over the planted foot
    w = t * TAU; c = C(w)
    p = base(add({"thigh.L": [("x", -thL)], "thigh.R": [("x", -thR)], "shin.L": [("x", kL)], "shin.R": [("x", kR)],
                  "foot.L": [("x", fL - thL)], "foot.R": [("x", fR - thR)],
                  "chest": [("x", lean), ("z", 4 * c)], "hips": [("z", -sway * c)], "head": [("z", -2 * c)]},
                 {"upper_arm.L": [("x", arm * c)], "upper_arm.R": [("x", -arm * c)], "forearm.L": [("x", -el - 8 * max(0, -c))],
                  "forearm.R": [("x", -el - 8 * max(0, c))]} if arms_on else {}, extra))
    return p, (shift * side * abs(S(w)), 0.0, drop + hop * abs(S(w)))


def walk_clip(name, period, A, note, n=16, tags=("walk",), **kw):
    prop = kw.pop("prop", None)
    cyc(name, period, n, lambda t: step_pose(t, A=A, **kw), note, prop=prop, tags=list(tags))
    WALK_V[name] = round(2.0 * A / (kw.get("sf", 0.5) * period), 3)   # the planted foot's travel over its time down


walk_clip("walk_plain", 34 / FPS, 0.37, "an everyday walk, feet planted (the default)", k=40, arm=16, lean=3, sway=5)
walk_clip("walk_stroll", 36 / FPS, 0.31, "an easy stroll, chin up, slow arms", k=34, arm=12, lean=1, sway=6, extra=P(hd=[("x", -3)], ch=[("x", -2)]))
walk_clip("walk_elder", 36 / FPS, 0.27, "an old body: stooped, short steps", k=26, arm=6, lean=14, sway=4, el=25, extra=P(sp=[("x", 8)], hd=[("x", -16)], nk=[("x", 6)]))
walk_clip("walk_carry", 34 / FPS, 0.26, "carrying a load in both arms before the chest", k=36, lean=2, sway=7, arms_on=False,
          extra=add(P(uaL=(-38, -8, 0), faL=[("x", -95)], uaR=(-38, 8, 0), faR=[("x", -95)], hL=[("z", -25)], hR=[("z", 25)], ch=[("x", -5)]), GRIP_L, GRIP_R), prop="crate")
walk_clip("walk_sack", 34 / FPS, 0.26, "a sack over the right shoulder", k=40, lean=8, sway=6, arms_on=False,
          extra=add(P(uaR=(-160, 20, 0), faR=[("x", -120)], ch=[("y", 6)], hd=[("z", -8)]), GRIP_R), prop="sack")
walk_clip("walk_kid", 24 / FPS, 0.3, "a child's skipping trot", k=55, arm=30, lean=4, sway=6, hop=0.04, extra=P(hd=[("x", -4)]))
walk_clip("walk_march", 32 / FPS, 0.33, "a guard's measured march, spear upright", k=34, arm=6, lean=0, sway=2, extra=add(P(uaR=(-12, 8, 0), faR=[("x", -60)]), GRIP_R))
walk_clip("run_plain", 18 / FPS, 0.32, "a run: a light flight between long planted steps, arms pumping", n=20, k=95, arm=40, lean=11, el=80, sway=4, sf=0.36, fly=0.05, fa=0.6, cap=0.06)
walk_clip("walk_hands_back", 36 / FPS, 0.3, "hands clasped behind the back", k=32, lean=4, sway=5, arms_on=False,
          extra=P(uaL=(18, 8, 0), faL=[("x", -70)], uaR=(18, -8, 0), faR=[("x", -70)], hL=[("z", 30)], hR=[("z", -30)]))


# ------------------------------------------------------------------ idles (loops and one-shot variations)
cyc("idle_weight", 4.0, 10, lambda t: (add(base(), stand(0.8 * S(t * TAU)), breathe(t * 2)), shift_loc(0.8 * S(t * TAU))),
    "a slow sway from foot to foot", tags=["idle"])
cyc("idle_crossed", 4.0, 8, lambda t: (add(base(), P(uaL=(-28, 12, -10), faL=[("x", -100)], uaR=(-30, -12, 10), faR=[("x", -98)], hL=[("z", -30)], hR=[("z", 30)]),
                                           stand(0.6), breathe(t, 1.3), P(hd=[("z", 6 * S(t * TAU))])), shift_loc(0.6)), "arms crossed", tags=["idle"])
cyc("idle_hands_back", 4.4, 8, lambda t: (add(base(), P(uaL=(18, 4, 0), faL=[("x", -70)], uaR=(18, -4, 0), faR=[("x", -70)], hL=[("z", 30)], hR=[("z", -30)]),
                                              stand(-0.5), breathe(t, 1.2), P(hd=[("z", -10 * S(t * TAU)), ("x", -2)])), shift_loc(-0.5)), "hands behind the back", tags=["idle"])
cyc("idle_hips", 4.0, 8, lambda t: (add(base(), P(uaL=(-5, -38, 0), faL=[("x", -95)], uaR=(-5, 38, 0), faR=[("x", -95)], hL=[("z", -20)], hR=[("z", 20)]),
                                        stand(0.7), breathe(t, 1.2), P(hd=[("z", 8 * S(t * TAU + 1))])), shift_loc(0.7)), "hands on hips", tags=["idle"])
cyc("idle_tired", 5.0, 8, lambda t: (add(base(), P(ch=[("x", 10)], sp=[("x", 4)], hd=[("x", 12 + 3 * S(t * TAU))], clL=[("y", 6)], clR=[("y", -6)],
                                                     uaL=(4, 4, 0), uaR=(4, -4, 0)), stand(-0.9), breathe(t, 2.0)), shift_loc(-0.9, 0.01)),
    "tired: slumped, a deep breath", tags=["idle"])
cyc("idle_elder", 5.0, 8, lambda t: (add(base(), P(sp=[("x", 8)], ch=[("x", 12)], nk=[("x", 6)], hd=[("x", -14), ("z", 6 * S(t * TAU))],
                                                     uaL=(-10, 0, 0), faL=[("x", -30)], uaR=(-10, 0, 0), faR=[("x", -30)],
                                                     thL=[("x", -6)], thR=[("x", -6)], shL=[("x", 12)], shR=[("x", 12)]), breathe(t, 1.5)), (0, 0, -0.03)),
    "an old body standing: stooped, knees soft", tags=["idle"])
# one-shot variations, played now and then over the standing loop
shot("idle_look", [(0, base(), None),
                   (20, add(base(), P(hd=[("z", 45)], nk=[("z", 15)], ch=[("z", 8)])), None),
                   (50, add(base(), P(hd=[("z", 50), ("x", -4)], nk=[("z", 16)], ch=[("z", 9)])), None),
                   (75, add(base(), P(hd=[("z", -40)], nk=[("z", -14)], ch=[("z", -7)])), None),
                   (105, add(base(), P(hd=[("z", -44), ("x", 3)], nk=[("z", -15)], ch=[("z", -8)])), None),
                   (130, base(), None)], "looks one way, then the other")
shot("idle_stretch", [(0, base(), None),
                      (12, add(base(), P(ch=[("x", 6)], uaL=(-40, 0, 0), uaR=(-40, 0, 0), faL=[("x", -60)], faR=[("x", -60)])), (0, 0, -0.02)),
                      (36, add(base(), P(ch=[("x", -10)], sp=[("x", -4)], hd=[("x", -14)], uaL=(-170, -10, 0), uaR=(-170, 10, 0), faL=[("x", -10)], faR=[("x", -10)],
                                       fgL=[("x", 30)], fgR=[("x", 30)])), (0, 0, 0.01)),
                      (56, add(base(), P(ch=[("x", -12)], hd=[("x", -16)], uaL=(-175, -18, 0), uaR=(-175, 18, 0), faL=[("x", -5)], faR=[("x", -5)])), (0, 0, 0.012)),
                      (78, add(base(), P(ch=[("x", 2)], uaL=(-20, 0, 0), uaR=(-20, 0, 0))), None),
                      (96, base(), None)], "a long stretch, arms overhead")
shot("idle_scratch", [(0, base(), None),
                      (14, add(base(), P(uaR=(-110, 40, 0), faR=[("x", -110)], hd=[("y", -8), ("x", 4)])), None),
                      (22, add(base(), P(uaR=(-118, 42, 0), faR=[("x", -118)], hR=[("x", -15)], hd=[("y", -10), ("x", 5)])), None),
                      (28, add(base(), P(uaR=(-114, 40, 0), faR=[("x", -112)], hR=[("x", 10)], hd=[("y", -10), ("x", 5)])), None),
                      (34, add(base(), P(uaR=(-118, 42, 0), faR=[("x", -118)], hR=[("x", -15)], hd=[("y", -10), ("x", 5)])), None),
                      (40, add(base(), P(uaR=(-114, 40, 0), faR=[("x", -112)], hR=[("x", 10)], hd=[("y", -9), ("x", 4)])), None),
                      (60, base(), None)], "scratches the back of the head")
shot("idle_shift", [(0, add(base(), stand(0.0)), shift_loc(0)),
                    (18, add(base(), stand(-1.0)), shift_loc(-1.0)),
                    (60, add(base(), stand(-1.0), P(hd=[("z", -6)])), shift_loc(-1.0)),
                    (80, add(base(), stand(0.0)), shift_loc(0))], "shifts weight to the other foot and back")
shot("idle_sigh", [(0, base(), None),
                   (24, add(base(), P(ch=[("x", -6)], clL=[("y", -6)], clR=[("y", 6)], hd=[("x", -8)])), (0, 0, 0.008)),
                   (46, add(base(), P(ch=[("x", 8)], clL=[("y", 5)], clR=[("y", -5)], hd=[("x", 10)], uaL=(3, 2, 0), uaR=(3, -2, 0))), (0, 0, -0.01)),
                   (70, base(), None)], "a deep breath and a sigh")
shot("idle_rub_hands", [(0, base(), None),
                        (14, add(base(), P(uaL=(-40, 0, -8), faL=[("x", -85)], uaR=(-40, 0, 8), faR=[("x", -85)], hL=[("z", -40)], hR=[("z", 40)])), None)]
     + [(20 + i * 7, add(base(), P(uaL=(-40, 0, -8 + (3 if i % 2 else -3)), faL=[("x", -85)], uaR=(-40, 0, 8 + (3 if i % 2 else -3)), faR=[("x", -85)],
                                        hL=[("z", -40)], hR=[("z", 40)], hd=[("x", 6)])), None) for i in range(6)]
     + [(80, base(), None)], "rubs the hands together against the cold")


# ------------------------------------------------------------------ turning on the spot (the body follows in folk.gd)
shot("turn_l", [(0, base(), None),
                (6, add(base(), P(hd=[("z", 18)], ch=[("z", 8)], thL=[("x", -12), ("z", 20)], shL=[("x", 22)])), (0.01, 0, 0.01)),
                (12, add(base(), P(hd=[("z", 8)], ch=[("z", 4)], thR=[("x", -10), ("z", 12)], shR=[("x", 18)])), (0, 0, 0.008)),
                (20, base(), None)], "a step round to the left")
mirror_clip("turn_l", "turn_r", "a step round to the right")


# ------------------------------------------------------------------ greetings and gestures
shot("greet_nod", [(0, base(), None), (7, add(base(), P(hd=[("x", -6)])), None), (14, add(base(), P(hd=[("x", 18)], nk=[("x", 5)])), None),
                   (24, add(base(), P(hd=[("x", 2)])), None), (34, base(), None)], "a nod")
shot("greet_bow", [(0, base(), None), (8, add(base(), P(hd=[("x", -4)], uaR=(-40, 10, 0), faR=[("x", -90)])), None),
                   (20, add(base(), P(hp=[("x", 22)], ch=[("x", 18)], hd=[("x", 18)], uaR=(-60, 0, 0), faR=[("x", -105)], hR=[("z", 20)],
                                      uaL=(20, 0, 0), faL=[("x", -40)], thL=[("x", -22)], thR=[("x", -22)])), (0, 0.05, -0.02)),
                   (38, add(base(), P(hp=[("x", 24)], ch=[("x", 20)], hd=[("x", 20)], uaR=(-60, 0, 0), faR=[("x", -105)], hR=[("z", 20)],
                                      uaL=(22, 0, 0), faL=[("x", -40)], thL=[("x", -24)], thR=[("x", -24)])), (0, 0.055, -0.022)),
                   (54, add(base(), P(ch=[("x", -2)])), None), (64, base(), None)], "a bow, hand to the chest")
shot("greet_curtsy", [(0, base(), None),
                      (14, add(base(), P(thR=[("x", 20), ("z", -8)], shR=[("x", 30)], thL=[("x", -18)], shL=[("x", 34)], ch=[("x", 8)], hd=[("x", 12)],
                                         uaL=(-12, -22, 0), uaR=(-12, 22, 0), faL=[("x", -20)], faR=[("x", -20)])), (0, 0.02, -0.09)),
                      (30, add(base(), P(thR=[("x", 22), ("z", -8)], shR=[("x", 34)], thL=[("x", -20)], shL=[("x", 38)], ch=[("x", 10)], hd=[("x", 14)],
                                         uaL=(-12, -24, 0), uaR=(-12, 24, 0), faL=[("x", -20)], faR=[("x", -20)])), (0, 0.02, -0.1)),
                      (46, base(), None)], "a curtsy, skirt held out")
shot("greet_wave_small", [(0, base(), None),
                          (8, add(base(), P(uaR=(-40, 30, 0), faR=[("x", -110)], hd=[("x", -3)])), None),
                          (14, add(base(), P(uaR=(-42, 32, 0), faR=[("x", -110), ("z", 20)], hR=[("y", 10)])), None),
                          (20, add(base(), P(uaR=(-42, 32, 0), faR=[("x", -110), ("z", -15)], hR=[("y", -10)])), None),
                          (26, add(base(), P(uaR=(-42, 32, 0), faR=[("x", -110), ("z", 20)], hR=[("y", 10)])), None),
                          (32, add(base(), P(uaR=(-40, 30, 0), faR=[("x", -108)])), None), (44, base(), None)], "a small wave from the elbow")
shot("gesture_shrug", [(0, base(), None),
                       (10, add(base(), P(clL=[("y", -14)], clR=[("y", 14)], uaL=(-20, -28, 0), uaR=(-20, 28, 0), faL=[("x", -70), ("z", 30)], faR=[("x", -70), ("z", -30)],
                                          hd=[("y", 10)], fgL=[("x", 20)], fgR=[("x", 20)])), (0, 0, 0.01)),
                       (22, add(base(), P(clL=[("y", -12)], clR=[("y", 12)], uaL=(-22, -30, 0), uaR=(-22, 30, 0), faL=[("x", -72), ("z", 30)], faR=[("x", -72), ("z", -30)],
                                          hd=[("y", 12)], fgL=[("x", 20)], fgR=[("x", 20)])), (0, 0, 0.01)),
                       (38, base(), None)], "a shrug, palms up")
shot("gesture_point", [(0, base(), None), (8, add(base(), P(uaR=(-60, 10, 0), faR=[("x", -60)], ch=[("z", -6)])), None),
                       (14, add(base(), P(uaR=(-92, 18, 0), faR=[("x", -5)], fgR=[("x", 0)], ch=[("z", -10)], hd=[("z", -14)])), None),
                       (40, add(base(), P(uaR=(-90, 18, 0), faR=[("x", -8)], fgR=[("x", 0)], ch=[("z", -10)], hd=[("z", -16)])), None),
                       (56, base(), None)], "points off to the right: that way")
shot("gesture_beckon", [(0, base(), None), (10, add(base(), P(uaR=(-55, 14, 0), faR=[("x", -60)], fgR=[("x", 10)])), None),
                        (16, add(base(), P(uaR=(-55, 14, 0), faR=[("x", -100)], fgR=[("x", 70)])), None),
                        (22, add(base(), P(uaR=(-55, 14, 0), faR=[("x", -62)], fgR=[("x", 10)])), None),
                        (28, add(base(), P(uaR=(-55, 14, 0), faR=[("x", -102)], fgR=[("x", 70)], hd=[("x", 6)])), None),
                        (44, base(), None)], "come here")


# ------------------------------------------------------------------ talking (loops while chatting, one-shots between)
def talk_loop(t, hand_r=1.0, hand_l=0.0, nod=4, lean=0.0, ph=0.0):
    w = t * TAU + ph
    return add(base(), P(hd=[("x", nod * S(w * 2)), ("z", 6 * S(w))], ch=[("z", 3 * S(w)), ("x", lean)],
                         uaR=(-25 * hand_r - 10 * hand_r * S(w * 2), 0, 0), faR=[("x", -10 - 55 * hand_r - 15 * hand_r * S(w * 3))], hR=[("z", 20 * hand_r * S(w * 2))],
                         uaL=(-25 * hand_l - 8 * hand_l * S(w * 2 + 1), 0, 0), faL=[("x", -10 - 55 * hand_l - 15 * hand_l * S(w * 3 + 2))], hL=[("z", -20 * hand_l * S(w * 2 + 1))]),
               stand(0.4 * S(w * 0.5))), shift_loc(0.4 * S(w * 0.5))


cyc("talk_b", 4.0, 16, lambda t: talk_loop(t, 0.3, 1.0, 3), "talking with the left hand", tags=["talk"])
cyc("talk_c", 3.6, 16, lambda t: talk_loop(t, 0.8, 0.8, 5, 3), "talking with both hands", tags=["talk"])
cyc("talk_listen", 4.0, 12, lambda t: (add(base(), P(hd=[("x", 4 + 8 * max(0, S(t * TAU * 2))), ("y", 6)], uaL=(-28, 12, -10), faL=[("x", -100)], uaR=(-30, -12, 10), faR=[("x", -98)],
                                                     hL=[("z", -30)], hR=[("z", 30)]), stand(0.6), breathe(t, 1.2)), shift_loc(0.6)),
    "listening, arms crossed, nodding along", tags=["talk"])
cyc("talk_argue", 2.4, 12, lambda t: (add(base(), P(ch=[("x", 8)], hd=[("x", -4 + 6 * S(t * TAU * 2))],
                                                    uaR=(-60 - 25 * max(0, S(t * TAU * 2)), 10, 0), faR=[("x", -60 + 20 * S(t * TAU * 2))], fgR=[("x", 0)],
                                                    uaL=(-5, 0, 0), faL=[("x", -60)], hL=[("z", -15)]), stand(-0.5)), shift_loc(-0.5, 0.01)),
    "arguing: leaning in, jabbing a finger", tags=["talk"])
cyc("talk_whisper", 4.0, 8, lambda t: (add(base(), P(ch=[("x", 12), ("z", 10)], sp=[("x", 4)], hd=[("x", 8), ("z", 12)],
                                                     uaR=(-80, 30, 0), faR=[("x", -130)], fgR=[("x", 10)], hR=[("z", 10 * S(t * TAU))])), (0, 0, -0.01)),
    "leaning close, a hand by the mouth", tags=["talk"])
shot("talk_explain", [(0, base(), None),
                      (12, add(base(), P(uaL=(-40, -12, 0), faL=[("x", -60), ("z", 25)], uaR=(-40, 12, 0), faR=[("x", -60), ("z", -25)], fgL=[("x", 15)], fgR=[("x", 15)])), None),
                      (24, add(base(), P(uaL=(-42, -28, 0), faL=[("x", -55), ("z", 35)], uaR=(-42, 28, 0), faR=[("x", -55), ("z", -35)], fgL=[("x", 15)], fgR=[("x", 15)], hd=[("x", 6)])), None),
                      (38, add(base(), P(uaL=(-38, -8, 0), faL=[("x", -70), ("z", 20)], uaR=(-38, 8, 0), faR=[("x", -70), ("z", -20)], hd=[("x", -4)])), None),
                      (52, add(base(), P(uaL=(-44, -30, 0), faL=[("x", -55), ("z", 35)], uaR=(-44, 30, 0), faR=[("x", -55), ("z", -35)], hd=[("x", 6)])), None),
                      (72, base(), None)], "explaining with both open hands")
shot("talk_laugh", [(0, base(), None),
                    (8, add(base(), P(hd=[("x", -16)], ch=[("x", -8)], clL=[("y", -6)], clR=[("y", 6)])), (0, 0, 0.01)),
                    (14, add(base(), P(hd=[("x", -10)], ch=[("x", -4)])), None),
                    (20, add(base(), P(hd=[("x", -16)], ch=[("x", -8)], clL=[("y", -6)], clR=[("y", 6)])), (0, 0, 0.01)),
                    (30, add(base(), P(hd=[("x", 10)], ch=[("x", 14)], uaR=(-30, 0, 0), faR=[("x", -95)], hR=[("z", 20)])), (0, 0, -0.015)),
                    (40, add(base(), P(hd=[("x", 6)], ch=[("x", 10)], uaR=(-30, 0, 0), faR=[("x", -95)], hR=[("z", 20)])), (0, 0, -0.01)),
                    (60, base(), None)], "a laugh: head back, then doubled over, a hand on the belly")


# ------------------------------------------------------------------ work loops (each with its tool, see folk_anims.json "props")
def work(name, period_f, keys, note, prop=None, prop2=None):
    """a work loop from frame keys; the first pose is repeated at the end so it wraps"""
    fr = [(f, p, l) for f, p, l in keys] + [(period_f, keys[0][1], keys[0][2])]
    shot(name, fr, note, loop=True, prop=prop, prop2=prop2, tags=["work"])


SMITH_L = P(uaL=(-38, 0, 0), faL=[("x", -48)], hL=[("x", -10)])   # the left hand holds the work on the anvil with tongs
work("work_smith", 42, [
    (0, add(base(), SMITH_L, GRIP_R, P(uaR=(-58, 6, 0), faR=[("x", -52)], ch=[("x", 12)], hd=[("x", 14)], thL=[("x", -8)], shL=[("x", 10)])), (0, 0.01, -0.02)),
    (10, add(base(), SMITH_L, GRIP_R, P(uaR=(-104, 14, 0), faR=[("x", -48)], ch=[("x", 6), ("z", -5)], hd=[("x", 12)], thL=[("x", -8)], shL=[("x", 10)])), (0, 0.005, -0.01)),
    (18, add(base(), SMITH_L, GRIP_R, P(uaR=(-140, 18, 0), faR=[("x", -40)], hR=[("x", 20)], ch=[("x", 0), ("z", -9)], hd=[("x", 10)])), (0, 0, 0.0)),
    (22, add(base(), SMITH_L, GRIP_R, P(uaR=(-142, 18, 0), faR=[("x", -42)], hR=[("x", 25)], ch=[("x", -1), ("z", -9)], hd=[("x", 10)])), (0, 0, 0.002)),
    (27, add(base(), SMITH_L, GRIP_R, P(uaR=(-62, 8, 0), faR=[("x", -40)], hR=[("x", -10)], ch=[("x", 14), ("z", -2)], hd=[("x", 15)], thL=[("x", -10)], shL=[("x", 14)])), (0, 0.015, -0.03)),
    (31, add(base(), SMITH_L, GRIP_R, P(uaR=(-70, 8, 0), faR=[("x", -50)], hR=[("x", 5)], ch=[("x", 12)], hd=[("x", 14)], thL=[("x", -8)], shL=[("x", 11)])), (0, 0.012, -0.024)),
], "a smith at the anvil: wind-up, a heavy blow, the rebound", prop="hammer", prop2="tongs")
work("work_knead", 44, [
    (0, add(base(), P(uaL=(-55, 0, -5), faL=[("x", -62)], hL=[("x", -40)], uaR=(-55, 0, 5), faR=[("x", -62)], hR=[("x", -40)], ch=[("x", 18)], hd=[("x", 20)], thL=[("x", -4)])), (0, 0.02, -0.01)),
    (14, add(base(), P(uaL=(-70, 0, -5), faL=[("x", -30)], hL=[("x", -55)], uaR=(-70, 0, 5), faR=[("x", -30)], hR=[("x", -55)], ch=[("x", 26)], hd=[("x", 18)], thL=[("x", -6)])), (0, 0.035, -0.025)),
    (22, add(base(), P(uaL=(-72, 0, -5), faL=[("x", -28)], hL=[("x", -55)], uaR=(-72, 0, 5), faR=[("x", -28)], hR=[("x", -55)], ch=[("x", 27)], hd=[("x", 18)], thL=[("x", -6)])), (0, 0.036, -0.026)),
    (34, add(base(), P(uaL=(-50, 0, -5), faL=[("x", -75)], hL=[("x", -20)], uaR=(-50, 0, 5), faR=[("x", -75)], hR=[("x", -20)], ch=[("x", 15), ("z", 4)], hd=[("x", 20)])), (0, 0.015, -0.008)),
], "a baker kneading dough: lean in with the heels of the hands, roll it back")
work("work_count", 60, [
    (0, add(base(), P(uaL=(-40, 0, -5), faL=[("x", -82)], hL=[("x", -10)], uaR=(-36, 0, 0), faR=[("x", -78)], ch=[("x", 10)], hd=[("x", 24)]), GRIP_L), None),
    (8, add(base(), P(uaL=(-40, 0, -5), faL=[("x", -82)], uaR=(-42, 4, -6), faR=[("x", -88)], hR=[("x", -20)], fgR=[("x", 40)], ch=[("x", 10)], hd=[("x", 24)]), GRIP_L), None),
    (14, add(base(), P(uaL=(-40, 0, -5), faL=[("x", -82)], uaR=(-30, 8, 8), faR=[("x", -70)], hR=[("x", 10)], ch=[("x", 10)], hd=[("x", 22), ("z", -5)]), GRIP_L), None),
    (26, add(base(), P(uaL=(-40, 0, -5), faL=[("x", -82)], uaR=(-42, 4, -6), faR=[("x", -88)], hR=[("x", -20)], fgR=[("x", 40)], ch=[("x", 10)], hd=[("x", 24)]), GRIP_L), None),
    (32, add(base(), P(uaL=(-40, 0, -5), faL=[("x", -82)], uaR=(-30, 8, 8), faR=[("x", -70)], hR=[("x", 10)], ch=[("x", 10)], hd=[("x", 22), ("z", -5)]), GRIP_L), None),
    (46, add(base(), P(uaL=(-40, 0, -5), faL=[("x", -84)], uaR=(-36, 0, 0), faR=[("x", -78)], ch=[("x", 8)], hd=[("x", 18), ("z", 8)]), GRIP_L), None),
], "a merchant counting coins out of a purse", prop2="purse")
work("work_write", 72, [
    (0, add(base(), P(uaL=(-42, 0, -6), faL=[("x", -86)], hL=[("x", 10)], uaR=(-46, 6, 4), faR=[("x", -84)], hR=[("x", -15)], ch=[("x", 14)], hd=[("x", 26)]), GRIP_R), None),
    (12, add(base(), P(uaL=(-42, 0, -6), faL=[("x", -86)], hL=[("x", 10)], uaR=(-44, 4, -2), faR=[("x", -88)], hR=[("x", -5), ("z", 10)], ch=[("x", 14)], hd=[("x", 26), ("z", 3)]), GRIP_R), None),
    (24, add(base(), P(uaL=(-42, 0, -6), faL=[("x", -86)], hL=[("x", 10)], uaR=(-46, 8, 6), faR=[("x", -82)], hR=[("x", -20), ("z", -8)], ch=[("x", 14)], hd=[("x", 26)]), GRIP_R), None),
    (36, add(base(), P(uaL=(-42, 0, -6), faL=[("x", -86)], hL=[("x", 10)], uaR=(-44, 4, -2), faR=[("x", -88)], hR=[("x", -5), ("z", 10)], ch=[("x", 14)], hd=[("x", 26), ("z", 3)]), GRIP_R), None),
    (54, add(base(), P(uaL=(-42, 0, -6), faL=[("x", -86)], hL=[("x", 10)], uaR=(-40, 10, 6), faR=[("x", -80)], hR=[("x", -10)], ch=[("x", 10)], hd=[("x", 14), ("z", -6)]), GRIP_R), None),
], "writing in a ledger held in the left hand", prop="quill", prop2="ledger")


def broom(f, side):
    """the broom's sweep: both hands on the shaft, swinging across the body"""
    return add(base(), GRIP_L, GRIP_R, P(uaL=(-45 + 8 * side, -6, 0), faL=[("x", -55)], uaR=(-20 - 8 * side, 6, 0), faR=[("x", -40)],
                                         ch=[("x", 14), ("z", 14 * side)], hd=[("x", 18), ("z", 6 * side)], hp=[("z", 4 * side)]))


work("work_sweep", 48, [(0, broom(0, -1.0), shift_loc(-0.5, 0.01)), (10, broom(0, -0.4), shift_loc(-0.2, 0.012)),
                        (24, broom(0, 1.0), shift_loc(0.5, 0.01)), (34, broom(0, 0.4), shift_loc(0.2, 0.012))],
     "sweeping: the broom pushed across the ground, weight following", prop="broom")


def scrub(u):
    s = S(u * TAU)
    return add(base(), GRIP_R, P(thL=[("x", -60)], shL=[("x", 100)], thR=[("x", -30)], shR=[("x", 100)], ftR=[("x", 30)], sp=[("x", 15)], ch=[("x", 30)], hd=[("x", 15)],
                                 uaR=(-60 - 12 * s, 8, 6 * s), faR=[("x", -30 + 10 * s)], uaL=(-40, 0, 0), faL=[("x", -30)], hL=[("x", -40)]))


cyc("work_scrub", 1.6, 8, lambda t: (scrub(t), (0, 0.06, -0.42)), "kneeling, scrubbing with a brush in big circles", prop="brush", tags=["work"])
work("work_chop", 50, [
    (0, add(base(), GRIP_L, GRIP_R, P(uaL=(-60, 0, 0), faL=[("x", -30)], uaR=(-60, 0, 0), faR=[("x", -30)], ch=[("x", 20)], hd=[("x", 12)], thL=[("x", -10)], shL=[("x", 12)], shR=[("x", 6)])), (0, 0.02, -0.03)),
    (18, add(base(), GRIP_L, GRIP_R, P(uaL=(-170, 10, 0), faL=[("x", -40)], uaR=(-170, -10, 0), faR=[("x", -40)], ch=[("x", -10)], sp=[("x", -4)], hd=[("x", -6)])), (0, -0.01, 0.01)),
    (23, add(base(), GRIP_L, GRIP_R, P(uaL=(-174, 10, 0), faL=[("x", -45)], uaR=(-174, -10, 0), faR=[("x", -45)], ch=[("x", -12)], sp=[("x", -5)], hd=[("x", -6)])), (0, -0.012, 0.012)),
    (28, add(base(), GRIP_L, GRIP_R, P(uaL=(-55, 0, 0), faL=[("x", -15)], uaR=(-55, 0, 0), faR=[("x", -15)], ch=[("x", 28)], hd=[("x", 14)], thL=[("x", -14)], shL=[("x", 20)], shR=[("x", 12)])), (0, 0.03, -0.06)),
    (36, add(base(), GRIP_L, GRIP_R, P(uaL=(-62, 0, 0), faL=[("x", -25)], uaR=(-62, 0, 0), faR=[("x", -25)], ch=[("x", 24)], hd=[("x", 13)], thL=[("x", -12)], shL=[("x", 16)], shR=[("x", 9)])), (0, 0.025, -0.045)),
], "chopping wood: the axe overhead with both hands, a full-body blow", prop="axe")
work("work_dig", 56, [
    (0, add(base(), GRIP_L, GRIP_R, P(uaL=(-50, 0, 0), faL=[("x", -40)], uaR=(-20, 0, 0), faR=[("x", -60)], ch=[("x", 20), ("z", 8)], hd=[("x", 15)], thR=[("x", -25)], shR=[("x", 30)])), (0, 0.02, -0.03)),
    (12, add(base(), GRIP_L, GRIP_R, P(uaL=(-60, 0, 0), faL=[("x", -30)], uaR=(-30, 0, 0), faR=[("x", -50)], ch=[("x", 30), ("z", 8)], hd=[("x", 18)], thR=[("x", -45)], shR=[("x", 40)], thL=[("x", -10)], shL=[("x", 20)])), (0, 0.04, -0.07)),
    (26, add(base(), GRIP_L, GRIP_R, P(uaL=(-70, 0, 0), faL=[("x", -60)], uaR=(-10, 0, 0), faR=[("x", -100)], ch=[("x", 6), ("z", -14)], hd=[("x", 6), ("z", -10)])), (0, 0.0, 0.0)),
    (36, add(base(), GRIP_L, GRIP_R, P(uaL=(-75, 0, 0), faL=[("x", -60)], uaR=(-12, 0, 0), faR=[("x", -98)], ch=[("x", 4), ("z", -24)], hd=[("x", 6), ("z", -18)])), (0, 0, 0.005)),
    (46, add(base(), GRIP_L, GRIP_R, P(uaL=(-55, 0, 0), faL=[("x", -45)], uaR=(-18, 0, 0), faR=[("x", -70)], ch=[("x", 15), ("z", 4)], hd=[("x", 12)], thR=[("x", -20)], shR=[("x", 24)])), (0, 0.015, -0.02)),
], "digging: drive the spade in with a foot, lift, throw the earth aside", prop="shovel")
work("work_saw", 36, [
    (0, add(base(), GRIP_R, P(uaR=(-40, 10, 0), faR=[("x", -90)], uaL=(-50, -10, 0), faL=[("x", -40)], hL=[("x", -50)], ch=[("x", 24), ("z", -6)], hd=[("x", 24)], thL=[("x", -14)], shL=[("x", 14)])), (0, 0.02, -0.03)),
    (18, add(base(), GRIP_R, P(uaR=(-72, 10, 0), faR=[("x", -25)], uaL=(-50, -10, 0), faL=[("x", -40)], hL=[("x", -50)], ch=[("x", 30), ("z", -3)], hd=[("x", 24)], thL=[("x", -16)], shL=[("x", 18)])), (0, 0.03, -0.04)),
], "sawing a plank, the left hand holding it down", prop="saw")
cyc("work_stir", 2.2, 8, lambda t: (add(base(), GRIP_R, P(uaR=(-50 - 6 * C(t * TAU), 10 + 8 * S(t * TAU), 0), faR=[("x", -70 + 10 * S(t * TAU))], hR=[("x", -10)],
                                                          uaL=(-5, 0, 0), faL=[("x", -40)], ch=[("x", 14), ("z", 4 * S(t * TAU))], hd=[("x", 22)]), stand(0.3)), shift_loc(0.3)),
    "stirring a pot with a ladle", prop="ladle", tags=["work"])
work("work_pour", 80, [
    (0, add(base(), GRIP_R, P(uaR=(-40, 0, 0), faR=[("x", -80)], uaL=(-40, 0, 0), faL=[("x", -80)], hL=[("x", -10)], ch=[("x", 8)], hd=[("x", 16)])), None),
    (20, add(base(), GRIP_R, P(uaR=(-55, 6, 0), faR=[("x", -70)], hR=[("y", -40)], uaL=(-40, 0, 0), faL=[("x", -80)], ch=[("x", 10)], hd=[("x", 20)])), None),
    (44, add(base(), GRIP_R, P(uaR=(-56, 6, 0), faR=[("x", -72)], hR=[("y", -60)], uaL=(-40, 0, 0), faL=[("x", -80)], ch=[("x", 10)], hd=[("x", 22)])), None),
    (60, add(base(), GRIP_R, P(uaR=(-40, 0, 0), faR=[("x", -80)], uaL=(-40, 0, 0), faL=[("x", -80)], ch=[("x", 8)], hd=[("x", 14)])), None),
], "pouring from a jug into a cup held in the left hand", prop="jug")
cyc("work_wipe", 2.4, 8, lambda t: (add(base(), P(uaR=(-52 - 6 * S(t * TAU), 4, 14 * C(t * TAU)), faR=[("x", -45)], hR=[("x", -50)],
                                                  uaL=(-30, 0, 0), faL=[("x", -60)], hL=[("x", -40)], ch=[("x", 22), ("z", 6 * C(t * TAU))], hd=[("x", 24)]), stand(0.5 * C(t * TAU))),
                                    shift_loc(0.5 * C(t * TAU), 0.01)), "wiping a counter with a rag", prop="rag", tags=["work"])
cyc("work_mend", 3.0, 8, lambda t: (add(base(), GRIP_R, P(uaL=(-45, 0, -6), faL=[("x", -70)], hL=[("x", -20)], uaR=(-48 + 10 * S(t * TAU), 10, 4), faR=[("x", -75 - 25 * max(0, S(t * TAU)))],
                                                          hR=[("x", -20 * S(t * TAU))], ch=[("x", 16)], hd=[("x", 26)]), stand(0.3)), shift_loc(0.3)),
    "mending a net: the needle drawn through and pulled tight", prop="needle", prop2="net", tags=["work"])
cyc("work_sew", 2.6, 8, lambda t: (add(base(), GRIP_R, P(uaL=(-40, 0, -6), faL=[("x", -90)], hL=[("x", 10)], uaR=(-40 + 14 * max(0, S(t * TAU)), 12 + 10 * max(0, S(t * TAU)), 0),
                                                         faR=[("x", -95 + 20 * max(0, S(t * TAU)))], hR=[("x", 10 * S(t * TAU))], ch=[("x", 12)], hd=[("x", 28)])), None),
    "sewing: the needle drawn up and out, again and again", prop="needle", prop2="cloth", tags=["work"])
work("work_lift", 80, [
    (0, add(base(), P(thL=[("x", -55)], shL=[("x", 95)], thR=[("x", -55)], shR=[("x", 95)], ftL=[("x", 25)], ftR=[("x", 25)], ch=[("x", 30)], hd=[("x", 0)],
                      uaL=(-60, -10, 0), faL=[("x", -40)], uaR=(-60, 10, 0), faR=[("x", -40)]), GRIP_L, GRIP_R), (0, 0.06, -0.3)),
    (24, add(base(), P(thL=[("x", -20)], shL=[("x", 30)], thR=[("x", -20)], shR=[("x", 30)], ch=[("x", 10)], uaL=(-45, -8, 0), faL=[("x", -80)], uaR=(-45, 8, 0), faR=[("x", -80)]), GRIP_L, GRIP_R), (0, 0.01, -0.06)),
    (40, add(base(), P(ch=[("x", -4)], hd=[("x", -4)], uaL=(-40, -8, 0), faL=[("x", -95)], uaR=(-40, 8, 0), faR=[("x", -95)]), GRIP_L, GRIP_R), (0, 0, 0.0)),
    (56, add(base(), P(thL=[("x", -20)], shL=[("x", 30)], thR=[("x", -20)], shR=[("x", 30)], ch=[("x", 12)], uaL=(-45, -8, 0), faL=[("x", -80)], uaR=(-45, 8, 0), faR=[("x", -80)]), GRIP_L, GRIP_R), (0, 0.01, -0.07)),
], "lifting a sack from the ground with the legs, and setting it down again", prop="sack")
work("work_stack", 72, [
    (0, add(base(), P(uaL=(-40, -8, 0), faL=[("x", -95)], uaR=(-40, 8, 0), faR=[("x", -95)], hL=[("z", -25)], hR=[("z", 25)], ch=[("x", -4)]), GRIP_L, GRIP_R), None),
    (20, add(base(), P(uaL=(-110, -8, 0), faL=[("x", -60)], uaR=(-110, 8, 0), faR=[("x", -60)], ch=[("x", -8)], hd=[("x", -10)]), GRIP_L, GRIP_R), (0, -0.01, 0.01)),
    (30, add(base(), P(uaL=(-125, -8, 0), faL=[("x", -40)], uaR=(-125, 8, 0), faR=[("x", -40)], ch=[("x", -10)], hd=[("x", -12)], ftL=[("x", 15)], ftR=[("x", 15)])), (0, -0.01, 0.03)),
    (46, add(base(), P(uaL=(-30, 0, 0), faL=[("x", -40)], uaR=(-30, 0, 0), faR=[("x", -40)], ch=[("x", 4)], hd=[("x", 4)])), None),
    (60, add(base(), P(thL=[("x", -40)], shL=[("x", 70)], thR=[("x", -40)], shR=[("x", 70)], ch=[("x", 26)], uaL=(-60, -10, 0), faL=[("x", -45)], uaR=(-60, 10, 0), faR=[("x", -45)]), GRIP_L, GRIP_R), (0, 0.05, -0.2)),
], "lifting a crate up onto a stack", prop="crate")
cyc("work_pray", 6.0, 8, lambda t: (add(base(), P(uaL=(-38, -6, -10), faL=[("x", -112)], hL=[("z", -45)], uaR=(-38, 6, 10), faR=[("x", -112)], hR=[("z", 45)],
                                                  fgL=[("x", 0)], fgR=[("x", 0)], hd=[("x", 26 + 3 * S(t * TAU))], ch=[("x", 6)]), breathe(t, 1.6)), None),
    "praying, hands together, head bowed", tags=["work"])
cyc("work_read", 6.0, 8, lambda t: (add(base(), GRIP_L, P(uaL=(-38, 0, -8), faL=[("x", -100)], hL=[("x", 20)], uaR=(-30, 0, 4), faR=[("x", -85)],
                                                          hd=[("x", 24), ("z", -8 + 16 * t if t < 0.8 else 4.8 - 60 * (t - 0.8))], ch=[("x", 6)]), stand(0.4), breathe(t)), shift_loc(0.4)),
    "reading a book held in the left hand, eyes running down the page", prop2="book", tags=["work"])
cyc("work_lute", 1.2, 8, lambda t: (add(base(), GRIP_L, P(uaL=(-50, -20, 0), faL=[("x", -60), ("z", 20)], hL=[("y", 20)],
                                                          uaR=(-25, 6, 10 + 8 * S(t * TAU * 2)), faR=[("x", -95)], hR=[("x", 15 * S(t * TAU * 2))],
                                                          hd=[("x", 14), ("y", 8 * S(t * TAU))], ch=[("y", 3 * S(t * TAU))]), stand(0.4 * S(t * TAU))), shift_loc(0.4 * S(t * TAU))),
    "playing the lute, swaying to it", prop2="lute", tags=["work"])
work("work_crier", 90, [
    (0, add(base(), GRIP_R, P(uaR=(-60, 20, 0), faR=[("x", -60)])), None),
    (16, add(base(), GRIP_R, P(uaR=(-150, 20, 0), faR=[("x", -20)], hR=[("x", 20)], ch=[("x", -8)], hd=[("x", -14)], uaL=(-30, -20, 0), faL=[("x", -60)])), (0, 0, 0.01)),
    (40, add(base(), GRIP_R, P(uaR=(-150, 20, 0), faR=[("x", -20)], hR=[("x", -20)], ch=[("x", -8)], hd=[("x", -14)], uaL=(-32, -22, 0), faL=[("x", -60)])), (0, 0, 0.01)),
    (48, add(base(), GRIP_R, P(uaR=(-150, 20, 0), faR=[("x", -20)], hR=[("x", 20)], ch=[("x", -8)], hd=[("x", -12)], uaL=(-32, -22, 0), faL=[("x", -60)])), (0, 0, 0.01)),
    (64, add(base(), GRIP_R, P(uaR=(-60, 20, 0), faR=[("x", -60)], uaL=(-40, -30, 0), faL=[("x", -50), ("z", 30)], ch=[("x", 4)], hd=[("x", 4), ("z", 12)])), None),
], "a town crier ringing a hand bell and calling the news", prop="bell")
work("work_feed", 90, [
    (0, add(base(), GRIP_L, P(uaL=(-38, 0, -8), faL=[("x", -90)], uaR=(-38, 0, 0), faR=[("x", -95)], hR=[("x", -10)], fgR=[("x", 50)], ch=[("x", 10)], hd=[("x", 20)])), None),
    (16, add(base(), GRIP_L, P(uaL=(-38, 0, -8), faL=[("x", -90)], uaR=(-60, 20, 0), faR=[("x", -40)], hR=[("x", 20)], fgR=[("x", 0)], ch=[("x", 12), ("z", -8)], hd=[("x", 24), ("z", -12)])), None),
    (30, add(base(), GRIP_L, P(uaL=(-38, 0, -8), faL=[("x", -90)], uaR=(-55, 22, 0), faR=[("x", -30)], hR=[("x", 25)], fgR=[("x", 5)], ch=[("x", 12), ("z", -8)], hd=[("x", 26), ("z", -14)])), None),
    (52, add(base(), GRIP_L, P(uaL=(-38, 0, -8), faL=[("x", -90)], uaR=(-38, 0, 0), faR=[("x", -95)], fgR=[("x", 50)], ch=[("x", 10)], hd=[("x", 20), ("z", 8)])), None),
    (68, add(base(), GRIP_L, P(uaL=(-38, 0, -8), faL=[("x", -90)], uaR=(-50, -10, 0), faR=[("x", -50)], hR=[("x", 25)], fgR=[("x", 0)], ch=[("x", 12), ("z", 8)], hd=[("x", 26), ("z", 14)])), None),
], "an old woman scattering crumbs for the birds", prop2="basket")
work("work_lamp", 100, [
    (0, add(base(), GRIP_L, GRIP_R, P(uaR=(-30, 4, 0), faR=[("x", -60)], uaL=(-50, 0, 0), faL=[("x", -60)])), None),
    (24, add(base(), GRIP_L, GRIP_R, P(uaR=(-140, 10, 0), faR=[("x", -30)], uaL=(-120, 0, 0), faL=[("x", -40)], ch=[("x", -10)], hd=[("x", -26)])), (0, 0, 0.02)),
    (56, add(base(), GRIP_L, GRIP_R, P(uaR=(-145, 10, 0), faR=[("x", -26)], uaL=(-125, 0, 0), faL=[("x", -36)], ch=[("x", -11)], hd=[("x", -28)], ftL=[("x", 12)], ftR=[("x", 12)])), (0, 0, 0.03)),
    (76, add(base(), GRIP_L, GRIP_R, P(uaR=(-40, 4, 0), faR=[("x", -60)], uaL=(-55, 0, 0), faL=[("x", -60)], hd=[("x", -4)])), None),
], "a lamplighter reaching up with his pole", prop="lamp_pole")
work("work_gather", 84, [
    (0, add(base(), P(thL=[("x", -70)], shL=[("x", 120)], thR=[("x", -40)], shR=[("x", 110)], ftL=[("x", 20)], ftR=[("x", 40)], ch=[("x", 30)], hd=[("x", 15)],
                      uaR=(-60, 0, 0), faR=[("x", -20)], hR=[("x", -30)], uaL=(-30, 0, 0), faL=[("x", -60)]), GRIP_L), (0, 0.04, -0.4)),
    (14, add(base(), P(thL=[("x", -70)], shL=[("x", 120)], thR=[("x", -40)], shR=[("x", 110)], ftL=[("x", 20)], ftR=[("x", 40)], ch=[("x", 34), ("z", -10)], hd=[("x", 20), ("z", -8)],
                       uaR=(-50, 14, 0), faR=[("x", -10)], hR=[("x", -40)], fgR=[("x", 60)], uaL=(-30, 0, 0), faL=[("x", -60)]), GRIP_L), (0, 0.04, -0.41)),
    (30, add(base(), P(thL=[("x", -70)], shL=[("x", 120)], thR=[("x", -40)], shR=[("x", 110)], ftL=[("x", 20)], ftR=[("x", 40)], ch=[("x", 28)], hd=[("x", 18)],
                       uaR=(-45, -10, 0), faR=[("x", -70)], hR=[("x", -10)], fgR=[("x", 0)], uaL=(-30, 0, 0), faL=[("x", -60)]), GRIP_L), (0, 0.04, -0.4)),
    (50, add(base(), P(thL=[("x", -70)], shL=[("x", 120)], thR=[("x", -40)], shR=[("x", 110)], ftL=[("x", 20)], ftR=[("x", 40)], ch=[("x", 34), ("z", 10)], hd=[("x", 20), ("z", 10)],
                       uaR=(-55, -4, 0), faR=[("x", -12)], hR=[("x", -40)], fgR=[("x", 60)], uaL=(-30, 0, 0), faL=[("x", -60)]), GRIP_L), (0, 0.04, -0.41)),
], "crouched, gathering herbs into a basket", prop2="basket")
cyc("work_hammer_light", 0.9, 6, lambda t: (add(base(), GRIP_R, P(uaR=(-55 - 30 * max(0, S(t * TAU)), 6, 0), faR=[("x", -70 + 20 * max(0, S(t * TAU)))], hR=[("x", 15 * S(t * TAU))],
                                                                 uaL=(-42, 0, 0), faL=[("x", -60)], hL=[("x", -30)], ch=[("x", 16)], hd=[("x", 26)])), None),
    "small quick hammer taps at a bench (cobbler, cooper, mason)", prop="mallet", tags=["work"])
work("work_tend", 120, [
    (0, add(base(), P(uaL=(-40, 0, 0), faL=[("x", -50)], hL=[("x", -30)], uaR=(-40, 0, 0), faR=[("x", -50)], hR=[("x", -30)], ch=[("x", 22)], hd=[("x", 26)])), (0, 0.02, -0.02)),
    (30, add(base(), P(uaL=(-48, 0, -6), faL=[("x", -40)], hL=[("x", -40)], uaR=(-36, 4, 6), faR=[("x", -60)], hR=[("x", -10)], ch=[("x", 24), ("z", -6)], hd=[("x", 28), ("z", -8)])), (0, 0.025, -0.025)),
    (60, add(base(), P(uaL=(-30, 0, 0), faL=[("x", -70)], uaR=(-46, 0, 0), faR=[("x", -40)], hR=[("x", -40)], ch=[("x", 18), ("z", 6)], hd=[("x", 22), ("z", 8)])), (0, 0.015, -0.015)),
    (90, add(base(), P(uaL=(-44, 0, -4), faL=[("x", -46)], hL=[("x", -34)], uaR=(-42, 0, 4), faR=[("x", -48)], hR=[("x", -32)], ch=[("x", 24)], hd=[("x", 28)])), (0, 0.022, -0.022)),
], "busy at a stall or bench with both hands (generic trade work)")


# ------------------------------------------------------------------ guards
SPEAR_UP = add(GRIP_R, P(uaR=(-12, 8, 0), faR=[("x", -58)]))   # the spear grounded upright beside the right foot
cyc("guard_stand", 5.0, 8, lambda t: (add(base(), SPEAR_UP, P(uaL=(5, 0, 0), faL=[("x", -20)], ch=[("x", -3)], hd=[("x", -2), ("z", 4 * S(t * TAU))]),
                                          stand(0.3), breathe(t, 1.2)), shift_loc(0.3)), "standing guard, spear grounded, chest out", tags=["guard"])
shot("guard_scan", [(0, add(base(), SPEAR_UP), None),
                    (24, add(base(), SPEAR_UP, P(hd=[("z", 55)], nk=[("z", 15)], ch=[("z", 12)])), None),
                    (60, add(base(), SPEAR_UP, P(hd=[("z", 58), ("x", -4)], nk=[("z", 16)], ch=[("z", 12)])), None),
                    (96, add(base(), SPEAR_UP, P(hd=[("z", -55)], nk=[("z", -15)], ch=[("z", -12)])), None),
                    (130, add(base(), SPEAR_UP, P(hd=[("z", -58), ("x", -4)], nk=[("z", -16)], ch=[("z", -12)])), None),
                    (160, add(base(), SPEAR_UP), None)], "scans the street, left then right")
shot("guard_salute", [(0, add(base(), SPEAR_UP), None),
                      (8, add(base(), SPEAR_UP, P(uaL=(-60, -20, 0), faL=[("x", -60)], ch=[("x", -4)])), (0, 0, 0.01)),
                      (14, add(base(), SPEAR_UP, P(uaL=(-50, -8, -10), faL=[("x", -128)], hL=[("z", -30)], fgL=[("x", 0)], ch=[("x", -6)], hd=[("x", 6)])), (0, 0, 0.012)),
                      (34, add(base(), SPEAR_UP, P(uaL=(-50, -8, -10), faL=[("x", -130)], hL=[("z", -30)], fgL=[("x", 0)], ch=[("x", -6)], hd=[("x", 8)])), (0, 0, 0.012)),
                      (42, add(base(), SPEAR_UP, P(uaL=(-20, -6, 0), faL=[("x", -40)])), None),
                      (54, add(base(), SPEAR_UP), None)], "a salute, fist to the chest, a short bow of the head")
shot("guard_halt", [(0, add(base(), SPEAR_UP), None),
                    (10, add(base(), SPEAR_UP, P(uaL=(-80, -10, 0), faL=[("x", -40)], ch=[("x", 4)])), None),
                    (14, add(base(), SPEAR_UP, P(uaL=(-92, -10, 0), faL=[("x", -15)], hL=[("x", 60)], fgL=[("x", -5)], ch=[("x", 5)], hd=[("x", -4)])), None),
                    (44, add(base(), SPEAR_UP, P(uaL=(-90, -10, 0), faL=[("x", -16)], hL=[("x", 60)], fgL=[("x", -5)], ch=[("x", 5)], hd=[("x", -4)])), None),
                    (60, add(base(), SPEAR_UP), None)], "halt: the free hand up, palm out")
cyc("guard_lean", 6.0, 8, lambda t: (add(base(), GRIP_R, GRIP_L, P(uaR=(-30, 4, 0), faR=[("x", -80)], uaL=(-36, -4, -10), faL=[("x", -90)],
                                                                   ch=[("y", -6), ("x", 4)], hd=[("y", -6), ("x", 6 + 2 * S(t * TAU))]), stand(-1.0), breathe(t, 1.4)), shift_loc(-1.0, 0.01)),
    "leaning on the spear with both hands", tags=["guard"])
shot("guard_yawn", [(0, add(base(), SPEAR_UP), None),
                    (18, add(base(), SPEAR_UP, P(hd=[("x", -24)], ch=[("x", -8)], uaL=(-110, -10, 0), faL=[("x", -120)], fgL=[("x", 10)])), (0, 0, 0.01)),
                    (44, add(base(), SPEAR_UP, P(hd=[("x", -26)], ch=[("x", -9)], uaL=(-112, -10, 0), faL=[("x", -122)], fgL=[("x", 10)])), (0, 0, 0.012)),
                    (60, add(base(), SPEAR_UP, P(hd=[("x", 6), ("y", 4)])), None),
                    (74, add(base(), SPEAR_UP), None)], "a long yawn behind the hand")


# ------------------------------------------------------------------ sitting and leaning (only where a spot allows it)
cyc("sit_ground", 6.0, 6, lambda t: (add(base(), P(thL=[("x", -80), ("y", -10)], thR=[("x", -80), ("y", 10)], shL=[("x", 70)], shR=[("x", 70)], ftL=[("x", -10)], ftR=[("x", -10)],
                                                   uaL=(-30, 0, 0), faL=[("x", -60)], uaR=(-30, 0, 0), faR=[("x", -60)], ch=[("x", 8)], hd=[("x", 4 + 3 * S(t * TAU))]), breathe(t, 1.3)),
                                     (0, 0.1, -0.62)), "sitting on the ground, knees up, arms on them", tags=["rest"])
cyc("lean_wall", 6.0, 6, lambda t: (add(base(), P(ch=[("x", -6)], sp=[("x", -4)], thR=[("x", -20)], shR=[("x", 40)], ftR=[("x", -20)], uaL=(-28, 12, -10), faL=[("x", -100)],
                                                  uaR=(-30, -12, 10), faR=[("x", -98)], hL=[("z", -30)], hR=[("z", 30)], hd=[("x", -4), ("z", 6 * S(t * TAU))]), stand(0.8), breathe(t, 1.3)),
                                    (0.02, -0.06, -0.01)), "leaning back against a wall, one foot up against it", tags=["rest"])


# ------------------------------------------------------------------ children
cyc("kid_hop", 0.7, 6, lambda t: (add(base(), P(thL=[("x", -25 * max(0, C(t * TAU)))], thR=[("x", -25 * max(0, C(t * TAU)))], shL=[("x", 50 * max(0, C(t * TAU)))], shR=[("x", 50 * max(0, C(t * TAU)))],
                                                uaL=(-40 * max(0, -C(t * TAU)), -20, 0), uaR=(-40 * max(0, -C(t * TAU)), 20, 0), ch=[("x", 6 * C(t * TAU))])),
                                  (0, 0, 0.12 * max(0, -C(t * TAU)) - 0.06 * max(0, C(t * TAU)))), "hopping on the spot", tags=["kid"])
cyc("kid_spin", 1.4, 8, lambda t: (add(base(), P(uaL=(-10, -70, 0), uaR=(-10, 70, 0), faL=[("x", -10)], faR=[("x", -10)], rt=[("z", 360 * t)], hd=[("x", -10)], ch=[("x", -4)])),
                                   (0, 0, 0.02 * abs(S(t * TAU * 2)))), "spinning round, arms out", tags=["kid"])
walk_clip("kid_chase", 16 / FPS, 0.28, "a child running about", tags=("kid", "walk"), k=85, arm=36, lean=10, el=75, sway=5, sf=0.38, fly=0.05, fa=0.6, cap=0.06)
shot("kid_wave_big", [(0, base(), None),
                      (8, add(base(), P(uaR=(-160, 20, 0), faR=[("x", -10)], uaL=(-10, 0, 0), ch=[("y", -6)])), (0, 0, 0.04))]
     + [(14 + i * 6, add(base(), P(uaR=(-160, 20 + (25 if i % 2 else -25), 0), faR=[("x", -10)], ch=[("y", -6 + (4 if i % 2 else -4))], hd=[("x", -10)])), (0, 0, 0.04 if i % 2 else 0.0)) for i in range(6)]
     + [(56, base(), None)], "a big whole-arm wave, bouncing on the toes")
cyc("kid_crouch_play", 2.0, 8, lambda t: (add(base(), P(thL=[("x", -100)], shL=[("x", 140)], thR=[("x", -100)], shR=[("x", 140)], ftL=[("x", 30)], ftR=[("x", 30)], ch=[("x", 30)], hd=[("x", 10)],
                                                        uaR=(-50 - 15 * S(t * TAU), 0, 10 * C(t * TAU)), faR=[("x", -30)], hR=[("x", -30)], uaL=(-40, 0, 0), faL=[("x", -50)])), (0, 0.08, -0.48)),
    "crouched, playing with stones in the dirt", tags=["kid"])
shot("kid_tag", [(0, base(), None),
                 (6, add(base(), P(ch=[("x", 10)], uaR=(-30, 0, 0), faR=[("x", -30)])), (0, 0, -0.02)),
                 (12, add(base(), P(ch=[("x", 16), ("z", -8)], uaR=(-95, 10, 0), faR=[("x", -10)], fgR=[("x", 0)], thR=[("x", -30)], shR=[("x", 20)])), (0, -0.04, -0.03)),
                 (22, add(base(), P(ch=[("x", -6)], hd=[("x", -10)], uaL=(-20, -30, 0), uaR=(-20, 30, 0))), (0, 0, 0.03)),
                 (34, base(), None)], "tag! a reach and a tap, then a skip back")
shot("kid_jump", [(0, base(), None),
                  (8, add(base(), P(thL=[("x", -40)], thR=[("x", -40)], shL=[("x", 80)], shR=[("x", 80)], ftL=[("x", 30)], ftR=[("x", 30)], ch=[("x", 24)], uaL=(30, 0, 0), uaR=(30, 0, 0))), (0, 0.02, -0.16)),
                  (14, add(base(), P(uaL=(-160, -10, 0), uaR=(-160, 10, 0), ftL=[("x", -20)], ftR=[("x", -20)], hd=[("x", -10)])), (0, 0, 0.22)),
                  (20, add(base(), P(uaL=(-150, -20, 0), uaR=(-150, 20, 0), thL=[("x", -20)], thR=[("x", -20)], shL=[("x", 30)], shR=[("x", 30)])), (0, 0, 0.18)),
                  (26, add(base(), P(thL=[("x", -35)], thR=[("x", -35)], shL=[("x", 70)], shR=[("x", 70)], ch=[("x", 18)], uaL=(-30, -20, 0), uaR=(-30, 20, 0))), (0, 0.02, -0.12)),
                  (40, base(), None)], "a jump for joy")


# a few clips made the other way round
mirror_clip("gesture_point", "gesture_point_l", "points off to the left")
mirror_clip("idle_scratch", "idle_scratch_l", "scratches the head with the left hand")
mirror_clip("talk_b", "talk_d", "talking with the right hand (talk_b mirrored)")
mirror_clip("greet_wave_small", "greet_wave_small_l", "a small wave with the left hand")
mirror_clip("kid_wave_big", "kid_wave_big_l", "the big wave with the left arm")
mirror_clip("idle_hips", "idle_hips_r", "hands on hips, weight on the other foot")

if __name__ == "__main__":
    here = os.path.dirname(os.path.abspath(__file__))
    out = os.path.join(here, "..", "..", "data", "folk_clips.json")
    doc = {"_doc": "Townsfolk clips made by tools/anim_kit/folk_clips.py (edit that, not this). Per clip: len (s), loop, keys [{t, q: {bone: [x,y,z,w] armature-axis rotation, Blender axes}, hips: [x,y,z] m}], prop/prop2 (folk_anims.json props), tags. Built into AnimationLibrary 'folk' by scripts/people/folk_clips.gd.",
           "fps": FPS, "walk_v": WALK_V, "clips": CLIPS}
    with open(out, "w") as f: json.dump(doc, f, separators=(",", ":"))
    print("wrote", len(CLIPS), "clips to", os.path.normpath(out))
