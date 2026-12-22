"""The desert's cacti: ribbed columns with rows of spines, arms that bend up, and a few in flower, in fruit or dead.
Colours are in the points (scripts/world_art.gd cactus_mat reads them). Heights and widths are those of the plain tubes
they replaced, so places, counts and collision stay as they were (data/land_art.json tree_sets "cactus").
  blender -b -P cactus.py -- <folder for the .glb files>      (assets/models/nature)"""
import bpy, math, random, sys
from mathutils import Vector as V

OUT = sys.argv[sys.argv.index("--") + 1]
lin = lambda h: tuple(((int(h[i:i + 2], 16) / 255) ** 2.2) for i in (1, 3, 5))
mix = lambda a, b, t: tuple(x + (y - x) * t for x, y in zip(a, b))
GREEN = (lin("#2f4029"), lin("#6e8759"), lin("#8a7a52")); BLUE = (lin("#2f453a"), lin("#7b9779"), lin("#7d7256")); DEAD = (lin("#4a3a2a"), lin("#a08a68"), lin("#6a5844"))
SPINE = lin("#d8c89a"); WHITE = lin("#f4ecd8"); YELLOW = lin("#e8b63a"); PINK = lin("#d8407a"); RED = lin("#a02a2a")


class Plant:
    def __init__(s, seed): s.v, s.f, s.c, s.sm, s.R = [], [], [], [], random.Random(seed)
    def add(s, pts, cols, faces, smooth=True):
        o = len(s.v); s.v += pts; s.c += cols; s.f += [tuple(i + o for i in f) for f in faces]; s.sm += [smooth] * len(faces)

    def column(s, path, r, ribs, pal, spine=0.055, every=0.16, foot=False, tip=True):
        """a ribbed column along path, r = its thickness; the crests are pale and carry the spines"""
        n = len(path); m = ribs * 2; pts, cols, faces = [], [], []; fr = []; side = V((1, 0, 0)); ln = 0.0; at = []
        for i, p in enumerate(path):
            t = (path[min(i + 1, n - 1)] - path[max(i - 1, 0)]).normalized(); side = (side - t * side.dot(t)).normalized(); up = t.cross(side); fr.append((side, up, t))
            if i: ln += (p - path[i - 1]).length
            at.append(ln)
        for i, p in enumerate(path):
            e = (ln - at[i]) / r; k = math.sqrt(max(0.0, 1 - (1 - min(e / 1.25, 1)) ** 2)) if tip else 1.0      # a round top
            if foot: k *= 1 - 0.14 * max(0, 1 - at[i] / 0.35)
            k *= 1 + 0.035 * math.sin(at[i] * 5 + r * 40); fr[i] += (max(k, 0.05),)
            for q in range(m):
                a = q * math.pi / ribs; rr = r * fr[i][3] * (1.0 if q % 2 == 0 else 0.76); pts.append(p + (fr[i][0] * math.cos(a) + fr[i][1] * math.sin(a)) * rr)
                low = max(0, 1 - at[i] / 0.45) if foot else 0; c = mix(pal[0], pal[1], 0.95 if q % 2 == 0 else 0.0); cols.append(mix(c, pal[2], low * 0.75))
        for i in range(n - 1):
            for q in range(m): a, b = i * m + q, i * m + (q + 1) % m; faces.append((a, b, b + m, a + m))
        faces.append(tuple(range((n - 1) * m, n * m))); s.add(pts, cols, faces)
        k = int(ln / every)                                                       # the spines: little stars on every crest
        for j in range(1, k + 1):
            d = (j - 0.4) * ln / k; i = max(q for q in range(n) if at[q] <= d); i = min(i, n - 2); u = (d - at[i]) / max(1e-6, at[i + 1] - at[i]); p = path[i].lerp(path[i + 1], u); sd, up, t, _ = fr[i]; rr = r * (fr[i][3] * (1 - u) + fr[i + 1][3] * u)
            for q in range(ribs):
                if s.R.random() < 0.12 or d + 0.4 * every * (q % 2) > ln - r * 0.75: continue
                a = q * 2 * math.pi / ribs; o = sd * math.cos(a) + up * math.sin(a); w = t.cross(o); b = p + o * (rr - 0.004) + t * (0.5 * every * (q % 2) * 0.8)
                for g in (s.R.uniform(-0.2, 0.2) + 0.9, s.R.uniform(-0.2, 0.2) + 3.0, s.R.uniform(-0.2, 0.2) + 5.1):
                    dr = (o * 0.75 + (w * math.cos(g) + t * math.sin(g)) * 0.75).normalized(); z = dr.cross(o).normalized() * 0.0045; L = spine * s.R.uniform(0.7, 1.2)
                    s.add([b - z, b + z, b + dr * L], [mix(SPINE, pal[1], 0.4)] * 2 + [SPINE], [(0, 1, 2)], False)
        return path[-1], fr[-1]

    def arm(s, at, az, out, rise, r, ribs, pal, droop=False, **k):
        """out of the column sideways, then up (or, dead, hanging down)"""
        d = V((math.cos(az), math.sin(az), 0)); up = V((0, 0, -1 if droop else 1)); P = [at + d * 0.08]
        bend = out * 0.62
        for i in range(5): a = i / 4 * math.pi / 2; P.append(at + d * (out - bend) + d * math.sin(a) * bend + up * (1 - math.cos(a)) * bend)
        for i in range(1, 7): P.append(P[5] + up * (rise * (1 - (1 - i / 6) ** 1.6)) + d * 0.02 * i / 6)
        return s.column(P, r, ribs, pal, **k)

    def flower(s, p, n, r, col, eye, petals=8):
        n = n.normalized(); a0 = n.cross(V((0.3, 0.9, 0.2))).normalized(); b0 = n.cross(a0)
        for lay, (k, h) in enumerate(((1.0, 0.45), (0.62, 0.8))):
            for q in range(petals):
                a = (q + 0.5 * lay) * 2 * math.pi / petals; d = a0 * math.cos(a) + b0 * math.sin(a); w = n.cross(d)
                s.add([p, p + d * r * k * 0.6 + w * r * 0.24 + n * r * h * 0.7, p + d * r * k + n * r * h, p + d * r * k * 0.6 - w * r * 0.24 + n * r * h * 0.7], [mix(col, eye, 0.5), col, mix(col, WHITE, 0.4), col], [(0, 1, 2, 3)], False)
        q0 = p + n * r * 0.3; s.add([q0 + (a0 * math.cos(q * 1.257) + b0 * math.sin(q * 1.257)) * r * 0.2 for q in range(5)] + [q0 + n * r * 0.35], [eye] * 6, [(q, (q + 1) % 5, 5) for q in range(5)])

    def fruit(s, p, n, r):
        n = n.normalized(); a0 = n.cross(V((0.3, 0.9, 0.2))).normalized(); b0 = n.cross(a0); ring = lambda k, h: [p + n * h * r + (a0 * math.cos(q * 1.257) + b0 * math.sin(q * 1.257)) * r * k for q in range(5)]
        s.add(ring(0.5, 0) + ring(0.75, 0.9) + [p + n * r * 1.7], [mix(RED, GREEN[1], 0.4)] * 5 + [RED] * 6, [(q, (q + 1) % 5, 5 + (q + 1) % 5, 5 + q) for q in range(5)] + [(5 + q, 5 + (q + 1) % 5, 10) for q in range(5)])

    def save(s, name):
        me = bpy.data.meshes.new(name); me.from_pydata(s.v, [], s.f); me.polygons.foreach_set("use_smooth", s.sm)
        ca = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT"); ca.data.foreach_set("color", [x for c in s.c for x in (*c, 1.0)])
        mt = bpy.data.materials.get("cactus") or bpy.data.materials.new("cactus"); mt.use_nodes = True; me.materials.append(mt); me.update()
        o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
        bpy.ops.export_scene.gltf(filepath=f"{OUT}/{name}.glb", export_format="GLB", use_selection=True, export_vertex_color="ACTIVE", export_all_vertex_colors=True, export_texcoords=False, export_animations=False)
        print(name, "triangles", sum(len(f) - 2 for f in s.f), "top", round(max(v.z for v in s.v), 2), "wide", round(max(max(abs(v.x), abs(v.y)) for v in s.v), 2)); o.hide_set(True)


