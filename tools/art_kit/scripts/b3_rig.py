"""Batch 3a step 4 (Blender): build the rigged body .glb from b3/<sex>_built.npz and its joints.
Mesh with shape keys (builds, ages, faces, expressions), vertex paint, rest-pose UVs; its own skeleton;
eyes; a full animation set. Run: bl/bin/python b3_rig.py -- m f"""
import bpy, sys, json, math, numpy as np
from mathutils import Vector, Quaternion, Matrix

OUT = "/home/claude/godot_pack/assets/models/people"
def bl(p): return Vector((p[0], -p[2], p[1]))          # Y-up (glTF) -> Blender Z-up

def make_skeleton(S, J):
    """the people skeleton from a joints dict (np arrays, Y-up); returns the armature object, left in edit mode"""
    arm = bpy.data.armatures.new("skeleton"); rig = bpy.data.objects.new("skeleton", arm); S.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode="EDIT"); E = arm.edit_bones
    def bone(name, head, tail, parent=None, roll=0.0):
        b = E.new(name); b.head = bl(head); b.tail = bl(tail); b.roll = roll
        if parent: b.parent = E[parent]; b.use_connect = False
        return b
    bone("root", [0, 0, 0], [0, 0.12, 0])
    bone("hips", J["hips"], J["spine"], "root"); bone("spine", J["spine"], J["chest"], "hips"); bone("chest", J["chest"], J["neck"], "spine")
    bone("neck", J["neck"], J["head"], "chest"); bone("head", J["head"], J["head_top"] if "head_top" in J else J["head"] + [0, 0.17, 0], "neck")
    for s, L in ((1, "L"), (-1, "R")):
        sh, el, wr = J[f"shoulder_{s}"], J[f"elbow_{s}"], J[f"wrist_{s}"]; dd = (wr - el) / np.linalg.norm(wr - el)
        bone(f"clavicle.{L}", J[f"clav_{s}"], sh, "chest"); bone(f"upper_arm.{L}", sh, el, f"clavicle.{L}"); bone(f"forearm.{L}", el, wr, f"upper_arm.{L}")
        if f"fingers_{s}" in J:      # MakeHuman joints
            fj, he, th = J[f"fingers_{s}"], J[f"hand_end_{s}"], J[f"thumb_{s}"]
            bone(f"hand.{L}", wr, fj, f"forearm.{L}"); bone(f"fingers.{L}", fj, he, f"hand.{L}"); bone(f"thumb.{L}", th, th + (th - wr) * 0.9, f"hand.{L}")
        else:
            bone(f"hand.{L}", wr, wr + dd * 0.085, f"forearm.{L}"); bone(f"fingers.{L}", wr + dd * 0.085, wr + dd * 0.18, f"hand.{L}")
            bone(f"thumb.{L}", wr + dd * 0.03 + [0, 0, 0.03], wr + dd * 0.09 + [0, 0, 0.05], f"hand.{L}")
        bone(f"thigh.{L}", J[f"thigh_{s}"], J[f"knee_{s}"], "hips"); bone(f"shin.{L}", J[f"knee_{s}"], J[f"ankle_{s}"], f"thigh.{L}")
        bone(f"foot.{L}", J[f"ankle_{s}"], J[f"toe_{s}"], f"shin.{L}"); bone(f"toe.{L}", J[f"toe_{s}"], J.get(f"toe_end_{s}", J[f"toe_{s}"] + [0, 0, 0.05]), f"foot.{L}")
    return rig

