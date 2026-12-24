class_name MonsterGear
extends RefCounted
## What monsters hold and what they throw (owner, 20 Dec 2026: "if it's a goblin it should have a sword it attacks you
## with, a mushroom shoots spore clouds... some goblins should have staffs and shoot magic"). Our own models
## (tools/art_kit/scripts/monster_gear.py -> assets/models/monster_gear), dressed by PropKit's material slots.
## Numbers and which body holds what: data/monster_gear.json. Looks only, except goblins: each goblin rolls a kind
## (sword, archer, bomb or shaman) that decides how its "dagger" attack lands (Game.attack).

const DATA := "res://data/monster_gear.json"
const DIR := "res://assets/models/monster_gear/"

static var _d := {}
static var _len := {}       # model id -> its longest side, measured once


static func data() -> Dictionary:
	if _d.is_empty():
		var f := FileAccess.open(DATA, FileAccess.READ)
		if f: _d = JSON.parse_string(f.get_as_text())
		if not (_d is Dictionary) or _d.is_empty(): _d = {"hold": {}, "shots": {}, "goblin_kinds": [["sword", 1]]}
	return _d


static func tune(group: String, k: String, dflt: float) -> float:
	return float((data().get(group, {}) as Dictionary).get(k, dflt))


## which kind of a body this monster is (only goblins come in kinds; shamans are about 1 in 10)
static func kind_for(m: Dictionary) -> String:
	if m.has("gear"): return str(m.gear)   # (a crown's soldier: yorn_troops.gd)
	if m.get("body", "") != "goblin": return ""
	if m.get("boss", false): return "sword" if m.get("guardian", false) else ""   # a floor's lord carries the blade, and fights with it
	var L: Array = data().get("goblin_kinds", [["sword", 1]])
	var tot := 0.0
	for k in L: tot += float(k[1])
	var r := randf() * tot
	for k in L:
		r -= float(k[1])
		if r <= 0.0: return str(k[0])
	return str(L[0][0])


static func model(id: String, glow := Color("#b05cff")) -> Node3D:
	return PropKit.make(id, glow, DIR, {"leather": Color(str(data().get("leather", "#6b4a34")))})   # a sweat-dark strap: the props' own leather is pale and striped every haft like candy


static func _longest(id: String, n: Node3D) -> float:
	if _len.has(id): return _len[id]
	var box := AABB(); var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = (mi as MeshInstance3D).get_aabb()
		a = (mi as MeshInstance3D).transform * a
		box = a if first else box.merge(a); first = false
	var L := maxf(0.05, maxf(box.size.x, maxf(box.size.y, box.size.z)))
	_len[id] = L
	return L


## put the body's weapon in its hand. Most lie in a closed fist (Fist, below); an entry with its own "rot" is fixed to the
## hand bone as it is (that bone's +Y runs to the fingertips, the weapon's +Y to its tip), but for the clips that close the
## hand themselves (the "fight" library).
## Returns the weapon node, or null when the body holds nothing or has no hand.
static func hold(look: Node3D, body: String, kind: String, box_h: float) -> Node3D:
	if look == null: return null
	var H: Dictionary = data().hold
	var e: Dictionary = H.get(body + ":" + kind, H.get(body, {}))
	if e.is_empty(): return null
	var sk := look.find_children("*", "Skeleton3D", true, false)
	if sk.is_empty(): return null
	var S := sk[0] as Skeleton3D
	var hand := str(e.get("hand", "hand.R"))
	if S.find_bone(hand) < 0: return null
	var w := model(str(e.model), Color(str(e.get("glow", "#b05cff"))))
	if w == null: return null
	var at := BoneAttachment3D.new(); at.name = "gear"; at.bone_name = hand
	S.add_child(at)
	at.add_child(w)
	# the weapon's length is a share of the body's height, in the skeleton's own units
	var want := float(e.get("len", 0.5)) * box_h
	w.scale = Vector3.ONE * want / _longest(str(e.model), w) / maxf(0.001, _sk_units(S, look))
	if e.has("rot"):
		var r: Array = e.rot
		w.rotation_degrees = Vector3(float(r[0]), float(r[1]), float(r[2]))
	if hand == "hand.R" and S.find_bone("fingers.R") >= 0:
		var f := Fist.new(); f.name = "fist"; f.set_up(S, w, e, look)
		S.add_child(f)
	# rigs carry their own scales (armature, bone rests): once it is in the world, measure it against the body and
	# set it right
	w.tree_entered.connect(func(): w.get_tree().process_frame.connect(func(): _fit(w, look, want / _longest(str(e.model), w)), CONNECT_ONE_SHOT), CONNECT_ONE_SHOT)
	return w


