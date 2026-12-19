"""Batch 4 (Blender): rig any creature from b4/<id>_raw.npz + b4/<id>_joints.json (template + bone list) and make every
clip named for it in data/creatures.json. Clips are built from a small set of motions per anatomy template
(floating, amorphous, arachnid, insectoid, fungal_walker, serpent, chiropteran, prop_target), picked by the clip's name.
Run: bl/bin/python b4_gen_rig.py -- <id> [tris]"""
import bpy, sys, json, math, numpy as np
from mathutils import Vector, Quaternion
args = sys.argv[sys.argv.index("--") + 1:]; SID = args[0]; TRIS = int(args[1]) if len(args) > 1 else 7000
OUT = f"/home/claude/godot_pack/assets/models/creatures/{SID}"
import os; os.makedirs(OUT, exist_ok=True)
def bl(p): return Vector((p[0], -p[2], p[1]))
bpy.ops.wm.read_factory_settings(use_empty=True); S = bpy.context.scene; S.render.fps = 30
d = np.load(f"/home/claude/b4/{SID}_raw.npz"); JS = json.load(open(f"/home/claude/b4/{SID}_joints.json")); T = JS["template"]; H = JS["meta"]["H"]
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
    me = bpy.data.meshes.new(SID); me.from_pydata([tuple(bl(v)) for v in V], [], F.tolist()); me.update()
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
    mat = bpy.data.materials.new(SID); me.materials.append(mat)
# ---------------- rig ----------------
arm = bpy.data.armatures.new(T); rig = bpy.data.objects.new(T, arm); S.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode="EDIT"); E = arm.edit_bones
for n, h, t, par in JS["bones"]:
    b = E.new(n); b.head = bl(h); b.tail = bl(t)
    if (b.tail - b.head).length < 1e-4: b.tail = b.head + Vector((0, 0, 0.02))
    if par: b.parent = E[par]
bpy.ops.object.mode_set(mode="OBJECT")
arm.bones["root"].use_deform = False
for o in S.objects: o.select_set(False)
body.select_set(True); rig.select_set(True); bpy.context.view_layer.objects.active = rig
VP = np.array([v.co[:] for v in me.vertices])
segs = [(b.name, np.array(b.head_local), np.array(b.tail_local)) for b in arm.bones if b.use_deform]
D = np.zeros((len(VP), len(segs)))
for j, (n, a, b) in enumerate(segs):
    ab = b - a; t = np.clip(((VP - a) @ ab) / max(ab @ ab, 1e-9), 0, 1); D[:, j] = np.linalg.norm(VP - (a + t[:, None] * ab), axis=1)
D = np.maximum(D, 1e-4); near = np.argsort(D, 1)[:, :3]
for n, a, b in segs: body.vertex_groups.new(name=n)
for i in range(len(VP)):
    d0 = D[i, near[i, 0]]; w = np.exp(-((D[i, near[i]] - d0) / (0.3 * d0 + 0.01 * H)) ** 2); w /= w.sum()
    for j, wj in zip(near[i], w):
        if wj > 0.02: body.vertex_groups[segs[j][0]].add([i], float(wj), "REPLACE")
body.parent = rig; mod = body.modifiers.new("Armature", "ARMATURE"); mod.object = rig
# ---------------- motion helpers ----------------
PB = rig.pose.bones; BN = set(PB.keys())
for pb in PB: pb.rotation_mode = "QUATERNION"
REST = {b.name: b.matrix_local.to_quaternion() for b in arm.bones}
AX = {"x": Vector((1, 0, 0)), "y": Vector((0, 1, 0)), "z": Vector((0, 0, 1))}
def rw(name, axis, deg):
    """rotate about an armature axis: x pitch (+ = nose down), y roll (+ = left side down), z yaw (+ = turn right)"""
    if name not in BN or abs(deg) < 1e-6: return
    pb = PB[name]; R = REST[name]; q = Quaternion(AX[axis], math.radians(deg)); pb.rotation_quaternion = (R.inverted() @ q @ R) @ pb.rotation_quaternion
def mv(dz=0.0, fwd=0.0, side=0.0): PB["root"].location = Vector((side, dz, -fwd))
def sc(name, sx, sy):
    if name in BN: PB[name].scale = (sx, sy, sx)
def clear():
    for pb in PB: pb.location = (0, 0, 0); pb.rotation_quaternion = (1, 0, 0, 0); pb.scale = (1, 1, 1)
def keyall(f):
    for pb in PB:
        pb.keyframe_insert("location", frame=f); pb.keyframe_insert("rotation_quaternion", frame=f); pb.keyframe_insert("scale", frame=f)
def sm(x): x = min(max(x, 0.0), 1.0); return x * x * (3 - 2 * x)
def pulse(u, a, b): return sm((u - a) / max(b - a, 1e-6)) if u < b else 1 - sm((u - b) / max(1 - b, 1e-6))
SN = math.sin; TAU = 2 * math.pi
MAIN = next(n for n in ("core", "body", "stalk_01", "post", "spine_01", "seg_01", "pelvis") if n in BN)
LEGS = sorted({n.rsplit("_", 1)[0] for n in BN if n.startswith("leg_") and n.endswith("_1")})
def side(n): return 1 if (".L" in n or "_L" in n) else -1
def legs_gait(t, amp, lift, nlegs=None):
    """alternating tripod / tetrapod gait for legs that splay sideways"""
    for i, lg in enumerate(LEGS):
        s = side(lg); idx = int(lg[-1]) if lg[-1].isdigit() else 1
        ph = ((idx + (0 if s > 0 else 1)) % 2) * 0.5; u = (t + ph) % 1.0
        sw = amp * math.cos(TAU * u); up = lift * max(0.0, SN(TAU * u))
        rw(lg + "_1", "z", -s * sw); rw(lg + "_1", "y", -s * up)
        rw(lg + "_2", "y", s * up * 0.6)
