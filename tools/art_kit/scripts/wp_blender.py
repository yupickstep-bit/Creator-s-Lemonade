"""Weapon parts, modelled in Blender (bpy): 60 shapes (20 heads, 14 guards, 14 grips, 12 charms).
Geometry is built as Blender meshes from lofted cross-sections, lathed profiles, swept tubes and bevelled boxes, then
finished with Blender modifiers (bevel, subdivision, weighted normals, displace, decimate) and exported by Blender's glTF
exporter. Frame (glTF / Godot): +Y pommel->tip, wide faces +-Z, edge on +X; origin where the part meets its parent.
Outputs in godot_pack/assets/models/weapon_parts/<kind>/:
  <shape>.glb            base mesh (Iron, Runed and Gilded share it)
  <shape>_bone.glb       heads and guards: serrated, thicker, organic (Bone style)
  <shape>_obsidian.glb   heads and guards: knapped scallops, faceted (Obsidian style)
  <shape>_low.glb        Low quality: decimated to the low budget, flat shaded
Surfaces are named primary / secondary / accent. Every part has an empty per socket (socket_*).
Run: bl/bin/python wp_blender.py -- [shape ...]"""
import bpy, bmesh, sys, os, json, math
import numpy as np
from mathutils import Vector
PK = "/home/claude/godot_pack"
OUT = f"{PK}/assets/models/weapon_parts"
W = json.load(open(f"{PK}/data/weapon_parts.json"))
SHAPES = {}
for p in W["parts"]:
    SHAPES.setdefault(p["shape"], p)
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
BUDGET = {"head": (2800, 280), "guard": (1400, 140), "grip": (1100, 110), "charm": (560, 76)}
TAU = 2 * math.pi

def bl(P): P = np.asarray(P, np.float64); return np.stack([P[..., 0], -P[..., 2], P[..., 1]], -1)   # game (Y up) -> Blender (Z up)

# ------------------------------------------------------------------ scene and mesh helpers
PARTS = []          # (object, slot)
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True); PARTS.clear()
    for s in ("primary", "secondary", "accent"):
        m = bpy.data.materials.new(s); m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = {"primary": (0.55, 0.56, 0.58, 1), "secondary": (0.25, 0.15, 0.08, 1), "accent": (0.45, 0.3, 0.12, 1)}[s]
        b.inputs["Metallic"].default_value = 0.0 if s == "secondary" else 0.9; b.inputs["Roughness"].default_value = 0.45

def mk(V, F, slot="primary", smooth=True, bevel=0.0, bevel_seg=2, subsurf=0, name="p"):
    me = bpy.data.meshes.new(name); me.from_pydata(bl(V).tolist(), [], [list(map(int, f)) for f in F]); me.update()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(bpy.data.materials[slot])
    bpy.context.view_layer.objects.active = o
    if bevel > 0:
        m = o.modifiers.new("bev", "BEVEL"); m.width = bevel; m.segments = bevel_seg; m.limit_method = "ANGLE"; m.angle_limit = math.radians(35)
    if subsurf: m = o.modifiers.new("sub", "SUBSURF"); m.levels = subsurf; m.render_levels = subsurf
    for p in me.polygons: p.use_smooth = smooth
    PARTS.append((o, slot)); return o

def ring_faces(nr, m, closed=True, cap0=True, cap1=True):
    """faces between nr rings of m points (+ fan caps via centre verts appended after the rings)"""
    F = []
    for i in range(nr - 1):
        for j in range(m if closed else m - 1):
            a = i * m + j; b = i * m + (j + 1) % m
            F.append([a, b, b + m, a + m])
    return F

def loft(rings, cap=True, slot="primary", **kw):
    R = np.asarray(rings, np.float64); nr, m = R.shape[:2]; V = R.reshape(-1, 3); F = ring_faces(nr, m)
    V = list(V)
    if cap:
        c0 = len(V); V.append(R[0].mean(0)); c1 = len(V); V.append(R[-1].mean(0))
        for j in range(m):
            F.append([c0, (j + 1) % m, j]); F.append([c1, (nr - 1) * m + j, (nr - 1) * m + (j + 1) % m])
    return mk(np.array(V), F, slot, **kw)

def lathe(prof, seg=20, slot="primary", c=(0, 0, 0), scale_xz=(1, 1), twist=0.0, **kw):
    """profile: list of (radius, y); revolves around the Y axis at c"""
    rings = []
    for r, y in prof:
        a = np.linspace(0, TAU, seg, endpoint=False) + twist * y
        rings.append(np.stack([c[0] + r * np.cos(a) * scale_xz[0], np.full(seg, c[1] + y), c[2] + r * np.sin(a) * scale_xz[1]], 1))
    return loft(rings, slot=slot, **kw)

def tube(path, r, seg=8, slot="primary", cap=True, **kw):
    """sweep a circle along path (n,3); r scalar or per point"""
    P = np.asarray(path, np.float64); n = len(P); r = np.broadcast_to(np.asarray(r, np.float64), (n,))
    T = np.gradient(P, axis=0); T /= np.linalg.norm(T, axis=1, keepdims=True) + 1e-12
    up = np.array([0, 0, 1.0]) if abs(T[0] @ [0, 0, 1]) < 0.9 else np.array([1.0, 0, 0])
    rings = []; N_ = np.cross(T[0], up); N_ /= np.linalg.norm(N_)
    for i in range(n):
        N_ = N_ - T[i] * (N_ @ T[i]); N_ /= np.linalg.norm(N_) + 1e-12; B = np.cross(T[i], N_)
        a = np.linspace(0, TAU, seg, endpoint=False)
        rings.append(P[i] + r[i] * (np.cos(a)[:, None] * N_ + np.sin(a)[:, None] * B))
    return loft(rings, cap=cap, slot=slot, **kw)

def box(c, h, slot="primary", bevel=0.002, rot=None, **kw):
    c = np.asarray(c, np.float64); h = np.asarray(h, np.float64)
    V = np.array([[sx, sy, sz] for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)], np.float64) * h
    if rot is not None: V = V @ np.asarray(rot).T
    V = V + c
    F = [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]
    return mk(V, F, slot, smooth=False, bevel=bevel, **kw)

