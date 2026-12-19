"""Batch 3 (Blender): turn decimated clothing / hair / armour meshes into skinned .glb pieces that fit the body.
Weights come from the body (nearest surface), shape keys from the body's own keys (nearest vertices), and the
piece is exported with the body's skeleton so it can be re-bound to any body in Godot by bone name.
Run: bl/bin/python b3_dress.py -- <prefix> <sex> <name> [<name> ...]   (prefix cl or ar; reads b3/<prefix>_<sex>_<name>_dec.npz)"""
import bpy, sys, json, os, numpy as np
from mathutils import Vector, kdtree
A = sys.argv[sys.argv.index("--") + 1:]; prefix, sx, names = A[0], A[1], A[2:]
B = np.load(f"/home/claude/b3/{sx}_built.npz"); BV = B["v"]; KN = [str(k) for k in B["keynames"]]
KT = kdtree.KDTree(len(BV))
for i, v in enumerate(BV): KT.insert(Vector(v), i)
KT.balance()
ITEMS = json.load(open("/home/claude/b3/armour_items.json")) if prefix == "ar" else {}
OUT = "/home/claude/godot_pack/assets/models/" + ("armour" if prefix == "ar" else "people/parts"); os.makedirs(OUT, exist_ok=True)
def bl(p): return Vector((p[0], -p[2], p[1]))
for nm in names:
    bpy.ops.wm.read_factory_settings(use_empty=True); S = bpy.context.scene
    bpy.ops.import_scene.gltf(filepath=f"/home/claude/godot_pack/assets/models/people/body_{'male' if sx == 'm' else 'female'}.glb")
    rig = next(o for o in S.objects if o.type == "ARMATURE"); body = next(o for o in S.objects if o.type == "MESH" and o.data.shape_keys)
    for o in list(S.objects):
        if o.type == "MESH" and o != body: bpy.data.objects.remove(o)
    for a in list(bpy.data.actions): bpy.data.actions.remove(a)
    d = np.load(f"/home/claude/b3/{prefix}_{sx}_{nm}_dec.npz"); V, F = d["v"], d["f"]
    me = bpy.data.meshes.new(nm); me.from_pydata([tuple(bl(v)) for v in V], [], F.tolist()); me.update()
    for p in me.polygons: p.use_smooth = True
    o = bpy.data.objects.new(nm, me); S.collection.objects.link(o)
    # push 2.5 mm out along the normal so the decimated body does not poke through
    nrm = np.array([v.normal[:] for v in me.vertices], np.float32)
    for i, mv in enumerate(me.vertices): mv.co = mv.co + Vector(nrm[i]) * 0.0025
    V = V + np.stack([nrm[:, 0], nrm[:, 2], -nrm[:, 1]], 1) * 0.0025   # same push in the sculpt frame
    # nearest body vertices: weights for the shape keys
    near = []
    for v in V:
        hits = KT.find_n(Vector(v), 4); w = np.array([1 / (h[2] + 1e-4) for h in hits]); near.append(([h[1] for h in hits], w / w.sum()))
    # paint: armour material weights (R main, G secondary, B trim); clothing is all main
    W = d["mat"] if "mat" in d.files else np.tile([1.0, 0.0, 0.0], (len(V), 1))
    ca = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT"); ca.data.foreach_set("color", np.hstack([W, np.ones((len(V), 1))]).astype(np.float32).ravel())
    li = np.zeros(len(me.loops), np.int64); me.loops.foreach_get("vertex_index", li)
    u1 = me.uv_layers.new(name="UVMap"); u2 = me.uv_layers.new(name="UV2")
    u1.data.foreach_set("uv", V[li][:, :2].ravel().astype(np.float32)); u2.data.foreach_set("uv", np.stack([V[li][:, 2], np.zeros(len(li))], 1).ravel().astype(np.float32))
    mat = bpy.data.materials.new(nm.split("_")[0] if prefix == "cl" else "armour"); mat.use_nodes = True; me.materials.append(mat)
    if prefix == "ar" and ITEMS.get(nm, {}).get("slot") == "shield":     # shields are held, not worn: a plain mesh (attach to forearm.L)
        for ob in list(S.objects):
            if ob != o: bpy.data.objects.remove(ob)
        o.select_set(True)
        bpy.ops.export_scene.gltf(filepath=f"{OUT}/{nm}.glb", export_format="GLB", export_vertex_color="ACTIVE", export_yup=True, export_materials="EXPORT", use_selection=True)
        print("dressed", nm, flush=True); continue
    # shape keys copied from the body (same names, so Godot can drive body and clothes together)
    o.shape_key_add(name="Basis", from_mix=False)
    EXPR = ("blink_L", "blink_R", "mouth_open", "smile", "frown", "brows_up", "brows_angry")
    face = (prefix == "ar" and ITEMS.get(nm, {}).get("slot") == "head") or (prefix == "cl" and nm.startswith(("hair", "beard", "moustache", "hood", "scarf", "cap")))
    for k in KN:
        if k in EXPR and not face: continue          # face expressions only matter for pieces on the head
        D = B["k_" + k]; sk = o.shape_key_add(name=k, from_mix=False)
        delta = np.array([(D[idx] * w[:, None]).sum(0) for idx, w in near], np.float32)
        co = np.array([tuple(bl(v)) for v in (V + delta)], np.float32); sk.data.foreach_set("co", co.ravel()); sk.value = 0.0
    # skin weights: blended from the 4 nearest REST-pose body vertices (mesh data, so the imported pose cannot leak in)
    bme = body.data; gnames = [g.name for g in body.vertex_groups]
    BT = kdtree.KDTree(len(bme.vertices))
    for v in bme.vertices: BT.insert(v.co, v.index)
    BT.balance()
    bw = [dict((gnames[g.group], g.weight) for g in v.groups if g.weight > 1e-3) for v in bme.vertices]
    for g in gnames: o.vertex_groups.new(name=g)
    crotch = 0.86 if sx == "m" else 0.84
    loose = nm.split("_")[0] in ("tunic", "robe", "dress", "skirt", "apron", "cloak", "gambeson", "loincloth", "sash") or (prefix == "ar" and ITEMS.get(nm, {}).get("slot") == "chest")
    for i, mv in enumerate(me.vertices):
        hits = BT.find_n(mv.co, 6); acc = {}
        ws = np.array([1 / (h[2] + 2e-3) ** 2 for h in hits]); ws /= ws.sum()
        for (co, idx, dist), wk in zip(hits, ws):
            for g, wv in bw[idx].items(): acc[g] = acc.get(g, 0) + wv * wk
        y = V[i][1]
        if loose and y < crotch and abs(V[i][0]) < 0.3:      # skirts and hems hang from the hips, not split between the legs
            k = min(1.0, (crotch - y) / 0.35) * 0.75
            acc = {g: wv * (1 - k) for g, wv in acc.items()}; acc["hips"] = acc.get("hips", 0) + k
        tot = sum(acc.values()) or 1
        for g, wv in sorted(acc.items(), key=lambda t: -t[1])[:4]:
            o.vertex_groups[g].add([i], wv / tot, "REPLACE")
    am = o.modifiers.new("Armature", "ARMATURE"); am.object = rig; o.parent = rig
    bpy.data.objects.remove(body)
    for ob in S.objects: ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=f"{OUT}/{nm}{'' if prefix == 'ar' and ITEMS.get(nm, {}).get('slot') not in ('chest', 'legs') else '_' + ('male' if sx == 'm' else 'female')}.glb",
                              export_format="GLB", export_vertex_color="ACTIVE", export_yup=True, export_morph=True, export_animations=False, export_skins=True, export_materials="EXPORT")
    print("dressed", nm, flush=True)
