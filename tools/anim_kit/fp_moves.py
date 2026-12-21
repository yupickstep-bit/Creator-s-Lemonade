#!/usr/bin/env python3
"""Writes data/fp_moves.json: your own first-person attack moves (read by scripts/fp_moves.gd).

Each move is keyframes of OFFSETS from the family's stance. A key is (t, r, l, g):
  t  0..1 through the blow; contact is at t = 0.5 for the old moves; melee moves (written with posed(), below) land
     at HIT / HIT_HEAVY, where the game's hit lands
  r  right grip: (x, y, z, rot_x, rot_y, rot_z)  metres and radians, the view's frame
     (x right, y up, z toward you; rot_x + tips the blade back toward you, rot_y + turns it left,
      rot_z + leans its top left)
  l  left grip, same frame
  g  staff glow 0..1
Keys are played through a time-aware Hermite curve (speed carries through each key), so the hand flows through them: give each move a wind-up
(anticipation), a fast strike, an overshoot past contact (follow-through) and a settle.
Run: python3 tools/anim_kit/fp_moves.py
"""
import json, math, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fp_pose import (basis_from_euler, basis_cols, col, cross, sub, add, mul, norm, dot, length, transpose,  # noqa: E402
                     mat_mul, mat_to_rotvec, rotvec_to_mat, mat_to_quat, quat_to_mat, quat_to_rotvec, qdot, qangle,
                     sample_quat, apply)

Z = (0, 0, 0, 0, 0, 0)
MOVES = {}

STANCE = {   # where the grips rest (absolute, the view's frame): high and close enough to see your forearms
    "sword": {"rp": [0.3, -0.21, -0.52], "rr": [-.3, .2, -.2], "lp": [-0.3, -0.24, -0.52], "lr": [-.2, -.1, .15]},
    "dagger": {"rp": [0.28, -0.21, -0.5], "rr": [-.35, .2, -.2], "lp": [-0.3, -0.24, -0.52], "lr": [-.2, -.1, .15]},
    "axe": {"rp": [0.3, -0.21, -0.52], "rr": [-.3, .2, -.2], "lp": [-0.3, -0.24, -0.52], "lr": [-.2, -.1, .15]},
    "hammer": {"rp": [0.3, -0.21, -0.52], "rr": [-.3, .15, -.15], "lp": [-0.3, -0.24, -0.52], "lr": [-.2, -.1, .15]},
    "spear": {"rp": [0.22, -0.26, -0.38], "rr": [.1, .34, -.1], "lp": [-0.18, -0.22, -0.56], "lr": [-.1, 0, .1]},   # butt at the hip, the point up toward the middle; the left hand rides the shaft
    "bow": {"rp": [0.04, -0.15, -0.42], "rr": [0, 0, 0], "lp": [-0.05, -0.13, -0.62], "lr": [0, 0, -.15]},   # the bow arm out ahead, the string hand behind it
    "staff": {"rp": [0.26, -0.2, -0.52], "rr": [-.3, .2, -.2], "lp": [-0.2, -0.2, -0.48], "lr": [0, .3, .3]},   # the casting hand open, hovering
    "fist": {"rp": [0.2, -0.18, -0.44], "rr": [.1, 0, 1.45], "lp": [-0.2, -0.18, -0.46], "lr": [.1, 0, -1.45]},   # palms down
    # what the left hand holds can ask for its own guard (lp, lr only; FPMoves.stance(fam, left)):
    "shield": {"lp": [-0.2, -0.31, -0.44], "lr": [0.1, -0.85, 0.12]},      # forearm across you, the back of the hand (and the shield) forward
    "blade": {"lp": [-0.3, -0.22, -0.52], "lr": [-.3, -.2, .2]},         # a second weapon: the right hand's guard, mirrored
    # both hands on the shaft (FPMoves.stance(fam, "on"): rp, rr only): nearer the middle, where the left hand reaches
    "hammer_on": {"rp": [0.19, -0.25, -0.5], "rr": [-.3, .3, -.25]},
}



def K(t, r=Z, l=Z, g=0.0):
    return {"t": t, "r": [round(v, 3) for v in r], "l": [round(v, 3) for v in l], "g": g}


def move(name, keys, note=""):
    MOVES[name] = {"k": keys, "note": note}


def mir(v):
    """a right-hand pose mirrored for the left hand"""
    return (-v[0], v[1], v[2], v[3], -v[4], -v[5])


def mirror_move(src, name, note=""):
    def one(k):
        o = {"t": k["t"], "r": [0] * 6, "l": [round(x, 3) for x in mir(k["r"])], "g": k["g"]}
        if "s" in k: o["s"] = k["s"]
        if "q" in k: o["lq"] = [k["q"][0], -k["q"][1], -k["q"][2], k["q"][3]]   # a turn mirrored across the middle
        return o
    MOVES[name] = {"k": [one(k) for k in MOVES[src]["k"]], "note": note}
    if "dir" in MOVES[src]: MOVES[name]["dir"] = -MOVES[src]["dir"]


# ------------------------------------------------------------------ melee: swords, whips, daggers, hammers
# (the owner, 21 Dec 2026: "the weapon slicing animations need a fix": grounded, heavy blows with a clear wind-up,
# a fast strike and a follow-through, like a real sword fight.) These are written as WHERE the fist is and WHICH WAY
# the weapon points (tools/anim_kit/fp_pose.py turns that into the grip's offsets), so every strike's path is a
# real arc that crosses the middle of the screen, where your target is, at the contact key.
# Every light blow lands at t = HIT and every heavy blow at t = HIT_HEAVY: the game's damage, hit-stop and sparks
# happen there (Player.try_fire holds the blow until the swing timer reaches it). A blow's length in seconds is its
# set's "len" / "len_heavy" (never longer than the weapon's own cooldown, so damage per second is unchanged).
# Phases of a light blow: 0 guard, ~.12 lifting, .22-.27 cocked and still (s 0: the hand stops there, the coil),
# .27-.36 the strike (fast), .36-.52 the follow-through carried past the target and stopped, then a slow recovery.
HIT = 0.36
HIT_HEAVY = 0.42


def P(t, h=None, d=None, s=None, e=None, l=Z):
    """a key: t, the fist's place h and the weapon's direction d in the view's frame (None: the guard), s the speed
    through the key (0 stops there, 1 the curve's own), e the way the edge leads (default: worked out from how the
    blade turns, or from the fist's travel), l the left grip's offset"""
    return {"t": t, "h": h, "d": d, "s": s, "e": e, "l": l}


SHOULDER = {"R": [0.225, -0.34, 0.02], "L": [-0.225, -0.34, 0.02]}   # where your shoulders are in the view (FPArms.shoulder_vm)
ARM = (0.32, 0.34)            # upper arm, forearm (the view's units: the body's arm at fp_arms.json scale)
POLE = [0.75, -1.0, 0.35]     # fp_arms.json pole: where the right elbow points
GRIP_BACK = 0.08              # the wrist sits about this far behind the grip, along the hand


