# Your hands in first and third person (scripts/fp_arms.gd, scripts/tp_moves.gd). The people rig has one bone for all
# four fingers, which can only bend them into a claw; these modelled hands sit on the hand bone instead and take your
# body's own skin or glove material in the game. Four shapes per side:
#   fist_*   closed round a grip: four separate fingers of three joints each wrapped round the channel a weapon's
#            handle runs through, the thumb laid over the first two fingers
#   punch_*  a bare fist: fingers curled tight into the palm, knuckles standing proud, the thumb locked across them
#   open_*   relaxed, fingers lightly bent (casting, an empty hand at rest)
#   pinch_*  a bow's string hand: three fingers hooked on the string, the little finger curled, the thumb tucked
# Every finger, the thumb, the knuckles and the nails are their own closed surface, joined but NOT melted together
# (the first version voxel-fused and smoothed them into one lump with no fingers): where they meet there is a real
# crease, and the vertex colour darkens the skin in those creases (the game multiplies the skin tone by it).
# Frame (after glTF's Y-up turn): the origin is the wrist, +Y runs to the knuckles, the palm faces +X (right hand;
# the left is its mirror, palm -X), the thumb is toward -Z. In Blender that is +Z knuckles, +X palm, +Y thumb.
# Proportions follow the rig's own hand (wrist to finger bone 0.119, knuckle row ~0.086 wide) at the game's scale of
# 0.119 / 0.088: KNUCKLE below is 0.088. The grip channel's centre is GRIP (Blender x, z) = glTF (x, y, 0):
# data/fp_arms.json grip_in_hand must match it.
#   blender -b --python tools/art_kit/scripts/fp_fist.py -- <out dir> [<dir for the check pictures>]
import bpy, bmesh, math, sys, os
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "assets/models/fp"
os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)

KNUCKLE = 0.088
GRIP = (0.0185, 0.077)                                  # the fist's channel, Blender (x, z)
# the four fingers: (y across the palm, thickness, length, how far its knuckle sits below the middle finger's)
FING = [(0.0245, 1.0, 0.97, 0.002), (0.0082, 1.04, 1.06, 0.0), (-0.0082, 0.98, 0.99, 0.0025), (-0.0238, 0.86, 0.82, 0.0075)]
FR = 0.0083                                             # finger radius at its root
PH = (0.034, 0.022, 0.0165)                             # the three finger bones' lengths (middle finger = x 1.06)
SEG = 12                                                # sides of a finger


def ring(bm, c, u, v, ru, rv, n=SEG, pw=2.0):
    """a loop of n verts round c in the plane (u, v); pw > 2 squares it off"""
    out = []
    for i in range(n):
        a = 2 * math.pi * i / n
        cu, sv = math.cos(a), math.sin(a)
        cu = math.copysign(abs(cu) ** (2.0 / pw), cu); sv = math.copysign(abs(sv) ** (2.0 / pw), sv)
        out.append(bm.verts.new(c + u * (ru * cu) + v * (rv * sv)))
    return out


def loft(bm, rings, cap0=None, cap1=None):
    for a, b in zip(rings, rings[1:]):
        n = len(a)
        for i in range(n):
            bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
    for cap, rg, flip in ((cap0, rings[0], True), (cap1, rings[-1], False)):
        if cap is None: continue
        cv = bm.verts.new(cap); n = len(rg)
        for i in range(n):
            f = (rg[(i + 1) % n], rg[i], cv) if not flip else (rg[i], rg[(i + 1) % n], cv)
            bm.faces.new(f[::-1])


def new_obj(name, bm):
    bm.normal_update()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
    return ob


