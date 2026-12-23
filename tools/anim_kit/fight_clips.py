#!/usr/bin/env python3
"""Writes data/fight_clips.json: how every two-legged monster fights (read by scripts/people/folk_clips.gd, class FolkClips).

The monsters on the 25-bone people skeleton own one slash, one stab and one heavy blow, so every attack looked the same.
These clips give each attack its own drawn-back pose ("raise", held by the game as the warning) and its own blow.

A clip is a row of keys. A key says where things are, not how the bones turn, and a key that leaves something out keeps
the key before it (keys start from the guard):
  hp (left, forward, up) hips moved, metres of a 1.8 m man    hr (pitch, roll, yaw) hips turned
  tr (lean, side, twist) spine and chest over the hips         look (yaw, pitch, tilt) where the face points, in the world
  L, R (out, forward, toe-out, heel, up) each foot: out from the middle, forward, turned out, heel lifted (deg), off the floor (m)
  rh, lh (out, forward, up) the wrist from its own shoulder, in arm lengths (a length of 1 = a straight arm)
  rb where the weapon in the right fist points (it lies across the palm, GRIP degrees out of the hand's line to the
     thumb's side, as MonsterGear holds it in these clips); rt which side the thumb takes (None: by the weapon)
  rf (instead of rb: None = the weapon counts), lb where the open hand's fingers point (0 0 0: along the forearm)
  rp, lp where that palm faces
  re, le which way the elbow points                          ls which way a shield on the left forearm faces
  gl, gr how far the fingers close (90 a fist)               k 0 = a dead stop at this key, 1 = straight through
Angles: pitch + forward, roll and tilt + to its left, yaw and twist + to its left. "out" is away from the middle on either side.
Turns and places run through their keys as curves; the feet are solved on the floor at every sample, the face stays on
its target, and in a blow the hips run ahead of the chest and the chest ahead of the arm (LEAD).
Every body is solved for itself (its own legs, arms and girth). data/fight_clips.json gets what the game asks about a clip;
the keys go to a scratch folder, from which tools/anim_kit/fight_libs.gd bakes one library a body into assets/anims/fight.
Run: python3 tools/anim_kit/fight_clips.py <folder> && godot --headless --path . --script tools/anim_kit/fight_libs.gd -- <folder>
"""
import json, math, os, struct, sys
import numpy as np
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import folk_clips as F

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
BONES = F.BONES
HZ = 120.0
# which model gives each body its joints (the people and the lich and skeleton share the man's)
BODIES = {"man": "people/body_male"}
BODIES.update({b: "creatures/%s/%s" % (b, b) for b in "goblin imp kobold gnome golem minotaur lich orc troll ogre demon skeleton".split()})
PAR = dict(F.PAR); PAR.update({"thumb.L": "hand.L", "thumb.R": "hand.R"})
ORDER = ["root", "hips", "spine", "chest", "neck", "head"] + [b + s for s in (".L", ".R") for b in
         ("clavicle", "upper_arm", "forearm", "hand", "fingers", "thumb", "thigh", "shin", "foot", "toe")]


# ------------------------------------------------------------------ little matrix helpers (arrays of 3x3, columns are axes)
def ax_m(axis, deg):
    a = np.radians(np.asarray(deg, float)); c, s = np.cos(a), np.sin(a); o, z = np.ones_like(a), np.zeros_like(a)
    r = {"x": [o, z, z, z, c, -s, z, s, c], "y": [c, z, s, z, o, z, -s, z, c], "z": [c, -s, z, s, c, z, z, z, o]}[axis]
    return np.stack(r, -1).reshape(a.shape + (3, 3))


def about(axis, deg):
    """turns about any axis"""
    x, y, z = axis / np.linalg.norm(axis); K = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]]); a = np.radians(np.asarray(deg, float))[..., None, None]
    return np.eye(3) + np.sin(a) * K + (1 - np.cos(a)) * (K @ K)


def unit(v): return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
def T(m): return np.swapaxes(m, -1, -2)
def mv(m, v): return np.einsum("...ij,...j->...i", m, v)
def ortho(v, d): return unit(v - (v * d).sum(-1, keepdims=True) * d)


def frame(d, e):
    """axes from a direction and roughly another"""
    d = unit(np.asarray(d, float)); e = ortho(np.broadcast_to(np.asarray(e, float), d.shape), d)
    return np.stack([d, e, np.cross(d, e)], -1)


def to_q(m):
    """3x3 -> quaternion (x, y, z, w)"""
    m = np.asarray(m); t = np.stack([1 + m[..., 0, 0] - m[..., 1, 1] - m[..., 2, 2], 1 - m[..., 0, 0] + m[..., 1, 1] - m[..., 2, 2],
                                     1 - m[..., 0, 0] - m[..., 1, 1] + m[..., 2, 2], 1 + m[..., 0, 0] + m[..., 1, 1] + m[..., 2, 2]], -1)
    k = t.argmax(-1); a = lambda i, j: m[..., i, j]
    q = np.stack([np.stack([t[..., 0], a(1, 0) + a(0, 1), a(0, 2) + a(2, 0), a(2, 1) - a(1, 2)], -1),
                  np.stack([a(1, 0) + a(0, 1), t[..., 1], a(2, 1) + a(1, 2), a(0, 2) - a(2, 0)], -1),
                  np.stack([a(0, 2) + a(2, 0), a(2, 1) + a(1, 2), t[..., 2], a(1, 0) - a(0, 1)], -1),
                  np.stack([a(2, 1) - a(1, 2), a(0, 2) - a(2, 0), a(1, 0) - a(0, 1), t[..., 3]], -1)], -2)
    return unit(np.take_along_axis(q, k[..., None, None], -2)[..., 0, :])


def to_m(q):
    x, y, z, w = np.moveaxis(np.asarray(q, float), -1, 0)
    return np.stack([1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w), 2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w),
                     2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)], -1).reshape(x.shape + (3, 3))


def power(m, k):
    """a turn done k of the way"""
    q = to_q(m); q = np.where(q[..., 3:] < 0, -q, q); a = np.arccos(np.clip(q[..., 3], -1, 1)); s = np.sin(a)
    n = q[..., :3] / np.maximum(s, 1e-9)[..., None]
    return to_m(np.concatenate([n * np.sin(a * k)[..., None], np.cos(a * k)[..., None]], -1))


def one_side(q):
    """a row of quaternions without sign jumps"""
    q = q.copy()
    for i in range(1, len(q)):
        if q[i] @ q[i - 1] < 0: q[i] = -q[i]
    return q


# ------------------------------------------------------------------ bodies
class Body:
    """the joints of one skeleton at rest, in the tool's axes (x left, y back, z up)"""
    def __init__(s, name):
        s.name = name
        with open(os.path.join(ROOT, "assets/models", BODIES[name] + ".glb"), "rb") as f:
            f.read(12); n = struct.unpack("<II", f.read(8))[0]; J = json.loads(f.read(n))
        N = J["nodes"]; par = {c: i for i, nd in enumerate(N) for c in nd.get("children", [])}
        def glob(i):
            t = np.array(N[i].get("translation", (0, 0, 0)), float); m = to_m(N[i].get("rotation", (0, 0, 0, 1)))
            if i not in par: return t, m
            pt, pm = glob(par[i]); return pt + pm @ t, pm @ m
        s.J = {N[j]["name"]: (lambda p: np.array((p[0], -p[2], p[1])))(glob(j)[0]) for j in J["skins"][0]["joints"]}
        # the right hand: which way it runs, where its thumb lies and its palm faces (as MonsterGear.Fist reads it); the left mirrors it
        _, mh = glob(s_i(N, J, "hand.R")); _, mf = glob(s_i(N, J, "fingers.R")); fy = (mh.T @ mf)[:, 1]; a = -math.pi / 2 + math.atan2(-fy[2], fy[0]) + math.radians(14)
        ax = lambda v: (lambda w: np.array((w[0], -w[2], w[1])))(mh @ np.array(v)); c, n = math.cos(a), math.sin(a)
        s.hand = {"R": (ax((0, 1, 0)), ax((-c, 0, n)), ax((-n, 0, -c)))}; s.hand["L"] = tuple(v * (-1, 1, 1) for v in s.hand["R"])
        # the sole: the lowest point of the body as made (some models stand off their own origin; the game sets them down)
        s.sole = min(J["accessors"][p["attributes"]["POSITION"]]["min"][1] for m in J["meshes"] for p in m["primitives"] if "JOINTS_0" in p["attributes"])
        d = lambda a, b: np.linalg.norm(s.J[a] - s.J[b])
        s.leg = d("thigh.L", "shin.L") + d("shin.L", "foot.L"); s.arm = d("upper_arm.L", "forearm.L") + d("forearm.L", "hand.L")
        s.lk = s.leg / MAN_LEG; s.ak = s.arm / MAN_ARM


def s_i(N, J, name): return next(j for j in J["skins"][0]["joints"] if N[j]["name"] == name)


GRIP = 60.0         # degrees a weapon in the fist stands out of the hand's own line, to the thumb's side
WRIST = (-42.0, 32.0)   # how far the wrist bends to point it: toward the little finger, toward the thumb
FLEX = 32.0         # and toward the palm or the back of the hand
MAN_LEG = 0.8253; MAN_ARM = 0.5765
# what one body does differently: girth (its arms are kept this much wider and further forward, in arm lengths)
GIRTH = {"ogre": 0.12, "troll": 0.08, "golem": 0.06, "minotaur": 0.05, "orc": 0.04, "demon": 0.04, "goblin": 0.05, "imp": 0.04, "gnome": 0.08}
REACH = {"man": 1.03, "goblin": 0.46, "imp": 0.20, "gnome": 0.28, "orc": 0.71, "troll": 1.18, "ogre": 1.31, "minotaur": 1.54, "skeleton": 0.77}   # m from the fist to the point of what it holds (monster_gear.json)

# ------------------------------------------------------------------ poses
NUM = {"hp": 3, "hr": 3, "tr": 3, "look": 3, "L": 5, "R": 5, "gl": 1, "gr": 1, "spin": 1}
GUARD = dict(hp=(0.0, -0.01, -0.085), hr=(5, 0, -24), tr=(9, 0, 6), look=(0, 3, 0), spin=0,
             L=(0.125, 0.17, 6, 0, 0), R=(0.165, -0.20, 44, 8, 0),
             rh=(0.22, 0.42, -0.50), rb=(0.34, 0.42, 0.84), rt=None, rf=None, rp=None, re=(0.75, -0.55, -0.55), gr=80,
             lh=(-0.22, 0.60, -0.22), lb=(-0.45, 0.55, 0.62), lp=None, le=(0.85, -0.1, -0.7), ls=(0.45, 0.85, 0.3), gl=45)
SHIELD = dict(lh=(-0.10, 0.50, 0.10), lb=(-0.20, 0.25, 1.0), ls=(0.10, 1.0, 0.10), le=(0.35, -0.1, -1.0), gl=80)   # a shield's long side lies along the forearm: hand up, elbow down


def out_v(side, v):
    """(out, forward, up) of one side -> the tool's axes"""
    sg = 1.0 if side == "L" else -1.0; v = np.asarray(v, float)
    return np.stack([v[..., 0] * sg, -v[..., 1], v[..., 2]], -1)


def trunk(B, p):
    """hips to chest and the collar bones, from the numbers: {bone: turn from rest}, {bone: joint}"""
    J = B.J; X = {}; O = {}
    n = len(p["hp"]); I = np.broadcast_to(np.eye(3), (n, 3, 3))
    X["root"] = I; O["root"] = np.zeros((n, 3))
    hp = np.stack([p["hp"][:, 0], -p["hp"][:, 1], p["hp"][:, 2]], -1) * B.lk
    Rs = ax_m("z", p["spin"][:, 0])
    X["hips"] = Rs @ ax_m("z", p["hr"][:, 2]) @ ax_m("x", p["hr"][:, 0]) @ ax_m("y", p["hr"][:, 1])
    O["hips"] = mv(Rs, J["hips"] * (1, 1, 0) + hp) + J["hips"] * (0, 0, 1)
    lean, side, tw = p["tr"].T
    for b, k in (("spine", 0.42), ("chest", 0.58)):
        X[b] = X[PAR[b]] @ ax_m("z", tw * k) @ ax_m("x", lean * k) @ ax_m("y", side * k)
        O[b] = O[PAR[b]] + mv(X[PAR[b]], J[b] - J[PAR[b]])
    return X, O


def collar(B, X, O, side, up, fwd):
    b = "clavicle." + side; sg = 1.0 if side == "L" else -1.0
    O[b] = O["chest"] + mv(X["chest"], B.J[b] - B.J["chest"])
    X[b] = X["chest"] @ ax_m("y", -sg * up) @ ax_m("z", -sg * fwd)
    u = "upper_arm." + side; O[u] = O[b] + mv(X[b], B.J[u] - B.J[b])


def collar_for(h):
    """a raised or reaching arm takes its shoulder with it"""
    r = lambda x: np.clip(x, 0, 1) ** 2 * (3 - 2 * np.clip(x, 0, 1))
    return 24 * r((h[..., 2] + 0.15) / 1.1) - 4 * r(-h[..., 2]), 16 * np.clip(h[..., 1], -0.5, 1)


