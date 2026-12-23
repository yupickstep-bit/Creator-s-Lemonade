"""The game's own icon (icon.png: the window, the taskbar and the .exe): a lemon with one of the game's swords through it,
on a dark round shield rimmed in gold. Made here in Blender from the game's weapon parts and a lemon modelled below.
Run: blender -b --python tools/art_kit/scripts/app_icon.py -- <out.png> [size]
"""
import bpy, math, os, sys
from mathutils import Vector, noise

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
argv = sys.argv[sys.argv.index("--") + 1:]
OUT = os.path.abspath(argv[0]); SIZE = int(argv[1]) if len(argv) > 1 else 256
PARTS = os.path.join(ROOT, "assets", "models", "weapon_parts")

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene


def mat(name, col, rough, metal=0.0, **kw):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1); b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    for k, v in kw.items(): b.inputs[k].default_value = v
    return m


# the shield: a dark, slightly domed disc and a gold rim
bpy.ops.mesh.primitive_uv_sphere_add(segments=96, ring_count=48, radius=1.0); disc = bpy.context.object
disc.scale = (1.0, 1.0, 0.16); disc.location.z = -0.62; bpy.ops.object.shade_smooth()
wood = mat("shield", (0.030, 0.016, 0.010), 0.55); nt = wood.node_tree
wv = nt.nodes.new("ShaderNodeTexWave"); wv.inputs["Scale"].default_value = 1.6; wv.inputs["Distortion"].default_value = 5.0; wv.inputs["Detail"].default_value = 4.0
rp = nt.nodes.new("ShaderNodeValToRGB"); rp.color_ramp.elements[0].color = (0.016, 0.008, 0.006, 1); rp.color_ramp.elements[1].color = (0.085, 0.040, 0.020, 1)
tc = nt.nodes.new("ShaderNodeTexCoord"); nt.links.new(tc.outputs["Object"], wv.inputs["Vector"]); nt.links.new(wv.outputs["Fac"], rp.inputs["Fac"])
nt.links.new(rp.outputs["Color"], nt.nodes["Principled BSDF"].inputs["Base Color"]); disc.data.materials.append(wood)
bpy.ops.mesh.primitive_torus_add(major_radius=0.985, minor_radius=0.075, major_segments=128, minor_segments=24, location=(0, 0, -0.60)); rim = bpy.context.object
bpy.ops.object.shade_smooth(); rim.data.materials.append(mat("gold", (0.83, 0.52, 0.14), 0.28, 1.0))

# the lemon: an ellipsoid drawn out to a nub at both ends, its peel pitted
bpy.ops.mesh.primitive_uv_sphere_add(segments=192, ring_count=128, radius=1.0); lem = bpy.context.object
for v in lem.data.vertices:
    p = v.co.copy(); t = abs(p.z)
    r = 0.415 * math.sqrt(max(0.0, 1 - t ** 2)) ** 0.92
    nub = 0.075 * math.exp(-((1 - t) / 0.055))
    z = (0.60 * t + nub * 1.5 + (0.05 if p.z > 0 else 0.0) * t ** 6) * (1 if p.z >= 0 else -1)
    n = noise.noise(p * 2.2) * 0.012 - max(0.0, noise.noise(p * 21.0) - 0.12) * 0.030
    a = math.atan2(p.y, p.x); rr = r + nub * 0.55 + n * (1 - t ** 8)
    v.co = Vector((math.cos(a) * rr, math.sin(a) * rr, z))
bpy.ops.object.shade_smooth()
peel = mat("peel", (0.98, 0.60, 0.012), 0.34, **{"Subsurface Weight": 0.25, "Subsurface Scale": 0.05, "Coat Weight": 0.25, "Coat Roughness": 0.25})
lem.data.materials.append(peel); lem.rotation_euler = (math.radians(90), 0, math.radians(38)); lem.scale = (1.12, 1.12, 1.12)

# a leaf at its stalk
me = bpy.data.meshes.new("leaf"); vs, fs = [], []
for i in range(13):
    u = i / 12; w = 0.115 * math.sin(math.pi * min(1.0, u * 0.94 + 0.03)) ** 0.8
    for s in (-1, 0, 1): vs.append((s * w, u * 0.46, -0.10 * u * u + abs(s) * 0.035))
