"""Batch 4.1 (Blender): the wisp. One mesh + one rig (template 'wisp') shared by all 19 kinds; kinds differ only in
colour, light and particles (data/wisp_kinds.json, scripts/creatures/wisp.gd + wisp.gdshader).
Vertex colour: R = part (1 core, 0.5 flame tongue, 0 smoke tail), G = position along the tongue/tail (0 root .. 1 tip),
B = a random phase per tongue (for the shader's flicker).
Run: bl/bin/python b4_wisp.py  -> godot_pack/assets/models/creatures/wisp/wisp.glb"""
import bpy, bmesh, math, os, random, numpy as np
from mathutils import Vector, Matrix, Quaternion, Euler

OUT = "/home/claude/godot_pack/assets/models/creatures/wisp"; os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True); S = bpy.context.scene; S.render.fps = 30
R = random.Random(4)
CORE = Vector((0, 0, 0.32))          # Blender Z-up; the wisp hovers with its core 0.32 m above its origin
TONGUES = 9; SEG = 4; TAILSEG = 5

def tube(path, radii, part, phase, rings=10):
    """a tapered tube along a polyline; returns (verts, faces, colours, segment index per vertex)"""
    V, F, C, SI = [], [], [], []
    n = len(path)
    for i, (p, r) in enumerate(zip(path, radii)):
        d = (path[min(i + 1, n - 1)] - path[max(i - 1, 0)]).normalized()
        a = d.orthogonal().normalized(); b = d.cross(a)
        for k in range(rings):
            t = k / rings * 2 * math.pi
            V.append(p + (a * math.cos(t) + b * math.sin(t)) * r); C.append((part, i / (n - 1), phase)); SI.append(i / (n - 1))
    for i in range(n - 1):
        for k in range(rings):
            a0 = i * rings + k; a1 = i * rings + (k + 1) % rings
            F.append((a0, a1, a1 + rings, a0 + rings))
    V.append(path[-1] + (path[-1] - path[-2]).normalized() * radii[-1]); C.append((part, 1.0, phase)); SI.append(1.0)
    tip = len(V) - 1
    for k in range(rings): F.append(((n - 1) * rings + k, (n - 1) * rings + (k + 1) % rings, tip))
    return V, F, C, SI

verts, faces, cols, groups = [], [], [], []      # groups: list of {bone: weight}
def add(V, F, C, W):
    o = len(verts); verts.extend(V); faces.extend([tuple(i + o for i in f) for f in F]); cols.extend(C); groups.extend(W)

# core: a slightly egg-shaped sphere
bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=16, radius=0.085)
V = [CORE + Vector((v.co.x, v.co.y, v.co.z * 1.12)) for v in bm.verts]; F = [tuple(v.index for v in f.verts) for f in bm.faces]; bm.free()
add(V, F, [(1.0, 0.0, 0.0)] * len(V), [{"core_pulse": 1.0}] * len(V))

# flame tongues: six curling flames rising from the core, alternately long and short
tongue_paths = []
for j in range(TONGUES):
    a = j / TONGUES * 2 * math.pi + R.uniform(-0.25, 0.25); L = R.uniform(0.2, 0.4) if j % 3 else R.uniform(0.34, 0.44)
    r0 = R.uniform(0.025, 0.045); tw = R.uniform(0.8, 1.6) * (1 if j % 2 else -1); lean = R.uniform(0.04, 0.09)
    base = CORE + Vector((math.cos(a) * 0.045, math.sin(a) * 0.045, 0.02))
    pts = []
    for i in range(SEG + 1):
        t = i / SEG; aa = a + tw * t        # each tongue twists round the core as it rises
        pts.append(base + Vector((math.cos(aa) * lean * math.sin(t * 2.4), math.sin(aa) * lean * math.sin(t * 2.4), L * t)))
    radii = [r0 * (1 - t) ** 0.9 + 0.003 for t in (i / SEG for i in range(SEG + 1))]
    ph = R.random(); tongue_paths.append(pts)
    V, F, C, SI = tube(pts, radii, 0.5, ph)
    W = []
    for s in SI:          # blend between the 4 segment bones along the tongue
        x = s * SEG; i0 = min(int(x), SEG - 1); f = x - i0
        w = {f"flame_tongue_{j + 1:02d}_{i0 + 1}": 1 - f}
        if i0 + 1 < SEG: w[f"flame_tongue_{j + 1:02d}_{i0 + 2}"] = f
        else: w[f"flame_tongue_{j + 1:02d}_{i0 + 1}"] = 1.0
        W.append(w)
    add(V, F, C, W)

