"""The huge things, remodelled (made here, Dec 2026). Run:
   blender -b --python tools/art_kit/scripts/mega_models.py -- <out_dir> [name ...]
Writes <out_dir>/<name>.glb. Every model keeps the size, place and pivots of the block build it replaces, so the
game's own animation code (pivots it turns), hit pushes and collision still fit. Moving parts are separate objects
whose origin is their pivot (named below); the game finds them by name and turns them as before.
Material slots are only names; scripts/mega_art.gd dresses them with the painted sets from mega_tex.py
(local triplanar, so no UVs are needed and the texture stays put when a giant is drawn nearer and smaller).

  walker          the Wanderers (Orm, Hesk, Vael), unit size (x125): body; leg_n/leg_p (pivots +-0.2, 1.0, 0);
                  arm_n/arm_p (+-0.47, 1.82, 0). Slots stone, moss, glow
  ribs            the Bones of Kaul-Vorath (x70): spine, eleven ribs (three broken), the skull. Slots bone, hole
  sword           Oathcleaver in its hill (x70). Slots steel, glow, gold, grip, earth
  face            Ommorak, the face in the hill (x60), also the Sleeper: body; lid_n/lid_p (pivots +-0.5, 0.68, 0.66);
                  iris. Slots stone, moss, hole, glow
  whale           Lumeth (and the Hall's Thalassor, Orrin's skywhales): unit length 2, nose +z. Slots hide, belly
  colossus        the Colossus of the Depths (metres): legR/legL, up{hips, chest, back, core, armR, armL,
                  head{eyes, horns}, wing_n, wing_p}; one slot each ("body", "eye", "wing"): the game paints each part
                  stone, cracked or flesh as it wakes
  anelse          the stone angel of the Wyrmreach (metres, 10.7 tall). Slots stone, glow
  king            Vaseshamel, the Chained King (x150): body; head (pivot 0, 0.9, 0.02). Slots sand, gold, iron. His vertex
                  colour is stain and shade over his whole height (stain()), so no two stretches of skin look alike
  king_link       one link of his chains, metres: long along z, 5.6 inside (the pitch it is hung at), the hole along y. Slot iron
  king_pillar     one of his six chain pillars, 16 m, centred. Slot iron, stone
  peak            a crag of the Crown Range: radius 1 at the foot, 1 tall (the game stretches it). Slot rock
  nest_spike      a God Dragon's nest spike: 1 tall, foot radius 0.12, leaning out along +z. Slot bone
  orr_statue      a figure of the Standing Court at h = 180 (the game scales by h / 180): body, head. Slot stone
  orr_fallen      the fallen one, same scale. Slot stone
  orr_stair       the Hollow Stair (metres): fourteen steps (tops exactly at 22 m each), the top block, the gate
  orr_rib         one rib arch of the Ribfields at r = 112 (scaled by r / 112). Slot bone
  orr_skull       the skull at their end. Slots bone, hole
  orr_wall        a stretch of the Unfinished Wall (34 x 130 x 200), orr_wall_gap the ones with a gap. Slots stone, wood
  orr_tower       a leaning tower: base ring, shaft (0..160 along +y, the game stretches it), crown. Slot stone
  orr_hand        the Lowered Hand. Slot stone
  orr_helm        the Helm. Slots iron, stone
  strider         a Strider (metres): body; leg_0..3 (pivots +-10, 92, +-18). Slot hide
  stoneback       a Stoneback: a hill that breathes. Slots stone, moss
"""
import bpy, bmesh, sys, os, math, random
from mathutils import Vector, Matrix, Euler, noise

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "/tmp/mega"
ONLY = set(ARGS[1:])
os.makedirs(OUT, exist_ok=True)
P = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))   # Godot (x, y up, z) -> Blender (x, -z, y)


def clear():
	for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
	for m in list(bpy.data.meshes): bpy.data.meshes.remove(m)
	for t in list(bpy.data.textures): bpy.data.textures.remove(t)


def mat(name):
	m = bpy.data.materials.get(name)
	if m is None: m = bpy.data.materials.new(name)
	return m


# ---------------------------------------------------------------- primitives, built in Godot space into one bmesh

def _put(bm, src, M):
	"""copy bmesh src into bm under matrix M"""
	me = bpy.data.meshes.new("_t"); src.to_mesh(me); src.free()
	me.transform(M)
	bm.from_mesh(me); bpy.data.meshes.remove(me)


def eul(r): return Euler((r[0], r[1], r[2]), "XYZ").to_matrix().to_4x4()


