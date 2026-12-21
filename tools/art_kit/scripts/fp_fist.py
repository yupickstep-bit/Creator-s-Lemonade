# Your hands in first and third person (scripts/fp_arms.gd, scripts/tp_moves.gd). The people rig has one bone for all
# four fingers, which can only bend them into a claw; these modelled hands sit on the hand bone instead and take your
# body's own skin or glove material in the game. Three shapes per side:
#   fist_*   closed, with a channel through the curled fingers that a weapon's grip runs through
#   open_*   relaxed, fingers lightly bent (casting, an empty hand at rest)
#   pinch_*  a bow's string hand: three fingers hooked on the string, the little finger curled, the thumb tucked
# Frame (after glTF's Y-up turn): the origin is the wrist, +Y runs to the knuckles, the palm faces +X (right hand;
# the left is its mirror, palm -X), the thumb is toward -Z. In Blender that is +Z knuckles, +X palm, +Y thumb.
# Proportions follow the rig's own hand (wrist to finger bone 0.119, knuckle row ~0.086 wide) at the game's scale of
# 0.119 / 0.088: KNUCKLE below is 0.088. The grip channel's centre is GRIP (Blender x, z) = glTF (0.014, 0.083, 0):
# data/fp_arms.json grip_in_hand must match it.
#   blender -b --python tools/art_kit/scripts/fp_fist.py -- <out dir>
import bpy, bmesh, math, sys, os
from mathutils import Vector

OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "assets/models/fp"
os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)

KNUCKLE = 0.088
GRIP = (0.014, 0.083)                                   # the fist's channel, Blender (x, z)
FING = [(0.024, 1.0, 1.0), (0.008, 1.04, 1.07), (-0.008, 1.0, 1.0), (-0.023, 0.88, 0.84)]   # (y, thickness, length)
FR = 0.0082                                             # finger radius


def tube(name, pts, radii):
    cu = bpy.data.curves.new(name, "CURVE"); cu.dimensions = "3D"
    cu.bevel_depth = 1.0; cu.bevel_resolution = 4; cu.use_fill_caps = True
    sp = cu.splines.new("POLY"); sp.points.add(len(pts) - 1)
    for i, (p, r) in enumerate(zip(pts, radii)):
        sp.points[i].co = (p[0], p[1], p[2], 1.0); sp.points[i].radius = r
    ob = bpy.data.objects.new(name, cu); bpy.context.scene.collection.objects.link(ob)
    return ob


def chain(name, start, segs, bends, r0, splay=0.0):
    """a finger from its knuckle: segment lengths and bends (degrees, toward the palm, +X), a few points per segment"""
    p = Vector(start); d = Vector((0.0, math.sin(splay), math.cos(splay)))
    pts = [tuple(p)]; rad = [r0]
    ang = 0.0; tot = sum(segs); run = 0.0
    for L, b in zip(segs, bends):
        for k in range(4):
            a = math.radians(ang + b * (k + 1) / 4.0)
            dd = Vector((math.sin(a), d.y, math.cos(a) * d.z)).normalized()
            p = p + dd * (L / 4.0); run += L / 4.0
            pts.append(tuple(p)); rad.append(r0 * (1.0 - 0.22 * run / tot))
        ang += b
    return tube(name, pts, rad)


def palm_block():
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.009, 0.0, 0.046))
    pm = bpy.context.active_object; pm.scale = (0.03, 0.066, 0.088)
    bpy.ops.object.transform_apply(scale=True)
    bv = pm.modifiers.new("b", "BEVEL"); bv.width = 0.01; bv.segments = 4
    return pm


def wrist():
    bpy.ops.mesh.primitive_cylinder_add(radius=0.019, depth=0.034, location=(0.004, 0.0, 0.002))
    w = bpy.context.active_object; w.scale = (0.85, 1.3, 1.0)
    return w


def fist_parts():
    parts = [palm_block(), wrist()]
    for n, (y, w, s) in enumerate(FING):
        r = 0.0205 * s; xc = GRIP[0]; zc = GRIP[1] + 0.004 * (1 - s)
        pts = []; rad = []
        steps = 14
        for i in range(steps + 1):
            a = math.radians(180 - 245 * i / steps)      # from the knuckle top, over, down and into the palm
            pts.append((xc + r * math.cos(a) * 0.95, y * (1 - 0.06 * i / steps), zc + r * math.sin(a)))
            rad.append(FR * w * (1.0 - 0.16 * i / steps))
        parts.append(tube("finger%d" % n, pts, rad))
    # the inside of the curl is flesh, not a hollow (the grip disappears into it)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=1.0, location=(GRIP[0] + 0.004, 0.0, GRIP[1] - 0.002))
    fill = bpy.context.active_object; fill.scale = (0.014, 0.03, 0.014); parts.append(fill)
    # the thumb, laid across the front of the first two fingers
    parts.append(tube("thumb", [(0.004, 0.032, 0.02), (0.016, 0.036, 0.043), (0.029, 0.029, 0.063), (0.038, 0.017, 0.073),
                                (0.041, 0.004, 0.075)], [0.0102, 0.0102, 0.0095, 0.0088, 0.008]))
    return parts


