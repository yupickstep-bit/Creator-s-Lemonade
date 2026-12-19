"""Put the sculpted heads and hands into the game's body generator (FDBody, inside <script id="fdArt3d"> of build/index.html).
Run after new_anatomy.py. Also writes chars/fdbody_new.js for the test harness."""
PAGE = "/home/claude/build/index.html"
t = open(PAGE, encoding="utf-8").read()
j = t.find("root.FDBody"); k = t.rfind("(function (root)", 0, j); e = t.find("})(", j); e2 = t.find(";", e) + 1
src = t[k:e2]
def rep(old, new):
    global src
    assert src.count(old) == 1, ("not unique", old[:90], src.count(old)); src = src.replace(old, new)

data = open("/home/claude/chars/sculpt_data.js").read()
rep("(function (root) {\n  'use strict';", "(function (root) {\n  'use strict';\n  // sculpted heads and hands (dark-fantasy pass): offline sculpts at ~1 mm, reduced to ~4200 / 1800 triangles\n  " + data)
# monsters know their species (to pick a sculpted head and hands); two set their eyes wider apart
EYEF = "[0.031 * s * H * hs, (1.6 + 0.066 * hs) * H, (0.01 + 0.058 * hs) * H]"
assert src.count(EYEF) == 1, src.count(EYEF)
src = src.replace(EYEF, "(o.eyeAt ? [o.eyeAt[0] * s * H * hs, (1.6 + (o.eyeAt[1] - 1.6) * hs) * H, (0.01 + (o.eyeAt[2] - 0.01) * hs) * H] : " + EYEF + ")")
EYEF0 = "[0.031 * s * H * hs0, (1.6 + 0.066 * hs0) * H, (0.01 + 0.058 * hs0) * H]"
assert src.count(EYEF0) == 1
src = src.replace(EYEF0, "(o.eyeAt ? [o.eyeAt[0] * s * H * hs0, (1.6 + (o.eyeAt[1] - 1.6) * hs0) * H, (0.01 + (o.eyeAt[2] - 0.01) * hs0) * H] : " + EYEF0 + ")")
for sp in ["goblin", "gnome", "kobold", "golem", "imp", "orc", "minotaur", "lich", "troll", "demon"]:
    extra = {"minotaur": ", eyeAt: [0.058, 1.672, 0.058]", "kobold": ", eyeAt: [0.034, 1.67, 0.06]"}.get(sp, "")
    rep("    %s: M({ " % sp, "    %s: M({ species: '%s'%s, " % (sp, sp, extra))
# remember each vertex's region
rep("const tmpC = new T.Color(), WB = new Array(n),", "const regR = new Array(n), tmpC = new T.Color(), WB = new Array(n),")
rep("const reg0 = own.length ? own[0][1].reg : 'skin', hx0 = RC(reg0);", "const reg0 = own.length ? own[0][1].reg : 'skin', hx0 = RC(reg0); regR[i] = reg0;")