def ell(bm, c, r, rot=(0, 0, 0), seg=20):
	s = bmesh.new(); bmesh.ops.create_uvsphere(s, u_segments=seg, v_segments=max(8, seg * 2 // 3), radius=1.0)
	_put(bm, s, Matrix.Translation(Vector(c)) @ eul(rot) @ Matrix.Diagonal((r[0], r[1], r[2], 1)))


def box(bm, c, size, rot=(0, 0, 0)):
	s = bmesh.new(); bmesh.ops.create_cube(s, size=1.0)
	_put(bm, s, Matrix.Translation(Vector(c)) @ eul(rot) @ Matrix.Diagonal((size[0], size[1], size[2], 1)))


def cyl(bm, a, b, r0, r1, seg=16, caps=True):
	"""a tapered limb from a to b (radius r0 at a, r1 at b), rounded at both ends"""
	a = Vector(a); b = Vector(b); d = b - a; L = d.length
	if L < 1e-6: return
	s = bmesh.new()
	bmesh.ops.create_cone(s, cap_ends=True, cap_tris=False, segments=seg, radius1=r0, radius2=r1, depth=L)
	q = Vector((0, 0, 1)).rotation_difference(d.normalized())
	_put(bm, s, Matrix.Translation((a + b) / 2) @ q.to_matrix().to_4x4())
	if caps:
		ell(bm, a, (r0, r0, r0), seg=seg); ell(bm, b, (r1, r1, r1), seg=seg)


def chain(bm, pts, r0, r1, seg=14):
	"""a limb through several points, radius easing from r0 to r1"""
	n = len(pts) - 1
	for i in range(n):
		cyl(bm, pts[i], pts[i + 1], r0 + (r1 - r0) * i / n, r0 + (r1 - r0) * (i + 1) / n, seg)


def cone(bm, base, tip, r, seg=10):
	cyl(bm, base, tip, r, r * 0.04, seg, caps=False)


def poly(bm, verts, faces):
	s = bmesh.new(); vs = [s.verts.new(Vector(v)) for v in verts]
	for f in faces: s.faces.new([vs[i] for i in f])
	_put(bm, s, Matrix())


# ---------------------------------------------------------------- shaping

def _obj(bm, name="_w"):
	me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
	o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)
	return o


def _bake(o):
	dg = bpy.context.evaluated_depsgraph_get()
	me = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
	old = o.data; o.modifiers.clear(); o.data = me; bpy.data.meshes.remove(old)
	return o


def sculpt(bm, size, res=110, smooth=4, nscale=0.18, nstr=0.012, tris=4000, seed=0, craggy=0.0):
	"""fuse the primitives into one surface (voxel remesh), soften, weather with noise, cut to about `tris`"""
	o = _obj(bm)
	vs = size / res
	m = o.modifiers.new("r", "REMESH"); m.mode = "VOXEL"; m.voxel_size = vs; m.adaptivity = 0.0
	if smooth: s = o.modifiers.new("s", "SMOOTH"); s.factor = 0.6; s.iterations = smooth
	if nstr > 0:
		tx = bpy.data.textures.new("n%d" % seed, "CLOUDS"); tx.noise_scale = size * nscale; tx.noise_depth = 3
		tx.noise_basis = "VORONOI_CRACKLE" if craggy > 0.5 else "BLENDER_ORIGINAL"
		d = o.modifiers.new("d", "DISPLACE"); d.texture = tx; d.strength = size * nstr; d.mid_level = 0.5
		d.texture_coords = "LOCAL"
		tx2 = bpy.data.textures.new("f%d" % seed, "CLOUDS"); tx2.noise_scale = size * nscale * 0.25
		d2 = o.modifiers.new("d2", "DISPLACE"); d2.texture = tx2; d2.strength = size * nstr * 0.35; d2.texture_coords = "LOCAL"
	_bake(o)
	n = len(o.data.polygons) * 2
	if n > tris:
		dm = o.modifiers.new("x", "DECIMATE"); dm.ratio = max(0.01, tris / n); _bake(o)
	return o


def hard(bm, bevel=0.0, seg=1, chips=0.0, size=1.0, seed=0, keep_tops=False):
	"""boxes kept crisp: a bevel, then (optionally) chipped edges that never lift a flat top"""
	o = _obj(bm)
	if bevel > 0:
		b = o.modifiers.new("b", "BEVEL"); b.width = bevel; b.segments = seg; b.limit_method = "ANGLE"
		_bake(o)
	if chips > 0:
		bm2 = bmesh.new(); bm2.from_mesh(o.data)
		bmesh.ops.subdivide_edges(bm2, edges=[e for e in bm2.edges if e.calc_length() > size * 0.08], cuts=3, use_grid_fill=True)
		bm2.normal_update()
		for v in bm2.verts:
			n = v.normal
			if keep_tops and n.y > 0.7: continue
			k = noise.noise(v.co / (size * 0.12) + Vector((seed, seed * 2, 0)))
			d = Vector((n.x, 0.0, n.z)) if keep_tops else n
			v.co -= d * abs(k) * chips * size
		bm2.to_mesh(o.data); bm2.free()
	return o


def part(name, pieces, pivot=(0, 0, 0), parent=None, parent_pivot=(0, 0, 0), smooth=True):
	"""join the shaped pieces [(slot, obj)] into one object called name, origin at pivot (Godot space)"""
	objs = []
	for slot, o in pieces:
		o.data.materials.clear(); o.data.materials.append(mat(slot)); objs.append(o)
	bpy.ops.object.select_all(action="DESELECT")
	for o in objs: o.select_set(True)
	bpy.context.view_layer.objects.active = objs[0]
	if len(objs) > 1: bpy.ops.object.join()
	o = bpy.context.view_layer.objects.active; o.name = name; o.data.name = name
	o.data.transform(Matrix.Translation(-Vector(pivot)))
	o.data.transform(P)
	for p in o.data.polygons: p.use_smooth = smooth
	if parent is not None:
		o.parent = parent; o.location = P @ (Vector(pivot) - Vector(parent_pivot))
	else: o.location = P @ Vector(pivot)
	return o


def stain(o, size, seed=0):
	"""vertex colour: big soft patches of weather, dark runs down the skin, and shade in the hollows (multiplies the painted set)"""
	from mathutils.bvhtree import BVHTree
	me = o.data; ca = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT"); s = Vector((seed * 3.1, seed * 1.7, 0)); R = rnd(seed)
	bvh = BVHTree.FromPolygons([v.co for v in me.vertices], [p.vertices for p in me.polygons])
	rays = [Vector((R.gauss(0, 1), R.gauss(0, 1), R.gauss(0, 1) + 0.6)).normalized() for i in range(40)]   # more from above, like the sky
	for i, v in enumerate(me.vertices):
		n = v.normal; open_, all_ = 0, 0
		for d in rays:
			if d.dot(n) < 0.08: continue
			all_ += 1; open_ += bvh.ray_cast(v.co + n * size * 0.004, d, size * 0.35)[0] is None
		sky = open_ / max(1, all_)
		big = noise.noise(v.co / (size * 0.22) + s); mid = noise.noise(v.co / (size * 0.08) + s)
		run = noise.noise(Vector((v.co.x / (size * 0.035), v.co.y / (size * 0.035), v.co.z / (size * 0.4))) + s)
		k = (0.55 + 0.5 * sky) * (1.0 + 0.55 * big + 0.3 * mid + 0.3 * min(0.15, run))
		k = max(0.3, min(1.3, k)); w = max(0.0, min(1.0, 0.5 + big))
		ca.data[i].color = (k, k * (0.93 + 0.07 * w), k * (0.82 + 0.18 * w), 1.0)
	me.color_attributes.active_color_index = 0; me.color_attributes.render_color_index = 0


def empty(name, pivot, parent=None, parent_pivot=(0, 0, 0)):
	e = bpy.data.objects.new(name, None); bpy.context.collection.objects.link(e)
	if parent is not None: e.parent = parent; e.location = P @ (Vector(pivot) - Vector(parent_pivot))
	else: e.location = P @ Vector(pivot)
	return e


def export(name):
	bpy.ops.object.select_all(action="SELECT")
	bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", use_selection=True, export_yup=True,
		export_apply=True, export_normals=True, export_texcoords=False, export_materials="EXPORT", export_vertex_color="ACTIVE")   # "PLACEHOLDER" writes no slot names: every giant fell back to plain stone
	t = sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH")
	print("MEGA wrote %s: %d objects, ~%d faces" % (name, len(bpy.data.objects), t))


def rnd(seed): return random.Random(seed)


# ---------------------------------------------------------------- the Vast

