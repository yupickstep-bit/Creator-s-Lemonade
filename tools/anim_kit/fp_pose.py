"""Pose helpers for tools/anim_kit/fp_moves.py: write a weapon key as WHERE the hand is and WHICH WAY the blade points,
and get the grip offsets (position and Godot YXZ Euler turn) the game's keys store.

The view's frame (the camera's): x right, y up, z toward you; the camera sits at the origin looking down -z.
A weapon stands up its grip node's +Y (pommel to tip, origin in the fist); its edges lie along the node's X and the
flat faces along Z (checked in pictures: turned 0,0,0 the flat faces you, turned a quarter about Y the edge does).

Also a checker: sample a move through the same Hermite curve the game uses (scripts/fp_moves.gd) and project
points of the blade onto the screen (fov 72, 16:10), so a strike can be made to cross the screen's middle.
"""
import math

FOV = 72.0
ASPECT = 1.6


# ------------------------------------------------------------------ small vector maths (no numpy needed)
def add(a, b): return [a[i] + b[i] for i in range(3)]
def sub(a, b): return [a[i] - b[i] for i in range(3)]
def mul(a, k): return [a[i] * k for i in range(3)]
def dot(a, b): return sum(a[i] * b[i] for i in range(3))
def cross(a, b): return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
def norm(a):
    L = math.sqrt(dot(a, a))
    return [v / L for v in a] if L > 1e-9 else [0.0, 0.0, 0.0]
def length(a): return math.sqrt(dot(a, a))


def mat_mul(A, B):
    return [[sum(A[i][k] * B[k][j] for k in range(3)) for j in range(3)] for i in range(3)]


def rx(a):
    c, s = math.cos(a), math.sin(a)
    return [[1, 0, 0], [0, c, -s], [0, s, c]]


def ry(a):
    c, s = math.cos(a), math.sin(a)
    return [[c, 0, s], [0, 1, 0], [-s, 0, c]]


def rz(a):
    c, s = math.cos(a), math.sin(a)
    return [[c, -s, 0], [s, c, 0], [0, 0, 1]]


def basis_from_euler(e):
    """Godot's Basis.from_euler(e, EULER_ORDER_YXZ) (Node3D.rotation): Ry * Rx * Rz"""
    return mat_mul(mat_mul(ry(e[1]), rx(e[0])), rz(e[2]))


def euler_from_basis(M):
    """Godot's Basis.get_euler(EULER_ORDER_YXZ)"""
    m12 = M[1][2]
    if m12 < 1 - 1e-6:
        if m12 > -(1 - 1e-6):
            return [math.asin(-m12), math.atan2(M[0][2], M[2][2]), math.atan2(M[1][0], M[1][1])]
        return [math.pi / 2, math.atan2(M[0][1], M[0][0]), 0.0]
    return [-math.pi / 2, -math.atan2(M[0][1], M[0][0]), 0.0]


def col(M, j): return [M[0][j], M[1][j], M[2][j]]


def basis_cols(X, Y, Z): return [[X[0], Y[0], Z[0]], [X[1], Y[1], Z[1]], [X[2], Y[2], Z[2]]]


def apply(M, v): return [sum(M[i][k] * v[k] for k in range(3)) for i in range(3)]


def _near(e, ref):
    """the same turn written closest to ref (each angle by whole turns, and YXZ's second solution)"""
    best = None
    alts = [list(e), [math.pi - e[0], e[1] + math.pi, e[2] + math.pi]]
    for a in alts:
        a = [a[i] + round((ref[i] - a[i]) / (2 * math.pi)) * 2 * math.pi for i in range(3)]
        d = sum((a[i] - ref[i]) ** 2 for i in range(3))
        if best is None or d < best[0]: best = (d, a)
    return best[1]