def build(sx):
    bpy.ops.wm.read_factory_settings(use_empty=True); S = bpy.context.scene; S.render.fps = 30
    d = np.load(f"/home/claude/b3/{sx}_built.npz"); J = {k: np.array(v) for k, v in json.load(open(f"/home/claude/b3/{sx}_joints.json")).items()}
    V = d["v"]; F = d["f"]
    me = bpy.data.meshes.new("body"); me.from_pydata([tuple(bl(v)) for v in V], [], F.tolist()); me.update()
    for p in me.polygons: p.use_smooth = True
    body = bpy.data.objects.new("body", me); S.collection.objects.link(body)
    # paint and rest-pose uvs (per corner)
    ca = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    col = d["col"]; ca.data.foreach_set("color", np.hstack([col, np.ones((len(col), 1), np.float32)]).ravel())
    uv1 = me.uv_layers.new(name="UVMap"); uv2 = me.uv_layers.new(name="UV2")
    li = np.zeros(len(me.loops), np.int64); me.loops.foreach_get("vertex_index", li)
    import sys as _s; _s.path.insert(0, "/home/claude/scripts"); from b3_zones import zones
    U2 = d["uv2"].copy(); U2[:, 1] += 10 * zones(V, json.load(open(f"/home/claude/b3/{sx}_joints.json")))   # UV2.y = region + 10 x zone
    uv1.data.foreach_set("uv", d["uv"][li].ravel()); uv2.data.foreach_set("uv", U2[li].ravel())
    mat = bpy.data.materials.new("skin"); mat.use_nodes = True; mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.62, 0.45, 0.36, 1); me.materials.append(mat)
    # shape keys
    body.shape_key_add(name="Basis", from_mix=False)
    for k in d["keynames"]:
        sk = body.shape_key_add(name=str(k), from_mix=False); D = d["k_" + str(k)]
        co = np.array([tuple(bl(v)) for v in (V + D)], np.float32); sk.data.foreach_set("co", co.ravel()); sk.value = 0.0; sk.slider_max = 1.0
    rig = make_skeleton(S, J)
    bpy.ops.object.mode_set(mode="OBJECT")
    # eyes: sclera / iris / pupil painted in the vertex colour red channel (1, 0.5, 0)
    for s, L in ((1, "L"), (-1, "R")):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=14, radius=float(J.get(f"eye_r_{s}", 0.0124)), location=bl(J[f"eye_{s}"]))
        e = bpy.context.object; e.name = f"eye.{L}"; em = e.data; ec = em.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
        c = []
        for v in em.vertices:
            n = v.co.normalized(); f = -n.y          # Blender -Y = forward
            c += [0.0, 0, 0, 1] if f > 0.93 else ([0.5, 0.5, 0.5, 1] if f > 0.8 else [1, 1, 1, 1])
        ec.data.foreach_set("color", c)
        emat = bpy.data.materials.get("eye") or bpy.data.materials.new("eye"); emat.use_nodes = True; em.materials.append(emat)
        for p in em.polygons: p.use_smooth = True
        e.parent = rig; e.parent_type = "BONE"; e.parent_bone = "head"; e.matrix_parent_inverse = (rig.matrix_world @ rig.pose.bones["head"].matrix @ Matrix.Translation((0, rig.data.bones["head"].length, 0))).inverted()
    # weights
    for o in bpy.context.scene.objects: o.select_set(False)
    body.select_set(True); rig.select_set(True); bpy.context.view_layer.objects.active = rig
    if "weights" in d.files:          # MakeHuman's own skin weights, merged onto the game's bones
        bpy.ops.object.parent_set(type="ARMATURE_NAME")
        Wt = d["weights"]; bn = [str(b) for b in d["bones"]]
        for j, b in enumerate(bn):
            vg = body.vertex_groups.get(b) or body.vertex_groups.new(name=b)
            idx = np.nonzero(Wt[:, j] > 1e-4)[0]
            for i in idx: vg.add([int(i)], float(Wt[i, j]), "REPLACE")
    else:
        bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    animate(rig)
    for o in bpy.context.scene.objects: o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=f"{OUT}/body_{'male' if sx == 'm' else 'female'}.glb", export_format="GLB", export_vertex_color="ACTIVE", export_yup=True,
                              export_morph=True, export_animations=True, export_animation_mode="ACTIONS", export_skins=True, export_materials="EXPORT")
    print("exported", sx, flush=True)