def forearm(H, D, zg=None, side="R"):
    """the forearm's line (elbow to wrist) for a fist at H holding a weapon that points along D, as FPArms.solve would
    bend the arm (two bones, the elbow toward the pole, leaning a little toward where the hand points); zg is the
    grip's z (the hand runs along -z from wrist to knuckles) if known"""
    S = SHOULDER[side]; a, b = ARM
    W = H if zg is None else add(H, mul(zg, GRIP_BACK))
    d = sub(W, S); dl0 = length(d); dn = norm(d)
    dl = min(dl0, 0.9 * (a + b))
    ca = max(-1.0, min(1.0, (a * a + dl * dl - b * b) / (2 * a * dl)))
    pole = list(POLE)
    if side == "L": pole[0] = -pole[0]
    pd = sub(pole, mul(dn, dot(pole, dn))); pd = norm(pd)
    if zg is not None:
        ph = sub(zg, mul(dn, dot(zg, dn)))
        if length(ph) > 0.05:
            mx = add(mul(pd, 0.8), mul(norm(ph), 0.2 * min(1.0, length(ph) * 1.5)))
            if length(mx) > 0.2: pd = norm(mx)
    E = add(add(S, mul(dn, ca * a)), mul(pd, math.sqrt(max(0.0, 1 - ca * ca)) * a))
    Wc = add(S, mul(dn, dl))
    return norm(sub(Wc, E))


def carry(v, a, b):
    """v turned by the least turn that takes direction a onto b"""
    a = norm(a); b = norm(b)
    ax = cross(a, b); sn = length(ax); cs = dot(a, b)
    if sn < 1e-6: return v if cs > 0 else mul(v, -1.0)
    return apply(rotvec_to_mat(mul(ax, math.atan2(sn, cs) / sn)), v)


def grip_frame(H, D, side="R", z_prev=None, d_prev=None):
    """the grip's basis for a fist at H with the weapon along D, turned round the weapon so the hand runs on along the
    forearm (the wrist as straight as it can be: its bend is then only the weapon's slant off square to the forearm).
    Where the weapon runs nearly along the forearm (a thrust) that leaves the turn loose: then it keeps z_prev's (the
    key before), so the fist doesn't spin round the handle."""
    Y = norm(D); zg = None; F = None
    for _ in range(3):
        F = forearm(H, Y, zg, side)
        hy = sub(F, mul(Y, dot(F, Y)))
        z_opt = mul(norm(hy), -1.0) if length(hy) > 0.02 else None   # the hand's +y (wrist to knuckles) is the grip's -z
        if z_prev is not None:
            zc = carry(z_prev, d_prev, Y) if d_prev is not None else z_prev
            zp = sub(zc, mul(Y, dot(zc, Y)))
            w = 1.0 if z_opt is None and length(zp) < 0.05 else min(1.0, max(0.0, (length(hy) - 0.35) / 0.35))
            if z_opt is None: z_opt = norm(zp)
            if length(zp) > 0.05: z_opt = norm(add(mul(z_opt, w), mul(norm(zp), 1.0 - w)))
        zg = z_opt if z_opt is not None else [0.0, 0.0, 1.0]
    X = cross(Y, zg)
    return basis_cols(X, Y, zg), F


def wrist_bend(H, D, side="R"):
    """degrees the wrist bends for this pose (before FPArms eases it round the handle)"""
    B, F = grip_frame(H, D, side)
    hy = mul(col(B, 2), -1.0)
    return math.degrees(math.acos(max(-1.0, min(1.0, dot(F, hy)))))


def posed(name, stance, keys, note, hit=None):
    """a move from keys written as poses: where the fist is (h) and which way the weapon points (d). The grip's turn
    round the weapon is chosen so the hand runs on along the forearm (grip_frame); it is stored as "q", a quaternion
    [x, y, z, w] after the stance's own turn, played by FPMoves through Godot's spherical cubic (no Euler angles: a
    blade swinging through straight ahead would pass their gimbal lock, and each key turns the short way from the last)."""
    st = STANCE[stance]
    R0 = basis_from_euler(st["rr"]); R0t = transpose(R0)
    H = [k["h"] if k["h"] is not None else list(st["rp"]) for k in keys]
    D = [norm(k["d"]) if k["d"] is not None else col(R0, 1) for k in keys]
    n = len(keys)
    ht = hit if hit is not None else (HIT_HEAVY if "heavy" in name else HIT)
    ci = min(range(n), key=lambda i: abs(keys[i]["t"] - ht))
    out = []
    q_prev = [0.0, 0.0, 0.0, 1.0]
    z_prev = col(R0, 2)
    for i, k in enumerate(keys):
        if k["h"] is None:
            kk = K(k["t"], Z, k["l"]); q = [0.0, 0.0, 0.0, 1.0]; z_prev = col(R0, 2)
        else:
            Bk = grip_frame(H[i], D[i], "R", z_prev, D[i - 1] if i > 0 else None)[0]
            z_prev = col(Bk, 2)
            q = mat_to_quat(mat_mul(R0t, Bk))
            if qdot(q, q_prev) < 0: q = [-v for v in q]   # the same turn, kept on the same side as the key before
            kk = K(k["t"], [H[i][j] - st["rp"][j] for j in range(3)] + [0, 0, 0], k["l"])
            kk["q"] = [round(v, 5) for v in q]
        if qangle(q, q_prev) > 2.1: print("WARN", name, k["t"], "turns %.0f degrees from the key before" % math.degrees(qangle(q, q_prev)))
        q_prev = q
        if k["s"] is not None: kk["s"] = k["s"]
        out.append(kk)
    move(name, out, note)
    MOVES[name]["_h"] = H; MOVES[name]["_d"] = D   # for check(); not written out
    # which way the blow sweeps across the screen at contact (-1 right to left, 1 left to right, 0 down or ahead):
    # the camera's kick rolls with it (scripts/combat_feel.gd)
    dx = H[min(n - 1, ci + 1)][0] - H[max(0, ci - 1)][0]
    thrust = dot(D[max(0, ci - 1)], D[min(n - 1, ci + 1)]) > 0.95   # the blade hardly turns: a thrust
    MOVES[name]["dir"] = 0 if thrust else (-1 if dx < -0.08 else (1 if dx > 0.08 else 0))


# --- swords (slash). Light blows chain: forehand, backhand, overhead, thrust.
posed("slash_r2l", "sword", [
    P(0),
    P(.12, (.32, -.14, -.42), (.38, .86, .32)),
    P(.2, (.34, -.07, -.33), (.6, .58, .55), 0),             # cocked over the right shoulder, the blade laid back
    P(.245, (.35, -.06, -.31), (.65, .52, .55), 0),            # the coil: still
    P(.29, (.31, -.07, -.40), (.78, .36, -.3)),
    P(.325, (.22, -.08, -.48), (.36, .2, -.91)),
    P(HIT, (.12, -.1, -.52), (-.28, .08, -.96)),        # contact: the blade's front half runs through the middle
    P(.39, (0, -.14, -.52), (-.76, -.06, -.65)),
    P(.44, (-.12, -.21, -.47), (-.93, -.26, -.1)),
    P(.52, (-.17, -.26, -.42), (-.74, -.46, .35), 0),         # carried through, left and down, and stopped
    P(.72, (.06, -.25, -.47), (-.2, .45, .1)),
    P(1)],
    "light 1: a forehand cut, high right to low left")