def finger(name, root, bends, lens, r0, wide=1.0, splay=0.0, nail=True, tone=1.0):
    """a finger from its knuckle joint: three bones, each joint bent by bends[i] degrees toward the palm (+X) round a
    small arc; swollen a little at each joint, thinner in the middle of a bone, a rounded tip and a nail"""
    bm = bmesh.new()
    p = Vector(root); ang = 0.0
    rho = r0 * 0.75                                      # how tight a joint's centre line turns
    path = []                                            # (point, direction, radius factor, bone index)

    def dir_at(a):
        return Vector((math.sin(a), math.sin(splay) * math.cos(a), math.cos(splay) * math.cos(a))).normalized()

    taper = [1.0, 0.93, 0.86]
    for i in range(3):
        b = math.radians(bends[i])
        steps = max(2, int(abs(bends[i]) / 14) + 1)
        for k in range(steps):
            a0 = ang + b * k / steps; a1 = ang + b * (k + 1) / steps
            f = k / float(steps)
            bulge = 1.0 + 0.045 * math.sin(math.pi * min(1.0, f + 0.25)) if i > 0 else 1.0 + 0.03 * math.sin(math.pi * f)
            path.append((p.copy(), dir_at((a0 + a1) / 2), taper[i] * bulge * (1.03 if i == 0 else 1.0), i))
            p = p + dir_at((a0 + a1) / 2) * (rho * abs(b) / steps)
        ang += b
        straight = max(0.004, lens[i] - rho * abs(b) * 0.5 - (rho * abs(math.radians(bends[i + 1])) * 0.5 if i < 2 else 0.0))
        d = dir_at(ang)
        nseg = 4 if i < 2 else 3
        for k in range(nseg + 1):
            f = k / float(nseg)
            nxt = taper[i + 1] if i < 2 else taper[i] * 0.9
            waist = 1.0 - 0.035 * math.sin(math.pi * f)
            path.append((p + d * (straight * f), d, (taper[i] + (nxt - taper[i]) * f * 0.6) * waist, i))
        p = p + d * straight
    # the rounded tip
    d = dir_at(ang); rt = r0 * taper[2] * 0.9
    for k in range(1, 5):
        a = (math.pi / 2) * k / 5.0
        path.append((p + d * (rt * math.sin(a) * 1.15), d, taper[2] * 0.9 * math.cos(a), 2))
    tip = p + d * (rt * 1.15)
    rings = []
    for (c, d, k, i) in path:
        u = Vector((0, 1, 0)); u = (u - d * u.dot(d)).normalized(); v = d.cross(u)
        rings.append(ring(bm, c, u, v, r0 * k * wide, r0 * k * 0.93))
    loft(bm, rings, cap0=Vector(root) - dir_at(0) * (r0 * 0.4), cap1=tip)
    ob = new_obj(name, bm)
    ob["tone"] = tone
    parts = [ob]
    if nail:
        u = Vector((0, 1, 0)); u = (u - d * u.dot(d)).normalized(); v = d.cross(u)
        c = p - d * (lens[2] * 0.18) + v * (rt * 0.80)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=1.0)
        n = bpy.context.active_object; n.name = name + "_nail"
        M = Matrix((u, d, v)).transposed().to_4x4()
        n.matrix_world = Matrix.Translation(c) @ M @ Matrix.Diagonal((rt * 0.72 * wide, lens[2] * 0.36, rt * 0.3, 1.0))
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        n["tone"] = 1.16
        parts.append(n)
    return parts


def thumb(name, pts, radii):
    """the thumb through these points (a smooth curve), swollen at its two joints, with a nail"""
    bm = bmesh.new()
    P = [Vector(q) for q in pts]
    sm = []
    for i in range(len(P) - 1):
        p0 = P[max(0, i - 1)]; p1 = P[i]; p2 = P[i + 1]; p3 = P[min(len(P) - 1, i + 2)]
        for k in range(6):
            t = k / 6.0
            c = 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3)
            sm.append((c, radii[i] + (radii[i + 1] - radii[i]) * t, i + t))
    sm.append((P[-1], radii[-1], len(P) - 1.0))
    rings = []
    up = Vector((1, 0, 0))
    for j, (c, r, s) in enumerate(sm):
        d = (sm[min(j + 1, len(sm) - 1)][0] - sm[max(j - 1, 0)][0]).normalized()
        u = (up - d * up.dot(d)).normalized(); v = d.cross(u)
        bulge = 1.0 + 0.08 * max(0.0, 1.0 - abs(s - round(s)) * 4.0) * (1 if 0 < round(s) < len(P) - 1 else 0)
        rings.append(ring(bm, c, u, v, r * bulge, r * bulge * 0.95))
    d = (P[-1] - P[-2]).normalized(); rt = radii[-1]
    u = (up - d * up.dot(d)).normalized(); v = d.cross(u)
    for k in range(1, 5):
        a = (math.pi / 2) * k / 5.0
        rings.append(ring(bm, P[-1] + d * (rt * math.sin(a) * 1.1), u, v, rt * math.cos(a), rt * math.cos(a) * 0.95))
    loft(bm, rings, cap0=P[0] - (P[1] - P[0]).normalized() * radii[0] * 0.5, cap1=P[-1] + d * rt * 1.1)
    ob = new_obj(name, bm); ob["tone"] = 1.0
    return ob, (P[-1], d)


