extends SceneTree
## How a monster comes to lie when it dies. The pack's death clips were made for a body that stands on two legs: whatever floats sinks under the
## ground in them, a long body dives into it head first, one giant leaps into the air. This walks every clip, asks where the skin of the body's
## trunk is (a wing or a leg may lie in the ground, the body may not) and writes how far the model must be held up or let down at each moment, so
## that it ends lying on the ground (data/monster_deaths.json, read by EnemyLook). Whatever stands upright and is thrown right over by its clip, as
## a beetle is, would end on its head: for it the clip stops where it lies flat ("flat"). What dies in the water sinks. After a new model or clip:
##   godot --headless --path . --script tools/anim_kit/deaths.gd
const OUT := "res://data/monster_deaths.json"
const STEPS := 10
const TRUNK := ["hips", "pelvis", "spine", "chest", "body", "abdomen", "core", "seg", "cap"]   # what a body's trunk is made of, by the bones' names (a row's own: "fall" "trunk")
const WATER := ["shark", "piranha", "eel", "jelly", "crab", "serpent", "kraken"]

func _initialize() -> void:
	await process_frame
	var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/enemy_models.json"))
	var rows: Array[String] = []; var flat: Array[String] = []
	for id: String in D.models:
		var P = load("res://assets/models/creatures/%s/%s.glb" % [id, id]) if id != "wisp" and not id in WATER else null
		if P == null: continue
		var C: Dictionary = (D.rigs.get(D.models[id].get("rig", ""), {}) as Dictionary).duplicate(); C.merge(D.models[id], true)
		var n: Node3D = (P as PackedScene).instantiate(); root.add_child(n)
		var ap: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]; var sk: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]
		var F: Dictionary = C.get("fall", {}); var skin := skin_of(n, sk, F); var roll := deg_to_rad(float(F.get("roll", 0.0)))
		if C.get("rig", "") == "people": n.position.y = -rest_low(n)   # (as the game sets them down: soles on the ground)
		pose(ap, str(C.idle)); var stand := lows(skin, sk, sk.global_transform); var H: float = stand.high - stand.low
		var clip := str(C.death); var ln: float = ap.get_animation(clip).length; var y: Array = []; var high := 0.0
		var over := thrown_over(ap, sk, clip, F) if roll == 0.0 and H > 0.95 * stand.wide else 0.0
		if over > 0.0: ln = over; flat.append('"%s": %.2f' % [id, over])
		for k in STEPS + 1:
			var t := ln * k / STEPS
			if roll == 0.0: pose(ap, clip, minf(t, ap.get_animation(clip).length - 0.001))   # (one that rolls over plays no clip: it lies there as it was)
			var q := lows(skin, sk, Transform3D(Basis(Vector3.BACK, roll * smoothstep(0.0, 1.0, float(k) / STEPS)), Vector3.ZERO) * sk.global_transform)
			if k == 0: high = maxf(0.0, q.low)
			var may := high * maxf(0.0, 1.0 - k / (STEPS * 0.7))   # what floats comes down by and by
			y.append([snappedf(t, 0.01), snappedf(-maxf(0.0, q.low - may) if q.low > may else maxf(0.0, -q.trunk), 0.01)])
		var off := absf(float(y[-1][1])) > 0.05 * H or n.position.y == 0.0 and rest_low(n) > 0.05 * H   # (one made high over the ground flies, and must know that its clip brings it down)
		print("%-26s %.2f m high, made %.2f over the ground%s" % [id, H, rest_low(n), ", at the end %.2f" % y[-1][1] if off else ""] + (", flat after %.2f s" % over if over > 0.0 else ""))
		if off: rows.append('  "%s": %s' % [id, JSON.stringify(y)])
		n.queue_free(); await process_frame
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string('{\n "_doc": "Made by tools/anim_kit/deaths.gd: how far a dying body is held up (or let down) at each second of its death clip, in metres of the model, so that it ends lying on the ground. A model without a row needs nothing. flat: the second at which its clip stops, because there it lies on its back.",\n "flat": {%s},\n "y": {\n%s\n }\n}\n' % [", ".join(flat), ",\n".join(rows)])
	f.close(); print("%d of %d models need it" % [rows.size(), D.models.size()]); quit()


