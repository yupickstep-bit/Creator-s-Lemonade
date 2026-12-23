# Lefisha's hall above the clouds (scripts/lef_lounge.gd hall(): the character creator and the visits to her): a round
# floor of cut marble with a gold star in its middle, one bay of the ring round it (a column with its gilded foot and
# capital, the ring beam, the rail), a cloth hung between two columns, and her daybed on two steps. One small file,
# lounge_kit.glb, read by HomeKit like the other kits; the bay is drawn 16 times round the floor.
#   blender -b --python tools/art_kit/scripts/lounge_props.py -- <out dir> [preview dir]
import os
SRC = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "home_props.py")).read()
exec(compile(SRC[:SRC.index("\nKIT = [")], "home_props.py", "exec"), globals())
exec(compile(SRC[SRC.index("\ndef export("):SRC.index("\nbpy.ops.wm.read_factory_settings")], "home_props.py", "exec"), globals())
SLOTS["marble"] = (0.86, 0.82, 0.76); SLOTS["light"] = (1.0, 0.92, 0.8)
R0, BAYS = 12.0, 16                          # the ring of columns: radius, how many
PALE, ROSE, GREY = (1, 0.98, 0.95), (0.86, 0.66, 0.56), (0.5, 0.42, 0.4)
CLOTH = (1.0, 0.86, 0.8)                     # the hangings and bolsters: a pale rose


def pt(r, a, y=0.0): return (math.sin(a) * r, y, -math.cos(a) * r)      # angle 0 looks away from the front (-z)


def grid(m, P, slot, col, wrap=False):
    """P[j][i]: rows of points; the face turns up when j goes outward and i goes round with the angle"""
    nj, ni = len(P), len(P[0]); F = []
    for j in range(nj - 1):
        for i in range(ni if wrap else ni - 1):
            k = (i + 1) % ni; F.append((j * ni + i, (j + 1) * ni + i, (j + 1) * ni + k, j * ni + k))
    m.add([p for row in P for p in row], F, slot, col)


def slab(m, r0, r1, a0, a1, slot, col, gap=0.007, ch=0.014, d=0.01, seg=0.3):
    """one stone of a ring of the floor, its edges worn round"""
    n = max(1, int(math.ceil((a1 - a0) * r1 / seg)))
    A = lambda r: [(a0 + gap / r, -d), (a0 + (gap + ch) / r, 0.0)] + [(a0 + (a1 - a0) * i / n, 0.0) for i in range(1, n)] + [(a1 - (gap + ch) / r, 0.0), (a1 - gap / r, -d)]
    P = []
    for r, dy in ((r0 + gap, -d), (r0 + gap + ch, 0.0), (r1 - gap - ch, 0.0), (r1 - gap, -d)): P.append([pt(r, a, min(y, dy)) for a, y in A(max(r, 0.05))])
    grid(m, P, slot, col)


def sweep(m, prof, a0, a1, n, slot, col=None):
    """a moulding run round the ring: prof = [(radius, height)] in order round its outside, seen with the axis to the left: anticlockwise"""
    P = [[pt(r, a0 + (a1 - a0) * i / n, y) for i in range(n + 1)] for r, y in prof]
    grid(m, P, slot, col)


