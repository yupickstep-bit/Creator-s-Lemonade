"""Creatures v2 (Blender): MakeHuman-based monster -> sculpted high-detail copy -> baked textures on the game mesh ->
people skeleton, MakeHuman skin weights, all people clips -> godot_pack/assets/models/creatures/<id>/<id>.glb
Textures (albedo, normal, ORM) are baked from the detailed copy onto MakeHuman's own UVs.
Run: bl/bin/python v2_build_mh.py -- <id> [texsize] [subdiv]"""
import bpy, sys, os, json, math, numpy as np
from mathutils import Vector, Matrix
sys.path.insert(0, "/home/claude/scripts")
import b3_rig as R, v2_detail as DT
from scipy.spatial import cKDTree
A = sys.argv[sys.argv.index("--") + 1:]; ID = A[0]; TEX = int(A[1]) if len(A) > 1 else 2048; SUB = int(A[2]) if len(A) > 2 else 2
OUT = f"/home/claude/godot_pack/assets/models/creatures/{ID}"; os.makedirs(OUT, exist_ok=True)
TD = f"/home/claude/b4v2/{ID}_tex"; os.makedirs(TD, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True); S = bpy.context.scene; S.render.fps = 30
d = np.load(f"/home/claude/b4v2/{ID}_base.npz"); J = {k: (np.array(v, np.float32) if isinstance(v, list) else v) for k, v in json.load(open(f"/home/claude/b4v2/{ID}_joints.json")).items()}
H = J["meta"]["height"]; KIND = J["meta"]["skin"]
V, Q, UV = d["v"], d["q"], d["uv"]
bl = R.bl
# ---------------- low (game) mesh ----------------
me = bpy.data.meshes.new(ID); me.from_pydata([tuple(bl(v)) for v in V], [], Q.tolist()); me.update()
uvl = me.uv_layers.new(name="UVMap"); uvl.data.foreach_set("uv", UV.reshape(-1, 2).ravel())
low = bpy.data.objects.new(ID, me); S.collection.objects.link(low)
for p in me.polygons: p.use_smooth = True
masks_low = {k[2:]: d[k] for k in d.files if k.startswith("r_")}
# loincloth / wraps mask on the low mesh (painted and sculpted into the skin layer)
hipY = J["hips"][1]; Yl = V[:, 1]; Xl = V[:, 0]; Zl = V[:, 2]
bn0 = [str(b) for b in d["bones"]]; WW = d["weights"]
torso = WW[:, [bn0.index(b) for b in ("hips", "thigh.L", "thigh.R", "spine")]].sum(1) > 0.5
band = torso & (Yl > hipY - 0.13 * H / 1.8) & (Yl < hipY + 0.04 * H / 1.8)
flap = torso & (Yl > hipY - 0.3 * H / 1.8) & (Yl <= hipY - 0.13 * H / 1.8) & (np.abs(Xl) < 0.065 * H / 1.8)
masks_low["cloth"] = np.zeros(len(V), np.float32); CLOTH_BAND = band
masks_low["limbs"] = 1 - masks_low["head"]
# ---------------- high (sculpt) copy ----------------
hi = low.copy(); hi.data = low.data.copy(); hi.name = ID + "_hi"; S.collection.objects.link(hi)
bpy.context.view_layer.objects.active = hi
m = hi.modifiers.new("s", "SUBSURF"); m.levels = SUB; m.render_levels = SUB; m.subdivision_type = "CATMULL_CLARK"
bpy.ops.object.modifier_apply(modifier="s")
hm = hi.data; n = len(hm.vertices)
P = np.zeros(n * 3, np.float32); hm.vertices.foreach_get("co", P); P = P.reshape(-1, 3)
Nn = np.zeros(n * 3, np.float32); hm.vertices.foreach_get("normal", Nn); Nn = Nn.reshape(-1, 3)
Py = np.stack([P[:, 0], P[:, 2], -P[:, 1]], 1); Ny = np.stack([Nn[:, 0], Nn[:, 2], -Nn[:, 1]], 1)
dist, nn = cKDTree(V).query(Py, 3); w = 1 / (dist + 1e-5); w /= w.sum(1, keepdims=True)
masks = {k: (v[nn] * w).sum(1) for k, v in masks_low.items()}
jw = np.zeros(len(Py))
for jn in ("elbow_1", "elbow_-1", "knee_1", "knee_-1", "wrist_1", "wrist_-1", "neck"):
    jw = np.maximum(jw, np.exp(-np.sum((Py - J[jn]) ** 2, 1) / (0.06 * H / 1.8) ** 2))