def sphere(c, r, seg=16, slot="primary", squash=(1, 1, 1), **kw):
    prof = [(r * math.sin(t), -r * math.cos(t)) for t in np.linspace(0.0001, math.pi - 0.0001, seg // 2 + 1)]
    o = lathe(prof, seg, slot=slot, **kw)
    return o, c, squash

def ball(c, r, seg=16, slot="primary", squash=(1, 1, 1), **kw):
    prof = [(r * math.sin(t), -r * math.cos(t) * squash[1]) for t in np.linspace(0.0001, math.pi - 0.0001, seg // 2 + 1)]
    prof = [(a, b) for a, b in prof]
    rings = []
    for rr, y in prof:
        a = np.linspace(0, TAU, seg, endpoint=False)
        rings.append(np.stack([c[0] + rr * np.cos(a) * squash[0], np.full(seg, c[1] + y), c[2] + rr * np.sin(a) * squash[2]], 1))
    return loft(rings, slot=slot, **kw)

def spike(base, tip, r, sides=4, slot="primary", **kw):
    """pyramid / cone from base centre to tip"""
    base = np.asarray(base, np.float64); tip = np.asarray(tip, np.float64); d = tip - base; L = np.linalg.norm(d); d /= L
    up = np.array([0, 1.0, 0]) if abs(d[1]) < 0.9 else np.array([1.0, 0, 0]); u = np.cross(d, up); u /= np.linalg.norm(u); v = np.cross(d, u)
    a = np.linspace(0, TAU, sides, endpoint=False) + math.pi / sides
    ring = base + r * (np.cos(a)[:, None] * u + np.sin(a)[:, None] * v)
    V = np.vstack([ring, [tip], [base - d * 0.002]]); t = sides; c = sides + 1
    F = [[j, (j + 1) % sides, t] for j in range(sides)] + [[(j + 1) % sides, j, c] for j in range(sides)]
    return mk(V, F, slot, smooth=False, **kw)

def torus(c, R, r, axis="z", seg=24, tseg=8, slot="primary", **kw):
    a = np.linspace(0, TAU, seg + 1)
    if axis == "z": P = np.stack([c[0] + R * np.cos(a), c[1] + R * np.sin(a), np.full_like(a, c[2])], 1)
    elif axis == "y": P = np.stack([c[0] + R * np.cos(a), np.full_like(a, c[1]), c[2] + R * np.sin(a)], 1)
    else: P = np.stack([np.full_like(a, c[0]), c[1] + R * np.cos(a), c[2] + R * np.sin(a)], 1)
    return tube(P, r, tseg, slot=slot, cap=False, **kw)

# ------------------------------------------------------------------ blades and plates
def blade(L, half, th, kind="lens", fullers=(), bend=None, y0=0.0, edgemod=None, slot="primary", n=None, k=11, **kw):
    """lofted blade along +Y. half(t)->(a, b): extent to +X and -X; th(t): max thickness; kind: lens, diamond, single
    (spine on -X), hollow. fullers: (x_centre, t0, t1, width, depth). edgemod(t, side) -> width factor (serration)."""
    n = n or max(24, min(90, int(L / 0.016))); ts = np.linspace(0, 1, n) ** 0.92; rings = []
    for t in ts:
        a, b = half(t); T = max(th(t), 0.0006)
        if edgemod is not None: a *= edgemod(t, 1); b *= edgemod(t, -1)
        a = max(a, 0.0004); b = max(b, 0.0004)
        xs = np.concatenate([np.linspace(-b, a, k)])
        u = np.where(xs >= 0, xs / a, -xs / b)                       # 0 centre .. 1 edge
        if kind == "diamond": z = (1 - u)
        elif kind == "single": z = np.where(xs < 0, 1 - 0.15 * u ** 4, (1 - u) ** 1.1)
        else: z = np.sqrt(np.clip(1 - u ** 2, 0, 1)) * (1 - 0.5 * u ** 6)
        z = z * T / 2
        for xc, f0, f1, fw, fd in fullers:
            if f0 <= t <= f1:
                e = min(1, (t - f0) / 0.04, (f1 - t) / 0.04)
                z = z - fd * e * np.exp(-((xs - xc) / fw) ** 2)
        z = np.maximum(z, 0.00025)
        y = y0 + t * L; x = xs + (bend(t) if bend else 0)
        top = np.stack([x, np.full(k, y), z], 1); bot = np.stack([x[::-1], np.full(k, y), -z[::-1]], 1)
        rings.append(np.vstack([top, bot[1:-1]]))
    return loft(rings, slot=slot, **kw)

def plate_rows(ys, xl, xr, th, sharp=("r",), slot="primary", k=15, **kw):
    """plate made of horizontal rows: at height y it spans x = xl(y)..xr(y), thickness th(y) at the thick side,
    thinning to an edge on the listed sides ('r' = +X, 'l' = -X)"""
    rings = []
    for y in ys:
        a, b = xl(y), xr(y)
        if b - a < 0.0008: c = (a + b) / 2; a, b = c - 0.0004, c + 0.0004
        xs = np.linspace(a, b, k); u = (xs - a) / (b - a)
        z = np.ones(k)
        if "r" in sharp: z = z * np.clip((1 - u) / 0.45, 0, 1) ** 0.9
        if "l" in sharp: z = z * np.clip(u / 0.45, 0, 1) ** 0.9
        z = np.maximum(z * th(y) / 2, 0.0003)
        top = np.stack([xs, np.full(k, y), z], 1); bot = np.stack([xs[::-1], np.full(k, y), -z[::-1]], 1)
        rings.append(np.vstack([top, bot[1:-1]]))
    return loft(rings, slot=slot, **kw)

def plate_cols(x0, x1, ylo, yhi, th, curve=0.0, k=11, n=30, slot="primary", side=1, **kw):
    """axe-style bit: columns from the eye (x0) to the edge (x1); at column x it spans y = ylo(x)..yhi(x) with
    thickness th(x) (thick at the eye, thin at the edge); curve bends the edge into a crescent (+) or a hollow (-).
    side=-1 mirrors to -X."""
    rings = []
    for i, u in enumerate(np.linspace(0, 1, n)):
        x = x0 + (x1 - x0) * u; a, b = ylo(x), yhi(x); ys = np.linspace(a, b, k); v = (ys - (a + b) / 2) / max((b - a) / 2, 1e-6)
        T = max(th(x), 0.0006) * (1 - 0.35 * np.abs(v) ** 6)
        xx = x - curve * (v ** 2) * u
        z = T / 2
        top = np.stack([side * xx, ys, z], 1); bot = np.stack([side * xx[::-1], ys[::-1], -z[::-1]], 1)
        rings.append(np.vstack([top, bot]))
    o = loft(rings, slot=slot, **kw)
    if side < 0:
        o.data.flip_normals() if hasattr(o.data, "flip_normals") else None
    return o
def tip(t, p=0.13, e=0.8): return min(1.0, ((1 - t) / p)) ** e if t > 1 - p else 1.0

# ------------------------------------------------------------------ styles: serration (bone) and knapping (obsidian)
STYLE = "base"
def edgemod(seed=0):
    if STYLE == "bone":   return lambda t, s: 1.12 * (1 - 0.18 * (abs(math.sin(t * 70 + (s > 0) * 1.3 + seed)) ** 3 if 0.08 < t < 0.85 else 0))
    if STYLE == "obsidian": return lambda t, s: 1.05 * (1 - 0.14 * abs(math.sin(t * 34 + (s > 0) * 0.9 + seed)) ** 0.6)
    return None
def thk(): return 1.55 if STYLE == "bone" else (1.25 if STYLE == "obsidian" else 1.0)

# ------------------------------------------------------------------ HEADS
def h_arming_blade(L):
    blade(L, lambda t: (0.024 * (1 - 0.25 * t) * tip(t), 0.024 * (1 - 0.25 * t) * tip(t)), lambda t: 0.0065 * thk() * (1 - 0.4 * t),
          fullers=[(0, 0.04, 0.66, 0.005, 0.0016)], edgemod=edgemod())
    box((0, 0.006, 0), (0.026, 0.008, 0.006), "accent", 0.002)          # shoulder / tang collar
def h_broad_blade(L):
    blade(L, lambda t: (0.0325 * tip(t, 0.1, 0.5), 0.0325 * tip(t, 0.1, 0.5)), lambda t: 0.007 * thk() * (1 - 0.3 * t),
          fullers=[(0.009, 0.05, 0.4, 0.004, 0.0015), (-0.009, 0.05, 0.4, 0.004, 0.0015)], edgemod=edgemod(1))
    box((0, 0.006, 0), (0.034, 0.008, 0.007), "accent", 0.002)
def h_saber_blade(L):
    blade(L, lambda t: (0.019 * tip(t, 0.2, 1.0), 0.011 * (1 if t < 0.8 else max(0.05, (1 - t) / 0.2))),
          lambda t: 0.007 * thk() * (1 - 0.35 * t), kind="single", fullers=[(-0.006, 0.05, 0.7, 0.003, 0.0012)],
          bend=lambda t: -0.07 * t ** 2, edgemod=edgemod(2))
    box((0, 0.006, 0), (0.02, 0.008, 0.006), "accent", 0.002)
def h_long_blade(L):
    blade(L, lambda t: ((0.012 if t < 0.08 else 0.024 * (1 - 0.4 * t)) * tip(t, 0.15), (0.012 if t < 0.08 else 0.024 * (1 - 0.4 * t)) * tip(t, 0.15)),
          lambda t: 0.009 * thk() * (1 - 0.35 * t), kind="diamond", edgemod=edgemod(3))
    box((0, 0.006, 0), (0.025, 0.008, 0.008), "accent", 0.002)
def h_great_blade(L):
    blade(L, lambda t: ((0.017 if t < 0.17 else 0.032 * (1 - 0.35 * max(0, t - 0.5))) * tip(t, 0.12), (0.017 if t < 0.17 else 0.032 * (1 - 0.35 * max(0, t - 0.5))) * tip(t, 0.12)),
          lambda t: 0.009 * thk() * (1 - 0.3 * t), fullers=[(0, 0.2, 0.7, 0.008, 0.0022)], edgemod=edgemod(4))
    for s in (1, -1): spike((0.017 * s, 0.2, 0), (0.042 * s, 0.185, 0), 0.006, 6)          # parrying lugs
    box((0, 0.006, 0), (0.034, 0.008, 0.009), "accent", 0.002)
def h_flame_blade(L):
    def half(t):
        w = (0.016 if t < 0.14 else 0.026 * (1 - 0.3 * t)) * tip(t, 0.12)
        wave = 0.0 if t < 0.14 else 0.006 * math.sin((t - 0.14) / 0.72 * 7 * TAU) * max(0, 1 - max(0, t - 0.8) / 0.12)
        return w + wave, w - wave
    blade(L, half, lambda t: 0.0075 * thk() * (1 - 0.3 * t), fullers=[(0, 0.15, 0.6, 0.004, 0.0016)], edgemod=edgemod(5), n=220)
    box((0, 0.006, 0), (0.03, 0.008, 0.008), "accent", 0.002)
def h_dagger_blade(L):
    blade(L, lambda t: ((0.019 + 0.004 * math.sin(math.pi * min(1, t / 0.7))) * (1.15 - 0.15 * min(1, t / 0.08)) * tip(t, 0.3, 1.3),) * 2,
          lambda t: 0.007 * thk() * (1 - 0.45 * t), kind="diamond", edgemod=edgemod(6))
    box((0, 0.004, 0), (0.022, 0.006, 0.007), "accent", 0.0015)
def h_cleaver(L):
    plate_rows(np.linspace(0, L, 60), lambda y: -0.018, lambda y: 0.1 if y < L - 0.012 else 0.1 - (y - L + 0.012) * 2.0, lambda y: 0.009 * thk(), sharp=("r",))
    torus((-0.004, L - 0.06, 0), 0.008, 0.0025, "z", 16, 6, "accent")
    box((-0.018, L / 2, 0), (0.004, L / 2, 0.005), "accent", 0.0015)             # thick spine bar
def axe_eye(h, r=0.019, slot="primary"):
    lathe([(0.0, 0.0), (r, 0.0), (r * 1.08, h * 0.5), (r, h), (0.0, h)], 16, slot=slot, scale_xz=(1.0, 0.8))
def h_hand_axe_head(L):
    axe_eye(L * 0.85)
    xe = 0.13
    plate_cols(0.012, xe, lambda x: L * 0.42 - (0.022 + 0.05 * (x / xe) ** 1.8), lambda x: L * 0.42 + 0.024 + 0.045 * (x / xe) ** 1.8,
               lambda x: thk() * (0.026 * (1 - x / xe) ** 1.3 + 0.0012), curve=0.012)
    box((-0.026, L * 0.42, 0), (0.01, 0.022, 0.016), "primary", 0.003)                         # square poll
def h_bearded_axe_head(L):
    axe_eye(L * 0.75)
    xe = 0.14
    plate_cols(0.012, xe, lambda x: L * 0.55 - 0.02 - 0.14 * (x / xe) ** 2.4, lambda x: L * 0.55 + 0.02 + 0.03 * (x / xe) ** 1.5,
               lambda x: thk() * (0.022 * (1 - x / xe) ** 1.3 + 0.0012), curve=0.006, n=34, k=13)
def h_double_axe_head(L):
    axe_eye(L * 0.6)
    xe = 0.13
    for sd in (1, -1):
        plate_cols(0.012, xe, lambda x: L * 0.3 - 0.022 - 0.07 * (x / xe) ** 1.6, lambda x: L * 0.3 + 0.022 + 0.07 * (x / xe) ** 1.6,
                   lambda x: thk() * (0.024 * (1 - x / xe) ** 1.3 + 0.0012), curve=0.03, side=sd)
    spike((0, L * 0.58, 0), (0, L, 0), 0.012, 4)
def h_mace_head(L):
    lathe([(0.0, 0), (0.024, 0), (0.026, 0.02), (0.026, L * 0.78), (0.018, L * 0.86), (0, L * 0.88)], 16)
    for i in range(7):
        a = i * TAU / 7; d = np.array([math.cos(a), 0, math.sin(a)]); ys = np.linspace(0.012, L * 0.82, 16)
        prof = lambda y: 0.026 + 0.034 * np.sin(np.pi * (y - 0.012) / (L * 0.82 - 0.012)) ** 0.6 - 0.008 * (np.floor((y / L) * 5) % 2)
        rings = []
        for y in ys:
            r = prof(y); w = 0.003 * thk()
            n = np.array([-d[2], 0, d[0]])
            rings.append(np.array([d * 0.02 + n * w + [0, y, 0], d * r + n * 0.0012 + [0, y, 0], d * r - n * 0.0012 + [0, y, 0], d * 0.02 - n * w + [0, y, 0]]))
        loft(rings, smooth=False)
    spike((0, L * 0.86, 0), (0, L, 0), 0.008, 8, "accent")
def h_morningstar_head(L):
    c = np.array([0, L * 0.5, 0]); R = L * 0.33
    ball(c, R, 20)
    dirs = [(1, 0, 0), (-1, 0, 0), (0, 0, 1), (0, 0, -1)] + [(math.cos(a) * 0.7, 0.7 * s, math.sin(a) * 0.7) for s in (1, -1) for a in np.arange(4) * TAU / 4 + TAU / 8]
    for d in dirs:
        d = np.array(d, float); d /= np.linalg.norm(d); spike(c + d * R * 0.8, c + d * R * 1.9 * (1.15 if STYLE == "bone" else 1), R * 0.28, 4)
    spike(c + [0, R * 0.8, 0], c + [0, R * 2.6, 0], R * 0.3, 4)
    lathe([(0.0, 0), (0.022, 0), (0.024, 0.02), (0.016, L * 0.3), (0.0, L * 0.32)], 14, "accent")
def h_warhammer_head(L):
    axe_eye(L * 0.55)
    box((0.05, L * 0.3, 0), (0.035, 0.026, 0.026), "primary", 0.004)                      # neck + face
    box((0.088, L * 0.3, 0), (0.006, 0.03, 0.03), "primary", 0.003)                         # crowned face
    for i in range(4):
        for j in range(4): spike((0.093, L * 0.3 - 0.021 + i * 0.014, -0.021 + j * 0.014), (0.1, L * 0.3 - 0.021 + i * 0.014, -0.021 + j * 0.014), 0.006, 4)
    path = [(-0.015, L * 0.3, 0), (-0.06, L * 0.29, 0), (-0.1, L * 0.24, 0), (-0.125, L * 0.16, 0)]
    tube(np.array([np.interp(np.linspace(0, 3, 14), range(4), [p[i] for p in path]) for i in range(3)]).T, np.linspace(0.016, 0.002, 14), 8, smooth=True)
    spike((0, L * 0.55, 0), (0, L, 0), 0.012, 4)
def h_maul_head(L):
    box((0, L * 0.5, 0), (0.06, L * 0.5, 0.06), "primary", 0.012, bevel_seg=1)
    for y in (L * 0.18, L * 0.82): box((0, y, 0), (0.063, 0.012, 0.063), "accent", 0.003)
    for sx in (-1, 1):
        for y in (L * 0.18, L * 0.82): box((0.063 * sx, y, 0), (0.004, 0.006, 0.006), "accent", 0.0015)
def h_spear_tip(L):
    lathe([(0.0, 0), (0.017, 0), (0.018, 0.06), (0.012, 0.09), (0.006, 0.1)], 14, "primary")      # socket
    blade(L - 0.08, lambda t: ((0.008 + 0.024 * math.sin(math.pi * min(1, t / 0.75) ** 0.8)) * tip(t, 0.25, 1.2),) * 2,
          lambda t: 0.009 * thk() * (1 - 0.5 * t), kind="diamond", y0=0.08, edgemod=edgemod(7))
    for s in (1, -1): spike((0.014 * s, 0.035, 0), (0.04 * s, 0.03, 0), 0.006, 4)
def h_halberd_head(L):
    lathe([(0.0, 0), (0.018, 0), (0.018, 0.17), (0.0, 0.18)], 14, "primary")
    xe = 0.15
    plate_cols(0.012, xe, lambda x: 0.03 - 0.03 * (x / xe) ** 1.5, lambda x: 0.15 + 0.04 * (x / xe) ** 1.5,
               lambda x: thk() * (0.016 * (1 - x / xe) ** 1.2 + 0.0012), curve=-0.03, n=30, k=13)
    tube(np.array([[-0.012, 0.11, 0], [-0.05, 0.12, 0], [-0.08, 0.1, 0], [-0.095, 0.075, 0]]), [0.012, 0.008, 0.004, 0.001], 6, smooth=True)
    blade(L - 0.18, lambda t: (0.012 * tip(t, 0.4, 1.0), 0.012 * tip(t, 0.4, 1.0)), lambda t: 0.012 * (1 - 0.5 * t), kind="diamond", y0=0.18)
    for s_ in (1, -1): box((0, -0.06, 0.019 * s_), (0.008, 0.07, 0.0015), "accent", 0.0008)       # side straps
def h_scythe_blade(L):
    lathe([(0.0, 0), (0.02, 0), (0.02, 0.06), (0.0, 0.065)], 14, "accent")
    def half(t): return (0.004 + 0.03 * (1 - t) ** 0.7 * tip(t, 0.05), 0.006)
    o = blade(L, half, lambda t: 0.007 * thk() * (1 - 0.6 * t), kind="single", edgemod=edgemod(8))
    # bend the straight blade onto an arc that leaves the shaft top along +X and curves down; edge faces inward
    me = o.data; V = np.array([v.co[:] for v in me.vertices]); g = np.stack([V[:, 0], V[:, 2], -V[:, 1]], 1)
    R = L / 0.9; th_ = g[:, 1] / R; C = np.array([0.0, 0.05 - R])
    x = C[0] + (R - g[:, 0]) * np.sin(th_ + 0.0) * 1.0
    y = C[1] + (R - g[:, 0]) * np.cos(th_)
    P = np.stack([x + 0.0, y, g[:, 2]], 1)
    for v, p in zip(me.vertices, bl(P)): v.co = p
    me.update()
def h_bow_limbs(L):
    for s in (1, -1):
        ys = np.linspace(0.06, 0.75, 40)
        path = np.stack([0.02 * np.sin((ys - 0.06) / 0.69 * math.pi * 0.7) - 0.035 * ((ys - 0.06) / 0.69) ** 4 * 0 + 0.045 * np.clip((ys - 0.62) / 0.13, 0, 1) ** 2, ys * s, np.zeros_like(ys)], 1)
        rings = []
        for i, p in enumerate(path):
            u = i / (len(path) - 1); w = 0.018 * (1 - 0.6 * u) * (1.2 if STYLE == "bone" else 1); t_ = 0.008 * (1 - 0.5 * u)
            a = np.linspace(0, TAU, 10, endpoint=False)
            rings.append(np.stack([p[0] + t_ * np.cos(a), np.full(10, p[1]), w * np.sin(a)], 1))
        loft(rings)
        lathe([(0.0, 0), (0.006, 0), (0.007, 0.012), (0.0, 0.02)], 8, "accent", c=(path[-1][0], path[-1][1] - (0.01 if s > 0 else 0.0), 0)) if s > 0 else \
            lathe([(0.0, -0.02), (0.007, -0.012), (0.006, 0), (0.0, 0)], 8, "accent", c=(path[-1][0], path[-1][1], 0))
    tube(np.array([[-0.06, -0.74, 0], [-0.06, 0.74, 0]]), 0.0012, 5, "secondary")          # string
def h_staff_crown(L):
    lathe([(0.0, 0), (0.02, 0), (0.024, 0.03), (0.012, 0.06), (0.0, 0.065)], 14, "primary")
    for i in range(5):
        a = i * TAU / 5; ts = np.linspace(0, 1, 18)
        r = 0.012 + 0.04 * np.sin(np.pi * ts * 0.9); y = 0.05 + ts * 0.2
        curl = np.where(ts > 0.75, (ts - 0.75) * 4, 0)
        path = np.stack([np.cos(a + curl * 1.5) * (r - 0.02 * curl), y - 0.02 * curl ** 2, np.sin(a + curl * 1.5) * (r - 0.02 * curl)], 1)
        tube(path, np.linspace(0.005, 0.002, 18), 6)
    ball((0, 0.2, 0), 0.026, 16, "accent", squash=(0.8, 1.2, 0.8))                            # focus stone

# ------------------------------------------------------------------ GUARDS
def g_straight_crossguard():
    for s in (1, -1):
        rings = []
        for t in np.linspace(0, 1, 14):
            x = s * 0.1 * t; h = 0.011 * (1 - 0.35 * t); a = np.array([[1, 1], [1, -1], [-1, -1], [-1, 1]]) * h
            rings.append(np.stack([np.full(4, x), 0.012 + a[:, 0] * 0.9, a[:, 1]], 1))
        loft(rings, bevel=0.002, smooth=False)
        ball((s * 0.1, 0.012, 0), 0.012, 12)
    box((0, 0.012, 0), (0.016, 0.013, 0.012), "primary", 0.003)
def g_swept_crossguard():
    for s in (1, -1):
        ts = np.linspace(0, 1, 24); path = np.stack([s * 0.1 * ts, 0.015 + 0.04 * np.sin(ts * math.pi * 1.0) * ts, 0.01 * np.sin(ts * TAU)], 1)
        tube(path, np.linspace(0.008, 0.005, 24), 8); ball(path[-1], 0.008, 10)
    torus((0, 0.0, 0.03), 0.022, 0.003, "y", 20, 6)
    box((0, 0.015, 0), (0.016, 0.015, 0.012), "primary", 0.003)
def g_ring_guard():
    box((0, 0.015, 0), (0.07, 0.008, 0.009), "primary", 0.003)
    for s in (1, -1): torus((0, -0.005, 0.03 * s), 0.025, 0.0035, "y", 20, 6)
def g_disc_guard():
    prof = [(0.0, 0), (0.037, 0), (0.0375, 0.006), (0.037, 0.012), (0.0, 0.012)]
    o = lathe(prof, 40, smooth=False)
    for i in range(16): a = i * TAU / 16; box((0.037 * math.cos(a), 0.006, 0.037 * math.sin(a)), (0.003, 0.008, 0.003), "accent", 0.0)
def g_basket_hilt():
    torus((0, 0.02, 0), 0.04, 0.004, "y", 24, 6)
    for i in range(9):
        a = -math.pi * 0.8 + i * math.pi * 1.6 / 8; ts = np.linspace(0, 1, 16)
        path = np.stack([np.cos(a) * 0.045 * np.sin(math.pi * ts * 0.9 + 0.3) + 0.0, 0.02 - 0.14 * ts, np.sin(a) * 0.05 * np.sin(math.pi * ts * 0.9 + 0.3)], 1)
        tube(path, 0.003, 6)
    torus((0, -0.12, 0.0), 0.016, 0.0035, "y", 16, 6)
    box((0, 0.03, 0), (0.016, 0.012, 0.012), "primary", 0.003)
def g_quillon_block():
    box((0, 0.02, 0), (0.035, 0.02, 0.016), "primary", 0.004)
    for s in (1, -1): box((0.045 * s, 0.018, 0), (0.014, 0.01, 0.011), "primary", 0.004)
    for s in (1, -1): box((0, 0.02, 0.0165 * s), (0.02, 0.01, 0.001), "accent", 0.0005)
def g_winged_guard():
    for s in (1, -1):
        for f in range(5):
            u = f / 4; ts = np.linspace(0, 1, 14)
            path = np.stack([s * (0.015 + 0.1 * ts * (1 - 0.15 * u)), 0.015 + ts * (0.02 + 0.05 * u) + 0.03 * ts ** 2, -0.004 + 0.002 * f * np.ones_like(ts)], 1)
            tube(path, np.linspace(0.007 - 0.0008 * f, 0.002, 14), 6)
    box((0, 0.015, 0), (0.016, 0.015, 0.012), "primary", 0.003)
def g_clawed_guard():
    for s in (1, -1):
        ts = np.linspace(0, 1, 22); path = np.stack([s * (0.012 + 0.07 * np.sin(ts * math.pi * 0.6)), 0.01 + 0.06 * ts ** 1.5, 0.004 * np.sin(ts * 5)], 1)
        tube(path, np.linspace(0.011, 0.002, 22), 8)
        for k in range(3): ball(path[5 + k * 5], 0.0105 - 0.002 * k, 10, squash=(1, 0.7, 1))      # knuckles
    box((0, 0.018, 0), (0.016, 0.018, 0.012), "primary", 0.003)
def g_skull_guard():
    ball((0, 0.03, 0), 0.026, 18, squash=(1.0, 1.05, 0.9))
    ball((0, 0.012, 0.012), 0.016, 14, squash=(1, 0.8, 0.8))
    for s in (1, -1):
        ball((0.01 * s, 0.03, 0.021), 0.007, 10, "accent")                                         # eye sockets (dark accent)
        ts = np.linspace(0, 1, 16); path = np.stack([s * (0.02 + 0.06 * ts), 0.045 + 0.03 * np.sin(ts * math.pi * 0.8), -0.005 * ts], 1)
        tube(path, np.linspace(0.009, 0.0015, 16), 8)
def g_rune_ring():
    lathe([(0.0, 0), (0.024, 0), (0.026, 0.004), (0.026, 0.016), (0.024, 0.02), (0.0, 0.02)], 28)
    for i in range(7): a = i * TAU / 7; box((0.027 * math.cos(a), 0.01, 0.027 * math.sin(a)), (0.006, 0.007, 0.006), "accent", 0.0015, rot=np.array([[math.cos(a), 0, -math.sin(a)], [0, 1, 0], [math.sin(a), 0, math.cos(a)]]))
def g_collar_axe_mace():
    lathe([(0.0, 0), (0.02, 0), (0.022, 0.01), (0.021, 0.05), (0.0, 0.05)], 16)
    for s in (1, -1): box((0.0, -0.05, 0.02 * s), (0.008, 0.06, 0.0018), "primary", 0.001)
    for s in (1, -1): ball((0, -0.08, 0.022 * s), 0.003, 8, "accent")
def g_langets_polearm():
    lathe([(0.0, -0.02), (0.019, -0.02), (0.02, 0.02), (0.0, 0.02)], 16)
    for s in (1, -1): box((0, -0.13, 0.0185 * s), (0.007, 0.125, 0.0018), "primary", 0.001)
    for s in (1, -1):
        for y in (-0.06, -0.14, -0.22): ball((0, y, 0.021 * s), 0.0028, 8, "accent")
def g_bow_riser():
    rings = []
    for y in np.linspace(-0.12, 0.12, 30):
        u = abs(y) / 0.12; w = 0.022 * (1 - 0.3 * u); d = 0.017 * (1 - 0.2 * u); xo = 0.006 * (1 - u)
        a = np.linspace(0, TAU, 12, endpoint=False); rings.append(np.stack([xo + d * np.cos(a), np.full(12, y), w * np.sin(a)], 1))
    loft(rings)
    box((0.022, 0.04, 0), (0.008, 0.004, 0.008), "accent", 0.001)
def g_staff_collar():
    lathe([(0.0, 0), (0.02, 0), (0.026, 0.02), (0.034, 0.05), (0.03, 0.06), (0.0, 0.06)], 20)
    for i in range(6): a = i * TAU / 6; torus((0.032 * math.cos(a), 0.0, 0.032 * math.sin(a)), 0.005, 0.0012, "y", 12, 5, "accent")

# ------------------------------------------------------------------ GRIPS
def core(y0, y1, r, slot="secondary", seg=14):
    return lathe([(0.0, y0), (r, y0), (r, y1), (0.0, y1)], seg, slot)
def ferrule(y, r, h=0.01, slot="primary"):
    lathe([(0.0, y - h / 2), (r, y - h / 2), (r * 1.04, y), (r, y + h / 2), (0.0, y + h / 2)], 16, slot)
def wrap_spiral(y0, y1, r, turns, rr, slot="secondary", phase=0.0, seg=6):
    ts = np.linspace(0, 1, int(abs(turns) * 24)); a = ts * turns * TAU + phase
    tube(np.stack([r * np.cos(a), y0 + (y1 - y0) * ts, r * np.sin(a)], 1), rr, seg, slot)
def gr_leather_wrap():
    core(-0.072, 0.072, 0.0145)
    for i in range(5): torus((0, -0.06 + i * 0.03, 0), 0.0148, 0.0018, "y", 16, 5, "secondary")
    wrap_spiral(-0.07, 0.07, 0.0152, 7, 0.003)
    ferrule(0.068, 0.016); ferrule(-0.068, 0.016)
def gr_cord_wrap():
    core(-0.072, 0.072, 0.014)
    wrap_spiral(-0.07, 0.07, 0.0148, 12, 0.0022); wrap_spiral(-0.07, 0.07, 0.0148, -12, 0.0022, phase=0.4)
    ferrule(0.068, 0.0155); ferrule(-0.068, 0.0155)
def gr_wire_wrap():
    core(-0.072, 0.072, 0.0135, "primary")
    wrap_spiral(-0.064, 0.0, 0.0142, 9, 0.0012, "primary"); wrap_spiral(0.0, 0.064, 0.0142, -9, 0.0012, "primary")
    ferrule(0.068, 0.0155, 0.012, "accent"); ferrule(-0.068, 0.0155, 0.012, "accent")
def gr_bone_grip():
    lathe([(0.0, -0.072), (0.017, -0.072), (0.019, -0.06), (0.014, -0.02), (0.0135, 0.02), (0.016, 0.06), (0.018, 0.072), (0.0, 0.072)], 16, "secondary", scale_xz=(1.0, 0.85))
    for y in (-0.035, 0.0, 0.035): torus((0, y, 0), 0.0143, 0.0012, "y", 14, 4, "accent")
    for s in (1, -1): ball((0, 0.05 * s, 0.0145), 0.002, 6, "accent")
def gr_antler_grip():
    ts = np.linspace(0, 1, 20); path = np.stack([0.004 * np.sin(ts * 5), -0.072 + 0.144 * ts, 0.003 * np.cos(ts * 4)], 1)
    tube(path, 0.016 + 0.0015 * np.sin(ts * 23), 12, "secondary")
    for i in range(10): a = i * 0.7; ball((0.017 * math.cos(a), 0.06, 0.017 * math.sin(a)), 0.004, 8, "secondary")       # burr ridge
def gr_wooden_haft():
    lathe([(0.0, -0.149), (0.019, -0.149), (0.021, -0.13), (0.0175, -0.06), (0.016, 0.2), (0.0155, 0.471), (0.0, 0.471)], 14, "secondary", scale_xz=(1.0, 0.85))
def gr_iron_banded_haft():
    lathe([(0.0, -0.192), (0.018, -0.192), (0.0185, 0.608), (0.0, 0.608)], 14, "secondary", scale_xz=(1.0, 0.85))
    for y in (-0.15, 0.1, 0.35, 0.55): ferrule(y, 0.0195, 0.014, "primary")
    torus((0, -0.205, 0), 0.012, 0.003, "z", 16, 6, "primary")
def gr_long_shaft():
    a = np.linspace(0, TAU, 8, endpoint=False) + math.pi / 8
    rings = [np.stack([0.016 * np.cos(a), np.full(8, y), 0.016 * np.sin(a)], 1) for y in np.linspace(-0.45, 1.4, 12)]
    loft(rings, slot="secondary", smooth=False, bevel=0.002)
    wrap_spiral(-0.08, 0.08, 0.0168, 6, 0.0025, "secondary")
    ferrule(-0.44, 0.018, 0.02, "primary")
def gr_two_hand_grip():
    lathe([(0.0, -0.25), (0.016, -0.25), (0.0155, -0.16), (0.0135, -0.1), (0.0155, -0.04), (0.016, 0.07), (0.0, 0.07)], 16, "secondary")
    for i in range(10): torus((0, -0.24 + i * 0.03, 0), 0.0158, 0.0016, "y", 16, 4, "secondary")
    ferrule(0.065, 0.017); ferrule(-0.245, 0.017)
def gr_ridged_grip():
    prof = [(0.0, -0.072)] + [(0.015 + 0.0025 * (i % 2), -0.072 + i * 0.006) for i in range(25)] + [(0.0, 0.072)]
    lathe(prof, 16, "secondary"); ferrule(0.068, 0.0165); ferrule(-0.068, 0.0165)
def gr_scaled_grip():
    core(-0.072, 0.072, 0.0145)
    for row in range(10):
        for k in range(8):
            a = k * TAU / 8 + (row % 2) * TAU / 16; y = -0.065 + row * 0.014
            spike((0.0148 * math.cos(a), y + 0.008, 0.0148 * math.sin(a)), (0.0158 * math.cos(a), y - 0.006, 0.0158 * math.sin(a)), 0.006, 3, "secondary")
    ferrule(0.068, 0.0165); ferrule(-0.068, 0.0165)
def gr_chain_wrapped_grip():
    core(-0.072, 0.072, 0.0145)
    ts = np.linspace(0, 1, 34); a = ts * 6 * TAU
    for i in range(len(ts)):
        c = (0.0158 * math.cos(a[i]), -0.066 + 0.132 * ts[i], 0.0158 * math.sin(a[i]))
        torus(c, 0.0028, 0.0008, "y" if i % 2 else "x", 10, 4, "primary")
    for i in range(5): torus((0.0, -0.075 - i * 0.006, 0.016), 0.0028, 0.0008, "z" if i % 2 else "x", 10, 4, "primary")
    ferrule(0.068, 0.0165)
def gr_carved_runic_grip():
    lathe([(0.0, -0.072), (0.0155, -0.072), (0.0155, 0.072), (0.0, 0.072)], 18, "secondary")
    wrap_spiral(-0.06, 0.06, 0.0157, 3, 0.0028, "accent", seg=5)
    ferrule(0.068, 0.0168); ferrule(-0.068, 0.0168)
def gr_bow_handle():
    rings = []
    for y in np.linspace(-0.06, 0.06, 16):
        u = abs(y) / 0.06; w = 0.02 * (1 - 0.2 * u); d = 0.02 * (1 - 0.2 * u)
        a = np.linspace(0, TAU, 12, endpoint=False); rings.append(np.stack([-0.004 + d * np.cos(a), np.full(12, y), w * np.sin(a)], 1))
    loft(rings, slot="secondary")

# ------------------------------------------------------------------ CHARMS
def c_round_pommel(): lathe([(0.0, 0), (0.01, 0), (0.012, -0.004)] + [(0.022 * math.sin(t), -0.026 + 0.022 * math.cos(t)) for t in np.linspace(0.6, math.pi, 10)], 16)
def c_disc_pommel():
    lathe([(0.0, 0), (0.01, 0), (0.012, -0.004), (0.0, -0.004)], 12)
    rings = []
    for z, r in ((-0.011, 0.0), (-0.011, 0.012), (-0.009, 0.026), (0.009, 0.026), (0.011, 0.012), (0.011, 0.0)):
        a = np.linspace(0, TAU, 24, endpoint=False); rings.append(np.stack([r * np.cos(a), -0.03 + r * np.sin(a), np.full(24, z)], 1))
    loft(rings, cap=False)
    for s in (1, -1): ball((0, -0.03, 0.012 * s), 0.008, 10, "accent", squash=(1, 1, 0.5))
def c_spiked_pommel():
    lathe([(0.0, 0), (0.012, 0), (0.016, -0.012), (0.0, -0.014)], 12)
    spike((0, -0.012, 0), (0, -0.06, 0), 0.016, 4)
def c_skull_pommel():
    lathe([(0.0, 0), (0.01, 0), (0.0, -0.005)], 10)
    ball((0, -0.024, 0), 0.019, 16, squash=(0.95, 1.0, 1.05))
    ball((0, -0.034, 0.008), 0.012, 12, squash=(0.9, 0.7, 1))
    for s in (1, -1): ball((0.0075 * s, -0.022, 0.016), 0.0055, 8, "accent")
def c_gem_pommel():
    lathe([(0.0, 0), (0.012, 0), (0.016, -0.01), (0.016, -0.022), (0.0, -0.024)], 16)
    for i in range(4): a = i * TAU / 4; tube(np.array([[0.014 * math.cos(a), -0.02, 0.014 * math.sin(a)], [0.012 * math.cos(a), -0.03, 0.012 * math.sin(a)], [0.006 * math.cos(a), -0.036, 0.006 * math.sin(a)]]), 0.002, 5)
    ball((0, -0.03, 0), 0.011, 12, "accent")
def c_ring_pommel():
    lathe([(0.0, 0), (0.01, 0), (0.0, -0.006)], 10)
    torus((0, -0.02, 0), 0.015, 0.0045, "z", 24, 8)
def c_tassel():
    torus((0, -0.004, 0), 0.004, 0.001, "z", 10, 4, "primary")
    ball((0, -0.014, 0), 0.006, 10, "accent")
    for i in range(14): a = i * TAU / 14; tube(np.array([[0.002 * math.cos(a), -0.018, 0.002 * math.sin(a)], [0.006 * math.cos(a), -0.05, 0.006 * math.sin(a)], [0.008 * math.cos(a), -0.08, 0.008 * math.sin(a)]]), 0.0012, 4, "secondary")
def c_bone_charm():
    tube(np.array([[0, 0, 0], [0.002, -0.01, 0], [0, -0.02, 0]]), 0.0008, 4, "secondary")
    tube(np.array([[0, -0.02, 0], [0.002, -0.035, 0.001], [0, -0.05, 0]]), [0.004, 0.0032, 0.0045], 8, "primary")
    for s in (1, -1): spike((0.006 * s, -0.02, 0), (0.01 * s, -0.035, 0.002), 0.003, 5, "primary")
def c_rune_stone():
    torus((0, -0.004, 0), 0.004, 0.001, "z", 10, 4, "secondary")
    ball((0, -0.024, 0), 0.016, 14, "primary", squash=(1.0, 1.2, 0.45))
    box((0, -0.024, 0.0072), (0.0015, 0.01, 0.0006), "accent", 0); box((0.003, -0.02, 0.0072), (0.004, 0.0012, 0.0006), "accent", 0)
def c_feather_charm():
    torus((0, -0.004, 0), 0.004, 0.0008, "z", 10, 4, "accent")
    for i in range(3):
        a = (i - 1) * 0.25; L = 0.08 - 0.01 * abs(i - 1)
        def half(t): return (0.006 * math.sin(math.pi * min(1, t * 1.1)) + 0.0005,) * 2
        o = blade(L, half, lambda t: 0.0012, n=30, k=9, slot="secondary", y0=0.0)
        me = o.data; V = np.array([v.co[:] for v in me.vertices]); g = np.stack([V[:, 0], V[:, 2], -V[:, 1]], 1)
        g[:, 1] = -0.008 - g[:, 1]; c, s_ = math.cos(a), math.sin(a); g = np.stack([g[:, 0] * c - g[:, 1] * s_, g[:, 0] * s_ + g[:, 1] * c, g[:, 2] + 0.001 * i], 1)
        for v, p in zip(me.vertices, bl(g)): v.co = p
    torus((0, -0.012, 0), 0.0035, 0.0012, "y", 10, 4, "accent")
def c_chain_talisman():
    for i in range(4): torus((0, -0.004 - i * 0.007, 0), 0.0035, 0.0009, "z" if i % 2 else "x", 10, 4, "primary")
    lathe([(0.0, -0.002), (0.014, -0.002), (0.015, 0.0), (0.014, 0.002), (0.0, 0.002)], 24, "accent")
    o = PARTS[-1][0]; me = o.data
    for v in me.vertices: v.co = (v.co.x, v.co.z, v.co.y)        # stand the disc upright (face +Z game)
    for v in me.vertices: v.co.z -= 0.045
    me.update()
def c_spike_butt_cap():
    lathe([(0.0, 0), (0.019, 0), (0.02, -0.03), (0.017, -0.035), (0.0, -0.036)], 16)
    spike((0, -0.034, 0), (0, -0.09, 0), 0.013, 4)

FN = {}
for k, v in list(globals().items()):
    for pre, kind in (("h_", "head"), ("g_", "guard"), ("gr_", "grip"), ("c_", "charm")):
        if k.startswith(pre) and callable(v) and k[len(pre):] in SHAPES and SHAPES[k[len(pre):]]["kind"] == kind: FN[k[len(pre):]] = v

# ------------------------------------------------------------------ finishing and export
def finish(shape, kind, variant):
    objs = [o for o, s in PARTS if o.name in bpy.data.objects]
    for o in objs:
        bpy.context.view_layer.objects.active = o
        for m in list(o.modifiers): bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]; bpy.ops.object.join(); ob = bpy.context.object; ob.name = shape
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.remove_doubles(threshold=0.00005)
    bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode="OBJECT")
    hi, lo = BUDGET[kind]
    target = lo if variant == "low" else (int(hi * 0.55) if variant == "obsidian" else hi)
    tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    if variant == "bone":
        tx = bpy.data.textures.new("bn", "CLOUDS"); tx.noise_scale = 0.012; d = ob.modifiers.new("d", "DISPLACE"); d.texture = tx; d.strength = 0.0012; d.mid_level = 0.5
        bpy.ops.object.modifier_apply(modifier="d")
    for _ in range(4):
        tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
        if tris <= target * 1.05: break
        d = ob.modifiers.new("dec", "DECIMATE"); d.ratio = max(0.05, target / tris * 0.97); d.use_collapse_triangulate = True; bpy.ops.object.modifier_apply(modifier="dec")
    flat = variant in ("low", "obsidian")
    for p in ob.data.polygons: p.use_smooth = not flat
    if not flat:
        try: bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40), keep_sharp_edges=True)
        except Exception: pass
    if not flat:
        wn = ob.modifiers.new("wn", "WEIGHTED_NORMAL"); wn.keep_sharp = True; bpy.ops.object.modifier_apply(modifier="wn")
    # UVs: smart project, then scaled so 1 UV unit = 1 metre (texture sets give their own metres per tile)
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.002, scale_to_bounds=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    me = ob.data; uv = me.uv_layers.active.data
    a3 = sum(p.area for p in me.polygons)
    a2 = 0.0
    for p in me.polygons:
        pts = [uv[li].uv for li in p.loop_indices]
        a2 += 0.5 * abs(sum(pts[i].x * pts[(i + 1) % len(pts)].y - pts[(i + 1) % len(pts)].x * pts[i].y for i in range(len(pts))))
    s = math.sqrt(a3 / max(a2, 1e-12))
    for l in uv: l.uv = (l.uv.x * s, l.uv.y * s)
    # UV2 for the rune mask: blade plane (x across, y along) for heads with a plane, cylinder around Y otherwise
    uv2 = me.uv_layers.new(name="UV2"); co = np.array([v.co[:] for v in me.vertices]); g = np.stack([co[:, 0], co[:, 2], -co[:, 1]], 1)
    gmin, gmax = g.min(0), g.max(0); span = np.maximum(gmax - gmin, 1e-6)
    planar = kind == "head" and SHAPES[shape].get("families", [""])[0] in ("blade", "axe", "polearm") and shape not in ("mace_head", "morningstar_head", "maul_head")
    for p in me.polygons:
        for li, vi in zip(p.loop_indices, p.vertices):
            x, y, z = g[vi]
            if planar: u2 = ((x - gmin[0]) / span[0], (y - gmin[1]) / span[1])
            else: u2 = ((math.atan2(z, x) / TAU) % 1.0, (y - gmin[1]) / span[1])
            uv2.data[li].uv = u2
    # sockets
    pr = SHAPES[shape]
    for nm, pos in pr["sockets"].items():
        e = bpy.data.objects.new(nm, None); e.empty_display_size = 0.01; e.location = tuple(bl(np.array(pos, float)))
        bpy.context.scene.collection.objects.link(e)
    os.makedirs(f"{OUT}/{kind}", exist_ok=True)
    suffix = {"base": "", "bone": "_bone", "obsidian": "_obsidian", "low": "_low"}[variant]
    path = f"{OUT}/{kind}/{shape}{suffix}.glb"
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_texcoords=True, export_normals=True, export_materials="EXPORT", export_yup=True, export_extras=False, export_apply=True)
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)

def build(shape, variant):
    global STYLE
    STYLE = variant if variant in ("bone", "obsidian") else "base"
    reset(); pr = SHAPES[shape]; f = FN[shape]
    f(pr["length_m"]) if pr["kind"] == "head" else f()
    return finish(shape, pr["kind"], variant)

if __name__ == "__main__":
    todo = ARGS or list(FN)
    missing = [s for s in SHAPES if s not in FN]
    if missing: print("NO BUILDER:", missing)
    for shape in todo:
        kind = SHAPES[shape]["kind"]
        vs = ["base", "low"] + (["bone", "obsidian"] if kind in ("head", "guard") else [])
        out = []
        for v in vs:
            try: out.append(f"{v}:{build(shape, v)}")
            except Exception as e:
                import traceback; traceback.print_exc(); out.append(f"{v}:FAIL {e}")
        print("PART", shape, " ".join(out), flush=True)
