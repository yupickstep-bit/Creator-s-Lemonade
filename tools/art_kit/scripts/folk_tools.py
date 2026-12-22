# Townsfolk's work tools (task #45, townsfolk animations): what a worker holds while their trade's clip plays
# (data/folk_clips.json prop/prop2, placed by data/folk_anims.json props, shown by scripts/people/folk_motion.gd).
# Our own models: low-poly, worn, real objects. The grip is at the origin and a long tool's working end points up +Z
# (the game's +Y), like monster_gear.py. Material slots are named for what they're made of (wood, darkwood, iron,
# rust, leather, cloth, canvas, bone, stone) and dressed in game with the game's texture sets by scripts/prop_kit.gd.
#   blender -b --python tools/art_kit/scripts/folk_tools.py -- assets/models/people/tools [sheet.png]
import bpy, bmesh, math, sys, os, random

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "assets/models/people/tools"
SHEET = ARGS[1] if len(ARGS) > 1 else os.path.join(OUT, "_sheet.png")
os.makedirs(OUT, exist_ok=True)
COL = {"wood": (0.42, 0.27, 0.15), "darkwood": (0.2, 0.12, 0.08), "iron": (0.25, 0.25, 0.27), "rust": (0.4, 0.22, 0.12),
       "bone": (0.85, 0.8, 0.66), "leather": (0.35, 0.22, 0.12), "cloth": (0.5, 0.42, 0.3), "canvas": (0.7, 0.64, 0.52),
       "stone": (0.45, 0.44, 0.42), "steel": (0.5, 0.52, 0.56)}


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def mat(name):
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name); c = COL[name]; m.diffuse_color = (c[0], c[1], c[2], 1.0)
    return m


def box(size, loc, m, rot=(0, 0, 0), bevel=0.004):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    o = bpy.context.active_object; o.scale = size; bpy.ops.object.transform_apply(scale=True)
    if bevel > 0:
        b = o.modifiers.new("bv", "BEVEL"); b.width = bevel; b.segments = 1
    o.data.materials.append(mat(m)); return o


def cyl(r, d, loc, m, rot=(0, 0, 0), v=10, r2=None):
    if r2 is None: bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=d, location=loc, rotation=rot, vertices=v)
    else: bpy.ops.mesh.primitive_cone_add(radius1=r, radius2=r2, depth=d, location=loc, rotation=rot, vertices=v)
    o = bpy.context.active_object; o.data.materials.append(mat(m)); return o


def ball(r, loc, m, sub=2, sc=(1, 1, 1)):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=r, location=loc)
    o = bpy.context.active_object; o.scale = sc; bpy.ops.object.transform_apply(scale=True); o.data.materials.append(mat(m)); return o


def torus(R, r, loc, m, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, location=loc, rotation=rot, major_segments=14, minor_segments=6)
    o = bpy.context.active_object; o.data.materials.append(mat(m)); return o


def rough(o, k=0.003, seed=1):
    """knock the shape about a little so nothing looks machined"""
    r = random.Random(seed)
    for v in o.data.vertices:
        v.co.x += r.uniform(-k, k); v.co.y += r.uniform(-k, k); v.co.z += r.uniform(-k, k)
    return o


def handle(length, r=0.014, m="wood", z0=-0.06, seed=1):
    """a worn wooden handle from z0 up, a little thicker at the hand"""
    return rough(cyl(r, length, (0, 0, z0 + length / 2), m, v=8, r2=r * 0.85), 0.0015, seed)


def done(P, name):
    for o in P:
        for md in list(o.modifiers):
            bpy.context.view_layer.objects.active = o; bpy.ops.object.modifier_apply(modifier=md.name)
    bpy.ops.object.select_all(action="DESELECT")
    for o in P: o.select_set(True)
    bpy.context.view_layer.objects.active = P[0]; bpy.ops.object.join()
    o = bpy.context.active_object; o.name = name
    if hasattr(bpy.ops.object, "shade_auto_smooth"): bpy.ops.object.shade_auto_smooth(angle=math.radians(40))
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_yup=True, export_apply=True)


# ------------------------------------------------------------------ long tools (grip at the origin, head up +Z)
def hammer():          # a smith's cross-peen hammer
    reset(); P = [handle(0.36, 0.015, "wood", -0.07, 2)]
    P.append(rough(box((0.13, 0.045, 0.05), (0.0, 0, 0.27), "iron", bevel=0.006), 0.002, 3))
    P.append(cyl(0.026, 0.02, (0.075, 0, 0.27), "iron", rot=(0, math.pi / 2, 0), v=10))
    P.append(box((0.02, 0.05, 0.02), (-0.075, 0, 0.27), "iron", bevel=0.004))
    P.append(cyl(0.017, 0.05, (0, 0, -0.02), "leather", v=8))       # a leather wrap where the hand goes
    done(P, "hammer")