masks["folds"] = np.clip(masks["head"] * 0.2 + masks.get("eyelids", 0) * 1.2 + masks.get("nose", 0) + masks.get("lips", 0) * 0.6 + masks.get("brows", 0) + jw, 0, 1.6)
masks["knuckles"] = masks.get("fingers_tip", 0) * 0.5
disp = DT.detail(Py, Ny, KIND, masks, H)
# cloth: a raised, folded wrap where the mask is
cl = masks["cloth"]
fold = 0.5 + 0.5 * np.sin(Py[:, 0] * 90 / (H / 1.8) + 3 * DT.fbm(Py, 6, 2, 40))
disp = disp * (1 - cl) + cl * (0.006 * H / 1.8 + 0.0025 * fold + 0.0012 * DT.fbm(Py, 60, 2, 41))
P2 = P + Nn * disp[:, None]
hm.vertices.foreach_set("co", P2.ravel()); hm.update()
# curvature (umbrella operator along the normal), for painting
E = np.zeros(len(hm.edges) * 2, np.int64); hm.edges.foreach_get("vertices", E); E = E.reshape(-1, 2)
acc = np.zeros((n, 3)); cnt = np.zeros(n)
np.add.at(acc, E[:, 0], P2[E[:, 1]]); np.add.at(acc, E[:, 1], P2[E[:, 0]]); np.add.at(cnt, E[:, 0], 1); np.add.at(cnt, E[:, 1], 1)
lap = acc / np.maximum(cnt, 1)[:, None] - P2; hm.update(); Nn = np.zeros(n * 3, np.float32); hm.vertices.foreach_get("normal", Nn)
el = np.linalg.norm(P2[E[:, 0]] - P2[E[:, 1]], axis=1).mean()
curv = (lap * Nn.reshape(-1, 3)).sum(1) / (el * 0.35)
curv = np.clip(curv, -1, 1)
C, Rg = DT.paint(Py, Ny, disp, curv, KIND, masks, H)
clc = np.array([0.24, 0.17, 0.11]) * (0.75 + 0.5 * fold[:, None]) * (0.85 + 0.3 * (0.5 + 0.5 * DT.fbm(Py, 20, 3, 42)))[:, None]
clc = clc * (1 - 0.5 * np.clip(-curv, 0, 1))[:, None]
C = C * (1 - cl[:, None]) + clc * cl[:, None]; Rg = Rg * (1 - cl) + 0.85 * cl
def lin(c): return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
ca = hm.color_attributes.new("Paint", "FLOAT_COLOR", "POINT"); ca.data.foreach_set("color", np.hstack([lin(C), np.ones((n, 1))]).astype(np.float32).ravel())
ra = hm.color_attributes.new("Rough", "FLOAT_COLOR", "POINT"); ra.data.foreach_set("color", np.hstack([np.repeat(Rg[:, None], 3, 1), np.ones((n, 1))]).astype(np.float32).ravel())
print("high", n, "verts", flush=True)
# ---------------- bake ----------------
S.render.engine = "CYCLES"; S.cycles.device = "CPU"; S.cycles.samples = 16; S.render.bake.margin = 8
def img(name, nonc=False):
    im = bpy.data.images.new(name, TEX, TEX, float_buffer=False); im.colorspace_settings.name = "Non-Color" if nonc else "sRGB"; return im
def target_mat(im):
    mt = bpy.data.materials.new("bake"); mt.use_nodes = True; nt = mt.node_tree
    t = nt.nodes.new("ShaderNodeTexImage"); t.image = im; nt.nodes.active = t
    low.data.materials.clear(); low.data.materials.append(mt)
def src_mat(attr):
    mt = bpy.data.materials.new("src_" + attr); mt.use_nodes = True; nt = mt.node_tree; N_ = nt.nodes; L_ = nt.links
    for x in list(N_): N_.remove(x)
    a = N_.new("ShaderNodeAttribute"); a.attribute_name = attr; e = N_.new("ShaderNodeEmission"); o = N_.new("ShaderNodeOutputMaterial")
    L_.new(a.outputs["Color"], e.inputs["Color"]); L_.new(e.outputs[0], o.inputs["Surface"])
    hi.data.materials.clear(); hi.data.materials.append(mt)