def legs_tuck(a):
    for lg in LEGS:
        s = side(lg); rw(lg + "_1", "y", -s * a); rw(lg + "_2", "y", s * a * 1.4); rw(lg + "_3", "y", s * a * 0.8)
def breathe(t, a=1.0):
    sc(MAIN, 1 + 0.01 * a * SN(TAU * t), 1 - 0.006 * a * SN(TAU * t))
def fishwave(t, amp, freq=1.0):
    for i in range(1, 7): rw(f"spine_{i:02d}", "z", amp * (0.15 + 0.17 * i) * SN(TAU * t * freq - i * 0.8))
    for s, L in ((1, "L"), (-1, "R")): rw(f"fin.{L}", "y", -s * 10 * SN(TAU * t * freq))
def armwave(t, amp, curl=0.0):
    for i in range(1, 9):
        for j in range(1, 5): rw(f"arm_{i:02d}_{j}", "x", (amp * SN(TAU * t - j * 0.9 + i * 0.8) + curl) * (0.6 + 0.2 * j))
def claws(a, b_=0.0):
    for s, L in ((1, "L"), (-1, "R")): rw(f"claw_{L}_1", "x", -a); rw(f"claw_{L}_1", "z", -s * b_); rw(f"claw_{L}_2", "x", -0.5 * a)
# ---------------- per template motion ----------------
def tm_idle(t, brk=False):
    look = 30 * SN(TAU * t) * pulse(t, 0.2, 0.5) if brk else 0
    if T == "floating":
        mv(0.05 * H * 0.1 * SN(TAU * t) + 0.02 * SN(TAU * t)); rw("core", "z", look); rw("core", "y", 3 * SN(TAU * t + 1))
        for n in BN:
            if n.startswith(("stalk", "tail")): k = int(n.split("_")[1][-2:]) if n.startswith("stalk") else 1; rw(n, "x", 8 * SN(TAU * t + k)); rw(n, "y", 6 * SN(TAU * t + k * 2))
    elif T == "amorphous":
        a = 0.05 * SN(TAU * t); sc("core", 1 + a, 1 - a); rw("blob_top", "x", 4 * SN(TAU * t + 1)); rw("blob_top", "z", look)
        for i in range(1, 5): sc(f"blob_side_0{i}", 1 + 0.06 * SN(TAU * t + i), 1)
    elif T == "serpent":
        for i in range(1, 11): rw(f"seg_{i:02d}", "z", 4 * SN(TAU * t - i * 0.6))
        rw("mouth", "z", look); rw("mouth", "x", -5 * SN(TAU * t))
    elif T == "chiropteran":
        wings_fold(1.0); breathe(t, 2); rw("head", "z", look); legs_gait(0, 0, 0)
    elif T == "prop_target":
        rw("body", "y", 1.0 * SN(TAU * t))
    elif T == "fish":
        mv(0.02 * SN(TAU * t)); fishwave(t, 5); rw("jaw", "x", 3 * SN(TAU * t))
    elif T == "cephalopod":
        mv(0.1 * SN(TAU * t)); armwave(t, 8); sc("mantle", 1 + 0.04 * SN(TAU * t), 1 - 0.03 * SN(TAU * t)); rw("core", "z", look)
    else:
        breathe(t); claws(8 * SN(TAU * t)); rw("head" if "head" in BN else MAIN, "z", look); rw("abdomen", "x", 2 * SN(TAU * t)); rw("cap", "y", 2 * SN(TAU * t))
        for n in ("fang.L", "fang.R"): rw(n, "x", 4 * SN(TAU * t * 2))
def wings_fold(a):
    for s, L in ((1, "L"), (-1, "R")):
        rw(f"wing_{L}_1", "y", s * 20 * a); rw(f"wing_{L}_1", "z", s * 55 * a)
        rw(f"wing_{L}_2", "z", -s * 145 * a); rw(f"wing_{L}_3", "z", s * 135 * a)
def flap(t, amp=55, base=0):
    for s, L in ((1, "L"), (-1, "R")):
        f = amp * SN(TAU * t); rw(f"wing_{L}_1", "y", -s * (f + base)); rw(f"wing_{L}_2", "y", -s * 0.4 * f * math.cos(TAU * t)); rw(f"wing_{L}_3", "y", -s * 0.3 * f)
def tm_move(t, sp=1.0):
    if T == "floating":
        mv(0.15 + 0.02 * SN(TAU * t)); rw(MAIN, "x", 10 * sp)
        for n in BN:
            if n.startswith(("stalk", "tail")): rw(n, "x", -15 * sp + 8 * SN(TAU * t * 2 + len(n)))
        rw("core", "y", 4 * SN(TAU * t))
    elif T == "amorphous":
        a = 0.1 * sp * SN(TAU * t); sc("core", 1 - a * 0.6, 1 + a); rw("blob_top", "x", 10 * sp * SN(TAU * t + 0.8)); rw("blob_side_01", "x", 15 * sp * SN(TAU * t))
        mv(0, 0.03 * sp * SN(TAU * t))
    elif T == "serpent":
        for i in range(1, 11): rw(f"seg_{i:02d}", "z", 13 * sp * SN(TAU * t * (1 + sp * 0.5) - i * 0.7))
    elif T == "chiropteran":
        wings_fold(0.8); legs_gait(t, 25 * sp, 20); rw("body", "z", 6 * SN(TAU * t)); mv(0.01 * abs(SN(TAU * t)))
        for s, L in ((1, "L"), (-1, "R")): rw(f"wing_{L}_1", "z", -s * 20 * SN(TAU * t + (0 if s > 0 else math.pi)))   # crawls on its wrists
    elif T == "prop_target":
        tm_idle(t)
    elif T == "fish":
        fishwave(t, 12 * sp, 1.0 + 0.5 * (sp > 1)); rw(MAIN, "z", 3 * SN(TAU * t))
    elif T == "cephalopod":
        u = (t * (1 + 0.5 * (sp > 1))) % 1; jet = sm(u / 0.3) if u < 0.3 else 1 - sm((u - 0.3) / 0.7)
        armwave(t, 6, -25 + 45 * jet); sc("mantle", 1 - 0.1 * jet, 1 + 0.06 * jet); rw(MAIN, "x", 20 * sp); mv(0.2 + 0.2 * jet)
    else:
        legs_gait(t * (1 if sp < 1.5 else 1), 16 * sp, 22 * min(sp, 1.4)); mv(0.01 * H * abs(SN(TAU * t * 2)))
        rw(MAIN, "y", 2 * sp * SN(TAU * t)); rw("abdomen", "z", 3 * SN(TAU * t)); rw("cap", "x", 4 * sp * SN(TAU * t * 2))
