"""Armour item icons from the armour models: godot_pack/assets/icons/armour/<id>.png (128) and <id>_256.png.
Material sets blended by the vertex colour weights, exactly like character.gdshader mode 2.
Run: bl/bin/python armour_icons.py [ids...]"""
import bpy, json, os, sys, math
from mathutils import Vector
G = "/home/claude/godot_pack"; OUT = f"{G}/assets/icons/armour"; os.makedirs(OUT, exist_ok=True)
A = json.load(open(f"{G}/data/armour_items.json")); C = json.load(open(f"{G}/data/items_catalog.json"))["items"]
ids = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
items = [(k, x) for k, x in C.items() if x["cat"] == "armour"]
if ids: items = [(k, x) for k, x in items if k in ids or x["old_id"] in ids]

def hexc(h): h = h.lstrip("#"); return [((int(h[i:i + 2], 16) / 255) ** 2.2) for i in (0, 2, 4)]
def setimg(s):
    for q in ("medium", "high", "low"):
        for ext in ("webp", "png", "jpg"):
            p = f"{G}/assets/textures/{s}/{q}/albedo.{ext}"
            if os.path.exists(p): return p
    return None

def make_mat(mats):
    m = bpy.data.materials.new("icon"); m.use_nodes = True; nt = m.node_tree; N = nt.nodes; Lk = nt.links
    bsdf = N["Principled BSDF"]
    tc = N.new("ShaderNodeTexCoord"); mp = N.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (4, 4, 4); Lk.new(tc.outputs["Object"], mp.inputs[0])
    col_attr = N.new("ShaderNodeVertexColor"); col_attr.layer_name = "Color"
    sep = N.new("ShaderNodeSeparateColor"); Lk.new(col_attr.outputs["Color"], sep.inputs[0])
    layers = []
    for i, (s, tint) in enumerate((mats * 3)[:3]):
        img = setimg(s)
        rgb = N.new("ShaderNodeRGB"); rgb.outputs[0].default_value = (*hexc(tint), 1)
        if img:
            t = N.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(img, check_existing=True); t.projection = "BOX"; t.projection_blend = 0.3
            Lk.new(mp.outputs[0], t.inputs[0])
            mul = N.new("ShaderNodeMix"); mul.data_type = "RGBA"; mul.blend_type = "MULTIPLY"; mul.inputs[0].default_value = 1.0
            Lk.new(t.outputs[0], mul.inputs[6]); Lk.new(rgb.outputs[0], mul.inputs[7]); c = mul.outputs[2]
            gain = N.new("ShaderNodeMath"); gain.operation = "MULTIPLY"
            # textures are grey (tint-ready); lift them so tint reads true
            g2 = N.new("ShaderNodeMix"); g2.data_type = "RGBA"; g2.blend_type = "MULTIPLY"; g2.inputs[0].default_value = 1.0
            Lk.new(c, g2.inputs[6]); g2.inputs[7].default_value = (2.0, 2.0, 2.0, 1); c = g2.outputs[2]
        else:
            c = rgb.outputs[0]
        layers.append((c, 1.0 if s.startswith("world/") else 0.0))
    # weights k = rgb / sum
    add = N.new("ShaderNodeMath"); add.operation = "ADD"; Lk.new(sep.outputs[0], add.inputs[0]); Lk.new(sep.outputs[1], add.inputs[1])
    add2 = N.new("ShaderNodeMath"); add2.operation = "ADD"; Lk.new(add.outputs[0], add2.inputs[0]); Lk.new(sep.outputs[2], add2.inputs[1])
    mx = N.new("ShaderNodeMath"); mx.operation = "MAXIMUM"; Lk.new(add2.outputs[0], mx.inputs[0]); mx.inputs[1].default_value = 0.001
    ws = []
    for i in range(3):
        d = N.new("ShaderNodeMath"); d.operation = "DIVIDE"; Lk.new(sep.outputs[i], d.inputs[0]); Lk.new(mx.outputs[0], d.inputs[1]); ws.append(d.outputs[0])
    acc = None; met = None
    for (c, metal), w in zip(layers, ws):
        sc = N.new("ShaderNodeMix"); sc.data_type = "RGBA"; sc.blend_type = "MULTIPLY"; Lk.new(w, sc.inputs[0]); sc.inputs[6].default_value = (1, 1, 1, 1)
        # factor-mix trick: white*(1-w)+c*w is wrong for sum; use vector math scale instead
        vm = N.new("ShaderNodeVectorMath"); vm.operation = "SCALE"; Lk.new(c, vm.inputs[0]); Lk.new(w, vm.inputs["Scale"])
        mm = N.new("ShaderNodeMath"); mm.operation = "MULTIPLY"; Lk.new(w, mm.inputs[0]); mm.inputs[1].default_value = metal * 0.75
        if acc is None: acc, met = vm.outputs[0], mm.outputs[0]
        else:
            a2 = N.new("ShaderNodeVectorMath"); a2.operation = "ADD"; Lk.new(acc, a2.inputs[0]); Lk.new(vm.outputs[0], a2.inputs[1]); acc = a2.outputs[0]
            m2 = N.new("ShaderNodeMath"); m2.operation = "ADD"; Lk.new(met, m2.inputs[0]); Lk.new(mm.outputs[0], m2.inputs[1]); met = m2.outputs[0]
    Lk.new(acc, bsdf.inputs["Base Color"]); Lk.new(met, bsdf.inputs["Metallic"]); bsdf.inputs["Roughness"].default_value = 0.45
    return m

