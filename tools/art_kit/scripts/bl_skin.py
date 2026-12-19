"""Animals remodelled in Blender: a Skin-modifier armature of nodes laid on the creature's own joints (b4/<id>_joints.json),
with per-species radii (torso ellipses, muscle bulges on the limbs, cranium and muzzle), Subdivision Surface and a
Corrective Smooth pass; ears, horns, tusks, hooves, claws, beaks, wings and tail feathers are separate Blender meshes
(lofts and lathes) joined in. Output: b4v2/<id>_hi.npz (v, f, col, eye) + b4v2/<id>_joints.json, read by
v2_build_sdf.py (painterly detail and bakes) and the rig scripts, so the animations stay the same.
col: R body, G long hair / wool / mane, B keratin (hooves, claws, horns, beaks).  Run: bl/bin/python bl_skin.py -- <id> ..."""
import bpy, bmesh, sys, os, json, math
import numpy as np
from mathutils import Vector
sys.path.insert(0, "/home/claude/scripts")
A = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
def bl(P): P = np.asarray(P, np.float64); return np.stack([P[..., 0], -P[..., 2], P[..., 1]], -1)
def gm(P): P = np.asarray(P, np.float64); return np.stack([P[..., 0], P[..., 2], -P[..., 1]], -1)
V3 = lambda *a: np.array(a, np.float64)
def nz(v): n = np.linalg.norm(v); return v / n if n > 1e-9 else v

# ------------------------------------------------------------------ species (radii as fractions of H)
Q = {  # torso: (width, height) at hip, mid, chest, withers; neck r at base/top; cranium r; muzzle r; legs (upper, knee, shin, foot)
 "bear":   dict(torso=[(.24, .24), (.26, .26), (.27, .28), (.2, .22)], neck=(.17, .14), cran=.13, muz=.065, fleg=(.11, .08, .07, .075), hleg=(.13, .085, .065, .07), foot="paw", ears="round", ear=.05, tail=.035, claws=True, long=True),
 "boar":   dict(torso=[(.22, .26), (.24, .3), (.25, .33), (.18, .3)], neck=(.2, .17), cran=.15, muz=.07, fleg=(.07, .045, .035, .03), hleg=(.09, .05, .035, .03), foot="hoof", ears="pointed", ear=.07, tail=.02, tusks=True, snout=True, long=True),
 "pig":    dict(torso=[(.26, .28), (.29, .3), (.28, .3), (.2, .25)], neck=(.2, .17), cran=.15, muz=.08, fleg=(.08, .05, .04, .035), hleg=(.1, .055, .04, .035), foot="hoof", ears="floppy", ear=.09, tail=.015, snout=True, curly=True),
 "cow":    dict(torso=[(.2, .25), (.23, .29), (.22, .3), (.15, .24)], neck=(.13, .11), cran=.09, muz=.06, fleg=(.07, .045, .035, .035), hleg=(.09, .05, .035, .035), foot="hoof", ears="side", ear=.07, tail=.015, horns="cow", udder=True),
 "goat":   dict(torso=[(.15, .19), (.17, .22), (.17, .23), (.12, .19)], neck=(.08, .07), cran=.08, muz=.045, fleg=(.055, .035, .028, .028), hleg=(.07, .038, .028, .028), foot="hoof", ears="side", ear=.07, tail=.02, horns="goat", beard=True),
 "sheep":  dict(torso=[(.26, .28), (.29, .32), (.29, .33), (.22, .28)], neck=(.15, .1), cran=.085, muz=.05, fleg=(.06, .035, .028, .028), hleg=(.07, .038, .028, .028), foot="hoof", ears="side", ear=.07, tail=.04, wool=True),
 "dog":    dict(torso=[(.13, .16), (.14, .18), (.16, .21), (.12, .17)], neck=(.1, .085), cran=.1, muz=.05, fleg=(.06, .042, .035, .04), hleg=(.075, .045, .033, .04), foot="paw", ears="pointed", ear=.08, tail=.03),
 "cat":    dict(torso=[(.14, .16), (.13, .16), (.15, .18), (.11, .15)], neck=(.1, .085), cran=.12, muz=.055, fleg=(.055, .04, .032, .04), hleg=(.075, .045, .03, .04), foot="paw", ears="pointed", ear=.1, tail=.03, longtail=True),
 "fox":    dict(torso=[(.12, .15), (.12, .16), (.14, .19), (.1, .15)], neck=(.09, .08), cran=.1, muz=.04, fleg=(.05, .035, .028, .032), hleg=(.065, .04, .028, .032), foot="paw", ears="pointed", ear=.11, tail=.07, bushy=True, long=True),
 "rabbit": dict(torso=[(.24, .3), (.22, .28), (.2, .25), (.15, .2)], neck=(.13, .12), cran=.16, muz=.09, fleg=(.06, .045, .04, .045), hleg=(.13, .08, .05, .07), foot="paw", ears="long", ear=.12, tail=.1, puff=True),
 "rat":    dict(torso=[(.24, .26), (.25, .28), (.22, .25), (.16, .2)], neck=(.14, .12), cran=.14, muz=.05, fleg=(.07, .05, .04, .045), hleg=(.1, .06, .04, .05), foot="paw", ears="round", ear=.1, tail=.035, longtail=True, naked_tail=True),
}
BIRD = {
 "duck": dict(body=(.32, .27, .42), neck=.12, head=.15, beak="flat", leg=.03, toes="web", wing=.15, tailw=.18),
 "hen": dict(body=(.3, .32, .4), neck=.12, head=.13, beak="short", leg=.03, toes="claw", wing=.16, tailw=.22, comb=True),
 "rooster": dict(body=(.28, .3, .38), neck=.11, head=.13, beak="short", leg=.032, toes="claw", wing=.15, tailw=.3, comb=True, sickle=True),
 "owl": dict(body=(.36, .42, .38), neck=.2, head=.25, beak="hook", leg=.05, toes="talon", wing=.2, tailw=.18, disc=True, tufts=True),
 "raven": dict(body=(.25, .25, .4), neck=.11, head=.13, beak="long", leg=.025, toes="claw", wing=.16, tailw=.2),
 "eagle": dict(body=(.26, .27, .42), neck=.12, head=.13, beak="hook", leg=.04, toes="talon", wing=.18, tailw=.22, fluffy_legs=True),
}