def floor():
    m = M(700); r = m.r
    m.add([pt(12.72, i / 64 * 2 * math.pi, -0.011) for i in range(64)], [tuple(reversed(range(64)))], "marble", (0.16, 0.13, 0.12))   # what the joints show
    def tone(c, k=0.1): f = r.uniform(1 - k, 1.0); return tuple(q * f for q in c)
    # the star in the middle: eight long points, eight short ones between, each cut in a light and a dark half
    T = 2 * math.pi
    for i in range(8):
        a = i / 8 * T; b = T / 16
        for s, c in ((-1, PALE), (1, ROSE)):
            P = [pt(0, 0), pt(0.62, a + s * b), pt(1.34, a)]; m.add(P, [(0, 1, 2) if s > 0 else (0, 2, 1)], "marble", tone(c, 0.05))
        # behind it, short gold points and the ground they lie on
        for s in (-1, 1):
            q = a + b; tip = pt(1.08, q); inn = pt(0.62, q); side = pt(0.83, q + s * b * 0.42)
            m.add([inn, tip, side], [(0, 1, 2) if s < 0 else (0, 2, 1)], "gold", (0.9,) * 3)
            edge = [pt(1.36, q + s * b * t) for t in (0, 0.5, 1.0)]
            m.add([tip] + edge + [side], [(0, 1, 2, 3, 4) if s < 0 else (0, 4, 3, 2, 1)], "marble", tone(GREY, 0.05))
            m.add([inn, side, edge[2]], [(0, 1, 2) if s < 0 else (0, 2, 1)], "marble", tone(GREY, 0.05))
    def band(r0, r1): grid(m, [[pt(q, i / 96 * T, y) for i in range(96)] for q, y in ((r0, -0.01), (r0 + 0.012, 0.003), (r1 - 0.012, 0.003), (r1, -0.01))], "gold", (0.95,) * 3, True)
    band(1.36, 1.46); band(4.72, 4.82); band(8.12, 8.24)
    for r0, r1, n, c, alt in ((1.46, 2.5, 16, PALE, None), (2.5, 3.6, 16, PALE, ROSE), (3.6, 4.72, 24, PALE, None), (4.82, 5.5, 32, ROSE, GREY), (5.5, 6.75, 32, PALE, None), (6.75, 8.12, 32, PALE, None), (8.24, 9.5, 40, PALE, ROSE), (9.5, 10.9, 40, PALE, None), (10.9, 12.72, 48, PALE, None)):
        for i in range(n):
            o = (0.5 if n % 32 == 0 and r0 > 6 else 0.0)
            slab(m, r0, r1, (i + o) / n * T, (i + 1 + o) / n * T, "marble", tone(alt if alt and i % 2 else c, 0.16), seg=0.3 if r0 < 4 else 0.7)
    # the rim: a step down, then a moulded edge over the clouds
    n = 96; prof = [(12.72, 0.0), (12.78, -0.02), (12.8, -0.06), (12.8, -0.18), (12.74, -0.2), (12.74, -0.24), (13.2, -0.25), (13.24, -0.28), (13.24, -0.44), (13.1, -0.52), (13.0, -0.8), (12.6, -1.1)]
    grid(m, [[pt(q, i / n * T, y) for i in range(n)] for q, y in prof], "marble", (0.92,) * 3, True)
    return m


def fluted(m, prof, n, deep, slot, col):
    """a column's shaft: n hollows run up it"""
    P = []
    for r, y in prof:
        row = []
        for i in range(n):
            for t, k in ((0.0, 0.0), (0.18, 0.0), (0.42, 0.9), (0.76, 0.9)):
                a = (i + t) / n * 2 * math.pi; q = r * (1 - deep * k); row.append((math.cos(a) * q, y, math.sin(a) * q))
        P.append(row)
    N = len(P[0]); m.add([p for row in P for p in row], [(j * N + i, (j + 1) * N + i, (j + 1) * N + (i + 1) % N, j * N + (i + 1) % N) for j in range(len(P) - 1) for i in range(N)], slot, col)


