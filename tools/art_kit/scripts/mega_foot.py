# What you can read at the foot of a giant (scripts/mega_art.gd MegaArt.foot, data/mega.json "foot"): carved panels, armour
# plates and swags of chain, in metres, each standing on its own middle with its front (+z) out from the giant's skin at
# z = 0 (it runs 0.5 m back into it). One file, mega_foot.glb, worn in the giant's own painted sets, no textures of its own.
#   blender -b --python tools/art_kit/scripts/mega_foot.py -- <out dir (assets/models/mega)> [preview dir]
import os
SRC = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "home_props.py")).read()
exec(compile(SRC[:SRC.index("\nKIT = [")], "home_props.py", "exec"), globals())
exec(compile(SRC[SRC.index("\ndef export("):SRC.index("\nbpy.ops.wm.read_factory_settings")], "home_props.py", "exec"), globals())
S = "stone"


def slab(m, W, H, D):
    """a panel with a moulded sill and head and a sunk field"""
    m.box((W, H, 0.5), (0, 0, -0.25 + D * 0.35), S)
    for y, h, d in ((-H / 2 + 0.14, 0.28, D + 0.16), (-H / 2 + 0.36, 0.14, D), (H / 2 - 0.12, 0.24, D + 0.2), (H / 2 - 0.33, 0.14, D)):
        m.box((W + 0.04, h, 0.5 + d), (0, y, -0.25 + d / 2), S, 0.035)
    for s in (-1, 1): m.box((0.18, H - 0.8, 0.5 + D), (s * (W / 2 - 0.09), 0, -0.25 + D / 2), S, 0.03)


def figure(m, x, y, z, k=1.0, kneel=False):
    """a small robed figure in relief, hands before it"""
    if kneel:
        m.box((0.62 * k, 0.34 * k, 0.24), (x + 0.1 * k, y + 0.17 * k, z), S, 0.06); m.box((0.36 * k, 0.62 * k, 0.24), (x - 0.06 * k, y + 0.56 * k, z), S, 0.07, None, (0, 0, -0.3), 0.8)
        m.ball(0.15 * k, (x + 0.13 * k, y + 0.98 * k, z + 0.03), S, None, 9, 6, (0.9, 1.1, 0.9)); m.rod((x + 0.02 * k, y + 0.7 * k, z + 0.1), (x + 0.42 * k, y + 0.52 * k, z + 0.12), 0.055 * k, S, 6)
        m.box((0.12 * k, 0.12 * k, 0.16), (x + 0.44 * k, y + 0.5 * k, z + 0.1), S, 0.02)
    else:
        m.box((0.5 * k, 1.0 * k, 0.24), (x, y + 0.5 * k, z), S, 0.06, None, (0, 0, 0), 0.62); m.box((0.42 * k, 0.4 * k, 0.26), (x, y + 1.08 * k, z), S, 0.08)
        m.ball(0.15 * k, (x, y + 1.42 * k, z + 0.03), S, None, 9, 6, (0.85, 1.15, 0.9))
        for s in (-1, 1): m.rod((x + s * 0.2 * k, y + 1.16 * k, z + 0.08), (x, y + 0.86 * k, z + 0.17), 0.055 * k, S, 6)
        for i in (-1, 0, 1): m.box((0.03 * k, 0.6 * k, 0.05), (x + i * 0.11 * k, y + 0.34 * k, z + 0.12), S)


def frieze_court():
    """the Standing Court: figures that look at the one across, an eye over them"""
    m = M(1); slab(m, 3.8, 3.0, 0.2)
    for i in range(4): figure(m, -1.26 + i * 0.84, -1.04, 0.1, 1.05)
    for i in range(5): m.box((0.24, 0.24, 0.1), (-1.44 + i * 0.72, 0.86, 0.12), S, 0.02, None, (0, 0, math.pi / 4))
    return m


def frieze_king():
    """the Chained King's makers, kneeling to a crown"""
    m = M(2); slab(m, 3.8, 2.6, 0.2)
    for s in (-1, 1):
        for i in range(2):
            m.at((s * (0.78 + i * 0.74), -0.86, 0.1), (0, math.pi if s > 0 else 0, 0)); figure(m, 0, 0, 0 if s < 0 else -0.04, 1.0, True); m.at()
    m.box((0.62, 0.16, 0.2), (0, 0.06, 0.12), S, 0.03)
    for i in range(5): m.box((0.09, 0.34 if i % 2 == 0 else 0.24, 0.16), (-0.25 + i * 0.125, 0.28, 0.12), S, 0.02, None, (0, 0, 0), 0.4)
    for i in range(7): a = math.pi * i / 6; m.box((0.05, 0.3, 0.06), (math.cos(a) * 0.75, 0.2 + math.sin(a) * 0.6, 0.1), S, 0.01, None, (0, 0, a - math.pi / 2))
    m.box((0.3, 0.9, 0.18), (0, -0.5, 0.1), S, 0.03)
    return m


