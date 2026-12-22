# The insides of buildings (owner, Dec 2026): furniture, shop goods and the Depths' elevator, our own models.
# One file, home_kit.glb, holds every piece as its own mesh named for its furniture kind (data/homes.json items):
#   bed, table, hearth, shelf ...        a "2" or "3" on the end is another look of the same piece (Interiors picks by house)
#   goods_<trade>                        what stands on a "shelf"'s boards; top_<trade>: what lies on a counter or table
# elevator.glb is a model of its own (PropKit). Pieces are built at the sizes in the data, origin on the floor at the
# middle, front toward the room (+Z in Godot). Slots are named for what they are made of (Interiors._kmat dresses them with
# the game's own texture sets); vertex colours tint each plank, pot and book, so no new textures are needed.
#   blender -b --python tools/art_kit/scripts/home_props.py -- <out dir> [preview dir]
import bpy, math, random, sys, os
from mathutils import Vector, Matrix, Euler, noise

ARG = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARG[0] if ARG else "assets/models/props"
PRE = ARG[1] if len(ARG) > 1 else ""
os.makedirs(OUT, exist_ok=True)
SLOTS = {"wood": (0.42, 0.27, 0.15), "dark": (0.24, 0.15, 0.1), "iron": (0.22, 0.22, 0.24), "gold": (0.8, 0.6, 0.25), "stone": (0.5, 0.48, 0.45),
         "cloth": (0.85, 0.8, 0.68), "wool": (0.45, 0.2, 0.16), "straw": (0.72, 0.58, 0.3), "leather": (0.35, 0.2, 0.12), "paint": (1, 1, 1),
         "soot": (0.05, 0.045, 0.04), "ember": (1.0, 0.4, 0.1), "glow": (1.0, 0.8, 0.4)}
RED, BLUE, GREEN, GOLDC, BROWN, CREAM, BLACK, WHITE = (0.42, 0.07, 0.05), (0.08, 0.14, 0.32), (0.1, 0.26, 0.1), (0.62, 0.42, 0.1), (0.2, 0.1, 0.05), (0.72, 0.62, 0.42), (0.03, 0.03, 0.035), (0.78, 0.76, 0.7)
CLAY, PURPLE, TEAL, ORANGE, GLASS, STEEL = (0.42, 0.18, 0.08), (0.22, 0.08, 0.3), (0.06, 0.3, 0.3), (0.6, 0.22, 0.04), (0.12, 0.22, 0.16), (0.42, 0.44, 0.48)


class M:
    """one piece: faces with a slot, a tint and a smooth flag each. Work in Godot's frame: x across, y up, z to the front."""
    def __init__(s, seed=1):
        s.v = []; s.f = []; s.slot = []; s.col = []; s.r = random.Random(seed); s.xf = Matrix()

    def add(s, vs, fs, slot, col=None):
        b = len(s.v)
        s.v += [s.xf @ Vector(p) for p in vs]
        c = col if col is not None else (s.r.uniform(0.78, 1.0),) * 3
        for f in fs: s.f.append([b + i for i in f]); s.slot.append(slot); s.col.append(c)

    def at(s, pos=(0, 0, 0), rot=(0, 0, 0), k=1.0):
        """everything added after this stands at pos, turned (x, y, z radians, y first); at() goes back to the piece's own frame"""
        s.xf = Matrix.Translation(Vector(pos)) @ Matrix.Rotation(rot[1], 4, "Y") @ Matrix.Rotation(rot[0], 4, "X") @ Matrix.Rotation(rot[2], 4, "Z") @ Matrix.Scale(k, 4)
        return s

    def box(s, size, c, slot, ch=0.0, col=None, rot=(0, 0, 0), taper=1.0):
        """a box (ch: its edges chamfered), taper: its foot's size against its top"""
        x, y, z = size[0] / 2, size[1] / 2, size[2] / 2
        R = Euler(rot).to_matrix()
        if ch <= 0:
            P = [(-x, -y, -z), (x, -y, -z), (x, y, -z), (-x, y, -z), (-x, -y, z), (x, -y, z), (x, y, z), (-x, y, z)]
            F = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (3, 7, 6, 2), (0, 4, 7, 3), (1, 2, 6, 5)]
        else:
            ch = min(ch, x * 0.9, y * 0.9, z * 0.9); P = []; idx = {}
            for sx in (-1, 1):
                for sy in (-1, 1):
                    for sz in (-1, 1):
                        for ax in range(3):
                            q = [sx * (x - (ch if ax != 0 else 0)), sy * (y - (ch if ax != 1 else 0)), sz * (z - (ch if ax != 2 else 0))]
                            idx[(sx, sy, sz, ax)] = len(P); P.append(q)
            F = []
            for ax in range(3):
                u, w = (ax + 1) % 3, (ax + 2) % 3
                for sg in (-1, 1):
                    q = []
                    for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                        k = [0, 0, 0]; k[ax] = sg; k[u] = a; k[w] = b; q.append(idx[(*k, ax)])
                    F.append(q if sg > 0 else q[::-1])
            for ax in range(3):   # the edges running along ax
                u, w = (ax + 1) % 3, (ax + 2) % 3
                for a in (-1, 1):
                    for b in (-1, 1):
                        k0 = [0, 0, 0]; k1 = [0, 0, 0]; k0[ax] = -1; k1[ax] = 1
                        k0[u] = k1[u] = a; k0[w] = k1[w] = b
                        q = [idx[(*k0, u)], idx[(*k1, u)], idx[(*k1, w)], idx[(*k0, w)]]
                        F.append(q if a * b < 0 else q[::-1])
            for sx in (-1, 1):
                for sy in (-1, 1):
                    for sz in (-1, 1):
                        q = [idx[(sx, sy, sz, 0)], idx[(sx, sy, sz, 1)], idx[(sx, sy, sz, 2)]]
                        F.append(q if sx * sy * sz > 0 else q[::-1])
        V = []
        for p in P:
            t = taper + (1 - taper) * (p[1] + y) / (2 * y) if taper != 1.0 else 1.0
            V.append(Vector(c) + R @ Vector((p[0] * t, p[1], p[2] * t)))
        s.add(V, F, slot, col); return s

    def lathe(s, prof, c, slot, n=12, col=None, rot=(0, 0, 0), cap=True, squash=1.0):
        """a turned shape: prof = [(radius, height)] from the bottom up"""
        R = Euler(rot).to_matrix(); V = []; F = []
        for r, y in prof:
            for i in range(n):
                a = 2 * math.pi * i / n; V.append(Vector(c) + R @ Vector((math.cos(a) * r, y, math.sin(a) * r * squash)))
        for j in range(len(prof) - 1):
            for i in range(n):
                k = (i + 1) % n; F.append((j * n + i, (j + 1) * n + i, (j + 1) * n + k, j * n + k))
        if cap:
            if prof[0][0] > 0.001: F.append(tuple(range(n)))
            if prof[-1][0] > 0.001: F.append(tuple(reversed(range((len(prof) - 1) * n, len(prof) * n))))
        s.add(V, F, slot, col); return s

    def rod(s, a, b, r, slot, n=8, col=None, r2=None):
        a = Vector(a); b = Vector(b); d = b - a; L = d.length
        q = Vector((0, 1, 0)).rotation_difference(d.normalized()).to_matrix().to_4x4()
        x0 = s.xf; s.xf = x0 @ Matrix.Translation(a) @ q
        s.lathe([(r, 0), (r if r2 is None else r2, L)], (0, 0, 0), slot, n, col); s.xf = x0; return s

    def tube(s, pts, r, slot, n=6, col=None):
        for a, b in zip(pts, pts[1:]): s.rod(a, b, r, slot, n, col)
        return s

    def ball(s, r, c, slot, col=None, n=10, m=6, sq=(1, 1, 1)):
        P = [(math.sin(math.pi * j / m) * r, -math.cos(math.pi * j / m) * r) for j in range(m + 1)]
        P[0] = (0.0, -r); P[-1] = (0.0, r)
        x0 = s.xf; s.xf = x0 @ Matrix.Translation(Vector(c)) @ Matrix.Diagonal((*sq, 1))
        s.lathe(P, (0, 0, 0), slot, n, col, cap=False); s.xf = x0; return s

    def pad(s, size, c, slot, col=None, n=(10, 10), puff=0.35, rough=0.0, seed=0):
        """a stuffed pad (mattress, pillow, sack): a box rounded toward its edges, with a little lumpiness"""
        nx, nz = n; V = []; F = []
        def h(u, w): return (max(0.0, 1 - abs(u) ** 6) * max(0.0, 1 - abs(w) ** 6)) ** puff
        for side in (1, -1):
            for j in range(nz + 1):
                for i in range(nx + 1):
                    u = math.sin((i / nx - 0.5) * math.pi); w = math.sin((j / nz - 0.5) * math.pi)
                    y = side * h(u, w) * size[1] / 2
                    if rough and side > 0: y += noise.noise(Vector((u * 2.3 + seed, w * 2.3, seed * 1.7))) * rough * h(u, w)
                    V.append(Vector(c) + Vector((u * size[0] / 2, y, w * size[2] / 2)))
        B = (nx + 1) * (nz + 1)
        for j in range(nz):
            for i in range(nx):
                a = j * (nx + 1) + i; q = (a, a + nx + 1, a + nx + 2, a + 1); F.append(q); F.append(tuple(reversed([B + k for k in q])))
        s.add(V, F, slot, col); return s

    def sheet(s, fn, nu, nv, slot, col=None, cols=None, both=False):
        """a cloth: fn(u, v) -> point, u and v 0..1. cols(u, v) -> a face's tint"""
        V = [fn(i / nu, j / nv) for j in range(nv + 1) for i in range(nu + 1)]
        for j in range(nv):
            for i in range(nu):
                a = j * (nu + 1) + i; q = (a, a + nu + 1, a + nu + 2, a + 1)
                c = cols((i + 0.5) / nu, (j + 0.5) / nv) if cols else (col or (1, 1, 1))
                P = [V[k] for k in q]
                s.add(P, [(0, 1, 2, 3)] + ([(3, 2, 1, 0)] if both else []), slot, c)
        return s

    def planks(s, size, c, slot, n, axis="x", gap=0.006, ch=0.006, jit=0.004):
        """n boards side by side filling a slab: laid across `axis`"""
        L = size[0] if axis == "x" else (size[1] if axis == "y" else size[2]); w = L / n
        for i in range(n):
            o = -L / 2 + w * (i + 0.5); d = s.r.uniform(-jit, jit)
            sz = list(size); p = list(c)
            k = {"x": 0, "y": 1, "z": 2}[axis]; sz[k] = w - gap; p[k] += o
            t = min((q for q in range(3) if q != k), key=lambda q: size[q]); p[t] += d
            s.box(sz, p, slot, ch)
        return s

    def obj(s, name):
        me = bpy.data.meshes.new(name)
        me.from_pydata([(p.x, -p.z, p.y) for p in s.v], [], s.f)   # Godot's frame -> Blender's
        used = []
        for q in s.slot:
            if q not in used: used.append(q)
        for q in used: me.materials.append(mat(q))
        ca = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        for p, q, c in zip(me.polygons, s.slot, s.col):
            p.material_index = used.index(q); p.use_smooth = True
            for j, li in enumerate(p.loop_indices): ca.data[li].color = (*(c[j] if isinstance(c[0], tuple) else c), 1.0)   # one tint, or one for each corner
        me.color_attributes.active_color = ca
        me.validate(); me.update()
        import bmesh
        bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.00005); bm.to_mesh(me); bm.free()
        me.set_sharp_from_angle(angle=math.radians(38))
        o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
        return o


def mat(name):
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name); c = SLOTS[name]; m.diffuse_color = (*c, 1.0); m.use_nodes = True
        nt = m.node_tree; b = nt.nodes.get("Principled BSDF")
        vc = nt.nodes.new("ShaderNodeVertexColor"); vc.layer_name = "Col"
        mx = nt.nodes.new("ShaderNodeMix"); mx.data_type = "RGBA"; mx.blend_type = "MULTIPLY"; mx.inputs[0].default_value = 1.0
        mx.inputs[6].default_value = (*c, 1.0); nt.links.new(vc.outputs[0], mx.inputs[7]); nt.links.new(mx.outputs[2], b.inputs["Base Color"])
        b.inputs["Roughness"].default_value = 0.4 if name in ("iron", "gold", "paint") else 0.85
        b.inputs["Metallic"].default_value = 0.8 if name in ("iron", "gold") else 0.0
        if name in ("ember", "glow"): b.inputs["Emission Color"].default_value = (*c, 1.0); b.inputs["Emission Strength"].default_value = 3.0
    return m


# ------------------------------------------------------------------ small things
def jug(m, x, y, z, k=1.0, col=CLAY):
    m.lathe([(0.045 * k, 0), (0.07 * k, 0.03 * k), (0.078 * k, 0.09 * k), (0.06 * k, 0.15 * k), (0.038 * k, 0.185 * k), (0.045 * k, 0.215 * k), (0.036 * k, 0.21 * k), (0.03 * k, 0.17 * k)], (x, y, z), "paint", 12, col, cap=False)
    m.lathe([(0.0, 0.17 * k), (0.03 * k, 0.17 * k)], (x, y, z), "soot", 10, cap=False)
    m.tube([(x + 0.04 * k, y + 0.2 * k, z), (x + 0.095 * k, y + 0.185 * k, z), (x + 0.11 * k, y + 0.13 * k, z), (x + 0.075 * k, y + 0.08 * k, z)], 0.009 * k, "paint", 6, col)

def slab(m, P, z0, z1, slot, col=None):
    """a flat shape cut out of a board: P its outline [(x, y)], left turns, from z0 to z1"""
    n = len(P); m.add([(x, y, z1) for x, y in P] + [(x, y, z0) for x, y in P], [tuple(range(n)), tuple(reversed(range(n, 2 * n)))] + [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)], slot, col)

def mug(m, x, y, z, col=None):
    m.lathe([(0.036, 0), (0.038, 0.09), (0.03, 0.088), (0.028, 0.06)], (x, y, z), "wood", 10, col, cap=False)
    m.lathe([(0, 0.06), (0.029, 0.06)], (x, y, z), "paint", 10, (0.25, 0.12, 0.03), cap=False)
    for h in (0.018, 0.07): m.lathe([(0.0395, h - 0.005), (0.0395, h + 0.005)], (x, y, z), "iron", 10)
    m.tube([(x + 0.036, y + 0.075, z), (x + 0.066, y + 0.07, z), (x + 0.066, y + 0.03, z), (x + 0.036, y + 0.022, z)], 0.006, "wood", 5)

def bowl(m, x, y, z, r=0.075, slot="wood", col=None, fill=None):
    m.lathe([(r * 0.45, 0), (r * 0.8, 0.02), (r, 0.055), (r * 0.92, 0.055), (r * 0.7, 0.025), (0, 0.02)], (x, y, z), slot, 12, col, cap=False)
    if fill: m.lathe([(0, 0.044), (r * 0.86, 0.04)], (x, y, z), "paint", 12, fill, cap=False)

def plate(m, x, y, z, r=0.1):
    m.lathe([(r * 0.6, 0), (r, 0.014), (r * 0.94, 0.017), (r * 0.6, 0.007), (0, 0.007)], (x, y, z), "paint", 14, STEEL, cap=False)

def bread(m, x, y, z, k=1.0, ry=0.0):
    x0 = m.xf; m.xf = x0 @ Matrix.Translation((x, y, z)) @ Matrix.Rotation(ry, 4, "Y")
    m.ball(0.09 * k, (0, 0.035 * k, 0), "paint", (0.45, 0.22, 0.07), 10, 6, (1.25, 0.6, 0.75))
    for i in (-1, 0, 1): m.box((0.012 * k, 0.012 * k, 0.09 * k), (i * 0.045 * k, 0.088 * k - abs(i) * 0.008, 0), "paint", 0.0, (0.72, 0.5, 0.25), (0, 0.5, 0))
    m.xf = x0

def cheese(m, x, y, z, r=0.09, h=0.07):
    m.lathe([(r * 0.95, 0), (r, 0.01), (r, h - 0.01), (r * 0.95, h)], (x, y, z), "paint", 14, (0.62, 0.4, 0.1))

def candle(m, x, y, z, h=0.12, lit=True, stick=True):
    if stick:
        m.lathe([(0.05, 0), (0.05, 0.008), (0.014, 0.014), (0.011, 0.05), (0.022, 0.06), (0.022, 0.068)], (x, y, z), "gold", 10); y += 0.066
    m.lathe([(0.014, 0), (0.0135, h * 0.9), (0.009, h)], (x, y, z), "paint", 8, CREAM)
    if lit: m.lathe([(0.0, 0.0), (0.008, 0.012), (0.005, 0.026), (0.0, 0.042)], (x, y + h, z), "glow", 6, (1, 1, 1), cap=False)

