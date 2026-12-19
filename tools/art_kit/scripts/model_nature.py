"""Model tree trunks, cactus and crystal clusters in Blender, export them for the game.
Game space is Y-up, units match the old box models (an oak is about 3.3 tall).
Each mesh is exported non-indexed (so the game's mergeG can append the old canopy boxes)
with position, normal, uv and vertex colour. Usage: bl/bin/python model_nature.py -- OUT.json"""
import bpy, bmesh, sys, math, json, base64, random
from mathutils import Vector, Matrix, noise
out = sys.argv[sys.argv.index("--") + 1]
bpy.ops.wm.read_factory_settings(use_empty=True)
rnd = random.Random(7)

def hexc(h, k=1.0):
    h = h.lstrip("#"); return [int(h[i:i + 2], 16) / 255 * k for i in (0, 2, 4)]

class Builder:
    """collects triangles with per-corner normal, uv and colour"""
    def __init__(s): s.P, s.N, s.U, s.C = [], [], [], []
    def tri(s, ps, ns, us, cs):
        for p, n, u, c in zip(ps, ns, us, cs):
            s.P += [p.x, p.z, -p.y]; s.N += [n.x, n.z, -n.y]; s.U += list(u); s.C += list(c)
    def merge(s, o): s.P += o.P; s.N += o.N; s.U += o.U; s.C += o.C

def tube(B, path, radius, segs, colf, uk=1.6, rib=None, cap_top=True, twist=0.0, gnarl=0.0, seed=0, cap_k=0.6):
    """sweep a ring along a path of points. radius(t, theta) -> r. Smooth normals from ring geometry."""
    n = len(path); rings = []
    up = Vector((0, 0, 1))
    for i, p in enumerate(path):
        t = i / (n - 1)
        d = (path[min(i + 1, n - 1)] - path[max(i - 1, 0)]).normalized()
        side = d.cross(up if abs(d.dot(up)) < 0.95 else Vector((1, 0, 0))).normalized(); fwd = side.cross(d).normalized()
        ring = []
        for j in range(segs + 1):
            th = 2 * math.pi * j / segs + twist * t
            r = radius(t, th % (2 * math.pi))
            if gnarl:
                r *= 1 + gnarl * noise.noise(Vector((math.cos(th) * 1.5, math.sin(th) * 1.5, t * 6 + seed)))
            ring.append(p + (side * math.cos(th) + fwd * math.sin(th)) * r)
        rings.append(ring)
    # normals from neighbours on the surface
    def nrm(i, j):
        a = rings[i][(j + 1) % (segs + 1) if j < segs else 1] - rings[i][j - 1 if j > 0 else segs - 1]
        b = rings[min(i + 1, n - 1)][j] - rings[max(i - 1, 0)][j]
        v = a.cross(b)
        return v.normalized() if v.length > 1e-9 else Vector((0, 0, 1))
    length = [0.0]
    for i in range(1, n): length.append(length[-1] + (path[i] - path[i - 1]).length)
    circ = 2 * math.pi * radius(0.3, 0)
    for i in range(n - 1):
        for j in range(segs):
            q = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
            ps = [rings[a][b] for a, b in q]; ns = [nrm(a, b) for a, b in q]
            us = [((b / segs) * (circ * uk if rib is None else 1.0), length[a] * uk) for a, b in q]
            cs = [colf(a / (n - 1), b / segs) for a, b in q]
            B.tri([ps[0], ps[1], ps[2]], [ns[0], ns[1], ns[2]], [us[0], us[1], us[2]], [cs[0], cs[1], cs[2]])
            B.tri([ps[0], ps[2], ps[3]], [ns[0], ns[2], ns[3]], [us[0], us[2], us[3]], [cs[0], cs[2], cs[3]])
    if cap_top:   # close the end with a fan to a point slightly beyond
        tip = path[-1] + (path[-1] - path[-2]).normalized() * radius(1, 0) * cap_k
        for j in range(segs):
            a, b = rings[-1][j], rings[-1][j + 1]
            nn = (a - path[-1]).normalized() * 0.5 + (path[-1] - path[-2]).normalized()
            B.tri([a, b, tip], [nn.normalized()] * 3, [(j / segs, 0), ((j + 1) / segs, 0), (0.5, 0.3)], [colf(1, j / segs)] * 3)

