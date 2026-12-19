"""Batch 2c (Blender): trees, bushes, grass, cactus, crystals, rocks, logs and crops as .glb for Godot.
Run: bl/bin/python b2c_trees.py -- [name ...]   (no names = everything)
Every model:
  * metres, +Y up, base at the origin
  * vertex colour: R = sway weight (0 at the root, 1 at twig tips), G = 1 on leaf cards, B = a random phase per branch
    (the wind shader in scripts/nature/foliage_wind.gdshader reads these)
  * materials are named after the texture sets in assets/textures/nature (bark_oak, leaves, ...); Nature.dress()
    swaps them for the real ones at the current quality and season
  * a simple collision shape named "<name>-colonly" (Godot turns it into a StaticBody3D on import)"""
import bpy, bmesh, sys, math, random, os
from mathutils import Vector, Matrix, Quaternion

OUT = "/home/claude/godot_pack/assets/models/nature"
os.makedirs(OUT, exist_ok=True)
UP = Vector((0, 0, 1))          # Blender is Z-up; the glTF exporter turns it into Y-up

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def mat(name, rgb):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (*rgb, 1)
    return m

class Mesh:
    """accumulates geometry with uv, vertex colour and material per face"""
    def __init__(s): s.bm = bmesh.new(); s.uv = s.bm.loops.layers.uv.new("UVMap"); s.col = s.bm.loops.layers.color.new("Color"); s.mats = []
    def mi(s, name):
        if name not in s.mats: s.mats.append(name)
        return s.mats.index(name)
    def face(s, verts, uvs, cols, m):
        vs = [s.bm.verts.new(v) for v in verts]
        f = s.bm.faces.new(vs); f.material_index = s.mi(m)
        for l, uv, c in zip(f.loops, uvs, cols): l[s.uv].uv = uv; l[s.col] = (*c, 1.0)
        return f
    def tube(s, pts, radii, m, sides, w0, w1, phase, vscale=1.5, cap=True):
        """a tapered tube through pts; sway weight goes w0 -> w1 along it"""
        n = len(pts); rings = []; frame = None; vacc = 0.0
        for i in range(n):
            d = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
            if frame is None:
                a = d.orthogonal().normalized(); frame = a
            else:
                frame = (frame - d * frame.dot(d)).normalized()
            b = d.cross(frame)
            if i: vacc += (pts[i] - pts[i - 1]).length
            ring = []
            for k in range(sides + 1):
                t = k / sides * 2 * math.pi
                ring.append((pts[i] + (frame * math.cos(t) + b * math.sin(t)) * radii[i], (k / sides, vacc / vscale)))
            rings.append(ring)
        for i in range(n - 1):
            wa = w0 + (w1 - w0) * i / (n - 1); wb = w0 + (w1 - w0) * (i + 1) / (n - 1)
            for k in range(sides):
                p = [rings[i][k], rings[i][k + 1], rings[i + 1][k + 1], rings[i + 1][k]]
                s.face([q[0] for q in p], [q[1] for q in p], [(wa, 0, phase), (wa, 0, phase), (wb, 0, phase), (wb, 0, phase)], m)
        if cap and radii[-1] > 0.004:
            c = pts[-1]; r = rings[-1]
            for k in range(sides):
                s.face([r[k][0], r[k + 1][0], c], [(0.5, 0.5)] * 3, [(w1, 0, phase)] * 3, m)
    def card(s, base, up, side, w, h, cell, m, sway, phase, flutter=1.0):
        """a leaf card: bottom centre at base, extends along up; cell = (u0, v0) of a 0.5 x 0.5 atlas cell (Blender v up)"""
        u0, v0 = cell; e = 0.004
        p0 = base - side * (w / 2); p1 = base + side * (w / 2); p2 = p1 + up * h; p3 = p0 + up * h
        uv = [(u0 + e, v0 + e), (u0 + 0.5 - e, v0 + e), (u0 + 0.5 - e, v0 + 0.5 - e), (u0 + e, v0 + 0.5 - e)]
        cols = [(sway, flutter * 0.3, phase), (sway, flutter * 0.3, phase), (sway, flutter, phase), (sway, flutter, phase)]
        s.face([p0, p1, p2, p3], uv, cols, m)
    def finish(s, name, mats):
        me = bpy.data.meshes.new(name); s.bm.to_mesh(me); s.bm.free()
        o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
        for mn in s.mats: me.materials.append(mats[mn])
        for p in me.polygons: p.use_smooth = True
        return o

