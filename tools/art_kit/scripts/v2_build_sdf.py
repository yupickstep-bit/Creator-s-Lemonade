"""Creatures v2 (Blender): sculpted high mesh (b4v2/<id>_hi.npz) -> fur/scale detail and painterly paint on the sculpt
-> decimated, UV-unwrapped game mesh with baked albedo, normal and ORM -> b4v2/<id>_low.glb (then the rig script).
Run: bl/bin/python v2_build_sdf.py -- <id> <tris> [tex] [recipe]"""
import bpy, sys, os, json, math, numpy as np
from mathutils import Vector
sys.path.insert(0, "/home/claude/scripts")
import v2_detail as DT
from scipy.spatial import cKDTree
A = sys.argv[sys.argv.index("--") + 1:]; ID = A[0]; TRIS = int(A[1]); TEX = int(A[2]) if len(A) > 2 else 2048; REC = A[3] if len(A) > 3 else ID
TD = f"/home/claude/b4v2/{ID}_tex"; os.makedirs(TD, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True); S = bpy.context.scene
def bl(p): return Vector((p[0], -p[2], p[1]))
SRC = f"/home/claude/b4v2/{ID}_hi.npz" if os.path.exists(f"/home/claude/b4v2/{ID}_hi.npz") else f"/home/claude/b4/{ID}_raw.npz"
JF = f"/home/claude/b4v2/{ID}_joints.json" if os.path.exists(f"/home/claude/b4v2/{ID}_joints.json") else f"/home/claude/b4/{ID}_joints.json"
d = np.load(SRC); J = json.load(open(JF)); M_ = J.get("meta", {})
H = M_.get("H") or M_.get("height") or (M_.get("k", 1.0) * 1.8)
V, F, C, EYE = d["v"], d["f"], d["col"], d["eye"]
me = bpy.data.meshes.new(ID + "_hi"); me.from_pydata([tuple(bl(v)) for v in V], [], F.tolist()); me.update()
hi = bpy.data.objects.new(ID + "_hi", me); S.collection.objects.link(hi); bpy.context.view_layer.objects.active = hi
bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.remove_doubles(threshold=0.00003)
bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode="OBJECT")
for p in me.polygons: p.use_smooth = True
# ---------------- low (game) mesh: decimate + unwrap ----------------
low = hi.copy(); low.data = hi.data.copy(); low.name = ID; S.collection.objects.link(low)
bpy.context.view_layer.objects.active = low
m = low.modifiers.new("d", "DECIMATE"); m.ratio = min(1.0, TRIS / len(low.data.polygons)); m.use_collapse_triangulate = True
bpy.ops.object.modifier_apply(modifier="d")
for o in S.objects: o.select_set(False)
low.select_set(True); bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.004, area_weight=0.0, scale_to_bounds=True)
bpy.ops.object.mode_set(mode="OBJECT")
print("low", len(low.data.polygons), "tris", flush=True)
# ---------------- detail and paint on the sculpt ----------------
if len(hi.data.vertices) < 40000:   # subdividing bigger meshes ran out of memory (goat, rat, rooster, deer)
    bpy.context.view_layer.objects.active = hi; ms = hi.modifiers.new("s", "SUBSURF"); ms.levels = 1; bpy.ops.object.modifier_apply(modifier="s")
hm = hi.data; n = len(hm.vertices)
P = np.zeros(n * 3, np.float32); hm.vertices.foreach_get("co", P); P = P.reshape(-1, 3)
Nn = np.zeros(n * 3, np.float32); hm.vertices.foreach_get("normal", Nn); Nn = Nn.reshape(-1, 3)
Py = np.stack([P[:, 0], P[:, 2], -P[:, 1]], 1); Ny = np.stack([Nn[:, 0], Nn[:, 2], -Nn[:, 1]], 1)
_, nn = cKDTree(V).query(Py); col = C[nn]; eye = EYE[nn]
sk = H / 0.85
# fur flow: back along the body, down the legs, back from the nose on the head
flow = np.tile(np.array([0, -0.25, -1.0], np.float32), (n, 1))
legs = np.clip((0.5 * H - Py[:, 1]) / (0.15 * H), 0, 1)
flow = flow * (1 - legs[:, None]) + np.array([0, -1, -0.1]) * legs[:, None]
flow -= Ny * (flow * Ny).sum(1, keepdims=True); flow /= np.maximum(np.linalg.norm(flow, axis=1, keepdims=True), 1e-6)
def streak(freq, along=0.12, seed=0):
    Q = Py - flow * (Py * flow).sum(1, keepdims=True) * (1 - along)     # squash the noise along the flow -> streaks
    return DT.vnoise(Q * freq, 1.0, seed)
