"""before/after of bark, cactus, crystal on simple shapes, tinted like the game does (map x vertex colour x boost)"""
import bpy, sys, math
out = sys.argv[sys.argv.index("--") + 1]
bpy.ops.wm.read_factory_settings(use_empty=True)
S = bpy.context.scene
ITEMS = [("bark", (0.42, 0.3, 0.2), 1.55, "cyl", 3), ("cactus", (0.35, 0.5, 0.25), 1.5, "cyl", 1), ("crystal", (0.5, 0.7, 1.0), 1.35, "ico", 1)]

def mat(d, k, tint, boost, rep):
    m = bpy.data.materials.new(d + k); m.use_nodes = True; nt = m.node_tree; N = nt.nodes; L = nt.links; b = N["Principled BSDF"]
    tc = N.new("ShaderNodeTexCoord"); mp = N.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (rep, rep, 1)
    L.new(tc.outputs["UV"], mp.inputs[0])
    t = N.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(f"/home/claude/{d}/nature/{k}/l.webp"); L.new(mp.outputs[0], t.inputs[0])
    n = N.new("ShaderNodeTexImage"); n.image = bpy.data.images.load(f"/home/claude/{d}/nature/{k}/n.webp"); n.image.colorspace_settings.name = "Non-Color"; L.new(mp.outputs[0], n.inputs[0])
    mu = N.new("ShaderNodeMix"); mu.data_type = "RGBA"; mu.blend_type = "MULTIPLY"; mu.inputs[0].default_value = 1
    mu.inputs[7].default_value = tuple(c * boost for c in tint) + (1,)
    L.new(t.outputs["Color"], mu.inputs[6]); L.new(mu.outputs[2], b.inputs["Base Color"])
    nm = N.new("ShaderNodeNormalMap"); L.new(n.outputs["Color"], nm.inputs["Color"]); L.new(nm.outputs[0], b.inputs["Normal"])
    b.inputs["Roughness"].default_value = 0.35 if k == "crystal" else 0.8
    return m

for row, (k, tint, boost, shape, rep) in enumerate(ITEMS):
    for col, d in enumerate(("tex_orig", "tex_new")):
        x = (row - 1) * 2.4 + (col - 0.5) * 1.05;
        if shape == "cyl":
            bpy.ops.mesh.primitive_cylinder_add(vertices=64, radius=0.42, depth=2.2, location=(x, 0, 1.1))
        else:
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.55, location=(x, 0, 0.9)); bpy.context.object.scale = (0.8, 0.8, 1.7)
        o = bpy.context.object
        bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.uv.cylinder_project() if shape == "cyl" else bpy.ops.uv.smart_project(); bpy.ops.object.mode_set(mode="OBJECT")
        if shape == "cyl": bpy.ops.object.shade_smooth()
        o.data.materials.append(mat(d, k, tint, boost, rep))
bpy.ops.object.light_add(type="AREA", location=(-3, -4, 4)); L1 = bpy.context.object.data; L1.energy = 900; L1.size = 3; L1.color = (1, .85, .7)
bpy.ops.object.light_add(type="AREA", location=(4, -2, 3)); L2 = bpy.context.object.data; L2.energy = 300; L2.size = 4; L2.color = (.7, .8, 1)
bpy.ops.object.camera_add(location=(0, -8.5, 1.4), rotation=(math.radians(88), 0, 0)); S.camera = bpy.context.object; S.camera.data.lens = 38
w = bpy.data.worlds.new("W"); S.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.05, 0.055, 0.07, 1)
S.render.engine = "CYCLES"; S.cycles.samples = 24; S.cycles.use_denoising = False; S.cycles.max_bounces = 3
S.view_settings.view_transform = "AgX"; S.render.resolution_x, S.render.resolution_y = 1280, 600
S.render.image_settings.file_format = "JPEG"; S.render.filepath = out
bpy.ops.render.render(write_still=True)
