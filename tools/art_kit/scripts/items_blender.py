"""Bespoke item models, modelled in Blender: rune guns, held kinds without parts, wands, gems, rings, trinkets, movement
gear, tools, misc and mythic items, plus the held kinds that have a part recipe (assembled into one model).
Mesh helpers come from wp_blender.py (lofts, lathes, tubes, bevelled boxes, Blender modifiers).
Material names say what Godot should put on each surface (scripts/items/item_materials.gd):
  tex__<set path with / as __>   a texture set, e.g. tex__items__ash_wood
  gem__RRGGBB                    the shared gem look in that colour
  glow__RRGGBB                   plain emissive colour
  rune                           the rune glow shader (element / rune colour)
Run: bl/bin/python items_blender.py -- [model path suffix filter ...]"""
import bpy, sys, os, json, math
import numpy as np
sys.argv = [a for a in sys.argv]
sys.path.insert(0, "/home/claude/scripts")
import wp_blender as WB
from wp_blender import lathe, tube, box, ball, spike, torus, loft, blade, plate_rows, plate_cols, tip, bl, TAU
PK = "/home/claude/godot_pack"; TEX = f"{PK}/assets/textures"
C = json.load(open(f"{PK}/data/items_catalog.json"))["items"]
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []

# ------------------------------------------------------------------ materials
FLAT = {"items/forged_iron": ((0.16, 0.165, 0.17), 0.95, 0.45), "items/blackened_steel": ((0.05, 0.05, 0.055), 0.95, 0.45), "items/ash_wood": ((0.3, 0.2, 0.11), 0, 0.6),
        "people/leather": ((0.2, 0.12, 0.07), 0, 0.6), "people/bone": ((0.7, 0.64, 0.5), 0, 0.55), "world/gold": ((0.85, 0.62, 0.2), 1, 0.3), "world/bronze": ((0.6, 0.38, 0.18), 1, 0.4),
        "world/rusted_iron": ((0.3, 0.16, 0.08), 0.6, 0.7), "items/obsidian": ((0.02, 0.015, 0.02), 0, 0.08), "people/linen": ((0.6, 0.56, 0.48), 0, 0.85),
        "items/waxed_cord": ((0.4, 0.34, 0.26), 0, 0.5), "items/wire_steel": ((0.5, 0.5, 0.52), 1, 0.3), "items/antler": ((0.5, 0.42, 0.3), 0, 0.5), "items/sinew": ((0.45, 0.33, 0.16), 0, 0.7),
        "world/iron": ((0.3, 0.3, 0.32), 0.9, 0.5), "items/runed_steel": ((0.06, 0.07, 0.1), 1, 0.35), "people/chainmail": ((0.4, 0.4, 0.42), 1, 0.4), "people/scales": ((0.3, 0.35, 0.25), 0.2, 0.5),
        "world/black_marble": ((0.03, 0.03, 0.035), 0, 0.2), "people/wool": ((0.5, 0.45, 0.4), 0, 0.95), "people/fur": ((0.35, 0.28, 0.2), 0, 0.9)}
def hexl(h): h = h.lstrip("#"); return tuple((int(h[i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4))
def M(name):
    """make (once) and return a material name: a texture set path, '#rrggbb' for a gem, '*#rrggbb' for glow, 'rune'"""
    if name.startswith("#"): nm = "gem__" + name[1:].lower()
    elif name.startswith("*#"): nm = "glow__" + name[2:].lower()
    elif name == "rune": nm = "rune"
    else: nm = "tex__" + name.replace("/", "__")
    if nm in bpy.data.materials: return nm
    m = bpy.data.materials.new(nm); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]
    if nm.startswith("gem__"):
        c = hexl(name); b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = 0.03
        b.inputs["Transmission Weight"].default_value = 0.6; b.inputs["IOR"].default_value = 1.7; b.inputs["Emission Color"].default_value = (*c, 1); b.inputs["Emission Strength"].default_value = 0.4
    elif nm.startswith("glow__") or nm == "rune":
        c = hexl(name[1:]) if nm != "rune" else (0.5, 0.75, 1.0); b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Emission Color"].default_value = (*c, 1); b.inputs["Emission Strength"].default_value = 3.0
    else:
        col, met, rough = FLAT.get(name, ((0.4, 0.4, 0.4), 0.5, 0.5)); b.inputs["Base Color"].default_value = (*col, 1); b.inputs["Metallic"].default_value = met; b.inputs["Roughness"].default_value = rough
    return nm

IRON, BST, WOOD, LEA, BONE, GOLD, BRZ, RUST, OBS, LIN, CORD, WIRE, ANT, SIN = ("items/forged_iron", "items/blackened_steel", "items/ash_wood", "people/leather", "people/bone",
    "world/gold", "world/bronze", "world/rusted_iron", "items/obsidian", "people/linen", "items/waxed_cord", "items/wire_steel", "items/antler", "items/sinew")
def m(n): return M(n)

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True); WB.PARTS.clear()
    for s in ("primary", "secondary", "accent"):
        x = bpy.data.materials.new(s); x.use_nodes = True
    M("rune")
SOCK = {}
def sock(name, pos): SOCK[name] = pos

def export(path, low=None, low_tris=300):
    objs = [o for o, s in WB.PARTS if o.name in bpy.data.objects]
    for o in objs:
        bpy.context.view_layer.objects.active = o
        for mm in list(o.modifiers): bpy.ops.object.modifier_apply(modifier=mm.name)
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]; bpy.ops.object.join(); ob = bpy.context.object; ob.name = os.path.basename(path)[:-4]
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.remove_doubles(threshold=0.00003)
    bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode="OBJECT")
    tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    if tris > 6000:
        d = ob.modifiers.new("dec", "DECIMATE"); d.ratio = 6000 / tris; bpy.ops.object.modifier_apply(modifier="dec")
    try: bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40), keep_sharp_edges=True)
    except Exception: pass
    for mi, ms in enumerate(ob.data.materials):     # gems are faceted: flat
        if ms and ms.name.startswith("gem__"):
            for p in ob.data.polygons:
                if p.material_index == mi: p.use_smooth = False
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.002, scale_to_bounds=False); bpy.ops.object.mode_set(mode="OBJECT")
    me = ob.data; uv = me.uv_layers.active.data; a3 = sum(p.area for p in me.polygons); a2 = 0.0
    for p in me.polygons:
        pts = [uv[li].uv for li in p.loop_indices]
        a2 += 0.5 * abs(sum(pts[i].x * pts[(i + 1) % len(pts)].y - pts[(i + 1) % len(pts)].x * pts[i].y for i in range(len(pts))))
    s = math.sqrt(a3 / max(a2, 1e-12))
    for l in uv: l.uv = (l.uv.x * s, l.uv.y * s)
    for nm, pos in SOCK.items():
        e = bpy.data.objects.new(nm, None); e.empty_display_size = 0.01; e.location = tuple(bl(np.array(pos, float))); bpy.context.scene.collection.objects.link(e)
    full = f"{PK}/{path}"; os.makedirs(os.path.dirname(full), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=full, export_format="GLB", export_materials="EXPORT", export_yup=True)
    n = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    if low:
        for _ in range(4):
            t = sum(len(p.vertices) - 2 for p in ob.data.polygons)
            if t <= low_tris * 1.05: break
            d = ob.modifiers.new("dec", "DECIMATE"); d.ratio = max(0.03, low_tris / t * 0.97); bpy.ops.object.modifier_apply(modifier="dec")
        for p in ob.data.polygons: p.use_smooth = False
        bpy.ops.export_scene.gltf(filepath=f"{PK}/{low}", export_format="GLB", export_materials="EXPORT", export_yup=True)
    return n

# ------------------------------------------------------------------ rune guns (barrel along +Y, grip toward -X, origin = main hand)
def rune_rings(y0, y1, n, r0, r1, core_r):
    lathe([(0.0, y0), (core_r, y0), (core_r, y1), (0.0, y1)], 14, m(BST))
    for i in range(n):
        u = i / max(1, n - 1); y = y0 + (y1 - y0) * (i + 0.5) / n; r = r0 + (r1 - r0) * u; h = (y1 - y0) / n * 0.32
        lathe([(core_r * 0.9, y - h), (r, y - h * 0.6), (r * 1.02, y), (r, y + h * 0.6), (core_r * 0.9, y + h)], 16, m(IRON))
        lathe([(core_r * 0.95, y + h * 1.05), (r * 0.94, y + h * 1.05), (r * 0.94, y + h * 1.25), (core_r * 0.95, y + h * 1.25)], 16, "rune")
def focus_cage(c, r, n_bars=6):
    ball(c, r * 0.62, 12, m("#7fd8ff"), squash=(0.8, 1.2, 0.8))
    for i in range(n_bars):
        a = i * TAU / n_bars; ts = np.linspace(0, 1, 10)
        tube(np.stack([c[0] + r * np.sin(np.pi * ts) * np.cos(a), c[1] - r + 2 * r * ts, c[2] + r * np.sin(np.pi * ts) * np.sin(a)], 1), r * 0.08, 5, m(IRON))
def grip_curve(top, slot, length=0.11, rake=0.35, w=0.016):
    ts = np.linspace(0, 1, 12); path = np.stack([top[0] - length * ts, top[1] - rake * length * ts - 0.01 * np.sin(np.pi * ts), np.zeros_like(ts)], 1)
    rings = []
    for i, p in enumerate(path):
        a = np.linspace(0, TAU, 12, endpoint=False); rr = w * (1 + 0.15 * math.sin(math.pi * ts[i]))
        rings.append(np.stack([p[0] + rr * 0.6 * np.cos(a) * 0.9, p[1] + rr * np.cos(a) * 0.2, rr * 0.75 * np.sin(a)], 1))
    loft(rings, slot=slot)
