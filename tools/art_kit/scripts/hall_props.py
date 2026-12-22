# The three big rooms' own pieces (Aldmoor's Great Hall, the Old Kings' Hall, the Gilded Lemon): pillars, roof timbers,
# chandeliers, the dais, the throne's canopy and the wall's tall hangings, lecterns, plinths and the seven crowns, a veiled statue, and the lemonade maker's things. One file,
# hall_kit.glb, read by HomeKit beside home_kit.glb: same slots (the game's own texture sets), same frame (origin on the
# floor at the middle, front to the room; truss and chandelier hang from y = 0). Uses home_props.py's builder.
#   blender -b --python tools/art_kit/scripts/hall_props.py -- <out dir> [preview dir]
import os
SRC = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "home_props.py")).read()
exec(compile(SRC[:SRC.index("\nKIT = [")], "home_props.py", "exec"), globals())
exec(compile(SRC[SRC.index("\ndef export("):SRC.index("\nbpy.ops.wm.read_factory_settings")], "home_props.py", "exec"), globals())
LEMON, LEAF, PALE = (0.8, 0.56, 0.05), (0.07, 0.2, 0.05), (0.78, 0.68, 0.3)


def lemon(m, x, y, z, k=1.0, a=0.0, green=0.0):
    """a lemon lying down, its nipple along a"""
    c = tuple(q * m.r.uniform(0.85, 1.08) for q in LEMON); r = 0.036 * k; x0 = m.xf
    m.xf = x0 @ Matrix.Translation((x, y, z)) @ Matrix.Rotation(a, 4, "Y") @ Matrix.Rotation(math.pi / 2, 4, "Z")
    m.lathe([(0.0, -1.5 * r), (0.32 * r, -1.36 * r), (0.8 * r, -0.85 * r), (r, 0), (0.8 * r, 0.85 * r), (0.34 * r, 1.32 * r), (0.2 * r, 1.55 * r), (0.0, 1.62 * r)], (0, 0, 0), "paint", 9, c, cap=False); m.xf = x0


def half(m, x, y, z, k=1.0):
    """half a lemon, cut side up"""
    r = 0.036 * k; m.lathe([(0.0, 0), (0.7 * r, 0.25 * r), (r, 1.1 * r)], (x, y, z), "paint", 10, LEMON, cap=False)
    m.lathe([(0.84 * r, 1.12 * r), (r, 1.1 * r)], (x, y, z), "paint", 10, CREAM, cap=False); m.lathe([(0.0, 1.13 * r), (0.84 * r, 1.12 * r)], (x, y, z), "paint", 10, (0.85, 0.66, 0.16), cap=False)


def leaf(m, p, d, l, col=LEAF):
    d = Vector(d).normalized(); s = d.cross(Vector((0, 1, 0))); s = (s if s.length > 0.05 else Vector((1, 0, 0))).normalized() * l * 0.27; p = Vector(p); up = Vector((0, l * 0.12, 0))
    c = tuple(q * m.r.uniform(0.7, 1.5) for q in col); m.add([p, p + d * l * 0.5 + s + up, p + d * l, p + d * l * 0.5 - s + up], [(0, 1, 2, 3), (3, 2, 1, 0)], "paint", c)


def hung(m, us, vs, fn, back=None):
    """a red cloth worked in gold, on a grid of its own lines: fn(u, v) -> (point, its fold's shade 0..1, is it gold thread
    here). Its face looks along u x v; back: where its other side lies, a little behind (None: it hangs on a wall)"""
    G = [[fn(u, v) for u in us] for v in vs]
    for j in range(len(vs) - 1):
        for i in range(len(us) - 1):
            Q = [G[j][i], G[j][i + 1], G[j + 1][i + 1], G[j + 1][i]]; g = fn((us[i] + us[i + 1]) / 2, (vs[j] + vs[j + 1]) / 2)[2]
            slot = "gold" if g else "wool"; c = tuple(((0.6 + 0.4 * p[1]) if g else (0.42 + 0.58 * p[1]),) * 3 for p in Q)
            m.add([p[0] for p in Q], [(0, 1, 2, 3)], slot, c)
            if back: m.add([p[0] + Vector(back) for p in Q[::-1]], [(0, 1, 2, 3)], slot, c[::-1])


def pillar(v=0):
    """a clustered column, 0.9 square at the foot and 6.5 high"""
    m = M(200); g = (0.95, 0.94, 0.92); H = 6.5
    m.box((0.92, 0.3, 0.92), (0, 0.15, 0), "stone", 0.03, g); m.box((0.84, 0.16, 0.84), (0, 0.37, 0), "stone", 0.05, g)
    m.lathe([(0.41, 0.45), (0.42, 0.5), (0.36, 0.56), (0.33, 0.62)], (0, 0, 0), "stone", 16, g)
    m.lathe([(0.27, 0.6), (0.27, H - 0.75)], (0, 0, 0), "stone", 12, (0.86, 0.85, 0.84), cap=False)
    for i in range(8):   # the shafts round it
        a = i * math.pi / 4; r = 0.095 if i % 2 == 0 else 0.06; x, z = math.cos(a) * 0.27, math.sin(a) * 0.27
        m.lathe([(r * 1.35, 0.6), (r * 1.35, 0.66), (r, 0.72), (r, H - 0.78)], (x, 0, z), "stone", 9, g, cap=False)
    for y in (2.55, H - 0.84): m.lathe([(0.36, y - 0.05), (0.4, y - 0.025), (0.4, y + 0.025), (0.36, y + 0.05)], (0, 0, 0), "stone", 20, g)
    m.lathe([(0.34, H - 0.79), (0.36, H - 0.62), (0.44, H - 0.36), (0.5, H - 0.28)], (0, 0, 0), "stone", 16, g)
    for i in range(8):   # leaves on the capital
        a = i * math.pi / 4 + 0.39; m.at((math.cos(a) * 0.36, H - 0.76, math.sin(a) * 0.36), (0, -a + math.pi / 2, 0)); m.box((0.15, 0.34, 0.05), (0, 0.17, 0.02), "stone", 0.022, g, (0.32, 0, 0), 0.6); m.ball(0.05, (0, 0.35, 0.1), "stone", g, 8, 5); m.at()
    m.box((0.98, 0.14, 0.98), (0, H - 0.21, 0), "stone", 0.03, g); m.box((0.9, 0.16, 0.9), (0, H - 0.07, 0), "stone", 0.02, g)
    return m


