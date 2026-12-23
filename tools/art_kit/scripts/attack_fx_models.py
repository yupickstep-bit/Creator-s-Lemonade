# What the monsters' attacks are made of (owner, 23 Dec 2026: "fix some of the npc enemy effects when they attack, it is
# ugly and doesnt match"): what they throw, and what bursts out of the ground. Our own low-poly models, no textures: slots
# are named for what they are made of (stone, ice, ember, iron, brass, silk, slime, bone, glow) and dressed in the game.
# Every corner carries its own shade (COLOR_0, grey, 1 in the open .. 0.35 in creases and underneath) for the game to
# multiply in; in "ember" it runs the other way (1 deep in the crack, dark at its lip), and "glow" is always 1.
# The game's frame, metres, +Y up. What flies has its tip along +Y (the skull looks along +Y, crown to +Z, so
# MonsterGear.fly holds it upright) and is centred on the origin; what stands has the ground at y = 0 and 0.3 m below it.
# Uses home_props.py's builder. A sheet draws the written files, read back in.
#   blender -b --python tools/art_kit/scripts/attack_fx_models.py -- <out dir> [sheet.png] [only,these]
import os, json, struct
import bmesh, openvdb
import numpy as np
from mathutils.bvhtree import BVHTree
SRC = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "home_props.py")).read()
exec(compile(SRC[:SRC.index("\nKIT = [")], "home_props.py", "exec"), globals())
exec(compile(SRC[SRC.index("\ndef export("):SRC.index("\ndef sheet(")], "home_props.py", "exec"), globals())
SLOTS.update(stone=(0.40, 0.38, 0.36), ice=(0.42, 0.68, 0.86), iron=(0.20, 0.20, 0.22), brass=(0.62, 0.42, 0.16), silk=(0.80, 0.79, 0.74),
             slime=(0.22, 0.50, 0.12), bone=(0.72, 0.66, 0.52), ember=(1.0, 0.30, 0.05), glow=(0.45, 1.0, 0.65))
TAU = math.tau
FOOT = 0.3   # how far what stands runs into the ground


# ------------------------------------------------------------------ shapes

def solid(P):
    """the tightest solid round the points P, its flat faces whole"""
    bm = bmesh.new()
    for p in P: bm.verts.new(p)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=0.0015)
    bmesh.ops.convex_hull(bm, input=bm.verts[:])
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(3), verts=bm.verts[:], edges=bm.edges[:])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def chip(P, at, out):
    """break a solid (its corners P) along a plane through `at`: all that lies the way `out` points is gone"""
    at, out = Vector(at), Vector(out).normalized(); D = [(p - at).dot(out) for p in P]
    bm = solid([p for p, d in zip(P, D) if d <= 0] + [p.lerp(q, d / (d - e)) for p, d in zip(P, D) if d < 0 for q, e in zip(P, D) if e > 0])
    Q = [v.co.copy() for v in bm.verts]; bm.free()
    return Q


def baked(o):
    """an object's mesh with its modifiers worked in; the object is gone after"""
    me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); bpy.data.objects.remove(o)
    return me


def lump(m, P, slot, col=None, bites=(), warp=None):
    """the solid with corners P; bites: blocks knocked out of it, each (middle, half-size, turn); warp bends the finished thing"""
    bm = solid(P); me = bpy.data.meshes.new("lump"); bm.to_mesh(me); bm.free()
    if bites:
        o = bpy.data.objects.new("lump", me); bpy.context.scene.collection.objects.link(o); cut = []
        for c, s, r in bites:
            bpy.ops.mesh.primitive_cube_add(size=2.0, location=c, rotation=r); k = bpy.context.active_object; k.scale = s; cut.append(k)
            b = o.modifiers.new("bite", "BOOLEAN"); b.operation = "DIFFERENCE"; b.solver = "EXACT"; b.object = k
        bpy.context.view_layer.update(); me = baked(o)
        for k in cut: bpy.data.objects.remove(k)
    if warp:
        bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.triangulate(bm, faces=bm.faces[:]); bm.to_mesh(me); bm.free()
    m.add([warp(v.co) if warp else v.co for v in me.vertices], [tuple(p.vertices) for p in me.polygons], slot, col)


def crystal(R, y0, y1, r, foot=0.55, shoulder=0.68, n=6):
    """the corners of a six-sided crystal from y0 to its point at y1: its sides uneven, its point off the middle"""
    L = y1 - y0; a0 = R.uniform(0, TAU); A = [a0 + (i + R.uniform(-0.22, 0.22)) * TAU / n for i in range(n)]
    P = [Vector((math.cos(a) * r * foot, y0, math.sin(a) * r * foot)) for a in A]
    P += [Vector((math.cos(a) * r, y0 + L * (shoulder + R.uniform(-0.13, 0.1)), math.sin(a) * r)) for a in A]
    t = R.uniform(0, TAU)
    return P + [Vector((math.cos(t) * r * 0.35, y1, math.sin(t) * r * 0.35))]


def sweep(m, pts, rad, slot, n=6, col=None, a0=0.0, snap=0.0, cap=True):
    """a tube along pts. rad: at each point its half-width, or (across, through); 0 = it comes to a point there.
    snap: its far end is broken off in splinters this long, hollow inside. cap: closed where it starts"""
    P = [Vector(p) for p in pts]; N = len(P); V = []; F = []; rings = []
    up = Vector((0.31, 0.2, 0.93))
    for i, p in enumerate(P):
        t = (P[min(i + 1, N - 1)] - P[max(i - 1, 0)]).normalized(); u = (up - t * up.dot(t)).normalized(); up = u; w = u.cross(t)
        a, b = rad[i] if isinstance(rad[i], tuple) else (rad[i], rad[i]); k = 1 if a == 0 else n
        jag = [m.r.uniform(-0.3, 1.0) * snap if snap and i == N - 1 else 0.0 for j in range(k)]
        rings.append([len(V) + j for j in range(k)])
        V += [p + (w * (math.cos(a0 + j * TAU / n) * a) + u * (math.sin(a0 + j * TAU / n) * b) if k > 1 else Vector()) + t * jag[j] for j in range(k)]
        last = t
    for A, B in zip(rings, rings[1:]):
        for j in range(n):
            q = [A[j % len(A)], A[(j + 1) % len(A)], B[(j + 1) % len(B)], B[j % len(B)]]; F.append(tuple(dict.fromkeys(q)))
    if len(rings[0]) > 1 and cap: F.append(tuple(reversed(rings[0])))
    if len(rings[-1]) > 1:
        if snap: V.append(P[-1] - last * snap * 0.9); F += [(rings[-1][j], rings[-1][(j + 1) % n], len(V) - 1) for j in range(n)]
        else: F.append(tuple(rings[-1]))
    m.add(V, F, slot, col)


