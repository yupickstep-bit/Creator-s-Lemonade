# The cut stones of the ruins (scripts/structs.gd): the inscription stone, the puzzles' turning pillar with an empty panel
# for its sign, the bell in its frame, the wide slab a mural or a verse is carved on; and the ring of stones and logs of a
# camp's fire (Shattered, Orrin). One file, stone_kit.glb, read by
# HomeKit beside the other kits: same slots (the game's own texture sets), same frame (origin on the floor, front to +z).
#   blender -b --python tools/art_kit/scripts/stone_props.py -- <out dir> [preview dir]
import os
SRC = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "home_props.py")).read()
exec(compile(SRC[:SRC.index("\nKIT = [")], "home_props.py", "exec"), globals())
exec(compile(SRC[SRC.index("\ndef export("):SRC.index("\nbpy.ops.wm.read_factory_settings")], "home_props.py", "exec"), globals())
G = (0.92, 0.92, 0.95); CUT = (0.2, 0.19, 0.2)     # dressed stone, and the bottom of a cut


def standing(m, w, h, arch, d, y0, wear=0.012, n=9):
    """a slab standing up with a round-shouldered top, both faces sunk inside a rim. Returns the depth its letters are cut at"""
    out = [(-w / 2, 0.0), (w / 2, 0.0)] + [(math.cos(i / n * math.pi) * w / 2 * (1 if 0 < i < n else 1), h - arch + math.sin(i / n * math.pi) * arch) for i in range(n + 1)]
    P = []
    for a, b in zip(out, out[1:] + out[:1]): P += [(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t) for t in ((0, 0.25, 0.5, 0.75) if math.dist(a, b) > 0.4 else (0,))]
    k = len(P); cy = h * 0.5
    def ring(s, z, rough): return [((x * s) + noise.noise(Vector((x * 5, y * 5, z * 9 + m.r.random()))) * rough, y0 + cy + (y - cy) * (1 - (1 - s) * w / h) + noise.noise(Vector((y * 5, x * 5, z * 7))) * rough, z) for x, y in P]
    R = [ring(0.82, d - 0.022, 0), ring(0.84, d, 0), ring(0.95, d, wear), ring(1.0, d - 0.028, wear), ring(1.0, 0.0, wear * 1.6), ring(1.0, 0.028 - d, wear), ring(0.95, -d, wear), ring(0.84, -d, 0), ring(0.82, 0.022 - d, 0)]
    V = [p for r in R for p in r]; F = [tuple(range(k)), tuple(reversed(range(8 * k, 9 * k)))]
    for j in range(8): F += [(j * k + i, (j + 1) * k + i, (j + 1) * k + (i + 1) % k, j * k + (i + 1) % k) for i in range(k)]
    m.add(V, F, "stone", G)
    return d - 0.020


def letters(m, x0, x1, y, z, back=False, h=0.062, seed=0):
    """a row of old angular letters, worn: each two to four straight cuts"""
    r = random.Random(seed * 97 + int(y * 1000)); x = x0; w = h * 0.62; s = -1 if back else 1; b = h * 0.075
    PT = [(0, 0), (0, 0.5), (0, 1), (0.5, 0), (0.5, 0.5), (0.5, 1), (1, 0), (1, 0.5), (1, 1)]
    while x + w <= x1:
        if r.random() > 0.14:                           # a gap between words
            cuts = [((0, 0), (0, 1))] if r.random() < 0.75 else [((0.5, 0), (0.5, 1))]
            while len(cuts) < r.choice((2, 3, 3, 4)):
                p, q = r.sample(PT, 2)
                if 0.4 < math.dist(p, q) < 1.2 and (p, q) not in cuts: cuts.append((p, q))
            for p, q in cuts:
                if r.random() < 0.06: continue          # worn away
                a = Vector((x + p[0] * w, y + p[1] * h)); c = Vector((x + q[0] * w, y + q[1] * h)); t = (c - a).normalized(); o = Vector((-t.y, t.x)) * b
                Q = [(a - o * 0.4 - t * b * 0.6), (a + o - t * b * 0.2), (c + o * 0.5 + t * b * 0.6), (c - o)]
                m.add([(s * v.x, v.y, s * z) for v in Q], [(0, 3, 2, 1)], "stone", CUT)
        x += w * 1.42


