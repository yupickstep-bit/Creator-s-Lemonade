"""Batch 4 group 3: rig and animate a bird from b4_bird_mesh. bl/bin/python b4_bird_rig.py -- <id> <tris>
Rig 'Bird': root, spine_01..02, neck_01..02, head, beak, wing_{L,R}_1..3 (+tip), tail_01..02, leg_{L,R}_1..2 (+tip)."""
import bpy, sys, math, json, os, numpy as np
from mathutils import Vector, Quaternion
SID, TRIS = sys.argv[sys.argv.index("--") + 1], int(sys.argv[sys.argv.index("--") + 2])
OUT = f"/home/claude/godot_pack/assets/models/creatures/{SID}"; os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True); S = bpy.context.scene; S.render.fps = 30
def bl(p): return Vector((p[0], -p[2], p[1]))
d = np.load(f"/home/claude/b4/{SID}_raw.npz"); J = json.load(open(f"/home/claude/b4v2/{SID}_joints.json" if os.path.exists(f"/home/claude/b4v2/{SID}_joints.json") else f"/home/claude/b4/{SID}_joints.json")); H = J["meta"]["H"]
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
    ca = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT"); ca.data.foreach_set("color", np.hstack([C, np.where(EYE, 0.0, 1.0)[:, None]]).astype(np.float32).ravel())
    body = bpy.data.objects.new(SID, me); S.collection.objects.link(body); bpy.context.view_layer.objects.active = body
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.remove_doubles(threshold=0.00002); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode="OBJECT")
    m = body.modifiers.new("d", "DECIMATE"); m.ratio = min(1.0, TRIS / len(me.polygons)); m.use_collapse_triangulate = True; bpy.ops.object.modifier_apply(modifier="d")
    me = body.data
    for p in me.polygons: p.use_smooth = True
    P = np.array([v.co[:] for v in me.vertices]); Yup = np.stack([P[:, 0], P[:, 2], -P[:, 1]], 1)
    li = np.zeros(len(me.loops), np.int64); me.loops.foreach_get("vertex_index", li)
    u1 = me.uv_layers.new(name="UVMap"); u2 = me.uv_layers.new(name="UV2")
    u1.data.foreach_set("uv", Yup[li][:, :2].astype(np.float32).ravel()); u2.data.foreach_set("uv", np.stack([Yup[li][:, 2], np.zeros(len(li))], 1).astype(np.float32).ravel())
    mat = bpy.data.materials.new(SID); mat.use_nodes = True; me.materials.append(mat)
arm = bpy.data.armatures.new("Bird"); rig = bpy.data.objects.new("Bird", arm); S.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode="EDIT"); E = arm.edit_bones
def bone(n, h, t, parent=None, conn=False):
    b = E.new(n); b.head = bl(h); b.tail = bl(t)
    if parent: b.parent = E[parent]; b.use_connect = conn
    return b
bone("root", [0, 0, 0], [0, H * 0.3, 0])
sp = J["spine"]; bone("spine_01", sp[0], sp[1], "root"); bone("spine_02", sp[1], sp[2], "spine_01", True)
nk = J["neck"]; bone("neck_01", nk[0], nk[1], "spine_02"); bone("neck_02", nk[1], nk[2], "neck_01", True)
bone("head", J["head"][0], J["head"][1], "neck_02")
hd = np.array(J["head"][0]); tipb = np.array(J["head"][1]); bone("beak", (hd + (tipb - hd) * 0.55 - [0, H * 0.01, 0]).tolist(), (tipb - [0, H * 0.012, 0]).tolist(), "head")
tl = J["tail"]; bone("tail_01", tl[0], tl[1], "spine_01"); bone("tail_02", tl[1], (np.array(tl[1]) * 2 - np.array(tl[0])).tolist(), "tail_01", True)
for side, L in (("l", "L"), ("r", "R")):
    w = J[f"wing_{side}"]
    bone(f"wing_{L}_1", w[0], w[1], "spine_02"); bone(f"wing_{L}_2", w[1], w[2], f"wing_{L}_1", True); bone(f"wing_{L}_3", w[2], w[3], f"wing_{L}_2", True)
    lg = J[f"leg_{side}"]; bone(f"leg_{L}_1", lg[0], lg[1], "spine_01"); bone(f"leg_{L}_2", lg[1], lg[2], f"leg_{L}_1", True)