def bake(kind, im, attr=None):
    target_mat(im)
    if attr: src_mat(attr)
    for o in S.objects: o.select_set(False)
    hi.select_set(True); low.select_set(True); bpy.context.view_layer.objects.active = low
    S.render.bake.use_selected_to_active = True; S.render.bake.cage_extrusion = 0.035 * H / 1.8; S.render.bake.max_ray_distance = 0.08 * H / 1.8
    if kind == "NORMAL": S.render.bake.normal_space = "TANGENT"
    S.cycles.samples = 64 if kind == "AO" else 1
    bpy.ops.object.bake(type=kind)
    im.filepath_raw = f"{TD}/{im.name}.png"; im.file_format = "PNG"; im.save()
    print("baked", kind, flush=True)
alb = img("albedo"); bake("EMIT", alb, "Paint")
rgh = img("rough", True); bake("EMIT", rgh, "Rough")
nor = img("normal", True); src_mat("Paint"); bake("NORMAL", nor)
ao = img("ao", True); bake("AO", ao)
# ORM = AO, roughness, metal 0
def px(im): a = np.zeros(TEX * TEX * 4, np.float32); im.pixels.foreach_get(a); return a.reshape(TEX, TEX, 4)
o = np.ones((TEX, TEX, 4), np.float32); aop = px(ao)[..., 0]; o[..., 0] = 0.35 + 0.65 * aop; o[..., 1] = px(rgh)[..., 0]; o[..., 2] = 0
orm = img("orm", True); orm.pixels.foreach_set(o.ravel()); orm.filepath_raw = f"{TD}/orm.png"; orm.file_format = "PNG"; orm.save()
# albedo with a touch of baked AO in the creases (painterly)
ab = px(alb); ab[..., :3] *= (0.55 + 0.45 * aop)[..., None]; alb.pixels.foreach_set(ab.ravel()); alb.save()
bpy.data.objects.remove(hi)
# ---------------- game material ----------------
mt = bpy.data.materials.new(ID); mt.use_nodes = True; nt = mt.node_tree; N_ = nt.nodes; L_ = nt.links; bsdf = N_["Principled BSDF"]
ta = N_.new("ShaderNodeTexImage"); ta.image = alb; L_.new(ta.outputs[0], bsdf.inputs["Base Color"])
tn = N_.new("ShaderNodeTexImage"); tn.image = nor; nm = N_.new("ShaderNodeNormalMap"); L_.new(tn.outputs[0], nm.inputs["Color"]); L_.new(nm.outputs[0], bsdf.inputs["Normal"])
to = N_.new("ShaderNodeTexImage"); to.image = orm; sp = N_.new("ShaderNodeSeparateColor"); L_.new(to.outputs[0], sp.inputs[0])
L_.new(sp.outputs[1], bsdf.inputs["Roughness"]); L_.new(sp.outputs[2], bsdf.inputs["Metallic"])
g = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree"); g.interface.new_socket("Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
gn = N_.new("ShaderNodeGroup"); gn.node_tree = g; L_.new(sp.outputs[0], gn.inputs["Occlusion"])
low.data.materials.clear(); low.data.materials.append(mt)
# ---------------- loincloth: belt + ragged front and back flaps (real geometry, fabric textures) ----------------
def tex_mat(name, st, tint, metal=0.0):
    TX = "/home/claude/godot_pack/assets/textures/" + st + "/high/"
    mt_ = bpy.data.materials.new(name); mt_.use_nodes = True; nt_ = mt_.node_tree; N2 = nt_.nodes; L2 = nt_.links; b_ = N2["Principled BSDF"]
    t1 = N2.new("ShaderNodeTexImage"); t1.image = bpy.data.images.load(TX + "albedo.webp"); mx = N2.new("ShaderNodeMix"); mx.data_type = "RGBA"; mx.blend_type = "MULTIPLY"
    mx.inputs[0].default_value = 1.0; L2.new(t1.outputs[0], mx.inputs[6]); mx.inputs[7].default_value = (*[c * 1.2 for c in tint], 1); L2.new(mx.outputs[2], b_.inputs["Base Color"])
    t2 = N2.new("ShaderNodeTexImage"); t2.image = bpy.data.images.load(TX + "normal.webp"); t2.image.colorspace_settings.name = "Non-Color"
    nm_ = N2.new("ShaderNodeNormalMap"); L2.new(t2.outputs[0], nm_.inputs["Color"]); L2.new(nm_.outputs[0], b_.inputs["Normal"])
    t3 = N2.new("ShaderNodeTexImage"); t3.image = bpy.data.images.load(TX + "orm.webp"); t3.image.colorspace_settings.name = "Non-Color"
    sp_ = N2.new("ShaderNodeSeparateColor"); L2.new(t3.outputs[0], sp_.inputs[0]); L2.new(sp_.outputs[1], b_.inputs["Roughness"]); b_.inputs["Metallic"].default_value = metal
    return mt_
