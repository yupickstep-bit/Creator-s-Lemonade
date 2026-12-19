"""Showcase render of a v2 creature: bl/bin/python v2_show.py -- OUT.jpg file.glb clip:frame [clip:frame ...]
Warm torch key light, cool rim, dark stone floor; full figure per pose plus a head close-up (env CLOSE=0 to skip)."""
import bpy, sys, math, os
from mathutils import Vector
A = sys.argv[sys.argv.index("--") + 1:]; out, glb, poses = A[0], A[1], A[2:]
bpy.ops.wm.read_factory_settings(use_empty=True); S = bpy.context.scene
bpy.ops.import_scene.gltf(filepath=glb)
for o in list(S.objects):
    if o.name.startswith("Icosphere"): bpy.data.objects.remove(o)
rig = [o for o in S.objects if o.type == "ARMATURE"][0]
if rig.animation_data:
    for t in rig.animation_data.nla_tracks: t.mute = True
meshes = [o for o in S.objects if o.type == "MESH"]
def bounds():
    bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get(); lo = Vector((1e9,) * 3); hi = Vector((-1e9,) * 3)
    for o in meshes:
        ev = o.evaluated_get(dg)
        for v in ev.to_mesh().vertices: w = o.matrix_world @ v.co; lo = Vector(map(min, lo, w)); hi = Vector(map(max, hi, w))
        ev.to_mesh_clear()
    return lo, hi
w = bpy.data.worlds.new("w"); S.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.02, 0.02, 0.025, 1)
bpy.ops.mesh.primitive_plane_add(size=60); fl = bpy.context.object; fm = bpy.data.materials.new("floor"); fm.use_nodes = True
fm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.05, 0.045, 0.04, 1); fm.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.9; fl.data.materials.append(fm)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); S.collection.objects.link(cam); S.camera = cam
S.render.engine = "CYCLES"; S.cycles.samples = int(os.environ.get("SPP", "48")); S.cycles.use_denoising = True
try: S.cycles.denoiser = "OPENIMAGEDENOISE"
except Exception: pass
S.view_settings.view_transform = "AgX"; S.view_settings.look = "AgX - Punchy"
def light(kind, loc, energy, col, size=1.0):
    L = bpy.data.objects.new("l", bpy.data.lights.new("l", kind)); L.data.energy = energy; L.data.color = col; S.collection.objects.link(L); L.location = loc
    if kind == "AREA": L.data.size = size
    L.rotation_euler = (Vector((0, 0, 1)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler(); return L
lo, hi = bounds(); Hh = hi.z - lo.z
light("AREA", (-Hh * 0.9, -Hh * 1.2, Hh * 0.9), 90 * Hh * Hh, (1.0, 0.72, 0.45), Hh * 0.5)          # torch key
light("AREA", (Hh * 1.2, Hh * 0.8, Hh * 1.1), 70 * Hh * Hh, (0.55, 0.65, 1.0), Hh * 0.6)         # cool rim
light("AREA", (Hh * 1.0, -Hh * 1.4, Hh * 0.3), 15 * Hh * Hh, (0.9, 0.85, 0.8), Hh)                 # fill
frames = []
import subprocess
for i, p in enumerate(poses):
    clip, fr = p.split(":")
    act = bpy.data.actions.get(clip) or next((a for a in bpy.data.actions if a.name.split("_")[0] == clip or a.name.startswith(clip + "_")), None)
    if act is None: print("no clip", clip); continue
    rig.animation_data.action = act; S.frame_set(int(fr))
    lo, hi = bounds(); c = (lo + hi) / 2; Hh = hi.z - lo.z
    shots = [("full", c, max(Hh, max(hi.x - lo.x, hi.y - lo.y) * 0.95) * 1.12 * float(os.environ.get('WIDE', '1')), 0)]   # long bodies (dragons, pigs) fit in the portrait frame
    if os.environ.get("CLOSE", "1") == "1" and i == 0:
        hb = rig.pose.bones.get("head"); hp = rig.matrix_world @ hb.head if hb else Vector((c.x, c.y, lo.z + Hh * 0.88))
        shots.append(("head", hp + Vector((0, 0, Hh * 0.03)), Hh * 0.32, 1))
    for nm, tgt, size, k in shots:
        cam.data.lens = 70; dist = size / (2 * math.tan(cam.data.angle / 2)) * 1.05
        dirv = Vector((math.sin(math.radians(28)), -math.cos(math.radians(28)), 0.12)).normalized()
        cam.location = tgt + dirv * dist; cam.rotation_euler = (tgt - cam.location).to_track_quat("-Z", "Y").to_euler()
        S.render.resolution_x = 700; S.render.resolution_y = 900; f = f"/tmp/show_{i}_{nm}.png"; S.render.filepath = f; bpy.ops.render.render(write_still=True); frames.append(f)
subprocess.run(["python3", "-c", f"import cv2,numpy as np; ims=[cv2.imread(f) for f in {frames!r}]; cv2.imwrite('{out}', np.hstack(ims), [cv2.IMWRITE_JPEG_QUALITY, 88])"])