bpy.ops.object.mode_set(mode="OBJECT")
arm.bones["root"].use_deform = False
VP = np.array([v.co[:] for v in body.data.vertices])
segs = [(b.name, np.array(b.head_local), np.array(b.tail_local)) for b in arm.bones if b.use_deform]
D = np.zeros((len(VP), len(segs)))
for j, (n, a, b) in enumerate(segs):
    ab = b - a; t = np.clip(((VP - a) @ ab) / max(ab @ ab, 1e-9), 0, 1); D[:, j] = np.linalg.norm(VP - (a + t[:, None] * ab), axis=1)
D = np.maximum(D, 1e-4); near = np.argsort(D, 1)[:, :3]
for n, a, b in segs: body.vertex_groups.new(name=n)
for i in range(len(VP)):
    d0 = D[i, near[i, 0]]; w = np.array([np.exp(-((D[i, j] - d0) / (0.25 * d0 + 0.004)) ** 2) for j in near[i]]); w /= w.sum()
    for j, wj in zip(near[i], w):
        if wj > 0.02: body.vertex_groups[segs[j][0]].add([i], float(wj), "REPLACE")
body.parent = rig; mod = body.modifiers.new("Armature", "ARMATURE"); mod.object = rig
PB = rig.pose.bones
for pb in PB: pb.rotation_mode = "QUATERNION"
REST = {b.name: b.matrix_local.to_quaternion() for b in arm.bones}
def rw(name, axis, deg):
    pb = PB[name]; ax = {"x": Vector((1, 0, 0)), "y": Vector((0, 1, 0)), "z": Vector((0, 0, 1))}[axis]
    R = REST[name]; pb.rotation_quaternion = (R.inverted() @ Quaternion(ax, math.radians(deg)) @ R) @ pb.rotation_quaternion
def clear():
    for pb in PB: pb.location = (0, 0, 0); pb.rotation_quaternion = (1, 0, 0, 0); pb.scale = (1, 1, 1)
def lift(up=0.0, fwd=0.0): PB["root"].location = Vector((0, up * H, -fwd * H))
def sm(x): x = min(max(x, 0.0), 1.0); return x * x * (3 - 2 * x)
# wings: fold k (0 spread .. 1 folded on the back), flap angle (up +), sweep (back +)
def wings(fold=1.0, flap=0.0, sweep=0.0, twist=0.0):
    for L, s in (("L", 1), ("R", -1)):
        rw(f"wing_{L}_1", "z", s * (70 * fold + sweep)); rw(f"wing_{L}_1", "y", -s * (flap + 12 * fold)); rw(f"wing_{L}_1", "x", twist)
        rw(f"wing_{L}_2", "z", -s * 150 * fold); rw(f"wing_{L}_2", "y", -s * flap * 0.4)
        rw(f"wing_{L}_3", "z", s * 160 * fold); rw(f"wing_{L}_3", "y", -s * flap * 0.3)
def legs(a=0.0, b=0.0, tuck=0.0):
    rw("leg_L_1", "x", a + 60 * tuck); rw("leg_R_1", "x", b + 60 * tuck)
    rw("leg_L_2", "x", 90 * tuck); rw("leg_R_2", "x", 90 * tuck)
def head_bob(t, a=6): rw("neck_01", "x", a * math.sin(4 * math.pi * t)); rw("head", "x", -a * 0.6 * math.sin(4 * math.pi * t))
def tailw(t, a=6): rw("tail_01", "z", a * math.sin(2 * math.pi * t))
def keyall(f):
    for pb in PB: pb.keyframe_insert("location", frame=f); pb.keyframe_insert("rotation_quaternion", frame=f); pb.keyframe_insert("scale", frame=f)
def action(name, frames, fn, loop):
    a = bpy.data.actions.new(name); rig.animation_data_create(); rig.animation_data.action = a
    for f in range(1, frames + 2 if loop else frames + 1):
        clear(); t = (f - 1) / frames if loop else (f - 1) / max(frames - 1, 1); fn(t); keyall(f)
    tr = rig.animation_data.nla_tracks.new(); tr.name = name; tr.strips.new(name, 1, a); rig.animation_data.action = None
