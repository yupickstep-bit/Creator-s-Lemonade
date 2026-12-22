"""The sack your belongings wait in where you fell: rough burlap, full and slumped, gathered at the neck by a cord.

Our own model, built here (no source mesh): a profile swept round, pushed out where things press inside, sagging over
its own foot, with creased pleats that start at the belly and run together into the tied neck, a ruffled mouth above
it, and a wound cord with a knot and two loose ends (metres, +Y up in the glb, standing on y = 0). About 0.62 m tall.
Slots: cloth (the game's burlap), leather (the cord). Replaces the porters' smooth sack (play-test round 2).
Run: blender -b --python tools/art_kit/scripts/grave_sack.py -- [out.glb]
"""
import math
import random
import sys

import bpy

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "assets/models/props/grave_sack.glb"
R = random.Random(11)
NA = 72
TAU = math.tau

bpy.ops.wm.read_factory_settings(use_empty=True)


def slot(n, c):
    m = bpy.data.materials.new(n); m.use_nodes = True
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*c, 1)
    return m


CLOTH = slot("cloth", (0.55, 0.42, 0.25)); CORD = slot("leather", (0.25, 0.15, 0.08))


def mesh(name, V, F, mat):
    me = bpy.data.meshes.new(name); me.from_pydata(V, [], F); me.materials.append(mat); me.update()
    for p in me.polygons: p.use_smooth = True
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    return o


# radius and height up the sack; past the neck (t = NECK) the mouth flares
PROF = [(0.0, 0.0), (0.17, 0.0), (0.262, 0.012), (0.298, 0.05), (0.302, 0.1), (0.288, 0.16), (0.276, 0.215), (0.262, 0.27),
        (0.236, 0.325), (0.196, 0.375), (0.148, 0.415), (0.1, 0.447), (0.064, 0.47), (0.048, 0.488), (0.046, 0.502),
        (0.06, 0.52), (0.084, 0.546), (0.108, 0.576), (0.122, 0.602), (0.112, 0.6), (0.082, 0.565), (0.03, 0.53), (0.0, 0.525)]
NECK = 14


def between(k, t):   # a smooth curve through the profile, for rows fine enough to hold a crease
    a, b, c, d = (PROF[max(0, min(len(PROF) - 1, k + i))] for i in (-1, 0, 1, 2))
    return tuple(0.5 * (2 * b[i] + (c[i] - a[i]) * t + (2 * a[i] - 5 * b[i] + 4 * c[i] - d[i]) * t * t + (3 * b[i] - a[i] - 3 * c[i] + d[i]) * t ** 3) for i in (0, 1))


FINE = 3
PROF = [between(k, t / FINE) if 1 < k < NECK - 1 else PROF[k] for k in range(len(PROF)) for t in (range(FINE) if 1 < k < NECK - 1 else (0,))]
NECK += (FINE - 1) * (NECK - 3)
pleats = sorted(R.uniform(0, TAU) for _ in range(5)) + [i * TAU / 11 + R.uniform(-0.16, 0.16) for i in range(11)]
wide = [R.uniform(0.09, 0.2) for _ in pleats]
deep = [R.uniform(0.6, 1.25) for _ in pleats]
lumps = [(R.uniform(0, TAU), R.uniform(0.08, 0.3), R.uniform(0.3, 0.6), R.uniform(0.022, 0.046)) for _ in range(8)]


def wrap(a): return (a + math.pi) % TAU - math.pi


def crease(a, soft):   # a sharp valley at each pleat, soft hills between
    s = 0.0
    for p, w, d in zip(pleats, wide, deep):
        s -= d * math.exp(-abs(wrap(a - p)) / (w * soft))
    return s