def m_walker():
	R = rnd(3)
	b = bmesh.new()
	ell(b, (0, 1.05, 0), (0.34, 0.2, 0.25)); ell(b, (0, 1.42, 0.02), (0.40, 0.40, 0.28)); ell(b, (0, 1.70, -0.07), (0.44, 0.27, 0.33))
	for s in (-1, 1): ell(b, (s * 0.36, 1.84, 0), (0.2, 0.17, 0.21)); ell(b, (s * 0.2, 1.3, 0.16), (0.16, 0.18, 0.12))
	ell(b, (0, 2.0, 0.1), (0.17, 0.17, 0.17)); ell(b, (0, 2.1, 0.2), (0.18, 0.05, 0.08)); ell(b, (0, 1.93, 0.18), (0.14, 0.07, 0.1))
	ell(b, (0, 2.0, 0.27), (0.04, 0.07, 0.05), (0.3, 0, 0))
	for i in range(26):   # the crags on its back: it is a mountain that walks
		a = R.uniform(-1.3, 1.3); y = R.uniform(1.25, 1.95); rr = R.uniform(0.05, 0.12)
		ell(b, (math.sin(a) * 0.42, y, -0.28 - math.cos(a) * 0.08 + R.uniform(-0.04, 0.02)), (rr, rr * R.uniform(0.7, 1.3), rr), (R.random(), R.random(), R.random()), 8)
	body = sculpt(b, 1.2, res=120, nscale=0.1, nstr=0.02, tris=9000, seed=1, craggy=1)
	m = bmesh.new()
	for s in (-1, 1): ell(m, (s * 0.36, 1.97, -0.02), (0.16, 0.05, 0.16))
	ell(m, (0, 1.92, -0.12), (0.34, 0.07, 0.24)); ell(m, (0, 2.15, 0.06), (0.15, 0.05, 0.13))
	moss = sculpt(m, 0.8, res=70, nscale=0.05, nstr=0.03, tris=1600, seed=2)
	g = bmesh.new()
	for s in (-1, 1): ell(g, (s * 0.075, 2.07, 0.245), (0.035, 0.018, 0.02))
	glow = _obj(g)
	stain(part("body", [("stone", body), ("moss", moss), ("glow", glow)]), 1.2, 3)
	for nm, s in (("leg_n", -1), ("leg_p", 1)):
		l = bmesh.new(); pv = Vector((s * 0.2, 1.0, 0))
		cyl(l, pv, pv + Vector((0, -0.5, 0.03)), 0.155, 0.13); cyl(l, pv + Vector((0, -0.5, 0.03)), pv + Vector((0, -0.92, 0)), 0.13, 0.15)
		ell(l, pv + Vector((0, -0.96, 0.08)), (0.18, 0.08, 0.25)); ell(l, pv + Vector((0, -0.48, 0.1)), (0.09, 0.09, 0.07))
		for i in range(5): ell(l, pv + Vector((s * R.uniform(-0.1, 0.1), -R.uniform(0.1, 0.85), R.uniform(-0.12, 0.1))), (0.06, 0.08, 0.06), (R.random(), 0, R.random()), 8)
		stain(part(nm, [("stone", sculpt(l, 1.1, res=100, nscale=0.08, nstr=0.02, tris=2600, seed=3 + s, craggy=1))], pv), 1.2, 4 + s)
	for nm, s in (("arm_n", -1), ("arm_p", 1)):
		a = bmesh.new(); pv = Vector((s * 0.47, 1.82, 0))
		cyl(a, pv, pv + Vector((0, -0.5, 0.03)), 0.13, 0.11); cyl(a, pv + Vector((0, -0.5, 0.03)), pv + Vector((0, -0.92, 0.02)), 0.11, 0.12)
		ell(a, pv + Vector((0, -1.02, 0.02)), (0.14, 0.13, 0.15)); ell(a, pv + Vector((0, 0.03, 0)), (0.15, 0.13, 0.15))
		for i in range(3): ell(a, pv + Vector((s * 0.05, -R.uniform(0.2, 0.8), -0.1)), (0.05, 0.07, 0.05), (R.random(), 0, 0), 8)
		stain(part(nm, [("stone", sculpt(a, 1.1, res=100, nscale=0.08, nstr=0.02, tris=2200, seed=7 + s, craggy=1))], pv), 1.2, 8 + s)


def m_ribs():
	b = bmesh.new(); R = rnd(5)
	z = -1.6
	while z <= 1.72:   # the spine: vertebrae with their spines up
		ell(b, (-0.62, 0.1, z), (0.1, 0.09, 0.07)); cone(b, (-0.62, 0.15, z), (-0.66, 0.3, z - 0.02), 0.035, 6)
		for s in (-1, 1): ell(b, (-0.62 + s * 0.1, 0.12, z), (0.06, 0.03, 0.03))
		z += 0.18
	for i in range(11):
		rz = -1.35 + i * 0.235
		segs = 3 if i % 4 == 3 else 7
		pts = []
		for k in range(0, segs + 1):
			t = math.pi * k / 7.0
			pts.append((-0.01 - 0.61 * math.cos(t), 0.1 + 0.85 * math.sin(t), rz + 0.02 * math.sin(t * 2)))
		chain(b, pts, 0.042, 0.03 if segs == 7 else 0.035, 10)
		if segs < 7: ell(b, pts[-1], (0.05, 0.03, 0.05), (R.random(), R.random(), 0), 8)   # broken end
	# the skull
	ell(b, (-0.05, 0.3, 2.0), (0.3, 0.25, 0.34)); ell(b, (-0.05, 0.19, 2.32), (0.2, 0.13, 0.2)); ell(b, (-0.05, 0.36, 2.18), (0.3, 0.07, 0.14))
	for s in (-1, 1): cyl(b, (-0.05 + s * 0.22, 0.42, 1.9), (-0.05 + s * 0.42, 0.62, 1.62), 0.06, 0.015, 8)
	ell(b, (-0.05, 0.03, 2.3), (0.22, 0.05, 0.2), (0.25, 0, 0))
	bone = sculpt(b, 3.4, res=330, smooth=2, nscale=0.02, nstr=0.002, tris=16000, seed=11)
	h = bmesh.new()
	for sx in (-0.2, 0.1): ell(h, (sx, 0.34, 2.33), (0.08, 0.07, 0.05))
	ell(h, (-0.05, 0.2, 2.5), (0.07, 0.04, 0.03))
	part("ribs", [("bone", bone), ("hole", _obj(h))])


def m_sword():
	R = rnd(9)
	e = bmesh.new()
	ell(e, (0, -0.05, 0), (0.64, 0.2, 0.6))
	for i in range(14):
		a = R.uniform(0, 6.28); r = R.uniform(0.25, 0.6)
		ell(e, (math.cos(a) * r, 0.08, math.sin(a) * r), (R.uniform(0.04, 0.1),) * 3, (R.random(), R.random(), 0), 8)
	earth = sculpt(e, 1.3, res=90, nscale=0.06, nstr=0.03, tris=2400, seed=12, craggy=1)
	# the blade: a long flat diamond, point down in the hill
	bl = bmesh.new()
	vs = [(0, -0.4, 0), (-0.13, 0.25, 0), (0, 0.25, 0.035), (0.13, 0.25, 0), (0, 0.25, -0.035),
		(-0.15, 1.7, 0), (0, 1.7, 0.04), (0.15, 1.7, 0), (0, 1.7, -0.04)]
	fs = [(0, 2, 1), (0, 3, 2), (0, 4, 3), (0, 1, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 4, 8, 7), (4, 1, 5, 8), (5, 6, 7, 8)]
	poly(bl, vs, fs)
	blade = hard(bl, 0.004, 1)
	gl = bmesh.new()
	for s in (-1, 1): poly(gl, [(-0.012, 0.3, s * 0.03), (0.012, 0.3, s * 0.03), (0.012, 1.62, s * 0.035), (-0.012, 1.62, s * 0.035)], [(0, 1, 2, 3) if s > 0 else (3, 2, 1, 0)])
	glow = _obj(gl)
	g = bmesh.new()
	chain(g, [(-0.5, 1.8, 0), (-0.25, 1.74, 0), (0, 1.75, 0), (0.25, 1.74, 0), (0.5, 1.8, 0)], 0.05, 0.05, 10)
	for s in (-1, 1): ell(g, (s * 0.52, 1.82, 0), (0.07, 0.07, 0.07))
	ell(g, (0, 1.75, 0), (0.12, 0.09, 0.08)); ell(g, (0, 2.4, 0), (0.1, 0.1, 0.1)); cyl(g, (0, 2.32, 0), (0, 2.5, 0), 0.04, 0.02, 8)
	gold = sculpt(g, 1.2, res=200, smooth=2, nstr=0.0, tris=3000, seed=13)
	gr = bmesh.new()
	for i in range(8): cyl(gr, (0, 1.82 + i * 0.06, 0), (0, 1.86 + i * 0.06, 0), 0.05, 0.05, 10)
	grip = sculpt(gr, 0.6, res=80, smooth=1, nstr=0.0, tris=1200, seed=14)
	gem = bmesh.new(); ell(gem, (0, 2.4, 0.09), (0.035, 0.035, 0.02)); ell(gem, (0, 2.4, -0.09), (0.035, 0.035, 0.02))
	s = part("sword", [("earth", earth)])
	blade_o = part("blade", [("steel", blade), ("glow", glow), ("gold", gold), ("grip", grip), ("glow", _obj(gem))], (0, 0, 0), smooth=False)
	blade_o.rotation_euler = (0, -0.04, 0)   # Godot's tilt of 0.04 about z is -0.04 about Blender's y