def tm_strike(u, kind=""):
    """windup (0..0.4), strike (0.4..0.55), recover"""
    w = sm(u / 0.4) if u < 0.4 else 1 - sm((u - 0.4) / 0.15) if u < 0.55 else 0; s_ = pulse(u, 0.4, 0.55) if u > 0.35 else 0
    if T == "floating":
        mv(0.15, -0.1 * w + 0.25 * s_); rw(MAIN, "x", -15 * w + 20 * s_); rw("jaw", "x", -25 * s_ - 5 * w)
        for n in BN:
            if n.startswith("stalk"): rw(n, "x", 25 * w - 25 * s_)
        if "laser" in kind or "volley" in kind: rw("lid_up", "x", -20 * (w + s_)); sc("iris", 1 + 0.4 * (w + s_), 1)
        if "sweep" in kind: rw(MAIN, "z", -40 + 80 * sm((u - 0.4) / 0.4) if u > 0.4 else -40 * w)
    elif T == "amorphous":
        sc("core", 1 + 0.15 * w - 0.2 * s_, 1 - 0.2 * w + 0.35 * s_); rw("blob_top", "x", -20 * w + 30 * s_)
        for p in ("pseudopod_01", "pseudopod_02"): rw(p + "_1", "x", -50 * w + 70 * s_); rw(p + "_2", "x", 40 * s_)
        if "slam" in kind: mv(0.4 * H * pulse(u, 0.25, 0.45), 0.2 * s_)
    elif T == "serpent":
        for i in range(6, 11): rw(f"seg_{i:02d}", "x", -12 * w + 10 * s_)
        rw("mouth", "x", 20 * s_ - 15 * w); mv(0.3 * w, 0.6 * s_)
        for j in range(1, 4): rw(f"petal_{j}", "x", -40 * (w + s_))
    elif T == "chiropteran":
        flap(u * 3, 50, 10); mv(0.6 + 0.2 * w - 0.4 * s_, 0.5 * s_); rw("body", "x", -20 * w + 30 * s_); rw("head", "x", -20 * w + 20 * s_)
    elif T == "prop_target":
        pass
    elif T == "fish":
        fishwave(u * 2, 18 * w + 8); rw("spine_01", "x", -10 * w + 8 * s_); rw("jaw", "x", 35 * (w + s_) * (1 if "bite" in kind else 0.3)); mv(0, 0.6 * s_ * (2 if "ram" in kind else 1))
    elif T == "cephalopod":
        if "slam" in kind or "grab" in kind:
            for i in (1, 2):
                for j in range(1, 5): rw(f"arm_{i:02d}_{j}", "x", -40 * w + 60 * s_)
        else: armwave(u * 2, 15, 30 * w); sc("mantle", 1 + 0.2 * w - 0.2 * s_, 1)
        rw(MAIN, "x", -10 * w + 10 * s_)
    else:
        claws(45 * w - 20 * s_, 25 * s_)
        rw(MAIN, "x", -10 * w + 12 * s_); mv(0, 0.15 * H * s_); rw("head", "x", -15 * w + 20 * s_); rw("cap", "x", -20 * w + 35 * s_)
        for n in ("fang.L", "fang.R"): rw(n, "x", -30 * w + 40 * s_)
        if "web" in kind or "spit" in kind or "spore" in kind: rw("abdomen", "x", 25 * w - 30 * s_)
        if T == "arachnid": rw("leg_L1_1", "y", -40 * w); rw("leg_R1_1", "y", 40 * w); rw("leg_L1_1", "z", -30 * s_); rw("leg_R1_1", "z", 30 * s_)
def tm_hit(u, a):
    k = pulse(u, 0.15, 0.3) * a
    rw(MAIN, "x", -12 * k); mv(0.08 * k if T in ("floating", "chiropteran") else 0, -0.05 * H * k); rw("head", "x", -15 * k); sc(MAIN, 1 + 0.05 * k, 1 - 0.06 * k)
    if T == "prop_target": rw("body", "y", 18 * k * SN(TAU * u * 2) * (1 - u)); rw("body", "x", -10 * k)