RECS = json.load(open("/home/claude/scripts/v2_recipes.json"))
R_ = RECS.get(REC) or json.load(open("/home/claude/b4v2/auto_recipes.json"))[REC]
fur = R_.get("fur", 0.0) * sk
strands = 0.45 * streak(300 / sk, 0.07, 1) + 0.25 * streak(700 / sk, 0.07, 2) + 0.3 * streak(110 / sk, 0.12, 3)
clump, _e = DT.cells(Py / sk - flow * (Py / sk * flow).sum(1, keepdims=True) * 0.6, 24, 4)
disp = (fur if R_.get('detail', 'fur') == 'fur' else 0.0) * (0.55 * strands + 0.45 * (0.5 - clump)) * (1 - 0.7 * (col[:, 2] > 0.5)) * (1 - eye)
disp += R_.get("long", 0.0) * sk * col[:, 1] * (0.6 * streak(250 / sk, 0.06, 5) + 0.4 * streak(60 / sk, 0.15, 6))
disp += 0.0012 * sk * DT.fbm(Py / sk, 30, 2, 7) * (col[:, 2] > 0.5)                       # hoof / claw grain
kind = R_.get("detail", "fur")
if kind == "scales":
    f1, edge = DT.cells(Py / sk - flow * (Py / sk * flow).sum(1, keepdims=True) * 0.35, R_.get("scale_freq", 90), 11)
    disp += R_.get("scale_amp", 0.002) * sk * (np.clip(edge * 3, 0, 1) - 0.5) * (1 - eye)
if kind == "chitin":
    disp += 0.0015 * sk * DT.fbm(Py / sk, 40, 2, 12) - 0.003 * sk * np.clip(1 - DT.cells(Py / sk, 12, 13)[1] * 8, 0, 1)
if kind in ("hide", "bone", "slime"):
    disp += (0.0025 if kind == "hide" else 0.0012) * sk * (DT.ridged(Py / sk, 30, 3, 14) - 0.4) + (0.002 * sk * (DT.cells(Py / sk, 60, 15)[1] < 0.03) if kind == "bone" else 0)
if kind == "feathers":
    f1, edge = DT.cells(Py / sk - flow * (Py / sk * flow).sum(1, keepdims=True) * 0.6, 40, 16)
    disp += 0.0025 * sk * np.clip(f1, 0, 1) + 0.0008 * sk * streak(500 / sk, 0.05, 17)
P2 = P + Nn * disp[:, None]; hm.vertices.foreach_set("co", P2.ravel()); hm.update()
# paint: base coat with countershading, a darker saddle, markings, strands
def c3(x): return np.array(x, np.float32)
up = np.clip(Ny[:, 1], -1, 1); belly = np.clip(-up * 1.4 - 0.1, 0, 1)
yt = Py[:, 1] / max(Py[:, 1].max(), 1e-6); back = np.clip(up * 1.1, 0, 1) * np.clip((yt - 0.55) * 4, 0, 1) * np.clip(1 - np.abs(Py[:, 0]) / (0.25 * H), 0, 1)
back = np.clip(back * 1.6, 0, 1)
base = c3(R_["coat"]) * (1 - belly[:, None]) + c3(R_["belly"]) * belly[:, None]
base = base * (1 - back[:, None] * R_.get("saddle_amt", 0.6)) + c3(R_.get("saddle", R_["coat"])) * back[:, None] * R_.get("saddle_amt", 0.6)
mott = 0.5 + 0.5 * DT.fbm(Py / sk, 6, 3, 8); base = base * (0.82 + 0.36 * mott[:, None])
tip = 0.5 + 0.5 * strands; base = base * (0.75 + 0.5 * tip[:, None]) if R_.get('detail', 'fur') == 'fur' else base * (0.9 + 0.2 * tip[:, None])                       # light fur tips, dark roots
for mk in R_.get("marks", []):                                                             # painted markings: name, centre, radius, colour
    c = c3(mk[1]) * sk; r = mk[2] * sk; w = np.clip(1 - np.linalg.norm(Py - c, axis=1) / r, 0, 1) ** 1.5 * (0.7 + 0.3 * mott)
    base = base * (1 - w[:, None]) + c3(mk[3]) * w[:, None]