# ---------------- animation ----------------
AX = {"x": Vector((1, 0, 0)), "y": Vector((0, 1, 0)), "z": Vector((0, 0, 1))}
def rest_q(rig, b): return rig.data.bones[b].matrix_local.to_quaternion()
def key(rig, act, frame, pose, loc=None):
    """pose: {bone: [(axis, degrees), ...]} rotations about armature axes at rest (x right, y back, z up);
    forward swing of a hanging limb = ('x', -deg); knee bend = ('x', +deg); lean forward = ('x', +deg)"""
    for b, rots in pose.items():
        qw = Quaternion()
        for ax, deg in rots: qw = Quaternion(AX[ax], math.radians(deg)) @ qw
        R = rest_q(rig, b); ql = R.inverted() @ qw @ R
        pb = rig.pose.bones[b]; pb.rotation_mode = "QUATERNION"; pb.rotation_quaternion = ql
        pb.keyframe_insert("rotation_quaternion", frame=frame, group=b)
    for b, xyz in (loc or {}).items():
        pb = rig.pose.bones[b]; R = rig.data.bones[b].matrix_local.to_3x3().inverted(); pb.location = R @ (Vector(xyz) * LOC_SCALE)
        pb.keyframe_insert("location", frame=frame, group=b)

BONES = None
LOC_SCALE = 1.0          # monsters of another size scale the hip moves of the shared animations
ARM_DOWN = 30.0         # degrees the shared clips lower the arms from the rest pose (A-pose 38 deg -> 8 deg)
def base(extra=None, arms=True):
    """relaxed standing pose (arms down from the A-pose) merged with extra rotations"""
    p = {b: [] for b in BONES}
    if arms:
        p["upper_arm.L"] = [("y", ARM_DOWN)]; p["upper_arm.R"] = [("y", -ARM_DOWN)]
        p["forearm.L"] = [("x", -8)]; p["forearm.R"] = [("x", -8)]
        p["fingers.L"] = [("x", -15)]; p["fingers.R"] = [("x", -15)]
    for b, r in (extra or {}).items(): p[b] = p.get(b, []) + r
    return p

def action(rig, name, frames, loop=True):
    act = bpy.data.actions.new(name); rig.animation_data_create(); rig.animation_data.action = act
    for b in rig.pose.bones: b.rotation_quaternion = (1, 0, 0, 0); b.location = (0, 0, 0)
    return act

def push(rig, act):
    t = rig.animation_data.nla_tracks.new(); t.name = act.name; t.strips.new(act.name, int(act.frame_range[0]), act); rig.animation_data.action = None