def tm_death(u, alt=False):
    k = sm(u / 0.7)
    if T == "floating": mv(-H * 0.75 * sm((u - 0.1) / 0.6), 0); rw(MAIN, "y", (90 if not alt else 0) * k); rw(MAIN, "x", (40 if not alt else 0) * k); rw(MAIN, "z", (300 if alt else 0) * k)
    elif T == "amorphous": sc("core", 1 + 0.6 * k, 1 - 0.75 * k); sc("blob_top", 1 + 0.3 * k, 1 - 0.6 * k)
    elif T == "serpent":
        for i in range(1, 11): rw(f"seg_{i:02d}", "z", 12 * k * SN(i * 0.9)); rw(f"seg_{i:02d}", "x", 6 * k)
        rw("mouth", "y", 70 * k)
    elif T == "chiropteran": wings_fold(1 - k); rw("body", "y", 160 * k if not alt else 0); mv(0.05 * k)
    elif T == "fish":
        rw(MAIN, "y", (180 if not alt else 90) * k); fishwave(0.3, 15 * (1 - k)); mv(-0.3 * H * k if not alt else 0.4 * k)
    elif T == "cephalopod":
        armwave(0.3, 3, 40 * k); mv(-1.5 * k); rw(MAIN, "x", 30 * k)
    elif T == "prop_target":
        rw("body", "x", 70 * k); rw("head", "x", 40 * k); rw("arm.L", "y", -30 * k)
    else:
        if not alt: rw(MAIN, "y", 175 * k); mv(0.35 * H * pulse(u, 0.3, 0.5))
        else: mv(-0.15 * H * k)
        legs_tuck(70 * sm((u - 0.3) / 0.5)); rw("cap", "x", 50 * k); rw("stalk_02", "x", 40 * k)
def tm_emerge(u):
    if T == "floating": mv(-H * 0.9 * (1 - sm(u)))
    else: mv(-0.9 * H * (1 - sm(u))); rw(MAIN, "x", -20 * (1 - sm(u)))
    sc(MAIN, 0.4 + 0.6 * sm(u * 1.4), 0.4 + 0.6 * sm(u * 1.4))
def tm_taunt(u):
    k = pulse(u, 0.25, 0.75)
    rw(MAIN, "x", -15 * k); rw("head", "x", -25 * k); rw("jaw", "x", -30 * k * abs(SN(TAU * u * 3))); rw("mouth", "x", -25 * k)
    for n in ("fang.L", "fang.R"): rw(n, "x", -30 * k * abs(SN(TAU * u * 4)))
    if T == "arachnid": rw("leg_L1_1", "y", -50 * k); rw("leg_R1_1", "y", 50 * k); rw("leg_L2_1", "y", -30 * k); rw("leg_R2_1", "y", 30 * k)
    if T == "chiropteran": flap(u * 2, 20, 40 * k); rw("head", "x", -30 * k)
    if T == "insectoid": claws(70 * k, -20 * k)
    if T in ("fish", "cephalopod"): mv(0.3 * k); armwave(u, 20, -30 * k); fishwave(u * 3, 20 * k)
    if T == "amorphous": sc("core", 1 + 0.12 * k * SN(TAU * u * 4), 1 - 0.1 * k * SN(TAU * u * 4)); rw("pseudopod_01_1", "x", -60 * k); rw("pseudopod_02_1", "x", -60 * k)
    if T == "floating": rw(MAIN, "y", 20 * k * SN(TAU * u * 2)); mv(0.1 * k)
