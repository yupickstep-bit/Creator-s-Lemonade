"""Render a rigged creature .glb in several poses, textured like the Godot character shader (mode 2: three sets by vertex colour).
bl/bin/python render_creature.py -- OUT.jpg file.glb "set_r:#hex,set_g:#hex,set_b:#hex" action:frame [action:frame ...]
env TURN (deg, default 90 = side view), GAP (m between poses), EYE (#hex)"""
import bpy, sys, math, os, json
from mathutils import Vector
A = sys.argv[sys.argv.index("--") + 1:]; out, glb, sets, poses = A[0], A[1], A[2].split(","), A[3:]
TEXD = "/home/claude/godot_pack/assets/textures/"
bpy.ops.wm.read_factory_settings(use_empty=True); S = bpy.context.scene
def lin(h): h = h.lstrip("#"); return [(int(h[i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4)]
def make_mat(sets):
    m = bpy.data.materials.new("cr"); m.use_nodes = True; nt = m.node_tree; N = nt.nodes; L = nt.links; b = N["Principled BSDF"]
    u1 = N.new("ShaderNodeUVMap"); u1.uv_map = "UVMap"; u2 = N.new("ShaderNodeUVMap"); u2.uv_map = "UV2"
    s1 = N.new("ShaderNodeSeparateXYZ"); s2 = N.new("ShaderNodeSeparateXYZ"); L.new(u1.outputs[0], s1.inputs[0]); L.new(u2.outputs[0], s2.inputs[0])
    cmb = N.new("ShaderNodeCombineXYZ"); L.new(s1.outputs[0], cmb.inputs[0]); L.new(s1.outputs[1], cmb.inputs[1]); L.new(s2.outputs[0], cmb.inputs[2])
    vc = N.new("ShaderNodeVertexColor"); sep = N.new("ShaderNodeSeparateColor"); L.new(vc.outputs[0], sep.inputs[0])
    acc = None; racc = None; hacc = None
    for k, sd in enumerate(sets):
        st, tint = sd.split(":"); info = json.load(open(TEXD + st + "/set.json"))
        sc = N.new("ShaderNodeVectorMath"); sc.operation = "SCALE"; sc.inputs[3].default_value = 1.0 / float(info.get("uv_metres", 0.4)); L.new(cmb.outputs[0], sc.inputs[0])
        ta = N.new("ShaderNodeTexImage"); ta.image = bpy.data.images.load(TEXD + st + "/medium/albedo.webp", check_existing=True); ta.projection = "BOX"; ta.projection_blend = 0.3; L.new(sc.outputs[0], ta.inputs[0])
        to = N.new("ShaderNodeTexImage"); to.image = bpy.data.images.load(TEXD + st + "/medium/orm.webp", check_existing=True); to.image.colorspace_settings.name = "Non-Color"; to.projection = "BOX"; L.new(sc.outputs[0], to.inputs[0])
        mul = N.new("ShaderNodeVectorMath"); mul.operation = "MULTIPLY"; L.new(ta.outputs[0], mul.inputs[0]); mul.inputs[1].default_value = [2 * c for c in lin(tint)]
        w = N.new("ShaderNodeVectorMath"); w.operation = "SCALE"; L.new(mul.outputs[0], w.inputs[0]); L.new(sep.outputs[k], w.inputs[3])
        so = N.new("ShaderNodeSeparateColor"); L.new(to.outputs[0], so.inputs[0]); rr = N.new("ShaderNodeMath"); rr.operation = "MULTIPLY"; L.new(so.outputs[1], rr.inputs[0]); L.new(sep.outputs[k], rr.inputs[1])
        if acc is None: acc, racc = w.outputs[0], rr.outputs[0]
        else:
            a2 = N.new("ShaderNodeVectorMath"); a2.operation = "ADD"; L.new(acc, a2.inputs[0]); L.new(w.outputs[0], a2.inputs[1]); acc = a2.outputs[0]
            r2 = N.new("ShaderNodeMath"); r2.operation = "ADD"; L.new(racc, r2.inputs[0]); L.new(rr.outputs[0], r2.inputs[1]); racc = r2.outputs[0]
        if hacc is None: bw = N.new("ShaderNodeRGBToBW"); L.new(ta.outputs[0], bw.inputs[0]); hacc = bw.outputs[0]
    # eyes (vertex alpha 0): dark and glossy
    eye = N.new("ShaderNodeMix"); eye.data_type = "RGBA"; L.new(vc.outputs[1], eye.inputs[0]); eye.inputs[6].default_value = (*lin(os.environ.get("EYE", "#140c08")), 1); L.new(acc, eye.inputs[7])
    L.new(eye.outputs[2], b.inputs["Base Color"]); L.new(racc, b.inputs["Roughness"])
    bump = N.new("ShaderNodeBump"); bump.inputs["Strength"].default_value = 0.35; bump.inputs["Distance"].default_value = 0.002; L.new(hacc, bump.inputs["Height"]); L.new(bump.outputs[0], b.inputs["Normal"])
    return m
MAT = None if sets == ['own'] else make_mat(sets)
EXTRA = [x.split("|") for x in os.environ.get("EXTRA", "").split(";") if x]
EMATS = [make_mat(e[1].split(",")) for e in EXTRA]
gap = float(os.environ.get("GAP", "3.0"))
for i, pz in enumerate(poses):
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=glb)
    new = [o for o in bpy.data.objects if o not in before]; rig = next(o for o in new if o.type == "ARMATURE")
    owner = {}
    for ei, (ef, _) in enumerate(EXTRA):
        b2 = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=ef); n2 = [o for o in bpy.data.objects if o not in b2]
        for o in n2:
            if o.type == "MESH":
                for md in o.modifiers:
                    if md.type == "ARMATURE": md.object = rig
                owner[o.name] = ei
            if o.type == "ARMATURE": o.hide_render = True
        new += n2
    act, fr = pz.split(":"); rig.animation_data_create()
    for t in list(rig.animation_data.nla_tracks): rig.animation_data.nla_tracks.remove(t)
    a = bpy.data.actions.get(act) or next(x for x in bpy.data.actions if x.name.startswith(act))
    rig.animation_data.action = a
    try: rig.animation_data.action_slot = a.slots[0]
    except Exception: pass
    from mathutils import Matrix
    XF = Matrix.Translation((i * gap, 0, 0)) @ Matrix.Rotation(math.radians(float(os.environ.get("TURN", "90"))), 4, "Z")
    S.frame_set(int(fr))
    for o in new:
        if o.type == "MESH" and not o.name.startswith("Icosphere"):
            dg = bpy.context.evaluated_depsgraph_get(); me = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); st = bpy.data.objects.new(o.name + "_s", me)
            st.matrix_world = XF @ o.matrix_world; S.collection.objects.link(st); (st.data.materials.clear(), st.data.materials.append(EMATS[owner[o.name]] if o.name in owner else MAT)) if MAT is not None or o.name in owner else None
    for o in new: o.hide_render = True
