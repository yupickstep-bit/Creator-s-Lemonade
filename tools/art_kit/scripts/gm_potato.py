"""Potato tier for gate monsters: bl/bin/python gm_potato.py -- <id> ...  -> creatures/<id>/<id>_potato.glb
~30 % of the triangles, 256 px colour + glow only (no normal / roughness maps), same skeleton and clips."""
import bpy, sys, os
A = sys.argv[sys.argv.index("--") + 1:]; PK = "/home/claude/godot_pack/assets/models/creatures"
for sid in A:
    out = f"{PK}/{sid}/{sid}_potato.glb"
    if os.path.exists(out) and os.path.getmtime(out) > os.path.getmtime(f"{PK}/{sid}/{sid}.glb"): continue
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=f"{PK}/{sid}/{sid}.glb")
    for o in list(bpy.data.objects):
        if o.name.startswith("Icosphere"): bpy.data.objects.remove(o)
    tris = 0
    for o in bpy.data.objects:
        if o.type != "MESH": continue
        m = o.modifiers.new("dec", "DECIMATE"); m.ratio = 0.3
        bpy.context.view_layer.objects.active = o
        o.modifiers.move(len(o.modifiers) - 1, 0)           # decimate before the armature
        bpy.ops.object.modifier_apply(modifier="dec"); tris += sum(len(p.vertices) - 2 for p in o.data.polygons)
    for mat in bpy.data.materials:
        if not mat.use_nodes: continue
        nt = mat.node_tree; bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if not bsdf: continue
        for name in ("Normal", "Roughness", "Metallic"):
            for l in list(bsdf.inputs[name].links): nt.links.remove(l)
        bsdf.inputs["Roughness"].default_value = 0.85; bsdf.inputs["Metallic"].default_value = 0.0
        for n in list(nt.nodes):
            if n.type == "TEX_IMAGE" and not any(l.to_node.type != "SEPARATE_COLOR" for o_ in n.outputs for l in o_.links if l.to_node is not None and l.to_socket.name in ("Base Color", "Emission Color", "Emission")): pass
        for n in nt.nodes:
            if n.type == "TEX_IMAGE" and n.image and max(n.image.size) > 256: n.image.scale(256, 256)
    acts = len(bpy.data.actions)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True, export_skins=True, export_animations=True, export_animation_mode="ACTIONS", export_image_format="JPEG", export_jpeg_quality=85, export_materials="EXPORT")
    print("POTATO", sid, tris, "tris", acts, "clips", os.path.getsize(out) // 1024, "KB", flush=True)