# ---------------- name -> motion ----------------
def gen(name):
    """returns (frames, fn(t), loop)"""
    n = {"hit": "hit_light", "die": "death", "attack": "attack_strike"}.get(name, name)   # gate monsters use the short clip names
    if n.startswith("idle") or n in ("hover", "sit_wait", "hang_idle", "hit_wobble_light" if False else "_"):
        brk = "break" in n
        if n == "hang_idle": return 60, lambda t: (mv(H * 2.5), rw(MAIN, "y", 180), wings_fold(1), breathe(t, 2)), True
        if n == "hover" and T == "chiropteran": return 16, lambda t: (mv(1.2 + 0.05 * SN(TAU * t)), flap(t, 60, 0), rw("body", "x", -35)), True
        return (90 if brk else 60), lambda t: tm_idle(t, brk), not brk
    if n in ("walk", "drift", "ooze_move", "slither", "burrow_move", "follow_trot", "climb_wall", "climb_ceiling"):
        f = {"climb_wall": lambda t: (rw("root", "x", -90), mv(0.3 * H), tm_move(t)), "climb_ceiling": lambda t: (rw("root", "y", 180), mv(1.8 * H), tm_move(t))}.get(n, lambda t: tm_move(t, 1.0))
        if n == "burrow_move": f = lambda t: (mv(-0.7 * H), tm_move(t, 1.2))
        return 32, f, True
    if n in ("run", "dash", "ooze_fast", "slither_fast", "flee", "roll"):
        if n == "roll": return 16, lambda t: (legs_tuck(80), rw(MAIN, "x", 360 * t), mv(0.05 * H)), True
        return 20, lambda t: tm_move(t, 2.0), True
    if n in ("turn_left", "turn_right"):
        s = -1 if n == "turn_left" else 1; return 24, lambda t: (tm_move(t, 0.8), rw("root", "z", s * 60 * sm(t))), False
    if n.startswith("attack") or n in ("assist_attack", "hop_land_slam", "attack_erupt"):
        if n == "attack_erupt": return 40, lambda u: (mv(-0.9 * H * (1 - sm(u / 0.4)) + 0.5 * H * pulse(u, 0.4, 0.6)), tm_strike(u, n)), False
        return 32, lambda u: tm_strike(u, n), False
    if n == "hit_light" or n == "hit_wobble_light": return 12, lambda u: tm_hit(u, 0.6), False
    if n in ("hit_heavy", "fly_hit", "hit_wobble_heavy"): return 18, lambda u: tm_hit(u, 1.2), False
    if n == "spin_hit": return 30, lambda u: (rw("body", "z", 360 * sm(u)), rw("arm.L", "y", 15 * SN(TAU * u))), False
    if n == "stagger": return 30, lambda u: (tm_hit(u * 0.6, 1.0), rw(MAIN, "y", 12 * SN(TAU * u * 2) * (1 - u)), mv(0, -0.05 * H * SN(math.pi * u))), False
    if n in ("death", "break", "death_fall"):
        if n == "death_fall": return 40, lambda u: (mv(1.2 * (1 - sm(u)) if T == "chiropteran" else 0), tm_death(u)), False
        return 40, lambda u: tm_death(u), False
    if n == "death_alt": return 40, lambda u: tm_death(u, True), False
    if n in ("spawn_emerge", "emerge", "uproot", "uncurl", "reset", "wake", "get_up"):
        if n in ("uncurl",): return 24, lambda u: legs_tuck(80 * (1 - sm(u))), False
        if n in ("wake", "get_up"): return 30, lambda u: (mv(-0.3 * H * (1 - sm(u))), wings_fold(1)), False
        return 40, lambda u: tm_emerge(u), False
    if n in ("burrow_in", "plant_roots", "curl_up", "lie_down"):
        if n == "curl_up": return 24, lambda u: (legs_tuck(80 * sm(u)), rw(MAIN, "x", 20 * sm(u))), False
        if n == "lie_down": return 30, lambda u: (mv(-0.3 * H * sm(u)), wings_fold(1)), False
        return 40, lambda u: tm_emerge(1 - u), False
    if n == "taunt" or n in ("threat_display", "attack_screech", "call", "happy", "young_play", "alert_look"):
        if n == "attack_screech": return 40, lambda u: (tm_taunt(u), flap(u * 4, 25, 30) if T == "chiropteran" else None), False
        return 40, tm_taunt, False
    if n.startswith("hop_"):
        if n == "hop_charge": return 16, lambda u: sc("core", 1 + 0.2 * sm(u), 1 - 0.3 * sm(u)), False
        return 16, lambda u: (mv(0.6 * H + 0.05 * SN(TAU * u)), sc("core", 0.85, 1.25)), True
    if n in ("takeoff", "land", "dive", "fly_flap", "fly_glide", "drop_from_ceiling"):
        if n == "fly_flap": return 16, lambda t: (mv(1.3), flap(t), rw("body", "x", -5), legs_tuck(20)), True
        if n == "fly_glide": return 40, lambda t: (mv(1.3 + 0.05 * SN(TAU * t)), flap(0.25, 10, 0), rw("body", "z", 6 * SN(TAU * t))), True
        if n == "takeoff": return 24, lambda u: (mv(1.3 * sm(u)), flap(u * 3, 60 * sm(u * 3), 0), wings_fold(1 - sm(u * 3))), False
        if n == "land": return 24, lambda u: (mv(1.3 * (1 - sm(u))), flap(u * 3, 60 * (1 - sm(u)), 0), wings_fold(sm(u * 1.4 - 0.3))), False
        if n == "dive": return 20, lambda t: (mv(1.0), rw("body", "x", 45), flap(0.25, 30, -20)), True
        return 30, lambda u: (mv(H * 2.5 * (1 - sm(u))), rw(MAIN, "y", 180 * (1 - sm(u * 1.5))), flap(u * 3, 50 * sm(u * 2))), False
    if n in ("swim_idle", "idle_coil"): return 60, lambda t: (mv(0.3 if T == "serpent" and n == "swim_idle" else 0), tm_idle(t)), True
    if n == "swim": return 32 if T != "cephalopod" else 48, lambda t: tm_move(t, 1.0), True
    if n == "swim_fast": return 20 if T != "cephalopod" else 30, lambda t: tm_move(t, 2.0), True
    if n in ("breach", "attack_breach"): return 40, lambda u: (mv(1.5 * H * math.sin(math.pi * u), 0.5 * H * u), rw(MAIN if T != "serpent" else "root", "x", -50 + 100 * u), tm_move(u * 2, 2.0)), False
    if n == "school_swirl": return 60, lambda t: (rw("root", "z", 360 * t), tm_move(t * 2, 1.4), rw(MAIN, "y", 25)), True
    if n == "dive_under": return 30, lambda u: (mv(-1.2 * H * sm(u)), rw(MAIN, "x", 35 * pulse(u, 0.2, 0.6)), tm_move(u, 1)), False
    if n == "surface": return 30, lambda u: (mv(-1.2 * H * (1 - sm(u))), rw(MAIN, "x", -35 * pulse(u, 0.4, 0.8)), tm_move(u, 1)), False
    if n in ("phase_through",): return 30, lambda u: sc(MAIN, 1 - 0.5 * pulse(u, 0.4, 0.6), 1 + 0.3 * pulse(u, 0.4, 0.6)), False
    if n in ("graze_or_eat", "drink", "sniff"):
        return 40, lambda u: (tm_idle(u), rw(MAIN, "x", 25 * pulse(u, 0.2, 0.8)), rw("head", "x", 20 * pulse(u, 0.2, 0.8) + 8 * SN(TAU * u * 4))), True
    if n in ("rest_lying", "sleep", "baby_idle"): return 90, lambda t: (mv(-0.3 * H), wings_fold(1), breathe(t, 3)), True
    if n in ("groom", "scratch", "shake_off"): return 40, lambda u: (tm_idle(u), rw(MAIN, "y", 20 * SN(TAU * u * 4) * pulse(u, 0.2, 0.8)), rw("head", "z", 40 * pulse(u, 0.2, 0.8))), False
    if n == "baby_walk": return 24, lambda t: tm_move(t, 1.3), True
    if "roar" in n or n == "enrage": return 50, lambda u: (tm_taunt(u), mv(0, 0)), False
    return None

# ---------------- dragons ----------------
HEADS = [""] if "head" in BN else sorted({n.split("_")[0] + "_" for n in BN if n.startswith("h") and n.endswith("_head")})
DLEGS = [l for l in ("fl", "fr", "hl", "hr") if f"leg_{l}_1" in BN]
WINGS = [L for L in ("L", "R") if f"wing_{L}_1" in BN]
def dleg(l, swing, flex):
    rw(f"leg_{l}_1", "x", swing)
    if l[0] == "f": rw(f"leg_{l}_2", "x", -flex * 0.6); rw(f"leg_{l}_3", "x", flex)
    else: rw(f"leg_{l}_2", "x", flex * 0.9); rw(f"leg_{l}_3", "x", -flex * 0.7)