def bay():
    m = M(710); T = 2 * math.pi / BAYS
    m.at((0, 0, -R0))
    m.box((0.98, 0.14, 0.98), (0, 0.07, 0), "marble", 0.02, (0.95,) * 3)
    m.lathe([(0.46, 0.14), (0.49, 0.17), (0.5, 0.21), (0.48, 0.255), (0.44, 0.275)], (0, 0, 0), "marble", 24, (1,) * 3, cap=False)
    m.lathe([(0.44, 0.275), (0.405, 0.29), (0.395, 0.32), (0.41, 0.35)], (0, 0, 0), "gold", 24, (0.9,) * 3, cap=False)
    m.lathe([(0.41, 0.35), (0.445, 0.365), (0.45, 0.4), (0.42, 0.43), (0.36, 0.445)], (0, 0, 0), "marble", 24, (1,) * 3, cap=False)
    fluted(m, [(0.36, 0.44), (0.345, 0.5), (0.343, 1.1), (0.34, 1.5)], 18, 0.1, "gold", (0.95,) * 3)          # its foot is gilded
    m.lathe([(0.34, 1.49), (0.372, 1.505), (0.378, 1.54), (0.36, 1.57), (0.372, 1.6), (0.35, 1.625)], (0, 0, 0), "gold", 24, (1,) * 3, cap=False)
    fluted(m, [(0.338, 1.62), (0.336, 2.3), (0.325, 3.0), (0.305, 3.7), (0.285, 4.16), (0.3, 4.2)], 18, 0.1, "marble", (1,) * 3)
    # the capital: a gold ring, a bell with two rows of leaves, four corner scrolls and a marble top
    m.lathe([(0.3, 4.2), (0.33, 4.215), (0.33, 4.25), (0.29, 4.265)], (0, 0, 0), "gold", 24, (1,) * 3, cap=False)
    m.lathe([(0.27, 4.26), (0.275, 4.42), (0.31, 4.58), (0.38, 4.7)], (0, 0, 0), "gold", 24, (0.55,) * 3, cap=False)
    def leaf(a, y, h, w, out):
        c, s = math.cos(a), math.sin(a); r0 = 0.275
        def f(u, v):
            k = math.sin(min(1.0, v * 1.15) * math.pi * 0.5); wd = w * (1.0 - 0.75 * v ** 2.2) * (0.86 + 0.14 * math.cos(v * 19)); x = (u - 0.5) * wd
            r = r0 + 0.012 + out * v ** 2.6 + 0.03 * k - 0.5 * x * x / 0.1 * 0.12; yy = y + h * (v if v < 0.86 else 0.86 - (v - 0.86) * 0.9)
            return (c * r - s * x, yy, s * r + c * x)
        m.sheet(f, 3, 6, "gold", cols=lambda u, v: ((0.62 + 0.38 * v) * (1.0 if abs(u - 0.5) > 0.2 else 0.8),) * 3, both=True)
    for i in range(8): leaf(i / 8 * 2 * math.pi, 4.27, 0.24, 0.24, 0.07)
    for i in range(8): leaf((i + 0.5) / 8 * 2 * math.pi, 4.36, 0.32, 0.22, 0.1)
    for i in range(4):
        a = (i + 0.5) / 4 * 2 * math.pi; q = 0.47
        x0 = m.xf; m.xf = x0 @ Matrix.Translation((math.cos(a) * q, 4.66, math.sin(a) * q)) @ Matrix.Rotation(-a, 4, "Y") @ Matrix.Rotation(math.pi / 2, 4, "X")
        m.lathe([(0.0, -0.05), (0.07, -0.05), (0.085, -0.03), (0.075, 0.0), (0.085, 0.03), (0.07, 0.05), (0.0, 0.05)], (0, 0, 0), "gold", 14, (0.95,) * 3, cap=False); m.xf = x0
    m.box((0.92, 0.09, 0.92), (0, 4.765, 0), "marble", 0.022, (1,) * 3)
    m.at()
    # the ring beam: two faces, a gold bead, a plain band and a cornice; its underside shows from the floor
    a0, a1 = -T / 2, T / 2; y = 4.81
    prof = [(12.34, 0.0), (12.36, 0.2), (12.4, 0.2), (12.4, 0.62), (12.62, 0.72), (12.64, 0.84), (12.0, 0.9), (11.36, 0.84), (11.38, 0.72), (11.6, 0.62), (11.6, 0.26), (11.62, 0.2), (11.64, 0.19), (11.66, 0.0), (12.34, 0.0)]
    sweep(m, [(r, y + h) for r, h in prof], a0, a1, 4, "marble", (0.97,) * 3)
    sweep(m, [(11.655, y + 0.175), (11.6, y + 0.18), (11.575, y + 0.215), (11.6, y + 0.25), (11.64, y + 0.255)][::-1], a0, a1, 4, "gold", (0.95,) * 3)
    sweep(m, [(11.4, y + 0.7), (11.345, y + 0.715), (11.335, y + 0.75), (11.36, y + 0.775)][::-1], a0, a1, 4, "gold", (0.95,) * 3)
    for i in range(16):      # teeth under the cornice
        a = a0 + (i + 0.5) / 16 * T; m.at(pt(11.54, a), (0, -a, 0)); m.box((0.13, 0.09, 0.12), (0, y + 0.625, 0), "marble", 0.0, (0.9,) * 3); m.at()
    # the rail between this column and its neighbours
    for s in (-1, 1):
        b0, b1 = sorted((s * 0.5 / R0, s * T / 2))
        sweep(m, [(12.15, 0.0), (12.15, 0.13), (12.12, 0.16), (11.88, 0.16), (11.85, 0.13), (11.85, 0.0)], b0, b1, 3, "marble", (0.93,) * 3)
        sweep(m, [(12.1, 0.8), (12.16, 0.83), (12.17, 0.9), (12.12, 0.94), (12.0, 0.955), (11.88, 0.94), (11.83, 0.9), (11.84, 0.83), (11.9, 0.8), (12.1, 0.8)], b0, b1, 3, "marble", (1,) * 3)
        for i in range(6):
            p = pt(R0, s * (0.5 / R0 + (i + 0.5) / 6 * (T / 2 - 0.5 / R0)))
            m.lathe([(0.07, 0.16), (0.065, 0.2), (0.045, 0.23), (0.085, 0.38), (0.045, 0.6), (0.042, 0.69), (0.065, 0.72), (0.065, 0.8)], p, "marble", 8, (m.r.uniform(0.92, 1.0),) * 3, cap=False)
    return m


