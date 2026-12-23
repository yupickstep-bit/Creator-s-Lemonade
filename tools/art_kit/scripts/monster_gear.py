# What monsters hold and what they throw (owner, 20 Dec 2026: "a goblin should have a sword it attacks you with, a
# mushroom shoots spore clouds..."). Our own models, low-poly, real objects; magic parts glow.
# Held weapons: the grip is at the origin and the business end points up +Z (the game's +Y), as Folk._hold and the
# monster looks expect. Thrown things are centred on the origin. Material slots are named for what they are made of
# (wood, darkwood, iron, rust, bone, leather, cloth, stone, glow) and dressed in game by scripts/prop_kit.gd.
#   blender -b --python tools/art_kit/scripts/monster_gear.py -- <out dir> [name ...]      (all of them; or only these)
import bpy, bmesh, math, sys, os, random
from mathutils import Vector

OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "assets/models/monster_gear"
ONLY = sys.argv[sys.argv.index("--") + 2:] if "--" in sys.argv else []
os.makedirs(OUT, exist_ok=True)
COL = {"wood": (0.42, 0.27, 0.15), "darkwood": (0.2, 0.12, 0.08), "iron": (0.25, 0.25, 0.27), "blade": (0.5, 0.51, 0.54), "rust": (0.4, 0.22, 0.12),
       "bone": (0.85, 0.8, 0.66), "leather": (0.35, 0.22, 0.12), "cloth": (0.5, 0.42, 0.3), "stone": (0.45, 0.44, 0.42),
       "glow": (0.5, 1.0, 0.3)}


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def mat(name):
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name); c = COL[name]; m.diffuse_color = (c[0], c[1], c[2], 1.0)
    return m


def box(size, loc, m, rot=(0, 0, 0), bevel=0.004):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    o = bpy.context.active_object; o.scale = size; bpy.ops.object.transform_apply(scale=True)
    if bevel > 0:
        b = o.modifiers.new("bv", "BEVEL"); b.width = bevel; b.segments = 1
    o.data.materials.append(mat(m)); return o


def cyl(r, d, loc, m, rot=(0, 0, 0), v=10, r2=None):
    if r2 is None: bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=d, location=loc, rotation=rot, vertices=v)
    else: bpy.ops.mesh.primitive_cone_add(radius1=r, radius2=r2, depth=d, location=loc, rotation=rot, vertices=v)
    o = bpy.context.active_object; o.data.materials.append(mat(m)); return o


def ball(r, loc, m, sub=2, sc=(1, 1, 1)):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=r, location=loc)
    o = bpy.context.active_object; o.scale = sc; bpy.ops.object.transform_apply(scale=True); o.data.materials.append(mat(m)); return o


def blade(pts, thick, m, z0=0.0):
    """a flat blade from an outline in the XZ plane (list of (x, z)), with a thin edge"""
    bm = bmesh.new()
    top = [bm.verts.new((x, thick / 2, z + z0)) for x, z in pts]
    bot = [bm.verts.new((x, -thick / 2, z + z0)) for x, z in pts]
    bm.faces.new(top); bm.faces.new(list(reversed(bot)))
    n = len(pts)
    for i in range(n):
        bm.faces.new([top[i], top[(i + 1) % n], bot[(i + 1) % n], bot[i]])
    # thin the edge: pull the verts that are not on the spine (x near 0) in toward the middle in y
    for v in bm.verts:
        if abs(v.co.x) > 0.012: v.co.y *= 0.3
    me = bpy.data.meshes.new("bl"); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("bl", me); bpy.context.scene.collection.objects.link(o); o.data.materials.append(mat(m))
    return o


def rough(o, k=0.01, seed=1):
    """knock the shape about a little so nothing looks machined"""
    r = random.Random(seed)
    for v in o.data.vertices:
        v.co.x += r.uniform(-k, k); v.co.y += r.uniform(-k, k); v.co.z += r.uniform(-k, k)


def done(P, name):
    for o in P:
        for md in list(o.modifiers):
            bpy.context.view_layer.objects.active = o; bpy.ops.object.modifier_apply(modifier=md.name)
    bpy.ops.object.select_all(action="DESELECT")
    for o in P: o.select_set(True)
    bpy.context.view_layer.objects.active = P[0]; bpy.ops.object.join()
    o = bpy.context.active_object; o.name = name
    bpy.ops.object.shade_auto_smooth(angle=math.radians(40)) if hasattr(bpy.ops.object, "shade_auto_smooth") else None
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_yup=True, export_apply=True)
    return o