def stock(y_end, slot, drop=0.06, L=0.3):
    rings = []
    for t in np.linspace(0, 1, 14):
        y = -0.02 - L * t; xo = -0.02 - drop * t; h = 0.022 + 0.035 * t; w = 0.016 + 0.006 * t
        a = np.linspace(0, TAU, 12, endpoint=False); rings.append(np.stack([xo + h * np.cos(a), np.full(12, y), w * np.sin(a)], 1))
    loft(rings, slot=slot)
def g_pistol():
    box((0.0, 0.04, 0), (0.022, 0.07, 0.014), m(IRON), 0.004)                                   # frame
    rune_rings(0.06, 0.2, 4, 0.019, 0.017, 0.011)
    lathe([(0.009, 0.2), (0.017, 0.2), (0.019, 0.215), (0.009, 0.215)], 14, m(IRON))
    focus_cage((0.0, -0.035, 0.0), 0.02)
    box((0.026, 0.0, 0), (0.006, 0.02, 0.008), "rune", 0.001)                                 # thumb rune-plate
    grip_curve((-0.015, -0.005, 0), m(WOOD)); torus((-0.03, 0.03, 0), 0.016, 0.0025, "z", 16, 5, m(IRON))
    sock("socket_hand", (0, 0, 0)); sock("socket_tip", (0, 0.215, 0)); sock("socket_focus", (0, -0.035, 0))
def g_blaster():
    rune_rings(0.02, 0.26, 5, 0.04, 0.026, 0.02)
    lathe([(0.0, 0.26), (0.034, 0.26), (0.042, 0.3), (0.036, 0.3), (0.02, 0.27), (0.0, 0.27)], 16, m(IRON))
    for i in range(5): box((0.0, 0.29, -0.024 + i * 0.012), (0.036, 0.008, 0.002), m(BST), 0)       # slotted muzzle
    box((-0.01, -0.02, 0), (0.03, 0.06, 0.02), m(IRON), 0.005)
    focus_cage((0.0, -0.08, 0.0), 0.028)
    grip_curve((-0.03, -0.02, 0), m(WOOD), 0.12)
    tube(np.array([[-0.03, 0.14, 0], [-0.06, 0.13, 0], [-0.09, 0.12, 0]]), 0.014, 8, m(LEA))         # forward grip
    for k in range(4): box((0.04, 0.05 + k * 0.04, 0), (0.004, 0.012, 0.01), "rune", 0.001)       # glow vents
    sock("socket_hand", (0, 0, 0)); sock("socket_offhand", (-0.09, 0.12, 0)); sock("socket_tip", (0, 0.3, 0)); sock("socket_focus", (0, -0.08, 0))
def g_rifle():
    rune_rings(0.05, 0.75, 11, 0.017, 0.016, 0.011)
    lathe([(0.009, 0.75), (0.018, 0.75), (0.022, 0.78), (0.009, 0.78)], 14, m(IRON))
    box((-0.012, 0.05, 0), (0.016, 0.12, 0.016), m(WOOD), 0.005)                                # fore-end
    focus_cage((0.0, -0.05, 0.0), 0.024)
    stock(-0.3, m(WOOD)); grip_curve((-0.02, -0.04, 0), m(WOOD), 0.08, 0.2)
    lathe([(0.0, 0.0), (0.012, 0.0), (0.012, 0.09), (0.0, 0.09)], 12, m("#7fd8ff"), c=(0.035, 0.12, 0))   # lens sight
    sock("socket_hand", (0, 0, 0)); sock("socket_offhand", (-0.02, 0.22, 0)); sock("socket_tip", (0, 0.78, 0)); sock("socket_focus", (0, -0.05, 0))
def g_shotgun():
    for z in (-0.014, 0.014):
        lathe([(0.0, 0.03), (0.013, 0.03), (0.013, 0.42), (0.0, 0.42)], 14, m(BST), c=(0, 0, z))
        for i in range(6):
            y = 0.06 + i * 0.06; lathe([(0.0, y), (0.0155, y), (0.0155, y + 0.012), (0.0, y + 0.012)], 14, "rune" if i % 2 else m(IRON), c=(0, 0, z))
    box((0.0, 0.25, 0), (0.016, 0.006, 0.03), m(IRON), 0.002)                                   # iron strap
    plate_rows(np.linspace(0.42, 0.5, 10), lambda y: -0.02, lambda y: 0.02, lambda y: 0.05 + (y - 0.42) * 0.6, sharp=(), slot=m(IRON))   # spade muzzle
    focus_cage((0.0, -0.03, 0.0), 0.026)
    grip_curve((-0.025, -0.02, 0), m(BONE), 0.12); stock(-0.25, m(WOOD), 0.05, 0.22)
    sock("socket_hand", (0, 0, 0)); sock("socket_offhand", (-0.02, 0.2, 0)); sock("socket_tip", (0, 0.5, 0)); sock("socket_focus", (0, -0.03, 0))
def g_cannon():
    rune_rings(0.0, 0.7, 7, 0.07, 0.065, 0.055)
    for y in (0.05, 0.35, 0.68): torus((0, y, 0), 0.07, 0.008, "y", 24, 6, m(IRON))
    lathe([(0.04, 0.7), (0.07, 0.7), (0.085, 0.76), (0.06, 0.76)], 20, m(IRON))
    focus_cage((0.0, -0.1, 0.0), 0.07, 8)
    box((-0.08, 0.25, 0), (0.012, 0.18, 0.02), m(WOOD), 0.004); box((-0.06, 0.0, 0), (0.04, 0.03, 0.025), m(BONE), 0.006)   # brace
    grip_curve((-0.07, 0.15, 0), m(WOOD), 0.1)
    sock("socket_hand", (-0.07, 0.15, 0)); sock("socket_offhand", (-0.09, 0.4, 0)); sock("socket_tip", (0, 0.76, 0)); sock("socket_focus", (0, -0.1, 0))

# ------------------------------------------------------------------ held kinds without parts (+Y = tip, origin = hand)
def haft(y0, y1, r=0.016, slot=None): lathe([(0.0, y0), (r * 1.1, y0), (r, y0 + 0.02), (r * 0.95, y1), (0.0, y1)], 12, slot or m(WOOD))
def h_sickle():
    haft(-0.07, 0.08); WB.ferrule(0.08, 0.018, 0.012, m(IRON))
    o = blade(0.36, lambda t: (0.006 + 0.022 * (1 - t) ** 0.6 * tip(t, 0.08), 0.004), lambda t: 0.005 * (1 - 0.6 * t), kind="single", slot=m(IRON))
    me = o.data; V = np.array([v.co[:] for v in me.vertices]); g = np.stack([V[:, 0], V[:, 2], -V[:, 1]], 1)
    R = 0.13; th_ = g[:, 1] / R; cx, cy = R, 0.09
    P = np.stack([cx - (R - g[:, 0]) * np.cos(th_), cy + (R - g[:, 0]) * np.sin(th_), g[:, 2]], 1)
    for v, p in zip(me.vertices, bl(P)): v.co = p
    me.update()
def h_flail():
    haft(-0.12, 0.25); WB.ferrule(0.25, 0.019, 0.02, m(IRON)); torus((0, 0.27, 0), 0.008, 0.0025, "x", 12, 5, m(IRON))
    pts = [(0.0, 0.28 + 0.0, 0.0)]
    for i in range(7): pts.append((0.012 * (i + 1), 0.28 + 0.018 * (i + 1) - 0.0015 * i * i, 0.0))
    for i, p in enumerate(pts[1:]): torus(p, 0.007, 0.002, "x" if i % 2 else "y", 12, 4, m(IRON))
    c = np.array([0.1, 0.36, 0.0]); ball(c, 0.04, 16, m(IRON))
    for d in [(1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1), (0.7, 0.7, 0), (-0.7, 0.7, 0), (0.7, -0.7, 0), (0, 0.7, 0.7), (0, 0.7, -0.7), (0.7, 0, 0.7)]:
        d = np.array(d) / np.linalg.norm(d); spike(c + d * 0.035, c + d * 0.065, 0.011, 4, m(IRON))
def h_trident():
    haft(-0.6, 1.0, 0.015); WB.ferrule(-0.59, 0.017, 0.02, m(IRON))
    lathe([(0.0, 0.98), (0.02, 0.98), (0.022, 1.02), (0.0, 1.03)], 14, m(IRON)); box((0, 1.03, 0), (0.08, 0.01, 0.01), m(IRON), 0.003)
    for x in (-0.07, 0.0, 0.07):
        L = 0.3 if x == 0 else 0.24
        blade(L, lambda t: (0.008 * tip(t, 0.25, 1), 0.008 * tip(t, 0.25, 1)), lambda t: 0.009 * (1 - 0.4 * t), kind="diamond", y0=1.04, slot=m(IRON), bend=(lambda t, x=x: x * (1 - 0.2 * t)))
        for s in (1, -1): spike((x + 0.005 * s, 1.04 + L * 0.72, 0), (x + 0.02 * s, 1.04 + L * 0.62, 0), 0.004, 4, m(IRON))
