# New props (owner, 20 Dec 2026): the Vault, treasure chests (plain and rich) and the Wand Shop's magic anvil.
# Our own models. Each material slot is named for what it is made of (wood, darkwood, iron, steel, gold, stone, glow);
# the game dresses the slots with its own texture sets (scripts/prop_kit.gd). Metres, origin on the ground at the
# middle; a chest's lid is its own object "lid" hinged at the back edge, so the game can open it.
#   blender -b --python tools/art_kit/scripts/props_v2.py -- <out dir>
import bpy, bmesh, math, sys, os
from mathutils import Vector

OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "assets/models/props"
os.makedirs(OUT, exist_ok=True)

MATS = {"wood": (0.42, 0.27, 0.15), "darkwood": (0.2, 0.12, 0.08), "iron": (0.22, 0.22, 0.24), "steel": (0.45, 0.47, 0.52),
        "gold": (0.85, 0.65, 0.22), "stone": (0.5, 0.48, 0.45), "glow": (0.75, 0.45, 1.0),
        "canvas": (0.85, 0.8, 0.68), "glass": (0.08, 0.1, 0.12)}


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def mat(name):
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name); c = MATS[name]; m.diffuse_color = (c[0], c[1], c[2], 1.0)
    return m


def box(size, loc, m, bevel=0.01, rot=(0, 0, 0), name="b"):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    o = bpy.context.active_object; o.name = name; o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    if bevel > 0:
        b = o.modifiers.new("bv", "BEVEL"); b.width = bevel; b.segments = 2; b.limit_method = "ANGLE"
    o.data.materials.append(mat(m))
    return o


def cyl(r, depth, loc, m, rot=(0, 0, 0), verts=24, name="c", r2=None):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=depth, location=loc, rotation=rot, vertices=verts)
    else:
        bpy.ops.mesh.primitive_cone_add(radius1=r, radius2=r2, depth=depth, location=loc, rotation=rot, vertices=verts)
    o = bpy.context.active_object; o.name = name; o.data.materials.append(mat(m))
    return o


def join(objs, name):
    for o in objs:
        for md in list(o.modifiers):
            bpy.context.view_layer.objects.active = o; bpy.ops.object.modifier_apply(modifier=md.name)
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    o = bpy.context.active_object; o.name = name
    bpy.ops.object.shade_auto_smooth(angle=math.radians(35)) if hasattr(bpy.ops.object, "shade_auto_smooth") else bpy.ops.object.shade_smooth()
    return o


def export(name):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_yup=True,
                              export_apply=True, export_materials="EXPORT")


def preview(name, target, dist):
    scn = bpy.context.scene; scn.render.engine = "BLENDER_WORKBENCH"
    scn.display.shading.color_type = "MATERIAL"; scn.display.shading.light = "STUDIO"
    scn.render.resolution_x = 520; scn.render.resolution_y = 420; scn.render.film_transparent = False
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); scn.collection.objects.link(cam); scn.camera = cam
    for i, a in enumerate([-35, 35]):
        r = math.radians(a)
        cam.location = Vector((math.sin(r) * dist, -math.cos(r) * dist, target[2] + dist * 0.45))
        cam.rotation_euler = (Vector(target) - cam.location).to_track_quat("-Z", "Y").to_euler()
        scn.render.filepath = os.path.join(OUT, "_%s_%d.png" % (name, i)); bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(cam)


MATS["bone"] = (0.9, 0.85, 0.72); MATS["leather"] = (0.3, 0.18, 0.1)


def spot(name, at, size=1.0):
    """a named empty: a place the game looks up (scripts/prop_kit.gd puts a flame on every "flame_*"; scripts/harness.gd ties straps to the rest)"""
    e = bpy.data.objects.new(name, None); e.location = at; e.scale = (size, size, size); bpy.context.scene.collection.objects.link(e)
    return e


def lantern(P, x, y, z, s, name, arm=None):
    """an open iron lantern hung at (x, y, z) (its middle): base, four corner posts, a pyramid cap with a ring, a candle; the
    flame itself is the game's (a "flame_*" spot on the wick). arm: (x, y, z) of the bracket's foot on the wall or carriage."""
    w = 0.11 * s; h = 0.17 * s; t = 0.016 * s
    P.append(box((w * 2.4, w * 2.4, 0.03 * s), (x, y, z - h), "iron", 0.004 * s))
    P.append(box((w * 1.6, w * 1.6, 0.03 * s), (x, y, z - h - 0.03 * s), "iron", 0.004 * s))
    P.append(box((w * 2.3, w * 2.3, 0.025 * s), (x, y, z + h), "iron", 0.004 * s))
    for sx in (-1, 1):
        for sy in (-1, 1):
            P.append(box((t, t, h * 2), (x + sx * w, y + sy * w, z), "iron", 0.0))
    for zz in (-0.55, 0.62):                                                              # a thin guard round it, low and high
        for sx in (-1, 1):
            P.append(box((t * 0.6, w * 2, t * 0.6), (x + sx * w, y, z + h * zz), "iron", 0.0))
            P.append(box((w * 2, t * 0.6, t * 0.6), (x, y + sx * w, z + h * zz), "iron", 0.0))
    P.append(cyl(w * 1.75, 0.1 * s, (x, y, z + h + 0.06 * s), "iron", rot=(0, 0, math.pi / 4), verts=4, r2=0.03 * s))
    P.append(cyl(0.02 * s, 0.05 * s, (x, y, z + h + 0.13 * s), "iron", verts=10))
    bpy.ops.mesh.primitive_torus_add(major_radius=0.03 * s, minor_radius=0.007 * s, location=(x, y, z + h + 0.175 * s), rotation=(math.pi / 2, 0, 0), major_segments=14, minor_segments=6)
    r = bpy.context.active_object; r.data.materials.append(mat("iron")); P.append(r)
    P.append(cyl(0.028 * s, h * 0.9, (x, y, z - h * 0.55), "bone", verts=12))               # the candle
    spot(name, (x, y, z - h * 0.1), s)
    if arm is not None:                                                                    # the bracket: a bar out to the ring, a brace under it
        a = Vector(arm); top = Vector((x, y, z + h + 0.21 * s)); a.z = top.z
        d = top - a; L = d.length + 0.03 * s
        rz = math.atan2(d.y, d.x)
        P.append(box((L, 0.03 * s, 0.03 * s), a + d * 0.5 + d.normalized() * 0.015 * s, "iron", 0.004 * s, rot=(0, 0, rz)))
        b0 = a + Vector((0, 0, -0.3 * s)); b1 = a + d * 0.62; bd = b1 - b0
        P.append(cyl(0.011 * s, bd.length, (b0 + b1) / 2, "iron", rot=bd.to_track_quat("Z", "Y").to_euler(), verts=8))
        P.append(box((0.02 * s, 0.09 * s, 0.4 * s), a + Vector((0, 0, -0.14 * s)), "iron", 0.004 * s, rot=(0, 0, rz)))


# ------------------------------------------------------------------ chests
def chest(name, wood, band, rich):
    reset()
    W, H, D = 0.72, 0.4, 0.46
    parts = []
    # planked body: three rows of boards on each face, a little uneven
    for row in range(3):
        y0 = 0.05 + row * (H - 0.05) / 3 + (H - 0.05) / 6
        jit = (0.004, -0.003, 0.002)[row]
        parts.append(box((W, D - 0.02 + jit, (H - 0.05) / 3 - 0.006), (0, 0, y0), wood, 0.006))
    parts.append(box((W - 0.04, D - 0.04, 0.03), (0, 0, 0.035), wood, 0.004))          # floor
    for sx in (-1, 1):                                                                   # end boards
        parts.append(box((0.03, D, H - 0.04), (sx * (W / 2 - 0.004), 0, 0.03 + (H - 0.04) / 2), wood, 0.006))
    for sx in (-1, 1):                                                                   # feet
        for sy in (-1, 1):
            parts.append(box((0.07, 0.07, 0.05), (sx * (W / 2 - 0.05), sy * (D / 2 - 0.05), 0.025), band, 0.008))
    for bx in (-W / 2 + 0.07, 0, W / 2 - 0.07):                                          # iron bands round the body
        parts.append(box((0.045, D + 0.012, 0.012), (bx, 0, H - 0.006), band, 0.003))
        for sy in (-1, 1):
            parts.append(box((0.045, 0.012, H - 0.04), (bx, sy * (D / 2 + 0.006), 0.02 + (H - 0.04) / 2), band, 0.003))
    for sx in (-1, 1):                                                                   # corner brackets
        for sy in (-1, 1):
            parts.append(box((0.08, 0.012, 0.08), (sx * (W / 2 - 0.035), sy * (D / 2 + 0.007), H - 0.05), band, 0.003))
            parts.append(box((0.08, 0.012, 0.08), (sx * (W / 2 - 0.035), sy * (D / 2 + 0.007), 0.08), band, 0.003))
    # the lock: a plate and a hanging padlock at the front
    parts.append(box((0.1, 0.014, 0.12), (0, -D / 2 - 0.012, H - 0.07), band, 0.004))
    parts.append(box((0.06, 0.03, 0.06), (0, -D / 2 - 0.03, H - 0.13), "gold" if rich else "iron", 0.008))
    lk = cyl(0.022, 0.012, (0, -D / 2 - 0.03, H - 0.085), "gold" if rich else "iron", rot=(math.pi / 2, 0, 0), verts=16)
    parts.append(lk)
    if rich:                                                                             # studs along the bands
        for bx in (-W / 2 + 0.07, 0, W / 2 - 0.07):
            for zz in (0.12, 0.22, 0.32):
                for sy in (-1, 1):
                    s = cyl(0.009, 0.01, (bx, sy * (D / 2 + 0.014), zz), "gold", rot=(math.pi / 2, 0, 0), verts=10)
                    parts.append(s)
    body = join(parts, "body")
    # the lid: a half barrel, banded, hinged at the back top edge
    lp = []
    R = D / 2
    for i in range(5):                                                                   # five staves
        a0 = math.pi * i / 5; a1 = math.pi * (i + 1) / 5; am = (a0 + a1) / 2
        w = 2 * R * math.sin((a1 - a0) / 2) + 0.004
        lp.append(box((W - 0.01, w, 0.026), (0, -math.cos(am) * (R - 0.013), H + math.sin(am) * (R - 0.013)), wood, 0.005,
                      rot=(math.pi / 2 - am, 0, 0)))
    for sx in (-1, 1):                                                                   # lid ends
        cyl(R, 0.03, (sx * (W / 2 - 0.004), 0, H), wood, rot=(0, math.pi / 2, 0), verts=24)
        e = bpy.context.active_object
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        bm = bmesh.new(); bm.from_mesh(e.data)   # keep only the half above the hinge line
        r = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, H), plane_no=(0, 0, 1), clear_inner=True)
        cut = [g for g in r["geom_cut"] if isinstance(g, bmesh.types.BMEdge)]
        if cut: bmesh.ops.edgeloop_fill(bm, edges=cut)
        bm.to_mesh(e.data); bm.free()
        lp.append(e)
    for bx in (-W / 2 + 0.07, 0, W / 2 - 0.07):                                          # lid bands
        for i in range(8):
            a0 = math.pi * i / 8; a1 = math.pi * (i + 1) / 8; am = (a0 + a1) / 2
            lp.append(box((0.045, 2 * (R + 0.006) * math.sin((a1 - a0) / 2) + 0.003, 0.012),
                          (bx, -math.cos(am) * (R + 0.006), H + math.sin(am) * (R + 0.006)), band, 0.002, rot=(math.pi / 2 - am, 0, 0)))
    lp.append(box((0.07, 0.014, 0.06), (0, -R - 0.012, H + 0.02), band, 0.004))           # hasp
    lid = join(lp, "lid")
    # cut away the lower half of the lid's end discs (they sit inside the body anyway): leave it, hidden
    # hinge pivot: put the lid's origin on the back top edge
    bpy.context.scene.cursor.location = (0, R, H)
    bpy.ops.object.select_all(action="DESELECT"); lid.select_set(True); bpy.context.view_layer.objects.active = lid
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    export(name)
    preview(name, (0, 0, 0.3), 1.7)


