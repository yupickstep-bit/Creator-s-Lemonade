# What stands on the floors under and over the ruins (scripts/ruin_floor.gd): coffins, tombs, burial niches and bones, cell
# bars, strongboxes and gold, instruments, a mine's timbering, and the rubble of fallen stonework. One file, ruin_kit.glb,
# read by HomeKit beside home_kit.glb: same slots (the game's own texture sets), same frame (origin on the floor at the
# middle, front to the room), no textures of its own. Uses home_props.py's builder.
#   blender -b --python tools/art_kit/scripts/ruin_props.py -- <out dir> [preview dir]
import os
SRC = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "home_props.py")).read()
exec(compile(SRC[:SRC.index("\nKIT = [")], "home_props.py", "exec"), globals())
exec(compile(SRC[SRC.index("\ndef export("):SRC.index("\nbpy.ops.wm.read_factory_settings")], "home_props.py", "exec"), globals())
BONE = (0.62, 0.56, 0.42); SHROUD = (0.5, 0.46, 0.37)


def prism(m, plan, y0, y1, slot, col=None, k=1.0):
    """an upright block from a floor plan [(x, z)] (counter-clockwise seen from above); k: the top's size against the foot's"""
    n = len(plan)
    V = [(x, y0, z) for x, z in plan] + [(x * k, y1, z * k) for x, z in plan]
    m.add(V, [tuple(range(n))[::-1], tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], slot, col)


def skull(m, x, y, z, ry=0.0, k=1.0):
    m.at((x, y, z), (0, ry, 0), k)
    m.ball(0.085, (0, 0.085, -0.02), "paint", BONE, 10, 7, (0.86, 0.9, 1.1)); m.box((0.085, 0.06, 0.06), (0, 0.035, 0.05), "paint", 0.015, BONE, (0.2, 0, 0), 0.8)
    for s in (-1, 1): m.ball(0.02, (s * 0.032, 0.085, 0.062), "soot", (1, 1, 1), 7, 5, (1.0, 1.1, 0.5))
    m.ball(0.01, (0, 0.058, 0.074), "soot", (1, 1, 1), 5, 4); m.at()


def bone(m, a, b, r=0.016):
    m.rod(a, b, r, "paint", 6, BONE)
    for p in (a, b): m.ball(r * 1.9, p, "paint", BONE, 6, 4)


def coffin_plan(k=1.0): return [(-0.98 * k, 0.2 * k), (-0.98 * k, -0.2 * k), (0.42 * k, -0.36 * k), (0.98 * k, -0.24 * k), (0.98 * k, 0.24 * k), (0.42 * k, 0.36 * k)]

def coffin(open_=False):
    m = M(11 + open_)
    for x in (-0.6, 0.6): m.box((0.12, 0.1, 0.7), (x, 0.05, 0), "dark", 0.012)
    P = coffin_plan(); cw = [(x, z) for x, z in P][::-1]
    prism(m, cw, 0.1, 0.46, "wood", (0.7, 0.62, 0.55), 1.05)
    for i in range(6):   # nailed corner straps
        x, z = P[i]; m.box((0.05, 0.34, 0.05), (x * 1.02, 0.28, z * 1.02), "iron", 0.006)
    if not open_:
        prism(m, [(x * 1.07, z * 1.07) for x, z in cw], 0.46, 0.5, "dark"); prism(m, [(x * 1.0, z * 1.0) for x, z in cw], 0.5, 0.56, "wood", (0.6, 0.52, 0.46), 0.8)
        m.box((1.2, 0.02, 0.07), (0.05, 0.57, 0), "iron", 0.006); m.box((0.07, 0.02, 0.4), (0.42, 0.57, 0), "iron", 0.006)
    else:
        prism(m, [(x * 0.93, z * 0.9) for x, z in cw], 0.462, 0.468, "soot", (1, 1, 1))
        m.pad((1.7, 0.1, 0.5), (0, 0.47, 0), "cloth", SHROUD, (8, 5), 0.5, 0.05, 3)
        skull(m, 0.62, 0.48, 0, 1.3); [bone(m, (0.35 - i * 0.12, 0.53, -0.13), (0.3 - i * 0.12, 0.53, 0.13), 0.011) for i in range(5)]; bone(m, (-0.3, 0.53, 0.07), (-0.78, 0.5, 0.05)); bone(m, (-0.3, 0.53, -0.07), (-0.75, 0.5, -0.12))
        m.at((-0.12, 0.36, 0.5), (1.12, 0.08, 0)); prism(m, cw, -0.02, 0.02, "dark"); m.box((1.2, 0.02, 0.07), (0.05, 0.03, 0), "iron", 0.006); m.at()
    return m