def m_face():
	R = rnd(15)
	b = bmesh.new()
	ell(b, (0, -0.1, 0), (1.5, 1.0, 0.8))
	ell(b, (0, 0.62, 0.55), (0.85, 0.12, 0.2)); ell(b, (0, 0.6, 0.62), (0.7, 0.07, 0.12))              # brow
	for s in (-1, 1):
		ell(b, (s * 0.62, 0.18, 0.55), (0.32, 0.18, 0.28)); ell(b, (s * 1.32, 0.15, 0.1), (0.13, 0.32, 0.18))  # cheekbones, ears
		ell(b, (s * 0.5, 0.42, 0.52), (0.3, 0.22, 0.12))
	poly(b, [(0, 0.55, 0.78), (-0.17, -0.02, 0.86), (0.17, -0.02, 0.86), (0, -0.04, 1.06), (0, 0.5, 0.6), (-0.2, -0.05, 0.6), (0.2, -0.05, 0.6)],
		[(0, 1, 3), (0, 3, 2), (1, 2, 3), (4, 5, 1, 0), (4, 0, 2, 6), (5, 6, 2, 1)])
	ell(b, (0, 0.0, 0.88), (0.2, 0.06, 0.12))                                                          # nostrils' ledge
	ell(b, (0, -0.22, 0.74), (0.42, 0.06, 0.12)); ell(b, (0, -0.31, 0.72), (0.36, 0.05, 0.1))          # lips
	ell(b, (0, -0.55, 0.58), (0.45, 0.22, 0.3))                                                        # chin
	for i in range(10): ell(b, (R.uniform(-1.4, 1.4), R.uniform(-0.8, -0.5), R.uniform(-0.6, 0.7)), (0.12, 0.08, 0.12), (R.random(), R.random(), 0), 8)
	# the sockets are cut in: the body around them stays, the hole slot fills them dark
	stone = sculpt(b, 3.2, res=170, nscale=0.05, nstr=0.006, tris=12000, seed=16)
	for p in stone.data.vertices:   # press the eye sockets in
		for s in (-1, 1):
			d = Vector((p.co.x - s * 0.5, p.co.y - 0.42, p.co.z - 0.62))
			if d.length < 0.3: p.co.z -= (0.3 - d.length) * 0.9
	h = bmesh.new()
	for s in (-1, 1): ell(h, (s * 0.5, 0.42, 0.42), (0.25, 0.25, 0.22))
	ell(h, (0, -0.265, 0.76), (0.32, 0.02, 0.06))
	m = bmesh.new(); ell(m, (0, 0.66, -0.15), (1.2, 0.22, 0.72)); ell(m, (0.8, 0.5, -0.3), (0.5, 0.2, 0.5)); ell(m, (-0.9, 0.4, -0.2), (0.4, 0.2, 0.5))
	moss = sculpt(m, 3.0, res=90, nscale=0.04, nstr=0.02, tris=2400, seed=17)
	part("body", [("stone", stone), ("hole", _obj(h)), ("moss", moss)])
	ir = bmesh.new()
	for s in (-1, 1): ell(ir, (s * 0.5, 0.42, 0.64), (0.13, 0.13, 0.06))
	part("iris", [("glow", _obj(ir))])
	for nm, s in (("lid_n", -1), ("lid_p", 1)):
		l = bmesh.new(); pv = Vector((s * 0.5, 0.68, 0.66))
		ell(l, pv + Vector((0, -0.26, 0.1)), (0.32, 0.28, 0.08)); ell(l, pv + Vector((0, -0.5, 0.12)), (0.3, 0.04, 0.07))
		part(nm, [("stone", sculpt(l, 0.8, res=70, nscale=0.04, nstr=0.01, tris=900, seed=18 + s))], pv)


def m_whale():
	b = bmesh.new()
	chain(b, [(0, 0.0, -0.95), (0, 0.01, -0.6), (0, 0.02, -0.1), (0, 0.0, 0.45), (0, -0.02, 0.85)], 0.05, 0.25, 20)
	ell(b, (0, 0, 0.1), (0.32, 0.26, 0.75)); ell(b, (0, 0.0, 0.72), (0.27, 0.22, 0.3)); ell(b, (0, -0.06, 0.95), (0.18, 0.12, 0.1))
	for s in (-1, 1):
		ell(b, (s * 0.45, -0.1, 0.25), (0.28, 0.03, 0.1), (0, s * -0.4, s * -0.3))
		ell(b, (s * 0.24, 0.02, -1.08), (0.24, 0.025, 0.11), (0, s * 0.35, 0))
	ell(b, (0, 0.24, -0.35), (0.02, 0.07, 0.12), (0.4, 0, 0))
	body = sculpt(b, 2.2, res=170, smooth=6, nscale=0.04, nstr=0.002, tris=7000, seed=19)
	bb = bmesh.new()
	ell(bb, (0, -0.07, 0.15), (0.27, 0.2, 0.78))
	for i in range(9): ell(bb, ((i - 4) * 0.045, -0.24, 0.45), (0.012, 0.012, 0.45))   # throat grooves
	belly = sculpt(bb, 1.8, res=150, smooth=3, nstr=0.0, tris=2400, seed=20)
	part("whale", [("hide", body), ("belly", belly)])


# ---------------------------------------------------------------- the Colossus (metres)