# ------------------------------------------------------------------ the Vault: a great strongbox on a stone plinth
def vault():
    reset()
    P = []
    P.append(box((1.6, 1.1, 0.16), (0, 0, 0.08), "stone", 0.02))
    P.append(box((1.5, 1.0, 0.06), (0, 0, 0.19), "stone", 0.015))
    W, D, H0, H1 = 1.3, 0.85, 0.22, 1.32
    P.append(box((W, D, H1 - H0), (0, 0, (H0 + H1) / 2), "steel", 0.03))
    for sx in (-1, 1):                                                                    # corner posts
        for sy in (-1, 1):
            P.append(box((0.09, 0.09, H1 - H0 + 0.04), (sx * (W / 2), sy * (D / 2), (H0 + H1) / 2), "iron", 0.012))
    for zz in (H0 + 0.12, H1 - 0.12):                                                     # belts of riveted iron
        P.append(box((W + 0.02, D + 0.02, 0.07), (0, 0, zz), "iron", 0.008))
        for i in range(9):
            xx = -W / 2 + 0.1 + i * (W - 0.2) / 8
            P.append(cyl(0.012, 0.012, (xx, -D / 2 - 0.016, zz), "iron", rot=(math.pi / 2, 0, 0), verts=10))
    # the door: a thick inset panel, a ring of rivets, hinges on the left, a wheel with six spokes
    dz = (H0 + H1) / 2
    P.append(box((0.9, 0.06, 0.78), (0.03, -D / 2 - 0.02, dz), "steel", 0.02))
    P.append(box((0.82, 0.02, 0.7), (0.03, -D / 2 - 0.055, dz), "iron", 0.01))
    for i in range(20):
        a = 2 * math.pi * i / 20
        P.append(cyl(0.011, 0.012, (0.03 + math.cos(a) * 0.33, -D / 2 - 0.07, dz + math.sin(a) * 0.3), "steel", rot=(math.pi / 2, 0, 0), verts=8))
    for zz in (dz - 0.25, dz + 0.25):
        P.append(cyl(0.035, 0.16, (-0.43, -D / 2 - 0.04, zz), "iron", verts=16))
    bpy.ops.mesh.primitive_torus_add(major_radius=0.17, minor_radius=0.018, location=(0.03, -D / 2 - 0.12, dz), rotation=(math.pi / 2, 0, 0))
    t = bpy.context.active_object; t.data.materials.append(mat("gold")); P.append(t)
    P.append(cyl(0.05, 0.06, (0.03, -D / 2 - 0.1, dz), "gold", rot=(math.pi / 2, 0, 0), verts=20))
    for i in range(6):
        a = 2 * math.pi * i / 6
        P.append(box((0.018, 0.018, 0.17), (0.03 + math.cos(a) * 0.085, -D / 2 - 0.12, dz + math.sin(a) * 0.085), "gold", 0.004, rot=(0, -a + math.pi / 2, 0)))
        P.append(cyl(0.022, 0.05, (0.03 + math.cos(a) * 0.19, -D / 2 - 0.135, dz + math.sin(a) * 0.19), "gold", rot=(math.pi / 2, 0, 0), verts=10))
    P.append(box((0.1, 0.03, 0.16), (0.36, -D / 2 - 0.07, dz), "gold", 0.01))           # keyhole plate
    P.append(box((W + 0.08, D + 0.08, 0.06), (0, 0, H1 + 0.03), "iron", 0.012))           # crown
    P.append(box((0.5, 0.06, 0.18), (0, -D / 2 - 0.0, H1 + 0.15), "gold", 0.02))          # crest plate (the sign goes on it)
    join(P, "vault")
    export("vault")
    preview("vault", (0, 0, 0.7), 3.2)


# ------------------------------------------------------------------ the magic anvil
def anvil():
    reset()
    P = []
    # a stump of dark stone with carved rings
    P.append(cyl(0.3, 0.36, (0, 0, 0.18), "stone", verts=10))
    P.append(cyl(0.32, 0.05, (0, 0, 0.03), "stone", verts=10))
    P.append(cyl(0.305, 0.03, (0, 0, 0.3), "glow", verts=10))                             # a glowing ring
    # the anvil: foot, waist, face, horn and heel
    P.append(box((0.5, 0.3, 0.08), (0, 0, 0.4), "iron", 0.02))
    P.append(cyl(0.12, 0.18, (0, 0, 0.53), "iron", verts=4, r2=0.085, rot=(0, 0, math.pi / 4)))
    P[-1].scale = (1.6, 0.9, 1)
    P.append(box((0.62, 0.2, 0.12), (0.02, 0, 0.68), "iron", 0.015))
    P.append(box((0.6, 0.2, 0.012), (0.02, 0, 0.746), "steel", 0.004))                    # the polished face
    P.append(cyl(0.085, 0.36, (-0.45, 0, 0.69), "iron", rot=(0, -math.pi / 2, 0), verts=20, r2=0.008))
    P[-1].scale = (1.0, 1.0, 1.0)
    P.append(box((0.14, 0.16, 0.08), (0.38, 0, 0.66), "iron", 0.012))                     # heel
    # rune channels down both sides of the anvil, glowing
    for sy in (-1, 1):
        for i in range(5):
            P.append(box((0.07 if i % 2 else 0.03, 0.006, 0.02 if i % 2 else 0.05), (-0.18 + i * 0.09, sy * 0.101, 0.68), "glow", 0.0))
        P.append(box((0.4, 0.006, 0.008), (0.0, sy * 0.101, 0.64), "glow", 0.0))
    join(P, "anvil")
    export("anvil_magic")
    preview("anvil_magic", (0, 0, 0.5), 2.0)


if os.environ.get("PROPS_ONLY", "") in ("", "small"):
    chest("chest_wood", "wood", "iron", False)
    chest("chest_rich", "darkwood", "gold", True)
    vault()
    anvil()
print("PROPS DONE")


# ------------------------------------------------------------------ carriages (front is -Y here, +Z in the game)
def wheel(name, x, y, r):
    P = []
    bpy.ops.mesh.primitive_torus_add(major_radius=r - 0.03, minor_radius=0.035, location=(x, y, r), rotation=(0, math.pi / 2, 0),
                                     major_segments=28, minor_segments=8)
    t = bpy.context.active_object; t.data.materials.append(mat("iron")); P.append(t)
    P.append(cyl(r - 0.05, 0.07, (x, y, r), "wood", rot=(0, math.pi / 2, 0), verts=28))   # felloe
    P[-1].scale = (1, 1, 1)
    inner = cyl(r - 0.1, 0.09, (x, y, r), "wood", rot=(0, math.pi / 2, 0), verts=28)
    # cut the inside of the felloe out so the spokes show
    bo = P[-1].modifiers.new("cut", "BOOLEAN"); bo.object = inner; bo.operation = "DIFFERENCE"
    bpy.context.view_layer.objects.active = P[-1]; bpy.ops.object.modifier_apply(modifier="cut")
    bpy.data.objects.remove(inner)
    P.append(cyl(0.075, 0.16, (x, y, r), "iron", rot=(0, math.pi / 2, 0), verts=16))       # hub
    for i in range(10):
        a = 2 * math.pi * i / 10
        P.append(box((0.03, 0.03, r - 0.12), (x, y + math.cos(a) * (r - 0.06) / 2, r + math.sin(a) * (r - 0.06) / 2), "wood", 0.006,
                     rot=(a - math.pi / 2, 0, 0)))
    w = join(P, name)
    bpy.context.scene.cursor.location = (x, y, r)
    bpy.ops.object.select_all(action="DESELECT"); w.select_set(True); bpy.context.view_layer.objects.active = w
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    return w


def undercarriage(P):
    for sx in (-1, 1):
        P.append(box((0.08, 2.5, 0.1), (sx * 0.38, -0.05, 0.52), "wood", 0.01))          # beams
    P.append(box((1.5, 0.08, 0.08), (0, 0.75, 0.48), "iron", 0.01))                     # rear axle
    P.append(box((1.5, 0.08, 0.08), (0, -0.85, 0.38), "iron", 0.01))                    # front axle
    # what the team pulls by: the pole between them, the splinter bar braced to the axle, and a swingletree behind each
    # animal. The "tug_*" spots are the swingletrees' ends (traces), "pole_tip" the pole's end (scripts/harness.gd)
    P.append(cyl(0.045, 2.24, (0, -1.96, 0.5), "wood", rot=(math.pi / 2 + 0.03, 0, 0), verts=12, r2=0.032))
    P.append(cyl(0.042, 0.14, (0, -3.02, 0.535), "iron", rot=(math.pi / 2, 0, 0), verts=12))
    spot("pole_tip", (0, -3.02, 0.535))
    P.append(box((1.2, 0.08, 0.07), (0, -1.36, 0.5), "wood", 0.012))
    P.append(box((0.16, 0.12, 0.1), (0, -1.36, 0.5), "iron", 0.01))
    k = 0
    for sx in (-1, 1):
        d = Vector((sx * 0.38, -0.85, 0.47)) - Vector((sx * 0.5, -1.36, 0.49))
        P.append(cyl(0.014, d.length, (sx * 0.44, -1.105, 0.48), "iron", rot=d.to_track_quat("Z", "Y").to_euler(), verts=8))
        P.append(box((0.03, 0.12, 0.03), (sx * 0.36, -1.44, 0.5), "iron", 0.0))
        P.append(cyl(0.024, 0.46, (sx * 0.36, -1.5, 0.5), "wood", rot=(0, math.pi / 2, 0), verts=10))
        for se in (-1, 1):
            P.append(cyl(0.03, 0.03, (sx * 0.36 + se * 0.22, -1.5, 0.5), "iron", rot=(0, math.pi / 2, 0), verts=10))
            P.append(box((0.018, 0.06, 0.018), (sx * 0.36 + se * 0.22, -1.54, 0.5), "iron", 0.0))
            spot("tug_%d" % k, (sx * 0.36 + se * 0.22, -1.57, 0.5)); k += 1