def grip(P, length, r=0.018, m="leather", z0=0.0):
    P.append(cyl(r, length, (0, 0, z0 + length / 2 - 0.02), "wood", v=8))
    for i in range(int(length / 0.03)):
        P.append(cyl(r + 0.003, 0.012, (0, 0, z0 + 0.01 + i * 0.03), m, rot=(0.15, 0, 0), v=8))


# ------------------------------------------------------------------ held weapons
def goblin_blade():          # a crude, notched cleaver-sword
    reset(); P = []
    grip(P, 0.13, 0.016)
    P.append(box((0.11, 0.03, 0.025), (0, 0, 0.12), "rust"))
    pts = [(-0.022, 0.13), (0.03, 0.13), (0.05, 0.35), (0.045, 0.5), (0.06, 0.56), (0.0, 0.62), (-0.03, 0.55), (-0.02, 0.44), (-0.03, 0.4), (-0.022, 0.25)]
    b = blade(pts, 0.012, "rust"); rough(b, 0.003, 2); P.append(b)
    done(P, "goblin_blade")


def goblin_bow():            # a short bent-stick bow, bound with cord
    reset(); P = []
    for s in (-1, 1):
        for i in range(6):
            a0 = i / 6 * 0.9; a1 = (i + 1) / 6 * 0.9
            z0, z1 = s * math.sin(a0) * 0.42, s * math.sin(a1) * 0.42
            x0, x1 = (1 - math.cos(a0)) * 0.22, (1 - math.cos(a1)) * 0.22
            L = math.hypot(z1 - z0, x1 - x0)
            P.append(cyl(0.012 - i * 0.0012, L, ((x0 + x1) / 2, 0, (z0 + z1) / 2), "wood", rot=(0, math.atan2(x1 - x0, z1 - z0), 0), v=6))
    tip = (1 - math.cos(0.9)) * 0.22
    P.append(cyl(0.002, 0.74, (tip, 0, 0), "cloth", v=4))                      # the string
    P.append(cyl(0.016, 0.1, (0, 0, 0), "leather", v=8))                       # grip wrap
    done(P, "goblin_bow")


def goblin_staff():          # a gnarled staff with a bone cage holding a sickly green crystal
    reset(); P = []
    for i in range(8):
        z = i * 0.15
        c = cyl(0.02 - i * 0.0012, 0.16, (math.sin(i * 1.3) * 0.012, 0, z + 0.08), "darkwood", rot=(math.sin(i) * 0.08, math.cos(i) * 0.08, 0), v=7)
        P.append(c)
    top = 1.22
    for k in range(4):                                                         # bone prongs
        a = k / 4 * math.tau
        P.append(cyl(0.008, 0.18, (math.cos(a) * 0.04, math.sin(a) * 0.04, top + 0.08), "bone", rot=(-math.sin(a) * 0.35, math.cos(a) * 0.35, 0), v=5, r2=0.003))
    cr = ball(0.045, (0, 0, top + 0.09), "glow", 1, (0.8, 0.8, 1.5)); P.append(cr)
    for k in range(3):                                                         # dangling charms
        P.append(cyl(0.002, 0.12, (0.03 * (k - 1), 0.03, top - 0.08), "cloth", v=4))
        P.append(ball(0.012, (0.03 * (k - 1), 0.03, top - 0.15), "bone", 1))
    P.append(cyl(0.024, 0.06, (0, 0, top - 0.02), "leather", v=8))
    done(P, "goblin_staff")


def goblin_bomb():           # a clay pot bomb with a fuse (held and thrown)
    reset(); P = []
    P.append(ball(0.07, (0, 0, 0), "darkwood", 2))
    P.append(cyl(0.025, 0.03, (0, 0, 0.07), "rust", v=8))
    P.append(cyl(0.004, 0.06, (0.01, 0, 0.1), "cloth", rot=(0, 0.4, 0), v=4))
    P.append(ball(0.008, (0.022, 0, 0.13), "glow", 1))
    for k in range(3):
        P.append(box((0.15, 0.004, 0.01), (0, 0, -0.03 + k * 0.03), "rust", rot=(0, 0, k)))
    done(P, "goblin_bomb")