def bend_path(p0, p1, ctrl, n, ease=1.0):
    out = []
    for i in range(n):
        t = 1 - (1 - i / (n - 1)) ** ease; a = p0.lerp(ctrl, t); b = ctrl.lerp(p1, t); out.append(a.lerp(b, t))
    return out

def trunk_col(base, k=1.3):
    c = hexc(base, k)
    def f(t, u):
        ao = 0.62 + 0.38 * min(1, t * 4)           # darker at the root
        v = ao * (0.93 + 0.1 * noise.noise(Vector((u * 9, t * 7, 1.3))))
        return [c[0] * v, c[1] * v, c[2] * v]
    return f

def tree_trunk(kind):
    B = Builder()
    if kind == "oak":     H, R0, R1, base, segs = 1.95, 0.2, 0.1, "#5a3a20", 12
    elif kind == "bigoak": H, R0, R1, base, segs = 2.6, 0.32, 0.16, "#4a2e18", 14
    elif kind == "pine":  H, R0, R1, base, segs = 3.6, 0.16, 0.05, "#4a3020", 10
    else:                 H, R0, R1, base, segs = 2.9, 0.19, 0.07, "#3a2420", 10   # dead
    lean = Vector((rnd.uniform(-0.08, 0.08), rnd.uniform(-0.08, 0.08), 0))
    path = bend_path(Vector((0, 0, -0.1)), Vector((0, 0, H)) + lean, Vector((0, 0, H * 0.5)) - lean * 0.6, 12)
    def rad(t, th):
        flare = 1 + 0.9 * max(0, 1 - t * 6) ** 2 * (0.75 + 0.25 * math.cos(th * 5))
        return (R0 + (R1 - R0) * t) * flare
    tube(B, path, rad, segs, trunk_col(base), gnarl=0.12 if kind != "dead" else 0.2, twist=0.6, seed=hash(kind) % 50)
    # branches up into the canopy (or bare for the dead tree)
    if kind == "oak":     br = [(0.55, 0.8, 0.9, 0.06), (0.65, -0.7, 0.8, 0.05), (0.7, 0.1, -0.8, 0.05)]
    elif kind == "bigoak": br = [(0.5, 1.2, 1.1, 0.1), (0.6, -1.1, 1.0, 0.09), (0.7, 0.3, -1.1, 0.08), (0.45, 0.9, -0.5, 0.07)]
    elif kind == "pine":  br = []
    else:                 br = [(0.55, 0.8, 0.9, 0.07), (0.45, -0.75, 0.7, 0.06), (0.7, 0.2, 0.6, 0.05), (0.8, -0.4, -0.5, 0.045), (0.62, 0.5, -0.7, 0.045)]
    for (tt, dx, dy, r) in br:
        p0 = path[int(tt * (len(path) - 1))]
        dirv = Vector((dx, dy, 0)).normalized()
        L = (0.9 if kind != "dead" else 1.1) * Vector((dx, dy)).length
        p1 = p0 + dirv * L + Vector((0, 0, L * (0.9 if kind != "dead" else 0.7)))
        ctrl = p0 + dirv * L * 0.55 + Vector((0, 0, L * 0.15))
        bp = bend_path(p0, p1, ctrl, 7)
        tube(B, bp, lambda t, th, r=r: r * (1 - 0.75 * t), 7, trunk_col(base), gnarl=0.1, seed=rnd.randint(0, 99))
        if kind == "dead":   # twigs
            for k in range(2):
                q0 = bp[rnd.randint(3, 5)]; d2 = (dirv + Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), 0.8))).normalized()
                tp = bend_path(q0, q0 + d2 * 0.45, q0 + d2 * 0.2 + Vector((0, 0, 0.1)), 4)
                tube(B, tp, lambda t, th: 0.022 * (1 - 0.7 * t), 5, trunk_col(base))
    return B