def rein_rail(P, y, z, foot):
    """a low iron rail before the driver, the reins drawn through its two rings ("rein_*" spots); foot: how far down its posts go"""
    P.append(cyl(0.014, 0.5, (0, y, z), "iron", rot=(0, math.pi / 2, 0), verts=8))
    for i, sx in enumerate((-1, 1)):
        P.append(cyl(0.012, foot, (sx * 0.24, y, z - foot / 2), "iron", verts=8))
        bpy.ops.mesh.primitive_torus_add(major_radius=0.026, minor_radius=0.006, location=(sx * 0.1, y, z + 0.034), rotation=(math.pi / 2, 0, 0), major_segments=14, minor_segments=6)
        r = bpy.context.active_object; r.data.materials.append(mat("iron")); P.append(r)
        spot("rein_%d" % i, (sx * 0.1, y, z + 0.034))
    for sx in (-1, 1):                                                                   # leaf springs
        P.append(box((0.07, 0.5, 0.04), (sx * 0.38, 0.75, 0.6), "iron", 0.01, rot=(0.0, 0, 0)))
        P.append(box((0.07, 0.4, 0.04), (sx * 0.38, -0.85, 0.5), "iron", 0.01))


def wheels4():
    for nm, x, y, r in [("wheel_rl", -0.72, 0.75, 0.48), ("wheel_rr", 0.72, 0.75, 0.48), ("wheel_fl", -0.72, -0.85, 0.38), ("wheel_fr", 0.72, -0.85, 0.38)]:
        wheel(nm, x, y, r)


def coach():
    reset()
    P = []
    undercarriage(P)
    P.append(box((1.24, 1.5, 0.1), (0, 0.2, 0.66), "wood", 0.02))                       # floor
    P.append(box((1.2, 1.46, 0.95), (0, 0.2, 1.18), "darkwood", 0.04))                  # the cabin
    for sx in (-1, 1):
        P.append(box((0.04, 0.6, 0.85), (sx * 0.61, 0.2, 1.16), "darkwood", 0.01))      # door
        P.append(box((0.05, 0.62, 0.04), (sx * 0.62, 0.2, 1.6), "gold", 0.005))         # door trim
        P.append(box((0.05, 0.62, 0.04), (sx * 0.62, 0.2, 0.74), "gold", 0.005))
        for yy in (-0.11, 0.51):
            P.append(box((0.05, 0.04, 0.9), (sx * 0.62, yy, 1.17), "gold", 0.005))
        P.append(box((0.03, 0.42, 0.3), (sx * 0.625, 0.2, 1.36), "glass", 0.0))          # window
        P.append(box((0.04, 0.03, 0.3), (sx * 0.63, 0.2, 1.36), "gold", 0.0))           # window bar
        P.append(cyl(0.018, 0.04, (sx * 0.64, 0.42, 1.1), "gold", rot=(0, math.pi / 2, 0), verts=10))   # handle
        P.append(box((0.22, 0.3, 0.03), (sx * 0.73, 0.2, 0.55), "iron", 0.005))        # step
        for yy in (-0.42, 0.82):                                                         # small rear/front windows
            P.append(box((0.03, 0.22, 0.24), (sx * 0.605, yy + (0.08 if yy > 0 else -0.04), 1.36), "glass", 0.0))
    # a curved roof with a rail for luggage
    bpy.ops.mesh.primitive_cylinder_add(radius=0.68, depth=1.6, location=(0, 0.2, 1.42), rotation=(math.pi / 2, 0, 0), vertices=32)
    roof = bpy.context.active_object; roof.scale = (1.0, 0.32, 1.0); roof.data.materials.append(mat("darkwood"))
    bm = bmesh.new(); bm.from_mesh(roof.data)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    P.append(roof)
    P.append(box((1.3, 1.6, 0.04), (0, 0.2, 1.66), "gold", 0.01))                       # roof edge
    for sx in (-1, 1):
        P.append(box((0.03, 1.2, 0.03), (sx * 0.5, 0.2, 1.9), "iron", 0.0))             # luggage rail
        for yy in (-0.35, 0.2, 0.75):
            P.append(box((0.03, 0.03, 0.14), (sx * 0.5, yy, 1.83), "iron", 0.0))
    P.append(box((0.7, 0.45, 0.25), (0.05, 0.35, 1.95), "canvas", 0.04))                # a bundle on the roof
    # the driver's box at the front, and lanterns
    P.append(box((1.1, 0.35, 0.1), (0, -0.75, 1.45), "wood", 0.02))
    P.append(box((1.1, 0.08, 0.35), (0, -0.6, 1.6), "wood", 0.02))
    P.append(box((1.0, 0.3, 0.05), (0, -1.05, 1.0), "wood", 0.01, rot=(0.5, 0, 0)))     # footboard
    for sx in (-1, 1):
        P.append(box((0.04, 0.04, 0.5), (sx * 0.55, -0.6, 1.25), "iron", 0.0))
        lantern(P, sx * 0.72, -0.62, 1.42, 0.62, "flame_%d" % (sx > 0), (sx * 0.53, -0.62, 0))
    rein_rail(P, -1.2, 1.3, 0.24)
    # a boot at the back for trunks
    P.append(box((1.1, 0.35, 0.4), (0, 1.08, 0.9), "darkwood", 0.03))
    P.append(box((1.12, 0.37, 0.04), (0, 1.08, 1.1), "iron", 0.005))
    join(P, "coach_body")
    wheels4()
    export("coach_v2")
    preview("coach_v2", (0, 0, 1.0), 5.0)


def wagon(name, canvas):
    reset()
    P = []
    undercarriage(P)
    P.append(box((1.3, 2.3, 0.08), (0, 0.0, 0.66), "wood", 0.01))                       # bed
    for sx in (-1, 1):                                                                   # sideboards, two planks, stakes
        for zz in (0.8, 0.98):
            P.append(box((0.05, 2.3, 0.16), (sx * 0.64, 0.0, zz), "wood", 0.008))
        for yy in (-1.05, -0.35, 0.35, 1.05):
            P.append(box((0.07, 0.07, 0.5), (sx * 0.67, yy, 0.88), "darkwood", 0.008))
    P.append(box((1.3, 0.05, 0.34), (0, 1.15, 0.88), "wood", 0.008))                    # tailboard
    P.append(box((1.3, 0.05, 0.34), (0, -1.15, 0.88), "wood", 0.008))
    P.append(box((1.1, 0.3, 0.08), (0, -0.95, 1.2), "wood", 0.015))                     # bench
    P.append(box((1.1, 0.06, 0.3), (0, -0.8, 1.35), "wood", 0.015))
    rein_rail(P, -1.2, 1.2, 0.3)
    if canvas:
        for yy in (-0.9, -0.3, 0.3, 0.9):                                               # hoops
            bpy.ops.mesh.primitive_torus_add(major_radius=0.66, minor_radius=0.025, location=(0, yy, 1.05), rotation=(math.pi / 2, 0, 0),
                                             major_segments=32, minor_segments=6)
            t = bpy.context.active_object; t.data.materials.append(mat("darkwood")); t.scale = (1, 1, 1.25)
            P.append(t)
        bpy.ops.mesh.primitive_cylinder_add(radius=0.7, depth=2.2, location=(0, 0, 1.05), rotation=(math.pi / 2, 0, 0), vertices=32)
        c = bpy.context.active_object; c.scale = (1, 1.25, 1); c.data.materials.append(mat("canvas"))
        bpy.ops.object.transform_apply(scale=True)
        bm = bmesh.new(); bm.from_mesh(c.data)
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 1.0), plane_no=(0, 0, 1), clear_inner=True)
        # sag the canvas a little between the hoops
        for v in bm.verts:
            ph = math.cos((v.co.y + 0.9) / 0.6 * math.pi)
            k = 1.0 - 0.025 * (1 - ph) / 2
            v.co.x *= k; v.co.z = 1.0 + (v.co.z - 1.0) * k
        bm.to_mesh(c.data); bm.free()
        sol = c.modifiers.new("s", "SOLIDIFY"); sol.thickness = 0.02
        P.append(c)
    else:
        P.append(box((0.5, 0.5, 0.35), (-0.3, 0.4, 0.88), "canvas", 0.08))               # sacks and a crate
        P.append(box((0.45, 0.45, 0.3), (0.25, 0.6, 0.86), "canvas", 0.08))
        P.append(box((0.5, 0.5, 0.45), (0.2, -0.2, 0.93), "wood", 0.02))
        P.append(cyl(0.2, 0.5, (-0.3, -0.35, 0.95), "darkwood", verts=16))
    join(P, name + "_body")
    wheels4()
    export(name)
    preview(name, (0, 0, 1.0), 5.0)


if os.environ.get("PROPS_ONLY", "") in ("", "carriages"):
    coach(); wagon("wagon_v2", False); wagon("caravan_v2", True)
print("CARRIAGES DONE")


# ------------------------------------------------------------------ what the team wears (scripts/harness.gd): a horse collar with its hames, in the
# horse model's own metres, round the neck's root, standing in the plane the game turns onto the neck bone (Z up, front -Y); an ox yoke for two,
# in the game's metres, its beam's underside at z = 0
def ring_path(pts, r, m, name="r"):
    """a round tube along a closed run of points"""
    cu = bpy.data.curves.new(name, "CURVE"); cu.dimensions = "3D"; cu.bevel_depth = r; cu.bevel_resolution = 3
    sp = cu.splines.new("POLY"); sp.points.add(len(pts) - 1); sp.use_cyclic_u = True
    for i, p in enumerate(pts): sp.points[i].co = (p[0], p[1], p[2], 1.0)
    o = bpy.data.objects.new(name, cu); bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o; bpy.ops.object.select_all(action="DESELECT"); o.select_set(True)
    bpy.ops.object.convert(target="MESH"); o = bpy.context.active_object
    o.data.materials.clear(); o.data.materials.append(mat(m))
    return o


