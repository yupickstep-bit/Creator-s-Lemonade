"""Batch 3a: the human body, sculpted (male and female, relaxed A-pose, Y up, metres, feet on y = 0).
body(sex, v) returns (Sculpt, joints). v holds the variation sliders used for shape keys:
  fat 0..1, muscle 0..1, thin 0..1, age 0 (adult) .. 1 (elder), teen 0..1,
  face: jaw, cheek, nose, brow, lips, chin, eyes (around 1.0)."""
import numpy as np
from b3_sdf import Sculpt

BASE = dict(fat=0.0, muscle=0.35, thin=0.0, age=0.0, teen=0.0, jaw=1.0, cheek=1.0, nose=1.0, brow=1.0, lips=1.0, chin=1.0, eyes=1.0)
ARM_ANGLE = np.radians(38)          # A-pose: arms 38 degrees out from the body

def V3(*a): return np.array(a, np.float32)

def body(sex="m", v=None):
    v = dict(BASE, **(v or {})); S = Sculpt(); m = sex == "m"
    fat, mus, thin, age, teen = v["fat"], v["muscle"], v["thin"], v["age"], v["teen"]
    g = 1 + fat * 0.55 - thin * 0.22                       # girth
    mu = mus * (0.6 if not m else 1.0)
    sh = (0.185 if m else 0.155) * (1 + mus * 0.06 - teen * 0.06)   # shoulder joint x
    hp = (0.093 if m else 0.105)                            # hip joint x
    st = 1.0 - age * 0.025                                  # elders stoop a little
    J = {}
    # ---------------- legs ----------------
    for s in (1, -1):
        hip = V3(hp * s, 0.91, 0.0); knee = V3(hp * s * 0.95, 0.5, 0.012); ank = V3(hp * s * 0.9, 0.085, -0.01)
        J[f"thigh_{s}"], J[f"knee_{s}"], J[f"ankle_{s}"] = hip, knee, ank
        th = 0.088 * g * (1 + mu * 0.12) * (1.0 if m else 1.06)
        S.cap(hip + V3(-0.004 * s, -0.03, 0), knee + V3(0, 0.03, 0), th * 0.94, 0.052 * g, k=0.07)            # thigh
        S.ell(hip + V3(-0.035 * s, -0.1, 0.0), V3(0.045, 0.12, 0.055) * g, k=0.04)                    # inner thigh
        S.ell(hip + V3(0.008 * s, -0.12, 0.045), V3(0.055, 0.13, 0.045) * g * (1 + mu * 0.25), k=0.03)   # quadriceps
        S.ell(hip + V3(0.02 * s, -0.2, 0.015), V3(0.03 if m else 0.036, 0.1, 0.035) * g, k=0.05)          # outer thigh
        S.ell(hip + V3(-0.01 * s, -0.15, -0.035), V3(0.05, 0.13, 0.04) * g, k=0.03)                   # hamstrings
        S.ell(knee + V3(0, 0.0, 0.03), V3(0.036, 0.038, 0.03), k=0.02)                                # kneecap
        S.cap(knee, ank + V3(0, 0.02, 0), 0.05 * g, 0.033, k=0.025)                                   # shin
        S.ell(knee + V3(0.004 * s, -0.12, -0.03), V3(0.05, 0.12, 0.05) * g * (1 + mu * 0.2), k=0.04)   # calf
        S.ell(ank + V3(0.018 * s, -0.005, 0), V3(0.014, 0.016, 0.014), k=0.012)                       # ankle bone
        foot = ank + V3(0, -0.045, 0.06)
        S.ell(ank + V3(0, -0.05, -0.035), V3(0.034, 0.033, 0.04), k=0.02)                             # heel
        S.box(foot + V3(0.004 * s, -0.016, 0.03), V3(0.042, 0.022, 0.085), r=0.02, k=0.03, tag="foot")
        S.ell(ank + V3(0, -0.03, 0.045), V3(0.038, 0.034, 0.065), k=0.03)                              # instep
        S.ell(foot + V3(0.006 * s, -0.018, 0.12), V3(0.044, 0.02, 0.035), k=0.02, tag="toes")
        J[f"toe_{s}"] = foot + V3(0.006 * s, -0.02, 0.1)
    # ---------------- pelvis, belly, torso ----------------
    S.ell(V3(0, 0.95, -0.005), V3(0.135 if m else 0.16, 0.13, 0.105) * g, k=0.08)                      # pelvis
    for s in (1, -1):
        S.ell(V3(0.065 * s, 0.9, -0.065), V3(0.075 if m else 0.085, 0.095, 0.072) * (g if m else g * 1.08), k=0.05, tag="seat")   # glutes
    S.ell(V3(0, 1.07, 0.005 + fat * 0.05), V3(0.14 if m else 0.118, 0.12, 0.09 + fat * 0.07) * g, k=0.07)   # belly
    rib = V3(0, 1.3, -0.005 - age * 0.01)
    S.ell(rib, V3(0.15 if m else 0.13, 0.2, 0.105 if m else 0.095) * V3(g ** 0.6 * (1 + mus * 0.05), 1, g ** 0.5), k=0.06)          # ribcage
    S.ell(V3(0, 1.45, -0.005), V3(0.135 if m else 0.12, 0.06, 0.085), k=0.06)                         # upper chest and shoulder girdle
    J["hips"], J["spine"], J["chest"] = V3(0, 0.95, 0), V3(0, 1.1, 0), V3(0, 1.3, 0)
    if m:
        for s in (1, -1): S.ell(V3(0.068 * s, 1.345, 0.06), V3(0.085, 0.06, 0.04) * V3(1, 1, 0.7 + mu * 0.5) * g ** 0.5, k=0.06)   # pectorals
        if mu > 0.4:
            for r in range(3):
                for s in (1, -1): S.ell(V3(0.03 * s, 1.07 + r * 0.06, 0.095 + fat * 0.06), V3(0.028, 0.026, 0.014) * mu, k=0.02)   # abdomen
    else:
        for s in (1, -1):
            S.ell(V3(0.065 * s, 1.31 - age * 0.03, 0.08), V3(0.065, 0.065, 0.06) * (1 + fat * 0.4), k=0.04, tag="chest")   # breasts
        S.ell(V3(0, 1.17, 0), V3(0.1, 0.08, 0.08) * g, k=0.05)                                       # waist
    for s in (1, -1):
        S.ell(V3(0.11 * s, 1.36, -0.07), V3(0.07, 0.09, 0.03), k=0.04)                                # shoulder blades
        S.ell(V3(0.12 * s, 1.2, -0.03), V3(0.045, 0.12, 0.06) * (1 + mu * 0.3), k=0.05)              # lats
        S.cap(V3(0.02 * s, 1.43, 0.05), V3(0.14 * s, 1.445, 0.025), 0.008, 0.007, k=0.03)             # collarbone
        S.cap(V3(0.025 * s, 1.53, -0.03), V3(0.16 * s, 1.455, -0.02), 0.022 * (1 + mu * 0.4), 0.02, k=0.035)   # trapezius
    # ---------------- arms (A-pose) ----------------
    ca, sa = np.cos(ARM_ANGLE), np.sin(ARM_ANGLE)
    for s in (1, -1):
        shj = V3(sh * s, 1.445, -0.01); d = V3(sa * s, -ca, 0.02); d /= np.linalg.norm(d)
        elb = shj + d * 0.29; wr = elb + d * 0.26 + V3(0, 0, 0.02)
        J[f"shoulder_{s}"], J[f"elbow_{s}"], J[f"wrist_{s}"], J[f"clav_{s}"] = shj, elb, wr, V3(0.03 * s, 1.43, 0.01)
        ar = 0.042 * g ** 0.8 * (1 + mu * 0.15) * (1.0 if m else 0.84)
        S.ell(shj + V3(0.018 * s, -0.025, 0.0), V3(0.046, 0.06, 0.05) * (1 + mu * 0.25) * (1 if m else 0.85), k=0.045)   # deltoid
        S.cap(shj, elb, ar, ar * 0.8, k=0.03)                                                        # upper arm
        S.ell(shj + d * 0.15 + V3(0, 0, 0.025), V3(0.03, 0.08, 0.028) * (1 + mu * 0.35) * g ** 0.5, k=0.04)   # biceps
        S.ell(shj + d * 0.14 + V3(0, 0, -0.025), V3(0.032, 0.09, 0.03) * (1 + mu * 0.25) * g ** 0.6, k=0.04)  # triceps
        S.ell(elb + V3(0, 0, -0.025), V3(0.018, 0.018, 0.016), k=0.03)                                  # elbow
        S.cap(elb, wr, ar * 0.8, ar * 0.5, k=0.025)                                                   # forearm
        S.ell(elb + d * 0.07 + V3(0.004 * s, 0, 0.004), V3(0.026, 0.08, 0.025) * (1 + mu * 0.2) * g ** 0.5, k=0.05)   # forearm muscle
        hand(S, wr, d, s, 1.0 if m else 0.9)
    # ---------------- neck and head ----------------
    S.cap(V3(0, 1.43, -0.015), V3(0, 1.59, -0.005), 0.058 * (1 + mu * 0.15) * g ** 0.4 * (1 if m else 0.85), 0.05 * (1 if m else 0.88), k=0.05)
    if m: S.ell(V3(0, 1.505, 0.048), V3(0.011, 0.016, 0.012), k=0.012)                                # Adam's apple
    J["neck"], J["head"] = V3(0, 1.5, -0.01), V3(0, 1.6, 0.0)
    head(S, v, m)
    J["eye_1"], J["eye_-1"] = V3(0.031, 1.666, 0.068), V3(-0.031, 1.666, 0.068)
    J["jaw"] = V3(0, 1.625, 0.0)
    return S, J

