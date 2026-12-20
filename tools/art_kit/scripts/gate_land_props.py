"""Gate landscape props, built in Blender (made in the game's own workspace, Dec 2026):
   blender -b --python tools/art_kit/scripts/gate_land_props.py -- <out_dir>
Writes <out_dir>/<name>.glb for the natural gate landscapes (scripts/gate/gate_scape.gd):
  cliff_a          one block of natural rock wall: 1.3 x 1.3 footprint, y 0..1 (the game stretches it to the wall's height)
  cliff_a_low      the same block, coarser, for Low quality
  stalagmite_a/b   cave floor spikes, about 0.9 m and 1.4 m
  mushroom_a       one tall cap mushroom (materials: stem, cap; the cap glows in the scene's colour)
  mushroom_cluster three of them, different sizes
  islet_a/b        a floating rock for the other dimensions: flat top at y = 0, tapering to a point below
  ruin_pillar      a broken fluted column, 1.7 m
  ruin_block       two fallen dressed stones
The rest are low enough (under 700 triangles) to serve every quality tier; Potato keeps plain blocks for walls.
Materials are only names (rock, stone, stem, cap): Godot puts the scene's own triplanar rock on them, so one model
suits ice, lava rock, moss rock... No UVs are needed for the rock; the mushrooms carry a simple vertex colour."""
import bpy, bmesh, sys, os, math, random
from mathutils import Vector, noise

OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "/tmp/gate_land"
os.makedirs(OUT, exist_ok=True)


def clear():
    bpy.ops.object.select_all(action="SELECT"); bpy.ops.object.delete()
    for m in list(bpy.data.meshes): bpy.data.meshes.remove(m)


def mat(name):
    m = bpy.data.materials.get(name)
    if m is None: m = bpy.data.materials.new(name)
    return m


def obj_from(bm, name, mats=("rock",), smooth=True):
    me = bpy.data.meshes.new(name); bm.normal_update(); bm.to_mesh(me); bm.free()
    for m in mats: me.materials.append(mat(m))
    for p in me.polygons: p.use_smooth = smooth
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)
    return o


def fbm(p, seed, octaves=3):
    v = 0.0; a = 1.0; f = 1.0
    for i in range(octaves):
        v += a * noise.noise(p * f + Vector((seed * 7.1, seed * 3.3, seed * 1.7))); a *= 0.5; f *= 2.1
    return v