def collar():
    reset()
    P = []
    egg = lambda a, k, y: (math.sin(a) * (0.225 + k) * (1.0 + 0.1 * math.cos(a) * -1), y, (math.cos(a) * (0.225 + k) if math.cos(a) > 0 else math.cos(a) * (0.27 + k)))
    N = 28
    P.append(ring_path([egg(i / N * math.tau, 0.03, 0.0) for i in range(N)], 0.055, "leather"))      # the padded roll
    P.append(ring_path([egg(i / N * math.tau, 0.055, -0.045) for i in range(N)], 0.03, "leather"))    # the rim before it
    for sx in (-1, 1):                                                                              # the hames: a curved iron either side, a knob on top
        for i in range(9):
            a0 = sx * (0.12 + i * 0.29); a1 = sx * (0.12 + (i + 1) * 0.29)
            p0 = Vector(egg(a0, 0.088, -0.03)); p1 = Vector(egg(a1, 0.088, -0.03)); d = p1 - p0
            P.append(cyl(0.017, d.length + 0.012, (p0 + p1) / 2, "iron", rot=d.to_track_quat("Z", "Y").to_euler(), verts=8))
        t = Vector(egg(sx * 0.12, 0.088, -0.03))
        P.append(cyl(0.014, 0.1, t + Vector((sx * 0.012, 0, 0.05)), "iron", rot=(0, sx * 0.2, 0), verts=8))
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.028, location=t + Vector((sx * 0.022, 0, 0.11)), segments=10, ring_count=8)
        P.append(bpy.context.active_object); P[-1].data.materials.append(mat("gold"))
        for nm, a, r in (("terret", 0.62, 0.03), ("tug", 1.95, 0.035)):                             # the rein's ring up top, the trace's low on the side
            q = Vector(egg(sx * a, 0.088, -0.03)); out = Vector((q.x, 0, q.z)).normalized()
            q += out * (r + 0.006)
            bpy.ops.mesh.primitive_torus_add(major_radius=r, minor_radius=0.008, location=q, rotation=(math.pi / 2, 0, 0), major_segments=14, minor_segments=6)
            P.append(bpy.context.active_object); P[-1].data.materials.append(mat("iron"))
            spot("%s_%d" % (nm, sx > 0), q)
    spot("breast", Vector(egg(math.pi, 0.1, -0.03)))
    P.append(box((0.12, 0.05, 0.05), Vector(egg(math.pi, 0.088, -0.03)), "leather", 0.01))           # the strap that shuts it
    join(P, "collar")
    export("harness_collar"); preview("harness_collar", (0, 0, 0), 1.4)


def yoke():
    reset()
    P = []
    P.append(cyl(0.042, 1.2, (0, 0, 0.045), "wood", rot=(0, math.pi / 2, 0), verts=14))
    for sx in (-1, 1):
        P.append(cyl(0.058, 0.32, (sx * 0.38, 0, 0.055), "wood", rot=(0, math.pi / 2, 0), verts=14))      # thicker over each neck
        P.append(cyl(0.05, 0.03, (sx * 0.6, 0, 0.045), "iron", rot=(0, math.pi / 2, 0), verts=14))
        for i in range(12):                                                                             # the bow: a bent rod down round the neck
            f = lambda k: Vector((sx * 0.38 + math.cos(k / 12 * math.pi) * 0.155, 0, 0.02 - math.sin(k / 12 * math.pi) * 0.32))
            p0 = f(i); p1 = f(i + 1); d = p1 - p0
            P.append(cyl(0.014, d.length + 0.01, (p0 + p1) / 2, "wood", rot=d.to_track_quat("Z", "Y").to_euler(), verts=8))
        for se in (-1, 1):
            P.append(cyl(0.012, 0.07, (sx * 0.38 + se * 0.155, 0, 0.12), "iron", verts=8))
            spot("tug_%d" % ((sx > 0) * 2 + (se > 0)), (sx * 0.38 + se * 0.16, 0, -0.06))
        bpy.ops.mesh.primitive_torus_add(major_radius=0.026, minor_radius=0.006, location=(sx * 0.38, 0, 0.135), rotation=(math.pi / 2, 0, 0), major_segments=14, minor_segments=6)
        P.append(bpy.context.active_object); P[-1].data.materials.append(mat("iron"))
        spot("terret_%d" % (sx > 0), (sx * 0.38, 0, 0.135))
    bpy.ops.mesh.primitive_torus_add(major_radius=0.05, minor_radius=0.011, location=(0, 0, -0.03), rotation=(0, math.pi / 2, 0), major_segments=18, minor_segments=6)
    P.append(bpy.context.active_object); P[-1].data.materials.append(mat("iron"))                       # the ring the pole hangs in
    spot("pole_ring", (0, 0, -0.08))
    join(P, "yoke")
    export("harness_yoke"); preview("harness_yoke", (0, 0, 0), 1.8)


def neck_bar():
    """the horses' bar across the pole's end, a strap from it up to each collar (straps drawn by the game)"""
    reset()
    P = [cyl(0.022, 0.86, (0, 0, 0), "wood", rot=(0, math.pi / 2, 0), verts=12)]
    P.append(box((0.07, 0.1, 0.07), (0, 0, 0), "iron", 0.01))
    for i, sx in enumerate((-1, 1)):
        P.append(cyl(0.028, 0.03, (sx * 0.42, 0, 0), "iron", rot=(0, math.pi / 2, 0), verts=12))
        P.append(cyl(0.027, 0.03, (sx * 0.36, 0, 0), "iron", rot=(0, math.pi / 2, 0), verts=12))
        spot("bar_%d" % i, (sx * 0.36, 0, 0))
    join(P, "neck_bar")
    export("harness_bar"); preview("harness_bar", (0, 0, 0), 1.4)


if os.environ.get("PROPS_ONLY", "") in ("", "harness"):
    collar(); yoke(); neck_bar()
print("HARNESS DONE")


# ------------------------------------------------------------------ waystone: a carved standing stone (replaces the settlement portals)
def waystone():
    reset()
    P = []
    # a stepped plinth of two worn slabs
    P.append(box((1.5, 1.5, 0.22), (0, 0, 0.11), "stone", 0.05))
    P.append(box((1.1, 1.1, 0.2), (0, 0, 0.32), "stone", 0.05))
    # the stone: a tapered, slightly bent slab, roughened
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 1.55))
    s = bpy.context.active_object; s.scale = (0.62, 0.36, 2.3); bpy.ops.object.transform_apply(scale=True)
    bm = bmesh.new(); bm.from_mesh(s.data)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=5, use_grid_fill=True)
    for v in bm.verts:
        t = (v.co.z - 0.4) / 2.3                         # 0 at the foot, 1 at the top
        k = 1.0 - 0.28 * t
        v.co.x *= k; v.co.y *= k * (1.0 - 0.1 * t)
        v.co.x += 0.06 * math.sin(t * 2.4)              # a little lean
        if t > 0.92:                                      # a rounded crown
            v.co.z -= (abs(v.co.x) / 0.3) ** 2 * 0.18
    bm.to_mesh(s.data); bm.free()
    d = s.modifiers.new("d", "DISPLACE")
    tx = bpy.data.textures.new("ws_n", "CLOUDS"); tx.noise_scale = 0.35; d.texture = tx; d.strength = 0.025
    bv = s.modifiers.new("b", "BEVEL"); bv.width = 0.03; bv.segments = 2
    s.data.materials.append(mat("stone"))
    P.append(s)
    # rune channels on both faces: little strips standing just proud of the stone, glowing
    import random
    rr = random.Random(7)
    for face in (-1, 1):
        y0 = face * 0.165
        z = 0.95
        for row in range(6):
            w = 0.34 - row * 0.03
            tt = (z - 0.4) / 2.3
            surf = 0.18 * (1.0 - 0.28 * tt) * (1.0 - 0.1 * tt) + 0.03     # the face of the tapered stone, plus a little
            xs = 0.06 * math.sin(tt * 2.4)
            n = rr.randint(2, 3)
            for i in range(n):
                cx = (i - (n - 1) / 2) * (w / n) * 1.3 * (1.0 - 0.28 * tt) + xs
                h = rr.uniform(0.14, 0.2)
                P.append(box((0.022, 0.02, h), (cx, face * surf, z), "glow", 0.0, rot=(0, rr.choice((0, 0.5, -0.5)), 0)))
                if rr.random() < 0.7:
                    P.append(box((0.022, 0.02, h * 0.55), (cx + 0.035, face * surf, z + rr.uniform(-0.04, 0.04)), "glow", 0.0,
                                 rot=(0, rr.choice((0.8, -0.8, 1.57)), 0)))
            z += 0.27
        # a ring cut near the top, the waystone's mark
        bpy.ops.mesh.primitive_torus_add(major_radius=0.11, minor_radius=0.012, location=(0.06 * math.sin(2.4 * 0.93), face * (0.18 * 0.74 * 0.9 + 0.03), 2.55), rotation=(math.pi / 2, 0, 0),
                                         major_segments=24, minor_segments=6)
        t2 = bpy.context.active_object; t2.data.materials.append(mat("glow")); P.append(t2)
    # stones heaped at the foot
    for i in range(7):
        a = i / 7 * math.tau + 0.3
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=rr.uniform(0.09, 0.16), location=(math.cos(a) * 0.68, math.sin(a) * 0.68, 0.44))
        c = bpy.context.active_object; c.scale = (1, 1, 0.65); c.data.materials.append(mat("stone")); P.append(c)
    join(P, "waystone")
    export("waystone")
    preview("waystone", (0, 0, 1.4), 5.0)


if os.environ.get("PROPS_ONLY", "") in ("", "waystone"):
    waystone()
print("WAYSTONE DONE")


# ------------------------------------------------------------------ Aldmoor's West Gate: a gatehouse with two towers and double doors
# (+X is the town side; the doors are their own objects, "door_l"/"door_r", hinged at the passage's sides)
def hinge_origin(o, at):
    bpy.context.scene.cursor.location = at
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")