def bottle(m, x, y, z, col, k=1.0, kind=0):
    if kind == 0: P = [(0.035, 0), (0.038, 0.01), (0.038, 0.09), (0.012, 0.125), (0.012, 0.16)]
    elif kind == 1: P = [(0.03, 0), (0.05, 0.03), (0.048, 0.065), (0.014, 0.1), (0.013, 0.145)]
    else: P = [(0.028, 0), (0.028, 0.13), (0.011, 0.145), (0.011, 0.17)]
    P = [(a * k, b * k) for a, b in P]
    m.lathe(P, (x, y, z), "paint", 8, col); m.lathe([(P[-1][0] * 1.15, P[-1][1] - 0.004), (P[-1][0] * 0.95, P[-1][1] + 0.02)], (x, y, z), "paint", 7, (0.35, 0.2, 0.1))
    if m.r.random() < 0.5: m.box((0.045 * k, 0.04 * k, 0.004), (x, y + 0.05 * k, z + P[1][0] * 1.0), "paint", 0, CREAM)

def jar(m, x, y, z, col, k=1.0, lid=True):
    m.lathe([(0.045 * k, 0), (0.062 * k, 0.03 * k), (0.066 * k, 0.09 * k), (0.05 * k, 0.135 * k), (0.052 * k, 0.15 * k)], (x, y, z), "paint", 10, col)
    if lid: m.lathe([(0.058 * k, 0.148 * k), (0.056 * k, 0.165 * k), (0.02 * k, 0.172 * k), (0.022 * k, 0.19 * k)], (x, y, z), "cloth" if m.r.random() < 0.5 else "wood", 10)

def book(m, x, y, z, w, h, d, col, lean=0.0):
    x0 = m.xf; m.xf = x0 @ Matrix.Translation((x, y, z)) @ Matrix.Rotation(lean, 4, "Z")
    m.box((w, h, d), (0, h / 2, 0), "paint", 0.004, col); m.box((w * 0.7, h * 0.96, 0.01), (0, h / 2, -d / 2), "paint", 0, CREAM)
    for q in (0.25, 0.75): m.box((w * 1.02, 0.008, 0.006), (0, h * q, d / 2), "gold", 0)
    m.xf = x0

def books(m, x0, x1, y, z, seed):
    r = random.Random(seed); x = x0
    while x < x1 - 0.03:
        w = r.uniform(0.025, 0.055); h = r.uniform(0.18, 0.28)
        if r.random() < 0.12: x += 0.05; continue
        book(m, x + w / 2, y, z, w * 0.94, h, r.uniform(0.15, 0.2), r.choice([RED, BLUE, GREEN, BROWN, PURPLE, (0.3, 0.18, 0.08), TEAL]), r.choice([0, 0, 0, -0.08])); x += w

def scroll(m, a, b, r=0.022):
    m.rod(a, b, r, "paint", 7, CREAM)
    mid = (Vector(a) + Vector(b)) / 2; d = (Vector(b) - Vector(a)).normalized() * 0.01
    m.rod(mid - d, mid + d, r * 1.12, "paint", 8, RED)

def gem(m, x, y, z, r, col, tilt=0.3):
    m.lathe([(0.0, 0), (r, r * 0.95), (r * 0.62, r * 1.4)], (x, y, z), "paint", 7, col, (tilt, 0, tilt * 0.6))

def sack(m, x, y, z, w, h, d, fill=None, seed=0, col=None):
    r = random.Random(seed)
    P = [(0.0, 0), (0.42, 0.0), (0.5, 0.08), (0.5, 0.4), (0.45, 0.68), (0.36, 0.82)]
    n = 12; V = []; F = []
    ph = r.uniform(0, 6)
    for j, (q, t) in enumerate(P + ([(0.34, 0.9), (0.38, 0.97), (0.3, 0.93), (0.29, 0.84)] if fill else [(0.12, 0.92), (0.1, 0.95), (0.17, 1.03), (0.05, 1.0)])):
        for i in range(n):
            a = 2 * math.pi * i / n; b = 1 + 0.05 * math.sin(3 * a + ph) + 0.03 * math.sin(5 * a + j)
            V.append((x + math.cos(a) * q * w * b, y + t * h, z + math.sin(a) * q * d * b))
    k = len(V) // n
    for j in range(k - 1):
        for i in range(n): F.append((j * n + i, (j + 1) * n + i, (j + 1) * n + (i + 1) % n, j * n + (i + 1) % n))
    F.append(tuple(reversed(range((k - 1) * n, k * n))))
    m.add(V, F, "straw", col or (r.uniform(0.75, 1),) * 3)
    if fill:
        for i in range(9):
            a = i * 2.4; q = 0.07 * math.sqrt(i); m.ball(w * 0.1, (x + math.cos(a) * q * w, y + h * 0.88, z + math.sin(a) * q * d), "paint", tuple(c * r.uniform(0.8, 1.1) for c in fill), 6, 4)
    else: m.lathe([(w * 0.115, h * 0.91), (w * 0.115, h * 0.95)], (x, y, z), "leather", 8)

def crate(m, x, y, z, w, h, d, ry=0.0, fill=None):
    x0 = m.xf; m.xf = x0 @ Matrix.Translation((x, y, z)) @ Matrix.Rotation(ry, 4, "Y")
    for sx in (-1, 1): m.planks((0.02, h, d), (sx * (w / 2 - 0.01), h / 2, 0), "wood", 3, "y", 0.012, 0.004, 0.002)
    for sz in (-1, 1): m.planks((w - 0.04, h, 0.02), (0, h / 2, sz * (d / 2 - 0.01)), "wood", 3, "y", 0.012, 0.004, 0.002)
    for sx in (-1, 1):
        for sz in (-1, 1): m.box((0.045, h + 0.004, 0.045), (sx * (w / 2 - 0.018), h / 2, sz * (d / 2 - 0.018)), "dark", 0.005)
    if fill:
        m.box((w - 0.05, 0.02, d - 0.05), (0, h * 0.72, 0), "straw", 0)
        nx = max(2, int(w / 0.095)); nz = max(2, int(d / 0.095))
        for i in range(nx):
            for j in range(nz):
                m.ball(0.043, (-w / 2 + 0.07 + i * (w - 0.14) / (nx - 1), h * 0.72 + 0.04 + m.r.uniform(-0.01, 0.015), -d / 2 + 0.07 + j * (d - 0.14) / (nz - 1)), "paint", tuple(c * m.r.uniform(0.75, 1.1) for c in fill), 7, 4)
    else: m.planks((w, 0.02, d), (0, h - 0.004, 0), "wood", 3, "z", 0.01, 0.004, 0.002)
    m.xf = x0

def sword(m, base, tip_y, col=STEEL, k=1.0):
    """a sword standing on its point at `base`"""
    x, y, z = base; L = tip_y
    m.box((0.045 * k, L * 0.76, 0.008), (x, y + L * 0.4, z), "iron", 0.003, (1, 1, 1)); m.lathe([(0.0, 0), (0.024 * k, 0.05)], (x, y - 0.02, z), "iron", 4, (1, 1, 1), squash=0.2)
    m.box((0.17 * k, 0.022, 0.026), (x, y + L * 0.79, z), "gold", 0.006); m.rod((x, y + L * 0.79, z), (x, y + L * 0.95, z), 0.013, "leather", 7); m.ball(0.022, (x, y + L * 0.965, z), "gold", None, 8, 5)

def shield(m, c, r, col, rot=(0, 0, 0)):
    x0 = m.xf; m.xf = x0 @ Matrix.Translation(Vector(c)) @ Euler(rot).to_matrix().to_4x4() @ Matrix.Rotation(math.pi / 2, 4, "X")
    m.lathe([(r, 0), (r * 0.98, 0.02), (r * 0.5, 0.05), (0, 0.06)], (0, 0, 0), "paint", 18, col, cap=True)
    m.lathe([(r * 1.02, -0.008), (r * 1.03, 0.022), (r * 0.93, 0.034)], (0, 0, 0), "iron", 18); m.lathe([(r * 0.24, 0.045), (r * 0.2, 0.075), (0.0, 0.095)], (0, 0, 0), "iron", 10)
    for i in range(4): a = i * math.pi / 2; m.box((r * 0.14, 0.012, r * 0.75), (math.sin(a) * r * 0.55, 0.043, math.cos(a) * r * 0.55), "iron", 0, None, (0, a, 0))
    m.xf = x0

def helmet(m, x, y, z, k=1.0, crest=None):
    m.lathe([(0.105 * k, 0), (0.12 * k, 0.05 * k), (0.12 * k, 0.12 * k), (0.095 * k, 0.19 * k), (0.045 * k, 0.225 * k), (0, 0.235 * k)], (x, y, z), "iron", 14, (1, 1, 1), squash=1.15)
    m.box((0.03 * k, 0.14 * k, 0.02), (x, y + 0.08 * k, z + 0.138 * k), "gold", 0.004); m.lathe([(0.126 * k, 0.1 * k), (0.126 * k, 0.122 * k)], (x, y, z), "gold", 14, squash=1.15)
    if crest: m.box((0.02, 0.07 * k, 0.24 * k), (x, y + 0.235 * k, z - 0.01), "paint", 0.006, crest)

def bolt(m, c, L, r, col, ax="x"):
    a = Vector(c); d = Vector((L / 2, 0, 0)) if ax == "x" else Vector((0, 0, L / 2))
    m.rod(a - d, a + d, r, "cloth", 12, col); m.rod(a - d * 1.06, a + d * 1.06, 0.012, "wood", 6)

def coins(m, x, y, z, n, seed):
    r = random.Random(seed)
    for i in range(n):
        k = r.randint(3, 9); a = i * 2.4; q = 0.027 * math.sqrt(i) * 1.35
        m.lathe([(0.017, 0), (0.017, k * 0.005)], (x + math.cos(a) * q, y, z + math.sin(a) * q), "gold", 8, (r.uniform(0.8, 1),) * 3)


# ------------------------------------------------------------------ furniture (front = +z)
def bed(v):
    m = M(10 + v); W, D = 1.0, 2.0
    hb = [0.98, 1.12, 0.86][v]
    for sx in (-1, 1):
        for sz, h in ((-1, hb), (1, [0.62, 0.66, 0.5][v])):
            p = (sx * (W / 2 - 0.045), 0, sz * (D / 2 - 0.045))
            if v == 1: m.lathe([(0.032, 0), (0.045, 0.05), (0.036, 0.16), (0.046, 0.24), (0.046, 0.46), (0.03, 0.52), (0.04, 0.58), (0.034, h - 0.08), (0.02, h - 0.05), (0.038, h - 0.02), (0.0, h + 0.02)], p, "dark", 10)
            else: m.box((0.09, h, 0.09), (p[0], h / 2, p[2]), "dark", 0.012); m.box((0.105, 0.03, 0.105), (p[0], h, p[2]), "dark", 0.01)
    for sx in (-1, 1): m.box((0.04, 0.17, D - 0.16), (sx * (W / 2 - 0.045), 0.3, 0), "dark", 0.008)
    m.box((W - 0.16, 0.15, 0.04), (0, 0.3, D / 2 - 0.045), "dark", 0.008)
    if v == 1:   # an arched panel
        for i in range(5):
            x = -0.32 + i * 0.16; m.box((0.15, 0.44 + 0.13 * math.cos(x * 3.6), 0.03), (x, 0.62 + 0.065 * math.cos(x * 3.6), -D / 2 + 0.045), "wood", 0.006)
        m.box((W - 0.16, 0.05, 0.045), (0, 0.43, -D / 2 + 0.045), "dark", 0.008)
    else:
        m.planks((W - 0.17, 0.4 if v == 0 else 0.3, 0.03), (0, 0.66 if v == 0 else 0.6, -D / 2 + 0.045), "wood", 3 if v == 0 else 2, "y", 0.008, 0.006)
        m.box((W - 0.12, 0.06, 0.05), (0, hb - 0.09, -D / 2 + 0.045), "dark", 0.01)
    if v != 2: m.planks((W - 0.17, 0.2, 0.025), (0, 0.47, D / 2 - 0.045), "wood", 2, "y", 0.008, 0.005)
    m.pad((W - 0.13, 0.2, D - 0.14), (0, 0.375, 0), "cloth", (0.86, 0.82, 0.74), (8, 12), 0.22, 0.012, v + 1)
    m.pad((0.56, 0.15, 0.34), (0.01, 0.5, -D / 2 + 0.3), "cloth", (1, 1, 1), (10, 8), 0.5, 0.02, v + 5)
    # the blanket: over the mattress, turned down at the top, hanging in folds at the sides and tucked at the foot
    def fn(u, t):
        z = -0.42 + t * 1.3; q = (u - 0.5) * 2; half = W / 2 - 0.02
        a = abs(q); fold = 0.012 * math.sin(z * 17 + (3 if q > 0 else 0)) + 0.006 * math.sin(z * 31)
        if a < 0.72: x = q / 0.72 * (half - 0.05); y = 0.507 + noise.noise(Vector((x * 3, z * 2.5, v * 3.1))) * 0.012 - 0.02 * (a / 0.72) ** 4
        else: k = (a - 0.72) / 0.28; x = math.copysign(half - 0.05 + 0.055 * min(1, k * 3) + fold * k, q); y = 0.487 - k * 0.22
        return Vector((x, y, z))
    m.sheet(fn, 16, 16, "wool", (1, 1, 1), both=True)
    m.pad((W - 0.14, 0.045, 0.2), (0, 0.507, -0.4), "cloth", (0.95, 0.9, 0.82), (8, 5), 0.3, 0.008, v)
    return m

def pallet(v=0):
    m = M(20); W, D = 0.9, 1.9
    m.pad((W, 0.24, D), (0, 0.115, 0), "straw", (0.95, 0.9, 0.8), (10, 14), 0.28, 0.03, 2)
    m.pad((0.5, 0.11, 0.3), (0, 0.25, -D / 2 + 0.22), "cloth", (0.8, 0.76, 0.66), (8, 7), 0.5, 0.02, 4)
    def fn(u, t):
        q = (u - 0.5) * 2; z = -0.25 + t * 1.12; a = abs(q)
        y = 0.268 + noise.noise(Vector((q * 2, z * 2.4, 3))) * 0.016 - 0.19 * max(0, a - 0.8) / 0.2
        return Vector((q * (W / 2 + 0.02) + 0.03 * math.sin(z * 3), y, z))
    m.sheet(fn, 12, 12, "wool", (0.8, 0.8, 0.8), both=True)
    for i in range(26):
        a = m.r.uniform(0, 6.28); x = math.cos(a) * W * 0.5; z = math.sin(a) * D * 0.5
        m.rod((x * 0.9, 0.03, z * 0.94), (x * 1.06 + m.r.uniform(-0.05, 0.05), m.r.uniform(0.01, 0.06), z * 1.03 + m.r.uniform(-0.05, 0.05)), 0.004, "straw", 3)
    return m

def bedroll(v=0):
    m = M(21); W, D = 0.8, 1.9
    def fn(u, t):
        q = (u - 0.5) * 2; z = -D / 2 + 0.28 + t * (D - 0.3); a = abs(q)
        return Vector((q * W / 2, 0.065 + noise.noise(Vector((q * 2, z * 3, 9))) * 0.018 - 0.05 * a ** 6, z))
    m.sheet(fn, 10, 14, "wool", (1, 1, 1), both=True)
    m.rod((-W / 2, 0.1, -D / 2 + 0.2), (W / 2, 0.1, -D / 2 + 0.2), 0.095, "leather", 12)
    for x in (-0.22, 0.22): m.lathe([(0.1, -0.02), (0.1, 0.02)], (x, 0.1, -D / 2 + 0.2), "dark", 12, rot=(0, 0, math.pi / 2))
    return m

def table(v):
    m = M(30 + v); W, H, D = 1.2, 0.78, 0.8
    m.planks((W, 0.045, D), (0, H - 0.0225, 0), "wood", 4, "z", 0.006, 0.008, 0.002)
    if v == 0:
        for sx in (-1, 1):
            for sz in (-1, 1): m.box((0.075, H - 0.045, 0.075), (sx * (W / 2 - 0.1), (H - 0.045) / 2, sz * (D / 2 - 0.09)), "dark", 0.01, None, (0, 0, 0), 0.72)
        for sz in (-1, 1): m.box((W - 0.2, 0.1, 0.03), (0, H - 0.1, sz * (D / 2 - 0.09)), "dark", 0.006)
        for sx in (-1, 1): m.box((0.03, 0.1, D - 0.18), (sx * (W / 2 - 0.1), H - 0.1, 0), "dark", 0.006); m.box((0.03, 0.05, D - 0.2), (sx * (W / 2 - 0.1), 0.16, 0), "dark", 0.006)
        m.box((W - 0.2, 0.05, 0.03), (0, 0.16, 0), "dark", 0.006)
    else:   # a trestle table: crossed legs, a pegged stretcher
        L = math.hypot(0.52, H - 0.05); a = math.atan2(0.52, H - 0.05)
        for sx in (-1, 1):
            for s2 in (-1, 1): m.box((0.05, L, 0.075), (sx * (W / 2 - 0.2) + s2 * 0.012, (H - 0.05) / 2, 0), "dark", 0.008, None, (s2 * a, 0, 0))
            m.box((0.06, 0.05, D - 0.1), (sx * (W / 2 - 0.2), H - 0.07, 0), "dark", 0.008)
        m.box((W - 0.18, 0.07, 0.04), (0, (H - 0.05) / 2, 0), "dark", 0.008)
        for sx in (-1, 1): m.box((0.02, 0.11, 0.03), (sx * (W / 2 - 0.13), (H - 0.05) / 2, 0), "wood", 0.004)
    return m