def h_crozier():
    haft(-0.6, 0.95, 0.015); WB.ferrule(-0.59, 0.017, 0.02, m(BRZ))
    lathe([(0.0, 0.93), (0.022, 0.93), (0.026, 0.98), (0.02, 1.02), (0.0, 1.03)], 14, m(BRZ))
    a = np.linspace(0, 1.7 * TAU, 40); r = 0.09 * (1 - a / (2.4 * TAU))
    path = np.stack([r * np.sin(a) * 1.0, 1.02 + 0.06 + r * (1 - np.cos(a)) * 0.0 + 0.12 * np.clip(a / 2.0, 0, 1) - r * np.cos(a) + r[0], np.zeros_like(a)], 1)
    tube(path, np.linspace(0.013, 0.005, 40), 10, m(BRZ))
    ball(path[-1], 0.012, 10, m("#fff3b0"))
def h_xbow():
    box((0, -0.05, 0), (0.018, 0.33, 0.016), m(WOOD), 0.005)                                     # stock
    torus((0.0, 0.28, 0), 0.03, 0.005, "z", 16, 6, m(IRON))                                    # stirrup
    for s in (1, -1):
        ts = np.linspace(0, 1, 14); path = np.stack([s * (0.02 + 0.3 * ts), 0.24 - 0.06 * ts ** 2, np.zeros_like(ts)], 1)
        tube(path, np.linspace(0.012, 0.006, 14), 8, m(IRON))
    tube(np.array([[-0.32, 0.18, 0], [0, 0.02, 0], [0.32, 0.18, 0]]), 0.0012, 5, m(CORD))
    box((-0.03, -0.02, 0), (0.012, 0.01, 0.004), m(IRON), 0.001); grip_curve((-0.02, -0.08, 0), m(WOOD), 0.08, 0.3)
    box((0.02, 0.02, 0), (0.004, 0.2, 0.003), m(IRON), 0.0)                                    # bolt groove rail
    sock("socket_hand", (0, 0, 0)); sock("socket_tip", (0, 0.3, 0)); sock("socket_nock", (0.02, 0.02, 0))
def h_orb():
    lathe([(0.0, -0.08), (0.016, -0.08), (0.015, 0.03), (0.03, 0.05), (0.0, 0.05)], 14, m(BRZ))
    for i in range(4):
        a = i * TAU / 4; ts = np.linspace(0, 1, 12)
        tube(np.stack([0.06 * np.sin(np.pi * ts * 0.8) * np.cos(a), 0.05 + 0.14 * ts, 0.06 * np.sin(np.pi * ts * 0.8) * np.sin(a)], 1), 0.004, 5, m(BRZ))
    ball((0, 0.12, 0), 0.055, 20, m("#9ec8ff")); ball((0, 0.12, 0), 0.025, 12, "rune")
    sock("socket_tip", (0, 0.12, 0))
def flat_ring(r_in, r_out, th, slot, seg=48, z0=0.0):
    rings = []
    for r, z in ((r_in, th * 0.5), (r_in + (r_out - r_in) * 0.5, th * 0.5), (r_out, 0.0), (r_in + (r_out - r_in) * 0.5, -th * 0.5), (r_in, -th * 0.5)):
        a = np.linspace(0, TAU, seg, endpoint=False); rings.append(np.stack([r * np.cos(a), r * np.sin(a), np.full(seg, z + z0)], 1))
    R = np.array(rings); nr, mm = R.shape[:2]; F = []
    for i in range(nr):
        for j in range(mm): a = i * mm + j; b = i * mm + (j + 1) % mm; a2 = ((i + 1) % nr) * mm + j; b2 = ((i + 1) % nr) * mm + (j + 1) % mm; F.append([a, b, b2, a2])
    return WB.mk(R.reshape(-1, 3), F, slot)
def h_chakram():
    flat_ring(0.1, 0.15, 0.008, m(IRON))
    for i in range(8): a = i * TAU / 8; spike((0.145 * math.cos(a), 0.145 * math.sin(a), 0), (0.17 * math.cos(a + 0.12), 0.17 * math.sin(a + 0.12), 0), 0.01, 3, m(IRON))
    a = np.linspace(-0.6, 0.6, 20); tube(np.stack([-0.105 * np.cos(a) * 0 - 0.1 * np.cos(a), 0.1 * np.sin(a), np.zeros_like(a)], 1), 0.009, 8, m(LEA))
def h_whip():
    haft(-0.12, 0.08, 0.017, m(LEA)); WB.ferrule(0.08, 0.019, 0.012, m(IRON)); ball((0, -0.13, 0), 0.02, 10, m(IRON))
    t = np.linspace(0, 1, 60); path = np.stack([0.25 * np.sin(t * 3.5) * t, 0.09 + 0.6 * t - 0.3 * t ** 2, 0.08 * np.sin(t * 6) * t], 1)
    tube(path, np.linspace(0.008, 0.0015, 60), 6, m(LEA))
def h_nunchaku():
    lathe([(0.0, -0.16), (0.016, -0.16), (0.017, 0.0), (0.015, 0.14), (0.0, 0.14)], 10, m(WOOD), scale_xz=(1, 1))
    for i in range(4): torus((0.0, 0.15 + i * 0.012, 0), 0.006, 0.0018, "x" if i % 2 else "y", 10, 4, m(IRON))
    o = lathe([(0.0, 0.0), (0.016, 0.0), (0.017, 0.15), (0.015, 0.3), (0.0, 0.3)], 10, m(WOOD), c=(0.0, 0.2, 0.0))
    me = o.data; V = np.array([v.co[:] for v in me.vertices]); g = np.stack([V[:, 0], V[:, 2], -V[:, 1]], 1)
    c, s_ = math.cos(-0.9), math.sin(-0.9); g = g - [0, 0.2, 0]; g = np.stack([g[:, 0] * c - g[:, 1] * s_, g[:, 0] * s_ + g[:, 1] * c, g[:, 2]], 1) + [0, 0.2, 0]
    for v, p in zip(me.vertices, bl(g)): v.co = p
    me.update()
def h_claw():
    box((0, 0.0, 0), (0.05, 0.014, 0.016), m(IRON), 0.004); box((0, -0.03, 0), (0.045, 0.012, 0.012), m(LEA), 0.004)
    for x in (-0.03, 0.0, 0.03):
        blade(0.24, lambda t: (0.007 * tip(t, 0.3, 1), 0.007 * tip(t, 0.3, 1)), lambda t: 0.006 * (1 - 0.5 * t), kind="diamond", y0=0.012, slot=m(IRON), bend=(lambda t, x=x: x - 0.05 * t ** 2))
def h_prism():
    haft(-0.3, 0.42, 0.016); WB.ferrule(0.42, 0.019, 0.02, m(GOLD))
    rings = []
    for y, r in ((0.43, 0.02), (0.5, 0.06), (0.62, 0.07), (0.7, 0.0)):
        a = np.linspace(0, TAU, 6, endpoint=False); rings.append(np.stack([r * np.cos(a) * 1.6, np.full(6, y), r * np.sin(a) * 0.5], 1))
    loft(rings, slot=m("#c8a0ff"), smooth=False)
def h_boomer():
    for s in (1, -1):
        plate_rows(np.linspace(0, 0.3, 30), lambda y: -0.025 + 0.01 * (y / 0.3), lambda y: 0.025 - 0.005 * (y / 0.3), lambda y: 0.012 * (1 - 0.5 * y / 0.3), sharp=("r", "l"), slot=m(WOOD))
        o = WB.PARTS[-1][0]; me = o.data; V = np.array([v.co[:] for v in me.vertices]); g = np.stack([V[:, 0], V[:, 2], -V[:, 1]], 1)
        a = s * 0.75; c, s_ = math.cos(a), math.sin(a); g = np.stack([g[:, 0] * c - g[:, 1] * s_, g[:, 0] * s_ + g[:, 1] * c, g[:, 2]], 1)
        for v, p in zip(me.vertices, bl(g)): v.co = p
        me.update()
    box((0, 0.0, 0), (0.03, 0.03, 0.008), m(LEA), 0.004)
def h_crystal():
    lathe([(0.0, -0.12), (0.018, -0.12), (0.018, 0.04), (0.0, 0.04)], 12, m(LEA))
    for i, (x, h, r) in enumerate(((0.0, 0.32, 0.04), (0.03, 0.18, 0.022), (-0.028, 0.2, 0.025))):
        rings = []
        for y, rr in ((0.03, r * 0.6), (0.06, r), (0.03 + h, r * 0.9), (0.06 + h, 0.0)):
            a = np.linspace(0, TAU, 6, endpoint=False) + i; rings.append(np.stack([x + rr * np.cos(a) + (y - 0.03) * x * 0.6, np.full(6, y), rr * np.sin(a)], 1))
        loft(rings, slot=m("#b8e8ff"), smooth=False)
def h_wand(): wand_body("plain")   # the Simple Wand: turned wood (it read as a steel pipe)

# ------------------------------------------------------------------ wands (8 woods), forged wand
WANDS = {"willow": ("#cbb894", WOOD, 1, "bark"), "yew": ("#7a3a22", WOOD, 2, "twist"), "ironwood": ("#2e2a26", WOOD, 2, "bands"), "moonwood": ("#d8dde6", BONE, 3, "crescent"),
         "starwood": ("#1c2448", WOOD, 3, "stars"), "dreamwood": ("#5a2a7a", WOOD, 4, "spiral"), "godwood": ("#f2e6c0", BONE, 5, "gold"), "worldtree": ("#4a3a22", WOOD, 5, "roots"), "forged": ("#555555", IRON, 1, "forged"), "plain": ("#8a6a44", WOOD, 1, "plain")}