# smoke tail: trails down and back from under the core
tail = [CORE + Vector((0, 0.02 * i, -0.06 - 0.04 * i)) for i in range(TAILSEG + 1)]
V, F, C, SI = tube(tail, [0.045 * (1 - i / TAILSEG) + 0.006 for i in range(TAILSEG + 1)], 0.0, 0.3)
W = []
for s in SI:
    x = s * TAILSEG; i0 = min(int(x), TAILSEG - 1); f = x - i0
    w = {f"tail_{i0 + 1:02d}": 1 - f}
    if i0 + 1 < TAILSEG: w[f"tail_{i0 + 2:02d}"] = f
    else: w[f"tail_{i0 + 1:02d}"] = 1.0
    W.append(w)
add(V, F, C, W)

me = bpy.data.meshes.new("wisp"); me.from_pydata([tuple(v) for v in verts], [], faces); me.update()
for p in me.polygons: p.use_smooth = True
ca = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT"); ca.data.foreach_set("color", np.hstack([np.array(cols), np.ones((len(cols), 1))]).astype(np.float32).ravel())
mat = bpy.data.materials.new("wisp"); mat.use_nodes = True; me.materials.append(mat)
body = bpy.data.objects.new("wisp", me); S.collection.objects.link(body)

# ---------------- rig ----------------
arm = bpy.data.armatures.new("wisp_skeleton"); rig = bpy.data.objects.new("wisp_skeleton", arm); S.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode="EDIT"); E = arm.edit_bones
def bone(n, h, t, parent=None):
    b = E.new(n); b.head = h; b.tail = t
    if parent: b.parent = E[parent]
    return b
bone("root", Vector((0, 0, 0)), Vector((0, 0, 0.12)))
bone("core", CORE + Vector((0, 0, -0.02)), CORE + Vector((0, 0, 0.06)), "root")
bone("core_pulse", CORE, CORE + Vector((0, 0, 0.05)), "core")
for j, pts in enumerate(tongue_paths):
    for i in range(SEG):
        bone(f"flame_tongue_{j + 1:02d}_{i + 1}", pts[i], pts[i + 1], "core" if i == 0 else f"flame_tongue_{j + 1:02d}_{i}")
for i in range(TAILSEG):
    bone(f"tail_{i + 1:02d}", tail[i], tail[i + 1], "core" if i == 0 else f"tail_{i:02d}")
for k in range(3):
    a = k / 3 * 2 * math.pi; p = CORE + Vector((math.cos(a) * 0.2, math.sin(a) * 0.2, 0))
    bone(f"orbit_spark_{k + 1:02d}", p, p + Vector((0, 0, 0.03)), "core")
for n, p in (("socket_light", CORE), ("socket_particles_core", CORE), ("socket_particles_trail", tail[-1])):
    bone(n, p, p + Vector((0, 0, 0.03)), "core" if n != "socket_particles_trail" else f"tail_{TAILSEG:02d}")
bpy.ops.object.mode_set(mode="OBJECT")
for n in {k for g in groups for k in g}: body.vertex_groups.new(name=n)
for i, g in enumerate(groups):
    for n, w in g.items(): body.vertex_groups[n].add([i], w, "REPLACE")
body.parent = rig; m = body.modifiers.new("Armature", "ARMATURE"); m.object = rig

# ---------------- animation ----------------
PB = rig.pose.bones
for pb in PB: pb.rotation_mode = "QUATERNION"
def q(x=0, y=0, z=0): return Euler((math.radians(x), math.radians(y), math.radians(z))).to_quaternion()
def clear():
    for pb in PB: pb.location = (0, 0, 0); pb.rotation_quaternion = (1, 0, 0, 0); pb.scale = (1, 1, 1)
def keyall(f):
    for pb in PB:
        pb.keyframe_insert("location", frame=f); pb.keyframe_insert("rotation_quaternion", frame=f); pb.keyframe_insert("scale", frame=f)