PARTS = []      # (object, col (r,g,b), eye flag)
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True); PARTS.clear()
def mesh_obj(V, F, col=(1, 0, 0), eye=False, smooth=True, sub=0):
    me = bpy.data.meshes.new("p"); me.from_pydata(bl(V).tolist(), [], [list(map(int, f)) for f in F]); me.update()
    o = bpy.data.objects.new("p", me); bpy.context.scene.collection.objects.link(o)
    for p in me.polygons: p.use_smooth = smooth
    if sub: m = o.modifiers.new("s", "SUBSURF"); m.levels = sub
    PARTS.append((o, col, eye)); return o
def loft(rings, cap=True, **kw):
    R = np.asarray(rings, np.float64); nr, m = R.shape[:2]; V = list(R.reshape(-1, 3)); F = []
    for i in range(nr - 1):
        for j in range(m): a = i * m + j; b = i * m + (j + 1) % m; F.append([a, b, b + m, a + m])
    if cap:
        c0 = len(V); V.append(R[0].mean(0)); c1 = len(V); V.append(R[-1].mean(0))
        for j in range(m): F.append([c0, (j + 1) % m, j]); F.append([c1, (nr - 1) * m + j, (nr - 1) * m + (j + 1) % m])
    return mesh_obj(np.array(V), F, **kw)
def frame(d):
    d = nz(d); up = V3(0, 1, 0) if abs(d[1]) < 0.95 else V3(0, 0, 1); s = nz(np.cross(d, up)); u = np.cross(s, d); return s, u
def tube(path, r, seg=10, **kw):
    P = np.asarray(path, np.float64); n = len(P); r = np.broadcast_to(np.asarray(r, np.float64), (n,)); rings = []
    for i in range(n):
        d = P[min(i + 1, n - 1)] - P[max(i - 1, 0)]; s, u = frame(d); a = np.linspace(0, 2 * math.pi, seg, endpoint=False)
        rings.append(P[i] + r[i] * (np.cos(a)[:, None] * s + np.sin(a)[:, None] * u))
    return loft(rings, **kw)