posed("slash_l2r", "sword", [
    P(0),
    P(.12, (.14, -.14, -.40), (-.28, .86, .38)),
    P(.2, (0, -.1, -.35), (-.6, .56, .56), 0),               # wound across the chest, over the left shoulder
    P(.245, (-.02, -.09, -.34), (-.65, .5, .56), 0),
    P(.29, (-.03, -.09, -.42), (-.76, .36, -.3)),
    P(.325, (-.05, -.1, -.47), (-.38, .2, -.9)),
    P(HIT, (-.03, -.11, -.49), (.24, .06, -.97)),       # contact
    P(.39, (.07, -.15, -.49), (.72, -.08, -.69)),
    P(.44, (.19, -.21, -.46), (.95, -.25, -.12)),
    P(.52, (.27, -.27, -.42), (.74, -.46, .4), 0),            # carried out to the right
    P(.72, (.3, -.24, -.48), (.2, .7, .2)),
    P(1)],
    "light 2: the backhand, high left to low right")
posed("slash_over", "sword", [
    P(0),
    P(.12, (.22, -.08, -.38), (.12, .8, .55)),
    P(.2, (.15, .03, -.28), (.05, .48, .88), 0),             # raised over your head, the blade hanging back
    P(.245, (.15, .05, -.27), (.04, .42, .9), 0),
    P(.29, (.13, .03, -.37), (.02, .86, .5)),
    P(.325, (.1, -.01, -.46), (-.02, .76, -.64)),
    P(HIT, (.07, -.08, -.51), (-.04, .12, -.99)),       # contact: straight down through the middle
    P(.39, (.05, -.17, -.5), (-.04, -.45, -.89)),
    P(.44, (.04, -.25, -.46), (-.03, -.85, -.52)),
    P(.52, (.04, -.3, -.42), (-.02, -.93, -.36), 0),          # buried low
    P(.72, (.19, -.26, -.48), (.1, .6, -.3)),
    P(1)],
    "light 3: a downright cut from overhead")
posed("slash_thrust", "sword", [
    P(0),
    P(.12, (.3, -.2, -.38), (-.12, .4, -.9)),
    P(.2, (.31, -.17, -.22), (-.18, .24, -.95), 0),     # drawn back to the hip, the point on the target
    P(.245, (.31, -.165, -.2), (-.19, .23, -.95), 0),
    P(.29, (.25, -.16, -.33), (-.2, .21, -.96)),
    P(HIT, (.13, -.15, -.57), (-.2, .19, -.96)),   # driven home at the middle of the screen
    P(.42, (.12, -.155, -.6), (-.19, .18, -.97)),
    P(.52, (.13, -.16, -.58), (-.18, .19, -.97), 0),
    P(.74, (.24, -.2, -.5), (-.2, .5, -.84)),
    P(1)],
    "light 4 (finisher): a lunging thrust")
posed("slash_heavy", "sword", [
    P(0),
    P(.14, (.3, -.1, -.38), (.3, .9, .3), l=(.05, .04, .04, .1, 0, 0)),
    P(.28, (.3, .03, -.27), (.45, .56, .7), 0, l=(.12, .14, .08, .3, 0, 0)),   # high above the right shoulder, the blade behind you
    P(.33, (.31, .05, -.25), (.48, .5, .72), 0, l=(.12, .14, .08, .3, 0, 0)),  # held: everything coiled
    P(.365, (.28, .03, -.33), (.56, .78, .0), l=(.14, .1, -.02, 0, 0, 0)),
    P(.395, (.22, 0, -.43), (.38, .55, -.74)),
    P(HIT_HEAVY, (.12, -.07, -.5), (-.15, .2, -.97), l=(.15, .04, -.1, -.3, 0, 0)),   # contact
    P(.44, (0, -.15, -.5), (-.6, -.15, -.78)),
    P(.48, (-.13, -.26, -.45), (-.85, -.45, -.27), l=(.1, -.06, -.04, -.4, 0, 0)),
    P(.58, (-.19, -.32, -.4), (-.6, -.75, .25), 0),           # the weight carries it down to the left
    P(.68, (-.18, -.31, -.41), (-.58, -.76, .27), 0),         # and it stays there a moment
    P(.85, (.12, -.27, -.48), (-.1, .5, 0), l=(.04, -.03, 0, -.15, 0, 0)),
    P(1)],
    "heavy: a two-handed cleave from high right to low left")

# --- whips: the arm throws the lash and the wrist snaps it
posed("whip_crack", "sword", [
    P(0),
    P(.12, (.25, -.08, -.38), (.15, .85, .5)),
    P(.2, (.2, .04, -.27), (.1, .4, .91), 0),               # arm back over the shoulder
    P(.245, (.2, .05, -.26), (.1, .36, .93), 0),
    P(.29, (.17, .03, -.38), (.05, .9, .4)),
    P(.325, (.12, -.02, -.47), (0, .72, -.69)),
    P(HIT, (.09, -.07, -.52), (-.02, .05, -1)),         # the snap, through the middle
    P(.39, (.08, -.13, -.5), (-.02, -.5, -.87)),
    P(.45, (.09, -.12, -.48), (0, -.2, -.98)),                # the wrist pulls the crack back
    P(.55, (.12, -.14, -.48), (0, .2, -.98), 0),
    P(.76, (.24, -.19, -.5), (-.1, .7, -.5)),
    P(1)],
    "a lash cracked from overhead")
posed("whip_lash", "sword", [
    P(0),
    P(.12, (.33, -.15, -.42), (.5, .7, .3)),
    P(.2, (.35, -.12, -.33), (.8, .3, .52), 0),             # drawn out to the right, low
    P(.245, (.36, -.11, -.31), (.83, .25, .5), 0),
    P(.29, (.31, -.11, -.41), (.86, .15, -.3)),
    P(HIT, (.1, -.12, -.52), (-.3, .05, -.95)),         # flat across the middle
    P(.40, (-.06, -.15, -.5), (-.9, -.05, -.42)),
    P(.5, (-.14, -.2, -.44), (-.85, -.25, .45), 0),
    P(.74, (.12, -.22, -.48), (-.1, .6, -.2)),
    P(1)],
    "a lash thrown flat, right to left")



def retime(src, dst, hit_from, hit_to, note):
    """a copy of a move with its contact moved from hit_from to hit_to (the wind-up stretched, the rest squeezed)"""
    def f(t):
        return t / hit_from * hit_to if t <= hit_from else hit_to + (t - hit_from) / (1 - hit_from) * (1 - hit_to)
    MOVES[dst] = {"k": [dict(k, t=round(f(k["t"]), 4)) for k in MOVES[src]["k"]], "note": note}
    if "dir" in MOVES[src]: MOVES[dst]["dir"] = MOVES[src]["dir"]


retime("whip_crack", "whip_heavy", HIT, HIT_HEAVY, "heavy: the overhead crack with a longer draw")

# --- daggers: short, quick blows close in; the stab ends at the middle of the screen
posed("dag_stab", "dagger", [
    P(0),
    P(.12, (.29, -.2, -.38), (-.1, .32, -.94)),
    P(.2, (.3, -.18, -.27), (-.18, .26, -.95), 0),     # drawn back to the hip
    P(.245, (.3, -.175, -.26), (-.19, .25, -.95), 0),
    P(.29, (.23, -.16, -.4), (-.2, .22, -.95)),
    P(HIT, (.1, -.12, -.6), (-.2, .2, -.96)),      # driven in at the middle
    P(.43, (.09, -.12, -.62), (-.19, .19, -.96)),
    P(.52, (.1, -.13, -.6), (-.18, .2, -.96), 0),
    P(.74, (.22, -.18, -.52), (-.2, .45, -.87)),
    P(1)],
    "a stab, drawn back and driven in")