PH = [R.random() * 6.28 for _ in range(TONGUES)]
def flames(t, sway=8, curl=0, spread=0, length=1.0, back=0):
    """tongues: sway (deg), curl (bend all segments), spread (open outward), length (scale), back (swept back, deg)"""
    for j in range(TONGUES):
        for i in range(SEG):
            pb = PB[f"flame_tongue_{j + 1:02d}_{i + 1}"]
            s = math.sin(t * 2 * math.pi * 1.3 + PH[j] + i * 0.9)
            pb.rotation_quaternion = q(sway * s + back * (i == 0) + curl, (spread if i == 0 else 0) + sway * 0.6 * math.cos(t * 7 + PH[j] + i), 0)
            pb.scale = (1, length, 1)
def tailpose(t, wave=10, back=0, length=1.0):
    for i in range(TAILSEG):
        pb = PB[f"tail_{i + 1:02d}"]; pb.rotation_quaternion = q(back * (i == 0) + wave * math.sin(t * 2 * math.pi + i * 0.8), 0, wave * 0.5 * math.cos(t * 2 * math.pi + i))
        pb.scale = (1, length, 1)
def orbit(t, r=1.0, speed=1.0):
    for k in range(3):
        a = t * 2 * math.pi * speed + k / 3 * 2 * math.pi; PB[f"orbit_spark_{k + 1:02d}"].location = (math.cos(a) * 0.04 * r, 0.02 * math.sin(a * 2), math.sin(a) * 0.04 * r)
def action(name, frames, fn, loop=True, step=2):
    a = bpy.data.actions.new(name); rig.animation_data_create(); rig.animation_data.action = a
    for f in range(1, frames + 1, step):
        clear(); fn((f - 1) / (frames - 1) if not loop else (f - 1) / frames, f); keyall(f)
    if loop: clear(); fn(1.0 if not loop else 1.0, frames + 1); keyall(frames + 1)
    tr = rig.animation_data.nla_tracks.new(); tr.name = name; tr.strips.new(name, 1, a); rig.animation_data.action = None
def ease(x): return x * x * (3 - 2 * x)

def idle_hover(t, f):
    PB["root"].location = (0, 0.04 * math.sin(t * 2 * math.pi), 0)   # bone Y = up for the root (bone points up)
    PB["core_pulse"].scale = [1 + 0.05 * math.sin(t * 4 * math.pi)] * 3
    flames(t, 9); tailpose(t, 10); orbit(t)
def idle_flicker(t, f):
    n = math.sin(t * 40) * math.sin(t * 23 + 1)
    PB["root"].location = (0, 0.02 * math.sin(t * 2 * math.pi), 0); PB["core_pulse"].scale = [1 + 0.09 * n] * 3
    flames(t * 3, 14, length=1 + 0.15 * n); tailpose(t * 2, 12); orbit(t, 1.2, 2)
def drift(t, f):
    PB["core"].rotation_quaternion = q(18, 0, 0); flames(t * 1.5, 7, back=-25); tailpose(t, 8, back=-30, length=1.3); orbit(t, 0.8)
def dash(t, f):
    PB["core"].rotation_quaternion = q(40, 0, 0); PB["core_pulse"].scale = (0.85, 1.25, 0.85)
    flames(t * 3, 5, back=-60, length=1.25); tailpose(t * 3, 4, back=-70, length=1.8); orbit(t, 0.5, 3)
def blink_out(t, f):
    k = ease(t); PB["core_pulse"].scale = [max(0.001, 1 + 0.4 * math.sin(k * math.pi) - k)] * 3
    flames(t, 20, curl=-40 * k, length=max(0.001, 1 - k)); tailpose(t, 5, length=max(0.001, 1 - k)); orbit(t, 1 - k, 3)
    for pb in PB:
        if pb.name.startswith(("orbit", "socket")): pb.scale = [max(0.001, 1 - k)] * 3
def blink_in(t, f): blink_out(1 - t, f)
def spawn_ignite(t, f):
    k = t; s = max(0.001, k * (1 + 0.35 * math.sin(k * math.pi * 1.5) * (1 - k)))
    PB["core"].scale = [s] * 3; flames(t * 2, 25 * (1 - k) + 8, length=max(0.001, k * 1.2 if k < 0.8 else 1.2 - (k - 0.8)))
    tailpose(t, 6, length=max(0.001, k)); orbit(t * 2, k)