def arm(B, X, O, p, side):
    """one arm reached to its place (the trunk's turns already in X, O)"""
    J = B.J; s = side.lower(); ua, fa, ha = ("%s.%s" % (n, side) for n in ("upper_arm", "forearm", "hand"))
    h = np.asarray(p[s + "h"], float); g = GIRTH.get(B.name, 0.0)
    near = np.clip(1.0 - np.maximum(h[:, 2], 0) * 1.6, 0, 1)                      # only where the belly is: hands below the shoulder
    h = h + np.stack([g * near * (1 - 0.6 * np.clip(-h[:, 1] * 3, 0, 1)), g * near * np.clip(h[:, 1] * 4, 0, 1), 0 * near], -1)
    up, fw = collar_for(h); collar(B, X, O, side, up, fw)
    l1 = np.linalg.norm(J[fa] - J[ua]); l2 = np.linalg.norm(J[ha] - J[fa])
    Rs = ax_m("z", p["spin"][:, 0]); way = lambda v: mv(Rs, out_v(side, np.broadcast_to(np.asarray(v, float), h.shape)))   # the numbers go with a body that turns on its feet
    d = way(h) * (l1 + l2); D = np.clip(np.linalg.norm(d, axis=-1), abs(l1 - l2) + 0.03 * B.ak, (l1 + l2) * 0.985); u = unit(d)
    e = ortho(way(p[s + "e"]), u); a = (l1 * l1 - l2 * l2 + D * D) / (2 * D); hh = np.sqrt(np.maximum(0, l1 * l1 - a * a))
    S = O[ua]; W = S + u * D[:, None]; back = np.array((0.0, 1.0, 0.0)); fore0 = unit(J[ha] - J[fa])   # at rest the elbow points back
    d0, th0, n0 = B.hand[side]; armed = side == "R" and p.get("rf") is None
    f = way(p["rf"] if side == "R" and not armed else p[s + "b"])
    E = S + u * a[:, None] + e * hh[:, None]; fore = unit(W - E); lie = frame(fore, e) @ T(frame(fore0, back))
    if armed:
        # the thumb lies on the inside of the elbow and the forearm rolls it up to 88 degrees either way: toward where the
        # weapon should stand, or toward rt; then the weapon comes as near to its line as the wrist can bring it
        n1 = -ortho(e, fore); n2 = np.cross(fore, n1); dot = lambda x, y: (x * y).sum(-1)
        c = f - dot(f, fore)[:, None] * fore + 0.12 * n1
        f = unit(f); lo = np.clip((B.sole + 0.02 + 0.07 * B.ak - W[:, 2]) / REACH.get(B.name, 0.3), -1, 0); low = f[:, 2] < lo      # a point comes down as far as the floor
        flat = unit(f[:, :2] + np.array((0.0, -1e-6))); f = np.where(low[:, None], np.concatenate([flat * np.sqrt(1 - lo * lo)[:, None], lo[:, None]], -1), f)
        rt = way(p["rt"]); c = c + 0.8 * (rt - dot(rt, fore)[:, None] * fore)
        az = np.clip(np.arctan2(dot(c, n2), dot(c, n1)), -1.53, 1.53)[:, None]; th = n1 * np.cos(az) + n2 * np.sin(az)
        at = np.clip(np.degrees(np.arctan2(dot(f, th), dot(f, fore))), GRIP + WRIST[0], GRIP + WRIST[1]); q = np.radians(at)[:, None]; r = np.radians(at - GRIP)[:, None]
        w = fore * np.cos(q) + th * np.sin(q); off = np.degrees(np.arccos(np.clip(dot(f, w), -1, 1))); g = np.minimum(off, FLEX); B.off = off - g
        h_ = fore * np.cos(r) + th * np.sin(r); Xh = frame(h_, -fore * np.sin(r) + th * np.cos(r)) @ T(frame(d0, th0))
        n = np.cross(w, f); n = n / np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-6) * np.sin(np.radians(g) / 2)[:, None]   # and the last of it by bending palm or back
        fl = to_m(np.concatenate([n, np.cos(np.radians(g) / 2)[:, None]], -1)); Xh = fl @ Xh; h_ = mv(fl, h_)
    else:
        # the hand carried on from the forearm, bent to where the fingers point, then rolled to the palm it was told
        m0 = mv(lie, d0); f = np.where(np.linalg.norm(f, axis=-1, keepdims=True) < 1e-6, m0, f); f = unit(f); c = np.cross(m0, f); w = 1 + (m0 * f).sum(-1); Xh = to_m(unit(np.concatenate([c, w[:, None]], -1))) @ lie; B.off = np.zeros(len(f)); h_ = f
        if p[s + "p"] is not None: Xh = frame(f, way(p[s + "p"])) @ T(frame(d0, n0))
    qh = to_q(T(lie) @ Xh); tw = np.concatenate([(qh[:, :3] @ fore0)[:, None] * fore0, qh[:, 3:]], -1); tw = unit(np.where(tw[:, 3:] < 0, -tw, tw))
    B.twist = np.degrees(2 * np.arctan2((tw[:, :3] * fore0).sum(-1), tw[:, 3]))
    X[ua] = frame(E - S, e) @ T(frame(J[fa] - J[ua], back)); O[fa] = E; O[ha] = W; X[ha] = Xh
    half = unit(tw + np.array((0, 0, 0, 1.0))); X[fa] = lie @ to_m(half)           # half the hand's roll is the forearm's, so sleeves don't wring
    if p.get(s + "s") is not None:                                                 # a shield on the forearm: turn the forearm so it faces the foe
        X[fa] = frame(fore, way(p[s + "s"])) @ T(frame(np.broadcast_to(fore0, E.shape), np.array((0.65, -0.56, 0.52))))
    B.bend = np.degrees(np.arccos(np.clip((fore * h_).sum(-1), -1, 1)))


def legs(B, X, O, p):
    """both legs, feet on their marks: the heel comes up by itself when the leg can't reach"""
    J = B.J; short = np.zeros(len(p["hp"]))
    Rs = ax_m("z", p["spin"][:, 0])
    for side, sg in (("L", 1.0), ("R", -1.0)):
        th, sh, ft, to = ("%s.%s" % (n, side) for n in ("thigh", "shin", "foot", "toe"))
        out, fw, yaw, heel, up = p[side].T; heel = heel.copy()
        O[th] = O["hips"] + mv(X["hips"], J[th] - J["hips"]); l1 = np.linalg.norm(J[sh] - J[th]); l2 = np.linalg.norm(J[ft] - J[sh])
        Yw = Rs @ ax_m("z", sg * yaw)
        flat = mv(Rs, np.stack([sg * out * B.lk, -fw * B.lk, 0 * up], -1)) + np.stack([0 * up, 0 * up, J[ft][2] + up * B.lk], -1)
        r = J[to] - J[ft]; ball = flat + mv(Yw, r)
        reach = (l1 + l2) * 0.992
        for it in range(40):
            Xf = Yw @ ax_m("x", heel); A = ball - mv(Xf, r); far = np.linalg.norm(A - O[th], axis=-1) > reach
            if not far.any() or it == 39: break
            heel = np.where(far & (heel < 68), heel + 2.0, heel)
        dv = A - O[th]; D = np.linalg.norm(dv, axis=-1); short = np.maximum(short, D - reach); u = unit(dv); D = np.minimum(D, reach)
        pole = mv(Yw, np.array((sg * 0.10, -1.0, 0.0))) * 0.65 + mv(X["hips"], np.array((sg * 0.12, -1.0, 0.0))) * 0.35
        e = ortho(pole, u); a = (l1 * l1 - l2 * l2 + D * D) / (2 * D); hh = np.sqrt(np.maximum(0, l1 * l1 - a * a))
        K = O[th] + u * a[:, None] + e * hh[:, None]; A2 = O[th] + u * D[:, None]; fwd = np.array((0.0, -1.0, 0.0))
        X[th] = frame(K - O[th], e) @ T(frame(J[sh] - J[th], fwd)); X[sh] = frame(A2 - K, e) @ T(frame(J[ft] - J[sh], fwd))
        O[sh] = K; O[ft] = A2; X[ft] = Xf; O[to] = O[ft] + mv(Xf, r)
        X[to] = Yw @ ax_m("x", np.where(up > 0.005, heel * 0.6, 0.0))
    return short


def solve(B, p, arms=None):
    """every bone's turn (3x3, from rest) and joint for rows of numbers p; arms: the arms' own turns, if already known"""
    X, O = trunk(B, p)
    n = len(p["hp"])
    for side in "LR":
        if arms is None: arm(B, X, O, p, side)
        else:
            up, fw = arms["c" + side].T; collar(B, X, O, side, up, fw)
            for b in ("upper_arm", "forearm", "hand"):
                b = "%s.%s" % (b, side); X[b] = X[PAR[b]] @ to_m(unit(arms[b]))
                if b[0] != "u": O[b] = O[PAR[b]] + mv(X[PAR[b]], B.J[b] - B.J[PAR[b]])
        g = p["g" + side.lower()][:, 0]
        d0, th0, n0 = B.hand[side]; close = lambda k: about(np.cross(d0, n0), g * k)       # fingers close toward the palm, the thumb over them
        X["fingers." + side] = X["hand." + side] @ close(1.0); X["thumb." + side] = X["hand." + side] @ about(d0 * (1 if side == "L" else -1), -0.35 * g) @ close(0.35)
    # the face: turned to where it looks whatever the body does, as far as a neck goes
    yaw, pit, tilt = p["look"].T; want = ax_m("z", p["spin"][:, 0]) @ ax_m("z", yaw) @ ax_m("x", pit) @ ax_m("y", tilt)
    rel = T(X["chest"]) @ want; ang = np.degrees(np.arccos(np.clip((np.trace(rel, axis1=-2, axis2=-1) - 1) / 2, -1, 1)))
    rel = power(rel, np.where(ang > 72, 72 / np.maximum(ang, 1e-6), 1.0)); half = power(rel, 0.42)
    X["neck"] = X["chest"] @ half; X["head"] = X["chest"] @ rel
    short = legs(B, X, O, p)
    for b in ORDER:
        if b not in O: O[b] = O[PAR[b]] + mv(X[PAR[b]], B.J[b] - B.J[PAR[b]])
    return X, O, short


# ------------------------------------------------------------------ clips
CLIPS = {}      # name -> {len, loop, raise, hit, stop, v, note, keys: [(t, pose)] or f: t -> pose}
LEAD = {"hp": 0.05, "hr": 0.055, "tr": 0.032, "arm": 0.012, "fore": 0.004, "hand": 0.0}   # s ahead of the hand in a blow


def clip(name, end, keys, note, **kw):
    """keys: [(t, {what changes})], from the guard and back to it"""
    base = kw.pop("base", GUARD); row = []; cur = dict(base); cur["k"] = 1.0
    for t, ch in keys:
        cur = dict(cur); cur["k"] = 1.0; cur.update(ch); row.append((t, cur))
    CLIPS[name] = dict(len=end, loop=False, note=note, keys=row, **kw)


def loop(name, period, f, note, **kw):
    CLIPS[name] = dict(len=period, loop=True, note=note, f=f, **kw)


def hermite(ts, V, K, t, mono=True):
    """V (keys x n) through its keys; K 0 = a dead stop. mono: a number that turns round at a key stops there (no overshoot)"""
    V = np.asarray(V, float); n = len(ts); M = np.zeros_like(V)
    for i in range(1, n - 1):
        a = (V[i] - V[i - 1]) / (ts[i] - ts[i - 1]); b = (V[i + 1] - V[i]) / (ts[i + 1] - ts[i]); w = (ts[i + 1] - ts[i]) / (ts[i + 1] - ts[i - 1])
        m = a * w + b * (1 - w)
        if mono: m = np.where(a * b <= 0, 0.0, np.sign(m) * np.minimum(np.abs(m), 3 * np.minimum(np.abs(a), np.abs(b))))
        M[i] = m * K[i]
    i = np.clip(np.searchsorted(ts, t, "right") - 1, 0, n - 2); h = (ts[i + 1] - ts[i]); u = np.clip((t - ts[i]) / h, 0, 1)[:, None]; h = h[:, None]
    return (2 * u ** 3 - 3 * u ** 2 + 1) * V[i] + (u ** 3 - 2 * u ** 2 + u) * h * M[i] + (-2 * u ** 3 + 3 * u ** 2) * V[i + 1] + (u ** 3 - u ** 2) * h * M[i + 1]


def tip(B, X, O):
    """a point out along the weapon in the right fist"""
    d0, th0, n0 = B.hand["R"]; q = math.radians(GRIP); return O["hand.R"] + mv(X["hand.R"], d0 * math.cos(q) + th0 * math.sin(q)) * 0.6 * B.ak


MAN = []