def m_colossus():
	R = rnd(21)
	for nm, s in (("legR", -1), ("legL", 1)):
		l = bmesh.new(); pv = Vector((s * 0.85, 2.7, 0))
		cyl(l, pv, pv + Vector((0, -1.3, 0.05)), 0.62, 0.55); cyl(l, pv + Vector((0, -1.3, 0.05)), pv + Vector((0, -2.3, 0)), 0.52, 0.5)
		ell(l, pv + Vector((0, -1.32, 0.42)), (0.42, 0.36, 0.3)); ell(l, pv + Vector((0, -2.46, 0.22)), (0.68, 0.24, 0.92))
		for t in (-0.4, 0, 0.4): ell(l, pv + Vector((t, -2.52, 1.0)), (0.18, 0.14, 0.2))
		ell(l, pv + Vector((s * 0.4, -0.2, 0)), (0.3, 0.45, 0.5))
		part(nm, [("body", sculpt(l, 3.2, res=120, nscale=0.06, nstr=0.012, tris=3600, seed=22 + s, craggy=1))], pv)
	up_pv = Vector((0, 2.6, 0))
	up = empty("up", up_pv)
	h = bmesh.new(); ell(h, up_pv + Vector((0, 0.3, 0)), (1.38, 0.5, 0.82)); ell(h, up_pv + Vector((0, 0.15, 0.82)), (0.55, 0.3, 0.2))
	part("hips", [("body", sculpt(h, 3.0, res=110, nscale=0.06, nstr=0.012, tris=2400, seed=24, craggy=1))], up_pv, up, up_pv)
	c = bmesh.new()
	ell(c, up_pv + Vector((0, 1.95, 0)), (1.85, 1.15, 1.02)); ell(c, up_pv + Vector((0, 0.95, 0.05)), (1.25, 0.42, 0.85))
	for s in (-1, 1): ell(c, up_pv + Vector((s * 0.8, 2.25, 0.62)), (0.75, 0.5, 0.42))
	for i in range(3): ell(c, up_pv + Vector((0, 1.2 + i * 0.35, 0.78)), (0.45, 0.14, 0.2))
	ell(c, up_pv + Vector((0, 2.05, 1.0)), (0.6, 0.6, 0.15))                    # the ring round the core
	part("chest", [("body", sculpt(c, 4.0, res=130, nscale=0.05, nstr=0.01, tris=6000, seed=25, craggy=1))], up_pv, up, up_pv)
	k = bmesh.new(); ell(k, up_pv + Vector((0, 2.05, 1.18)), (0.36, 0.36, 0.08))
	part("core", [("eye", _obj(k))], up_pv, up, up_pv)
	bk = bmesh.new()
	for sp in ((0, 2.9, 0.9), (-0.8, 2.4, 0.7), (0.8, 2.4, 0.7), (0, 1.8, 0.6)):
		cone(bk, up_pv + Vector((sp[0], sp[1], -0.9)), up_pv + Vector((sp[0], sp[1] + 0.9 * sp[2], -0.9 - 1.6 * sp[2])), sp[2] * 0.45, 8)
	for s in (-1, 1):
		ell(bk, up_pv + Vector((s * 2.25, 3.05, 0)), (0.8, 0.42, 0.9)); ell(bk, up_pv + Vector((s * 2.4, 2.8, 0)), (0.7, 0.3, 0.8))
		cone(bk, up_pv + Vector((s * 2.4, 3.3, 0)), up_pv + Vector((s * 2.7, 4.1, -0.2)), 0.22, 8)
	part("back", [("body", sculpt(bk, 5.0, res=150, nscale=0.05, nstr=0.008, tris=4000, seed=26, craggy=1))], up_pv, up, up_pv)
	for nm, s in (("armR", -1), ("armL", 1)):
		a = bmesh.new(); pv = up_pv + Vector((s * 2.45, 2.75, 0))
		cyl(a, pv, pv + Vector((0, -1.9, 0.05)), 0.56, 0.5); cyl(a, pv + Vector((0, -1.9, 0.05)), pv + Vector((0, -3.6, 0)), 0.55, 0.62)
		ell(a, pv + Vector((0, -4.3, 0)), (0.78, 0.68, 0.76)); ell(a, pv + Vector((0, -1.95, -0.3)), (0.4, 0.35, 0.3))
		for t in (-0.3, 0.0, 0.3): cone(a, pv + Vector((t, -4.5, 0.55)), pv + Vector((t * 1.2, -4.6, 1.0)), 0.13, 6)
		ell(a, pv + Vector((s * 0.6, -4.3, 0)), (0.18, 0.18, 0.8))
		part(nm, [("body", sculpt(a, 5.4, res=140, nscale=0.05, nstr=0.01, tris=4200, seed=27 + s, craggy=1))], pv, up, up_pv)
	hpv = up_pv + Vector((0, 3.1, 0.15))
	hd = bmesh.new()
	ell(hd, hpv + Vector((0, 0.88, 0)), (0.82, 0.78, 0.8)); ell(hd, hpv + Vector((0, 0.3, 0.12)), (0.88, 0.22, 0.82))
	ell(hd, hpv + Vector((0, 1.12, 0.62)), (0.75, 0.16, 0.25)); ell(hd, hpv + Vector((0, 0.65, 0.78)), (0.2, 0.3, 0.18))
	head = part("head", [("body", sculpt(hd, 2.2, res=110, nscale=0.05, nstr=0.01, tris=3000, seed=29, craggy=1))], hpv, up, up_pv)
	ey = bmesh.new()
	for s in (-1, 1): ell(ey, hpv + Vector((s * 0.38, 1.0, 0.8)), (0.19, 0.075, 0.06))
	part("eyes", [("eye", _obj(ey))], hpv, head, hpv)
	hn = bmesh.new()
	for s in (-1, 1): chain(hn, [hpv + Vector((s * 0.5, 1.5, 0)), hpv + Vector((s * 0.85, 2.0, -0.1)), hpv + Vector((s * 1.0, 2.6, -0.35))], 0.24, 0.03, 10)
	part("horns", [("body", sculpt(hn, 2.6, res=110, smooth=2, nscale=0.05, nstr=0.004, tris=1400, seed=30))], hpv, head, hpv)
	for nm, s in (("wing_n", -1), ("wing_p", 1)):
		wpv = up_pv + Vector((s * 0.9, 2.6, -1.1))
		pts = [(0, 0), (s * 4.6, 1.9), (s * 5.4, 0.2), (s * 4.2, -0.6), (s * 3.2, 0.1), (s * 2.4, -0.9), (s * 1.4, -0.2), (0, -0.8)]
		mb = bmesh.new()
		vs = [wpv + Vector((x, y, -abs(x) * 0.12)) for x, y in pts]
		cen = wpv + Vector((s * 2.6, 0.2, -0.3))
		for i in range(len(vs)):
			poly(mb, [vs[i], vs[(i + 1) % len(vs)], cen], [(0, 1, 2) if s > 0 else (2, 1, 0)])
		mem = _obj(mb)
		bn = bmesh.new()
		for tip in ((s * 4.6, 1.9), (s * 5.4, 0.2), (s * 3.2, 0.1), (s * 1.4, -0.2)):
			cyl(bn, wpv, wpv + Vector((tip[0], tip[1], -abs(tip[0]) * 0.12)), 0.12, 0.04, 8)
		bones = sculpt(bn, 6.0, res=160, smooth=1, nstr=0.0, tris=1600, seed=31)
		part(nm, [("wing", mem), ("body", bones)], wpv, up, up_pv)


# ---------------------------------------------------------------- the Wyrmreach and the Sunscorch

def m_anelse():
	R = rnd(33)
	p = bmesh.new()
	box(p, (0, 0.6, 0), (2.6, 1.2, 1.8)); box(p, (0, 1.25, 0), (2.3, 0.15, 1.55)); box(p, (0, 0.06, 0), (2.9, 0.15, 2.1))
	plinth = hard(p, 0.04, 2, chips=0.04, size=2.6, seed=34)
	b = bmesh.new()
	cyl(b, (0, 1.2, 0), (0, 6.0, 0), 1.05, 0.62, 24)                               # the robe
	for i in range(9):                                                              # its folds
		a = -1.2 + i * 0.3
		cyl(b, (math.sin(a) * 0.98, 1.25, math.cos(a) * 0.7), (math.sin(a) * 0.55, 6.0, math.cos(a) * 0.4), 0.12, 0.05, 8)
	ell(b, (0, 7.4, 0), (1.0, 1.55, 0.62)); ell(b, (0, 6.1, 0), (0.72, 0.4, 0.5))   # torso, girdle
	for s in (-1, 1): ell(b, (s * 0.95, 8.6, 0), (0.42, 0.36, 0.42))                 # shoulders
	cyl(b, (0, 8.8, 0), (0, 9.35, 0.05), 0.26, 0.24)
	ell(b, (0, 9.95, 0.05), (0.42, 0.55, 0.46)); ell(b, (0, 10.0, -0.12), (0.5, 0.62, 0.48))  # head, veil
	cyl(b, (0, 10.1, -0.2), (0, 7.8, -0.55), 0.5, 0.75, 14)
	for s in (-1, 1):                                                                # arms down to the hilt
		chain(b, [(s * 1.05, 8.55, 0), (s * 1.15, 7.2, 0.55), (s * 0.35, 6.05, 1.55)], 0.3, 0.22, 12)
		ell(b, (s * 0.16, 5.95, 1.88), (0.22, 0.25, 0.2))
	stone = sculpt(b, 11.0, res=220, smooth=3, nscale=0.02, nstr=0.0015, tris=14000, seed=35)
	w = bmesh.new()
	for s in (-1, 1):                                                                # wings: rows of long feathers
		root = Vector((s * 0.6, 8.6, -0.55))
		for row, (ln, n, rise) in enumerate(((4.8, 9, 2.6), (3.6, 8, 1.6), (2.4, 7, 0.9))):
			for i in range(n):
				t = i / (n - 1)
				tip = root + Vector((s * (0.8 + ln * (0.35 + 0.65 * t)), rise + 1.5 - t * (4.2 + row), -0.45 - row * 0.12 - t * 0.6))
				mid = root.lerp(tip, 0.5) + Vector((0, 0.5, -0.1))
				ell(w, mid, ((tip - root).length * 0.55, 0.3, 0.07), (0, 0, math.atan2(tip.y - root.y, tip.x - root.x)), 10)
		chain(w, [root, root + Vector((s * 1.6, 2.2, -0.3)), root + Vector((s * 3.4, 3.3, -0.5))], 0.32, 0.14, 10)
	wings = sculpt(w, 12.0, res=300, smooth=1, nscale=0.02, nstr=0.0008, tris=12000, seed=36)
	lt = bmesh.new()
	poly(lt, [(0, 0.35, 1.9), (-0.14, 0.9, 1.9), (0, 0.9, 1.97), (0.14, 0.9, 1.9), (0, 0.9, 1.83), (-0.12, 5.6, 1.9), (0, 5.6, 1.96), (0.12, 5.6, 1.9), (0, 5.6, 1.84)],
		[(0, 2, 1), (0, 3, 2), (0, 4, 3), (0, 1, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 4, 8, 7), (4, 1, 5, 8), (5, 6, 7, 8)])
	box(lt, (0, 5.8, 1.9), (1.4, 0.18, 0.22))
	part("angel", [("stone", plinth), ("stone", stone), ("stone", wings), ("glow", hard(lt, 0.01, 1))])