def sling():                 # a kobold's sling: cords and a leather pouch
    reset(); P = []
    P.append(cyl(0.003, 0.4, (0, 0, 0.2), "cloth", v=4))
    P.append(ball(0.03, (0, 0, 0.42), "leather", 1, (1, 0.6, 0.7)))
    P.append(cyl(0.003, 0.4, (0.02, 0, 0.62), "cloth", v=4))
    done(P, "sling")


def orc_axe():               # a heavy one-handed axe with a bearded iron head
    reset(); P = []
    grip(P, 0.5, 0.022)
    pts = [(0.0, 0.36), (0.06, 0.38), (0.16, 0.33), (0.2, 0.46), (0.18, 0.58), (0.06, 0.53), (0.0, 0.55)]
    b = blade(pts, 0.03, "iron"); rough(b, 0.004, 4); P.append(b)
    P.append(box((0.05, 0.045, 0.2), (0, 0, 0.46), "iron"))
    P.append(cyl(0.012, 0.06, (-0.04, 0, 0.46), "iron", rot=(0, math.pi / 2, 0), v=6, r2=0.004))   # a back spike
    done(P, "orc_axe")


def club():                  # a troll's club: a tree limb with knots and iron studs
    reset(); P = []
    c = cyl(0.04, 1.1, (0, 0, 0.55), "darkwood", v=9, r2=0.11); rough(c, 0.012, 7); P.append(c)
    r = random.Random(3)
    for k in range(9):
        a = r.uniform(0, math.tau); z = r.uniform(0.6, 1.05); rr = 0.05 + (z - 0.1) * 0.06
        P.append(cyl(0.012, 0.05, (math.cos(a) * rr, math.sin(a) * rr, z), "iron", rot=(-math.sin(a) * 1.57, math.cos(a) * 1.57, 0), v=5, r2=0.002))
    P.append(cyl(0.045, 0.12, (0, 0, 0.1), "leather", v=8))
    done(P, "club")


def maul():                  # an ogre's maul: a stone block lashed to a post
    reset(); P = []
    grip(P, 0.9, 0.03)
    s = box((0.34, 0.22, 0.2), (0, 0, 0.95), "stone", bevel=0.03); rough(s, 0.015, 9); P.append(s)
    for k in (-1, 1):
        P.append(box((0.04, 0.24, 0.22), (k * 0.08, 0, 0.95), "leather"))
    done(P, "maul")


def great_axe():             # a minotaur's double-bladed axe
    reset(); P = []
    grip(P, 1.2, 0.028)
    for s in (-1, 1):
        pts = [(0.0, 0.95), (s * 0.08, 0.98), (s * 0.28, 0.86), (s * 0.32, 1.08), (s * 0.28, 1.3), (s * 0.08, 1.18), (0.0, 1.2)]
        if s < 0: pts = list(reversed(pts))
        b = blade(pts, 0.035, "rust"); rough(b, 0.005, 11 + s); P.append(b)
    P.append(box((0.07, 0.06, 0.3), (0, 0, 1.08), "iron"))
    P.append(cyl(0.018, 0.14, (0, 0, 1.3), "iron", v=6, r2=0.002))
    done(P, "great_axe")


def bone_sword():            # a skeleton's pitted old sword
    reset(); P = []
    grip(P, 0.15, 0.016, "cloth")
    P.append(ball(0.025, (0, 0, -0.02), "rust", 1))
    P.append(box((0.18, 0.03, 0.025), (0, 0, 0.14), "rust"))
    pts = [(-0.028, 0.15), (0.028, 0.15), (0.024, 0.7), (0.0, 0.78), (-0.024, 0.7)]
    b = blade(pts, 0.01, "rust"); rough(b, 0.002, 13); P.append(b)
    done(P, "bone_sword")


def ritual_dagger():         # a cultist's wavy dagger
    reset(); P = []
    grip(P, 0.1, 0.013, "cloth")
    P.append(box((0.07, 0.02, 0.018), (0, 0, 0.1), "iron"))
    pts = [(-0.018, 0.1)] + [(0.018 + 0.008 * math.sin(i), 0.1 + i * 0.035) for i in range(7)] + [(0.0, 0.38)] + \
          [(-0.018 + 0.008 * math.sin(i + 2), 0.1 + i * 0.035) for i in reversed(range(1, 7))]
    P.append(blade(pts, 0.008, "iron"))
    P.append(ball(0.012, (0, 0, -0.01), "glow", 1))
    done(P, "ritual_dagger")


