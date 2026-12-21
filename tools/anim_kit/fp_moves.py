#!/usr/bin/env python3
"""Writes data/fp_moves.json: your own first-person attack moves (read by scripts/fp_moves.gd).

Each move is keyframes of OFFSETS from the family's stance. A key is (t, r, l, g):
  t  0..1 through the blow; contact is at t = 0.5 (the game's hit lands there)
  r  right grip: (x, y, z, rot_x, rot_y, rot_z)  metres and radians, the view's frame
     (x right, y up, z toward you; rot_x + tips the blade back toward you, rot_y + turns it left,
      rot_z + leans its top left)
  l  left grip, same frame
  g  staff glow 0..1
Keys are played through a time-aware Hermite curve (speed carries through each key), so the hand flows through them: give each move a wind-up
(anticipation), a fast strike, an overshoot past contact (follow-through) and a settle.
Run: python3 tools/anim_kit/fp_moves.py
"""
import json, os

Z = (0, 0, 0, 0, 0, 0)
MOVES = {}


def K(t, r=Z, l=Z, g=0.0):
    return {"t": t, "r": [round(v, 3) for v in r], "l": [round(v, 3) for v in l], "g": g}


def move(name, keys, note=""):
    MOVES[name] = {"k": keys, "note": note}


def mir(v):
    """a right-hand pose mirrored for the left hand"""
    return (-v[0], v[1], v[2], v[3], -v[4], -v[5])


def mirror_move(src, name, note=""):
    MOVES[name] = {"k": [{"t": k["t"], "r": [0] * 6, "l": [round(x, 3) for x in mir(k["r"])], "g": k["g"]}
                         for k in MOVES[src]["k"]], "note": note}


# ------------------------------------------------------------------ swords (slash), whips
move("slash_r2l", [
    K(0), K(.12, (.05, .02, .03, .1, -.35, -.6)),
    K(.26, (.16, .05, .07, .2, -.8, -1.15), (.02, .01, .02, 0, -.05, 0)),          # cocked right, blade laid flat
    K(.4, (.08, .03, -.05, .1, -.2, -1.25)),
    K(.5, (-.16, .01, -.15, .05, .65, -1.28), (.03, .02, .04, 0, .12, 0)),         # sweeping through the target
    K(.63, (-.4, -.04, -.06, 0, 1.35, -1.2), (.04, .02, .05, 0, .15, 0)),          # follow-through, overshoot
    K(.8, (-.26, -.05, 0, 0, .8, -.7)), K(1, (-.06, -.02, 0, 0, .25, -.15))],
    "light 1: a flat cut from right to left")
move("slash_l2r", [
    K(0, (-.06, -.02, 0, 0, .25, -.15)), K(.14, (-.14, .03, .02, .1, .45, .8)),
    K(.27, (-.3, .07, .02, .2, .55, 1.55), (.02, 0, .02, 0, .08, 0)),              # wound across the body, flat
    K(.41, (-.16, .04, -.09, .1, 0, 1.6)),
    K(.5, (.08, 0, -.17, .05, -.85, 1.6), (-.02, .01, .03, 0, -.1, 0)),
    K(.65, (.24, -.05, -.06, 0, -1.55, 1.5)),
    K(.82, (.11, -.04, 0, 0, -1.0, .8)), K(1, (.03, -.01, 0, 0, -.2, .1))],
    "light 2: the backhand, left to right")
move("slash_over", [
    K(0), K(.13, (-.02, .08, .04, .4, .05, -.05)),
    K(.28, (-.06, .17, .09, .98, .15, -.1), (.02, .04, .03, .2, 0, 0)),           # raised over the head
    K(.4, (-.08, .08, -.06, .1, .12, -.1)),
    K(.5, (-.1, -.06, -.2, -1.02, .1, -.1), (.03, -.02, -.02, -.1, 0, 0)),
    K(.64, (-.09, -.17, -.11, -1.48, .08, -.05)),                                   # buried low
    K(.82, (-.06, -.1, -.02, -.8, .06, 0)), K(1, (-.03, -.03, 0, -.25, .04, 0))],
    "light 3: straight down from overhead")