def longtable(v=0):
    m = M(33); W, H, D = 0.9, 0.78, 3.0
    m.planks((W, 0.055, D), (0, H - 0.0275, 0), "wood", 4, "x", 0.006, 0.01, 0.002)
    for z in (-1.1, 0, 1.1):
        m.box((0.62, 0.07, 0.1), (0, 0.035, z), "dark", 0.012); m.box((0.7, 0.07, 0.08), (0, H - 0.09, z), "dark", 0.01)
        for sx in (-1, 1): m.box((0.08, H - 0.15, 0.07), (sx * 0.2, (H - 0.05) / 2, z), "dark", 0.01)
    m.box((0.05, 0.08, 2.2), (0, 0.26, 0), "dark", 0.01)
    return m

def maptable(v=0):
    m = M(34); W, H, D = 1.6, 0.85, 1.0
    m.planks((W, 0.06, D), (0, H - 0.03, 0), "wood", 5, "z", 0.005, 0.01, 0.002)
    for sx in (-1, 1):
        for sz in (-1, 1): m.lathe([(0.05, 0), (0.06, 0.06), (0.04, 0.14), (0.055, 0.4), (0.04, 0.6), (0.06, H - 0.06)], (sx * (W / 2 - 0.12), 0, sz * (D / 2 - 0.12)), "dark", 10)
    for sz in (-1, 1): m.box((W - 0.24, 0.12, 0.03), (0, H - 0.12, sz * (D / 2 - 0.12)), "dark", 0.006)
    return m

def chair(v):
    m = M(40 + v); W, D, S = 0.45, 0.45, 0.45
    for sx in (-1, 1):
        m.box((0.04, S, 0.04), (sx * (W / 2 - 0.03), S / 2, D / 2 - 0.03), "dark", 0.006, None, (0, 0, 0), 0.8)
        m.box((0.04, 0.92, 0.04), (sx * (W / 2 - 0.03), 0.455, -D / 2 + 0.035), "dark", 0.006, None, (-0.05, 0, 0))
        m.box((0.025, 0.03, D - 0.08), (sx * (W / 2 - 0.03), 0.2, 0), "dark", 0.004)
    m.box((W - 0.08, 0.03, 0.025), (0, 0.24, D / 2 - 0.03), "dark", 0.004)
    if v == 0:
        m.planks((W, 0.03, D - 0.02), (0, S - 0.015, 0.01), "wood", 3, "x", 0.004, 0.006, 0.001)
        for y in (0.58, 0.7, 0.83): m.box((W - 0.08, 0.055, 0.018), (0, y, -D / 2 + 0.035 - (y - 0.45) * 0.05), "wood", 0.005)
    else:
        m.pad((W - 0.03, 0.05, D - 0.05), (0, S - 0.02, 0.01), "straw", (0.95, 0.9, 0.8), (6, 6), 0.25, 0.004, 3)
        m.planks((W - 0.1, 0.38, 0.02), (0, 0.69, -D / 2 + 0.02), "wood", 3, "x", 0.004, 0.005, 0.001); m.box((W + 0.02, 0.06, 0.03), (0, 0.9, -D / 2 + 0.012), "dark", 0.012)
    return m

def stool(v=0):
    m = M(44); H = 0.5
    m.lathe([(0.19, H - 0.045), (0.2, H - 0.03), (0.2, H - 0.01), (0.185, H), (0.0, H - 0.008)], (0, 0, 0), "wood", 16)
    for i in range(3):
        a = i * 2.094 + 0.5; m.rod((math.cos(a) * 0.18, 0, math.sin(a) * 0.18), (math.cos(a) * 0.09, H - 0.03, math.sin(a) * 0.09), 0.018, "dark", 7, None, 0.022)
    return m

def bench(v=0):
    m = M(45); W, H, D = 1.4, 0.45, 0.4
    m.planks((W, 0.045, D - 0.04), (0, H - 0.0225, 0), "wood", 2, "z", 0.006, 0.008, 0.002)
    for sx in (-1, 1):
        m.box((0.05, H - 0.045, D - 0.1), (sx * (W / 2 - 0.18), (H - 0.045) / 2, 0), "dark", 0.008, None, (0, 0, 0), 1.12); m.box((0.052, 0.07, 0.1), (sx * (W / 2 - 0.18), 0.035, 0), "soot", 0)
    m.box((W - 0.4, 0.07, 0.03), (0, H - 0.13, 0), "dark", 0.006)
    return m

def logs(m, y=0.05, z=0.03, k=1.0):
    for x0, x1, yy, zz, ry in ((-0.26, 0.24, 0.05, 0.05, 0.1), (-0.22, 0.26, 0.05, -0.08, -0.12), (-0.2, 0.2, 0.14, 0.0, 0.35)):
        m.rod((x0 * k, y + yy, z + zz + ry * 0.12), (x1 * k, y + yy + 0.01, z + zz - ry * 0.12), 0.048, "soot", 8, (1.0, 1.0, 1.0)); m.rod((x1 * k, y + yy + 0.01, z + zz - ry * 0.12), (x1 * k + 0.012, y + yy + 0.01, z + zz - ry * 0.13), 0.044, "wood", 8)
    for i in range(20): m.ball(m.r.uniform(0.016, 0.034), (m.r.uniform(-0.26, 0.26) * k, y + 0.015, z + m.r.uniform(-0.12, 0.12)), "ember" if i % 3 else "soot", (1, 1, 1), 5, 3)

def stones(m, x0, x1, y0, y1, z0, z1, rows, seed, slot="stone"):
    """a stretch of masonry: courses of uneven blocks"""
    r = random.Random(seed); h = (y1 - y0) / rows
    for j in range(rows):
        x = x0; n = max(1, round((x1 - x0) / r.uniform(0.17, 0.26)))
        cuts = sorted([x0, x1] + [x0 + (x1 - x0) * (i + r.uniform(-0.18, 0.18)) / n for i in range(1, n)])
        for a, b in zip(cuts, cuts[1:]):
            d = r.uniform(-0.012, 0.014); m.box((b - a - 0.008, h - 0.008, z1 - z0 + d), ((a + b) / 2, y0 + h * (j + 0.5), (z0 + z1) / 2 + d / 2), slot, 0.016, (r.uniform(0.7, 1.0),) * 3)

def hearth(v):
    m = M(50 + v); W, H, D = 1.4, 1.2, 0.6; o = 0.42; zb = -D / 2
    m.box((W + 0.04, 0.05, D + 0.12), (0, 0.025, 0.04), "stone", 0.012, (0.7, 0.7, 0.7))                                 # the hearthstone
    m.box((W - 0.04, H - 0.1, 0.06), (0, H / 2, zb + 0.03), "soot", 0)                                                   # its back, black with soot
    for sx in (-1, 1):
        a, b = (-W / 2, -o) if sx < 0 else (o, W / 2)
        stones(m, a, b, 0.05, 0.8 if v == 1 else 0.92, zb, D / 2 - 0.02, 4 if v != 1 else 6, 7 + sx + v * 5)
        m.box((0.012, 0.74, D - 0.1), (sx * (o + 0.004), 0.42, -0.02), "soot", 0)
    if v == 1:   # a stone arch
        for i in range(7):
            a = math.pi * (0.12 + 0.76 * i / 6); m.box((0.155, 0.2, D - 0.03), (-math.cos(a) * 0.42, 0.6 + math.sin(a) * 0.29, -0.01), "stone", 0.014, (m.r.uniform(0.72, 1),) * 3, (0, 0, a - math.pi / 2))
        stones(m, -W / 2, W / 2, 0.97, H - 0.06, zb, D / 2 - 0.05, 1, 3)
        for sx in (-1, 1): m.box((0.3, 0.2, D - 0.06), (sx * 0.55, 0.88, -0.02), "stone", 0.014)
        m.box((0.92, 0.15, D - 0.1), (0, 0.915, -0.03), "stone", 0, (0.6, 0.6, 0.6))                                    # behind the arch's shoulders
    else:        # a timber lintel under a course of stone
        m.box((W - 0.1, 0.13, 0.16), (0, 0.85, D / 2 - 0.08), "dark", 0.014)
        m.box((W - 0.2, 0.14, D - 0.2), (0, 0.86, -0.08), "soot", 0)
        stones(m, -W / 2, W / 2, 0.92, H - 0.05, zb, D / 2 - 0.02, 1, 21 + v)
    m.box((W + 0.14, 0.06, D + 0.08), (0, H - 0.02, 0.04), "dark", 0.012)                                               # the mantel
    m.box((0.74, 0.03, 0.4), (0, 0.065, 0.0), "soot", 0.006, (1.6, 1.5, 1.4))                                          # the ash bed
    logs(m, 0.07)
    for sx in (-1, 1): m.box((0.02, 0.2, 0.02), (sx * 0.2, 0.15, 0.17), "iron", 0); m.box((0.02, 0.02, 0.3), (sx * 0.2, 0.09, 0.03), "iron", 0); m.ball(0.022, (sx * 0.2, 0.26, 0.17), "iron", None, 8, 5)
    # what stands on the mantel
    if v == 0: jug(m, 0.56, H + 0.01, 0.05, 0.9, (0.18, 0.2, 0.26)); candle(m, -0.55, H + 0.01, 0.06, 0.1); bowl(m, 0.05, H + 0.01, 0.19, 0.07)
    elif v == 1: candle(m, 0.55, H + 0.01, 0.06, 0.13); candle(m, -0.55, H + 0.01, 0.06, 0.09); jar(m, 0.15, H + 0.01, 0.19, CLAY, 0.8)
    else:   # a cooking pot on its chain
        m.rod((0, 0.86, 0.0), (0, 0.56, 0.0), 0.006, "iron", 5); m.lathe([(0.0, 0.3), (0.09, 0.31), (0.135, 0.37), (0.14, 0.44), (0.12, 0.5), (0.13, 0.515), (0.11, 0.5), (0.0, 0.485)], (0, 0, 0), "iron", 14, cap=False)
        m.tube([(-0.125, 0.5, 0), (-0.07, 0.57, 0), (0.07, 0.57, 0), (0.125, 0.5, 0)], 0.006, "iron", 5); bowl(m, -0.54, H + 0.01, 0.05, 0.08); jug(m, 0.56, H + 0.01, 0.04, 0.8)
    return m

def flue(v=0):   # the chimney breast over a hearth: one metre tall, stretched to the ceiling
    m = M(55); stones(m, -0.4, 0.4, 0.0, 1.0, -0.3, 0.0, 5, 91)
    return m

def chest(v=0):
    m = M(60); W, H, D = 0.9, 0.55, 0.5; h = 0.34
    m.planks((W - 0.02, h, D - 0.02), (0, 0.04 + h / 2, 0), "wood", 3, "y", 0.006, 0.006, 0.003)
    for i in range(7):   # a rounded lid
        a = math.pi * (i + 0.5) / 7; m.box((W - 0.03, 0.03, 0.125), (0, 0.04 + h + math.sin(a) * 0.16, -math.cos(a) * (D / 2 - 0.03)), "wood", 0.005, None, (-(math.pi / 2 - a), 0, 0))
    for sx in (-1, 1):
        m.lathe([(D / 2 - 0.02, -0.012), (D / 2 - 0.02, 0.012)], (sx * (W / 2 - 0.03), 0.38, 0), "dark", 16, None, (0, 0, math.pi / 2))
        for sz in (-1, 1): m.box((0.06, 0.4, 0.06), (sx * (W / 2 - 0.025), 0.2, sz * (D / 2 - 0.025)), "dark", 0.008)
        m.box((0.02, 0.03, 0.14), (sx * (W / 2 + 0.005), 0.26, 0), "iron", 0.005)
    for x in (-0.28, 0.28):
        m.box((0.05, 0.35, 0.012), (x, 0.21, D / 2 - 0.003), "iron", 0.003)
        for i in range(7): a = math.pi * (i + 0.5) / 7; m.box((0.05, 0.012, 0.132), (x, 0.038 + h + math.sin(a) * 0.182, -math.cos(a) * (D / 2 - 0.008)), "iron", 0.002, None, (-(math.pi / 2 - a), 0, 0))
    m.box((0.11, 0.13, 0.016), (0, 0.35, D / 2 + 0.002), "iron", 0.005); m.box((0.016, 0.035, 0.01), (0, 0.34, D / 2 + 0.01), "soot", 0)
    return m

SHELF_Y = [0.09, 0.62, 1.12, 1.6]   # the tops of a shelf's boards
def shelf(v=0):
    m = M(70 + v); W, H, D = 1.2, 1.8, 0.35
    m.planks((W - 0.06, H - 0.08, 0.02), (0, H / 2, -D / 2 + 0.012), "dark", 6, "x", 0.005, 0.004, 0.001)
    for sx in (-1, 1): m.box((0.04, H, D), (sx * (W / 2 - 0.02), H / 2, 0), "dark", 0.008)
    for y in SHELF_Y: m.box((W - 0.08, 0.03, D - 0.03), (0, y - 0.015, 0.005), "wood", 0.005)
    m.box((W + 0.06, 0.05, D + 0.04), (0, H - 0.0, 0.01), "dark", 0.012); m.box((W - 0.08, 0.06, 0.02), (0, 0.035, D / 2 - 0.03), "dark", 0.004)
    return m

def cupboard(v=0):
    m = M(74 + v); W, H, D = 1.0, 1.9, 0.5
    m.box((W - 0.04, H - 0.14, D - 0.04), (0, H / 2, -0.015), "dark", 0.01)
    m.box((W + 0.06, 0.07, D + 0.05), (0, H - 0.035, 0.0), "dark", 0.018); m.box((W + 0.02, 0.1, D), (0, 0.05, 0), "dark", 0.012)
    for sx in (-1, 1):
        for y0, y1 in ((0.13, 0.86), (0.9, 1.8)):
            cy, h = (y0 + y1) / 2, y1 - y0
            m.box((W / 2 - 0.05, h, 0.03), (sx * (W / 4 - 0.005), cy, D / 2 - 0.02), "wood", 0.006)
            m.box((W / 2 - 0.19, h - 0.16, 0.02), (sx * (W / 4 - 0.005), cy, D / 2 - 0.001), "wood", 0.012, (0.72,) * 3)
            m.ball(0.017, (sx * 0.045, cy, D / 2 + 0.012), "iron", None, 8, 5)
            for q in (0.12, h - 0.12): m.box((0.12, 0.022, 0.008), (sx * (W / 2 - 0.09), y0 + q, D / 2 - 0.002), "iron", 0.002)
    return m

def barrel(v=0):
    m = M(78 + v); H, R = 0.9, 0.3; n = 14
    for i in range(n):   # staves
        a0, a1 = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n - 0.012; V = []; P = [(0.84, 0), (0.95, 0.18), (0.985, 0.45), (0.95, 0.72), (0.84, 0.9)]
        for k, y in P:
            for a in (a0, a1): V.append((math.cos(a) * R * k, y, math.sin(a) * R * k))
        m.add(V, [(2 * j, 2 * j + 2, 2 * j + 3, 2 * j + 1) for j in range(4)], "wood")
    for y, k in ((0.07, 0.885), (0.25, 0.97), (0.65, 0.97), (0.83, 0.885)): m.lathe([(R * k + 0.004, y - 0.022), (R * k + 0.009, y), (R * k + 0.004, y + 0.022)], (0, 0, 0), "iron", n)
    m.lathe([(0, 0.86), (R * 0.82, 0.86)], (0, 0, 0), "dark", n, cap=False); m.lathe([(R * 0.8, 0.86), (R * 0.84, 0.9), (R * 0.77, 0.9), (R * 0.77, 0.86)], (0, 0, 0), "wood", n, cap=False)
    m.box((0.3, 0.02, 0.09), (0, 0.87, 0), "wood", 0.004)
    return m

def counter(v):
    m = M(80 + v); W, H, D = 2.0, 1.0, 0.6
    m.planks((W + 0.06, 0.06, D + 0.08), (0, H - 0.03, 0), "wood", 3, "z", 0.005, 0.012, 0.0015)
    m.box((W - 0.08, H - 0.1, D - 0.12), (0, H / 2, -0.02), "dark", 0)
    if v == 0:   # panelled
        m.box((W, 0.1, D), (0, 0.05, 0), "dark", 0.012); m.box((W, 0.08, D - 0.02), (0, H - 0.1, 0), "dark", 0.01)
        for i in range(4):
            x = -W / 2 + W / 8 + i * W / 4; m.box((W / 4 - 0.1, H - 0.3, 0.03), (x, H / 2 - 0.02, D / 2 - 0.075), "wood", 0.014); m.box((W / 4 - 0.22, H - 0.44, 0.02), (x, H / 2 - 0.02, D / 2 - 0.056), "wood", 0.012, (0.8,) * 3)
        for i in range(5): m.box((0.075, H - 0.16, 0.06), (-W / 2 + 0.04 + i * (W - 0.08) / 4, H / 2 - 0.01, D / 2 - 0.05), "dark", 0.01)
    elif v == 1:   # upright boards between corner posts, iron strapped
        m.planks((W - 0.12, H - 0.1, 0.035), (0, H / 2 - 0.02, D / 2 - 0.06), "wood", 11, "x", 0.007, 0.008, 0.005)
        for sx in (-1, 1): m.box((0.1, H - 0.06, 0.1), (sx * (W / 2 - 0.05), H / 2 - 0.03, D / 2 - 0.06), "dark", 0.014); m.box((0.1, H - 0.06, 0.1), (sx * (W / 2 - 0.05), H / 2 - 0.03, -D / 2 + 0.06), "dark", 0.014)
        for y in (0.2, 0.78): m.box((W - 0.16, 0.045, 0.012), (0, y, D / 2 - 0.034), "iron", 0.003)
    else:   # a cloth-hung stall counter
        def fn(u, t): x = (u - 0.5) * (W - 0.02); return Vector((x, H - 0.07 - t * 0.78, D / 2 - 0.035 + 0.014 * math.sin(x * 21) * (0.3 + t) + 0.012 * t))
        m.sheet(fn, 40, 5, "wool", (1, 1, 1), both=True); m.box((W, 0.1, D - 0.06), (0, 0.05, 0), "dark", 0.012)
        def f2(u, t): x = (u - 0.5) * (W + 0.02); return Vector((x, H + 0.004 - 0.12 * max(0, t - 0.75) / 0.25 * (1 + 0.25 * math.sin(x * 14)), -0.2 + t * 0.535 + (0.01 if t > 0.7 else 0)))
        m.sheet(f2, 24, 8, "cloth", (0.95, 0.9, 0.8), both=True)
    for sx in (-1, 1): m.box((0.03, H - 0.2, D - 0.14), (sx * (W / 2 - 0.035), H / 2, -0.01), "wood", 0.006)
    return m

