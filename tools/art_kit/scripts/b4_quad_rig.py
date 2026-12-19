"""Batch 4 group 2: any four-legged animal from b4_quad_mesh (same MountQuad rig and animation code as mount_horse).
Run: bl/bin/python b4_quad_rig.py -- <id> <tris> ; clips come from data/creatures.json, made from a shared library.
(was: mount_horse.glb - decimated mesh, MountQuad rig, 19 clips (30 fps, in place).
Rig: root, spine_01..03, neck_01..02, head, jaw, ear.L/R, tail_01..03, legs leg_{fl,fr,hl,hr}_1..4 + _tip.
Vertex colour: R coat, G hair, B hoof, A 0 on the eyes. UVMap/UV2 hold rest positions (character.gdshader mode 2)."""
import bpy, math, json, os, numpy as np
from mathutils import Vector, Quaternion, Matrix, Euler
import sys
SID, TRIS = sys.argv[sys.argv.index("--") + 1], int(sys.argv[sys.argv.index("--") + 2])
OUT = f"/home/claude/godot_pack/assets/models/creatures/{SID}"; os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True); S = bpy.context.scene; S.render.fps = 30
def bl(p): return Vector((p[0], -p[2], p[1]))
V2 = os.path.exists(f"/home/claude/b4v2/{SID}_low.glb") and os.environ.get("V1") != "1"
if V2:      # creatures v2: baked, UV-mapped game mesh with its own textures
    _jf = f"/home/claude/b4v2/{SID}_joints.json" if os.path.exists(f"/home/claude/b4v2/{SID}_joints.json") else f"/home/claude/b4/{SID}_joints.json"
    J = json.load(open(_jf)); H = J["meta"]["H"]; SC = H / 1.6
    bpy.ops.import_scene.gltf(filepath=f"/home/claude/b4v2/{SID}_low.glb")
    body = [o for o in S.objects if o.type == "MESH"][0]; body.name = SID; me = body.data
    bpy.context.view_layer.objects.active = body; bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for o in list(S.objects):
        if o != body: bpy.data.objects.remove(o)
else:
    d = np.load(f"/home/claude/b4/{SID}_raw.npz"); J = json.load(open(f"/home/claude/b4/{SID}_joints.json")); H = J["meta"]["H"]; SC = H / 1.6
    V, F, C, EYE = d["v"], d["f"], d["col"], d["eye"]
    me = bpy.data.meshes.new(SID); me.from_pydata([tuple(bl(v)) for v in V], [], F.tolist()); me.update()
    ca = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    ca.data.foreach_set("color", np.hstack([C, np.where(EYE, 0.0, 1.0)[:, None]]).astype(np.float32).ravel())
    body = bpy.data.objects.new(SID, me); S.collection.objects.link(body); bpy.context.view_layer.objects.active = body
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.remove_doubles(threshold=0.00005)
    bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode="OBJECT")
    m = body.modifiers.new("d", "DECIMATE"); m.ratio = min(1.0, TRIS / len(me.polygons)); m.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier="d")
    me = body.data
    for p in me.polygons: p.use_smooth = True
    # rest-pose coordinates for the shader (Y-up): UV = (x, y), UV2 = (z, 0)
    P = np.array([v.co[:] for v in me.vertices]); Yup = np.stack([P[:, 0], P[:, 2], -P[:, 1]], 1)
    li = np.zeros(len(me.loops), np.int64); me.loops.foreach_get("vertex_index", li)
    u1 = me.uv_layers.new(name="UVMap"); u2 = me.uv_layers.new(name="UV2")
    u1.data.foreach_set("uv", Yup[li][:, :2].astype(np.float32).ravel()); u2.data.foreach_set("uv", np.stack([Yup[li][:, 2], np.zeros(len(li))], 1).astype(np.float32).ravel())
    mat = bpy.data.materials.new(SID); mat.use_nodes = True; me.materials.append(mat)