def truss(v=0):
    """a roof timber across an 18 m hall: a tie beam on curved braces, stone corbels in the walls; hangs from y = 0"""
    m = M(202); W = 18.0
    m.box((W, 0.34, 0.3), (0, -0.17, 0), "dark", 0.03); m.box((W, 0.05, 0.36), (0, -0.36, 0), "wood", 0.015)
    for s_ in (-1, 1):
        x = s_ * W / 2
        m.box((0.24, 1.5, 0.26), (x - s_ * 0.13, -1.1, 0), "dark", 0.025); m.box((0.34, 0.26, 0.4), (x - s_ * 0.17, -1.95, 0), "stone", 0.03, (0.95,) * 3); m.box((0.24, 0.2, 0.3), (x - s_ * 0.12, -2.16, 0), "stone", 0.05, (0.95,) * 3, (0, 0, 0), 0.6)
        P = [(x - s_ * (0.2 + 2.0 * (1 - math.cos(t * math.pi / 2))), -1.78 + 1.42 * math.sin(t * math.pi / 2)) for t in [i / 7 for i in range(8)]]
        for a, b in zip(P, P[1:]):
            d = math.hypot(b[0] - a[0], b[1] - a[1]); m.box((d * 1.08, 0.2, 0.2), ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, 0), "dark", 0.02, (0.92,) * 3, (0, 0, math.atan2(b[1] - a[1], b[0] - a[0])))
    for x in (-6, -3, 0, 3, 6): m.ball(0.12, (x, -0.42, 0), "gold" if x == 0 else "dark", None, 10, 6, (1, 0.6, 1))
    return m


def chandelier(v=0):
    """an iron wheel of candles on a chain, 2 m down from the ceiling (y = 0)"""
    m = M(204); y = -2.0; R = 0.78
    m.lathe([(0.14, -0.06), (0.14, 0.0)], (0, 0, 0), "iron", 12)
    for i in range(16): m.box((0.055 if i % 2 else 0.018, 0.085, 0.018 if i % 2 else 0.055), (0, -0.1 - i * 0.07, 0), "iron", 0.006)
    m.ball(0.06, (0, -1.24, 0), "iron", None, 10, 6)
    for i in range(4): a = i * math.pi / 2; m.rod((0, -1.25, 0), (math.cos(a) * R, y, math.sin(a) * R), 0.014, "iron", 6)
    m.lathe([(R - 0.03, y - 0.05), (R + 0.03, y - 0.05), (R + 0.035, y + 0.05), (R - 0.035, y + 0.05), (R - 0.03, y - 0.05)], (0, 0, 0), "iron", 28, cap=False)
    for i in range(2): a = i * math.pi / 2 + math.pi / 4; m.rod((-math.cos(a) * R, y, -math.sin(a) * R), (math.cos(a) * R, y, math.sin(a) * R), 0.018, "iron", 6)
    m.ball(0.09, (0, y, 0), "gold", None, 12, 7)
    for i in range(10):
        a = i * math.pi / 5; x, z = math.cos(a) * R, math.sin(a) * R; h = 0.13 + 0.03 * (i % 3)
        m.lathe([(0.02, 0.05), (0.055, 0.075), (0.06, 0.09), (0.0, 0.085)], (x, y, z), "iron", 9, cap=False); m.lathe([(0.021, 0.085), (0.019, 0.085 + h)], (x, y, z), "paint", 8, CREAM)
        m.lathe([(0.0, 0.0), (0.012, 0.018), (0.008, 0.042), (0.0, 0.07)], (x, y + 0.088 + h, z), "glow", 6, (1, 1, 1), cap=False)
    return m


def dais(v=0):
    """the throne's platform, 4.4 x 0.5 x 3.0: two steps round the front and sides, a runner down the middle"""
    m = M(206); g = (0.95, 0.93, 0.9)
    for w, d, y, h in ((4.6, 3.0, 0.0, 0.17), (4.15, 2.72, 0.17, 0.17), (3.7, 2.44, 0.34, 0.16)):
        z = -1.5 + d / 2; m.box((w, h - 0.045, d), (0, y + (h - 0.045) / 2, z), "stone", 0.01, (0.8, 0.79, 0.77)); m.box((w + 0.05, 0.05, d + 0.025), (0, y + h - 0.025, z + 0.012), "stone", 0.016, g)
    def fn(u, t):
        P = [(-1.49, 0.512), (0.985, 0.512), (0.985, 0.352), (1.263, 0.35), (1.263, 0.182), (1.545, 0.18), (1.545, 0.012), (1.62, 0.012)]; q = t * (len(P) - 1); i = min(int(q), len(P) - 2); f = q - i
        return Vector(((u - 0.5) * 1.5, P[i][1] + (P[i + 1][1] - P[i][1]) * f, P[i][0] + (P[i + 1][0] - P[i][0]) * f)), 1.0, abs(u - 0.5) > 0.44
    hung(m, [0, 0.06, 0.5, 0.94, 1], [i / 7 for i in range(7, -1, -1)], fn)
    return m


def tower(x, y):
    """Aldmoor's arms (the banner's gold tower), 1 across the foot, its foot at y = 0"""
    x = abs(x)
    return (0 < y < 0.16 and x < 0.5) or (0.16 <= y < 0.92 and x < 0.41 and not (y < 0.5 and x < 0.1)) or (0.92 <= y < 1.2 and (x < 0.13 or 0.26 < x < 0.41))


