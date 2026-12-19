"""Preview downloaded Objaverse GLBs (untrusted data, imported only): bl/bin/python oj_preview.py -- OUT.jpg file.glb
Renders a 3/4 view with the model's own materials, fitted to frame; prints mesh/bone/animation counts."""
import bpy, sys, math
from mathutils import Vector
A = sys.argv[sys.argv.index("--") + 1:]; out, glb = A[0], A[1]
bpy.ops.wm.read_factory_settings(use_empty=True); S = bpy.context.scene
try:
    bpy.ops.import_scene.gltf(filepath=glb)
except Exception as e:
    print("IMPORTFAIL", e); sys.exit(0)
for o in list(S.objects):
    if o.name.startswith("Icosphere"): bpy.data.objects.remove(o)
meshes = [o for o in S.objects if o.type == "MESH"]
if not meshes: print("NOMESH"); sys.exit(0)
bpy.context.view_layer.update()
lo = Vector((1e9,) * 3); hi = Vector((-1e9,) * 3); tris = 0
dg = bpy.context.evaluated_depsgraph_get()
for o in meshes:
    for c in o.bound_box:
        w = o.matrix_world @ Vector(c); lo = Vector(map(min, lo, w)); hi = Vector(map(max, hi, w))
    tris += sum(len(p.vertices) - 2 for p in o.data.polygons)
arms = [o for o in S.objects if o.type == "ARMATURE"]
print("INFO tris", tris, "bones", sum(len(a.data.bones) for a in arms), "actions", len(bpy.data.actions), "size", tuple(round(x, 2) for x in (hi - lo)))
ctr = (lo + hi) / 2; R = max((hi - lo).length / 2, 1e-3)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); S.collection.objects.link(cam); S.camera = cam
cam.data.lens = 50; d = R * 2.6
cam.location = ctr + Vector((d * math.sin(math.radians(35)), -d * math.cos(math.radians(35)), R * 0.35))
cam.rotation_euler = (ctr - cam.location).to_track_quat("-Z", "Y").to_euler()
cam.data.clip_end = d * 10; cam.data.clip_start = d / 1000
for loc, e in (((1, -1, 1.5), 3.5), ((-1.5, 0.5, 0.8), 1.5)):
    L = bpy.data.objects.new("l", bpy.data.lights.new("l", "SUN")); L.data.energy = e; S.collection.objects.link(L)
    L.rotation_euler = (-Vector(loc)).to_track_quat("-Z", "Y").to_euler()
w = bpy.data.worlds.new("w"); S.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.08, 0.08, 0.09, 1)
S.render.engine = "CYCLES"; S.cycles.samples = 12; S.cycles.max_bounces = 3; S.cycles.use_denoising = False
S.render.resolution_x = S.render.resolution_y = 420; S.render.filepath = out; S.render.image_settings.file_format = "JPEG"
bpy.ops.render.render(write_still=True)