def idle(t): wings(); head_bob(t * 0.5, 3); rw("head", "z", 25 * math.sin(2 * math.pi * t)); tailw(t, 3)
def idle_break(t): wings(1 - 0.15 * math.sin(math.pi * t)); rw("head", "z", 60 * math.sin(2 * math.pi * t)); rw("neck_01", "x", -10 * math.sin(math.pi * t))
def walk(t):
    wings(); a = 35 * math.sin(2 * math.pi * t); legs(-a, a); rw("leg_L_2", "x", 30 * max(0, math.sin(2 * math.pi * t + 1))); rw("leg_R_2", "x", 30 * max(0, -math.sin(2 * math.pi * t + 1)))
    head_bob(t, 10); lift(0.02 * abs(math.sin(2 * math.pi * t))); rw("spine_01", "y", 5 * math.sin(2 * math.pi * t))
def run(t): walk(t); rw("spine_01", "x", 15); wings(0.85, 10 * math.sin(4 * math.pi * t)); lift(0.05 * abs(math.sin(2 * math.pi * t)))
def turn(s):
    def f(t): walk(t); rw("spine_01", "z", 15 * s); rw("neck_01", "z", 20 * s)
    return f
def fly_flap(t):
    lift(1.6); rw("spine_01", "x", 18); legs(tuck=1); k = math.sin(2 * math.pi * t)
    wings(0.0, 40 * k, -8 * k, 10 * math.cos(2 * math.pi * t)); lift(1.6 - 0.05 * k); rw("tail_01", "x", -10)
def fly_glide(t): lift(1.6); rw("spine_01", "x", 12); legs(tuck=1); wings(0.0, 5 + 3 * math.sin(2 * math.pi * t), 5); rw("spine_01", "y", 6 * math.sin(2 * math.pi * t))
def hover(t): lift(1.3); rw("spine_01", "x", -35); legs(tuck=0.3); k = math.sin(2 * math.pi * t); wings(0.0, 50 * k, -25 * k, 25); rw("tail_01", "x", 30)
def dive(t): lift(1.6 - 0.8 * t); rw("spine_01", "x", 60); legs(tuck=1); wings(0.55, 10, 20)
def takeoff(t):
    k = sm(t); lift(1.4 * k * k); rw("spine_01", "x", -20 * (1 - k) + 18 * k); legs(-20 * (1 - k), -20 * (1 - k), tuck=k)
    wings(1 - sm(t * 3), 50 * math.sin(6 * math.pi * t))
def land(t):
    k = sm(t); lift(1.2 * (1 - k)); rw("spine_01", "x", -30 * math.sin(math.pi * k)); legs(-30 * (1 - k), -30 * (1 - k), tuck=0)
    wings(sm(t * 1.6 - 0.6), 45 * math.sin(5 * math.pi * t) * (1 - k), -20 * (1 - k))
def peck(t):
    wings(); k = max(0, math.sin(4 * math.pi * t)); rw("spine_01", "x", 25 * k); rw("neck_01", "x", 40 * k); rw("head", "x", 20 * k); tailw(t, 4)
def preen(t): wings(0.85); rw("neck_01", "z", 80); rw("neck_02", "z", 50); rw("head", "x", 25 + 15 * math.sin(10 * math.pi * t))
def perch(t): idle(t); legs(-15, -15); rw("leg_L_2", "x", 40); rw("leg_R_2", "x", 40); lift(-0.05)
def shake(t):
    k = (1 - t) * math.sin(14 * math.pi * t); wings(1 - 0.3 * abs(k), 15 * k); rw("spine_01", "y", 15 * k); rw("neck_01", "y", 20 * k); tailw(t * 4, 15)
def call(t): wings(0.9, 8 * math.sin(math.pi * t)); k = math.sin(math.pi * t); rw("neck_01", "x", -30 * k); rw("head", "x", -20 * k); rw("beak", "x", 25 * k)
def peck_attack(t):
    k = math.exp(-((t - 0.4) / 0.12) ** 2); pre = math.exp(-((t - 0.2) / 0.08) ** 2)
    wings(0.6, 30 * k); lift(0.1 * k, 0.4 * k); rw("neck_01", "x", -25 * pre + 45 * k); rw("head", "x", 25 * k); rw("beak", "x", 20 * pre)