move("slash_thrust", [
    K(0), K(.15, (.03, 0, .08, -.4, .1, 0)),
    K(.3, (.03, -.01, .17, -.75, .15, 0), (.03, .02, .06, 0, 0, 0)),               # drawn back, point forward
    K(.42, (-.05, -.03, -.12, -.85, .25, .03)),
    K(.5, (-.12, -.05, -.26, -.85, .3, .05), (.04, .01, .08, 0, 0, 0)),            # low hand, the point runs up at the middle of your view
    K(.62, (-.13, -.055, -.285, -.9, .32, .1)),
    K(.8, (-.08, -.03, -.15, -.6, .15, .05)), K(1, (-.03, 0, -.04, -.25, .03, 0))],
    "light 4 (finisher): a lunging thrust")
move("slash_heavy", [
    K(0), K(.14, (.08, .06, .07, .4, -.35, -.3), (.05, .04, .04, .1, 0, 0)),
    K(.32, (.13, .21, .13, .9, -.6, -.7), (.12, .14, .08, .3, 0, 0)),              # both hands high and right
    K(.42, (.08, .12, .0, .2, -.1, -.8), (.14, .1, -.02, 0, 0, 0)),
    K(.5, (-.06, -.02, -.23, -.4, .8, -.85), (.15, .04, -.1, -.3, 0, 0)),
    K(.66, (-.31, -.23, -.06, -.6, 1.5, -.85), (.1, -.06, -.04, -.4, 0, 0)),       # carried through and down
    K(.84, (-.2, -.15, 0, -.4, .8, -.5), (.04, -.03, 0, -.15, 0, 0)), K(1, (-.06, -.04, 0, -.1, .2, -.15))],
    "heavy: a two-handed diagonal cleave")
move("whip_crack", [
    K(0), K(.15, (.01, .08, .06, .5, 0, 0)),
    K(.3, (.02, .18, .12, 1.12, -.05, .05)),                                        # arm back over the shoulder
    K(.42, (0, .14, -.05, .2, 0, 0)),
    K(.5, (-.02, .02, -.23, -.85, .05, 0)),                                          # the snap
    K(.58, (0, -.02, -.19, -1.05, .05, 0)),
    K(.7, (0, .03, -.1, -.45, 0, 0)),                                                # the wrist pulls the crack back
    K(.86, (0, .01, -.03, -.2, 0, 0)), K(1)],
    "a whip cracked from overhead")
move("whip_lash", [
    K(0), K(.2, (.12, .04, .05, .15, -.7, -1.1)), K(.36, (.08, .03, -.02, .1, -.2, -1.25)),
    K(.5, (-.16, .02, -.18, 0, 1.1, -1.3)), K(.6, (-.24, 0, -.12, 0, 1.6, -1.2)),
    K(.72, (-.12, .02, -.06, 0, .7, -.6)), K(1)],
    "a whip lashed sideways with a wrist snap")

# ------------------------------------------------------------------ daggers, thrown blades
move("dag_stab", [
    K(0), K(.2, (.02, -.01, .09, -.5, .05, 0)), K(.36, (0, -.02, .03, -.8, .15, 0)),
    K(.5, (-.08, -.05, -.29, -.85, .28, 0)), K(.6, (-.08, -.05, -.28, -.87, .3, 0)),
    K(.78, (-.03, -.02, -.1, -.55, .1, 0)), K(1)],
    "a quick stab")
move("dag_slash", [
    K(0), K(.2, (.08, .08, .04, .4, -.5, -.8)), K(.38, (.03, .05, -.04, .1, -.1, -.9)),
    K(.5, (-.12, -.04, -.16, -.2, .9, -.9)), K(.64, (-.2, -.1, -.08, -.3, 1.4, -.85)),
    K(.84, (-.08, -.04, 0, -.1, .5, -.3)), K(1)],
    "a falling diagonal slash")
move("dag_back", [
    K(0), K(.2, (-.16, .02, .02, .15, .5, 1.5)), K(.38, (-.1, .02, -.07, .1, -.1, 1.6)),
    K(.5, (.06, 0, -.17, .05, -1.1, 1.6)), K(.64, (.14, -.04, -.08, 0, -1.7, 1.5)),
    K(.84, (.06, -.02, 0, 0, -.6, .5)), K(1)],
    "a backhand slash")
move("dag_flurry", [
    K(0), K(.16, (.02, -.01, .06, -.7, .1, 0)), K(.3, (-.06, -.04, -.22, -.85, .26, 0)),
    K(.38, (0, -.02, .04, -.75, .12, 0)), K(.5, (-.1, -.05, -.3, -.86, .3, 0)),
    K(.6, (-.02, -.02, -.02, -.75, .15, 0)), K(.72, (-.12, -.04, -.28, -.86, .32, .05)),
    K(.88, (-.04, -.01, -.08, -.4, .08, 0)), K(1)],
    "three stabs in a breath")