def drape():
    """a cloth hung in a curve from one capital to the next, with a tail down each column"""
    m = M(720); T = 2 * math.pi / BAYS; half = 11.42 * math.sin(T / 2) - 0.3; z = -11.42 * math.cos(T / 2)
    def swag(u, v):
        x = (u * 2 - 1); c = 1 - x * x; fold = math.sin(v * 24 + 0.6 * math.sin(u * 5)) * 0.045 * (0.35 + c)
        return (x * half, 4.72 - 0.42 * c ** 1.1 - v * (0.14 + 0.72 * c ** 0.8), z + 0.16 * c + fold + 0.05 * v)
    m.sheet(swag, 22, 26, "cloth", cols=lambda u, v: tuple((0.86 + 0.14 * math.sin(v * 24 + 0.6 * math.sin(u * 5) + 1.2)) * q for q in CLOTH), both=True)
    for s in (-1, 1):
        def tail(u, v, s=s):
            w = 0.16 + 0.17 * v; x = (u - 0.5) * 2; fold = math.sin(u * 17 + 0.4 * v) * 0.05
            return (s * (half + 0.02) + x * w * 0.9, 4.74 - v * (1.55 + 0.35 * s * x), z + 0.1 + fold + 0.03 * v)
        m.sheet(tail, 20, 5, "cloth", cols=lambda u, v: tuple((0.85 + 0.15 * math.sin(u * 17 + 0.4 * v + 1.2)) * q for q in CLOTH), both=True)
        m.ball(0.085, (s * (half + 0.02), 4.76, z + 0.12), "gold", (0.95,) * 3, 12, 8)
    return m