posed("dag_slash", "dagger", [
    P(0),
    P(.12, (.3, -.14, -.42), (.35, .85, .3)),
    P(.2, (.31, -.08, -.36), (.6, .6, .5), 0),               # cocked high right
    P(.245, (.32, -.07, -.35), (.64, .55, .5), 0),
    P(.29, (.27, -.08, -.44), (.75, .35, -.4)),
    P(HIT, (.1, -.1, -.54), (-.25, .05, -.97)),         # through the middle
    P(.40, (-.03, -.17, -.52), (-.85, -.25, -.45)),
    P(.5, (-.1, -.25, -.46), (-.7, -.55, .3), 0),
    P(.74, (.12, -.24, -.5), (-.1, .6, 0)),
    P(1)],
    "a falling slash, high right to low left")
posed("dag_back", "dagger", [
    P(0),
    P(.12, (.14, -.16, -.42), (-.3, .85, .35)),
    P(.2, (0, -.12, -.36), (-.62, .55, .55), 0),             # across the chest
    P(.245, (-.02, -.11, -.35), (-.66, .5, .55), 0),
    P(.29, (-.03, -.11, -.44), (-.78, .35, -.35)),
    P(HIT, (0, -.12, -.52), (.3, .05, -.95)),            # through the middle
    P(.40, (.13, -.17, -.5), (.88, -.2, -.42)),
    P(.5, (.24, -.25, -.45), (.75, -.5, .35), 0),
    P(.74, (.28, -.22, -.5), (.1, .7, 0)),
    P(1)],
    "a backhand slash, left to right")
posed("dag_flurry", "dagger", [
    P(0),
    P(.12, (.3, -.26, -.42), (.5, .3, -.5)),
    P(.2, (.3, -.31, -.38), (.75, -.4, -.25), 0),            # dropped low and right, the point down
    P(.245, (.3, -.32, -.37), (.76, -.45, -.2), 0),
    P(.29, (.24, -.26, -.47), (.5, -.25, -.83)),
    P(HIT, (.1, -.14, -.56), (-.3, .3, -.9)),           # ripping up through the middle
    P(.40, (-.03, -.06, -.52), (-.7, .6, -.4)),
    P(.5, (-.08, -.02, -.46), (-.55, .82, .15), 0),           # high on the left
    P(.74, (.15, -.14, -.48), (-.15, .85, -.3)),
    P(1)],
    "a rising rip, low right to high left")
posed("dag_heavy", "dagger", [
    P(0),
    P(.14, (.29, -.18, -.38), (-.15, .5, -.85), l=(.05, .04, .06, 0, 0, 0)),
    P(.28, (.31, -.13, -.22), (-.2, .38, -.9), 0, l=(.08, .06, -.1, -.2, 0, 0)),   # drawn far back, the off hand out to measure
    P(.33, (.31, -.125, -.2), (-.21, .37, -.9), 0, l=(.08, .06, -.1, -.2, 0, 0)),
    P(.37, (.24, -.13, -.34), (-.2, .3, -.93)),
    P(HIT_HEAVY, (.1, -.12, -.6), (-.2, .2, -.96), l=(.1, .04, -.2, -.3, .2, 0)),   # the whole body behind it
    P(.5, (.08, -.125, -.63), (-.19, .19, -.96)),
    P(.6, (.09, -.13, -.61), (-.18, .2, -.96), 0, l=(.08, .02, -.16, -.2, .1, 0)),
    P(.82, (.22, -.18, -.52), (-.2, .45, -.87), l=(.02, 0, -.03, 0, 0, 0)),
    P(1)],
    "heavy: a lunging stab, the off hand reaching")

# --- hammers: both hands on the haft (stance hammer_on); the head is the weight, so everything is slower and lands hard
posed("ham_over", "hammer_on", [
    P(0),
    P(.14, (.2, -.13, -.42), (.1, .92, .35)),
    P(.21, (.19, .01, -.3), (.12, .45, .88), 0),             # hauled up over the right shoulder, the head behind
    P(.25, (.19, .02, -.29), (.12, .4, .91), 0),             # the hang at the top
    P(.3, (.16, 0, -.37), (.08, .96, .25)),
    P(.33, (.11, -.04, -.45), (.03, .62, -.78)),
    P(HIT, (.08, -.09, -.5), (0, .24, -.97)),           # contact: the head at the middle of the screen
    P(.38, (.06, -.16, -.5), (0, -.28, -.96)),
    P(.42, (.05, -.24, -.47), (0, -.68, -.73)),
    P(.5, (.05, -.28, -.45), (0, -.8, -.6), 0),               # the weight lands and stays
    P(.62, (.05, -.285, -.45), (0, -.81, -.59), 0),
    P(.82, (.14, -.27, -.48), (.05, .4, -.6)),
    P(1)],
    "light 1: an overhead slam")
posed("ham_side", "hammer_on", [
    P(0),
    P(.14, (.25, -.16, -.43), (.4, .8, .3)),
    P(.21, (.3, -.12, -.33), (.75, .4, .52), 0),             # swung back to the right, the head out behind
    P(.25, (.31, -.11, -.32), (.78, .36, .5), 0),
    P(.3, (.27, -.11, -.41), (.88, .25, -.3)),
    P(HIT, (.12, -.12, -.52), (-.2, .12, -.97)),        # the head across the middle
    P(.39, (0, -.16, -.5), (-.8, -.05, -.6)),
    P(.45, (-.1, -.22, -.45), (-.95, -.25, -.1)),
    P(.54, (-.14, -.27, -.41), (-.75, -.45, .45), 0),          # the weight drags it round to the left
    P(.64, (-.14, -.275, -.41), (-.74, -.46, .46), 0),
    P(.84, (.1, -.26, -.48), (-.1, .6, 0)),
    P(1)],
    "light 2: a sweeping side blow")
posed("ham_heavy", "hammer_on", [
    P(0),
    P(.1, (.2, -.3, -.42), (.05, .75, -.6)),                  # a crouch first
    P(.24, (.19, .02, -.3), (.12, .5, .86)),
    P(.29, (.19, .05, -.27), (.12, .38, .92), 0),            # high above the head
    P(.34, (.19, .06, -.26), (.12, .35, .93), 0),            # hang there
    P(.37, (.15, .02, -.36), (.08, .96, .2)),
    P(.395, (.11, -.03, -.45), (.03, .65, -.76)),
    P(HIT_HEAVY, (.08, -.1, -.5), (0, .2, -.98)),        # contact
    P(.44, (.06, -.19, -.49), (0, -.35, -.94)),
    P(.48, (.05, -.27, -.46), (0, -.75, -.66)),
    P(.56, (.05, -.33, -.44), (0, -.86, -.5), 0),             # the ground shakes
    P(.72, (.05, -.335, -.44), (0, -.87, -.49), 0),
    P(.88, (.15, -.27, -.48), (.05, .4, -.6)),
    P(1)],
    "heavy: a leaping slam that shakes the ground")

# ------------------------------------------------------------------ thrown blades and axes
move("shur_a", [
    K(0), K(.18, (.04, .06, .08, .4, -.2, -.2)), K(.32, (.07, .11, .13, .7, -.32, -.32)),
    K(.5, (-.1, 0, -.25, -.8, .3, -.4)), K(.66, (-.15, -.05, -.2, -1.05, .42, -.42)),
    K(.84, (-.06, -.02, -.05, -.4, .15, -.15)), K(1)],
    "a throwing star flicked from the shoulder")
