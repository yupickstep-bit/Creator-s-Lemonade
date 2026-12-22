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


def qinv(q): return (q[0], -q[1], -q[2], -q[3])


def qrot(q, v):
    w = qmul(qmul(q, (0.0, *v)), qinv(q)); return (w[1], w[2], w[3])


def vadd(a, b, k=1.0): return tuple(x + y * k for x, y in zip(a, b))
def vdot(a, b): return sum(x * y for x, y in zip(a, b))
def vcross(a, b): return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])
def vlen(a): return math.sqrt(vdot(a, a))
def vnorm(a): n = vlen(a) or 1.0; return tuple(x / n for x in a)


def arc(a, b):
    """the shortest turn from direction a to direction b"""
    a = vnorm(a); b = vnorm(b); c = vcross(a, b); w = 1.0 + vdot(a, b)
    if w < 1e-6: return (0.0, 0.0, 0.0, 1.0)
    n = math.sqrt(w * w + vdot(c, c)); return (w / n, c[0] / n, c[1] / n, c[2] / n)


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
        out[nb] = [(a, (d[0], d[1], -d[2], -d[3]) if a == "q" else d if a == "x" else -d) for a, d in rots]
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


def rots_q(rots):
    q = (1.0, 0.0, 0.0, 0.0)
    for ax, deg in rots:
        if ax == "q": q = qmul(deg, q)
        elif deg: q = qmul(qaxis(ax, deg), q)
    return q


def to_q(pose):
    pose = _adduct(pose)
    Q = {}
    for b, rots in pose.items():
        q = rots_q(rots)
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


# ------------------------------------------------------------------ hands put where they belong (two-bone reach)
# Bent-arm poses written as angles end up with the hands at the shoulders (the forearm's bend adds to the upper arm's),
# so any pose whose hands rest on something says where: hands(pose, loc, L=(out, forward, up), R=...). Metres from the
# man's body's middle at the feet, on the pose as it leans or sits. The joints are the man's body at rest (the woman's
# arms are 3 cm shorter).
JT = {"root": (0, 0, 0), "hips": (0, -0.0031, 0.9163), "spine": (0, 0.0198, 1.0951), "chest": (0, 0.05, 1.3238), "neck": (0, -0.0115, 1.5402), "head": (0, -0.0476, 1.6284),
      "clavicle.L": (0.0228, -0.0223, 1.4723), "upper_arm.L": (0.1958, -0.018, 1.445), "forearm.L": (0.3489, -0.0156, 1.2122), "hand.L": (0.5135, -0.0502, 0.9683),
      "fingers.L": (0.5772, -0.0731, 0.8706), "thigh.L": (0.1084, 0.0075, 0.91), "shin.L": (0.1077, -0.0269, 0.5), "foot.L": (0.1124, -0.0152, 0.085), "toe.L": (0.1224, -0.1554, 0.0431)}
JT.update({k.replace(".L", ".R"): (-v[0], v[1], v[2]) for k, v in list(JT.items()) if k.endswith(".L")})
PAR = {"hips": "root", "spine": "hips", "chest": "spine", "neck": "chest", "head": "neck"}
for _s in (".L", ".R"): PAR.update({"clavicle" + _s: "chest", "upper_arm" + _s: "clavicle" + _s, "forearm" + _s: "upper_arm" + _s, "hand" + _s: "forearm" + _s, "fingers" + _s: "hand" + _s,
                                   "thigh" + _s: "hips", "shin" + _s: "thigh" + _s, "foot" + _s: "shin" + _s, "toe" + _s: "foot" + _s})
PALM = {"L": vnorm((-0.95, 0.0, -0.32)), "R": vnorm((0.95, 0.0, -0.32))}   # where a palm faces at rest: at the thigh


def fk(pose, loc, bone):
    """a bone's turn (from rest) and its joint, in armature space"""
    if bone == "root": return rots_q(pose.get("root", [])), (0.0, 0.0, 0.0)
    X, O = fk(pose, loc, PAR[bone])
    o = vadd(O, qrot(X, vadd(JT[bone], JT[PAR[bone]], -1.0)))
    if bone == "hips" and loc: o = vadd(o, loc)
    return qmul(X, rots_q(pose.get(bone, []))), o


def hands(pose, loc=None, L=None, R=None, palm="down", elbow=(0.5, -0.4, -0.8), point=None, curl=12, aim=None):
    """pose with the wrists at L and R (out from the middle, forward, up), palms "down", "in", "up", "back" (at the body)
    or free (None), elbows bent toward `elbow` (out, forward, up); point: where the fingers point (else on from the arm);
    curl: how far the fingers close; aim: a closed fist whose thumb side points this way (a tool's handle lies along it).
    The wrist's turn is shared with the forearm, so sleeves don't wring."""
    out = {k: list(v) for k, v in pose.items()}
    for side, tgt in (("L", L), ("R", R)):
        if tgt is None: continue
        sg = 1.0 if side == "L" else -1.0
        vec = lambda v: (v[0] * sg, -v[1], v[2])
        ua, fa, ha, fg = ("%s.%s" % (n, side) for n in ("upper_arm", "forearm", "hand", "fingers"))
        for b in (ua, fa, ha, fg): out.pop(b, None)
        Xc, _ = fk(out, loc, "clavicle." + side); _, So = fk(out, loc, ua)
        T = vec(tgt); l1 = vlen(vadd(JT[fa], JT[ua], -1)); l2 = vlen(vadd(JT[ha], JT[fa], -1))
        d = vadd(T, So, -1.0); D = max(abs(l1 - l2) + 0.02, min(vlen(d), (l1 + l2) * 0.985)); u = vnorm(d)
        a = (l1 * l1 - l2 * l2 + D * D) / (2 * D); h = math.sqrt(max(0.0, l1 * l1 - a * a))
        e = vec(elbow); e = vnorm(vadd(e, u, -vdot(e, u)))
        E = vadd(vadd(So, u, a), e, h); W = vadd(So, u, D)
        qu = arc(vadd(JT[fa], JT[ua], -1), qrot(qinv(Xc), vadd(E, So, -1))); Xu = qmul(Xc, qu)
        qf = arc(vadd(JT[ha], JT[fa], -1), qrot(qinv(Xu), vadd(W, E, -1))); Xf = qmul(Xu, qf)
        out[ua] = [("q", qu)]; out[fa] = [("q", qf)]; out[fg] = [("y", sg * (75 if aim else curl))]
        if palm is None and point is None and aim is None: continue
        if aim:
            t = vnorm(vec(aim)); f = vec(point) if point else vadd(W, E, -1); f = vnorm(vadd(f, t, -vdot(f, t)))
            n = vcross(f, t) if side == "L" else vcross(t, f)
        else:
            n = {"down": (0, 0, -1), "up": (0, 0, 1), "in": (-sg, 0, 0), "back": (0, 1, 0), "front": (0, -1, 0)}.get(palm) if not isinstance(palm, tuple) else vec(palm)
            f = vec(point) if point else vadd(W, E, -1)
        n = vnorm(n); f = vnorm(vadd(f, n, -vdot(f, n)))                 # the fingers, flat to what the palm lies on
        d0 = vnorm(vadd(JT["fingers." + side], JT[ha], -1)); n0 = PALM[side]; n0 = vnorm(vadd(n0, d0, -vdot(n0, d0)))
        q1 = arc(d0, f); q2 = arc(qrot(q1, n0), n)                       # turn the fingers over, then the palm about them
        if vdot(qrot(q1, n0), n) < -0.999: q2 = (0.0, *f)
        Xh = qmul(q2, q1)
        qh = qmul(qinv(Xf), Xh)
        ax = vnorm(vadd(JT[ha], JT[fa], -1)); k = vdot(qh[1:], ax); tw = (qh[0], *(x * k for x in ax)); m = math.sqrt(sum(x * x for x in tw))
        if m > 1e-6:                                                     # half the twist about the forearm goes to the forearm
            tw = tuple(x / m for x in tw)
            if tw[0] < 0: tw = tuple(-x for x in tw)
            hf = (1.0 + tw[0], *tw[1:]); m = math.sqrt(sum(x * x for x in hf)); hf = tuple(x / m for x in hf)
            out[fa] = [("q", hf), ("q", qf)]; qh = qmul(qinv(hf), qh)
        out[ha] = [("q", qh)]
    return out