def thumb_nail(name, tip, d, r, back):
    """a nail on the thumb's back (the side `back` points to)"""
    v = (Vector(back) - d * Vector(back).dot(d)).normalized(); u = v.cross(d)
    c = tip - d * (r * 0.9) + v * (r * 0.8)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=1.0)
    n = bpy.context.active_object; n.name = name
    M = Matrix((u, d, v)).transposed().to_4x4()
    n.matrix_world = Matrix.Translation(c) @ M @ Matrix.Diagonal((r * 0.74, r * 0.95, r * 0.3, 1.0))
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    n["tone"] = 1.16
    return n


def palm(cup=0.0):
    """the palm and the back of the hand: cross-sections from the wrist up to the knuckle line, fuller on the thumb
    side, flat-ish across the back, a wrist that runs back into the forearm"""
    bm = bmesh.new()
    #        z       x centre  y centre  half thick  half wide  squareness
    secs = [(-0.022, 0.003, 0.000, 0.0165, 0.0235, 2.2),
            (-0.008, 0.003, 0.000, 0.0170, 0.0245, 2.3),
            (0.006, 0.003, 0.001, 0.0165, 0.0265, 2.5),
            (0.024, 0.004, 0.002, 0.0160, 0.0315, 2.8),
            (0.046, 0.004, 0.0015, 0.0150, 0.0345, 3.0),
            (0.066, 0.003, 0.0005, 0.0138, 0.0352, 3.0),
            (0.079, 0.002, 0.0003, 0.0122, 0.0345, 2.8),
            (0.086, 0.0015, 0.0003, 0.0095, 0.0325, 2.5)]
    rings = []
    for (z, xc, yc, tx, wy, pw) in secs:
        rings.append(ring(bm, Vector((xc + cup * max(0.0, z) * 0.1, yc, z)), Vector((0, 1, 0)), Vector((-1, 0, 0)), wy, tx, n=20, pw=pw))
    loft(bm, rings, cap0=Vector((0.003, 0, -0.026)), cap1=Vector((0.0015, 0.0003, 0.0885)))
    ob = new_obj("palm", bm); ob["tone"] = 1.0
    return ob


def ball(name, c, r, tone=1.0):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=1.0, location=c)
    o = bpy.context.active_object; o.name = name; o.scale = r if isinstance(r, tuple) else (r, r, r)
    bpy.ops.object.transform_apply(scale=True)
    o["tone"] = tone
    return o


def web(th_pts):
    """the muscle and skin that join the thumb to the palm: fat round the thumb's first bone, and a web up to the
    first finger's root, so the thumb grows out of the hand instead of standing off it like a stick"""
    a = Vector(th_pts[0]); b = Vector(th_pts[1]); c = Vector(th_pts[2])
    off = Vector((-0.003, -0.0045, 0.0))
    m, _ = thumb("thenar_m", [tuple(a + off + Vector((-0.004, -0.004, 0.004))), tuple(a.lerp(b, 0.3) + off), tuple(a.lerp(b, 0.62) + off), tuple(b + off * 0.5)],
                 [0.0118, 0.0150, 0.0142, 0.0118])
    k = b.lerp(c, 0.3)
    w, _ = thumb("thenar_w", [tuple(a.lerp(b, 0.6) + off), tuple(k.lerp(Vector((0.006, 0.027, 0.074)), 0.35)), (0.006, 0.027, 0.070)],
                 [0.0122, 0.0098, 0.0082])
    return [m, w]


def base_parts(knuckle=1.0, cup=0.0):
    """what every shape shares: the palm, the pad at the thumb's root, the heel, a knuckle at each finger's root"""
    parts = [palm(cup)]
    parts.append(ball("thenar", (0.0105, 0.019, 0.030), (0.0105, 0.0175, 0.028)))
    parts.append(ball("heel", (0.0085, -0.017, 0.028), (0.0085, 0.0150, 0.028)))
    for n, (y, w, s, drop) in enumerate(FING):
        parts.append(ball("knuckle%d" % n, (-0.0035, y, 0.0865 - drop), (0.0088 * w * knuckle, 0.0079 * w, 0.0092 * w * knuckle)))
        # the tendon running back from it across the back of the hand (a low ridge)
        parts.append(ball("ridge%d" % n, (-0.0078, y * 0.86, 0.058 - drop), (0.0042, 0.0062 * w, 0.03)))
    return parts