move("shur_b", [
    K(0), K(.2, (.13, .0, .04, .1, -.8, -1.2)), K(.38, (.08, .01, -.04, .05, -.3, -1.3)),
    K(.5, (-.14, .02, -.2, 0, .9, -1.3)), K(.66, (-.2, -.01, -.12, 0, 1.4, -1.2)),
    K(.86, (-.06, 0, -.02, 0, .4, -.3)), K(1)],
    "a sidearm throw")
move("boom_throw", [
    K(0), K(.16, (.08, .05, .06, .2, -.5, -.8)), K(.32, (.15, .1, .14, .3, -1.0, -1.25)),
    K(.44, (.06, .06, -.02, .1, -.2, -1.3)),
    K(.5, (-.08, .03, -.2, 0, .9, -1.3)), K(.64, (-.24, -.06, -.14, 0, 1.6, -1.2)),
    K(.84, (-.12, -.05, -.02, 0, .6, -.5)), K(1)],
    "a curved sidearm throw")
move("boom_over", [
    K(0), K(.16, (.02, .1, .08, .6, -.1, -.1)), K(.32, (.04, .2, .14, 1.1, -.15, -.2)),
    K(.5, (-.04, .02, -.24, -.7, .1, -.2)), K(.66, (-.08, -.12, -.18, -1.2, .1, -.1)),
    K(.86, (-.03, -.04, -.04, -.4, .03, 0)), K(1)],
    "an overhand throw")

# ------------------------------------------------------------------ spears
move("spear_thrust", [
    K(0), K(.16, (.03, -.01, .07, 0, 0, 0)),
    K(.32, (.05, -.015, .15, .05, 0, 0)),                                           # drawn back
    K(.44, (-.04, .015, -.14, 0, 0, 0)),
    K(.5, (-.085, .03, -.27, -.02, 0, 0)),
    K(.62, (-.095, .035, -.3, -.04, 0, 0)),
    K(.82, (-.04, .015, -.12, 0, 0, 0)), K(1)],
    "light 1: a straight thrust")
move("spear_twin", [
    K(0), K(.14, (.04, -.01, .12, 0, 0, 0)),
    K(.3, (-.07, .025, -.22, 0, .05, 0)),
    K(.4, (.03, -.01, .1, 0, 0, 0)),
    K(.5, (-.085, .03, -.27, -.03, -.05, 0)),
    K(.62, (-.09, .03, -.28, -.05, -.05, 0)),
    K(.84, (-.03, .01, -.1, 0, 0, 0)), K(1)],
    "light 2: two quick thrusts")
move("spear_sweep", [
    K(0), K(.18, (.08, .02, .06, 0, -.5, -.2)),
    K(.34, (.12, .04, .1, 0, -.85, -.3)),
    K(.5, (-.06, .02, -.12, -.1, .35, -.2)),
    K(.64, (-.18, 0, -.06, -.1, .75, -.2)),
    K(.84, (-.07, 0, 0, 0, .3, -.1)), K(1)],
    "light 3: a wide sweeping cut with the blade")
move("spear_heavy", [
    K(0), K(.14, (.03, -.04, .1, .1, 0, 0)),
    K(.34, (.07, -.07, .2, .15, 0, 0)),                                             # coiled low and back
    K(.44, (-.03, -.01, -.1, 0, 0, 0)),
    K(.5, (-.1, .035, -.31, -.03, 0, 0)),
    K(.66, (-.11, .025, -.34, -.05, 0, 0)),                                          # the whole body behind it
    K(.86, (-.05, .01, -.15, 0, 0, 0)), K(1)],
    "heavy: a driving lunge")

# ------------------------------------------------------------------ bows
move("bow_shot", [
    K(0), K(.14, (.03, 0, .05, 0, 0, 0)),
    K(.32, (.12, -.02, .17, 0, 0, .05), (0, .01, -.02, 0, 0, 0)),                   # drawn to the cheek
    K(.46, (.135, -.025, .2, 0, 0, .05), (0, .01, -.025, 0, 0, 0)),
    K(.5, (.14, -.025, .21, 0, 0, .1), (0, .02, .01, .15, 0, 0)),                   # loose: the bow kicks
    K(.62, (.17, -.03, .25, 0, -.2, .2), (0, .01, 0, .08, 0, 0)),                   # the string hand flies back
    K(.82, (.08, -.01, .1, 0, -.05, .05)), K(1)],
    "draw, aim, loose")
move("bow_fan", [
    K(0, Z, Z), K(.18, (.03, 0, .05, 0, 0, 0), (0, 0, 0, 0, 0, -.25)),
    K(.36, (.11, -.01, .16, 0, 0, .1), (0, .01, -.02, 0, 0, -.55)),                 # the bow canted flat
    K(.5, (.13, -.02, .2, 0, 0, .1), (.02, .02, .01, .12, .1, -.6)),
    K(.62, (.16, -.02, .24, 0, -.25, .2), (.04, .01, 0, .05, .2, -.55)),
    K(.84, (.05, 0, .06, 0, -.05, .05), (0, 0, 0, 0, .05, -.2)), K(1)],
    "a canted bow loosing a spread")
move("bow_heavy", [
    K(0), K(.2, (.08, -.01, .1, 0, 0, .05), (0, .02, -.01, 0, 0, 0)),
    K(.36, (.14, -.025, .21, 0, 0, .05), (0, .03, -.03, 0, 0, 0)),
    K(.42, (.146, -.026, .222, 0, 0, .05), (.003, .03, -.03, 0, 0, .02)),           # straining at full draw
    K(.47, (.144, -.025, .224, 0, 0, .05), (-.003, .03, -.03, 0, 0, -.02)),
    K(.5, (.15, -.025, .23, 0, 0, .1), (0, .04, .02, .22, 0, 0)),
    K(.64, (.19, -.03, .27, 0, -.3, .25), (0, .02, .01, .1, 0, 0)),
    K(.86, (.05, 0, .06, 0, -.05, .05)), K(1)],
    "heavy: a full straining draw")

# ------------------------------------------------------------------ staffs and spells (the left hand casts)
# the casting hand's turn from where it rests (STANCE staff lr) to palm out with the fingers up (C), and to palm
# down, thrown at the ground (D); c(k) is part of the way there
C = (1.3, 1.1, -.3)
D = (0, -.3, -1.85)


def c(k, pos, to=C):
    return (pos[0], pos[1], pos[2], to[0] * k, to[1] * k, to[2] * k)


move("bolt", [
    K(0), K(.2, (.01, .01, .06, .1, 0, 0), c(.25, (.02, -.02, .08)), .2),
    K(.38, (0, .02, .02, 0, 0, 0), c(.65, (.04, .02, .02)), .5),
    K(.5, (-.05, .04, -.2, -.15, 0, 0), c(1, (.07, .08, -.16)), 1.0),              # palm thrust with the staff
    K(.62, (-.05, .04, -.22, -.18, 0, 0), c(1.05, (.07, .08, -.18)), .8),
    K(.84, (-.02, .01, -.06, -.05, 0, 0), c(.3, (.02, .02, -.04)), .3), K(1, g=0)],
    "a bolt: staff and palm thrust together")
