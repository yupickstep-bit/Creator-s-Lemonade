"""Rework the human recipe inside the game's body generator (FDBody in <script id="fdArt3d">).
Writes chars/fdbody_new.js (for the test harness) and patches build/index.html in place."""
import sys, re
PAGE = "/home/claude/build/index.html"
t = open(PAGE, encoding="utf-8").read()
j = t.find("root.FDBody"); k = t.rfind("(function (root)", 0, j); e = t.find("})(", j); e2 = t.find(";", e) + 1
src = t[k:e2]
orig_src = src

def rep(old, new):
    global src
    assert src.count(old) == 1, ("not unique", old[:90], src.count(old)); src = src.replace(old, new)

# 1) finer mesh for people (creatures keep their own settings)
rep("ears: 'human', res: 0.011,", "ears: 'human', res: 0.0095,")

# 2) hands: palm, knuckles, four two-joint fingers, a thumb (replaces the mitt)
rep("""      E('hand' + L, hr, [a2[0] / H + 0.01 * s, 0.885, 0.006], [0.02, 0.046, 0.038], 0.01);
      E('hand' + L, hr, [a2[0] / H + 0.016 * s, 0.832, 0.008], [0.016, 0.034, 0.034], 0.01);
      C('hand' + L, hr, [a2[0] / H, 0.9, 0.03], [a2[0] / H - 0.004 * s, 0.86, 0.045], 0.01, 0.008, 0.007);""",
"""      { const ax = a2[0] / H;
        E('hand' + L, hr, [ax + 0.006 * s, 0.888, 0.006], [0.017, 0.042, 0.036], 0.008); // palm
        E('hand' + L, hr, [ax + 0.004 * s, 0.926, 0.004], [0.02, 0.016, 0.028], 0.01); // wrist
        const FL = [0.07, 0.078, 0.074, 0.058], FZ = [0.025, 0.009, -0.007, -0.022], FR = [0.0102, 0.0108, 0.0102, 0.0088];
        for (let f = 0; f < 4; f++) { const z = FZ[f], l = FL[f], r = FR[f], b0 = [ax + 0.009 * s, 0.852, z], b1 = [ax + 0.006 * s, 0.852 - l * 0.52, z + 0.002], b2 = [ax - 0.001 * s, 0.852 - l * 0.95, z + 0.004];
          E('hand' + L, hr, b0, [r * 1.05, r * 0.95, r * 1.05], 0.004); // knuckle
          C('hand' + L, hr, b0, b1, r, r * 0.9, 0.003); C('hand' + L, hr, b1, b2, r * 0.9, r * 0.72, 0.003); }
        C('hand' + L, hr, [ax - 0.002 * s, 0.886, 0.03], [ax - 0.006 * s, 0.85, 0.048], 0.013, 0.011, 0.006); // thumb
        C('hand' + L, hr, [ax - 0.006 * s, 0.85, 0.048], [ax - 0.01 * s, 0.822, 0.054], 0.011, 0.0085, 0.004); }""")

# 3) the robe/dress skirt: a cone with hanging folds and a heavy hem
rep("""      C('hips', o.bottom === 'dress' ? 'dress' : top, [0, 0.98, 0], [0, 0.3, -0.005], 0.17, 0.24, 0.06);""",
"""      const sk = o.bottom === 'dress' ? 'dress' : top;
      C('hips', sk, [0, 0.98, 0], [0, 0.2, -0.005], 0.165, 0.2, 0.06); // the skirt reaches the ground (its rounded end sits below it)
      for (let i = 0; i < 12; i++) { const a = (i + 0.5) / 12 * Math.PI * 2, w = (i % 2 ? 0.93 : 1.04), c = Math.sin(a), d = Math.cos(a);
        C('hips', sk, [0.148 * c, 0.86, 0.135 * d], [0.2 * c * w, 0.16, 0.19 * d * w - 0.005], 0.016, 0.026, 0.04); } // hanging folds""")