def open_parts(bends, thumb):
    parts = [palm_block(), wrist()]
    for n, (y, w, s) in enumerate(FING):
        segs = [0.031 * s, 0.02 * s, 0.016 * s]
        parts.append(chain("finger%d" % n, (0.006, y, 0.086 + 0.004 * (s - 1)), segs, bends[n], FR * w, splay=math.radians(4 * (1.5 - n) * (1 if bends[n][1] < 40 else 0))))
    parts.append(tube("thumb", thumb, [0.0102, 0.0102, 0.0095, 0.0088, 0.008]))
    return parts


def build(name, parts):
    for o in parts:
        bpy.ops.object.select_all(action="DESELECT")
        bpy.context.view_layer.objects.active = o; o.select_set(True)
        bpy.ops.object.convert(target="MESH")
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts: o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    ob = bpy.context.active_object; ob.name = name
    # fuse the pieces into one skin, then smooth it and keep it light
    rm = ob.modifiers.new("r", "REMESH"); rm.mode = "VOXEL"; rm.voxel_size = 0.0019
    sm = ob.modifiers.new("s", "SMOOTH"); sm.factor = 0.6; sm.iterations = 5
    dc = ob.modifiers.new("d", "DECIMATE"); dc.ratio = 0.2
    for m in list(ob.modifiers): bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.ops.object.shade_smooth()
    mat = bpy.data.materials.get("skin") or bpy.data.materials.new("skin")
    mat.diffuse_color = (0.85, 0.66, 0.55, 1); ob.data.materials.append(mat)
    print(name, "tris:", sum(len(p.vertices) - 2 for p in ob.data.polygons))
    return ob


def export(ob, path):
    bpy.ops.object.select_all(action="DESELECT"); ob.hide_set(False); ob.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True, export_apply=True,
                              export_materials="EXPORT")


def mirrored(ob, name):
    left = ob.copy(); left.data = ob.data.copy(); left.name = name; bpy.context.scene.collection.objects.link(left)
    bm = bmesh.new(); bm.from_mesh(left.data)
    for v in bm.verts: v.co.x = -v.co.x
    bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    bm.to_mesh(left.data); bm.free()
    return left


OPEN_BENDS = [(14, 20, 12), (16, 22, 13), (19, 25, 14), (24, 28, 16)]          # relaxed, a little more toward the little finger
OPEN_THUMB = [(0.004, 0.03, 0.02), (0.012, 0.042, 0.04), (0.02, 0.05, 0.058), (0.027, 0.053, 0.072), (0.032, 0.054, 0.082)]
PINCH_BENDS = [(22, 92, 40), (20, 96, 42), (24, 92, 40), (78, 96, 60)]       # three hooked on the string, the little finger curled
PINCH_THUMB = [(0.004, 0.03, 0.02), (0.016, 0.036, 0.042), (0.028, 0.032, 0.06), (0.036, 0.022, 0.07), (0.04, 0.012, 0.074)]

made = {}
made["fist"] = build("fist_R", fist_parts())
made["open"] = build("open_R", open_parts(OPEN_BENDS, OPEN_THUMB))
made["pinch"] = build("pinch_R", open_parts(PINCH_BENDS, PINCH_THUMB))
for k, ob in list(made.items()):
    export(ob, os.path.join(OUT, "%s_R.glb" % k))
    lf = mirrored(ob, "%s_L" % k)
    export(lf, os.path.join(OUT, "%s_L.glb" % k))
    lf.hide_render = True; lf.hide_set(True)
# a look at them, for checking: four views of each right hand, side by side
scn = bpy.context.scene; scn.render.engine = "BLENDER_WORKBENCH"; scn.render.resolution_x = 360; scn.render.resolution_y = 360
scn.render.film_transparent = False
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); scn.collection.objects.link(cam); scn.camera = cam
for k, ob in made.items():
    for o in made.values(): o.hide_render = o is not ob
    for i, loc in enumerate([(0.0, -0.25, 0.05), (0.25, 0.0, 0.05), (-0.25, 0.0, 0.05), (0.12, -0.12, 0.25)]):
        cam.location = loc
        d = Vector((0.015, 0, 0.05)) - Vector(loc); cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
        scn.render.filepath = os.path.join(sys.argv[sys.argv.index("--") + 2] if len(sys.argv) > sys.argv.index("--") + 2 else OUT, "_%s_view%d.png" % (k, i))
        bpy.ops.render.render(write_still=True)
