import bpy, math, sys
D = "/home/claude/godot_pack/assets/models/gate/ore"; bpy.ops.wm.read_factory_settings(use_empty=True); S = bpy.context.scene
ores = ["iron", "silver", "mithril", "runestone", "adamant", "starmetal"]; suf = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else ""
for i, o in enumerate(ores):
    for j, st in enumerate(("full", "half", "spent")):
        bpy.ops.import_scene.gltf(filepath=f"{D}/{o}_{st}{suf}.glb"); ob = bpy.context.selected_objects[0]; ob.location = (i * 1.6, -j * 1.7, 0)
bpy.ops.mesh.primitive_plane_add(size=40, location=(4, -1.5, 0)); m = bpy.data.materials.new("f"); m.use_nodes = True; m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.03, 0.03, 0.035, 1); bpy.context.object.data.materials.append(m)
cam = bpy.data.cameras.new("c"); co = bpy.data.objects.new("c", cam); S.collection.objects.link(co); S.camera = co; cam.type = "ORTHO"; cam.ortho_scale = 10.2
co.location = (4.0, -9.5, 6.5); co.rotation_euler = (math.radians(52), 0, 0)
for loc, e, c in (((2, -8, 6), 600, (1, 0.75, 0.5)), ((9, 2, 4), 250, (0.5, 0.6, 1))):
    l = bpy.data.lights.new("l", "AREA"); l.energy = e; l.color = c; l.size = 4; lo = bpy.data.objects.new("l", l); S.collection.objects.link(lo); lo.location = loc
    lo.rotation_euler = (Vector := __import__("mathutils").Vector)((4, -1.7, 0.4)).__sub__(Vector(loc)).to_track_quat("-Z", "Y").to_euler()
S.world = bpy.data.worlds.new("w"); S.world.use_nodes = True; S.world.node_tree.nodes["Background"].inputs[0].default_value = (0.01, 0.01, 0.012, 1)
S.render.engine = "CYCLES"; S.cycles.samples = 40; S.cycles.use_denoising = True; S.render.resolution_x = 1500; S.render.resolution_y = 800; S.render.filepath = f"/home/claude/out/Ore_seams{suf}.jpg"; S.render.image_settings.file_format = "JPEG"
bpy.ops.render.render(write_still=True)