k_ = H / 1.8; rng = np.random.default_rng(7)
band_y = hipY + 0.01 * k_
ring = V[CLOTH_BAND & (np.abs(Yl - band_y) < 0.03 * k_)]
cx, cz = ring[:, 0].mean(), ring[:, 2].mean(); rx = np.abs(ring[:, 0] - cx).max() + 0.012 * k_; rz = np.abs(ring[:, 2] - cz).max() + 0.012 * k_
verts = []; faces = []; uvs = []
nb = 32
for j, yy in enumerate((band_y - 0.03 * k_, band_y + 0.012 * k_)):
    for i in range(nb):
        a = 2 * np.pi * i / nb; verts.append((cx + rx * np.sin(a) * 1.04, yy, cz + rz * np.cos(a) * 1.04))
for i in range(nb):
    faces.append((i, (i + 1) % nb, nb + (i + 1) % nb, nb + i))
    uvs.append([(i / nb * 3, 0), ((i + 1) / nb * 3, 0), ((i + 1) / nb * 3, 0.15), (i / nb * 3, 0.15)])
def flap(front):
    sgn = 1 if front else -1; W_ = 0.2 * k_; L_ = 0.3 * k_ * (1.0 if front else 1.15); nx, ny = 6, 10; base = len(verts)
    zt = cz + rz * 1.02 * sgn
    for r in range(ny + 1):
        for c in range(nx + 1):
            u = c / nx - 0.5; v = r / ny
            yy = band_y - 0.02 * k_ - L_ * v * (1 - (0.25 * rng.random() if r == ny else 0))
            zz = zt + sgn * (0.035 * k_ * v + 0.012 * k_ * np.sin(u * 9 + v * 3) * v) ; xx = cx + u * W_ * (1 + 0.15 * v) + 0.01 * k_ * np.sin(v * 7 + u * 4)
            verts.append((xx, yy, zz))
    for r in range(ny):
        for c in range(nx):
            i0 = base + r * (nx + 1) + c; faces.append((i0, i0 + 1, i0 + nx + 2, i0 + nx + 1))
            uvs.append([(c / nx, 1 - r / ny), ((c + 1) / nx, 1 - r / ny), ((c + 1) / nx, 1 - (r + 1) / ny), (c / nx, 1 - (r + 1) / ny)])