def workbench(v=0):
    m = M(84); W, H, D = 1.6, 0.9, 0.7
    m.planks((W, 0.09, D), (0, H - 0.045, 0), "wood", 3, "z", 0.005, 0.012, 0.002)
    for sx in (-1, 1):
        for sz in (-1, 1): m.box((0.11, H - 0.09, 0.11), (sx * (W / 2 - 0.12), (H - 0.09) / 2, sz * (D / 2 - 0.1)), "dark", 0.012)
        m.box((0.06, 0.09, D - 0.3), (sx * (W / 2 - 0.12), 0.2, 0), "dark", 0.008)
    m.planks((W - 0.26, 0.03, D - 0.16), (0, 0.255, 0), "wood", 3, "z", 0.008, 0.005, 0.002); m.box((W - 0.3, 0.1, 0.03), (0, H - 0.16, D / 2 - 0.09), "dark", 0.006)
    crate(m, -0.35, 0.27, -0.02, 0.42, 0.24, 0.36, 0.1)
    m.box((0.16, 0.12, 0.06), (W / 2 - 0.3, H - 0.1, D / 2 + 0.015), "dark", 0.008); m.rod((W / 2 - 0.3, H - 0.12, D / 2 + 0.04), (W / 2 - 0.3, H - 0.12, D / 2 + 0.075), 0.016, "iron", 8); m.rod((W / 2 - 0.4, H - 0.12, D / 2 + 0.068), (W / 2 - 0.2, H - 0.12, D / 2 + 0.068), 0.008, "wood", 6)
    return m

def throne(v=0):
    m = M(90); W, H, D = 1.3, 2.1, 1.0
    m.box((W, 0.1, D), (0, 0.05, 0), "stone", 0.02); m.box((W - 0.12, 0.1, D - 0.1), (0, 0.15, -0.03), "stone", 0.02)
    m.box((W - 0.3, 0.32, D - 0.36), (0, 0.36, -0.04), "dark", 0.02); m.box((W - 0.36, 0.2, 0.02), (0, 0.36, D / 2 - 0.215), "gold", 0.03)
    m.pad((W - 0.36, 0.14, D - 0.4), (0, 0.57, -0.02), "wool", (1, 1, 1), (10, 8), 0.35)
    for sx in (-1, 1):
        x = sx * (W / 2 - 0.16)
        m.box((0.12, H - 0.42, 0.12), (x, 0.2 + (H - 0.42) / 2, -D / 2 + 0.16), "dark", 0.016); m.lathe([(0.03, 0), (0.07, 0.05), (0.075, 0.1), (0.03, 0.16), (0.035, 0.19), (0.0, 0.26)], (x, H - 0.22, -D / 2 + 0.16), "gold", 10)
        m.box((0.1, 0.09, D - 0.34), (x, 0.88, 0.02), "dark", 0.02); m.ball(0.068, (x, 0.9, D / 2 - 0.18), "gold", None, 10, 7); m.lathe([(0.05, 0), (0.035, 0.12), (0.05, 0.3), (0.045, 0.62)], (x, 0.2, D / 2 - 0.2), "dark", 10)
    m.box((W - 0.42, H - 0.75, 0.07), (0, 1.22, -D / 2 + 0.16), "dark", 0.01);
    m.at((0, 1.15, -D / 2 + 0.21), (math.pi / 2, 0, 0)); m.pad((W - 0.52, 0.09, 0.95), (0, 0, 0), "wool", (1, 1, 1), (8, 10), 0.35); m.at()
    # the crest: one arched board from post to post, a gold rim along it, a fan of gold rays round the boss
    z = -D / 2 + 0.16; arc = lambda a, rx, ry: (math.cos(a) * rx, 1.87 + math.sin(a) * ry)
    slab(m, [arc(math.pi * i / 16, 0.45, 0.31) for i in range(17)], z - 0.035, z + 0.035, "dark")
    m.tube([(*arc(math.pi * i / 16, 0.45, 0.31), z) for i in range(17)], 0.034, "gold", 8); m.box((0.92, 0.045, 0.09), (0, 1.885, z), "gold", 0.012)
    for i in range(7): a = math.pi * (0.1 + 0.8 * i / 6); x, y = arc(a, 0.27, 0.185); m.box((0.04, 0.2, 0.03), (x, y, z + 0.04), "gold", 0.01, None, (0, 0, math.atan2(y - 1.87, x) - math.pi / 2), 0.4)
    m.at((0, 1.95, z + 0.035), (math.pi / 2, 0, 0)); m.lathe([(0.1, 0), (0.09, 0.03), (0.0, 0.05)], (0, 0, 0), "gold", 14); m.at(); gem(m, 0, 1.95, z + 0.085, 0.035, RED)
    m.lathe([(0.03, 0), (0.05, 0.03), (0.055, 0.07), (0.02, 0.12), (0.0, 0.17)], (0, 2.17, z), "gold", 10)
    return m

def brazier(v=0):
    m = M(92); H = 1.0
    for i in range(3):
        a = i * 2.094 + 0.5; m.tube([(math.cos(a) * 0.27, 0.0, math.sin(a) * 0.27), (math.cos(a) * 0.12, 0.42, math.sin(a) * 0.12), (math.cos(a) * 0.21, H - 0.16, math.sin(a) * 0.21)], 0.018, "iron", 7); m.ball(0.03, (math.cos(a) * 0.27, 0.025, math.sin(a) * 0.27), "iron", None, 8, 5)
    m.lathe([(0.125, 0.4), (0.135, 0.42), (0.125, 0.44)], (0, 0, 0), "iron", 14)
    m.lathe([(0.0, H - 0.27), (0.14, H - 0.25), (0.25, H - 0.14), (0.3, H - 0.01), (0.31, H + 0.01), (0.27, H - 0.01), (0.2, H - 0.12), (0.0, H - 0.14)], (0, 0, 0), "iron", 18, cap=False)
    for i in range(34): a = i * 2.4; q = 0.04 * math.sqrt(i); m.ball(m.r.uniform(0.03, 0.05), (math.cos(a) * q, H - 0.03 + 0.03 * (1 - q / 0.24), math.sin(a) * q), "ember" if i % 3 else "soot", (1, 1, 1), 6, 4)
    return m

def banner(v=0):
    m = M(94); W = 1.0
    m.rod((-W / 2 - 0.07, 3.05, 0.02), (W / 2 + 0.07, 3.05, 0.02), 0.022, "dark", 8)
    for sx in (-1, 1): m.ball(0.035, (sx * (W / 2 + 0.08), 3.05, 0.02), "gold", None, 8, 6)
    def fn(u, t):
        x = (u - 0.5) * W; tail = 0.2 * (1 - abs(u - 0.5) * 2) if t > 0.999 else 0
        return Vector((x, 3.03 - t * 1.5 - tail, 0.03 + 0.018 * math.sin(x * 9 + t * 2) * (0.3 + t)))
    m.sheet(fn, 14, 12, "wool", None, lambda u, t: (1.0, 0.85, 0.4) if (abs(u - 0.5) > 0.42 or t < 0.06) else (1, 1, 1), both=True)
    m.at((0, 2.35, 0.055), (math.pi / 2, 0, 0)); m.lathe([(0.2, 0), (0.19, 0.012), (0.14, 0.012), (0.13, 0)], (0, 0, 0), "gold", 16, cap=False); m.at(); m.box((0.05, 0.34, 0.014), (0, 2.35, 0.062), "gold", 0.004); m.box((0.2, 0.05, 0.014), (0, 2.42, 0.063), "gold", 0.004)
    return m

def rug(v, W=1.6, D=1.1, nu=40, nv=28, k=1.0):
    """k: how large its pattern is (rug_big, for the middle of a large room)"""
    m = M(96 + v)
    A = [((0.62, 0.22, 0.18), (0.74, 0.64, 0.46)), ((0.27, 0.34, 0.5), (0.72, 0.65, 0.5)), ((0.31, 0.38, 0.26), (0.72, 0.6, 0.36))][v]
    def cols(u, t):
        a = min(u, 1 - u) * W; b = min(t, 1 - t) * D; e = min(a, b) / k
        if e < 0.055: return tuple(q * 0.45 for q in A[0])
        if e < 0.12: return A[1]
        if e < 0.17: return tuple(q * 0.6 for q in A[0])
        d = abs(((u - 0.5) * W / 0.34 / k + 100.5) % 1 - 0.5) + abs(((t - 0.5) * D / 0.34 / k + 100.5) % 1 - 0.5)
        return A[1] if 0.36 < d < 0.52 else ((0.35, 0.12, 0.1) if d < 0.16 else A[0])
    m.sheet(lambda u, t: Vector(((u - 0.5) * W, 0.074 + 0.004 * math.sin(u * 23 + t * 5), (t - 0.5) * D)), nu, nv, "cloth", None, cols)
    for sx in (-1, 1):
        n = round(26 * D / 1.1)
        for i in range(n): z = (i / (n - 1) - 0.5) * (D - 0.03); m.box((0.06, 0.006, 0.012), (sx * (W / 2 + 0.028), 0.068, z), "cloth", 0, (0.85, 0.78, 0.6), (0, m.r.uniform(-0.25, 0.25), 0))
    return m

def carpet(v=0):
    m = M(99); W, D = 1.8, 4.4
    def cols(u, t): a = min(u, 1 - u) * W; return (0.95, 0.72, 0.25) if 0.08 < a < 0.16 else ((0.5, 0.1, 0.08) if a < 0.08 or (int((t * D + abs(u - 0.5) * W * 0.8) / 0.22) % 2) else (0.62, 0.13, 0.1))
    m.sheet(lambda u, t: Vector(((u - 0.5) * W, 0.074, (t - 0.5) * D)), 22, 40, "cloth", None, cols)
    return m

def loom(v=0):
    m = M(100); W, H, D = 1.2, 1.4, 0.8
    for sx in (-1, 1):
        for sz in (-1, 1): m.box((0.075, H if sz < 0 else 0.95, 0.075), (sx * (W / 2 - 0.04), (H if sz < 0 else 0.95) / 2, sz * (D / 2 - 0.04)), "dark", 0.01)
        m.box((0.05, 0.07, D - 0.1), (sx * (W / 2 - 0.04), 0.75, 0), "dark", 0.008); m.box((0.05, 0.06, D - 0.1), (sx * (W / 2 - 0.04), 0.18, 0), "dark", 0.008)
    m.box((W, 0.09, 0.09), (0, H - 0.03, -D / 2 + 0.04), "wood", 0.012); m.rod((-W / 2 + 0.05, 0.8, D / 2 - 0.06), (W / 2 - 0.05, 0.8, D / 2 - 0.06), 0.05, "wood", 12); m.rod((-W / 2 + 0.05, H - 0.16, -D / 2 + 0.05), (W / 2 - 0.05, H - 0.16, -D / 2 + 0.05), 0.045, "wood", 12)
    for i in range(30): x = -0.44 + i * 0.88 / 29; m.rod((x, H - 0.16, -D / 2 + 0.09), (x, 0.86, 0.02), 0.0025, "cloth", 3, (1, 1, 1))
    m.sheet(lambda u, t: Vector(((u - 0.5) * 0.9, 0.86 - 0.012 * t, 0.02 + t * 0.29)), 12, 6, "cloth", None, lambda u, t: [(0.85, 0.3, 0.22), (0.95, 0.88, 0.7), (0.3, 0.4, 0.7)][int(t * 6) % 3], both=True)
    m.box((W - 0.16, 0.24, 0.04), (0, 1.0, -0.05), "wood", 0.008)
    for i, c in enumerate([(0.85, 0.3, 0.22), (0.3, 0.4, 0.7), (0.9, 0.75, 0.3)]): m.ball(0.075, (-0.35 + i * 0.17, 0.075, 0.1), "cloth", c, 9, 6)
    return m

def rack(v=0):   # a hide stretched to dry
    m = M(104); W, H, D = 1.2, 1.5, 0.3
    for sx in (-1, 1): m.rod((sx * (W / 2 - 0.05), 0, 0.09), (sx * (W / 2 - 0.05), H, -0.05), 0.03, "dark", 8); m.box((0.09, 0.05, D), (sx * (W / 2 - 0.05), 0.025, 0), "dark", 0.01)
    for y in (0.32, H - 0.08): m.rod((-W / 2, y, 0.09 - y * 0.093), (W / 2, y, 0.09 - y * 0.093), 0.026, "wood", 8)
    def fn(u, t):
        x = (u - 0.5) * 0.82; y = 1.32 - t * 0.9; w = 0.8 + 0.2 * math.sin(t * math.pi) + 0.1 * math.cos(t * 12); return Vector((x * w, y - 0.05 * math.cos((u - 0.5) * 8), 0.07 - y * 0.093 + 0.02 * math.sin(u * 7) * math.sin(t * 5)))
    m.sheet(fn, 10, 10, "leather", (1, 0.9, 0.8), both=True)
    for i in range(5):
        x = -0.36 + i * 0.18; m.rod((x, 1.3, -0.04), (x * 1.05, H - 0.08, -0.045), 0.004, "straw", 4); m.rod((x, 0.45, 0.03), (x * 1.05, 0.32, 0.06), 0.004, "straw", 4)
    return m

def sacks(v=0):
    m = M(106); sack(m, -0.36, 0, 0.0, 0.36, 0.62, 0.5, None, 1); sack(m, 0.0, 0, 0.03, 0.37, 0.58, 0.5, (0.72, 0.52, 0.2), 2); sack(m, 0.37, 0, -0.01, 0.35, 0.66, 0.5, None, 3)
    return m

def quern(v=0):
    m = M(108); W, H = 0.8, 0.75
    m.lathe([(0.36, 0), (0.38, 0.03), (0.37, H - 0.28), (0.39, H - 0.24)], (0, 0, 0), "wood", 8); m.lathe([(0.385, 0.1), (0.385, 0.14)], (0, 0, 0), "iron", 8); m.lathe([(0.39, 0.38), (0.39, 0.42)], (0, 0, 0), "iron", 8)
    m.lathe([(0.34, H - 0.24), (0.35, H - 0.22), (0.35, H - 0.13), (0.33, H - 0.115)], (0, 0, 0), "stone", 20); m.lathe([(0.3, H - 0.105), (0.32, H - 0.09), (0.31, H), (0.26, H + 0.02), (0.07, H + 0.02), (0.05, H - 0.03), (0, H - 0.03)], (0, 0, 0), "stone", 20, (0.8,) * 3, cap=False)
    m.rod((0.22, H, 0.05), (0.22, H + 0.2, 0.05), 0.018, "dark", 8); m.lathe([(0.35, H - 0.115), (0.37, H - 0.225)], (0, 0, 0), "paint", 20, (0.8, 0.72, 0.55), cap=False)
    return m

def altar(v=0):
    m = M(110); W, H, D = 1.4, 1.0, 0.55
    m.box((W, 0.09, D), (0, 0.045, 0), "stone", 0.02); m.box((W - 0.2, 0.75, D - 0.14), (0, 0.46, -0.02), "stone", 0.014, (0.85,) * 3); m.box((W, 0.1, D), (0, 0.88, 0), "stone", 0.02)
    for x in (-0.38, 0, 0.38): m.box((0.24, 0.5, 0.02), (x, 0.47, D / 2 - 0.09), "stone", 0.02, (0.65,) * 3); m.at((x, 0.55, D / 2 - 0.075), (math.pi / 2, 0, 0)); m.lathe([(0.07, 0), (0.06, 0.014), (0.03, 0.014), (0.025, 0)], (0, 0, 0), "gold", 12, cap=False); m.at()
    def fn(u, t): x = (u - 0.5) * 0.6; return Vector((x, 0.937 - max(0, t - 0.55) * 0.95, -0.2 + min(t, 0.55) * 0.88 + (0.008 + 0.012 * math.sin(x * 16) if t > 0.55 else 0)))
    m.sheet(fn, 10, 14, "cloth", None, lambda u, t: (1.0, 0.8, 0.35) if t > 0.93 or abs(u - 0.5) > 0.42 else (0.97, 0.94, 0.9), both=True)
    candle(m, -0.52, 0.93, 0, 0.18); candle(m, 0.52, 0.93, 0, 0.14); m.lathe([(0.05, 0), (0.05, 0.01), (0.012, 0.02), (0.012, 0.08), (0.05, 0.11), (0.06, 0.17), (0.05, 0.17), (0, 0.12)], (0, 0.938, 0), "gold", 12, cap=False)
    return m