def wand_body(kind):
    col, setn, slots, feat = WANDS[kind]
    L = 0.36; ts = np.linspace(0, 1, 30)
    tw = 0.004 if feat in ("twist", "roots") else 0.0
    path = np.stack([tw * np.sin(ts * 9), -0.1 + L * ts, tw * np.cos(ts * 7)], 1)
    r = 0.012 * (1 - 0.6 * ts) + 0.003
    if feat == "bark": r = r + 0.002 * (ts < 0.25)
    tube(path, r, 10, m(setn))
    if feat == "bands":
        for y in (0.0, 0.1, 0.18): WB.ferrule(y, 0.0118 - 0.004 * (y + 0.1) / L, 0.01, m(IRON))
    if feat == "gold":
        for y in (-0.05, 0.12): WB.ferrule(y, 0.0125 - 0.004 * (y + 0.1) / L, 0.012, m(GOLD))
    if feat == "spiral": tube(np.stack([0.011 * (1 - 0.5 * ts) * np.cos(ts * 18), -0.1 + L * ts, 0.011 * (1 - 0.5 * ts) * np.sin(ts * 18)], 1), 0.002, 5, m("*#c080ff"))
    if feat == "stars":
        for i in range(14): a = i * 2.4; y = -0.08 + 0.022 * i; rr = 0.012 * (1 - 0.6 * (y + 0.1) / L) + 0.003; ball((rr * math.cos(a), y, rr * math.sin(a)), 0.0022, 6, m("*#cfe0ff"))
    if feat == "crescent":
        a = np.linspace(-1.2, 1.2, 16); tube(np.stack([0.03 * np.sin(a), L - 0.1 + 0.03 * np.cos(a), np.zeros_like(a)], 1), 0.003, 6, m("world/iron"))
    if feat == "roots":
        for i in range(5): a = i * TAU / 5; tt = np.linspace(0, 1, 10); tube(np.stack([(0.012 + 0.02 * tt) * np.cos(a + tt), -0.1 - 0.04 * tt, (0.012 + 0.02 * tt) * np.sin(a + tt)], 1), np.linspace(0.005, 0.0015, 10), 5, m(WOOD))
        for i in range(4): a = i * TAU / 4; ball((0.012 * math.cos(a), L - 0.1, 0.012 * math.sin(a)), 0.009, 8, m("#3f8a3a"), squash=(1.4, 0.4, 0.7))
    lathe([(0.0, -0.1), (0.014, -0.1), (0.016, -0.115), (0.0, -0.12)], 10, m(BRZ if feat != "forged" else IRON))
    for k in range(slots):                                                              # claw settings spiral down from the tip
        y = L - 0.1 - 0.012 - k * 0.05; a = k * 2.2; rr = 0.012 * (1 - 0.6 * (y + 0.1) / L) + 0.003
        c = np.array([(rr + 0.006) * math.cos(a), y, (rr + 0.006) * math.sin(a)])
        for j in range(4): b = j * TAU / 4; tube(np.array([c * [0.6, 1, 0.6] + [0, -0.004, 0], c + [0.006 * math.cos(b), 0.004, 0.006 * math.sin(b)]]), 0.0012, 4, m(GOLD if feat == "gold" else BRZ))
        sock(f"socket_gem_{k + 1}", tuple(c))
    sock("socket_tip", (0, L - 0.1, 0))

# ------------------------------------------------------------------ gems (12 cuts), centred, table toward +Z
def gem_cut(outline, crown=0.35, pav=0.75, table=0.55, col="#ff3a3a", r=0.012, cab=False):
    """outline(theta) -> radius factor. Crown up to the table at +Z, pavilion down to the culet at -Z."""
    a = np.linspace(0, TAU, 17)[:-1] + TAU / 32; ro = np.array([outline(t) for t in a]) * r
    girdle = np.stack([ro * np.cos(a), ro * np.sin(a), np.zeros_like(a)], 1)
    if cab:
        rings = [girdle * [1, 1, 0] + [0, 0, -0.002]] + [girdle * [s, s, 0] + [0, 0, r * 0.9 * math.sin(math.acos(s))] for s in (1.0, 0.9, 0.7, 0.45, 0.2, 0.02)]
        return loft(rings, slot=m(col), smooth=True)
    rings = [np.stack([ro * table * np.cos(a), ro * table * np.sin(a), np.full_like(a, r * crown)], 1), girdle + [0, 0, r * 0.04], girdle - [0, 0, r * 0.04],
             np.stack([ro * 0.02 * np.cos(a), ro * 0.02 * np.sin(a), np.full_like(a, -r * pav)], 1)]
    return loft(rings, slot=m(col), smooth=False)
GEMS = {"brilliant": lambda t: 1.0, "emerald": lambda t: min(1 / max(abs(math.cos(t)), 1e-3) * 0.85, 1 / max(abs(math.sin(t)), 1e-3) * 0.6, 1.25),
        "cushion": lambda t: 1 / (abs(math.cos(t)) ** 4 + abs(math.sin(t)) ** 4) ** 0.25 * 0.9, "pear": lambda t: 0.75 + 0.35 * math.cos(t) - 0.1 * math.cos(2 * t),
        "oval": lambda t: 1 / math.sqrt((math.cos(t) / 1.25) ** 2 + (math.sin(t) / 0.85) ** 2), "trillion": lambda t: 0.7 / max(0.3, math.cos((t % (TAU / 3)) - TAU / 6)) ** 0.9,
        "marquise": lambda t: 1.3 * abs(math.cos(t)) ** 0.6 * 0.9 + 0.35 * abs(math.sin(t)), "rose": lambda t: 1.0, "cabochon": lambda t: 1 / math.sqrt((math.cos(t) / 1.15) ** 2 + (math.sin(t) / 0.9) ** 2),
        "heart": lambda t: 0.6 + 0.35 * abs(math.sin(t)) ** 0.8 - 0.25 * math.cos(t) * (1 if math.sin(t) > 0 else 0) + 0.1, "baguette": lambda t: min(1 / max(abs(math.cos(t)), 1e-3) * 1.15, 1 / max(abs(math.sin(t)), 1e-3) * 0.45, 1.4),
        "hexagonal": lambda t: 0.9 / max(0.5, math.cos((t % (TAU / 6)) - TAU / 12))}
def make_gem(cut, col):
    if cut == "rose": gem_cut(GEMS[cut], crown=0.7, pav=0.05, table=0.05, col=col)
    elif cut == "cabochon": gem_cut(GEMS[cut], col=col, cab=True)
    else: gem_cut(GEMS[cut], col=col, table=0.45 if cut in ("emerald", "baguette") else 0.55)

# ------------------------------------------------------------------ rings (axis along Y = the finger, stone toward +Z)
def band(r=0.0095, w=0.004, t=0.0018, slot=None, seg=32):
    a = np.linspace(0, TAU, seg, endpoint=False); rings = []
    for (dr, dy) in ((0, -w), (t, -w * 0.8), (t * 1.1, 0), (t, w * 0.8), (0, w)):
        rings.append(np.stack([(r + dr) * np.cos(a), np.full(seg, dy), (r + dr) * np.sin(a)], 1))
    R = np.array(rings); nr, mm = R.shape[:2]; F = []
    for i in range(nr):
        for j in range(mm): a_ = i * mm + j; b = i * mm + (j + 1) % mm; a2 = ((i + 1) % nr) * mm + j; b2 = ((i + 1) % nr) * mm + (j + 1) % mm; F.append([a, b, b2, a2] if False else [a_, b, b2, a2])
    return WB.mk(R.reshape(-1, 3), F, slot or m(IRON))
def set_stone(col, cut="cabochon", size=0.005, slot=GOLD, prongs=4, z=0.0115):
    lathe([(0.0, -0.002), (size * 1.1, -0.002), (size * 1.2, 0.002), (0.0, 0.002)], 16, m(slot), c=(0, 0, 0))
    o = WB.PARTS[-1][0]; me = o.data
    for v in me.vertices: v.co = (v.co.x, v.co.z, v.co.y)          # lay the bezel flat on +Z (game)
    for v in me.vertices: v.co.y -= z
    me.update()
    g = gem_cut(GEMS.get(cut, GEMS["cabochon"]), col=col, r=size, cab=(cut == "cabochon"))
    me = g.data
    for v in me.vertices: v.co.y -= z + 0.002
    me.update()