def dgait(t, amp, flexamp, phases=None):
    ph = phases or {"hl": 0.0, "fl": 0.25 if len(DLEGS) == 4 else 0.0, "hr": 0.5, "fr": 0.75}
    duty = 0.62
    for l in DLEGS:
        u = (t + ph[l]) % 1.0
        if u < duty: sw = -amp + 2 * amp * (u / duty); fl = 0
        else: v = (u - duty) / (1 - duty); sw = amp - 2 * amp * (0.5 - 0.5 * math.cos(math.pi * v)); fl = flexamp * SN(math.pi * v)
        dleg(l, sw, fl)
def dneck(t, yaw=0.0, pitch=0.0, sway=3.0, hi=0):
    for j, pre in enumerate(HEADS):
        ph = j * 1.3
        for i in range(1, 5):
            rw(f"{pre}neck_{i:02d}", "z", yaw / 4 + sway * SN(TAU * t + ph - i * 0.4)); rw(f"{pre}neck_{i:02d}", "x", pitch / 4 + 0.6 * sway * SN(TAU * t + ph + 1 - i * 0.4))
def dhead(pitch=0.0, jaw=0.0, yaw=0.0, only=None):
    for pre in (HEADS if only is None else [HEADS[only % len(HEADS)]]):
        rw(f"{pre}head", "x", pitch); rw(f"{pre}head", "z", yaw); rw(f"{pre}jaw", "x", jaw)
def dtail(t, a=6.0, lift=0.0):
    for i in range(1, 7): rw(f"tail_{i:02d}", "z", a * (0.5 + 0.15 * i) * SN(TAU * t - i * 0.6)); rw(f"tail_{i:02d}", "x", -lift / 6)
def dfold(a):
    for L in WINGS:
        s = 1 if L == "L" else -1
        rw(f"wing_{L}_1", "y", s * 30 * a); rw(f"wing_{L}_1", "z", s * 50 * a)
        rw(f"wing_{L}_2", "z", -s * 140 * a)
        for f in (1, 2, 3): rw(f"wing_{L}_f{f}", "z", s * (125 + 8 * f) * a); rw(f"wing_{L}_f{f}", "y", s * 8 * a)
def dflap(t, amp=50, base=0.0, fold=0.0):
    dfold(fold)
    for L in WINGS:
        s = 1 if L == "L" else -1; f = amp * SN(TAU * t)
        rw(f"wing_{L}_1", "y", -s * (f + base)); rw(f"wing_{L}_2", "y", -s * 0.35 * f * math.cos(TAU * t))
        for k_ in (1, 2, 3): rw(f"wing_{L}_f{k_}", "y", -s * 0.25 * f)
def dbreathe(t, a=1.0):
    sc("spine_02", 1 + 0.015 * a * SN(TAU * t), 1)
FLY = 1.6 * H
def d_idle(t, look=False, blink=False):
    dfold(1); dbreathe(t); dneck(t, yaw=35 * SN(TAU * t) * pulse(t, 0.15, 0.5) if look else 0); dhead(3 * SN(TAU * t)); dtail(t, 3); dgait(0, 0, 0)
def d_fly(t, amp=50, glide=False):
    mv(FLY + (0.15 * H * SN(TAU * t) if not glide else 0.05 * H * SN(TAU * t)), 0)
    if glide: dflap(0.25, 8, 0)
    else: dflap(t, amp)
    for l in DLEGS: dleg(l, -25 if l[0] == "f" else 35, 40)
    dneck(t, sway=2); dtail(t, 4); rw("pelvis", "x", 0 if glide else 3 * SN(TAU * t))
def d_breath(u, air=False, short=False):
    k = pulse(u, 0.25, 0.8 if not short else 0.5)
    w = pulse(u, 0.0, 0.25) if u < 0.3 else 0
    if air: d_fly(u * 3, 30)
    else: dfold(1); dgait(0, 0, 0)
    dneck(u, pitch=-25 * w + 15 * k, sway=1); dhead(-15 * w + 10 * k, 35 * k)
    sc("spine_02", 1 + 0.08 * w, 1)
def d_strike(u, kind):
    w = sm(u / 0.4) if u < 0.4 else 1 - sm((u - 0.4) / 0.15) if u < 0.55 else 0; s_ = pulse(u, 0.4, 0.55) if u > 0.35 else 0
    dfold(1 - 0.4 * (w + s_) if "wing" in kind else 1)
    if "tail" in kind:
        for i in range(1, 7): rw(f"tail_{i:02d}", "z", (-15 * w + 30 * s_)); rw(f"tail_{i:02d}", "x", -8 * w)
        rw("root", "z", 25 * w - 40 * s_)
    elif "claw" in kind or "kick" in kind or "talon" in kind:
        dleg("fl" if "fl" in DLEGS else "hl", -60 * w + 40 * s_, 30 * w); rw("pelvis", "x", -8 * w)
    elif "wing" in kind or "buffet" in kind:
        dflap(u * 2, 60 * (w + s_), 20 * w); mv(0.3 * H * w)
    elif "roar" in kind or "frill" in kind or "talk" in kind:
        dneck(u, pitch=-30 * (w + s_), sway=4); dhead(-20 * (w + s_), 40 * (w + s_) * (0.5 + 0.5 * abs(SN(TAU * u * 4)))); dfold(1 - 0.5 * (w + s_))
    elif "charge" in kind:
        dgait(u * 3, 30, 50); mv(0.04 * H * abs(SN(TAU * u * 6)), 1.5 * H * sm(u)); dneck(u, pitch=20)
    else:   # bites (single, triple, quint)
        multi = "triple" in kind or "quint" in kind
        for j in range(len(HEADS)):
            v = (u - (0.12 * j if multi else 0)) % 1.0
            ww = sm(v / 0.4) if v < 0.4 else 1 - sm((v - 0.4) / 0.15) if v < 0.55 else 0; ss = pulse(v, 0.4, 0.55) if v > 0.35 else 0
            pre = HEADS[j]
            for i in range(1, 5): rw(f"{pre}neck_{i:02d}", "x", (-10 * ww + 18 * ss))
            rw(f"{pre}head", "x", -10 * ww + 15 * ss); rw(f"{pre}jaw", "x", 35 * ww + 10 * ss - 35 * ss * (ss > 0.8))
        mv(0, 0.25 * H * s_)
    if "breath" in kind or "flame" in kind or "fire" in kind or "frost" in kind or "bombs" in kind or "homing" in kind or "ring" in kind or "spiral" in kind:
        clear(); d_breath(u, short="short" in kind)