W = bpy.data.worlds.new("w"); S.world = W; W.use_nodes = True; W.node_tree.nodes["Background"].inputs[0].default_value = (0.3, 0.32, 0.36, 1); W.node_tree.nodes["Background"].inputs[1].default_value = 0.12
for loc, e, c in (((-3, -6, 5), 900, (1, 0.85, 0.68)), ((6, -4, 2), 250, (0.6, 0.7, 0.9)), ((2, 6, 4), 400, (0.8, 0.85, 1))):
    bpy.ops.object.light_add(type="AREA", location=loc); l = bpy.context.object; l.data.energy = e; l.data.size = 4; l.data.color = c
    l.rotation_euler = (Vector((0, 0, 1)).rotation_difference(Vector(loc) - Vector((len(poses) * gap / 2, 0, 1)))).to_euler()
pts = [o.matrix_world @ Vector(c) for o in S.objects if o.type == "MESH" and not o.hide_render for c in o.bound_box]
lo = [min(p[k] for p in pts) for k in range(3)]; hi = [max(p[k] for p in pts) for k in range(3)]
bpy.ops.object.camera_add(location=((lo[0] + hi[0]) / 2, -30, (lo[2] + hi[2]) / 2), rotation=(math.radians(90), 0, 0)); S.camera = bpy.context.object
S.camera.data.type = "ORTHO"; w_ = hi[0] - lo[0]; h_ = hi[2] - lo[2]; S.camera.data.ortho_scale = max(w_, h_ * 1600 / 700) * 1.06
S.render.engine = "CYCLES"; S.cycles.samples = 24; S.cycles.use_denoising = False; S.render.resolution_x = 1600; S.render.resolution_y = 700
S.view_settings.view_transform = "AgX"; S.render.filepath = out; S.render.image_settings.file_format = "JPEG"; bpy.ops.render.render(write_still=True)