def ellip(c, r, seg=16, **kw):
    rings = []
    for t in np.linspace(0.02, math.pi - 0.02, seg // 2 + 1):
        a = np.linspace(0, 2 * math.pi, seg, endpoint=False)
        rings.append(np.stack([c[0] + r[0] * math.sin(t) * np.cos(a), c[1] - r[1] * math.cos(t) * np.ones_like(a), c[2] + r[2] * math.sin(t) * np.sin(a)], 1))
    return loft(rings, **kw)
def flat_leaf(base, tip, width, thick, cup=0.3, n=10, k=9, side=None, **kw):
    """ear / feather / fin: a cupped leaf from base to tip"""
    d = tip - base; L = np.linalg.norm(d); d = d / L; s = nz(side) if side is not None else frame(d)[0]; u = nz(np.cross(s, d)); rings = []
    for t in np.linspace(0, 1, n):
        w = width * math.sin(math.pi * min(1, (t * 0.92 + 0.08))) ** 0.7 * (1 - 0.15 * t); xs = np.linspace(-1, 1, k)
        bend = cup * w * (xs ** 2)
        top = [base + d * L * t + s * w * x + u * (thick * (1 - t * 0.7) + bend[i]) for i, x in enumerate(xs)]
        bot = [base + d * L * t + s * w * x + u * (-thick * (1 - t * 0.7) + bend[i]) for i, x in enumerate(xs)][::-1]
        rings.append(np.array(top + bot[1:-1]))
    return loft(rings, **kw)

# ------------------------------------------------------------------ skin modifier body
class Skin:
    def __init__(s): s.P = []; s.R = []; s.E = []
    def node(s, p, rx, ry=None):   # x1.4: Skin + Subdivision shrink the hull to about 70% of the node radius
        s.P.append(np.asarray(p, np.float64)); s.R.append((rx * 1.4, (ry if ry is not None else rx) * 1.4)); return len(s.P) - 1
    def edge(s, a, b): s.E.append((a, b))
    def chain(s, pts, rads, start=None):
        ids = []
        for p, r in zip(pts, rads):
            i = s.node(p, *(r if isinstance(r, tuple) else (r,)));
            if ids: s.edge(ids[-1], i)
            elif start is not None: s.edge(start, i)
            ids.append(i)
        return ids
    def build(s, sub=2, smooth=6, col=(1, 0, 0)):
        me = bpy.data.meshes.new("skin"); me.from_pydata(bl(np.array(s.P)).tolist(), s.E, []); me.update()
        o = bpy.data.objects.new("skin", me); bpy.context.scene.collection.objects.link(o); bpy.context.view_layer.objects.active = o
        o.modifiers.new("skin", "SKIN")
        for i, sv in enumerate(me.skin_vertices[0].data): sv.radius = s.R[i]; sv.use_root = (i == 0)
        m = o.modifiers.new("sub", "SUBSURF"); m.levels = sub
        if smooth: c = o.modifiers.new("cs", "SMOOTH"); c.factor = 0.5; c.iterations = smooth
        PARTS.append((o, col, False)); return o

def lerp(a, b, t): return np.asarray(a) * (1 - t) + np.asarray(b) * t

# anatomy per species: withers height comes from the old joints (meta H); the rest is proportion
ANAT = {  # BL body length, D chest depth, legs: plantigrade/digit/hoof, neck (length, angle up deg), head (length), stance width
 "bear":   dict(BL=1.2, D=.58, leg="plant", neck=(.38, 18), head=.46, W=.42),
 "boar":   dict(BL=1.25, D=.6, leg="hoof", neck=(.26, 5), head=.55, W=.36),
 "pig":    dict(BL=1.3, D=.62, leg="hoof", neck=(.22, 8), head=.46, W=.4),
 "cow":    dict(BL=1.35, D=.52, leg="hoof", neck=(.42, 25), head=.42, W=.36),
 "goat":   dict(BL=1.05, D=.5, leg="hoof", neck=(.42, 45), head=.36, W=.3),
 "sheep":  dict(BL=1.1, D=.55, leg="hoof", neck=(.34, 35), head=.34, W=.34),
 "dog":    dict(BL=1.1, D=.5, leg="digit", neck=(.38, 32), head=.44, W=.28),
 "cat":    dict(BL=1.35, D=.45, leg="digit", neck=(.34, 38), head=.32, W=.24),
 "fox":    dict(BL=1.35, D=.44, leg="digit", neck=(.38, 35), head=.42, W=.24),
 "rabbit": dict(BL=1.15, D=.6, leg="plant", neck=(.3, 50), head=.38, W=.34),
 "rat":    dict(BL=1.7, D=.6, leg="plant", neck=(.32, 20), head=.48, W=.4),
}
def joints_for(sid, Jold):
    H = Jold["meta"]["H"]; P = ANAT[sid]; BL = P["BL"] * H; D = P["D"] * H; W = P["W"] * H / 2
    plant = P["leg"] == "plant"
    zh, zw = -BL / 2, BL / 2; yh, yw = H * 0.97, H
    J = {"meta": dict(Jold["meta"])}
    J["spine"] = [[0, yh, zh], [0, (yh + yw) / 2 + 0.03 * H, zh * 0.2], [0, yw - 0.01 * H, zw * 0.6], [0, yw, zw]]
    nl, na = P["neck"][0] * H, math.radians(P["neck"][1])
    n0 = np.array(J["spine"][-1]); n2 = n0 + np.array([0, math.sin(na), math.cos(na)]) * nl
    J["neck"] = [n0.tolist(), ((n0 + n2) / 2).tolist(), n2.tolist()]
    hl = P["head"] * H; hdir = np.array([0, -math.sin(math.radians(25)), math.cos(math.radians(25))])
    h1 = n2 + hdir * hl; J["head"] = [n2.tolist(), h1.tolist()]
    J["jaw"] = [(n2 + hdir * 0.1 * hl - np.array([0, 0.12 * hl, 0])).tolist(), (h1 - np.array([0, 0.12 * hl, 0]) - hdir * 0.05 * hl).tolist()]
    belly = yw - D
    for key, side, front in (("fl", 1, True), ("fr", -1, True), ("hl", 1, False), ("hr", -1, False)):
        x = side * W; z0 = zw - 0.12 * H if front else zh + 0.06 * H
        top = [x * 0.75, (yw if front else yh) - 0.08 * H, z0]
        if front:
            el = [x, belly + 0.02 * H, z0 - 0.06 * H]; wr = [x, (0.1 if plant else 0.24) * H, z0 - 0.02 * H]
        else:
            el = [x, belly + 0.08 * H, z0 + 0.12 * H]; wr = [x, (0.08 if plant else 0.3) * H, z0 - 0.12 * H]
        fe = [x, 0.05 * H, wr[2] + (0.08 if plant else 0.03) * H]; toe = [x, 0.0, fe[2] + (0.12 if plant else 0.08) * H]
        J[key] = [top, el, wr, fe, [fe[0], fe[1] - 0.004 * H, fe[2]], toe]
    t0 = np.array([0, yh + 0.02 * H, zh - 0.08 * H])
    J["tail"] = [(t0 + np.array([0, -0.06, -0.1]) * H * f).tolist() for f in (0, 0.33, 0.66, 1.0)]
    hc = n2 + hdir * 0.2 * hl
    J["ears"] = [[(hc + np.array([0.09 * s * H, 0.1 * H, -0.02 * H])).tolist(), (hc + np.array([0.12 * s * H, 0.22 * H, -0.04 * H])).tolist()] for s in (1, -1)]
    J["meta"]["L"] = BL
    return J

# ---------------- section-modelled quadrupeds
SEC = {  # proportions of H: torso keys at t = rump..chest front: (back y, belly y, half width); head: cranium r, muzzle length, muzzle r, stop
 "bear":   dict(back=[.9, .98, 1.02, 1.08, 1.0], belly=[.52, .44, .42, .42, .55], wid=[.2, .23, .25, .24, .2], neckr=.2, cran=.16, mlen=.42, mr=.075, stop=.05, thigh=.17, arm=.14, shin=.1, fore=.1, paw=.11),
 "boar":   dict(back=[.88, .95, 1.0, 1.08, 1.0], belly=[.5, .42, .38, .4, .55], wid=[.16, .19, .2, .21, .17], neckr=.2, cran=.15, mlen=.55, mr=.065, stop=.01, thigh=.13, arm=.11, shin=.055, fore=.055, paw=.045),
 "pig":    dict(back=[.9, .98, 1.0, 1.0, .95], belly=[.42, .36, .35, .38, .5], wid=[.2, .23, .24, .22, .18], neckr=.19, cran=.15, mlen=.45, mr=.08, stop=.01, thigh=.14, arm=.11, shin=.055, fore=.055, paw=.045),
 "cow":    dict(back=[.98, 1.0, .98, 1.0, 1.0], belly=[.6, .46, .4, .44, .55], wid=[.19, .21, .23, .21, .16], neckr=.14, cran=.11, mlen=.5, mr=.065, stop=.01, thigh=.13, arm=.1, shin=.045, fore=.045, paw=.045),
 "goat":   dict(back=[.97, 1.0, 1.0, 1.0, 1.0], belly=[.6, .5, .48, .5, .62], wid=[.13, .15, .17, .15, .12], neckr=.08, cran=.09, mlen=.5, mr=.045, stop=.02, thigh=.09, arm=.075, shin=.035, fore=.035, paw=.035),
 "sheep":  dict(back=[.95, 1.0, 1.0, 1.0, .98], belly=[.52, .45, .44, .46, .58], wid=[.2, .23, .24, .23, .19], neckr=.12, cran=.09, mlen=.45, mr=.05, stop=.02, thigh=.11, arm=.08, shin=.035, fore=.035, paw=.035),
 "dog":    dict(back=[.95, .96, .98, 1.0, 1.0], belly=[.62, .58, .5, .45, .55], wid=[.11, .1, .14, .15, .13], neckr=.11, cran=.11, mlen=.48, mr=.055, stop=.05, thigh=.1, arm=.08, shin=.045, fore=.045, paw=.05),
 "cat":    dict(back=[.98, 1.02, 1.0, .98, 1.0], belly=[.6, .55, .5, .48, .58], wid=[.11, .1, .13, .13, .12], neckr=.1, cran=.13, mlen=.32, mr=.065, stop=.05, thigh=.1, arm=.07, shin=.04, fore=.04, paw=.05),
 "fox":    dict(back=[.95, .97, .98, 1.0, 1.0], belly=[.62, .58, .52, .48, .58], wid=[.1, .095, .12, .13, .11], neckr=.1, cran=.1, mlen=.55, mr=.045, stop=.04, thigh=.09, arm=.07, shin=.038, fore=.038, paw=.042),
 "rabbit": dict(back=[1.0, 1.08, 1.0, .9, .85], belly=[.3, .25, .28, .32, .4], wid=[.24, .22, .2, .18, .15], neckr=.15, cran=.17, mlen=.4, mr=.1, stop=.02, thigh=.2, arm=.08, shin=.07, fore=.05, paw=.06),
 "rat":    dict(back=[.95, 1.05, 1.0, .9, .85], belly=[.35, .3, .3, .35, .45], wid=[.22, .25, .24, .2, .16], neckr=.15, cran=.15, mlen=.6, mr=.07, stop=.02, thigh=.15, arm=.09, shin=.06, fore=.055, paw=.06),
}
def section(c, up, top, bot, w, n=20, sq=2.4):
    """cross-section ring around centre c: 'up' is height direction, x is across; top/bot heights, half width w"""
    a = np.linspace(0, 2 * math.pi, n, endpoint=False); ca, sa = np.cos(a), np.sin(a)
    xs = w * np.sign(ca) * np.abs(ca) ** (2 / sq); h = np.where(sa > 0, top, bot) * np.sign(sa) * np.abs(sa) ** (2 / sq)
    side = V3(1, 0, 0)
    return np.array([c + side * x + up * y for x, y in zip(xs, h)])
def limb(pts, radii, depth=None, n=14):
    """limb lofted through joint points with radii (across x) and depth (front-back) per point"""
    P = [np.asarray(p, np.float64) for p in pts]; rings = []
    for i, p in enumerate(P):
        d = nz(P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]); s = V3(1, 0, 0); f = nz(np.cross(s, d))
        a = np.linspace(0, 2 * math.pi, n, endpoint=False); r = radii[i]; dp = depth[i] if depth else r
        rings.append(np.array([p + s * r * math.cos(t) + f * dp * math.sin(t) for t in a]))
    return loft(rings, sub=1)