# ---------------- rig ----------------
arm = bpy.data.armatures.new("MountQuad"); rig = bpy.data.objects.new("MountQuad", arm); S.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode="EDIT"); E = arm.edit_bones
def bone(n, h, t, parent=None, conn=False):
    b = E.new(n); b.head = bl(h); b.tail = bl(t)
    if parent: b.parent = E[parent]; b.use_connect = conn
    return b
bone("root", [0, 0, 0], [0, 0, 0.4])
sp = J["spine"]
bone("spine_01", sp[0], sp[1], "root"); bone("spine_02", sp[1], sp[2], "spine_01", True); bone("spine_03", sp[2], sp[3], "spine_02", True)
nk = J["neck"]; bone("neck_01", nk[0], nk[1], "spine_03"); bone("neck_02", nk[1], nk[2], "neck_01", True)
bone("head", J["head"][0], J["head"][1], "neck_02"); bone("jaw", J["jaw"][0], J["jaw"][1], "head")
for (eh, et), L in zip(J["ears"], ("L", "R")): bone(f"ear.{L}", eh, et, "head")
tl = J["tail"]; bone("tail_01", tl[0], tl[1], "spine_01"); bone("tail_02", tl[1], tl[2], "tail_01", True); bone("tail_03", tl[2], tl[3], "tail_02", True)
for leg in ("fl", "fr", "hl", "hr"):
    p = J[leg]; par = "spine_03" if leg[0] == "f" else "spine_01"
    for i in range(4): bone(f"leg_{leg}_{i + 1}", p[i], p[i + 1], par if i == 0 else f"leg_{leg}_{i}", i > 0)
    bone(f"leg_{leg}_tip", p[4], p[5], f"leg_{leg}_4", True)
g_ = J["meta"]["g"]; sp2 = np.array(J["spine"][1]); hd = np.array(J["head"][0])
for n, p, par in (("socket_saddle", (sp2 + [0, g_ * 1.05, 0]).tolist(), "spine_02"), ("socket_rider", (sp2 + [0, g_ * 1.3, 0]).tolist(), "spine_02"), ("socket_head", hd.tolist(), "head")):
    bone(n, p, [p[0], p[1] + 0.1, p[2]], par)
bpy.ops.object.mode_set(mode="OBJECT")
for b in arm.bones:
    if b.name.startswith(("socket", "root")) or b.name.endswith("_tip"): b.use_deform = False
for o in S.objects: o.select_set(False)
body.select_set(True); rig.select_set(True); bpy.context.view_layer.objects.active = rig
# weights: smooth falloff from the nearest bone segments (robust where bone-heat fails on small, thin meshes)
VP = np.array([body.matrix_world @ v.co for v in body.data.vertices])
segs = [(b.name, np.array(b.head_local), np.array(b.tail_local)) for b in arm.bones if b.use_deform]
D = np.zeros((len(VP), len(segs)))
for j, (n, a, b) in enumerate(segs):
    ab = b - a; t = np.clip(((VP - a) @ ab) / max(ab @ ab, 1e-9), 0, 1); D[:, j] = np.linalg.norm(VP - (a + t[:, None] * ab), axis=1)
D = np.maximum(D, 1e-4); near = np.argsort(D, 1)[:, :3]
for n, a, b in segs: body.vertex_groups.new(name=n)
for i in range(len(VP)):
    d0 = D[i, near[i, 0]]; w = np.array([np.exp(-((D[i, j] - d0) / (0.25 * d0 + 0.01)) ** 2) for j in near[i]]); w /= w.sum()
    for j, wj in zip(near[i], w):
        if wj > 0.02: body.vertex_groups[segs[j][0]].add([i], float(wj), "REPLACE")
# the jaw moves only the lower jaw: anything above the jaw bone stays with the head
jb = arm.bones["jaw"]; jg = body.vertex_groups["jaw"]; hg = body.vertex_groups["head"]
for i, v in enumerate(body.data.vertices):
    for g in v.groups:
        if g.group == jg.index and VP[i][2] > jb.head_local[2] - 0.0:
            w = g.weight; jg.remove([i]); hg.add([i], w, "ADD")
