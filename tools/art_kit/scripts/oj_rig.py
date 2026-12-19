"""Rig a normalised humanoid model (b4x/<id>_norm.glb + joints) with the people skeleton and the full people clip set.
bl/bin/python oj_rig.py -- <id> <tris> [joints.json]   (joints default b4x/<id>_auto.json; Y-up source coordinates)
- keeps the model's own materials and textures; decimates to <tris>
- main body: Blender bone-heat weights (distance weights if that fails); separate props (staffs, blades, pouches):
  rigid to the nearest bone
- arm angle measured so the shared clips lower the arms to the same relaxed pose
Writes godot_pack/assets/models/creatures/<id>/<id>.glb"""
import bpy, sys, os, json, math, numpy as np
from mathutils import Vector
sys.path.insert(0, "/home/claude/scripts")
import b3_rig as R
A = sys.argv[sys.argv.index("--") + 1:]; ID, TRIS = A[0], int(A[1]); JF = A[2] if len(A) > 2 else f"/home/claude/b4x/{ID}_auto.json"
OUT = f"/home/claude/godot_pack/assets/models/creatures/{ID}"; os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True); S = bpy.context.scene; S.render.fps = 30
bpy.ops.import_scene.gltf(filepath=f"/home/claude/b4x/{ID}_norm.glb")
ob = [o for o in S.objects if o.type == "MESH"][0]; ob.name = ID
J0 = json.load(open(JF)); J = {k: np.array(v, np.float32) for k, v in J0.items()}
# fill joints the skeleton needs from those it has
for s in (1, -1):
    if f"clav_{s}" not in J: J[f"clav_{s}"] = J["neck"] * 0.6 + J[f"shoulder_{s}"] * 0.4 - [0, 0.02, 0]
    if f"toe_{s}" not in J: J[f"toe_{s}"] = J[f"ankle_{s}"] + [0, -J[f"ankle_{s}"][1] + 0.02, 0.1]
    if f"toe_end_{s}" not in J: J[f"toe_end_{s}"] = J[f"toe_{s}"] + [0, 0, 0.06]
    for k in ("fingers", "hand_end", "thumb"):
        if f"{k}_{s}" in J and np.linalg.norm(J[f"{k}_{s}"] - J[f"wrist_{s}"]) < 1e-3: del J[f"{k}_{s}"]
if "head" not in J: J["head"] = J["neck"] + (J.get("head_top", J["neck"] + [0, 0.25, 0]) - J["neck"]) * 0.3
if "spine" not in J: J["spine"] = J["hips"] * 0.7 + J["chest"] * 0.3
if "chest" not in J: J["chest"] = J["spine"] * 0.4 + J["neck"] * 0.6
if "head_top" not in J or J["head_top"][1] < J["head"][1] + 0.05: J["head_top"] = J["head"] + [0, 0.2, 0]
# decimate (UVs kept)
bpy.context.view_layer.objects.active = ob
m = ob.modifiers.new("d", "DECIMATE"); m.ratio = min(1.0, TRIS / max(len(ob.data.polygons), 1)); m.use_collapse_triangulate = True
bpy.ops.object.modifier_apply(modifier="d")
for p in ob.data.polygons: p.use_smooth = True
rig = R.make_skeleton(S, J); bpy.ops.object.mode_set(mode="OBJECT")
# arm angle at rest (from vertical) -> how far the clips lower the arms
ang = []
for s in (1, -1):
    v = J[f"elbow_{s}"] - J[f"shoulder_{s}"]; ang.append(math.degrees(math.atan2(abs(v[0]), -v[1])))
R.ARM_DOWN = max(0.0, float(np.mean(ang)) - 8.0)
# weights
for o in S.objects: o.select_set(False)
ob.select_set(True); rig.select_set(True); bpy.context.view_layer.objects.active = rig
me = ob.data; VP = np.array([ob.matrix_world @ v.co for v in me.vertices])
# connected components on welded positions (glTF splits vertices at UV seams)
import collections
from scipy.spatial import cKDTree
par = list(range(len(VP)))
def find(a):
    while par[a] != a: par[a] = par[par[a]]; a = par[a]
    return a
def union(a, b):
    a, b = find(a), find(b)
    if a != b: par[a] = b