def tomb(v=0):
    m = M(20 + v); g = (0.92, 0.92, 0.95)
    m.box((2.3, 0.14, 1.1), (0, 0.07, 0), "stone", 0.03, g); m.box((2.16, 0.08, 0.96), (0, 0.18, 0), "stone", 0.02, g)
    m.box((2.0, 0.56, 0.8), (0, 0.5, 0), "stone", 0.0, (0.72, 0.72, 0.76))
    for z in (-1, 1):   # framed panels, a ring carved in each
        for x in (-0.98, -0.33, 0.33, 0.98): m.box((0.1, 0.56, 0.06), (x, 0.5, z * 0.41), "stone", 0.012, g)
        for y in (0.26, 0.74): m.box((2.0, 0.08, 0.06), (0, y, z * 0.41), "stone", 0.012, g)
        for x in (-0.65, 0, 0.65): m.lathe([(0.15, -0.02), (0.15, 0.02), (0.11, 0.02), (0.11, -0.02)], (x, 0.5, z * 0.41), "stone", 16, g, (math.pi / 2, 0, 0), False); m.box((0.04, 0.22, 0.03), (x, 0.5, z * 0.41), "stone", 0.0, g)
    for x in (-1, 1): m.box((0.05, 0.5, 0.7), (x * 1.01, 0.5, 0), "stone", 0.012, g)
    if v == 0: m.at((0, 0.78, 0))
    else: m.at((0.16, 0.83, 0.16), (0.06, 0.22, 0.02)); 
    m.box((2.2, 0.12, 1.0), (0, 0.06, 0), "stone", 0.03, g); m.box((2.0, 0.1, 0.72), (0, 0.17, 0), "stone", 0.04, g, (0, 0, 0), 0.8)
    m.box((1.2, 0.05, 0.09), (-0.1, 0.24, 0), "stone", 0.015, (0.8, 0.8, 0.82)); m.box((0.09, 0.05, 0.42), (0.36, 0.24, 0), "stone", 0.015, (0.8, 0.8, 0.82)); m.ball(0.07, (0.6, 0.25, 0), "stone", g, 10, 6)   # a carved sword
    m.at()
    if v: m.box((1.7, 0.02, 0.55), (0, 0.785, 0), "soot", 0.0, (1, 1, 1)); m.box((0.3, 0.16, 0.24), (-1.25, 0.08, 0.55), "stone", 0.04, g, (0.2, 0.5, 0.1)); m.box((0.2, 0.12, 0.18), (-0.95, 0.06, 0.72), "stone", 0.03, g, (0, 1.1, 0.2))
    return m


def niche(v=0):
    """burial shelves cut in a wall: a stone front, two tiers of two, bodies in shrouds, bones and skulls"""
    m = M(30 + v); W, H, D = 2.0, 2.05, 0.55; g = (0.9, 0.9, 0.94)
    m.box((W, H, 0.03), (0, H / 2, -D / 2 + 0.015), "soot", 0.0, (1, 1, 1))
    for y, h in ((0.1, 0.2), (0.76, 0.1), (1.42, 0.1), (H - 0.08, 0.16)): m.box((W, h, D), (0, y, 0), "stone", 0.02, g)
    for x in (-1, 1): m.box((0.16, H, D + 0.04), (x * (W / 2 - 0.08), H / 2, 0.01), "stone", 0.025, g)
    m.box((W + 0.1, 0.09, D + 0.1), (0, H + 0.03, 0.02), "stone", 0.025, g)
    for t, y in enumerate((0.2, 0.81, 1.47)):
        k = (t + v) % 3
        if k == 0:   # one in a shroud, bound
            m.pad((1.5, 0.24, 0.36), (0, y + 0.13, 0.02), "cloth", SHROUD, (12, 6), 0.55, 0.05, t + 5)
            m.ball(0.12, (0.66, y + 0.15, 0.02), "cloth", SHROUD, 9, 6, (1.15, 1, 1))
            for x in (-0.5, -0.1, 0.32): m.box((0.05, 0.02, 0.34), (x, y + 0.255, 0.02), "leather", 0.004, (0.8, 0.8, 0.8))
        elif k == 1:   # skulls in a row
            for i in range(6): skull(m, -0.62 + i * 0.25, y, 0.08 + 0.03 * (i % 2), (i * 1.7) % 0.6 - 0.3)
            for i in range(4): bone(m, (-0.7 + i * 0.1, y + 0.02 + 0.03 * (i % 2), -0.1), (0.1 + i * 0.16, y + 0.03, -0.13 + 0.03 * i))
        else:   # bones laid out
            skull(m, 0.6, y, 0.05, 1.4); [bone(m, (0.38 - i * 0.09, y + 0.04, -0.09), (0.36 - i * 0.09, y + 0.05, 0.15), 0.01) for i in range(6)]
            for z in (-0.04, 0.1): bone(m, (-0.2, y + 0.03, z), (-0.62, y + 0.03, z + 0.02)); 
            jug(m, -0.74, y, 0.1, 0.9, (0.3, 0.2, 0.14))
    return m


