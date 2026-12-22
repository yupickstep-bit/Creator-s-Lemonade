class_name Harness
extends Node3D
## What ties a team to its carriage: collars (horses) or a yoke (oxen) on their necks, traces from those back to the
## swingletrees, reins from the bit through the collar to the rail before the driver, and a strap to the pole's end. The solid parts are our own models
## (tools/art_kit/scripts/props_v2.py: harness_collar, harness_yoke, harness_bar, and the pole and swingletrees on each
## carriage); the straps are drawn here between named spots on them, and follow as the animals walk and nod.
## Users: Transport.vmesh (coaches, your wagon, the trading caravan), Roads.wagon_mesh (the kingdoms' trade wagons).
## Numbers: data/transport.json coach.harness. Looks only.

const PIECES := 5             # how many straight lengths a sagging rein is drawn in

var straps: Array = []        # [from Node3D, to Node3D, radius, sag, pieces]
var necks: Array = []         # the two spots an ox yoke rests on
var yoke: Node3D = null
var mm: MultiMesh
var _drawn := false


static func cfg() -> Dictionary:
	return Transport.cfg().get("coach", {}).get("harness", {})


## harness a pair to a carriage model (PropKit coach_v2, wagon_v2, caravan_v2). team: the animal on the model's -X side, then
## the other. Null (nothing worn) when a model or a spot is missing.
static func rig(cart: Node3D, team: Array) -> Harness:
	if team.size() != 2 or team.any(func(b): return b == null): return null
	var spot := func(n: Node, nm: String) -> Node3D: return n.find_child(nm, true, false) as Node3D
	var tip: Node3D = spot.call(cart, "pole_tip")
	if tip == null: return null
	var C := cfg()
	var h := Harness.new(); h.name = "harness"
	var tug: Array = []; var terret: Array = []   # per side: 0..3 and 0..3, outermost -X first
	if str(team[0].kind) == "draft:ox":
		h.yoke = PropKit.make("harness_yoke")
		if h.yoke == null: h.free(); return null
		h.add_child(h.yoke)
		var O: Dictionary = C.get("ox", {})
		for b: PackBeast in team:
			var s := Node3D.new()
			if b.attach(str(O.get("bone", "neck_01")), s, Transform3D(Basis(), _v(O.get("at", [0, 1.3, 0.57])))) == null: s.free(); h.free(); return null
			h.necks.append(s)
		for i in 4: tug.append(spot.call(h.yoke, "tug_%d" % i))
		for i in 2: terret.append_array([spot.call(h.yoke, "terret_%d" % i), spot.call(h.yoke, "terret_%d" % i)])
		h._tie(spot.call(h.yoke, "pole_ring"), tip, "strap")
	else:
		var bar := PropKit.make("harness_bar")
		if bar == null: h.free(); return null
		tip.add_child(bar)
		var H: Dictionary = C.get("horse", {})
		var d := _v(H.get("dir", [0, 0.8, 0.6])).normalized()   # along the neck: the collar stands square to it, its top leaning back
		for i in 2:
			var col := PropKit.make("harness_collar", Color.WHITE, PropKit.DIR, {"leather": Color("#5a3e26")})
			if col == null or (team[i] as PackBeast).attach(str(H.get("bone", "neck_01")), col, Transform3D(Basis(Vector3.RIGHT, d.cross(Vector3.RIGHT), d), _v(H.get("at", [0, 1.4, 0.63])))) == null:
				if col != null: col.free()
				h.free(); return null
			var bit: Array = H.get("bit", ["head", [0.1, 1.57, 1.3]])
			for k in 2:
				tug.append(spot.call(col, "tug_%d" % k)); terret.append(spot.call(col, "terret_%d" % k))
				var ring := Node3D.new(); var at := _v(bit[1]); at.x *= -1.0 if k == 0 else 1.0
				if (team[i] as PackBeast).attach(str(bit[0]), ring, Transform3D(Basis(), at)) == null: ring.free()
				else: h._tie(ring, terret.back(), "rein")   # from the bit, through the collar's ring, to the driver
			h._tie(spot.call(bar, "bar_%d" % i), spot.call(col, "breast"), "strap")
	for i in 4:
		h._tie(tug[i], spot.call(cart, "tug_%d" % i), "trace")
		h._tie(terret[i], spot.call(cart, "rein_%d" % (i % 2)), "rein")
	h._strands()
	cart.add_child(h)
	return h