def shaft(pose, loc, R, up, gap, point, elbow=(0.6, -0.4, -0.6)):
    """both fists on one long handle: the right wrist at R (out, forward, up), the handle's thumb end toward `up` (left,
    forward, up), the left fist gap metres on toward it (minus: below). point: where the knuckles point (left, forward, up)"""
    t = vnorm(up); f = vnorm(vadd(point, t, -vdot(point, t))); n = vcross(f, t)   # (left, forward, up) is left-handed: n is the left palm's back
    at = vadd(vadd((-R[0], R[1], R[2]), f, 0.095), n, 0.03); at = vadd(at, t, gap)
    l = vadd(vadd(at, f, -0.095), n, 0.03)
    out = hands(pose, loc, R=R, aim=(-t[0], t[1], t[2]), point=(-f[0], f[1], f[2]), elbow=elbow)
    return hands(out, loc, L=l, aim=t, point=f, elbow=elbow)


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
def ankle(th, knee):
    """where the ankle is from the hip (forward, up; metres) with the thigh swung th forward and the knee bent"""
    def turn(v, d): a = math.radians(d); return (v[0] * math.cos(a) - v[1] * math.sin(a), v[0] * math.sin(a) + v[1] * math.cos(a))
    t = vadd(JT["shin.L"], JT["thigh.L"], -1); s = vadd(JT["foot.L"], JT["shin.L"], -1); a = turn((-t[1], t[2]), th); b = turn((-s[1], s[2]), th - knee)
    return a[0] + b[0], a[1] + b[1]


def thigh(z, knee):
    """how far forward the thigh swings to put the ankle at z whatever the knee does (or a bending knee drags the planted foot)"""
    lo, hi = -80.0, 80.0
    for _ in range(40): th = (lo + hi) / 2; lo, hi = (th, hi) if ankle(th, knee)[0] < z else (lo, th)
    return th


WALK_V = {}         # clip -> ground speed at speed 1 (written to folk_clips.json, read by folk_motion.gd)


def leg(u, A, k, sf=0.5, lift=1.0, fa=1.0):
    """one leg at phase u (0..1): planted for the first sf of the cycle, the foot sliding back from +A to -A in a straight
    line at an even speed (so the body moves at an even speed over it); swung forward again for the rest. fa < 1 lands
    the foot nearer under the body (a run), the step reaching further back instead.
    Returns (thigh deg forward, knee deg, foot deg, hip drop m or None in the air)"""
    if u < sf:
        s = u / sf
        z = A * fa - 2.0 * A * s
        knee = 5 + (7 if sf >= 0.5 else 22) * S(math.pi * s) ** 2 * (1 - s * 0.5)   # a soft knee as the weight comes on
        th = thigh(z, knee)
        foot = th - 14 * max(0.0, s - 0.75) / 0.25             # flat on the ground, the heel peeling up at the end
        return th, knee, foot, -ankle(th, knee)[1] - LEG - 0.008 * S(math.pi * s)
    s = (u - sf) / (1.0 - sf)
    # the swing: the foot's front-back place as a Hermite curve that leaves and lands moving back at the ground's speed
    # (no stop-and-snap at toe-off or heel strike)
    zb = A * fa - 2.0 * A; zf = A * fa; m = -2.0 * A * (1.0 - sf) / sf
    s2 = s * s; s3 = s2 * s
    z = (2 * s3 - 3 * s2 + 1) * zb + (s3 - 2 * s2 + s) * m + (-2 * s3 + 3 * s2) * zf + (s3 - s2) * m
    th = math.degrees(math.asin(max(-0.95, min(0.95, z / LEG))))
    knee = 5 + k * lift * S(math.pi * min(1.0, s * (1.15 if sf >= 0.5 else 1.0)))   # a run keeps the knee up until it lands
    if sf < 0.5: th = thigh(z, knee)                           # a run: the knee drives up in front, and the foot comes down already moving with the ground
    foot = th * 0.3 + 10 * S(math.pi * s)
    return th, knee, foot, None


def step_pose(t, A=0.3, k=40, arm=18, lean=3, el=12, sway=5, extra=None, arms_on=True, put=None, hop=0.0, shift=0.02, sf=0.5, fly=0.0, fa=1.0, cap=0.045):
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
    loc = (shift * side * abs(S(w)), 0.0, drop + hop * abs(S(w)))
    return (put(p, loc) if put else p), loc


def walk_clip(name, period, A, note, n=16, tags=("walk",), **kw):
    prop = kw.pop("prop", None)
    cyc(name, period, n, lambda t: step_pose(t, A=A, **kw), note, prop=prop, tags=list(tags))
    WALK_V[name] = round(2.0 * A / (kw.get("sf", 0.5) * period), 3)   # the planted foot's travel over its time down


walk_clip("walk_plain", 34 / FPS, 0.37, "an everyday walk, feet planted (the default)", k=40, arm=16, lean=3, sway=5)
walk_clip("walk_stroll", 36 / FPS, 0.31, "an easy stroll, chin up, slow arms", k=34, arm=12, lean=1, sway=6, extra=P(hd=[("x", -3)], ch=[("x", -2)]))
walk_clip("walk_elder", 36 / FPS, 0.27, "an old body: stooped, short steps", k=26, arm=6, lean=14, sway=4, el=25, extra=P(sp=[("x", 8)], hd=[("x", -16)], nk=[("x", 6)]))
def spear(pose, loc):
    """the spear grounded upright beside the right foot (scripts/people/folk_layers.gd keeps this arm under every other clip)"""
    return hands(pose, loc, R=(0.29, 0.23, 1.10), aim=(0.0, 0.0, 1), point=(-0.15, 1, 0), elbow=(0.7, -0.5, -0.6))