TOWX, TOWY = (0.1, 0.13, 0.26, 0.41, 0.5), (0, 0.16, 0.5, 0.92, 1.2)


def lines(a, b, marks, step):
    """grid lines from a to b: every mark, and none further apart than step"""
    L = sorted({a, b} | {q for q in marks if a < q < b}); out = []
    for p, q in zip(L, L[1:]): n = max(1, math.ceil((q - p) / step - 1e-6)); out += [p + (q - p) * i / n for i in range(n)]
    return out + [b]


def hanging(v=0):
    """a tall hanging for a great hall's wall: red, bordered in gold, Aldmoor's tower on it; its rod 5.5 m up"""
    m = M(212); W, Y0, Y1, TY, TK = 0.95, 1.15, 5.42, 2.95, 1.05; F = 2 * math.pi / 0.38
    def fn(x, y):
        a = 0.034 * min(1.0, max(0.25, (abs(x) - 0.4) / 0.3)) * (1 - 0.35 * max(0, (y - 4.6) / 0.8)); w = x * F + 0.5 * math.sin(y * 1.1) + 1.1
        tail = 0.42 * (1 - abs(x) / W) * max(0.0, 1 - (y - Y0) / 1.0) ** 1.3; e = W - abs(x); b = y - Y0
        return Vector((x, y - tail, 0.055 + a * math.cos(w))), 0.5 + 0.5 * math.cos(w) * a / 0.034, e < 0.085 or b < 0.085 or 0.15 < min(e, b) < 0.18 or tower(x / TK, (y - TY) / TK)
    X = [q * TK for q in TOWX] + [W - 0.085, W - 0.15, W - 0.18]; X = lines(-W, W, [0.0] + X + [-q for q in X], 0.062)
    hung(m, X, lines(Y0, Y1, [Y0 + 0.085, Y0 + 0.15, Y0 + 0.18, Y0 + 0.5] + [TY + q * TK for q in TOWY], 0.42), fn)
    for i in range(33):   # its fringe
        x = -W + 0.02 + i * (2 * W - 0.04) / 32; p = fn(x, Y0)[0]; m.box((0.034, 0.1, 0.012), (x, p.y - 0.045, p.z), "gold", 0.0, (m.r.uniform(0.7, 1.0),) * 3, (0, 0, 0), 1.25)
    m.lathe([(0.0, -0.3), (0.05, -0.28), (0.035, -0.1), (0.045, -0.06), (0.02, 0.0)], (0, Y0 - 0.44, 0.07), "gold", 9, cap=False)
    m.rod((-W - 0.12, Y1 + 0.05, 0.07), (W + 0.12, Y1 + 0.05, 0.07), 0.032, "dark", 10)
    for i in range(7): m.box((0.09, 0.17, 0.09), (-W + 0.07 + i * (2 * W - 0.14) / 6, Y1 + 0.03, 0.07), "wool", 0.012, (0.8,) * 3)   # the loops it hangs by
    for s_ in (-1, 1): m.ball(0.062, (s_ * (W + 0.16), Y1 + 0.05, 0.07), "gold", None, 12, 8); m.box((0.05, 0.05, 0.09), (s_ * (W + 0.07), Y1 + 0.05, 0.035), "iron", 0.006)
    return m