def attack_spark_spiral(t, f):
    k = math.sin(t * math.pi)
    PB["core"].rotation_quaternion = Quaternion((0, 1, 0), t * 4 * math.pi) if False else q(0, t * 720, 0)
    PB["core_pulse"].scale = [1 + 0.3 * k] * 3; flames(t * 4, 6, spread=45 * k, length=1 + 0.4 * k); tailpose(t, 15); orbit(t, 1 + 3 * k, 4)
def attack_burst(t, f):
    k = math.exp(-((t - 0.35) / 0.12) ** 2); pre = math.exp(-((t - 0.2) / 0.08) ** 2)
    PB["core_pulse"].scale = [1 - 0.25 * pre + 0.8 * k] * 3; PB["root"].location = (0, -0.03 * pre, 0)
    flames(t * 2, 6, spread=70 * k, curl=-20 * pre, length=1 + 0.8 * k); tailpose(t, 10, length=1 - 0.4 * k); orbit(t, 1 + 2.5 * k, 2)
def hit_light(t, f):
    k = math.exp(-t * 6); PB["root"].location = (0.03 * k * math.sin(t * 60), 0, -0.04 * k); PB["core_pulse"].scale = [1 - 0.2 * k] * 3
    flames(t, 9 + 25 * k); tailpose(t, 10)
def hit_heavy(t, f):
    k = math.exp(-t * 4); PB["root"].location = (0, 0.02 * k, -0.15 * math.sin(min(t * 3, 1) * math.pi / 2) * (1 - t))
    PB["core"].rotation_quaternion = q(-35 * k, 0, 0); PB["core_pulse"].scale = [1 - 0.4 * k] * 3
    flames(t * 2, 9 + 40 * k, back=35 * k, length=1 - 0.4 * k); tailpose(t, 25 * k + 8)
def stagger(t, f):
    PB["core"].rotation_quaternion = q(20 * math.sin(t * 6 * math.pi) * (1 - t), 0, 15 * math.cos(t * 5 * math.pi) * (1 - t))
    PB["root"].location = (0, -0.05 * math.sin(t * math.pi), 0); PB["core_pulse"].scale = [1 - 0.15 * math.sin(t * math.pi)] * 3
    flames(t * 2, 22 * (1 - t) + 8, curl=-15 * math.sin(t * math.pi)); tailpose(t * 2, 18)
def death_fade(t, f):
    k = ease(t); PB["root"].location = (0, -0.25 * k, 0); PB["core_pulse"].scale = [max(0.001, 1 + 0.3 * math.sin(min(t * 4, 1) * math.pi) - k)] * 3
    flames(t * 2, 25 * k + 8, curl=-60 * k, length=max(0.001, 1 - k)); tailpose(t, 20 * k, length=max(0.001, 1 - 0.8 * k)); orbit(t, 1 + 2 * k, 1)
    for k2 in range(3): PB[f"orbit_spark_{k2 + 1:02d}"].scale = [max(0.001, 1 - k)] * 3

for nm, n, fn, loop in [("idle_hover", 60, idle_hover, True), ("idle_flicker", 30, idle_flicker, True), ("drift", 40, drift, True), ("dash", 20, dash, True),
                        ("blink_out", 12, blink_out, False), ("blink_in", 12, blink_in, False), ("spawn_ignite", 30, spawn_ignite, False),
                        ("attack_spark_spiral", 36, attack_spark_spiral, False), ("attack_burst", 30, attack_burst, False), ("hit_light", 12, hit_light, False),
                        ("hit_heavy", 24, hit_heavy, False), ("stagger", 36, stagger, False), ("death_fade", 48, death_fade, False)]:
    action(nm, n, fn, loop)
clear()
for o in S.objects: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=f"{OUT}/wisp.glb", export_format="GLB", export_vertex_color="ACTIVE", export_yup=True, export_skins=True,
                          export_animations=True, export_animation_mode="NLA_TRACKS", export_materials="EXPORT")
print("wisp", len(verts), "verts", len(faces), "faces", len(PB), "bones")