def cactus():
    B = Builder(); G = hexc("#3e8a3a", 1.25); Gd = hexc("#2a5a28", 1.25)
    RIBS = 10
    def col(t, u):
        crest = 0.5 + 0.5 * math.cos(2 * math.pi * RIBS * u)
        k = (0.62 + 0.38 * crest) * (0.7 + 0.3 * min(1, t * 5))
        return [(G[i] * crest + Gd[i] * (1 - crest)) * k for i in range(3)]
    def ribbed(R0, R1, taper_top=0.25):
        def r(t, th):
            dome = 1.0 if t < 1 - taper_top else math.sqrt(max(0.0, 1 - ((t - (1 - taper_top)) / taper_top) ** 2)) * 0.85 + 0.15
            return (R0 + (R1 - R0) * t) * dome * (1 + 0.09 * math.cos(RIBS * th))
        return r
    main = [Vector((0, 0, -0.05 + 2.75 * (1 - (1 - i / 17) ** 1.7))) for i in range(18)]
    tube(B, main, ribbed(0.25, 0.22, 0.09), 30, col, rib=True, cap_top=True, cap_k=0.1)
    arms = [(1.15, 1, 0.55, 0.75, 0.17), (1.5, -1, 0.45, 0.65, 0.15)]
    for (h, s, out_, up, r) in arms:
        p0 = Vector((0.12 * s, 0, h)); elbow = Vector(((0.25 + out_) * s, 0, h + 0.05)); top = Vector(((0.25 + out_) * s, 0, h + up + 0.3))
        path = bend_path(p0, top, elbow + Vector((0, 0, -0.05)), 13, ease=1.6)
        tube(B, path, ribbed(r, r * 0.92, 0.14), 20, col, rib=True, cap_top=True, cap_k=0.1)
    return B

def crystal():
    B = Builder()
    spires = [((0, 0), 3.0, 0.34, (0, 0), "#a8e8ff"), ((-0.45, 0.22), 1.9, 0.24, (0.28, -0.12), "#c8b0ff"),
              ((0.48, -0.2), 2.2, 0.25, (-0.22, 0.1), "#fff0b0"), ((0.2, 0.45), 1.2, 0.16, (-0.1, -0.35), "#a8e8ff"),
              ((-0.25, -0.4), 1.0, 0.15, (0.15, 0.3), "#c8b0ff")]
    for (x, y), h, r, (tx, ty), c in spires:
        rot = Matrix.Rotation(tx, 4, "X") @ Matrix.Rotation(ty, 4, "Y") @ Matrix.Rotation(rnd.uniform(0, 1), 4, "Z")
        base = Vector((x, y, -0.15)); col = hexc(c, 1.0)
        ring0 = [base + rot @ Vector((math.cos(k * math.pi / 3) * r, math.sin(k * math.pi / 3) * r, 0)) for k in range(6)]
        ring1 = [base + rot @ Vector((math.cos(k * math.pi / 3) * r * 0.92, math.sin(k * math.pi / 3) * r * 0.92, h * 0.74)) for k in range(6)]
        tip = base + rot @ Vector((0, 0, h))
        for k in range(6):
            a0, a1, b0, b1 = ring0[k], ring0[(k + 1) % 6], ring1[k], ring1[(k + 1) % 6]
            n1 = (a1 - a0).cross(b0 - a0).normalized()
            shade = 0.85 + 0.15 * math.cos(k)
            cc = [col[i] * shade for i in range(3)]; cb = [col[i] * shade * 0.75 for i in range(3)]
            u0, u1 = k / 6, (k + 1) / 6
            B.tri([a0, a1, b1], [n1] * 3, [(u0, 0), (u1, 0), (u1, 1)], [cb, cb, cc]); B.tri([a0, b1, b0], [n1] * 3, [(u0, 0), (u1, 1), (u0, 1)], [cb, cc, cc])
            n2 = (b1 - b0).cross(tip - b0).normalized(); ct = [min(1, col[i] * 1.15) for i in range(3)]
            B.tri([b0, b1, tip], [n2] * 3, [(u0, 1), (u1, 1), ((u0 + u1) / 2, 1.3)], [cc, cc, ct])
    return B


def box_uv(ps, n, k=1.2):
    ax = max(range(3), key=lambda i: abs(n[i]))
    return [((p.y if ax == 0 else p.x) * k, (p.z) * k) if ax != 2 else (p.x * k, p.y * k) for p in ps]