def canopy(v=0):
    """over the throne on its dais (dais top 0.5): two carved posts, a gilded roof with a red valance, and the cloth of
    estate behind; its back to the wall, z = 0"""
    m = M(214); PX, PZ, Y = 1.66, 2.02, 4.72
    for s_ in (-1, 1):   # the posts, a gold ribbon winding up each
        m.box((0.24, 0.16, 0.24), (s_ * PX, 0.57, PZ), "dark", 0.02); m.box((0.27, 0.03, 0.27), (s_ * PX, 0.66, PZ), "gold", 0.008)
        m.lathe([(0.1, 0.67), (0.1, 0.72), (0.06, 0.8), (0.085, 0.95), (0.062, 1.1), (0.06, 2.55), (0.055, 4.28), (0.06, 4.4), (0.1, 4.6), (0.11, Y)], (s_ * PX, 0, PZ), "dark", 16)
        for y, r in ((1.1, 0.078), (2.6, 0.078), (4.3, 0.074)): m.lathe([(r - 0.018, y - 0.035), (r, y - 0.02), (r, y + 0.02), (r - 0.018, y + 0.035)], (s_ * PX, 0, PZ), "gold", 16)
        m.tube([(s_ * (PX + 0.064 * math.cos(q * 0.62)), 2.68 + q * 0.0395, PZ + 0.064 * math.sin(q * 0.62)) for q in range(40)], 0.011, "gold", 5)
    zc = 1.12
    for w, h, d, y, slot, ch in ((3.56, 0.08, 2.2, Y + 0.04, "dark", 0.02), (3.44, 0.34, 2.14, Y + 0.24, "dark", 0.01), (3.52, 0.04, 2.18, Y + 0.12, "gold", 0.012), (3.56, 0.04, 2.2, Y + 0.38, "gold", 0.012), (3.72, 0.1, 2.28, Y + 0.45, "dark", 0.035), (3.78, 0.035, 2.31, Y + 0.515, "gold", 0.012)):
        m.box((w, h, d), (0, y, zc + (d - 2.2) / 2), slot, ch)
    fz, T = zc + 1.1 + 0.075, Y + 0.53
    for i in range(9): m.ball(0.052, ((i - 4) * 0.4, Y + 0.25, zc + 1.045), "gold", None, 10, 6, (1, 1, 0.5))   # studs along the frieze
    for i in range(14):   # the cresting: leaves on the cornice, a tower in the middle
        x = (i - 6.5) * 0.262
        if abs(x) > 0.4: m.ball(0.075, (x, T + 0.07, fz), "gold", None, 8, 6, (0.75, 1.5, 0.35))
    for s_ in (-1, 1):
        for i in range(7): m.ball(0.075, (s_ * 1.82, T + 0.07, 0.2 + i * 0.3), "gold", None, 8, 6, (0.35, 1.5, 0.75))
        m.lathe([(0.075, 0), (0.08, 0.05), (0.035, 0.1), (0.07, 0.19), (0.06, 0.27), (0.015, 0.36), (0.0, 0.46)], (s_ * 1.8, T - 0.01, fz - 0.02), "gold", 12)
    k = 0.62
    for P in ([(-0.5, 0), (0.5, 0), (0.5, 0.16), (-0.5, 0.16)], [(-0.41, 0.16), (0.41, 0.16), (0.41, 0.92), (-0.41, 0.92)], [(-0.41, 0.92), (-0.26, 0.92), (-0.26, 1.2), (-0.41, 1.2)], [(-0.13, 0.92), (0.13, 0.92), (0.13, 1.2), (-0.13, 1.2)], [(0.26, 0.92), (0.41, 0.92), (0.41, 1.2), (0.26, 1.2)]):
        slab(m, [(x * k, T - 0.01 + y * k) for x, y in P], fz - 0.05, fz + 0.02, "gold")
    m.box((0.2 * k, 0.34 * k, 0.02), (0, T + 0.33 * k, fz + 0.015), "soot", 0.0, (1, 1, 1))
    F = 2 * math.pi / 0.3
    def back(x, y):   # the cloth of estate
        a = 0.032 * min(1.0, max(0.25, (abs(x) - 0.35) / 0.3)); w = x * F + 0.4 * math.sin(y * 1.3); e = 1.5 - abs(x)
        return Vector((x, y, 0.06 + a * math.cos(w))), 0.5 + 0.5 * math.cos(w) * a / 0.032, e < 0.1 or 0.17 < e < 0.2 or tower(x / 0.78, (y - 3.5) / 0.78)
    X = [q * 0.78 for q in TOWX] + [1.4, 1.33, 1.3]
    hung(m, lines(-1.5, 1.5, [0.0] + X + [-q for q in X], 0.055), lines(0.5, Y, [3.5 + q * 0.78 for q in TOWY], 0.6), back)
    def valance(L):
        n = max(2, round(2 * L / 0.62))
        def fn(x, y):   # y 0 at the top, 1 at the hem
            q = (x + L) / (2 * L) * n; s_ = abs(math.sin(math.pi * q)); w = q * 6 * math.pi
            return Vector((x, Y + 0.02 - y * (0.34 + 0.2 * s_), 0.02 * math.cos(w) * y)), 0.55 + 0.45 * math.cos(w) * (0.4 + 0.6 * y), y > 0.86 or y < 0.07
        hung(m, lines(-L, L, [], 2 * L / n / 12), [1.0, 0.86, 0.6, 0.35, 0.07, 0], fn, (0, 0, -0.01))
        for i in range(n * 9): x = -L + (i + 0.5) * 2 * L / (n * 9); p = fn(x, 1.0)[0]; m.box((0.03, 0.075, 0.012), (x, p.y - 0.03, p.z), "gold", 0.0, (m.r.uniform(0.7, 1.0),) * 3, (0, 0, 0), 1.25)
    m.at((0, 0, 2.2), (0, 0, 0)); valance(1.76)
    for s_ in (-1, 1): m.at((s_ * 1.76, 0, 1.12), (0, s_ * math.pi / 2, 0)); valance(1.07)
    m.at()
    for s_ in (-1, 1):   # a curtain at each side, tied back to the wall
        K = [(4.7, 1.0), (3.6, 0.86), (2.6, 0.5), (2.1, 0.24), (1.9, 0.27), (1.2, 0.4), (0.52, 0.46)]
        def side(u, y, s_=s_):
            i = next(q for q in range(len(K) - 1) if K[q + 1][0] <= y + 1e-6); f = (K[i][0] - y) / (K[i][0] - K[i + 1][0]); w = K[i][1] + (K[i + 1][1] - K[i][1]) * f; c = u * 2 * math.pi * 5
            return Vector((s_ * (1.64 + 0.045 * math.cos(c)), y, 0.1 + u * w)), 0.5 + 0.5 * math.cos(c), u > 0.93
        hung(m, [i / 40 for i in range(41)][::-s_], [q[0] for q in K[::-1]], side, (-s_ * 0.01, 0, 0))
        m.box((0.16, 0.07, 0.29), (s_ * 1.64, 2.05, 0.22), "gold", 0.025)
    return m


def easel(v=0):
    """a stand for a notice board (Signs.board leans on it: 1.2 m up, tilted 0.154)"""
    m = M(216)
    for s_ in (-1, 1): m.rod((s_ * 0.4, 0.0, 0.22), (s_ * 0.13, 1.72, -0.045), 0.026, "dark", 8, None, 0.02); m.ball(0.034, (s_ * 0.4, 0.03, 0.216), "gold", None, 8, 6)
    m.rod((0, 0.0, -0.4), (0, 1.62, -0.07), 0.024, "dark", 8, None, 0.02); m.ball(0.032, (0, 0.03, -0.394), "gold", None, 8, 6)
    m.box((0.4, 0.09, 0.05), (0, 1.66, -0.05), "dark", 0.012); m.lathe([(0.03, 0), (0.045, 0.03), (0.05, 0.07), (0.015, 0.13), (0.0, 0.17)], (0, 1.7, -0.05), "gold", 10)
    m.box((1.0, 0.045, 0.12), (0, 0.83, 0.135), "dark", 0.012); m.box((1.0, 0.03, 0.02), (0, 0.865, 0.19), "dark", 0.006)
    return m