move("bolt_b", [
    K(0), K(.2, (.03, .03, .04, .25, 0, 0), Z, .2),
    K(.38, (.02, .1, .04, .5, 0, 0), c(.3, (.02, .06, .04)), .5),
    K(.5, (-.04, .02, -.22, -.35, 0, 0), c(.7, (.05, .04, -.1)), 1.0),             # the staff jabbed forward
    K(.64, (-.04, .01, -.22, -.4, 0, 0), c(.6, (.04, .03, -.08)), .7),
    K(.86, (-.01, 0, -.05, -.1, 0, 0), Z, .2), K(1)],
    "a bolt: the staff itself jabbed forward")
move("beam", [
    K(0), K(.15, (0, .02, .04, .05, 0, 0), c(.3, (.04, .04, .04)), .3),
    K(.3, (-.03, .04, -.12, -.1, 0, 0), c(1, (.08, .1, -.12)), .9),
    K(.4, (-.03, .045, -.14, -.11, 0, 0), (.081, .102, -.14, C[0], C[1], C[2] + .03), 1.0),   # held, trembling
    K(.5, (-.032, .04, -.15, -.1, 0, 0), (.079, .098, -.15, C[0], C[1], C[2] - .03), 1.0),
    K(.6, (-.03, .045, -.14, -.11, 0, 0), (.081, .1, -.14, C[0], C[1], C[2] + .03), 1.0),
    K(.72, (-.032, .042, -.15, -.1, 0, 0), c(1, (.08, .1, -.15)), .9),
    K(.88, (-.01, .01, -.04, -.03, 0, 0), c(.3, (.02, .02, -.03)), .3), K(1)],
    "a beam: both arms out, held against the push")
move("chain", [
    K(0), K(.18, (0, .02, .04, 0, 0, 0), (-.08, .06, .04, .5, .9, .1), .3),
    K(.34, (0, .03, -.04, -.1, 0, 0), (-.12, .1, -.06, .9, 1.2, 0), .6),           # fingers spread, left
    K(.5, (-.02, .03, -.12, -.15, 0, 0), (.1, .1, -.16, 1.0, .8, -.2), 1.0),
    K(.64, (-.02, .03, -.12, -.15, 0, 0), (.26, .08, -.12, 1.0, .4, -.3), .8),     # sweeping across
    K(.84, (0, .01, -.03, -.05, 0, 0), (.1, .02, -.03, .3, .2, -.1), .3), K(1)],
    "chain lightning: the left hand sweeps across")
move("meteor", [
    K(0), K(.14, (0, .06, .04, .3, 0, 0), c(.4, (.04, .08, .04)), .3),
    K(.32, (-.02, .24, .1, .9, 0, 0), (.1, .3, .06, 1.2, .9, 0), .8),              # both raised high
    K(.4, (-.02, .25, .08, .92, 0, 0), (.1, .31, .05, 1.22, .9, 0), 1.0),
    K(.5, (-.04, -.06, -.18, -.8, 0, 0), c(1, (.12, -.02, -.18), D), 1.0),         # brought down hard, palm down
    K(.62, (-.04, -.12, -.16, -1.1, 0, 0), c(1.08, (.12, -.08, -.16), D), .7),
    K(.84, (-.02, -.04, -.04, -.3, 0, 0), c(.3, (.04, -.02, -.04), D), .2), K(1)],
    "meteor: called down from the sky")
move("nova", [
    K(0), K(.16, (-.06, 0, .04, 0, .2, 0), (.14, .02, .04, .2, -.3, 0), .3),
    K(.34, (-.12, -.02, .08, 0, .4, 0), (.24, 0, .06, .3, -.5, .2), .7),           # gathered to the chest
    K(.44, (-.13, -.02, .08, 0, .42, 0), (.25, 0, .06, .32, -.5, .2), 1.0),
    K(.5, (.1, .06, -.1, -.1, -.3, 0), (-.2, .08, -.12, 1.0, 1.2, -.2), 1.0),      # flung wide, palm out
    K(.64, (.14, .08, -.1, -.15, -.4, 0), (-.28, .1, -.1, 1.0, 1.4, -.2), .8),
    K(.86, (.04, .02, -.02, 0, -.1, 0), (-.08, .02, -.02, .3, .3, 0), .2), K(1)],
    "nova: gathered in, flung out wide")
move("aura", [
    K(0), K(.2, (0, .02, .04, .1, 0, 0), (.16, .04, .08, .2, -.4, 0), .3),
    K(.38, (0, .04, .02, .2, 0, 0), (.2, .08, .1, .3, -.6, .2), .7),              # palm to the heart
    K(.5, (0, .08, -.02, .3, 0, 0), (.04, .2, -.04, 1.0, .6, -.2), 1.0),
    K(.66, (0, .1, -.02, .35, 0, 0), (-.06, .26, -.02, 1.2, .9, -.2), .9),        # lifted, opening
    K(.86, (0, .03, 0, .1, 0, 0), (-.02, .06, 0, .3, .2, 0), .3), K(1)],
    "an aura: drawn from the heart and lifted")
move("orbit", [
    K(0), K(.15, (0, .02, 0, 0, 0, 0), c(.8, (.06, .1, -.04)), .4),
    K(.3, (0, .02, 0, 0, 0, 0), c(.8, (.16, .04, -.08)), .6),
    K(.45, (0, .02, -.04, -.05, 0, 0), c(.8, (.1, -.05, -.1)), .9),                # a circle in the air
    K(.6, (0, .02, -.04, -.05, 0, 0), c(.8, (-.02, .02, -.1)), 1.0),
    K(.75, (0, .02, -.02, 0, 0, 0), c(.8, (.06, .1, -.06)), .7),
    K(.9, (0, .01, 0, 0, 0, 0), c(.25, (.02, .03, -.02)), .2), K(1)],
    "orbiting blades: the left hand circles")
move("siphon", [
    K(0), K(.2, (0, .02, 0, 0, 0, 0), c(.5, (.06, .08, -.1)), .3),
    K(.4, (-.02, .03, -.08, -.1, 0, 0), c(1, (.1, .12, -.28)), .7),                # reaching out
    K(.5, (-.02, .03, -.08, -.1, 0, 0), c(1, (.1, .12, -.3)), 1.0),
    K(.62, (0, .02, -.02, 0, 0, 0), (.08, .08, -.1, .5, .3, .2), 1.0),             # pulled back
    K(.78, (0, .02, .02, 0, 0, 0), (.06, .04, .06, .2, .1, .2), .6),
    K(.92, (0, .01, 0, 0, 0, 0), (.02, .01, .02, 0, 0, .1), .2), K(1)],
    "siphon: reach out and pull it back")
move("flask", [
    K(0), K(.16, Z, (.0, .06, .08, .6, .3, 0)), K(.32, Z, (-.04, .2, .14, 1.2, .5, .2)),  # wound back high
    K(.44, Z, (.02, .16, -.04, .8, .5, 0)),
    K(.5, (0, 0, -.03, -.05, 0, 0), (.06, .1, -.18, .3, .5, -.3), .2),              # lobbed
    K(.64, Z, (.08, .02, -.2, -.2, .3, -.6)), K(.84, Z, (.03, 0, -.05, 0, .1, -.2)), K(1)],
    "a flask lobbed overhand")