SWAP = r"""
    // ---------- sculpted heads and hands replace the generated skin of the head and the bare hands ----------
    let OUTP = { pos, nor, colA, sI, sW, regA, idx, n };
    if (!o.creature && typeof SCULPT !== 'undefined' && o.sculpt !== false) try {
      const dec = (s, Ty) => { const b = atob(s), u = new Uint8Array(b.length); for (let q = 0; q < b.length; q++) u[q] = b.charCodeAt(q); return new Ty(u.buffer); };
      const SD = SCULPT._d || (SCULPT._d = {}), get = kk => SD[kk] || (SD[kk] = { n: SCULPT[kk].n, p: dec(SCULPT[kk].p, Float32Array), nr: dec(SCULPT[kk].nr, Int8Array), a: dec(SCULPT[kk].a, Uint8Array), l: dec(SCULPT[kk].l, Uint8Array), i: dec(SCULPT[kk].i, Uint16Array) });
      let hh = 0; for (const ch of JSON.stringify([o.colors.skin, o.colors.hair, o.height, o.muscle, o.top, o.bottom])) hh = (hh * 31 + ch.charCodeAt(0)) >>> 0;
      const fem = o.bottom === 'dress', hc = String(o.colors.hair || '').toLowerCase(), old = /^#(8a8a8a|d8d8d8|abaaa8|ecece6)/.test(hc);
      const headK = fem ? (hh % 2 ? 'f_hard' : 'f_young') : old ? 'm_old' : (hh % 3 === 0 ? 'm_broad' : 'm_gaunt');
      const parts = [];
      const MH = { goblin: 1, orc: 1, troll: 1, minotaur: 1, lich: 1, demon: 1, imp: 1, kobold: 1, golem: 1, gnome: 1 }, HANDK = { goblin: 'claw', imp: 'claw', kobold: 'claw', demon: 'claw', troll: 'claw', orc: 'claw', lich: 'bone', golem: 'stone' };
      if (o.species && MH[o.species]) parts.push({ k: 'mon_' + o.species, bone: 'head', regs: ['skin', 'lips', 'nose', 'horn', 'tusk'], mir: false, head: true, mon: o.species !== 'gnome' });
      else if ((o.ears || 'human') === 'human' && !o.snout && !o.horns) parts.push({ k: headK, bone: 'head', regs: ['skin', 'lips'], fit: v => v[1] > 1.555, mir: false, head: true });
      if (o.gloves !== 'plate') for (const [Lb, mir] of [['handL', false], ['handR', true]]) parts.push({ k: HANDK[o.species] ? 'hand_' + HANDK[o.species] : 'hand', bone: Lb, regs: ['skin', 'glove'], fit: v => v[1] < 0.94, mir, head: false, mon: !!HANDK[o.species] });
      const del = new Uint8Array(n), add = [];
      for (const pt of parts) {
        if (bones[pt.bone] == null) continue;
        const G = []; for (let i = 0; i < n; i++) if (prim0[i] === pt.bone && pt.regs.includes(regR[i])) G.push(i);
        if (G.length < 30) continue;
        // placed exactly as the game places its own shapes: body height, head size, shoulders, then the age/build morph
        const D = get(pt.k), sv = new Float32Array(D.n * 3), hs = o.headScale || 1, sw = o.shoulders || 1, sx = pt.mir ? -1 : 1;
        for (let i = 0; i < D.n; i++) { let v = [D.p[i * 3] * sx, D.p[i * 3 + 1], D.p[i * 3 + 2]];
          if (!pt.head) { const g = (1 + 0.55 * (sw - 1) + 0.12 * ((o.muscle == null ? 0.5 : o.muscle) - 0.5)) * (pt.k === 'hand_stone' ? 1.35 : 1); v = [0.285 * sx + (v[0] - 0.285 * sx) * g, 0.955 + (v[1] - 0.955) * g, 0.003 + (v[2] - 0.003) * g]; }   // big monsters get big hands
          v = pt.head ? [v[0] * hs * H, (1.6 + (v[1] - 1.6) * hs) * H, (0.01 + (v[2] - 0.01) * hs) * H] : [(v[0] + 0.285 * (sw - 1) * sx) * H, v[1] * H, v[2] * H];
          if (plan) v = plan.fwd(pt.bone, v); sv.set(v, i * 3); }
        for (const i of G) del[i] = 1;
        add.push({ pt, D, sv });
      }
      if (add.length) {
        const keepIdx = []; for (let q = 0; q < idx.length; q += 3) { const a = idx[q], b = idx[q + 1], c = idx[q + 2]; if (del[a] || del[b] || del[c]) continue; keepIdx.push(a, b, c); }
        let n2 = n; for (const A of add) n2 += A.D.n;
        const pos2 = new Float32Array(n2 * 3), nor2 = new Float32Array(n2 * 3), col2 = new Float32Array(n2 * 3), sI2 = new Uint16Array(n2 * 4), sW2 = new Float32Array(n2 * 4), reg2 = new Uint8Array(n2);
        pos2.set(pos); nor2.set(nor); col2.set(colA); sI2.set(sI); sW2.set(sW); reg2.set(regA);
        let off = n; const hs = o.headScale || 1, tc = new T.Color(), oNH = Object.assign({}, o, { hair: null });
        for (const { pt, D, sv } of add) { const bi = bones[pt.bone];
          for (let i = 0; i < D.n; i++) {
            const q = [sv[i * 3], sv[i * 3 + 1], sv[i * 3 + 2]], v = [D.p[i * 3] * (pt.mir ? -1 : 1), D.p[i * 3 + 1], D.p[i * 3 + 2]];
            const nx = D.nr[i * 3] / 127 * (pt.mir ? -1 : 1), ny = D.nr[i * 3 + 1] / 127, nz = D.nr[i * 3 + 2] / 127;
            const MT = D.l[i], C = o.colors;
            const reg = pt.mon ? ['skin', 'lips', 'horn', 'tusk', 'skin', 'horn'][MT] || 'skin' : pt.head ? (MT ? 'lips' : 'skin') : (o.gloves ? 'glove' : 'skin');
            const pp = pt.head ? [v[0] * hs * H, (1.6 + (v[1] - 1.6) * hs) * H, (0.01 + (v[2] - 0.01) * hs) * H] : q;   // paint is looked up in the canonical head
            // sculpted heads get their own hairline (the game's rule was drawn for the old egg head and left patches on the brow)
            let hx; if (pt.mon) { const sk = C.skin, dk = '#' + col(sk).multiplyScalar(0.55).getHexString();
              hx = MT === 1 ? (C.lips || dk) : MT === 2 ? (C.horn || '#2a221c') : MT === 3 ? (C.tusk || (o.species === 'lich' ? '#e6dcc4' : '#d6c9aa')) : MT === 4 ? '#140907' : MT === 5 ? '#231b15' : sk; }
            else if (pt.head && reg === 'skin' && o.hair) { const ax = Math.abs(v[0]), y = v[1], z = v[2];
              const front = Math.min(1, Math.max(0, (z - 0.0) / 0.05)), hl = 1.668 + front * (0.068 - 1.1 * Math.max(0, ax - 0.035)) + 0.003 * Math.sin(ax * 260 + z * 140);
              const scalp = (y > hl && (ax < 0.083 || y > 1.695)) || (z < -0.025 && y > 1.615 && ax < 0.08);
              hx = scalp ? o.colors.hair : regionColour(reg, pp, oNH, H, [nx, ny, nz]); }
            else hx = regionColour(reg, pp, o, H, [nx, ny, nz]);
            tc.copy(col(hx));
            if (o.grit) tc.multiplyScalar(grit(pp, o.grit));
            tc.multiplyScalar(D.a[i] / 255);
            const w = off + i; pos2.set(q, w * 3); nor2.set([nx, ny, nz], w * 3); col2.set([tc.r, tc.g, tc.b], w * 3); sI2[w * 4] = bi; sW2[w * 4] = 1; reg2[w] = regIdx(surfTag(reg, hx, o));
          }
          for (let q = 0; q < D.i.length; q += 3) { const a = D.i[q] + off, b = D.i[q + 1] + off, c = D.i[q + 2] + off; pt.mir ? keepIdx.push(a, c, b) : keepIdx.push(a, b, c); }
          off += D.n; }
        // drop the vertices of the deleted head and hands so the buffers carry only what is drawn
        const map = new Int32Array(n2).fill(-1); let m = 0; for (const k of keepIdx) if (map[k] < 0) map[k] = m++;
        const P3 = new Float32Array(m * 3), N3 = new Float32Array(m * 3), C3 = new Float32Array(m * 3), I4 = new Uint16Array(m * 4), W4 = new Float32Array(m * 4), R1 = new Uint8Array(m);
        for (let i = 0; i < n2; i++) { const j = map[i]; if (j < 0) continue; for (let a = 0; a < 3; a++) { P3[j * 3 + a] = pos2[i * 3 + a]; N3[j * 3 + a] = nor2[i * 3 + a]; C3[j * 3 + a] = col2[i * 3 + a]; } for (let a = 0; a < 4; a++) { I4[j * 4 + a] = sI2[i * 4 + a]; W4[j * 4 + a] = sW2[i * 4 + a]; } R1[j] = reg2[i]; }
        for (let k = 0; k < keepIdx.length; k++) keepIdx[k] = map[keepIdx[k]];
        OUTP = { pos: P3, nor: N3, colA: C3, sI: I4, sW: W4, regA: R1, idx: keepIdx, n: m };
      }
    } catch (err) { if (root.console) console.warn('sculpt swap', err); }
    const g = new T.BufferGeometry();
    g.setAttribute('position', new T.Float32BufferAttribute(OUTP.pos, 3)); g.setAttribute('normal', new T.BufferAttribute(OUTP.nor, 3)); g.setAttribute('color', new T.BufferAttribute(OUTP.colA, 3));
    g.setAttribute('skinIndex', new T.Uint16BufferAttribute(OUTP.sI, 4)); g.setAttribute('skinWeight', new T.BufferAttribute(OUTP.sW, 4)); g.setAttribute('fdreg', new T.BufferAttribute(OUTP.regA, 1)); g.setIndex(OUTP.idx); g.computeBoundingSphere(); g.userData.regs = regs;
    return { g, B, order, o, eyes: F.eyes, er: F.er, verts: OUTP.n, regs, scale: plan ? plan.scale : 1 };"""
rep("""    const g = new T.BufferGeometry();
    g.setAttribute('position', new T.Float32BufferAttribute(pos, 3)); g.setAttribute('normal', new T.BufferAttribute(nor, 3)); g.setAttribute('color', new T.BufferAttribute(colA, 3));
    g.setAttribute('skinIndex', new T.Uint16BufferAttribute(sI, 4)); g.setAttribute('skinWeight', new T.BufferAttribute(sW, 4)); g.setAttribute('fdreg', new T.BufferAttribute(regA, 1)); g.setIndex(idx); g.computeBoundingSphere(); g.userData.regs = regs;
    return { g, B, order, o, eyes: F.eyes, er: F.er, verts: n, regs, scale: plan ? plan.scale : 1 };""", SWAP)
open("/home/claude/chars/fdbody_new.js", "w").write(src)
open(PAGE, "w", encoding="utf-8").write(t[:k] + src + t[e2:])
print("sculpts integrated", len(src))