def lich_staff():            # a tall staff crowned by a horned skull, eyes aglow
    reset(); P = []
    P.append(cyl(0.022, 1.6, (0, 0, 0.8), "darkwood", v=8, r2=0.016))
    for k in range(5): P.append(cyl(0.024, 0.02, (0, 0, 0.3 + k * 0.28), "iron", v=8))
    P.append(ball(0.07, (0, 0, 1.68), "bone", 2, (0.9, 1.0, 1.05)))
    P.append(box((0.08, 0.06, 0.05), (0, -0.03, 1.6), "bone", bevel=0.01))
    for s in (-1, 1):
        P.append(ball(0.014, (s * 0.026, -0.06, 1.69), "glow", 1))
        P.append(cyl(0.012, 0.14, (s * 0.07, 0, 1.75), "bone", rot=(0, s * 0.9, 0), v=6, r2=0.002))
    done(P, "lich_staff")


def black_greatsword():      # a death knight's dark greatsword
    reset(); P = []
    grip(P, 0.3, 0.02, "leather")
    P.append(box((0.32, 0.04, 0.04), (0, 0, 0.29), "iron"))
    for s in (-1, 1): P.append(cyl(0.012, 0.06, (s * 0.17, 0, 0.31), "iron", rot=(0, s * 0.8, 0), v=6, r2=0.003))
    pts = [(-0.04, 0.3), (0.04, 0.3), (0.035, 1.25), (0.0, 1.38), (-0.035, 1.25)]
    P.append(blade(pts, 0.014, "iron"))
    P.append(box((0.006, 0.016, 0.8), (0, 0, 0.72), "glow", bevel=0))          # a fuller of cold light
    done(P, "black_greatsword")