def mallet():          # a cooper's or mason's wooden mallet
    reset(); P = [handle(0.3, 0.013, "wood", -0.06, 4)]
    P.append(rough(cyl(0.04, 0.13, (0, 0, 0.24), "darkwood", rot=(0, math.pi / 2, 0), v=12), 0.003, 5))
    for x in (-0.055, 0.055): P.append(cyl(0.042, 0.012, (x, 0, 0.24), "iron", rot=(0, math.pi / 2, 0), v=12))
    done(P, "mallet")


def tongs():           # a smith's tongs, the jaws gripping a glowing-dull iron bar
    reset(); P = []
    for s in (-1, 1):
        P.append(rough(box((0.012, 0.012, 0.34), (s * 0.008, 0, 0.1), "iron", rot=(0, s * 0.05, 0), bevel=0.002), 0.001, 6))
    P.append(cyl(0.012, 0.03, (0, 0, 0.26), "iron", rot=(math.pi / 2, 0, 0), v=8))
    P.append(box((0.02, 0.02, 0.16), (0, 0, 0.33), "rust", rot=(0, math.pi / 2, 0)))
    done(P, "tongs")


def broom():           # a besom: birch twigs bound to a long pole
    reset(); P = [handle(1.25, 0.014, "wood", -0.45, 7)]
    P.append(rough(cyl(0.035, 0.36, (0, 0, -0.62), "cloth", v=10, r2=0.1), 0.01, 8))   # the twig bundle, flaring out
    P.append(cyl(0.04, 0.03, (0, 0, -0.47), "leather", v=10))
    done(P, "broom")


def axe():             # a woodsman's felling axe
    reset(); P = [handle(0.7, 0.016, "wood", -0.12, 9)]
    bm = bmesh.new()
    pts = [(-0.01, 0.0), (0.12, -0.05), (0.13, 0.07), (-0.01, 0.04)]
    top = [bm.verts.new((x, 0.012, z)) for x, z in pts]; bot = [bm.verts.new((x, -0.012, z)) for x, z in pts]
    bm.faces.new(top); bm.faces.new(list(reversed(bot)))
    for i in range(4): bm.faces.new([top[i], top[(i + 1) % 4], bot[(i + 1) % 4], bot[i]])
    for v in bm.verts:
        if v.co.x > 0.1: v.co.y *= 0.25
    me = bpy.data.meshes.new("ax"); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("ax", me); bpy.context.scene.collection.objects.link(o); o.data.materials.append(mat("iron"))
    o.location = (0, 0, 0.5); P.append(o)
    P.append(box((0.04, 0.03, 0.05), (0, 0, 0.52), "iron"))
    done(P, "axe")


def shovel():          # a wooden spade shod with iron
    reset(); P = [handle(0.9, 0.015, "wood", -0.25, 10)]
    P.append(box((0.12, 0.03, 0.03), (0, 0, -0.27), "wood"))             # the T grip at the top end
    P.append(rough(box((0.17, 0.02, 0.26), (0, 0, 0.78), "wood", bevel=0.006), 0.003, 11))
    P.append(box((0.18, 0.024, 0.05), (0, 0, 0.66), "rust", bevel=0.003))
    done(P, "shovel")


def saw():             # a frame saw: a blade drawn tight across a wooden frame
    reset(); P = [handle(0.14, 0.016, "wood", -0.06, 12)]
    P.append(box((0.015, 0.02, 0.5), (0.0, 0, 0.3), "wood"))
    P.append(box((0.015, 0.02, 0.5), (0.2, 0, 0.3), "wood"))
    P.append(box((0.2, 0.02, 0.02), (0.1, 0, 0.3), "wood"))
    P.append(box((0.006, 0.03, 0.5), (0.1, 0, 0.3), "steel", bevel=0.001))
    P.append(box((0.21, 0.004, 0.004), (0.1, 0, 0.54), "cloth", bevel=0))   # the twisted cord
    done(P, "saw")


def ladle():           # a wooden ladle, deep bowl
    reset(); P = [handle(0.42, 0.01, "wood", -0.08, 13)]
    b = ball(0.055, (0, 0, 0.37), "wood", 2, (1, 1, 0.65))
    for v in b.data.vertices:
        if v.co.z > 0.37: v.co.z = 0.37 + (v.co.z - 0.37) * 0.25    # hollowed: a shallow lip
    P.append(b)
    done(P, "ladle")