CELL = {"broad": (0.0, 0.5), "needle": (0.5, 0.5), "sprig": (0.0, 0.0), "grass": (0.5, 0.0)}   # Blender v-up
MATS = {}
def mats():
    global MATS
    MATS = {n: mat(n, c) for n, c in [("bark_oak", (0.2, 0.15, 0.1)), ("bark_pine", (0.22, 0.14, 0.1)), ("bark_dead", (0.32, 0.3, 0.28)), ("bark_birch", (0.6, 0.58, 0.52)),
                                      ("moss_bark", (0.15, 0.2, 0.08)), ("leaves", (0.15, 0.28, 0.08)), ("cactus", (0.18, 0.3, 0.14)), ("crystal", (0.4, 0.6, 0.9)),
                                      ("rock", (0.35, 0.34, 0.32)), ("crop", (0.3, 0.4, 0.15))]}

def bend(d, rnd, amt, g):
    v = d + Vector((rnd.gauss(0, amt), rnd.gauss(0, amt), rnd.gauss(0, amt))) + UP * g
    return v.normalized()

# ---------------- broadleaf trees ----------------
def broadleaf(name, P, seed):
    """P: height, trunk_r, split_h, spread, depth, leaves, kind ('oak' | 'big_oak' | 'dead' | 'birch'), roots, gnarl"""
    rnd = random.Random(seed); M = Mesh(); bark = P.get("bark", "bark_oak")
    tips = []
    def branch(start, d, L, r, depth, w0, phase):
        segs = max(3, int(L / 0.35)); pts = [start]; radii = [r]; cur = d
        for i in range(segs):
            cur = bend(cur, rnd, P["gnarl"] * (0.4 + depth * 0.2), 0.04 if depth < 2 else -0.02)
            pts.append(pts[-1] + cur * (L / segs)); radii.append(r * (1 - (i + 1) / segs * 0.62))
        w1 = min(1.0, w0 + 0.35 + 0.15 * depth)
        M.tube(pts, radii, bark, max(4, 10 - depth * 2), w0, w1, phase)
        if depth >= P["depth"] or r < 0.018:
            tips.append((pts[-1], cur, w1, phase)); return
        nkids = rnd.randint(2, 3) if depth else P.get("kids0", 3)
        for k in range(nkids):
            t = rnd.uniform(0.45, 0.95) if depth else rnd.uniform(0.75, 1.0)
            i = min(len(pts) - 1, int(t * segs)); base = pts[i]
            az = rnd.uniform(0, 2 * math.pi) if depth else (k / nkids) * 2 * math.pi + rnd.uniform(-0.4, 0.4)
            out = Vector((math.cos(az), math.sin(az), 0))
            nd = (cur * (1 - P["spread"]) + out * P["spread"] + UP * (0.35 if depth == 0 else 0.15)).normalized()
            branch(base, nd, L * rnd.uniform(0.62, 0.82) * P.get('limb', 1.0) ** (1 if depth == 0 else 0), radii[i] * rnd.uniform(0.55, 0.72), depth + 1, w0 + (w1 - w0) * t, rnd.random())
        if depth and rnd.random() < 0.6: tips.append((pts[-1], cur, w1, phase))
        # dead trees: snapped stubs
    trunk_len = P["split_h"]
    branch(Vector((0, 0, 0)), Vector((rnd.gauss(0, .05), rnd.gauss(0, .05), 1)).normalized(), trunk_len, P["trunk_r"], 0, 0.0, rnd.random())
    # roots flaring out at the base (more and bigger on ancient trees)
    for k in range(P.get("roots", 4)):
        az = k / P.get("roots", 4) * 2 * math.pi + rnd.uniform(-.3, .3); out = Vector((math.cos(az), math.sin(az), 0))
        L = P["trunk_r"] * rnd.uniform(2.0, 3.0) * (1.7 if P.get("ancient") else 1); pts = [Vector((0, 0, P["trunk_r"] * 1.3)) + out * P["trunk_r"] * 0.35]
        for i in range(5): pts.append(pts[-1] + (out * (L / 5)) + Vector((0, 0, -P["trunk_r"] * (0.38 if i < 2 else 0.22) - (0.02 if i > 2 else 0))))
        radii = [P["trunk_r"] * 0.6 * (1 - i / 5.5) for i in range(6)]
        M.tube(pts, radii, "moss_bark" if P.get("ancient") else bark, 6, 0, 0, 0)
    # leaf clusters at the twig tips
    if P["leaves"] > 0:
        for (p, d, w, ph) in tips:
            for c in range(int(P["leaves"] * rnd.uniform(0.7, 1.3))):
                up = (d * 0.4 + Vector((rnd.gauss(0, .6), rnd.gauss(0, .6), rnd.gauss(0.1, .5)))).normalized()
                side = up.cross(Vector((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0, 1)))).normalized()
                sz = P.get("card", 1.6) * rnd.uniform(0.75, 1.2)
                base = p + Vector((rnd.gauss(0, .25), rnd.gauss(0, .25), rnd.gauss(0, .2))) - up * sz * 0.15
                M.card(base, up, side, sz, sz, CELL[P.get("cell", "broad")], "leaves", min(1, w + 0.1), ph)
    o = M.finish(name, MATS)
    col = bpy.data.objects.new(name + "-colonly", cyl(P["trunk_r"] * 1.1, P["split_h"]))
    bpy.context.scene.collection.objects.link(col)
    return o

