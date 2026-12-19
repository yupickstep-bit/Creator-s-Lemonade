"""Render a lineup of character meshes (from bodies.mjs JSON) with their vertex colours.
Usage: bl/bin/python render_bodies.py -- IN.json OUT.jpg [IN2.json]  (two files: top row old, bottom row new)"""
import bpy, sys, json, math
A = sys.argv[sys.argv.index("--") + 1:]; CLOSE = "--close" in A; HEADS = "--heads" in A; FULL = "--full" in A; A = [a for a in A if a not in ("--close", "--heads", "--full")]; files = [A[0]] + A[2:3]; out = A[1]
bpy.ops.wm.read_factory_settings(use_empty=True); S = bpy.context.scene
mat = bpy.data.materials.new("vc"); mat.use_nodes = True; N = mat.node_tree.nodes; L = mat.node_tree.links; b = N["Principled BSDF"]
vc = N.new("ShaderNodeVertexColor"); vc.layer_name = "Col"; L.new(vc.outputs["Color"], b.inputs["Base Color"]); b.inputs["Roughness"].default_value = 0.7
rows = [json.load(open(f)) for f in files]
kinds = [k for k in rows[0] if "p" in rows[0][k]]
n = len(kinds); dx = 0.95
for ri, data in enumerate(rows):
    for i, k in enumerate(kinds):
        d = data.get(k)
        if not d or "p" not in d: continue
        P, C, I = d["p"], d["c"], d["i"]
        me = bpy.data.meshes.new(k)
        verts = [(P[j * 3], -P[j * 3 + 2], P[j * 3 + 1]) for j in range(len(P) // 3)]
        me.from_pydata(verts, [], [(I[j], I[j + 1], I[j + 2]) for j in range(0, len(I), 3)])
        ca = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        for j in range(len(verts)): ca.data[j].color = (C[j * 3] ** 2.2, C[j * 3 + 1] ** 2.2, C[j * 3 + 2] ** 2.2, 1)
        for pg in me.polygons: pg.use_smooth = True
        EYES = data[k].get("eyes") or []
        o = bpy.data.objects.new(k, me); S.collection.objects.link(o); o.data.materials.append(mat)
        if CLOSE: o.location = ((i * len(rows) + ri - (n * len(rows) - 1) / 2) * 0.55, 0, 0); o.rotation_euler[2] = math.radians(-15)
        else: o.location = ((i - (n - 1) / 2) * dx, 0, (len(rows) - 1 - ri) * 2.05); o.rotation_euler[2] = math.radians(-20)
        if FULL: o.location = ((i - (n - 1) / 2) * 1.05, 0, 0); o.rotation_euler[2] = math.radians(-25)
        if HEADS and EYES: o.location[2] += 1.666 - EYES[0][1]
        for e in EYES:   # the game's eyeballs (white, coloured iris)
            bpy.ops.mesh.primitive_uv_sphere_add(radius=data[k]["er"] * 0.97, location=(e[0], -e[2], e[1])); eo = bpy.context.object; eo.parent = o
            em = bpy.data.materials.new("e"); em.use_nodes = True; bs = em.node_tree.nodes["Principled BSDF"]; bs.inputs["Base Color"].default_value = (0.7, 0.66, 0.6, 1); eo.data.materials.append(em)
            ir = data[k].get("iris") or "#402010"; rgb = [int(ir[q:q + 2], 16) / 255 for q in (1, 3, 5)]
            bpy.ops.mesh.primitive_uv_sphere_add(radius=data[k]["er"] * 0.55, location=(e[0], -e[2] - data[k]["er"] * 0.62, e[1])); io = bpy.context.object; io.parent = o
            im = bpy.data.materials.new("i"); im.use_nodes = True; im.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*[c ** 2.2 for c in rgb], 1); io.data.materials.append(im)
bpy.ops.object.light_add(type="AREA", location=(-3, -5, 5)); l = bpy.context.object.data; l.energy = 1600; l.size = 4; l.color = (1, .93, .85)
bpy.ops.object.light_add(type="AREA", location=(5, -2, 2)); l = bpy.context.object.data; l.energy = 500; l.size = 3; l.color = (.75, .82, 1)
H = 2.05 * len(rows)
bpy.ops.object.camera_add(location=(0, -12, H / 2 - 0.1), rotation=(math.radians(90), 0, 0)); S.camera = bpy.context.object
S.camera.data.type = "ORTHO"; S.camera.data.ortho_scale = max(n * dx + 0.3, H * 1.7)
if CLOSE:   # head-and-hands close-up of the first rows: frame chest up
    S.camera.location = (0, -12, 1.36); S.camera.data.ortho_scale = n * len(rows) * 0.55 + 0.1; H = S.camera.data.ortho_scale * 0.42
    if HEADS: S.camera.location = (0, -12, 1.62); S.camera.data.ortho_scale = n * len(rows) * 0.55 + 0.05; H = S.camera.data.ortho_scale * 0.2
w = bpy.data.worlds.new("W"); S.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.08, 0.085, 0.1, 1)
S.render.engine = "CYCLES"; S.cycles.samples = 24; S.cycles.use_denoising = False; S.cycles.max_bounces = 3
if FULL: S.camera.location = (0, -12, 1.32); S.camera.data.ortho_scale = max(n * 1.05, 2.75); H = 2.75
S.view_settings.view_transform = "AgX"; S.render.resolution_x = 1600; S.render.resolution_y = int(1600 * H / S.camera.data.ortho_scale)
S.render.image_settings.file_format = "JPEG"; S.render.filepath = out
bpy.ops.render.render(write_still=True)