def bonepile():
    m = M(40)
    for i in range(16): a = i * 2.4; r = 0.36 * math.sqrt(i / 16); bone(m, (math.cos(a) * r - 0.13, 0.03 + 0.2 * (1 - i / 16), math.sin(a) * r * 0.7), (math.cos(a) * r + 0.16, 0.03 + 0.16 * (1 - i / 16), math.sin(a) * r * 0.7 + 0.12 * math.sin(i)), 0.015)
    skull(m, 0.05, 0.2, 0.05, 0.3); skull(m, -0.26, 0.05, 0.18, -0.4); skull(m, 0.3, 0.03, 0.14, 0.7)
    return m


def urns():
    m = M(41)
    for x, z, k, c in ((-0.26, -0.03, 1.0, (0.3, 0.2, 0.13)), (0.12, -0.08, 1.25, (0.22, 0.2, 0.2)), (0.32, 0.12, 0.75, (0.36, 0.2, 0.1))):
        m.lathe([(0.07 * k, 0), (0.09 * k, 0.03 * k), (0.17 * k, 0.24 * k), (0.15 * k, 0.4 * k), (0.07 * k, 0.48 * k), (0.09 * k, 0.53 * k)], (x, 0, z), "paint", 14, c); m.lathe([(0.1 * k, 0), (0.08 * k, 0.03 * k), (0.02 * k, 0.05 * k), (0.03 * k, 0.09 * k)], (x, 0.53 * k, z), "paint", 12, tuple(q * 0.8 for q in c))
        m.lathe([(0.172 * k, 0.25 * k), (0.172 * k, 0.28 * k)], (x, 0, z), "gold", 14, None, cap=False)
    return m


def candles():
    m = M(42)
    m.lathe([(0.2, 0), (0.2, 0.02), (0.05, 0.06), (0.02, 0.1), (0.018, 1.05), (0.03, 1.08)], (0, 0, 0), "iron", 12)
    for a in range(5):
        x, z = math.cos(a * 1.257) * 0.2, math.sin(a * 1.257) * 0.2
        m.tube([(0, 0.95, 0), (x * 0.7, 0.98, z * 0.7), (x, 1.06, z)], 0.01, "iron", 6); m.lathe([(0.035, 0), (0.035, 0.012)], (x, 1.06, z), "iron", 8); h = 0.1 + 0.04 * (a % 3)
        m.lathe([(0.018, 0), (0.016, h)], (x, 1.07, z), "paint", 8, CREAM); m.ball(0.014, (x, 1.09 + h, z), "glow", (1, 1, 1), 6, 5, (0.8, 1.8, 0.8))
    return m


def cellbars():
    """a run of cell bars two metres wide with a gate in it"""
    m = M(50); H = 2.4
    for y in (0.05, 1.2, H - 0.05): m.box((2.0, 0.06, 0.05), (0, y, 0), "iron", 0.008)
    for i in range(15):
        x = -0.94 + i * 0.134; m.rod((x, 0.0, 0), (x, H, 0), 0.016, "iron", 6)
    for x in (-0.38, 0.42): m.box((0.05, H - 0.3, 0.07), (x, H / 2 - 0.1, 0.01), "iron", 0.008)
    m.box((0.14, 0.2, 0.09), (0.35, 1.05, 0.03), "iron", 0.012); m.box((0.02, 0.05, 0.02), (0.35, 1.03, 0.08), "soot", 0.0)
    for y in (0.5, 1.75): m.box((0.12, 0.05, 0.08), (-0.34, y, 0.02), "iron", 0.01)
    return m


def shackles():
    m = M(51)
    for x in (-0.3, 0.3):
        m.box((0.12, 0.12, 0.03), (x, 1.75, -0.02), "iron", 0.01)
        for i in range(9): m.box((0.014, 0.075, 0.034) if i % 2 else (0.034, 0.075, 0.014), (x, 1.68 - i * 0.062, 0.01 + 0.004 * i), "iron", 0.003)
        m.lathe([(0.05, -0.018), (0.05, 0.018), (0.038, 0.018), (0.038, -0.018)], (x, 1.09, 0.05), "iron", 10, None, (0.3, 0, 0.2), False)
    return m