def aim(D, E, ref=None):
    """the grip's Euler turn for a blade pointing along D with an edge leading along E (either edge: the one that
    needs the smaller turn from ref). ref: the Euler turn to stay near (the previous key)."""
    Y = norm(D)
    X = norm(sub(E, mul(Y, dot(E, Y))))
    outs = []
    for sx in (1.0, -1.0):
        Xs = mul(X, sx)
        Z = cross(Xs, Y)
        e = euler_from_basis(basis_cols(Xs, Y, Z))
        outs.append(_near(e, ref) if ref is not None else e)
    if ref is None: return outs[0]
    return min(outs, key=lambda a: sum((a[i] - ref[i]) ** 2 for i in range(3)))


# ------------------------------------------------------------------ the game's curve (scripts/fp_moves.gd sample)
def _slope(K, i, c):
    if i <= 0 or i >= len(K) - 1: return [0.0] * len(K[i][c])
    dt = K[i + 1]["t"] - K[i - 1]["t"]
    if dt <= 1e-4: return [0.0] * len(K[i][c])
    s = float(K[i].get("s", 1.0))
    return [(K[i + 1][c][j] - K[i - 1][c][j]) / dt * s for j in range(len(K[i][c]))]


def sample(K, t, c="r"):
    t = max(0.0, min(1.0, t))
    i = 0
    while i < len(K) - 1 and K[i + 1]["t"] <= t: i += 1
    if i >= len(K) - 1: return list(K[-1][c])
    t1, t2 = K[i]["t"], K[i + 1]["t"]
    span = max(1e-4, t2 - t1)
    u = (t - t1) / span
    m1 = _slope(K, i, c); m2 = _slope(K, i + 1, c)
    u2 = u * u; u3 = u2 * u
    p1 = K[i][c]; p2 = K[i + 1][c]
    return [(2 * u3 - 3 * u2 + 1) * p1[j] + (u3 - 2 * u2 + u) * m1[j] * span + (-2 * u3 + 3 * u2) * p2[j]
            + (u3 - u2) * m2[j] * span for j in range(len(p1))]


def screen(p):
    """a point in the view's frame on the screen: (-1..1, -1..1), x right, y up; None behind the camera"""
    if p[2] > -0.02: return None
    f = 1.0 / math.tan(math.radians(FOV / 2))
    return (p[0] / -p[2] * f / ASPECT, p[1] / -p[2] * f)


# ------------------------------------------------------------------ turns as rotation vectors (axis * angle)
def transpose(M): return [[M[j][i] for j in range(3)] for i in range(3)]


def rotvec_to_mat(v):
    """Rodrigues: the turn of |v| radians about v (Godot: Basis(v.normalized(), v.length()))"""
    a = length(v)
    if a < 1e-9: return [[1, 0, 0], [0, 1, 0], [0, 0, 1]]
    x, y, z = [c / a for c in v]
    c, s = math.cos(a), math.sin(a); C = 1 - c
    return [[c + x * x * C, x * y * C - z * s, x * z * C + y * s],
            [y * x * C + z * s, c + y * y * C, y * z * C - x * s],
            [z * x * C - y * s, z * y * C + x * s, c + z * z * C]]


def mat_to_rotvec(M):
    tr = M[0][0] + M[1][1] + M[2][2]
    c = max(-1.0, min(1.0, (tr - 1) / 2))
    a = math.acos(c)
    if a < 1e-6: return [0.0, 0.0, 0.0]
    if a > math.pi - 1e-3:   # a half turn: the axis from the diagonal
        x = math.sqrt(max(0, (M[0][0] + 1) / 2)); y = math.sqrt(max(0, (M[1][1] + 1) / 2)); z = math.sqrt(max(0, (M[2][2] + 1) / 2))
        if x > 1e-3: y = math.copysign(y, M[0][1]); z = math.copysign(z, M[0][2])
        elif y > 1e-3: z = math.copysign(z, M[1][2])
        return mul(norm([x, y, z]), a)
    k = a / (2 * math.sin(a))
    return [(M[2][1] - M[1][2]) * k, (M[0][2] - M[2][0]) * k, (M[1][0] - M[0][1]) * k]


def frame(D, E, sign=1.0):
    """the grip's basis for a weapon pointing along D, the edge leading along E (sign picks which edge)"""
    Y = norm(D)
    X = mul(norm(sub(E, mul(Y, dot(E, Y)))), sign)
    return basis_cols(X, Y, cross(X, Y))