def blob(B, c, r, sub, base, top, seed, squash=0.82, amp=0.22):
    """one lumpy leaf clump: a displaced icosphere, darker underneath, lighter on top, smooth normals"""
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)
    for v in bm.verts:
        d = v.co.normalized()
        k = 1 + amp * noise.noise(d * 2.2 + Vector((seed, seed * 0.7, 0))) + amp * 0.5 * noise.noise(d * 5 + Vector((0, seed, 3)))
        v.co = Vector((d.x * r * k, d.y * r * k, d.z * r * k * squash)) + c
    bm.normal_update(); bmesh.ops.triangulate(bm, faces=bm.faces[:])
    cb, ct = hexc(base, 1.3), hexc(top, 1.3)
    for f in bm.faces:
        ps = [l.vert.co.copy() for l in f.loops]; ns = [l.vert.normal.copy() for l in f.loops]
        cs = []
        for p_, n_ in zip(ps, ns):
            up = max(0.0, n_.z); inner = 0.55 + 0.45 * min(1, max(0, (p_.z - (c.z - r * 0.8)) / (r * 1.4)))
            v = inner * (0.9 + 0.12 * noise.noise(p_ * 4))
            cs.append([(cb[i] * (1 - up) + ct[i] * up) * v for i in range(3)])
        B.tri(ps, ns, box_uv(ps, f.normal), cs)
    bm.free()

CANOPY = {
    "oak":    [((0, 0, 2.15), 0.95, "#3a7a2a", "#4a9a34"), ((0.05, -0.05, 2.85), 0.62, "#428a30", "#58ac3e"), ((0.72, 0.35, 1.85), 0.5, "#346e26", "#4a9a34"),
               ((-0.62, -0.45, 1.9), 0.48, "#346e26", "#4a9a34"), ((-0.4, 0.55, 2.3), 0.52, "#3a7a2a", "#4a9a34"), ((0.55, -0.55, 2.45), 0.5, "#3a7a2a", "#58ac3e")],
    "bigoak": [((0, 0, 2.95), 1.35, "#24581c", "#2f7024"), ((0.1, -0.1, 3.95), 0.95, "#2a6420", "#3a8a2e"), ((1.25, 0.6, 2.55), 0.7, "#1e4e18", "#2f7024"),
               ((-1.2, -0.7, 2.6), 0.68, "#1e4e18", "#2f7024"), ((-0.7, 0.9, 3.2), 0.75, "#24581c", "#3a8a2e"), ((0.9, -0.9, 3.35), 0.72, "#24581c", "#3a8a2e")]}


def leaf_cards(B, specs, count, size, base, top, seed, half=0, snow=0.0):
    rnd2 = random.Random(seed); cb, ct = hexc(base, 1.35), hexc(top, 1.35)
    tot = sum(r ** 2 for (_, r, _, _) in specs)
    for (cx_, cy_, cz_), r, _, _ in specs:
        c = Vector((cx_, cy_, cz_)); nC = max(3, int(count * r ** 2 / tot))
        for i in range(nC):
            d = Vector((rnd2.gauss(0, 1), rnd2.gauss(0, 1), rnd2.gauss(0, 1) * 0.8 + 0.25)).normalized()
            p0 = c + Vector((d.x * r, d.y * r, d.z * r * 0.82)) * rnd2.uniform(0.82, 1.12)
            up = Vector((0, 0, 1)); t1 = d.cross(up if abs(d.z) < 0.9 else Vector((1, 0, 0))).normalized(); t2 = d.cross(t1).normalized()
            a = rnd2.uniform(0, 2 * math.pi); u = t1 * math.cos(a) + t2 * math.sin(a); v = d.cross(u).normalized()
            v = (v + d * rnd2.uniform(-0.4, 0.4)).normalized()
            sz = size * rnd2.uniform(0.8, 1.2)
            q = [p0 - u * sz / 2, p0 + u * sz / 2, p0 + u * sz / 2 + v * sz, p0 - u * sz / 2 + v * sz]
            q = [x - v * sz * 0.35 for x in q]
            u0 = 100 + 0.5 * half; uvq = [(u0 + 0.01, 0), (u0 + 0.49, 0), (u0 + 0.49, 1), (u0 + 0.01, 1)]
            cols = []
            for x in q:
                upw = max(0.0, min(1.0, (x.z - (c.z - r)) / (2 * r))); k = 0.8 + 0.35 * upw
                sn = snow * max(0.0, v.z) * upw
                cols.append([((cb[j] * (1 - upw) + ct[j] * upw) * k) * (1 - sn) + 1.2 * sn for j in range(3)])
            ns = [((x - c).normalized() * 0.75 + d * 0.25).normalized() for x in q]   # soft, rounded canopy lighting
            for tri in ((0, 1, 2), (0, 2, 3)):
                B.tri([q[i] for i in tri], [ns[i] for i in tri], [uvq[i] for i in tri], [cols[i] for i in tri])
                B.tri([q[i] for i in tri[::-1]], [ns[i] for i in tri[::-1]], [uvq[i] for i in tri[::-1]], [cols[i] for i in tri[::-1]])