def RING(kind):
    if kind == "ironband": band(slot=m(IRON), w=0.0045)
    elif kind == "signet":
        band(slot=m(GOLD)); box((0, 0, 0.0118), (0.006, 0.006, 0.0018), m(GOLD), 0.0015)
        box((0, 0, 0.0136), (0.0035, 0.0035, 0.0004), m(BST), 0.0004)
    elif kind == "bloodstone": band(slot=m(BRZ)); set_stone("#8a0a14", "cabochon", 0.0055, BRZ)
    elif kind == "frostbite": band(slot=m("world/iron")); set_stone("#7fd8ff", "marquise", 0.006, "world/iron")
    elif kind == "cinderring": band(slot=m(BST)); set_stone("#ff6a2a", "brilliant", 0.005, BST)
    elif kind == "viperring":
        a = np.linspace(0, TAU * 1.15, 50); tube(np.stack([0.0105 * np.cos(a), 0.003 * np.sin(a * 2) + (a - TAU / 2) * 0.0012, 0.0105 * np.sin(a)], 1), np.linspace(0.0012, 0.0024, 50), 6, m("people/scales"))
        ball((0.0105 * math.cos(TAU * 1.15), 0.004, 0.0105 * math.sin(TAU * 1.15)), 0.0035, 8, m("people/scales"), squash=(1, 0.6, 1.5))
    elif kind == "thunderring": band(slot=m(BRZ)); set_stone("#ffe14d", "trillion", 0.0055, BRZ)
    elif kind == "hastering": band(slot=m("world/iron"), w=0.003); [spike((0.01 * s, 0, 0.004), (0.016 * s, 0.003, -0.002), 0.002, 3, m("world/iron")) for s in (1, -1)]
    elif kind == "vigorring": band(slot=m(GOLD)); set_stone("#3ad06a", "oval", 0.0055, GOLD)
    elif kind == "nightshade": band(slot=m(BST)); set_stone("#6a2a9a", "pear", 0.0055, BST)
    elif kind == "wardring": band(slot=m("world/iron"), w=0.006); [ball((0.0118 * math.cos(a), 0, 0.0118 * math.sin(a)), 0.0012, 6, "rune") for a in np.linspace(0, TAU, 9)[:-1]]
    elif kind == "knuckle":
        for x in (-0.024, 0.0, 0.024): torus((x, 0, 0), 0.0105, 0.0022, "x", 20, 6, m(IRON))
        box((0, 0, 0.014), (0.04, 0.005, 0.004), m(IRON), 0.002)
        for x in (-0.024, 0.0, 0.024): spike((x, 0, 0.017), (x, 0, 0.026), 0.003, 4, m(IRON))
    elif kind == "runering": band(slot=m(BST), w=0.005); [box((0.0115 * math.cos(a), 0, 0.0115 * math.sin(a)), (0.0012, 0.003, 0.0012), "rune", 0) for a in np.linspace(0, TAU, 13)[:-1]]

# ------------------------------------------------------------------ trinkets
def cord_loop(c, r=0.03, slot=None): torus(c, r, 0.0012, "z", 24, 4, slot or m(CORD))
def TRINKET(k):
    if k == "ring": band(slot=m(GOLD)); set_stone("#ff6a2a", "cabochon", 0.005, GOLD)
    elif k == "amulet":
        a = np.linspace(-1.2, 1.2 + TAU * 0, 30); tube(np.stack([0.05 * np.sin(a), 0.07 * np.cos(a), np.zeros_like(a)], 1), 0.0015, 5, m(GOLD))
        lathe([(0.0, -0.003), (0.02, -0.003), (0.022, 0.0), (0.02, 0.003), (0.0, 0.003)], 24, m(GOLD)); o = WB.PARTS[-1][0]
        for v in o.data.vertices: v.co = (v.co.x, v.co.z, v.co.y - 0.0)
        gem_cut(GEMS["oval"], col="#3a7aff", r=0.011)
    elif k == "charm": cord_loop((0, 0.03, 0), 0.008); tube(np.array([[0, 0.02, 0], [0, 0.0, 0], [0.003, -0.02, 0]]), [0.004, 0.006, 0.003], 8, m(BONE)); ball((0, 0.0, 0), 0.009, 10, m("#d04040"))
    elif k == "cloak":
        rows = np.linspace(0, 1, 14); rings = []
        for t in rows:
            w = 0.05 + 0.09 * t; xs = np.linspace(-w, w, 15); z = 0.01 * np.sin(xs * 60 + t * 3) - 0.02 * t
            rings.append(np.vstack([np.stack([xs, np.full(15, 0.08 - 0.2 * t), z + 0.002], 1), np.stack([xs[::-1], np.full(15, 0.08 - 0.2 * t), z[::-1] - 0.002], 1)]))
        loft(rings, slot=m("people/wool")); ball((0, 0.085, 0.004), 0.008, 10, m(BRZ), squash=(1, 1, 0.4))
    elif k == "gloves":
        for s in (1, -1):
            lathe([(0.0, -0.06), (0.028, -0.06), (0.03, -0.02), (0.026, 0.02), (0.0, 0.03)], 12, m(LEA), c=(s * 0.04, 0, 0), scale_xz=(1, 0.5))
            for f in range(4): tube(np.array([[s * 0.04 - 0.018 + f * 0.012, 0.025, 0], [s * 0.04 - 0.02 + f * 0.013, 0.06 - 0.005 * abs(f - 1.5), 0.004]]), 0.0055, 6, m(LEA))
            tube(np.array([[s * 0.04 + s * 0.026, -0.005, 0], [s * 0.04 + s * 0.045, 0.02, 0.004]]), 0.006, 6, m(LEA))
    elif k == "belt":
        a = np.linspace(0.3, TAU - 0.3, 40); tube(np.stack([0.06 * np.cos(a), np.zeros_like(a), 0.05 * np.sin(a)], 1), 0.004, 6, m(LEA))
        box((0.062, 0, 0), (0.004, 0.013, 0.016), m(BRZ), 0.002)
    elif k == "circlet":
        torus((0, 0, 0), 0.075, 0.003, "y", 40, 6, m(GOLD)); spike((0, 0.0, 0.075), (0, 0.025, 0.077), 0.006, 4, m(GOLD)); ball((0, 0.008, 0.079), 0.005, 10, m("#ff3a3a"))
    elif k == "lantern":
        lathe([(0.0, 0.0), (0.03, 0.0), (0.032, 0.008), (0.0, 0.01)], 8, m(IRON)); lathe([(0.0, 0.08), (0.032, 0.08), (0.022, 0.1), (0.0, 0.11)], 8, m(IRON))
        for i in range(4): a = i * TAU / 4 + TAU / 8; box((0.03 * math.cos(a), 0.045, 0.03 * math.sin(a)), (0.003, 0.036, 0.003), m(IRON), 0.001)
        ball((0, 0.045, 0), 0.016, 10, m("*#ffb050")); torus((0, 0.12, 0), 0.012, 0.0025, "z", 14, 5, m(IRON))
    elif k == "totem":
        box((0, 0.02, 0), (0.015, 0.035, 0.012), m(WOOD), 0.004); ball((0, 0.035, 0.012), 0.004, 6, m("*#ff6a2a")); ball((0, 0.06, 0), 0.016, 10, m(WOOD)); spike((0, 0.07, 0), (0.02, 0.09, 0), 0.004, 4, m(BONE)); spike((0, 0.07, 0), (-0.02, 0.09, 0), 0.004, 4, m(BONE))
    elif k == "fang": cord_loop((0, 0.01, 0), 0.006); tube(np.array([[0, 0.0, 0], [0.004, -0.025, 0], [0.012, -0.05, 0]]), [0.008, 0.006, 0.0006], 8, m(BONE))
    elif k == "orb": lathe([(0.0, -0.02), (0.025, -0.02), (0.02, 0.0), (0.0, 0.0)], 12, m(BRZ)); ball((0, 0.025, 0), 0.03, 18, m("#7a5aff")); ball((0, 0.025, 0), 0.014, 10, "rune")
    elif k == "feather":
        o = blade(0.12, lambda t: (0.014 * math.sin(math.pi * min(1, t * 1.05)) + 0.001,) * 2, lambda t: 0.0015, n=30, k=9, slot=m("*#ff7a2a"))
        tube(np.array([[0, -0.01, 0], [0, 0.12, 0.001]]), 0.0012, 5, m(BONE))
    elif k == "shard":
        rings = [np.stack([r * np.cos(np.linspace(0, TAU, 5, endpoint=False) + 0.3), np.full(5, y), r * 0.6 * np.sin(np.linspace(0, TAU, 5, endpoint=False) + 0.3)], 1) for y, r in ((0.0, 0.0), (0.02, 0.016), (0.07, 0.012), (0.1, 0.0))]
        loft(rings, slot=m("#9fd8c8"), smooth=False)
    elif k == "sigil":
        lathe([(0.0, -0.003), (0.03, -0.003), (0.032, 0.0), (0.03, 0.003), (0.0, 0.003)], 6, m(BRZ)); o = WB.PARTS[-1][0]
        for v in o.data.vertices: v.co = (v.co.x, v.co.z, v.co.y)
        box((0, 0, 0.0035), (0.004, 0.02, 0.001), m("*#ff6a2a"), 0); box((0, 0.006, 0.0035), (0.014, 0.003, 0.001), m("*#ff6a2a"), 0)
    elif k == "rime":
        for i, (x, h) in enumerate(((0, 0.09), (0.018, 0.05), (-0.016, 0.06))):
            rings = [np.stack([x + r * np.cos(np.linspace(0, TAU, 6, endpoint=False) + i), np.full(6, y), r * np.sin(np.linspace(0, TAU, 6, endpoint=False) + i)], 1) for y, r in ((0.0, 0.006), (0.01, 0.012), (h - 0.015, 0.01), (h, 0.0))]
            loft(rings, slot=m("#bfe8ff"), smooth=False)
    elif k == "vial":
        lathe([(0.0, 0.0), (0.016, 0.0), (0.02, 0.02), (0.016, 0.055), (0.007, 0.065), (0.007, 0.075), (0.0, 0.075)], 16, m("#6add5a"))
        lathe([(0.0, 0.072), (0.009, 0.072), (0.009, 0.088), (0.0, 0.088)], 10, m(WOOD))
    elif k == "coil":
        lathe([(0.0, -0.005), (0.016, -0.005), (0.016, 0.0), (0.0, 0.0)], 12, m(BRZ)); lathe([(0.0, 0.07), (0.016, 0.07), (0.016, 0.075), (0.0, 0.075)], 12, m(BRZ))
        t = np.linspace(0, 1, 120); tube(np.stack([0.012 * np.cos(t * 9 * TAU), 0.07 * t, 0.012 * np.sin(t * 9 * TAU)], 1), 0.0018, 5, m(BRZ)); tube(np.array([[0, 0, 0], [0, 0.07, 0]]), 0.004, 6, m("*#ffe14d"))
    elif k == "doll":
        ball((0, 0.06, 0), 0.016, 10, m(LIN)); lathe([(0.0, 0.0), (0.016, 0.0), (0.014, 0.04), (0.0, 0.05)], 10, m(LIN))
        for s in (1, -1): tube(np.array([[0.01 * s, 0.035, 0], [0.03 * s, 0.025, 0]]), 0.005, 6, m(LIN)); tube(np.array([[0.006 * s, 0.002, 0], [0.01 * s, -0.025, 0]]), 0.005, 6, m(LIN))
        tube(np.array([[0.0, 0.05, 0.02], [0.0, 0.03, -0.02]]), 0.0012, 4, m(IRON)); box((0, 0.062, 0.015), (0.008, 0.001, 0.001), m(CORD), 0)
    elif k == "clover":
        for i in range(4):
            a = i * TAU / 4 + TAU / 8; c = np.array([0.013 * math.cos(a), 0.013 * math.sin(a), 0])
            ball(c + [0.004 * math.cos(a + 0.6), 0.004 * math.sin(a + 0.6), 0], 0.009, 10, m("#3aa84a"), squash=(1, 1, 0.25)); ball(c + [0.004 * math.cos(a - 0.6), 0.004 * math.sin(a - 0.6), 0], 0.009, 10, m("#3aa84a"), squash=(1, 1, 0.25))
        tube(np.array([[0, 0, 0], [0.004, -0.02, 0], [0.002, -0.04, 0]]), 0.0012, 4, m("#2a7a30"))
    elif k == "coin":
        lathe([(0.0, -0.0015), (0.016, -0.0015), (0.017, 0.0), (0.016, 0.0015), (0.0, 0.0015)], 32, m(GOLD)); o = WB.PARTS[-1][0]
        for v in o.data.vertices: v.co = (v.co.x, v.co.z, v.co.y)
        lathe([(0.0, 0.0), (0.008, 0.0), (0.0, 0.001)], 6, m(GOLD), c=(0, 0, 0)); o = WB.PARTS[-1][0]
        for v in o.data.vertices: v.co = (v.co.x, v.co.z - 0.0016, v.co.y)
    elif k == "hourglass":
        for y in (0.0, 0.1): lathe([(0.0, y - 0.004), (0.035, y - 0.004), (0.035, y + 0.004), (0.0, y + 0.004)], 6, m(WOOD))
        for i in range(3): a = i * TAU / 3; tube(np.array([[0.028 * math.cos(a), 0.0, 0.028 * math.sin(a)], [0.028 * math.cos(a), 0.1, 0.028 * math.sin(a)]]), 0.003, 6, m(WOOD))
        lathe([(0.0, 0.004), (0.02, 0.004), (0.02, 0.02), (0.003, 0.05), (0.02, 0.08), (0.02, 0.096), (0.0, 0.096)], 16, m("#e8e4d8")); lathe([(0.0, 0.004), (0.017, 0.004), (0.014, 0.022), (0.0, 0.03)], 12, m("#c8a050"))
    elif k == "lens":
        torus((0, 0, 0), 0.025, 0.003, "z", 32, 6, m(BRZ)); ball((0, 0, 0), 0.024, 20, m("#d8f0ff"), squash=(1, 1, 0.18)); tube(np.array([[0.0, -0.028, 0], [0.0, -0.075, 0]]), 0.005, 8, m(WOOD))
    elif k == "whet": box((0, 0, 0), (0.016, 0.05, 0.009), m("world/black_marble"), 0.004); box((0, 0.0, 0), (0.017, 0.012, 0.0095), m(LEA), 0.001)
    elif k == "mirror":
        lathe([(0.0, -0.002), (0.028, -0.002), (0.03, 0.0), (0.028, 0.003), (0.0, 0.003)], 32, m(BRZ)); o = WB.PARTS[-1][0]
        for v in o.data.vertices: v.co = (v.co.x, v.co.z, v.co.y)
        lathe([(0.0, 0.0), (0.025, 0.0), (0.0, 0.0002)], 32, m("#d0e0f0")); o = WB.PARTS[-1][0]
        for v in o.data.vertices: v.co = (v.co.x, v.co.z - 0.0032, v.co.y)
        torus((0, 0.034, 0), 0.006, 0.0015, "z", 12, 5, m(BRZ))