def daybed():
    """Lefisha's: a long marble seat on two round steps, its ends rolled out, cushions of light"""
    m = M(730)
    for r, y in ((1.95, 0.0), (1.6, 0.14)):
        m.lathe([(r, y), (r, y + 0.095), (r - 0.03, y + 0.135), (r - 0.06, y + 0.14), (0.0, y + 0.14)], (0, 0, 0), "marble", 56, (0.97 if y else 0.9,) * 3, cap=False)
        m.lathe([(r + 0.001, y + 0.02), (r + 0.016, y + 0.03), (r + 0.016, y + 0.05), (r + 0.001, y + 0.06)], (0, 0, 0), "gold", 56, (0.95,) * 3, cap=False)
    m.at((0, 0.28, 0))
    for sx in (-1, 1):
        for sz in (-1, 1): m.lathe([(0.035, 0.0), (0.06, 0.015), (0.06, 0.05), (0.035, 0.07), (0.05, 0.12), (0.075, 0.14)], (sx * 0.78, 0, sz * 0.27), "gold", 12, (0.95,) * 3)
    m.box((1.86, 0.13, 0.74), (0, 0.2, 0), "marble", 0.02, (1,) * 3)
    for z in (-0.372, 0.372): m.box((1.7, 0.03, 0.012), (0, 0.2, z), "gold", 0.004, (0.95,) * 3)
    # the rolled ends: the board curls outward into a scroll
    for sx in (-1, 1):
        C = [(0.8, 0.25), (0.83, 0.4), (0.87, 0.55), (0.94, 0.68)] + [(1.02 + 0.1 * math.cos(t), 0.7 + 0.1 * math.sin(t)) for t in (2.6, 1.9, 1.2, 0.5, -0.2, -0.9, -1.7, -2.4)]
        n = len(C); V = []; F = []
        for i, (x, y) in enumerate(C):
            q0 = Vector((*C[max(0, i - 1)], 0)); q1 = Vector((*C[min(n - 1, i + 1)], 0)); d = (q1 - q0).normalized(); k = 0.045 if i < 4 else 0.045 - 0.0028 * (i - 3)
            for z in (-0.35, 0.35):
                V += [(sx * (x - d.y * k), y + d.x * k, z), (sx * (x + d.y * k), y - d.x * k, z)]
        for i in range(n - 1):
            a, b = i * 4, i * 4 + 4
            Q = [(a, a + 2, b + 2, b), (a + 1, b + 1, b + 3, a + 3), (a + 2, a + 3, b + 3, b + 2), (a, b, b + 1, a + 1)]
            F += Q if sx > 0 else [q[::-1] for q in Q]
        F += [(4 * n - 4, 4 * n - 2, 4 * n - 1, 4 * n - 3) if sx > 0 else (4 * n - 3, 4 * n - 1, 4 * n - 2, 4 * n - 4)]
        m.add(V, F, "marble", (1,) * 3)
        for z in (-0.356, 0.356):
            x0 = m.xf; m.xf = x0 @ Matrix.Translation((sx * 1.02, 0.7, z)) @ Matrix.Rotation(math.pi / 2 if z > 0 else -math.pi / 2, 4, "X"); m.lathe([(0.052, 0), (0.05, 0.02), (0.03, 0.026), (0.022, 0.04), (0.0, 0.044)], (0, 0, 0), "gold", 16, (0.95,) * 3, cap=False); m.xf = x0
    m.pad((1.56, 0.17, 0.72), (0, 0.33, 0), "light", (1,) * 3, (18, 12), 0.3)
    for sx in (-1, 1):       # a round bolster at each end, one small cushion leaning on it
        x0 = m.xf; m.xf = x0 @ Matrix.Translation((sx * 0.68, 0.49, 0)) @ Matrix.Rotation(math.pi / 2, 4, "X")
        m.lathe([(0.0, -0.33), (0.05, -0.325), (0.095, -0.3), (0.105, -0.2), (0.108, 0.0), (0.105, 0.2), (0.095, 0.3), (0.05, 0.325), (0.0, 0.33)], (0, 0, 0), "cloth", 16, CLOTH, cap=False)
        for q in (-0.24, 0.24): m.lathe([(0.106, q - 0.012), (0.112, q), (0.106, q + 0.012)], (0, 0, 0), "gold", 16, (0.95,) * 3, cap=False)
        m.xf = x0
    m.at((0.47, 0.8, -0.12), (-0.42, 0.25, 0.1)); m.pad((0.36, 0.13, 0.34), (0, 0, 0), "cloth", (0.62, 0.3, 0.32), (8, 8), 0.4); m.at()
    return m