def trunk(h, n=13, lean=0.05, seed=0):
    return [V((lean * math.sin(i / n * 2.2 + seed), lean * 0.6 * math.sin(i / n * 1.7 + seed * 2), -0.1 + (h + 0.1) * (1 - (1 - i / (n - 1)) ** 1.35))) for i in range(n)]


def tall(name, h, arms, pal, ribs=12, seed=1, bloom=0, fruit=0, dead=False):
    s = Plant(seed); P = trunk(h, seed=seed); tops = [s.column(P, 0.25, ribs, pal, foot=True, every=0.2)]
    for z, az, out, rise, r, droop in arms:
        i = min(range(len(P)), key=lambda q: abs(P[q].z - z)); tops.append(s.arm(P[i], math.radians(az), out, rise, r, 8, pal, droop, every=0.16, spine=0.045))
    for t, (p, f) in enumerate(tops):
        for q in range(bloom + (2 if bloom and t == 0 else 0)): a = q * 2.4 + t; d = (f[0] * math.cos(a) + f[1] * math.sin(a)); s.flower(p + d * 0.085 - f[2] * 0.03, f[2] + d * 0.7, 0.085, WHITE, YELLOW)
        for q in range(fruit): a = q * 1.9 + t; d = (f[0] * math.cos(a) + f[1] * math.sin(a)); s.fruit(p + d * 0.07 - f[2] * 0.03, f[2] + d * 0.6, 0.045)
    s.save(name)