def ingots():
    m = M(60); m.planks((1.0, 0.04, 0.6), (0, 0.1, 0), "wood", 5, "x"); [m.box((0.1, 0.08, 0.6), (x, 0.04, 0), "dark", 0.01) for x in (-0.4, 0, 0.4)]
    for lay, (nx, nz) in enumerate(((4, 4), (4, 3), (3, 3), (2, 2), (1, 2))):
        for i in range(nx):
            for j in range(nz):
                m.box((0.2, 0.062, 0.1), ((i - (nx - 1) / 2) * 0.215 + m.r.uniform(-0.006, 0.006), 0.155 + lay * 0.064, (j - (nz - 1) / 2) * 0.115), "gold", 0.008, None, (0, m.r.uniform(-0.05, 0.05), 0), 1.22)
    return m


def coins(m, x, z, r, h, seed=0, y=0.0):
    """a heap of coins: a lumpy cone with loose ones over it"""
    n = 18; V = [(x, y + h, z)]; F = []
    for k in range(1, 5):
        for i in range(n):
            a = 2 * math.pi * i / n; q = r * k / 4 * (1 + 0.13 * noise.noise(Vector((math.cos(a) * 1.7 + seed, math.sin(a) * 1.7, k * 0.5)))); V.append((x + math.cos(a) * q, y + h * (1 - k / 4) ** 1.25 + 0.012 * noise.noise(Vector((q * 19, a * 5, seed))), z + math.sin(a) * q * 0.85))
    for i in range(n): F.append((0, 1 + (i + 1) % n, 1 + i))
    for k in range(3):
        for i in range(n): a = 1 + k * n + i; b = 1 + k * n + (i + 1) % n; F.append((a, b, b + n, a + n))
    m.add(V, F, "gold", (0.86, 0.86, 0.86))
    for i in range(34):
        a = m.r.uniform(0, 6.28); q = r * math.sqrt(m.r.random()) * 1.12; t = min(1, q / r); m.lathe([(0.022, 0), (0.022, 0.006)], (x + math.cos(a) * q, y + h * (1 - t) ** 1.25 + 0.006, z + math.sin(a) * q * 0.85), "gold", 7, None, (m.r.uniform(-0.5, 0.5), 0, m.r.uniform(-0.5, 0.5)))

def coinheap():
    m = M(61); coins(m, 0.05, 0, 0.42, 0.26, 2); coins(m, -0.3, 0.1, 0.22, 0.12, 5)
    m.lathe([(0.04, 0), (0.05, 0.01), (0.012, 0.03), (0.012, 0.08), (0.05, 0.1), (0.06, 0.17), (0.055, 0.17), (0.04, 0.1)], (0.28, 0.1, 0.12), "gold", 12, None, (0.5, 0, -0.9), False)
    return m


def coffer(open_=False):
    m = M(62 + open_); W, H, D = 1.1, 0.6, 0.64
    m.box((W, H, D), (0, 0.08 + H / 2, 0), "dark", 0.015); m.box((W + 0.06, 0.08, D + 0.06), (0, 0.04, 0), "iron", 0.012)
    for x in (-0.5, -0.17, 0.17, 0.5): m.box((0.07, H + 0.01, D + 0.03), (x, 0.08 + H / 2, 0), "iron", 0.006)
    for y in (0.2, 0.62): m.box((W + 0.02, 0.05, D + 0.025), (0, y, 0), "iron", 0.006)
    for x in (-0.5, -0.17, 0.17, 0.5):
        for y in (0.2, 0.4, 0.62): m.ball(0.016, (x, y, D / 2 + 0.018), "iron", (1.2, 1.2, 1.2), 6, 4)
    for s in (-1, 1): m.lathe([(0.07, -0.01), (0.07, 0.01), (0.052, 0.01), (0.052, -0.01)], (s * (W / 2 + 0.03), 0.42, 0), "iron", 10, None, (0, 0, math.pi / 2), False)
    if not open_: m.at((0, 0.7, 0))
    else: m.at((0, 0.72, -D / 2), (-1.85, 0, 0)); m.xf = m.xf @ Matrix.Translation((0, 0, D / 2))
    m.box((W + 0.03, 0.13, D + 0.03), (0, 0.065, 0), "dark", 0.03, None, (0, 0, 0), 0.94)
    for x in (-0.5, -0.17, 0.17, 0.5): m.box((0.07, 0.14, D + 0.05), (x, 0.067, 0), "iron", 0.02, None, (0, 0, 0), 0.95)
    m.at(); m.box((0.16, 0.2, 0.03), (0, 0.56, D / 2 + 0.03), "iron", 0.01); m.box((0.025, 0.05, 0.012), (0, 0.55, D / 2 + 0.048), "soot", 0)
    if open_: m.box((W - 0.1, 0.01, D - 0.1), (0, 0.69, 0), "gold", 0.0, (0.6, 0.6, 0.6)); coins(m, 0, 0, 0.3, 0.13, 9, 0.68)
    return m