def d_death(u, alt=False, air=False):
    k = sm(u / 0.75)
    if air: mv(FLY * (1 - sm(u / 0.5)) + 0, 0.5 * H * u); rw("root", "y", 30 * k); dflap(u * 2, 40 * (1 - k), 0, k * 0.5)
    else: dfold(1 - 0.3 * k)
    rw("root", "y", (85 if not alt else -85) * k); mv(-0.05 * H * k if not air else FLY * (1 - sm(u / 0.5)))
    for l in DLEGS: dleg(l, 20 * k, 40 * k)
    dneck(0, yaw=40 * k, pitch=40 * k, sway=0); dhead(20 * k, 25 * k); dtail(0.3, 10 * k)
def d_move(t, sp):
    a = 18 if sp < 1.5 else 30
    if len(DLEGS) == 2: dgait(t, a * 1.2, 50, {"hl": 0.0, "hr": 0.5})
    else: dgait(t, a, 45 if sp < 1.5 else 60)
    mv(0.02 * H * abs(SN(TAU * t * 2)) * sp); dfold(1); dneck(t * 2, sway=3 * sp); dtail(t, 8); rw("pelvis", "y", 3 * SN(TAU * t))
def gen_dragon(n):
    if n in ("idle_breathe", "ride_idle", "talk_idle", "baby_idle", "heads_argue_idle", "idle"):
        if n == "heads_argue_idle": return 60, lambda t: (d_idle(t), [dhead(0, 25 * abs(SN(TAU * t * 2 + j)), 30 * SN(TAU * t + j * 2), only=j) for j in range(len(HEADS))]), True
        return 60, lambda t: d_idle(t), True
    if n == "idle_blink": return 40, lambda t: d_idle(t), True
    if n in ("idle_look_around", "alert_look", "sniff", "talk_gesture", "attack_talk", "arena_effect_cue"): return 90, lambda t: (d_idle(t, look=True), dhead(-8 * pulse(t, 0.4, 0.6), 0)), False
    if n in ("walk", "ride_walk", "baby_walk", "injury_limp"): return 40, lambda t: (d_move(t, 1), rw("pelvis", "y", 8 * SN(TAU * t)) if n == "injury_limp" else None), True
    if n in ("run", "gallop", "charge", "flee"): return 24, lambda t: d_move(t, 2), True
    if n in ("trot", "canter"): return 30, lambda t: d_move(t, 1.5), True
    if n in ("turn_left", "turn_right"): s = -1 if n == "turn_left" else 1; return 30, lambda t: (d_move(t, 1), rw("root", "z", s * 70 * sm(t)), dneck(t, yaw=s * 30)), False
    if n in ("fly_flap", "ride_fly"): return 30, lambda t: d_fly(t), True
    if n in ("fly_glide", "ride_glide"): return 60, lambda t: d_fly(t, glide=True), True
    if n == "hover": return 24, lambda t: (d_fly(t, 60), rw("pelvis", "x", -35), rw("root", "x", -20)), True
    if n in ("dive", "ride_dive"): return 30, lambda t: (mv(FLY), rw("root", "x", 40), dflap(0.25, 5, -25, 0.25)), True
    if n in ("takeoff", "ride_takeoff", "short_flight_hop", "jump"):
        hop = n in ("short_flight_hop", "jump")
        return 36, lambda u: (mv(FLY * sm(u / 0.7) * (0.4 if hop else 1) * (SN(math.pi * u) if hop else 1)), dflap(u * 3, 60 * sm(u * 3), 0, 1 - sm(u * 3)), [dleg(l, 25 * (1 - pulse(u, 0.1, 0.3)), 40 * pulse(u, 0.0, 0.2)) for l in DLEGS]), False
    if n in ("land", "ride_land"): return 36, lambda u: (mv(FLY * (1 - sm(u / 0.8))), dflap(u * 3, 60 * (1 - sm(u)), 0, sm(u * 1.3 - 0.3))), False
    if n == "stretch_wings": return 50, lambda u: (d_idle(u), dfold(1 - pulse(u, 0.3, 0.6)), dflap(0.25, 25 * pulse(u, 0.3, 0.6), 0, 0)), False
    if n == "fold_wings": return 30, lambda u: dfold(sm(u)), False
    if n in ("wing_buffet", "attack_wing_buffet"): return 36, lambda u: d_strike(u, "wing_buffet"), False
    if n == "breath_air": return 50, lambda u: d_breath(u, air=True), False
    if n == "fly_attack_strafe": return 50, lambda u: (d_breath(u, air=True), rw("root", "y", 20 * SN(math.pi * u))), False
    if n == "breath_ground" or n.startswith("attack_breath") or n in ("attack_flamethrower", "attack_frost_breath", "attack_head_breath_staggered"): return 50, lambda u: d_breath(u, short="short" in n), False
    if n.startswith("attack_") or n in ("rear", "buck_untamed", "threat_display", "frill_display", "call", "roar", "victory_roar", "enrage", "taunt"):
        if n == "rear": return 40, lambda u: (rw("root", "x", -40 * pulse(u, 0.3, 0.7)), [dleg(l, -50 * pulse(u, 0.3, 0.7), 60 * pulse(u, 0.3, 0.7)) for l in DLEGS if l[0] == "f"], dfold(1 - 0.5 * pulse(u, 0.3, 0.7))), False
        if n == "buck_untamed": return 30, lambda u: (rw("root", "x", 20 * SN(TAU * u * 2)), mv(0.1 * H * abs(SN(TAU * u * 2)))), False
        kind = n if n.startswith("attack_") else "roar"
        return 40 if "roar" in kind else 32, lambda u, kind=kind: d_strike(u, kind), False
    if n in ("hit_light", "rider_hit_react"): return 12, lambda u: (d_idle(0), rw("pelvis", "x", -6 * pulse(u, 0.15, 0.3)), dneck(0, pitch=-15 * pulse(u, 0.15, 0.3), sway=0)), False
    if n in ("hit_heavy",): return 20, lambda u: (d_idle(0), rw("root", "y", 10 * pulse(u, 0.15, 0.4)), dneck(0, yaw=25 * pulse(u, 0.15, 0.4), pitch=-20 * pulse(u, 0.15, 0.4), sway=0)), False
    if n in ("stagger", "stunned", "shake_off", "skid_stop"): return 40, lambda u: (d_idle(u), rw("root", "y", 10 * SN(TAU * u * 2) * (1 - u)), dneck(u * 2, sway=8)), n == "stunned"
    if n in ("death", "death_cinematic", "finisher_victim"): return 60, lambda u: d_death(u), False
    if n == "death_alt": return 60, lambda u: d_death(u, alt=True), False
    if n == "death_air_crash": return 60, lambda u: d_death(u, air=True), False
    if n in ("sleep", "rest_lying"): return 120, lambda t: (mv(-0.25 * H), dfold(1), [dleg(l, 40 if l[0] == "f" else -40, 80) for l in DLEGS], dneck(0, yaw=60, pitch=40, sway=0), dbreathe(t, 3), dtail(0.2, 12)), True
    if n in ("lie_down",): return 40, lambda u: (mv(-0.25 * H * sm(u)), [dleg(l, (40 if l[0] == "f" else -40) * sm(u), 80 * sm(u)) for l in DLEGS]), False
    if n in ("wake", "get_up"): return 40, lambda u: (mv(-0.25 * H * (1 - sm(u))), [dleg(l, (40 if l[0] == "f" else -40) * (1 - sm(u)), 80 * (1 - sm(u))) for l in DLEGS], dneck(0, pitch=40 * (1 - sm(u)), sway=0)), False
    if n in ("graze_or_eat", "drink"): return 60, lambda t: (d_idle(t), dneck(t, pitch=60 * pulse(t, 0.15, 0.85), sway=1), dhead(20 * pulse(t, 0.15, 0.85), 15 * abs(SN(TAU * t * 3)))), True
    if n in ("groom", "scratch", "tamed_nuzzle", "young_play"): return 50, lambda u: (d_idle(u), dneck(u, yaw=80 * pulse(u, 0.2, 0.8), pitch=20 * pulse(u, 0.2, 0.8)), dhead(10, 10 * abs(SN(TAU * u * 4)))), False
    if n in ("mount_on", "mount_off"): return 40, lambda u: (d_idle(u), mv(-0.12 * H * pulse(u, 0.2, 0.8)), [dleg(l, 0, 30 * pulse(u, 0.2, 0.8)) for l in DLEGS]), False
    if n in ("entrance_cinematic", "transformation", "phase_transition_2", "phase_transition_3", "summon_horde"):
        return 90, lambda u: (mv(FLY * (1 - sm(u / 0.5)) if n == "entrance_cinematic" else 0), dflap(u * 4, 55 * (1 - sm(u)), 0, sm(u)), d_strike(min(1, u * 1.2), "roar")), False
    if n == "head_severed": return 30, lambda u: (d_idle(0), rw(f"{HEADS[0]}neck_01", "x", 80 * sm(u)), sc(f"{HEADS[0]}head", 1 - 0.99 * sm(u * 2), 1 - 0.99 * sm(u * 2))), False
    if n in ("head_regrow", "attack_regrow_head"): return 60, lambda u: (d_idle(u), sc(f"{HEADS[0]}head", 0.01 + 0.99 * sm(u), 0.01 + 0.99 * sm(u))), False
    return None