## a ridden horse's reins, from the bit to the rider's two hands (left, right: Node3Ds). Null without a horse's rig
static func reins(horse: PackBeast, hands: Array) -> Harness:
	if horse == null or horse.skeleton == null or not horse.model_id.begins_with("mount_"): return null
	var bit: Array = cfg().get("horse", {}).get("bit", ["head", [0.1, 1.57, 1.3]])
	var h := Harness.new(); h.name = "reins"
	for k in 2:
		var ring := Node3D.new(); var at := _v(bit[1]); at.x *= 1.0 if k == 0 else -1.0   # the animal looks along +z: its left is +x
		if horse.attach(str(bit[0]), ring, Transform3D(Basis(), at)) == null: ring.free()
		else: h._tie(ring, hands[k], "rein")
	h._strands()
	horse.add_child(h)
	return h


## the meshes the straps are drawn with
func _strands() -> void:
	var n := 0
	for s in straps: n += int(s[4])
	var cy := CylinderMesh.new(); cy.top_radius = 1.0; cy.bottom_radius = 1.0; cy.height = 1.0; cy.radial_segments = 6; cy.rings = 0
	var lm := StandardMaterial3D.new(); lm.albedo_color = Color("#3a2416"); lm.roughness = 0.65; cy.material = lm
	mm = MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = cy; mm.instance_count = n
	for i in n: mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, 0.5, 0)))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.custom_aabb = AABB(Vector3(-1.5, 0, 0), Vector3(3, 2, 4)); add_child(mi)


static func _v(a: Array) -> Vector3: return Vector3(float(a[0]), float(a[1]), float(a[2]))


func _tie(a: Node3D, b: Node3D, kind: String) -> void:
	if a == null or b == null: return
	var S: Array = cfg().get(kind, [0.01, 0.0])
	straps.append([a, b, float(S[0]), float(S[1]), PIECES if float(S[1]) > 0.0 else 1])


func _process(_dt: float) -> void:
	if _drawn:
		var cam := get_viewport().get_camera_3d()
		if cam == null or not is_visible_in_tree() or cam.global_position.distance_to(global_position) > float(cfg().get("near_m", 45.0)): return
	draw()


## lay the yoke on the necks and draw every strap between its two spots, as they stand now
func draw() -> void:
	_drawn = true
	var inv := global_transform.affine_inverse()
	if yoke != null:
		var a: Vector3 = inv * (necks[0] as Node3D).global_position; var b: Vector3 = inv * (necks[1] as Node3D).global_position
		var x := (b - a).normalized(); var z := x.cross(Vector3.UP).normalized()
		yoke.transform = Transform3D(Basis(x, z.cross(x), z), (a + b) / 2.0)
	var i := 0
	for s in straps:
		if not is_instance_valid(s[0]) or not is_instance_valid(s[1]): queue_free(); return   # the rider's hands were built anew
		var a: Vector3 = inv * (s[0] as Node3D).global_position; var b: Vector3 = inv * (s[1] as Node3D).global_position
		var n: int = s[4]; var p := a
		for k in n:
			var t := (k + 1.0) / n
			var q := a.lerp(b, t) - Vector3(0, float(s[3]) * 4.0 * t * (1.0 - t), 0)
			var d := q - p; var L := maxf(d.length(), 0.001); var y := d / L
			var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.UP).normalized()
			mm.set_instance_transform(i, Transform3D(Basis(x * float(s[2]), d, x.cross(y) * float(s[2])), (p + q) / 2.0))
			i += 1; p = q