def pine_cards(lo):
    """fir: trunk + five tiers of drooping needle sprays radiating out and down, snow dusting the upper sprays"""
    B = Builder(); rnd3 = random.Random(77)
    tiers = [(1.15 - 1.0 * i / 8, 1.0 + 2.75 * i / 8) for i in range(9)]
    col_d, col_t = hexc("#2e664c", 1.35), hexc("#3a7058", 1.35)
    for ti, (r, z0) in enumerate(tiers):
        n = int((7 if lo else 11) * (0.45 + r)) * (1 if lo else 2)
        for i in range(n):
            layer = i % 2; th = 2 * math.pi * (i + rnd3.uniform(-0.3, 0.3) + 0.5 * layer) / n
            out = Vector((math.cos(th), math.sin(th), 0)); side = Vector((-math.sin(th), math.cos(th), 0))
            L = r * rnd3.uniform(1.0, 1.25) + 0.15; droop = rnd3.uniform(0.25, 0.45)
            base = Vector((0, 0, z0 + 0.12 + 0.14 * layer)); dirv = (out - Vector((0, 0, droop))).normalized()
            w = 0.95 * (0.5 + r * 0.6)
            q = [base - side * w / 2, base + side * w / 2, base + side * w / 2 + dirv * L, base - side * w / 2 + dirv * L]
            nrm = (dirv.cross(side)).normalized()
            if nrm.z < 0: nrm = -nrm
            ns = [(nrm * 0.6 + out * 0.4).normalized()] * 4
            uvq = [(100.51, 0), (100.99, 0), (100.99, 1), (100.51, 1)]
            sn = 0.45
            cs = []
            for k_, x in enumerate(q):
                t = 1.0 if k_ < 2 else 0.6
                c = [(col_d[j] * 0.6 + col_t[j] * 0.4) * (0.75 + 0.3 * t) for j in range(3)]
                s_ = sn * (0.35 + 0.5 * rnd3.random()) * (1 if k_ >= 2 else 0.5)
                cs.append([c[j] * (1 - s_) + 1.25 * s_ for j in range(3)])
            for tri in ((0, 3, 2), (0, 2, 1)):
                B.tri([q[i] for i in tri], [ns[i] for i in tri], [uvq[i] for i in tri], [cs[i] for i in tri])
                B.tri([q[i] for i in tri[::-1]], [ns[i] for i in tri[::-1]], [uvq[i] for i in tri[::-1]], [cs[i] for i in tri[::-1]])
    # a slim dark core so the tree is never see-through to the sky
    spire = [Vector((0, 0, 1.0 + 2.9 * i / 7)) for i in range(8)]
    tube(B, spire, lambda t, th: 0.32 * (1 - t) + 0.02, 7, lambda t, u: hexc("#1e4a36", 1.2))
    return B

def rock_cluster(lo):
    B = Builder()
    for i, (c, r, sq) in enumerate([((0, 0, 0.18), 0.55, 0.7), ((0.12, -0.05, 0.62), 0.36, 0.75), ((-0.38, 0.28, 0.12), 0.3, 0.6), ((0.42, 0.34, 0.1), 0.24, 0.6)]):
        rock_blob(B, Vector(c), r, 1 if lo else 2, seed=i * 5.3, squash=sq)
    return B