def animate(rig):
    global BONES; BONES = [b.name for b in rig.pose.bones]
    S = math.sin
    def cyc(name, n, f, loop=True):
        act = action(rig, name, n)
        for i in range(0, n + 1, 2 if n > 20 else 1):
            t = i / n; pose, loc = f(t)
            key(rig, act, i + 1, pose, loc)
        push(rig, act)
    # idle: breathing, a slow weight shift, the head looking around a little
    cyc("idle", 90, lambda t: (base({"chest": [("x", -1.2 * S(t * 6.283))], "spine": [("z", 1.5 * S(t * 6.283))], "head": [("z", 6 * S(t * 6.283 + 1)), ("x", 2 * S(t * 12.566))],
                                     "upper_arm.L": [("x", 2 * S(t * 6.283))], "upper_arm.R": [("x", -2 * S(t * 6.283))]}), {"hips": (0.006 * S(t * 6.283), 0, 0.004 * S(t * 12.566))}))
    def walk(t, a=26, k=38, arm=18, lean=3, bob=0.022, run=False):
        w = t * 6.283; L = S(w); R = -L
        kneeL = k * max(0, S(w + 1.2)) + 6; kneeR = k * max(0, S(w + 1.2 + math.pi)) + 6
        el = 70 if run else 12
        p = base({"thigh.L": [("x", -a * L)], "thigh.R": [("x", -a * R)], "shin.L": [("x", kneeL)], "shin.R": [("x", kneeR)],
                  "foot.L": [("x", -10 * S(w + 2.2))], "foot.R": [("x", -10 * S(w + 2.2 + math.pi))],
                  "upper_arm.L": [("x", arm * L)], "upper_arm.R": [("x", arm * R)], "forearm.L": [("x", -el - 8 * max(0, L))], "forearm.R": [("x", -el - 8 * max(0, R))],
                  "chest": [("x", lean), ("z", 4 * L)], "hips": [("z", -5 * L)], "head": [("z", -2 * L)]})
        return p, {"hips": (0, 0, -bob * abs(S(w * 1)) * 0 + bob * (abs(S(w)) - 0.5))}
    cyc("walk", 32, lambda t: walk(t))
    cyc("run", 20, lambda t: walk(t, a=42, k=80, arm=38, lean=10, bob=0.04, run=True))
    cyc("sneak", 40, lambda t: walk(t, a=20, k=50, arm=8, lean=18, bob=0.01))
    def talk(t):
        w = t * 6.283
        return base({"head": [("x", 4 * S(w * 2)), ("z", 5 * S(w))], "upper_arm.R": [("x", -25 - 10 * S(w * 2))], "forearm.R": [("x", -55 - 15 * S(w * 3))],
                     "hand.R": [("z", 20 * S(w * 2))], "chest": [("z", 3 * S(w))]}), None
    cyc("talk", 120, talk)
    def hammer(t):
        u = (t * 2) % 1; up = 1 - abs(u * 2 - 1) if u < 0.7 else 0
        return base({"upper_arm.R": [("x", -60 - 70 * up)], "forearm.R": [("x", -50 + 30 * up)], "chest": [("x", 8 - 6 * up)], "head": [("x", 12)],
                     "upper_arm.L": [("x", -35)], "forearm.L": [("x", -45)]}), None
    cyc("work_hammer", 48, hammer)
    def wave(t): return base({"upper_arm.R": [("y", 30), ("z", 0), ("x", -150)], "forearm.R": [("z", 25 * S(t * 12.566))]}), None
    cyc("wave", 40, wave)
    # one-shot moves: (frame, pose) lists
    def shot(name, keys_, loc=None):
        act = action(rig, name, keys_[-1][0])
        for fr, p in keys_: key(rig, act, fr, p, (loc or {}).get(fr))
        push(rig, act)
    B = base
    shot("attack_slash", [(1, B({"upper_arm.R": [("x", -40), ("y", -60)], "forearm.R": [("x", -60)], "chest": [("z", 25)]})),
                          (7, B({"upper_arm.R": [("x", -110), ("y", -80)], "forearm.R": [("x", -40)], "chest": [("z", 35)]})),
                          (13, B({"upper_arm.R": [("x", -50), ("y", 20)], "forearm.R": [("x", -10)], "chest": [("z", -30)]})),
                          (24, B({"upper_arm.R": [("x", -20)], "forearm.R": [("x", -20)]}))])
    shot("attack_heavy", [(1, B({"upper_arm.R": [("x", -60)], "upper_arm.L": [("x", -60)], "forearm.R": [("x", -50)], "forearm.L": [("x", -50)]})),
                          (14, B({"upper_arm.R": [("x", -170)], "upper_arm.L": [("x", -170)], "forearm.R": [("x", -30)], "forearm.L": [("x", -30)], "chest": [("x", -12)]})),
                          (22, B({"upper_arm.R": [("x", -30)], "upper_arm.L": [("x", -30)], "forearm.R": [("x", -10)], "forearm.L": [("x", -10)], "chest": [("x", 25)], "thigh.L": [("x", -30)], "shin.L": [("x", 30)]}, ), ),
                          (36, B({}))], {22: {"hips": (0, 0, -0.08)}, 1: {"hips": (0, 0, 0)}, 36: {"hips": (0, 0, 0)}})
    shot("attack_stab", [(1, B({"upper_arm.R": [("x", -30)], "forearm.R": [("x", -90)]})), (8, B({"upper_arm.R": [("x", -80)], "forearm.R": [("x", -5)], "chest": [("z", -15), ("x", 8)], "thigh.R": [("x", 25)], "shin.R": [("x", 20)]})), (20, B({}))])
    shot("shoot_bow", [(1, B({"upper_arm.L": [("x", -85), ("y", -25)], "forearm.L": [("x", -5)], "upper_arm.R": [("x", -80)], "forearm.R": [("x", -120)], "chest": [("z", 30)]})),
                       (20, B({"upper_arm.L": [("x", -85), ("y", -25)], "forearm.L": [("x", -5)], "upper_arm.R": [("x", -85), ("y", 30)], "forearm.R": [("x", -150)], "chest": [("z", 35)]})),
                       (24, B({"upper_arm.L": [("x", -85), ("y", -25)], "forearm.L": [("x", -5)], "upper_arm.R": [("x", -60), ("y", 40)], "forearm.R": [("x", -60)], "chest": [("z", 30)]})), (40, B({}))])
    shot("cast", [(1, B({})), (12, B({"upper_arm.R": [("x", -100)], "upper_arm.L": [("x", -100)], "forearm.R": [("x", -20)], "forearm.L": [("x", -20)], "head": [("x", -10)], "chest": [("x", -6)]})),
                  (18, B({"upper_arm.R": [("x", -80)], "upper_arm.L": [("x", -80)], "fingers.R": [("x", 20)], "fingers.L": [("x", 20)]})), (36, B({}))])
    shot("block", [(1, B({})), (6, B({"upper_arm.L": [("x", -70), ("y", 30)], "forearm.L": [("x", -80)], "chest": [("x", 8)], "thigh.L": [("x", -15)], "shin.L": [("x", 15)]})), (20, B({"upper_arm.L": [("x", -70), ("y", 30)], "forearm.L": [("x", -80)], "chest": [("x", 8)]}))])
    shot("hit", [(1, B({})), (4, B({"chest": [("x", -14)], "head": [("x", -12)], "upper_arm.L": [("y", 10)], "upper_arm.R": [("y", -10)]})), (14, B({}))])
    shot("death", [(1, B({})), (10, B({"chest": [("x", -20)], "head": [("x", -20)], "shin.L": [("x", 40)], "shin.R": [("x", 50)], "thigh.L": [("x", -20)]})),
                   (30, B({"root": [("x", -88)], "chest": [("x", -5)], "head": [("x", -10), ("z", 30)], "upper_arm.L": [("y", 60)], "upper_arm.R": [("y", -60)]}, arms=False)),
                   (40, B({"root": [("x", -90)], "head": [("x", -10), ("z", 35)], "upper_arm.L": [("y", 65)], "upper_arm.R": [("y", -65)]}, arms=False))],
         {1: {"root": (0, 0, 0)}, 10: {"root": (0, 0, -0.25)}, 30: {"root": (0, 0.0, 0.12)}, 40: {"root": (0, 0, 0.12)}})
    shot("jump", [(1, B({"thigh.L": [("x", -30)], "thigh.R": [("x", -30)], "shin.L": [("x", 60)], "shin.R": [("x", 60)], "chest": [("x", 20)]})),
                  (8, B({"upper_arm.L": [("x", -40)], "upper_arm.R": [("x", -40)]})), (16, B({"thigh.L": [("x", -50)], "shin.L": [("x", 70)], "thigh.R": [("x", -20)], "shin.R": [("x", 40)]})), (24, B({}))],
         {1: {"hips": (0, 0, -0.15)}, 8: {"hips": (0, 0, 0)}, 24: {"hips": (0, 0, 0)}})
    shot("sit", [(1, B({"thigh.L": [("x", -90)], "thigh.R": [("x", -90)], "shin.L": [("x", 90)], "shin.R": [("x", 90)], "upper_arm.L": [("x", -20)], "upper_arm.R": [("x", -20)],
                         "forearm.L": [("x", -50)], "forearm.R": [("x", -50)]})), (30, B({"thigh.L": [("x", -90)], "thigh.R": [("x", -90)], "shin.L": [("x", 90)], "shin.R": [("x", 90)],
                         "upper_arm.L": [("x", -20)], "upper_arm.R": [("x", -20)], "forearm.L": [("x", -50)], "forearm.R": [("x", -50)], "chest": [("x", -3)]}))],
         {1: {"hips": (0, -0.05, -0.43)}, 30: {"hips": (0, -0.05, -0.43)}})
    shot("crouch", [(1, B({"thigh.L": [("x", -70)], "thigh.R": [("x", -50)], "shin.L": [("x", 110)], "shin.R": [("x", 100)], "chest": [("x", 25)]})), (20, B({"thigh.L": [("x", -70)], "thigh.R": [("x", -50)], "shin.L": [("x", 110)], "shin.R": [("x", 100)], "chest": [("x", 25)]}))],
         {1: {"hips": (0, 0, -0.38)}, 20: {"hips": (0, 0, -0.38)}})
    # riding (mount_horse): astride, reins in both hands. Put the rider's root at the horse's "socket_rider" bone, 0.95 m lower.
    def astride(extra=None, lean=0):
        p = {"thigh.L": [("x", -62), ("y", -24)], "thigh.R": [("x", -62), ("y", 24)], "shin.L": [("x", 72)], "shin.R": [("x", 72)],
             "foot.L": [("x", -12)], "foot.R": [("x", -12)], "upper_arm.L": [("x", -38)], "upper_arm.R": [("x", -38)],
             "forearm.L": [("x", -62)], "forearm.R": [("x", -62)], "chest": [("x", lean)], "fingers.L": [("x", 40)], "fingers.R": [("x", 40)]}
        for b, r in (extra or {}).items(): p[b] = p.get(b, []) + r
        return B(p)
    cyc("rider_idle", 60, lambda t: (astride({"spine": [("x", 2 * S(t * 6.283))], "head": [("z", 8 * S(t * 6.283 + 1))]}), {"hips": (0, 0, 0.005 * S(t * 12.566))}))
    cyc("rider_gallop", 14, lambda t: (astride({"spine": [("x", 6 * S(t * 6.283))], "head": [("x", -6 * S(t * 6.283))], "upper_arm.L": [("x", -10)], "upper_arm.R": [("x", -10)]}, lean=18),
                                       {"hips": (0, 0.01 * S(t * 6.283), 0.035 * S(t * 6.283))}))
    shot("rider_jump", [(1, astride(lean=10)), (6, astride({"thigh.L": [("x", 15)], "thigh.R": [("x", 15)], "shin.L": [("x", 20)], "shin.R": [("x", 20)]}, lean=38)),
                        (14, astride({"thigh.L": [("x", 15)], "thigh.R": [("x", 15)], "shin.L": [("x", 20)], "shin.R": [("x", 20)]}, lean=35)), (22, astride(lean=8))],
         {1: {"hips": (0, 0, 0)}, 6: {"hips": (0, 0.03, 0.08)}, 14: {"hips": (0, 0.03, 0.08)}, 22: {"hips": (0, 0, 0)}})
    for side, sg in (("l", 1), ("r", -1)):
        arm = "upper_arm.L" if side == "l" else "upper_arm.R"; fore = "forearm.L" if side == "l" else "forearm.R"
        shot(f"rider_attack_{side}", [(1, astride({arm: [("x", -60), ("y", -50 * sg)], fore: [("x", -40)], "chest": [("z", 30 * sg)]})),
                                      (8, astride({arm: [("x", -120), ("y", -70 * sg)], fore: [("x", -30)], "chest": [("z", 40 * sg)]})),
                                      (14, astride({arm: [("x", -40), ("y", 40 * sg)], fore: [("x", -10)], "chest": [("z", -25 * sg)]})), (26, astride())])

if __name__ == "__main__":
    import os; os.makedirs(OUT, exist_ok=True)
    for sx in sys.argv[sys.argv.index("--") + 1:] or ["m", "f"]: build(sx)