def quad(sid, J, S):
    H = J["meta"]["H"]; k = H; P_ = SEC[sid]
    sp = [np.array(p) for p in J["spine"]]; nk = [np.array(p) for p in J["neck"]]; hd = [np.array(p) for p in J["head"]]
    zr = sp[0][2] - 0.1 * k; zf = sp[3][2] + 0.04 * k
    # torso: sections from rump to chest front
    ts = np.linspace(0, 1, 16); rings = []
    kt = np.linspace(0, 1, 5)
    for t in ts:
        z = zr + (zf - zr) * t; back = np.interp(t, kt, P_["back"]) * k; belly = np.interp(t, kt, P_["belly"]) * k; w = np.interp(t, kt, P_["wid"]) * k
        end = min(1.0, t / 0.08, (1 - t) / 0.06) if t < 0.08 or t > 0.94 else 1.0
        yc = (back + belly) / 2; c = V3(0, yc, z)
        rings.append(section(c, V3(0, 1, 0), (back - yc) * (0.35 + 0.65 * end), (yc - belly) * (0.35 + 0.65 * end), w * (0.35 + 0.65 * end), 24, 2.6))
    body = loft(rings, sub=1)
    # neck: from the chest front up to the head base
    n0 = V3(0, P_["back"][-1] * k * 0.85, zf - 0.16 * k); n1 = nk[2] + nz(hd[1] - hd[0]) * 0.06 * k; nr = P_["neckr"] * k; rings = []
    for t in np.linspace(0, 1, 8):
        c = lerp(n0, n1, t); d = nz(n1 - n0); up = nz(np.cross(d, V3(1, 0, 0))) * -1
        if up[1] < 0: up = -up
        rings.append(section(c, up, nr * (1.25 - 0.4 * t), nr * (1.35 - 0.5 * t), nr * (1.1 - 0.3 * t), 18, 2.2))
    neck = loft(rings, sub=1)
    # head: cranium -> stop -> muzzle, lower jaw line flatter
    d = hd[1] - hd[0]; L = np.linalg.norm(d); dn = d / L; s_, u_ = frame(d); cr = P_["cran"] * k; mr = P_["mr"] * k; ml = P_["mlen"]; rings = []
    for t in np.linspace(0, 1, 14):
        c = hd[0] + d * (0.05 + 0.95 * t)
        if t < 1 - ml: f = t / (1 - ml); top = cr * (0.85 + 0.15 * math.sin(math.pi * f)); bot = cr * 0.95; w = cr * (0.9 + 0.1 * math.sin(math.pi * f))
        else:
            f = (t - (1 - ml)) / ml; top = (mr + (cr - mr) * (1 - f) ** 1.6) - P_["stop"] * k * math.sin(math.pi * min(1, f * 3)) * 0.6; bot = mr * 1.1 + (cr - mr) * (1 - f) ** 1.3; w = mr * 0.95 + (cr * 0.8 - mr) * (1 - f) ** 1.4
        if t > 0.96: sc = max(0.25, (1 - t) / 0.04); top *= sc; bot *= sc; w *= sc
        rings.append(section(c, u_, top, bot, w, 20, 2.2))
    head = loft(rings, sub=1)
    # legs
    limbs = []
    for key in ("fl", "fr", "hl", "hr"):
        L_ = [np.array(p) for p in J[key]]; front = key[0] == "f"
        top = L_[0] + V3(0, 0.04 * k, 0); mid = lerp(L_[0], L_[1], 0.55)
        if front: R = [P_["arm"] * 1.25, P_["arm"], P_["fore"] * 1.3, P_["fore"], P_["fore"] * 0.85, P_["paw"] * 0.8, P_["paw"] * 0.75]; Dp = [r * (1.6 if i < 2 else 1.1) for i, r in enumerate(R)]
        else: R = [P_["thigh"] * 1.05, P_["thigh"], P_["shin"] * 1.5, P_["shin"] * 1.05, P_["shin"] * 0.85, P_["paw"] * 0.8, P_["paw"] * 0.75]; Dp = [r * (1.9 if i < 2 else 1.15) for i, r in enumerate(R)]
        pts = [top, mid, L_[1], lerp(L_[1], L_[2], 0.5), L_[2], L_[3] + V3(0, 0.01 * k, 0), L_[5] + V3(0, 0.02 * k, 0)]
        limbs.append(limb(pts, [r * k for r in R], [r * k for r in Dp]))
        if S["foot"] != "hoof": limbs.append(ellip(V3(L_[5][0], P_["paw"] * k * 0.55, (L_[3][2] + L_[5][2]) / 2), (P_["paw"] * k * 0.95, P_["paw"] * k * 0.6, P_["paw"] * k * 1.35), 14))
    # tail
    tl = [np.array(p) for p in J["tail"]]; tr = S["tail"] * k
    if S.get("longtail") or S.get("bushy"):
        dd = nz(V3(0, -0.35, -1)); tl = [tl[0] + dd * H * f * (1.1 if S.get("longtail") else 0.8) + V3(0, -0.12 * H * f * f, 0) for f in (0.0, 0.25, 0.5, 0.75, 1.0)]
    if S.get("puff"): ellip(tl[0], (tr, tr, tr), 14, col=(0, 1, 0))
    elif S.get("bushy"): tube(tl, [tr * 0.6, tr * 1.3, tr * 1.6, tr * 1.3, tr * 0.3], 12, col=(0, 1, 0), sub=1)
    elif S.get("curly"):
        a = np.linspace(0, 3.5 * math.pi, 20); c0 = tl[0]
        tube(np.stack([c0[0] + 0.03 * k * np.cos(a), c0[1] + 0.03 * k * np.sin(a) - 0.02 * k * a / 10, c0[2] - 0.02 * k - 0.006 * k * a], 1), tr, 8, sub=1)
    else: limbs.append(tube([V3(0, tl[0][1] - 0.02 * k, zr + 0.06 * k)] + tl[1:], [tr * 1.5] + [tr * (1.1 - 0.6 * i / max(1, len(tl) - 1)) for i in range(1, len(tl))], 10, sub=1))
    fuse(body, [neck, head] + limbs, H)
    # ears, eyes, nose and species features (separate surfaces)
    cr = P_["cran"] * k; mz = mr
    for i, (b, t) in enumerate(J["ears"]):
        b = np.array(b); e = S["ear"] * k; side = 1 if b[0] > 0 else -1
        b = hd[0] + d * 0.2 + u_ * cr * 0.8 + s_ * side * cr * 0.5
        up_ = nz(u_ * 1.0 + s_ * side * 0.35 - dn * 0.25)
        if S["ears"] == "round": flat_leaf(b, b + up_ * e * 1.2, e * 0.75, e * 0.12, 0.5)
        elif S["ears"] == "pointed": flat_leaf(b, b + up_ * e * 1.9, e * 0.6, e * 0.1, 0.45)
        elif S["ears"] == "long": flat_leaf(b, b + nz(up_ - dn * 0.3) * e * 3.6, e * 0.55, e * 0.08, 0.5)
        elif S["ears"] == "floppy": flat_leaf(b, b + nz(s_ * side * 0.7 + dn * 0.6 - u_ * 0.2) * e * 1.5, e * 0.7, e * 0.07, 0.3)
        else: flat_leaf(b, b + nz(s_ * side + u_ * 0.15 - dn * 0.2) * e * 1.6, e * 0.5, e * 0.08, 0.4)
    for side in (1, -1):
        c = hd[0] + d * (0.36 if ml < 0.5 else 0.3) + u_ * cr * 0.42 + s_ * side * cr * 0.78
        ellip(c, (cr * 0.15,) * 3, 12, eye=True)
    tipp = hd[0] + d * 0.99
    if S.get("snout"):
        tube([hd[0] + d * 0.93, hd[0] + d * 1.03], mz * 0.9, 16)
        for side in (1, -1): ellip(hd[0] + d * 1.03 + s_ * side * mz * 0.3, (mz * 0.15, mz * 0.2, mz * 0.08), 8, col=(0, 0, 1))
    else: ellip(tipp + u_ * mz * 0.25, (mz * 0.5, mz * 0.35, mz * 0.35), 12, col=(0, 0, 1))
    if S.get("tusks"):
        for side in (1, -1): tube([hd[0] + d * 0.8 + s_ * side * mz * 0.8 - u_ * mz * 0.3, hd[0] + d * 0.85 + s_ * side * mz * 1.3 + u_ * mz * 0.6, hd[0] + d * 0.75 + s_ * side * mz * 1.4 + u_ * mz * 1.3], [mz * 0.18, mz * 0.12, mz * 0.02], 8, col=(0, 0, 1))
    if S.get("horns") == "cow":
        for side in (1, -1):
            b = hd[0] + d * 0.08 + u_ * cr * 0.85 + s_ * side * cr * 0.6
            tube([b, b + s_ * side * cr * 1.3 + u_ * cr * 0.2, b + s_ * side * cr * 2.0 + u_ * cr * 0.9 + d * 0.1], [cr * 0.22, cr * 0.15, cr * 0.03], 10, col=(0, 0, 1))
    if S.get("horns") == "goat":
        for side in (1, -1):
            b = hd[0] + d * 0.15 + u_ * cr * 0.9 + s_ * side * cr * 0.35; a = np.linspace(0, 1, 12)
            path = [b + u_ * cr * 2.2 * math.sin(t * 1.6) - dn * cr * 2.6 * (1 - math.cos(t * 1.6)) + s_ * side * cr * 0.4 * t for t in a]
            tube(path, cr * 0.22 * (1 - 0.85 * a), 10, col=(0, 0, 1))
    if S.get("beard"): tube([hd[0] + d * 0.85 - u_ * mz * 0.8, hd[0] + d * 0.8 - u_ * mz * 2.6], [mz * 0.35, mz * 0.08], 8, col=(0, 1, 0))
    if S.get("udder"): ellip(V3(0, P_["belly"][1] * k, lerp(zr, zf, 0.3)), (0.09 * k, 0.07 * k, 0.1 * k), 14)
    if S.get("wool"):
        rng = np.random.default_rng(5)
        for i in range(110):
            t = rng.uniform(0.02, 0.98); z = zr + (zf - zr) * t; back = np.interp(t, kt, P_["back"]) * k; belly = np.interp(t, kt, P_["belly"]) * k; w = np.interp(t, kt, P_["wid"]) * k
            a = rng.uniform(-0.5, math.pi + 0.5); yc = (back + belly) / 2
            c = V3(math.cos(a) * w * 0.98, yc + math.sin(a) * (back - yc if math.sin(a) > 0 else yc - belly) * 0.98, z)
            ellip(c, (0.07 * k,) * 3, 10, col=(0, 1, 0))
    for key in ("fl", "fr", "hl", "hr"):
        L_ = [np.array(p) for p in J[key]]; fr = P_["paw"] * k
        if S["foot"] == "hoof":
            g = V3(L_[5][0], 0.0, (L_[3][2] + L_[5][2]) / 2); a = np.linspace(0, 2 * math.pi, 14, endpoint=False)
            loft([g + np.stack([fr * 1.15 * np.cos(a), 0 * a, fr * 1.3 * np.sin(a)], 1), g + V3(0, fr * 1.6, -fr * 0.25) + np.stack([fr * 0.95 * np.cos(a), 0 * a, fr * 0.95 * np.sin(a)], 1)], col=(0, 0, 1))
        elif S.get("claws", True):
            g = V3(L_[5][0], fr * 0.35, L_[5][2] + fr * 0.6)
            for c in (-1, -0.35, 0.35, 1):
                b = g + V3(c * fr * 0.62, 0, 0); tube([b, b + V3(0, -fr * 0.3, fr * (0.8 if S.get("claws") else 0.4))], [fr * 0.13, fr * 0.02], 6, col=(0, 0, 1))
    return H

