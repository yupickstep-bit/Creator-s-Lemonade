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
	if m.get("body", "") != "goblin" or m.get("boss", false): return ""
	var L: Array = data().get("goblin_kinds", [["sword", 1]])
	var tot := 0.0
	for k in L: tot += float(k[1])
	var r := randf() * tot
	for k in L:
		r -= float(k[1])
		if r <= 0.0: return str(k[0])
	return str(L[0][0])


static func model(id: String, glow := Color("#b05cff")) -> Node3D:
	return PropKit.make(id, glow, DIR)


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


## put the body's weapon in its hand (the hand bone's +Y runs to the fingertips, the weapon's +Y to its tip).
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
	var k := float(e.get("len", 0.5)) * box_h / _longest(str(e.model), w)
	w.scale = Vector3.ONE * k / maxf(0.001, _sk_units(S, look))
	var r: Array = e.get("rot", [0, 0, 0])
	w.rotation_degrees = Vector3(float(r[0]), float(r[1]), float(r[2]))
	# rigs carry their own scales (armature, bone rests): once it is in the world, measure it against the body and
	# set it right
	var want := float(e.get("len", 0.5)) * box_h
	w.tree_entered.connect(func(): w.get_tree().process_frame.connect(func(): _fit(w, look, want), CONNECT_ONE_SHOT), CONNECT_ONE_SHOT)
	return w


## make the weapon's longest side `want` long, measured in the body model's own space
static func _fit(w: Node3D, look: Node3D, want: float) -> void:
	if not is_instance_valid(w) or not is_instance_valid(look) or not w.is_inside_tree(): return
	var inv := look.global_transform.affine_inverse()
	var box := AABB(); var first := true
	for mi in w.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = (inv * (mi as MeshInstance3D).global_transform) * (mi as MeshInstance3D).get_aabb()
		box = a if first else box.merge(a); first = false
	if first: return
	var L := maxf(box.size.x, maxf(box.size.y, box.size.z))
	if L > 0.0001: w.scale *= want / L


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