def quill():           # a goose quill pen
    reset(); P = [cyl(0.004, 0.2, (0, 0, 0.06), "bone", v=6, r2=0.002)]
    P.append(rough(box((0.03, 0.002, 0.14), (0.012, 0, 0.11), "canvas", bevel=0), 0.002, 14))
    done(P, "quill")


def needle():          # a netting needle / bodkin with a twist of twine
    reset(); P = [box((0.014, 0.004, 0.14), (0, 0, 0.03), "wood", bevel=0.002)]
    P.append(cyl(0.006, 0.04, (0, 0, 0.0), "cloth", v=8))
    done(P, "needle")


def bell():            # a crier's hand bell
    reset(); P = [handle(0.12, 0.013, "darkwood", -0.05, 15)]
    P.append(cyl(0.05, 0.09, (0, 0, 0.12), "iron", v=14, r2=0.025))
    P.append(torus(0.05, 0.005, (0, 0, 0.075), "iron"))
    P.append(ball(0.012, (0, 0, 0.07), "iron", 1))
    done(P, "bell")


def lamp_pole():       # a lamplighter's long pole with a hooked brass wick holder
    reset(); P = [handle(1.6, 0.012, "wood", -0.6, 16)]
    P.append(cyl(0.016, 0.06, (0, 0, 1.02), "rust", v=8))
    P.append(torus(0.025, 0.004, (0.025, 0, 1.06), "iron", rot=(math.pi / 2, 0, 0)))
    P.append(cyl(0.004, 0.03, (0, 0, 1.07), "cloth", v=6))
    done(P, "lamp_pole")


# ------------------------------------------------------------------ things held in the palm (centred on the grip)
def brush():           # a scrubbing brush
    reset(); P = [rough(box((0.06, 0.13, 0.03), (0, 0, 0.0), "wood", bevel=0.006), 0.002, 17)]
    P.append(rough(box((0.055, 0.12, 0.025), (0, 0, -0.025), "cloth", bevel=0.004), 0.004, 18))
    done(P, "brush")


def rag():             # a damp rag, bunched
    reset(); o = rough(ball(0.045, (0, 0, 0), "canvas", 2, (1.2, 0.8, 0.55)), 0.012, 19)
    done([o], "rag")


def jug():             # a fired clay jug with a handle
    reset(); P = [rough(cyl(0.055, 0.16, (0.06, 0, 0.0), "stone", v=12, r2=0.04), 0.003, 20)]
    P.append(ball(0.06, (0.06, 0, -0.04), "stone", 2, (1, 1, 0.9)))
    P.append(torus(0.04, 0.009, (0.0, 0, 0.01), "stone", rot=(math.pi / 2, 0, 0)))
    done(P, "jug")


def purse():           # a leather coin purse, drawn tight
    reset(); P = [rough(ball(0.045, (0, 0, -0.02), "leather", 2, (1, 1, 1.15)), 0.006, 21)]
    P.append(cyl(0.02, 0.03, (0, 0, 0.03), "leather", v=8, r2=0.03))
    P.append(torus(0.021, 0.003, (0, 0, 0.02), "cloth"))
    done(P, "purse")


def ledger():          # a ledger, open, held flat on the left forearm
    reset(); P = []
    for s in (-1, 1):
        P.append(rough(box((0.12, 0.17, 0.012), (s * 0.062, 0, 0.0), "leather", rot=(0, s * 0.08, 0), bevel=0.003), 0.001, 22))
        P.append(box((0.11, 0.16, 0.01), (s * 0.06, 0, 0.009), "canvas", rot=(0, s * 0.08, 0), bevel=0.001))
    done(P, "ledger")


def book():            # a prayer book or physician's text, open
    reset(); P = []
    for s in (-1, 1):
        P.append(rough(box((0.09, 0.13, 0.01), (s * 0.047, 0, 0.0), "darkwood", rot=(0, s * 0.12, 0), bevel=0.003), 0.001, 23))
        P.append(box((0.085, 0.12, 0.012), (s * 0.045, 0, 0.008), "canvas", rot=(0, s * 0.12, 0), bevel=0.001))
    done(P, "book")


def basket():          # a wicker basket on the arm
    reset(); P = [rough(cyl(0.12, 0.12, (0, 0, -0.14), "wood", v=14, r2=0.15), 0.006, 24)]
    P.append(torus(0.13, 0.008, (0, 0, -0.03), "darkwood", rot=(math.pi / 2, 0, 0)))
    P.append(cyl(0.11, 0.01, (0, 0, -0.1), "canvas", v=14))           # a cloth over the bread or herbs
    done(P, "basket")


