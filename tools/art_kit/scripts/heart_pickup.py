"""The heart you pick up in the Depths (a fifth of your health back): a small puffed glass-red heart.

Our own model, built here (no source mesh): the classic heart curve swept front to back into a plump lens-shaped
solid that reads as a heart from any side, shaded smooth, in a deep red with a little glow so it shows in a dark
dungeon (metres, +Y up in the glb). About 0.22 m across. Replaces the flat 8x8-pixel sprite (owner's play-through, 22 Dec 2026).
Run: blender -b --python tools/art_kit/scripts/heart_pickup.py -- [out.glb]
"""
import math
import sys

import bpy

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "assets/models/props/heart_pickup.glb"
W = 0.22   # width in metres

bpy.ops.wm.read_factory_settings(use_empty=True)

# ---- the body: the classic heart curve swept round into a plump solid. For u from front to back the outline is the
# heart curve scaled by sin(u), at depth cos(u): a lens-shaped heart, smooth everywhere but its dip and point
# (Z up in Blender; the glTF export turns it to +Y up)
NU, NV = 26, 64
verts = []
for i in range(NU + 1):
    u = math.pi * i / NU
    for j in range(NV):
        v = math.tau * j / NV
        x = math.sin(u) * (15 * math.sin(v) - 4 * math.sin(3 * v))
        z = math.sin(u) * (15 * math.cos(v) - 5 * math.cos(2 * v) - 2 * math.cos(3 * v) - math.cos(4 * v))
        y = 7.0 * math.cos(u)
        verts.append((x, y, z))
faces = []
for i in range(NU):
    for j in range(NV):
        a0 = i * NV + j; a1 = i * NV + (j + 1) % NV
        faces.append((a0, a1, a1 + NV, a0 + NV))
me = bpy.data.meshes.new("heart")
me.from_pydata(verts, [], faces)
me.update()
ob = bpy.data.objects.new("heart", me)
bpy.context.scene.collection.objects.link(ob)
bpy.context.view_layer.objects.active = ob
ob.select_set(True)
# scale to W across, a little flatter front to back, centred on its middle
xs = [v.co.x for v in ob.data.vertices]
zs = [v.co.z for v in ob.data.vertices]
k = W / (max(xs) - min(xs))
cz = (max(zs) + min(zs)) / 2
for v in ob.data.vertices:
    v.co.x *= k
    v.co.y *= k
    v.co.z = (v.co.z - cz) * k
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.mesh.remove_doubles(threshold=0.0003)
bpy.ops.mesh.normals_make_consistent(inside=False)
bpy.ops.object.mode_set(mode="OBJECT")
bpy.ops.object.shade_smooth()

# ---- the look: deep red, glossy, a soft inner glow
m = bpy.data.materials.new("heart_red")
m.use_nodes = True
bs = m.node_tree.nodes["Principled BSDF"]
bs.inputs["Base Color"].default_value = (0.62, 0.035, 0.06, 1.0)
bs.inputs["Roughness"].default_value = 0.28
bs.inputs["Metallic"].default_value = 0.0
bs.inputs["Emission Color"].default_value = (0.9, 0.08, 0.12, 1.0)
bs.inputs["Emission Strength"].default_value = 0.35
ob.data.materials.append(m)
ob.name = "heart_pickup"

print("heart: %d verts, %.3f x %.3f x %.3f m" % (len(ob.data.vertices), *ob.dimensions))
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=False, export_apply=True)
