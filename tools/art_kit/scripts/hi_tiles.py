"""Workbench tiles of b4v2/<id>_hi.npz from a three-quarter side view (one tile each), joined into one image."""
import bpy, sys, numpy as np, math
from mathutils import Vector
A = sys.argv[sys.argv.index("--") + 1:]; out = A.pop(0); tiles = []
import cv2
for i in A:
    bpy.ops.wm.read_factory_settings(use_empty=True); S = bpy.context.scene
    d = np.load(f"/home/claude/b4v2/{i}_hi.npz"); V = d["v"]; F = d["f"]; C = d["col"]
    me = bpy.data.meshes.new(i); me.from_pydata([(v[0], -v[2], v[1]) for v in V], [], F.tolist()); me.update()
    a = me.color_attributes.new("c", "FLOAT_COLOR", "POINT")
    cc = C[:, 0:1] * [0.55, 0.5, 0.45] + C[:, 1:2] * [0.75, 0.6, 0.35] + C[:, 2:3] * [0.25, 0.22, 0.2]; cc[d["eye"]] = [0.9, 0.1, 0.1]
    a.data.foreach_set("color", np.hstack([cc, np.ones((len(cc), 1))]).astype(np.float32).ravel())
    o = bpy.data.objects.new(i, me); S.collection.objects.link(o)
    for p in me.polygons: p.use_smooth = True
    lo = V.min(0); hi = V.max(0); c = (lo + hi) / 2; ext = float(np.max(hi - lo))
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); S.collection.objects.link(cam); S.camera = cam; cam.data.type = "ORTHO"; cam.data.ortho_scale = ext * 1.15
    az = math.radians(140); el = math.radians(14); dist = ext * 4
    tgt = Vector((c[0], -c[2], c[1])); cam.location = tgt + Vector((math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el) * -1, math.sin(el))) * dist
    cam.location = tgt + Vector((dist * math.sin(az) * math.cos(el), dist * math.cos(az) * math.cos(el), dist * math.sin(el)))
    cam.rotation_euler = (tgt - cam.location).to_track_quat("-Z", "Y").to_euler()
    S.render.engine = "BLENDER_WORKBENCH"; S.display.shading.color_type = "VERTEX"; S.display.shading.light = "STUDIO"; S.display.shading.show_cavity = True
    S.render.resolution_x = S.render.resolution_y = 420; S.render.filepath = f"/tmp/hit_{i}.png"; bpy.ops.render.render(write_still=True)
    im = cv2.imread(f"/tmp/hit_{i}.png"); cv2.putText(im, i, (6, 410), 0, 0.5, (240, 240, 240), 1, cv2.LINE_AA); tiles.append(im)
while len(tiles) % 4: tiles.append(np.zeros_like(tiles[0]))
cv2.imwrite(out, np.vstack([np.hstack(tiles[k:k + 4]) for k in range(0, len(tiles), 4)]))