def cyl(r, h, n=8):
    me = bpy.data.meshes.new("col"); bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=n, radius1=r, radius2=r, depth=h, matrix=Matrix.Translation((0, 0, h / 2)))
    bm.to_mesh(me); bm.free(); return me

# ---------------- pine ----------------
def pine(name, P, seed):
    rnd = random.Random(seed); M = Mesh(); H = P["height"]; bark = P.get("bark", "bark_pine")
    pts = [Vector((0, 0, 0))]; segs = 12; radii = [P["trunk_r"]]
    for i in range(segs):
        pts.append(pts[-1] + bend(UP, rnd, 0.02, 0.3) * (H / segs)); radii.append(P["trunk_r"] * (1 - (i + 1) / segs * 0.92))
    M.tube(pts, radii, bark, 9, 0, 0.35, rnd.random())
    whorls = P.get("whorls", 11)
    for wi in range(whorls):
        t = 0.22 + 0.76 * wi / whorls; h = H * t; n = rnd.randint(4, 6); L = P["spread"] * (1 - t) ** 0.9 + 0.25
        for k in range(n):
            az = k / n * 2 * math.pi + wi * 0.7 + rnd.uniform(-.25, .25); out = Vector((math.cos(az), math.sin(az), 0))
            d = (out + UP * rnd.uniform(-0.15, 0.15)).normalized(); bp = [Vector((0, 0, h))]; br = []
            for i in range(4): d = bend(d, rnd, 0.05, -0.06); bp.append(bp[-1] + d * L / 4)
            r0 = max(0.02, P["trunk_r"] * 0.35 * (1 - t)); M.tube(bp, [r0 * (1 - i / 5) for i in range(5)], bark, 4, 0.3 * t, 0.6 + 0.4 * t, rnd.random(), cap=False)
            if P.get("dead"): continue
            ph = rnd.random()
            # needle sprays laid along the branch, turned three ways around it so the bough has volume
            seg_len = L / 4
            for i in range(0, 4, 2):
                for c in range(3):
                    rot = Quaternion(d, c * math.pi / 3 + rnd.uniform(-.2, .2))
                    side = rot @ (d.cross(UP).normalized()); up = (d + Vector((0, 0, -0.12))).normalized()
                    sz = max(seg_len * 2.3, P.get("card", 1.3) * 0.6) * rnd.uniform(0.85, 1.1)
                    M.card(bp[i] - up * 0.05, up, side, sz * 0.75, sz, CELL["needle"], "leaves", 0.4 + 0.6 * t * (i + 2) / 4, ph)
    if not P.get("dead"):   # the spire
        top = pts[-1]
        for c in range(3):
            az = c * 2.1; side = Vector((math.cos(az), math.sin(az), 0))
            M.card(top - UP * P.get("card", 1.3) * 0.8, UP, side, P.get("card", 1.3) * 0.7, P.get("card", 1.3) * 1.2, CELL["needle"], "leaves", 1, rnd.random())
    M.finish(name, MATS)
    col = bpy.data.objects.new(name + "-colonly", cyl(P["trunk_r"] * 1.1, H * 0.6)); bpy.context.scene.collection.objects.link(col)