def fingers(bends, root_x=0.0, splay=None, len_k=1.0):
    parts = []
    for n, (y, w, s, drop) in enumerate(FING):
        lens = [L * s * len_k for L in PH]
        sp = math.radians(splay[n]) if splay else 0.0
        parts += finger("finger%d" % n, (root_x, y, 0.088 - drop), bends[n], lens, FR * w, splay=sp)
    return parts


FIST_THUMB = [(0.010, 0.025, 0.014), (0.023, 0.036, 0.040), (0.040, 0.034, 0.059), (0.0495, 0.0215, 0.071), (0.0515, 0.008, 0.076)]
PUNCH_THUMB = [(0.010, 0.025, 0.014), (0.022, 0.035, 0.038), (0.038, 0.032, 0.054), (0.045, 0.019, 0.063), (0.0462, 0.004, 0.0655)]


def fist_parts():
    # round a handle: the first bone leans over it, the second comes down its front, the tip tucks under
    B = [(70, 92, 52), (72, 93, 54), (72, 94, 56), (74, 96, 60)]
    parts = base_parts(knuckle=1.12) + fingers(B, root_x=-0.001)
    th, (tip, d) = thumb("thumb", FIST_THUMB, [0.0118, 0.0106, 0.0096, 0.0088, 0.0078])
    parts += [th, thumb_nail("thumb_nail", tip, d, 0.0078, (1, 0, 0.3))] + web(FIST_THUMB)
    return parts


def punch_parts():
    # a bare fist: curled tight, the fingertips buried in the palm, the thumb locked across the first two fingers
    B = [(86, 104, 78), (88, 105, 80), (88, 105, 80), (88, 106, 82)]
    parts = base_parts(knuckle=1.2) + fingers(B, root_x=-0.0015, len_k=0.97)
    th, (tip, d) = thumb("thumb", PUNCH_THUMB, [0.0118, 0.0106, 0.0096, 0.0088, 0.0078])
    parts += [th, thumb_nail("thumb_nail", tip, d, 0.0078, (1, 0, 0.2))] + web(PUNCH_THUMB)
    return parts


def open_parts(bends, thumb_pts, splay=None, nail_back=(-0.6, 0.8, 0)):
    parts = base_parts(knuckle=0.8) + fingers(bends, root_x=0.0005, splay=splay)
    th, (tip, d) = thumb("thumb", thumb_pts, [0.0118, 0.0106, 0.0096, 0.0088, 0.0078])
    parts += [th, thumb_nail("thumb_nail", tip, d, 0.0078, nail_back)] + web(thumb_pts)
    return parts


def build(name, parts):
    # creases: a point close to ANOTHER part's surface is darker (the skin tone is multiplied by the vertex colour)
    trees = []
    for o in parts:
        bm = bmesh.new(); bm.from_mesh(o.data); trees.append(BVHTree.FromBMesh(bm)); bm.free()
    for i, o in enumerate(parts):
        me = o.data
        col = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        tone = float(o.get("tone", 1.0))
        soft = o.name.startswith(("ridge", "knuckle", "thenar", "heel"))   # these swell out of the palm: no dark seam
        for v in me.vertices:
            near = 1.0
            for j, t in enumerate(trees):
                if j == i or o.name.startswith("ridge"): continue
                oth = parts[j].name
                if oth.startswith("ridge"): continue
                if soft and (oth == "palm" or oth.startswith(("thenar", "heel", "thumb"))): continue
                if o.name in ("palm", "thumb") and oth.startswith(("ridge", "knuckle", "thenar", "heel")): continue
                hit = t.find_nearest(v.co, 0.004)
                if hit[0] is not None: near = min(near, hit[3] / 0.004)
            k = tone * (0.5 + 0.5 * near ** 0.7)
            col.data[v.index].color = (k, k, k, 1.0)
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts: o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    ob = bpy.context.active_object; ob.name = name
    bpy.ops.object.shade_smooth()
    ob.data.color_attributes.active_color = ob.data.color_attributes["Col"]
    ob.data.color_attributes.render_color_index = 0
    mat = bpy.data.materials.get("skin")
    if mat is None:
        mat = bpy.data.materials.new("skin"); mat.use_nodes = True
        nt = mat.node_tree; bsdf = nt.nodes.get("Principled BSDF")
        vc = nt.nodes.new("ShaderNodeVertexColor"); vc.layer_name = "Col"
        mx = nt.nodes.new("ShaderNodeMixRGB"); mx.blend_type = "MULTIPLY"; mx.inputs[0].default_value = 1.0
        mx.inputs[1].default_value = (0.85, 0.66, 0.55, 1)
        nt.links.new(vc.outputs["Color"], mx.inputs[2]); nt.links.new(mx.outputs[0], bsdf.inputs["Base Color"])
        bsdf.inputs["Roughness"].default_value = 0.6
    ob.data.materials.append(mat)
    ob.data.calc_loop_triangles()
    print(name, "tris:", len(ob.data.loop_triangles))
    return ob