def tub(v=0):
    m = M(112); R = 0.44; n = 16
    for i in range(n):
        a0, a1 = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n - 0.012; V = []
        for k, y in ((0.88, 0.03), (1.0, 0.6), (0.94, 0.6), (0.84, 0.1)):
            for a in (a0, a1): V.append((math.cos(a) * R * k, y, math.sin(a) * R * k))
        m.add(V, [(2 * j, 2 * j + 2, 2 * j + 3, 2 * j + 1) for j in range(3)], "wood")
    for y, k in ((0.14, 0.905), (0.48, 0.975)): m.lathe([(R * k + 0.004, y - 0.022), (R * k + 0.01, y + 0.022)], (0, 0, 0), "iron", n)
    m.lathe([(0, 0.46), (R * 0.91, 0.46)], (0, 0, 0), "paint", n, (0.2, 0.28, 0.32), cap=False)
    m.sheet(lambda u, t: Vector((0.16 + (u - 0.5) * 0.26, 0.62 - 0.3 * abs(t - 0.4) ** 1.2 + 0.01 * math.sin(u * 12), 0.25 + t * 0.24)), 8, 8, "cloth", (0.95, 0.93, 0.9), both=True)
    return m

def cutstones(v=0):   # a mason's blocks and tools
    m = M(114)
    for x, y, z, w, h, d, r in ((-0.26, 0, 0, 0.42, 0.3, 0.5, 0.04), (0.22, 0, 0.02, 0.44, 0.27, 0.46, -0.07), (-0.08, 0.3, 0.0, 0.44, 0.26, 0.4, 0.12)): m.box((w, h, d), (x, y + h / 2, z), "stone", 0.012, None, (0, r, 0))
    m.rod((0.28, 0.285, 0.15), (0.42, 0.29, 0.02), 0.011, "iron", 6); m.rod((0.08, 0.29, 0.18), (0.3, 0.29, 0.08), 0.014, "wood", 7); m.box((0.06, 0.06, 0.13), (0.09, 0.305, 0.175), "iron", 0.008, None, (0, -0.4, 0))
    for i in range(8): m.box((0.05, 0.03, 0.04), (m.r.uniform(-0.45, 0.45), 0.015, m.r.uniform(0.22, 0.34)), "stone", 0.006, None, (0, m.r.uniform(0, 3), 0))
    return m

def screen(v=0):   # a plank partition, one bay a metre wide (stretched a little to fill its length)
    m = M(120 + v); W, H, D = 1.0, 2.1, 0.08
    for sx in (-1, 1): m.box((0.06, H, 0.08), (sx * (W / 2 - 0.03), H / 2, 0), "dark", 0.008)
    m.box((W, 0.08, 0.075), (0, H - 0.04, 0), "dark", 0.008); m.box((W, 0.1, 0.075), (0, 0.11, 0), "dark", 0.008); m.box((W, 0.07, 0.07), (0, 1.12, 0), "dark", 0.008)
    m.planks((W - 0.12, 1.0, 0.03), (0, 0.6, 0), "wood", 5, "x", 0.004, 0.004, 0.002)
    if v == 0: m.planks((W - 0.12, 0.92, 0.03), (0, 1.6, 0), "wood", 5, "x", 0.004, 0.004, 0.002)
    else: m.box((W - 0.12, 0.92, 0.03), (0, 1.6, 0), "straw", 0, (0.62, 0.6, 0.55)); m.box((0.07, 1.22, 0.055), (0, 1.6, 0), "dark", 0.006, None, (0, 0, -0.76))   # sacking over wattle, braced
    return m

def curtain(v=0):   # hung in a partition's opening, one metre wide, drawn half back
    m = M(124); W = 1.0; H = 2.08
    m.box((W, 0.07, 0.07), (0, 2.065, 0), "dark", 0.006); m.rod((-W / 2, 1.98, 0), (W / 2, 1.98, 0), 0.013, "iron", 6)
    def fn(u, t):
        x = -W / 2 + 0.03 + u * (W * 0.72 - 0.12 * math.sin(t * 2.6)); return Vector((x, 1.99 - t * 1.88, 0.045 * math.sin(u * 34) * (0.55 + 0.45 * t) + 0.012 * math.sin(t * 5)))
    m.sheet(fn, 34, 8, "wool", (1, 1, 1), both=True)
    for i in range(8): m.lathe([(0.022, -0.006), (0.022, 0.006)], (-W / 2 + 0.06 + i * 0.09, 1.98, 0), "iron", 8, None, (0, 0, math.pi / 2))
    return m

def wrack(v=0):   # a weapon rack: swords, axes and spears standing in a frame
    m = M(130); W, H, D = 1.4, 1.7, 0.4
    for sx in (-1, 1):
        m.box((0.07, 1.25, 0.07), (sx * (W / 2 - 0.04), 0.625, -0.08), "dark", 0.01); m.box((0.08, 0.06, D), (sx * (W / 2 - 0.04), 0.03, 0), "dark", 0.012)
    for y in (0.55, 1.18): m.box((W, 0.06, 0.09), (0, y, -0.08), "wood", 0.01)
    m.box((W - 0.1, 0.05, 0.22), (0, 0.1, 0.0), "wood", 0.01)
    for i, x in enumerate((-0.5, -0.3, -0.1)): sword(m, (x, 0.15, 0.0), 1.18 + 0.05 * (i % 2))
    for x in (0.12, 0.3):   # axes
        m.rod((x, 0.13, 0.02), (x, 1.32, -0.02), 0.016, "wood", 7); m.box((0.02, 0.2, 0.05), (x, 1.2, 0.0), "iron", 0.004)
        m.add([(x, 1.27, 0.02), (x, 1.13, 0.02), (x + 0.008, 1.06, 0.17), (x + 0.008, 1.34, 0.17), (x - 0.008, 1.06, 0.17), (x - 0.008, 1.34, 0.17)], [(0, 1, 2, 3), (1, 0, 5, 4), (2, 4, 5, 3), (0, 3, 5), (1, 4, 2)], "iron", (1, 1, 1))
    for x in (0.48, 0.58): m.rod((x, 0.13, 0.03), (x, 1.62, -0.05), 0.014, "wood", 7); m.lathe([(0.028, 0), (0.034, 0.04), (0.0, 0.22)], (x, 1.6, -0.05), "iron", 4, (1, 1, 1), squash=0.35)
    return m

def armstand(v=0):   # a suit of armour on its stand
    m = M(132);
    m.box((0.5, 0.05, 0.07), (0, 0.025, 0), "dark", 0.01); m.box((0.07, 0.05, 0.4), (0, 0.025, 0), "dark", 0.01); m.rod((0, 0.04, 0), (0, 1.62, 0), 0.028, "wood", 8); m.rod((-0.24, 1.32, 0), (0.24, 1.32, 0), 0.022, "wood", 7)
    m.lathe([(0.15, 0.78), (0.185, 0.84), (0.15, 0.96), (0.19, 1.14), (0.2, 1.28), (0.15, 1.38), (0.08, 1.41)], (0, 0, 0), "iron", 16, (1, 1, 1), squash=0.72)
    m.box((0.02, 0.44, 0.02), (0, 1.13, 0.14), "gold", 0.006); m.lathe([(0.19, 0.835), (0.19, 0.875)], (0, 0, 0), "leather", 16, squash=0.74)
    for sx in (-1, 1): m.ball(0.105, (sx * 0.23, 1.31, 0), "iron", (1, 1, 1), 12, 7, (1, 0.8, 1.05)); m.lathe([(0.062, 0), (0.05, 0.24), (0.058, 0.27)], (sx * 0.255, 0.98, 0), "iron", 10, (0.85, 0.85, 0.85))
    m.lathe([(0.235, 0.52), (0.2, 0.7), (0.17, 0.82)], (0, 0, 0), "leather", 16, (0.8, 0.8, 0.8), cap=False, squash=0.75); helmet(m, 0, 1.45, 0, 1.0, RED)
    return m

def crates(v=0):
    m = M(134); crate(m, -0.24, 0, 0.0, 0.5, 0.4, 0.5, 0.05, (0.62, 0.16, 0.06)); crate(m, 0.28, 0, -0.02, 0.44, 0.36, 0.46, -0.08); crate(m, 0.26, 0.37, -0.02, 0.4, 0.3, 0.4, 0.12, (0.7, 0.6, 0.12))
    return m

def gemcase(v=0):   # a low display case, its tray lined with velvet
    m = M(136); W, H, D = 1.3, 0.95, 0.6
    for sx in (-1, 1):
        for sz in (-1, 1): m.lathe([(0.02, 0), (0.032, 0.05), (0.022, 0.2), (0.034, 0.5), (0.034, 0.72)], (sx * (W / 2 - 0.06), 0, sz * (D / 2 - 0.06)), "dark", 9)
    m.box((W, 0.1, D), (0, 0.74, 0), "dark", 0.012); m.box((W - 0.1, 0.02, D - 0.1), (0, 0.795, 0), "wool", 0)
    for sz in (-1, 1): m.box((W, 0.1, 0.035), (0, 0.84, sz * (D / 2 - 0.018)), "wood", 0.006);
    for sx in (-1, 1): m.box((0.035, 0.1, D - 0.07), (sx * (W / 2 - 0.018), 0.84, 0), "wood", 0.006)
    r = random.Random(5); C = [RED, BLUE, GREEN, PURPLE, TEAL, GOLDC, WHITE]
    for i in range(7):
        for j in range(3):
            x = -0.5 + i * 0.167; z = -0.15 + j * 0.15
            if (i + j) % 4 == 3: m.lathe([(0.03, 0), (0.034, 0.008), (0.03, 0.016), (0.024, 0.008)], (x, 0.808, z), "gold", 12, cap=False); gem(m, x, 0.812, z + 0.03, 0.013, C[(i * 2 + j) % 7])
            else: m.box((0.07, 0.016, 0.07), (x, 0.812, z), "cloth", 0.006); gem(m, x, 0.818, z, 0.026, C[(i * 3 + j * 2) % 7], r.uniform(-0.4, 0.4))
    return m

def cauldron(v=0):
    m = M(138)
    for i in range(3): a = i * 2.094 + 0.52; m.rod((math.cos(a) * 0.36, 0, math.sin(a) * 0.36), (math.cos(a) * 0.05, 1.35, math.sin(a) * 0.05), 0.018, "iron", 7)
    m.rod((0, 1.32, 0), (0, 0.86, 0), 0.007, "iron", 5); m.lathe([(0, 0.3), (0.14, 0.32), (0.25, 0.42), (0.27, 0.56), (0.23, 0.68), (0.25, 0.71), (0.23, 0.71), (0.21, 0.67), (0.0, 0.63)], (0, 0, 0), "iron", 18, cap=False)
    m.lathe([(0, 0.645), (0.215, 0.64)], (0, 0, 0), "paint", 18, (0.12, 0.42, 0.1), cap=False)
    for i in range(6): a = i * 1.9; m.ball(0.02 + 0.008 * (i % 3), (math.cos(a) * 0.11, 0.645, math.sin(a) * 0.11), "paint", (0.25, 0.6, 0.18), 7, 4)
    m.tube([(-0.24, 0.69, 0), (-0.13, 0.86, 0), (0.13, 0.86, 0), (0.24, 0.69, 0)], 0.008, "iron", 5)
    for i in range(16): a = i * 2.4; q = 0.045 * math.sqrt(i); m.ball(0.035, (math.cos(a) * q, 0.03, math.sin(a) * q), "ember" if i % 2 else "soot", (1, 1, 1), 6, 4)
    for i in range(9): a = i * 0.698; m.ball(0.06, (math.cos(a) * 0.27, 0.03, math.sin(a) * 0.27), "stone", None, 7, 4, (1, 0.8, 1))
    return m

def nightstand(v=0):
    m = M(140); W, H, D = 0.45, 0.6, 0.4
    m.box((W, 0.03, D), (0, H - 0.015, 0), "wood", 0.008); m.box((W - 0.05, 0.2, D - 0.05), (0, H - 0.14, 0), "dark", 0.006); m.box((W - 0.12, 0.13, 0.02), (0, H - 0.14, D / 2 - 0.02), "wood", 0.008); m.ball(0.015, (0, H - 0.14, D / 2 - 0.002), "iron", None, 8, 5)
    for sx in (-1, 1):
        for sz in (-1, 1): m.box((0.04, H - 0.03, 0.04), (sx * (W / 2 - 0.035), (H - 0.03) / 2, sz * (D / 2 - 0.035)), "dark", 0.006)
    candle(m, 0.1, H, -0.04, 0.1); m.box((0.2, 0.045, 0.15), (-0.09, H + 0.022, 0.03), "paint", 0.005, BLUE, (0, 0.3, 0))
    return m

def washstand(v=0):
    m = M(142); W, H, D = 0.7, 0.85, 0.45
    m.planks((W, 0.03, D), (0, H - 0.015, 0), "wood", 2, "z", 0.005, 0.006, 0.001); m.box((W - 0.06, 0.03, D - 0.06), (0, 0.2, 0), "wood", 0.006); m.box((W, 0.2, 0.025), (0, H + 0.08, -D / 2 + 0.013), "dark", 0.02)
    for sx in (-1, 1):
        for sz in (-1, 1): m.box((0.045, H - 0.03, 0.045), (sx * (W / 2 - 0.035), (H - 0.03) / 2, sz * (D / 2 - 0.035)), "dark", 0.008)
    m.lathe([(0.08, 0), (0.16, 0.04), (0.19, 0.1), (0.2, 0.105), (0.17, 0.09), (0.0, 0.03)], (-0.06, H, 0.02), "paint", 18, WHITE, cap=False); m.lathe([(0, 0.07), (0.16, 0.07)], (-0.06, H, 0.02), "paint", 18, (0.25, 0.34, 0.38), cap=False); jug(m, 0.24, H, 0.02, 1.0, WHITE)
    m.sheet(lambda u, t: Vector((W / 2 + 0.012 + 0.006 * math.sin(u * 9), 0.7 - t * 0.36, -0.1 + u * 0.2)), 6, 6, "cloth", (0.96, 0.94, 0.9), both=True); jug(m, 0.0, 0.215, 0, 1.1, CLAY)
    return m


def forge(v=0):
    m = M(150); W, H = 0.95, 0.9
    stones(m, -W / 2, W / 2, 0, H - 0.08, -W / 2, W / 2 - 0.02, 4, 17); m.box((W + 0.04, 0.08, W + 0.02), (0, H - 0.04, 0), "stone", 0.016, (0.7,) * 3)
    m.lathe([(0.34, 0), (0.34, 0.06), (0.28, 0.06), (0.26, 0.01), (0, 0.005)], (0, H, 0), "stone", 14, (0.55,) * 3, cap=False)
    for i in range(40): a = i * 2.4; q = 0.039 * math.sqrt(i); m.ball(m.r.uniform(0.03, 0.05), (math.cos(a) * q, H + 0.03 + 0.05 * (1 - q / 0.25), math.sin(a) * q), "ember" if i % 3 else "soot", (1, 1, 1), 6, 4)
    for sx in (-1, 1): m.box((0.05, 0.75, 0.05), (sx * (W / 2 - 0.05), H + 0.37, -W / 2 + 0.05), "iron", 0.006)
    m.box((W, 0.5, 0.4), (0, H + 0.95, -W / 2 + 0.22), "iron", 0.012, (0.8,) * 3, (0, 0, 0), 1.35); m.rod((0.1, H + 0.06, 0.1), (0.42, H + 0.12, 0.42), 0.01, "iron", 6)
    return m

def anvil(v=0):
    m = M(152)
    m.lathe([(0.2, 0), (0.17, 0.05), (0.165, 0.42), (0.17, 0.46)], (0, 0, 0), "wood", 12); m.lathe([(0.175, 0.32), (0.175, 0.36)], (0, 0, 0), "iron", 12)
    m.box((0.3, 0.06, 0.2), (0, 0.49, 0), "iron", 0.014, (1, 1, 1)); m.box((0.17, 0.12, 0.12), (0, 0.57, 0), "iron", 0.02, (1, 1, 1)); m.box((0.36, 0.09, 0.15), (0.02, 0.67, 0), "iron", 0.01, (1, 1, 1))
    m.lathe([(0.055, 0), (0.045, 0.1), (0.0, 0.24)], (-0.15, 0.675, 0), "iron", 10, (1, 1, 1), (0, 0, math.pi / 2)); m.rod((0.0, 0.725, 0.03), (0.24, 0.73, 0.1), 0.012, "wood", 6); m.box((0.05, 0.05, 0.1), (0.0, 0.74, 0.03), "iron", 0.008, None, (0, -0.3, 0))
    return m