def lectern(v=0):
    m = M(208)
    for a in (0, math.pi / 2): m.box((0.5, 0.07, 0.1), (0, 0.035, 0), "dark", 0.012, None, (0, a + math.pi / 4, 0))
    m.lathe([(0.1, 0.06), (0.1, 0.1), (0.055, 0.15), (0.045, 0.3), (0.06, 0.48), (0.045, 0.66), (0.05, 0.78), (0.1, 0.86)], (0, 0, 0), "wood", 12)
    m.at((0, 0.93, 0), (0.42, 0, 0))
    m.box((0.56, 0.04, 0.42), (0, 0, 0), "wood", 0.01); m.box((0.56, 0.05, 0.03), (0, 0.03, 0.2), "dark", 0.008)
    for s_ in (-1, 1): m.box((0.02, 0.07, 0.4), (s_ * 0.27, -0.03, 0), "dark", 0.006)
    m.box((0.46, 0.02, 0.32), (0, 0.032, 0.0), "leather", 0.006, (0.9, 0.5, 0.4))
    for s_ in (-1, 1):
        m.sheet(lambda u, t, s_=s_: Vector((s_ * u * 0.215, 0.045 + 0.032 * math.sin(min(1.0, u * 2.2 + 0.15) * math.pi * 0.62) - 0.012 * u, s_ * (t - 0.5) * 0.3)), 7, 9, "paint", None, lambda u, t: CREAM if (0.16 > u or u > 0.86 or t < 0.12 or t > 0.88 or int(t * 9) % 2 == 0) else (0.4, 0.32, 0.22))
        m.box((0.2, 0.026, 0.295), (s_ * 0.108, 0.05, 0), "paint", 0.004, (0.62, 0.52, 0.34))
    m.box((0.03, 0.004, 0.36), (0.02, 0.082, 0.02), "paint", 0.0, RED); m.at()
    candle(m, 0.23, 1.02, -0.17, 0.1)
    return m


def plinth(v=0):
    """a stone pedestal a metre high with a cushion on it"""
    m = M(210); g = (0.95, 0.94, 0.92)
    m.box((0.72, 0.12, 0.72), (0, 0.06, 0), "stone", 0.02, g); m.box((0.64, 0.08, 0.64), (0, 0.16, 0), "stone", 0.03, g)
    m.box((0.5, 0.62, 0.5), (0, 0.5, 0), "stone", 0.02, (0.84, 0.83, 0.82), (0, 0, 0), 1.08)
    for a in range(4): m.at((0, 0.5, 0), (0, a * math.pi / 2, 0)); m.box((0.3, 0.4, 0.02), (0, 0, 0.262), "stone", 0.01, g, (-0.035, 0, 0)); m.at()
    m.box((0.6, 0.06, 0.6), (0, 0.84, 0), "stone", 0.02, g); m.box((0.68, 0.07, 0.68), (0, 0.9, 0), "stone", 0.02, g)
    m.pad((0.46, 0.11, 0.46), (0, 0.985, 0), "wool", (1, 1, 1), (9, 9), 0.4)
    for sx in (-1, 1):
        for sz in (-1, 1): m.ball(0.022, (sx * 0.215, 0.97, sz * 0.215), "gold", None, 7, 5); m.lathe([(0.018, -0.07), (0.01, -0.01)], (sx * 0.225, 0.965, sz * 0.225), "gold", 6)
    return m


def crown(i):
    """the seven crowns of the Old Kings (Vast.CROWNS, in order): each its own shape"""
    m = M(220 + i); R = 0.15; SQ = 0.94
    n, h, shape = [(0, 0.05, "plain"), (8, 0.11, "wave"), (8, 0.13, "star"), (6, 0.1, "leaf"), (5, 0.17, "spike"), (4, 0.09, "cross"), (6, 0.13, "arch")][i]
    m.lathe([(R - 0.012, 0), (R, 0), (R + 0.004, 0.012), (R, 0.024), (R + 0.002, 0.052), (R + 0.006, 0.062), (R, 0.07), (R - 0.012, 0.07), (R - 0.012, 0)], (0, 0, 0), "gold", 30, cap=False, squash=SQ)
    for k in range(n):
        a = 2 * math.pi * k / n; m.at((math.cos(a) * (R - 0.004), 0.066, math.sin(a) * (R - 0.004) * SQ), (0, math.pi / 2 - a, 0))
        if shape == "wave": m.box((0.07, h, 0.012), (0, h / 2, 0.005), "gold", 0.005, None, (0.16, 0, 0), 0.3); m.ball(0.017, (0, h + 0.012, 0.022), "paint", (0.7, 0.72, 0.68), 8, 6)
        elif shape == "star": m.box((0.014, h, 0.01), (0, h / 2, 0), "gold", 0.003); [m.box((0.075, 0.013, 0.01), (0, h + 0.02, 0), "gold", 0.004, None, (0, 0, q * math.pi / 3)) for q in range(3)]
        elif shape == "leaf": m.box((0.045, 0.05, 0.01), (0, 0.022, 0), "gold", 0.004, None, (0, 0, 0), 0.5); m.ball(0.03, (0, 0.075, 0), "gold", None, 8, 6, (0.95, 1.5, 0.3)); [m.ball(0.018, (s_ * 0.03, 0.055, 0), "gold", None, 7, 5, (1.3, 0.9, 0.3)) for s_ in (-1, 1)]
        elif shape == "spike": m.lathe([(0.02, 0), (0.013, h * 0.6), (0.0, h)], (0, 0, 0), "gold", 5); m.ball(0.011, (0, h * 0.62, 0.012), "paint", BLUE, 7, 5)
        elif shape == "cross": m.box((0.02, h, 0.012), (0, h / 2, 0), "gold", 0.003); m.box((0.07, 0.02, 0.012), (0, h * 0.6, 0), "gold", 0.003)
        elif shape == "arch": m.box((0.03, 0.06, 0.012), (0, 0.03, 0), "gold", 0.004); m.at(); P = [(math.cos(a) * R * math.cos(t), 0.12 + 0.13 * math.sin(t), math.sin(a) * R * SQ * math.cos(t)) for t in [q * math.pi / 12 for q in range(7)]]; m.tube(P, 0.008, "gold", 6)
        m.at(); b = a + math.pi / n; m.ball(0.013, (math.cos(b) * (R + 0.003), 0.037, math.sin(b) * (R + 0.003) * SQ), "paint", [RED, TEAL, WHITE, GREEN, BLUE, PURPLE, RED][i], 8, 5)
    if shape == "arch": m.ball(0.028, (0, 0.265, 0), "gold", None, 10, 6); m.at((R * 0.97, 0, 0.04), (0.3, 0, 0)); m.box((0.02, 0.062, 0.005), (0, 0.032, 0), "soot", 0.0, (1, 1, 1)); m.at()   # the crack
    return m


