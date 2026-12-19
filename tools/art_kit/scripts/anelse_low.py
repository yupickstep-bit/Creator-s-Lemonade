"""The 12 low-detail Anelse profile meshes (assets/models/items/anelse/low/profile_NN.glb): the first blade of each
profile, decimated in Blender to about 300 triangles, flat shaded, textures dropped (albedo colour kept)."""
import bpy, json, os, math
PK = "/home/claude/godot_pack"; C = json.load(open(f"{PK}/data/items_catalog.json"))["items"]
seen = {}
for k, x in C.items():
    if x["cat"] == "anelse_blade" and x.get("low_model") and x["low_model"] not in seen: seen[x["low_model"]] = x
for low, x in sorted(seen.items()):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=f"{PK}/{x['model']}")
    ms = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for o in bpy.context.scene.objects: o.select_set(o.type == "MESH")
    bpy.context.view_layer.objects.active = ms[0]
    if len(ms) > 1: bpy.ops.object.join()
    ob = bpy.context.object
    for _ in range(4):
        t = sum(len(p.vertices) - 2 for p in ob.data.polygons)
        if t <= 320: break
        d = ob.modifiers.new("d", "DECIMATE"); d.ratio = max(0.02, 300 / t); bpy.ops.object.modifier_apply(modifier="d")
    for p in ob.data.polygons: p.use_smooth = False
    for ms_ in ob.data.materials:
        if ms_ and ms_.use_nodes:
            for n in list(ms_.node_tree.nodes):
                if n.type == "TEX_IMAGE":
                    ms_.node_tree.nodes.remove(n)
    os.makedirs(os.path.dirname(f"{PK}/{low}"), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=f"{PK}/{low}", export_format="GLB", export_materials="EXPORT")
    print("LOW", low, sum(len(p.vertices) - 2 for p in ob.data.polygons), x["old_id"], flush=True)