def scene():
    bpy.ops.wm.read_factory_settings(use_empty=True); S = bpy.context.scene
    S.render.engine = "CYCLES"; S.cycles.samples = 48; S.cycles.use_denoising = True; S.render.film_transparent = True
    S.render.resolution_x = S.render.resolution_y = 256; S.view_settings.view_transform = "AgX"; S.view_settings.look = "AgX - Punchy"
    w = bpy.data.worlds.new("w"); S.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.32, 0.3, 0.28, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 1.0
    for nm, rot, e, col in (("key", (0.9, 0.2, -0.7), 4.5, (1, 0.85, 0.7)), ("rim", (2.2, 0, 2.6), 3.0, (0.7, 0.8, 1.0)), ("fill", (1.2, 0, 1.0), 1.0, (1, 1, 1))):
        L = bpy.data.objects.new(nm, bpy.data.lights.new(nm, "SUN")); L.data.energy = e; L.data.color = col; L.rotation_euler = rot; S.collection.objects.link(L)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); cam.data.type = "ORTHO"; S.collection.objects.link(cam); S.camera = cam
    return S, cam

for key, x in items:
    if os.path.exists(f"{OUT}/{x['old_id']}_256.png") and not ids: continue
    it = A.get(x["old_id"])
    if not it: print("skip", key); continue
    path = f"{G}/{x.get('model_alt') or x['model']}"
    if not os.path.exists(path): path = f"{G}/{x['model']}"
    if not os.path.exists(path): print("nomodel", key); continue
    S, cam = scene()
    bpy.ops.import_scene.gltf(filepath=path)
    obs = [o for o in bpy.context.selected_objects if o.type == "MESH"]
    for o in [o for o in bpy.context.selected_objects if o.type != "MESH"]: bpy.data.objects.remove(o)
    m = make_mat(it["materials"])
    for o in obs:
        o.parent = None; o.modifiers.clear()
        for i in range(len(o.data.materials)): o.data.materials[i] = m
        if not o.data.materials: o.data.materials.append(m)
    bpy.context.view_layer.update()
    pts = [o.matrix_world @ Vector(c) for o in obs for c in o.bound_box]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts))); hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    ctr = (lo + hi) / 2
    # front view (glTF forward -Z becomes Blender +Y; models face -Y in Blender), tilted 20 degrees down, turned 25
    d = Vector((math.sin(math.radians(25)), -math.cos(math.radians(25)), math.tan(math.radians(20)))).normalized()
    cam.location = ctr + d * 10; cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    # fit: project corners onto camera plane
    bpy.context.view_layer.update(); inv = cam.matrix_world.inverted()
    cp = [inv @ p for p in pts]; ext = max(max(abs(p.x) for p in cp), max(abs(p.y) for p in cp))
    cx = (max(p.x for p in cp) + min(p.x for p in cp)) / 2; cy = (max(p.y for p in cp) + min(p.y for p in cp)) / 2
    cam.location = cam.matrix_world @ Vector((cx, cy, 0)); cam.data.ortho_scale = 2 * max(max(p.x for p in cp) - cx, max(p.y for p in cp) - cy) * 1.12
    S.render.filepath = f"{OUT}/{x['old_id']}_256.png"; bpy.ops.render.render(write_still=True)
    print("ICON", key, flush=True)
