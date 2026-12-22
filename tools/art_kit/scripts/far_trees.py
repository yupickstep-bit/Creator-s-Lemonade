"""The trees of the far view (scripts/world2.gd `_far_plant`, some 100 to 500 m off): small groves of low-poly trees with the
outline of the near ones (oak_*, big_oak_*, pine_*, dead_tree in assets/models/nature, at the size the game draws them). Run:
   blender -b --python tools/art_kit/scripts/far_trees.py -- <out_dir>
Writes <out_dir>/far_trees.glb: one mesh a kind, in metres, foot at 0. No textures: the vertex colour is the light and dark in
the crown (times the instance's own colour), and its alpha says crown (1) or bark (0).
  oak1 / oak3        one broad crown on a trunk, a grove of three
  pine1 / pine3      stacked skirts of branches, thin at the top
  bare1 / bare3      leafless forks
  crystal1 / 3       the pale lands' crystals
  oak3_far ...       the same groves for the outer ring, a third of the faces
"""
import bpy, bmesh, sys, os, math, random
from mathutils import Vector, Matrix, noise

OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "/tmp/far"
os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)


def limb(bm, col, a, b, r0, r1, seg=3):
	"""a bare tapered stick (bark: alpha 0)"""
	a = Vector(a); b = Vector(b); q = Vector((0, 0, 1)).rotation_difference((b - a).normalized())
	s = [[bm.verts.new(p + q @ Vector((math.cos(i * math.tau / seg) * r, math.sin(i * math.tau / seg) * r, 0))) for i in range(seg)] for p, r in ((a, r0), (b, r1))]
	for i in range(seg):
		f = bm.faces.new((s[0][i], s[0][(i + 1) % seg], s[1][(i + 1) % seg], s[1][i]))
		for l in f.loops: l[col] = (0.75, 0.75, 0.75, 0.0)


def oak(bm, col, at, h, w, R, far=False):
	"""a broad crown of a few lobes: fused, roughened, cut down to some fifty faces, on a trunk of a third of its height"""
	t = bmesh.new()
	for i in range(5):
		a = i * math.tau / 5 + R.uniform(-0.4, 0.4); r = 0.0 if i == 0 else w * R.uniform(0.22, 0.3)
		bmesh.ops.create_icosphere(t, subdivisions=2, radius=1.0, matrix=Matrix.Translation((math.cos(a) * r, math.sin(a) * r, h * (0.7 if i == 0 else R.uniform(0.52, 0.68)))) @ Matrix.Diagonal((w * R.uniform(0.23, 0.28), w * R.uniform(0.23, 0.28), h * (0.34 if i == 0 else R.uniform(0.24, 0.3)), 1)))
	me = bpy.data.meshes.new("t"); t.to_mesh(me); t.free()
	o = bpy.data.objects.new("t", me); bpy.context.scene.collection.objects.link(o)
	m = o.modifiers.new("r", "REMESH"); m.mode = "VOXEL"; m.voxel_size = w * 0.055
	x = o.modifiers.new("x", "DECIMATE"); x.ratio = 0.05
	me2 = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); n = len(me2.polygons)
	x.ratio = 0.05 * (22 if far else 48) / max(1, sum(len(p.vertices) - 2 for p in me2.polygons))
	me2 = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
	bpy.data.objects.remove(o)
	_crown(bm, col, me2, at, h, w, 0.36, R)
	limb(bm, col, at, at + Vector((0, 0, h * 0.55)), w * 0.045, w * 0.03)
	if far: return
	for s in (-1, 1): limb(bm, col, at + Vector((0, 0, h * 0.28)), at + Vector((s * w * 0.2, s * w * 0.08, h * 0.55)), w * 0.022, w * 0.01)


def _crown(bm, col, me, at, h, w, lo, R):
	vs = [bm.verts.new(v.co * 1.0 + v.normal * R.uniform(-0.05, 0.09) * w + at) for v in me.vertices]
	for p in me.polygons:
		f = bm.faces.new([vs[i] for i in p.vertices]); f.smooth = True
		for l in f.loops:
			z = (l.vert.co.z - at.z) / h; k = 0.66 + 0.44 * max(0.0, min(1.0, (z - lo) / (1.0 - lo)))
			k *= 1.0 + 0.3 * noise.noise(l.vert.co * 1.7)
			l[col] = (k, k, k * 0.92, 1.0)