body.parent = rig; mod = body.modifiers.new("Armature", "ARMATURE"); mod.object = rig

# ---------------- animation ----------------
PB = rig.pose.bones
for pb in PB: pb.rotation_mode = "QUATERNION"
REST = {b.name: b.matrix_local.to_quaternion() for b in arm.bones}
def rw(name, axis, deg):
    """rotate a bone about an armature-space axis ('x' side-to-side pitch, 'y' along the body roll, 'z' up yaw), composing"""
    pb = PB[name]; ax = {"x": Vector((1, 0, 0)), "y": Vector((0, 1, 0)), "z": Vector((0, 0, 1))}[axis]
    R = REST[name]; qw = Quaternion(ax, math.radians(deg))
    pb.rotation_quaternion = (R.inverted() @ qw @ R) @ pb.rotation_quaternion
def clear():
    for pb in PB: pb.location = (0, 0, 0); pb.rotation_quaternion = (1, 0, 0, 0); pb.scale = (1, 1, 1)
def lift(dz=0.0, fwd=0.0):   # move the whole body (root bone points up: its local Y is world up, local Z is world -Y... use world)
    PB["root"].location = Vector((0, dz * SC, -fwd * SC))
# legs: positive x-rotation swings the lower end backward
def leg(name, swing, flex, front):
    rw(f"leg_{name}_1", "x", swing)
    if front:
        rw(f"leg_{name}_2", "x", -0.15 * flex); rw(f"leg_{name}_3", "x", flex); rw(f"leg_{name}_4", "x", 0.6 * flex)
    else:
        rw(f"leg_{name}_2", "x", -0.5 * flex); rw(f"leg_{name}_3", "x", 0.9 * flex); rw(f"leg_{name}_4", "x", 0.5 * flex)
def gait(t, phases, duty, amp, flexamp, bob, pitch=0.0, nod=0.0):
    for lg, ph in phases.items():
        u = (t + ph) % 1.0; front = lg[0] == "f"; A = amp * (1.0 if front else 0.85)
        if u < duty:
            sw = -A + 2 * A * (u / duty); fl = 0
        else:
            v = (u - duty) / (1 - duty); sw = A - 2 * A * (0.5 - 0.5 * math.cos(math.pi * v)); fl = flexamp * math.sin(math.pi * v)
        leg(lg, sw, fl, front)
    lift(bob * math.cos(4 * math.pi * t))
    if pitch: rw("spine_01", "x", pitch * math.sin(2 * math.pi * t))
    rw("neck_01", "x", nod * math.sin(4 * math.pi * t + 0.6)); rw("head", "x", -0.5 * nod * math.sin(4 * math.pi * t + 0.9))
    tail(t, 6)
def tail(t, a):
    for i in range(3): rw(f"tail_0{i + 1}", "z", a * math.sin(2 * math.pi * t - i * 0.7)); rw(f"tail_0{i + 1}", "x", -1.5)
def ears(t, a=10):
    for s, L in ((1, "L"), (-1, "R")): rw(f"ear.{L}", "x", a * max(0, math.sin(2 * math.pi * t * (1.3 if s > 0 else 0.9) + s)))
def keyall(f):
    for pb in PB:
        pb.keyframe_insert("location", frame=f); pb.keyframe_insert("rotation_quaternion", frame=f); pb.keyframe_insert("scale", frame=f)
def action(name, frames, fn, loop=True):
    a = bpy.data.actions.new(name); rig.animation_data_create(); rig.animation_data.action = a
    for f in range(1, frames + 2 if loop else frames + 1):
        clear(); t = (f - 1) / frames if loop else (f - 1) / max(frames - 1, 1); fn(t); keyall(f)
    tr = rig.animation_data.nla_tracks.new(); tr.name = name; tr.strips.new(name, 1, a); rig.animation_data.action = None
def sm(x): x = min(max(x, 0.0), 1.0); return x * x * (3 - 2 * x)