## make one metre of the weapon's model `want` long in the body model's own space, however it is turned
static func _fit(w: Node3D, look: Node3D, want: float) -> void:
	if not is_instance_valid(w) or not is_instance_valid(look) or not w.is_inside_tree(): return
	var k := (look.global_transform.affine_inverse() * w.global_transform).basis.y.length()
	if k > 0.0001: w.scale *= want / k


## A weapon in a closed fist. The pack's clips were made with empty hands (fingers open, elbow to fingertips one straight
## line), so weapons grew out of the fingertips and hung through the floor. Each frame, on top of whatever clip plays: the
## fingers shut round the grip, the grip lies across the palm, and the wrist does its part. An arm that hangs carries the
## weapon up out of its own line ("rest"); thrown out, it brings the point into line, so a thrust leads with its point and a
## cut with its edge; over the head the weapon tips back. Numbers: monster_gear.json "fist", and "rest" / "grip" per weapon.
class Fist extends SkeletonModifier3D:
	var w: Node3D
	var hand := -1
	var shut := {}              # finger bone -> its turn when closed
	var yaw := 0.0              # where the knuckles run, about the hand's own +Y
	var pos := Vector3.ZERO     # the middle of the closed fist, in the hand's space
	var grip := 0.0             # how far up the weapon the fist holds it (metres of its model)
	var cock: Array = []        # [how steeply the hand points (-1 down .. 1 up), degrees the weapon stands out of the arm's line]
	var up := Vector3.UP        # the body's up, in the skeleton's space
	var out := 0.0              # the angle now (tests)
	var fing := -1              # the finger bone, and how far it turns from open to shut
	var far := 1.0
	var fixed := false          # an entry with its own "rot" stays as it was fixed ("home") till a clip closes the hand itself
	var home := Quaternion()
	var plumb := false          # a rider's lance: it stands straight up, the hand turned round to hold it so

	func set_up(S: Skeleton3D, weapon: Node3D, e: Dictionary, look: Node3D) -> void:
		var D: Dictionary = MonsterGear.data().fist
		w = weapon; hand = S.find_bone("hand.R"); grip = float(e.get("grip", 0.0))
		fixed = e.has("rot"); home = w.quaternion
		cock = (D.cock as Array).duplicate(true)
		for k in cock: if float(k[0]) <= float(D.hang): k[1] = float(e.get("rest", k[1]))
		var t := Transform3D(); var n: Node = S
		while n != null and n != look:
			if n is Node3D: t = (n as Node3D).transform * t
			n = n.get_parent()
		up = (t.basis.inverse() * Vector3.UP).normalized()
		# at rest the fingers lean a little to the palm's side: that tells which way the palm faces on every body
		var fb := S.find_bone("fingers.R"); var f := S.get_bone_rest(fb)
		yaw = -PI / 2.0 + atan2(-f.basis.y.z, f.basis.y.x) + deg_to_rad(float(D.palm))
		pos = MonsterGear._v3(D.at) * f.origin.length()
		var turn := Basis(Vector3.UP, yaw)          # +X the little finger's side, +Z the back of the hand
		shut[fb] = Quaternion(turn * Vector3.LEFT, deg_to_rad(float(D.curl))) * f.basis.get_rotation_quaternion()
		fing = fb; far = maxf(0.1, f.basis.get_rotation_quaternion().angle_to(shut[fb]))
		var tb := S.find_bone("thumb.R")
		if tb >= 0:
			var r: Array = D.thumb
			shut[tb] = Quaternion(Vector3.UP, deg_to_rad(float(r[0]))) * Quaternion(turn * Vector3.LEFT, deg_to_rad(float(r[1]))) * S.get_bone_rest(tb).basis.get_rotation_quaternion()

	func _process_modification_with_delta(_dt: float) -> void:
		var S := get_skeleton()
		if S == null or not is_instance_valid(w): return
		# a clip that closes the hand itself was made with a weapon in it (the "fight" library) and points it by itself
		var own := smoothstep(0.6, 0.95, 1.0 - S.get_bone_pose_rotation(fing).angle_to(shut[fing]) / far)
		var held := own if fixed else 1.0
		for b: int in shut: S.set_bone_pose_rotation(b, shut[b] if held >= 1.0 else S.get_bone_pose_rotation(b).slerp(shut[b], held))
		var s := S.get_bone_global_pose(hand).basis.y.normalized().dot(up)
		if plumb:
			var H := S.get_bone_global_pose(hand).basis.orthonormalized()
			S.set_bone_pose_rotation(hand, S.get_bone_pose_rotation(hand) * Quaternion(Vector3.UP, (H * Basis(Vector3.UP, yaw) * Vector3.LEFT).signed_angle_to(up - H.y * s, H.y)))
			w.rotation = Vector3(0.0, yaw, acos(s)); w.position = pos - w.basis.y * grip; return
		out = float(cock[-1][1])
		for i in range(1, cock.size()):
			if s <= float(cock[i][0]):
				out = lerpf(float(cock[i - 1][1]), float(cock[i][1]), smoothstep(float(cock[i - 1][0]), float(cock[i][0]), s)); break
		# the wrist takes some of it, the fist the rest
		var D: Dictionary = MonsterGear.data().fist
		var bend := clampf((out - float(D.wrist_mid)) * float(D.wrist_k), -float(D.wrist_max), float(D.wrist_max)) * (held - own)
		out = lerpf(out, float(D.own), own)
		S.set_bone_pose_rotation(hand, S.get_bone_pose_rotation(hand) * Quaternion(Basis(Vector3.UP, yaw) * Vector3.BACK, deg_to_rad(bend)))
		w.rotation = Vector3(0.0, yaw, deg_to_rad(out - bend))
		if fixed: w.quaternion = home.slerp(w.quaternion, own)
		w.position = (pos - w.basis.y * grip) * held