def talon(t):
    k = math.sin(math.pi * t); lift(0.6 * (1 - k * 0.6)); rw("spine_01", "x", -40 * k); wings(0.0, 40 * math.sin(4 * math.pi * t), -30 * k, 20)
    legs(-70 * k, -70 * k); rw("leg_L_2", "x", -40 * k); rw("leg_R_2", "x", -40 * k)
def hit(t): k = math.exp(-((t - 0.2) / 0.15) ** 2); wings(1 - 0.5 * k, 30 * k); rw("spine_01", "x", -15 * k); rw("neck_01", "x", -20 * k); lift(0.05 * k)
def hit_heavy(t): hit(t); lift(0.1 * math.sin(math.pi * t), -0.4 * math.sin(math.pi * t))
def stagger(t): hit(t * 0.5); rw("spine_01", "y", 20 * math.sin(6 * math.pi * t) * (1 - t))
def death(t): k = sm(t); wings(1 - 0.6 * k, -20 * k); rw("root", "y", 80 * k); lift(-0.1 * k); legs(-30 * k, -10 * k); rw("neck_01", "x", 40 * k)
def death_alt(t): k = sm(t); wings(1 - k, -30 * k); rw("root", "x", -80 * k); legs(-60 * k, -60 * k)
def fly_hit(t): fly_flap(t); k = math.exp(-((t - 0.25) / 0.15) ** 2); rw("spine_01", "y", 40 * k); lift(1.6 - 0.2 * k)
def death_fall(t): k = sm(t); lift(1.6 * (1 - k * k)); rw("root", "y", 200 * k); wings(0.3 * k, -40 * math.sin(3 * math.pi * t)); legs(tuck=1 - k)
def swim_idle(t): lift(-0.32); wings(); head_bob(t * 0.5, 2); rw("spine_01", "x", -5); legs(30 * math.sin(2 * math.pi * t), -30 * math.sin(2 * math.pi * t))
def swim(t): swim_idle(t); legs(50 * math.sin(4 * math.pi * t), -50 * math.sin(4 * math.pi * t)); head_bob(t, 4)
def dive_under(t): k = sm(t); lift(-0.32 - 0.6 * k); rw("spine_01", "x", 70 * math.sin(math.pi * min(t * 1.5, 1))); wings()
def surface(t): dive_under(1 - t)
def play(t): walk(t * 2); wings(0.7, 25 * abs(math.sin(4 * math.pi * t))); lift(0.08 * abs(math.sin(4 * math.pi * t)))
LIB = {"idle": (60, idle, True), "idle_break": (60, idle_break, False), "walk": (24, walk, True), "run": (14, run, True), "turn_left": (24, turn(1), True),
       "turn_right": (24, turn(-1), True), "takeoff": (24, takeoff, False), "fly_flap": (16, fly_flap, True), "fly_glide": (60, fly_glide, True), "hover": (12, hover, True),
       "dive": (24, dive, False), "land": (24, land, False), "peck_ground": (40, peck, True), "preen": (60, preen, True), "perch": (60, perch, True),
       "shake_feathers": (30, shake, False), "call": (30, call, False), "flee_fly": (12, fly_flap, True), "young_play": (30, play, True), "baby_idle": (60, idle, True),
       "baby_walk": (24, walk, True), "attack_peck": (20, peck_attack, False), "attack_talon_strike": (30, talon, False), "hit_light": (14, hit, False),
       "hit_heavy": (20, hit_heavy, False), "stagger": (30, stagger, False), "death": (36, death, False), "death_alt": (36, death_alt, False),
       "fly_hit": (16, fly_hit, False), "death_fall": (40, death_fall, False), "swim_idle": (60, swim_idle, True), "swim": (24, swim, True),
       "dive_under": (24, dive_under, False), "surface": (24, surface, False)}
CAT = json.load(open("/home/claude/godot_pack/data/creatures.json"))["creatures"]
for nm in CAT.get(SID, {}).get("animations", list(LIB)):
    if nm in LIB: n, fn, lp = LIB[nm]; action(nm, n, fn, lp)
    else: print("no generator for", nm)
clear()
for o in S.objects: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=f"{OUT}/{SID}.glb", export_format="GLB", export_vertex_color="ACTIVE", export_yup=True, export_skins=True,
                          export_animations=True, export_animation_mode="NLA_TRACKS", export_materials="EXPORT")
print(SID, len(me.vertices), "verts", len(me.polygons), "tris", len(PB), "bones")