move("dag_heavy", [
    K(0), K(.2, (.05, 0, .14, -.7, .05, 0), (.05, .04, .06, 0, 0, 0)),
    K(.4, (.02, -.02, .1, -.82, .12, 0), (.08, .06, -.1, -.2, 0, 0)),
    K(.5, (-.1, -.05, -.3, -.87, .3, 0), (.1, .04, -.2, -.3, .2, 0)),              # the off hand reaches out
    K(.66, (-.1, -.055, -.32, -.9, .32, 0), (.08, .02, -.16, -.2, .1, 0)),
    K(.85, (-.04, -.02, -.12, -.4, .08, 0), (.02, 0, -.03, 0, 0, 0)), K(1)],
    "heavy: a lunging stab, off hand reaching")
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

# ------------------------------------------------------------------ hammers
move("ham_over", [
    K(0), K(.12, (-.02, .06, .03, .35, .05, -.05), (.05, .05, .03, .2, 0, 0)),
    K(.3, (-.05, .2, .06, 1.15, .1, -.1), (.18, .2, .1, .6, 0, 0)),                # hauled up over the shoulder (not into your face)
    K(.38, (-.05, .19, .04, 1.05, .1, -.1), (.18, .19, .08, .55, 0, 0)),          # the hang at the top
    K(.46, (-.06, .08, -.08, -.2, .1, -.1), (.2, .08, -.06, -.1, 0, 0)),
    K(.5, (-.08, -.06, -.2, -1.1, .1, -.1), (.24, 0, -.1, -.5, 0, 0)),
    K(.6, (-.08, -.15, -.18, -1.55, .1, -.1), (.22, -.08, -.1, -.6, 0, 0)),       # the weight lands
    K(.76, (-.08, -.13, -.15, -1.45, .1, -.1), (.2, -.06, -.08, -.55, 0, 0)),
    K(1, (-.03, -.03, -.02, -.3, .03, 0), (.04, 0, 0, -.1, 0, 0))],
    "light 1: an overhead slam")
move("ham_side", [
    K(0), K(.16, (.08, .03, .08, .15, -.5, -.6), (.06, .02, .06, 0, 0, 0)),
    K(.34, (.16, .06, .16, .25, -1.0, -1.2), (.1, .04, .1, 0, -.2, 0)),
    K(.44, (.1, .04, .02, .1, -.3, -1.3), (.14, .03, 0, 0, 0, 0)),
    K(.5, (-.06, 0, -.2, 0, .9, -1.3), (.2, .01, -.12, 0, .2, 0)),
    K(.64, (-.23, -.06, -.1, 0, 1.4, -1.2), (.22, -.02, -.08, 0, .3, 0)),
    K(.84, (-.17, -.06, -.02, 0, .8, -.7), (.1, -.02, 0, 0, .1, 0)), K(1, (-.05, -.01, 0, 0, .2, -.1))],
    "light 2: a sweeping side blow")
move("ham_heavy", [
    K(0), K(.1, (0, -.04, .02, -.3, 0, 0), (.04, -.02, .02, 0, 0, 0)),             # a crouch first
    K(.28, (-.04, .22, .07, 1.25, .1, -.1), (.17, .24, .12, .7, 0, 0)),
    K(.4, (-.04, .24, .05, 1.3, .1, -.1), (.17, .25, .1, .72, 0, 0)),              # hang high
    K(.47, (-.06, .1, -.08, -.1, .1, -.1), (.2, .1, -.06, -.1, 0, 0)),
    K(.5, (-.08, -.08, -.22, -1.2, .1, -.1), (.24, -.02, -.12, -.55, 0, 0)),
    K(.58, (-.08, -.2, -.2, -1.65, .1, -.1), (.23, -.12, -.12, -.7, 0, 0)),       # the ground shakes
    K(.68, (-.07, -.17, -.19, -1.58, .1, -.1), (.22, -.1, -.11, -.66, 0, 0)),
    K(.8, (-.08, -.19, -.2, -1.62, .1, -.1), (.22, -.11, -.12, -.68, 0, 0)),
    K(1, (-.03, -.04, -.03, -.35, .03, 0), (.05, -.02, 0, -.15, 0, 0))],
    "heavy: a leaping slam that shakes the ground")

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
    "sword": {"light": ["slash_r2l", "slash_l2r", "slash_over", "slash_thrust"], "heavy": "slash_heavy", "left": ["lslash_a", "ldag_stab"]},
    "slash": {"light": ["slash_r2l", "slash_l2r", "slash_over", "slash_thrust"], "heavy": "slash_heavy", "left": ["lslash_a", "ldag_stab"]},
    "whip": {"light": ["whip_crack", "whip_lash"], "heavy": "whip_crack"},
    "dagger": {"light": ["dag_stab", "dag_slash", "dag_back", "dag_flurry"], "heavy": "dag_heavy", "left": ["ldag_stab", "lslash_a"]},
    "shuriken": {"light": ["shur_a", "shur_b"], "heavy": "shur_a"},
    "axe": {"light": ["boom_throw", "boom_over"], "heavy": "boom_over"},
    "boomerang": {"light": ["boom_throw", "boom_over"], "heavy": "boom_over"},
    "hammer": {"light": ["ham_over", "ham_side"], "heavy": "ham_heavy"},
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