def m_king():
	b = bmesh.new()
	ell(b, (0, 0.2, 0), (0.44, 0.42, 0.27)); ell(b, (0, 0.5, 0.02), (0.48, 0.2, 0.28))   # chest sunk into the range
	for s in (-1, 1):
		ell(b, (s * 0.12, 0.38, 0.2), (0.16, 0.12, 0.08))                                   # wasted chest
		for i in range(4):   # ribs showing: from the breastbone round and down his sides, all above the plates at his foot (mega.json foot)
			pts = []
			for j in range(6):
				x = 0.035 + j * 0.066; y = 0.36 - i * 0.06 + 0.03 * math.sin(j * 0.55) - 0.0025 * j * j
				pts.append((s * x, y, 0.27 * math.sqrt(max(0.0, 1 - (x / 0.44) ** 2 - ((y - 0.2) / 0.42) ** 2)) + 0.004))
			chain(b, pts, 0.021, 0.013, 8)
		chain(b, [(s * 0.05, 0.6, 0.2), (s * 0.2, 0.59, 0.24), (s * 0.4, 0.62, 0.14)], 0.03, 0.035, 10)   # collar bones
	cyl(b, (0, 0.62, 0), (0, 0.82, 0.02), 0.11, 0.1)
	cl = bmesh.new()   # the mantle: a high collar and a robe over the shoulders
	ell(cl, (0, 0.62, -0.02), (0.56, 0.1, 0.32)); cyl(cl, (0, 0.6, -0.12), (0, 0.86, -0.16), 0.24, 0.28, 18)
	for s in (-1, 1):   # arms, set out as the old build had them, wrists in iron
		M = Matrix.Translation(Vector((s * 0.55, 0.62, 0))) @ eul((-0.35, 0, s * 0.5))
		a = M @ Vector((0, 0, 0)); e = M @ Vector((0, -0.3, 0.03)); w = M @ Vector((0, -0.58, 0))
		cyl(b, a, e, 0.12, 0.09); cyl(b, e, w, 0.09, 0.08); ell(b, M @ Vector((0, -0.66, 0.02)), (0.08, 0.09, 0.07))
		ell(cl, a + Vector((0, 0.03, 0)), (0.17, 0.12, 0.17))
	body = sculpt(b, 1.6, res=200, smooth=2, nscale=0.04, nstr=0.006, tris=12000, seed=40)
	mantle = sculpt(cl, 1.4, res=120, nscale=0.05, nstr=0.006, tris=3000, seed=41)
	ir = bmesh.new()
	for s in (-1, 1):
		M = Matrix.Translation(Vector((s * 0.55, 0.62, 0))) @ eul((-0.35, 0, s * 0.5))
		cyl(ir, M @ Vector((0, -0.5, 0)), M @ Vector((0, -0.6, 0)), 0.14, 0.14, 12)
	iron = sculpt(ir, 1.2, res=110, smooth=1, nstr=0.0, tris=1200, seed=42)
	stain(part("body", [("sand", body), ("sand", mantle), ("iron", iron)]), 1.2, 1)
	hp = Vector((0, 0.9, 0.02))
	h = bmesh.new()
	ell(h, hp + Vector((0, 0.1, 0)), (0.14, 0.18, 0.16)); ell(h, hp + Vector((0, 0.13, 0.12)), (0.12, 0.04, 0.05))
	ell(h, hp + Vector((0, 0.06, 0.15)), (0.03, 0.06, 0.04)); ell(h, hp + Vector((0, 0.17, 0.1)), (0.1, 0.03, 0.06))
	cyl(h, hp + Vector((0, 0.0, 0.12)), hp + Vector((0, -0.2, 0.17)), 0.12, 0.05, 14)   # the long beard
	for i in range(5): cyl(h, hp + Vector((-0.08 + i * 0.04, 0.0, 0.13)), hp + Vector((-0.06 + i * 0.03, -0.22, 0.16)), 0.03, 0.01, 6)
	for s in (-1, 1): ell(h, hp + Vector((s * 0.14, 0.1, 0)), (0.03, 0.05, 0.04))
	head = sculpt(h, 0.5, res=130, nscale=0.04, nstr=0.006, tris=3600, seed=43)
	cr = bmesh.new()
	cyl(cr, hp + Vector((0, 0.24, 0)), hp + Vector((0, 0.31, 0)), 0.17, 0.18, 24)
	for i in range(7):
		a = -1.2 + i * 0.4
		cone(cr, hp + Vector((math.sin(a) * 0.17, 0.3, math.cos(a) * 0.17)), hp + Vector((math.sin(a) * 0.19, 0.42 + (i % 2) * 0.03, math.cos(a) * 0.19)), 0.035, 6)
	crown = sculpt(cr, 0.5, res=130, smooth=1, nstr=0.0, tris=1600, seed=44)
	stain(part("head", [("sand", head), ("gold", crown)], hp), 1.2, 2)


def m_king_link():
	r = 0.95; w = 1.45 + r; L = 2.8 - 1.45; path = []   # wire radius, half the width and half the straight, along the wire's middle
	for e in (1, -1): path += [(e * w * math.cos(a), e * (L + w * math.sin(a))) for a in [i * math.pi / 5 for i in range(6)]]
	n = len(path); seg = 7; vs = []; fs = []
	for i in range(n):
		x, z = path[i]; a = path[(i + 1) % n]; b = path[i - 1]; t = Vector((a[0] - b[0], 0, a[1] - b[1])).normalized(); out = Vector((t.z, 0, -t.x))
		for j in range(seg):
			q = j * math.tau / seg; k = r * (1.0 + 0.09 * noise.noise(Vector((i * 1.3, j * 1.1, 4))))   # beaten, not turned
			vs.append(Vector((x, 0, z)) + (out * math.cos(q) + Vector((0, 1, 0)) * math.sin(q)) * k)
	for i in range(n):
		for j in range(seg): fs.append((i * seg + j, i * seg + (j + 1) % seg, ((i + 1) % n) * seg + (j + 1) % seg, ((i + 1) % n) * seg + j))
	b = bmesh.new(); poly(b, vs, fs); bmesh.ops.recalc_face_normals(b, faces=b.faces)
	part("king_link", [("iron", _obj(b))])