# ---------------- bushes, grass, crops ----------------
def bush(name, size, seed, cell="sprig", stems=7):
    rnd = random.Random(seed); M = Mesh()
    for s in range(stems):
        d = bend(UP, rnd, 0.5, 0.2); pts = [Vector((rnd.gauss(0, .08), rnd.gauss(0, .08), 0))]
        for i in range(3): d = bend(d, rnd, 0.2, 0.05); pts.append(pts[-1] + d * size * 0.3)
        M.tube(pts, [0.025 * size, 0.018 * size, 0.012 * size, 0.006 * size], "bark_oak", 4, 0, 0.8, rnd.random())
        for i in range(1, 4):
            for c in range(3):
                up = bend(d, rnd, 0.7, 0.2); side = up.cross(Vector((rnd.gauss(0, 1), rnd.gauss(0, 1), 0.01))).normalized()
                sz = size * rnd.uniform(0.45, 0.7); M.card(pts[i] - up * sz * 0.3, up, side, sz, sz, CELL[cell], "leaves", 0.4 + 0.2 * i, rnd.random())
    M.finish(name, MATS)

def grass(name, size, seed, n=7, cell="grass", m="leaves"):
    rnd = random.Random(seed); M = Mesh()
    for k in range(n):
        az = k / n * math.pi + rnd.uniform(-.2, .2); side = Vector((math.cos(az), math.sin(az), 0))
        up = bend(UP, rnd, 0.12, 0.5); sz = size * rnd.uniform(0.7, 1.15)
        M.card(Vector((rnd.gauss(0, size * .12), rnd.gauss(0, size * .12), 0)), up, side, sz, sz, CELL[cell], m, 1, rnd.random())
    M.finish(name, MATS)

# ---------------- cactus, crystal, rock, log ----------------
def cactus(name, seed, arms=2, H=2.6):
    rnd = random.Random(seed); M = Mesh()
    def ribbed(pts, r):
        M.tube(pts, [r * (1 - 0.15 * i / len(pts)) for i in range(len(pts))], "cactus", 14, 0, 0.15, 0, vscale=0.6)
    trunk = [Vector((0, 0, H * i / 8)) for i in range(9)]; ribbed(trunk, 0.22)
    for a in range(arms):
        az = a * math.pi + rnd.uniform(-.4, .4); out = Vector((math.cos(az), math.sin(az), 0)); h0 = H * rnd.uniform(0.35, 0.6)
        pts = [Vector((0, 0, h0))]
        for i in range(3): pts.append(pts[-1] + out * 0.2)
        for i in range(5): pts.append(pts[-1] + UP * H * 0.11)
        ribbed(pts, 0.13)
    M.finish(name, MATS)
    col = bpy.data.objects.new(name + "-colonly", cyl(0.25, H)); bpy.context.scene.collection.objects.link(col)