move("staff_heavy", [
    K(0), K(.16, (-.02, .08, .06, .4, 0, 0), (.08, .08, .06, .3, .2, 0), .3),
    K(.34, (-.06, .22, .12, .9, .1, 0), (.16, .22, .1, .8, .5, 0), .8),            # staff raised in both hands
    K(.42, (-.06, .23, .1, .92, .1, 0), (.17, .23, .08, .82, .5, 0), 1.0),
    K(.5, (-.06, -.1, -.16, -.6, .05, 0), c(.9, (.18, -.04, -.14), D), 1.0),       # driven into the ground
    K(.62, (-.06, -.16, -.14, -.75, .05, 0), c(.95, (.18, -.1, -.12), D), .9),
    K(.84, (-.02, -.04, -.03, -.2, 0, 0), c(.2, (.05, -.02, -.03), D), .3), K(1)],
    "heavy: the staff driven into the ground")

# ------------------------------------------------------------------ fists
move("fist_jab", [
    K(0), K(.18, (.01, -.01, .04, .05, 0, 0), (.01, .02, .02, 0, 0, 0)),
    K(.36, (-.02, .03, -.1, 0, .05, -.05)),
    K(.5, (-.06, .07, -.33, -.02, .1, -.12), (.02, .04, .03, 0, 0, 0)),             # snapped out
    K(.6, (-.06, .07, -.32, -.02, .1, -.12), (.02, .04, .03, 0, 0, 0)),
    K(.78, (-.02, .02, -.08, 0, .03, -.03)), K(1)],
    "light 1: a jab")
move("fist_cross", [
    K(0), K(.16, (.03, -.01, .06, 0, -.1, 0), (.02, .03, .03, 0, 0, 0)),
    K(.36, (-.04, .03, -.1, 0, .2, -.2), (.04, .04, .06, 0, 0, 0)),
    K(.5, (-.13, .08, -.35, 0, .32, -.42), (.06, .03, .08, 0, -.1, 0)),             # the hips turn into it
    K(.62, (-.14, .07, -.34, 0, .34, -.44), (.06, .03, .08, 0, -.1, 0)),
    K(.82, (-.04, .02, -.08, 0, .08, -.1)), K(1)],
    "light 2: a cross")
move("fist_hook", [
    K(0), K(.18, (.1, .03, .02, 0, -.35, .1)), K(.34, (.13, .06, -.04, 0, -.25, .2)),
    K(.5, (-.14, .08, -.22, 0, .9, .3), (.04, .04, .04, 0, 0, 0)),                  # elbow up, around
    K(.62, (-.2, .07, -.18, 0, 1.1, .3), (.04, .04, .04, 0, 0, 0)),
    K(.82, (-.06, .03, -.05, 0, .3, .1)), K(1)],
    "light 3: a hook")
move("fist_upper", [
    K(0), K(.18, (0, -.08, .02, .2, 0, -.6)), K(.34, (-.02, -.12, .02, .3, 0, -1.2)),  # dropped low, palm turning up
    K(.5, (-.06, .14, -.22, .8, .1, -1.4), (.02, .03, .03, 0, 0, 0)),
    K(.62, (-.06, .17, -.2, .9, .1, -1.4)),
    K(.82, (-.02, .04, -.05, .2, .03, -.4)), K(1)],
    "light 4 (finisher): an uppercut")
move("fist_heavy", [
    K(0), K(.14, (.06, 0, .08, 0, -.3, -.2), (.03, .04, .04, 0, 0, 0)),
    K(.34, (.14, .04, .16, 0, -.6, -.4), (.06, .06, .06, 0, 0, 0)),                 # wound right back
    K(.42, (.12, .05, .1, 0, -.4, -.5)),
    K(.5, (-.14, .07, -.38, 0, .4, -.55), (.08, .02, .1, 0, -.15, 0)),
    K(.64, (-.2, .04, -.34, 0, .6, -.6), (.08, .02, .1, 0, -.15, 0)),
    K(.84, (-.06, .01, -.08, 0, .15, -.15)), K(1)],
    "heavy: a haymaker")
for src, dst, note in [("fist_jab", "lfist_jab", "left hand: a jab"), ("fist_hook", "lfist_hook", "left hand: a hook"),
                       ("fist_upper", "lfist_upper", "left hand: an uppercut"),
                       ("slash_l2r", "lslash_a", "left blade: a cut"), ("dag_stab", "ldag_stab", "left blade: a stab")]:
    mirror_move(src, dst, note)

SETS = {
    "sword": {"light": ["slash_r2l", "slash_l2r", "slash_over", "slash_thrust"], "heavy": "slash_heavy", "left": ["lslash_a", "ldag_stab"], "len": 0.56, "len_heavy": 1.0},
    "slash": {"light": ["slash_r2l", "slash_l2r", "slash_over", "slash_thrust"], "heavy": "slash_heavy", "left": ["lslash_a", "ldag_stab"], "len": 0.56, "len_heavy": 1.0},
    "whip": {"light": ["whip_crack", "whip_lash"], "heavy": "whip_heavy", "len": 0.6, "len_heavy": 0.9},
    "dagger": {"light": ["dag_stab", "dag_slash", "dag_back", "dag_flurry"], "heavy": "dag_heavy", "left": ["ldag_stab", "lslash_a"], "len": 0.34, "len_heavy": 0.6},
    "shuriken": {"light": ["shur_a", "shur_b"], "heavy": "shur_a"},
    "axe": {"light": ["boom_throw", "boom_over"], "heavy": "boom_over"},
    "boomerang": {"light": ["boom_throw", "boom_over"], "heavy": "boom_over"},
    "hammer": {"light": ["ham_over", "ham_side"], "heavy": "ham_heavy", "len": 1.05, "len_heavy": 1.5},
    "spear": {"light": ["spear_thrust", "spear_twin", "spear_sweep"], "heavy": "spear_heavy"},
    "bow": {"light": ["bow_shot"], "heavy": "bow_heavy"},
    "scatter": {"light": ["bow_fan"], "heavy": "bow_heavy"},
    "staff": {"light": ["bolt", "bolt_b"], "heavy": "staff_heavy"},
    "bolt": {"light": ["bolt", "bolt_b"], "heavy": "staff_heavy"},
    "beam": {"light": ["beam"], "heavy": "staff_heavy"},
    "chain": {"light": ["chain"], "heavy": "staff_heavy"},
    "meteor": {"light": ["meteor"], "heavy": "meteor"},
    "nova": {"light": ["nova"], "heavy": "nova"},
    "aura": {"light": ["aura"], "heavy": "aura"},
    "orbit": {"light": ["orbit"], "heavy": "orbit"},
    "siphon": {"light": ["siphon"], "heavy": "siphon"},
    "flask": {"light": ["flask"], "heavy": "flask"},
    "fist": {"light": ["fist_jab", "fist_cross", "fist_hook", "fist_upper"], "heavy": "fist_heavy",
             "left": ["lfist_jab", "lfist_hook", "lfist_upper"]},
}


TUNE = {"hit": HIT, "hit_heavy": HIT_HEAVY, "combo_gap": 0.55, "blend_in": 0.3, "settle": 0.22, "breath": 0.004, "sway": 0.9}

# ------------------------------------------------------------------ the body behind the hands (third person)
# Each key also gets "b": [hips_yaw, chest_yaw, lean, side, crouch, step], what your third-person body does around the
# hands (scripts/tp_moves.gd). Radians and metres: yaw + turns to your left, lean + forward, side + bends to the right,
# crouch + drops the hips, step + takes the lead foot forward. Worked out from where the hands are, so every move gets
# a wind-up coil, an unwind through contact and an overshoot; heavies crouch and step deeper, thrusts and lunges step.
HEAVY = {"whip_heavy", "slash_heavy", "dag_heavy", "ham_heavy", "spear_heavy", "staff_heavy", "fist_heavy", "bow_heavy", "meteor"}
STEP = {"slash_thrust", "dag_heavy", "spear_thrust", "spear_twin", "spear_heavy", "fist_cross", "fist_heavy",
        "slash_heavy", "ham_heavy", "ham_over", "staff_heavy", "dag_stab", "ldag_stab"}