def m_king_pillar():
	b = bmesh.new()
	cyl(b, (0, -8, 0), (0, 7, 0), 4.2, 3.2, 12, caps=False); box(b, (0, -7.6, 0), (10, 1.0, 10))
	for i in range(3): cyl(b, (0, -4 + i * 4.5, 0), (0, -3.4 + i * 4.5, 0), 4.0 - i * 0.3, 3.9 - i * 0.3, 12, caps=False)
	stone = hard(b, 0.15, 1, chips=0.05, size=8.0, seed=45)
	t = bmesh.new()
	cyl(t, (0, 6.6, 0), (0, 8.0, 0), 3.5, 3.5, 12, caps=False)
	tor = bmesh.new(); bmesh.ops.create_cone(tor, cap_ends=True, segments=12, radius1=1.6, radius2=1.6, depth=0.8)
	_put(t, tor, Matrix.Translation(Vector((0, 8.6, 0))) @ eul((math.pi / 2, 0, 0)))
	iron = hard(t, 0.1, 1)
	part("king_pillar", [("stone", stone), ("iron", iron)], smooth=False)


def m_peak():
	R = rnd(46)
	b = bmesh.new()
	cyl(b, (0, -0.05, 0), (0, 1.0, 0), 1.0, 0.04, 24, caps=False)
	for i in range(7):
		a = R.uniform(0, 6.28); r = R.uniform(0.35, 0.8); hh = R.uniform(0.3, 0.75)
		cone(b, (math.cos(a) * r, -0.05, math.sin(a) * r), (math.cos(a) * r * 0.5, hh, math.sin(a) * r * 0.5), R.uniform(0.25, 0.45), 10)
	part("peak", [("rock", sculpt(b, 2.0, res=110, smooth=1, nscale=0.06, nstr=0.03, tris=4000, seed=47, craggy=1))])


def m_nest_spike():
	b = bmesh.new()
	chain(b, [(0, -0.05, 0), (0, 0.35, 0.03), (0, 0.7, 0.1), (0, 1.0, 0.22)], 0.12, 0.005, 12)
	for i in range(5): ell(b, (0, 0.1 + i * 0.16, 0.02 + i * 0.01), (0.12 - i * 0.02, 0.02, 0.12 - i * 0.02))
	part("nest_spike", [("bone", sculpt(b, 1.1, res=150, smooth=2, nscale=0.04, nstr=0.003, tris=1500, seed=48))])


# ---------------------------------------------------------------- Orrin's Silence (metres; statues at h = 180)

def m_orr_statue():
	R = rnd(50)
	b = bmesh.new()
	box(b, (0, 3, 0), (72, 6, 48))
	cyl(b, (0, 6, 0), (0, 98, 0), 32, 21, 28, caps=False)                         # the robe to the waist
	for i in range(12):
		a = -1.5 + i * 0.27 + R.uniform(-0.05, 0.05)
		cyl(b, (math.sin(a) * 31, 6, math.cos(a) * 20), (math.sin(a) * 20, 96, math.cos(a) * 14), 3.5, 1.5, 8)
	ell(b, (0, 112, 0), (25, 30, 14)); ell(b, (0, 96, 0), (22, 6, 15))               # chest, belt
	for s in (-1, 1):
		ell(b, (s * 27, 138, 0), (11, 9, 12))                                          # shoulders
		chain(b, [(s * 29, 137, 1), (s * 32, 110, 4), (s * 30, 82, 10)], 7.5, 6, 12) # arms down
		ell(b, (s * 29, 76, 11), (5.5, 7, 5))
		cyl(b, (s * 29, 140, -6), (s * 31, 20, -13), 6, 10, 10)                       # the mantle's fall
	cyl(b, (0, 144, 0), (0, 156, 0), 8, 8)
	body = sculpt(b, 190.0, res=170, nscale=0.04, nstr=0.006, tris=7000, seed=51)
	part("body", [("stone", body)])
	h = bmesh.new()
	ell(h, (0, 166, 0), (15, 18.4, 16)); ell(h, (0, 161, 8), (11, 8, 9)); ell(h, (0, 170, 12), (12, 3, 5))
	cyl(h, (0, 168, -4), (0, 150, -9), 17, 20, 16)                                    # a hood
	part("head", [("stone", sculpt(h, 45.0, res=90, nscale=0.05, nstr=0.006, tris=2200, seed=52))])


def m_orr_fallen():
	R = rnd(53)
	b = bmesh.new()
	box(b, (0, 3, 6), (72, 6, 48))
	cyl(b, (0, 12, 6), (0, 15, 10), 14, 14, 16)
	cyl(b, (0, 14, -4), (0, 22, -99), 24, 18, 24)                                    # the robe, lying along -z
	ell(b, (0, 20, -110), (25, 16, 28)); ell(b, (26, 14, -120), (16, 15, 17))
	chain(b, [(-27, 10, -112), (-40, 8, -80), (-52, 6, -55)], 7, 6, 10)
	for i in range(18):
		ell(b, (R.uniform(-45, 45), R.uniform(0, 8), R.uniform(-150, 20)), (R.uniform(4, 10),) * 3, (R.random(), R.random(), 0), 8)
	part("body", [("stone", sculpt(b, 200.0, res=170, nscale=0.04, nstr=0.006, tris=7000, seed=54))])


def m_orr_stair():
	b = bmesh.new()
	for i in range(14): box(b, (-364 + i * 56, 11 * (i + 1), 0), (56, 22 * (i + 1), 300))
	box(b, (540, 154, 0), (240, 308, 340))
	steps = hard(b, 1.2, 1, chips=0.025, size=60.0, seed=55, keep_tops=True)
	g = bmesh.new()
	for sd in (-1, 1): box(g, (560, 308 + 125, sd * 110), (40, 250, 40))
	box(g, (560, 308 + 250, 0), (40, 40, 260))
	gate = hard(g, 2.0, 1, chips=0.03, size=40.0, seed=56)
	part("stair", [("stone", steps), ("stone", gate)], smooth=False)


def m_orr_rib():
	b = bmesh.new(); r = 112.0
	pts = [(0, r * math.sin(k / 14 * math.pi), r * math.cos(k / 14 * math.pi)) for k in range(15)]
	chain(b, pts, 8.0, 6.5, 12)
	cyl(b, (-30, r * 0.98, 0), (30, r * 0.98, 0), 9, 9, 10)
	part("rib", [("bone", sculpt(b, 240.0, res=200, smooth=2, nscale=0.03, nstr=0.002, tris=3000, seed=57))])


def m_orr_skull():
	b = bmesh.new()
	ell(b, (0, 52, 0), (78, 62, 62)); ell(b, (60, 24, 0), (48, 22, 40)); ell(b, (20, 76, 0), (60, 18, 50))
	for s in (-1, 1): chain(b, [(-20, 100, s * 30), (-26, 130, s * 46), (-50, 150, s * 60)], 16, 4, 10)
	part("skull", [("bone", sculpt(b, 170.0, res=150, nscale=0.04, nstr=0.004, tris=6000, seed=58))], smooth=True)
	h = bmesh.new()
	for s in (-1, 1): ell(h, (62, 60, s * 30), (14, 16, 16))
	ell(h, (100, 28, 0), (6, 10, 14))
	o = _obj(h); o.name = "holes"
	part("holes", [("hole", o)])


