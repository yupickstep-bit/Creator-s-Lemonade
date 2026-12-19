"""Render .glb models from the Godot pack with their real textures (medium tier) for previews.
bl/bin/python render_glb.py -- OUT.jpg season name1 name2 ...   (models from assets/models/nature)"""
import bpy, sys, math, os
A = sys.argv[sys.argv.index("--") + 1:]; out, season, names = A[0], A[1], A[2:]
PK = "/home/claude/godot_pack/assets"
bpy.ops.wm.read_factory_settings(use_empty=True); S = bpy.context.scene
TEX = {"leaves": f"nature/leaves_{season}", "crop": f"nature/leaves_{season}", "bark_oak": "nature/bark_oak", "bark_pine": "nature/bark_pine", "bark_dead": "nature/bark_dead",
       "bark_birch": "nature/bark_birch", "moss_bark": "nature/moss_bark", "rock": "world/cliff_rock", "cactus": None, "crystal": None}
def tex_mat(m):
    key = m.name.split(".")[0]; t = TEX.get(key)
    nt = m.node_tree; b = nt.nodes["Principled BSDF"]
    if key == "crystal":
        b.inputs["Base Color"].default_value = (0.3, 0.55, 0.95, 1); b.inputs["Emission Color"].default_value = (0.3, 0.6, 1, 1); b.inputs["Emission Strength"].default_value = 3; b.inputs["Roughness"].default_value = 0.1; return
    if key == "cactus":
        b.inputs["Base Color"].default_value = (0.12, 0.22, 0.09, 1); b.inputs["Roughness"].default_value = 0.6; return
    if not t: return
    im = bpy.data.images.load(f"{PK}/textures/{t}/medium/albedo.webp", check_existing=True)
    tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = im
    uv = nt.nodes.new("ShaderNodeUVMap")
    if key in ("rock",):
        tc = nt.nodes.new("ShaderNodeTexCoord"); mp = nt.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (0.4, 0.4, 0.4)
        nt.links.new(tc.outputs["Object"], mp.inputs["Vector"]); nt.links.new(mp.outputs["Vector"], tn.inputs["Vector"]); tn.projection = "BOX"; tn.projection_blend = 0.3
    nt.links.new(tn.outputs["Color"], b.inputs["Base Color"])
    if key in ("leaves", "crop"):
        nt.links.new(tn.outputs["Alpha"], b.inputs["Alpha"]); b.inputs["Subsurface Weight"].default_value = 0.0
for i, nm in enumerate(names):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=f"{PK}/models/nature/{nm}.glb")
    new = [o for o in bpy.data.objects if o not in before]
    for o in new:
        if o.name.endswith("-colonly"): o.hide_render = True
        o.location.x += (i - (len(names) - 1) / 2) * float(os.environ.get("GAP", "8"))
for m in bpy.data.materials:
    if m.use_nodes: tex_mat(m)
w = bpy.data.worlds.new("w"); S.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.35, 0.42, 0.52, 1); w.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.9
bpy.ops.object.light_add(type="SUN", rotation=(math.radians(50), math.radians(10), math.radians(35))); bpy.context.object.data.energy = 3.5
bpy.ops.mesh.primitive_plane_add(size=200); g = bpy.context.object; gm = bpy.data.materials.new("g"); gm.use_nodes = True; gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.08, 0.08, 0.06, 1); g.data.materials.append(gm)
H = float(os.environ.get("CAMH", "7")); W = max(len(names) * float(os.environ.get("GAP", "8")), H * 1.6)
bpy.ops.object.camera_add(location=(0, -40, H * 0.55), rotation=(math.radians(88), 0, 0)); S.camera = bpy.context.object
S.camera.data.type = "ORTHO"; S.camera.data.ortho_scale = W
S.render.engine = "CYCLES"; S.cycles.samples = 24; S.cycles.transparent_max_bounces = 128; S.cycles.use_denoising = False; S.render.resolution_x = 1600; S.render.resolution_y = int(1600 * H * 1.15 / W) if W else 600
S.view_settings.view_transform = "AgX"; S.render.filepath = out; S.render.image_settings.file_format = "JPEG"
bpy.ops.render.render(write_still=True)