def hand(S, wr, d, s, k):
    """a relaxed hand hanging along the arm, palm toward the thigh, fingers slightly curled"""
    side = V3(0, 0, 1); out = np.cross(d, side); out /= np.linalg.norm(out)
    palm = wr + d * 0.045 * k
    S.ell(palm, V3(0.016, 0.042, 0.038) * k, k=0.012)
    S.ell(wr + d * 0.01, V3(0.022, 0.02, 0.03) * k, k=0.015)
    for f, z in enumerate([0.026, 0.009, -0.008, -0.024]):
        L = [0.07, 0.08, 0.075, 0.06][f] * k; r = [0.0085, 0.009, 0.0085, 0.0075][f] * k
        b0 = palm + d * 0.04 * k + side * z * k
        j1 = b0 + d * L * 0.45 - out * s * 0.004; j2 = j1 + d * L * 0.3 - out * s * 0.01; tip = j2 + d * L * 0.25 - out * s * 0.012
        S.cap(b0, j1, r, r * 0.9, k=0.004, tag="hand"); S.cap(j1, j2, r * 0.9, r * 0.82, k=0.003, tag="hand"); S.cap(j2, tip, r * 0.82, r * 0.7, k=0.003, tag="nail")
    t0 = wr + d * 0.03 * k + side * 0.03 * k; t1 = t0 + d * 0.035 * k + side * 0.015 * k; t2 = t1 + d * 0.03 * k + side * 0.006 * k
    S.ell(t0 + d * 0.005, V3(0.013, 0.02, 0.016) * k, k=0.01)
    S.cap(t0, t1, 0.012 * k, 0.0105 * k, k=0.005, tag="hand"); S.cap(t1, t2, 0.0105 * k, 0.009 * k, k=0.003, tag="nail")