def export(name, objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1: bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active; o.name = name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", use_selection=True, export_yup=True, export_apply=True)
    print("wrote", name, len(o.data.polygons), "faces")


def cliff(name, seed, cuts=4):
    """a block of cliff: a subdivided box pushed about by noise, flat underneath, craggy on top. Blender Z is up."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=cuts, use_grid_fill=True)
    for v in bm.verts:
        p = v.co.copy()                       # -0.5..0.5
        z01 = p.z + 0.5
        n = fbm(p * 2.2, seed)
        ledge = noise.cell(Vector((p.x * 1.5, p.y * 1.5, z01 * 3.0 + seed))) * 0.16      # stepped strata
        side = Vector((p.x, p.y, 0.0))
        if side.length > 0.01:
            out = side.normalized() * (0.24 * n + ledge + 0.08 * math.sin(z01 * 9.0 + seed) + 0.1 * fbm(p * 5.0, seed + 9))   # deep, broken faces so a row of them reads as one rock
            v.co.x = p.x * 1.3 + out.x; v.co.y = p.y * 1.3 + out.y
        v.co.z = z01 + (0.08 * abs(n) + 0.04 * ledge if z01 > 0.99 else 0.0)   # the top only ever rises: a cave's roof always meets it
        if z01 < 0.01: v.co.z = 0.0
    # fit it to what the game expects: 1.3 m across at its widest, its lowest top edge at 1.0
    xs = [v.co.x for v in bm.verts]; ys = [v.co.y for v in bm.verts]
    cx = (max(xs) + min(xs)) / 2.0; cy = (max(ys) + min(ys)) / 2.0
    k = 1.3 / max(max(xs) - min(xs), max(ys) - min(ys))
    top = min(v.co.z for v in bm.verts if v.co.z > 0.95)
    for v in bm.verts:
        v.co.x = (v.co.x - cx) * k; v.co.y = (v.co.y - cy) * k; v.co.z /= top
    return obj_from(bm, name, ("rock",), smooth=False)


def spike(name, seed, h, r, down=False):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=9, radius1=r, radius2=r * 0.06, depth=h)
    bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) > h * 0.5], cuts=4)
    for v in bm.verts:
        z01 = v.co.z / h + 0.5
        k = 1.0 + 0.35 * fbm(v.co * 2.5, seed) + 0.12 * math.sin(z01 * 14.0 + seed)   # drip rings
        bulge = 1.0 + 0.25 * (1.0 - z01) ** 2
        v.co.x *= k * bulge; v.co.y *= k * bulge
        v.co.x += 0.06 * h * math.sin(z01 * 2.0 + seed) * z01
        v.co.z = z01 * h
    return obj_from(bm, name, ("rock",))


def mushroom(name, seed, h, cap_r, at=(0, 0), lean=0.0):
    rnd = random.Random(seed)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=False, segments=8, radius1=cap_r * 0.24, radius2=cap_r * 0.15, depth=h)
    for v in bm.verts:
        z01 = v.co.z / h + 0.5
        v.co.z = z01 * h; v.co.x += lean * z01 * z01 * h; v.co.x *= 1.0 + 0.2 * (1 - z01)
    stem = obj_from(bm, name + "_stem", ("stem",))
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=6, radius=cap_r)
    for v in list(bm.verts):
        if v.co.z < -cap_r * 0.05: v.co.z = -cap_r * 0.05 + (v.co.z + cap_r * 0.05) * 0.12    # tucked-in underside
        else: v.co.z *= 0.62
        v.co.x *= 1.0 + 0.08 * fbm(v.co * 3.0, seed); v.co.y *= 1.0 + 0.08 * fbm(v.co * 3.0, seed + 5)
        v.co.z += h * 0.98; v.co.x += lean * h
    cap = obj_from(bm, name + "_cap", ("cap",))
    for o in (stem, cap): o.location = (at[0], at[1], 0.0)
    return [stem, cap]


def islet(name, seed, r, depth):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)
    for v in bm.verts:
        p = v.co.normalized()
        n = fbm(p * 1.6, seed)
        if p.z > 0.0:
            v.co = Vector((p.x * r * (1.0 + 0.25 * n), p.y * r * (1.0 + 0.25 * n), p.z * 0.10 * r * (1.0 + n)))   # nearly flat top
        else:
            t = -p.z                                                                                          # 0 rim .. 1 tip
            taper = (1.0 - t) ** 0.7
            v.co = Vector((p.x * r * taper * (1.0 + 0.4 * n), p.y * r * taper * (1.0 + 0.4 * n), -depth * (t ** 0.9) * (1.0 + 0.3 * n)))
    top = max(v.co.z for v in bm.verts)
    for v in bm.verts: v.co.z -= top                       # top at 0
    return obj_from(bm, name, ("rock",), smooth=False)


def pillar(name, seed):
    rnd = random.Random(seed)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=16, radius1=0.26, radius2=0.22, depth=1.7)
    bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) > 1.0], cuts=5)
    for i, v in enumerate(bm.verts):
        z01 = v.co.z / 1.7 + 0.5
        ang = math.atan2(v.co.y, v.co.x)
        flute = 1.0 - 0.07 * (0.5 + 0.5 * math.cos(ang * 8.0))            # eight shallow flutes
        v.co.x *= flute; v.co.y *= flute
        v.co.z = z01 * 1.7
        if z01 > 0.8: v.co.z -= 0.35 * max(0.0, fbm(Vector((v.co.x * 4, v.co.y * 4, seed)), seed)) + 0.18 * (0.5 + 0.5 * math.cos(ang - 1.0))   # the broken top
        v.co += Vector((fbm(v.co * 5, seed + 1), fbm(v.co * 5, seed + 2), 0.0)) * 0.012                                                    # worn
    col = obj_from(bm, name + "_col", ("stone",))
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts: v.co = Vector((v.co.x * 0.72, v.co.y * 0.72, (v.co.z + 0.5) * 0.16))
    base = obj_from(bm, name + "_base", ("stone",), smooth=False)
    return [col, base]


def blocks(name, seed):
    rnd = random.Random(seed); out = []
    for i, (sz, loc, rot) in enumerate([((0.7, 0.42, 0.36), (0.0, 0.0, 0.17), (0.08, 0.0, 0.5)), ((0.5, 0.36, 0.3), (0.35, 0.3, 0.42), (0.5, 0.2, 1.4))]):
        bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=0.04, segments=1, affect="EDGES")
        for v in bm.verts:
            v.co = Vector((v.co.x * sz[0], v.co.y * sz[1], v.co.z * sz[2])) + Vector((fbm(v.co * 3, seed + i), fbm(v.co * 3, seed + i + 3), 0)) * 0.02
        o = obj_from(bm, "%s_%d" % (name, i), ("stone",), smooth=False); o.location = loc; o.rotation_euler = rot; out.append(o)
    return out


JOBS = [
    ("cliff_a", lambda: [cliff("cliff_a", 1.3)]),
    ("cliff_a_low", lambda: [cliff("cliff_a_low", 1.3, 2)]),   # the same rock, coarser: for Low quality (a wall is ~1500 of them)
    ("stalagmite_a", lambda: [spike("stalagmite_a", 2.0, 0.9, 0.2)]),
    ("stalagmite_b", lambda: [spike("stalagmite_b", 5.0, 1.4, 0.26)]),
    ("mushroom_a", lambda: mushroom("mushroom_a", 3, 0.55, 0.26, lean=0.12)),
    ("mushroom_cluster", lambda: mushroom("mc0", 4, 0.6, 0.27, (0, 0), 0.1) + mushroom("mc1", 6, 0.36, 0.17, (0.3, 0.12), -0.15) + mushroom("mc2", 8, 0.24, 0.12, (-0.2, 0.25), 0.2)),
    ("islet_a", lambda: [islet("islet_a", 2.0, 0.55, 1.5)]),
    ("islet_b", lambda: [islet("islet_b", 6.0, 0.5, 0.9)]),
    ("ruin_pillar", lambda: pillar("ruin_pillar", 3.0)),
    ("ruin_block", lambda: blocks("ruin_block", 4.0)),
]
for name, make in JOBS:
    clear()
    export(name, make())
