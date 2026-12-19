import bpy, sys
D = sys.argv[sys.argv.index("--") + 1]
bpy.ops.wm.read_factory_settings(use_empty=True)
s = bpy.context.scene

# floor: 3x3 tiles of the 1.8 m texture, the way a game would repeat it
bpy.ops.mesh.primitive_plane_add(size=5.4)
fl = bpy.context.object
for l in fl.data.uv_layers.active.data:
    l.uv = (l.uv[0] * 3, l.uv[1] * 3)

m = bpy.data.materials.new("M_DungeonFloor"); m.use_nodes = True
nt = m.node_tree; N = nt.nodes; L = nt.links; b = N["Principled BSDF"]
def img(name, color):
    t = N.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(f"{D}/T_DungeonFloor_{name}.png")
    t.image.colorspace_settings.name = "sRGB" if color else "Non-Color"; return t
bc = img("BaseColor", True); orm = img("ORM", False); nm = img("Normal", False)
sep = N.new("ShaderNodeSeparateColor"); L.new(orm.outputs["Color"], sep.inputs[0])
L.new(bc.outputs["Color"], b.inputs["Base Color"])
L.new(sep.outputs[1], b.inputs["Roughness"]); L.new(sep.outputs[2], b.inputs["Metallic"])
nmap = N.new("ShaderNodeNormalMap"); L.new(nm.outputs["Color"], nmap.inputs["Color"])
L.new(nmap.outputs["Normal"], b.inputs["Normal"])
fl.data.materials.append(m)

# torch light low and warm, cold fill from above: dungeon mood
bpy.ops.object.light_add(type="POINT", location=(1.6, 0.6, 0.45))
t = bpy.context.object.data; t.energy = 160; t.color = (1.0, 0.55, 0.25); t.shadow_soft_size = 0.05
bpy.ops.object.light_add(type="AREA", location=(-1.5, 2.5, 4))
f = bpy.context.object.data; f.energy = 90; f.color = (0.55, 0.65, 1.0); f.size = 3
w = bpy.data.worlds.new("W"); s.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.004, 0.005, 0.007, 1)

bpy.ops.object.camera_add(location=(-1.2, -3.0, 1.35))
cam = bpy.context.object; s.camera = cam; cam.data.lens = 30
tr = cam.constraints.new("TRACK_TO"); e = bpy.data.objects.new("aim", None)
s.collection.objects.link(e); e.location = (0.3, 0.3, 0); tr.target = e

s.render.engine = "CYCLES"; s.cycles.samples = 48; s.cycles.use_denoising = False
s.cycles.max_bounces = 3
s.view_settings.view_transform = "AgX"
s.render.resolution_x, s.render.resolution_y = 1280, 720
s.render.image_settings.file_format = "JPEG"; s.render.filepath = f"{D}/../preview_floor.jpg"
bpy.ops.render.render(write_still=True)