HOLD = dict(L=(0.225, 0.33, 1.12), R=(0.225, 0.33, 1.12), palm="in", point=(-0.1, 1, 0.1), elbow=(0.6, -0.7, -0.6), curl=25)   # a crate held before the belly
walk_clip("walk_carry", 34 / FPS, 0.26, "carrying a load in both arms before the chest", k=36, lean=-3, sway=7, arms_on=False,
          put=lambda p, l: hands(p, l, **HOLD), prop="crate")
walk_clip("walk_sack", 34 / FPS, 0.26, "a sack over the right shoulder", k=40, lean=8, sway=6, extra=P(ch=[("y", 6)], hd=[("z", -8)]),
          put=lambda p, l: hands(p, l, R=(0.20, 0.04, 1.54), aim=(0.0, 0.85, 0.5), point=(-0.1, -0.5, 0.9), elbow=(0.4, 0.8, -0.6)), prop="sack")
walk_clip("walk_kid", 24 / FPS, 0.3, "a child's skipping trot", k=55, arm=30, lean=4, sway=6, hop=0.04, extra=P(hd=[("x", -4)]))
walk_clip("walk_march", 32 / FPS, 0.33, "a guard's measured march, spear upright", k=34, arm=6, lean=0, sway=2, put=spear)
walk_clip("run_plain", 18 / FPS, 0.32, "a run: a light flight between long planted steps, arms pumping", n=20, k=95, arm=40, lean=11, el=80, sway=4, sf=0.36, fly=0.05, fa=0.6, cap=0.06)
BACK = dict(L=(0.03, -0.20, 0.97), R=(0.03, -0.23, 1.0), palm="back", point=(-1, 0, -0.35), elbow=(0.9, -0.5, 0.0), curl=30)   # clasped behind the back
walk_clip("walk_hands_back", 36 / FPS, 0.3, "hands clasped behind the back", k=32, lean=4, sway=5, arms_on=False, put=lambda p, l: hands(p, l, **BACK))


# ------------------------------------------------------------------ idles (loops and one-shot variations)
cyc("idle_weight", 4.0, 10, lambda t: (add(base(), stand(0.8 * S(t * TAU)), breathe(t * 2)), shift_loc(0.8 * S(t * TAU))),
    "a slow sway from foot to foot", tags=["idle"])
def crossed(pose, loc):
    """arms folded: the left forearm under the right, each hand by the other arm"""
    p = hands(pose, loc, L=(0.0, 0.19, 1.20), palm="back", point=(-1, 0.0, 0.2), elbow=(0.9, -0.1, -0.5), curl=20)
    return hands(p, loc, R=(0.0, 0.25, 1.23), palm="back", point=(-1, -0.25, 0.1), elbow=(0.9, 0.0, -0.5), curl=20)


def hips(pose, loc):
    return hands(pose, loc, L=(0.215, 0.03, 1.03), R=(0.215, 0.03, 1.03), palm="in", point=(-0.35, 0.8, -0.45), elbow=(1, -0.45, 0.1), curl=25)


cyc("idle_crossed", 4.0, 8, lambda t: (crossed(add(base(), stand(0.6), breathe(t, 1.3), P(hd=[("z", 6 * S(t * TAU))])), shift_loc(0.6)), shift_loc(0.6)), "arms crossed", tags=["idle"])
cyc("idle_hands_back", 4.4, 8, lambda t: (hands(add(base(), stand(-0.5), breathe(t, 1.2), P(hd=[("z", -10 * S(t * TAU)), ("x", -2)])), shift_loc(-0.5), **BACK), shift_loc(-0.5)),
    "hands behind the back", tags=["idle"])
cyc("idle_hips", 4.0, 8, lambda t: (hips(add(base(), stand(0.7), breathe(t, 1.2), P(hd=[("z", 8 * S(t * TAU + 1))])), shift_loc(0.7)), shift_loc(0.7)), "hands on hips", tags=["idle"])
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
def rub(u, **kw):
    return hands(add(base(), P(hd=[("x", 6)], ch=[("x", 4)])), None, L=(0.028, 0.29 + 0.03 * u, 1.14), R=(0.028, 0.29 - 0.03 * u, 1.14), palm="in", point=(0, 1, 0.35), curl=5)


shot("idle_rub_hands", [(0, base(), None), (14, rub(0.0), None)] + [(20 + i * 7, rub(1.0 if i % 2 else -1.0), None) for i in range(6)] + [(80, base(), None)],
     "rubs the hands together against the cold")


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
cyc("talk_listen", 4.0, 12, lambda t: (crossed(add(base(), P(hd=[("x", 4 + 8 * max(0, S(t * TAU * 2))), ("y", 6)]), stand(0.6), breathe(t, 1.2)), shift_loc(0.6)), shift_loc(0.6)),
    "listening, arms crossed, nodding along", tags=["talk"])
cyc("talk_argue", 2.4, 12, lambda t: (add(base(), P(ch=[("x", 8)], hd=[("x", -4 + 6 * S(t * TAU * 2))],
                                                    uaR=(-60 - 25 * max(0, S(t * TAU * 2)), 10, 0), faR=[("x", -60 + 20 * S(t * TAU * 2))], fgR=[("x", 0)],
                                                    uaL=(-5, 0, 0), faL=[("x", -60)], hL=[("z", -15)]), stand(-0.5)), shift_loc(-0.5, 0.01)),
    "arguing: leaning in, jabbing a finger", tags=["talk"])
cyc("talk_whisper", 4.0, 8, lambda t: (hands(add(base(), P(ch=[("x", 12), ("z", 10)], sp=[("x", 4)], hd=[("x", 8), ("z", 12)])), (0, 0, -0.01), R=(0.10, 0.25, 1.36 + 0.01 * S(t * TAU)), palm=(-0.5, -0.85, 0), point=(-0.2, 0.2, 1),
                                             curl=8, elbow=(0.8, 0.1, -0.8)), (0, 0, -0.01)), "leaning close, a hand by the mouth", tags=["talk"])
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


# Wrists are placed for the furniture people work at (a counter or bench top is 1.07-1.12 m in these bodies' metres: they
# are drawn at 0.8 and the furniture is made to match, homes.json "hk"), so hands rest on it or hold a tool over it.
def lean(ch, hd, /, **kw):
    return add(base(), P(ch=[("x", ch)], hd=[("x", hd)]), P(**kw))


