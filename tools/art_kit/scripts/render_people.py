"""Render a rigged people .glb in several poses: bl/bin/python render_people.py -- OUT.jpg file.glb action:frame [action:frame ...]
env SHAPE="build_heavy:1,face_broad:0.5" sets shape keys; env SKIN="0.62,0.45,0.36"; env EXTRA="a.glb,b.glb" adds clothing (same skeleton)"""
import bpy, sys, math, os
A = sys.argv[sys.argv.index("--") + 1:]; out, glb, poses = A[0], A[1], A[2:]
bpy.ops.wm.read_factory_settings(use_empty=True); S = bpy.context.scene
PAL = {"tunic": (0.22, 0.12, 0.08, 1), "shirt": (0.55, 0.5, 0.42, 1), "pants": (0.12, 0.13, 0.12, 1), "boots": (0.08, 0.05, 0.03, 1), "shoes": (0.1, 0.06, 0.04, 1),
       "belt": (0.15, 0.08, 0.04, 1), "hair": (0.05, 0.03, 0.02, 1), "beard": (0.05, 0.03, 0.02, 1), "moustache": (0.05, 0.03, 0.02, 1), "cloak": (0.08, 0.1, 0.14, 1),
       "hood": (0.08, 0.1, 0.14, 1), "dress": (0.25, 0.08, 0.08, 1), "robe": (0.18, 0.16, 0.22, 1), "apron": (0.5, 0.45, 0.36, 1), "skirt": (0.2, 0.15, 0.1, 1),
       "gambeson": (0.4, 0.34, 0.24, 1), "jerkin": (0.2, 0.11, 0.05, 1), "armour": (0.35, 0.35, 0.37, 1), "gloves": (0.1, 0.06, 0.04, 1), "scarf": (0.3, 0.2, 0.08, 1)}