static func _v3(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


## how many model-space metres one skeleton unit is (the pack's rigs are often imported at 0.01 with a scaled armature)
static func _sk_units(S: Skeleton3D, root: Node3D) -> float:
	var t := Transform3D()
	var n: Node = S
	while n != null and n != root:
		if n is Node3D: t = (n as Node3D).transform * t
		n = n.get_parent()
	return maxf(0.0001, t.basis.get_scale().y)


## a shot's own model, sized and ready to fly, or null to keep the old ball
static func shot(tx: String, sz: float) -> Node3D:
	var e: Dictionary = data().shots.get(tx, {})
	if e.is_empty(): return null
	var w := model(str(e.model))
	if w == null: return null
	var root := Node3D.new()
	root.add_child(w)
	w.scale = Vector3.ONE * float(e.get("len", 0.4)) * sz / _longest(str(e.model), w)
	root.set_meta("spin", float(e.get("spin", 0.0)) * TAU)
	root.set_meta("face", e.get("face", false) or e.has("spin"))
	return root


## each frame: point the shot along its flight and turn it end over end
static func fly(n: Node3D, vel: Vector3, dt: float) -> void:
	if not n.has_meta("face") or not n.get_meta("face"): return
	var v := vel
	if v.length() < 0.05: return
	# the model's tip is its +Y: look along the flight with +Y forward
	var fwd := v.normalized()
	var up := Vector3.UP if absf(fwd.y) < 0.95 else Vector3.RIGHT
	var b := Basis.looking_at(fwd, up)            # -Z forward
	b = b * Basis(Vector3.RIGHT, -PI / 2.0)        # turn so +Y is forward
	var sp: float = n.get_meta("spin", 0.0)
	if sp != 0.0:
		var a: float = n.get_meta("ang", 0.0) + sp * dt
		n.set_meta("ang", a)
		b = b * Basis(Vector3.RIGHT, a)
	n.basis = b.scaled(n.basis.get_scale())


## a drifting spore cloud: soft puffs of a sickly yellow-green that swell and churn as it comes for you
static func spore_cloud(sz: float, c: Color) -> Node3D:
	var root := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(c.r, c.g, c.b, 0.42)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var sm := SphereMesh.new(); sm.radius = 0.22; sm.height = 0.44; sm.radial_segments = 8; sm.rings = 5
	for i in 6:
		var p := MeshInstance3D.new(); p.mesh = sm; p.material_override = mat
		var a := float(i) / 6.0 * TAU
		p.position = Vector3(cos(a) * 0.18, sin(a * 2.0) * 0.08, sin(a) * 0.18) * sz
		p.scale = Vector3.ONE * sz * (0.8 + 0.12 * (i % 3))
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(p)
	var pod := shot("spore", sz * 0.8)
	if pod: root.add_child(pod)
	root.set_meta("cloud", true)
	return root


static func churn(n: Node3D, t: float) -> void:
	if not n.has_meta("cloud"): return
	var s0: float = n.get_meta("s0", 1.0)
	var k := 1.0 + 0.08 * sin(t * 3.1)
	n.basis = Basis(Vector3.UP, t * 0.9).scaled(Vector3(k, 1.0 / k, k) * s0)


# ---------------------------------------------------------------- soft shots: magic, sparks, fire (yours and the monsters')

static var _soft := {}   # "kind|colour" -> its material (a soft picture that always faces you)
static var _quad: QuadMesh
static var _band := {}   # Vector2(left, right height) -> a wave's piece


## a shot with no solid thing to it: a soft glow that fades out at its edge ("orb": a hot middle in its colour's haze;
## "flame": a ragged, see-through tongue of fire; "puff": pale dust). It used to be one hard, flat ball for everything.
static func glow(kind: String, c: Color) -> MeshInstance3D:
	if _quad == null: _quad = QuadMesh.new(); _quad.size = Vector2(tune("soft_tune", "size", 0.42), tune("soft_tune", "size", 0.42))
	var mi := MeshInstance3D.new()
	mi.mesh = _quad
	mi.material_override = soft_mat(kind, c)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func soft_mat(kind: String, c: Color) -> StandardMaterial3D:
	var k := "%s|%s" % [kind, c.to_html(false)]
	if kind == "flame": k = "flame|%d" % (randi() % 3)
	if _soft.has(k): return _soft[k]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; m.billboard_keep_scale = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var hot := 0.55 if kind == "puff" else tune("soft_tune", "hot", 1.4)   # a little over white, so the middle blooms (dust doesn't)
	m.albedo_color = Color(hot, hot, hot, tune("soft_tune", "flame_a", 0.75) if kind == "flame" else 1.0)
	m.albedo_texture = _flame_tex(int(k.get_slice("|", 1))) if kind == "flame" else _orb_tex(c, kind == "puff")
	_soft[k] = m
	return m


static func _orb_tex(c: Color, puff: bool) -> Texture2D:
	var gr := Gradient.new()
	if puff:
		gr.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		gr.colors = PackedColorArray([Color(c, 0.42), Color(c, 0.22), Color(c, 0.0)])
	else:
		gr.offsets = PackedFloat32Array([0.0, 0.16, 0.36, 0.65, 1.0])
		gr.colors = PackedColorArray([c.lerp(Color.WHITE, 0.85), c.lerp(Color.WHITE, 0.6), Color(c, 0.75), Color(c, 0.22), Color(c, 0.0)])
	var t := GradientTexture2D.new()
	t.gradient = gr; t.width = 64; t.height = 64
	t.fill = GradientTexture2D.FILL_RADIAL; t.fill_from = Vector2(0.5, 0.5); t.fill_to = Vector2(1.0, 0.5)
	return t


## one piece of a slash's wave: an upright band of light, white in its middle, across the way it flies. The pieces of
## one slash widen as they spread (wave_fit), so they stay one unbroken curve (they were a row of round fireballs).
## `wh`: how high it stands at its left and right side, so neighbours meet
static func wave(c: Color, wh: Vector2) -> MeshInstance3D:
	var k := "wave|" + c.to_html(false)
	if not _soft.has(k):
		var gr := Gradient.new()
		gr.offsets = PackedFloat32Array([0.0, 0.3, 0.44, 0.5, 0.56, 0.7, 1.0])
		var hot := c.lerp(Color.WHITE, 0.75)
		gr.colors = PackedColorArray([Color(c, 0.0), Color(c, 0.22), Color(c, 0.8), hot, Color(c, 0.8), Color(c, 0.22), Color(c, 0.0)])
		var t := GradientTexture2D.new()
		t.gradient = gr; t.width = 4; t.height = 64; t.fill_from = Vector2.ZERO; t.fill_to = Vector2(0.0, 1.0)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.texture_repeat = false
		var b := tune("soft_tune", "hot", 1.4)
		m.albedo_color = Color(b, b, b); m.albedo_texture = t
		_soft[k] = m
	if not _band.has(wh):
		var A := []; A.resize(Mesh.ARRAY_MAX)
		var V := PackedVector3Array(); var U := PackedVector2Array()
		for y in [0.5, 0.0, -0.5]:   # a row along the middle too, so its bright line runs straight
			V.append(Vector3(-0.5, y * wh.x, 0.0)); V.append(Vector3(0.5, y * wh.y, 0.0)); U.append(Vector2(0.0, 0.5 - y)); U.append(Vector2(1.0, 0.5 - y))
		A[Mesh.ARRAY_VERTEX] = V; A[Mesh.ARRAY_TEX_UV] = U; A[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 1, 3, 2, 2, 3, 4, 3, 5, 4])
		var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A); _band[wh] = am
	var mi := MeshInstance3D.new()
	mi.mesh = _band[wh]; mi.material_override = _soft[k]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## a wave's piece q (Game.eshots) as wide as its share of the curve at this distance; `wave` = its angle