def telescope():
    m = M(70)
    for a in range(3): x, z = math.cos(a * 2.094 + 0.52) * 0.42, math.sin(a * 2.094 + 0.52) * 0.42; m.rod((x, 0, z), (x * 0.14, 1.12, z * 0.14), 0.024, "wood", 8, None, 0.018); m.rod((x * 0.62, 0.42, z * 0.62), (0, 0.5, 0), 0.01, "gold", 6)
    m.lathe([(0.07, 1.1), (0.08, 1.14), (0.03, 1.18), (0.03, 1.26)], (0, 0, 0), "gold", 12)
    m.at((0, 1.32, 0), (0, 0.5, 0)); x0 = m.xf; m.xf = x0 @ Matrix.Rotation(-0.6, 4, "X")
    m.lathe([(0.075, 0.12), (0.075, 0.62), (0.09, 0.63), (0.09, 0.72), (0.08, 0.72), (0.075, 0.66)], (0, 0, 0), "gold", 16, None, (math.pi / 2, 0, 0)); m.lathe([(0.055, -0.5), (0.055, 0.14)], (0, 0, 0), "leather", 14, None, (math.pi / 2, 0, 0)); m.lathe([(0.03, -0.72), (0.03, -0.5), (0.062, -0.5), (0.062, -0.46)], (0, 0, 0), "gold", 12, None, (math.pi / 2, 0, 0)); m.lathe([(0.0, 0.7), (0.08, 0.7)], (0, 0, 0), "paint", 14, (0.12, 0.2, 0.3), (math.pi / 2, 0, 0), False); m.at()
    return m


def orrery():
    """rings about a sun, on a turned stand"""
    m = M(71); m.lathe([(0.3, 0), (0.3, 0.04), (0.2, 0.07), (0.06, 0.12), (0.045, 0.3), (0.08, 0.4), (0.04, 0.5), (0.03, 0.72)], (0, 0, 0), "dark", 14)
    c = (0, 1.16, 0); m.ball(0.085, c, "gold", None, 14, 9)
    def ring(r, t, rot):
        n = 30; x0 = m.xf; m.xf = x0 @ Matrix.Translation(c) @ Euler(rot).to_matrix().to_4x4()
        m.lathe([(r, -t), (r + t, 0), (r, t), (r - t, 0), (r, -t)], (0, 0, 0), "gold", n, None, (0, 0, 0), False); m.xf = x0
    ring(0.44, 0.012, (0, 0, 0)); ring(0.42, 0.012, (math.pi / 2, 0, 0)); ring(0.4, 0.014, (0.41, 0, 0.0)); ring(0.27, 0.008, (0.7, 0, 0.5)); ring(0.18, 0.007, (0.2, 0, -0.5))
    m.rod((0, 0.72, 0), (0, 1.62, 0), 0.009, "gold", 6)
    for r, a, k, col in ((0.44, 0.7, 0.04, BLUE), (0.27, 2.6, 0.03, RED), (0.18, 4.4, 0.022, CREAM)): m.ball(k, (math.cos(a) * r, 1.16 + (0.0 if r > 0.4 else 0.1 * math.sin(a)), math.sin(a) * r), "paint", col, 10, 7)
    return m


def globe():
    m = M(72)
    for a in range(4): x, z = math.cos(a * 1.571 + 0.785) * 0.3, math.sin(a * 1.571 + 0.785) * 0.3; m.rod((x * 1.05, 0, z * 1.05), (x, 0.62, z), 0.022, "dark", 8)
    m.lathe([(0.34, -0.02), (0.36, 0), (0.34, 0.02), (0.29, 0.02), (0.29, -0.02), (0.34, -0.02)], (0, 0.64, 0), "wood", 24, None, (0, 0, 0), False)
    for j in range(9):   # land and sea, painted
        for i in range(18):
            def P(u, v): t = math.pi * v / 9; a = 2 * math.pi * u / 18; return (0.27 * math.sin(t) * math.cos(a), 0.66 - 0.27 * math.cos(t), 0.27 * math.sin(t) * math.sin(a))
            q = P(i + 0.5, j + 0.5); land = noise.noise(Vector(q) * 6.5) > 0.06; V = [P(i, j), P(i, j + 1), P(i + 1, j + 1), P(i + 1, j)]
            m.add(V, [(0, 1, 2, 3)], "paint", (0.34, 0.3, 0.14) if land else (0.09, 0.17, 0.22))
    m.lathe([(0.285, -0.012), (0.3, 0), (0.285, 0.012)], (0, 0.66, 0), "gold", 28, None, (math.pi / 2, 0, 0.35), False); m.rod((0, 0.36, 0), (0, 0.98, 0), 0.01, "gold", 6)
    return m