def hay(v=0):
    m = M(154); W, H, D = 0.9, 1.0, 0.7
    for y, ry, w in ((0.25, 0.0, 0.88), (0.74, 0.14, 0.8)):
        m.at((0, y, 0), (0, ry, 0)); m.pad((w, 0.5, D - 0.05), (0, 0, 0), "straw", (1, 0.92, 0.7), (9, 7), 0.16, 0.03, y)
        for x in (-0.2, 0.2): m.box((0.012, 0.5, D - 0.03), (x * w, 0, 0), "leather", 0)
        for i in range(34): a = m.r.uniform(-0.45, 0.45) * w; b = m.r.uniform(-0.24, 0.24); z = m.r.choice((-1, 1)) * (D / 2 - 0.05); m.rod((a, b, z), (a + m.r.uniform(-0.08, 0.08), b + m.r.uniform(-0.05, 0.05), z * 1.14), 0.004, "straw", 3)
    m.at(); return m

def dummy(v=0):   # a straw training dummy on a post, much hit
    m = M(160)
    for ry in (0.0, math.pi / 2): m.box((0.86, 0.09, 0.11), (0, 0.045, 0), "dark", 0.012, None, (0, ry, 0))
    m.rod((0, 0.04, 0), (0, 1.5, 0), 0.05, "wood", 9); m.rod((-0.52, 1.13, 0.01), (0.52, 1.13, 0.01), 0.036, "wood", 8)
    for a in range(4): t = a * math.pi / 2; m.rod((math.cos(t) * 0.3, 0.07, math.sin(t) * 0.3), (math.cos(t) * 0.05, 0.42, math.sin(t) * 0.05), 0.026, "dark", 6)
    m.lathe([(0.05, 0.56), (0.15, 0.6), (0.185, 0.76), (0.17, 0.9), (0.215, 1.08), (0.2, 1.2), (0.08, 1.26)], (0, 0, 0), "straw", 16, (1.0, 0.9, 0.72), squash=0.8)
    m.lathe([(0.07, 1.27), (0.115, 1.33), (0.125, 1.43), (0.09, 1.54), (0.0, 1.57)], (0, 0, 0), "straw", 14, (0.92, 0.8, 0.62), squash=0.95)
    for y, r in ((0.66, 0.172), (0.92, 0.18), (1.255, 0.085)): m.lathe([(r, y - 0.014), (r + 0.012, y), (r, y + 0.014)], (0, 0, 0), "leather", 16, (0.9, 0.8, 0.6), squash=0.84)
    for sx in (-1, 1):   # straw stuffed sleeves, tied at the cuff
        m.lathe([(0.055, 0.0), (0.075, 0.1), (0.07, 0.24), (0.045, 0.28)], (sx * 0.17, 1.13, 0.01), "straw", 10, (0.9, 0.8, 0.62), (0, 0, -sx * math.pi / 2))
        for i in range(12): m.rod((sx * 0.45, 1.13 + m.r.uniform(-0.03, 0.03), m.r.uniform(-0.03, 0.03)), (sx * 0.56, 1.13 + m.r.uniform(-0.09, 0.07), m.r.uniform(-0.08, 0.08)), 0.005, "straw", 3)
    for i in range(26): a = m.r.uniform(0, 6.28); m.rod((math.cos(a) * 0.09, 0.6, math.sin(a) * 0.08), (math.cos(a) * 0.17, m.r.uniform(0.42, 0.5), math.sin(a) * 0.15), 0.006, "straw", 3)
    for r, c, d in ((0.12, WHITE, 0.0), (0.08, RED, 0.006), (0.035, WHITE, 0.012)): m.lathe([(r, 0), (r * 0.98, 0.012), (0, 0.016)], (0, 0.98, 0.142 + d), "paint", 16, c, (math.pi / 2, 0, 0))
    for y, x, t in ((1.1, -0.05, 0.5), (0.86, 0.06, -0.6), (0.78, -0.04, 0.3)): m.box((0.17, 0.012, 0.01), (x, y, 0.16), "leather", 0, (0.35, 0.28, 0.2), (0, 0, t))   # where blades have been
    shield(m, (-0.42, 1.0, 0.075), 0.2, BLUE)
    return m

def butt(v=0):   # an archery butt: a coil of straw on a frame, arrows in it
    m = M(162); cy = 0.98; lean = -0.12
    for sx in (-1, 1): m.rod((sx * 0.42, 0, 0.12), (sx * 0.12, 1.62, -0.12), 0.032, "wood", 8)
    m.rod((0, 0, -0.62), (0, 1.55, -0.13), 0.03, "wood", 8); m.rod((-0.36, 0.36, 0.09), (0.36, 0.36, 0.09), 0.028, "dark", 8)
    m.at((0, cy, 0.04), (lean, 0, 0))
    m.lathe([(0.52, -0.09), (0.56, -0.03), (0.56, 0.05), (0.5, 0.09), (0, 0.095)], (0, 0, 0), "straw", 26, (1, 0.9, 0.7), (math.pi / 2, 0, 0))
    for r in (0.5, 0.42, 0.34, 0.26, 0.18, 0.1): m.lathe([(r + 0.034, 0.088), (r, 0.106), (r - 0.034, 0.088)], (0, 0, 0), "straw", 24, (0.95 - 0.1 * (int(r * 100) % 3), 0.85, 0.62), (math.pi / 2, 0, 0), cap=False)
    for r, c, d in ((0.4, WHITE, 0.0), (0.3, BLUE, 0.004), (0.2, RED, 0.008), (0.09, GOLDC, 0.012)): m.lathe([(r, 0.1 + d), (r * 0.98, 0.108 + d), (0, 0.109 + d)], (0, 0, 0), "paint", 24, c, (math.pi / 2, 0, 0))
    for x, y, a, b in ((0.05, 0.06, 0.05, 0.1), (-0.17, -0.1, -0.08, 0.04), (0.22, -0.2, 0.1, -0.05)):
        t = Vector((x + a * 0.6, y + b * 0.6, 0.72)); q = Vector((x, y, 0.08)); m.rod(q, t, 0.007, "wood", 5)
        for k in range(3): e = k * 2.09; o = Vector((math.cos(e), math.sin(e), 0)) * 0.03; m.add([t, t + o, t + o - Vector((0, 0, 0.1)), t - Vector((0, 0, 0.14))], [(0, 1, 2, 3), (3, 2, 1, 0)], "paint", WHITE)
    m.at(); return m

def leaves(m, x, y, z, h, n, col, r=0.16):
    for i in range(n):
        a = i * 2.4 + m.r.uniform(-0.3, 0.3); l = h * m.r.uniform(0.7, 1.0); w = l * 0.16; d = Vector((math.cos(a), 0, math.sin(a))); s = Vector((-d.z, 0, d.x))
        P = [Vector((x, y, z)), Vector((x, y, z)) + d * r * 0.5 + s * w + Vector((0, l * 0.7, 0)), Vector((x, y, z)) + d * r * 1.3 + Vector((0, l * 0.85, 0)), Vector((x, y, z)) + d * r * 0.5 - s * w + Vector((0, l * 0.7, 0))]
        c = tuple(q * m.r.uniform(0.7, 1.2) for q in col); m.add(P, [(0, 1, 2, 3), (3, 2, 1, 0)], "paint", c)

def planter(v=0):
    m = M(156); W, H, D = 1.6, 0.25, 1.0
    for sz in (-1, 1): m.planks((W, H, 0.04), (0, H / 2, sz * (D / 2 - 0.02)), "wood", 2, "y", 0.006, 0.006, 0.002)
    for sx in (-1, 1): m.planks((0.04, H, D - 0.08), (sx * (W / 2 - 0.02), H / 2, 0), "wood", 2, "y", 0.006, 0.006, 0.002)
    m.pad((W - 0.06, 0.12, D - 0.06), (0, 0.17, 0), "paint", (0.07, 0.04, 0.02), (12, 8), 0.2, 0.03, 3)
    for i in range(5):
        for j in range(3): leaves(m, -0.6 + i * 0.3, 0.2, -0.28 + j * 0.28, 0.24 + 0.08 * ((i + j) % 3), 6, [(0.1, 0.26, 0.06), (0.16, 0.3, 0.08), (0.08, 0.22, 0.1)][j], 0.08)
    for i in range(6): m.ball(0.03, (-0.6 + (i % 5) * 0.3 + 0.05, 0.3, -0.24 + (i % 3) * 0.28), "paint", RED if i % 2 else GOLDC, 7, 5)
    return m

def plant(v=0):
    m = M(158); m.lathe([(0.11, 0), (0.17, 0.26), (0.19, 0.27), (0.19, 0.32), (0.16, 0.32), (0.15, 0.27), (0, 0.27)], (0, 0, 0), "paint", 14, CLAY, cap=False); m.lathe([(0, 0.29), (0.155, 0.285)], (0, 0, 0), "paint", 12, (0.06, 0.04, 0.02), cap=False)
    m.rod((0, 0.28, 0), (0.02, 0.6, 0.01), 0.014, "wood", 6); leaves(m, 0, 0.3, 0, 0.42, 13, (0.08, 0.24, 0.06), 0.2); leaves(m, 0.02, 0.52, 0.01, 0.4, 11, (0.12, 0.3, 0.08), 0.17)
    return m