def low(name, seed, bloom, heads):
    """barrels: one big, or a clump of small ones"""
    s = Plant(seed)
    for x, y, r, h in heads:
        P = [V((x, y, -0.08 + (h + 0.08) * (1 - (1 - i / 7) ** 1.7))) for i in range(8)]; p, f = s.column(P, r, 12 if r > 0.2 else 9, BLUE, every=0.13, spine=0.07, foot=True)
        for q in range(bloom): a = q * 2.09 + x * 9; d = V((math.cos(a), math.sin(a), 0)); s.flower(p + d * r * 0.42 - V((0, 0, r * 0.08)), V((0, 0, 1)) + d * 0.5, 0.075, PINK, YELLOW)
    s.save(name)


bpy.ops.wm.read_factory_settings(use_empty=True)
A = [(0.95, 8, 0.52, 0.95, 0.125, False), (1.15, 186, 0.5, 0.75, 0.115, False)]
B = [(1.2, 20, 0.52, 1.15, 0.13, False), (1.5, 200, 0.5, 1.35, 0.125, False), (1.75, 285, 0.44, 0.7, 0.11, False)]
tall("cactus_a", 2.6, A, GREEN, seed=1)
tall("cactus_a_bloom", 2.5, [(1.1, 30, 0.5, 0.9, 0.12, False)], GREEN, seed=4, bloom=3)
tall("cactus_b", 3.4, B, GREEN, ribs=13, seed=2, fruit=2)
tall("cactus_dead", 2.7, [(1.3, 15, 0.42, 0.5, 0.1, True), (1.7, 190, 0.45, 0.55, 0.1, False)], DEAD, ribs=10, seed=7, dead=True)
low("cactus_small", 3, 0, [(0, 0, 0.25, 0.75), (0.27, 0.16, 0.14, 0.4)])
low("cactus_small_bloom", 5, 2, [(0, 0, 0.17, 0.6), (0.25, 0.08, 0.14, 0.42), (-0.1, 0.25, 0.13, 0.36), (-0.2, -0.14, 0.12, 0.3)])