def crystal(name, seed, n=7, H=1.4):
    rnd = random.Random(seed); bm = bmesh.new(); col_l = bm.loops.layers.color.new("Color"); uv = bm.loops.layers.uv.new("UVMap")
    for k in range(n):
        d = bend(UP, rnd, 0.45, 0.6) if k else UP; r = rnd.uniform(0.08, 0.16) * (1.5 if k == 0 else 1); h = H * rnd.uniform(0.4, 1.0) * (1.2 if k == 0 else 1)
        base = Vector((rnd.gauss(0, .12), rnd.gauss(0, .12), 0)) if k else Vector((0, 0, 0))
        q = UP.rotation_difference(d)
        ring = [base + q @ Vector((math.cos(a * math.pi / 3) * r, math.sin(a * math.pi / 3) * r, 0)) for a in range(6)]
        mid = [p + d * h * 0.8 for p in ring]; tip = base + d * h
        vs = [[bm.verts.new(p) for p in ring], [bm.verts.new(p) for p in mid]]; vt = bm.verts.new(tip)
        for a in range(6):
            b = (a + 1) % 6
            for f in (bm.faces.new([vs[0][a], vs[0][b], vs[1][b], vs[1][a]]), bm.faces.new([vs[1][a], vs[1][b], vt])):
                for l in f.loops: l[col_l] = (0, 0, 0, 1); l[uv].uv = (l.vert.co.x + l.vert.co.y, l.vert.co.z)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); me.materials.append(MATS["crystal"])

def rock(name, seed, size=1.0, flat=0.6, detail=3):
    rnd = random.Random(seed); bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=detail, radius=size)
    for v in bm.verts:
        n = v.co.normalized(); k = 1 + 0.18 * math.sin(n.x * 3.1 + seed) * math.cos(n.y * 2.7) + 0.1 * math.sin(n.z * 5 + seed * 2) + rnd.uniform(-0.03, 0.03)
        v.co = Vector((v.co.x * k, v.co.y * k * rnd.uniform(0.98, 1.02), v.co.z * k * flat))
        if v.co.z < -size * flat * 0.35: v.co.z = -size * flat * 0.35 + (v.co.z + size * flat * 0.35) * 0.2
    for v in bm.verts: v.co.z += size * flat * 0.3
    uvl = bm.loops.layers.uv.new("UVMap"); cl = bm.loops.layers.color.new("Color")
    for f in bm.faces:
        for l in f.loops: l[uvl].uv = (l.vert.co.x * 0.5 + l.vert.co.y * 0.3, l.vert.co.z * 0.5 + l.vert.co.y * 0.2); l[cl] = (0, 0, 0, 1)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); me.materials.append(MATS["rock"])
    for p in me.polygons: p.use_smooth = True
    return o

def log(name, seed, L=3.0, r=0.28, mossy=True):
    rnd = random.Random(seed); M = Mesh(); pts = []
    for i in range(9): pts.append(Vector((L * (i / 8 - 0.5), rnd.gauss(0, .03), r * 0.9 + rnd.gauss(0, .02))))
    M.tube(pts, [r * (1 - 0.15 * i / 8) for i in range(9)], "moss_bark" if mossy else "bark_dead", 10, 0, 0, 0, vscale=1.0)
    for k in range(3):   # snapped branch stubs
        p = pts[rnd.randint(2, 6)]; d = Vector((rnd.gauss(0, .3), rnd.choice([-1, 1]), rnd.uniform(0.2, 1))).normalized()
        M.tube([p, p + d * 0.5], [r * 0.35, r * 0.2], "bark_dead", 5, 0, 0, 0)
    M.finish(name, MATS)