TUNE = {"combo_gap": 0.55, "blend_in": 0.3, "settle": 0.22, "breath": 0.004, "sway": 0.9}

# ------------------------------------------------------------------ the body behind the hands (third person)
# Each key also gets "b": [hips_yaw, chest_yaw, lean, side, crouch, step], what your third-person body does around the
# hands (scripts/tp_moves.gd). Radians and metres: yaw + turns to your left, lean + forward, side + bends to the right,
# crouch + drops the hips, step + takes the lead foot forward. Worked out from where the hands are, so every move gets
# a wind-up coil, an unwind through contact and an overshoot; heavies crouch and step deeper, thrusts and lunges step.
HEAVY = {"slash_heavy", "dag_heavy", "ham_heavy", "spear_heavy", "staff_heavy", "fist_heavy", "bow_heavy", "meteor"}
STEP = {"slash_thrust", "dag_heavy", "spear_thrust", "spear_twin", "spear_heavy", "fist_cross", "fist_heavy",
        "slash_heavy", "ham_heavy", "ham_over", "staff_heavy", "dag_stab", "ldag_stab"}


def clamp(v, a, b):
    return max(a, min(b, v))


def body_of(name, k):
    r = k["r"]; l = k["l"]
    two = any(abs(v) > 0.001 for v in r)
    hx = r[0] if two else l[0] * 0.8
    yaw = -1.4 * hx + 0.15 * (r[4] if two else l[4])
    yaw += 0.7 * (-r[2]) - 0.7 * (-l[2])          # a hand reaching forward brings its shoulder with it
    hk = 1.5 if name in HEAVY else 1.0
    yaw = clamp(yaw * (1.15 if name in HEAVY else 1.0), -0.75, 0.75)
    ry = r[1] if two else l[1]; rz = r[2] if two else l[2]
    lean = clamp(-0.9 * rz - 0.5 * ry, -0.25, 0.45)
    side = clamp(-0.6 * ry * (1 if hx >= 0 else -1), -0.2, 0.2)
    crouch = clamp(-0.3 * min(0.0, ry) * hk, 0.0, 0.12)
    step = clamp(-0.5 * rz * hk, 0.0, 0.26) if name in STEP else 0.0
    return [round(v, 3) for v in (0.55 * yaw, yaw, lean, side, crouch, step)]


for n, m in MOVES.items():
    for k in m["k"]:
        k["b"] = body_of(n, k)

if __name__ == "__main__":
    for s in SETS.values():
        for m in s.get("light", []) + [s.get("heavy")] + s.get("left", []):
            assert m is None or m in MOVES, m
    for n, m in MOVES.items():
        ts = [k["t"] for k in m["k"]]
        assert ts == sorted(ts) and ts[0] == 0 and ts[-1] == 1, n
    root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    out = {"_note": "Your first-person attack moves, written by tools/anim_kit/fp_moves.py (edit there, then run it). "
                    "Keys are offsets from the stance; contact at t 0.5. Read by scripts/fp_moves.gd.",
           "tune": TUNE, "stance": STANCE, "sets": SETS, "moves": MOVES}
    with open(os.path.join(root, "data", "fp_moves.json"), "w") as f:
        json.dump(out, f, indent=1)
    print(len(MOVES), "moves,", len(SETS), "sets")
