"""Quick clay renders of .npz meshes (Y-up): bl/bin/python render_npz.py -- OUT.jpg a.npz [b.npz ...]  (env VIEWS=0,90 ZOOM=head)"""
import bpy, sys, math, os, numpy as np
A = sys.argv[sys.argv.index("--") + 1:]; out, files = A[0], A[1:]
views = [float(x) for x in os.environ.get("VIEWS", "0,90").split(",")]; zoom = os.environ.get("ZOOM", "")
bpy.ops.wm.read_factory_settings(use_empty=True); S = bpy.context.scene
mat = bpy.data.materials.new("c"); mat.use_nodes = True; mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.62, 0.48, 0.4, 1)
gap = 0.35 if zoom == "head" else 1.3; i = 0
# OVERLAY=1: every file drawn at the same place (body + clothes); COLS="r,g,b;r,g,b" per file
over = os.environ.get("OVERLAY"); cols = [tuple(float(c) for c in x.split(",")) for x in os.environ.get("COLS", "").split(";") if x]
for fi, f in enumerate(files):
    d = np.load(f); V, F = d["v"], d["f"]
    for ang in views:
        me = bpy.data.meshes.new("m"); me.from_pydata([(x, -z, y) for x, y, z in V.tolist()], [], F[:, ::-1].tolist())
        for p in me.polygons: p.use_smooth = True
        o = bpy.data.objects.new("o", me); S.collection.objects.link(o)
        mm = mat
        if fi < len(cols): mm = bpy.data.materials.new("c%d" % fi); mm.use_nodes = True; mm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*cols[fi], 1)
        o.data.materials.append(mm)
        o.rotation_euler[2] = math.radians(ang); o.location.x = (views.index(ang) if over else i) * gap; i += 1
bpy.ops.object.light_add(type="AREA", location=(-2, -4, 3)); bpy.context.object.data.energy = 900; bpy.context.object.data.size = 3
bpy.ops.object.light_add(type="AREA", location=(3, -2, 1.5)); bpy.context.object.data.energy = 300; bpy.context.object.data.size = 2
n_ = len(views) if over else i; i = n_
bpy.ops.object.camera_add(location=((i - 1) * gap / 2, -10, 1.64 if zoom == "head" else 0.9), rotation=(math.radians(90), 0, 0)); S.camera = bpy.context.object
S.camera.data.type = "ORTHO"; S.camera.data.ortho_scale = max(i * gap, 0.3 if zoom == "head" else 1.9)
if os.environ.get("FIT"):      # fit everything (creatures)
    import mathutils
    pts = [o.matrix_world @ mathutils.Vector(c) for o in S.objects if o.type == "MESH" for c in o.bound_box]
    lo = [min(p[k] for p in pts) for k in range(3)]; hi = [max(p[k] for p in pts) for k in range(3)]
    S.camera.location = ((lo[0] + hi[0]) / 2, -20, (lo[2] + hi[2]) / 2); S.camera.data.ortho_scale = max(hi[0] - lo[0], (hi[2] - lo[2]) * 1.6) * 1.08
    S.render.resolution_x = 1600; S.render.resolution_y = 1000
S.render.engine = "BLENDER_WORKBENCH" if os.environ.get("FAST") else "CYCLES"; S.cycles.samples = 16; S.cycles.use_denoising = False
if not os.environ.get("FIT"): S.render.resolution_x = 1600; S.render.resolution_y = int(1600 * (0.3 if zoom == "head" else 1.9) / S.camera.data.ortho_scale) if i * gap > 1.9 else 1000
S.view_settings.view_transform = "AgX"; S.render.filepath = out; S.render.image_settings.file_format = "JPEG"; bpy.ops.render.render(write_still=True)
