# The fist of stone Worldpunch brings down on the ground, and what flies round you in Blade Storm when your hands are bare
# (scripts/power_looks.gd _stone_fist): a clenched right hand built of hewn blocks with a fire in the gaps between them, and,
# as a second mesh, the forearm it stands on, broken off at its far end. No textures: slots "stone" and "ember", shade in COLOR_0.
# The hand's own frame (fp_fist.py): the origin is the wrist, +Y runs to the knuckles, the palm faces +X, the thumb is toward
# -Z; one metre across the knuckles. Built with attack_fx_models.py's tools.
#   blender -b --python tools/art_kit/scripts/power_fist.py -- <out dir> [sheet.png]
import os
TOOLS = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "attack_fx_models.py")).read(); END = TOOLS.index("\npick = ")
exec(compile(TOOLS[:END], "attack_fx_models.py", "exec"), globals())
AX = [(a, b, c) for a in (-1, 0, 1) for b in (-1, 0, 1) for c in (-1, 0, 1)]


def hewn(m, c, s, rot=(0, 0, 0), most=1.0):
    """a block (its middle, its size, mm) with every corner knocked off and most edges, no two alike"""
    R = m.r; h = Vector(s) / 2; t = min(s); P = [Vector((x * h.x, y * h.y, z * h.z)) for x, y, z in AX if x and y and z]
    for d in sorted((a for a in AX if sum(map(abs, a)) > 1), key=lambda a: sum(map(abs, a))):
        edge = sum(map(abs, d)) == 2
        if edge and R.random() < 0.25: continue
        n = Vector([v + R.uniform(-0.22, 0.22) for v in d]).normalized()
        P = chip(P, Vector([v * w for v, w in zip(d, h)]) - n * t * R.uniform(0.07, 0.15 if edge else 0.24) * most, n)
    E = Euler(rot).to_matrix(); k = R.uniform(0.8, 1.0)
    lump(m, [E @ p + Vector(c) for p in P], "stone", (k, k, k))


def stone_fist():
    m = M(7); m.at(k=1 / 90)
    for z, l, low in ((-24.8, 0.97, 2.0), (-8.3, 1.05, 0.0), (8.3, 0.99, 2.5), (24.6, 0.84, 7.5)):   # the four fingers: a bone in the hand's back, then three bent round into the palm
        hewn(m, (-3, 47 - low * 0.5, z * 0.93), (21, 64, 14.6), (z * -0.0022, 0, 0.05))
        hewn(m, (17 * l, 93 - low, z), (45 * l, 21, 14.6), (0, 0, -0.06), 1.15)
        hewn(m, (43 * l, 74 - low, z), (19, 32, 14.4), (0, 0, 0.07))
        hewn(m, (31 * l, 54 - low, z), (27, 16, 14.0), (0, 0, 0.12))
    hewn(m, (21, 26, 9), (30, 44, 54)); hewn(m, (20, 34, -31), (36, 46, 21), (0.12, -0.3, -0.25))
    hewn(m, (45, 53, -30), (19, 20, 36), (0.25, 0.5, 0)); hewn(m, (59, 61, -4), (15, 18.5, 33), (0.1, 0.12, 0), 1.2)
    hewn(m, (8, 1, 0), (44, 19, 58))
    for s, c in (((38, 60, 47), (11, 42, -1)), ((38, 14, 44), (16, 89.5, -1)), ((11, 26, 44), (38, 73, -1))): m.box(s, c, "ember", col=(1, 1, 1))
    fist = m.obj("fist"); shade(fist, 14, reach=0.25, vary=0.22)
    m = M(8); m.at(k=1 / 90)
    for i, (y, r) in enumerate(((-31, 25), (-76, 29), (-121, 33))):   # the forearm: three courses of stone round a core of fire
        for j in range(5):
            a = (j + 0.5 * (i % 2)) * TAU / 5 + m.r.uniform(-0.06, 0.06); far = m.r.uniform(-14, 10) if i == 2 else 0.0
            hewn(m, (8 + math.cos(a) * r, y + far / 2, math.sin(a) * r), (17, 43 - far, TAU * r / 5 - 1.0), (0, -a, 0))
    m.lathe([(28, -118), (24, -50), (21, 0)], (8, 0, 0), "ember", 10, (1, 1, 1))
    arm = m.obj("arm"); shade(arm, 14, reach=0.25, vary=0.22)
    return [fist, arm]


MODELS = {stone_fist: 2600}
exec(compile(TOOLS[END:], "attack_fx_models.py", "exec"), globals())