def veiled(v=0):
    """a statue under a sheet, corded round the middle: a giant nobody has found yet"""
    m = M(230); n = 88; K = [(0.62, 0.0), (0.56, 0.12), (0.5, 0.5), (0.45, 0.9), (0.4, 1.12), (0.47, 1.4), (0.5, 1.62), (0.42, 1.78), (0.24, 1.88), (0.2, 1.95), (0.22, 2.08), (0.17, 2.22), (0.0, 2.27)]
    def fn(u, t):
        q = t * (len(K) - 1); i = min(int(q), len(K) - 2); f = q - i; r = K[i][0] + (K[i + 1][0] - K[i][0]) * f; y = K[i][1] + (K[i + 1][1] - K[i][1]) * f; a = -2 * math.pi * u
        w = max(0.0, 1 - y / 2.0); r *= 1 + (0.035 + 0.1 * w) * math.sin(a * 11 + 1.3 * math.sin(a * 2) + y * 1.1) + 0.05 * math.sin(a * 3 + 1)
        return Vector((math.cos(a) * r * (1.12 if y < 1.8 else 1), y, math.sin(a) * r * 0.86))
    def shade(u, t):   # the folds' own shade: the alcoves have only flat light, and an unshaded sheet stood there like a cut-out
        q = t * (len(K) - 1); i = min(int(q), len(K) - 2); y = K[i][1] + (K[i + 1][1] - K[i][1]) * (q - i); a = -2 * math.pi * u; f = 0.5 + 0.5 * math.sin(a * 11 + 1.3 * math.sin(a * 2) + y * 1.1)
        k = (1.0 - (0.3 if y < 1.7 else 0.15) * (1 - f) ** 1.2) * (1 - 0.2 * math.exp(-((y - 1.86) / 0.09) ** 2)) * (1 - 0.15 * math.exp(-((y - 1.1) / 0.07) ** 2)) * (0.88 + 0.12 * min(1, y / 1.6)) * (0.95 + 0.05 * math.sin(a + 0.9))   # (the game reads cloth colours as sRGB: half here is a fifth there)
        return (0.95 * k, 0.92 * k, 0.88 * k)
    m.sheet(fn, n, 36, "cloth", None, shade)
    P = [(math.cos(a) * 0.485, 1.1 + 0.02 * math.sin(3 * a), math.sin(a) * 0.375) for a in [q * math.pi / 12 for q in range(25)]]; m.tube(P, 0.02, "gold", 6)
    for s_ in (-1, 1): m.rod((s_ * 0.03, 1.1, 0.38), (s_ * 0.07, 0.72, 0.45), 0.017, "gold", 6); m.lathe([(0.04, -0.12), (0.022, 0)], (s_ * 0.07, 0.72, 0.45), "gold", 7)
    return m


def giantbase(v=0):
    """what a giant's likeness stands on: 1.6 square, half a metre high"""
    m = M(232); g = (0.95, 0.94, 0.92)
    m.box((1.62, 0.14, 1.62), (0, 0.07, 0), "stone", 0.025, g); m.box((1.44, 0.24, 1.44), (0, 0.25, 0), "stone", 0.01, (0.82, 0.81, 0.8)); m.box((1.58, 0.13, 1.58), (0, 0.435, 0), "stone", 0.03, g)
    for a in range(4): m.at((0, 0, 0), (0, a * math.pi / 2, 0)); m.box((0.7, 0.15, 0.02), (0, 0.255, 0.725), "gold", 0.006, (0.8, 0.8, 0.8)); m.at()
    return m


# ------------------------------------------------------------------ the Gilded Lemon's
def press(v=0):
    """a lemon press: a slatted tub under a wooden frame, an iron screw with its bar, a trough and the jug it fills"""
    m = M(240)
    m.box((0.92, 0.1, 0.74), (0, 0.42, 0), "wood", 0.014)
    for sx in (-1, 1):
        for sz in (-1, 1): m.box((0.09, 0.37, 0.09), (sx * 0.38, 0.185, sz * 0.29), "dark", 0.01)
        m.box((0.12, 1.42, 0.13), (sx * 0.4, 1.16, 0), "dark", 0.014); m.box((0.1, 0.16, 0.36), (sx * 0.4, 0.52, 0), "dark", 0.012)
    m.box((1.02, 0.17, 0.2), (0, 1.84, 0), "wood", 0.02); m.box((0.26, 0.08, 0.24), (0, 1.96, 0), "iron", 0.012)
    for i in range(18): a = 2 * math.pi * i / 18; m.at((math.cos(a) * 0.27, 0.75, math.sin(a) * 0.27), (0, math.pi / 2 - a, 0)); m.box((0.082, 0.5, 0.022), (0, 0, 0), "wood", 0.006); m.at()
    for y in (0.58, 0.75, 0.93): m.lathe([(0.284, y - 0.014), (0.29, y - 0.014), (0.29, y + 0.014), (0.284, y + 0.014)], (0, 0, 0), "iron", 24, cap=False)
    m.lathe([(0.0, 0.93), (0.255, 0.93)], (0, 0, 0), "paint", 18, (0.5, 0.36, 0.05), cap=False)
    for i in range(13): a = i * 2.4; q = 0.055 * math.sqrt(i); lemon(m, math.cos(a) * q, 0.955, math.sin(a) * q, 1.0, a)
    m.lathe([(0.0, 1.1), (0.22, 1.1), (0.22, 1.16), (0.06, 1.2), (0.05, 1.25)], (0, 0, 0), "dark", 18); m.lathe([(0.036, 1.2), (0.036, 2.12)], (0, 0, 0), "iron", 10)
    for i in range(24): m.lathe([(0.036, 1.24 + i * 0.026), (0.047, 1.253 + i * 0.026), (0.036, 1.262 + i * 0.026)], (0, 0, 0), "iron", 10, cap=False)
    m.rod((-0.42, 2.1, 0.12), (0.42, 2.1, -0.12), 0.02, "wood", 8); m.ball(0.032, (-0.42, 2.1, 0.12), "wood", None, 8, 5); m.ball(0.032, (0.42, 2.1, -0.12), "wood", None, 8, 5); m.lathe([(0.055, 2.06), (0.055, 2.14)], (0, 0, 0), "iron", 10)
    m.lathe([(0.0, 0.475), (0.34, 0.475), (0.355, 0.53), (0.335, 0.53), (0.32, 0.49)], (0, 0, 0), "iron", 22, cap=False); m.box((0.09, 0.03, 0.2), (0, 0.49, 0.41), "iron", 0.006, None, (0.2, 0, 0))
    jug(m, 0.0, 0.0, 0.5, 1.7, (0.5, 0.42, 0.28)); half(m, -0.34, 0.47, 0.28, 1.1); half(m, -0.24, 0.47, 0.32, 1.1); lemon(m, 0.3, 0.505, 0.3, 1.0, 0.7)
    return m


