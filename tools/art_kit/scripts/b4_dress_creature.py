"""Skin gear meshes (b4/<name>_raw.npz) to a creature's rig and export them as separate .glb pieces.
bl/bin/python b4_dress_creature.py -- <creature.glb> <outdir> name:tris [name:tris ...]
Weights come from the creature body's rest mesh (6 nearest vertices); vertex colour = npz 'col'; UV/UV2 = rest coords."""
import bpy, sys, os, numpy as np
from mathutils import Vector, kdtree
A = sys.argv[sys.argv.index("--") + 1:]; glb, outdir, items = A[0], A[1], A[2:]
os.makedirs(outdir, exist_ok=True)
def bl(p): return Vector((p[0], -p[2], p[1]))
for it in items:
    nm, tris = it.split(":"); bpy.ops.wm.read_factory_settings(use_empty=True); S = bpy.context.scene
    bpy.ops.import_scene.gltf(filepath=glb)
    rig = next(o for o in S.objects if o.type == "ARMATURE"); body = next(o for o in S.objects if o.type == "MESH" and not o.name.startswith("Icosphere") and o.vertex_groups)
    for o in list(S.objects):
        if o.type == "MESH" and o != body: bpy.data.objects.remove(o)
    for a in list(bpy.data.actions): bpy.data.actions.remove(a)
    for pb in rig.pose.bones: pb.location = (0, 0, 0); pb.rotation_quaternion = (1, 0, 0, 0); pb.rotation_euler = (0, 0, 0); pb.scale = (1, 1, 1)
    d = np.load(f"/home/claude/b4/{nm}_raw.npz"); V, F, C = d["v"], d["f"], d["col"]
    me = bpy.data.meshes.new(nm); me.from_pydata([tuple(bl(v)) for v in V], [], F.tolist()); me.update()
    ca = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT"); ca.data.foreach_set("color", np.hstack([C, np.ones((len(C), 1))]).astype(np.float32).ravel())
    o = bpy.data.objects.new(nm, me); S.collection.objects.link(o); bpy.context.view_layer.objects.active = o
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.remove_doubles(threshold=0.00005); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode="OBJECT")
    m = o.modifiers.new("d", "DECIMATE"); m.ratio = min(1.0, int(tris) / max(len(me.polygons), 1)); m.use_collapse_triangulate = True; bpy.ops.object.modifier_apply(modifier="d")
    me = o.data
    for p in me.polygons: p.use_smooth = True
    P = np.array([v.co[:] for v in me.vertices]); Yup = np.stack([P[:, 0], P[:, 2], -P[:, 1]], 1)
    li = np.zeros(len(me.loops), np.int64); me.loops.foreach_get("vertex_index", li)
    u1 = me.uv_layers.new(name="UVMap"); u2 = me.uv_layers.new(name="UV2")
    u1.data.foreach_set("uv", Yup[li][:, :2].astype(np.float32).ravel()); u2.data.foreach_set("uv", np.stack([Yup[li][:, 2], np.zeros(len(li))], 1).astype(np.float32).ravel())
    mat = bpy.data.materials.new("gear"); mat.use_nodes = True; me.materials.append(mat)
    bme = body.data; gn = [g.name for g in body.vertex_groups]; T = kdtree.KDTree(len(bme.vertices))
    for v in bme.vertices: T.insert(v.co, v.index)
    T.balance(); bw = [dict((gn[g.group], g.weight) for g in v.groups if g.weight > 1e-3) for v in bme.vertices]
    for g in gn: o.vertex_groups.new(name=g)
    for i, mv in enumerate(me.vertices):
        hits = T.find_n(mv.co, 6); ws = np.array([1 / (h[2] + 2e-3) ** 2 for h in hits]); ws /= ws.sum(); acc = {}
        for (co, idx, dist), wk in zip(hits, ws):
            for g, wv in bw[idx].items(): acc[g] = acc.get(g, 0) + wv * wk
        tot = sum(acc.values()) or 1
        for g, wv in sorted(acc.items(), key=lambda t: -t[1])[:4]: o.vertex_groups[g].add([i], wv / tot, "REPLACE")
    am = o.modifiers.new("Armature", "ARMATURE"); am.object = rig; o.parent = rig
    bpy.data.objects.remove(body)
    for ob in S.objects: ob.select_set(not ob.name.startswith("Icosphere"))
    bpy.ops.export_scene.gltf(filepath=f"{outdir}/{nm}.glb", export_format="GLB", export_vertex_color="ACTIVE", export_yup=True, export_skins=True,
                              export_animations=False, export_materials="EXPORT", use_selection=True)
    print("dressed", nm, len(me.polygons), flush=True)
