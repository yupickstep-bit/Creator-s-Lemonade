"""Close-up renders of sculpt meshes (.npz from sculpt_heads.py, or decimated .json). Usage:
bl/bin/python render_sculpt.py -- OUT.jpg name1 [name2 ...]   (names under chars/sculpt_raw/*.npz or chars/sculpt/*.json)"""
import bpy, sys, math, json, os, numpy as np
A = sys.argv[sys.argv.index("--") + 1:]; out, names = A[0], A[1:]
VIEWS = None
if names and names[0].startswith("views="): VIEWS = [float(x) for x in names[0][6:].split(",")]; names = [n for n in names[1:] for _ in VIEWS]
bpy.ops.wm.read_factory_settings(use_empty=True); S = bpy.context.scene
mat = bpy.data.materials.new("skin"); mat.use_nodes = True; b = mat.node_tree.nodes["Principled BSDF"]
b.inputs["Base Color"].default_value = (0.55, 0.38, 0.3, 1); b.inputs["Roughness"].default_value = 0.6
b.inputs["Subsurface Weight"].default_value = 0.15
for i, nm in enumerate(names):
    if os.path.exists(f"/home/claude/chars/sculpt/{nm}.json"):
        d = json.load(open(f"/home/claude/chars/sculpt/{nm}.json")); V = np.array(d["p"], np.float32).reshape(-1, 3); F = np.array(d["i"]).reshape(-1, 3)
    else:
        d = np.load(f"/home/claude/chars/sculpt_raw/{nm}.npz"); V, F = d["v"], d["f"]
    c = V.mean(0); V = V - c
    me = bpy.data.meshes.new(nm); me.from_pydata([(v[0], -v[2], v[1]) for v in V], [], [tuple(f[::-1]) for f in F])
    for p in me.polygons: p.use_smooth = True
    o = bpy.data.objects.new(nm, me); S.collection.objects.link(o); o.data.materials.append(mat)
    o.location = ((i - (len(names) - 1) / 2) * 0.26, 0, 0); o.rotation_euler[2] = math.radians(VIEWS[i % len(VIEWS)] if VIEWS else (-25 if "hand" not in nm else 70))
    if "hand" not in nm:   # the game's eyeballs, for judging the sockets and lids
        em = bpy.data.materials.new("eye"); em.use_nodes = True; em.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.75, 0.72, 0.68, 1)
        for sx in (1, -1):
            e = np.array([0.031 * sx, 1.666, 0.068]) - c
            bpy.ops.mesh.primitive_uv_sphere_add(radius=0.0128, location=(e[0], -e[2], e[1])); eo = bpy.context.object; eo.data.materials.append(em)
            eo.parent = o
bpy.ops.object.light_add(type="AREA", location=(-0.6, -1.2, 0.8)); l = bpy.context.object.data; l.energy = 60; l.size = 0.8; l.color = (1, .93, .85)
bpy.ops.object.light_add(type="AREA", location=(0.8, -0.6, 0.2)); l = bpy.context.object.data; l.energy = 20; l.size = 0.6; l.color = (.75, .82, 1)
bpy.ops.object.camera_add(location=(0, -3, 0), rotation=(math.radians(90), 0, 0)); S.camera = bpy.context.object
S.camera.data.type = "ORTHO"; S.camera.data.ortho_scale = 0.26 * len(names) + 0.02
w = bpy.data.worlds.new("W"); S.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.08, 0.085, 0.1, 1)
S.render.engine = "CYCLES"; S.cycles.samples = 32; S.cycles.use_denoising = False
S.view_settings.view_transform = "AgX"; S.render.resolution_x = 520 * len(names); S.render.resolution_y = 620
S.render.image_settings.file_format = "JPEG"; S.render.filepath = out
bpy.ops.render.render(write_still=True)