def lemontree(v=0):
    """a lemon tree in a clay pot, a man's height"""
    m = M(242)
    m.lathe([(0.2, 0), (0.22, 0.02), (0.29, 0.36), (0.32, 0.37), (0.33, 0.44), (0.3, 0.45), (0.27, 0.4), (0.0, 0.4)], (0, 0, 0), "paint", 20, CLAY, cap=False); m.lathe([(0.0, 0.405), (0.275, 0.4)], (0, 0, 0), "paint", 16, (0.06, 0.04, 0.02), cap=False)
    for y in (0.15,): m.lathe([(0.247, y - 0.01), (0.258, y), (0.25, y + 0.012)], (0, 0, 0), "paint", 20, (0.36, 0.15, 0.06), cap=False)
    T = [(0, 0.4, 0), (0.02, 0.7, 0.01), (-0.015, 0.98, 0.02), (0.01, 1.2, 0)]
    for (a, b), r in zip(zip(T, T[1:]), (0.034, 0.03, 0.026)): m.rod(a, b, r, "wood", 8, (0.55, 0.5, 0.45), r * 0.88)
    tips = []
    for i in range(11):
        a = i * 2.4; e = 0.2 + 0.75 * (i / 10); r = 0.42 * math.sqrt(max(0.05, 1 - (e - 0.4) ** 2 * 1.9)); b = Vector((0.0, 1.0 + 0.2 * (i / 10), 0.01)); t = Vector((math.cos(a) * r, 0.95 + e * 0.8, math.sin(a) * r)); mid = (b + t) / 2 + Vector((0, 0.05, 0))
        m.rod(b, mid, 0.014, "wood", 5, (0.5, 0.46, 0.4), 0.01); m.rod(mid, t, 0.01, "wood", 5, (0.45, 0.45, 0.35), 0.005); tips += [t, mid * 0.45 + t * 0.55]
    for t in tips:
        for q in range(17):
            d = Vector((m.r.gauss(0, 1), m.r.gauss(0.25, 0.8), m.r.gauss(0, 1))).normalized(); leaf(m, t + d * m.r.uniform(0.02, 0.11), d + Vector((0, m.r.uniform(-0.5, 0.2), 0)), m.r.uniform(0.09, 0.135))
    for i in range(15):
        t = tips[(i * 3) % len(tips)]; d = Vector((t.x, 0, t.z)); d = d.normalized() if d.length > 0.01 else Vector((1, 0, 0)); p = t + d * 0.09 + Vector((m.r.uniform(-0.06, 0.06), -0.08 - m.r.uniform(0, 0.05), m.r.uniform(-0.06, 0.06)))
        m.rod(p + Vector((0, 0.05, 0)), p + Vector((0, 0.1, 0)), 0.004, "paint", 4, LEAF); m.lathe([(0.0, -0.055), (0.012, -0.05), (0.03, -0.026), (0.036, 0), (0.03, 0.028), (0.0, 0.05)], tuple(p), "paint", 9, tuple(c * m.r.uniform(0.85, 1.08) for c in LEMON), cap=False)
    return m


def lemons(v=0):
    """two open crates of lemons, a basket beside them"""
    m = M(244); crate(m, -0.18, 0, 0, 0.56, 0.3, 0.42, 0.06, LEMON); crate(m, -0.2, 0.3, 0.0, 0.5, 0.26, 0.38, -0.14, LEMON)
    m.lathe([(0.13, 0), (0.17, 0.06), (0.2, 0.18), (0.21, 0.2), (0.19, 0.2), (0.16, 0.14), (0, 0.13)], (0.34, 0, 0.06), "straw", 16, cap=False)
    for i in range(10): a = i * 2.4; q = 0.05 * math.sqrt(i); lemon(m, 0.34 + math.cos(a) * q, 0.2 - q * 0.12, 0.06 + math.sin(a) * q, 1.05, a)
    return m


def lemonswag(v=0):
    """a garland 2.4 m long to hang from a beam: leaves on a cord with lemons in it; its ends at y = 0"""
    m = M(246); W = 2.4; f = lambda t: Vector(((t - 0.5) * W, -0.34 * (1 - (2 * t - 1) ** 2), 0)); P = [tuple(f(i / 16)) for i in range(17)]; m.tube(P, 0.012, "straw", 5)
    for i in range(90):
        t = m.r.random(); d = Vector((m.r.uniform(-1, 1), m.r.uniform(-1.2, 0.5), m.r.uniform(-1, 1))); leaf(m, f(t), d, m.r.uniform(0.09, 0.14))
    for i in range(9): p = f((i + 0.5) / 9); lemon(m, p.x, p.y - 0.06, p.z + (0.03 if i % 2 else -0.03), 1.05, i * 1.3)
    return m