def plate():
    """one great scale of his armour: a rim, a ridge, rivets and a chevron"""
    m = M(3); W, H = 4.6, 5.2; I = "iron"; n = 6
    for i in range(n):   # bowed out across its width
        x0, x1 = -W / 2 + W * i / n, -W / 2 + W * (i + 1) / n; f = lambda x: 0.75 * (1 - (2 * x / W) ** 2)
        a = math.atan2(f(x1) - f(x0), x1 - x0); lo = -H / 2 + 0.5 * abs((x0 + x1) / W)
        m.box((math.hypot(x1 - x0, f(x1) - f(x0)) + 0.03, H / 2 - lo, 0.24), ((x0 + x1) / 2, (H / 2 + lo) / 2, (f(x0) + f(x1)) / 2), I, 0.0, None, (0, -a, 0))
        for y, h in ((H / 2 - 0.2, 0.36), (lo + 0.2, 0.36)): m.box((math.hypot(x1 - x0, f(x1) - f(x0)) + 0.06, h, 0.44), ((x0 + x1) / 2, y, (f(x0) + f(x1)) / 2), I, 0.03, None, (0, -a, 0))
        for y in (H / 2 - 0.2, lo + 0.2): m.ball(0.1, ((x0 + x1) / 2, y, (f(x0) + f(x1)) / 2 + 0.23), I, None, 7, 5)
    m.box((0.3, H - 0.5, 0.34), (0, 0.05, 0.86), I, 0.08)
    for y in (-0.9, 0.2, 1.3):
        for s in (-1, 1): m.rod((s * 0.12, y, 0.86), (s * 1.6, y + 0.8, 0.5), 0.09, I, 6)
    for s in (-1, 1): m.box((0.3, H - 0.8, 0.5), (s * (W / 2 - 0.1), 0.1, 0.02), I, 0.05)
    return m


def link(m, c, rot, L=0.95, r=0.13):
    """one oval link lying along its own x"""
    x0 = m.xf; m.xf = x0 @ Matrix.Translation(c) @ Euler(rot).to_matrix().to_4x4(); R = L * 0.3; h = L / 2 - R; I = "iron"; P = []
    for i in range(5): a = math.pi / 2 - math.pi * i / 4; P.append((h + math.cos(a) * R, math.sin(a) * R, 0))
    for i in range(5): a = -math.pi / 2 - math.pi * i / 4; P.append((-h + math.cos(a) * R, math.sin(a) * R, 0))
    for i in range(len(P)): m.rod(P[i], P[(i + 1) % len(P)], r, I, 6)
    m.xf = x0


def swag():
    """six metres of his chain hung between two ringbolts"""
    m = M(4); W = 6.0; n = 9; drop = 1.5
    f = lambda t: -drop * (1 - (2 * t - 1) ** 2)
    for i in range(n):
        t = (i + 0.5) / n; sl = math.atan2(f(t + 0.02) - f(t - 0.02), W * 0.04)
        link(m, (-W / 2 + W * t, f(t), 0.42 + 0.03 * (i % 2)), (math.pi / 2 if i % 2 else 0.25, 0, sl))
    m.box((0.7, 0.7, 0.9), (-W / 2, 0.1, -0.12), "iron", 0.08); m.lathe([(0.34, -0.09), (0.42, 0), (0.34, 0.09), (0.26, 0)], (-W / 2, -0.06, 0.42), "iron", 12, None, (0, 0, 0), False)
    for x in (-1, 1):
        for y in (-1, 1): m.ball(0.08, (-W / 2 + x * 0.24, 0.1 + y * 0.24, 0.34), "iron", None, 6, 4)
    return m


KIT = [("frieze_court", frieze_court()), ("frieze_king", frieze_king()), ("plate", plate()), ("swag", swag())]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.view_settings.view_transform = "Standard"
objs = [m.obj(n) for n, m in KIT]
export(objs, "mega_foot")
print("TRIS", {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in objs})
if PRE: os.makedirs(PRE, exist_ok=True); sheet(objs, "sheet_foot", 4)