def fuse(body, limbs, H):
    """join body + limbs, make normals consistent, fuse with a coarse voxel remesh (which also rounds the seams like a
    blend), then subdivide and smooth: one continuous skin with soft transitions"""
    for o in [body] + limbs:
        bpy.context.view_layer.objects.active = o
        for m in list(o.modifiers): bpy.ops.object.modifier_apply(modifier=m.name)
        bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free()
    bpy.ops.object.select_all(action="DESELECT")
    for o in [body] + limbs: o.select_set(True)
    bpy.context.view_layer.objects.active = body; bpy.ops.object.join()
    rm = body.modifiers.new("rm", "REMESH"); rm.mode = "VOXEL"; rm.voxel_size = H / 95; rm.adaptivity = 0.0; bpy.ops.object.modifier_apply(modifier="rm")
    cs = body.modifiers.new("cs", "SMOOTH"); cs.factor = 0.6; cs.iterations = 8; bpy.ops.object.modifier_apply(modifier="cs")
    sb = body.modifiers.new("sb", "SUBSURF"); sb.levels = 2; bpy.ops.object.modifier_apply(modifier="sb")
    sm = body.modifiers.new("sm", "LAPLACIANSMOOTH"); sm.lambda_factor = 0.5; sm.iterations = 4; bpy.ops.object.modifier_apply(modifier="sm")
    for i, (o, c, e) in enumerate(PARTS):
        if o in limbs: PARTS[i] = (None, c, e)
    PARTS[:] = [p for p in PARTS if p[0] is not None]