WALK = dict(phases={"hl": 0.0, "fl": 0.75, "hr": 0.5, "fr": 0.25}, duty=0.62, amp=16, flexamp=38, bob=0.012, nod=5)
def idle(t):
    lift(0.004 * math.sin(2 * math.pi * t)); rw("spine_02", "y", 1.5 * math.sin(2 * math.pi * t))
    leg("hr", 3, 10, False); rw("leg_hr_4", "x", 15)          # resting a hind hoof
    rw("neck_01", "x", 4 + 2 * math.sin(2 * math.pi * t)); tail(t, 10); ears(t, 14)
def idle_breathe(t):
    k = math.sin(2 * math.pi * t)
    PB["spine_02"].scale = (1 + 0.02 * k, 1, 1 + 0.02 * k); rw("neck_01", "x", 3 * k); rw("head", "x", -2 * k); tail(t, 4); ears(t * 0.5, 8)
def walk(t): gait(t, **WALK)
def trot(t): gait(t, {"fl": 0.0, "hr": 0.0, "fr": 0.5, "hl": 0.5}, 0.42, 22, 70, 0.03, nod=2)
def canter(t): gait(t, {"hl": 0.0, "hr": 0.3, "fl": 0.3, "fr": 0.55}, 0.38, 26, 75, 0.04, pitch=5, nod=8)
def gallop(t): gait(t, {"hl": 0.0, "hr": 0.1, "fl": 0.45, "fr": 0.55}, 0.3, 34, 90, 0.05, pitch=8, nod=10)
def turn(sign):
    def f(t):
        gait(t, **WALK)
        for b in ("spine_01", "spine_02", "spine_03", "neck_01", "neck_02"): rw(b, "z", 5 * sign)
        rw("head", "z", 8 * sign)
    return f
def jump_gather(t):
    k = sm(t); lift(-0.12 * k)
    for lg in ("hl", "hr"): leg(lg, -20 * k, 40 * k, False)
    for lg in ("fl", "fr"): leg(lg, -10 * k, 30 * k, True)
    rw("spine_01", "x", -6 * k); rw("neck_01", "x", -10 * k); tail(t, 3)
def jump_air(t):
    lift(0.25 * math.sin(math.pi * t)); rw("spine_01", "x", 10 - 20 * t)
    for lg in ("fl", "fr"): leg(lg, -35, 110, True)
    for lg in ("hl", "hr"): leg(lg, 30 - 50 * t, 60, False)
    rw("neck_01", "x", 10 - 15 * t); rw("tail_01", "x", -30); rw("tail_02", "x", -10)
def jump_land(t):
    k = math.sin(math.pi * min(t * 2, 1)); lift(-0.08 * k); rw("spine_01", "x", 8 * (1 - t))
    for lg in ("fl", "fr"): leg(lg, -12 * (1 - t), 25 * k, True)
    for lg in ("hl", "hr"): leg(lg, 20 * (1 - sm(t)), 30 * (1 - t), False)
    rw("neck_01", "x", 12 * k); tail(t, 8)
def paw(t):
    idle(t); u = (t * 2) % 1.0; k = math.sin(math.pi * min(1, t * 1.15))
    leg("fr", -20 * k + 25 * k * math.sin(2 * math.pi * u), 70 * k * (0.6 + 0.4 * math.sin(2 * math.pi * u)), True)
    rw("neck_01", "x", 10 * k); rw("head", "x", 8 * k)
def subdued(t):
    idle(t); lift(-0.25 * sm(t * 1.5)); rw("spine_03", "x", 6 * sm(t * 1.5))
    for lg in ("fl", "fr"): leg(lg, -30 * sm(t * 1.5), 110 * sm(t * 1.5), True)
    rw("neck_01", "x", 30 * sm(t * 1.5)); rw("head", "x", 25 * sm(t * 1.5))