for e in me.edges: union(e.vertices[0], e.vertices[1])
for a, b in cKDTree(VP).query_pairs(1e-5): union(a, b)
roots = np.array([find(i) for i in range(len(VP))]); cnt = collections.Counter(roots.tolist()); main = cnt.most_common(1)[0][0]
# bone heat on a welded copy of the main body, copied back by nearest vertex
heat_ok = False
try:
    wc = ob.copy(); wc.data = ob.data.copy(); S.collection.objects.link(wc)
    for o in S.objects: o.select_set(False)
    bpy.context.view_layer.objects.active = wc; wc.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.remove_doubles(threshold=0.0005); bpy.ops.object.mode_set(mode="OBJECT")
    wc.select_set(True); rig.select_set(True); bpy.context.view_layer.objects.active = rig
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    WV = np.array([wc.matrix_world @ v.co for v in wc.data.vertices]); names = [g.name for g in wc.vertex_groups]
    WW = np.zeros((len(WV), len(names)))
    for i, v in enumerate(wc.data.vertices):
        for g in v.groups: WW[i, g.group] = g.weight
    good = (WW.sum(1) > 0).mean(); print("heat coverage", round(good, 3))
    if good > 0.5:
        nn = cKDTree(WV).query(VP)[1]
        for n in names:
            if n not in ob.vertex_groups: ob.vertex_groups.new(name=n)
        for j, n in enumerate(names):
            g = ob.vertex_groups[n]; col = WW[nn, j]
            for i in np.nonzero(col > 0.01)[0]: g.add([int(i)], float(col[i]), "REPLACE")
        heat_ok = True
    bpy.data.objects.remove(wc)
except Exception as e: print("heat failed", e)
arm = rig.data; segs = [(b.name, np.array(b.head_local), np.array(b.tail_local)) for b in arm.bones if b.use_deform and b.name != "root"]
def segd(P):
    D = np.zeros((len(P), len(segs)))
    for j, (n, a, b) in enumerate(segs):
        ab = b - a; t = np.clip(((P - a) @ ab) / max(ab @ ab, 1e-9), 0, 1); D[:, j] = np.linalg.norm(P - (a + t[:, None] * ab), axis=1)
    return D
for g in [n for n, a, b in segs]:
    if g not in ob.vertex_groups: ob.vertex_groups.new(name=g)
has = np.zeros(len(VP), bool)
for v in me.vertices: has[v.index] = len(v.groups) > 0
todo = np.arange(len(VP)) if not heat_ok else np.nonzero(~has)[0]
print("distance-weighted vertices", len(todo))
if len(todo):        # smooth distance weights where bone heat gave nothing
    D = np.full((len(VP), len(segs)), 1e9); D[todo] = np.maximum(segd(VP[todo]), 1e-4); near = np.argsort(D, 1)[:, :3]
    for i in todo:
        d0 = D[i, near[i, 0]]; w = np.exp(-((D[i, near[i]] - d0) / (0.3 * d0 + 0.01)) ** 2); w /= w.sum()
        for j, wj in zip(near[i], w):
            if wj > 0.02: ob.vertex_groups[segs[j][0]].add([int(i)], float(wj), "REPLACE")
# props and other separate parts: rigid to the bone nearest their centre (hands win when a hand touches them)
hands = [n for n, a, b in segs if n.startswith(("hand.", "fingers."))]
for r_, n_ in cnt.items():
    if r_ == main or n_ > 0.35 * len(VP): continue
    idx = np.nonzero(roots == r_)[0]; c = VP[idx].mean(0)
    D = segd(VP[idx]); dmin = D.min(0)
    hb = [j for j, (n, a, b) in enumerate(segs) if n in hands]
    j = min(hb, key=lambda j: dmin[j]) if hb and min(dmin[hb]) < 0.06 * (J["head_top"][1]) else int(np.argmin(segd(c[None])[0]))
    for g in ob.vertex_groups: g.remove(idx.tolist())
    ob.vertex_groups[segs[j][0]].add(idx.tolist(), 1.0, "REPLACE")
if ob.parent != rig:
    ob.parent = rig; mo = ob.modifiers.new("Armature", "ARMATURE"); mo.object = rig
R.LOC_SCALE = J["hips"][1] / 0.91
R.animate(rig)
for o in S.objects: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=f"{OUT}/{ID}.glb", export_format="GLB", export_yup=True, export_skins=True, export_animations=True,
                          export_animation_mode="ACTIONS", export_materials="EXPORT", export_image_format="WEBP" if hasattr(bpy.types, "Image") else "AUTO")
print("RIG", ID, len(me.vertices), "verts", len(me.polygons), "tris", "heat" if heat_ok else "distance", "arm_down", round(R.ARM_DOWN, 1), "parts", len(cnt))