def vat():
    """a tall glass vat on an iron foot, something cloudy in it, a pipe to the wall"""
    m = M(73); m.lathe([(0.44, 0), (0.44, 0.1), (0.38, 0.16), (0.38, 0.32), (0.42, 0.34), (0.42, 0.4)], (0, 0, 0), "iron", 18); m.lathe([(0.42, 0), (0.42, 0.08), (0.34, 0.16), (0.12, 0.22), (0.1, 0.3)], (0, 1.72, 0), "iron", 18)
    m.lathe([(0.34, 0.4), (0.345, 1.0), (0.34, 1.72)], (0, 0, 0), "paint", 20, (0.1, 0.32, 0.22), cap=False)
    for a in range(6): x, z = math.cos(a * 1.047) * 0.37, math.sin(a * 1.047) * 0.37; m.rod((x, 0.36, z), (x, 1.76, z), 0.014, "iron", 6)
    m.tube([(0, 1.98, 0), (0, 2.12, 0), (0, 2.12, -0.42)], 0.05, "iron", 9); m.lathe([(0.075, 0), (0.075, 0.02)], (0, 1.02, 0.37), "gold", 12, None, (math.pi / 2, 0, 0)); m.box((0.012, 0.05, 0.01), (0.012, 1.03, 0.4), "soot", 0, None, (0, 0, -0.5))
    return m


def timbering():
    """a mine's set of timbers against the wall: two posts, a cap over them and the lagging behind"""
    m = M(80); H = 2.62
    m.planks((1.9, 2.3, 0.04), (0, 1.2, -0.12), "wood", 9, "y", 0.03, 0.006, 0.012)
    for s in (-1, 1): m.rod((s * 0.86, 0, 0.02), (s * 0.82, H - 0.2, 0.02), 0.1, "wood", 9, (0.7, 0.62, 0.55), 0.088); m.box((0.3, 0.08, 0.3), (s * 0.86, 0.03, 0.02), "dark", 0.015); m.rod((s * 0.82, 1.9, 0.02), (s * 0.42, H - 0.2, 0.02), 0.055, "wood", 7)
    m.rod((-1.1, H - 0.1, 0.02), (1.1, H - 0.12, 0.02), 0.115, "wood", 9, (0.66, 0.58, 0.5))
    for s in (-1, 1): m.box((0.03, 0.4, 0.23), (s * 0.82, H - 0.28, 0.02), "iron", 0.005)
    m.rod((0.3, 2.3, 0.08), (0.3, 2.06, 0.08), 0.006, "iron", 5); m.lathe([(0.05, 0), (0.06, 0.02), (0.06, 0.15), (0.03, 0.2)], (0.3, 1.86, 0.08), "iron", 9); m.lathe([(0.052, 0.03), (0.052, 0.13)], (0.3, 1.86, 0.08), "glow", 9, None, cap=False)
    return m


def rocks(m, n, sx, sz, h, col, lo=0.12, hi=0.34):
    for i in range(n):
        t = i / n; a = i * 2.4; r = math.sqrt(t); q = m.r.uniform(lo, hi) * (1.15 - 0.5 * t)
        g = m.r.uniform(0.76, 1.04)
        m.box((q * 1.35, q * 0.75, q), (math.cos(a) * r * sx, max(q * 0.3, h * (1 - t) ** 1.2), math.sin(a) * r * sz), "stone", q * 0.12, tuple(c * g for c in col), (m.r.uniform(-0.5, 0.5), m.r.uniform(0, 3), m.r.uniform(-0.5, 0.5)))

def rubble(v=0):
    m = M(81 + v); rocks(m, 26 if v == 0 else 16, 0.62 if v == 0 else 0.45, 0.42 if v == 0 else 0.32, 0.5 if v == 0 else 0.28, (0.95, 0.93, 0.9))
    if v == 0: m.rod((-0.7, 0.08, 0.3), (0.5, 0.62, -0.1), 0.05, "dark", 7)
    return m


def oreheap():
    m = M(84); rocks(m, 24, 0.55, 0.38, 0.42, (0.62, 0.55, 0.5), 0.12, 0.28)
    for i in range(12): a = i * 2.1; m.box((0.05, 0.04, 0.05), (math.cos(a) * 0.4 * (i / 12), 0.44 * (1 - i / 14) + 0.06, math.sin(a) * 0.3 * (i / 12) + 0.05), "gold", 0.012, None, (a, a, 0))
    m.rod((0.62, 0.03, 0.3), (0.3, 0.62, 0.36), 0.02, "wood", 7); m.at((0.3, 0.62, 0.36), (0, 0.4, 0.5)); m.box((0.34, 0.035, 0.035), (0, 0, 0), "iron", 0.01, None, (0, 0, 0)); m.at()
    return m


