import bpy, sys, numpy as np
from mathutils import Vector
ids = sys.argv[sys.argv.index("--") + 1:]; out = ids.pop(0)
bpy.ops.wm.read_factory_settings(use_empty=True); S = bpy.context.scene; x = 0
for i in ids:
    d = np.load(f"/home/claude/b4/{i}_raw.npz"); V = d["v"]; F = d["f"]; C = d["col"]
    me = bpy.data.meshes.new(i); me.from_pydata([(v[0], -v[2], v[1]) for v in V], [], F.tolist()); me.update()
    a = me.color_attributes.new("c", "FLOAT_COLOR", "POINT")
    cc = C[:, 0:1] * [0.5, 0.45, 0.4] + C[:, 1:2] * [0.9, 0.4, 0.1] + C[:, 2:3] * [0.8, 0.78, 0.7]; cc[d["eye"]] = [1, 0.1, 0.1]
    a.data.foreach_set("color", np.hstack([cc, np.ones((len(cc), 1))]).astype(np.float32).ravel())
    o = bpy.data.objects.new(i, me); S.collection.objects.link(o); w = V[:, 0].max() - V[:, 0].min()
    o.location.x = x - V[:, 0].min(); x += w + 1.5
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); S.collection.objects.link(cam); S.camera = cam
cam.location = (x / 2, -x * 1.35, x * 0.3); cam.rotation_euler = (Vector((x / 2, 0, 3)) - cam.location).to_track_quat("-Z", "Y").to_euler(); cam.data.lens = 40
S.render.engine = "BLENDER_WORKBENCH"; S.display.shading.color_type = "VERTEX"; S.display.shading.light = "STUDIO"
S.render.resolution_x = 1800; S.render.resolution_y = 600; S.render.filepath = out; bpy.ops.render.render(write_still=True)