# ------------------------------------------------------------------ quaternions [x, y, z, w] (Godot's order)
def rotvec_to_quat(v):
    a = length(v)
    if a < 1e-9: return [0.0, 0.0, 0.0, 1.0]
    s = math.sin(a / 2) / a
    return [v[0] * s, v[1] * s, v[2] * s, math.cos(a / 2)]


def quat_to_rotvec(q):
    w = max(-1.0, min(1.0, q[3]))
    if w < 0: q = [-c for c in q]; w = -w
    a = 2 * math.acos(w)
    s = math.sqrt(max(0.0, 1 - w * w))
    if s < 1e-9: return [0.0, 0.0, 0.0]
    return [q[0] / s * a, q[1] / s * a, q[2] / s * a]


def qmul(a, b):
    ax, ay, az, aw = a; bx, by, bz, bw = b
    return [aw * bx + ax * bw + ay * bz - az * by, aw * by - ax * bz + ay * bw + az * bx,
            aw * bz + ax * by - ay * bx + az * bw, aw * bw - ax * bx - ay * by - az * bz]


def qinv(q): return [-q[0], -q[1], -q[2], q[3]]


def qdot(a, b): return sum(a[i] * b[i] for i in range(4))


def mat_to_quat(M): return rotvec_to_quat(mat_to_rotvec(M))


def quat_to_mat(q): return rotvec_to_mat(quat_to_rotvec(q))


def qangle(a, b):
    """the angle (radians) of the turn from a to b"""
    return length(quat_to_rotvec(qmul(qinv(a), b)))


def _cubic_t(p_from, p_to, p_pre, p_post, w, to_t, pre_t, post_t):
    """Godot's Math::cubic_interpolate_in_time (Barry-Goldman)"""
    def lerp(a, b, k): return a + (b - a) * k
    t = lerp(0.0, to_t, w)
    a1 = lerp(p_pre, p_from, 0.0 if pre_t == 0 else (t - pre_t) / -pre_t)
    a2 = lerp(p_from, p_to, 0.5 if to_t == 0 else t / to_t)
    a3 = lerp(p_to, p_post, 1.0 if post_t - to_t == 0 else (t - to_t) / (post_t - to_t))
    b1 = lerp(a1, a2, 0.0 if to_t - pre_t == 0 else (t - pre_t) / (to_t - pre_t))
    b2 = lerp(a2, a3, 1.0 if post_t == 0 else t / post_t)
    return lerp(b1, b2, 0.5 if to_t == 0 else t / to_t)


def sample_quat(K, t, c="q"):
    """Quaternion.spherical_cubic_interpolate_in_time through the keys, as FPMoves.sample does (in the first key's
    log space; Godot also blends with the second's, which differs only a hair)"""
    t = max(0.0, min(1.0, t))
    n = len(K)
    i = 0
    while i < n - 1 and K[i + 1]["t"] <= t: i += 1
    if i >= n - 1: return list(K[-1].get(c, [0, 0, 0, 1]))
    q = lambda j: list(K[max(0, min(n - 1, j))].get(c, [0, 0, 0, 1]))
    tt = lambda j: K[max(0, min(n - 1, j))]["t"]
    a, b, pre, post = q(i), q(i + 1), q(i - 1), q(i + 2)
    if qdot(a, pre) < 0: pre = [-v for v in pre]
    if qdot(a, b) < 0: b = [-v for v in b]
    if qdot(b, post) < 0: post = [-v for v in post]
    ia = qinv(a)
    lt = quat_to_rotvec(qmul(ia, b)); lp = quat_to_rotvec(qmul(ia, pre)); lq = quat_to_rotvec(qmul(ia, post))
    span = tt(i + 1) - tt(i)
    u = (t - tt(i)) / max(1e-4, span)
    ln = [_cubic_t(0.0, lt[j], lp[j], lq[j], u, span, tt(i - 1) - tt(i), tt(i + 2) - tt(i)) for j in range(3)]
    return qmul(a, rotvec_to_quat(ln))