socks = np.clip((R_.get("sock_h", 0) * H - Py[:, 1]) / (0.05 * H), 0, 1) if R_.get("sock_h") else 0
if R_.get("sock_h"): base = base * (1 - socks[:, None]) + c3(R_["sock"]) * socks[:, None]
base = np.where((col[:, 1] > 0.5)[:, None], c3(R_.get("long_col", R_["coat"])) * (0.7 + 0.6 * tip[:, None]), base)
base = np.where((col[:, 2] > 0.5)[:, None], c3(R_["keratin"]) * (0.8 + 0.3 * mott[:, None]), base)
base = np.where((eye > 0)[:, None], c3(R_["eye"]), base)
# cavities darker (curvature)
E = np.zeros(len(hm.edges) * 2, np.int64); hm.edges.foreach_get("vertices", E); E = E.reshape(-1, 2)
acc = np.zeros((n, 3)); cnt = np.zeros(n); np.add.at(acc, E[:, 0], P2[E[:, 1]]); np.add.at(acc, E[:, 1], P2[E[:, 0]]); np.add.at(cnt, E[:, 0], 1); np.add.at(cnt, E[:, 1], 1)
hm.update(); N2 = np.zeros(n * 3, np.float32); hm.vertices.foreach_get("normal", N2); N2 = N2.reshape(-1, 3)
el = np.linalg.norm(P2[E[:, 0]] - P2[E[:, 1]], axis=1).mean(); curv = np.clip(((acc / np.maximum(cnt, 1)[:, None] - P2) * N2).sum(1) / (el * 0.4), -1, 1)
base = base * (1 + 0.25 * np.clip(curv, 0, 1))[:, None] * (1 - 0.45 * np.clip(-curv, 0, 1))[:, None]
rough = np.where(eye > 0, 0.08, np.where(col[:, 2] > 0.5, 0.45, R_.get("rough", 0.8))) + 0.08 * DT.fbm(Py / sk, 20, 2, 9)
def lin(c): c = np.clip(c, 0, 1); return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
ca = hm.color_attributes.new("Paint", "FLOAT_COLOR", "POINT"); ca.data.foreach_set("color", np.hstack([lin(base), np.ones((n, 1))]).astype(np.float32).ravel())
GLOW = R_.get("glow")
if GLOW:
    gl = np.zeros((n, 3), np.float32); gm = (col[:, 1] > 0.5) * (0.5 + 0.5 * tip) if R_.get("glow_long", True) else 0
    gl += np.array(GLOW, np.float32) * np.asarray(gm, np.float32)[..., None] if np.ndim(gm) else 0
    gl += np.array(R_["eye"], np.float32) * (eye > 0)[:, None]
    ga = hm.color_attributes.new("Glow", "FLOAT_COLOR", "POINT"); ga.data.foreach_set("color", np.hstack([lin(np.clip(gl, 0, 1)), np.ones((n, 1))]).astype(np.float32).ravel())
ra = hm.color_attributes.new("Rough", "FLOAT_COLOR", "POINT"); ra.data.foreach_set("color", np.hstack([np.repeat(np.clip(rough, 0, 1)[:, None], 3, 1), np.ones((n, 1))]).astype(np.float32).ravel())
# ---------------- bake ----------------
S.render.engine = "CYCLES"; S.cycles.device = "CPU"; S.render.bake.margin = 16
try: S.render.bake.margin_type = "EXTEND"
except Exception: pass
def img(name, nonc=False):
    im = bpy.data.images.new(name, TEX, TEX); im.colorspace_settings.name = "Non-Color" if nonc else "sRGB"; return im
def target_mat(im):
    mt = bpy.data.materials.new("bake"); mt.use_nodes = True; nt = mt.node_tree; t = nt.nodes.new("ShaderNodeTexImage"); t.image = im; nt.nodes.active = t
    low.data.materials.clear(); low.data.materials.append(mt)
SCL = {"scales": (R_.get("scale_tex", 34.0) / sk, 0.55), "chitin": (14.0 / sk, 0.25), "hide": (60.0 / sk, 0.15), "bone": (40.0 / sk, 0.12)}.get(R_.get("detail", "fur"))
def micro(nt, N_, L_):
    """resolution-independent micro detail (scales, plates, pores) for the normal and colour bakes"""
    tc = N_.new("ShaderNodeTexCoord"); vo = N_.new("ShaderNodeTexVoronoi"); vo.feature = "DISTANCE_TO_EDGE"; vo.inputs["Scale"].default_value = SCL[0]
    L_.new(tc.outputs["Object"], vo.inputs["Vector"]); mr = N_.new("ShaderNodeMapRange"); mr.inputs[1].default_value = 0.0; mr.inputs[2].default_value = 0.12
    L_.new(vo.outputs["Distance"], mr.inputs[0]); return mr