def clamp(v, a, b):
    return max(a, min(b, v))


def sstep(a, b, x):
    u = clamp((x - a) / (b - a), 0.0, 1.0)
    return u * u * (3 - 2 * u)


def body_of(name, k):
    r = k["r"]; l = k["l"]
    two = any(abs(v) > 0.001 for v in r)
    hx = r[0] if two else l[0] * 0.8
    # the chest follows the fist, not the blade's own turn (a cut's blade swings through 90 degrees in a few
    # hundredths of a second; the body can't, and in third person it would snap)
    yaw = -1.4 * hx + 0.15 * (r[4] if two else -l[4])
    yaw += 0.7 * (-r[2]) - 0.7 * (-l[2])          # a hand reaching forward brings its shoulder with it
    hk = 1.5 if name in HEAVY else 1.0
    yaw = clamp(yaw * (1.15 if name in HEAVY else 1.0), -0.75, 0.75)
    ry = r[1] if two else l[1]; rz = r[2] if two else l[2]
    lean = clamp(-0.9 * rz - 0.5 * ry, -0.25, 0.45)
    side = clamp(-0.6 * ry * (1 if hx >= 0 else -1), -0.2, 0.2)
    crouch = clamp(-0.3 * min(0.0, ry) * hk, 0.0, 0.12)
    # the lead foot steps in as the blow lands and stays planted through the follow-through (the blow's weight goes
    # through the floor), back by the recovery
    ht = HIT_HEAVY if name in HEAVY else HIT
    tt = k["t"]
    env = sstep(ht - 0.12, ht, tt) * (1.0 - sstep(ht + 0.25, ht + 0.45, tt))
    step = clamp(max(-0.5 * rz * hk, 0.13 * hk * env), 0.0, 0.26) if name in STEP else 0.0
    return [round(v, 3) for v in (0.55 * yaw, yaw, lean, side, crouch, step)]


for n, m in MOVES.items():
    for k in m["k"]:
        k["b"] = body_of(n, k)

BLADE = {"sword": (0.25, 0.7), "dagger": (0.12, 0.34), "hammer_on": (0.5, 0.66)}   # the weapon's striking part, metres along it


def check(name, stance, hit, secs):
    """print where the weapon is on the screen through a melee move: the fist, the striking part's middle and tip at
    the wind-up, contact and follow-through; how near the middle of the screen the striking part passes at contact;
    and the tip's top speed (m/s) for a blow lasting secs"""
    from fp_pose import screen, sample as fsample
    st = STANCE[stance]; K_ = MOVES[name]["k"]; a, b = BLADE[stance]

    def pose(t):
        r = fsample(K_, t, "r"); q = sample_quat(K_, t, "q")
        h = [st["rp"][j] + r[j] for j in range(3)]
        B = mat_mul(basis_from_euler(st["rr"]), quat_to_mat(q))
        return h, col(B, 1)

    def pt(t, k):
        h, d = pose(t)
        return add(h, mul(d, k))

    line = []
    for t in (0.22, 0.31, hit, 0.44, 0.52 if hit < 0.4 else 0.58):
        sc = [screen(pt(t, k)) for k in (0.0, (a + b) / 2, b)]
        line.append("t%.2f " % t + " ".join("(%+.2f,%+.2f)" % q if q else "(behind)" for q in sc))
    best = 9.0
    for i in range(21):
        q = screen(pt(hit, a + (b - a) * i / 20))
        if q: best = min(best, (q[0] ** 2 + q[1] ** 2) ** 0.5)
    vmax = 0.0; tmax = 0.0
    for i in range(400):
        t0 = i / 400; t1 = (i + 1) / 400
        v = length(sub(pt(t1, b), pt(t0, b))) / (secs / 400)
        if v > vmax: vmax = v; tmax = t0
    M = MOVES[name]
    bends = []
    for k, h in zip(M["k"], M.get("_h", [])):
        if not (0 < k["t"] < 1): continue
        B = mat_mul(basis_from_euler(st["rr"]), quat_to_mat(k.get("q", [0, 0, 0, 1])))
        F = forearm(h, col(B, 1), col(B, 2))
        bends.append("%.2f:%d" % (k["t"], math.degrees(math.acos(max(-1.0, min(1.0, -dot(F, col(B, 2))))))))
    vrec = 0.0
    for i in range(400):
        t0 = i / 400
        if t0 < 0.55: continue
        vrec = max(vrec, length(sub(pt(t0 + 1 / 400, b), pt(t0, b))) / (secs / 400))
    print("%-13s centre %.2f  top speed %4.1f m/s at t %.2f  home %.1f m/s  wrist %s" % (name, best, vmax, tmax, vrec, " ".join(bends)))
    for l_ in line: print("    " + l_)


if __name__ == "__main__":
    if "--check" in sys.argv:
        for n, stn, h, sec in [("slash_r2l", "sword", HIT, .56), ("slash_l2r", "sword", HIT, .56), ("slash_over", "sword", HIT, .56),
                               ("slash_thrust", "sword", HIT, .56), ("slash_heavy", "sword", HIT_HEAVY, 1.0),
                               ("whip_crack", "sword", HIT, .6), ("whip_lash", "sword", HIT, .6), ("whip_heavy", "sword", HIT_HEAVY, .9),
                               ("dag_stab", "dagger", HIT, .34), ("dag_slash", "dagger", HIT, .34), ("dag_back", "dagger", HIT, .34),
                               ("dag_flurry", "dagger", HIT, .34), ("dag_heavy", "dagger", HIT_HEAVY, .6),
                               ("ham_over", "hammer_on", HIT, 1.05), ("ham_side", "hammer_on", HIT, 1.05), ("ham_heavy", "hammer_on", HIT_HEAVY, 1.5)]:
            check(n, stn, h, sec)
        sys.exit(0)
    for s in SETS.values():
        for m in s.get("light", []) + [s.get("heavy")] + s.get("left", []):
            assert m is None or m in MOVES, m
    for n, m in MOVES.items():
        ts = [k["t"] for k in m["k"]]
        assert ts == sorted(ts) and ts[0] == 0 and ts[-1] == 1, n
    root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    out = {"_note": "Your first-person attack moves, written by tools/anim_kit/fp_moves.py (edit there, then run it). "
                    "Keys are offsets from the stance (q: a rotation vector after the stance's turn; s: speed through the key). "
                    "Melee moves land at tune.hit / tune.hit_heavy and last their set's len / len_heavy seconds; others "
                    "last 0.25 s with contact at t 0.5. dir: which way a blow sweeps at contact. Read by scripts/fp_moves.gd.",
           "tune": TUNE, "stance": STANCE, "sets": SETS,
           "moves": {n: {k: v for k, v in m.items() if not k.startswith("_")} for n, m in MOVES.items()}}
    with open(os.path.join(root, "data", "fp_moves.json"), "w") as f:
        json.dump(out, f, indent=1)
    print(len(MOVES), "moves,", len(SETS), "sets")