def rock_blob(B, c, r, sub, seed, squash=0.7, colr=("#9c9c9e", "#c6c6c8")):
    """faceted boulder: icosphere with sharp large-scale noise, flattened base, flat-shaded facets"""
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)
    for v in bm.verts:
        d = v.co.normalized()
        k = 1 + 0.28 * noise.noise(d * 1.6 + Vector((seed, 0, 0))) + 0.1 * noise.noise(d * 4 + Vector((0, seed, 0)))
        p_ = Vector((d.x * r * k, d.y * r * k * 0.9, d.z * r * k * squash)) + c
        p_.z = max(p_.z, -0.05); v.co = p_
    bm.normal_update(); bmesh.ops.triangulate(bm, faces=bm.faces[:])
    cb, ct = hexc(colr[0], 1.3), hexc(colr[1], 1.3)
    for f in bm.faces:
        ps = [l.vert.co.copy() for l in f.loops]; n = f.normal.copy()
        up = max(0.0, n.z); g_ = 0.9 + 0.12 * noise.noise(f.calc_center_median() * 3)
        col = [(cb[i] * (1 - up) + ct[i] * up) * g_ for i in range(3)]
        B.tri(ps, [n] * 3, box_uv(ps, n, 1.6), [col] * 3)
    bm.free()

def pebbles():
    B = Builder(); rr = random.Random(5)
    for i in range(6):
        c = Vector((rr.uniform(-0.28, 0.28), rr.uniform(-0.22, 0.22), 0.02)); r = rr.uniform(0.07, 0.15)
        rock_blob(B, c + Vector((0, 0, r * 0.4)), r, 1, seed=i * 2.7, squash=0.55, colr=("#c8c8c8", "#ececec"))
    return B

def bush(lo):
    B = Builder()
    specs = [((0, 0, 0.32), 0.42, "#b4bcb0", "#dce4d8"), ((0.25, 0.08, 0.45), 0.3, "#bcc4b8", "#e4ece0"), ((-0.24, -0.12, 0.4), 0.3, "#bcc4b8", "#e4ece0")]
    for i, ((x, y, z), r, b0, t0) in enumerate(specs):
        blob(B, Vector((x, y, z)), r * 0.7, 1, b0, b0, seed=60 + i, amp=0.15)
    leaf_cards(B, specs, 22 if lo else 45, 0.45, "#bcc4b8", "#e8f0e4", seed=61)
    return B

def log():
    """fallen log: a bark tube along x with sawn/broken ends showing rings, a stub branch and a moss cap"""
    B = Builder()
    path = [Vector((-0.63 + 1.26 * i / 9, 0.03 * math.sin(i), 0.13)) for i in range(10)]
    bark = trunk_col("#7a6450", 1.25)
    tube(B, path, lambda t, th: 0.13 * (1 + 0.06 * math.cos(th * 3 + t * 5)), 10, bark, cap_top=False, gnarl=0.1, seed=3)
    for end, sgn in ((path[0], -1), (path[-1], 1)):     # end discs with growth rings (wood colour: r > g, the bark texture shades it)
        ring = [end + Vector((0, math.cos(2 * math.pi * j / 10) * 0.13, math.sin(2 * math.pi * j / 10) * 0.13)) for j in range(11)]
        n = Vector((sgn, 0, 0)); cw = hexc("#d8b890", 1.15)
        for j in range(10):
            ps = [end, ring[j], ring[j + 1]] if sgn > 0 else [end, ring[j + 1], ring[j]]
            B.tri(ps, [n] * 3, [(0.5, 0.5), (0.5 + 0.5 * math.cos(j), 0.5), (0.5, 0.5 + 0.5 * math.sin(j))], [cw, [c * 0.8 for c in cw], [c * 0.8 for c in cw]])
    stub = bend_path(Vector((0.15, 0, 0.2)), Vector((0.35, 0.12, 0.5)), Vector((0.22, 0.05, 0.38)), 4)
    tube(B, stub, lambda t, th: 0.035 * (1 - 0.6 * t), 6, bark)
    blob(B, Vector((-0.15, 0, 0.24)), 0.17, 1, "#7a9a50", "#8aa860", seed=9, squash=0.35, amp=0.2)
    return B

def canopy(kind, lo):
    B = Builder()
    for i, ((x, y, z), r, base, top) in enumerate(CANOPY[kind]):     # inner mass: smaller, darker, cheap
        blob(B, Vector((x, y, z)), r * 0.72, 1 if lo else 2, base, base, seed=i * 3.1 + (7 if kind == "bigoak" else 0), amp=0.15)
    specs = CANOPY[kind]
    n = (80 if lo else 150) if kind == "oak" else (110 if lo else 200)
    leaf_cards(B, specs, n, 0.8 if kind == "oak" else 1.05, specs[0][2], specs[1][3], seed=11 if kind == "oak" else 23)
    return B

