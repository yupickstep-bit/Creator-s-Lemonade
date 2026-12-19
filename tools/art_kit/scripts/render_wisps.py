"""Preview: all wisp kinds in a grid (same mesh, colours from data/wisp_kinds.json). bl/bin/python render_wisps.py -- OUT.jpg [action:frame]"""
import bpy, sys, json, math
A = sys.argv[sys.argv.index("--") + 1:]; out = A[0]; act, fr = (A[1] if len(A) > 1 else "idle_hover:12").split(":")
K = json.load(open("/home/claude/godot_pack/data/wisp_kinds.json"))
bpy.ops.wm.read_factory_settings(use_empty=True); S = bpy.context.scene
def lin(h): h = h.lstrip("#"); return [(int(h[i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4)] + [1]
def mat(k):
    m = bpy.data.materials.new(k); m.use_nodes = True; nt = m.node_tree; N = nt.nodes; L = nt.links
    for n in list(N): N.remove(n)
    out_ = N.new("ShaderNodeOutputMaterial"); vc = N.new("ShaderNodeVertexColor"); sep = N.new("ShaderNodeSeparateColor"); L.new(vc.outputs[0], sep.inputs[0])
    lw = N.new("ShaderNodeLayerWeight"); lw.inputs[0].default_value = 0.35
    c = K[k]
    # colour along the flame: core -> flame -> edge
    r1 = N.new("ShaderNodeValToRGB"); e = r1.color_ramp.elements; e[0].color = lin(c["core"]); e[1].position = 1.0; e[1].color = lin(c["edge"]); m1 = e.new(0.35); m1.color = lin(c["flame"])
    L.new(sep.outputs[1], r1.inputs[0])
    corecol = N.new("ShaderNodeMix"); corecol.data_type = "RGBA"; L.new(lw.outputs[1], corecol.inputs[0]); corecol.inputs[6].default_value = lin(c["core"]); corecol.inputs[7].default_value = lin(c["flame"])
    iscore = N.new("ShaderNodeMath"); iscore.operation = "GREATER_THAN"; iscore.inputs[1].default_value = 0.75; L.new(sep.outputs[0], iscore.inputs[0])
    col = N.new("ShaderNodeMix"); col.data_type = "RGBA"; L.new(iscore.outputs[0], col.inputs[0]); L.new(r1.outputs[0], col.inputs[6]); L.new(corecol.outputs[2], col.inputs[7])
    em = N.new("ShaderNodeEmission"); L.new(col.outputs[2], em.inputs[0]); em.inputs[1].default_value = 2.6 if k != "wisp_void" else 1.5
    if k == "wisp_void":
        dk = N.new("ShaderNodeMix"); dk.data_type = "RGBA"; L.new(iscore.outputs[0], dk.inputs[0]); dk.inputs[6].default_value = (0.01, 0.0, 0.02, 1); L.new(corecol.outputs[2], dk.inputs[7]); L.new(dk.outputs[2], em.inputs[0])
    # opacity: solid core, tongues fade to the tip, smoke faint
    inv = N.new("ShaderNodeMath"); inv.operation = "SUBTRACT"; inv.inputs[0].default_value = 1.0; L.new(sep.outputs[1], inv.inputs[1])
    pw = N.new("ShaderNodeMath"); pw.operation = "POWER"; L.new(inv.outputs[0], pw.inputs[0]); pw.inputs[1].default_value = 2.4
    alpha = N.new("ShaderNodeMath"); alpha.operation = "MAXIMUM"; L.new(pw.outputs[0], alpha.inputs[0]); L.new(iscore.outputs[0], alpha.inputs[1])
    tr = N.new("ShaderNodeBsdfTransparent"); mx = N.new("ShaderNodeMixShader"); L.new(alpha.outputs[0], mx.inputs[0]); L.new(tr.outputs[0], mx.inputs[1]); L.new(em.outputs[0], mx.inputs[2])
    L.new(mx.outputs[0], out_.inputs[0]); return m
keys = list(K); cols = 5
for i, k in enumerate(keys):
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath="/home/claude/godot_pack/assets/models/creatures/wisp/wisp.glb")
    new = [o for o in bpy.data.objects if o not in before]; rig = next(o for o in new if o.type == "ARMATURE")
    rig.animation_data_create()
    for t in list(rig.animation_data.nla_tracks): rig.animation_data.nla_tracks.remove(t)
    rig.animation_data.action = bpy.data.actions.get(act) or next(a for a in bpy.data.actions if a.name.startswith(act))
    try: rig.animation_data.action_slot = rig.animation_data.action.slots[0]
    except Exception: pass
    rig.location = ((i % cols) * 0.75, 0, -(i // cols) * 0.95)
    S.frame_set(int(fr) + i * 3)
    for o in new:
        if o.type == "MESH" and not o.name.startswith("Icosphere"):
            dg = bpy.context.evaluated_depsgraph_get(); me = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); st = bpy.data.objects.new(k, me); st.matrix_world = o.matrix_world.copy(); S.collection.objects.link(st)
            st.data.materials.clear(); st.data.materials.append(mat(k))
    for o in new: o.hide_render = True
W = bpy.data.worlds.new("w"); S.world = W; W.use_nodes = True; W.node_tree.nodes["Background"].inputs[0].default_value = (0.006, 0.006, 0.01, 1)
bpy.ops.object.camera_add(location=(1.5, -6, -1.1), rotation=(math.radians(90), 0, 0)); S.camera = bpy.context.object; S.camera.data.type = "ORTHO"; S.camera.data.ortho_scale = 4.0
S.render.engine = "CYCLES"; S.cycles.samples = 24; S.cycles.use_denoising = False; S.cycles.transparent_max_bounces = 64
S.render.resolution_x = 1600; S.render.resolution_y = 1500; S.view_settings.view_transform = "AgX"; S.view_settings.look = "AgX - Punchy"
S.render.filepath = out; S.render.image_settings.file_format = "JPEG"; bpy.ops.render.render(write_still=True)
