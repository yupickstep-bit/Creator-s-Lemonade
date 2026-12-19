"""19 character surfaces on balls at real scale, old tile + old colour (top) vs new tile + new colour (bottom),
shaded like the game: colour x mix(1, B*2, ak); roughness mix(r, G, rk); bump from R; metal where the game says."""
import bpy, sys, math
out = sys.argv[sys.argv.index("--") + 1]
bpy.ops.wm.read_factory_settings(use_empty=True)
S = bpy.context.scene
# name, tile metres, bump, metal, rk, ak, old colour, new colour (from the recoloured tables)
SURF = [("skin", .035, .5, 0, .6, .85, "#c8906a", "#c8906a"), ("hair", .1, 1.6, 0, .7, .85, "#4a2a14", "#4a2a14"),
        ("linen", .05, 1.1, 0, .75, .85, "#e8dcc0", "#a39d91"), ("wool", .08, 1.4, 0, .75, .85, "#3a6aa8", "#3e4a5b"),
        ("twill", .05, 1.0, 0, .75, .85, "#5a4a36", "#443c33"), ("burlap", .09, 1.6, 0, .75, .85, "#9a7a5a", "#6f6150"),
        ("gamb", .24, 2.4, 0, .75, .85, "#a89a7a", "#7c7564"), ("leather", .12, 1.2, 0, .8, .85, "#5a3e26", "#43372c"),
        ("dleather", .12, 1.3, 0, .8, .85, "#3a2a1c", "#2e2720"), ("mail", .07, 1.6, .6, .6, .7, "#5a5e64", "#4d4e51"),
        ("rmail", .07, 1.6, .55, .9, .55, "#6a5a4a", "#544b42"), ("plate", .3, .7, .9, .9, .85, "#9a9ea6", "#7e7f83"),
        ("rplate", .3, .9, .6, .9, .85, "#8a7a6a", "#686057"), ("gplate", .3, .7, .95, .9, .85, "#d8b060", "#988767"),
        ("fur", .14, 2.2, 0, .75, .85, "#6a5440", "#504538"), ("bone", .1, .9, 0, .75, .85, "#e8dcc0", "#e8dcc0"),
        ("hide", .22, 1.6, 0, .7, .85, "#8a8070", "#8a8070"), ("scales", .16, 1.8, 0, .8, .85, "#5a7a3a", "#5a7a3a"),
        ("chitin", .25, .8, 0, .9, .85, "#707070", "#707070")]
def srgb(h):
    h = h.lstrip("#"); c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c) + (1,)
def mat(d, name, s, bump, mt, rk, ak, col):
    m = bpy.data.materials.new(d + name); m.use_nodes = True; nt = m.node_tree; N = nt.nodes; L = nt.links; b = N["Principled BSDF"]
    tc = N.new("ShaderNodeTexCoord"); mp = N.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (1 / s,) * 3
    L.new(tc.outputs["Object"], mp.inputs[0])
    t = N.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(f"/home/claude/{d}/chars/t/{name}.webp"); t.image.colorspace_settings.name = "Non-Color"
    t.projection = "BOX"; t.projection_blend = 0.3; L.new(mp.outputs[0], t.inputs[0])
    sp = N.new("ShaderNodeSeparateColor"); L.new(t.outputs["Color"], sp.inputs[0])
    b2 = N.new("ShaderNodeMath"); b2.operation = "MULTIPLY"; b2.inputs[1].default_value = 2; L.new(sp.outputs[2], b2.inputs[0])
    mx = N.new("ShaderNodeMix"); mx.inputs[0].default_value = ak; mx.inputs[2].default_value = 1; L.new(b2.outputs[0], mx.inputs[3])
    cm = N.new("ShaderNodeMix"); cm.data_type = "RGBA"; cm.blend_type = "MULTIPLY"; cm.inputs[0].default_value = 1; cm.inputs[6].default_value = srgb(col)
    L.new(mx.outputs[0], cm.inputs[7]); L.new(cm.outputs[2], b.inputs["Base Color"])
    rm = N.new("ShaderNodeMix"); rm.inputs[0].default_value = rk; rm.inputs[2].default_value = 0.8; L.new(sp.outputs[1], rm.inputs[3]); L.new(rm.outputs[0], b.inputs["Roughness"])
    bp = N.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = min(1, 0.25 * bump); bp.inputs["Distance"].default_value = 0.002 * bump
    L.new(sp.outputs[0], bp.inputs["Height"]); L.new(bp.outputs[0], b.inputs["Normal"])
    b.inputs["Metallic"].default_value = mt
    return m
cols = 10
for i, (name, s, bump, mt, rk, ak, oc, nc) in enumerate(SURF):
    for row, (d, c) in enumerate((("tex_orig", oc), ("tex_new", nc))):
        x = (i % cols - (cols - 1) / 2) * 0.62; z = (1 - i // cols) * 1.45 + (0.62 if row == 0 else 0) - 0.4
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.26, segments=64, ring_count=32, location=(x, 0, z)); o = bpy.context.object
        bpy.ops.object.shade_smooth(); o.data.materials.append(mat(d, name, s, bump, mt, rk, ak, c))
bpy.ops.object.light_add(type="AREA", location=(-3, -4, 4)); L1 = bpy.context.object.data; L1.energy = 900; L1.size = 3; L1.color = (1, .88, .74)
bpy.ops.object.light_add(type="AREA", location=(4, -3, 1)); L2 = bpy.context.object.data; L2.energy = 350; L2.size = 3; L2.color = (.7, .8, 1)
bpy.ops.object.camera_add(location=(0, -9, 0.95), rotation=(math.radians(90), 0, 0)); S.camera = bpy.context.object; S.camera.data.type = "ORTHO"; S.camera.data.ortho_scale = 6.6
w = bpy.data.worlds.new("W"); S.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.06, 0.065, 0.08, 1)
S.render.engine = "CYCLES"; S.cycles.samples = 32; S.cycles.use_denoising = False; S.cycles.max_bounces = 3
S.view_settings.view_transform = "AgX"; S.render.resolution_x, S.render.resolution_y = 1600, 900
S.render.image_settings.file_format = "JPEG"; S.render.filepath = out
bpy.ops.render.render(write_still=True)