def settle(v=0):
    """a high-backed bench: a corner to talk low in"""
    m = M(248); W, H, D = 1.4, 1.45, 0.52
    for sx in (-1, 1): m.box((0.06, H, 0.1), (sx * (W / 2 - 0.03), H / 2, -D / 2 + 0.05), "dark", 0.012); m.box((0.05, 0.62, D - 0.04), (sx * (W / 2 - 0.03), 0.31, 0.0), "dark", 0.01); m.box((0.075, 0.05, D), (sx * (W / 2 - 0.03), 0.63, 0.01), "wood", 0.014); m.box((0.05, 0.85, 0.2), (sx * (W / 2 - 0.03), H - 0.42, -D / 2 + 0.16), "dark", 0.02)
    m.planks((W - 0.12, 0.05, D - 0.08), (0, 0.34, 0.02), "wood", 3, "z", 0.005, 0.01, 0.001); m.box((W - 0.12, 0.26, 0.03), (0, 0.18, D / 2 - 0.06), "wood", 0.008)
    m.planks((W - 0.12, H - 0.42, 0.04), (0, 0.36 + (H - 0.42) / 2, -D / 2 + 0.05), "wood", 7, "x", 0.005, 0.008, 0.002); m.box((W + 0.04, 0.08, 0.14), (0, H, -D / 2 + 0.07), "dark", 0.02); m.box((W - 0.1, 0.07, 0.03), (0, 0.86, -D / 2 + 0.08), "dark", 0.008)
    m.pad((W - 0.16, 0.08, D - 0.14), (0, 0.39, 0.03), "wool", (1, 1, 1), (12, 7), 0.35)
    return m


def top_lemon(v=0):
    """on the bar: a jug of lemonade, cups, a bowl of lemons, a board with halves and a knife"""
    m = M(250); jug(m, 0.02, 0, -0.06, 1.25, (0.62, 0.55, 0.36))
    for x, z in ((0.2, 0.08), (0.29, -0.02), (0.17, -0.13)): m.lathe([(0.026, 0), (0.033, 0.075), (0.029, 0.075), (0.025, 0.055)], (x, 0, z), "paint", 10, (0.42, 0.48, 0.4), cap=False); m.lathe([(0, 0.06), (0.028, 0.06)], (x, 0, z), "paint", 10, PALE, cap=False)
    bowl(m, -0.32, 0, -0.02, 0.13)
    for i in range(8): a = i * 2.4; q = 0.034 * math.sqrt(i); lemon(m, -0.32 + math.cos(a) * q, 0.075 - q * 0.2 + (0.03 if i == 0 else 0), -0.02 + math.sin(a) * q, 1.0, a)
    m.box((0.26, 0.018, 0.17), (0.46, 0.009, 0.05), "wood", 0.005); half(m, 0.4, 0.018, 0.06); half(m, 0.48, 0.018, 0.09); lemon(m, 0.51, 0.05, 0.0, 1.0, 0.5); m.box((0.11, 0.003, 0.022), (0.43, 0.021, -0.005), "iron", 0, None, (0, 0.3, 0)); m.rod((0.485, 0.026, -0.023), (0.55, 0.026, -0.043), 0.008, "wood", 6)
    return m


def goods_lemon(v=0):
    """a shelf of lemonades: bottles in all their colours, jugs, a basket of lemons"""
    m = M(252); Y = SHELF_Y; C = [LEMON, (0.75, 0.25, 0.3), (0.2, 0.45, 0.12), (0.14, 0.3, 0.6), (0.75, 0.4, 0.06), (0.4, 0.14, 0.5), (0.1, 0.45, 0.42)]
    crate(m, -0.3, Y[0], 0, 0.44, 0.26, 0.27, 0, LEMON); jug(m, 0.08, Y[0], 0, 1.5, (0.6, 0.5, 0.3)); jug(m, 0.34, Y[0], 0, 1.35)
    for b in (1, 2):
        for i in range(9): bottle(m, -0.47 + i * 0.117, Y[b], 0.02 * (i % 2), C[(i + b * 3) % 7], m.r.uniform(1.35, 1.6), (i + b) % 3)
    for i in range(3): bottle(m, -0.45 + i * 0.12, Y[3], 0, C[(i * 2 + 1) % 7], 1.3, 1)
    bowl(m, 0.05, Y[3], 0, 0.12); [lemon(m, 0.05 + 0.05 * math.cos(q * 1.57), Y[3] + 0.08, 0.05 * math.sin(q * 1.57), 1.0, q) for q in range(4)]; jar(m, 0.33, Y[3], 0, CREAM, 1.2); jar(m, 0.46, Y[3], 0, (0.6, 0.45, 0.12), 1.1)
    return m


KIT = [("pillar", pillar()), ("truss", truss()), ("chandelier", chandelier()), ("dais", dais()), ("lectern", lectern()), ("plinth", plinth())] + [("crown%d" % i, crown(i)) for i in range(7)]
KIT += [("veiled", veiled()), ("giantbase", giantbase()), ("hanging", hanging()), ("canopy", canopy()), ("easel", easel()), ("press", press()), ("lemontree", lemontree()), ("lemons", lemons()), ("lemonswag", lemonswag()), ("settle", settle()), ("top_lemon", top_lemon()), ("goods_lemon", goods_lemon())]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.view_settings.view_transform = "Standard"
objs = [m.obj(n) for n, m in KIT]
export(objs, "hall_kit")
tri = lambda o: sum(len(p.vertices) - 2 for p in o.data.polygons)
print("TRIS", sum(tri(o) for o in objs), {o.name: tri(o) for o in objs}, {o.name: tuple(round(q, 2) for q in (o.dimensions.x, o.dimensions.z, o.dimensions.y)) for o in objs})
if PRE: os.makedirs(PRE, exist_ok=True); sheet(objs, "sheet_hall", 6)
