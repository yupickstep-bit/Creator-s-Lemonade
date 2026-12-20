# Your closed fists in first person (scripts/fp_arms.gd). The people rig has one bone for all four fingers, which can
# only bend them into a claw; these fists sit on the hand bone instead while the hand is closed, and take your body's
# own skin or glove material in the game.
# Frame (after glTF's Y-up turn): the origin is the wrist, +Y runs to the knuckles, the palm faces +X (right hand;
# the left is its mirror, palm -X), the thumb is toward -Z. In Blender that is +Z knuckles, +X palm, +Y thumb.
#   blender -b --python tools/art_kit/scripts/fp_fist.py -- <out dir>
import bpy, bmesh, math, sys, os
from mathutils import Vector

OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "assets/models/fp"
os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)


def tube(name, pts, radii):
    cu = bpy.data.curves.new(name, "CURVE"); cu.dimensions = "3D"
    cu.bevel_depth = 1.0; cu.bevel_resolution = 4; cu.use_fill_caps = True
    sp = cu.splines.new("POLY"); sp.points.add(len(pts) - 1)
    for i, (p, r) in enumerate(zip(pts, radii)):
        sp.points[i].co = (p[0], p[1], p[2], 1.0); sp.points[i].radius = r
    ob = bpy.data.objects.new(name, cu); bpy.context.scene.collection.objects.link(ob)
    return ob


parts = []
# the palm and back of the hand: a rounded block, a little domed on the back
bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.009, 0.0, 0.047))
palm = bpy.context.active_object; palm.scale = (0.04, 0.08, 0.088)
bpy.ops.object.transform_apply(scale=True)
bv = palm.modifiers.new("b", "BEVEL"); bv.width = 0.011; bv.segments = 4
parts.append(palm)
# four curled fingers: (thumb-side offset, width, length scale)
for n, (y, w, s) in enumerate([(0.027, 1.0, 1.0), (0.009, 1.05, 1.06), (-0.009, 1.0, 1.0), (-0.026, 0.85, 0.86)]):
    r = 0.023 * s; xc = 0.016; zc = 0.083 + 0.004 * (1 - s)
    pts = []; rad = []
    steps = 14
    for i in range(steps + 1):
        a = math.radians(180 - 245 * i / steps)       # from the knuckle top, over, down and into the palm
        pts.append((xc + r * math.cos(a) * 0.95, y * (1 - 0.06 * i / steps), zc + r * math.sin(a)))
        rad.append(0.0098 * w * (1.0 - 0.18 * i / steps))
    parts.append(tube("finger%d" % n, pts, rad))
# the inside of the curl is solid flesh, not a hollow
bpy.ops.mesh.primitive_uv_sphere_add(radius=1.0, location=(0.02, 0.0, 0.08))
fill = bpy.context.active_object; fill.scale = (0.018, 0.036, 0.018); parts.append(fill)
# the thumb, laid across the front of the first two fingers
parts.append(tube("thumb", [(0.004, 0.04, 0.022), (0.016, 0.043, 0.045), (0.03, 0.034, 0.066), (0.041, 0.02, 0.076),
                            (0.045, 0.006, 0.078)], [0.012, 0.012, 0.0112, 0.0102, 0.0094]))
# a short wrist stub so the fist meets the forearm without a gap
bpy.ops.mesh.primitive_cylinder_add(radius=0.022, depth=0.03, location=(0.0, 0.0, 0.004))
wr = bpy.context.active_object; wr.scale = (0.85, 1.25, 1.0); parts.append(wr)

for o in parts:
    bpy.context.view_layer.objects.active = o; o.select_set(True)
    if o.type == "CURVE": bpy.ops.object.convert(target="MESH")
    else: bpy.ops.object.convert(target="MESH")
    o.select_set(False)
for o in parts: o.select_set(True)
bpy.context.view_layer.objects.active = parts[0]
bpy.ops.object.join()
fist = bpy.context.active_object; fist.name = "fist_R"
# fuse the pieces into one skin, then smooth it and keep it light
rm = fist.modifiers.new("r", "REMESH"); rm.mode = "VOXEL"; rm.voxel_size = 0.0022
sm = fist.modifiers.new("s", "SMOOTH"); sm.factor = 0.6; sm.iterations = 6
dc = fist.modifiers.new("d", "DECIMATE"); dc.ratio = 0.22
for m in list(fist.modifiers): bpy.ops.object.modifier_apply(modifier=m.name)
bpy.ops.object.shade_smooth()
mat = bpy.data.materials.new("skin"); mat.diffuse_color = (0.85, 0.66, 0.55, 1); fist.data.materials.append(mat)
print("fist tris:", sum(len(p.vertices) - 2 for p in fist.data.polygons))


def export(ob, path):
    bpy.ops.object.select_all(action="DESELECT"); ob.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True, export_apply=True,
                              export_materials="EXPORT")


export(fist, os.path.join(OUT, "fist_R.glb"))
left = fist.copy(); left.data = fist.data.copy(); left.name = "fist_L"; bpy.context.scene.collection.objects.link(left)
bm = bmesh.new(); bm.from_mesh(left.data)
for v in bm.verts: v.co.x = -v.co.x
bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
bm.to_mesh(left.data); bm.free()
export(left, os.path.join(OUT, "fist_L.glb"))
# a look at it, for checking: four views
bpy.ops.object.select_all(action="DESELECT")
left.hide_render = True
scn = bpy.context.scene; scn.render.engine = "BLENDER_WORKBENCH"; scn.render.resolution_x = 480; scn.render.resolution_y = 480
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); scn.collection.objects.link(cam); scn.camera = cam
for i, (loc) in enumerate([(0.0, -0.25, 0.05), (0.25, 0.0, 0.05), (-0.25, 0.0, 0.05), (0.12, -0.12, 0.25)]):
    cam.location = loc
    d = Vector((0.015, 0, 0.05)) - Vector(loc); cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    scn.render.filepath = os.path.join(OUT, "_fist_view%d.png" % i)
    bpy.ops.render.render(write_still=True)