V = []; F = []
for j, (r, y) in enumerate(PROF):
    up = max(0.0, min(1.0, (y - 0.1) / 0.36)) if j <= NECK else 1.0     # pleats gather toward the neck
    for i in range(NA):
        a = TAU * i / NA
        k = 1.0 + 0.2 * up ** 1.6 * (crease(a, 1.0) + 0.45) if j <= NECK else 1.0 + 0.24 * math.sin(7 * a + 0.6) + 0.13 * math.sin(11 * a)
        rr = r * k
        yy = y
        if j <= NECK and r > 0.05:
            for la, ly, lw, lh in lumps: rr += lh * math.exp(-(wrap(a - la) / lw) ** 2 - ((y - ly) / 0.07) ** 2)
            # a slack fold that hangs over the foot on the side it leans to, and a crease under the shoulder
            rr += 0.03 * math.exp(-((y - 0.085 - 0.018 * math.sin(2 * a + 1)) / 0.022) ** 2) * (0.6 + 0.4 * math.cos(a - 0.5))
            rr -= 0.03 * math.exp(-((y - 0.2 - 0.035 * math.sin(a * 2 - 0.7)) / 0.014) ** 2) * max(0.0, math.cos(a - 0.4))
            rr -= 0.026 * math.exp(-((y - 0.29 + 0.03 * math.sin(a * 3)) / 0.013) ** 2) * max(0.0, math.cos(a - 3.3))
        if j > NECK: yy += 0.022 * math.sin(5 * a + 1.1) * (r / 0.12)
        lean = 0.17 * max(0.0, y - 0.12) ** 1.15 * 2.2
        V.append((math.cos(a) * rr * 1.08 + lean, -math.sin(a) * rr * 0.92, yy - 0.18 * max(0.0, math.cos(a)) * up * r if j <= NECK else yy))
for j in range(len(PROF) - 1):
    for i in range(NA):
        n = (i + 1) % NA
        F.append((j * NA + i, (j + 1) * NA + i, (j + 1) * NA + n, j * NA + n))
sack = mesh("grave_sack", V, F, CLOTH)


def tube(pts, r, sides=7):
    from mathutils import Vector
    P = [Vector(p) for p in pts]; vs = []; fs = []
    for k, p in enumerate(P):
        d = (P[min(k + 1, len(P) - 1)] - P[max(k - 1, 0)]).normalized()
        x = d.cross(Vector((0, 0, 1)));  x = x.normalized() if x.length > 0.05 else Vector((1, 0, 0))
        y = d.cross(x).normalized()
        for s in range(sides):
            a = TAU * s / sides; q = r * (1 + 0.16 * math.sin(3 * a + k * 1.1))   # a twist in the cord
            vs.append(tuple(p + x * math.cos(a) * q + y * math.sin(a) * q))
    for k in range(len(P) - 1):
        for s in range(sides):
            n = (s + 1) % sides
            fs.append((k * sides + s, k * sides + n, (k + 1) * sides + n, (k + 1) * sides + s))
    return mesh("cord", vs, fs, CORD)


cx = 0.17 * (0.495 - 0.12) ** 1.15 * 2.2
wind = [(cx + math.cos(a * TAU / 22) * 0.056, math.sin(a * TAU / 22) * 0.05, 0.476 + 0.034 * a / 66) for a in range(67)]
tube(wind, 0.0095)
kx, ky = cx - 0.058, -0.03
tube([(kx + 0.016 * math.cos(t), ky - 0.014 + 0.008 * math.sin(2 * t), 0.492 + 0.018 * math.sin(t)) for t in [i * TAU / 14 for i in range(15)]], 0.01)
tube([(kx, ky - 0.018, 0.49), (kx - 0.03, ky - 0.045, 0.47), (kx - 0.07, ky - 0.07, 0.425), (kx - 0.1, ky - 0.085, 0.37), (kx - 0.118, ky - 0.1, 0.315)], 0.0085)
tube([(kx, ky - 0.018, 0.49), (kx - 0.012, ky - 0.055, 0.476), (kx - 0.02, ky - 0.1, 0.44), (kx - 0.016, ky - 0.135, 0.39)], 0.0085)

bpy.ops.object.select_all(action="SELECT")
bpy.context.view_layer.objects.active = sack
bpy.ops.object.join()
bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.mesh.remove_doubles(threshold=0.0002); bpy.ops.mesh.normals_make_consistent(inside=False)
bpy.ops.object.mode_set(mode="OBJECT")
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_yup=True, export_texcoords=False, export_materials="EXPORT")
print("GRAVE SACK", len(sack.data.vertices), "verts", len(sack.data.polygons), "faces")
if len(argv) > 1:   # a picture to check it by eye
    s = bpy.context.scene; s.render.engine = "BLENDER_WORKBENCH"; s.display.shading.color_type = "MATERIAL"; s.display.shading.light = "STUDIO"; s.display.shading.show_cavity = True
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); s.collection.objects.link(cam); s.camera = cam
    cam.location = (0.9, -1.5, 0.95); cam.rotation_euler = (math.radians(68), 0, math.radians(30)); s.render.resolution_x = 700; s.render.resolution_y = 600
    s.render.filepath = argv[1]; bpy.ops.render.render(write_still=True)