def rear(t):
    k = math.sin(math.pi * t) ** 0.7
    rw("root", "x", 0)
    rw("spine_01", "x", -48 * k); lift(0.35 * k, -0.25 * k)
    for lg in ("hl", "hr"): leg(lg, 40 * k, 10 * k, False)
    for lg, ph in (("fl", 0), ("fr", 0.5)): leg(lg, -50 * k + 25 * k * math.sin(6 * math.pi * t + ph * 6), 100 * k, True)
    rw("neck_01", "x", 20 * k); rw("head", "x", -15 * k); rw("jaw", "x", 12 * k); tail(t, 10)
def buck(t):
    k = math.sin(math.pi * t) ** 0.8
    rw("spine_01", "x", 25 * k); rw("neck_01", "x", 30 * k); rw("head", "x", 15 * k); lift(0.12 * k)
    for lg in ("hl", "hr"): leg(lg, 55 * k, 20 * k, False)
    for lg in ("fl", "fr"): leg(lg, -8 * k, 15 * k, True)
    rw("tail_01", "x", -40 * k)
def swim(t):
    lift(-0.85); rw("spine_01", "x", -10); rw("neck_01", "x", -25); rw("head", "x", 25)
    for lg, ph in (("fl", 0), ("fr", 0.5), ("hl", 0.25), ("hr", 0.75)):
        u = (t + ph) % 1; leg(lg, 30 * math.cos(2 * math.pi * u), 50 * max(0, math.sin(2 * math.pi * u)), lg[0] == "f")
    rw("tail_01", "x", -25); tail(t, 15)
def shake_water(t):
    k = (1 - t) * math.sin(14 * math.pi * t)
    for b, a in (("spine_01", 6), ("spine_02", 10), ("spine_03", 8), ("neck_01", 12), ("neck_02", 10), ("head", 14)): rw(b, "y", a * k)
    tail(t * 3, 25 * (1 - t)); ears(t * 3, 25)
def hit(t):
    k = math.exp(-((t - 0.2) / 0.15) ** 2)
    rw("spine_02", "z", 8 * k); rw("neck_01", "x", -20 * k); rw("head", "x", -15 * k); lift(-0.03 * k); rw("jaw", "x", 10 * k)
    leg("fl", -10 * k, 30 * k, True); tail(t, 20 * k + 4)
def death(t):
    k = sm(t * 1.3); kk = sm(t)
    for lg in ("fl", "fr"): leg(lg, -10 * k, 60 * k * (1 - kk) + 20 * kk, True)
    for lg in ("hl", "hr"): leg(lg, 10 * k, 50 * k * (1 - kk) + 15 * kk, False)
    rw("root", "y", 82 * kk); lift(-0.25 * k - 0.4 * kk); rw("neck_01", "x", 25 * k - 10 * kk); rw("head", "x", -20 * kk)
    rw("neck_01", "z", -20 * kk); tail(t, 2)
def mount(sign):
    def f(t):
        k = math.sin(math.pi * t) * (1 if sign > 0 else 0.8)
        lift(-0.03 * k); rw("spine_02", "y", -4 * k); rw("spine_02", "x", 2 * k)
        leg("fl", 0, 6 * k, True); leg("hl", 0, 8 * k, False); rw("neck_01", "z", -6 * k); ears(t, 18); tail(t, 6)
    return f
# ---- extra clips for animals ----
def lie(k, curl=0.0):
    lift(-0.62 * k)
    for lg in ("fl", "fr"): leg(lg, -25 * k, 120 * k, True)
    for lg in ("hl", "hr"): leg(lg, -60 * k, 130 * k, False)
    rw("neck_01", "z", 25 * curl); rw("neck_02", "z", 20 * curl); rw("head", "x", 10 * k)
    for i in range(3): rw(f"tail_0{i + 1}", "z", 25 * curl)
def lie_down(t): lie(sm(t))
def get_up(t): lie(1 - sm(t))
def rest_lying(t): lie(1); rw("spine_02", "x", 1.5 * math.sin(2 * math.pi * t)); ears(t, 10)
def sleep(t): lie(1, 1); rw("head", "x", 25); rw("neck_01", "x", 15); PB["spine_02"].scale = (1 + 0.02 * math.sin(2 * math.pi * t), 1, 1)
def wake(t): lie(1 - 0.3 * sm(t), 1 - sm(t)); rw("neck_01", "x", -15 * math.sin(math.pi * t)); ears(t, 20)
def sit(t):
    lift(-0.3); rw("spine_01", "x", -30)
    for lg in ("hl", "hr"): leg(lg, -80, 140, False)
    for lg in ("fl", "fr"): leg(lg, 25, 5, True)
    rw("neck_01", "x", -15); tail(t, 5); ears(t, 10)