def smith(R, aim, ch, z, hd, loc, **kw):
    p = hands(lean(ch, hd, thL=[("x", -8)], shL=[("x", 10)]), loc, L=(0.10, 0.42, 1.06), aim=(-0.35, 1, -0.12), point=(-0.2, 0.4, -1))   # tongs on the anvil
    p = add(p, P(ch=[("z", z)]))
    return hands(p, loc, R=R, aim=aim, **kw), loc


work("work_smith", 42, [
    (0, *smith((0.16, 0.40, 1.16), (-0.15, 0.9, 0.45), 12, 0, 14, (0, 0.01, -0.02))),
    (10, *smith((0.26, 0.26, 1.42), (0.0, 0.1, 1), 6, -5, 12, (0, 0.005, -0.01), elbow=(0.7, -0.3, -0.6))),
    (18, *smith((0.30, 0.08, 1.66), (0.0, -0.75, 0.7), 0, -9, 10, (0, 0, 0.0), elbow=(0.8, 0.2, -0.3))),
    (22, *smith((0.30, 0.06, 1.68), (0.0, -0.8, 0.65), -1, -9, 10, (0, 0, 0.002), elbow=(0.8, 0.2, -0.3))),
    (27, *smith((0.14, 0.43, 1.10), (-0.15, 1, 0.12), 14, -2, 15, (0, 0.015, -0.03))),
    (31, *smith((0.16, 0.40, 1.17), (-0.15, 0.9, 0.5), 12, 0, 14, (0, 0.012, -0.024))),
], "a smith at the anvil: wind-up, a heavy blow, the rebound", prop="hammer", prop2="tongs")


def knead(f, u, ch, loc, z=0):
    h = (0.09, f, u); return hands(lean(ch, 20, thL=[("x", -5)]) if not z else add(lean(ch, 20), P(ch=[("z", z)])), loc, L=h, R=h, point=(-0.35, 1, -0.25), curl=20), loc


work("work_knead", 44, [(0, *knead(0.36, 1.16, 14, (0, 0.02, -0.01))), (14, *knead(0.47, 1.12, 22, (0, 0.035, -0.025))), (22, *knead(0.48, 1.12, 23, (0, 0.036, -0.026))),
                        (34, *knead(0.34, 1.18, 12, (0, 0.015, -0.008), 4))], "a baker kneading dough: lean in with the heels of the hands, roll it back")


def count(R, palm, curl, ch=8, hd=20, z=0, purse=(0.13, 0.36, 1.18)):
    p = hands(lean(ch, hd), None, L=purse, aim=(-0.2, -0.2, 1), point=(-0.6, 1, 0))
    return hands(add(p, P(hd=[("z", z)])), None, R=R, palm=palm, curl=curl, point=(-0.5, 1, -0.45)), None


work("work_count", 120, [
    (0, *count((0.02, 0.36, 1.25), "back", 45, hd=22)), (14, *count((0.17, 0.46, 1.15), "down", 30)), (24, *count((0.19, 0.46, 1.14), "down", 10, z=-5)),
    (40, *count((0.02, 0.36, 1.25), "back", 45, hd=22)), (54, *count((0.21, 0.45, 1.15), "down", 30)), (64, *count((0.23, 0.45, 1.14), "down", 10, z=-5)),
    (84, *count((0.23, 0.44, 1.14), "down", 12, 6, 6, 6)), (100, *count((0.23, 0.44, 1.14), "down", 12, 6, 4, -4)),
], "a merchant counting coins out of a purse onto the counter", prop2="purse")
cyc("work_counter", 7.0, 10, lambda t: (hands(add(lean(7, 4), P(hd=[("z", 14 * S(t * TAU))]), stand(0.4 * S(t * TAU)), breathe(t * 2, 1.2)), shift_loc(0.4 * S(t * TAU)),
                                              L=(0.24, 0.46, 1.14), R=(0.22, 0.45, 1.14), point=(-0.25, 1, -0.12), curl=8, elbow=(0.7, -0.5, -0.5)), shift_loc(0.4 * S(t * TAU))),
    "minding the shop: both hands resting on the counter", tags=["work"])


def write(x, u=1.2, hd=26, z=0):
    """x: how far across the page the pen is (0 left .. 1 right)"""
    p = hands(lean(9, hd, hd=[("z", z)]), None, L=(0.12, 0.36, 1.12), palm=(0.0, -0.25, 1), point=(-0.45, 1, 0.15), curl=8)
    return hands(p, None, R=(0.0 + 0.09 * x, 0.36, u), palm=(-0.75, 0.0, -0.65), point=(-0.55, 0.8, -0.5), curl=40), None


work("work_write", 96, [(0, *write(0.0)), (14, *write(0.35, 1.205, z=2)), (28, *write(0.7)), (42, *write(1.0, 1.205, z=4)), (50, *write(0.5, 1.24, 24, 1)), (58, *write(0.0, z=0)), (72, *write(0.8, z=3)),
                        (84, *write(1.1, 1.25, 10, -6))], "writing in a ledger held in the left hand", prop="quill", prop2="ledger")


def broom(side):
    """the broom's sweep: both hands on the shaft, swinging across the body"""
    loc = shift_loc(0.5 * side, 0.01)
    return shaft(add(lean(12, 16), P(ch=[("z", 12 * side)], hd=[("z", 6 * side)], hp=[("z", 4 * side)])), loc, (0.12, 0.34, 0.98), (0.10 - 0.3 * side, -0.42, 0.9), 0.3, (-0.4, 1, 0.1)), loc


work("work_sweep", 48, [(0, *broom(-1.0)), (10, *broom(-0.4)), (24, *broom(1.0)), (34, *broom(0.4))], "sweeping: the broom pushed across the ground, weight following", prop="broom")


def scrub(u):
    """on hands and knees"""
    s = S(u * TAU); c = C(u * TAU); loc = (0.0, 0.12, -0.455)
    p = add(base(), P(hp=[("x", 48)], sp=[("x", 12)], ch=[("x", 14)], nk=[("x", -14)], hd=[("x", -22)], thL=[("x", -58)], thR=[("x", -54)], shL=[("x", 100)], shR=[("x", 98)], ftL=[("x", 62)], ftR=[("x", 62)]))
    p = hands(p, loc, L=(0.24, 0.48, 0.09), point=(-0.1, 1, 0), curl=5, elbow=(1, 0, 0.3))
    return hands(p, loc, R=(0.08 + 0.13 * c, 0.52 + 0.07 * s, 0.10), point=(-0.2, 1, 0), curl=35, elbow=(1, 0, 0.3)), loc


cyc("work_scrub", 1.6, 8, scrub, "on hands and knees, scrubbing with a brush in big circles", prop="brush", tags=["work"])


def chop(R, up, point, ch, hd, loc, gap=-0.16, **kw):
    return shaft(lean(ch, hd, **kw), loc, R, up, gap, point, elbow=(0.9, 0.1, -0.4)), loc