# ------------------------------------------------------------------ goods on a shelf's four boards, and things on a table top
def goods(kind, seed):
    m = M(seed); r = m.r; Y = SHELF_Y; X = lambda i, n, w=0.98: -w / 2 + w * (i + 0.5) / n
    P = [RED, BLUE, GREEN, PURPLE, TEAL, GOLDC, ORANGE]
    if kind == "general":
        sack(m, -0.36, Y[0], 0, 0.27, 0.36, 0.27, (0.5, 0.35, 0.15), 1); sack(m, -0.06, Y[0], 0, 0.27, 0.42, 0.27, None, 2); crate(m, 0.32, Y[0], 0, 0.4, 0.26, 0.27, 0, (0.45, 0.5, 0.14))
        for i in range(6): jar(m, X(i, 6), Y[1], 0, [CLAY, CREAM, (0.2, 0.25, 0.3)][i % 3], r.uniform(0.95, 1.2))
        for i in range(3): bolt(m, (-0.38, Y[2] + 0.06 + (0.1 if i == 2 else 0), [-0.06, 0.07, 0.0][i]), 0.34, 0.06, [(0.6, 0.2, 0.15), (0.25, 0.35, 0.6), (0.75, 0.65, 0.35)][i])
        for i in range(4): bottle(m, 0.0 + i * 0.09, Y[2], 0, [GLASS, BROWN][i % 2], 1.3, 2)
        m.lathe([(0.05, 0), (0.07, 0.04), (0.07, 0.16), (0.075, 0.17)], (0.44, Y[2], 0), "iron", 12);
        for i in range(3): candle(m, -0.4 + i * 0.07, Y[3], 0.02, 0.13, False, False)
        m.box((0.3, 0.12, 0.22), (0.0, Y[3] + 0.06, 0), "leather", 0.02); jug(m, 0.35, Y[3], 0, 0.7)
    elif kind == "food":
        crate(m, -0.32, Y[0], 0, 0.42, 0.26, 0.27, 0, (0.6, 0.12, 0.05)); sack(m, 0.05, Y[0], 0, 0.27, 0.4, 0.27, (0.6, 0.45, 0.2), 4); crate(m, 0.38, Y[0], 0, 0.3, 0.24, 0.27, 0, (0.55, 0.3, 0.08))
        for i in range(3): bread(m, -0.4 + i * 0.22, Y[1], 0, 1.0, r.uniform(-0.4, 0.4))
        cheese(m, 0.22, Y[1], 0, 0.11, 0.08); cheese(m, 0.22, Y[1] + 0.08, 0, 0.1, 0.07); cheese(m, 0.44, Y[1], 0, 0.09, 0.1)
        for i in range(5): mug(m, X(i, 9), Y[2], 0.02)
        for i in range(4): bottle(m, 0.12 + i * 0.1, Y[2], 0, [GLASS, BROWN, (0.3, 0.05, 0.06)][i % 3], 1.5, 2)
        for i in range(4): jug(m, X(i, 4), Y[3], 0, 0.72, [CLAY, (0.3, 0.32, 0.36)][i % 2])
    elif kind == "home":
        jug(m, -0.38, Y[0], 0, 1.4); m.lathe([(0.1, 0), (0.14, 0.05), (0.14, 0.15), (0.12, 0.17)], (0.0, Y[0], 0), "iron", 14); sack(m, 0.36, Y[0], 0, 0.27, 0.36, 0.27, None, 7)
        for i in range(4): plate(m, -0.38 + (i % 2) * 0.0, Y[1] + 0.012 * i, 0, 0.11)
        for i in range(3): bowl(m, -0.1, Y[1] + 0.03 * i, 0, 0.08)
        for i in range(4): mug(m, 0.12 + i * 0.11, Y[1], 0.02)
        for i in range(5): jar(m, X(i, 5), Y[2], 0, [CLAY, CREAM, (0.18, 0.24, 0.3), (0.3, 0.3, 0.16)][i % 4], r.uniform(0.85, 1.15))
        candle(m, -0.4, Y[3], 0, 0.1, False); m.box((0.26, 0.13, 0.2), (0.0, Y[3] + 0.065, 0), "wood", 0.012); jug(m, 0.36, Y[3], 0, 0.7, (0.2, 0.25, 0.3))
    elif kind == "potion":
        for j in range(4):
            n = [5, 8, 8, 7][j]
            for i in range(n):
                k = [1.9, 1.35, 1.3, 0.95][j] * r.uniform(0.85, 1.1)
                if j == 0 and i % 2: jar(m, X(i, n), Y[j], 0, CLAY, 1.7)
                else: bottle(m, X(i, n), Y[j], r.uniform(-0.03, 0.03), [(0.5, 0.05, 0.05), (0.08, 0.35, 0.12), (0.07, 0.16, 0.5), (0.4, 0.1, 0.45), (0.55, 0.4, 0.05), (0.1, 0.4, 0.42)][r.randrange(6)], k, r.randrange(3))
    elif kind == "herbs":
        for i in range(4): sack(m, X(i, 4), Y[0], 0, 0.22, 0.28, 0.25, [(0.16, 0.3, 0.1), (0.45, 0.35, 0.1), (0.35, 0.12, 0.25), (0.25, 0.35, 0.2)][i], 10 + i)
        for j in (1, 2):
            for i in range(6): jar(m, X(i, 6), Y[j], 0, [CREAM, CLAY, (0.2, 0.3, 0.22)][(i + j) % 3], r.uniform(0.9, 1.15))
        for i in range(7):   # bunches hung to dry from the top board
            x = X(i, 7); m.rod((x, Y[3] - 0.03, 0.05), (x, Y[3] - 0.1, 0.05), 0.004, "straw", 4)
            for q in range(6): m.rod((x, Y[3] - 0.09, 0.05), (x + r.uniform(-0.05, 0.05), Y[3] - 0.24, 0.05 + r.uniform(-0.05, 0.05)), 0.005, "paint", 3, [(0.16, 0.3, 0.1), (0.35, 0.3, 0.12), (0.3, 0.14, 0.3)][i % 3], 0.013)
        for i in range(4): m.ball(0.06, (X(i, 4), Y[3] + 0.055, 0), "paint", [(0.4, 0.28, 0.1), (0.2, 0.32, 0.1)][i % 2], 8, 5)
    elif kind == "trinket":
        for i, c in enumerate((RED, BLUE, GREEN)): x = X(i, 3); m.box((0.28, 0.17, 0.22), (x, Y[0] + 0.085, 0), "paint", 0.014, c); m.box((0.29, 0.03, 0.23), (x, Y[0] + 0.13, 0), "gold", 0.004); m.box((0.05, 0.06, 0.02), (x, Y[0] + 0.12, 0.115), "gold", 0.004)
        for i in range(5):   # necklaces on busts
            x = X(i, 5); m.lathe([(0.05, 0), (0.035, 0.05), (0.075, 0.14), (0.03, 0.2), (0.032, 0.26)], (x, Y[1], 0), "paint", 10, BLACK, squash=0.6); m.lathe([(0.062, 0.11), (0.068, 0.12), (0.045, 0.185), (0.038, 0.18)], (x, Y[1], 0.004), "gold", 10, squash=0.66); gem(m, x, Y[1] + 0.09, 0.055, 0.016, P[i], 0)
        for i in range(8): x = X(i, 8); m.lathe([(0.018, 0), (0.008, 0.01), (0.008, 0.07), (0.022, 0.075)], (x, Y[2], 0.03), "gold", 8); gem(m, x, Y[2] + 0.075, 0.03, 0.022, P[i % 7], 0.2)
        for i in range(3): m.lathe([(0.07, 0), (0.09, 0.012), (0.085, 0.05), (0.07, 0.05), (0.0, 0.02)], (X(i, 3), Y[2], -0.08), "gold", 14, cap=False)
        for i in range(4): m.lathe([(0.05, 0), (0.05, 0.01), (0.012, 0.02), (0.014, 0.07), (0.05, 0.11), (0.055, 0.17), (0.045, 0.17), (0, 0.12)], (X(i, 4), Y[3], 0), "gold", 12, cap=False)
    elif kind == "gem":
        for i in range(3):
            x = X(i, 3); m.box((0.3, 0.12, 0.24), (x, Y[0] + 0.06, 0), "stone", 0.02, (0.7,) * 3)
            for q in range(5): a = q * 1.3; m.lathe([(0.035, 0), (0.036, 0.1 + 0.05 * (q % 3)), (0, 0.17 + 0.06 * (q % 3))], (x + math.cos(a) * 0.07, Y[0] + 0.1, math.sin(a) * 0.05), "paint", 6, [PURPLE, BLUE, TEAL][i], (math.sin(a) * 0.3, 0, -math.cos(a) * 0.3))
        for j in (1, 2):
            for i in range(5):
                x = X(i, 5); m.box((0.16, 0.05, 0.2), (x, Y[j] + 0.025, 0), "dark", 0.006); m.box((0.13, 0.01, 0.17), (x, Y[j] + 0.053, 0), "wool", 0)
                for q in range(6): gem(m, x - 0.04 + (q % 3) * 0.04, Y[j] + 0.056, -0.04 + (q // 3) * 0.08, 0.017, P[(i + j * 2) % 7], r.uniform(-0.3, 0.3))
        for i in range(3): m.ball(0.075, (X(i, 3), Y[3] + 0.095, 0), "paint", [(0.35, 0.45, 0.6), (0.5, 0.2, 0.5), (0.2, 0.5, 0.45)][i], 14, 9); m.lathe([(0.06, 0), (0.05, 0.02), (0.055, 0.045)], (X(i, 3), Y[3], 0), "gold", 12)
    elif kind in ("arms", "armour"):
        for i in range(3): m.box((0.3, 0.2, 0.24), (X(i, 3), Y[0] + 0.1, 0), "dark", 0.012); m.box((0.31, 0.03, 0.25), (X(i, 3), Y[0] + 0.1, 0), "iron", 0.003)
        for i in range(4): helmet(m, X(i, 4), Y[1], 0, 0.95, [RED, None, BLUE, None][i])
        if kind == "arms":
            for i in range(5): x = X(i, 5); m.box((0.05, 0.3, 0.012), (x, Y[2] + 0.18, -0.02), "iron", 0.004, (1, 1, 1), (-0.16, 0, 0)); m.box((0.13, 0.02, 0.022), (x, Y[2] + 0.34, -0.045), "gold", 0.004); m.rod((x, Y[2] + 0.34, -0.045), (x, Y[2] + 0.43, -0.06), 0.012, "leather", 6)
        else:
            for i in range(3): shield(m, (X(i, 3), Y[2] + 0.17, -0.06), 0.16, [RED, BLUE, GREEN][i], (-0.18, 0, 0))
        for i in range(4):
            x = X(i, 4)
            for sx in (-1, 1): m.lathe([(0.035, 0), (0.045, 0.1), (0.03, 0.12), (0.034, 0.16)], (x + sx * 0.05, Y[3], 0), "leather" if i % 2 else "iron", 8)
    elif kind == "arcane":
        for i in range(3): m.box((0.28, 0.16, 0.22), (X(i, 3), Y[0] + 0.08, 0), "dark", 0.014); m.box((0.05, 0.06, 0.012), (X(i, 3), Y[0] + 0.1, 0.112), "gold", 0.004)
        books(m, -0.52, 0.1, Y[1], -0.02, 11); m.ball(0.08, (0.32, Y[1] + 0.1, 0), "paint", (0.35, 0.2, 0.6), 14, 9); m.lathe([(0.065, 0), (0.05, 0.02), (0.058, 0.045)], (0.32, Y[1], 0), "gold", 12)
        for i in range(9): scroll(m, (-0.48 + (i % 5) * 0.055 + (0.027 if i > 4 else 0), Y[2] + 0.024 + (0.042 if i > 4 else 0), -0.13), (-0.48 + (i % 5) * 0.055 + (0.027 if i > 4 else 0), Y[2] + 0.024 + (0.042 if i > 4 else 0), 0.13))
        for i in range(4): bottle(m, 0.0 + i * 0.12, Y[2], 0, [(0.4, 0.15, 0.6), (0.1, 0.4, 0.5)][i % 2], 1.2, 1)
        for i in range(5): candle(m, X(i, 5), Y[3], 0, 0.06 + 0.03 * (i % 3), i % 2 == 0, i % 2 == 0)
    elif kind == "wands":
        for j in range(3):
            for i in range(7):
                for q in range(1 + (i * 3 + j) % 4): m.box((0.12, 0.05, 0.26), (X(i, 7), Y[j] + 0.026 + q * 0.054, r.uniform(-0.01, 0.01)), "paint", 0.006, [(0.25, 0.07, 0.1), (0.1, 0.12, 0.28), (0.12, 0.2, 0.12), (0.3, 0.2, 0.08)][(i + j + q) % 4]); m.box((0.05, 0.025, 0.004), (X(i, 7), Y[j] + 0.026 + q * 0.054, 0.142), "gold", 0)
        for i in range(5): x = X(i, 5); m.box((0.16, 0.02, 0.1), (x, Y[3] + 0.01, 0), "dark", 0.004); m.rod((x - 0.03, Y[3] + 0.02, 0.0), (x + 0.04, Y[3] + 0.17, 0), 0.007, "wood", 6, None, 0.004); m.ball(0.014, (x + 0.04, Y[3] + 0.175, 0), "paint", P[i], 8, 5)
    elif kind == "books":
        for j in range(3): books(m, -0.53, 0.53 if j != 2 else 0.1, Y[j], -0.02, 40 + j)
        for i in range(4): scroll(m, (0.18 + i * 0.07, Y[2] + 0.024, -0.13), (0.18 + i * 0.07, Y[2] + 0.024, 0.13));
        m.box((0.3, 0.05, 0.22), (-0.3, Y[3] + 0.025, 0), "paint", 0.006, RED, (0, 0.2, 0)); m.box((0.26, 0.05, 0.2), (-0.3, Y[3] + 0.075, 0), "paint", 0.006, GREEN, (0, -0.15, 0)); candle(m, 0.1, Y[3], 0, 0.09, False); m.lathe([(0.04, 0), (0.05, 0.02), (0.045, 0.06), (0.025, 0.07)], (0.35, Y[3], 0), "paint", 10, BLACK)
    elif kind == "maps":
        for j in range(3):
            n = 11
            for q in range([3, 2, 2][j]):
                for i in range(n - q): x = X(i, n - q, 1.0 - q * 0.09); scroll(m, (x, Y[j] + 0.04 + q * 0.075, -0.14), (x, Y[j] + 0.04 + q * 0.075, 0.14), 0.036)
        m.lathe([(0.06, 0), (0.05, 0.02), (0.012, 0.03), (0.012, 0.06)], (-0.3, Y[3], 0), "gold", 10); m.ball(0.085, (-0.3, Y[3] + 0.14, 0), "paint", (0.12, 0.24, 0.3), 14, 9); m.box((0.3, 0.05, 0.22), (0.1, Y[3] + 0.025, 0), "leather", 0.006)
    elif kind == "cloth":
        for j in range(4):
            for i in range(5 if j < 3 else 4):
                c = [(0.75, 0.18, 0.14), (0.2, 0.3, 0.62), (0.25, 0.48, 0.25), (0.85, 0.68, 0.25), (0.5, 0.25, 0.55), (0.9, 0.85, 0.75)][(i * 2 + j) % 6]
                for q in range(2 if j in (0, 1) else 1): bolt(m, (X(i, 5 if j < 3 else 4), Y[j] + 0.065 + q * 0.125, 0), 0.27, 0.064, tuple(z * r.uniform(0.85, 1) for z in c), "z")
    elif kind == "coin":
        for i in range(3): x = X(i, 3); m.box((0.3, 0.2, 0.24), (x, Y[0] + 0.1, 0), "iron", 0.012); m.lathe([(0.03, 0), (0.03, 0.012)], (x, Y[0] + 0.1, 0.12), "gold", 10, None, (math.pi / 2, 0, 0))
        for i in range(4): sack(m, X(i, 4), Y[1], 0, 0.2, 0.26, 0.22, None, 60 + i)
        books(m, -0.52, 0.0, Y[2], -0.02, 71); coins(m, 0.2, Y[2], 0, 9, 3); coins(m, 0.42, Y[2], 0.02, 6, 4)
        for i in range(3): m.box((0.24, 0.1, 0.2), (X(i, 3), Y[3] + 0.05, 0), "dark", 0.01); m.box((0.04, 0.04, 0.01), (X(i, 3), Y[3] + 0.06, 0.102), "gold", 0.003)
    elif kind == "tack":
        for i in range(3): sack(m, X(i, 3), Y[0], 0, 0.28, 0.4, 0.27, (0.55, 0.42, 0.18) if i % 2 else None, 80 + i)
        for i in range(3): x = X(i, 3); m.pad((0.3, 0.16, 0.27), (x, Y[1] + 0.1, 0), "leather", None, (8, 8), 0.4, 0.01, i); m.box((0.1, 0.07, 0.05), (x, Y[1] + 0.2, 0.08), "leather", 0.02)
        for i in range(5): x = X(i, 5); m.lathe([(0.07, -0.01), (0.08, 0), (0.07, 0.01), (0.055, 0)], (x, Y[2] + 0.1, 0), "iron", 12, None, (math.pi / 2, 0, 0), cap=False)
        for i in range(4): m.lathe([(0.075, 0), (0.09, 0.1), (0.08, 0.1), (0.065, 0.02)], (X(i, 4), Y[3], 0), "wood", 12, cap=False)
    return m

def top(kind, seed):
    """things on a table or counter: y = 0 is its top; about 1.0 x 0.5"""
    m = M(seed)
    if kind == "meal": jug(m, 0.08, 0, -0.03); mug(m, -0.3, 0, 0.14); mug(m, 0.33, 0, -0.16); plate(m, -0.32, 0, -0.1); bread(m, -0.32, 0.01, -0.1, 0.85, 0.5); bowl(m, 0.3, 0, 0.13, 0.075, "wood", None, (0.35, 0.16, 0.05))
    elif kind == "candle": candle(m, 0.0, 0, 0.0, 0.14); bowl(m, -0.28, 0, 0.08, 0.09, "wood"); [m.ball(0.036, (-0.28 + 0.035 * math.cos(q * 2.1), 0.055, 0.08 + 0.035 * math.sin(q * 2.1)), "paint", (0.55, 0.1, 0.05), 8, 5) for q in range(3)]; m.box((0.2, 0.05, 0.15), (0.3, 0.025, -0.05), "paint", 0.005, RED, (0, 0.4, 0)); mug(m, 0.3, 0, 0.16)
    elif kind == "feast":
        for i in range(5): z = -1.2 + i * 0.6; plate(m, 0.26, 0, z); plate(m, -0.26, 0, z + 0.1); mug(m, 0.3, 0, z + 0.18); mug(m, -0.3, 0, z + 0.27)
        for z in (-0.9, 0.05, 1.0): candle(m, 0.02, 0, z, 0.16)
        bread(m, 0.0, 0, -0.45, 1.3, 1.2); bread(m, -0.02, 0, 0.5, 1.2, 1.7); jug(m, 0.02, 0, -0.2, 1.2); jug(m, 0.05, 0, 0.75, 1.1, (0.2, 0.22, 0.28)); cheese(m, -0.02, 0, 0.27, 0.11, 0.08)
    elif kind == "map":
        m.sheet(lambda u, t: Vector(((u - 0.5) * 1.05, 0.005 + 0.012 * max(0, abs(u - 0.5) * 2 - 0.85) * 6, (t - 0.5) * 0.66)), 20, 12, "paint", None, lambda u, t: (0.2, 0.28, 0.34) if noise.noise(Vector((u * 3.3, t * 2.4, 4.2))) < -0.12 else ((0.34, 0.4, 0.2) if noise.noise(Vector((u * 5, t * 4, 1))) > 0.12 else CREAM), both=False)
        scroll(m, (0.62, 0.03, -0.3), (0.6, 0.03, 0.12), 0.028); candle(m, -0.62, 0, -0.32, 0.1); m.box((0.05, 0.05, 0.05), (0.2, 0.03, 0.1), "paint", 0.012, RED); m.box((0.05, 0.05, 0.05), (-0.15, 0.03, -0.08), "paint", 0.012, BLUE); m.lathe([(0.035, 0), (0.035, 0.014)], (-0.4, 0.01, 0.2), "gold", 12)
    elif kind == "general":   # scales and a till
        m.lathe([(0.07, 0), (0.07, 0.015), (0.014, 0.03), (0.012, 0.3), (0.02, 0.32), (0, 0.33)], (0.05, 0, 0), "gold", 10); m.box((0.36, 0.014, 0.014), (0.05, 0.29, 0), "gold", 0.003)
        for sx, dy in ((-1, 0.02), (1, 0.0)): x = 0.05 + sx * 0.17; [m.rod((x, 0.29, 0), (x + 0.05 * math.cos(q * 2.1), 0.11 + dy, 0.05 * math.sin(q * 2.1)), 0.002, "iron", 3) for q in range(3)]; m.lathe([(0.02, 0.095 + dy), (0.065, 0.115 + dy), (0.06, 0.115 + dy), (0, 0.1 + dy)], (x, 0, 0), "gold", 12, cap=False)
        m.box((0.24, 0.12, 0.18), (-0.42, 0.06, 0), "dark", 0.012); m.box((0.05, 0.04, 0.01), (-0.42, 0.07, 0.093), "iron", 0.003); jar(m, 0.42, 0, -0.05, CLAY, 1.1); coins(m, 0.3, 0, 0.14, 4, 2)
    elif kind == "potion":
        for i, c in enumerate([(0.5, 0.05, 0.05), (0.08, 0.35, 0.12), (0.07, 0.16, 0.5)]): bottle(m, -0.42 + i * 0.1, 0, -0.04, c, 1.1, i)
        m.lathe([(0.06, 0), (0.075, 0.03), (0.085, 0.09), (0.075, 0.09), (0.05, 0.03), (0, 0.025)], (0.05, 0, 0.06), "stone", 14, cap=False); m.rod((0.06, 0.04, 0.06), (0.13, 0.17, 0.03), 0.014, "stone", 8)
        m.ball(0.075, (0.36, 0.17, 0), "paint", (0.3, 0.5, 0.35), 12, 8); m.rod((0.36, 0.23, 0), (0.36, 0.3, 0), 0.016, "paint", 8, (0.3, 0.5, 0.35)); [m.rod((0.36 + 0.09 * math.cos(q * 2.1), 0, 0.09 * math.sin(q * 2.1)), (0.36 + 0.05 * math.cos(q * 2.1), 0.12, 0.05 * math.sin(q * 2.1)), 0.006, "iron", 5) for q in range(3)]; candle(m, 0.36, 0, 0, 0.04, True, False)
    elif kind == "trinket":
        m.box((0.42, 0.03, 0.28), (-0.25, 0.015, 0), "dark", 0.008); m.box((0.38, 0.01, 0.24), (-0.25, 0.033, 0), "wool", 0)
        for i in range(8): x = -0.39 + (i % 4) * 0.093; z = -0.05 + (i // 4) * 0.1; m.lathe([(0.02, 0), (0.024, 0.006), (0.02, 0.012), (0.016, 0.006)], (x, 0.038, z), "gold", 10, cap=False); gem(m, x, 0.044, z - 0.02, 0.009, [RED, BLUE, GREEN, PURPLE][i % 4])
        m.lathe([(0.055, 0), (0.05, 0.012), (0.01, 0.02), (0.01, 0.16)], (0.3, 0, -0.04), "gold", 10); m.at((0.3, 0.24, -0.04), (math.pi / 2 - 0.25, 0.3, 0)); m.lathe([(0.09, -0.006), (0.1, 0), (0.09, 0.006)], (0, 0, 0), "gold", 16); m.lathe([(0, -0.0075), (0.082, -0.0075), (0.082, 0.0075), (0, 0.0075)], (0, 0, 0), "paint", 16, (0.5, 0.58, 0.62), cap=False); m.at()
        m.box((0.13, 0.08, 0.09), (0.12, 0.04, 0.12), "paint", 0.01, RED)
    elif kind == "gem":
        m.pad((0.26, 0.05, 0.2), (-0.2, 0.025, 0.03), "wool", (1, 1, 1), (8, 7), 0.4); gem(m, -0.2, 0.045, 0.03, 0.045, (0.1, 0.35, 0.6), 0.1); m.lathe([(0.1, 0), (0.1, 0.02), (0.03, 0.03), (0.03, 0.09), (0.11, 0.095), (0.11, 0.125)], (0.28, 0, -0.03), "stone", 18); m.rod((0.28, 0.12, -0.03), (0.28, 0.16, -0.03), 0.015, "iron", 8)
        for i in range(5): gem(m, 0.02 + i * 0.035, 0, 0.17 - (i % 2) * 0.03, 0.016, [RED, GREEN, PURPLE, TEAL, GOLDC][i], 0.4)
    elif kind == "arms": m.at((-0.1, 0.012, 0.02), (math.pi / 2, 1.45, 0)); sword(m, (0, -0.5, 0), 1.05); m.at(); m.box((0.24, 0.05, 0.16), (0.42, 0.025, -0.1), "stone", 0.01, (0.75,) * 3); m.rod((0.3, 0.02, 0.14), (0.5, 0.02, 0.1), 0.012, "wood", 6); m.box((0.05, 0.05, 0.11), (0.31, 0.03, 0.14), "iron", 0.008)
    elif kind == "armour": helmet(m, -0.3, 0, 0, 1.0, BLUE); shield(m, (0.22, 0.015, 0.0), 0.19, RED, (-math.pi / 2, 0, 0)); m.box((0.07, 0.03, 0.2), (0.5, 0.015, 0), "leather", 0.01)
    elif kind == "arcane": m.box((0.34, 0.03, 0.24), (-0.1, 0.015, 0.04), "paint", 0.006, (0.3, 0.12, 0.3)); [m.box((0.16, 0.012, 0.22), (-0.1 + sx * 0.082, 0.038, 0.04), "paint", 0.004, CREAM, (0, 0, -sx * 0.06)) for sx in (-1, 1)]; m.ball(0.07, (0.3, 0.09, 0), "paint", (0.25, 0.3, 0.65), 14, 9); m.lathe([(0.055, 0), (0.045, 0.015), (0.05, 0.035)], (0.3, 0, 0), "gold", 12); candle(m, -0.42, 0, -0.08, 0.12)
    elif kind == "cards":
        for i in range(9): m.box((0.062, 0.003, 0.09), (-0.34 + i * 0.06 if i < 5 else 0.2 + (i - 5) * 0.012, 0.003 + (0.003 * (i - 5) if i >= 5 else 0), 0.08 if i < 5 else -0.04), "paint", 0, WHITE if i % 2 else (0.5, 0.1, 0.1), (0, (i - 2) * -0.12 if i < 5 else 0.2, 0))
        for i in range(3): m.box((0.03, 0.03, 0.03), (0.34 + i * 0.05, 0.015, 0.12 - i * 0.04), "paint", 0.004, WHITE, (0, i, 0))
        coins(m, 0.42, 0, -0.08, 7, 8); coins(m, -0.05, 0, -0.12, 4, 9); mug(m, -0.45, 0, -0.1)
    elif kind == "books": m.box((0.34, 0.03, 0.24), (-0.05, 0.015, 0.03), "leather", 0.006); [m.box((0.16, 0.014, 0.22), (-0.05 + sx * 0.082, 0.036, 0.03), "paint", 0.004, CREAM, (0, 0, -sx * 0.05)) for sx in (-1, 1)]; m.lathe([(0.035, 0), (0.04, 0.02), (0.035, 0.05), (0.018, 0.055)], (0.24, 0, -0.06), "paint", 10, BLACK); m.rod((0.24, 0.04, -0.06), (0.3, 0.25, -0.12), 0.003, "paint", 4, WHITE, 0.012); candle(m, -0.4, 0, -0.08, 0.1); m.box((0.2, 0.05, 0.15), (0.42, 0.025, 0.02), "paint", 0.005, GREEN, (0, -0.2, 0)); m.box((0.18, 0.04, 0.14), (0.42, 0.07, 0.02), "paint", 0.005, RED, (0, 0.2, 0))
    elif kind == "coin": coins(m, -0.3, 0, 0.05, 14, 5); coins(m, 0.0, 0, 0.08, 8, 6); m.box((0.3, 0.03, 0.22), (0.32, 0.015, 0), "leather", 0.006); sack(m, 0.0, 0, -0.12, 0.13, 0.17, 0.13, None, 6); candle(m, -0.5, 0, -0.1, 0.1)
    elif kind == "wands": [(m.box((0.09, 0.03, 0.3), (-0.32 + i * 0.16, 0.015, 0.02), "paint", 0.006, c), m.rod((-0.32 + i * 0.16, 0.036, -0.11), (-0.32 + i * 0.16, 0.036, 0.15), 0.007, "wood", 6, None, 0.004)) for i, c in enumerate([(0.25, 0.07, 0.1), (0.1, 0.12, 0.28), (0.12, 0.2, 0.12)])]; m.ball(0.05, (0.3, 0.065, 0), "paint", TEAL, 12, 8); m.lathe([(0.045, 0), (0.035, 0.012), (0.04, 0.028)], (0.3, 0, 0), "gold", 12)
    elif kind == "smith": m.rod((-0.4, 0.014, 0.1), (0.0, 0.014, 0.02), 0.013, "wood", 7); m.box((0.06, 0.06, 0.15), (-0.38, 0.03, 0.095), "iron", 0.008, None, (0, 0.2, 0)); [m.rod((0.08, 0.012, sx * 0.03), (0.42, 0.012, -sx * 0.045), 0.009, "iron", 6) for sx in (-1, 1)]; [m.lathe([(0.055, -0.006), (0.065, 0), (0.055, 0.006), (0.045, 0)], (0.16 + i * 0.1, 0.012 + i * 0.004, 0.15), "iron", 12, cap=False) for i in range(2)]
    elif kind == "herbs": m.lathe([(0.06, 0), (0.075, 0.03), (0.085, 0.09), (0.075, 0.09), (0.05, 0.03), (0, 0.025)], (-0.05, 0, 0.04), "stone", 14, cap=False); m.rod((-0.04, 0.04, 0.04), (0.04, 0.17, 0.0), 0.014, "stone", 8); jar(m, 0.28, 0, -0.08, CREAM); jar(m, 0.42, 0, -0.03, CLAY, 0.85); [m.rod((-0.42 + m.r.uniform(-0.04, 0.04), 0.012, 0.12), (-0.38 + m.r.uniform(-0.08, 0.08), 0.02, -0.1), 0.004, "paint", 3, (0.14, 0.32, 0.1), 0.014) for q in range(12)]; bottle(m, 0.18, 0, 0.12, (0.1, 0.35, 0.15), 0.9, 1)
    elif kind == "inn": mug(m, -0.45, 0, 0.1); mug(m, -0.34, 0, 0.02); mug(m, 0.15, 0, 0.14); jug(m, -0.15, 0, -0.05, 1.15); m.at((0.38, 0.13, -0.02), (0, 0, 0), 0.42); m.rod((0, 0, -0.4), (0, 0, 0.4), 0.27, "wood", 14); [m.lathe([(0.275, z - 0.025), (0.275, z + 0.025)], (0, 0, 0), "iron", 14, None, (math.pi / 2, 0, 0)) for z in (-0.3, 0, 0.3)]; m.rod((0, -0.16, 0.4), (0, -0.16, 0.52), 0.035, "gold", 8); m.at(); [m.box((0.3, 0.03, 0.03), (0.38, 0.012, z), "dark", 0.004) for z in (-0.1, 0.08)]
    elif kind == "food": bread(m, -0.35, 0, 0.05, 1.1, 0.4); bread(m, -0.12, 0, -0.05, 1.0, -0.3); cheese(m, 0.15, 0, 0.02, 0.1, 0.08); m.rod((0.32, 0.012, 0.12), (0.46, 0.012, 0.05), 0.01, "wood", 6); m.box((0.16, 0.003, 0.03), (0.25, 0.012, 0.16), "iron", 0, None, (0, 0.45, 0)); jug(m, 0.42, 0, -0.1, 0.9)
    return m


# ------------------------------------------------------------------ the Depths' elevator (extras.gd): a caged lift car in an iron headframe, 1 x 1 m, 2.25 m high
def elevator():
    m = M(200); H = 2.25; e = 0.47
    m.box((1.0, 0.08, 1.0), (0, 0.04, 0), "iron", 0.014, (0.8,) * 3); m.planks((0.84, 0.03, 0.8), (0, 0.095, -0.02), "wood", 5, "x", 0.006, 0.004, 0.001)
    for sx in (-1, 1):
        for sz in (-1, 1):
            m.box((0.07, H - 0.3, 0.07), (sx * (e - 0.02), 0.08 + (H - 0.3) / 2, sz * (e - 0.02)), "iron", 0.008, (1, 1, 1))
            for y in (0.13, 0.98, 1.9): m.box((0.11, 0.06, 0.11), (sx * (e - 0.02), y, sz * (e - 0.02)), "gold", 0.012)
    # the sides and back: riveted plate below, bars above, dark behind
    for k, (x, z, ry) in enumerate(((-e + 0.02, 0, math.pi / 2), (e - 0.02, 0, math.pi / 2), (0, -e + 0.02, 0))):
        m.at((x, 0, z), (0, ry, 0)); m.box((0.84, 0.82, 0.03), (0, 0.53, 0), "iron", 0.006, (0.75,) * 3); m.box((0.84, 0.05, 0.05), (0, 0.98, 0), "gold", 0.008); m.box((0.84, 0.05, 0.05), (0, 1.88, 0), "iron", 0.008)
        for i in range(7): m.rod((-0.36 + i * 0.12, 1.0, 0), (-0.36 + i * 0.12, 1.88, 0), 0.011, "iron", 6)
        for i in range(8):
            for y in (0.17, 0.89): m.ball(0.013, (-0.37 + i * 0.106, y, 0.018), "iron", (1, 1, 1), 6, 4); m.ball(0.013, (-0.37 + i * 0.106, y, -0.018), "iron", (1, 1, 1), 6, 4)
        for sg in (-1, 1): m.box((0.03, 0.62, 0.012), (0, 0.53, 0.02 if k != 1 else -0.02), "iron", 0.003, (1, 1, 1), (0, 0, sg * 0.85))
        m.at()
    m.box((0.78, 1.78, 0.02), (0, 1.0, -e + 0.055), "soot", 0)
    # folding lattice gate at the front, half its leaf each side
    zf = e - 0.02
    for sx in (-1, 1):
        for i in range(4): x = sx * (0.05 + i * 0.12); m.box((0.02, 1.68, 0.016), (x, 0.97, zf), "gold", 0.003)
        for j in range(5):
            for i in range(3):
                for sg in (-1, 1): m.box((0.012, 0.345, 0.006), (sx * (0.11 + i * 0.12), 0.29 + j * 0.34, zf + 0.012 * sg), "gold", 0, (0.8,) * 3, (0, 0, sg * 0.36))
    m.box((0.03, 0.2, 0.03), (0.085, 1.0, zf + 0.03), "iron", 0.008); m.box((0.86, 0.04, 0.05), (0, 1.83, zf), "iron", 0.006); m.box((0.86, 0.03, 0.05), (0, 0.115, zf), "iron", 0.006)
    # the head: a boarded frieze for the sign, the winding wheel and its chains on top
    m.box((1.0, 0.24, 0.07), (0, 1.99, e - 0.005), "dark", 0.012); m.box((1.02, 0.03, 0.09), (0, 2.115, e - 0.005), "gold", 0.008); m.box((1.02, 0.03, 0.09), (0, 1.865, e - 0.005), "gold", 0.008)
    m.box((1.0, 0.09, 1.0), (0, 2.03, 0), "iron", 0.014, (0.7,) * 3)
    for sx in (-1, 1): m.box((0.06, 0.24, 0.1), (sx * 0.2, 2.16, -0.05), "iron", 0.01); m.box((0.06, 0.05, 0.6), (sx * 0.2, 2.075, -0.05), "iron", 0.008)
    m.rod((-0.26, 2.16, -0.05), (0.26, 2.16, -0.05), 0.022, "gold", 8)
    m.at((0, 2.16, -0.05), (0, 0, math.pi / 2)); m.lathe([(0.1, -0.05), (0.115, -0.035), (0.09, 0), (0.115, 0.035), (0.1, 0.05)], (0, 0, 0), "iron", 18, (1, 1, 1)); m.at()
    # the call lever and floor dial by the gate, a lamp over it
    m.box((0.09, 0.2, 0.05), (e - 0.02, 1.2, e + 0.02), "gold", 0.01); m.rod((e - 0.02, 1.2, e + 0.04), (e - 0.02, 1.33, e + 0.1), 0.012, "iron", 7); m.ball(0.024, (e - 0.02, 1.34, e + 0.105), "paint", RED, 8, 6)
    m.lathe([(0.05, 0.0), (0.055, 0.02), (0.02, 0.05), (0.012, 0.09)], (0, 1.9, 0), "iron", 10); m.ball(0.05, (0, 1.875, 0), "glow", (1, 1, 1), 10, 7)
    return m


KIT = [("bed", bed(0)), ("bed2", bed(1)), ("bed3", bed(2)), ("pallet", pallet()), ("bedroll", bedroll()), ("table", table(0)), ("table2", table(1)), ("longtable", longtable()), ("maptable", maptable()),
       ("chair", chair(0)), ("chair2", chair(1)), ("stool", stool()), ("bench", bench()), ("hearth", hearth(0)), ("hearth2", hearth(1)), ("hearth3", hearth(2)), ("flue", flue()), ("chest", chest()), ("shelf", shelf()),
       ("cupboard", cupboard()), ("barrel", barrel()), ("counter", counter(0)), ("counter2", counter(1)), ("counter3", counter(2)), ("workbench", workbench()), ("throne", throne()), ("brazier", brazier()), ("banner", banner()),
       ("rug", rug(0)), ("rug2", rug(1)), ("rug3", rug(2)), ("rug_big", rug(0, 4.8, 3.6, 66, 50, 1.9)), ("carpet", carpet()), ("loom", loom()), ("rack", rack()), ("sacks", sacks()), ("quern", quern()), ("altar", altar()), ("tub", tub()), ("stones", cutstones()),
       ("screen", screen(0)), ("screen2", screen(1)), ("curtain", curtain()), ("wrack", wrack()), ("armstand", armstand()), ("crates", crates()), ("gemcase", gemcase()), ("cauldron", cauldron()), ("nightstand", nightstand()), ("washstand", washstand()), ("forge", forge()), ("anvil", anvil()), ("hay", hay()), ("planter", planter()), ("plant", plant())]
KIT += [("dummy", dummy()), ("butt", butt())]   # the castle's training yard
KIT += [("goods_" + k, goods(k, 300 + i)) for i, k in enumerate(["general", "food", "home", "potion", "herbs", "trinket", "gem", "arms", "armour", "arcane", "wands", "books", "maps", "cloth", "coin", "tack"])]
KIT += [("top_" + k, top(k, 400 + i)) for i, k in enumerate(["meal", "candle", "feast", "map", "general", "potion", "trinket", "gem", "arms", "armour", "arcane", "cards", "books", "coin", "wands", "smith", "herbs", "inn", "food"])]


def export(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs: o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_yup=True, use_selection=True, export_apply=True,
                              export_materials="EXPORT", export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_texcoords=False, export_animations=False)


def sheet(objs, name, cols, cell=2.2):
    """a contact sheet, seen from the front and above"""
    scn = bpy.context.scene; scn.render.engine = "BLENDER_EEVEE" if "BLENDER_EEVEE" in {i.identifier for i in scn.render.bl_rna.properties["engine"].enum_items} else "BLENDER_EEVEE_NEXT"
    if not scn.world: scn.world = bpy.data.worlds.new("w")
    scn.world.use_nodes = True; scn.world.node_tree.nodes["Background"].inputs[0].default_value = (0.5, 0.5, 0.55, 1); scn.world.node_tree.nodes["Background"].inputs[1].default_value = 0.6
    if "sun" not in bpy.data.objects:
        s = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); s.data.energy = 3.0; s.rotation_euler = (0.8, 0.2, 0.6); scn.collection.objects.link(s)
    for o in bpy.data.objects:
        if o.type == "MESH": o.hide_render = True
    rows = (len(objs) + cols - 1) // cols
    for i, o in enumerate(objs):
        o.hide_render = False; o.location = ((i % cols) * cell, 0, -(i // cols) * cell); o.rotation_euler = (math.radians(24), 0, math.radians(-28))
        b = [o.matrix_world @ Vector(c) for c in o.bound_box]; d = max(o.dimensions); o.scale = (min(1.0, cell * 0.82 / d),) * 3 if d > cell * 0.82 else (min(2.2, cell * 0.7 / d),) * 3
        cz = sum(c[2] for c in o.bound_box) / 8 * o.scale[0]; o.location.z -= cz * 0.9
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); scn.collection.objects.link(cam); scn.camera = cam; cam.data.type = "ORTHO"
    W, Hh = cols * cell, rows * cell; cam.data.ortho_scale = max(W, Hh); cam.location = ((cols - 1) * cell / 2, -30, -(rows - 1) * cell / 2); cam.rotation_euler = (math.pi / 2, 0, 0)
    scn.render.resolution_x = 1900; scn.render.resolution_y = int(1900 * Hh / W); cam.data.ortho_scale = max(W, Hh) if W >= Hh else Hh
    scn.render.filepath = os.path.join(PRE, name + ".png"); bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(cam)


bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.view_settings.view_transform = "Standard"
objs = [m.obj(n) for n, m in KIT]
lift = elevator().obj("elevator")
export(objs, "home_kit"); export([lift], "elevator")
tri = lambda o: sum(len(p.vertices) - 2 for p in o.data.polygons)
print("TRIS", sum(tri(o) for o in objs), "elevator", tri(lift), {o.name: tri(o) for o in objs})
if PRE:
    os.makedirs(PRE, exist_ok=True)
    F = [o for o in objs if not o.name.startswith(("goods_", "top_"))]
    if len(ARG) > 2: F = [o for o in objs if o.name in ARG[2].split(",")]; sheet(F, "sheet_some", 5); sys.exit()
    sheet(F[:25], "sheet_a", 7); sheet(F[25:] + [lift], "sheet_b", 7); sheet([o for o in objs if o.name.startswith("goods_")], "sheet_goods", 6); sheet([o for o in objs if o.name.startswith("top_")], "sheet_tops", 6)