CAT = json.load(open("/home/claude/godot_pack/data/creatures.json"))["creatures"]
want = CAT.get(SID, {}).get("animations", ["idle", "walk", "hit_light", "death"]) if SID in CAT else ["idle", "walk", "hit_light", "death"]
rig.animation_data_create(); done = []; miss = []
for nm in want:
    g = gen_dragon(nm) if T == "dragon" else gen(nm)
    if g is None: miss.append(nm); continue
    n_, fn, lp = g; a = bpy.data.actions.new(nm); rig.animation_data.action = a
    for f in range(1, n_ + 2 if lp else n_ + 1):
        clear(); t = (f - 1) / n_ if lp else (f - 1) / max(n_ - 1, 1); fn(t); keyall(f)
    tr = rig.animation_data.nla_tracks.new(); tr.name = nm; tr.strips.new(nm, 1, a); rig.animation_data.action = None; done.append(nm)
clear()
if miss: print("no generator for", miss)
for o in S.objects: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=f"{OUT}/{SID}.glb", export_format="GLB", export_vertex_color="ACTIVE", export_yup=True, export_skins=True,
                          export_animations=True, export_animation_mode="NLA_TRACKS", export_materials="EXPORT")
print(SID, len(me.vertices), "verts", len(me.polygons), "tris", len(PB), "bones", len(done), "clips")