work("work_chop", 50, [
    (0, *chop((0.08, 0.44, 1.02), (0, 1, 0.25), (0, 0.3, -1), 18, 12, (0, 0.02, -0.03), thL=[("x", -10)], shL=[("x", 12)], shR=[("x", 6)])),
    (10, *chop((0.08, 0.36, 1.45), (0, 0.45, 0.9), (0, 1, -0.2), 4, 4, (0, 0.0, -0.01))),
    (18, *chop((0.08, 0.12, 1.80), (0, -0.85, 0.35), (0, 0.3, 1), -8, -4, (0, -0.01, 0.01))),
    (23, *chop((0.08, 0.09, 1.82), (0, -0.9, 0.2), (0, 0.2, 1), -10, -4, (0, -0.012, 0.012))),
    (28, *chop((0.08, 0.50, 0.98), (0, 1, 0.0), (0, 0.2, -1), 26, 14, (0, 0.03, -0.06), thL=[("x", -14)], shL=[("x", 20)], shR=[("x", 12)])),
    (36, *chop((0.08, 0.47, 1.0), (0, 1, 0.12), (0, 0.25, -1), 23, 13, (0, 0.025, -0.045), thL=[("x", -12)], shL=[("x", 16)], shR=[("x", 9)])),
], "chopping wood: the axe overhead with both hands, a full-body blow", prop="axe")


def dig(R, up, ch, z, hd, loc, **kw):
    return shaft(add(lean(ch, hd, **kw), P(ch=[("z", z)], hd=[("z", z * 0.6)])), loc, R, up, -0.34, (-0.6, 0.8, 0)), loc


work("work_dig", 56, [
    (0, *dig((0.16, 0.22, 1.12), (-0.1, -0.35, 0.95), 16, 6, 12, (0, 0.02, -0.03), thR=[("x", -25)], shR=[("x", 30)])),
    (12, *dig((0.16, 0.26, 0.98), (-0.1, -0.3, 0.95), 26, 6, 16, (0, 0.04, -0.07), thR=[("x", -42)], shR=[("x", 40)], thL=[("x", -10)], shL=[("x", 20)])),
    (26, *dig((0.20, 0.10, 1.05), (-0.2, -0.9, 0.35), 12, -10, 8, (0, 0.01, -0.02))),
    (36, *dig((0.22, 0.12, 1.12), (-0.55, -0.8, 0.2), 6, -22, 6, (0, 0, 0.0))),
    (46, *dig((0.17, 0.18, 1.12), (-0.1, -0.6, 0.8), 13, 2, 10, (0, 0.015, -0.02), thR=[("x", -16)], shR=[("x", 20)])),
], "digging: drive the spade in with a foot, lift, throw the earth aside", prop="shovel")


def saw(f, ch, loc):
    p = add(lean(ch, 22, thL=[("x", -14)], shL=[("x", 15)]), P(ch=[("z", -5)]))
    p = hands(p, loc, L=(0.18, 0.46, 1.10), point=(-0.2, 1, -0.2))
    return hands(p, loc, R=(0.16, f, 1.22), aim=(-0.05, 1, -0.25), point=(0, -0.1, -1), elbow=(0.4, -0.9, 0.3)), loc


work("work_saw", 36, [(0, *saw(0.16, 20, (0, 0.02, -0.03))), (18, *saw(0.42, 26, (0, 0.03, -0.04)))], "sawing a plank, the left hand holding it down", prop="saw")


def stir(t):
    loc = shift_loc(0.3); w = t * TAU
    p = hands(add(lean(12, 22), P(ch=[("z", 3 * S(w))]), stand(0.3)), loc, L=(0.25, 0.40, 1.13), point=(-0.2, 1, -0.1))
    return hands(p, loc, R=(0.04 + 0.07 * C(w), 0.38 + 0.06 * S(w), 1.30), aim=(0.15 * C(w), -0.35, 1), point=(-0.4, 1, -0.2)), loc


cyc("work_stir", 2.2, 8, stir, "stirring a pot with a ladle", prop="ladle", tags=["work"])


def pour(R, aim, hd):
    p = hands(lean(8, hd), None, L=(0.04, 0.42, 1.14), aim=(0, 0, 1), point=(-0.3, 1, 0))
    return hands(p, None, R=R, aim=aim, point=(-0.8, 0.8, 0)), None


work("work_pour", 110, [
    (0, *pour((0.22, 0.38, 1.19), (0, 0, 1), 8)), (24, *pour((0.16, 0.38, 1.32), (-0.75, 0.2, 0.75), 18)), (54, *pour((0.15, 0.38, 1.34), (-0.95, 0.2, 0.4), 20)),
    (72, *pour((0.20, 0.38, 1.20), (0, 0, 1), 12)), (92, *pour((0.22, 0.38, 1.19), (0, 0, 1), 2)),
], "pouring from a jug into a cup held in the left hand", prop="jug", prop2="cup")


def wipe(t):
    c = C(t * TAU); s = S(t * TAU); loc = shift_loc(0.4 * c, 0.01)
    p = hands(add(lean(16, 18), P(ch=[("z", 5 * c)]), stand(0.4 * c)), loc, L=(0.26, 0.42, 1.14), point=(-0.2, 1, -0.1))
    return hands(p, loc, R=(0.10 - 0.15 * c, 0.47 + 0.06 * s, 1.145), point=(-0.3, 1, -0.1), curl=30), loc


cyc("work_wipe", 2.4, 8, wipe, "wiping a counter with a rag", prop="rag", tags=["work"])


def stitch(t, name):
    """the needle drawn through what the left hand holds, then out to the side and pulled tight"""
    u = max(0.0, S(t * TAU)); loc = shift_loc(0.3)
    p = add(lean(10, 26 - 6 * u), stand(0.3))
    p = hands(p, loc, L=(0.09, 0.34, 1.15), aim=(0, 0.2, 1), point=(-0.7, 1, 0)) if name == "net" else hands(p, loc, L=(0.09, 0.32, 1.16), palm=(0, -0.3, 1), point=(-0.7, 1, 0.1))
    return hands(p, loc, R=(0.02 + 0.20 * u, 0.36 - 0.05 * u, 1.20 + 0.10 * u - 0.03 * max(0.0, -S(t * TAU))), palm=(-0.8, 0.0, -0.6), point=(-0.8, 0.7, -0.3), curl=45), loc


cyc("work_mend", 3.0, 8, lambda t: stitch(t, "net"), "mending a net: the needle drawn through and pulled tight", prop="needle", prop2="net", tags=["work"])
cyc("work_sew", 2.6, 8, lambda t: stitch(t, "cloth"), "sewing: the needle drawn up and out, again and again", prop="needle", prop2="cloth", tags=["work"])


def two(pose, loc, f, u, out=0.05, up=(0, 0, 1)):
    """both fists on the neck of a sack"""
    h = (out, f, u); return hands(pose, loc, L=h, R=h, aim=up, point=(-0.35, 1, 0)), loc