def m_orr_wall(gap):
	b = bmesh.new()
	if not gap: box(b, (0, 65, 0), (34, 130, 200))
	else: box(b, (0, 65, -70), (34, 130, 60)); box(b, (0, 65, 70), (34, 130, 60)); box(b, (0, 115, 0), (34, 30, 80))
	for z in (-80.0, 80.0): box(b, (0, 75, z), (46, 150, 22))
	for i in range(5): box(b, (0, 132 + (i % 3) * 3, -90 + i * 45), (30, 6 + (i % 3) * 4, 30))   # the unfinished top course
	stone = hard(b, 1.5, 1, chips=0.02, size=60.0, seed=59 + gap)
	w = bmesh.new()
	if not gap:
		for i in range(3):   # the scaffold left standing
			box(w, (-24, 75 + i * 6, -60 + i * 60), (3, 150 + i * 12, 3)); box(w, (-24, 60 + i * 40, -30 + i * 20), (3, 3, 60))
	pieces = [("stone", stone)]
	if not gap: pieces.append(("wood", hard(w, 0.3, 1)))
	part("wall", pieces, smooth=False)


def m_orr_tower():
	b = bmesh.new(); cyl(b, (0, -3, 0), (0, 7, 0), 19, 19, 20, caps=False); box(b, (0, 6.5, 0), (40, 2, 40))
	part("base", [("stone", hard(b, 0.5, 1, chips=0.03, size=40.0, seed=61))], smooth=False)
	s = bmesh.new()
	cyl(s, (0, 0, 0), (0, 160, 0), 15, 11, 20, caps=False)
	for i in range(7): cyl(s, (0, 10 + i * 22, 0), (0, 12 + i * 22, 0), 15.6 - i * 0.55, 15.4 - i * 0.55, 20, caps=False)
	box(s, (0, 160, 0), (34, 8, 34))
	for i in range(4): box(s, (math.cos(i * 1.57) * 14, 166, math.sin(i * 1.57) * 14), (6, 6, 6))
	part("shaft", [("stone", hard(s, 0.4, 1, chips=0.025, size=30.0, seed=62))], smooth=False)


def m_orr_hand():
	b = bmesh.new()
	ell(b, (0, 7, 0), (34, 12, 28))
	for i in range(4):
		z = -19 + i * 12.5
		chain(b, [(26, 7, z), (52, 7, z), (72, 5, z), (92, 3, z)], 6.5, 4.5, 10)
	chain(b, [(5, 8, 24), (20, 9, 40), (35, 8, 50)], 7, 5.5, 10)
	chain(b, [(-20, 12, 0), (-72, 22, 0), (-115, 34, 0)], 15, 17, 14)
	part("hand", [("stone", sculpt(b, 220.0, res=170, nscale=0.04, nstr=0.006, tris=6000, seed=63))])


def m_orr_helm():
	b = bmesh.new()
	ell(b, (0, 0, 0), (52, 57.2, 59.8), seg=32)                                   # the dome (its lower half is under the ground)
	cyl(b, (0, -1, 0), (0, 3, 0), 54, 54, 32, caps=False)
	for i in range(9):   # rivets, set on the dome's surface
		y = 8 + (i % 3) * 14; k = math.sqrt(1 - (y / 57.2) ** 2)
		ell(b, (math.cos(i * 0.7) * 52 * k, y, math.sin(i * 0.7) * 59.8 * k), (2.5, 2.5, 2.5), seg=8)
	iron = sculpt(b, 120.0, res=180, smooth=1, nscale=0.04, nstr=0.004, tris=7000, seed=64)
	c = bmesh.new(); box(c, (50, 20, 0), (8, 40, 60)); cone(c, (0, 52, 0), (0, 82, 0), 5, 8)
	part("helm", [("iron", iron), ("iron", hard(c, 0.6, 1))])


def m_strider():
	b = bmesh.new()
	ell(b, (0, 96, 0), (16, 9, 30)); ell(b, (0, 100, -6), (13, 6, 20))
	chain(b, [(0, 102, 26), (0, 112, 33), (0, 120, 38)], 4.0, 2.6, 12)
	ell(b, (0, 124, 42), (4.5, 4, 8)); ell(b, (0, 122, 48), (2.5, 2, 4))
	for i in range(7): ell(b, (0, 104 - i * 0.6, 18 - i * 7), (2, 3, 3))   # spine ridge
	part("body", [("hide", sculpt(b, 80.0, res=160, smooth=4, nscale=0.04, nstr=0.004, tris=5000, seed=65))])
	for i, q in enumerate(((10, 18), (-10, 18), (10, -18), (-10, -18))):
		l = bmesh.new(); pv = Vector((q[0], 92, q[1]))
		chain(l, [pv, pv + Vector((0, -40, 2)), pv + Vector((0, -88, -1)), pv + Vector((0, -93, 2))], 1.9, 1.3, 10)
		ell(l, pv + Vector((0, -40, 2)), (2.2, 2.6, 2.2)); ell(l, pv + Vector((0, -93, 2)), (2.6, 1.2, 3.4))
		part("leg_%d" % i, [("hide", sculpt(l, 100.0, res=240, smooth=2, nstr=0.0, tris=1400, seed=66 + i))], pv)


def m_stoneback():
	R = rnd(70)
	b = bmesh.new()
	ell(b, (0, 0, 0), (28, 20, 28), seg=32)
	ell(b, (0, 6, 33), (7, 6, 10)); ell(b, (0, 4, 27), (9, 7, 6))
	for q in ((21, 17), (-21, 17), (21, -17), (-21, -17)): cyl(b, (q[0], -1, q[1]), (q[0], 7, q[1]), 7, 6, 12)
	for i in range(16):
		a = R.uniform(0, 6.28); r = R.uniform(4, 22)
		ell(b, (math.cos(a) * r, 20 * math.sqrt(max(0, 1 - (r / 28) ** 2)), math.sin(a) * r), (R.uniform(2, 5),) * 3, (R.random(), R.random(), 0), 8)
	stone = sculpt(b, 70.0, res=150, nscale=0.04, nstr=0.01, tris=6000, seed=71, craggy=1)
	m = bmesh.new(); ell(m, (0, 16, -2), (22, 6, 22)); ell(m, (8, 12, 10), (10, 5, 10))
	part("stoneback", [("stone", stone), ("moss", sculpt(m, 50.0, res=80, nscale=0.04, nstr=0.03, tris=2000, seed=72))])


MODELS = {"walker": m_walker, "ribs": m_ribs, "sword": m_sword, "face": m_face, "whale": m_whale, "colossus": m_colossus,
	"anelse": m_anelse, "king": m_king, "king_link": m_king_link, "king_pillar": m_king_pillar, "peak": m_peak, "nest_spike": m_nest_spike,
	"orr_statue": m_orr_statue, "orr_fallen": m_orr_fallen, "orr_stair": m_orr_stair, "orr_rib": m_orr_rib, "orr_skull": m_orr_skull,
	"orr_wall": lambda: m_orr_wall(0), "orr_wall_gap": lambda: m_orr_wall(1), "orr_tower": m_orr_tower, "orr_hand": m_orr_hand,
	"orr_helm": m_orr_helm, "strider": m_strider, "stoneback": m_stoneback}

for name, fn in MODELS.items():
	if ONLY and name not in ONLY: continue
	clear(); fn(); export(name)