def lute():            # a small lute, held at the neck by the left hand
    reset(); P = [rough(ball(0.16, (0, -0.06, -0.3), "wood", 2, (1, 0.45, 1.25)), 0.004, 25)]
    P.append(box((0.045, 0.02, 0.36), (0, -0.0, -0.02), "darkwood", bevel=0.004))
    P.append(box((0.06, 0.03, 0.09), (0, 0.0, 0.18), "darkwood", rot=(0.5, 0, 0)))
    P.append(cyl(0.035, 0.005, (0, 0.012, -0.28), "darkwood", rot=(math.pi / 2, 0, 0), v=12))   # the sound hole
    done(P, "lute")


def net():             # a bundle of fishing net over the hand
    reset(); P = [rough(ball(0.09, (0, 0, -0.08), "cloth", 2, (1.4, 0.7, 1.1)), 0.02, 26)]
    P.append(ball(0.02, (0.1, 0, -0.14), "wood", 1))                    # a cork float
    done(P, "net")


def cloth():           # a length of cloth being sewn
    reset(); P = [rough(box((0.24, 0.16, 0.012), (0.06, 0, 0.0), "canvas", bevel=0.004), 0.01, 27)]
    done(P, "cloth")


def cup():             # a turned wooden cup, held round its middle
    reset(); P = [cyl(0.034, 0.1, (0, 0, 0.005), "wood", v=14, r2=0.04), torus(0.039, 0.004, (0, 0, 0.055), "darkwood"), torus(0.035, 0.003, (0, 0, -0.03), "darkwood")]
    P.append(cyl(0.035, 0.003, (0, 0, 0.056), "darkwood", v=14))        # what is in it, near the brim
    done(P, "cup")


def spoon():           # a wooden spoon
    reset(); P = [handle(0.15, 0.0055, "wood", -0.04, 41)]
    b = ball(0.024, (0, 0, 0.125), "wood", 2, (0.8, 0.3, 1.25)); P.append(b)
    done(P, "spoon")


def sack():            # a full grain sack (carried on the shoulder or in the arms)
    reset(); o = rough(ball(0.2, (0, 0, -0.05), "canvas", 2, (1.0, 0.75, 1.4)), 0.02, 28)
    P = [o, cyl(0.05, 0.06, (0, 0, 0.24), "canvas", v=8, r2=0.02), torus(0.04, 0.006, (0, 0, 0.22), "cloth")]
    done(P, "sack")


def crate():           # a slatted crate
    reset(); P = []
    for z in (-0.12, 0.0, 0.12):
        for y in (-0.15, 0.15): P.append(rough(box((0.4, 0.02, 0.1), (0, y, z), "wood", bevel=0.004), 0.002, int(z * 100 + y * 10) + 40))
        for x in (-0.19, 0.19): P.append(rough(box((0.02, 0.3, 0.1), (x, 0, z), "wood", bevel=0.004), 0.002, int(z * 100 + x * 10) + 60))
    P.append(box((0.38, 0.28, 0.015), (0, 0, -0.18), "darkwood"))
    for x in (-0.19, 0.19):
        for y in (-0.15, 0.15): P.append(box((0.025, 0.025, 0.36), (x, y, -0.01), "darkwood"))
    done(P, "crate")


ALL = [hammer, mallet, tongs, broom, axe, shovel, saw, ladle, quill, needle, bell, lamp_pole, brush, rag, jug, purse, ledger,
       book, basket, lute, net, cloth, cup, spoon, sack, crate]
ONLY = ARGS[2].split(",") if len(ARGS) > 2 else []    # just these, by name
for f in ALL:
    if not ONLY or f.__name__ in ONLY: f()
# a contact sheet to check them by eye (workbench, material colours)
reset()
files = sorted(x for x in os.listdir(OUT) if x.endswith(".glb"))
for i, fn in enumerate(files):
    bpy.ops.import_scene.gltf(filepath=os.path.join(OUT, fn))
    for o in bpy.context.selected_objects:
        o.location.x += (i % 8) * 0.55; o.location.z += -(i // 8) * 1.9
scn = bpy.context.scene; scn.render.engine = "BLENDER_WORKBENCH"; scn.display.shading.color_type = "MATERIAL"
scn.display.shading.light = "STUDIO"; scn.display.shading.show_cavity = True
scn.render.resolution_x = 1600; scn.render.resolution_y = 1100
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); scn.collection.objects.link(cam); scn.camera = cam
cam.data.type = "ORTHO"; cam.data.ortho_scale = 5.0; cam.location = (1.9, -10, -1.6); cam.rotation_euler = (math.radians(80), 0, math.radians(8))
scn.render.filepath = SHEET; bpy.ops.render.render(write_still=True)
print("FOLK TOOLS DONE", len(files))
