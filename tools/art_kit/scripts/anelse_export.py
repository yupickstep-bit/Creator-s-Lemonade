"""Anelse blades -> .glb (blade with baked textures, hilt, heart-stone) + 128px icon: bl/bin/python anelse_export.py -- [old_id ...]"""
import bpy, sys, os, math, json, numpy as np
from mathutils import Vector
A = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
D = "/home/claude/b4v2/anelse"; G = "/home/claude/godot_pack/assets/models/items/anelse"; I = "/home/claude/godot_pack/assets/icons/anelse"
os.makedirs(G, exist_ok=True); os.makedirs(I, exist_ok=True)
CAT = json.load(open("/home/claude/godot_pack/data/items_catalog.json")); IT = CAT["items"]; IT = list(IT.values()) if isinstance(IT, dict) else IT
BL = {x["old_id"]: x for x in IT if x["cat"] == "anelse_blade"}
ids = A or sorted(f[:-10] for f in os.listdir(D) if f.endswith("_parts.npz"))
def bl(p): return (p[0], -p[2], p[1])
def obj(name, V, F, mat=None):
    me = bpy.data.meshes.new(name); me.from_pydata([bl(v) for v in V], [], F.tolist()); me.update()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    for p in me.polygons: p.use_smooth = True
    if mat: me.materials.append(mat)
    return o
def pmat(name, col, rough, metal, emit=None, es=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1); b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    if emit: b.inputs["Emission Color"].default_value = (*emit, 1); b.inputs["Emission Strength"].default_value = es
    return m
STATE = {"dead": ((0.18, 0.17, 0.16), (0.12, 0.09, 0.07)), "living": ((0.55, 0.5, 0.4), (0.15, 0.1, 0.07)), "honor": ((0.95, 0.75, 0.35), (0.2, 0.12, 0.08)), "one": ((0.95, 0.95, 1.0), (0.85, 0.85, 0.9))}
for bid in ids:
    it = BL[bid]; k = it["old_kind"]
    bpy.ops.wm.read_factory_settings(use_empty=True); S = bpy.context.scene
    d = np.load(f"{D}/{bid}_parts.npz"); gem = tuple(float(x) for x in d["gem"])
    # blade with its textures
    m = bpy.data.materials.new("blade"); m.use_nodes = True; nt = m.node_tree; N = nt.nodes; L = nt.links; b = N["Principled BSDF"]
    def tex(n, nonc=False):
        t = N.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(f"{D}/{bid}/{n}.png"); t.image.colorspace_settings.name = "Non-Color" if nonc else "sRGB"; return t
    L.new(tex("albedo").outputs[0], b.inputs["Base Color"]); L.new(tex("rough", True).outputs[0], b.inputs["Roughness"]); b.inputs["Metallic"].default_value = 1.0 if k != "dead" else 0.8
    L.new(tex("emission").outputs[0], b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = {"dead": 1.0, "living": 2.0, "honor": 3.0, "one": 4.0}[k]
    bo = obj("blade", d["bv"], d["bf"], m); uv = bo.data.uv_layers.new(name="UVMap")
    li = np.zeros(len(bo.data.loops), np.int64); bo.data.loops.foreach_get("vertex_index", li); uv.data.foreach_set("uv", d["buv"][li].ravel())
    for o in S.objects: o.select_set(False)
    bpy.context.view_layer.objects.active = bo; dm = bo.modifiers.new("d", "DECIMATE"); dm.decimate_type = "COLLAPSE"; dm.ratio = min(1.0, 4000 / len(bo.data.polygons)); bpy.ops.object.modifier_apply(modifier="d")
    # hilt parts
    metal, grip = STATE[k]; names = [str(n) for n in d["hnames"]]; tag = d["htag"]; hv, hf = d["hv"], d["hf"]
    mats = {"m": pmat("metal", metal, 0.35 if k != "dead" else 0.6, 1.0), "g": pmat("grip", grip, 0.8, 0.0), "s": pmat("stone", (0.3, 0.29, 0.27), 0.85, 0.0)}
    ft = np.array([names[t] if t < len(names) and names[t] else "m" for t in tag[hf].max(1)])
    for key, mt in mats.items():
        sel = hf[ft == key]
        if len(sel) == 0: continue
        used = np.unique(sel); remap = -np.ones(len(hv), np.int64); remap[used] = np.arange(len(used))
        o = obj("hilt_" + key, hv[used], remap[sel], mt); bpy.context.view_layer.objects.active = o
        dm = o.modifiers.new("d", "DECIMATE"); dm.ratio = min(1.0, 3000 / max(len(o.data.polygons), 1)); bpy.ops.object.modifier_apply(modifier="d")
    gs = {"dead": 0.3, "living": 4.0, "honor": 8.0, "one": 10.0}[k]
    go = obj("heart_stone", d["gv"], d["gf"], pmat("gem", gem, 0.05, 0.0, gem, gs)); bpy.context.view_layer.objects.active = go
    dm = go.modifiers.new("d", "DECIMATE"); dm.ratio = min(1.0, 800 / max(len(go.data.polygons), 1)); bpy.ops.object.modifier_apply(modifier="d")
    for o in S.objects: o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=f"{G}/{bid}.glb", export_format="GLB", use_selection=True)
    # icon: diagonal, transparent, 128 px
    piv = bpy.data.objects.new("piv", None); S.collection.objects.link(piv)
    for o in [o for o in S.objects if o.type == "MESH"]: o.parent = piv
    piv.rotation_euler = (0, math.radians(-45), 0)
    bpy.context.view_layer.update(); lo = Vector((1e9,) * 3); hi = Vector((-1e9,) * 3)
    for o in [o for o in S.objects if o.type == "MESH"]:
        for c in o.bound_box: w_ = o.matrix_world @ Vector(c); lo = Vector(map(min, lo, w_)); hi = Vector(map(max, hi, w_))
    ctr = (lo + hi) / 2
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); S.collection.objects.link(cam); S.camera = cam; cam.data.type = "ORTHO"; cam.data.ortho_scale = max(hi.x - lo.x, hi.z - lo.z) * 1.08
    cam.location = (ctr.x, -3, ctr.z); cam.rotation_euler = (math.pi / 2, 0, 0)
    for loc, e in (((-2, -3, 3), 4.0), ((3, 1, 2), 3.0)):
        Lt = bpy.data.objects.new("l", bpy.data.lights.new("l", "SUN")); Lt.data.energy = e; S.collection.objects.link(Lt); Lt.rotation_euler = (-Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    w = bpy.data.worlds.new("w"); S.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.35, 0.35, 0.38, 1)
    S.render.engine = "CYCLES"; S.cycles.samples = 24; S.cycles.use_denoising = True; S.render.film_transparent = True
    S.render.resolution_x = S.render.resolution_y = 256; S.render.image_settings.color_mode = "RGBA"; S.render.filepath = f"{I}/{bid}_256.png"
    bpy.ops.render.render(write_still=True)
    import subprocess
    subprocess.run(["python3", "-c", f"import cv2; im=cv2.imread('{I}/{bid}_256.png', cv2.IMREAD_UNCHANGED); cv2.imwrite('{I}/{bid}.png', cv2.resize(im, (128, 128), interpolation=cv2.INTER_AREA))"])
    print("blade", bid, flush=True)