def src_mat(attr, normal=False):
    mt = bpy.data.materials.new("src_" + attr); mt.use_nodes = True; nt = mt.node_tree; N_ = nt.nodes; L_ = nt.links
    for x in list(N_): N_.remove(x)
    o = N_.new("ShaderNodeOutputMaterial")
    if normal:
        b = N_.new("ShaderNodeBsdfPrincipled"); L_.new(b.outputs[0], o.inputs["Surface"])
        if SCL:
            mr = micro(nt, N_, L_); bp = N_.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = SCL[1]; bp.inputs["Distance"].default_value = 0.004 * sk
            L_.new(mr.outputs[0], bp.inputs["Height"]); L_.new(bp.outputs[0], b.inputs["Normal"])
    else:
        a = N_.new("ShaderNodeAttribute"); a.attribute_name = attr; e = N_.new("ShaderNodeEmission")
        if SCL and attr == "Paint":
            mr = micro(nt, N_, L_); mx = N_.new("ShaderNodeMix"); mx.data_type = "RGBA"; mx.blend_type = "MULTIPLY"; L_.new(a.outputs["Color"], mx.inputs[6])
            ml = N_.new("ShaderNodeMapRange"); ml.inputs[3].default_value = 0.55; ml.inputs[4].default_value = 1.08; L_.new(mr.outputs[0], ml.inputs[0])
            L_.new(ml.outputs[0], mx.inputs[7]); mx.inputs[0].default_value = 1.0; L_.new(mx.outputs[2], e.inputs["Color"])
        else: L_.new(a.outputs["Color"], e.inputs["Color"])
        L_.new(e.outputs[0], o.inputs["Surface"])
    hi.data.materials.clear(); hi.data.materials.append(mt)
def bake(kind, im, attr=None):
    target_mat(im)
    if attr: src_mat(attr)
    for o in S.objects: o.select_set(False)
    hi.select_set(True); low.select_set(True); bpy.context.view_layer.objects.active = low
    S.render.bake.use_selected_to_active = True; S.render.bake.cage_extrusion = 0.012 * H; S.render.bake.max_ray_distance = 0.03 * H
    if kind == "NORMAL": S.render.bake.normal_space = "TANGENT"
    S.cycles.samples = 48 if kind == "AO" else 1
    bpy.ops.object.bake(type=kind); im.filepath_raw = f"{TD}/{im.name}.png"; im.file_format = "PNG"; im.save(); print("baked", kind, flush=True)
alb = img("albedo"); bake("EMIT", alb, "Paint")
rgh = img("rough", True); bake("EMIT", rgh, "Rough")
nor = img("normal", True); src_mat("Paint", normal=True); bake("NORMAL", nor)
ao = img("ao", True); bake("AO", ao)
emi = None
if GLOW: emi = img("emission"); bake("EMIT", emi, "Glow")
def px(im): a = np.zeros(TEX * TEX * 4, np.float32); im.pixels.foreach_get(a); return a.reshape(TEX, TEX, 4)
aop = px(ao)[..., 0]; o = np.ones((TEX, TEX, 4), np.float32); o[..., 0] = 0.35 + 0.65 * aop; o[..., 1] = px(rgh)[..., 0]; o[..., 2] = 0
orm = img("orm", True); orm.pixels.foreach_set(o.ravel()); orm.filepath_raw = f"{TD}/orm.png"; orm.file_format = "PNG"; orm.save()
ab = px(alb); ab[..., :3] *= (0.6 + 0.4 * aop)[..., None]; alb.pixels.foreach_set(ab.ravel()); alb.save()
bpy.data.objects.remove(hi)
mt = bpy.data.materials.new(ID); mt.use_nodes = True; nt = mt.node_tree; N_ = nt.nodes; L_ = nt.links; bsdf = N_["Principled BSDF"]
ta = N_.new("ShaderNodeTexImage"); ta.image = alb; L_.new(ta.outputs[0], bsdf.inputs["Base Color"])
tn = N_.new("ShaderNodeTexImage"); tn.image = nor; nm = N_.new("ShaderNodeNormalMap"); L_.new(tn.outputs[0], nm.inputs["Color"]); L_.new(nm.outputs[0], bsdf.inputs["Normal"])
to = N_.new("ShaderNodeTexImage"); to.image = orm; sp = N_.new("ShaderNodeSeparateColor"); L_.new(to.outputs[0], sp.inputs[0])
L_.new(sp.outputs[1], bsdf.inputs["Roughness"]); L_.new(sp.outputs[2], bsdf.inputs["Metallic"])
g = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree"); g.interface.new_socket("Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
gn = N_.new("ShaderNodeGroup"); gn.node_tree = g; L_.new(sp.outputs[0], gn.inputs["Occlusion"])
if emi is not None:
    te = N_.new("ShaderNodeTexImage"); te.image = emi; L_.new(te.outputs[0], bsdf.inputs["Emission Color"]); bsdf.inputs["Emission Strength"].default_value = 2.5
low.data.materials.clear(); low.data.materials.append(mt)
for o in S.objects: o.select_set(o == low)
bpy.ops.export_scene.gltf(filepath=f"/home/claude/b4v2/{ID}_low.glb", export_format="GLB", use_selection=True, export_yup=True, export_materials="EXPORT")
print("DONE", ID, len(low.data.vertices), "verts", flush=True)