def gatehouse():
    reset()
    P = []
    W2, H0 = 1.5, 3.0                                   # half the passage width; where the arch starts
    # the arch block over the passage
    blk = box((1.4, 3.4, 6.4), (0, 0, 3.2), "stone", 0.02)
    hole = box((3.0, 2 * W2, H0 + 0.01), (0, 0, H0 / 2 - 0.01), "stone", 0.0)
    arc = cyl(W2, 3.0, (0, 0, H0), "stone", rot=(0, math.pi / 2, 0), verts=32)
    for cutter in (hole, arc):
        bo = blk.modifiers.new("cut", "BOOLEAN"); bo.object = cutter; bo.operation = "DIFFERENCE"
        bpy.context.view_layer.objects.active = blk; bpy.ops.object.modifier_apply(modifier="cut")
        bpy.data.objects.remove(cutter)
    P.append(blk)
    # voussoirs round the arch on both faces, and a keystone
    for fx in (-0.72, 0.72):
        for i in range(13):
            a = math.pi * i / 12
            r = W2 + 0.2
            P.append(box((0.1, 0.24, 0.42), (fx, math.cos(a) * r, H0 + math.sin(a) * r), "stone", 0.015, rot=(a - math.pi / 2, 0, 0)))
        P.append(box((0.14, 0.34, 0.5), (fx, 0, H0 + W2 + 0.24), "stone", 0.02))
        P.append(box((0.12, 3.6, 0.18), (fx, 0, 5.2), "stone", 0.02))           # a string course
    # a fixed lunette of timber and iron fills the arch above the doors
    lun = cyl(W2 - 0.02, 0.1, (0.3, 0, H0), "darkwood", rot=(0, math.pi / 2, 0), verts=32)
    bm = bmesh.new(); bm.from_mesh(lun.data)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, H0), plane_no=(0, 0, 1), clear_inner=True)
    bm.to_mesh(lun.data); bm.free(); P.append(lun)
    for i in range(5):
        a = math.pi * (i + 1) / 6
        P.append(box((0.04, 0.03, W2 - 0.05), (0.36, math.cos(a) * (W2 / 2), H0 + math.sin(a) * (W2 / 2)), "iron", 0.0, rot=(a - math.pi / 2, 0, 0)))
    P.append(box((0.05, 2 * W2, 0.12), (0.36, 0, H0 + 0.03), "iron", 0.0))
    # two towers
    for sy in (-1, 1):
        ty = sy * 2.6
        P.append(box((1.9, 2.0, 7.4), (0, ty, 3.7), "stone", 0.03))
        P.append(box((2.1, 2.2, 0.5), (0, ty, 0.25), "stone", 0.03))             # a battered foot
        P.append(box((2.15, 2.25, 0.25), (0, ty, 7.0), "stone", 0.02))           # corbel course
        for cx in (-0.85, 0.85):                                                 # merlons
            for cy in (-0.85, 0.0, 0.85):
                if cx != 0 or cy != 0:
                    P.append(box((0.45, 0.5, 0.6), (cx, ty + cy, 7.45), "stone", 0.02))
        for cy in (-0.85, 0.85):
            P.append(box((0.45, 0.5, 0.6), (0, ty + cy, 7.45), "stone", 0.02))
        for z in (2.6, 4.8):                                                     # arrow slits
            for fx in (-0.96, 0.96):
                P.append(box((0.05, 0.12, 0.7), (fx, ty, z), "darkwood", 0.0))
        # a torch bracket on the town side
        P.append(box((0.3, 0.06, 0.06), (1.1, sy * 1.75, 3.1), "iron", 0.0))
        P.append(cyl(0.06, 0.3, (1.22, sy * 1.75, 3.25), "darkwood", verts=8))
        spot("flame_%d" % (sy > 0), (1.22, sy * 1.75, 3.42), 2.0)
    # merlons over the arch
    for cy in (-1.2, -0.4, 0.4, 1.2):
        for fx in (-0.5, 0.5):
            P.append(box((0.4, 0.45, 0.6), (fx, cy, 6.7), "stone", 0.02))
    # the plaque's board over the arch on the town side (the game writes on it)
    P.append(box((0.08, 2.2, 0.5), (0.76, 0, 5.55), "darkwood", 0.02))
    P.append(box((0.06, 2.3, 0.06), (0.8, 0, 5.83), "iron", 0.0))
    P.append(box((0.06, 2.3, 0.06), (0.8, 0, 5.27), "iron", 0.0))
    join(P, "gatehouse")
    # the double doors, each its own object, hinged at the passage's sides, set back toward the town face
    for nm, sy in (("door_l", 1), ("door_r", -1)):
        D = []
        D.append(box((0.12, W2 - 0.02, H0 - 0.04), (0.3, sy * W2 / 2, H0 / 2), "darkwood", 0.01))
        for k in range(5):                                                       # plank seams
            D.append(box((0.03, 0.02, H0 - 0.1), (0.37, sy * (0.1 + k * 0.29), H0 / 2), "wood", 0.0))
        for z in (0.5, 1.5, 2.5):                                                # iron straps with studs
            D.append(box((0.04, W2 - 0.1, 0.1), (0.38, sy * W2 / 2, z), "iron", 0.005))
            for k in range(5):
                D.append(box((0.04, 0.04, 0.04), (0.41, sy * (0.15 + k * 0.28), z), "iron", 0.0))
        bpy.ops.mesh.primitive_torus_add(major_radius=0.1, minor_radius=0.015, location=(0.42, sy * 0.25, 1.3), rotation=(0, math.pi / 2, 0),
                                         major_segments=16, minor_segments=6)
        rg = bpy.context.active_object; rg.data.materials.append(mat("iron")); D.append(rg)
        d = join(D, nm)
        hinge_origin(d, (0.3, sy * W2, 0))
    export("gatehouse")
    preview("gatehouse", (0, 0, 3.2), 13.0)


if os.environ.get("PROPS_ONLY", "") in ("", "gatehouse"):
    gatehouse()
print("GATEHOUSE DONE")


# ------------------------------------------------------------------ Castle Aldmoor's entrance: columns, a pointed arch, a pediment, double doors
# (front is +Y here, the castle wall's face is y=0; doors "door_l"/"door_r" hinged at x=-1.2/+1.2, opening outward)
def pointed_arch_shape(w, h_spring, h_top, steps=16):
    """points round a pointed (two-centred) arch, from the left spring up to the apex and down to the right"""
    pts = []
    r = w                                              # equilateral arch: each arc's radius is the opening's width
    for side in (-1, 1):
        cxo = -side * (r - w / 2)                      # the centre for this side's arc
        seg = []
        for i in range(steps + 1):
            # from the spring (angle 0 / pi) up to where the two arcs meet
            a0 = 0.0
            a1 = math.acos((0 - cxo) / r) if side == 1 else math.acos((0 - cxo) / r)
            t = i / steps
            if side == -1:
                a = math.pi - t * (math.pi - math.acos((0 - cxo) / r))
            else:
                a = t * math.acos((0 - cxo) / r)
            seg.append((cxo + math.cos(a) * r, h_spring + math.sin(a) * r * (h_top - h_spring) / (r * math.sin(math.acos((0 - cxo) / r)))))
        pts.append(seg)
    return pts[0] + list(reversed(pts[1]))


def castle_doors():
    reset()
    P = []
    W, HS, HT = 2.4, 2.9, 4.1                         # opening width, where the arch springs, its apex
    arch = pointed_arch_shape(W, HS, HT)
    # an arched frame of stones following the arch, standing proud of the wall
    for i in range(len(arch) - 1):
        (x0, z0), (x1, z1) = arch[i], arch[i + 1]
        mx, mz = (x0 + x1) / 2, (z0 + z1) / 2
        L = math.hypot(x1 - x0, z1 - z0)
        nx, nz = mx, mz - HS                             # outward-ish from the opening
        n = math.hypot(nx, nz) or 1.0
        a = math.atan2(z1 - z0, x1 - x0)
        P.append(box((L + 0.02, 0.32, 0.36), (mx + nx / n * 0.16, 0.16, mz + nz / n * 0.16), "stone", 0.015, rot=(0, -a, 0)))
    for sx in (-1, 1):                                   # jambs
        P.append(box((0.36, 0.32, HS), (sx * (W / 2 + 0.16), 0.16, HS / 2), "stone", 0.015))
    # a fixed tympanum of dark wood in the arch's point, with a gold sun of Aldmoor
    bm = bmesh.new()
    vs = [bm.verts.new((x, 0.06, z)) for (x, z) in arch]
    bm.faces.new(vs)
    me = bpy.data.meshes.new("tym"); bm.to_mesh(me); bm.free()
    ty = bpy.data.objects.new("tym", me); bpy.context.scene.collection.objects.link(ty); ty.data.materials.append(mat("darkwood"))
    sol = ty.modifiers.new("s", "SOLIDIFY"); sol.thickness = 0.08
    P.append(ty)
    P.append(cyl(0.22, 0.05, (0, 0.11, (HS + HT) / 2 + 0.05), "gold", rot=(math.pi / 2, 0, 0), verts=24))
    for i in range(12):
        a = i / 12 * math.tau
        P.append(box((0.05, 0.04, 0.16), (math.cos(a) * 0.3, 0.11, (HS + HT) / 2 + 0.05 + math.sin(a) * 0.3), "gold", 0.0, rot=(0, -a + math.pi / 2, 0)))
    P.append(box((W, 0.1, 0.1), (0, 0.1, HS), "iron", 0.0))     # the transom
    # columns either side: base, shaft, capital
    for sx in (-1, 1):
        for cx in (sx * 1.75, sx * 2.35):
            P.append(box((0.6, 0.6, 0.3), (cx, 0.45, 0.15), "stone", 0.02))
            P.append(cyl(0.2, 3.9, (cx, 0.45, 2.25), "stone", verts=20))
            P.append(cyl(0.24, 0.12, (cx, 0.45, 0.36), "stone", verts=20))
            P.append(cyl(0.2, 0.25, (cx, 0.45, 4.3), "stone", verts=20, r2=0.3))
            P.append(box((0.62, 0.62, 0.16), (cx, 0.45, 4.5), "stone", 0.02))
    # entablature and a pediment over it all
    P.append(box((5.6, 0.8, 0.45), (0, 0.4, 4.8), "stone", 0.03))
    P.append(box((5.8, 0.85, 0.12), (0, 0.42, 5.08), "stone", 0.02))
    bm = bmesh.new()
    vs = [bm.verts.new(p) for p in ((-2.8, 0.75, 5.14), (2.8, 0.75, 5.14), (0, 0.75, 6.3))]
    bm.faces.new(vs); me = bpy.data.meshes.new("ped"); bm.to_mesh(me); bm.free()
    pd = bpy.data.objects.new("ped", me); bpy.context.scene.collection.objects.link(pd); pd.data.materials.append(mat("stone"))
    sol = pd.modifiers.new("s", "SOLIDIFY"); sol.thickness = 0.7
    P.append(pd)
    for sx in (-1, 1):                                   # the pediment's raking cornice
        a = math.atan2(1.16, 2.8)
        P.append(box((3.1, 0.9, 0.12), (sx * 1.4, 0.43, 5.72), "stone", 0.02, rot=(0, sx * a, 0)))
    P.append(cyl(0.34, 0.08, (0, 0.8, 5.6), "gold", rot=(math.pi / 2, 0, 0), verts=24))      # a crest in the pediment
    P.append(box((0.14, 0.05, 0.42), (0, 0.85, 5.6), "darkwood", 0.0))
    P.append(box((0.42, 0.05, 0.14), (0, 0.85, 5.66), "darkwood", 0.0))
    # two low steps up to it
    P.append(box((5.4, 1.3, 0.08), (0, 0.65, 0.04), "stone", 0.01))
    P.append(box((4.6, 0.8, 0.16), (0, 0.4, 0.08), "stone", 0.01))
    # a lantern on an iron arm between each pair of columns
    for i, sx in enumerate((-1, 1)):
        lantern(P, sx * 2.05, 0.92, 3.05, 1.35, "flame_%d" % i, (sx * 2.05, 0.03, 0))
    join(P, "castle_entry")
    # the double doors: tall, studded, with iron strap hinges and ring pulls
    for nm, sx in (("door_l", -1), ("door_r", 1)):
        D = []
        D.append(box((W / 2 - 0.02, 0.12, HS - 0.02), (sx * W / 4, 0.12, HS / 2), "darkwood", 0.01))
        for k in range(4):
            D.append(box((0.02, 0.03, HS - 0.1), (sx * (0.15 + k * 0.28), 0.19, HS / 2), "wood", 0.0))
        for z in (0.45, 1.45, 2.45):
            D.append(box((W / 2 - 0.2, 0.03, 0.12), (sx * (W / 4 + 0.08), 0.2, z), "iron", 0.005))
            D.append(cyl(0.07, 0.03, (sx * (W / 2 - 0.12), 0.2, z), "iron", rot=(math.pi / 2, 0, 0), verts=12))   # the strap's curl
        for z in (0.9, 1.95):
            for k in range(4):
                D.append(box((0.04, 0.04, 0.04), (sx * (0.12 + k * 0.27), 0.21, z), "gold", 0.0))
        bpy.ops.mesh.primitive_torus_add(major_radius=0.11, minor_radius=0.018, location=(sx * 0.22, 0.24, 1.25), rotation=(math.pi / 2, 0, 0),
                                         major_segments=16, minor_segments=6)
        rg = bpy.context.active_object; rg.data.materials.append(mat("gold")); D.append(rg)
        d = join(D, nm)
        hinge_origin(d, (sx * W / 2, 0.12, 0))
    export("castle_doors")
    preview("castle_doors", (0, 0, 3.0), 11.0)