def head(S, v, m):
    """skull, face mass, jaw, eye sockets and lids, nose, lips, ears (eyes at x +-0.031, y 1.666, z 0.068)"""
    jw, br, ns, lp, ch, cn, age = v["jaw"], v["brow"], v["nose"], v["lips"], v["cheek"], v["chin"], v["age"]
    sc = 1.0 if m else 0.95
    S.ell(V3(0, 1.672, -0.016), V3(0.077, 0.093, 0.093) * sc, k=0.01)                    # cranium
    S.ell(V3(0, 1.688, 0.03), V3(0.07, 0.07, 0.055) * sc, k=0.05)                         # forehead
    S.ell(V3(0, 1.654, -0.08), V3(0.058, 0.05, 0.032), k=0.04)                            # back of the skull
    S.ell(V3(0, 1.63, 0.043), V3(0.046 * ch, 0.04, 0.04), k=0.035)                        # face mass
    S.ell(V3(0, 1.603, 0.052), V3(0.031, 0.023, 0.026), k=0.02)
    for s in (1, -1):
        S.ell(V3(0.043 * s, 1.643, 0.045), V3(0.019 * ch, 0.013, 0.018), k=0.025)          # cheekbone
        S.cap(V3(0.048 * s, 1.643, 0.036), V3(0.072 * s, 1.641, 0.0), 0.007, 0.006, k=0.02)
        S.ell(V3(0.04 * s, 1.614, 0.05), V3(0.017, 0.02, 0.018) * (1 - age * 0.25), k=0.025)   # cheek flesh
        S.ell(V3(0.05 * s * jw, 1.592, -0.008), V3(0.013, 0.022, 0.024), k=0.022)         # jaw angle
        S.cap(V3(0.05 * s * jw, 1.582, -0.008), V3(0.016 * s, 1.566, 0.058), 0.0095 * jw * (1 if m else 0.85), 0.011, k=0.026)
    S.ell(V3(0, 1.567, 0.066), V3(0.023 * cn, 0.019, 0.018), k=0.026)                     # chin
    S.cap(V3(-0.043, 1.689, 0.076), V3(0.043, 1.689, 0.076), 0.0095 * br * (1 if m else 0.75), k=0.016)   # brow ridge
    for s in (1, -1):
        S.ell(V3(0.031 * s, 1.668, 0.0745), V3(0.0168, 0.0138, 0.0122), k=0.008, cut=True)   # eye socket
        S.ell(V3(0.031 * s, 1.6768, 0.0732), V3(0.0168, 0.0078, 0.0118), k=0.004, tag="lid")   # upper lid
        S.ell(V3(0.031 * s, 1.6558, 0.0725), V3(0.0152, 0.0048, 0.0104), k=0.004)          # lower lid
        if age > 0.3: S.ell(V3(0.031 * s, 1.651, 0.072), V3(0.013, 0.005, 0.007), k=0.008)  # bags
    S.cap(V3(0, 1.682, 0.079), V3(0, 1.638, 0.096 + 0.004 * ns), 0.0072 * ns, 0.011 * ns, k=0.008, tag="nose")
    S.ell(V3(0, 1.633, 0.097 + 0.004 * ns), V3(0.0115 * ns, 0.0098, 0.0098), k=0.006, tag="nose")
    for s in (1, -1):
        S.ell(V3(0.0125 * s * ns, 1.631, 0.088), V3(0.0084, 0.0074, 0.0084), k=0.005)
        S.ell(V3(0.0068 * s, 1.6255, 0.093), V3(0.0033, 0.0024, 0.0036), k=0.0025, cut=True)   # nostril
    S.ell(V3(0, 1.6045, 0.0822), V3(0.0215 * lp, 0.0064 * lp, 0.0088), k=0.007, tag="lips")
    S.ell(V3(0, 1.5935, 0.0802), V3(0.019 * lp, 0.0076 * lp, 0.0088), k=0.007, tag="lips")
    S.ell(V3(0, 1.599, 0.089), V3(0.0195 * lp, 0.0008, 0.0085), k=0.0025, cut=True)         # mouth line
    for s in (1, -1):   # ears
        S.ell(V3(0.079 * s, 1.648, -0.012), V3(0.012, 0.03, 0.02), k=0.006, tag="ear")
        S.ell(V3(0.089 * s, 1.647, -0.008), V3(0.0065, 0.019, 0.012), k=0.004, cut=True)
        S.ell(V3(0.082 * s, 1.623, -0.007), V3(0.0065, 0.009, 0.0065), k=0.006, tag="ear")

# the shape keys every body gets (name: changes from the base)
KEYS = {
 "build_thin": dict(thin=1.0, muscle=0.15), "build_heavy": dict(fat=1.0), "build_muscular": dict(muscle=1.0),
 "age_elder": dict(age=1.0), "age_teen": dict(teen=1.0, muscle=0.2),
 "face_broad": dict(jaw=1.15, cheek=1.12, chin=1.15, brow=1.3, nose=1.12), "face_narrow": dict(jaw=0.88, cheek=0.92, chin=0.92, nose=0.95),
 "face_soft": dict(jaw=0.92, brow=0.75, lips=1.15, chin=0.9), "nose_big": dict(nose=1.35), "lips_full": dict(lips=1.2),
}