for i in range(12):
    for k in range(2): a = i * 3 + k; fs.append((a, a + 1, a + 4, a + 3))
me.from_pydata(vs, [], fs); leaf = bpy.data.objects.new("leaf", me); sc.collection.objects.link(leaf)
for f in me.polygons: f.use_smooth = True
leaf.modifiers.new("s", "SOLIDIFY").thickness = 0.012; leaf.data.materials.append(mat("leaf", (0.055, 0.21, 0.030), 0.4))
leaf.location = (-0.435, 0.545, 0.05); leaf.rotation_euler = (math.radians(12), math.radians(-14), math.radians(-52))


# the sword: the game's own arming blade, crossguard, leather grip and pommel, laid corner to corner behind the lemon's front
def part(path, parent, y):
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=path)
    for o in set(bpy.data.objects) - before:
        if o.parent is None: o.parent = parent
    return y


hold = bpy.data.objects.new("sword", None); sc.collection.objects.link(hold)
names = {"head": "arming_blade", "guard": "straight_crossguard", "grip": "leather_wrap", "charm": "disc_pommel"}
box = {}
for d, n in names.items():
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(PARTS, d, n + ".glb"))
    new = [o for o in bpy.data.objects if o not in before]
    e = bpy.data.objects.new("p_" + d, None); sc.collection.objects.link(e); e.parent = hold
    for o in new:
        if o.parent is None: o.parent = e
    bpy.context.view_layer.update()
    c = [o.matrix_world @ Vector(k) for o in new if o.type == "MESH" for k in o.bound_box]
    box[d] = (Vector([min(p[i] for p in c) for i in range(3)]), Vector([max(p[i] for p in c) for i in range(3)]), e)
    print("PART", d, [round(x, 3) for x in box[d][0]], [round(x, 3) for x in box[d][1]])
# stacked along the parts' long way (Blender's z after import): pommel, grip, guard, blade
z = 0.0
for d in ["charm", "grip", "guard", "head"]:
    lo, hi, e = box[d]; e.location.z = z - lo.z; z += (hi.z - lo.z) * (0.92 if d != "head" else 1.0)
L = z; k = 2.36 / L
hold.scale = (k * 1.9, k * 1.9, k); hold.rotation_euler = (math.radians(-90), 0, 0)
piv = bpy.data.objects.new("piv", None); sc.collection.objects.link(piv); hold.parent = piv
hold.location = (0, -1.18, 0); piv.rotation_euler = (0, 0, math.radians(-45)); piv.location = (0, 0, -0.02)

# light and camera: straight on, warm key from the upper left
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.type = "ORTHO"; cam.data.ortho_scale = 2.16; cam.location = (0, 0, 6)
for loc, e, s, col in [((-2.6, 3.0, 4.2), 330, 1.6, (1.0, 0.93, 0.80)), ((3.0, -1.6, 3.4), 90, 2.6, (0.62, 0.74, 1.0)), ((0.2, 3.6, 1.0), 120, 1.2, (1.0, 0.86, 0.6))]:
    li = bpy.data.lights.new("l", "AREA"); li.energy = e; li.size = s; li.color = col
    o = bpy.data.objects.new("l", li); sc.collection.objects.link(o); o.location = loc; o.rotation_euler = (-Vector(loc)).to_track_quat("-Z", "Y").to_euler()
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.32, 0.30, 0.34, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.55
sc.render.engine = "CYCLES"; sc.cycles.samples = 64; sc.cycles.use_denoising = True
sc.render.film_transparent = True; sc.render.resolution_x = sc.render.resolution_y = SIZE * 2; sc.render.image_settings.color_mode = "RGBA"
sc.view_settings.view_transform = "AgX"; sc.view_settings.look = "AgX - Punchy"; sc.view_settings.exposure = 0.6
sc.render.filepath = OUT; bpy.ops.render.render(write_still=True); print("ICON", OUT)