flap(True); flap(False)
cm = bpy.data.meshes.new("loincloth"); cm.from_pydata([tuple(bl(np.array(v))) for v in verts], [], faces); cm.update()
cuv = cm.uv_layers.new(name="UVMap"); cuv.data.foreach_set("uv", np.array(uvs, np.float32).ravel())
cloth_ob = bpy.data.objects.new("loincloth", cm); S.collection.objects.link(cloth_ob)
for p_ in cm.polygons: p_.use_smooth = True
sol = cloth_ob.modifiers.new("t", "SOLIDIFY"); sol.thickness = 0.004 * k_; bpy.context.view_layer.objects.active = cloth_ob; bpy.ops.object.modifier_apply(modifier="t")
cloth_ob.data.materials.append(tex_mat("cloth", "people/burlap", (0.11, 0.08, 0.055)))
# ---------------- teeth: jagged upper row and two lower fangs over the lip ----------------
lipv = V[masks_low["lips"] > 0.5]
if len(lipv):
    xc = 0.0; mL = lipv[np.argmax(lipv[:, 0])]; mR = lipv[np.argmin(lipv[:, 0])]
    mid = lipv[np.abs(lipv[:, 0]) < 0.004 * k_]; my = np.median(mid[:, 1]) if len(mid) else (mL[1] + mR[1]) / 2; mz = mid[:, 2].max() if len(mid) else mL[2]
    tv = []; tf = []
    def cone(base, tip, r, seg=6):
        b0 = len(tv); ax = tip - base; ax = ax / np.linalg.norm(ax); u = np.cross(ax, [1, 0, 0]) if abs(ax[0]) < 0.9 else np.cross(ax, [0, 1, 0]); u /= np.linalg.norm(u); w_ = np.cross(ax, u)
        for i in range(seg): a = 2 * np.pi * i / seg; tv.append(base + r * (np.cos(a) * u + np.sin(a) * w_))
        tv.append(tip)
        for i in range(seg): tf.append((b0 + i, b0 + (i + 1) % seg, b0 + seg))
    nt_ = 7 if ID == "goblin" else 5
    for i in range(nt_):
        u = i / (nt_ - 1); x = mR[0] * (1 - u) + mL[0] * u; x *= 0.75
        zz = mz - 0.004 * k_ - 0.02 * k_ * (x / max(mL[0], 1e-3)) ** 2; ln = (0.006 + 0.004 * rng.random()) * k_
        cone(np.array([x, my + 0.002 * k_, zz]), np.array([x + 0.001 * rng.standard_normal() * k_, my - ln, zz + 0.001 * k_]), 0.0028 * k_)
    for sgn in (1, -1):
        x = sgn * 0.45 * mL[0]; zz = mz - 0.006 * k_
        L_ = {"orc": 0.03, "troll": 0.022}.get(ID, 0.011) * k_; r_ = {"orc": 0.007, "troll": 0.006}.get(ID, 0.0035) * k_
        cone(np.array([x, my - 0.01 * k_, zz]), np.array([x * 1.1, my + L_, zz + 0.006 * k_]), r_, 8)
    for hb in J["meta"].get("horns", []):          # horns: (x off, y off, z off, dx, dy, dz, length, radius) about the head joint, mirrored
        for sgn in (1, -1):
            b0 = np.array([J["head"][0] + hb[0] * sgn * H / 1.8, J["head"][1] + hb[1] * H / 1.8, J["head"][2] + hb[2] * H / 1.8])
            dd = np.array([hb[3] * sgn + 0.25 * sgn, hb[4], hb[5]]); dd /= np.linalg.norm(dd); L_ = hb[6] * H / 1.8
            pts = [b0 + dd * L_ * u + np.array([0, -0.4, -0.6]) * L_ * u * u * 0.5 for u in np.linspace(0, 1, 6)]
            for i in range(5): cone(pts[i], pts[i + 1], hb[7] * H / 1.8 * (1 - i / 5) + 0.001, 8)
    tm = bpy.data.meshes.new("teeth"); tm.from_pydata([tuple(bl(v)) for v in tv], [], tf); tm.update()
    teeth_ob = bpy.data.objects.new("teeth", tm); S.collection.objects.link(teeth_ob)
    tmat = bpy.data.materials.new("teeth"); tmat.use_nodes = True; tb = tmat.node_tree.nodes["Principled BSDF"]
    tb.inputs["Base Color"].default_value = (0.55, 0.48, 0.32, 1); tb.inputs["Roughness"].default_value = 0.35; tm.materials.append(tmat)
else: teeth_ob = None
# ---------------- eyes ----------------
def eye_image(iris, glow=False):
    s = 256; y, x = np.mgrid[0:s, 0:s] / (s - 1)
    v = y          # sphere v: 1 at the front pole
    r = 1 - v; im = np.ones((s, s, 4), np.float32); sc = np.array([0.82, 0.78, 0.7]); vein = (np.sin(x * 60) * np.sin(v * 40) > 0.97) * 0.3
    col = sc * (1 - vein[..., None] * np.array([0, 0.6, 0.6]))
    ir = np.array(iris) * (0.7 + 0.3 * np.sin(x * 120)[..., None] * 0.5 + 0.3 * (r[..., None] / 0.22))
    col = np.where((r < 0.22)[..., None], ir, col); col = np.where((r < 0.09)[..., None], np.array([0.02, 0.015, 0.01]), col)
    col = np.where(((r > 0.2) & (r < 0.23))[..., None], col * 0.4, col)
    im[..., :3] = lin(col); I = bpy.data.images.new("eye_" + ID, s, s); I.pixels.foreach_set(im.ravel()); I.filepath_raw = f"{TD}/eye.png"; I.file_format = "PNG"; I.save(); return I