def pine(bm, col, at, h, w, R, far=False):
	"""skirts of branches one over another, each hanging lower at its points"""
	n = 2 if far else 5; seg = 4 if far else 6
	for i in range(n):
		t = i / n; z = h * (0.16 + 0.68 * t); far_up = h * 0.12 if far else 0.0; r = w * 0.5 * (1.0 - t) ** 0.8 + 0.05; top = z + h * (0.30 - 0.06 * t) + far_up * 4
		tip = bm.verts.new(at + Vector((0, 0, min(h, top)))); a0 = R.uniform(0, 6)
		ring = [bm.verts.new(at + Vector((math.cos(a0 + j * math.tau / (seg * 2)) * r * (1.0 if j % 2 else 0.62) * R.uniform(0.88, 1.1), math.sin(a0 + j * math.tau / (seg * 2)) * r * (1.0 if j % 2 else 0.62), z + (0.0 if j % 2 else h * 0.045)))) for j in range(seg * 2)]
		for j in range(seg * 2):
			f = bm.faces.new((ring[j], ring[(j + 1) % (seg * 2)], tip)); f.smooth = True
			for l in f.loops: k = (0.62 if l.vert is tip else (1.08 if ring.index(l.vert) % 2 else 0.7)) * (0.86 + 0.24 * t); l[col] = (k, k, k, 1.0)
	limb(bm, col, at, at + Vector((0, 0, h * 0.4)), w * 0.05, w * 0.035)


def crystal(bm, col, at, h, w, R, far=False):
	for i in range(2 if far else 4):
		a = R.uniform(0, 6.28); lean = Vector((math.cos(a), math.sin(a), 0)) * w * (0.0 if i == 0 else 0.35); t = h * (1.0 if i == 0 else R.uniform(0.4, 0.7))
		n0 = len(bm.faces); limb(bm, col, at + lean * 0.3, at + lean + Vector((0, 0, t * 0.75)), w * 0.13, w * 0.1, 4); limb(bm, col, at + lean + Vector((0, 0, t * 0.75)), at + lean * 1.3 + Vector((0, 0, t)), w * 0.1, 0.005, 4)
		bm.faces.ensure_lookup_table()
		for f in bm.faces[n0:]:
			for l in f.loops: k = 0.7 + 0.4 * min(1.0, (l.vert.co.z - at.z) / h); l[col] = (k, k, k, 1.0)


def bare(bm, col, at, h, w, R, far=False):
	limb(bm, col, at, at + Vector((0, 0, h * 0.42)), w * 0.06, w * 0.04)
	for i in range(3 if far else 4):
		a = i * math.tau / 4 + R.uniform(-0.5, 0.5); e = at + Vector((math.cos(a) * w * 0.28, math.sin(a) * w * 0.28, h * R.uniform(0.66, 0.78)))
		limb(bm, col, at + Vector((0, 0, h * R.uniform(0.3, 0.42))), e, w * 0.032, w * 0.018)
		if far: continue
		for s in (-1, 1): limb(bm, col, e, e + Vector((math.cos(a + s * 0.7) * w * 0.2, math.sin(a + s * 0.7) * w * 0.2, h * R.uniform(0.12, 0.26))), w * 0.016, w * 0.004)


# height and width of the near trees as the game draws them (model size x land_art.json scale x 0.8..1.25)
KINDS = {"oak": (oak, 4.4, 4.5), "pine": (pine, 4.8, 2.3), "bare": (bare, 3.4, 2.4), "crystal": (crystal, 1.9, 1.7)}
SPOT = [(-2.4, -1.6), (2.6, -1.1), (-0.3, 2.8)]
for name, (fn, h, w) in KINDS.items():
	for count, far in ((1, False), (3, False), (3, True)):
		R = random.Random(name + str(count)); bm = bmesh.new(); col = bm.loops.layers.color.new("Color")
		for i in range(count):
			k = R.uniform(0.82, 1.18) if count > 1 else 1.0; s = SPOT[i] if count > 1 else (0, 0)
			fn(bm, col, Vector((s[0], s[1], 0)), h * k * R.uniform(0.95, 1.05), w * k, R, far)
		me = bpy.data.meshes.new(name + str(count) + ("_far" if far else "")); bm.to_mesh(me); bm.free()
		me.color_attributes.active_color_index = 0; me.color_attributes.render_color_index = 0   # or the file goes out without it
		me.materials.append(bpy.data.materials.get("far") or bpy.data.materials.new("far"))
		o = bpy.data.objects.new(me.name, me); bpy.context.scene.collection.objects.link(o)
		print("FAR", me.name, "tris", sum(len(p.vertices) - 2 for p in me.polygons), "size", [round(v, 2) for v in o.dimensions])
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "far_trees.glb"), export_format="GLB", export_yup=True, export_normals=True, export_texcoords=False,
	export_materials="EXPORT", export_vertex_color="ACTIVE", export_all_vertex_colors=False)