SQUAT = P(thL=[("x", -55)], shL=[("x", 95)], thR=[("x", -55)], shR=[("x", 95)], ftL=[("x", 25)], ftR=[("x", 25)], ch=[("x", 30)])
KNEES = P(thL=[("x", -20)], shL=[("x", 30)], thR=[("x", -20)], shR=[("x", 30)], ch=[("x", 10)])
work("work_lift", 80, [
    (0, *two(add(base(), SQUAT), (0, 0.06, -0.3), 0.36, 0.56)), (24, *two(add(base(), KNEES), (0, 0.01, -0.06), 0.32, 0.86)),
    (40, *two(add(base(), P(ch=[("x", -4)], hd=[("x", -4)])), (0, 0, 0), 0.28, 1.06)), (56, *two(add(base(), KNEES), (0, 0.01, -0.07), 0.32, 0.86)),
], "lifting a sack from the ground with the legs, and setting it down again", prop="sack")


def crate(pose, loc, f, u):
    h = dict(HOLD, L=(0.225, f, u), R=(0.225, f, u)); return hands(pose, loc, **h), loc


work("work_stack", 72, [
    (0, *crate(lean(-3, 2), (0, 0, 0), 0.33, 1.12)), (18, *crate(lean(-5, -6), (0, -0.01, 0.0), 0.38, 1.36)), (30, *crate(lean(-6, -8), (0, 0.0, 0.01), 0.44, 1.46)),
    (46, *crate(lean(0, 0), (0, 0, 0), 0.36, 1.18)), (60, *crate(add(base(), KNEES), (0, 0.02, -0.08), 0.36, 0.92)),
], "lifting a crate up onto a stack", prop="crate")
cyc("work_pray", 6.0, 8, lambda t: (hands(add(lean(6, 26 + 3 * S(t * TAU)), breathe(t, 1.6)), None, L=(0.02, 0.25, 1.20), R=(0.02, 0.25, 1.20), palm="in", point=(0, 0.45, 1), curl=0), None),
    "praying, hands together, head bowed", tags=["work"])


def read(t):
    loc = shift_loc(0.4); turn = S(min(1.0, max(0.0, (t - 0.8) / 0.2)) * math.pi)   # the page turned at the end
    p = hands(add(lean(4, 22), P(hd=[("z", -6 + 12 * t if t < 0.8 else 3.6 - 48 * (t - 0.8))]), stand(0.4), breathe(t)), loc, L=(0.09, 0.29, 1.17), palm=(0, -0.55, 0.85), point=(-0.25, 1, 0.6), curl=6)
    return hands(p, loc, R=(0.11 - 0.09 * turn, 0.29, 1.17 + 0.06 * turn), palm=(0, -0.55, 0.85) if turn < 0.05 else (-0.6, -0.4, 0.6), point=(-0.25, 1, 0.6), curl=12), loc


cyc("work_read", 6.0, 10, read, "reading a book held in both hands, eyes running down the page", prop2="book", tags=["work"])


def lute(t):
    loc = shift_loc(0.4 * S(t * TAU)); s = S(t * TAU * 2)
    p = add(lean(3, 14), P(hd=[("y", 8 * S(t * TAU))], ch=[("y", 3 * S(t * TAU))]), stand(0.4 * S(t * TAU)))
    p = hands(p, loc, L=(0.36, 0.24, 1.19 + 0.005 * s), palm=(-0.2, -0.5, 0.8), point=(-0.3, 0.8, 0.7), curl=60)
    return hands(p, loc, R=(0.13, 0.27, 1.13 + 0.035 * s), palm="back", point=(-1, 0.1, -0.25 + 0.2 * s), curl=30, elbow=(0.9, -0.2, -0.3)), loc


cyc("work_lute", 1.2, 8, lute, "playing the lute, swaying to it", prop2="lute", tags=["work"])


def crier(R, ch, hd, call, z=0, out=(0.24, 0.02, 1.02), loc=None, tilt=0.0):
    p = hands(lean(ch, hd, hd=[("z", z)]), loc, L=out, palm="in", point=(-0.3, 1, 0.2) if call else (-0.35, 0.8, -0.45), curl=20, elbow=(1, -0.45, 0.1))
    return hands(p, loc, R=R, aim=(tilt, 0.1, 1), point=(-0.3, 1, 0)), loc


work("work_crier", 90, [
    (0, *crier((0.24, 0.34, 1.2), 2, 0, False)), (16, *crier((0.30, 0.26, 1.62), -6, -12, False, tilt=0.4, loc=(0, 0, 0.01))), (24, *crier((0.30, 0.26, 1.60), -6, -12, False, tilt=-0.5, loc=(0, 0, 0.01))),
    (32, *crier((0.30, 0.26, 1.62), -6, -13, False, tilt=0.4, loc=(0, 0, 0.01))), (40, *crier((0.30, 0.26, 1.60), -6, -12, False, tilt=-0.5, loc=(0, 0, 0.01))),
    (62, *crier((0.24, 0.32, 1.12), 4, 2, True, 12, (0.34, 0.34, 1.22))),
], "a town crier ringing a hand bell and calling the news", prop="bell")


def feed(R, palm, curl, z, hd=22):
    p = hands(lean(8, hd, hd=[("z", z)], ch=[("z", z * 0.6)]), None, L=(0.24, 0.38, 1.12), aim=(0, 0, 1), point=(-0.35, 1, 0))
    return hands(p, None, R=R, palm=palm, curl=curl, point=(-0.2, 1, -0.35)), None


work("work_feed", 90, [
    (0, *feed((-0.17, 0.30, 1.10), "down", 45, 8)), (16, *feed((0.26, 0.42, 1.14), "up", 30, -8)), (28, *feed((0.32, 0.46, 1.12), "in", 5, -13, 26)),
    (50, *feed((-0.17, 0.30, 1.10), "down", 45, 8)), (68, *feed((0.10, 0.48, 1.12), "in", 5, 10, 26)),
], "an old woman scattering crumbs for the birds", prop2="basket")


def lamp(R, up, hd, loc=(0, 0, 0), ft=0):
    return shaft(lean(-4 if hd < 0 else 2, hd, ftL=[("x", ft)], ftR=[("x", ft)]), loc, R, up, 0.3, (-0.5, 1, 0)), loc


work("work_lamp", 100, [(0, *lamp((0.16, 0.26, 0.98), (0, 0.06, 1), 2)), (24, *lamp((0.14, 0.30, 1.30), (0.1, 0.28, 1), -22, (0, 0, 0.01))), (56, *lamp((0.13, 0.32, 1.36), (0.1, 0.3, 1), -25, (0, 0, 0.02), 8)),
                        (76, *lamp((0.16, 0.27, 1.02), (0, 0.08, 1), -2))], "a lamplighter reaching up with his pole", prop="lamp_pole")