def column(v=0):
    """a broken column: what stands of it, and a drum fallen by"""
    m = M(85); g = (0.93, 0.92, 0.9)
    m.box((0.84, 0.14, 0.84), (0, 0.07, 0), "stone", 0.02, g); m.lathe([(0.4, 0.14), (0.42, 0.18), (0.36, 0.24), (0.33, 0.3)], (0, 0, 0), "stone", 16, g)
    n = 16; prof = [0.3, 0.6, 0.95]; V = []; F = []
    for y in prof:
        for i in range(n): a = 2 * math.pi * i / n; r = 0.31 * (1 - 0.05 * (i % 2)); V.append((math.cos(a) * r, y if y < 0.9 else 0.95 + 0.26 * noise.noise(Vector((math.cos(a) * 1.4, math.sin(a) * 1.4, 7))) + 0.1 * math.cos(a), math.sin(a) * r))
    for j in range(2):
        for i in range(n): k = (i + 1) % n; F.append((j * n + i, (j + 1) * n + i, (j + 1) * n + k, j * n + k))
    V.append((0.03, 0.9, 0)); [F.append((2 * n + i, 3 * n, 2 * n + (i + 1) % n)) for i in range(n)]
    m.add(V, F, "stone", g); m.lathe([(0.29, -0.24), (0.3, -0.22), (0.3, 0.22), (0.28, 0.24)], (0.72, 0.29, 0.22), "stone", 16, g, (math.pi / 2, 0.5, 0)); m.box((0.24, 0.16, 0.2), (0.3, 0.08, 0.55), "stone", 0.03, g, (0.2, 0.6, 0.1))
    return m


def hams():
    """a larder rail on the wall: hams, sausages, herbs"""
    m = M(90)
    for x in (-0.72, 0.72): m.box((0.05, 0.14, 0.2), (x, 1.98, -0.04), "dark", 0.01)
    m.rod((-0.8, 1.96, 0.04), (0.8, 1.96, 0.04), 0.022, "dark", 8)
    for x in (-0.5, 0.34): m.rod((x, 1.94, 0.04), (x, 1.8, 0.05), 0.006, "straw", 5); m.lathe([(0.02, 0.24), (0.028, 0.17), (0.08, 0.08), (0.1, 0.0), (0.07, -0.08), (0.02, -0.11)], (x, 1.58, 0.05), "paint", 11, (0.3, 0.11, 0.05))
    for i in range(5): m.ball(0.032, (-0.12 + 0.03 * math.sin(i), 1.86 - i * 0.085, 0.05), "paint", (0.32, 0.09, 0.05), 8, 6, (0.9, 1.5, 0.9))
    for q in range(9): a = q * 0.7; m.rod((0.08, 1.92, 0.05), (0.08 + 0.06 * math.cos(a), 1.66, 0.05 + 0.04 * math.sin(a)), 0.012, "paint", 5, (0.16, 0.2, 0.08), 0.004)
    for q in range(4): m.ball(0.045, (0.6 + 0.03 * (q % 2), 1.84 - q * 0.075, 0.06), "paint", (0.5, 0.33, 0.12), 8, 6)
    return m


def hole(v=0):
    """where stones have fallen out of a wall: whole courses short of a stone or two, dark behind, the ledge below catching the
    light, what is left of the core lying on it, and a loosened stone or two at the rim. The front is z +; the wall's face is
    at z 0.03 (Structs.Kit.wear) or 0 (RuinFloor), so the dark lies just before it"""
    m = M(91 + v); rows = [4, 5, 3][v]; hh = 1.05 / rows; W = [(-0.34, 0.3), (-0.62, 0.42), (-0.5, 0.66), (-0.28, 0.5), (-0.42, 0.2)]
    if v == 1: W = [(-b_, -a_) for a_, b_ in W]
    if v == 2: W = [(-0.55, 0.12), (-0.7, 0.62), (-0.2, 0.68)]
    for i in range(rows):
        l, r = W[i]; l += m.r.uniform(-0.05, 0.05); r += m.r.uniform(-0.05, 0.05); y0 = -0.52 + i * hh; y1 = y0 + hh; z = 0.045
        j = lambda: m.r.uniform(-0.03, 0.03)
        P = [(l + j(), y0), ((l + r) / 2, y0), (r + j(), y0), (r + j(), y1), ((l + r) / 2, y1), (l + j(), y1)]
        m.add([(x, y, z) for x, y in P], [(0, 1, 4, 5), (1, 2, 3, 4)], "soot", (1, 1, 1))
        below = W[i - 1] if i else (9, 9)   # the bared top of each stone below
        for x0, x1 in ([(l, min(r, below[0])), (max(l, below[1]), r)] if i else [(l, r)]):
            if x1 - x0 > 0.08: m.box((x1 - x0, 0.05, 0.03), ((x0 + x1) / 2, y0 + 0.012, 0.045), "stone", 0.008, (1.0, 1.0, 1.0), (m.r.uniform(-0.1, 0.1), 0, m.r.uniform(-0.03, 0.03)))
        for _ in range(2):   # the wall's rough core
            q = m.r.uniform(0.09, 0.17); x = m.r.uniform(l + 0.12, r - 0.12)
            m.box((q * 1.4, q, 0.05), (x, y0 + q * 0.5 + 0.02, 0.04), "stone", 0.02, (0.34, 0.33, 0.32), (0, m.r.uniform(-0.3, 0.3), m.r.uniform(-0.3, 0.3)))
        if m.r.random() < 0.6:   # one worked loose beside it
            s_ = m.r.choice((-1, 1)); x = l - 0.13 if s_ < 0 else r + 0.13
            m.box((0.27, hh * 0.84, 0.12), (x, (y0 + y1) / 2, 0.035), "stone", 0.022, (0.86, 0.86, 0.86), (m.r.uniform(-0.12, 0.12), s_ * m.r.uniform(0.1, 0.25), m.r.uniform(-0.07, 0.07)))
    return m