def whip(c, t):
    """a blow gathers speed all the way from the raise (c["top"]: from later, for a leap), is fastest as it lands and runs out in the follow-through: the
    times to read its keys at, measured once from how far the weapon (or the hand, c["hand"]) travels on the man"""
    if "whip" not in c:
        a, h = c.get("top", c["raise"]), c["hit"]; e = c.get("round") or min(k[0] for k in c["keys"] if k[0] > h + 0.01); c["whip"] = None
        ts = np.linspace(a, e, 121); B = MAN[0] if MAN else MAN.append(Body("man")) or MAN[0]; X, O, _ = motion(B, c, ts); P = O[c["hand"]] if "hand" in c else tip(B, X, O)
        S = np.concatenate([[0], np.cumsum(np.maximum(np.linalg.norm(np.diff(P, axis=0), axis=-1), 1e-5))]); H = np.interp(h, ts, S); D2 = S[-1] - H; T1, T2 = h - a, e - h
        ve = min((S[-1] - S[-9]) / (ts[-1] - ts[-9]), 0.45 * D2 / T2); vh = max(2.1 * H / T1, 1.7 * D2 / T2); p = vh * T1 / H - 1; q = (vh - ve) * T2 / (D2 - ve * T2) - 1
        u = np.clip((ts - a) / T1, 0, 1); w = np.clip((ts - h) / T2, 0, 1)
        go = np.where(ts <= h, H * u ** (p + 1), H + ve * w * T2 + (vh - ve) * T2 / (q + 1) * (1 - (1 - w) ** (q + 1)))
        if "round" in c:                                                              # a turn on its feet: one even speed all the way round
            vh = D2 / (T2 - 0.05); p = max(0.15, vh * T1 / H - 1); x = np.maximum(0, ts - (e - 0.10)); go = np.where(ts <= h, H * u ** (p + 1), H + vh * (ts - h - x * x / 0.20))
        c["whip"] = (ts, np.interp(go, S, ts))
    if c["whip"] is None: return t
    ts, to = c["whip"]; return np.where((t > ts[0]) & (t < ts[-1]), np.interp(t, ts, to), t)


def motion(B, c, t):
    """a clip solved for a body at the times t: turns, joints and how short a leg fell"""
    n = len(t)
    if "raise" in c: t = whip(c, np.asarray(t, float))
    if "f" in c:
        P = [c["f"]((x / c["len"]) % 1.0) for x in t]; p = {k: np.array([np.atleast_1d(np.array(q[k], float))[:NUM[k]] if NUM[k] > 1 else [q[k]] for q in P], float) for k in NUM}
        for k in ("rh", "rb", "re", "lh", "lb", "le"): p[k] = np.array([q[k] for q in P], float)
        p["rt"] = np.array([q["rt"] or (0, 0, 0) for q in P], float)
        for k in ("rp", "lp", "ls", "rf"): p[k] = None if P[0][k] is None else np.array([q[k] for q in P], float)
        return solve(B, p)
    ts = np.array([k[0] for k in c["keys"]], float); K = [k[1] for k in c["keys"]]; ks = np.array([k["k"] for k in K], float)
    # in a blow the big parts run ahead of the hand; still at the raise
    ld = np.zeros(n)
    if "raise" in c:
        a, h = c["raise"], c["hit"]; g = c.get("off", a); u = np.clip((t - g) / max(1e-3, (h - g) * 0.55), 0, 1); v = np.clip((c.get("open", h + 0.3) - t) / 0.18, 0, 1)
        ld = (u * u * (3 - 2 * u)) * (v * v * (3 - 2 * v))
    at = lambda k: t + LEAD[k] * ld
    p = {}
    for k in NUM: p[k] = hermite(ts, [np.atleast_1d(np.array(q[k], float)) for q in K], ks, at(k) if k in LEAD else t)
    # the arms are placed at the keys and swing between them about their own joints, so a blow travels in an arc
    kp = {k: np.array([np.atleast_1d(np.array(q[k], float)) for q in K]) for k in NUM}
    X, O = trunk(B, kp); arms = {}
    for side in "LR":
        s = side.lower()
        R = {b: [] for b in ("upper_arm", "forearm", "hand")}; cl = []; B.log = getattr(B, "log", [])
        for i, q in enumerate(K):
            one = {s + x: np.array([q[s + x]], float) for x in ("h", "b", "e")}; one[s + "p"] = None if q[s + "p"] is None else np.array([q[s + "p"]], float); one["rt"] = np.array([q["rt"] or (0, 0, 0)], float); one["spin"] = np.array([[q["spin"]]], float); one["rf"] = None if q["rf"] is None else np.array([q["rf"]], float)
            one["ls"] = None if side == "R" or q["ls"] is None else np.array([q["ls"]], float)
            Xi = {b: X[b][i:i + 1] for b in ("chest",)}; Oi = {b: O[b][i:i + 1] for b in ("chest",)}; arm(B, Xi, Oi, one, side)
            for b in R: R[b].append((T(Xi[PAR[b + "." + side]]) @ Xi[b + "." + side])[0])
            up, fw = collar_for(np.array([q[s + "h"]], float)); cl.append((up[0], fw[0])); B.log.append((ts[i], side, float(B.twist[0]), float(B.bend[0]), float(B.off[0])))
        arms["c" + side] = hermite(ts, cl, ks, at("tr"))
        for b, l in (("upper_arm", "arm"), ("forearm", "fore"), ("hand", "hand")): arms[b + "." + side] = hermite(ts, one_side(to_q(np.array(R[b]))), ks, at(l), mono=False)
    return solve(B, p, arms)


def local(X):
    """each bone's own turn (about the armature's axes at rest, carried by its parents) as quaternions"""
    return {b: to_q(X[b] if b == "root" else T(X[PAR[b]]) @ X[b]) for b in ORDER}


# ------------------------------------------------------------------ writing keys
def cubic(ts, Q, t, wrap):
    """what Godot's cubic keys give at the times t (Barry-Goldman)"""
    n = len(ts); per = wrap or 0.0; j = np.arange(-1, n + 2)
    if wrap: Tx = np.concatenate([[ts[-1] - per], ts, [per + ts[0], per + ts[1 % n]]]); V = np.concatenate([Q[-1:], Q, Q[:1], Q[1 % n:1 % n + 1]])
    else: Tx = np.concatenate([[ts[0]], ts, [ts[-1], ts[-1]]]); V = np.concatenate([Q[:1], Q, Q[-1:], Q[-1:]])
    if V.shape[1] == 4: V = one_side(V)
    i = np.clip(np.searchsorted(Tx[1:], t, "right"), 1, len(Tx) - 3)
    a, b, c, d = V[i - 1], V[i], V[i + 1], V[i + 2]; ta, tb, tc, td = Tx[i - 1], Tx[i], Tx[i + 1], Tx[i + 2]
    def le(x, y, u): return x + (y - x) * u[:, None]
    def dv(x, y, z): return np.where(np.abs(y) < 1e-9, z, x / np.where(np.abs(y) < 1e-9, 1, y))
    a1 = le(a, b, dv(t - ta, tb - ta, 0.0)); a2 = le(b, c, dv(t - tb, tc - tb, 0.5)); a3 = le(c, d, dv(t - tc, td - tc, 1.0))
    b1 = le(a1, a2, dv(t - ta, tc - ta, 0.0)); b2 = le(a2, a3, dv(t - tb, td - tb, 1.0)); r = le(b1, b2, dv(t - tb, tc - tb, 0.5))
    return unit(r) if V.shape[1] == 4 else r