# ------------------------------------------------------------------ movement gear
def boot(spikes=False, sandal=False, wader=False, slot=LEA):
    a = np.linspace(0, TAU, 24, endpoint=False)
    sole = np.stack([0.042 * np.cos(a) * np.where(np.sin(a) > 0, 1.0, 0.85), np.zeros_like(a), 0.03 + 0.12 * np.sin(a)], 1)
    loft([sole, sole * [1.02, 1, 1.0] + [0, 0.014, 0.0]], slot=m(BST if spikes else slot))
    if not sandal:
        h = 0.32 if wader else 0.16
        lathe([(0.0, 0.012), (0.045, 0.012), (0.044, 0.05), (0.04, h), (0.0, h)], 16, m(slot), c=(0, 0, -0.04), scale_xz=(1, 1.1))
        ball((0, 0.045, 0.06), 0.045, 14, m(slot), squash=(1.0, 0.75, 1.7))
    else:
        for z in (-0.02, 0.06): torus((0, 0.03, z), 0.042, 0.004, "x", 18, 5, m(LEA))
    if spikes:
        for i in range(6): spike((0.03 * (1 if i % 2 else -1), 0.0, -0.05 + i * 0.03), (0.03 * (1 if i % 2 else -1), -0.02, -0.05 + i * 0.03), 0.006, 4, m(IRON))
def glove(claws=False, pads=False, slot=LEA):
    lathe([(0.0, -0.08), (0.04, -0.08), (0.042, -0.02), (0.038, 0.02), (0.0, 0.03)], 14, m(slot), scale_xz=(1, 0.45))
    for f in range(4):
        x = -0.024 + f * 0.016; L = 0.07 - 0.008 * abs(f - 1.5)
        tube(np.array([[x, 0.025, 0], [x, 0.025 + L, 0.006]]), 0.0072, 8, m(slot))
        if claws: spike((x, 0.025 + L, 0.006), (x, 0.025 + L + 0.03, -0.004), 0.005, 4, m(IRON))
        if pads: ball((x, 0.025 + L, 0.009), 0.008, 8, m("#6ab04a"), squash=(1, 0.6, 0.5))
    tube(np.array([[0.035, -0.01, 0], [0.06, 0.03, 0.006]]), 0.0078, 8, m(slot))
def hook(kind):
    lathe([(0.0, -0.08), (0.02, -0.08), (0.02, 0.06), (0.0, 0.06)], 14, m(WOOD if kind != "quick" else BRZ))
    if kind == "quick":
        lathe([(0.0, -0.02), (0.045, -0.02), (0.045, 0.02), (0.0, 0.02)], 24, m(BRZ), c=(0.035, 0, 0)); o = WB.PARTS[-1][0]
    t = np.linspace(0, 1, 40); tube(np.stack([0.02 + 0.05 * np.sin(t * 6), 0.06 + 0.25 * t, 0.03 * np.cos(t * 6)], 1), 0.0025, 5, m(CORD))
    c = np.array([0.02 + 0.05 * math.sin(6), 0.31, 0.03 * math.cos(6)])
    lathe([(0.0, 0.0), (0.006, 0.0), (0.006, 0.05), (0.0, 0.055)], 8, m(IRON), c=tuple(c))
    for a in (0, TAU / 3, 2 * TAU / 3):
        ts = np.linspace(0, 1, 10); tube(np.stack([c[0] + 0.03 * np.sin(ts * 2.2) * math.cos(a), c[1] + 0.05 - 0.02 * ts + 0.03 * ts, c[2] + 0.03 * np.sin(ts * 2.2) * math.sin(a)], 1), np.linspace(0.005, 0.0015, 10), 6, m(IRON))
def glider(kind):
    ribs = 5 if kind != "feather" else 0
    rows = np.linspace(0, 1, 14); rings = []
    for t in rows:
        span = 0.5 * (1 - 0.35 * t); xs = np.linspace(-span, span, 21); y = 0.25 - 0.35 * t; z = 0.04 * np.cos(xs / span * 1.4) - 0.02 * t
        rings.append(np.vstack([np.stack([xs, np.full(21, y), z + 0.002], 1), np.stack([xs[::-1], np.full(21, y), z[::-1] - 0.002], 1)]))
    col = {"cloth": LIN, "hawk": "#6a4a2a", "storm": "#3a4a6a", "feather": "#e8e2d4"}[kind]
    loft(rings, slot=m(col) if col.startswith("#") else m(col))
    for i in range(ribs):
        x = -0.4 + i * 0.2; tube(np.array([[0, 0.25, 0.05], [x, 0.25 - 0.3 * abs(x) * 0 - 0.1, 0.04]]), 0.003, 5, m(WOOD))
    if kind == "storm": tube(np.array([[0, 0.25, 0.05], [0, -0.1, 0.03]]), 0.004, 6, m("*#ffe14d"))