def foot(m, w, d, h=0.16):
    m.box((w, h + 0.3, d), (0, h / 2 - 0.15, 0), "stone", 0.035, (0.8, 0.8, 0.84))    # sunk well into the ground


def stele():
    m = M(801); foot(m, 1.0, 0.46); z = standing(m, 0.86, 0.98, 0.3, 0.13, 0.14)
    for back in (0, 1):
        for i in range(6):
            y = 0.86 - i * 0.105; k = 0.21 if i == 0 else 0.3
            letters(m, -k, k, y, z, back, 0.06, i + back * 7)
    for a, b, c in (((0.24, 0.17, 0.19), (-0.64, 0.05, 0.3), 0.5), ((0.17, 0.12, 0.15), (0.62, 0.03, 0.34), 1.1)): m.box(a, b, "stone", 0.035, (0.84, 0.84, 0.86), (0.12, c, 0.14))   # what has fallen off it
    return m


def signstone():
    """its sign is a label of the game's, drawn at 1.05 m up and 25 cm in front"""
    m = M(802); foot(m, 0.64, 0.64, 0.14); m.box((0.56, 0.08, 0.56), (0, 0.18, 0), "stone", 0.025, G)
    m.box((0.48, 1.1, 0.48), (0, 0.75, 0), "stone", 0.03, (0.78, 0.78, 0.82))
    for a in range(4):          # a rim round an empty panel on each side
        m.at((0, 0, 0), (0, a * math.pi / 2, 0))
        for x in (-0.2, 0.2): m.box((0.05, 0.56, 0.04), (x, 1.03, 0.245), "stone", 0.012, G)
        for y in (0.775, 1.285): m.box((0.35, 0.05, 0.04), (0, y, 0.245), "stone", 0.012, G)
        letters(m, -0.17, 0.17, 0.42, 0.242, False, 0.06, a); letters(m, -0.17, 0.17, 0.31, 0.242, False, 0.06, a + 9)
    m.at()
    m.box((0.58, 0.09, 0.58), (0, 1.335, 0), "stone", 0.03, G); m.box((0.44, 0.1, 0.44), (0, 1.425, 0), "stone", 0.03, (0.88, 0.88, 0.9), (0, 0, 0), 1.0)
    return m


def bell():
    m = M(803)
    for s in (-1, 1):
        m.box((0.1, 1.94, 0.1), (s * 0.5, 0.97, 0), "dark", 0.014); m.box((0.14, 0.1, 0.62), (s * 0.5, 0.05, 0), "dark", 0.014)
        for q in (-1, 1): m.box((0.06, 0.5, 0.06), (s * 0.5, 0.27, q * 0.15), "dark", 0.008, None, (-q * 0.5, 0, 0))
        m.box((0.05, 0.34, 0.06), (s * 0.4, 1.74, 0), "dark", 0.008, None, (0, 0, -s * 0.72))
    m.box((1.24, 0.12, 0.13), (0, 1.93, 0), "dark", 0.016)
    for x in (-0.07, 0.07): m.box((0.03, 0.2, 0.15), (x, 1.9, 0), "iron", 0.004)
    m.box((0.2, 0.06, 0.07), (0, 1.8, 0), "iron", 0.008)
    prof = [(0.335, 0.0), (0.345, 0.015), (0.335, 0.045), (0.275, 0.12), (0.235, 0.22), (0.215, 0.34), (0.2, 0.42), (0.15, 0.475), (0.05, 0.5), (0.045, 0.56), (0.0, 0.56)]
    m.lathe(prof, (0, 1.24, 0), "gold", 28, (0.92,) * 3, cap=False)
    m.lathe([(0.0, 0.4), (0.18, 0.38), (0.2, 0.3), (0.225, 0.18), (0.3, 0.03), (0.335, 0.0)], (0, 1.24, 0), "gold", 28, (0.35,) * 3, cap=False)                 # its inside
    for y, r in ((0.075, 0.314), (0.4, 0.207)): m.lathe([(r - 0.004, y - 0.012), (r + 0.008, y), (r - 0.006, y + 0.014)], (0, 1.24, 0), "gold", 28, (1,) * 3, cap=False)
    m.rod((0, 1.6, 0), (0, 1.27, 0), 0.014, "iron", 6); m.ball(0.05, (0, 1.24, 0), "iron", None, 10, 6)
    return m