def bake(B, c, times=None, tol=1.6, tol_m=0.006, most=40):
    """the fewest keys that keep Godot's curve within tol degrees and tol_m metres of the solved motion"""
    L = c["len"]; n = int(round(L * HZ)); t = np.arange(n + (0 if c["loop"] else 1)) / HZ
    X, O, short = motion(B, c, t); Q = local(X); hp = O["hips"] - B.J["hips"]
    names = [b for b in ORDER if b != "root"]; q = {b: one_side(Q[b]) for b in names}
    if times is None:
        marks = [0.0] + [k[0] for k in c.get("keys", [])] + ([] if c["loop"] else [L]); idx = sorted({min(len(t) - 1, int(round(x * HZ))) for x in marks} | (set(range(0, n, max(1, n // 6))) if c["loop"] else set()))
        W = {b: 1.0 for b in names}; W.update({b: 0.35 for b in names if b.startswith(("fingers", "thumb", "toe"))})
        while len(idx) < most:
            ts = t[idx]; err = np.zeros(len(t))
            for b in names: err = np.maximum(err, W[b] * np.degrees(2 * np.arccos(np.clip(np.abs((cubic(ts, q[b][idx], t, L if c["loop"] else 0) * q[b]).sum(-1)), 0, 1))) / tol)
            err = np.maximum(err, np.linalg.norm(cubic(ts, hp[idx], t, L if c["loop"] else 0) - hp, axis=-1) / (tol_m * B.lk))
            err[idx] = 0
            for i in idx: err[max(0, i - 1):i + 2] = 0                               # keys at least two samples apart
            if err.max() < 1.0: break
            idx = sorted(set(idx) | {int(err.argmax())})
        times = t[idx]
    idx = [min(len(t) - 1, int(round(x * HZ))) for x in times]
    return [{"t": round(float(t[i]), 4), "q": {b: [round(float(v), 4) for v in q[b][i]] for b in names if abs(q[b][i][3]) < 0.999995}, "hips": [round(float(v), 4) for v in hp[i]]} for i in idx], times, float(short.max())


# ================================================================== the moves
# ------------------------------------------------------------------ stances
def breath(t, k=1.0): return math.sin(t * math.tau) * k


def guard_f(base, shift=0.014, k=1.0):
    def f(t):
        s, c = math.sin(t * math.tau), math.cos(t * math.tau); q = {a: (tuple(v) if isinstance(v, tuple) else v) for a, v in base.items()}
        add = lambda key, d: q.__setitem__(key, tuple(a + b for a, b in zip(q[key], d)))
        add("hp", (shift * s, 0.012 * c * k, -0.010 * (1 + math.sin(2 * t * math.tau)) * k)); add("hr", (0.6 * c, 1.2 * s, 2.0 * s)); add("tr", (1.4 * math.sin(t * math.tau + 0.6) * k, -1.5 * s, -1.5 * s))
        add("rh", (0.0, 0.02 * s, 0.022 * math.sin(t * math.tau + 1.2) * k)); add("lh", (0.0, 0.015 * c, 0.02 * math.sin(t * math.tau + 0.9) * k)); add("rb", (0.05 * s, 0.05 * c, 0.0))
        return q
    return f


loop("guard", 2.0, guard_f(GUARD), "on guard: knees bent, weapon ready, the left hand up")
loop("guard_shield", 2.0, guard_f(dict(GUARD, **SHIELD)), "on guard behind a shield on the left arm")
BIG = dict(GUARD, hp=(0.0, 0.0, -0.075), hr=(8, 0, -6), tr=(22, 0, 2), look=(0, 5, 0), L=(0.25, 0.09, 18, 0, 0), R=(0.26, -0.09, 26, 0, 0),
           rh=(0.36, 0.20, -0.86), rb=(0.16, 0.74, -0.64), re=(0.9, -0.5, 0), lh=(0.38, 0.22, -0.86), lb=(0.05, 0.45, -0.88), lp=None, le=(0.9, -0.5, 0), ls=(0.9, 0.4, 0), gl=60)
loop("guard_big", 3.0, guard_f(BIG, shift=0.026, k=1.9), "a heavy body on guard: wide feet, hanging arms, slow breath")


# ------------------------------------------------------------------ steps (always facing the foe: the feet never cross)
def stepper(base, way, A, per, sf=0.56, lift=0.055, bob=0.014, sway=0.02, lean=None, arms=1.0):
    """guarded steps toward way (left, forward): each foot swings about its own place, planted for sf of the cycle and
    sliding back at one even speed while it is down"""
    def foot(u):
        if u < sf: s = u / sf; return A - 2 * A * s, 0.0, 16 * max(0.0, s - 0.72) / 0.28
        s = (u - sf) / (1 - sf); m = -2 * A * (1 - sf) / sf; h = math.sin(math.pi * s)
        z = -(2 * s ** 3 - 3 * s * s + 1) * A + (s ** 3 - 2 * s * s + s) * m + (-2 * s ** 3 + 3 * s * s) * A + (s ** 3 - s * s) * m
        return z, lift * h ** 1.3, 16 * (1 - s) ** 2 + 6 * h
    def f(t):
        q = dict(base); w = t * math.tau
        for k, u, sg in (("L", t % 1.0, 1.0), ("R", (t + 0.5) % 1.0, -1.0)):
            z, up, heel = foot(u); o, fw, yw, h0, _ = base[k]; q[k] = (o + sg * way[0] * z, fw + way[1] * z, yw, max(heel, 0.5 * h0 if up else 0.0), up)
        s1, c1 = math.sin(w), math.cos(w); add = lambda key, d: q.__setitem__(key, tuple(a + b for a, b in zip(q[key], d)))
        add("hp", (sway * s1, 0.0, -bob * (1 + math.cos(2 * w + 0.5)))); add("hr", (0.8 * math.sin(2 * w), -1.8 * s1, 4 * c1 * way[1])); add("tr", (1.5 * math.sin(2 * w + 0.8), 2.2 * s1, -5 * c1 * way[1]))
        if lean: add("hr", (lean[0], lean[1], 0)); add("tr", (lean[0], lean[1], 0))
        k = arms; add("rh", (0.01 * s1 * k, 0.03 * c1 * k, 0.035 * math.sin(2 * w + 1.4) * k)); add("lh", (0.0, -0.025 * c1 * k, 0.03 * math.sin(2 * w + 1.1) * k)); add("rb", (0.05 * s1 * k, 0.09 * math.sin(2 * w + 2.0) * k, 0.0))
        return q
    return f, round(2 * A / (sf * per), 3)


def steps(name, base, way, A, per, note, **kw):
    f, v = stepper(base, way, A, per, **kw); loop(name, per, f, note, v=v)


SQUARE = dict(GUARD, L=(0.18, 0.13, 10, 0, 0), R=(0.20, -0.15, 40, 0, 0))
steps("step_f", GUARD, (0, 1), 0.17, 0.62, "a guarded step in, the left foot always leading", lean=(2, 0))
steps("step_b", GUARD, (0, -1), 0.16, 0.62, "a guarded step back, eyes on the foe", lean=(-3, 0))
steps("step_l", SQUARE, (1, 0), 0.15, 0.60, "circling to its left, always facing", lean=(0, 1.5), sway=0.012)
steps("step_r", SQUARE, (-1, 0), 0.15, 0.60, "circling to its right, always facing", lean=(0, -1.5), sway=0.012)


def stalk(t):
    """a slow, heavy, low walk: the weapon hangs, the head stays level"""
    A, sf, w = 0.29, 0.60, t * math.tau; q = dict(GUARD); s1, c1 = math.sin(w), math.cos(w)
    for k, u in (("L", t % 1.0), ("R", (t + 0.5) % 1.0)):
        if u < sf: s = u / sf; z, up, heel = A - 2 * A * s, 0.0, 30 * max(0.0, s - 0.66) / 0.34
        else:
            s = (u - sf) / (1 - sf); m = -2 * A * (1 - sf) / sf; h = math.sin(math.pi * s)
            z = -(2 * s ** 3 - 3 * s * s + 1) * A + (s ** 3 - 2 * s * s + s) * m + (-2 * s ** 3 + 3 * s * s) * A + (s ** 3 - s * s) * m; up = 0.085 * h ** 1.2; heel = 30 * (1 - s) ** 1.5 - 10 * math.sin(math.pi * s) * s
        q[k] = (0.12, z - 0.02, 9, heel, up)
    q["hp"] = (0.030 * s1, 0.0, -0.105 - 0.018 * (1 + math.cos(2 * w + 0.4))); q["hr"] = (9, -2.2 * s1, 7 * c1); q["tr"] = (17 + 2 * math.sin(2 * w + 0.8), 4.0 * s1, -13 * c1); q["look"] = (0, 6, 0)
    q.update(rh=(0.22, 0.10 + 0.10 * c1, -0.84), rb=(0.10, 0.66 + 0.10 * c1, -0.72), re=(0.7, -0.7, -0.1), lh=(0.20, 0.22 - 0.16 * c1, -0.80), lb=(0.0, 0.45, -0.9), le=(0.8, -0.6, -0.1), ls=(0.8, 0.6, 0.0), gl=55)
    return q


loop("stalk", 1.30, stalk, "a slow, low, heavy walk forward: patrolling, closing in", v=round(2 * 0.29 / (0.60 * 1.30), 3))


# ------------------------------------------------------------------ attacks: raise is the pose the game holds, hit the contact
REST = dict(GUARD)       # every attack ends where it began
def back(t, **kw): return (t, dict(REST, k=0, **kw))


ARMF = dict(lh=(0.10, 0.70, -0.30), lb=(-0.15, 0.80, 0.55), le=(0.6, -0.2, -0.8), ls=(0.15, 1.0, 0.1))   # the left arm held out before it, for balance or behind a shield
clip("swipe_r", 1.30, [
    (0.0, dict(k=0)),
    (0.34, dict(k=0, hp=(-0.05, -0.05, -0.11), hr=(2, -2, -42), tr=(3, -5, -22), rh=(0.80, -0.26, 0.10), rb=(0.72, -0.62, 0.30), rp=None, look=(4, 4, 4), L=(0.13, 0.18, 4, 0, 0), R=(0.18, -0.21, 50, 0, 0), **ARMF, re=(0.5, -0.25, -0.87), rt=None)),
    (0.42, dict(hp=(-0.01, 0.03, -0.125), hr=(6, 0, -14), tr=(8, 0, -14), rh=(0.66, 0.42, 0.14), rb=(0.86, 0.36, 0.34), re=(0.87, -0.25, -0.5), rt=None)),
    (0.50, dict(hp=(0.03, 0.09, -0.13), hr=(8, 2, 6), tr=(12, 2, 8), rh=(0.02, 0.90, -0.06), rb=(0.10, 0.99, 0.0), lh=(0.20, 0.40, -0.45), R=(0.17, -0.20, 22, 22, 0), re=(0.71, -0.25, -0.71), rt=(0, 0, 1))),
    (0.66, dict(hp=(0.05, 0.12, -0.14), hr=(10, 4, 24), tr=(18, 6, 26), rh=(-0.72, 0.52, -0.34), rb=(-0.93, 0.22, -0.28), lh=(0.42, -0.10, -0.55), lb=(0.2, 0.3, -0.9), ls=(1, 0.2, 0.1), look=(-4, 12, 0), re=(0.5, -0.25, -0.87), rt=(0, 0, 1))),
    (0.86, dict(k=0.3, hp=(0.05, 0.13, -0.17), hr=(14, 4, 22), tr=(24, 7, 24), rh=(-0.60, 0.42, -0.62), rb=(-0.60, 0.35, -0.72), look=(-2, 26, 0), re=(0.5, -0.25, -0.87), rt=None)),
    (1.02, dict(k=0.3, hp=(0.045, 0.11, -0.165), hr=(13, 3, 16), tr=(22, 5, 18), look=(0, 22, 0), re=(0.5, -0.25, -0.87), rt=None)),
    back(1.30)], "a quick cut from its right to its left", **{"raise": 0.34, "hit": 0.50, "open": 0.90, "stop": True})

clip("swipe_l", 1.25, [
    (0.0, dict(k=0)),
    (0.34, dict(k=0, hp=(0.05, -0.02, -0.12), hr=(6, 3, 16), tr=(10, 8, 34), rh=(-0.78, 0.18, 0.08), rb=(-0.66, -0.52, 0.54), look=(-4, 6, -5), lh=(0.30, -0.12, -0.70), lb=(0.1, 0.6, -0.75), ls=(1, 0.3, 0.1), R=(0.17, -0.20, 26, 14, 0), re=(0.26, -0.25, -0.97), rt=None)),
    (0.42, dict(hp=(0.02, 0.05, -0.13), hr=(7, 0, 2), tr=(10, 2, 18), rh=(-0.32, 0.76, 0.06), rb=(-0.70, 0.62, 0.36), re=(0.26, -0.25, -0.97), rt=(0, -1, 0))),
    (0.50, dict(hp=(0.0, 0.09, -0.13), hr=(7, -2, -12), tr=(10, -2, -4), rh=(0.16, 0.90, 0.0), rb=(-0.10, 1.0, 0.04), lh=(0.35, -0.15, -0.66), re=(0.26, -0.25, -0.97), rt=None)),
    (0.66, dict(hp=(-0.04, 0.09, -0.13), hr=(8, -4, -34), tr=(12, -8, -28), rh=(0.88, 0.26, 0.02), rb=(0.95, -0.18, 0.18), look=(4, 8, 4), R=(0.17, -0.20, 44, 0, 0), re=(0.26, -0.25, -0.97), rt=(0, 1, 0))),
    (0.84, dict(k=0.3, hp=(-0.05, 0.10, -0.165), hr=(12, -5, -32), tr=(20, -9, -26), rh=(0.82, 0.06, -0.40), rb=(0.80, -0.10, -0.58), look=(6, 22, 6), re=(0.87, -0.25, -0.5), rt=None)),
    (0.98, dict(k=0.3, hp=(-0.04, 0.08, -0.155), hr=(11, -4, -30), tr=(18, -7, -18), look=(4, 18, 3), re=(0.97, -0.25, -0.26), rt=None)),
    back(1.25)], "the backhand that follows on from swipe_r", **{"raise": 0.34, "hit": 0.50, "open": 0.88, "stop": True})

clip("stab", 1.25, [
    (0.0, dict(k=0)),
    (0.34, dict(k=0, hp=(-0.03, -0.11, -0.09), hr=(-2, 0, -50), tr=(-3, -3, -22), rh=(0.34, -0.36, 0.02), rb=(-0.14, 1.0, 0.0), rp=None, look=(0, 3, 0),
                  lh=(0.16, 0.90, -0.26), lb=(-0.1, 0.92, 0.4), lp=None, ls=(0.1, 1, 0.1), gl=15, L=(0.10, 0.22, 2, 0, 0), R=(0.15, -0.24, 62, 0, 0), re=(-0.09, -0.25, -1), rt=(0, 1, 0), le=(0.5, -0.25, -0.87))),
    (0.42, dict(hp=(-0.01, 0.05, -0.12), hr=(5, 0, -20), tr=(6, 0, -2), rh=(0.20, 0.30, -0.02), rb=(-0.05, 1.0, 0.0), lh=(0.10, 0.60, -0.25), re=(0.5, -0.25, -0.87), rt=(-1, 0, 0.2), le=(0.5, -0.25, -0.87))),
    (0.48, dict(hp=(0.0, 0.17, -0.14), hr=(9, 0, 6), tr=(12, 0, 24), rh=(-0.06, 0.95, -0.08), rb=(0.0, 1.0, 0.0), lh=(0.30, 0.40, -0.50), lb=(0, 0, 0), lp=None, ls=(1, 0, 0), gl=60, R=(0.15, -0.24, 30, 34, 0), L=(0.11, 0.26, 4, 0, 0), re=(0.5, -0.25, -0.87), rt=(0, 0, -1), le=(0.26, -0.25, -0.97))),
    (0.62, dict(hp=(0.01, 0.20, -0.16), hr=(12, 0, 12), tr=(18, 0, 30), rh=(-0.08, 0.94, -0.16), rb=(0.0, 1.0, -0.06), lh=(0.46, 0.12, -0.62), look=(0, 10, 0), re=(0.17, -0.25, -0.98), rt=(0, 0, -1), le=(0.6, 0, -0.8))),
    (0.82, dict(k=0.3, hp=(0.01, 0.20, -0.20), hr=(16, 0, 12), tr=(28, 2, 26), rh=(-0.10, 0.70, -0.52), rb=(-0.05, 0.72, -0.70), look=(0, 28, 0), re=(0.5, -0.25, -0.87), rt=None, le=(0.6, 0, -0.8))),
    (0.96, dict(k=0.3, hp=(0.01, 0.17, -0.19), hr=(15, 0, 8), tr=(25, 2, 20), look=(0, 24, 0), re=(0.5, -0.25, -0.87), rt=None, le=(0.6, 0, -0.8))),
    back(1.25)], "a straight thrust from the shoulder", **{"raise": 0.34, "hit": 0.48, "open": 0.86, "stop": True})

clip("chop", 1.15, [
    (0.0, dict(k=0)),
    (0.30, dict(k=0, hp=(0.0, -0.05, -0.05), hr=(0, 0, -16), tr=(0, -3, -14), rh=(0.36, 0.20, 0.40), rb=(0.10, -0.16, 1.0), rp=None, look=(0, 4, 0), lh=(-0.05, 0.50, -0.50), lb=(-0.6, 0.7, 0.2), ls=(0.1, 1, 0.1), re=(0.26, -0.25, -0.97), rt=None, le=(0.9, -0.2, -0.4))),
    (0.38, dict(hp=(0.0, 0.03, -0.09), hr=(6, 0, -8), tr=(10, 0, -2), rh=(0.16, 0.66, 0.34), rb=(0.0, 0.55, 0.80), re=(0.87, -0.25, -0.5), rt=(0, 0, 1), le=(0.71, -0.25, -0.71))),
    (0.44, dict(hp=(0.0, 0.09, -0.13), hr=(12, 0, 0), tr=(18, 0, 8), rh=(-0.04, 0.92, -0.14), rb=(0.0, 0.98, 0.10), lh=(0.14, 0.24, -0.66), lb=(-0.2, 0.7, -0.5), R=(0.17, -0.20, 34, 16, 0), re=(0.87, -0.25, -0.5), rt=None, le=(0.5, -0.25, -0.87))),
    (0.58, dict(hp=(0.0, 0.12, -0.18), hr=(18, 0, 4), tr=(28, 0, 14), rh=(-0.10, 0.66, -0.66), rb=(0.0, 0.72, -0.66), look=(0, 16, 0), re=(0.17, -0.25, -0.98), rt=None, le=(0.9, -0.2, -0.4))),
    (0.76, dict(k=0.3, hp=(0.0, 0.12, -0.20), hr=(20, 0, 4), tr=(32, 0, 14), rh=(-0.08, 0.56, -0.74), rb=(0.0, 0.62, -0.78), look=(0, 30, 0), re=(0.17, -0.25, -0.98), rt=None, le=(0.9, -0.2, -0.4))),
    (0.90, dict(k=0.3, hp=(0.0, 0.10, -0.18), hr=(18, 0, 2), tr=(28, 0, 10), look=(0, 24, 0), re=(0.17, -0.25, -0.98), rt=None, le=(0.9, -0.2, -0.4))),
    back(1.15)], "a short downward blow", **{"raise": 0.30, "hit": 0.44, "open": 0.80, "stop": True})

clip("heavy_over", 1.90, [
    (0.0, dict(k=0)),
    (0.26, dict(hp=(0.0, 0.02, -0.14), hr=(10, 0, -16), tr=(14, 0, -4), rh=(-0.10, 0.62, 0.10), rb=(-0.1, 0.5, 0.86), lh=(-0.34, 0.60, 0.0), lb=(0.1, 0.5, 0.86), gl=80)),
    (0.52, dict(k=0, hp=(0.0, -0.09, 0.0), hr=(-7, 0, -10), tr=(-20, 0, -4), rh=(-0.26, -0.02, 0.90), rb=(-0.02, -0.72, 0.62), rp=None, lh=(-0.34, 0.0, 0.82), lb=(0.0, -0.7, 0.7), lp=None, ls=(0.6, 1, 0.3), look=(0, 12, 0), L=(0.14, 0.15, 8, 0, 0), R=(0.17, -0.18, 34, 14, 0), re=(0.9, 0.4, -0.2), rt=None, le=(0.97, -0.25, -0.26))),
    (0.61, dict(hp=(0.0, 0.03, -0.09), hr=(8, 0, -6), tr=(8, 0, 0), rh=(-0.26, 0.52, 0.72), rb=(0.0, 0.05, 1.0), lh=(-0.34, 0.50, 0.66), lb=(0, 0.1, 1.0), re=(0.5, -0.25, -0.87), rt=(1, 0, 0.2), le=(0.9, 0, -0.4))),
    (0.69, dict(hp=(0.0, 0.14, -0.24), hr=(22, 0, -2), tr=(34, 0, 2), rh=(-0.26, 0.90, -0.14), rb=(0.0, 0.98, -0.06), lh=(-0.36, 0.84, -0.22), lb=(0, 0.95, -0.3), look=(0, 14, 0), L=(0.14, 0.24, 8, 0, 0), R=(0.17, -0.20, 34, 30, 0), re=(0.5, -0.25, -0.87), rt=None, le=(0.87, -0.25, -0.5))),
    (0.80, dict(k=0.4, hp=(0.0, 0.16, -0.34), hr=(30, 0, 0), tr=(46, 0, 2), rh=(-0.26, 0.60, -0.70), rb=(0.0, 0.86, -0.50), lh=(0.34, 0.46, -0.62), lb=(0, 0, 0), ls=(1, 0.3, 0.1), look=(0, 30, 0), re=(0.17, -0.25, -0.98), rt=None, le=(0.87, -0.25, -0.5))),
    (1.02, dict(k=0.2, hp=(0.0, 0.15, -0.33), hr=(30, 0, 0), tr=(44, 0, 2), look=(0, 44, 0), lh=(0.40, 0.36, -0.66), re=(0.17, -0.25, -0.98), rt=None, le=(0.5, -0.25, -0.87))),
    (1.36, dict(k=0.3, hp=(0.0, 0.13, -0.31), hr=(28, 1, 0), tr=(41, 1, 2), look=(0, 38, 0), re=(0.17, -0.25, -0.98), rt=None, le=(0.5, -0.25, -0.87))),
    (1.62, dict(hp=(0.0, 0.04, -0.18), hr=(14, 0, -10), tr=(22, 0, 4), rh=(0.0, 0.52, -0.62), rb=(-0.06, 0.8, 0.1), look=(0, 12, 0), lh=(-0.2, 0.5, -0.45), lb=(-0.3, 0.8, 0.2), L=(0.13, 0.19, 7, 0, 0), R=(0.165, -0.20, 40, 10, 0), re=(0.5, 0, -1), rt=None, le=(0.9, 0, -0.5))),
    back(1.90)], "both hands high over the head, then the whole body comes down with the blow", **{"raise": 0.52, "hit": 0.69, "open": 1.10, "stop": True})

clip("lunge", 1.70, [
    (0.0, dict(k=0)),
    (0.42, dict(k=0, hp=(-0.05, -0.17, -0.29), hr=(16, -2, -48), tr=(24, -4, -10), rh=(0.24, -0.14, -0.62), rb=(-0.12, 0.98, 0.06), rp=None, look=(0, 0, 0),
                  lh=(-0.10, 0.72, -0.42), lb=(-0.3, 0.9, 0.1), ls=(0.1, 1, 0.1), L=(0.11, 0.24, 2, 0, 0), R=(0.17, -0.27, 60, 0, 0), re=(0.42, -0.25, -0.91), rt=(0, 0, -1), le=(0.8, 0, -0.6))),
    (0.52, dict(hp=(-0.02, 0.05, -0.24), hr=(16, 0, -26), tr=(24, 0, 4), rh=(0.30, 0.10, -0.42), rb=(-0.06, 1.0, 0.06), lh=(0.0, 0.66, -0.36), L=(0.11, 0.42, 2, 0, 0.09), R=(0.17, -0.27, 50, 26, 0), re=(0.87, -0.25, -0.5), rt=(0, -1, 0), le=(0.8, 0, -0.6))),
    (0.61, dict(hp=(0.0, 0.31, -0.27), hr=(18, 0, 2), tr=(20, 0, 28), rh=(-0.06, 0.96, -0.04), rb=(0.0, 1.0, 0.04), lh=(0.50, 0.34, -0.46), lb=(0, 0, 0), lp=None, ls=(1, 0, 0), look=(0, 4, 0), L=(0.12, 0.66, 4, 0, 0), R=(0.16, -0.27, 34, 50, 0), re=(1, -0.25, 0), rt=None, le=(0.5, -0.25, -0.87))),
    (0.76, dict(hp=(0.0, 0.38, -0.33), hr=(22, 0, 8), tr=(28, 0, 34), rh=(-0.08, 0.95, -0.14), rb=(0.0, 1.0, -0.04), lh=(0.68, 0.02, -0.46), look=(0, 14, 0), re=(0.42, -0.25, -0.91), rt=None, le=(0.87, -0.25, -0.5))),
    (1.00, dict(k=0.3, hp=(0.0, 0.37, -0.36), hr=(26, 1, 8), tr=(36, 2, 30), rh=(-0.10, 0.76, -0.46), rb=(-0.04, 0.80, -0.60), lh=(0.42, -0.30, -0.62), lb=(0.1, -0.2, -0.95), look=(0, 34, 0), re=(0.17, -0.25, -0.98), rt=None, le=(0.87, -0.25, -0.5))),
    (1.26, dict(k=0.3, hp=(0.0, 0.34, -0.34), hr=(24, 1, 6), tr=(33, 2, 26), look=(0, 28, 0), re=(0.17, -0.25, -0.98), rt=None, le=(0.97, -0.25, -0.26))),
    (1.48, dict(hp=(0.0, 0.12, -0.20), hr=(14, 0, -10), tr=(18, 0, 12), rh=(0.04, 0.52, -0.56), rb=(-0.10, 0.85, 0.10), lh=(0.0, 0.30, -0.52), lb=(-0.3, 0.7, 0.2), ls=(0.4, 0.9, 0.1), look=(0, 10, 0), L=(0.12, 0.36, 5, 0, 0.06), R=(0.165, -0.24, 42, 20, 0), re=(0.4, -0.3, -0.8), rt=None, le=(0.87, -0.25, -0.5))),
    back(1.70)], "coils low and back, then a long thrusting step", **{"raise": 0.42, "hit": 0.61, "open": 1.05, "stop": True})

clip("spin", 1.85, [
    (0.0, dict(k=0)),
    (0.40, dict(k=0, hp=(0.04, -0.02, -0.27), hr=(12, 4, 36), tr=(30, 8, 44), rh=(-0.60, 0.26, -0.46), rb=(-0.40, -0.86, -0.10), look=(-6, 2, -8), lh=(-0.42, 0.34, -0.12), lb=(-0.9, 0.1, 0.4), ls=(0.4, 0.9, 0.2), gl=85,
                  L=(0.15, 0.06, 16, 0, 0), R=(0.15, -0.12, 10, 26, 0), re=(0.5, -0.25, -0.87), rt=None, le=(0, -0.25, -1))),
    (0.50, dict(spin=-6, hp=(0.02, 0.0, -0.22), hr=(9, 2, 14), tr=(20, 3, 20), rh=(-0.52, 0.62, -0.28), rb=(-0.95, 0.20, -0.10), look=(-10, 4, 0), lh=(-0.05, 0.40, -0.30), lb=(0, 0, 0), R=(0.13, -0.08, 20, 24, 0), L=(0.17, 0.10, 12, 16, 0), re=(0.5, -0.25, -0.87), rt=None, le=(0.5, -0.25, -0.87))),
    (0.60, dict(spin=-40, hp=(0.0, 0.02, -0.18), hr=(7, -2, 2), tr=(12, -3, -4), rh=(-0.04, 0.93, -0.08), rb=(-0.58, 0.81, 0.02), look=(-24, 5, 0), lh=(0.56, -0.02, -0.34), ls=(1, 0.2, 0.1), R=(0.09, -0.04, 30, 24, 0), L=(0.21, 0.04, 10, 26, 0.05), re=(0.6, -0.1, -0.8), rt=None, le=(0.87, -0.25, -0.5))),
    (0.73, dict(spin=-160, hp=(0.0, 0.0, -0.15), hr=(6, -4, -6), tr=(11, -5, -14), rh=(0.34, 0.88, -0.05), rb=(-0.15, 0.99, 0.02), look=(-46, 6, 0), lh=(0.80, -0.20, -0.22), R=(0.05, 0.0, 34, 26, 0), L=(0.26, -0.06, 10, 34, 0.10), re=(0.6, -0.3, -0.7), rt=None, le=(0.5, -0.6, -0.5))),
    (0.87, dict(spin=-288, hp=(-0.02, 0.02, -0.16), hr=(8, -4, -10), tr=(14, -6, -20), rh=(0.60, 0.72, -0.07), rb=(0.30, 0.95, 0.0), look=(-34, 8, 0), lh=(0.80, -0.18, -0.26), R=(0.09, -0.06, 36, 22, 0), L=(0.22, 0.06, 8, 22, 0.07), re=(0.6, -0.3, -0.7), rt=None, le=(0.5, -0.6, -0.5))),
    (1.00, dict(k=0.6, spin=-366, hp=(-0.05, 0.05, -0.19), hr=(12, -5, -20), tr=(20, -9, -26), rh=(0.86, 0.26, -0.22), rb=(0.90, 0.36, -0.20), look=(6, 14, 6), lh=(0.62, 0.0, -0.46), L=(0.17, 0.20, 6, 0, 0), R=(0.14, -0.14, 44, 10, 0), re=(0.6, -0.3, -0.7), rt=None, le=(0.5, -0.6, -0.5))),
    (1.20, dict(k=0.2, spin=-360, hp=(-0.06, 0.08, -0.24), hr=(16, -6, -20), tr=(30, -10, -20), rh=(0.76, 0.10, -0.52), rb=(0.70, 0.0, -0.72), lh=(0.34, 0.20, -0.72), lb=(0.2, 0.3, -0.9), look=(6, 32, 8), re=(0.6, -0.3, -0.7), rt=None, le=(0.5, -0.6, -0.5))),
    (1.47, dict(k=0.3, hp=(-0.03, 0.08, -0.22), hr=(15, 0, -20), tr=(27, 0, -14), look=(-4, 26, -4), re=(0.6, -0.3, -0.7), rt=None, le=(0.5, -0.6, -0.5))),
    back(1.85, spin=-360)], "winds up tight against the turn, then a full turn to its right with the weapon out", round=1.00, **{"raise": 0.40, "hit": 0.60, "open": 1.24, "stop": True})

clip("back_swing", 1.55, [
    (0.0, dict(k=0)),
    (0.36, dict(k=0, hp=(-0.04, 0.02, -0.12), hr=(4, -3, -12), tr=(6, -6, 10), rh=(-0.52, 0.40, 0.22), rb=(-0.50, -0.80, 0.34), look=(-100, 12, -8), lh=(0.10, 0.42, -0.62), lb=(-0.2, 0.6, -0.4), ls=(0.8, 0.6, 0.1), L=(0.13, 0.17, 2, 16, 0), R=(0.17, -0.18, 58, 0, 0), le=(0, -0.25, -1), re=(0.71, -0.25, -0.71), rt=(1, 0, 0.2))),
    (0.46, dict(hp=(-0.05, -0.02, -0.13), hr=(6, -4, -40), tr=(8, -4, -8), rh=(0.40, 0.70, 0.02), rb=(0.10, 0.95, 0.12), look=(-84, 8, -4), R=(0.18, -0.22, 84, 10, 0), L=(0.12, 0.17, -14, 26, 0), le=(0.5, -0.25, -0.87), re=(0, -0.25, -1), rt=(0, -1, 0))),
    (0.56, dict(hp=(-0.05, -0.08, -0.14), hr=(8, -4, -72), tr=(10, -6, -44), rh=(0.68, -0.62, -0.02), rb=(0.52, -0.86, 0.0), look=(-128, 8, 0), lh=(0.40, 0.44, -0.40), lb=(0.4, 0.7, -0.3), R=(0.20, -0.25, 108, 0, 0), L=(0.12, 0.16, -34, 34, 0), le=(0.97, -0.25, 0.26), re=(0.5, -0.25, -0.87), rt=(0, 0, 1))),
    (0.68, dict(k=0.6, hp=(-0.05, -0.11, -0.17), hr=(12, -4, -80), tr=(18, -8, -52), rh=(0.18, -0.90, -0.24), rb=(-0.05, -0.95, -0.26), look=(-134, 14, 0), le=(0.85, -0.1, -0.7), re=(0.26, -0.25, -0.97), rt=(0, 0, 1))),
    (0.92, dict(k=0.2, hp=(-0.05, -0.12, -0.21), hr=(16, -3, -78), tr=(28, -6, -46), rh=(0.22, -0.70, -0.60), rb=(0.0, -0.60, -0.80), look=(-122, 30, 0), le=(0.85, -0.1, -0.7), re=(0.5, -0.25, -0.87), rt=(-1, 0, 0.2))),
    (1.12, dict(k=0.3, hp=(-0.04, -0.09, -0.19), hr=(14, -3, -70), tr=(24, -5, -38), look=(-104, 24, 0), le=(0.5, -0.25, -0.87), re=(1, -0.25, 0), rt=(1, 0, 0.2))),
    (1.34, dict(hp=(-0.02, -0.02, -0.13), hr=(8, 0, -44), tr=(14, 0, -10), rh=(0.46, 0.0, -0.66), rb=(0.8, 0.40, -0.25), look=(-40, 10, 0), R=(0.17, -0.21, 66, 12, 0.02), L=(0.125, 0.17, -6, 12, 0), le=(0.5, -0.25, -0.87), re=(0.87, -0.25, -0.5), rt=None)),
    back(1.55)], "a look over its right shoulder, then a backhand behind itself", **{"raise": 0.36, "hit": 0.56, "open": 0.96, "stop": True})

clip("shove", 1.15, [
    (0.0, dict(k=0)),
    (0.30, dict(k=0, hp=(-0.03, -0.13, -0.20), hr=(8, 0, -56), tr=(18, 4, -10), lh=(-0.34, 0.30, 0.02), lb=(-0.25, 0.10, 1.0), ls=(0.05, 1.0, 0.05), gl=85, rh=(0.34, -0.36, -0.62), rb=(0.30, 0.55, -0.55), re=(0.6, -1, 0.2), look=(0, 14, 0), L=(0.11, 0.16, 2, 0, 0), R=(0.17, -0.24, 58, 0, 0), le=(0.5, -0.25, -0.87))),
    (0.38, dict(hp=(-0.01, 0.05, -0.17), hr=(8, 0, -38), tr=(14, 2, -4), lh=(-0.26, 0.54, 0.08), lb=(-0.15, 0.12, 1.0), le=(0.26, -0.25, -0.97))),
    (0.44, dict(hp=(0.0, 0.22, -0.16), hr=(10, 0, -24), tr=(14, 0, 6), lh=(-0.18, 0.76, 0.12), lb=(-0.1, 0.1, 1.0), ls=(0.0, 1.0, 0.0), rh=(0.40, -0.10, -0.70), look=(0, 6, 0), L=(0.12, 0.36, 4, 0, 0), R=(0.16, -0.22, 48, 34, 0), le=(0.3, 0.35, -1))),
    (0.56, dict(hp=(0.0, 0.26, -0.18), hr=(12, 0, -20), tr=(18, 0, 10), lh=(-0.18, 0.80, 0.08), le=(0.3, 0.35, -1))),
    (0.74, dict(k=0.3, hp=(0.0, 0.25, -0.21), hr=(16, 0, -16), tr=(28, 0, 10), lh=(0.10, 0.66, -0.34), lb=(-0.1, 0.8, 0.3), ls=(0.7, 0.7, 0), look=(0, 28, 0), le=(0.8, 0, -0.6))),
    (0.88, dict(hp=(0.0, 0.18, -0.18), hr=(12, 0, -18), tr=(22, 0, 8), look=(0, 18, 0), L=(0.12, 0.30, 5, 0, 0.04), le=(0.8, 0, -0.6))),
    back(1.15)], "a push with the shield, forearm or shoulder at close range", hand="hand.L", **{"raise": 0.30, "hit": 0.44, "open": 0.78, "stop": True})


clip("heavy_side", 2.00, [
    (0.0, dict(k=0)),
    (0.28, dict(hp=(-0.03, 0.0, -0.14), hr=(6, 0, -34), tr=(12, 0, -14), rh=(0.36, 0.06, -0.62), rb=(0.55, 0.20, -0.80), lh=(-0.50, 0.42, -0.46), lb=(-0.6, 0.6, -0.4), gl=80)),
    (0.58, dict(k=0, hp=(-0.08, -0.08, -0.22), hr=(8, -5, -50), tr=(16, -6, -34), rh=(0.60, -0.58, -0.42), rb=(0.84, -0.50, -0.20), look=(0, 2, 6), lh=(-0.80, 0.24, -0.44), lb=(-0.9, -0.1, -0.4), ls=(0.3, 0.9, 0.2),
                  L=(0.17, 0.20, -6, 10, 0), R=(0.20, -0.22, 62, 0, 0), re=(0.26, -0.25, -0.97), rt=(-1, 0, 0.2), le=(0.6, 0.6, -0.4))),
    (0.68, dict(hp=(-0.02, 0.04, -0.21), hr=(9, -1, -16), tr=(16, 0, -26), rh=(0.86, 0.20, -0.34), rb=(0.93, -0.30, -0.12), lh=(-0.50, 0.56, -0.40), lb=(-0.8, 0.5, -0.2), re=(0.5, -0.25, -0.87), rt=None, le=(0.6, 0.6, -0.4))),
    (0.78, dict(hp=(0.03, 0.13, -0.21), hr=(10, 2, 14), tr=(16, 2, 6), rh=(0.16, 0.92, -0.24), rb=(0.22, 0.97, -0.02), lh=(0.10, 0.62, -0.42), lb=(0.0, 0.8, -0.3), R=(0.19, -0.22, 34, 26, 0), L=(0.17, 0.22, 10, 0, 0), re=(0.87, -0.25, -0.5), rt=None, le=(0.6, 0.6, -0.4))),
    (0.98, dict(hp=(0.08, 0.14, -0.22), hr=(12, 6, 42), tr=(20, 9, 34), rh=(-0.80, 0.32, -0.06), rb=(-0.80, -0.50, 0.20), lh=(0.62, -0.10, -0.40), lb=(0.6, 0.0, -0.7), ls=(1, 0.1, 0.1), look=(-6, 12, -6), R=(0.17, -0.20, 18, 46, 0), re=(1, -0.25, 0), rt=(0, 0, 1), le=(0.6, -0.6, -0.4))),
    (1.20, dict(k=0.2, hp=(0.09, 0.13, -0.27), hr=(16, 6, 38), tr=(36, 12, 26), rh=(-0.62, 0.34, -0.64), rb=(-0.62, -0.10, -0.78), lh=(0.42, 0.06, -0.74), lb=(0.2, 0.3, -0.9), look=(-4, 38, -8), re=(0.5, -0.25, -0.87), rt=None, le=(0.6, -0.6, -0.4))),
    (1.46, dict(k=0.3, hp=(0.08, 0.11, -0.25), hr=(15, 5, 34), tr=(33, 10, 22), look=(-2, 32, -6), re=(0.5, -0.25, -0.87), rt=None, le=(0.6, -0.6, -0.4))),
    (1.74, dict(hp=(0.03, 0.03, -0.15), hr=(9, 1, 2), tr=(18, 2, 12), rh=(-0.20, 0.46, -0.62), rb=(-0.35, 0.85, -0.10), lh=(0.0, 0.40, -0.44), lb=(-0.3, 0.6, 0.3), look=(0, 10, 0), R=(0.165, -0.20, 36, 18, 0), re=(0.7, -0.3, -0.6), rt=None, le=(0.8, -0.1, -0.7))),
    back(2.00)], "a huge flat sweep drawn from far behind its right hip", **{"raise": 0.58, "hit": 0.78, "open": 1.24, "stop": True})

clip("leap_slam", 2.10, [
    (0.0, dict(k=0)),
    (0.42, dict(k=0, hp=(0.0, -0.03, -0.40), hr=(26, 0, 0), tr=(36, 0, 0), look=(0, -6, 0), rh=(0.52, -0.74, -0.22), rb=(0.35, -0.35, 0.87), lh=(0.52, -0.74, -0.24), lb=(0.3, -0.9, 0.2), ls=(1, -0.3, 0.2), gl=80,
                  L=(0.20, 0.10, 16, 8, 0), R=(0.21, -0.10, 24, 16, 0), re=(0, -0.25, -1), rt=(0, -1, 0), le=(0, -0.25, -1))),
    (0.58, dict(hp=(0.0, 0.08, 0.02), hr=(8, 0, 0), tr=(-2, 0, 0), look=(0, 6, 0), rh=(0.40, 0.50, 0.30), rb=(0.0, 0.4, 0.9), lh=(0.40, 0.50, 0.28), lb=(0.0, 0.5, 0.85), ls=(0.8, 0.6, 0.2), L=(0.18, 0.02, 12, 44, 0.02), R=(0.19, -0.16, 18, 52, 0.02), re=(0, -0.25, -1), rt=None, le=(0, -0.25, -1))),
    (0.77, dict(hp=(0.0, 0.10, 0.06), hr=(6, 0, 0), tr=(-20, 0, 0), look=(0, 22, 0), rh=(-0.10, -0.06, 0.92), rb=(-0.02, -0.72, 0.62), lh=(-0.14, -0.04, 0.88), lb=(0.0, -0.6, 0.75), L=(0.17, 0.10, 12, 34, 0.24), R=(0.18, -0.22, 20, 48, 0.17), re=(0.87, -0.25, -0.5), rt=None, le=(0.9, 0.3, -0.2))),
    (0.875, dict(hp=(0.0, 0.10, 0.0), hr=(16, 0, 0), tr=(10, 0, 0), look=(0, 20, 0), rh=(-0.18, 0.56, 0.66), rb=(0.0, 0.10, 1.0), lh=(-0.24, 0.54, 0.62), lb=(0.0, 0.2, 1.0), L=(0.18, 0.24, 12, 14, 0.12), R=(0.19, -0.12, 24, 30, 0.10), re=(0.87, -0.25, -0.5), rt=(1, 0, 0.2), le=(0.5, -0.25, -0.87))),
    (0.96, dict(hp=(0.0, 0.10, -0.30), hr=(24, 0, 0), tr=(38, 0, 0), look=(0, 12, 0), rh=(-0.22, 0.86, -0.28), rb=(0.0, 0.96, -0.26), lh=(-0.30, 0.82, -0.34), lb=(0.0, 0.9, -0.4), L=(0.20, 0.22, 14, 0, 0), R=(0.21, -0.14, 28, 18, 0), re=(0.87, -0.25, -0.5), rt=(0, 0, 1), le=(0.5, -0.25, -0.87))),
    (1.10, dict(k=0.4, hp=(0.0, 0.12, -0.42), hr=(32, 0, 0), tr=(50, 0, 0), look=(0, 34, 0), rh=(-0.22, 0.58, -0.72), rb=(0.0, 0.84, -0.52), lh=(0.36, 0.44, -0.66), lb=(0, 0, 0), ls=(1, 0.3, 0.1), R=(0.21, -0.14, 28, 34, 0), re=(0.5, 0, -1), rt=None, le=(0.6, 0, -0.8))),
    (1.36, dict(k=0.2, hp=(0.0, 0.11, -0.41), hr=(31, 0, 0), tr=(48, 0, 0), look=(0, 50, 0), lh=(0.42, 0.34, -0.68), re=(0.5, 0, -1), rt=None, le=(0.5, -0.25, -0.87))),
    (1.62, dict(k=0.3, hp=(0.0, 0.10, -0.38), hr=(29, 0, -2), tr=(44, 0, 2), look=(0, 40, 0), re=(0.5, 0, -1), rt=None, le=(0.6, 0, -0.8))),
    (1.86, dict(hp=(0.0, 0.03, -0.20), hr=(14, 0, -14), tr=(22, 0, 5), rh=(0.0, 0.52, -0.62), rb=(-0.06, 0.8, 0.1), lh=(-0.2, 0.5, -0.45), lb=(-0.3, 0.8, 0.2), look=(0, 12, 0), L=(0.15, 0.20, 10, 0, 0.02), R=(0.18, -0.18, 38, 14, 0), re=(0.7, -0.4, -0.6), rt=None, le=(0.8, 0, -0.6))),
    back(2.10)], "a deep crouch, a spring, and both arms come down on landing (the game lifts the body from off to hit)", top=0.77, **{"raise": 0.42, "off": 0.56, "hit": 0.96, "open": 1.40, "stop": True})

clip("claw_two", 1.25, [
    (0.0, dict(k=0)),
    (0.34, dict(k=0, hp=(0.0, -0.08, -0.20), hr=(10, 0, -4), tr=(16, 0, 0), look=(0, -4, 0), rh=(0.93, -0.14, -0.04), rf=(0.55, 0.62, 0.50), rp=(-0.5, 0.85, 0.0), lh=(0.93, -0.14, -0.04), lb=(0.55, 0.62, 0.50), lp=(-0.5, 0.85, 0.0), gr=30, gl=30, L=(0.23, 0.16, 16, 0, 0), R=(0.24, -0.18, 36, 6, 0), re=(1, -0.25, -0), rt=(0, -1, 0), le=(0.97, -0.25, -0.26))),
    (0.42, dict(hp=(0.0, 0.04, -0.17), hr=(10, 0, 0), tr=(14, 0, 0), rh=(0.74, 0.54, 0.06), rf=(0.05, 0.85, 0.50), lh=(0.74, 0.54, 0.10), lb=(0.05, 0.85, 0.50), re=(1, -0.25, -0), rt=(1, 0, 0.2), le=(0.5, -0.25, -0.87))),
    (0.50, dict(hp=(0.0, 0.15, -0.15), hr=(12, 0, 4), tr=(18, 0, 0), rh=(0.04, 0.88, -0.10), rf=(-0.45, 0.88, 0.10), rp=(-0.8, -0.3, -0.4), lh=(0.06, 0.88, 0.04), lb=(-0.45, 0.88, 0.10), lp=(-0.8, -0.3, -0.4), gr=45, gl=45, look=(0, 8, 0), R=(0.18, -0.20, 28, 26, 0), re=(1, -0.25, -0), rt=None, le=(0.71, -0.25, -0.71))),
    (0.64, dict(hp=(0.0, 0.17, -0.18), hr=(15, 0, 4), tr=(28, 0, 2), rh=(-0.46, 0.62, -0.46), rf=(-0.75, 0.45, -0.45), rp=(-0.3, -0.8, -0.5), lh=(-0.40, 0.68, -0.26), lb=(-0.80, 0.50, -0.30), lp=(-0.3, -0.8, -0.5), look=(0, 18, 0), re=(0.5, -0.25, -0.87), rt=None, le=(0.5, -0.25, -0.87))),
    (0.82, dict(k=0.3, hp=(0.0, 0.16, -0.22), hr=(18, 0, 2), tr=(38, 0, 2), rh=(-0.12, 0.44, -0.80), rf=(-0.35, 0.45, -0.82), lh=(-0.06, 0.48, -0.76), lb=(-0.35, 0.50, -0.80), look=(0, 34, 0), re=(0.5, -0.25, -0.87), rt=None, le=(0.5, -0.25, -0.87))),
    (0.98, dict(k=0.3, hp=(0.0, 0.13, -0.20), hr=(16, 0, 0), tr=(33, 0, 2), look=(0, 27, 0), re=(0.5, -0.25, -0.87), rt=None, le=(0.5, -0.25, -0.87))),
    back(1.25, rf=(0.0, 0.70, 0.55), rp=None, ls=None)], "both hands raked inward (for bodies without weapons)", base=dict(GUARD, ls=None, rf=(0.0, 0.70, 0.55), gr=30, gl=30), **{"raise": 0.34, "hit": 0.50, "open": 0.88, "stop": True})

clip("throw", 1.35, [
    (0.0, dict(k=0)),
    (0.38, dict(k=0, hp=(-0.03, -0.18, -0.06), hr=(-8, 0, -46), tr=(-14, -8, -24), look=(0, -4, 0), rh=(0.40, -0.78, 0.10), rf=(0.15, -0.90, 0.35), lh=(0.02, 0.84, 0.36), lb=(0.0, 0.85, 0.5), ls=(0.3, 0.9, 0.2), gl=20, L=(0.09, 0.17, -6, 10, 0.24), R=(0.15, -0.24, 60, 0, 0), re=(0.26, -0.25, -0.97), rt=(-1, 0, 0.2), le=(0.26, -0.25, -0.97))),
    (0.485, dict(hp=(0.0, 0.03, -0.11), hr=(3, 0, -14), tr=(0, 0, -12), rh=(0.44, 0.16, 0.66), rf=(0.10, -0.35, 0.93), lh=(0.10, 0.60, -0.06), lb=(0.2, 0.8, -0.3), L=(0.12, 0.34, 4, 0, 0), re=(0.97, -0.25, 0.26), rt=(-1, 0, 0.2), le=(0.71, -0.25, -0.71))),
    (0.57, dict(hp=(0.0, 0.16, -0.13), hr=(10, 0, 8), tr=(12, 0, 16), rh=(0.02, 0.88, 0.32), rf=(-0.05, 0.98, 0.10), lh=(0.34, 0.10, -0.56), lb=(0.3, 0.3, -0.85), ls=(1, 0, 0), gr=25, look=(0, 4, 0), R=(0.15, -0.23, 34, 34, 0), re=(0.5, -0.25, -0.87), rt=(-1, 0, 0.2), le=(0.5, -0.25, -0.87))),
    (0.72, dict(hp=(0.0, 0.20, -0.17), hr=(15, 0, 16), tr=(26, 2, 26), rh=(-0.42, 0.70, -0.40), rf=(-0.40, 0.70, -0.60), look=(0, 14, 0), R=(0.15, -0.22, 26, 50, 0), re=(0.8, 0, -0.5), rt=None, le=(0.7, 0, -0.7))),
    (0.88, dict(k=0.3, hp=(0.0, 0.19, -0.21), hr=(18, 0, 14), tr=(37, 3, 22), rh=(-0.34, 0.46, -0.74), rf=(-0.30, 0.40, -0.87), lh=(0.36, 0.0, -0.72), lb=(0.2, 0.1, -0.95), look=(0, 32, 0), re=(0.8, 0, -0.5), rt=None, le=(0.7, 0, -0.7))),
    (1.04, dict(k=0.3, hp=(0.0, 0.15, -0.19), hr=(15, 0, 6), tr=(31, 2, 16), look=(0, 25, 0), re=(0.8, 0, -0.5), rt=None, le=(0.7, 0, -0.7))),
    back(1.35, rf=(0.0, 0.70, 0.55))], "an overhand throw: the thing leaves the hand at hit", base=dict(GUARD, rf=(0.0, 0.70, 0.55)), **{"raise": 0.38, "hit": 0.57, "open": 0.94, "stop": True})

clip("cast_up", 1.55, [
    (0.0, dict(k=0)),
    (0.24, dict(hp=(0.0, 0.0, -0.12), hr=(8, 0, -8), tr=(16, 0, 0), look=(0, 16, 0), rh=(0.02, 0.50, -0.50), rf=(-0.5, 0.7, 0.1), rp=(0, 0.2, 1), re=(1, -0.3, -0.3), lh=(0.02, 0.50, -0.50), lb=(-0.5, 0.7, 0.1), lp=(0, 0.2, 1), le=(1, -0.3, -0.3), gr=20, gl=20)),
    (0.50, dict(k=0, hp=(0.0, -0.05, -0.015), hr=(-5, 0, -4), tr=(-14, 0, 0), look=(0, -10, 0), rh=(0.52, 0.16, 0.56), rf=(0.24, 0.05, 0.97), rp=(-0.9, 0.2, 0.3), re=(0.9, -0.3, -0.6), lh=(0.52, 0.16, 0.56), lb=(0.24, 0.05, 0.97), lp=(-0.9, 0.2, 0.3), L=(0.13, 0.12, 8, 0, 0), R=(0.15, -0.14, 30, 0, 0), le=(0.26, -0.25, -0.97))),
    (0.60, dict(hp=(0.0, 0.04, -0.09), hr=(4, 0, -2), tr=(4, 0, 0), look=(0, 0, 0), rh=(0.26, 0.42, 0.24), rf=(0.10, 0.10, 0.99), rp=(-0.4, 0.9, 0.1), lh=(0.26, 0.42, 0.24), lb=(0.10, 0.10, 0.99), lp=(-0.4, 0.9, 0.1), le=(0.5, -0.25, -0.87))),
    (0.68, dict(hp=(0.0, 0.16, -0.13), hr=(10, 0, 0), tr=(16, 0, 0), look=(0, 2, 0), rh=(-0.10, 0.95, 0.06), rf=(0.20, 0.30, 0.93), rp=(-0.05, 1.0, -0.2), re=(0.8, -0.1, -0.6), lh=(-0.10, 0.95, 0.06), lb=(0.20, 0.30, 0.93), lp=(-0.05, 1.0, -0.2), L=(0.14, 0.26, 6, 0, 0), R=(0.16, -0.20, 30, 30, 0), le=(0.71, -0.25, -0.71))),
    (0.86, dict(k=0.3, hp=(0.0, 0.17, -0.14), hr=(11, 0, 0), tr=(18, 0, 0), look=(0, 6, 0), rh=(-0.08, 0.93, 0.0), lh=(-0.08, 0.93, 0.0), le=(0.87, -0.25, -0.5))),
    (1.06, dict(k=0.3, hp=(0.0, 0.15, -0.19), hr=(16, 0, 0), tr=(36, 0, 0), look=(0, 36, 0), rh=(0.18, 0.44, -0.80), rf=(0.0, 0.40, -0.90), rp=None, lh=(0.18, 0.44, -0.80), lb=(0.0, 0.40, -0.90), lp=None, le=(0.5, -0.25, -0.87))),
    (1.24, dict(k=0.3, hp=(0.0, 0.12, -0.17), hr=(14, 0, -4), tr=(31, 0, 1), look=(0, 28, 0), le=(0.8, -0.1, -0.6))),
    back(1.55, rf=(0.0, 0.70, 0.55), rp=None, ls=None)], "both hands raise power high and apart, then drive it forward", base=dict(GUARD, ls=None, rf=(0.0, 0.70, 0.55)), **{"raise": 0.50, "hit": 0.68, "open": 1.10, "stop": True})

clip("cast_ground", 1.80, [
    (0.0, dict(k=0)),
    (0.48, dict(k=0, hp=(0.03, -0.03, -0.03), hr=(-2, 5, -10), tr=(-6, 20, -8), look=(0, 14, 10), rh=(0.06, 0.02, 0.96), rf=(-0.05, 0.10, 1.0), re=(0.9, 0.2, -0.3), gr=88, lh=(0.34, 0.50, -0.72), lb=(0.2, 0.75, -0.6), lp=(0, 0.2, -1), le=(0.8, -0.4, 0.0), ls=(0.8, 0.6, 0), gl=10, L=(0.17, 0.18, 10, 0, 0), R=(0.15, -0.16, 30, 22, 0))),
    (0.58, dict(hp=(0.02, 0.02, -0.16), hr=(12, 2, -8), tr=(20, 6, 0), look=(0, 24, 4), rh=(0.02, 0.62, 0.60), rf=(0.0, 0.60, 0.80), lh=(0.40, 0.30, -0.70))),
    (0.67, dict(hp=(0.0, 0.06, -0.38), hr=(26, 0, -4), tr=(48, 0, 8), look=(0, 40, 0), rh=(0.0, 0.62, -0.76), rf=(0.0, 0.40, -0.92), re=(0.9, -0.1, 0.1), lh=(0.50, 0.10, -0.60), lb=(0.4, 0.3, -0.85), lp=None, L=(0.16, 0.34, 10, 0, 0), R=(0.14, -0.30, 14, 66, 0))),
    (0.80, dict(k=0.3, hp=(0.0, 0.05, -0.43), hr=(29, 0, -2), tr=(55, 0, 10), look=(0, 48, 0), rh=(0.0, 0.52, -0.84), rf=(0.0, 0.30, -0.95), R=(0.14, -0.34, 8, 78, 0))),
    (1.14, dict(k=0.2, hr=(28, 0, -2), tr=(52, 1, 9), look=(0, 58, 3))),
    (1.36, dict(k=0.3, hp=(0.0, 0.05, -0.42), hr=(27, 0, -3), tr=(48, 0, 8), look=(0, 44, 0))),
    (1.60, dict(hp=(0.0, 0.05, -0.24), hr=(15, 0, -14), tr=(25, 0, 4), look=(0, 14, 0), rh=(0.16, 0.46, -0.68), rf=(0.0, 0.70, -0.20), re=(0.75, -0.55, -0.4), lh=(-0.06, 0.50, -0.48), lb=(-0.3, 0.7, 0.2), L=(0.13, 0.24, 8, 0, 0), R=(0.155, -0.26, 28, 40, 0))),
    back(1.80, rf=(0.0, 0.70, 0.55), gr=80)], "one fist high, the other hand low, then down on a knee: it drives its fist or staff into the ground", base=dict(GUARD, rf=(0.0, 0.70, 0.55)), **{"raise": 0.48, "hit": 0.67, "open": 1.16, "stop": True})


# ------------------------------------------------------------------ reactions and shows
KNEEL = dict(hp=(0.0, -0.02, -0.425), L=(0.15, 0.34, 10, 0, 0), R=(0.14, -0.34, 8, 78, 0))
clip("stagger", 2.50, [
    (0.0, dict(k=0)),
    (0.10, dict(hp=(-0.03, -0.12, -0.06), hr=(-8, -4, -20), tr=(-20, -8, -6), look=(-6, -26, -10), rh=(0.70, 0.10, -0.20), rb=(0.7, 0.3, 0.3), lh=(0.60, 0.30, 0.0), lb=(0.6, 0.5, 0.5), lp=None, ls=(0.7, 0.7, 0.2), gl=20)),
    (0.30, dict(hp=(-0.05, -0.18, -0.16), hr=(-2, -5, -16), tr=(-6, -10, -10), look=(-10, -6, -14), rh=(0.74, 0.0, -0.45), rb=(0.6, 0.3, -0.5), lh=(0.62, 0.22, -0.40), lb=(0.5, 0.5, -0.3), R=(0.18, -0.40, 30, 30, 0), L=(0.14, 0.14, 8, 0, 0))),
    (0.52, dict(hp=(-0.01, -0.06, -0.40), hr=(14, 0, -8), tr=(30, 0, -2), look=(0, 38, 0), rh=(0.30, 0.36, -0.80), rb=(0.10, 0.60, -0.80), lh=(0.10, 0.36, -0.72), lb=(0.0, 0.7, -0.5), L=(0.15, 0.30, 10, 0, 0), R=(0.14, -0.34, 8, 74, 0))),
    (0.70, dict(KNEEL, k=0.2, hr=(20, 0, -6), tr=(44, 2, 0), look=(0, 62, 4), rh=(0.26, 0.44, -0.80), rb=(0.05, 0.62, -0.78), re=(1, -0.4, 0.1), lh=(-0.06, 0.52, -0.62), lb=(-0.2, 0.8, -0.5), le=(1, 0.1, 0.0), gl=30)),
    (1.10, dict(k=0.4, hr=(19, 1, -5), tr=(41, 3, 2), look=(3, 56, 7), hp=(0.01, -0.02, -0.42))),
    (1.55, dict(k=0.4, hr=(21, -1, -6), tr=(46, 0, -1), look=(-3, 64, -2), hp=(-0.008, -0.015, -0.432))),
    (2.05, dict(k=0.3, hr=(18, 0, -8), tr=(40, 1, 0), look=(0, 46, 0), hp=(0.0, -0.01, -0.42))),
    (2.26, dict(hp=(0.0, 0.04, -0.24), hr=(16, 0, -16), tr=(26, 0, 2), look=(0, 12, 0), rh=(0.22, 0.46, -0.66), rb=(0.0, 0.8, 0.1), lh=(-0.10, 0.56, -0.45), lb=(-0.4, 0.7, 0.2), ls=(0.2, 1, 0.1), L=(0.13, 0.24, 8, 0, 0), R=(0.155, -0.27, 28, 40, 0))),
    back(2.50)], "knocked off balance, down on one knee, head hanging; up in the last .4 s", stop=True)

clip("roar", 1.35, [
    (0.0, dict(k=0)),
    (0.26, dict(hp=(0.0, 0.0, -0.17), hr=(14, 0, -10), tr=(26, 0, 0), look=(0, 34, 0), rh=(0.10, 0.44, -0.52), rb=(-0.5, 0.6, 0.3), lh=(-0.06, 0.46, -0.50), lb=(-0.6, 0.6, 0.2), lp=None, ls=None, gl=80)),
    (0.46, dict(k=0.3, hp=(0.0, 0.09, -0.12), hr=(-8, 0, 0), tr=(-30, 0, 0), look=(0, -46, 0), rh=(0.66, 0.02, -0.32), rb=(0.62, 0.20, 0.76), re=(0.35, -1.0, -0.2), lh=(0.66, 0.02, -0.34), lb=(0.55, 0.45, 0.70), le=(0.35, -1.0, -0.2), gl=88, L=(0.23, 0.12, 22, 0, 0), R=(0.24, -0.14, 34, 0, 0))),
    (0.66, dict(k=0.5, hp=(0.0, 0.10, -0.135), tr=(-33, 2, 2), look=(7, -50, 3), rh=(0.70, -0.04, -0.27), lh=(0.70, -0.04, -0.29))),
    (0.84, dict(k=0.5, hp=(0.0, 0.09, -0.125), tr=(-31, -2, -2), look=(-7, -47, -3), rh=(0.68, -0.01, -0.30), lh=(0.68, -0.01, -0.32))),
    (1.00, dict(k=0.6, hp=(0.0, 0.06, -0.11), hr=(-4, 0, -6), tr=(-22, 0, 1), look=(0, -30, 0))),
    back(1.35)], "a battle cry: chest out, arms wide, head thrown back", stop=True)

STAND = dict(GUARD, hp=(0.0, 0.0, -0.028), hr=(0, 0, -12), tr=(3, 0, 4), look=(0, 2, 0), L=(0.115, 0.08, 9, 0, 0), R=(0.135, -0.09, 24, 0, 0),
             rh=(0.20, 0.16, -0.90), rb=(0.06, 0.52, -0.84), re=(0.6, -0.8, 0), lh=(0.16, 0.12, -0.92), lb=(0.0, 0.3, -0.95), le=(0.6, -0.8, 0), ls=(1, 0.3, 0), gl=40)
clip("notice", 0.80, [
    (0.0, dict(k=0)),
    (0.14, dict(k=0.4, hp=(0.0, -0.05, 0.004), hr=(-6, 0, -14), tr=(-13, 0, 4), look=(0, -9, 0), rh=(0.34, 0.12, -0.84), rb=(0.25, 0.55, -0.62), lh=(0.34, 0.16, -0.80), lb=(0.2, 0.5, -0.7), ls=(1, 0.3, 0), L=(0.115, 0.09, 9, 0, 0), R=(0.135, -0.10, 24, 0, 0))),
    (0.44, dict(k=0.2, hp=(0.0, -0.035, -0.012), hr=(-3, 0, -14), tr=(-6, 0, 3), look=(0, -3, 0))),
    back(0.80)], "snaps upright and stares, then drops into its guard", base=STAND, stop=True)


def look_f(t):
    """looking about, uneasy: out to one side, a pause, across to the other"""
    q = dict(STAND); w = t * math.tau; y = 52 * math.sin(w) + 9 * math.sin(3 * w); d = math.sin(w - 0.35); q["look"] = (y, 3 + 4 * math.sin(2 * w + 0.7), 3 * math.sin(w))
    q["hp"] = (0.022 * d, 0.0, -0.036 - 0.006 * math.sin(2 * w)); q["hr"] = (1, 1.5 * d, -12 + 7 * d); q["tr"] = (6 + 1.6 * math.sin(2 * w), -2 * d, 4 + 14 * d)
    q["rh"] = (0.16, 0.26 + 0.03 * d, -0.80 + 0.02 * math.sin(2 * w)); q["rb"] = (0.02, 0.86, -0.42 + 0.05 * d); q["lh"] = (0.12, 0.24 - 0.04 * d, -0.80); q["lb"] = (-0.1, 0.6, -0.75); q["ls"] = (0.7, 0.7, 0)
    return q


loop("look", 3.0, look_f, "looking about, uneasy, the weapon half ready", stop=True)


def flinch(sg):
    """knocked to its left (sg 1) or right (-1)"""
    return [(0.0, dict(k=0)),
            (0.07, dict(hp=(0.05 * sg, -0.05, -0.10), hr=(-2, 5 * sg, -24 + 12 * sg), tr=(-8 if sg > 0 else -4, 15 * sg, 6 + 16 * sg), look=(26 * sg, -8, 16 * sg), rh=(0.26, 0.40, -0.44), rb=(0.10, 0.70, 0.60), lh=(0.0, 0.62, -0.34), lb=(-0.2, 0.7, 0.4))),
            (0.16, dict(k=0.5, hp=(0.04 * sg, -0.045, -0.115), hr=(0, 4 * sg, -24 + 9 * sg), tr=(-2, 11 * sg, 6 + 11 * sg), look=(16 * sg, 2, 10 * sg))),
            back(0.35)]


clip("flinch_l", 0.35, flinch(1), "a blow lands: head and chest knocked to its left")
clip("flinch_r", 0.35, flinch(-1), "a blow lands: head and chest knocked to its right")

BEAT = dict(lh=(-0.16, 0.60, -0.02), lb=(-0.30, 0.25, 1.0), le=(0.45, -0.1, -1.0), ls=(0.05, 1.0, 0.10), gl=85)
clip("taunt", 1.20, [
    (0.0, dict(k=0)),
    (0.20, dict(BEAT, hp=(-0.02, -0.02, -0.04), hr=(0, 0, -18), tr=(-4, 0, -6), look=(0, -4, 6), rh=(0.36, 0.52, 0.10), rb=(0.10, 0.30, 0.95), re=(0.9, -0.2, -0.5))),
    (0.32, dict(k=0.3, tr=(0, 0, 4), rh=(-0.10, 0.74, 0.0), rb=(-0.72, 0.34, 0.60), look=(0, -2, 6))),
    (0.46, dict(tr=(-4, 0, -6), rh=(0.36, 0.52, 0.10), rb=(0.10, 0.30, 0.95), look=(0, -6, 7))),
    (0.58, dict(k=0.3, tr=(0, 0, 5), rh=(-0.10, 0.74, 0.0), rb=(-0.72, 0.34, 0.60), look=(0, -2, 6))),
    (0.82, dict(k=0.2, hp=(0.0, 0.03, -0.03), hr=(0, 0, -6), tr=(-8, 0, 6), look=(0, -9, 8), rh=(0.42, 0.72, 0.06), rb=(0.05, 1.0, 0.12), re=(0.8, -0.2, -0.6), lh=(0.40, 0.30, -0.50), lb=(0.3, 0.8, 0.1), le=(0.8, -0.4, -0.4), ls=(0.8, 0.6, 0.1), gl=40)),
    (0.96, dict(k=0.4, tr=(-7, 0, 7), look=(0, -8, 5))),
    back(1.20)], "beats its weapon twice on its shield (or forearm), then levels it at you, chin up", stop=True)

clip("phase", 1.60, [
    (0.0, dict(k=0)),
    (0.20, dict(KNEEL, hr=(20, 0, -6), tr=(42, 2, 0), look=(0, 56, 4), rh=(0.24, 0.46, -0.80), rb=(0.05, 0.70, -0.70), re=(1, -0.4, 0.1), lh=(0.0, 0.50, -0.70), lb=(-0.2, 0.7, -0.6), le=(1, 0.1, 0.0), gl=85)),
    (0.42, dict(k=0.2, tr=(47, -2, 1), look=(0, 62, -3), hp=(0.0, -0.02, -0.435))),
    (0.74, dict(k=0.6, hp=(0.0, 0.02, -0.33), hr=(17, 0, -8), tr=(36, 0, 0), look=(0, 22, 0), rh=(0.40, 0.36, -0.74), rb=(0.20, 0.75, -0.50), lh=(0.34, 0.40, -0.66), lb=(0.2, 0.7, -0.4), R=(0.16, -0.28, 20, 56, 0), L=(0.16, 0.28, 12, 0, 0))),
    (1.02, dict(hp=(0.0, 0.05, -0.15), hr=(2, 0, -4), tr=(0, 0, 0), look=(0, -10, 0), rh=(0.62, 0.20, -0.46), rb=(0.50, 0.40, 0.50), re=(0.4, -1.0, -0.2), lh=(0.62, 0.20, -0.46), lb=(0.5, 0.6, 0.4), le=(0.4, -1.0, -0.2), ls=(1, 0.3, 0.2), L=(0.20, 0.20, 18, 0, 0), R=(0.21, -0.20, 34, 14, 0))),
    (1.16, dict(k=0.4, hp=(0.0, 0.10, -0.13), hr=(-8, 0, 0), tr=(-32, 0, 0), look=(0, -48, 0), rh=(0.68, 0.0, -0.30), rb=(0.62, 0.20, 0.76), re=(0.35, -1.0, -0.2), lh=(0.68, 0.0, -0.32), lb=(0.55, 0.45, 0.70), le=(0.35, -1.0, -0.2))),
    (1.34, dict(k=0.5, hp=(0.0, 0.10, -0.135), tr=(-33, -2, 1), look=(5, -47, -3))),
    back(1.60)], "down on one knee, then it rises and roars: a second wind", stop=True)


# ------------------------------------------------------------------ the writing
WEARS = dict({b: b for b in BODIES if b not in ("man", "lich")}, people="man", lich="man")    # monster (enemy_models.json) -> whose clips it plays


def main():
    man = Body("man"); times = {}; keys = {}
    for n, c in CLIPS.items(): keys[n], times[n], short = bake(man, c)
    defs = {n: {k: (round(v, 4) if isinstance(v, float) else v) for k, v in c.items() if k not in ("keys", "f", "whip", "hand", "round", "top")} for n, c in CLIPS.items()}
    doc = {"_doc": "How two-legged monsters fight: made by tools/anim_kit/fight_clips.py (edit that, not this); read by FolkClips.fight_def. Per clip: len (s), loop, "
           "raise (s: the drawn-back pose the game holds as the warning), hit (s: the blow lands), open (s: the recovery pose that may be held, the player's opening), "
           "off (s: the feet leave the ground), stop (planted), v (m/s of a 1.8 m man the steps were made for). bodies: which library in assets/anims/fight a monster plays.",
           "bodies": WEARS, "clips": defs}
    with open(os.path.join(ROOT, "data", "fight_clips.json"), "w") as f: json.dump(doc, f, indent=1); f.write("\n")
    if len(sys.argv) > 1:
        for b in sorted(set(WEARS.values())):
            B = Body(b); own = keys if b == "man" else {n: bake(B, c, times[n])[0] for n, c in CLIPS.items()}
            with open(os.path.join(sys.argv[1], b + ".json"), "w") as f: json.dump({"model": BODIES[b], "clips": {n: dict(defs[n], keys=own[n]) for n in CLIPS}}, f, separators=(",", ":"))
    print("wrote", len(CLIPS), "clips,", sum(len(k) for k in keys.values()), "keys")


if __name__ == "__main__":
    main()
