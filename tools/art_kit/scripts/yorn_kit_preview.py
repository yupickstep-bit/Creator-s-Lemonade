import bpy, sys, os, math
from mathutils import Vector
A = sys.argv[sys.argv.index("--") + 1:]; out = A[0]; pieces = A[1:]
D = "/home/claude/godot_pack/assets/models/yorn/kit"; T = "/home/claude/godot_pack/assets/textures/yorn/kit"
bpy.ops.wm.read_factory_settings(use_empty=True); S = bpy.context.scene
x = 0.0
for p in pieces:
    bpy.ops.import_scene.gltf(filepath=f"{D}/{p}.glb")
    obs = [o for o in bpy.context.selected_objects if o.type == "MESH"]
    w = max(max(o.dimensions.x for o in obs), 4)
    for o in obs:
        o.location.x += x + w / 2
        for i, m in enumerate(o.data.materials):
            nm = m.name.split(".")[0]
            if not os.path.exists(f"{T}/{nm}/albedo.png"): continue
            m.use_nodes = True; nt = m.node_tree; b = nt.nodes["Principled BSDF"]
            tc = nt.nodes.new("ShaderNodeTexCoord"); mp = nt.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (0.5, 0.5, 0.5)
            nt.links.new(tc.outputs["Object"], mp.inputs[0])
            t = nt.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(f"{T}/{nm}/albedo.png"); t.projection = "BOX"; t.projection_blend = 0.3
            nt.links.new(mp.outputs[0], t.inputs[0]); nt.links.new(t.outputs[0], b.inputs["Base Color"]); b.inputs["Roughness"].default_value = 0.8
    x += w + 2
bpy.ops.mesh.primitive_plane_add(size=200, location=(x / 2, 0, 0)); g = bpy.context.object; gm = bpy.data.materials.new("g"); gm.use_nodes = True
gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.08, 0.075, 0.06, 1); g.data.materials.append(gm)
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); S.collection.objects.link(cam); S.camera = cam; cam.data.lens = 35
cam.location = (x / 2, -x * 0.75, x * 0.32); cam.rotation_euler = (Vector((x / 2, 0, 2)) - cam.location).to_track_quat("-Z", "Y").to_euler()
L = bpy.data.objects.new("l", bpy.data.lights.new("l", "SUN")); L.data.energy = 3.5; L.data.color = (1, 0.88, 0.75); S.collection.objects.link(L); L.rotation_euler = (0.9, 0.3, -0.6)
w = bpy.data.worlds.new("w"); S.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.25, 0.27, 0.32, 1)
S.render.engine = "CYCLES"; S.cycles.samples = 24; S.cycles.use_denoising = True; S.render.resolution_x = 1600; S.render.resolution_y = 600; S.render.filepath = out
bpy.ops.render.render(write_still=True)
