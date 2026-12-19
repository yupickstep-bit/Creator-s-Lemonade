"""render the material icon shapes grey (with alpha) and export each as a small .glb: bl/bin/python icon_render.py -- [shape ...]"""
import bpy, sys, os, math, numpy as np
from mathutils import Vector, Euler
A = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
D = "/home/claude/b4v2/icons"; G = "/home/claude/godot_pack/assets/models/items/materials"; os.makedirs(G, exist_ok=True)
names = A or [f[:-4] for f in sorted(os.listdir(D)) if f.endswith(".npz")]
ROT = {"log": (0.3, 0.5, 0.35), "ingot": (0.5, 0.3, 0.25), "bone": (0.3, 0.2, 0.5), "thorn": (0.2, 0.3, 0.1), "feather": (0.1, 0.4, -0.5), "leaf": (0.2, 0.3, -0.4),
       "horn": (0.2, 0.4, 0.2), "pelt": (0.9, 0.0, 0.2), "ring": (0.6, 0.2, 0.3), "flower": (0.4, 0.0, 0.2), "coil": (0.3, 0.3, 0.0)}
for n in names:
    bpy.ops.wm.read_factory_settings(use_empty=True); S = bpy.context.scene
    d = np.load(f"{D}/{n}.npz"); V, F = d["v"], d["f"]
    me = bpy.data.meshes.new(n); me.from_pydata([(v[0], -v[2], v[1]) for v in V], [], F.tolist()); me.update()
    ob = bpy.data.objects.new(n, me); S.collection.objects.link(ob)
    for p in me.polygons: p.use_smooth = n not in ("gem", "shard", "ingot")
    ob.rotation_euler = Euler(ROT.get(n, (0.35, 0.3, 0.4)))
    mt = bpy.data.materials.new(n); mt.use_nodes = True; b = mt.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (0.62, 0.62, 0.62, 1); b.inputs["Roughness"].default_value = 0.15 if n in ("gem", "shard", "mote", "blob") else (0.35 if n in ("ingot", "ring", "nugget") else 0.6)
    b.inputs["Metallic"].default_value = 1.0 if n in ("ingot", "ring", "nugget") else 0.0; me.materials.append(mt)
    # export a light game model of the shape
    dec = ob.modifiers.new("d", "DECIMATE"); dec.ratio = min(1.0, 1500 / len(me.polygons))
    for o in S.objects: o.select_set(o == ob)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.gltf(filepath=f"{G}/{n}.glb", export_format="GLB", use_selection=True, export_apply=True)
    ob.modifiers.remove(dec)
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); S.collection.objects.link(cam); S.camera = cam; cam.data.type = "ORTHO"; cam.data.ortho_scale = 1.35
    cam.location = (0, -5, 0); cam.rotation_euler = (math.pi / 2, 0, 0)
    for loc, e, c in (((-2, -3, 3), 5.0, (1, 0.96, 0.9)), ((3, 2, 2), 6.0, (0.85, 0.9, 1.0)), ((0, -4, -1), 1.2, (1, 1, 1))):
        L = bpy.data.objects.new("l", bpy.data.lights.new("l", "SUN")); L.data.energy = e; L.data.color = c; S.collection.objects.link(L)
        L.rotation_euler = (-Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    w = bpy.data.worlds.new("w"); S.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.25, 0.25, 0.27, 1)
    S.render.engine = "CYCLES"; S.cycles.samples = 24; S.cycles.use_denoising = True; S.render.film_transparent = True
    S.render.resolution_x = S.render.resolution_y = 256; S.render.image_settings.file_format = "PNG"; S.render.image_settings.color_mode = "RGBA"
    S.view_settings.view_transform = "Standard"
    S.render.filepath = f"{D}/{n}.png"; bpy.ops.render.render(write_still=True); print("icon", n, flush=True)