def graze(t):
    rw("neck_01", "x", 55); rw("neck_02", "x", 25); rw("head", "x", 10); rw("jaw", "x", 8 * max(0, math.sin(8 * math.pi * t)))
    for lg in ("fl", "fr"): leg(lg, -6, 10, True)
    tail(t, 8); ears(t, 10)
def drink(t): graze(t); rw("jaw", "x", 4 * math.sin(16 * math.pi * t))
def sniff(t):
    rw("neck_01", "x", 40); rw("neck_02", "x", 15); rw("neck_01", "z", 20 * math.sin(2 * math.pi * t)); rw("head", "z", 10 * math.sin(4 * math.pi * t)); ears(t, 15); tail(t, 10)
def groom(t): rw("neck_01", "z", 70); rw("neck_02", "z", 40); rw("head", "x", 20 + 10 * math.sin(10 * math.pi * t)); rw("jaw", "x", 5 * max(0, math.sin(10 * math.pi * t)))
def scratch(t):
    sit(t); rw("leg_hl_1", "x", -40); rw("leg_hl_2", "x", 60 * math.sin(16 * math.pi * t) - 30); rw("neck_01", "z", -30); rw("head", "z", -25)
def alert_look(t):
    rw("neck_01", "x", -15); rw("head", "x", -8); rw("head", "z", 30 * math.sin(2 * math.pi * t)); ears(0.25, 25); tail(t, 3)
def call(t):
    k = math.sin(math.pi * t); rw("neck_01", "x", -40 * k); rw("neck_02", "x", -20 * k); rw("head", "x", -25 * k); rw("jaw", "x", 25 * k); lift(0.02 * k)
def threat(t):
    k = sm(t * 3); lift(-0.08 * k); rw("neck_01", "x", 25 * k); rw("head", "x", -20 * k); rw("jaw", "x", (18 + 6 * math.sin(20 * math.pi * t)) * k)
    for lg in ("fl", "fr"): leg(lg, -12 * k, 25 * k, True)
    for lg in ("hl", "hr"): leg(lg, -15 * k, 35 * k, False)
    rw("tail_01", "x", -25 * k); ears(0, -20 * k)
def bite(t):
    k = math.exp(-((t - 0.35) / 0.12) ** 2); pre = math.exp(-((t - 0.15) / 0.08) ** 2)
    lift(-0.04 * pre, 0.25 * k); rw("neck_01", "x", 20 * k - 10 * pre); rw("head", "x", -15 * k); rw("jaw", "x", 35 * pre + 5 * k)
    for lg in ("hl", "hr"): leg(lg, 15 * k, 20 * pre, False)
    for lg in ("fl", "fr"): leg(lg, -25 * k, 30 * pre, True)
    tail(t, 10)
def pounce(t):
    if t < 0.3: jump_gather(t / 0.3)
    elif t < 0.75: jump_air((t - 0.3) / 0.45); lift(0.2 * math.sin(math.pi * (t - 0.3) / 0.45), 0.6 * (t - 0.3) / 0.45); rw("jaw", "x", 30)
    else: jump_land((t - 0.75) / 0.25); lift(0, 0.6); rw("jaw", "x", 10)
def bark(t):
    k = abs(math.sin(4 * math.pi * t)); rw("neck_01", "x", -10 * k); rw("head", "x", -12 * k); rw("jaw", "x", 25 * k); lift(0.015 * k)
    for lg in ("fl", "fr"): leg(lg, -8, 12 * k, True)