def crop(name, stage, kind, seed):
    rnd = random.Random(seed); M = Mesh(); h = [0.25, 0.6, 1.0][stage] * (1.4 if kind == "reeds" else 1.0)
    if kind == "sapling":
        broadleaf(name, dict(height=h * 1.5, trunk_r=0.02 + 0.03 * stage, split_h=h * 0.9, spread=0.5, depth=1 + stage, leaves=2, gnarl=0.1, roots=0, card=0.45 + 0.2 * stage, cell="sprig"), seed); return
    for k in range(5 + stage * 4):
        az = rnd.uniform(0, math.pi); side = Vector((math.cos(az), math.sin(az), 0)); sz = h * rnd.uniform(0.8, 1.1)
        M.card(Vector((rnd.gauss(0, .1), rnd.gauss(0, .1), 0)), bend(UP, rnd, 0.1, 0.5), side, sz * 0.6, sz, CELL["grass"], "crop", 1, rnd.random())
    M.finish(name, MATS)

# ---------------- the catalogue ----------------
def OAK(h, r, split, depth, leaves, **k):
    d = dict(height=h, trunk_r=r, split_h=split, spread=0.55, depth=depth, leaves=leaves, gnarl=0.12); d.update(k); return d
CAT = {
 # oak: growth stages and conditions
 "oak_sapling":   lambda: broadleaf("oak_sapling", OAK(1.6, 0.04, 1.1, 2, 3, card=0.7, roots=0, limb=1.3), 11),
 "oak_young":     lambda: broadleaf("oak_young", OAK(4, 0.13, 2.4, 3, 4, card=1.4, roots=3, limb=1.15), 12),
 "oak_mature":    lambda: broadleaf("oak_mature", OAK(7, 0.3, 3.4, 4, 5, card=2.0, roots=5, limb=1.25), 13),
 "oak_ancient":   lambda: broadleaf("oak_ancient", OAK(9, 0.6, 3.6, 4, 6, card=2.3, roots=7, ancient=True, gnarl=0.2, limb=1.35), 14),
 "oak_diseased":  lambda: broadleaf("oak_diseased", OAK(6.5, 0.28, 3.2, 4, 2, card=1.7, roots=4, gnarl=0.18, limb=1.2), 15),
 "oak_dead":      lambda: broadleaf("oak_dead", OAK(6.5, 0.28, 3.2, 4, 0, roots=4, gnarl=0.22, bark="bark_dead", limb=1.2), 16),
 # big oak: spreading crown that splits low
 "big_oak_young":   lambda: broadleaf("big_oak_young", dict(height=6, trunk_r=0.32, split_h=2.4, spread=0.7, depth=3, leaves=4, gnarl=0.14, card=1.7, roots=4, kids0=4, limb=1.4), 21),
 "big_oak_mature":  lambda: broadleaf("big_oak_mature", dict(height=9, trunk_r=0.55, split_h=3.0, spread=0.7, depth=4, leaves=5, gnarl=0.15, card=2.2, roots=5, kids0=4, limb=1.6), 22),
 "big_oak_ancient": lambda: broadleaf("big_oak_ancient", dict(height=11, trunk_r=0.9, split_h=3.2, spread=0.75, depth=4, leaves=6, gnarl=0.22, card=2.5, roots=8, kids0=5, ancient=True, limb=1.8), 23),
 # pine
 "pine_sapling":  lambda: pine("pine_sapling", dict(height=1.5, trunk_r=0.03, spread=0.5, card=0.5, whorls=5), 31),
 "pine_young":    lambda: pine("pine_young", dict(height=5, trunk_r=0.1, spread=1.4, card=0.9, whorls=8), 32),
 "pine_mature":   lambda: pine("pine_mature", dict(height=11, trunk_r=0.26, spread=2.8, card=1.3, whorls=16), 33),
 "pine_ancient":  lambda: pine("pine_ancient", dict(height=16, trunk_r=0.45, spread=3.6, card=1.6, whorls=20), 34),
 "pine_dead":     lambda: pine("pine_dead", dict(height=10, trunk_r=0.24, spread=2.2, whorls=9, dead=True, bark="bark_dead"), 35),
 # the old game's dead tree, and pale trees for the Celestial Heights and Dreaming Lands
 "dead_tree":     lambda: broadleaf("dead_tree", OAK(5, 0.24, 2.8, 3, 0, roots=3, gnarl=0.3, bark="bark_dead", limb=1.4), 41),
 "pale_tree":     lambda: broadleaf("pale_tree", dict(height=7, trunk_r=0.2, split_h=2.8, spread=0.45, depth=4, leaves=4, gnarl=0.08, card=1.4, roots=3, bark="bark_birch"), 42),
 # bushes, grass, crops
 "bush_small":    lambda: bush("bush_small", 0.8, 51), "bush_large": lambda: bush("bush_large", 1.4, 52, stems=11), "bush_broad": lambda: bush("bush_broad", 1.2, 53, cell="broad", stems=8),
 "grass_tuft_a":  lambda: grass("grass_tuft_a", 0.55, 61), "grass_tuft_b": lambda: grass("grass_tuft_b", 0.8, 62, n=9), "grass_tall": lambda: grass("grass_tall", 1.2, 63, n=11),
 **{f"{k}_stage{s + 1}": (lambda k=k, s=s: crop(f"{k}_stage{s + 1}", s, k, 70 + s)) for k in ("flax", "reeds", "sapling") for s in range(3)},
 # desert and crystal
 "cactus_a": lambda: cactus("cactus_a", 81, 2, 2.6), "cactus_b": lambda: cactus("cactus_b", 82, 3, 3.4), "cactus_small": lambda: cactus("cactus_small", 83, 0, 1.2),
 "crystal_cluster_a": lambda: crystal("crystal_cluster_a", 91), "crystal_cluster_b": lambda: crystal("crystal_cluster_b", 92, 11, 2.2), "crystal_small": lambda: crystal("crystal_small", 93, 4, 0.6),
 # rocks and logs
 "boulder_a": lambda: rock("boulder_a", 101, 1.4, 0.7, 4), "boulder_b": lambda: rock("boulder_b", 102, 2.2, 0.55, 4), "rock_a": lambda: rock("rock_a", 103, 0.5, 0.6, 3),
 "rock_b": lambda: rock("rock_b", 104, 0.35, 0.5, 3), "pebbles": lambda: [rock(f"pebble_{i}", 110 + i, 0.08 + 0.04 * (i % 3), 0.5, 2).location.__setitem__(slice(0, 2), (math.cos(i * 2.4) * 0.3 * (i % 4), math.sin(i * 2.4) * 0.3 * (i % 4))) for i in range(9)],
 "log_mossy": lambda: log("log_mossy", 121), "log_dead": lambda: log("log_dead", 122, 2.4, 0.22, False), "stump": lambda: log("stump", 123, 0.6, 0.35),
}

def export(name):
    for o in bpy.context.scene.objects: o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=f"{OUT}/{name}.glb", export_format="GLB", export_vertex_color="ACTIVE", export_yup=True, export_apply=True, export_materials="EXPORT")

if __name__ == "__main__":
    A = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for nm in (A or list(CAT)):
        reset(); mats()
        if nm == "stump":
            log("stump", 123, 0.6, 0.35)
            bpy.data.objects["stump"].rotation_euler = (0, math.pi / 2, 0); bpy.data.objects["stump"].location = (0, 0, 0.3)
        else: CAT[nm]()
        export(nm); tri = sum(len(o.data.polygons) for o in bpy.context.scene.objects if o.type == "MESH" and not o.name.endswith("-colonly"))
        print("done", nm, tri, "faces", flush=True)