EYE = {"goblin": (0.85, 0.65, 0.1), "orc": (0.75, 0.2, 0.05), "troll": (0.7, 0.62, 0.25), "imp": (1.0, 0.7, 0.1), "gnome": (0.25, 0.4, 0.55), "ogre": (0.35, 0.25, 0.12)}.get(ID, (0.5, 0.35, 0.15))
eim = eye_image(EYE); emat = bpy.data.materials.new("eye_" + ID); emat.use_nodes = True; en = emat.node_tree.nodes; eb = en["Principled BSDF"]
et = en.new("ShaderNodeTexImage"); et.image = eim; emat.node_tree.links.new(et.outputs[0], eb.inputs["Base Color"]); eb.inputs["Roughness"].default_value = 0.08
eyes = []
for s_, L in ((1, "L"), (-1, "R")):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=16, radius=float(J[f"eye_r_{s_}"]) * 0.98, location=bl(J[f"eye_{s_}"]))
    e = bpy.context.object; e.name = f"eye.{L}"; e.rotation_euler = (math.radians(90), 0, 0); e.data.materials.append(emat)
    bpy.ops.object.transform_apply(rotation=True); eyes.append(e)
    for p in e.data.polygons: p.use_smooth = True
# ---------------- rig, weights, clips ----------------
rig = R.make_skeleton(S, J); bpy.ops.object.mode_set(mode="OBJECT")
for o in S.objects: o.select_set(False)
low.select_set(True); rig.select_set(True); bpy.context.view_layer.objects.active = rig
bpy.ops.object.parent_set(type="ARMATURE_NAME")
Wt = d["weights"]; bn = [str(b) for b in d["bones"]]
for j, b in enumerate(bn):
    vg = low.vertex_groups.get(b) or low.vertex_groups.new(name=b)
    for i in np.nonzero(Wt[:, j] > 1e-4)[0]: vg.add([int(i)], float(Wt[i, j]), "REPLACE")
CV = np.array([R_ for R_ in [(v.co.x, v.co.z, -v.co.y) for v in cloth_ob.data.vertices]])
_, cn = cKDTree(V).query(CV, 6)
CW = Wt[cn].mean(1)
hI, tL, tR = bn.index("hips"), bn.index("thigh.L"), bn.index("thigh.R")
drop = np.clip((band_y - CV[:, 1]) / (0.3 * k_), 0, 1)
CW2 = np.zeros_like(CW); CW2[:, hI] = 1 - 0.6 * drop; CW2[:, tL] = 0.6 * drop * (CV[:, 0] > cx); CW2[:, tR] = 0.6 * drop * (CV[:, 0] <= cx)
CW = np.where((drop > 0)[:, None], CW2, CW)
for j, b in enumerate(bn):
    vg = cloth_ob.vertex_groups.new(name=b)
    for i in np.nonzero(CW[:, j] > 0.01)[0]: vg.add([int(i)], float(CW[i, j]), "REPLACE")
cloth_ob.parent = rig; mo = cloth_ob.modifiers.new("Armature", "ARMATURE"); mo.object = rig
for e in eyes + ([teeth_ob] if teeth_ob else []):
    e.parent = rig; e.parent_type = "BONE"; e.parent_bone = "head"
    e.matrix_parent_inverse = (rig.matrix_world @ rig.pose.bones["head"].matrix @ Matrix.Translation((0, rig.data.bones["head"].length, 0))).inverted()
R.LOC_SCALE = H / 1.8
R.animate(rig)
for o in S.objects: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=f"{OUT}/{ID}.glb", export_format="GLB", export_yup=True, export_skins=True, export_animations=True,
                          export_animation_mode="ACTIONS", export_materials="EXPORT")
print("DONE", ID, len(me.vertices), "verts", len(me.polygons), "quads")