def play(t):
    k = math.sin(4 * math.pi * t); rw("spine_03", "x", 20); lift(-0.05 + 0.04 * k)
    for lg in ("fl", "fr"): leg(lg, -45, 80, True)
    tail(t * 4, 35); ears(t, 15)
def happy(t): idle(t); tail(t * 6, 40); lift(0.015 * abs(math.sin(4 * math.pi * t)))
def nuzzle(t): k = math.sin(math.pi * t); rw("neck_01", "x", 30 * k); rw("neck_01", "z", 20 * k); rw("head", "z", 15 * math.sin(6 * math.pi * t) * k); ears(t, 15)
def stagger(t): hit(t * 0.6); rw("spine_02", "y", 12 * math.sin(6 * math.pi * t) * (1 - t)); lift(-0.04 * math.sin(math.pi * t))
def hit_heavy(t): hit(t); lift(-0.06 * math.sin(math.pi * t), -0.15 * math.sin(math.pi * t)); rw("spine_01", "x", -10 * math.sin(math.pi * t))
def death_alt(t):
    k = sm(t); rw("root", "y", -85 * k); lift(-0.62 * k)
    for lg in ("fl", "fr", "hl", "hr"): leg(lg, 10 * k, 20 * k, lg[0] == "f")
    rw("neck_01", "x", -20 * k)
def spawn(t): get_up(t); lift(-0.4 * (1 - sm(t)))
def skid(t): k = math.sin(math.pi * t); rw("spine_01", "x", -12 * k); [leg(lg, -35 * k, 10, True) for lg in ("fl", "fr")]; [leg(lg, -30 * k, 40 * k, False) for lg in ("hl", "hr")]
def headbutt(t):
    k = math.exp(-((t - 0.45) / 0.15) ** 2); pre = math.exp(-((t - 0.2) / 0.1) ** 2)
    lift(-0.03 * pre, 0.3 * k - 0.05 * pre); rw("neck_01", "x", 35 * pre + 15 * k); rw("head", "x", 30 * pre + 25 * k - 20 * k * (t > 0.45))
    for lg in ("hl", "hr"): leg(lg, 20 * k, 15 * pre, False)
    for lg in ("fl", "fr"): leg(lg, -15 * k, 20 * pre, True)
def gore(t): headbutt(t); rw("head", "x", -35 * math.exp(-((t - 0.55) / 0.1) ** 2)); rw("neck_01", "x", -25 * math.exp(-((t - 0.55) / 0.1) ** 2))
def swipe(t):
    k = math.exp(-((t - 0.4) / 0.12) ** 2); pre = math.exp(-((t - 0.2) / 0.1) ** 2)
    rw("spine_03", "x", -8 * pre); rw("leg_fr_1", "x", -70 * pre + 50 * k); rw("leg_fr_2", "x", -20 * pre); rw("leg_fr_3", "x", 40 * pre - 10 * k)
    rw("leg_fr_1", "z", -20 * k); rw("neck_01", "z", 15 * k); rw("jaw", "x", 15 * pre); lift(0.02 * pre)
def maul(t):
    rear(t); k = math.sin(math.pi * t)
    for lg, ph in (("fl", 0), ("fr", 0.5)): rw(f"leg_{lg}_1", "x", 50 * k * math.sin(6 * math.pi * t + ph * 6)); rw(f"leg_{lg}_1", "z", 20 * k * (1 if lg == "fl" else -1))
    rw("jaw", "x", 30 * k)
