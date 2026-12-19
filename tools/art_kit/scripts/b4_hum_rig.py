"""Batch 4 group 4 (Blender): rig a humanoid monster from b4/<id>_raw.npz with the people skeleton (scaled) and the
people animation set, so monsters share every people clip. Skin weights come from the nearest MakeHuman body vertex.
Vertex colour: R skin/hide, G cloth/hair, B bone/horn/metal, A 0 on glowing eyes; UVMap/UV2 = rest positions (mode 2).
Run: bl/bin/python b4_hum_rig.py -- <id> [tris]"""
import bpy, sys, json, numpy as np
sys.path.insert(0, "/home/claude/scripts")
import b3_rig as R
from scipy.spatial import cKDTree
args = sys.argv[sys.argv.index("--") + 1:]; SID = args[0]; TRIS = int(args[1]) if len(args) > 1 else 9000
OUT = f"/home/claude/godot_pack/assets/models/creatures/{SID}"
import os; os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True); S = bpy.context.scene; S.render.fps = 30
d = np.load(f"/home/claude/b4/{SID}_raw.npz"); Jr = json.load(open(f"/home/claude/b4/{SID}_joints.json"))
k = Jr["meta"]["k"]; J = {n: np.asarray(v, np.float32) if isinstance(v, list) else v for n, v in Jr.items() if n != "meta"}
_V2ID = SID
import os
V2 = os.path.exists(f"/home/claude/b4v2/{_V2ID}_low.glb") and os.environ.get("V1") != "1"
if V2:      # creatures v2: baked, UV-mapped game mesh with its own textures
    bpy.ops.import_scene.gltf(filepath=f"/home/claude/b4v2/{_V2ID}_low.glb")
    body = [o for o in S.objects if o.type == "MESH"][0]; me = body.data
    bpy.context.view_layer.objects.active = body; bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for o in list(S.objects):
        if o != body: bpy.data.objects.remove(o)
    for p in me.polygons: p.use_smooth = True
    P = np.array([v.co[:] for v in me.vertices]); Yup = np.stack([P[:, 0], P[:, 2], -P[:, 1]], 1)
    li = np.zeros(len(me.loops), np.int64); me.loops.foreach_get("vertex_index", li)
else:
    V, F, C, EYE = d["v"], d["f"], d["col"], d["eye"]
    me = bpy.data.meshes.new(SID); me.from_pydata([tuple(R.bl(v)) for v in V], [], F.tolist()); me.update()
    ca = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    ca.data.foreach_set("color", np.hstack([C, np.where(EYE, 0.0, 1.0)[:, None]]).astype(np.float32).ravel())
    body = bpy.data.objects.new(SID, me); S.collection.objects.link(body); bpy.context.view_layer.objects.active = body
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.remove_doubles(threshold=0.00005)
    bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode="OBJECT")
    m = body.modifiers.new("d", "DECIMATE"); m.ratio = min(1.0, TRIS / len(me.polygons)); m.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier="d"); me = body.data
    for p in me.polygons: p.use_smooth = True
    P = np.array([v.co[:] for v in me.vertices]); Yup = np.stack([P[:, 0], P[:, 2], -P[:, 1]], 1)
    li = np.zeros(len(me.loops), np.int64); me.loops.foreach_get("vertex_index", li)
    u1 = me.uv_layers.new(name="UVMap"); u2 = me.uv_layers.new(name="UV2")
    u1.data.foreach_set("uv", Yup[li][:, :2].astype(np.float32).ravel()); u2.data.foreach_set("uv", np.stack([Yup[li][:, 2], np.zeros(len(li))], 1).astype(np.float32).ravel())
    mat = bpy.data.materials.new("creature"); me.materials.append(mat)
rig = R.make_skeleton(S, J); bpy.ops.object.mode_set(mode="OBJECT")
# weights from the scaled MakeHuman body: average of the 4 nearest body vertices
B = np.load("/home/claude/b3/m_built.npz"); BV = B["v"] * k; Wt = B["weights"]; bn = [str(b) for b in B["bones"]]
dist, idx = cKDTree(BV).query(Yup, 4); w = 1 / (dist + 1e-4); w /= w.sum(1, keepdims=True)
W = (Wt[idx] * w[..., None]).sum(1); W /= np.maximum(W.sum(1, keepdims=True), 1e-6)
for o in S.objects: o.select_set(False)
body.select_set(True); rig.select_set(True); bpy.context.view_layer.objects.active = rig
bpy.ops.object.parent_set(type="ARMATURE_NAME")
for j, b in enumerate(bn):
    if b not in rig.data.bones: continue
    vg = body.vertex_groups.get(b) or body.vertex_groups.new(name=b)
    for i in np.nonzero(W[:, j] > 0.01)[0]: vg.add([int(i)], float(W[i, j]), "REPLACE")
R.LOC_SCALE = k
R.animate(rig)
for o in S.objects: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=f"{OUT}/{SID}.glb", export_format="GLB", export_vertex_color="ACTIVE", export_yup=True, export_skins=True,
                          export_animations=True, export_animation_mode="ACTIONS", export_materials="EXPORT")
print(SID, len(me.vertices), "verts", len(me.polygons), "tris", "scale", k, "clips", len(bpy.data.actions))