## the second at which the clip has thrown the trunk on its back, if it goes on from there and stands it on its head (else 0)
func thrown_over(ap: AnimationPlayer, sk: Skeleton3D, clip: String, F: Dictionary) -> float:
	var b := -1; var ln := ap.get_animation(clip).length; var at := 0.0; var end := 0.0; var q0: Quaternion
	for i in sk.get_bone_count(): if b < 0 and is_trunk(sk.get_bone_name(i), F): b = i
	for k in 61:
		pose(ap, clip, minf(ln * k / 60.0, ln - 0.001)); var q := sk.get_bone_global_pose(b).basis.get_rotation_quaternion()
		if k == 0: q0 = q
		end = rad_to_deg(q0.angle_to(q))
		if at == 0.0 and end >= 88.0: at = ln * k / 60.0
	return at if end > 135.0 else 0.0


static func is_trunk(bone: String, F: Dictionary) -> bool:
	return ([F.trunk] if F.has("trunk") else TRUNK).any(func(t): return bone.begins_with(t))


func pose(ap: AnimationPlayer, clip: String, t := 0.0) -> void:
	ap.play(clip); ap.seek(t, true)


## the model's lowest point as it was modelled (EnemyLook._boxes)
func rest_low(n: Node3D) -> float:
	var lo := INF
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false): if m.mesh != null: lo = minf(lo, (n.global_transform.affine_inverse() * m.global_transform * m.get_aabb()).position.y)
	return lo


## some of the skin's points: the bones that carry each, and whether it belongs to the trunk
static func skin_of(n: Node3D, sk: Skeleton3D, F: Dictionary) -> Array:
	var pts: Array = []
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if m.skin == null or m.mesh == null: continue
		var to: Array = range(m.skin.get_bind_count()).map(func(b): return sk.find_bone(m.skin.get_bind_name(b)) if m.skin.get_bind_name(b) != "" else m.skin.get_bind_bone(b))
		for s in m.mesh.get_surface_count():
			var A := m.mesh.surface_get_arrays(s); var V: PackedVector3Array = A[Mesh.ARRAY_VERTEX]; var B: PackedInt32Array = A[Mesh.ARRAY_BONES]; var W: PackedFloat32Array = A[Mesh.ARRAY_WEIGHTS]
			var per := B.size() / maxi(1, V.size())
			for i in range(0, V.size(), 11):
				var by: Array = []; var top := 0
				for k in per:
					if W[i * per + k] <= 0.0: continue
					by.append([to[B[i * per + k]], m.skin.get_bind_pose(B[i * per + k]) * V[i], W[i * per + k]])
					if by[-1][2] > by[top][2]: top = by.size() - 1
				if not by.is_empty(): pts.append([by, is_trunk(sk.get_bone_name(by[top][0]), F)])
	return pts


## where the skin is now (X: where the skeleton stands): its lowest and highest point, and the trunk's underside (a twentieth of it may lie deeper)
static func lows(pts: Array, sk: Skeleton3D, X: Transform3D) -> Dictionary:
	var lo := INF; var hi := -INF; var tr: Array = []; var box: AABB
	for q in pts:
		var p := Vector3.ZERO
		for w in q[0]: p += (sk.get_bone_global_pose(w[0]) * (w[1] as Vector3)) * float(w[2])
		p = X * p; var y := p.y; box = AABB(p, Vector3.ZERO) if lo == INF else box.expand(p)
		lo = minf(lo, y); hi = maxf(hi, y)
		if q[1]: tr.append(y)
	tr.sort()
	return {"low": lo, "high": hi, "wide": maxf(box.size.x, box.size.z), "trunk": tr[tr.size() / 20] if not tr.is_empty() else lo}