def mural():
    m = M(804); foot(m, 1.8, 0.5, 0.18); z = standing(m, 1.6, 1.44, 0.24, 0.14, 0.16, 0.012, 11)
    for back in (0, 1):
        for i in range(2): letters(m, -0.56 + 0.06 * (1 - i), 0.56 - 0.06 * (1 - i), 1.3 - i * 0.115, z, back, 0.066, 31 + i + back * 5)
        for i in range(3): letters(m, -0.6, 0.6, 0.55 - i * 0.115, z, back, 0.066, 41 + i + back * 5)
        s = -1 if back else 1                             # the picture between them: four round fields, each with a worn boss in it
        for i in range(4):
            x = (-0.45 + i * 0.3) * s
            x0 = m.xf; m.xf = x0 @ Matrix.Translation((x, 0.92, s * (z - 0.004))) @ Matrix.Rotation(math.pi / 2 * s, 4, "X")
            m.lathe([(0.128, 0.0), (0.124, 0.026), (0.106, 0.026), (0.1, 0.008)], (0, 0, 0), "stone", 24, G, cap=False); m.lathe([(0.1, 0.008), (0.0, 0.008)], (0, 0, 0), "stone", 24, (0.5, 0.5, 0.52), cap=False)
            m.lathe([(0.055, 0.007), (0.047, 0.022), (0.0, 0.028)], (0, 0, 0), "stone", 12, G, cap=False); m.xf = x0
    return m


def campfire():
    m = M(805); r = m.r
    m.lathe([(0.5, 0.0), (0.44, 0.03), (0.2, 0.07), (0.0, 0.08)], (0, 0, 0), "soot", 14, (1, 1, 1), cap=False)
    for i in range(10):          # a ring of smoked field stones
        a = (i + r.uniform(-0.15, 0.15)) / 10 * 2 * math.pi; w = r.uniform(0.2, 0.28); g = r.uniform(0.42, 0.66)
        m.box((w, r.uniform(0.15, 0.22), r.uniform(0.15, 0.2)), (math.cos(a) * 0.55, 0.06, math.sin(a) * 0.55), "stone", 0.05, (g, g, g * 1.02), (r.uniform(-0.2, 0.2), math.pi / 2 - a, r.uniform(-0.25, 0.25)))
    for i in range(7):           # logs leaning together, their ends in the embers
        a = (i + r.uniform(-0.2, 0.2)) / 7 * 2 * math.pi; k = r.uniform(0.045, 0.062)
        m.rod((math.cos(a) * 0.4, 0.05, math.sin(a) * 0.4), (math.cos(a + 0.7) * 0.05, r.uniform(0.36, 0.5), math.sin(a + 0.7) * 0.05), k, "dark", 7, (r.uniform(0.3, 0.6),) * 3, k * 0.8)
    for i in range(12):
        a = r.uniform(0, 6.28); q = r.uniform(0.02, 0.28); m.box((0.09, 0.05, 0.06), (math.cos(a) * q, 0.09 - q * 0.08, math.sin(a) * q), "ember", 0.015, (1, 1, 1), (r.uniform(-0.4, 0.4), a, 0))
    return m


KIT = [("stele", stele()), ("signstone", signstone()), ("bell", bell()), ("mural", mural()), ("campfire", campfire())]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.view_settings.view_transform = "Standard"
objs = [m.obj(n) for n, m in KIT]
export(objs, "stone_kit")
tri = lambda o: sum(len(p.vertices) - 2 for p in o.data.polygons)
print("TRIS", sum(tri(o) for o in objs), {o.name: tri(o) for o in objs}, {o.name: tuple(round(q, 2) for q in (o.dimensions.x, o.dimensions.z, o.dimensions.y)) for o in objs})
if PRE: os.makedirs(PRE, exist_ok=True); sheet(objs, "stone_kit", 5)