def bird(sid, J, S):
    H = J["meta"]["H"]; k = H; sk = Skin()
    sp = [np.array(p) for p in J["spine"]]; nk = [np.array(p) for p in J["neck"]]; hd = [np.array(p) for p in J["head"]]
    bw, bh, bl_ = S["body"]
    c = np.mean(sp, 0); ax = nz(sp[-1] - sp[0])
    body = sk.chain([c - ax * bl_ * k * 0.55, c - ax * bl_ * k * 0.2, c + ax * bl_ * k * 0.15, c + ax * bl_ * k * 0.42],
                    [(bw * 0.55 * k, bh * 0.45 * k), (bw * 0.95 * k, bh * 0.95 * k), (bw * k, bh * k), (bw * 0.7 * k, bh * 0.75 * k)])
    neck = sk.chain([lerp(body[-1] and sk.P[body[-1]], nk[1], 0.5), nk[1], nk[2]], [S["neck"] * k * 1.1, S["neck"] * k, S["neck"] * k * 0.95], start=body[-1])
    d = hd[1] - hd[0]; hr = S["head"] * k
    head = sk.chain([hd[0] + d * 0.15], [hr], start=neck[-1])
    # legs (thighs inside the body, keratin shanks)
    for key in ("leg_l", "leg_r"):
        L_ = [np.array(p) for p in J[key]]
        sk.chain([L_[0] + V3(0, 0.02 * k, 0)], [S["leg"] * k * (2.6 if S.get("fluffy_legs") else 1.8)], start=body[1])
    sk.build(sub=2, smooth=4)
    s_, u_ = frame(d)
    for key in ("leg_l", "leg_r"):
        L_ = [np.array(p) for p in J[key]]; lr = S["leg"] * k
        tube([L_[0], L_[1], L_[1] + V3(0, 0.0, 0)], [lr * 0.9, lr * 0.6, lr * 0.6], 8, col=(0, 0, 1))
        toe0 = L_[1] + V3(0, -0.005 * k, 0)
        for a in (-0.5, 0.0, 0.5):
            tip = toe0 + V3(math.sin(a), 0, math.cos(a)) * 0.12 * k + V3(0, -toe0[1] + 0.005 * k, 0)
            tube([toe0, tip], [lr * 0.45, lr * 0.2], 6, col=(0, 0, 1))
            if S["toes"] == "talon": tube([tip, tip + V3(math.sin(a), -0.6, math.cos(a)) * 0.04 * k], [lr * 0.22, lr * 0.02], 6, col=(0, 0, 1))
        tube([toe0, toe0 + V3(0, -toe0[1] + 0.005 * k, -0.07 * k)], [lr * 0.4, lr * 0.2], 6, col=(0, 0, 1))
        if S["toes"] == "web": flat_leaf(toe0 + V3(0, -toe0[1] + 0.006 * k, 0.01 * k), toe0 + V3(0, -toe0[1] + 0.006 * k, 0.12 * k), 0.06 * k, 0.003 * k, 0.0, side=V3(1, 0, 0), col=(0, 0, 1))
    # wings: overlapping feather leaves along the wing chain, folded against the body
    for key in ("wing_l", "wing_r"):
        W = [np.array(p) for p in J[key]]; side = 1 if W[0][0] > 0 else -1
        n = 9
        for i in range(n):
            t = i / (n - 1); base = lerp(W[0], W[-1], t * 0.75); base = base + V3(0, 0, 0)
            tip = base + V3(-side * 0.0, -0.02 * k, -1) * S["wing"] * k * (1.0 + 1.3 * t) * 1.6
            flat_leaf(base, tip, S["wing"] * k * 0.22, 0.004 * k, 0.15, side=V3(side, 0, 0), col=(0, 1, 0) if i > n * 0.55 else (1, 0, 0))
    # tail feathers
    tl = [np.array(p) for p in J["tail"]]
    for i in range(7):
        a = (i - 3) * 0.13; tip = tl[0] + V3(math.sin(a), 0.05, -math.cos(a)) * S["tailw"] * k * (1.8 if S.get("sickle") and i in (2, 3, 4) else 1.2)
        if S.get("sickle") and i in (2, 3, 4): tip = tip + V3(0, 0.25 * k, 0)
        flat_leaf(tl[0], tip, S["tailw"] * k * 0.16, 0.004 * k, 0.15, side=V3(1, 0, 0), col=(0, 1, 0))
    # beak and eyes
    tipb = hd[0] + d * 1.0
    if S["beak"] == "flat": tube([hd[0] + d * 0.5, tipb + d * 0.25], [hr * 0.5, hr * 0.3], 10, col=(0, 0, 1)); ellip(tipb + d * 0.2, (hr * 0.38, hr * 0.12, hr * 0.3), 10, col=(0, 0, 1))
    elif S["beak"] == "hook": tube([hd[0] + d * 0.55, tipb, tipb + d * 0.2 - u_ * hr * 0.45], [hr * 0.45, hr * 0.25, hr * 0.03], 10, col=(0, 0, 1))
    elif S["beak"] == "long": tube([hd[0] + d * 0.5, tipb + d * 0.45], [hr * 0.42, hr * 0.03], 10, col=(0, 0, 1))
    else: tube([hd[0] + d * 0.55, tipb + d * 0.15], [hr * 0.4, hr * 0.03], 10, col=(0, 0, 1))
    for side in (1, -1): ellip(hd[0] + d * (0.38 if not S.get("disc") else 0.55) + u_ * hr * 0.2 + s_ * side * hr * (0.75 if not S.get("disc") else 0.45), (hr * 0.2, hr * 0.2, hr * 0.2) if S.get("disc") else (hr * 0.14,) * 3, 12, eye=True)
    if S.get("disc"):
        for side in (1, -1): ellip(hd[0] + d * 0.4 + s_ * side * hr * 0.45, (hr * 0.5, hr * 0.55, hr * 0.15), 14, col=(0, 1, 0))
    if S.get("tufts"):
        for side in (1, -1): flat_leaf(hd[0] + u_ * hr * 0.8 + s_ * side * hr * 0.5, hd[0] + u_ * hr * 1.6 + s_ * side * hr * 0.8, hr * 0.2, hr * 0.04, 0.2, col=(0, 1, 0))
    if S.get("comb"):
        for i in range(5): ellip(hd[0] + u_ * hr * 0.9 + d * (0.05 + 0.12 * i), (hr * 0.08, hr * (0.35 - 0.04 * abs(i - 2)), hr * 0.12), 10, col=(1, 0, 0))
        ellip(hd[0] + d * 0.7 - u_ * hr * 0.8, (hr * 0.1, hr * 0.3, hr * 0.15), 10)
    return H