if os.environ.get("PROPS_ONLY", "") in ("", "castle"):
    castle_doors()
print("CASTLE DOORS DONE")


# ------------------------------------------------------------------ smaller double doors for a doorway in a wall (owner, 21 Dec 2026:
# "I want to be able to walk through the double doors without touching buttons"). Same build as the castle's at a smaller
# size: front is +Y, the wall's face is y=0, the opening is W wide and HS high (the game cuts it out of the wall behind and
# builds a passage there), doors "door_l"/"door_r" hinged at x=-W/2/+W/2.
#   hall_doors: a pointed stone arch with a dark-wood tympanum, for the halls in the town wall and inside the castle
#   house_doors: a timber frame and planked leaves, for homes and shops
def wall_doors(name, W, HS, HT, kind):
    reset()
    P = []
    if kind == "stone":
        arch = pointed_arch_shape(W, HS, HT)
        for i in range(len(arch) - 1):
            (x0, z0), (x1, z1) = arch[i], arch[i + 1]
            mx, mz = (x0 + x1) / 2, (z0 + z1) / 2
            L = math.hypot(x1 - x0, z1 - z0)
            nx, nz = mx, mz - HS
            n = math.hypot(nx, nz) or 1.0
            a = math.atan2(z1 - z0, x1 - x0)
            P.append(box((L + 0.02, 0.26, 0.28), (mx + nx / n * 0.13, 0.12, mz + nz / n * 0.13), "stone", 0.012, rot=(0, -a, 0)))
        for sx in (-1, 1):                                   # jambs, on a small base, with an impost block where the arch springs
            P.append(box((0.28, 0.26, HS), (sx * (W / 2 + 0.13), 0.12, HS / 2), "stone", 0.012))
            P.append(box((0.36, 0.32, 0.22), (sx * (W / 2 + 0.13), 0.15, 0.11), "stone", 0.015))
            P.append(box((0.36, 0.32, 0.12), (sx * (W / 2 + 0.13), 0.15, HS), "stone", 0.015))
        P.append(box((0.22, 0.3, 0.34), (0, 0.14, HT + 0.14), "stone", 0.02))        # the keystone
        bm = bmesh.new()
        vs = [bm.verts.new((x, 0.05, z)) for (x, z) in arch]
        bm.faces.new(vs)
        me = bpy.data.meshes.new("tym"); bm.to_mesh(me); bm.free()
        ty = bpy.data.objects.new("tym", me); bpy.context.scene.collection.objects.link(ty); ty.data.materials.append(mat("darkwood"))
        sol = ty.modifiers.new("s", "SOLIDIFY"); sol.thickness = 0.07
        P.append(ty)
        cz = HS + (HT - HS) * 0.42
        P.append(cyl(0.13, 0.04, (0, 0.09, cz), "gold", rot=(math.pi / 2, 0, 0), verts=20))
        for i in range(8):
            a = i / 8 * math.tau
            P.append(box((0.035, 0.03, 0.1), (math.cos(a) * 0.19, 0.09, cz + math.sin(a) * 0.19), "gold", 0.0, rot=(0, -a + math.pi / 2, 0)))
        P.append(box((W, 0.08, 0.08), (0, 0.08, HS), "iron", 0.0))                   # the transom
        P.append(box((W + 1.5, 0.9, 0.07), (0, 0.45, 0.035), "stone", 0.01))         # one low step
    else:
        for sx in (-1, 1):                                   # timber posts
            P.append(box((0.16, 0.2, HS + 0.02), (sx * (W / 2 + 0.08), 0.09, HS / 2), "darkwood", 0.012))
            P.append(box((0.07, 0.07, 0.5), (sx * (W / 2 + 0.3), 0.07, HS - 0.1), "darkwood", 0.008, rot=(0, sx * 0.6, 0)))   # a brace up to the lintel
        P.append(box((W + 0.9, 0.24, 0.2), (0, 0.11, HS + 0.1), "darkwood", 0.015))  # the lintel beam
        P.append(box((W + 0.5, 0.08, 0.05), (0, 0.2, HS + 0.23), "wood", 0.01))      # a drip board over it
        P.append(box((W + 0.7, 0.6, 0.07), (0, 0.3, 0.035), "stone", 0.01))          # the doorstep
    join(P, name + "_frame")
    lw = "darkwood" if kind == "stone" else "wood"
    for nm, sx in (("door_l", -1), ("door_r", 1)):
        D = []
        D.append(box((W / 2 - 0.015, 0.08, HS - 0.03), (sx * W / 4, 0.09, HS / 2 + 0.005), lw, 0.008))
        n = max(2, int(round(W / 2 / 0.24)))
        for k in range(1, n):                                # plank seams, both faces
            for fy in (0.135, 0.045):
                D.append(box((0.015, 0.012, HS - 0.1), (sx * (W / 2) * k / n, fy, HS / 2), "darkwood" if kind != "stone" else "wood", 0.0))
        for z in (0.35, HS / 2, HS - 0.4):                   # iron strap hinges on the front, plain ledges on the back
            D.append(box((W / 2 - 0.16, 0.02, 0.09), (sx * (W / 4 + 0.06), 0.14, z), "iron", 0.004))
            D.append(cyl(0.055, 0.02, (sx * (W / 2 - 0.1), 0.14, z), "iron", rot=(math.pi / 2, 0, 0), verts=12))
            D.append(box((W / 2 - 0.1, 0.02, 0.1), (sx * W / 4, 0.04, z), "darkwood", 0.004))
        if kind == "stone":
            for z in (0.8, HS - 0.85):
                for k in range(3):
                    D.append(box((0.035, 0.03, 0.035), (sx * (0.1 + k * 0.24), 0.14, z), "gold", 0.0))
        bpy.ops.mesh.primitive_torus_add(major_radius=0.08, minor_radius=0.014, location=(sx * 0.16, 0.16, 1.1), rotation=(math.pi / 2, 0, 0),
                                         major_segments=14, minor_segments=6)
        rg = bpy.context.active_object; rg.data.materials.append(mat("gold" if kind == "stone" else "iron")); D.append(rg)
        d = join(D, nm)
        hinge_origin(d, (sx * W / 2, 0.09, 0))
    export(name)
    preview(name, (0, 0, HS / 2 + 0.2), 7.0)


if os.environ.get("PROPS_ONLY", "") in ("", "walldoors"):
    wall_doors("hall_doors", 1.8, 2.3, 3.05, "stone")
    wall_doors("house_doors", 1.4, 2.1, 2.1, "timber")
print("WALL DOORS DONE")


# ------------------------------------------------------------------ single hinged house door leaves (task 59, walk-in interiors):
# one leaf 1 m wide, 2 m high, 7 cm thick, hinged at its origin on the jamb, running along +X (the game scales it to the
# doorway: DoorKit.leaf). Both faces are finished, since a door is seen from the street and from inside.
#   door_plank: four vertical planks, two ledges and a brace on the inside, strap hinges and a ring pull
#   door_iron: dark planks with three iron bands across both faces and a row of studs, for stone houses
def leaf_door(name, kind):
    reset()
    W, H, T = 1.0, 2.0, 0.07
    D = []
    dark = kind == "iron"
    D.append(box((W - 0.01, T, H - 0.01), (W / 2, 0, H / 2), "darkwood" if dark else "wood", 0.006))
    n = 4
    for k in range(1, n):                                    # plank seams on both faces
        for fy in (T / 2 + 0.002, -T / 2 - 0.002):
            D.append(box((0.014, 0.006, H - 0.06), (W * k / n, fy, H / 2), "darkwood" if not dark else "wood", 0.0))
    if dark:
        for z in (0.3, H / 2, H - 0.3):                      # iron bands across both faces, studded
            for fy in (T / 2 + 0.01, -T / 2 - 0.01):
                D.append(box((W - 0.06, 0.02, 0.1), (W / 2, fy, z), "iron", 0.004))
            for k in range(5):
                D.append(box((0.035, 0.03, 0.035), (0.1 + k * 0.2, T / 2 + 0.025, z), "iron", 0.0))
    else:
        for z in (0.35, H - 0.35):                           # ledges on the inside face, and a brace between them
            D.append(box((W - 0.12, 0.03, 0.12), (W / 2, -T / 2 - 0.015, z), "darkwood", 0.004))
        L = math.hypot(W - 0.2, H - 0.85)
        a = math.atan2(H - 0.85, W - 0.2)
        D.append(box((L, 0.03, 0.1), (W / 2, -T / 2 - 0.015, H / 2), "darkwood", 0.004, rot=(0, -a, 0)))
        for z in (0.35, H - 0.35):                           # strap hinges on the street face
            D.append(box((W * 0.55, 0.02, 0.07), (W * 0.275 + 0.02, T / 2 + 0.01, z), "iron", 0.003))
            D.append(cyl(0.03, 0.12, (0.0, 0, z), "iron", verts=10))
    for fy in (1, -1):                                       # a ring pull near the free edge, on both faces
        bpy.ops.mesh.primitive_torus_add(major_radius=0.06, minor_radius=0.012, location=(W - 0.15, fy * (T / 2 + 0.03), 1.05),
                                         rotation=(math.pi / 2, 0, 0), major_segments=14, minor_segments=6)
        rg = bpy.context.active_object; rg.data.materials.append(mat("iron")); D.append(rg)
    join(D, "leaf")
    hinge_origin(bpy.context.active_object, (0, 0, 0))
    export(name)
    preview(name, (0.5, 0, 1.0), 4.0)


if os.environ.get("PROPS_ONLY", "") in ("", "leaves"):
    leaf_door("door_plank", "plank")
    leaf_door("door_iron", "iron")
print("LEAVES DONE")