def knight_sword():          # a knight's arming sword, .95 m, seen from up close: the grip's middle is at the origin
    reset(); P = []; r = random.Random(17)
    # the blade is lofted: each ring runs edge, bevel, flat, fuller and round the other side; its lines stay crisp
    z0, z1, zf = 0.062, 0.86, 0.60                                             # guard, point, where the fuller runs out
    nicks = {0.243: (1, 0.0034), 0.391: (-1, 0.0026), 0.452: (1, 0.0050), 0.476: (1, 0.0022), 0.588: (-1, 0.0042), 0.655: (1, 0.0030), 0.742: (-1, 0.0020)}
    zs = sorted({z0 + (0.80 - z0) * i / 26 for i in range(27)} | {0.815, 0.828, 0.839, 0.848, 0.855} | {n + d for n in nicks for d in (-0.0045, -0.001, 0.0015, 0.005)})
    bm = bmesh.new(); rings = []
    for z in zs:
        u = (z - z0) / (z1 - z0)
        w = (0.0258 - 0.0085 * u) * (1 - max(0.0, (z - 0.755) / (z1 - 0.755)) ** 2.3) ** 0.85          # a long taper, then the point
        t = 0.0031 - 0.0011 * u; t *= min(1.0, w / 0.012)
        f = 0.0062 * min(1.0, max(0.0, (zf - z) / 0.05)) ** 0.5; dip = 0.0017 * min(1.0, max(0.0, (zf - z) / 0.03))   # the fuller, closing to nothing
        f = max(f, 0.0008); b = max(0.60 * w, f + 0.0015 * min(1.0, w / 0.012))
        e = {1: w + r.uniform(-0.0005, 0.0003), -1: w + r.uniform(-0.0005, 0.0003)}
        for n, (side, deep) in nicks.items():
            if -0.002 < z - n < 0.0025: e[side] -= deep
        half = [(b, 0.80 * t), (f, t), (0.55 * f, t - dip), (-0.55 * f, t - dip), (-f, t), (-b, 0.80 * t)]
        ring = [(e[1], 0.0003)] + half + [(-e[-1], 0.0003), (-e[-1], -0.0003)] + [(-x, -y) for x, y in half] + [(e[1], -0.0003)]
        bow = 0.0022 * math.sin(math.pi * u)                                   # bent and straightened once too often
        rings.append([bm.verts.new((x, y + bow, z)) for x, y in ring])
    k = len(rings[0])
    for a, c in zip(rings, rings[1:]):
        for i in range(k): bm.faces.new([a[i], a[(i + 1) % k], c[(i + 1) % k], c[i]])
    tip = bm.verts.new((0, 0, z1))
    for i in range(k): bm.faces.new([rings[-1][i], rings[-1][(i + 1) % k], tip])
    for ed in bm.edges:                                                        # every line along the blade is a crease
        if abs(ed.verts[0].co.z - ed.verts[1].co.z) > 1e-5: ed.smooth = False
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("bl"); bm.to_mesh(me); bm.free()
    b = bpy.data.objects.new("bl", me); bpy.context.scene.collection.objects.link(b); b.data.materials.append(mat("blade")); P.append(b)
    # the crossguard: straight, waisted, its ends spread and turned a hair toward the point
    bm = bmesh.new(); rings = []
    for x, hy, hz, dz in [(-0.0935, 0.0070, 0.0075, 0.004), (-0.0885, 0.0088, 0.0092, 0.0036), (-0.070, 0.0062, 0.0062, 0.002), (-0.030, 0.0068, 0.0066, 0.0002), (-0.013, 0.0112, 0.0092, 0),
                          (0.013, 0.0112, 0.0092, 0), (0.030, 0.0068, 0.0066, 0.0002), (0.070, 0.0062, 0.0062, 0.002), (0.0885, 0.0088, 0.0092, 0.0036), (0.0935, 0.0070, 0.0075, 0.004)]:
        rings.append([bm.verts.new((x, hy * math.cos(a) * 1.08, 0.0565 + dz + hz * math.sin(a) * 1.08)) for a in [math.pi / 8 + math.pi / 4 * i for i in range(8)]])
    for a, c in zip(rings, rings[1:]):
        for i in range(8): bm.faces.new([a[i], a[(i + 1) % 8], c[(i + 1) % 8], c[i]])
    bm.faces.new(rings[0]); bm.faces.new(rings[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("gd"); bm.to_mesh(me); bm.free()
    g = bpy.data.objects.new("gd", me); bpy.context.scene.collection.objects.link(g); g.data.materials.append(mat("iron")); rough(g, 0.0004, 5); P.append(g)
    # the grip: a wooden core swelling in the middle, bound with a leather strap whose turns overlap, a cord at each end
    core = cyl(0.0125, 0.10, (0, 0, 0), "leather", v=10); core.scale = (1.0, 0.82, 1.0); P.append(core)
    n = 13
    for i in range(n):
        z = -0.044 + 0.088 * i / (n - 1); s = 1 + 0.13 * math.cos((z / 0.05) * math.pi / 2) + r.uniform(-0.025, 0.025)
        c = cyl(0.0142 * s, 0.0085, (0, 0, z), "leather", rot=(0.16, r.uniform(-0.04, 0.04), 0), v=10, r2=0.0127 * s); c.scale = (1.0, 0.84, 1.0); P.append(c)
    for z in (-0.0485, 0.0475): P.append(cyl(0.0152, 0.005, (0, 0, z), "iron", v=10))
    # the pommel: a wheel standing in the blade's plane, its faces dished with a raised boss
    for y, r1, r2, d in [(0, 0.0235, 0.0235, 0.0125), (-0.0088, 0.0165, 0.0225, 0.0052), (0.0088, 0.0225, 0.0165, 0.0052)]:
        P.append(cyl(r1, d, (0, y, -0.0715), "iron", rot=(-math.pi / 2, 0, 0), v=18, r2=None if r1 == r2 else r2))
    for s in (-1, 1): P.append(cyl(0.0085, 0.004, (0, s * 0.0122, -0.0715), "iron", rot=(-s * math.pi / 2, 0, 0), v=10, r2=0.006))
    P.append(cyl(0.0042, 0.008, (0, 0, -0.0965), "iron", v=6))                # the tang's end, hammered over
    done(P, "knight_sword")


def pick():                  # a gnome's mining pick
    reset(); P = []
    grip(P, 0.45, 0.016)
    P.append(cyl(0.016, 0.34, (0, 0, 0.46), "iron", rot=(0, math.pi / 2, 0), v=6))
    for s in (-1, 1): P.append(cyl(0.016, 0.1, (s * 0.21, 0, 0.44), "iron", rot=(0, s * 1.8, 0), v=6, r2=0.002))
    done(P, "pick")


# ------------------------------------------------------------------ what they throw or shoot
def arrow():
    reset(); P = []
    P.append(cyl(0.005, 0.6, (0, 0, 0), "wood", v=6))
    P.append(cyl(0.012, 0.05, (0, 0, 0.32), "rust", v=4, r2=0.0))
    for k in range(3):
        a = k / 3 * math.tau
        P.append(box((0.002, 0.03, 0.07), (math.cos(a) * 0.012, math.sin(a) * 0.012, -0.26), "cloth", rot=(0, 0, a), bevel=0))
    done(P, "arrow")


def rock():                  # a sling stone / thrown rock
    reset(); P = []
    r = ball(0.05, (0, 0, 0), "stone", 2, (1, 0.85, 0.75)); rough(r, 0.008, 21); P.append(r)
    done(P, "rock")


def boulder():               # a troll's or golem's boulder
    reset(); P = []
    r = ball(0.35, (0, 0, 0), "stone", 2, (1, 0.9, 0.8)); rough(r, 0.06, 22); P.append(r)
    done(P, "boulder")


def bone_shard():            # a skull's thrown bone
    reset(); P = []
    P.append(cyl(0.012, 0.22, (0, 0, 0), "bone", v=6))
    for s in (-1, 1):
        P.append(ball(0.022, (0.01, 0, s * 0.11), "bone", 1)); P.append(ball(0.022, (-0.012, 0, s * 0.11), "bone", 1))
    done(P, "bone_shard")


def throw_axe():             # an orc's hand axe, thrown end over end
    reset(); P = []
    P.append(cyl(0.014, 0.32, (0, 0, 0), "wood", v=6))
    pts = [(0.0, 0.08), (0.08, 0.06), (0.11, 0.14), (0.08, 0.2), (0.0, 0.17)]
    P.append(blade(pts, 0.018, "iron"))
    done(P, "throw_axe")


def web_glob():              # a spider's sticky web shot
    reset(); P = []
    P.append(ball(0.07, (0, 0, 0), "cloth", 2, (1, 1, 0.8)))
    for k in range(6):
        a = k / 6 * math.tau
        P.append(cyl(0.004, 0.16, (math.cos(a) * 0.08, math.sin(a) * 0.08, 0), "cloth", rot=(math.sin(a) * 1.57, -math.cos(a) * 1.57, 0), v=4))
    done(P, "web_glob")


def spore_pod():             # a mushroom's spore pod (the cloud itself is drawn in game)
    reset(); P = []
    P.append(ball(0.06, (0, 0, 0), "glow", 2, (1, 1, 0.9)))
    for k in range(8):
        a = k / 8 * math.tau
        P.append(ball(0.02, (math.cos(a) * 0.055, math.sin(a) * 0.055, 0.02 * math.sin(k)), "cloth", 1))
    done(P, "spore_pod")


for f in [goblin_blade, goblin_bow, goblin_staff, goblin_bomb, sling, orc_axe, club, maul, great_axe, bone_sword, ritual_dagger,
          lich_staff, black_greatsword, knight_sword, pick, arrow, rock, boulder, bone_shard, throw_axe, web_glob, spore_pod]:
    if not ONLY or f.__name__ in ONLY: f()
# a contact sheet to check them by eye
reset()
from bpy import ops
files = sorted(x for x in os.listdir(OUT) if x.endswith(".glb"))
for i, fn in enumerate(files):
    ops.import_scene.gltf(filepath=os.path.join(OUT, fn))
    for o in bpy.context.selected_objects:
        o.location.x += (i % 7) * 0.9; o.location.z += -(i // 7) * 1.9
scn = bpy.context.scene; scn.render.engine = "BLENDER_WORKBENCH"; scn.display.shading.color_type = "MATERIAL"
scn.render.resolution_x = 1400; scn.render.resolution_y = 1000
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); scn.collection.objects.link(cam); scn.camera = cam
cam.data.type = "ORTHO"; cam.data.ortho_scale = 7.0; cam.location = (2.7, -10, -1.4); cam.rotation_euler = (math.pi / 2, 0, 0)
scn.render.filepath = os.path.join(OUT, "_sheet.png"); bpy.ops.render.render(write_still=True)
print("MONSTER GEAR DONE", len(files))