def longbone(m, a, b, r, bow=0.0, snap=0.0, n=6, k=1.0, segs=3):
    """a limb bone from its knuckle at a to b: two round lobes with a groove between them; the far end snapped, or a knuckle too"""
    a, b = Vector(a), Vector(b); d = b - a; L = d.length; x0 = m.xf
    m.xf = x0 @ Matrix.Translation(a) @ Vector((0, 1, 0)).rotation_difference(d.normalized()).to_matrix().to_4x4()
    f = lambda y: math.sin(min(1.0, max(0.0, y / L)) * math.pi) * bow
    ends = [(0, 1)] + ([] if snap else [(L, -1)]); C = [(math.cos(j * TAU / n), math.sin(j * TAU / n)) for j in range(n)]
    lo = 2.6 * r * k; hi = L if snap else L - lo
    body = [(lo + (hi - lo) * i / segs, r * (1.12 if i in (0, segs) else 0.95), r * 0.95) for i in range(segs + 1)]
    V = []; F = []
    def ring(y, rx, rz, jag=0.0): V.extend(Vector((f(y) + c * rx, y + (m.r.uniform(-0.25, 1.0) * jag if jag else 0.0), s * rz)) for c, s in C); return list(range(len(V) - n, len(V)))
    def join(A, B, sg): F.extend((A[j], A[(j + 1) % n], B[(j + 1) % n], B[j])[::sg] for j in range(n))
    R_ = [ring(*q, jag=snap if snap and i == segs else 0.0) for i, q in enumerate(body)]
    for A, B in zip(R_, R_[1:]): join(A, B, -1)
    for y, s in ends:
        A = R_[0] if s > 0 else R_[-1]; B = ring(y + s * 0.95 * r * k, 2.15 * r * k, 1.35 * r * k); join(B, A, -s)
        i = len(V); q = n // 2   # the lobes' crowns, and the groove between
        V += [Vector((1.25 * r * k, y, 0)), Vector((-1.25 * r * k, y, 0)), Vector((0, y + s * 0.6 * r * k, 0))]
        for j in range(n):
            c = (C[j][0] + C[(j + 1) % n][0]) / 2; t = i if c > 0.3 else (i + 1 if c < -0.3 else i + 2)
            F.append((B[j], B[(j + 1) % n], t)[::s])
        for t, sg in ((i, 1), (i + 1, -1)):
            E = [j for j in range(n) if C[j][0] * sg > 0.3]; e0 = min(E, key=lambda j: C[j][1]); e1 = max(E, key=lambda j: C[j][1])
            F += [(V_ if s * sg > 0 else V_[::-1]) for V_ in ((B[e1], i + 2, t), (i + 2, B[e0], t))]
    if snap:
        V.append(Vector((f(L), L - 1.6 * r, 0))); F.extend((R_[-1][(j + 1) % n], R_[-1][j], len(V) - 1) for j in range(n))
    m.add(V, F, "bone"); m.xf = x0


# ------------------------------------------------------------------ the shade in the corners