def GEAR(k):
    if k == "g_hemp": glove(slot=LIN)
    elif k == "g_claw": glove(claws=True)
    elif k == "g_gecko": glove(pads=True, slot="people/scales")
    elif k == "b_spike": boot(spikes=True)
    elif k == "b_sand": boot(sandal=True)
    elif k == "b_wall": boot(slot=LEA); [box((0, -0.002, -0.08 + i * 0.04), (0.04, 0.004, 0.006), m("#2a2a2a"), 0.002) for i in range(5)]
    elif k == "b_marsh": boot(wader=True, slot="#3a4a2e")
    elif k.startswith("h_"): hook(k[2:])
    elif k.startswith("gl_"): glider(k[3:])
    elif k == "s_reed": tube(np.array([[0, -0.05, 0], [0, 0.2, 0], [0.03, 0.26, 0]]), 0.009, 10, m("#8a9a4a")); torus((0, -0.05, 0.0), 0.02, 0.004, "y", 16, 5, m(LEA))
    elif k == "s_fins":
        for s in (1, -1): plate_rows(np.linspace(0, 0.22, 20), lambda y, s=s: s * 0.06 - 0.03 - 0.03 * y / 0.22, lambda y, s=s: s * 0.06 + 0.03 + 0.03 * y / 0.22, lambda y: 0.006, sharp=(), slot=m("#5a7a4a"))
    elif k == "s_bell":
        lathe([(0.0, 0.0), (0.12, 0.0), (0.13, 0.08), (0.11, 0.2), (0.06, 0.25), (0.0, 0.26)], 24, m(BRZ))
        for z in (0.12,):
            ball((0, 0.12, 0.12), 0.05, 14, m("#b0d0e0"), squash=(1, 1, 0.3)); torus((0, 0.12, 0.122), 0.052, 0.006, "x", 24, 6, m(BRZ))
        for i in range(8): a = i * TAU / 8; ball((0.13 * math.cos(a), 0.02, 0.13 * math.sin(a)), 0.006, 6, m(BRZ))
    elif k == "c_lung": cord_loop((0, 0.035, 0), 0.008); lathe([(0.0, -0.03), (0.018, -0.02), (0.02, 0.01), (0.012, 0.028), (0.0, 0.03)], 16, m("#9ed8e8"))
    elif k == "c_feather":
        for i in range(2): o = blade(0.1, lambda t: (0.012 * math.sin(math.pi * min(1, t * 1.05)) + 0.001,) * 2, lambda t: 0.0015, n=26, k=9, slot=m("#d8e8ff"), bend=(lambda t, i=i: (i - 0.5) * 0.04 * t))
        cord_loop((0, -0.005, 0), 0.006)
    elif k == "c_light":
        rows = np.linspace(0, 1, 10); rings = []
        for t in rows:
            xs = np.linspace(-0.08, 0.08, 15); z = 0.006 * np.sin(xs * 50 + t * 4)
            rings.append(np.vstack([np.stack([xs, np.full(15, 0.1 - 0.2 * t), z + 0.0015], 1), np.stack([xs[::-1], np.full(15, 0.1 - 0.2 * t), z[::-1] - 0.0015], 1)]))
        loft(rings, slot=m("#e8e0ff")); [tube(np.array([[-0.08, y, 0.003], [0.08, y, 0.003]]), 0.0012, 4, m("*#fff3b0")) for y in (-0.05, 0.0, 0.05)]

# ------------------------------------------------------------------ tools and misc
def TOOL(k):
    haft(-0.3, 0.45, 0.017)
    if k == "pick":
        lathe([(0.0, 0.42), (0.024, 0.42), (0.024, 0.48), (0.0, 0.48)], 12, m(IRON))
        for s in (1, -1):
            ts = np.linspace(0, 1, 16); tube(np.stack([s * 0.25 * ts, 0.45 - 0.07 * ts ** 2, np.zeros_like(ts)], 1), np.linspace(0.016, 0.003, 16), 6, m(IRON))
    elif k == "sickle": h_sickle_tool()
    elif k == "shovel":
        WB.ferrule(0.45, 0.02, 0.04, m(IRON))
        plate_rows(np.linspace(0.46, 0.74, 24), lambda y: -0.11 + 0.04 * ((y - 0.46) / 0.28) ** 3, lambda y: 0.11 - 0.04 * ((y - 0.46) / 0.28) ** 3, lambda y: 0.006, sharp=(), slot=m(IRON))
        o = WB.PARTS[-1][0]
        for v in o.data.vertices: x = v.co.x; v.co.y += -0.25 * x * x      # dish the blade
        lathe([(0.0, -0.3), (0.02, -0.3), (0.02, -0.33), (0.0, -0.33)], 10, m(WOOD)); box((0, -0.38, 0), (0.06, 0.012, 0.012), m(WOOD), 0.004)
def h_sickle_tool():
    o = blade(0.32, lambda t: (0.006 + 0.02 * (1 - t) ** 0.6 * tip(t, 0.08), 0.004), lambda t: 0.004 * (1 - 0.6 * t), kind="single", slot=m(IRON))
    me = o.data; V = np.array([v.co[:] for v in me.vertices]); g = np.stack([V[:, 0], V[:, 2], -V[:, 1]], 1)
    R = 0.12; th_ = g[:, 1] / R; P = np.stack([R - (R - g[:, 0]) * np.cos(th_), 0.45 + (R - g[:, 0]) * np.sin(th_), g[:, 2]], 1)
    for v, p in zip(me.vertices, bl(P)): v.co = p
    me.update()
def MISC(k):
    if k == "coins":
        rng = np.random.default_rng(3)
        for i in range(9):
            c = (rng.uniform(-0.004, 0.004), 0.0032 * i, rng.uniform(-0.004, 0.004)) if i < 6 else (0.028 * math.cos(i * 2.1), 0.0, 0.028 * math.sin(i * 2.1))
            lathe([(0.0, -0.0015), (0.012, -0.0015), (0.0125, 0.0), (0.012, 0.0015), (0.0, 0.0015)], 24, m(GOLD), c=c)
    elif k == "potions":
        for x, col in ((-0.04, "#d02a2a"), (0.0, "#2a6ad0"), (0.04, "#3ac04a")):
            lathe([(0.0, 0.0), (0.02, 0.0), (0.026, 0.02), (0.02, 0.05), (0.008, 0.06), (0.008, 0.075), (0.0, 0.075)], 16, m(col), c=(x, 0, 0)); lathe([(0.0, 0.072), (0.01, 0.072), (0.01, 0.086), (0.0, 0.086)], 10, m(WOOD), c=(x, 0, 0))
    elif k == "keys":
        torus((0, 0.0, 0), 0.025, 0.003, "z", 24, 6, m(IRON))
        for i, a in enumerate((-0.5, 0.2, 0.9)):
            d = np.array([math.sin(a), -math.cos(a), 0]); p0 = d * 0.025
            torus(tuple(p0 + d * 0.012), 0.01, 0.0025, "z", 16, 5, m(BRZ if i % 2 else IRON)); tube(np.array([p0 + d * 0.022, p0 + d * 0.07]), 0.0028, 6, m(BRZ if i % 2 else IRON))
            box(tuple(p0 + d * 0.065 + [0.006 * math.cos(a), 0.006 * math.sin(a), 0]), (0.006, 0.004, 0.002), m(BRZ if i % 2 else IRON), 0.0005)
    elif k == "books":
        for i, (h, col) in enumerate(((0.035, "#5a1a14"), (0.03, "#1a2a4a"), (0.04, "#2a3a1a"))):
            box((0, h / 2 + 0.042 * i * 0, 0), (0.08, h / 2, 0.11), m(col), 0.004); o = WB.PARTS[-1][0]
            for v in o.data.vertices: v.co.z += 0.045 * i
            box((0.0, h / 2, 0.003), (0.076, h / 2 - 0.003, 0.108), m("#e8dcc0"), 0.0); o = WB.PARTS[-1][0]
            for v in o.data.vertices: v.co.z += 0.045 * i; v.co.x += 0.006
    elif k == "quest":
        box((0, 0.02, 0), (0.05, 0.02, 0.035), m(WOOD), 0.004); box((0, 0.045, 0), (0.052, 0.006, 0.037), m(WOOD), 0.004)
        box((0, 0.03, 0.036), (0.008, 0.01, 0.002), m(BRZ), 0.001)
        lathe([(0.0, 0.0), (0.012, 0.0), (0.012, 0.08), (0.0, 0.08)], 12, m("#e0d4b0"), c=(0.08, 0.012, 0)); o = WB.PARTS[-1][0]
        for v in o.data.vertices: v.co = (v.co.x, v.co.z, v.co.y)
    elif k == "trophies":
        lathe([(0.0, 0.0), (0.04, 0.0), (0.04, 0.012), (0.012, 0.02), (0.01, 0.06), (0.03, 0.07), (0.04, 0.11), (0.037, 0.115), (0.0, 0.07)], 24, m(GOLD))
        for s in (1, -1): a = np.linspace(-1.3, 1.3, 14); tube(np.stack([s * (0.04 + 0.02 * np.cos(a)), 0.09 + 0.02 * np.sin(a), np.zeros_like(a)], 1), 0.003, 5, m(GOLD))
    elif k == "lamp_yusoshi":
        lathe([(0.0, 0.0), (0.03, 0.0), (0.035, 0.01), (0.03, 0.03), (0.0, 0.035)], 20, m(GOLD), scale_xz=(1.6, 1.0))
        tube(np.array([[0.045, 0.02, 0], [0.07, 0.03, 0], [0.09, 0.05, 0]]), [0.008, 0.005, 0.003], 8, m(GOLD)); ball((0.092, 0.055, 0), 0.005, 8, m("*#ffd060"))
        a = np.linspace(-1.4, 1.4, 14); tube(np.stack([-0.05 - 0.02 * np.cos(a), 0.02 + 0.02 * np.sin(a), np.zeros_like(a)], 1), 0.003, 5, m(GOLD))
        lathe([(0.0, 0.03), (0.012, 0.035), (0.0, 0.05)], 12, m(GOLD))