def pine_canopy(lo):
    """drooping, irregular bough skirts, snow on the upper faces, a spire on top"""
    B = Builder(); segs = 10 if lo else 16
    tiers = [(1.05, 1.1, 0.85), (0.85, 1.7, 0.78), (0.66, 2.3, 0.7), (0.48, 2.85, 0.62), (0.3, 3.35, 0.55)]
    snow = hexc("#eef4fa", 1.15)
    for ti, (r, z0, h) in enumerate(tiers):
        if lo and ti % 2 == 1 and ti < 4: continue
        col = hexc("#2e664c" if ti % 2 == 0 else "#3a7058", 1.3)
        tip = Vector((0, 0, z0 + h))
        rim = []
        for j in range(segs + 1):
            th = 2 * math.pi * j / segs
            rr = r * (1 + 0.18 * noise.noise(Vector((math.cos(th) * 2, math.sin(th) * 2, ti * 3.7))))
            droop = 0.12 * (1 + noise.noise(Vector((th, ti, 1.0))))
            rim.append(Vector((math.cos(th) * rr, math.sin(th) * rr, z0 - droop)))
        inner = [Vector((p_.x * 0.35, p_.y * 0.35, z0 + 0.12)) for p_ in rim]
        for j in range(segs):
            a, b2 = rim[j], rim[j + 1]
            n = (b2 - a).cross(tip - a).normalized()
            if n.z < 0: n = -n
            def cc(p_, k):
                sn = max(0, min(1, (n.z - 0.45) * 2.2)) * (0.55 + 0.45 * noise.noise(p_ * 3 + Vector((0, 0, ti))))
                sn = max(0, min(1, sn))
                v = 0.62 + 0.38 * k
                return [(col[i] * (1 - sn) + snow[i] * sn) * v for i in range(3)]
            ps = [a, b2, tip]; B.tri(ps, [n] * 3, box_uv(ps, n), [cc(a, 0.4), cc(b2, 0.4), cc(tip, 1.0)])
            # underside, dark
            nu = Vector((0, 0, -1)); ps2 = [a, inner[j], b2]
            dk = [[c_ * 0.35 for c_ in col]] * 3
            B.tri(ps2, [nu] * 3, box_uv(ps2, nu), dk)
    top = [Vector((0, 0, 3.75)), Vector((0.12, 0, 3.4)), Vector((0, 0.12, 3.4)), Vector((-0.12, 0, 3.4)), Vector((0, -0.12, 3.4))]
    for j in range(4):
        a, b2 = top[1 + j], top[1 + (j + 1) % 4]; n = (b2 - a).cross(top[0] - a).normalized()
        B.tri([a, b2, top[0]], [n] * 3, [(0, 0), (1, 0), (0.5, 1)], [snow] * 3)
    return B

def pack(B):
    import array
    f = lambda a: base64.b64encode(array.array("f", a).tobytes()).decode()
    return {"n": len(B.P) // 3, "p": f(B.P), "nr": f(B.N), "uv": f(B.U), "c": f(B.C)}

meshes = {}
for k in ("oak", "bigoak", "pine", "dead"): meshes["trunk_" + k] = tree_trunk(k)
for k in ("oak", "bigoak"):
    for lo in (False, True):
        t = Builder(); t.merge(meshes["trunk_" + k]); t.merge(canopy(k, lo)); meshes["tree_" + k + ("_lo" if lo else "")] = t
for lo in (False, True):
    t = Builder(); t.merge(meshes["trunk_pine"]); t.merge(pine_cards(lo)); meshes["tree_pine" + ("_lo" if lo else "")] = t
    meshes["rock" + ("_lo" if lo else "")] = rock_cluster(lo); meshes["bush" + ("_lo" if lo else "")] = bush(lo)
meshes["peb"] = pebbles(); meshes["log"] = log()
meshes["cactus"] = cactus(); meshes["crystal"] = crystal()
json.dump({k: pack(v) for k, v in meshes.items()}, open(out, "w"))
print({k: len(v.P) // 9 for k, v in meshes.items()}, "triangles")