def shade(o, sharp=20.0, ground=False, reach=0.6, rise=None, vary=0.2):
    """hard edges past `sharp` degrees, and how open to the air every corner is, looked for with rays over the model itself.
    rise (y0, y1, k): darker (k) toward y0, for things clear at the tip. vary: how far flat facets differ among themselves"""
    me = o.data; me.set_sharp_from_angle(angle=math.radians(sharp)); me.update()
    X = [v.co for v in me.vertices]; size = max(max(p[i] for p in X) - min(p[i] for p in X) for i in range(3)); far = size * reach
    T = BVHTree.FromPolygons(X, [p.vertices for p in me.polygons]); ca = me.color_attributes["Col"]
    H = []   # rays over half a ball, thicker toward the middle
    for i in range(56): z = math.sqrt((i + 0.5) / 56); r = math.sqrt(1 - z * z); H.append(Vector((math.cos(i * 2.39996) * r, math.sin(i * 2.39996) * r, z)))
    got = {}; key = {}
    for p in me.polygons:
        for li in p.loop_indices:
            vi = me.loops[li].vertex_index; n = me.corner_normals[li].vector.normalized(); at = X[vi].lerp(p.center, 0.14) + p.normal * size * 0.004
            q = Vector((0, 0, 1)).rotation_difference(n); hid = 0.0
            for h in H:
                d = q @ h; hit = T.ray_cast(at, d, far)[3]
                if hit is None and ground and d.z < -0.02 and at.z > 0: hit = min(far, at.z / -d.z) * 1.4
                if hit is not None: hid += 1 - min(1.0, hit / far) ** 1.5
            k = 1 - hid / len(H)
            if ground: k *= min(1.0, 0.42 + 0.58 * max(0.0, at.z / size) / 0.16)                    # dark where it leaves the ground
            key[li] = kk = (vi, round(n.x, 1), round(n.y, 1), round(n.z, 1)); got.setdefault(kk, []).append(k)
    A = sorted(sum(v) / len(v) for v in got.values()); lo = max(0.25, min(0.6, A[len(A) // 12])); hi = max(lo + 0.3, A[len(A) * 7 // 10])   # each model uses the whole range
    for p in me.polygons:
        s = me.materials[p.material_index].name
        for li in p.loop_indices:
            v, *n = key[li]; k = min(1.0, max(0.0, (sum(got[key[li]]) / len(got[key[li]]) - lo) / (hi - lo))); t = ca.data[li].color[0] or 1.0; z = X[v].z
            if sharp < 30: k *= 1 - vary * (math.sin(n[0] * 12.99 + n[1] * 78.23 + n[2] * 37.72) * 43758.5 % 1)
            k *= 1 - 0.34 * max(0.0, -n[2])                                                        # underneath
            if rise: k *= rise[2] + (1 - rise[2]) * min(1.0, max(0.0, (z - rise[0]) / (rise[1] - rise[0])))
            c = 1.0 if s == "glow" else (t if s == "ember" else max(0.35, min(1.0, 0.35 + 0.65 * k * t)))
            ca.data[li].color = (c, c, c, 1.0)


def fit(o, length=None, axis=2):
    """what flies: `length` long along Blender's axis (2 = the game's +Y) and centred on the origin"""
    X = [v.co for v in o.data.vertices]; lo = Vector([min(p[i] for p in X) for i in range(3)]); hi = Vector([max(p[i] for p in X) for i in range(3)])
    k = length / (hi - lo)[axis] if length else 1.0
    o.data.transform(Matrix.Scale(k, 4) @ Matrix.Translation(-(lo + hi) / 2)); return o


def plant(o, top=1.0):
    """what stands: `top` tall over the ground, level FOOT under it"""
    k = top / max(v.co.z for v in o.data.vertices)
    for v in o.data.vertices: v.co *= k; v.co.z = max(v.co.z, -FOOT)
    return o


# ------------------------------------------------------------------ ice and stone

def ice_shard():
    m = M(5); R = m.r
    bend = lambda p: Vector((p.x + 0.55 * p.y * p.y, p.y, p.z - 0.2 * p.y * p.y))
    A = [i * TAU / 6 + R.uniform(-0.25, 0.25) for i in range(6)]
    P = [Vector((math.cos(a) * r * R.uniform(0.85, 1.12), y + R.uniform(-j, j), math.sin(a) * r * R.uniform(0.85, 1.12))) for y, r, j in ((-0.26, 0.022, 0.012), (-0.09, 0.052, 0.03), (0.08, 0.044, 0.035)) for a in A]
    P = chip(P + [Vector((0.004, 0.275, 0.003))], (0, -0.24, 0), (0.7, -1, 0.3))
    lump(m, P, "ice", (1, 1, 1), [((0.05, 0.02, 0.012), (0.018, 0.024, 0.03), (0.3, 0.5, 0.7)), ((-0.042, 0.1, 0.004), (0.014, 0.02, 0.03), (0.4, 0.2, 0.8))], bend)
    for at, rot, L, r in (((0.03, -0.18, 0.018), (0.12, 0.6, -0.26), 0.25, 0.028), ((-0.03, -0.2, 0.012), (0.2, -0.4, 0.33), 0.19, 0.025), ((0.004, -0.17, -0.032), (-0.3, 0.2, 0.05), 0.15, 0.022)):
        m.at(at, rot); lump(m, crystal(R, -0.05, L, r, 0.6, 0.6, 5), "ice", (R.uniform(0.86, 1),) * 3)
    o = fit(m.at().obj("ice_shard"), 0.55); shade(o, 12, rise=(-0.27, 0.12, 0.6)); return [o]


def slab(m, R, r, t, n):
    """a broken piece of floor, lying flat: flat on top, its edges snapped off rough"""
    A = [(i + R.uniform(-0.3, 0.3)) * TAU / n for i in range(n)]
    P = [Vector((math.cos(a) * r * k, y, math.sin(a) * r * k * 0.8)) for a in A for k in (R.uniform(0.75, 1.1),) for y, k in ((t / 2, k), (-t / 2, k * R.uniform(0.75, 1.0)))]
    lump(m, P, "stone", (R.uniform(0.8, 1.0),) * 3)


def broken(R, w, h, t):
    """a blade of bedrock on end, w wide and t thick, snapped off aslant at h: its corners, and which side the steep break is"""
    P = [Vector((sx * w / 2 * R.uniform(0.9, 1.1), y, sz * t / 2 * R.uniform(0.8, 1.1))) for sx in (-1, 1) for y in (-0.36, h) for sz in (-1, 1)]
    s = R.choice((-1, 1)); x = s * w * R.uniform(0.0, 0.22)
    P = chip(P, (x, h, t * 0.2), (s, R.uniform(0.22, 0.4), R.uniform(-0.3, 0.5)))      # the steep side of the break
    P = chip(P, (x, h, t * 0.2), (-s, R.uniform(0.5, 0.8), R.uniform(-0.2, 0.7)))      # and the long one
    P = chip(P, (0, h * 0.8, -t * 0.12), (R.uniform(-0.4, 0.4), 0.4, -1))              # the back leans off to the edge
    for sx, sz in R.sample([(-1, -1), (-1, 1), (1, -1), (1, 1)], 2 if h > 0.6 else 1):   # corners split off down its length
        P = chip(P, (sx * w * 0.36, h * R.uniform(0.1, 0.4), sz * t * 0.32), (sx, R.uniform(-0.12, 0.3), sz * R.uniform(0.8, 1.6)))
    return P, s


def bed(m, R, w, h, t, z, s, g):
    """a thinner layer of the same rock against a blade's face (at z), its top broken off in steps"""
    j = lambda k: R.uniform(1 - k, 1 + k)
    O = [(0.5, -0.34), (0.45, 0.42 * j(0.12)), (0.26, 0.48 * j(0.1)), (0.23, 0.74 * j(0.08)), (0.03, 1.0), (-0.1, 0.64 * j(0.08)), (-0.34, 0.52 * j(0.1)), (-0.48, -0.34)]
    V = [Vector((s * x * w, y * h if y > 0 else y, z - t / 2)) for x, y in O] + [Vector((s * x * w * 0.93 + 0.006 * R.uniform(-1, 1), y * h - 0.02 * j(0.6) if y > 0 else y, z + t / 2)) for x, y in O]
    n = len(O); F = [tuple(range(n - 1, -1, -1)), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    m.add(V, F if s > 0 else [f[::-1] for f in F], "stone", (g,) * 3)


def spike_stone():
    m = M(21); R = m.r
    #    way round, out, lean, wide, high, thick, which face its second layer is on
    for i, (a, d, l, w, h, t, q) in enumerate(((0.5, 0.02, 0.09, 0.25, 1.0, 0.15, 1), (2.45, 0.09, 0.34, 0.25, 0.82, 0.12, -1), (4.35, 0.10, 0.42, 0.23, 0.70, 0.12, 1), (5.6, 0.13, 0.66, 0.2, 0.54, 0.1, 0), (1.35, 0.14, 0.72, 0.18, 0.46, 0.09, 0), (3.4, 0.14, 0.86, 0.16, 0.36, 0.08, 0))):
        m.at((math.sin(a) * d, 0, math.cos(a) * d), (l, a, R.uniform(-0.12, 0.12))); g = R.uniform(0.86, 1.0); P, s = broken(R, w, h, t)
        step = [((-s * w * 0.46, h * R.uniform(0.5, 0.6), 0), (w * 0.2, h * 0.075, t), (0, 0, s * R.uniform(0.05, 0.2)))]   # a step where a block dropped out of it
        lump(m, P, "stone", (g,) * 3, step if i < 2 else ())
        if q: bed(m, R, w * 1.08, h * R.uniform(0.66, 0.76), t * 0.55, q * t * 0.62, s * R.choice((-1, 1)), g * 0.85)
    for i in range(5):   # the floor it came through, lifted and tipped outward
        a = i * TAU / 5 + 0.25 + R.uniform(-0.2, 0.2); d = R.uniform(0.33, 0.41); r = R.uniform(0.12, 0.165)
        m.at((math.sin(a) * d, R.uniform(0.02, 0.05), math.cos(a) * d), (R.uniform(0.3, 0.75), a + R.uniform(-0.3, 0.3), R.uniform(-0.25, 0.25))); slab(m, R, r, 0.06, 5)
    o = plant(m.at().obj("spike_stone")); shade(o, 12, True, 0.3); return [o]


def spike_ice():
    m = M(33); R = m.r
    for i, (a, d, l, r, h) in enumerate(((0.3, 0.02, 0.07, 0.115, 1.0), (2.2, 0.10, 0.30, 0.095, 0.78), (4.2, 0.11, 0.36, 0.085, 0.68), (5.5, 0.14, 0.60, 0.075, 0.55), (1.2, 0.15, 0.66, 0.07, 0.47), (3.2, 0.15, 0.82, 0.06, 0.40), (6.1, 0.2, 0.95, 0.045, 0.3))):
        m.at((math.sin(a) * d, 0, math.cos(a) * d), (l, a, R.uniform(-0.15, 0.15)))
        P = crystal(R, -0.34, h, r, 0.8, 0.74); s = R.choice((-1, 1))
        P = chip(P, (s * r * 0.45, h * 0.8, 0), (s, R.uniform(0.3, 0.5), R.uniform(-0.7, 0.7)))                    # a face sheared off its shoulder
        if i < 4: P = chip(P, (0, h * R.uniform(0.25, 0.4), -s * r * 0.8), (R.uniform(-0.5, 0.5), -0.12, -s))       # and a long flake off its side
        if i in (1, 4): P = chip(P, (0, h * 0.93, 0), (0.5, 1, 0.3))                                                # two have lost their points
        lump(m, P, "ice", (R.uniform(0.86, 1.0),) * 3, [((-s * r * 0.92, h * 0.5, 0), (r * 0.26, r * 0.42, r), (0.2, 0.4, 0.7))] if i < 3 else ())
    for i in range(5):   # splinters round the foot
        a = i * TAU / 5 + R.uniform(-0.3, 0.3); d = R.uniform(0.26, 0.4); m.at((math.sin(a) * d, -0.03, math.cos(a) * d), (R.uniform(0.4, 1.0), a, 0))
        lump(m, crystal(R, -0.02, R.uniform(0.15, 0.24), R.uniform(0.03, 0.045), 0.9, 0.45, 3), "ice", (0.9,) * 3)
    o = plant(m.at().obj("spike_ice")); shade(o, 12, True, 0.3, (0.0, 0.7, 0.68)); return [o]


def meteor():
    m = M(9); R = m.r; N = 15
    U = lambda: Vector((R.gauss(0, 1), R.gauss(0, 1), R.gauss(0, 1))).normalized()
    flats = [(U(), R.uniform(0.39, 0.47)) for i in range(14)]   # a boulder is a ball with its sides knocked flat
    def rock(d): return min([0.52] + [k / d.dot(n) for n, k in flats if d.dot(n) > 0.1]) * (1 + 0.07 * noise.noise(d * 2.7))
    S = [Vector((math.cos(i * 2.39996) * math.sqrt(1 - z * z), z, math.sin(i * 2.39996) * math.sqrt(1 - z * z))) for i in range(N) for z in (1 - (i + 0.5) * 2 / N,)]
    S = [(s + U() * 0.24).normalized() for s in S]
    bm = bmesh.new()   # the cracks run where two pieces' middles are equally far off
    for i, s in enumerate(S): bm.verts.new(s)
    bm.verts.index_update(); bmesh.ops.convex_hull(bm, input=bm.verts[:]); bm.faces.index_update()
    J = [(lambda n, c: n if n.dot(c) > 0 else -n)(f.normal.normalized(), f.calc_center_median()) for f in bm.faces]
    gap = [R.choice((0.0, 0.0, 0.022, 0.034, 0.05, 0.062)) for j in J]; mid = {}
    pits = set(R.sample(range(N), 5))
    for v in bm.verts:
        s = S[v.index]; e = s.orthogonal().normalized(); w = s.cross(e)
        ring = sorted((f.index for f in v.link_faces), key=lambda j: math.atan2(J[j].dot(w), J[j].dot(e)))
        F = []; q = len(ring); lift = R.uniform(-0.03, 0.05)
        def point(d, g):
            """a spot on the crack's line: its lip on this piece's side, and its bottom"""
            to = (s - d * s.dot(d)).normalized(); r = (d + to * g / 0.5).normalized()
            return r * (rock(r) + lift * min(1.0, g / 0.04)), d * (rock(d) - min(0.2, 0.05 + 2.4 * g) * (g > 0)), g
        O = []
        for a, b in zip(ring, ring[1:] + ring[:1]):
            k = (min(a, b), max(a, b))
            if k not in mid: mid[k] = ((J[a] + J[b] + U() * 0.16 * (J[a] - J[b]).length).normalized(), (gap[a] + gap[b]) / 2 * R.uniform(0.6, 1.1))
            O += [point(J[a], gap[a]), point(*mid[k])]
        V = [p for p, _, _ in O]; n = len(V)
        V += [(lambda d: d * rock(d) * R.uniform(0.94, 1.03))((s.lerp(O[2 * i][0].normalized(), R.uniform(0.42, 0.62))).normalized()) for i in range(q)]
        V.append(s * rock(s) * (0.82 if v.index in pits else R.uniform(0.97, 1.05)))
        for i in range(q):
            j = (i + 1) % q; F += [(n + i, 2 * i, 2 * i + 1), (n + i, 2 * i + 1, n + j), (n + j, 2 * i + 1, (2 * i + 2) % n), (n + i, n + j, n + q)]
        out = (V[1] - V[0]).cross(V[n] - V[0]).dot(s) > 0
        m.add(V, [f if out else f[::-1] for f in F], "stone", (R.uniform(0.82, 1.0),) * 3)
        for i in range(n):
            (p, a, g), (p2, b, g2) = O[i], O[(i + 1) % n]
            if g or g2: f = [p, a, b, p2] if out else [p2, b, a, p]; m.add(f, [(0, 1, 2, 3)], "ember", tuple((0.35 if c is p or c is p2 else 1.0,) * 3 for c in f))   # dark at the lip, hot at the bottom
    bm.free()
    o = fit(m.obj("meteor"), 1.0); shade(o, 14, reach=0.3); return [o]


def chunks():
    L = []; B = lambda x, y, z: [Vector((sx * x / 2, sy * y / 2, sz * z / 2)) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
    def one(P, size): m = M(40 + len(L)); lump(m, P, "stone", (1, 1, 1)); o = fit(m.obj("chunk_%d" % len(L)), size, max(range(3), key=lambda i: (lambda c: max(c) - min(c))([(p.x, -p.z, p.y)[i] for p in P]))); shade(o, 12, vary=0.4); L.append(o)
    P = chip(chip(B(0.32, 0.075, 0.26), (0.02, 0, 0.09), (0.8, 0.15, 1)), (-0.06, 0, 0.1), (-1, -0.2, 0.9)); one(chip(chip(P, (0.1, 0, 0.0), (1, 0.4, 0.25)), (0.14, 0.03, -0.12), (0.7, 1, -0.6)), 0.3)   # the corner of a paving stone
    P = chip(chip(B(0.22, 0.14, 0.16), (0.04, 0.02, 0), (1, 0.7, 0.2)), (0, 0.05, 0.05), (-0.3, 0.8, 1)); one(chip(chip(P, (-0.09, -0.04, 0.06), (-1, -0.6, 0.7)), (0.06, -0.05, -0.05), (0.8, -0.5, -1)), 0.22)   # half a cut block
    P = chip(chip(B(0.28, 0.1, 0.13), (0.13, 0.0, 0), (0.45, 1, 0.15)), (0.13, 0, 0), (0.5, -0.3, 1)); one(chip(chip(P, (0.1, 0, -0.03), (0.5, 0.2, -1)), (-0.11, 0.02, 0.03), (-1, 0.5, 0.8)), 0.26)   # a wedge
    R = random.Random(6); P = B(0.19, 0.17, 0.18)
    for i in range(4): d = Vector((R.uniform(-1, 1), R.uniform(-1, 1), R.uniform(-1, 1))).normalized(); P = chip(P, d * R.uniform(0.07, 0.09), d)
    one(P, 0.18)   # a rough cobble
    P = chip(chip(B(0.15, 0.05, 0.09), (0.03, 0, 0.0), (1, 0.2, 0.75)), (-0.04, 0.01, 0.02), (-0.7, 0.8, 0.6)); one(chip(P, (-0.03, 0, -0.03), (-0.8, -0.3, -1)), 0.14)   # a flake
    return L


# ------------------------------------------------------------------ the gnome's mine

def mine_iron():
    m = M(12); n = 16; g = lambda v: (v, v, v); SHELL = [(0.238, 0.088), (0.219, 0.127), (0.17, 0.16), (0.098, 0.178)]
    m.lathe([(0.0, 0.0), (0.19, 0.0), (0.234, 0.026), (0.238, 0.058)], (0, 0, 0), "iron", n, g(0.9), cap=False)
    k = len(m.v); m.lathe(SHELL, (0, 0, 0), "iron", n, g(1.0), cap=False)
    for i, d in ((n + 3, 0.032), (n + 4, 0.022), (2 * n + 3, 0.02), (n + 8, 0.024), (n + 9, 0.032), (2 * n + 9, 0.012)):   # blows it has taken, between the straps
        p = m.v[k + i]; p -= Vector((p.x, 0.12, p.z)).normalized() * d
    for i, a, b in ((n + 1, (0.1, 0.25), (0.8, 0.8)), (n + 7, (0.9, 0.1), (0.25, 0.9)), (n + 8, (0.1, 0.6), (0.95, 0.35)), (n + 13, (0.2, 0.85), (0.9, 0.2)), (5, (0.1, 0.3), (0.95, 0.7))):   # and scratches: bright lips, a dark score between
        A, B, C, D = (m.v[k + q] for q in (i, i + 1, i + n + 1, i + n)); at = lambda u, v: A.lerp(B, u).lerp(D.lerp(C, u), v); up = (B - A).cross(D - A).normalized(); up *= 0.0016 * (1 if up.y > 0 else -1)
        p, q = at(*a) + up, at(*b) + up; c = at((a[0] + b[0]) / 2, (a[1] + b[1]) / 2) + up; w = up.cross(q - p).normalized() * 0.0042
        for f in ((p, c - w, c), (c - w, q, c), (q, c + w, c), (c + w, p, c)): m.add(f, [(0, 1, 2)], "iron", (g(1), g(1), g(0.01)))
    m.lathe([(0.234, 0.05), (0.25, 0.057), (0.25, 0.09), (0.234, 0.097)], (0, 0, 0), "brass", n, g(1.0), cap=False)
    m.lathe([(0.112, 0.168), (0.108, 0.193), (0.088, 0.2), (0.068, 0.19)], (0, 0, 0), "brass", 12, g(1.0), cap=False)
    m.lathe([(0.071, 0.189), (0.05, 0.213), (0.0, 0.224)], (0, 0, 0), "glow", 10, cap=False)
    for i in range(4):   # straps over the shell, and the prongs that set it off
        a = (i + 0.5) * TAU / 4; m.at((0, 0, 0), (0, a, 0))
        V = [Vector((sx * 0.02, y - low * 0.012, r - low * 0.006)) for r, y in ((0.243, 0.09), (0.224, 0.132), (0.175, 0.166), (0.106, 0.185)) for sx, low in ((-1, 1), (-0.8, 0), (0.8, 0), (1, 1))]
        m.add(V, [(4 * j + q, 4 * j + q + 1, 4 * j + q + 5, 4 * j + q + 4) for j in range(3) for q in range(3)], "brass", g(0.92))
        b = i * TAU / 4; m.at((math.sin(b) * 0.137, 0.166, math.cos(b) * 0.137), (0.3, b, 0)); m.lathe([(0.013, 0.0), (0.0105, 0.05), (0.019, 0.056), (0.019, 0.068), (0.0, 0.071)], (0, 0, 0), "iron", 5, g(1.0), cap=False)
    for i in range(12):  # rivets round the belt
        a = (i + 0.5) * TAU / 12; m.at((math.sin(a) * 0.249, 0.0735, math.cos(a) * 0.249), (math.pi / 2, a, 0)); m.lathe([(0.0125, 0.0), (0.009, 0.007), (0.0, 0.0095)], (0, 0, 0), "iron", 5, g(1.0), cap=False)
    m.at((0.24, 0.115, 0.0), (0, 0, -1.2))   # the key that winds it
    m.lathe([(0.032, -0.035), (0.026, 0.012), (0.011, 0.05)], (0, 0, 0), "brass", 6, g(0.95), cap=False)
    for s in (-1, 1): sweep(m, [(0, 0.044, s * 0.004), (0, 0.05, s * 0.034), (0, 0.075, s * 0.052), (0, 0.098, s * 0.036), (0, 0.092, s * 0.004)], [(0.0095, 0.008)] * 5, "brass", 4, g(1.0), TAU / 8, cap=False)
    o = m.at().obj("mine_iron"); shade(o, 33, True, 0.3); return [o]


# ------------------------------------------------------------------ silk and slime

def web_ball():
    m = M(3); R = m.r; c = Vector((0, 0.115, 0)); off = Vector((4.1, 0.7, 2.2)); LIT, PIT = (1, 1, 1), (0.3,) * 3
    skin = lambda d: 0.086 * (1 + 0.34 * noise.noise(d * 1.4 + off))
    def wind(ax, u, a0, a1, lats, segs, lift, fat, sway):
        """threads laid side by side round the axis ax, from angle a0 to a1 off u: a bright back and a dark groove between"""
        w = ax.cross(u); n = 2 * lats[2]; L = []
        for i in range(n + 1):
            row = []; slip = R.uniform(-0.03, 0.03)
            for j in range(segs + 1):
                a = a0 + (a1 - a0) * (j % segs if a1 - a0 > 6.28 else j) / segs; lat = lats[0] + (lats[1] - lats[0]) * i / n + slip + sway * math.sin(a * 2 + lift * 300)
                d = (u * math.cos(a) + w * math.sin(a)) * math.cos(lat) + ax * math.sin(lat); row.append(c + d * (skin(d) + lift + (fat if i % 2 else -fat * 0.6)))
            L.append(row)
        for i in range(n):
            lit, pit = (LIT, PIT) if i % 2 else (PIT, LIT)
            for j in range(segs): m.add([L[i][j], L[i][j + 1], L[i + 1][j + 1], L[i + 1][j]], [(0, 1, 2, 3)], "silk", (lit, lit, pit, pit))
    X, Y, Z = (Vector(v).normalized() for v in ((1, 0.35, 0.2), (-0.3, 1, 0.15), (0, 0, 1))); Y = (Y - X * X.dot(Y)).normalized(); Z = X.cross(Y)
    wind(X, Y, 0.0, TAU, (-0.8, 0.8, 6), 12, 0.004, 0.007, 0.1)                                   # round and round one way,
    for a in (0.0, math.pi): wind(Y, X, a - 0.85, a + 0.85, (-0.8, 0.8, 6), 3, 0.0, 0.007, 0.08)   # the turn before it, showing at the two ends,
    for q, r in ((Vector((0.6, 0.5, 0.62)), 0.1), (Vector((-0.55, 0.55, 0.6)), -0.15)): q.normalize(); wind(q, q.orthogonal().normalized(), 0.0, TAU, (r - 0.085, r + 0.085, 1), 12, 0.013, 0.008, 0.2)   # and two thrown over the lot
    for i in range(7):   # loose ends streaming behind, all swept round the same way
        a = i * TAU / 7 + R.uniform(-0.25, 0.25); L = 0.30 - 0.13 * ((i * 3) % 7) / 6; e = Vector((math.cos(a), 0, math.sin(a))); w = Vector((-e.z, 0, e.x))
        S = c + e * 0.055 - Vector((0, 0.04, 0)); C = S + e * R.uniform(0.05, 0.075) - Vector((0, 0.05, 0)); E = c + e * R.uniform(0.035, 0.085) + w * R.uniform(0.035, 0.08) - Vector((0, 0.05 + L, 0))
        sweep(m, [S.lerp(C, t).lerp(C.lerp(E, t), t) for t in (0, 0.3, 0.55, 0.78, 1)], [0.007, 0.0055, 0.004, 0.0026, 0], "silk", 3, LIT, cap=False)
    m.at(c); m.ball(0.074, (0, 0, 0), "silk", PIT, 5, 3); m.at()   # the dark heart, where the threads leave a gap
    o = fit(m.obj("web_ball"), 0.42); shade(o, 180, reach=0.2); return [o]


def glob():
    m = M(8)
    def drop(P, rad, n, k=0.3):
        b = len(m.v); sweep(m, P, rad, "slime", n, (1, 1, 1))
        for i in range(b, len(m.v)): p = m.v[i]; q = Vector((0, p.y, 0)); m.v[i] = p + (p - q) * k * noise.noise(p * 13 + Vector((2, 0, 5)))   # it wobbles
    #  a fat head, a second swelling running down after it, then the tail drawn out thin
    drop([(0.012, 0.21, 0), (0.012, 0.2, 0), (0.008, 0.172, 0), (0.002, 0.132, 0), (-0.002, 0.092, 0.002), (0.001, 0.058, 0.004), (0.008, 0.026, 0.006), (0.014, -0.006, 0.004), (0.014, -0.038, -0.002), (0.008, -0.068, -0.008), (0.0, -0.092, -0.01)],
         [0, (0.045, 0.04), (0.084, 0.072), (0.094, 0.085), (0.077, 0.08), (0.052, 0.062), (0.049, 0.05), (0.037, 0.031), (0.018, 0.017), (0.0105, 0.01), 0], 15)
    drop([(-0.004, -0.1, -0.01), (-0.004, -0.107, -0.01), (-0.006, -0.126, -0.008), (-0.006, -0.144, -0.005), (-0.005, -0.153, -0.004)], [0, 0.018, 0.027, 0.018, 0], 11)
    drop([(-0.014, -0.168, 0.004), (-0.014, -0.173, 0.004), (-0.015, -0.186, 0.004), (-0.017, -0.202, 0.005), (-0.018, -0.21, 0.005)], [0, 0.0125, 0.0175, 0.0105, 0], 9)
    o = fit(m.obj("glob"), 0.42); shade(o, 180, reach=0.35, rise=(-0.15, 0.1, 0.72)); return [o]


# ------------------------------------------------------------------ bone

def skull_bolt():
    m = M(17); R = m.r; h = 0.0032; lo = np.array((-0.092, -0.135, -0.125)); q = [np.arange(int(k / h)) * h + l for k, l in zip((0.184, 0.27, 0.235), lo)]
    x, u, f = np.meshgrid(*q, indexing="ij"); x = np.abs(x)   # x across, u up, f the way it looks: a man's skull, sized after
    def ell(c, r, p=None): a, b, d = p or (x, u, f); k = np.sqrt(((a - c[0]) / r[0]) ** 2 + ((b - c[1]) / r[1]) ** 2 + ((d - c[2]) / r[2]) ** 2); return (k - 1) * min(r)
    def cap(a, b, r, r2=None, p=None):
        X = np.stack(p or (x, u, f), -1) - a; d = np.subtract(b, a); t = np.clip((X @ d) / (d @ d), 0, 1); return np.linalg.norm(X - t[..., None] * d, axis=-1) - (r + ((r if r2 is None else r2) - r) * t)
    def add(a, b, k): t = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1); return b + (a - b) * t - k * t * (1 - t)
    cut = lambda a, b, k: -add(-a, b, k)
    d = ell((0, 0.046, -0.022), (0.070, 0.063, 0.092)); d = add(d, ell((0, 0.050, 0.026), (0.053, 0.042, 0.050)), 0.02)
    d = add(d, cap((0.009, 0.021, 0.080), (0.052, 0.039, 0.056), 0.0115, 0.0095), 0.008)     # the brow, frowning
    d = add(d, cap((0.050, -0.006, 0.054), (0.068, -0.003, 0.020), 0.010, 0.008), 0.008); d = add(d, cap((0.068, -0.003, 0.020), (0.066, 0.004, -0.020), 0.0075, 0.007), 0.006)   # cheekbones
    d = add(d, cap((0.046, -0.008, 0.057), (0.022, -0.036, 0.068), 0.012, 0.012), 0.009); d = add(d, ell((0, -0.030, 0.054), (0.030, 0.024, 0.032)), 0.010)    # the upper jaw
    d = add(d, cap((0, 0.020, 0.082), (0, 0.004, 0.091), 0.008, 0.0065), 0.006)
    d = cut(d, ell((0.030, 0.007, 0.082), (0.0205, 0.0185, 0.040)), 0.003); d = cut(d, ell((0.034, 0.003, 0.080), (0.019, 0.015, 0.034)), 0.003)                # eyes
    d = cut(d, ell((0.0055, -0.017, 0.093), (0.0075, 0.013, 0.024)), 0.002)                                                                                     # nose
    d = cut(d, ell((0.086, 0.030, 0.030), (0.022, 0.034, 0.034)), 0.010); d = cut(d, ell((0.050, -0.038, 0.020), (0.021, 0.028, 0.030)), 0.006)                 # temples, and the hollow under the cheeks
    C, S = math.cos(0.5), math.sin(0.5); H = (-0.008, -0.002)
    P = (x, (u - H[0]) * C + (f - H[1]) * S + H[0], (f - H[1]) * C - (u - H[0]) * S + H[1])     # the jaw, dropped open on its hinge
    j = cap((0.055, -0.008, -0.002), (0.047, -0.060, 0.012), 0.0095, 0.0115, P); j = add(j, cap((0.047, -0.060, 0.012), (0.017, -0.079, 0.068), 0.012, 0.0125, P), 0.008); j = add(j, ell((0, -0.081, 0.073), (0.024, 0.0145, 0.0125), P), 0.010)
    d = add(d, j, 0.004)
    g = openvdb.FloatGrid(); g.copyFromArray(d.astype(np.float32)); V, Q = g.convertToQuads()
    me = bpy.data.meshes.new("skull"); me.from_pydata((V * h + lo).tolist(), [], Q.tolist()); bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("skull", me); bpy.context.scene.collection.objects.link(o)
    k = o.modifiers.new("d", "DECIMATE"); k.ratio = 392 / (2 * len(Q)); k.use_symmetry = True; k.symmetry_axis = "X"; k.use_collapse_triangulate = True; me = baked(o)
    G = lambda x, u, f: Vector((x, f, u))   # and into the game's frame: it looks along +Y, crown to +Z (which turns the faces inside out)
    m.add([G(*v.co) for v in me.vertices], [tuple(reversed(p.vertices)) for p in me.polygons], "bone", (1, 1, 1))
    def tooth(a, root, tip, w, opened):
        s, c = math.sin(a), math.cos(a); E = Vector((c, 0, -s)); O = Vector((s, 0, c))
        V = [Vector((s * 0.027, 0, 0.053 + c * 0.031)) + E * e * w + O * t + Vector((0, y, 0)) for e, t, y in ((-1, 0.004, root), (1, 0.004, root), (1, -0.004, root), (-1, -0.004, root), (-0.75, 0.001, tip), (0.75, 0.001, tip))]
        if opened: V = [Vector((p.x, (p.y - H[0]) * C - (p.z - H[1]) * S + H[0], (p.z - H[1]) * C + (p.y - H[0]) * S + H[1])) for p in V]
        F = [(0, 1, 5, 4), (2, 3, 4, 5), (1, 2, 5), (3, 0, 4)]; m.add([G(*p) for p in V], F + [(1, 0, 3, 2)] if tip < root else [f[::-1] for f in F], "bone", (1, 1, 1))   # the upper ones stand proud of the jaw: closed on top
    for i, a in enumerate((-1.2, -0.8, -0.42, -0.13, 0.15, 0.43, 0.82, 1.2)): tooth(a, -0.040, -0.068 if i in (2, 5) else -0.062 - R.uniform(0, 0.003), 0.0048, False)
    for i, a in enumerate((-1.1, -0.68, -0.34, 0.02, 0.36, 1.05)): tooth(a, -0.076, -0.051 if i in (1, 4) else -0.056, 0.0048, True)
    for s in (-1, 1): m.at(G(s * 0.031, 0.007, 0.056)); m.ball(0.0115, (0, 0, 0), "glow", (1, 1, 1), 6, 3, (1, 0.7, 1)); m.at()
    for i in range(2):   # what is left of the neck: two bones of it
        k = 1 - i * 0.2; m.at(G(0, -0.030 - i * 0.012, -0.052 - i * 0.030), (0.35 + i * 0.1, 0.2 * i, 0), k); lump(m, [Vector((math.cos(a) * 0.017, y, math.sin(a) * 0.015)) for a in (0.5, 1.8, 3.1, 4.4, 5.6) for y in (-0.010, 0.010)] + [Vector((0, -0.006, -0.036)), Vector((0.027, -0.004, -0.004)), Vector((-0.027, -0.004, -0.004))], "bone", (0.92,) * 3)
    m.at()
    n = 8; A = [(i + 0.5) * TAU / n + R.uniform(-0.12, 0.12) for i in range(n)]; T = (0.15, 0.06, 0.09, 0.19, 0.12, 0.21, 0.13, 0.17); tw = [R.uniform(-0.3, 0.3) for i in A]
    for thin, sg in ((0.0, 1), (0.001, -1)):   # and its skin, torn off in long rags that curl away behind: the outside, and the inside of it
        at = lambda a, r, f, y=0.0: G(math.cos(a) * (r - thin) * 1.2, -0.030 + math.sin(a) * (r - thin) + (f + 0.03) * 0.2 + y, f); V = [at(a, 0.040, -0.026) for a in A] + [at(a, 0.040, -0.074 - 0.012 * (i % 2)) for i, a in enumerate(A)]; F = []
        for i in range(n):
            j = (i + 1) % n; mid = (A[i] + A[j] + (TAU if j == 0 else 0)) / 2; k = len(V); curl = lambda t: 0.017 * math.sin(t * 4.4 + i * 1.9)
            for t, w in ((0.4, 0.30), (0.75, 0.17)): V += [at(mid + tw[i] * t + e * w, 0.046, -0.08 - T[i] * t, curl(t)) for e in (-1, 1)]
            V.append(at(mid + tw[i], 0.040, -0.08 - T[i], curl(1)))
            F += [(i, j, n + j, n + i), (n + i, n + j, k + 1, k), (k, k + 1, k + 3, k + 2), (k + 2, k + 3, k + 4)]
        F = [t[::sg] for f in F for t in (f[:3], f[:1] + f[2:]) if len(t) == 3]   # both skins cut into the same triangles, or they poke through each other
        m.add(V, F, "bone", (0.95 if sg > 0 else 0.45,) * 3)
    o = fit(m.obj("skull_bolt"), 0.34, 1); shade(o, 42, reach=0.3); return [o]


def thorn():
    m = M(2); R = m.r; n = 6; path = lambda t: Vector((0.05 * math.sin(t * math.pi) ** 0.9, -0.2 + 0.4 * t, 0.012 * math.sin(t * 5)))
    T = [0.0, 0.07, 0.17, 0.34, 0.52, 0.7, 0.86, 1.0]; r = [0.02, 0.036, 0.029, 0.0225, 0.0172, 0.0118, 0.0065, 0]
    sweep(m, [path(t) for t in T], [(a, a * 0.8) if a else 0 for a in r], "bone", n, (1, 1, 1))
    for i, (t, a) in enumerate(((0.24, 0.3), (0.38, 3.3), (0.5, 0.9), (0.63, 3.9), (0.75, 0.2))):   # barbs, turned back
        c = path(t); d = (path(t + 0.02) - path(t - 0.02)).normalized(); o = (Vector((math.cos(a), 0, math.sin(a))) - d * d.x * math.cos(a)).normalized(); w = d.cross(o); q = 0.024 * (1 - t) + 0.004; L = 0.05 * (1.15 - t)
        V = [c + o * q * 0.5 + d * 0.026, c + o * q * 0.4 - d * 0.014 + w * q * 0.42, c + o * q * 0.4 - d * 0.014 - w * q * 0.42, c + o * (q + L * 0.62) - d * L]
        m.add(V, [(1, 0, 3), (0, 2, 3), (2, 1, 3)], "bone", (1, 1, 1))
    o = fit(m.obj("thorn"), 0.4); shade(o, 40, rise=(-0.2, 0.05, 0.7)); return [o]


def bone_burst():
    L = []
    def one(m, size): o = fit(m.obj("bit_%d" % len(L)), size); shade(o, 40); L.append(o)
    m = M(51); longbone(m, (0, 0, 0), (0, 0.2, 0), 0.0115, 0.006, 0.034, 6, 1.0, 2); one(m, 0.25)                                                          # the end of a limb, snapped
    m = M(52); sweep(m, [(0.05 * math.sin(t * 2.4) - 0.02, 0.19 * t, 0.01 * t) for t in (0, 0.2, 0.42, 0.64, 0.85)], [(0.007, 0.004), (0.0095, 0.005), (0.0105, 0.005), (0.0095, 0.0048), (0.008, 0.0045)], "bone", 5, (1, 1, 1), 0.3, 0.022); one(m, 0.2)   # a piece of rib
    m = M(53); lump(m, [Vector(p) for p in ((-0.012, -0.05, 0.004), (0.011, -0.062, 0.006), (0.008, -0.04, -0.009), (-0.009, -0.03, -0.008), (0.014, 0.0, 0.006), (-0.007, 0.012, 0.008), (0.006, 0.02, -0.007), (0.003, 0.085, 0.003))], "bone", (1, 1, 1), [((0.013, -0.02, 0.0), (0.006, 0.016, 0.02), (0, 0, 0.3))]); one(m, 0.16)   # a splinter
    m = M(54); longbone(m, (0, 0, 0), (0, 0.12, 0), 0.0095, 0.0, 0.0, 6, 0.95, 1); one(m, 0.12)                                                             # a finger bone
    return L


def spike_bone():
    m = M(61); R = m.r
    #    way round, out, how high, how far it hooks over, how thick
    for i, (a, d, h, hook, w) in enumerate(((0.35, 0.20, 1.0, 0.30, 0.050), (1.7, 0.27, 0.74, 0.24, 0.044), (2.95, 0.24, 0.88, 0.30, 0.047), (4.15, 0.28, 0.6, 0.2, 0.040), (5.35, 0.25, 0.8, 0.27, 0.045))):
        m.at((math.sin(a) * d, 0, math.cos(a) * d), (0, a + R.uniform(-0.25, 0.25), 0)); P = []; S = []; n = 7
        for j in range(n):   # a rib: out of the ground leaning away, then hooked back over the middle, to a point
            t = j / (n - 1); y = -FOOT - 0.03 + (h + FOOT + 0.03) * (0.72 * t + 0.28 * math.sin(t * 1.57)); P.append((0.03 * math.sin(t * 4 + i), y, 0.2 * math.sin(min(1.0, t * 1.1) * 2.5) - hook * t ** 2.6))
            k = (0.8 + 0.5 * t) if t < 0.4 else 1.0 * (1 - ((t - 0.4) / 0.6) ** 1.6 * 0.72); S.append((w * k * 0.62, w * k) if j < n - 1 else 0)
        sweep(m, P, S, "bone", 5, (R.uniform(0.88, 1.0),) * 3, 0.3, cap=False)
    for a, d, l, h, r, k in ((2.35, 0.03, 0.16, 0.7, 0.042, 0.17), (5.0, 0.07, 0.45, 0.52, 0.036, 0.13), (0.6, 0.1, 0.5, 0.36, 0.032, 0.11)):   # limb bones driven up, snapped to points
        m.at((math.sin(a) * d, 0, math.cos(a) * d), (l, a, 0.05)); sweep(m, [(0, -0.34, 0), (0.012, h * 0.3, 0), (0.0, h - 0.1, 0)], [r * 1.15, r * 0.88, r * 1.1], "bone", 6, (R.uniform(0.9, 1.0),) * 3, 0.0, k, cap=False)
    m.at((-0.13, 0, 0.16), (0.55, -0.9, 0.25)); longbone(m, (0, 0.46, 0), (0, -0.34, 0), 0.026, 0.0, 0.02, 6, 1.0, 1)   # and one with its knuckle still on
    for i in range(6):   # splinters round the foot
        a = i * TAU / 6 + 0.9 + R.uniform(-0.2, 0.2); d = R.uniform(0.32, 0.44); m.at((math.sin(a) * d, -0.03, math.cos(a) * d), (R.uniform(0.3, 1.0), a, R.uniform(-0.4, 0.4))); sweep(m, [(0, -0.03, 0), (0.004, 0.06, 0), (0, R.uniform(0.16, 0.25), 0.01)], [(0.022, 0.012), (0.017, 0.01), 0], "bone", 4, (0.92,) * 3, cap=False)
    o = plant(m.at().obj("spike_bone")); shade(o, 42, True, 0.3); return [o]


# ------------------------------------------------------------------ writing them, reading them back

MODELS = {ice_shard: 160, spike_stone: 420, spike_ice: 360, meteor: 600, mine_iron: 900, skull_bolt: 700, web_ball: 700, glob: 420, chunks: 30, thorn: 120, bone_burst: 60, spike_bone: 500}   # most triangles a mesh may have


BAD = []


def look(name, most):
    """what is really in a written file: each mesh's size (the game's x, y, z), triangles, slots, and that it carries its shade"""
    b = open(os.path.join(OUT, name + ".glb"), "rb").read(); j = json.loads(b[20:20 + struct.unpack("<I", b[12:16])[0]])
    for nd in j["nodes"]:
        P = j["meshes"][nd["mesh"]]["primitives"]; A = [j["accessors"][p["attributes"]["POSITION"]] for p in P]; t = sum(j["accessors"][p["indices"]]["count"] // 3 for p in P)
        lo, hi = [[f(a[k][i] for a in A) for i in range(3)] for k, f in (("min", min), ("max", max))]; S = [j["materials"][p["material"]]["name"] for p in P]
        print("FX %-12s %-12s size %.2f x %.2f x %.2f  y %.2f..%.2f  %d tris  %s  verts %d  %d kB" % (name, nd["name"], *(h - l for l, h in zip(lo, hi)), lo[1], hi[1], t, ",".join(S), sum(a["count"] for a in A), len(b) // 1024))
        BAD.extend(w for w, ok in ((nd["name"] + ": too many triangles", t <= most), (nd["name"] + ": no COLOR_0", all("COLOR_0" in p["attributes"] for p in P)), (nd["name"] + ": moved off its origin", not {"rotation", "scale", "translation"} & set(nd))) if not ok)


def sheet(names, path):
    """every file, read back in and seen from two sides: dark grey, a warm key light, a cool rim"""
    scn = bpy.context.scene; scn.render.engine = "CYCLES"; scn.cycles.samples = 32; scn.cycles.use_denoising = False; scn.render.threads_mode = "FIXED"; scn.render.threads = 2
    scn.world = bpy.data.worlds.new("w"); scn.world.use_nodes = True; scn.world.node_tree.nodes["Background"].inputs[0].default_value = (0.05, 0.05, 0.056, 1)
    for d, c, e in (((0.55, 0.75, -0.7), (1, 0.74, 0.48), 5.0), ((-0.75, -0.8, -0.35), (0.42, 0.6, 1), 5.0)):   # the way each light shines
        l = bpy.data.lights.new("l", "SUN"); l.color = c; l.energy = e; l.angle = 0.05; o = bpy.data.objects.new("l", l); o.rotation_euler = Vector(d).to_track_quat("-Z", "Y").to_euler(); scn.collection.objects.link(o)
    for n in SLOTS: mat(n)   # before a file brings in its own of the same name
    for n in ("ember", "glow"): nt = mat(n).node_tree; nt.links.new(next(x for x in nt.nodes if x.type == "MIX").outputs[2], nt.nodes["Principled BSDF"].inputs["Emission Color"]); nt.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 1.3
    gm = bpy.data.materials.new("ground"); gm.use_nodes = True; gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.05, 0.048, 0.045, 1)
    cols = 6 if len(names) > 4 else 4; rows = -(-2 * len(names) // cols); turn = lambda yaw, pitch: Matrix.Rotation(pitch, 4, "X") @ Matrix.Rotation(yaw, 4, "Z")
    face = Matrix(((-1, 0, 0, 0), (0, 0, -1, 0), (0, -1, 0, 0), (0, 0, 0, 1)))   # the skull: looking at you, crown up
    for i, name in enumerate(names):
        stands = name.startswith("spike") or name == "mine_iron"
        for v in (0, 1):
            old = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(OUT, name + ".glb")); L = sorted(set(bpy.data.objects) - old, key=lambda o: o.name); C = [Vector(c) for o in L for c in o.bound_box]
            X = turn((0.4, 2.7)[v], (0.25, 0.6)[v]) if stands else (turn((0.0, 0.85)[v], (0.05, 0.25)[v]) @ face if name == "skull_bolt" else turn((0.35, 2.0)[v], (0.12, 1.0)[v]))
            wide, tall = 2 * max(max(abs(c.x), abs(c.y)) for c in C), max(c.z for c in C); k = 0.3 / max(wide, 2 * tall) if len(L) > 1 else (min(0.8 / wide, 0.76 / tall) if stands else 0.86 / max(wide, 2 * tall))
            at = Vector(((i * 2 + v) % cols, 0, -((i * 2 + v) // cols) - (min(0.34, 0.42 * tall * k + 0.02) if stands else 0)))
            for q, o in enumerate(L):
                o.data.color_attributes[0].name = "Col"
                for s in o.material_slots: s.material = mat(s.material.name.split(".")[0])
                if stands: bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, -0.004), plane_no=(0, 0, -1), clear_outer=True); bm.to_mesh(o.data); bm.free()   # (what is under the ground would show below its disc)
                o.matrix_world = Matrix.Translation(at + (Vector(((q % 3 - (1 if q < 3 else 0.5)) * 0.32, 0, 0.2 - 0.4 * (q // 3))) if len(L) > 1 else Vector())) @ X @ Matrix.Scale(k, 4)
            if stands: bpy.ops.mesh.primitive_circle_add(vertices=48, radius=0.49, fill_type="NGON"); g = bpy.context.active_object; g.matrix_world = Matrix.Translation(at) @ X; g.data.materials.append(gm)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); scn.collection.objects.link(cam); scn.camera = cam; cam.data.type = "ORTHO"; cam.data.ortho_scale = max(cols, rows)
    cam.location = ((cols - 1) / 2, -20, -(rows - 1) / 2); cam.rotation_euler = (math.pi / 2, 0, 0); px = 1680 // cols
    scn.render.resolution_x = cols * px; scn.render.resolution_y = rows * px; scn.view_settings.view_transform = "Standard"; scn.render.filepath = path; bpy.ops.render.render(write_still=True)


pick = ARG[2].split(",") if len(ARG) > 2 else [f.__name__ for f in MODELS]
for f, most in MODELS.items():
    if f.__name__ not in pick: continue
    bpy.ops.wm.read_factory_settings(use_empty=True); random.seed(1); noise.seed_set(1)
    export(f(), f.__name__); look(f.__name__, most)
if PRE: bpy.ops.wm.read_factory_settings(use_empty=True); sheet(pick, os.path.abspath(PRE))
print("ATTACK FX MODELS " + ("OK" if not BAD else "FAILED: " + "; ".join(BAD)))