def crack(v=0):
    """a crack down a wall: down a stone's side, along the joint under it, now and then through one, with a short branch;
    2.6 m tall, 5 cm at its widest"""
    m = M(97 + v); way = -1 if v else 1

    def strip(P):   # [(x, y, half width)], top down
        n = []
        for i in range(len(P)):
            a, b = Vector(P[max(i - 1, 0)][:2]), Vector(P[min(i + 1, len(P) - 1)][:2]); d = (b - a).normalized(); n.append((-d.y, d.x))
        V = [(p[0] + s_ * n[i][0] * p[2], p[1] + s_ * n[i][1] * p[2], 0.045) for i, p in enumerate(P) for s_ in (-1, 1)]
        m.add(V, [(2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1) for i in range(len(P) - 1)], "soot", (1, 1, 1))
    x = way * -0.15; y = 1.3; P = [(x, y, 0.004)]; fork = []
    while y > -1.2:
        w = 0.008 + 0.019 * (1 - abs(y) / 1.4) * m.r.uniform(0.7, 1.2)
        y -= m.r.uniform(0.12, 0.3); x += m.r.uniform(-0.03, 0.03); P.append((x, y, w))   # down a side
        if m.r.random() < 0.7: x += way * m.r.uniform(0.07, 0.22); y -= m.r.uniform(0.02, 0.07); P.append((x, y, w * 0.8)); way = -way if m.r.random() < 0.35 else way   # along a joint
        if not fork and y < 0.4: fork = [(x, y, w * 0.6)]; [fork.append((fork[-1][0] - way * m.r.uniform(0.06, 0.16), fork[-1][1] - m.r.uniform(0.05, 0.2), w * (0.5 - 0.14 * i))) for i in range(4)]
    P.append((x + 0.02, y - 0.12, 0.002)); strip(P); strip(fork)
    return m


KIT = [("coffin", coffin()), ("coffin_open", coffin(True)), ("tomb", tomb()), ("tomb_broken", tomb(1)), ("niche", niche()), ("niche_b", niche(1)), ("niche_c", niche(2)), ("bones", bonepile()), ("urns", urns()), ("candles", candles()),
       ("cellbars", cellbars()), ("shackles", shackles()), ("ingots", ingots()), ("coins", coinheap()), ("coffer", coffer()), ("coffer_open", coffer(True)), ("telescope", telescope()), ("orrery", orrery()), ("globe", globe()), ("vat", vat()),
       ("timbering", timbering()), ("oreheap", oreheap()), ("rubble", rubble()), ("rubble_small", rubble(1)), ("column", column()), ("hams", hams()), ("hole", hole()), ("hole2", hole(1)), ("hole3", hole(2)), ("crack", crack()), ("crack2", crack(1))]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.view_settings.view_transform = "Standard"
objs = [m.obj(n) for n, m in KIT]
export(objs, "ruin_kit")
tri = lambda o: sum(len(p.vertices) - 2 for p in o.data.polygons)
print("TRIS", sum(tri(o) for o in objs), {o.name: tri(o) for o in objs}, {o.name: tuple(round(q, 2) for q in (o.dimensions.x, o.dimensions.z, o.dimensions.y)) for o in objs})
if PRE: os.makedirs(PRE, exist_ok=True); sheet(objs, "sheet_ruin", 7)