NEW = r"""
    // ---------- new anatomy (dark-fantasy pass): a real face, musculature, clothing folds, layered armour, hair ----------
    { const isP = !o.creature, man = o.bottom !== 'dress', lip = (a, b, t) => a.map((v, i) => v + (b[i] - v) * t);
      // face and skull
      for (const s of [1, -1]) {
        E('head', 'skin', [0.058 * s, 1.588, -0.004], [0.018, 0.026, 0.03], 0.02); // jaw angle
        C('head', 'skin', [0.05 * s, 1.646, 0.046], [0.074 * s, 1.642, 0.002], 0.011, 0.008, 0.014); // cheekbone arch
        E('head', 'skin', [0.0125 * s, 1.632, 0.082], [0.0085, 0.008, 0.0085], 0.006); // nostril wing
        E('head', 'skin', [0.061 * s, 1.618, -0.048], [0.014, 0.016, 0.014], 0.014); // behind the ear
        E('head', 'skin', [0.04 * s, 1.676, 0.071], [0.018, 0.006, 0.012], 0.008); // brow over the eye
        if (o.ears !== 'pointed' && o.ears !== 'long') {
          C('head', 'skin', [0.089 * s, 1.674, -0.016], [0.09 * s, 1.632, -0.006], 0.0058, 0.0048, 0.004); // ear rim
          E('head', 'skin', [0.088 * s, 1.629, -0.003], [0.006, 0.009, 0.006], 0.004); } // lobe
        C('neck', 'skin', [0.048 * s, 1.598, -0.03], [0.02 * s, 1.445, 0.046], 0.014, 0.012, 0.02); // neck muscle
      }
      C('head', 'skin', [0, 1.624, 0.085], [0, 1.608, 0.083], 0.0042, 0.004, 0.004); // philtrum
      E('head', 'skin', [0, 1.655, -0.086], [0.06, 0.05, 0.03], 0.03); // back of the skull
      if (man && isP) E('neck', 'skin', [0, 1.49, 0.05], [0.012, 0.016, 0.012], 0.015); // Adam's apple
      // torso
      for (const s of [1, -1]) {
        C('chest', top, [0.012 * s, 1.432, 0.058], [0.15 * s * sw, 1.446, 0.018], 0.012, 0.011, 0.02); // collarbone
        E('chest', top, [0.075 * s * sw, 1.34, -0.084], [0.055, 0.07, 0.02], 0.04); // shoulder blade
        E('spine', top, [0.112 * s * sw, 1.21, -0.03], [0.04, 0.11, 0.05], 0.05); // lats
      }
      if (top === 'skin') for (let r = 0; r < 3; r++) for (const s of [1, -1]) E('spine', 'skin', [0.026 * s, 1.07 + r * 0.055, 0.094 + 0.004 * m], [0.024, 0.022, 0.012], 0.015); // abdomen
      // arms
      for (const [s, L] of [[1, 'L'], [-1, 'R']]) { const a0 = B['upperArm' + L].at.map(v => v / H), a1 = B['foreArm' + L].at.map(v => v / H), a2 = B['hand' + L].at.map(v => v / H);
        const sl = o.sleeves === 'none' ? 'skin' : top, fl = o.sleeves === 'long' ? top : 'skin';
        E('upperArm' + L, sl, lip(a0, a1, 0.45).map((v, i) => i === 2 ? v - 0.022 : v), [0.034, 0.07, 0.03 * (1 + 0.2 * m)], 0.02); // triceps
        E('foreArm' + L, fl, a1.map((v, i) => i === 2 ? v - 0.028 : v), [0.016, 0.018, 0.016], 0.012); // elbow
        E('foreArm' + L, fl, lip(a1, a2, 0.25).map((v, i) => i === 0 ? v + 0.012 * s : v), [0.028, 0.055, 0.03], 0.02); // forearm muscle
        if (o.sleeves === 'long' && (o.top === 'tunic' || o.top === 'shirt' || o.top === 'robe')) E('foreArm' + L, top, lip(a1, a2, 0.86), [0.036, 0.012, 0.036], 0.01); // cuff
        if (o.gloves === 'plate') E('hand' + L, 'plate', [a2[0] + 0.004 * s, 0.93, 0.004], [0.032, 0.022, 0.04], 0.006); // gauntlet cuff
      }
      // legs and feet
      for (const [s, L] of [[1, 'L'], [-1, 'R']]) { const x = B['upLeg' + L].at[0] / H, kx = B['leg' + L].at[0] / H, fx = B['foot' + L].at[0] / H, kb = o.boots ? (o.boots === 'plate' ? 'plate' : 'boot') : bot;
        E('leg' + L, bot, [kx, 0.53, 0.05], [0.03, 0.032, 0.02], 0.02); // kneecap
        E('upLeg' + L, bot, [x * 0.82, 0.6, 0.03], [0.035, 0.05, 0.035], 0.04); // inner thigh above the knee
        E('upLeg' + L, bot, [x, 0.72, -0.042], [0.05, 0.12, 0.04], 0.05); // hamstrings
        for (const d of [1, -1]) E('leg' + L, bot, [kx + 0.016 * d, 0.39, -0.034], [0.03, 0.085, 0.034], 0.04); // calf, two heads
        E('foot' + L, 'shoes', [fx, 0.034, 0.118], [0.042, 0.03, 0.045], 0.015); // toe box
        if (o.boots === 'plate') E('leg' + L, 'plate', [kx, 0.535, 0.055], [0.042, 0.042, 0.03], 0.006); // knee guard
        if (!o.boots && bot === 'pants') E('upLeg' + L, 'pants', [kx, 0.55, 0.04], [0.045, 0.03, 0.03], 0.03); // knee bagging
      }
      // tunic: a flared hem in folds

      // a hood falls onto the shoulders as a cowl
      if (o.hat === 'hood') { E('chest', 'hat', [0, 1.44, -0.02], [0.15 * sw, 0.05, 0.12], 0.03); C('head', 'hat', [-0.07, 1.6, 0.085], [0.07, 1.6, 0.085], 0.014, 0.014, 0.01); }
      // armour details
      if (o.torso === 'cuirass') { C('chest', 'plate', [0, 1.42, 0.124], [0, 1.03, 0.118], 0.011, 0.009, 0.006); E('spine', 'plate', [0, 1.11, 0.1], [0.125, 0.085, 0.032], 0.01); }
      if (o.pauldrons === 'plate') for (const s of [1, -1]) { const b = s > 0 ? 'upperArmL' : 'upperArmR'; E(b, 'plate', [0.232 * s * sw, 1.302, -0.006], [0.062, 0.024, 0.068], 0.005); E(b, 'trim', [0.17 * s * sw, 1.47, 0.04], [0.014, 0.014, 0.008], 0.004); }
      // hair with volume (painted hairlines stay underneath), beards
      const bare = !o.hat || o.hat === 'crown' || o.hat === 'pointy';
      if (o.hair && bare) {
        E('head', 'hair', [0, 1.65, -0.07], [0.082, 0.07, 0.05], 0.02); // back
        for (let i = 0; i < 5; i++) { const xx = (i - 2) * 0.022; C('head', 'hair', [xx, 1.74, 0.05], [xx * 1.2, 1.708, 0.083], 0.012, 0.007, 0.008); } // fringe
        if (!man) { C('head', 'hair', [0, 1.66, -0.075], [0, 1.4, -0.09], 0.075, 0.045, 0.02); for (const s of [1, -1]) C('head', 'hair', [0.07 * s, 1.66, -0.04], [0.06 * s, 1.45, -0.03], 0.03, 0.015, 0.02); } // long hair
      }
      if (o.beard) { E('head', 'hair', [0, 1.586, 0.058], [0.052, 0.045, 0.042], 0.012); C('head', 'hair', [0, 1.57, 0.078], [0, 1.515, 0.072], 0.026, 0.012, 0.01);
        C('head', 'hair', [-0.026, 1.609, 0.087], [0.026, 1.609, 0.087], 0.0065, 0.0065, 0.004); } // mustache
    }
    return P;
  }

  // shape builders handed to a creature's anatomy function"""
rep("""    return P;
  }

  // shape builders handed to a creature's anatomy function""", NEW)

open("/home/claude/chars/fdbody_new.js", "w").write(src)
t = t[:k] + src + t[e2:]
# people detail per quality: High finer (and allowed enough grid cells to reach it), Full a step up, Light as before
OLDX = "return k.startsWith('p:')?{res:hi?.0095:lo?.0135:.0115,material:'lambert'}"
assert t.count(OLDX) == 1
t = t.replace(OLDX, "return k.startsWith('p:')?{res:hi?.0085:lo?.0135:.0105,maxCells:hi?1.8e6:lo?9e5:1.2e6,material:'lambert'}")
open(PAGE, "w", encoding="utf-8").write(t)
print("patched", len(orig_src), "->", len(src))