def rear_roar(t): rear(t); rw("jaw", "x", 35 * math.sin(math.pi * t)); rw("head", "x", -25 * math.sin(math.pi * t))
def charge(t): gallop((t * 3) % 1); rw("neck_01", "x", 25); rw("head", "x", 15)
def shove(t): k = math.sin(math.pi * t); lift(0, 0.15 * k); rw("spine_02", "y", 15 * k); rw("neck_01", "z", -20 * k); [leg(lg, 12 * k, 10, lg[0] == "f") for lg in ("fl", "fr", "hl", "hr")]
def rear_butt(t): (rear(t / 0.5) if t < 0.5 else headbutt((t - 0.5) / 0.5))
def ability(t): call(t); rw("spine_01", "x", -10 * math.sin(math.pi * t)); lift(0.03 * math.sin(math.pi * t))
LIB = {"idle": (90, idle, True), "idle_break": (60, alert_look, False), "idle_breathe": (60, idle_breathe, True), "walk": (34, walk, True),
       "trot": (22, trot, True), "canter": (20, canter, True), "gallop": (14, gallop, True), "run": (14, gallop, True), "flee": (14, gallop, True),
       "turn_left": (34, turn(1), True), "turn_right": (34, turn(-1), True), "jump": (36, pounce, False), "rear": (48, rear, False), "paw": (48, paw, True), "subdued": (60, subdued, False), "kneel": (60, subdued, False),
       "attack_bite": (20, bite, False), "attack_pounce": (36, pounce, False), "attack_pounce_bite": (36, pounce, False), "attack_fang_ability": (24, bite, False),
       "assist_attack": (20, bite, False), "attack_howl": (60, call, False), "call": (60, call, False), "attack_bark": (30, bark, False),
       "attack_kick": (30, buck, False), "buck_untamed": (30, buck, False), "taunt": (40, threat, False), "threat_display": (40, threat, False),
       "graze_or_eat": (60, graze, True), "drink": (60, drink, True), "sniff": (60, sniff, True), "lie_down": (30, lie_down, False),
       "rest_lying": (90, rest_lying, True), "get_up": (30, get_up, False), "sleep": (120, sleep, True), "wake": (40, wake, False),
       "groom": (60, groom, True), "scratch": (40, scratch, False), "shake_off": (40, shake_water, False), "alert_look": (60, alert_look, False),
       "young_play": (30, play, True), "baby_idle": (90, idle, True), "baby_walk": (34, walk, True), "ride_idle": (90, idle, True), "ride_walk": (34, walk, True),
       "skid_stop": (20, skid, False), "mount_on": (36, mount(1), False), "mount_off": (30, mount(-1), False), "rider_hit_react": (16, hit, False),
       "tamed_nuzzle": (40, nuzzle, False), "follow_trot": (22, trot, True), "sit_wait": (60, sit, True), "happy": (40, happy, True),
       "hit_light": (16, hit, False), "hit_heavy": (24, hit_heavy, False), "stagger": (36, stagger, False), "death": (50, death, False),
       "death_alt": (40, death_alt, False), "spawn_emerge": (40, spawn, False), "swim": (40, swim, True),
       "attack_swipe": (24, swipe, False), "attack_maul": (48, maul, False), "attack_rear_roar": (48, rear_roar, False), "attack_charge": (42, charge, False),
       "attack_antler_butt": (30, headbutt, False), "attack_horn_butt": (30, headbutt, False), "attack_head_butt": (30, headbutt, False),
       "attack_rear_butt": (60, rear_butt, False), "attack_shove": (24, shove, False), "attack_tusk_gore": (30, gore, False),
       "attack_shadow_ability": (60, ability, False), "attack_night_ability": (60, ability, False)}
LIB.update({"attack": LIB["attack_bite"], "hit": LIB["hit_light"], "die": LIB["death"]})   # gate monsters use the short clip names
CAT = json.load(open("/home/claude/godot_pack/data/creatures.json"))["creatures"]
want = CAT.get(SID, {}).get("animations", list(LIB))
CLIPS = [(nm,) + LIB[nm] for nm in want if nm in LIB]
missing = [nm for nm in want if nm not in LIB]
if missing: print("no generator for", missing)
for nm, n, fn, lp in CLIPS: action(nm, n, fn, lp)
clear()
for o in S.objects: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=f"{OUT}/{SID}.glb", export_format="GLB", export_vertex_color="ACTIVE", export_yup=True, export_skins=True,
                          export_animations=True, export_animation_mode="NLA_TRACKS", export_materials="EXPORT")
print(SID, len(me.vertices), "verts", len(me.polygons), "tris", len(PB), "bones", len(CLIPS), "clips")