def export(ob, path):
    bpy.ops.object.select_all(action="DESELECT"); ob.hide_set(False); ob.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True, export_apply=True,
                              export_materials="EXPORT", export_vertex_color="ACTIVE", export_all_vertex_colors=False)


def mirrored(ob, name):
    left = ob.copy(); left.data = ob.data.copy(); left.name = name; bpy.context.scene.collection.objects.link(left)
    bm = bmesh.new(); bm.from_mesh(left.data)
    for v in bm.verts: v.co.x = -v.co.x
    bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    bm.to_mesh(left.data); bm.free()
    return left


OPEN_BENDS = [(12, 20, 12), (15, 23, 13), (19, 26, 14), (25, 30, 16)]          # relaxed, a little more toward the little finger
OPEN_SPLAY = [5.5, 1.5, -2.5, -7.0]
OPEN_THUMB = [(0.011, 0.027, 0.016), (0.018, 0.041, 0.038), (0.023, 0.051, 0.058), (0.027, 0.056, 0.073), (0.030, 0.058, 0.086)]
PINCH_BENDS = [(24, 92, 42), (22, 96, 44), (26, 92, 42), (76, 98, 62)]       # three hooked on the string, the little finger curled
PINCH_THUMB = [(0.011, 0.027, 0.016), (0.024, 0.037, 0.040), (0.034, 0.033, 0.058), (0.040, 0.023, 0.069), (0.042, 0.012, 0.074)]

made = {}
made["fist"] = build("fist_R", fist_parts())
made["punch"] = build("punch_R", punch_parts())
made["open"] = build("open_R", open_parts(OPEN_BENDS, OPEN_THUMB, OPEN_SPLAY))
made["pinch"] = build("pinch_R", open_parts(PINCH_BENDS, PINCH_THUMB, nail_back=(1, 0, 0.3)))
for k, ob in list(made.items()):
    export(ob, os.path.join(OUT, "%s_R.glb" % k))
    lf = mirrored(ob, "%s_L" % k)
    export(lf, os.path.join(OUT, "%s_L.glb" % k))
    lf.hide_render = True; lf.hide_set(True)
# a look at them, for checking: views of each right hand, side by side (and the grip channel's handle in the fist)
VIEWS = sys.argv[sys.argv.index("--") + 2] if "--" in sys.argv and len(sys.argv) > sys.argv.index("--") + 2 else ""
if VIEWS:
    scn = bpy.context.scene; scn.render.engine = "BLENDER_WORKBENCH"; scn.render.resolution_x = 420; scn.render.resolution_y = 420
    scn.render.film_transparent = False
    sh = scn.display.shading; sh.light = "STUDIO"; sh.color_type = "VERTEX"; sh.show_cavity = False; sh.show_shadows = True
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); scn.collection.objects.link(cam); scn.camera = cam
    cam.data.clip_start = 0.01; cam.data.lens = 60
    bpy.ops.mesh.primitive_cylinder_add(radius=0.0112, depth=0.2, location=(GRIP[0], 0, GRIP[1]), rotation=(math.radians(90), 0, 0))
    rod = bpy.context.active_object
    rm = bpy.data.materials.new("rod"); rm.diffuse_color = (0.25, 0.15, 0.08, 1); rod.data.materials.append(rm)
    for k, ob in made.items():
        for o in made.values(): o.hide_render = o is not ob
        rod.hide_render = k != "fist"
        for i, loc in enumerate([(-0.3, 0.0, 0.08), (-0.2, 0.2, 0.22), (0.3, 0.0, 0.05), (0.0, 0.3, 0.06), (0.16, -0.14, 0.26), (-0.12, 0.05, 0.33)]):
            cam.location = loc
            dd = Vector((0.012, 0, 0.05)) - Vector(loc); cam.rotation_euler = dd.to_track_quat("-Z", "Y").to_euler()
            scn.render.filepath = os.path.join(VIEWS, "_%s_view%d.png" % (k, i))
            bpy.ops.render.render(write_still=True)