def petal():
    """one falling petal, leaning: it turns round its upright axis as it falls"""
    m = M(740); m.at((0, 0, 0), (0.6, 0, 0))
    m.sheet(lambda u, v: ((u - 0.5) * 0.062 * math.sin(math.pi * min(1.0, 0.08 + v * 0.95)) ** 0.7, 0.018 * (2 * u - 1) ** 2 + 0.016 * v * v, (0.5 - v) * 0.085), 4, 4, "paint", cols=lambda u, v: (1.0, 0.62 + 0.28 * (1 - v), 0.66 + 0.24 * (1 - v)), both=True)
    return m


KIT = [("lounge_floor", floor()), ("lounge_bay", bay()), ("lounge_drape", drape()), ("daybed", daybed()), ("petal", petal())]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.view_settings.view_transform = "Standard"
objs = [m.obj(n) for n, m in KIT]
export(objs, "lounge_kit")
tri = lambda o: sum(len(p.vertices) - 2 for p in o.data.polygons)
print("TRIS", sum(tri(o) for o in objs), {o.name: tri(o) for o in objs}, {o.name: tuple(round(q, 2) for q in (o.dimensions.x, o.dimensions.z, o.dimensions.y)) for o in objs})
if PRE:                      # the hall as the game stands it up, seen from where the character creator looks
    os.makedirs(PRE, exist_ok=True); scn = bpy.context.scene; F, B, D, Y, _p = objs
    for i in range(1, BAYS):
        o = B.copy(); scn.collection.objects.link(o); o.rotation_euler.z = -i / BAYS * 2 * math.pi
        if i % 2: d = D.copy(); scn.collection.objects.link(d); d.rotation_euler.z = -(i + 0.5) / BAYS * 2 * math.pi
    D.rotation_euler.z = 0.5 / BAYS * 2 * math.pi; Y.location = (1.55, 3.2, 0); Y.rotation_euler.z = -0.3
    scn.world = bpy.data.worlds.new("w"); scn.world.use_nodes = True; bg = scn.world.node_tree.nodes["Background"]; bg.inputs[0].default_value = (0.75, 0.5, 0.5, 1); bg.inputs[1].default_value = 0.8
    s = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); s.data.energy = 4.0; s.data.color = (1, 0.75, 0.5); s.rotation_euler = (math.radians(-68), 0, math.radians(-25)); scn.collection.objects.link(s)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); scn.collection.objects.link(cam); scn.camera = cam; cam.location = (0.0, -4.9, 1.55); cam.rotation_euler = (math.radians(84.8), 0, 0)
    cam.data.sensor_fit = "VERTICAL"; cam.data.angle = math.radians(42); scn.render.resolution_x = 1280; scn.render.resolution_y = 800
    scn.render.engine = "CYCLES"; scn.cycles.samples = 12; scn.cycles.use_denoising = False; scn.cycles.device = "CPU"
    for nm, loc, rot in (("creator", (0.0, -4.9, 1.55), (84.8, 0)), ("daybed", (1.0, -1.2, 1.7), (76, -7)), ("star", (0.0, -5.5, 3.6), (52, 0)), ("column", (-1.8, 6.5, 3.4), (100, 9))):
        cam.location = loc; cam.rotation_euler = (math.radians(rot[0]), 0, math.radians(rot[1])); scn.render.filepath = os.path.join(PRE, nm + ".png"); bpy.ops.render.render(write_still=True)