def gather(R, curl, z, ch, up=-0.4):
    loc = (0, 0.04, up)
    p = add(base(), P(thL=[("x", -70)], shL=[("x", 120)], thR=[("x", -40)], shR=[("x", 110)], ftL=[("x", 20)], ftR=[("x", 40)], ch=[("x", ch), ("z", z)], hd=[("x", 17), ("z", z)]))
    p = hands(p, loc, L=(0.26, 0.48, 0.31), aim=(0, 0, 1), point=(-0.3, 1, -0.4))
    return hands(p, loc, R=R, palm="in", curl=curl, point=(-0.2, 0.8, -0.8)), loc


work("work_gather", 84, [(0, *gather((0.16, 0.50, 0.26), 5, 0, 30)), (14, *gather((0.24, 0.52, 0.22), 60, -10, 34, -0.41)), (30, *gather((-0.16, 0.40, 0.36), 10, 4, 28)), (50, *gather((0.06, 0.55, 0.22), 60, 6, 34, -0.41))],
     "crouched, gathering herbs into a basket", prop2="basket")


def tap(t):
    u = max(0.0, S(t * TAU))
    p = hands(lean(13, 24), None, L=(0.12, 0.42, 1.13), point=(-0.4, 1, -0.2), curl=25)
    return hands(p, None, R=(0.16 + 0.03 * u, 0.40 - 0.06 * u, 1.19 + 0.14 * u), aim=(-0.35, 0.9 - 0.8 * u, 0.35 + 0.6 * u), point=(-0.2, 0.7, -0.6)), None


cyc("work_hammer_light", 0.9, 6, tap, "small quick hammer taps at a bench (cobbler, cooper, mason)", prop="mallet", tags=["work"])


def tend(l, r, ch, hd, z=0):
    loc = (0, 0.02, -0.015)
    p = hands(add(lean(ch, hd), P(ch=[("z", z)], hd=[("z", z)])), loc, L=l, point=(-0.4, 1, -0.2), curl=22)
    return hands(p, loc, R=r, point=(-0.4, 1, -0.2), curl=22), loc


work("work_tend", 120, [(0, *tend((0.16, 0.42, 1.14), (0.16, 0.42, 1.14), 13, 22)), (30, *tend((0.10, 0.44, 1.15), (0.24, 0.36, 1.18), 15, 24, -5)), (60, *tend((0.24, 0.36, 1.18), (0.08, 0.45, 1.14), 11, 20, 6)),
                        (90, *tend((0.18, 0.42, 1.14), (0.20, 0.43, 1.14), 9, 6))], "busy at a stall or bench with both hands (generic trade work)")


# ------------------------------------------------------------------ guards
def guard(extra=None, loc=None, left=None):
    """at his post, the spear in his right hand; left: where the left hand goes, as hands() takes it"""
    p = spear(add(base(), extra), loc)
    return (hands(p, loc, **left) if left else p), loc


cyc("guard_stand", 5.0, 8, lambda t: guard(add(P(uaL=(5, 0, 0), faL=[("x", -12)], ch=[("x", -3)], hd=[("x", -2), ("z", 4 * S(t * TAU))]), stand(0.3), breathe(t, 1.2)), shift_loc(0.3)),
    "standing guard, spear grounded, chest out", tags=["guard"])
shot("guard_scan", [(0, *guard()), (24, *guard(P(hd=[("z", 55)], nk=[("z", 15)], ch=[("z", 6)]))), (60, *guard(P(hd=[("z", 58), ("x", -4)], nk=[("z", 16)], ch=[("z", 6)]))),
                    (96, *guard(P(hd=[("z", -55)], nk=[("z", -15)], ch=[("z", -6)]))), (130, *guard(P(hd=[("z", -58), ("x", -4)], nk=[("z", -16)], ch=[("z", -6)]))), (160, *guard())],
     "scans the street, left then right")
FIST = dict(L=(0.03, 0.19, 1.29), palm="back", point=(-1, 0, 0.35), curl=70, elbow=(1, -0.1, -0.4))
shot("guard_salute", [(0, *guard()), (8, *guard(P(ch=[("x", -4)]), (0, 0, 0.01), dict(L=(0.24, 0.30, 1.16), palm="in", curl=50))), (14, *guard(P(ch=[("x", -5)], hd=[("x", 6)]), (0, 0, 0.012), FIST)),
                      (34, *guard(P(ch=[("x", -5)], hd=[("x", 9)]), (0, 0, 0.012), FIST)), (44, *guard(None, None, dict(L=(0.28, 0.20, 1.02), palm="in", curl=25))), (56, *guard())],
     "a salute, fist to the chest, a short bow of the head")
STOP = dict(L=(0.20, 0.50, 1.40), palm="front", point=(0, 0.1, 1), curl=0, elbow=(0.6, -0.2, -0.8))
shot("guard_halt", [(0, *guard()), (9, *guard(P(ch=[("x", 3)]), None, dict(L=(0.24, 0.30, 1.22), palm="front", point=(0, 0.4, 1), curl=10))), (14, *guard(P(ch=[("x", 5)], hd=[("x", -4)]), None, STOP)),
                    (44, *guard(P(ch=[("x", 4)], hd=[("x", -4)]), None, STOP)), (52, *guard(None, None, dict(L=(0.27, 0.26, 1.08), palm="in"))), (62, *guard())], "halt: the free hand up, palm out")


def spear_lean(t):
    loc = shift_loc(-1.0, 0.01)
    return shaft(add(base(), P(ch=[("y", -3), ("x", 6)], hd=[("y", -4), ("x", 4 + 2 * S(t * TAU))]), stand(-1.0), breathe(t, 1.4)), loc, (0.14, 0.27, 1.08), (0.04, 0.0, 1), 0.14, (-0.35, 1, 0)), loc


cyc("guard_lean", 6.0, 8, spear_lean, "leaning on the spear with both hands", tags=["guard"])
YAWN = dict(L=(0.10, 0.20, 1.46), palm="back", point=(-0.9, 0.15, 0.6), curl=15, elbow=(1, 0.1, -0.5))
shot("guard_yawn", [(0, *guard()), (10, *guard(P(hd=[("x", -8)]), None, dict(L=(0.24, 0.28, 1.20), palm="back", curl=15))), (20, *guard(P(hd=[("x", -14)], ch=[("x", -6)]), (0, 0, 0.01), YAWN)),
                    (46, *guard(P(hd=[("x", -16)], ch=[("x", -7)]), (0, 0, 0.012), YAWN)), (62, *guard(P(hd=[("x", 6), ("y", 4)]), None, dict(L=(0.28, 0.22, 1.05), palm="in"))), (76, *guard())], "a long yawn behind the hand")