static func wave_fit(q: Dictionary) -> void:
	var r: float = float(q.r0) + Vector2(q.vel.x, q.vel.z).length() * float(q.age)
	q.mesh.rotation.y = atan2(q.vel.x, q.vel.z)
	q.mesh.scale = Vector3(2.0 * r * tan(float(q.wave) / 2.0), tune("soft_tune", "wave_h", 0.7), 1.0)


## a ragged puff of fire: yellow-white inside, orange, then dark red wisps that thin to nothing
static func _flame_tex(i: int) -> Texture2D:
	var nz := FastNoiseLite.new(); nz.seed = 71 + i; nz.frequency = 0.055; nz.fractal_octaves = 3
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.22, 0.5, 0.8, 1.0])
	gr.colors = PackedColorArray([Color(0.35, 0.04, 0.0, 0.0), Color(0.75, 0.13, 0.02, 0.35), Color(1.0, 0.42, 0.06, 0.75), Color(1.0, 0.75, 0.25, 0.9), Color(1.0, 0.95, 0.7, 0.95)])
	const N := 48
	var img := Image.create(N, N, true, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var d := Vector2(x + 0.5 - N / 2.0, y + 0.5 - N / 2.0).length() / (N / 2.0)
			var v := 1.0 - d + nz.get_noise_2d(x, y) * 0.75 * (0.35 + d)
			img.set_pixel(x, y, gr.sample(clampf(v, 0.0, 1.0)) if d < 0.98 else Color(0.35, 0.04, 0.0, 0.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## a lingering pool on the ground: a ragged, uneven patch with a soft edge (tinted by its material; the damage reaches
## to about 0.9 of its half-width, where the patch still shows)
static var _pool: Texture2D
static func pool_tex() -> Texture2D:
	if _pool != null: return _pool
	var nz := FastNoiseLite.new(); nz.seed = 9; nz.frequency = 0.05; nz.fractal_octaves = 3
	const N := 96
	var img := Image.create(N, N, true, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var d := Vector2(x + 0.5 - N / 2.0, y + 0.5 - N / 2.0).length() / (N / 2.0)
			var n := nz.get_noise_2d(x, y)
			var edge := 1.0 - smoothstep(0.82, 0.99, d + n * 0.12)
			var v := clampf(0.62 + n * 0.9, 0.0, 1.0)
			img.set_pixel(x, y, Color(0.55 + 0.45 * v, 0.55 + 0.45 * v, 0.55 + 0.45 * v, edge * (0.45 + 0.55 * v)))
	img.generate_mipmaps()
	_pool = ImageTexture.create_from_image(img)
	return _pool


## little flames licking up from a burning pool (half-width 1; the pool's own node scales it)
static func pool_fire() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var q := QuadMesh.new(); q.size = Vector2(0.34, 0.34); q.material = soft_mat("flame", Color.WHITE)
	p.mesh = q; p.amount = 9; p.lifetime = 0.55; p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP; p.emission_ring_radius = 0.75; p.emission_ring_inner_radius = 0.0; p.emission_ring_height = 0.05
	p.direction = Vector3.UP; p.spread = 12.0; p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.35; p.initial_velocity_max = 0.8
	p.scale_amount_min = 0.5; p.scale_amount_max = 1.0
	var c := Curve.new(); c.add_point(Vector2(0.0, 0.3)); c.add_point(Vector2(0.25, 1.0)); c.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = c
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## what your own shot looks like: an arrow for a bow, the weapon itself when it is thrown (a spear, a hatchet, a
## chakram), a small tracer for a gun, a soft glow for magic. w_c: the weapon's colour.
static func your_shot(w: Dictionary, w_c: Color) -> Node3D:
	var pat := str(w.get("pat", ""))
	var gun: bool = pat == "scatter" or ItemArt.is_gun(ItemArt.key_for(w))
	if pat == "bow" and not gun:
		var a := shot("arrow", 1.0)
		if a != null: return a
	if pat in ["spear", "boomerang", "shuriken"] and not (w.get("art") is Array):
		var n: Node3D = ItemArt.model(w)
		if n != null:
			var b := ItemArt.bounds(n)
			var k := ItemArt.view_length(str(n.get_meta("held", "any"))) * tune("soft_tune", "thrown", 1.0) / maxf(0.01, maxf(b.size.x, maxf(b.size.y, b.size.z)))
			n.scale = Vector3.ONE * k; n.position = -b.get_center() * k
			var root := Node3D.new(); root.add_child(n)
			root.set_meta("face", true)
			root.set_meta("spin", 0.0 if pat == "spear" else tune("soft_tune", "spin", 2.4) * TAU)
			return root
	var o := glow("orb", w_c if not gun else w_c.lerp(Color("#ffe2a0"), 0.6))
	if gun: o.set_meta("small", true)
	return o