def bake_out(sid, J, H):
    """apply everything, join, subdivide to sculpt density and write the hi npz for v2_build_sdf"""
    V_all, F_all, C_all, E_all, off = [], [], [], [], 0
    dg = bpy.context.evaluated_depsgraph_get()
    for o, col, eye in PARTS:
        try:
            if o.name not in bpy.data.objects: continue
        except ReferenceError: continue
        o.modifiers.new("fin", "SUBSURF").levels = 1 if len(o.data.vertices) < 4000 else 0
        dg = bpy.context.evaluated_depsgraph_get(); oe = o.evaluated_get(dg); me = oe.to_mesh()
        bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.triangulate(bm, faces=bm.faces); bm.verts.ensure_lookup_table()
        V = np.array([v.co[:] for v in bm.verts]); F = np.array([[v.index for v in f.verts] for f in bm.faces]); bm.free(); oe.to_mesh_clear()
        V_all.append(gm(V)); F_all.append(F + off); off += len(V)
        C_all.append(np.tile(np.array(col, np.float32), (len(V), 1))); E_all.append(np.full(len(V), eye))
    V = np.concatenate(V_all).astype(np.float32); F = np.concatenate(F_all).astype(np.int32); C = np.concatenate(C_all); E = np.concatenate(E_all)
    os.makedirs("/home/claude/b4v2", exist_ok=True)
    np.savez(f"/home/claude/b4v2/{sid}_hi.npz", v=V, f=F, col=C, eye=E)
    json.dump(J, open(f"/home/claude/b4v2/{sid}_joints.json", "w"), indent=1)
    print("SKIN", sid, len(V), len(F), flush=True)

if __name__ == "__main__":
    for sid in A:
        jp = f"/home/claude/b4/{sid}_joints.json"
        J = json.load(open(jp)); reset()
        if sid in Q: J = joints_for(sid, J); H = quad(sid, J, Q[sid])
        else: H = bird(sid, J, BIRD[sid])
        bake_out(sid, J, H)