# ------------------------------------------------------------------ the Old Line (owner, 21 Dec 2026): mine cart, track, trestle, turntable, halt
# Front is -Y here (+Z in the game). The rails sit at x = +-0.25 with their tops at RT above the ground, so the cart's
# flanged wheels (their own objects "wheel_fl/fr/rl/rr", origin at the hub) stand on them.
#   PROPS_ONLY=rail blender -b --python tools/art_kit/scripts/props_v2.py -- assets/models/props
RT = 0.15                                              # rail top over the ground
GAUGE = 0.25                                           # half the gauge
for _k, _c in {"rust": (0.36, 0.2, 0.12), "timber": (0.3, 0.22, 0.15), "beam": (0.34, 0.25, 0.17), "gravel": (0.4, 0.38, 0.35), "shadow": (0.01, 0.01, 0.01)}.items():
    MATS.setdefault(_k, _c)


def rbox(size, loc, m, bevel=0.01, rot=(0, 0, 0), name="b", seg=2):
    """box() for turned parts: sized first, then turned (box() applies its scale after the turn, which shears it)"""
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0, 0))
    o = bpy.context.active_object; o.name = name; o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    o.rotation_euler = rot; o.location = loc
    if bevel > 0:
        b = o.modifiers.new("bv", "BEVEL"); b.width = bevel; b.segments = seg; b.limit_method = "ANGLE"
    o.data.materials.append(mat(m))
    return o


