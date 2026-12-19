"""Before/after preview of one world material, rendered with the game's own recipe:
colour x light map (k=0.3 on high), normal map, spec map -> glossiness. Usage:
bl/bin/python preview_world.py -- KEY MODE(wall|floor|cut) OUTFILE"""
import bpy, sys
A = sys.argv[sys.argv.index("--") + 1:]; key, mode, out = A[:3]
TINT = tuple(float(x) for x in A[3].split(",")) if len(A) > 3 else None
ORIG, NEW = "/home/claude/tex_orig/blender/tex", "/home/claude/tex_new/blender/tex"
bpy.ops.wm.read_factory_settings(use_empty=True)
S = bpy.context.scene

def material(d, name):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; N = nt.nodes; L = nt.links; b = N["Principled BSDF"]
    def img(f, color):
        t = N.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(f"{d}/{f}.webp")
        t.image.colorspace_settings.name = "sRGB" if color else "Non-Color"; t.interpolation = "Cubic"; return t
    c, l, n, s = img("c", True), img("l", False), img("n", False), img("s", False)
    # f = 1 + 0.3 * (L/200*255/255... ) : L in [0,1] -> L*255/200
    mth = N.new("ShaderNodeMath"); mth.operation = "MULTIPLY_ADD"
    mth.inputs[1].default_value = 0.3 * 255 / 200; mth.inputs[2].default_value = 0.7
    L.new(l.outputs["Color"], mth.inputs[0])
    mul = N.new("ShaderNodeMix"); mul.data_type = "RGBA"; mul.blend_type = "MULTIPLY"; mul.inputs[0].default_value = 1
    L.new(c.outputs["Color"], mul.inputs[6]); L.new(mth.outputs[0], mul.inputs[7])
    if TINT:
        tn = N.new("ShaderNodeMix"); tn.data_type = "RGBA"; tn.blend_type = "MULTIPLY"; tn.inputs[0].default_value = 1
        tn.inputs[7].default_value = TINT + (1,); L.new(mul.outputs[2], tn.inputs[6]); L.new(tn.outputs[2], b.inputs["Base Color"])
    else:
        L.new(mul.outputs[2], b.inputs["Base Color"])
    inv = N.new("ShaderNodeMath"); inv.operation = "SUBTRACT"; inv.inputs[0].default_value = 0.95
    L.new(s.outputs["Color"], inv.inputs[1]); L.new(inv.outputs[0], b.inputs["Roughness"])
    nm = N.new("ShaderNodeNormalMap"); L.new(n.outputs["Color"], nm.inputs["Color"]); L.new(nm.outputs[0], b.inputs["Normal"])
    if mode == "cut":
        L.new(c.outputs["Alpha"], b.inputs["Alpha"])
    import os
    if os.path.exists(f"{d}/g.webp"):
        g = img("g", True); L.new(g.outputs["Color"], b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = 1.2
    return m

def panel(mat, x):
    if mode == "floor":
        bpy.ops.mesh.primitive_plane_add(size=2, location=(x, 0, 0))
    else:
        bpy.ops.mesh.primitive_plane_add(size=2, location=(x, 0, 1), rotation=(1.5708, 0, 0))
    o = bpy.context.object
    for lp in o.data.uv_layers.active.data: lp.uv = (lp.uv[0] * 2, lp.uv[1] * 2)
    o.data.materials.append(mat); return o

panel(material(ORIG + "/" + key, "old"), -1.1)
panel(material(NEW + "/" + key, "new"), 1.1)

def light(t, loc, e, col, size=0.3):
    bpy.ops.object.light_add(type=t, location=loc); L = bpy.context.object.data; L.energy = e; L.color = col
    if t == "AREA": L.size = size
    return bpy.context.object
if mode == "floor":
    light("AREA", (-3, -2.5, 1.2), 260, (1, .78, .55), 1.0); light("AREA", (2, 3, 4), 140, (.7, .78, 1), 4)
    cam_loc, aim = (0, -3.6, 2.4), (0, 0.2, 0)
else:
    light("AREA", (-3.2, -1.2, 2.4), 300, (1, .78, .55), 1.0); light("AREA", (2, -4, 3), 160, (.7, .78, 1), 4)
    cam_loc, aim = (0, -4.6, 1.0), (0, 0, 1)
bpy.ops.object.camera_add(location=cam_loc); cam = bpy.context.object; S.camera = cam; cam.data.lens = 34
e = bpy.data.objects.new("aim", None); S.collection.objects.link(e); e.location = aim
c = cam.constraints.new("TRACK_TO"); c.target = e
w = bpy.data.worlds.new("W"); S.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.04, 0.045, 0.06, 1) if mode != "cut" else (0.25, 0.27, 0.3, 1)
S.render.engine = "CYCLES"; S.cycles.samples = 20; S.cycles.use_denoising = False; S.cycles.max_bounces = 2
S.view_settings.view_transform = "AgX"; S.render.film_transparent = False
S.render.resolution_x, S.render.resolution_y = 1100, 560
S.render.image_settings.file_format = "JPEG"; S.render.filepath = out
bpy.ops.render.render(write_still=True)