# ------------------------------------------------------------------ mythic items
def MYTHIC(k):
    if k == "blink": torus((0, 0, 0), 0.03, 0.007, "z", 32, 8, m("#2a1040")); ball((0, 0, 0), 0.01, 12, m("*#40f0ff"))
    elif k == "prism":
        glove(slot="people/fur"); [ball((-0.024 + f * 0.016, 0.1, 0.012), 0.008, 8, m(c), squash=(1, 0.7, 0.6)) for f, c in enumerate(("#ff4040", "#ffd040", "#40d060", "#4080ff"))]
    elif k == "sky": boot(slot="#d8e4f0"); [blade(0.08, lambda t: (0.01 * math.sin(math.pi * t) + 0.001,) * 2, lambda t: 0.0015, n=20, k=7, slot=m("*#e0f0ff"), y0=0.06) for _ in range(1)]
    elif k == "rift": wand_body("dreamwood"); ball((0, 0.27, 0), 0.016, 12, m("*#b07cff"))
    elif k == "hook": hook("long")
    elif k == "meteor":
        glove(slot=IRON); ball((0, 0.02, 0.03), 0.03, 14, m("#5a2a1a"), squash=(1.1, 0.8, 0.6))
        for i in range(6): a = i * 1.1; ball((0.02 * math.cos(a), 0.02 + 0.015 * math.sin(a), 0.045), 0.006, 6, m("*#ff6a2a"))
    elif k == "storm":
        haft(-0.6, 0.95, 0.016); lathe([(0.0, 0.95), (0.022, 0.95), (0.03, 1.0), (0.0, 1.02)], 14, m(BRZ))
        a = np.linspace(0, 1, 30); tube(np.stack([0.04 * np.sin(a * 12) * a, 1.0 + 0.16 * a, 0.04 * np.cos(a * 12) * a], 1), 0.003, 5, m(BRZ)); ball((0, 1.1, 0), 0.03, 14, m("*#ffe14d"))
    elif k == "hole": ball((0, 0, 0), 0.04, 20, m("#050208")); torus((0, 0, 0), 0.06, 0.004, "y", 40, 6, m("*#b07cff")); torus((0, 0, 0), 0.075, 0.002, "y", 40, 6, m("*#7040c0"))
    elif k == "chrono":
        lathe([(0.0, -0.006), (0.024, -0.006), (0.026, 0.0), (0.024, 0.006), (0.0, 0.006)], 32, m(GOLD)); o = WB.PARTS[-1][0]
        for v in o.data.vertices: v.co = (v.co.x, v.co.z, v.co.y)
        ball((0, 0, 0.004), 0.022, 20, m("#e8f4ff"), squash=(1, 1, 0.15)); box((0, 0.006, 0.0075), (0.001, 0.012, 0.0006), m(BST), 0); box((0.005, 0, 0.0075), (0.008, 0.001, 0.0006), m(BST), 0)
        torus((0, 0.032, 0), 0.006, 0.0018, "z", 12, 5, m(GOLD)); lathe([(0.0, 0.025), (0.004, 0.025), (0.004, 0.03), (0.0, 0.03)], 8, m(GOLD))
    elif k == "aegis": ball((0, 0, 0), 0.06, 24, m("#9ed8ff")); lathe([(0.0, -0.065), (0.02, -0.065), (0.02, -0.055), (0.0, -0.055)], 12, m(GOLD))
    elif k == "magnet":
        a = np.linspace(0.2, math.pi - 0.2, 24); tube(np.stack([0.04 * np.cos(a), 0.04 * np.sin(a), np.zeros_like(a)], 1), 0.012, 10, m("#b02a2a"))
        for s in (1, -1): lathe([(0.0, -0.015), (0.013, -0.015), (0.013, 0.008), (0.0, 0.008)], 12, m(IRON), c=(s * 0.039, 0.0, 0))
    elif k == "fang": TRINKET("fang"); ball((0.0, 0.0, 0.006), 0.005, 8, m("#c0101a"))
    elif k == "lantern": TRINKET("lantern"); [torus((0, 0.045, 0), 0.04, 0.0015, "y", 24, 4, "rune")]
    elif k == "cloak": TRINKET("cloak"); o = WB.PARTS[0][0]; o.data.materials[0] = bpy.data.materials[m("#14101c")]

# ------------------------------------------------------------------ held kinds with a part recipe: assembled from the part models
def assemble_recipe(rec):
    import importlib
    sys.argv = [sys.argv[0], "--", "none"]
    import wp_assemble as WA
    WA.MATC.clear()
    gs, objs = WA.import_part(rec["grip"], (0, 0, 0), None) if rec.get("grip") else ({"socket_guard": (0, 0, 0)}, [])
    from mathutils import Vector
    head_at = gs.get("socket_guard", Vector((0, 0, 0)))
    cs = {}
    if rec.get("guard"): cs, o = WA.import_part(rec["guard"], gs.get("socket_guard", Vector((0, 0, 0))), None); objs += o; head_at = cs.get("socket_head", head_at)
    if rec.get("head"): h, o = WA.import_part(rec["head"], head_at, None); objs += o
    for cid in rec.get("charms") or []:
        if cid not in WA.P: continue
        at = gs.get("socket_pommel") if WA.P[cid]["attach"]["parent_socket"] == "socket_pommel" else cs.get("socket_charm_1")
        if at is None: continue
        c, o = WA.import_part(cid, at, None); objs += o
    for ob in objs:                               # texture-set materials -> tex__ names for item_materials.gd
        if ob.type != "MESH": continue
        for i, ms in enumerate(ob.data.materials):
            nm = ms.name.split(".")[0] if ms else ""
            if "/" in nm: ob.data.materials[i] = bpy.data.materials[M(nm)]
    return objs

# ------------------------------------------------------------------ job list
def jobs():
    J = []
    gun_fn = {"pistol": g_pistol, "blaster": g_blaster, "rifle": g_rifle, "shotgun": g_shotgun, "cannon": g_cannon}
    for k, f in gun_fn.items():
        J.append((f"assets/models/items/guns/{k}.glb", f"assets/models/items/guns/{k}_low.glb", f, 400))
        J.append((f"assets/models/items/held/{k}.glb", f"assets/models/items/held/{k}_low.glb", f, 400))
    held_fn = {"sickle": h_sickle, "flail": h_flail, "trident": h_trident, "crozier": h_crozier, "xbow": h_xbow, "orb": h_orb, "chakram": h_chakram, "whip": h_whip,
               "nunchaku": h_nunchaku, "claw": h_claw, "prism": h_prism, "boomer": h_boomer, "crystal": h_crystal, "wand": h_wand}
    for k, f in held_fn.items(): J.append((f"assets/models/items/held/{k}.glb", f"assets/models/items/held/{k}_low.glb", f, 300))
    for k in WANDS: J.append((f"assets/models/items/wands/{k}.glb", None, (lambda k=k: wand_body(k)), 0))
    J.append(("assets/models/items/wands/forged.glb", "assets/models/items/wands/wand_low.glb", lambda: wand_body("forged"), 200))
    for x in C.values():
        if x["cat"] == "gem": J.append((x["model"], None, (lambda x=x: make_gem(os.path.basename(x["model"])[:-4], x["color"])), 0))
        elif x["cat"] == "ring": J.append((x["model"], None, (lambda k=os.path.basename(x["model"])[:-4]: RING(k)), 0))
        elif x["cat"] == "trinket": J.append((x["model"], None, (lambda k=os.path.basename(x["model"])[:-4]: TRINKET(k)), 0))
        elif x["cat"] == "movement_gear": J.append((x["model"], None, (lambda k=os.path.basename(x["model"])[:-4]: GEAR(k)), 0))
        elif x["cat"] == "tool" and x.get("model"): J.append((x["model"], None, (lambda k=os.path.basename(x["model"])[:-4]: TOOL(k)), 0))
        elif x["cat"] == "other" and x.get("model", "").endswith(".glb") and "loincloth" not in x["model"] and "+" not in x["model"]: J.append((x["model"], None, (lambda k=os.path.basename(x["model"])[:-4]: MISC(k)), 0))
        elif x["cat"] == "mythic": J.append((x["model"], None, (lambda k=os.path.basename(x["model"])[:-4]: MYTHIC(k)), 0))
        elif x["cat"] == "held_kind" and x.get("recipe") and not os.path.exists(f"{PK}/{x['model']}"): J.append((x["model"], x.get("low_model"), ("RECIPE", x["recipe"]), 300))
    return J

if __name__ == "__main__":
    done = 0
    for path, low, f, lt in jobs():
        if ARGS and ARGS != ['resume'] and not any(a in path for a in ARGS): continue
        if ARGS == ['resume'] and os.path.exists(f'{PK}/{path}') and os.path.getmtime(f'{PK}/{path}') > os.path.getmtime(__file__) - 3600: continue
        reset(); SOCK.clear()
        try:
            if isinstance(f, tuple):
                objs = assemble_recipe(f[1])
                for o in objs:
                    if o.type == "MESH": WB.PARTS.append((o, "x"))
                    else: SOCK[o.name.split(".")[0]] = tuple(np.array([o.location.x, o.location.z, -o.location.y])); bpy.data.objects.remove(o)
            else: f()
            n = export(path, low, lt); print("ITEM", path, n, flush=True); done += 1
        except Exception as e:
            import traceback; traceback.print_exc(); print("FAIL", path, e, flush=True)
    print("ITEMSDONE", done)