import json as _j
for _k, _h in _j.loads(os.environ.get("TINT", "{}")).items():
    _h = _h.lstrip("#"); PAL[_k] = (*[(int(_h[i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4)], 1)
skin = [float(x) for x in os.environ.get("SKIN", "0.6,0.44,0.36").split(",")]
TEXD = "/home/claude/godot_pack/assets/textures/"
def _set_for(part):
    if part.startswith(("hair", "beard", "moustache")): return "people/hair"
    if part in ("boots", "shoes", "gloves", "bracers", "belt", "jerkin"): return "people/leather"
    if part in ("cloak", "hood", "scarf"): return "people/wool"
    if part == "loincloth": return "people/burlap"
    return "people/linen"
_imgs = {}
def _img(path, data):
    if path not in _imgs:
        im = bpy.data.images.load(path); im.colorspace_settings.name = "Non-Color" if data else "sRGB"; _imgs[path] = im
    return _imgs[path]
def texmat(kind, sets, tints, metals=None):
    """kind: skin / cloth / armour. Detail textures projected from the rest-pose coordinates (UV + UV2.x), like the Godot shader"""
    import json as js
    m = bpy.data.materials.new(kind); m.use_nodes = True; nt = m.node_tree; N = nt.nodes; L = nt.links; b = N["Principled BSDF"]
    u1 = N.new("ShaderNodeUVMap"); u1.uv_map = "UVMap"; u2 = N.new("ShaderNodeUVMap"); u2.uv_map = "UV2"
    s1 = N.new("ShaderNodeSeparateXYZ"); s2 = N.new("ShaderNodeSeparateXYZ"); L.new(u1.outputs[0], s1.inputs[0]); L.new(u2.outputs[0], s2.inputs[0])
    cmb = N.new("ShaderNodeCombineXYZ"); L.new(s1.outputs[0], cmb.inputs[0]); L.new(s1.outputs[1], cmb.inputs[1]); L.new(s2.outputs[0], cmb.inputs[2])
    vc = N.new("ShaderNodeVertexColor"); sep = N.new("ShaderNodeSeparateColor"); L.new(vc.outputs[0], sep.inputs[0])
    col_acc = None; rough_acc = None; met_acc = None; hgt_acc = None
    for k, (st, tint) in enumerate(zip(sets, tints)):
        info = js.load(open(TEXD + st + "/set.json")); sc = N.new("ShaderNodeVectorMath"); sc.operation = "SCALE"; sc.inputs[3].default_value = 1.0 / float(info.get("uv_metres", 0.4))
        L.new(cmb.outputs[0], sc.inputs[0])
        def tex(fn, data):
            t = N.new("ShaderNodeTexImage"); t.image = _img(TEXD + st + "/medium/" + fn, data); t.projection = "BOX"; t.projection_blend = 0.3; L.new(sc.outputs[0], t.inputs[0]); return t
        ta = tex("albedo.webp", False); to = tex("orm.webp", True)
        mul = N.new("ShaderNodeVectorMath"); mul.operation = "MULTIPLY"; L.new(ta.outputs[0], mul.inputs[0])
        coloured = st.startswith("world/") or st == "people/bone"
        mul.inputs[1].default_value = [0.65 + 0.35 * c for c in tint] if coloured else [2.0 * c for c in tint]   # same rule as people.gd
        class _O: pass
        _m = _O(); _m.outputs = {2: mul.outputs[0]}; mul = _m
        so = N.new("ShaderNodeSeparateColor"); L.new(to.outputs[0], so.inputs[0])
        if kind == "armour":
            w = sep.outputs[k]
            def wmul(sock, is_col):
                n = N.new("ShaderNodeMix"); n.data_type = "RGBA" if is_col else "FLOAT"; L.new(w, n.inputs[0])
                if is_col: n.inputs[6].default_value = (0, 0, 0, 1); L.new(sock, n.inputs[7]); return n.outputs[2]
                n.inputs[2].default_value = 0.0; L.new(sock, n.inputs[3]); return n.outputs[0]
            cs = wmul(mul.outputs[2], True); rs = wmul(so.outputs[1], False)
            mv = N.new("ShaderNodeMath"); mv.operation = "MULTIPLY"; mv.inputs[1].default_value = (metals or [0, 0, 0])[k]; L.new(w, mv.inputs[0]); ms = mv.outputs[0]
        else:
            cs = mul.outputs[2]; rs = so.outputs[1]; ms = None
        hs = N.new("ShaderNodeRGBToBW"); L.new(ta.outputs[0], hs.inputs[0]); hs = hs.outputs[0]
        def acc(a, x, is_col):
            if a is None: return x
            n = N.new("ShaderNodeMix" if is_col else "ShaderNodeMath")
            if is_col: n.data_type = "RGBA"; n.blend_type = "ADD"; n.inputs[0].default_value = 1; L.new(a, n.inputs[6]); L.new(x, n.inputs[7]); return n.outputs[2]
            n.operation = "ADD"; L.new(a, n.inputs[0]); L.new(x, n.inputs[1]); return n.outputs[0]
        col_acc = acc(col_acc, cs, True); rough_acc = acc(rough_acc, rs, False); hgt_acc = hs if hgt_acc is None else hgt_acc
        if ms is not None: met_acc = acc(met_acc, ms, False)
    if kind == "skin":   # body paint (lips, nails) multiplies the tone
        mm = N.new("ShaderNodeMix"); mm.data_type = "RGBA"; mm.blend_type = "MULTIPLY"; mm.inputs[0].default_value = 1; L.new(col_acc, mm.inputs[6]); L.new(vc.outputs[0], mm.inputs[7]); col_acc = mm.outputs[2]
        b.inputs["Subsurface Weight"].default_value = 0.15; b.inputs["Subsurface Radius"].default_value = (0.01, 0.004, 0.002)
    L.new(col_acc, b.inputs["Base Color"]); L.new(rough_acc, b.inputs["Roughness"])
    if met_acc is not None: L.new(met_acc, b.inputs["Metallic"])
    bump = N.new("ShaderNodeBump"); bump.inputs["Strength"].default_value = 0.35 if kind != "skin" else 0.15; bump.inputs["Distance"].default_value = 0.002; L.new(hgt_acc, bump.inputs["Height"]); L.new(bump.outputs[0], b.inputs["Normal"])
    return m
def _hex(h): h = h.lstrip("#"); return [(int(h[i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4)]
TINTS = _j.loads(os.environ.get("TINT", "{}"))
for i, pz in enumerate(poses):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=glb)
    for f in [x for x in os.environ.get("EXTRA", "").split(",") if x]: bpy.ops.import_scene.gltf(filepath=f)
    new = [o for o in bpy.data.objects if o not in before]
    rigs = [o for o in new if o.type == "ARMATURE"]; rig = rigs[0]
    for o in new:
        if o.type == "MESH" and o.parent and o.parent.type == "ARMATURE" and o.parent != rig:   # clothing: drive it by the body's skeleton
            for m in o.modifiers:
                if m.type == "ARMATURE": m.object = rig
            o.parent = rig
    for r in rigs[1:]: r.hide_render = True
    act, fr = pz.split(":"); rig.animation_data_create()
    for t in list(rig.animation_data.nla_tracks): rig.animation_data.nla_tracks.remove(t)
    for r in rigs[1:]:
        if r.animation_data:
            for t in list(r.animation_data.nla_tracks): r.animation_data.nla_tracks.remove(t)
    a = bpy.data.actions.get(act) or next((x for x in bpy.data.actions if x.name.startswith(act)), None)
    rig.animation_data.action = a
    try:
        if a.slots: rig.animation_data.action_slot = a.slots[0]
    except Exception: pass
    for o in new:
        if o.type == "MESH" and o.data.shape_keys:
            for kv in os.environ.get("SHAPE", "").split(","):
                if ":" in kv:
                    k, v = kv.split(":"); kb = o.data.shape_keys.key_blocks.get(k)
                    if kb: kb.value = float(v)
    rig.location.x = i * 1.0; rig.rotation_euler[2] = math.radians(float(os.environ.get("TURN", "0"))); rig["frame"] = int(fr)
    S.frame_set(int(fr))
    # bake this pose so later frame changes do not move it
    for o in new:
        if o.type == "MESH" and o.visible_get():
            dg = bpy.context.evaluated_depsgraph_get(); me = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); st = bpy.data.objects.new(o.name + "_s", me)
            st.matrix_world = o.matrix_world.copy(); S.collection.objects.link(st)
            cover = int(os.environ.get("COVER", "0"))
            if cover and "UV2" in me.uv_layers and me.shape_keys is None and o.name.startswith("body"):
                zl = {}
                for lp, uvd in zip(me.loops, me.uv_layers["UV2"].data): zl[lp.vertex_index] = int(uvd.uv[1] // 10)
                for v in me.vertices:
                    if (cover >> zl.get(v.index, 0)) & 1: v.co = v.co - v.normal * 0.008
                hide = int(os.environ.get("HIDE", "0"))
                if hide:
                    import bmesh
                    bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table()
                    bmesh.ops.delete(bm, geom=[v for v in bm.verts if (hide >> zl.get(v.index, 0)) & 1], context="VERTS"); bm.to_mesh(me); bm.free()
            nm = o.active_material.name if o.active_material else ""
            m = bpy.data.materials.new("m"); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]
            b.inputs["Base Color"].default_value = (*skin, 1) if "skin" in nm or nm == "" else ((0.9, 0.9, 0.88, 1) if "eye" in nm else PAL.get(nm.split(".")[0], (*[float(x) for x in os.environ.get("CLOTH", "0.3,0.25,0.2").split(",")], 1)))
            if nm.startswith("armour"):
                import json
                IT = json.load(open("/home/claude/b3/armour_items.json")); it = IT.get(o.name.split(".")[0])
                if it:
                    nt = m.node_tree; ca = nt.nodes.new("ShaderNodeVertexColor"); sep = nt.nodes.new("ShaderNodeSeparateColor"); nt.links.new(ca.outputs[0], sep.inputs[0])
                    def h2(c): c = c.lstrip("#"); return [(int(c[i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4)]
                    mats = it["materials"] + it["materials"][-1:] * 3
                    cur = None; met = None
                    for ch, (setn, tint) in enumerate(mats[:3]):
                        rgb = nt.nodes.new("ShaderNodeRGB"); rgb.outputs[0].default_value = (*h2(tint), 1)
                        mul = nt.nodes.new("ShaderNodeMix"); mul.data_type = "RGBA"; mul.blend_type = "MULTIPLY"; mul.inputs[0].default_value = 1
                        nt.links.new(rgb.outputs[0], mul.inputs[6]); nt.links.new(sep.outputs[ch], mul.inputs[7]) if False else None
                        w = sep.outputs[ch]; sc = nt.nodes.new("ShaderNodeMix"); sc.data_type = "RGBA"; sc.inputs[6].default_value = (0, 0, 0, 1)
                        nt.links.new(w, sc.inputs[0]); nt.links.new(rgb.outputs[0], sc.inputs[7])
                        if cur is None: cur = sc.outputs[2]
                        else:
                            ad = nt.nodes.new("ShaderNodeMix"); ad.data_type = "RGBA"; ad.blend_type = "ADD"; ad.inputs[0].default_value = 1
                            nt.links.new(cur, ad.inputs[6]); nt.links.new(sc.outputs[2], ad.inputs[7]); cur = ad.outputs[2]
                        mv = 1.0 if setn.startswith("world/") else 0.0
                        mm = nt.nodes.new("ShaderNodeMath"); mm.operation = "MULTIPLY"; mm.inputs[1].default_value = mv; nt.links.new(w, mm.inputs[0])
                        if met is None: met = mm.outputs[0]
                        else:
                            a2 = nt.nodes.new("ShaderNodeMath"); nt.links.new(met, a2.inputs[0]); nt.links.new(mm.outputs[0], a2.inputs[1]); met = a2.outputs[0]
                    nt.links.new(cur, b.inputs["Base Color"]); nt.links.new(met, b.inputs["Metallic"]); b.inputs["Roughness"].default_value = 0.38
            if os.environ.get("TEX"):
                if "eye" in nm: pass
                elif "skin" in nm or nm == "": m = texmat("skin", ["people/skin"], [skin])
                elif nm.startswith("armour"):
                    IT = _j.load(open("/home/claude/b3/armour_items.json")); it = IT.get(o.name.split(".")[0])
                    if it:
                        mats = (it["materials"] + it["materials"][-1:] * 3)[:3]
                        m = texmat("armour", [x[0] for x in mats], [_hex(x[1]) for x in mats], [1.0 if x[0].startswith("world/") else 0.0 for x in mats])
                else:
                    part = o.name.split(".")[0]; key = part.split("_")[0]
                    tint = _hex(TINTS[key]) if key in TINTS else list(PAL.get(key, (0.3, 0.25, 0.2, 1))[:3])
                    m = texmat("cloth", [_set_for(part)], [tint])
            if "eye" in nm and os.environ.get("TEX"):
                nt = m.node_tree; vc = nt.nodes.new("ShaderNodeVertexColor"); sp = nt.nodes.new("ShaderNodeSeparateColor"); nt.links.new(vc.outputs[0], sp.inputs[0])
                cr = nt.nodes.new("ShaderNodeValToRGB"); cr.color_ramp.interpolation = "CONSTANT"; e = cr.color_ramp.elements
                e[0].position = 0.0; e[0].color = (0.01, 0.01, 0.01, 1); e[1].position = 0.75; e[1].color = (0.75, 0.72, 0.68, 1)
                mid = e.new(0.25); mid.color = (0.12, 0.07, 0.035, 1)
                nt.links.new(sp.outputs[0], cr.inputs[0]); nt.links.new(cr.outputs[0], b.inputs["Base Color"]); b.inputs["Roughness"].default_value = 0.05
            st.data.materials.clear(); st.data.materials.append(m)
    for o in new: o.hide_render = True
W = bpy.data.worlds.new("w"); S.world = W; W.use_nodes = True; W.node_tree.nodes["Background"].inputs[0].default_value = (0.35, 0.36, 0.4, 1); W.node_tree.nodes["Background"].inputs[1].default_value = float(os.environ.get("ENV", "0.35"))
if os.environ.get("MOODY"):   # dim, warm torch-like key, cold fill, a rim from behind
    bpy.ops.object.light_add(type="AREA", location=(-2.5, -4, 2.6)); bpy.context.object.data.energy = 520; bpy.context.object.data.size = 2.5; bpy.context.object.data.color = (1.0, 0.82, 0.62)
    bpy.ops.object.light_add(type="AREA", location=(3, -2.5, 1.2)); bpy.context.object.data.energy = 110; bpy.context.object.data.size = 2; bpy.context.object.data.color = (0.6, 0.7, 0.9)
    bpy.ops.object.light_add(type="AREA", location=(1.5, 3, 2.4)); bpy.context.object.data.energy = 260; bpy.context.object.data.size = 1.5; bpy.context.object.data.color = (0.75, 0.8, 1.0)
else:
    bpy.ops.object.light_add(type="AREA", location=(-2, -4, 3)); bpy.context.object.data.energy = 900; bpy.context.object.data.size = 3
    bpy.ops.object.light_add(type="AREA", location=(3, -2, 1.5)); bpy.context.object.data.energy = 300; bpy.context.object.data.size = 2
n = len(poses); zoom = os.environ.get("ZOOM")
bpy.ops.object.camera_add(location=((n - 1) / 2, -10, 1.62 if zoom else 0.9), rotation=(math.radians(90), 0, math.radians(float(os.environ.get("YAW", "0"))))); S.camera = bpy.context.object
S.camera.data.type = "ORTHO"; S.camera.data.ortho_scale = max(n * 1.0, 2.0) if not zoom else max(n * 1.0, 0.35)
S.render.engine = "CYCLES"; S.cycles.samples = 16; S.cycles.use_denoising = False
S.render.resolution_x = 1600; S.render.resolution_y = int(1600 * (2.0 if not zoom else 0.35) / S.camera.data.ortho_scale)
S.view_settings.view_transform = "AgX"; S.render.filepath = out; S.render.image_settings.file_format = "JPEG"; bpy.ops.render.render(write_still=True)