# ------------------------------------------------------------------ sitting and leaning (only where a spot allows it)
cyc("sit_ground", 6.0, 6, lambda t: (add(base(), P(thL=[("x", -80), ("y", -10)], thR=[("x", -80), ("y", 10)], shL=[("x", 70)], shR=[("x", 70)], ftL=[("x", -10)], ftR=[("x", -10)],
                                                   uaL=(-30, 0, 0), faL=[("x", -60)], uaR=(-30, 0, 0), faR=[("x", -60)], ch=[("x", 8)], hd=[("x", 4 + 3 * S(t * TAU))]), breathe(t, 1.3)),
                                     (0, 0.1, -0.62)), "sitting on the ground, knees up, arms on them", tags=["rest"])
cyc("lean_wall", 6.0, 6, lambda t: (crossed(add(base(), P(ch=[("x", -6)], sp=[("x", -4)], thR=[("x", -20)], shR=[("x", 40)], ftR=[("x", -20)], hd=[("x", -2), ("z", 6 * S(t * TAU))]), stand(0.8), breathe(t, 1.3)), (0.02, -0.06, -0.01)),
                                    (0.02, -0.06, -0.01)), "leaning back against a wall, arms folded, one foot up against it", tags=["rest"])


# ------------------------------------------------------------------ on a chair at the table, and in bed
# Sitting: the hips come SIT m down and the seat's height does the rest (FolkMotion puts the body on it, homes.json
# "low"); feet flat on the floor. "Up" for the hands is still from where the feet would be standing.
SIT = -0.47


def seated(lean_=0.0, hd=0.0, z=0.0):
    return add(base(), P(hp=[("x", -4)], sp=[("x", 3)], ch=[("x", lean_ + 2)], hd=[("x", hd), ("z", z)], thL=[("x", -82), ("z", 5)], thR=[("x", -82), ("z", -5)], shL=[("x", 84)], shR=[("x", 84)], ftL=[("x", 2)], ftR=[("x", 2)]))


def chair(t):
    """hands in the lap or on the table's edge, a slow look about"""
    loc = (0, 0.0, SIT); w = t * TAU
    return hands(add(seated(1, 2 + 2 * S(w * 2), 12 * S(w)), breathe(t * 2, 1.3)), loc, L=(0.12, 0.30, 0.575), R=(0.10, 0.30, 0.58), point=(-0.5, 1, -0.1), curl=18, elbow=(0.7, -0.6, -0.5)), loc


cyc("sit_chair", 8.0, 12, chair, "sitting on a chair, hands in the lap", tags=["rest"])


def eat(R, aim, ch, hd, L=(0.18, 0.40, 0.785), z=0):
    """the table's edge is 0.40 m before them, its top 0.74 m up"""
    loc = (0, 0.0, SIT)
    p = hands(seated(ch, hd, z), loc, L=L, palm="down", point=(-0.9, 0.7, -0.1), curl=20, elbow=(0.9, -0.3, -0.5))
    return hands(p, loc, R=R, aim=aim, point=(-0.6, 0.7, 0.3), elbow=(0.9, -0.2, -0.6)), loc


BOWL = ((0.13, 0.37, 0.92), (-0.55, 0.5, -0.65)); MOUTH = ((0.155, 0.22, 1.035), (-0.75, -0.45, 0.45)); DOWN = ((0.19, 0.39, 0.82), (-0.5, 0.8, 0.0))   # the spoon in the bowl, at the lips, laid by
work("sit_eat", 210, [
    (0, *eat(*BOWL, 6, 16)), (12, *eat((0.11, 0.38, 0.91), (-0.55, 0.5, -0.65), 6, 16)), (32, *eat(*MOUTH, 9, 8)), (42, *eat(*MOUTH, 9, 6)), (62, *eat(*BOWL, 6, 16)),
    (76, *eat((0.11, 0.38, 0.91), (-0.55, 0.5, -0.65), 6, 17)), (96, *eat(*MOUTH, 9, 8)), (106, *eat(*MOUTH, 9, 6)), (126, *eat(*DOWN, 3, 4)),
    (150, *eat(*DOWN, 2, 0, z=14)), (180, *eat(*DOWN, 3, 2, z=-10)),
], "eating at the table with a spoon, looking round at the others", prop="spoon")


# Asleep: standing poses, laid down by Folk.lie (on the back: the face up; on a side: turned a quarter about the body's
# own length by the root). The head's 9 cm forward is the pillow. Slow deep breaths, 12 a minute or fewer.
def slow(t, k=1.0): return P(ch=[("x", -1.6 * k * S(t * TAU))], sp=[("x", 0.8 * k * S(t * TAU))])


def on_back(t):
    p = add(base(), P(hd=[("x", 12), ("z", 16)], nk=[("x", 10)], thL=[("y", -4), ("x", -6)], thR=[("y", 4), ("x", -3)], shL=[("x", 10)], shR=[("x", 5)], ftL=[("x", 30)], ftR=[("x", 34)]), slow(t))
    return hands(p, None, L=(0.02, 0.17 + 0.008 * S(t * TAU), 1.10), R=(0.22, 0.05, 0.90), palm="back", point=(-0.6, -0.2, -0.6), elbow=(1, -0.3, -0.1), curl=25), None


def on_side(t, tuck=1.0):
    """on the left side, knees drawn up, both hands by the face"""
    p = add(base(), P(rt=[("z", 78)], clL=[("z", -22)], clR=[("z", 26)], sp=[("x", 8)], ch=[("x", 10 * tuck)], nk=[("x", 8)], hd=[("x", 6), ("y", 10)], thL=[("x", -42 * tuck)], thR=[("x", -56 * tuck)], shL=[("x", 62 * tuck)], shR=[("x", 80 * tuck)],
                      ftL=[("x", 30)], ftR=[("x", 26)]), slow(t, 1.2))
    return p, None


def curl_arms(pose, L, R):
    """arms for a pose turned over by its root: placed as if it still faced forward"""
    rt = pose.pop("root", None)
    p = hands(pose, None, L=L, palm="in", point=(-0.3, 0.2, 1), elbow=(-0.5, 0.7, -0.8), curl=30)
    p = hands(p, None, R=R, palm="in", point=(-0.5, 0.4, 0.8), elbow=(-0.4, 0.8, -0.8), curl=30)
    if rt: p["root"] = rt
    return p


cyc("sleep_back", 5.2, 8, on_back, "asleep on the back, one hand on the belly", tags=["sleep"])
cyc("sleep_side", 5.6, 8, lambda t: (curl_arms(on_side(t)[0], (0.10, 0.26, 1.40), (0.0, 0.28, 1.24)), None), "asleep on the left side, knees drawn up", tags=["sleep"])
cyc("sleep_curl", 6.0, 8, lambda t: (mirror(curl_arms(add(on_side(t, 1.35)[0], P(hd=[("x", 8)])), (0.06, 0.26, 1.30), (0.03, 0.26, 1.12))), None), "asleep curled up on the right side", tags=["sleep"])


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