def tapered(lo, hi, z0, z1, m, open_top=True, thick=0.03, name="t"):
    """a box wider at the top: lo/hi are (width, length) at the bottom and top; optionally open at the top and given walls"""
    bm = bmesh.new()
    v = []
    for (w, l), z in ((lo, z0), (hi, z1)):
        for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            v.append(bm.verts.new((sx * w / 2, sy * l / 2, z)))
    f = [bm.faces.new((v[0], v[3], v[2], v[1]))]
    for i in range(4):
        j = (i + 1) % 4
        f.append(bm.faces.new((v[i], v[j], v[4 + j], v[4 + i])))
    if not open_top: bm.faces.new((v[4], v[5], v[6], v[7]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); o.data.materials.append(mat(m))
    if open_top:
        s = o.modifiers.new("s", "SOLIDIFY"); s.thickness = thick; s.offset = -1
    return o


def cart_wheel(name, x, y, r):
    """a flanged iron cart wheel: tread, a flange on the inner side, a dished web with holes, the hub; turning about x"""
    P = []
    inner = -1 if x > 0 else 1                         # the flange is on the rail's inside
    P.append(cyl(r, 0.06, (x, y, RT + r), "iron", rot=(0, math.pi / 2, 0), verts=28))
    P.append(cyl(r + 0.03, 0.018, (x + inner * 0.035, y, RT + r), "steel", rot=(0, math.pi / 2, 0), verts=28))
    P.append(cyl(r - 0.03, 0.075, (x, y, RT + r), "rust", rot=(0, math.pi / 2, 0), verts=24))
    P.append(cyl(0.045, 0.12, (x, y, RT + r), "steel", rot=(0, math.pi / 2, 0), verts=14))
    for i in range(5):                                 # lightening holes, dark
        a = 2 * math.pi * i / 5
        P.append(cyl(0.022, 0.08, (x, y + math.cos(a) * r * 0.55, RT + r + math.sin(a) * r * 0.55), "shadow", rot=(0, math.pi / 2, 0), verts=10))
    w = join(P, name)
    bpy.ops.object.select_all(action="DESELECT"); w.select_set(True); bpy.context.view_layer.objects.active = w
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    bpy.context.scene.cursor.location = (x, y, RT + r)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    return w


def minecart():
    reset()
    P = []
    r = 0.15
    zc = RT + r                                        # axle height
    # the chassis: two side beams over the wheels, cross members, iron axle guards
    for sx in (-1, 1):
        P.append(rbox((0.09, 1.22, 0.1), (sx * GAUGE, 0, zc + 0.1), "darkwood", 0.01))
        for yy in (-0.42, 0.42):
            P.append(rbox((0.03, 0.22, 0.2), (sx * (GAUGE + 0.065), yy, zc + 0.02), "iron", 0.006))     # pedestal
            P.append(rbox((0.05, 0.1, 0.08), (sx * (GAUGE + 0.08), yy, zc), "rust", 0.01))           # axle box
    for yy in (-0.42, 0.42):
        P.append(cyl(0.028, 2 * GAUGE + 0.16, (0, yy, zc), "steel", rot=(0, math.pi / 2, 0), verts=12))   # axles
    for yy in (-0.6, 0.6):                                                                              # end beams (buffers)
        P.append(rbox((0.86, 0.1, 0.14), (0, yy, zc + 0.08), "darkwood", 0.015))
        P.append(rbox((0.88, 0.02, 0.04), (0, yy + (0.051 if yy > 0 else -0.051), zc + 0.12), "iron", 0.004))
        sy = 1 if yy > 0 else -1
        P.append(rbox((0.08, 0.1, 0.05), (0, yy + sy * 0.09, zc + 0.08), "iron", 0.01))            # coupling hook
        bpy.ops.mesh.primitive_torus_add(major_radius=0.045, minor_radius=0.011, location=(0, yy + sy * 0.15, zc + 0.08),
                                         rotation=(0, 0, 0), major_segments=14, minor_segments=6)
        t = bpy.context.active_object; t.data.materials.append(mat("iron")); P.append(t)
    # the tub: riveted plates, open at the top, wider at the rim
    z0, z1 = zc + 0.15, 0.95
    P.append(tapered((0.72, 1.06), (0.9, 1.3), z0, z1, "rust", True, 0.03, "tub"))
    P.append(rbox((0.66, 1.0, 0.04), (0, 0, z0 + 0.04), "darkwood", 0.006))                # plank floor inside
    for k in range(4):
        P.append(rbox((0.012, 1.0, 0.045), (-0.25 + k * 0.165, 0, z0 + 0.04), "wood", 0.0))
    # the rim: a heavy rolled lip of iron
    for sx in (-1, 1):
        P.append(rbox((0.05, 1.34, 0.05), (sx * 0.45, 0, z1), "iron", 0.012))
    for sy in (-1, 1):
        P.append(rbox((0.94, 0.05, 0.05), (0, sy * 0.65, z1), "iron", 0.012))
    # bands round the tub and corner straps, with rivets
    def tub_half(z):                                   # the tub's half width and length at height z
        t = (z - z0) / (z1 - z0)
        return 0.36 + 0.09 * t, 0.53 + 0.12 * t
    zb = z0 + (z1 - z0) * 0.45
    hw, hl = tub_half(zb)
    for sx in (-1, 1):
        P.append(rbox((0.02, 2 * hl + 0.03, 0.06), (sx * (hw + 0.012), 0, zb), "iron", 0.004))
    for sy in (-1, 1):
        P.append(rbox((2 * hw + 0.03, 0.02, 0.06), (0, sy * (hl + 0.012), zb), "iron", 0.004))
    ang = math.atan2(0.09, z1 - z0)
    for sx in (-1, 1):
        for yy in (-0.33, 0.0, 0.33):                  # vertical straps down the long sides
            P.append(rbox((0.018, 0.05, z1 - z0), (sx * ((0.36 + 0.45) / 2 + 0.012), yy, (z0 + z1) / 2), "iron", 0.003, rot=(0, sx * ang, 0)))
        for k in range(9):                             # rivets along the band
            yy = -hl + 0.06 + k * (2 * hl - 0.12) / 8
            P.append(cyl(0.011, 0.012, (sx * (hw + 0.024), yy, zb), "steel", rot=(0, math.pi / 2, 0), verts=8))
    # a grab handle at the back and a brake lever on one side
    P.append(rbox((0.5, 0.03, 0.03), (0, 0.72, z1 - 0.05), "iron", 0.006))
    for sx in (-1, 1):
        P.append(rbox((0.03, 0.08, 0.03), (sx * 0.24, 0.69, z1 - 0.05), "iron", 0.004))
    P.append(rbox((0.03, 0.03, 0.55), (0.5, 0.2, zc + 0.3), "iron", 0.004, rot=(0.35, 0, 0)))
    P.append(cyl(0.025, 0.12, (0.5, 0.3, zc + 0.56), "darkwood", verts=10))
    join(P, "minecart_body")
    for nm, x, y in (("wheel_fl", -GAUGE, -0.42), ("wheel_fr", GAUGE, -0.42), ("wheel_rl", -GAUGE, 0.42), ("wheel_rr", GAUGE, 0.42)):
        cart_wheel(nm, x, y, r)
    export("minecart_v2")
    preview("minecart_v2", (0, 0, 0.5), 3.0)


def rails(P, L, sleepers=4, ballast=True, seed=3):
    """one length of track along y (-L/2..L/2): sleepers, tie plates, two rails, a gravel bed.
    Kept light (the game lays a few hundred of these round a halt): one-segment bevels on the sleepers only."""
    import random
    rr = random.Random(seed)
    for i in range(sleepers):
        yy = -L / 2 + (i + 0.5) * L / sleepers + rr.uniform(-0.03, 0.03)
        P.append(rbox((0.92 + rr.uniform(-0.04, 0.04), 0.17, 0.085), (rr.uniform(-0.02, 0.02), yy, 0.0425), "timber", 0.012,
                      rot=(0, 0, rr.uniform(-0.04, 0.04)), seg=1))
        for sx in (-1, 1):
            P.append(rbox((0.14, 0.12, 0.014), (sx * GAUGE, yy, 0.091), "rust", 0.0))       # tie plate (spikes left off: too small to see)
    for sx in (-1, 1):                                  # the rail: foot, web, a polished head
        P.append(rbox((0.075, L, 0.014), (sx * GAUGE, 0, 0.104), "rust", 0.0))
        P.append(rbox((0.02, L, 0.024), (sx * GAUGE, 0, 0.123), "rust", 0.0))
        P.append(rbox((0.042, L, 0.016), (sx * GAUGE, 0, RT - 0.008), "steel", 0.0))
    if ballast:                                         # a gravel bed, sunk into the ground so slopes don't show its foot
        P.append(tapered((1.3, L), (1.02, L), -0.18, 0.035, "gravel", False, name="bed"))


def rail_track():
    reset()
    P = []
    rails(P, 2.0)
    join(P, "rail_track")
    export("rail_track")
    preview("rail_track", (0, 0, 0.1), 2.6)


def rail_trestle():
    """the same track carried over water on a timber trestle: stringers under the sleepers, a bent of piles"""
    reset()
    P = []
    rails(P, 2.0, ballast=False, seed=5)
    for sx in (-1, 1):
        P.append(rbox((0.14, 2.02, 0.16), (sx * GAUGE, 0, -0.08), "timber", 0.012))           # stringers
    P.append(rbox((1.1, 0.2, 0.18), (0, 0, -0.25), "timber", 0.015))                          # cap beam
    for sx in (-1, 1):
        P.append(cyl(0.09, 2.6, (sx * 0.45, 0, -1.55), "timber", verts=10))                 # piles
        P.append(rbox((0.04, 0.04, 1.92), (0, 0, -1.6), "iron", 0.0, rot=(0, sx * 0.49, 0)))   # cross bracing between the piles
    join(P, "rail_trestle")
    export("rail_trestle")
    preview("rail_trestle", (0, 0, -0.5), 3.6)


def beam(o):
    """a long piece that stands or slants (its length along its own z): laid out in metres with the grain along it. The slot "timber" is
    projected from outside and its boards run across, which made every post a stack of blocks"""
    me = o.data; me.materials.clear(); me.materials.append(mat("beam"))
    uv = (me.uv_layers.active or me.uv_layers.new()).data
    for p in me.polygons:
        a = max(range(3), key=lambda k: abs(p.normal[k]))
        for li in p.loop_indices:
            q = me.vertices[me.loops[li].vertex_index].co
            u, v = (q.x, q.y) if a == 2 else (q.z, q.y if a == 0 else q.x)
            uv[li].uv = (u, 1.0 - (v + 0.52))                                                 # 0.52 m down the set lies the middle of a board (HouseKit.BOARDS)
    return o


def rail_viaduct():
    """the track over a chasm of the Yornlands: the trestle with its piles down on the floor 6 m below, spread at the foot, girts and braces between"""
    reset()
    P = []
    rails(P, 2.0, ballast=False, seed=5)
    for sx in (-1, 1):
        P.append(rbox((0.14, 2.02, 0.16), (sx * GAUGE, 0, -0.08), "timber", 0.012))           # stringers
    P.append(rbox((1.2, 0.22, 0.2), (0, 0, -0.26), "timber", 0.015))                          # cap beam
    top, foot, a = -0.34, -6.15, 0.09                                                         # the piles lean out by a (rad)
    half = lambda z: 0.45 + (top - z) * math.tan(a)                                             # from the middle to a pile, at a height
    for sx in (-1, 1):
        P.append(beam(cyl(0.11, (top - foot) / math.cos(a), (sx * (half(top) + half(foot)) / 2, 0, (top + foot) / 2), "timber", rot=(0, -sx * a, 0), verts=10, r2=0.09)))
    tiers = (top - 0.1, -2.3, -4.2, foot + 0.25)
    for z in tiers[1:]:
        P.append(rbox((2 * half(z) + 0.3, 0.08, 0.16), (0, 0.11, z), "timber", 0.01))          # girts, bolted across the piles
    for z0, z1 in zip(tiers, tiers[1:]):
        w = half(z0) + half(z1); h = z0 - z1
        for sx in (-1, 1):
            P.append(beam(rbox((0.07, 0.05, math.hypot(w, h)), (0, -0.1 * sx, (z0 + z1) / 2), "timber", 0.0, rot=(0, sx * math.atan2(w, h), 0))))   # cross braces
    join(P, "rail_viaduct")
    export("rail_viaduct")
    preview("rail_viaduct", (0, 0, -3.0), 9.5)


def rail_turntable():
    """the turntable at a halt: a timber deck on a pivot in a stone ring, rails across it, and the switch lever"""
    reset()
    P = []
    R = 0.95
    ring = cyl(R + 0.16, 0.16, (0, 0, 0.0), "stone", verts=32)
    hole = cyl(R + 0.01, 0.4, (0, 0, 0.0), "stone", verts=32)
    bo = ring.modifiers.new("cut", "BOOLEAN"); bo.object = hole; bo.operation = "DIFFERENCE"
    bpy.context.view_layer.objects.active = ring; bpy.ops.object.modifier_apply(modifier="cut")
    bpy.data.objects.remove(hole)
    P.append(ring)
    P.append(cyl(R, 0.06, (0, 0, 0.05), "darkwood", verts=32))                                   # the deck
    for k in range(-4, 5):                                                                       # plank seams
        w = 2 * math.sqrt(max(0.0, R * R - (k * 0.2) ** 2)) - 0.04
        if w > 0.1: P.append(rbox((0.012, w, 0.012), (k * 0.2, 0, 0.081), "timber", 0.0))
    bpy.ops.mesh.primitive_torus_add(major_radius=R - 0.02, minor_radius=0.025, location=(0, 0, 0.075), major_segments=40, minor_segments=6)
    t = bpy.context.active_object; t.data.materials.append(mat("iron")); P.append(t)
    P.append(cyl(0.16, 0.03, (0, 0, 0.09), "rust", verts=16))                                    # pivot plate
    for sx in (-1, 1):                                                                           # rails across the deck
        P.append(rbox((0.07, 2 * R - 0.1, 0.014), (sx * GAUGE, 0, 0.087), "rust", 0.003))
        P.append(rbox((0.02, 2 * R - 0.1, 0.03), (sx * GAUGE, 0, 0.11), "rust", 0.0))
        P.append(rbox((0.042, 2 * R - 0.1, 0.02), (sx * GAUGE, 0, RT - 0.01), "steel", 0.004))
    # the switch lever on its iron stand at the ring
    P.append(rbox((0.22, 0.3, 0.14), (R + 0.3, 0.0, 0.07), "stone", 0.02))
    P.append(rbox((0.1, 0.18, 0.18), (R + 0.3, 0.0, 0.23), "rust", 0.01))
    P.append(rbox((0.02, 0.24, 0.12), (R + 0.3, 0.0, 0.34), "iron", 0.004))
    P.append(rbox((0.035, 0.035, 0.8), (R + 0.3, 0.12, 0.65), "iron", 0.006, rot=(-0.4, 0, 0)))
    P.append(cyl(0.035, 0.14, (R + 0.3, 0.27, 1.02), "darkwood", verts=10, rot=(-0.4, 0, 0)))
    P.append(rbox((0.05, 0.05, 0.08), (R + 0.3, 0.08, 0.36), "glow", 0.0))                       # a little red lamp... the switch's tell
    join(P, "rail_turntable")
    export("rail_turntable")
    preview("rail_turntable", (0, 0, 0.2), 3.6)


def rail_halt():
    """an Old Line halt: a plank platform on sills, a lean-to shelter with a bench, a lamp post with a hanging lantern,
    a crate, a barrel and spare sleepers; the track side is the front (-Y here, +Z in the game). The game hangs its name
    board under the shelter's front beam (Signs.board) at (0, 2.02, +0.55) in game space."""
    reset()
    P = []
    W, D, H = 3.0, 1.4, 0.14
    for sx in (-1, 0, 1):
        P.append(rbox((0.14, D, 0.1), (sx * (W / 2 - 0.1), 0, 0.05), "darkwood", 0.01))          # sills across
    n = 12
    import random
    rr = random.Random(11)
    for k in range(n):                                                                         # deck planks along the track
        y = -D / 2 + (k + 0.5) * D / n
        P.append(rbox((W + rr.uniform(-0.04, 0.04), D / n - 0.012, 0.04), (rr.uniform(-0.02, 0.02), y, H - 0.02), "wood", 0.004))
    P.append(rbox((W + 0.06, 0.14, 0.16), (0, -D / 2 - 0.02, 0.06), "stone", 0.015))           # kerb on the track side
    # the lean-to: two posts at the front, two at the back, a sloping plank roof
    for sx in (-1, 1):
        P.append(rbox((0.12, 0.12, 2.15), (sx * 1.25, -0.45, H + 1.075), "timber", 0.012))
        P.append(rbox((0.12, 0.12, 1.85), (sx * 1.25, 0.6, H + 0.925), "timber", 0.012))
        P.append(rbox((0.06, 0.7, 0.06), (sx * 1.25, 0.1, H + 1.6), "timber", 0.006, rot=(0.6, 0, 0)))   # knee brace
    P.append(rbox((2.7, 0.14, 0.14), (0, -0.45, H + 2.12), "timber", 0.012))                    # front beam (the board hangs here)
    P.append(rbox((2.7, 0.14, 0.14), (0, 0.6, H + 1.82), "timber", 0.012))
    a = math.atan2(0.3, 1.05)
    for k in range(9):                                                                         # roof planks, overlapping
        P.append(rbox((0.36, 1.5, 0.035), (-1.42 + k * 0.355, 0.07, H + 2.05), "darkwood", 0.006, rot=(-a, 0, rr.uniform(-0.02, 0.02))))
    P.append(rbox((2.4, 0.36, 0.05), (0, 0.42, H + 0.45), "wood", 0.008))                       # the bench
    for sx in (-1, 1):
        P.append(rbox((0.06, 0.3, 0.45), (sx * 1.0, 0.42, H + 0.22), "darkwood", 0.006))
    P.append(rbox((2.4, 0.04, 0.3), (0, 0.6, H + 0.75), "wood", 0.006))                         # back rest
    # the lamp post at one end, an iron arm and a lantern
    P.append(rbox((0.13, 0.13, 2.6), (-1.6, -0.35, 1.3), "timber", 0.012))
    P.append(rbox((0.04, 0.5, 0.04), (-1.6, -0.6, 2.45), "iron", 0.004))
    P.append(rbox((0.03, 0.03, 0.35), (-1.6, -0.48, 2.3), "iron", 0.0, rot=(0.9, 0, 0)))
    P.append(cyl(0.11, 0.05, (-1.6, -0.82, 2.33), "iron", verts=8, r2=0.03))
    P.append(rbox((0.15, 0.15, 0.22), (-1.6, -0.82, 2.18), "iron", 0.01))
    P.append(rbox((0.11, 0.11, 0.18), (-1.6, -0.82, 2.18), "glow", 0.0))
    P.append(rbox((0.17, 0.17, 0.03), (-1.6, -0.82, 2.06), "iron", 0.004))
    # a crate, a barrel and a stack of spare sleepers
    P.append(rbox((0.5, 0.5, 0.45), (1.05, 0.05, H + 0.225), "wood", 0.02))
    for zz in (H + 0.08, H + 0.37):
        P.append(rbox((0.52, 0.52, 0.04), (1.05, 0.05, zz), "darkwood", 0.006))
    P.append(cyl(0.22, 0.6, (1.7, 0.4, 0.3), "darkwood", verts=16))
    for zz in (0.08, 0.3, 0.52):
        P.append(cyl(0.232, 0.04, (1.7, 0.4, zz), "iron", verts=16))
    for k in range(3):                                                                         # spare sleepers stacked at the end
        P.append(rbox((0.17, 0.9, 0.085), (-1.05 + (k % 2) * 0.02, 0.15, H + 0.045 + k * 0.088), "timber", 0.01, rot=(0, 0, 0.04 * (k - 1)), seg=1))
    join(P, "rail_halt")
    export("rail_halt")
    preview("rail_halt", (0, 0, 1.0), 6.0)


if os.environ.get("PROPS_ONLY", "") in ("", "rail"):
    minecart(); rail_track(); rail_trestle(); rail_turntable(); rail_halt()
if os.environ.get("PROPS_ONLY", "") in ("", "rail", "viaduct"):
    rail_viaduct()
print("OLD LINE DONE")
