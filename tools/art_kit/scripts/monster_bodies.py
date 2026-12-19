"""Monster bodies: species features added to the body generator's shapes (golem stones, troll belly and hunch,
orc and minotaur necks, demon spines, imp wings, goblin pot belly). Run after new_anatomy.py, before sculpt_integrate.py."""
PAGE = "/home/claude/build/index.html"
t = open(PAGE, encoding="utf-8").read()
def rep(old, new, n=1):
    global t
    assert t.count(old) == n, ("count", old[:80], t.count(old)); t = t.replace(old, new)

rep("golem: M({ height: 2.1, headScale: 0.8,", "golem: M({ height: 2.1, headScale: 1.0,")
rep("{ skin: '#8a8f9a', iris: '#ffb030', lips: '#5a5e66', brow: '#5a5e66' , shoes: '#5a5b60' }", "{ skin: '#6b675e', iris: '#ffb030', lips: '#3c3a35', brow: '#3c3a35' , shoes: '#4a4740' }")   # weathered stone, not plaster
rep("kobold: M({ height: 1.0, headScale: 1.2,", "kobold: M({ height: 1.0, headScale: 1.45,")

BLOCK = r"""
    // ---------- monster bodies (dark-fantasy pass): what each species has that a person does not ----------
    if (o.species) { const sp = o.species, sw = o.shoulders || 1, top = o.top === 'none' || !o.top ? 'skin' : o.top, sides = [[1, 'L'], [-1, 'R']];
      const at = (b, t) => { const a = B[b] && B[b].at; return a ? a.map(v => v / H) : null; };
      if (sp === 'golem') {   // a body of fitted stones
        for (const [s, L] of sides) { const a0 = at('upperArm' + L), a1 = at('foreArm' + L), a2 = at('hand' + L), k0 = at('upLeg' + L), k1 = at('leg' + L);
          E('chest', 'skin', [0.19 * s * sw, 1.43, -0.005], [0.1, 0.085, 0.1], 0.03);                       // shoulder boulder
          E('chest', 'skin', [0.075 * s * sw, 1.33, 0.085], [0.085, 0.075, 0.04], 0.025);                    // chest slab
          E('spine', 'skin', [0.06 * s, 1.15, 0.08], [0.06, 0.07, 0.04], 0.03);                              // belly stones
          E('chest', 'skin', [0.09 * s * sw, 1.32, -0.09], [0.09, 0.1, 0.045], 0.03);                         // back slab
          if (a1 && a2) { E('foreArm' + L, 'skin', a1.map((v, i) => v + 0.6 * (a2[i] - v)), [0.062, 0.1, 0.062], 0.025); E('foreArm' + L, 'skin', a1, [0.05, 0.045, 0.05], 0.02); }  // stone gauntlet, elbow
          if (a0 && a1) E('upperArm' + L, 'skin', a0.map((v, i) => v + 0.5 * (a1[i] - v)), [0.055, 0.09, 0.055], 0.02);
          if (k1) { E('leg' + L, 'skin', k1.map((v, i) => i === 2 ? v + 0.035 : v), [0.05, 0.045, 0.04], 0.02); E('leg' + L, 'skin', [k1[0], k1[1] * 0.55, k1[2] + 0.01], [0.065, 0.12, 0.065], 0.03); }  // knee cap, heavy shin
          if (k0) E('upLeg' + L, 'skin', [k0[0], (k0[1] + 0.53) / 2 + 0.03, k0[2] + 0.02], [0.08, 0.11, 0.075], 0.03); }
      }
      if (sp === 'troll') {   // a hunch, a gut, knotted arms
        E('chest', 'skin', [0, 1.42, -0.1], [0.15, 0.1, 0.085], 0.06);
        E('spine', 'skin', [0, 1.06, 0.075], [0.16, 0.15, 0.12], 0.06);
        for (const [s, L] of sides) { const a1 = at('foreArm' + L), a2 = at('hand' + L); if (a1 && a2) E('foreArm' + L, 'skin', a1.map((v, i) => v + 0.35 * (a2[i] - v)), [0.045, 0.075, 0.045], 0.02);
          E('chest', 'skin', [0.1 * s * sw, 1.5, -0.03], [0.08, 0.05, 0.06], 0.04); }   // traps up to the jaw
      }
      if (sp === 'orc' || sp === 'minotaur' || sp === 'demon') {   // heavy traps and a neck that slopes into the shoulders
        const k = sp === 'minotaur' ? 1.25 : 1;
        for (const [s] of sides) E('chest', 'skin', [0.085 * s * sw, 1.5, -0.025], [0.085 * k, 0.055 * k, 0.065 * k], 0.04);
        if (sp === 'minotaur') E('chest', 'skin', [0, 1.52, -0.07], [0.1, 0.07, 0.07], 0.05);   // the bull's neck hump
      }
      if (sp === 'demon') {   // spines down the back, spurs on the forearms
        for (let i = 0; i < 6; i++) { const y = 1.42 - i * 0.075; C(i < 3 ? 'chest' : 'spine', 'horn', [0, y, -0.095 + i * 0.004], [0, y + 0.03, -0.15 + i * 0.006], 0.014 - i * 0.0012, 0.002, 0.008); }
        for (const [s, L] of sides) { const a1 = at('foreArm' + L), a2 = at('hand' + L); if (a1 && a2) { const p = a1.map((v, i) => v + 0.45 * (a2[i] - v)); C('foreArm' + L, 'horn', [p[0], p[1], p[2] - 0.035], [p[0] + 0.01 * s, p[1] + 0.06, p[2] - 0.09], 0.012, 0.002, 0.006); } }
      }
      if (sp === 'imp') {   // small bat wings from the shoulder blades
        for (const [s] of sides) {
          const r = [0.05 * s, 1.36, -0.08], e = [0.2 * s, 1.5, -0.16], t1 = [0.3 * s, 1.36, -0.17], t2 = [0.24 * s, 1.18, -0.15];
          C('chest', 'horn', r, e, 0.012, 0.007, 0.01); C('chest', 'horn', e, t1, 0.007, 0.002, 0.004); C('chest', 'horn', e, t2, 0.006, 0.002, 0.004);
          E('chest', 'horn', [0.19 * s, 1.36, -0.155], [0.1, 0.11, 0.008], 0.012);   // membrane
        }
      }
      if (sp === 'goblin') { E('spine', top, [0, 1.05, 0.07], [0.12, 0.11, 0.09], 0.05);   // a pot belly
        for (const [s, L] of sides) { const k1 = at('leg' + L); if (k1) E('leg' + L, 'skin', k1.map((v, i) => i === 2 ? v + 0.03 : v), [0.035, 0.035, 0.03], 0.015); } }   // knobbly knees
      if (sp === 'kobold') E('spine', 'skin', [0, 1.08, 0.06], [0.1, 0.12, 0.06], 0.04);
    }
"""
rep("      for (const e of eyes) d = smax(d, -(len(sub(p, e)) - er * 1.02), 0.004 * H); // eye sockets\n      return d;",
    "      for (const e of eyes) d = smax(d, -(len(sub(p, e)) - er * 1.02), 0.004 * H); // eye sockets\n      if (o.rock) { const q = 1 / H; d += o.rock * H * (vn3(p[0] * q * 17, p[1] * q * 17, p[2] * q * 17) + 0.45 * vn3(p[0] * q * 41 + 7, p[1] * q * 41, p[2] * q * 41) - 0.7); } // rough stone and warty hide\n      return d;")
rep("golem: M({ height: 2.1,", "golem: M({ rock: 0.012, height: 2.1,")
rep("troll: M({ height: 2.4,", "troll: M({ rock: 0.004, height: 2.4,")
MARK = "    // ---------- new anatomy (dark-fantasy pass)"
rep(MARK, BLOCK + MARK)
open(PAGE, "w", encoding="utf-8").write(t)
print("monster bodies added")
