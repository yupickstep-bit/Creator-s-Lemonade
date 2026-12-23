class_name Fauna
extends Node3D
## Harmless wildlife in the wild lands (in the spirit of the JS fdFauna*): rabbits that hop and bolt,
## deer that graze and run, birds that circle overhead and scatter, fish that jump in lakes.
## A handful at a time around you, like the JS cap; they come and go as you walk, where you aren't looking (Game.unseen).
## They can't be hurt and don't hurt you.

const KINDS := {
	"plains": [["rabbit", 3], ["deer", 2], ["bird", 3], ["fish", 2]],
	"forest": [["deer", 3], ["rabbit", 2], ["bird", 3], ["fish", 1]],
	"frost": [["hare", 3], ["bird", 2], ["fish", 1]],
	"desert": [["lizard", 3], ["vulture", 2]],
	"hell": [["vulture", 1]],
	"divine": [["dove", 3], ["hare", 2], ["fish", 1]],
	"shattered": [["vulture", 2], ["lizard", 1]],
	"wyrm": [["vulture", 2]],
	"sea": [["fish", 3], ["bird", 1]],
}

var g
var L: Array = []          # {k, node, x, z, y, yaw, st, t, tx, tz, wing}
var meshes := {}
var mat: StandardMaterial3D
var spawn_t := 0.0


func _box(st: SurfaceTool, s: Vector3, c: Vector3, col: Color) -> void:
	Wild._box(st, s, c, col)


func _mesh(parts: Array) -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in parts: _box(st, p[0], p[1], Color(p[2]))   # _box makes the colour linear
	st.generate_normals()
	return st.commit()


func _ensure() -> void:
	if not meshes.is_empty(): return
	mat = StandardMaterial3D.new(); mat.vertex_color_use_as_albedo = true; mat.roughness = 1.0
	meshes.rabbit = _mesh([[Vector3(0.22, 0.2, 0.34), Vector3(0, 0.14, 0), "#9a7a5a"], [Vector3(0.16, 0.16, 0.16), Vector3(0, 0.26, -0.2), "#a88a68"],
		[Vector3(0.05, 0.16, 0.04), Vector3(-0.04, 0.42, -0.2), "#a88a68"], [Vector3(0.05, 0.16, 0.04), Vector3(0.04, 0.42, -0.2), "#a88a68"], [Vector3(0.08, 0.08, 0.06), Vector3(0, 0.2, 0.19), "#f0f0f0"]])
	meshes.hare = _mesh([[Vector3(0.22, 0.2, 0.34), Vector3(0, 0.14, 0), "#f2f4f8"], [Vector3(0.16, 0.16, 0.16), Vector3(0, 0.26, -0.2), "#ffffff"],
		[Vector3(0.05, 0.18, 0.04), Vector3(-0.04, 0.43, -0.2), "#e8ecf0"], [Vector3(0.05, 0.18, 0.04), Vector3(0.04, 0.43, -0.2), "#e8ecf0"], [Vector3(0.03, 0.03, 0.02), Vector3(0.05, 0.28, -0.29), "#202020"]])
	meshes.deer = _mesh([[Vector3(0.36, 0.36, 0.9), Vector3(0, 0.75, 0), "#8a5a32"], [Vector3(0.08, 0.6, 0.08), Vector3(-0.13, 0.3, -0.35), "#6a4224"],
		[Vector3(0.08, 0.6, 0.08), Vector3(0.13, 0.3, -0.35), "#6a4224"], [Vector3(0.08, 0.6, 0.08), Vector3(-0.13, 0.3, 0.35), "#6a4224"], [Vector3(0.08, 0.6, 0.08), Vector3(0.13, 0.3, 0.35), "#6a4224"],
		[Vector3(0.16, 0.4, 0.16), Vector3(0, 1.05, -0.45), "#8a5a32"], [Vector3(0.2, 0.2, 0.32), Vector3(0, 1.25, -0.6), "#9a6a3e"], [Vector3(0.04, 0.3, 0.04), Vector3(-0.08, 1.48, -0.52), "#d8c8a8"],
		[Vector3(0.04, 0.3, 0.04), Vector3(0.08, 1.48, -0.52), "#d8c8a8"], [Vector3(0.14, 0.14, 0.08), Vector3(0, 0.85, 0.47), "#f0e8dc"]])
	meshes.lizard = _mesh([[Vector3(0.14, 0.08, 0.4), Vector3(0, 0.05, 0), "#7a8a3a"], [Vector3(0.1, 0.07, 0.14), Vector3(0, 0.06, -0.26), "#8a9a4a"], [Vector3(0.05, 0.04, 0.3), Vector3(0, 0.03, 0.34), "#6a7a32"]])
	meshes.fish = _mesh([[Vector3(0.12, 0.18, 0.4), Vector3(0, 0, 0), "#d87a3a"], [Vector3(0.04, 0.2, 0.14), Vector3(0, 0, 0.26), "#e89a5a"]])
	for b in [["bird", "#2a2a30"], ["vulture", "#4a3428"], ["dove", "#f4f4f4"]]:
		meshes[b[0]] = _mesh([[Vector3(0.14, 0.12, 0.34), Vector3(0, 0, 0), b[1]], [Vector3(0.1, 0.1, 0.1), Vector3(0, 0.05, -0.2), b[1]], [Vector3(0.04, 0.03, 0.06), Vector3(0, 0.04, -0.28), "#e8b040"], [Vector3(0.1, 0.03, 0.12), Vector3(0, 0, 0.22), b[1]]])
		meshes[b[0] + "_w"] = _mesh([[Vector3(0.36, 0.03, 0.18), Vector3(0.18, 0, 0), b[1]]])


func clear() -> void:
	for a in L: a.node.queue_free()
	L = []


func _free(x: float, z: float) -> bool:
	var W = g.wild
	return not W.is_wall(x, z) and not W.in_water(x, z) and not W.is_wall(x + 0.45, z) and not W.is_wall(x - 0.45, z) and not W.is_wall(x, z + 0.45) and not W.is_wall(x, z - 0.45)


func _pick(list: Array) -> String:
	var t := 0.0
	for e in list: t += e[1]
	var r := randf() * t
	for e in list:
		r -= e[1]
		if r <= 0.0: return e[0]
	return list[0][0]


func _add(k: String, x: float, z: float) -> void:
	_ensure()
	var n := Node3D.new(); add_child(n)
	# the art-pack animal (data/animal_looks.json "fauna:<kind>"); the code-built one if it has none
	var pk := PackBeast.make("fauna:" + k)
	var body: Node3D
	if pk != null:
		pk.auto = false; pk.rotation.y = PI; n.add_child(pk); body = pk   # this file's animals face -Z; pack models face +Z
	else:
		var mi := MeshInstance3D.new(); mi.mesh = meshes[k]; mi.material_override = mat; n.add_child(mi); body = mi
		mi.scale = Vector3.ONE * Player._stat("beast_k", 1.0)   # as big as the art-pack animals (data/stature.json)
	var a := {"k": k, "node": n, "body": body, "pk": pk, "x": x, "z": z, "y": 0.0, "yaw": randf() * TAU, "st": "idle", "t": 0.5 + randf() * 3.0, "tx": x, "tz": z, "ph": randf() * TAU, "wing": []}
	if k in ["bird", "vulture", "dove"] and pk != null:
		a.y = 5.0 + randf() * 5.0; a.st = "fly"; a.cx = x; a.cz = z; a.r = 6.0 + randf() * 8.0
	elif k in ["bird", "vulture", "dove"]:
		for sd in [-1, 1]:
			var w := MeshInstance3D.new(); w.mesh = meshes[k + "_w"]; w.material_override = mat; w.scale = Vector3(sd, 1, 1) * Player._stat("beast_k", 1.0); n.add_child(w); a.wing.append(w)
		a.y = 5.0 + randf() * 5.0; a.st = "fly"; a.cx = x; a.cz = z; a.r = 6.0 + randf() * 8.0
		if k == "vulture": n.scale = Vector3(1.8, 1.8, 1.8)
	if k == "fish": a.st = "swim"
	L.append(a)


func tick(dt: float) -> void:
	var p = g.player
	var W = g.wild
	# leave far ones, bring new ones
	var T: Dictionary = DB.mt("wild", {})
	for a in L.duplicate():
		if Vector2(a.x - p.x, a.z - p.z).length() > float(T.get("gone", 80.0)): a.node.queue_free(); L.erase(a)
	spawn_t -= dt
	if spawn_t <= 0.0 and L.size() < int(T.get("beasts_most", 10)):
		spawn_t = 1.0
		var bk := Wild.land_at(p.x, p.z)
		var k := _pick(KINDS.get(bk, KINDS.plains))
		for t in 10:
			var q: Vector2 = g.unseen(T.get("beasts_near", [14.0, 30.0])); var x := q.x; var z := q.y
			if not W.has_ground(x, z, x, z): continue
			if k == "fish":
				if W.in_water(x, z): _add(k, x, z); break
			elif k in ["bird", "vulture", "dove"] or _free(x, z):
				_add(k, x, z); break
	for a in L: _move(a, dt, p)


func _move(a: Dictionary, dt: float, p) -> void:
	var W = g.wild
	a.t -= dt; a.ph += dt
	var d := Vector2(a.x - p.x, a.z - p.z).length()
	var speed := 0.0
	match a.k:
		"bird", "vulture", "dove":
			# circle, and scatter upward when you come close
			if d < 5.0 and a.st == "fly": a.st = "flee"; a.t = 4.0; a.cx = a.x + (a.x - p.x) * 3.0; a.cz = a.z + (a.z - p.z) * 3.0
			if a.st == "flee" and a.t <= 0.0: a.st = "fly"
			var ang: float = a.ph * (0.5 if a.k == "vulture" else 0.9)
			var tx: float = a.cx + cos(ang) * a.r; var tz: float = a.cz + sin(ang) * a.r
			var v := Vector2(tx - a.x, tz - a.z)
			var sp := DB.fauna_v("bird", "fly", 4.0) if a.st == "fly" else DB.fauna_v("bird", "flee", 9.0)
			if v.length() > 0.01:
				var m = v.normalized() * min(v.length(), sp * dt)
				a.x += m.x; a.z += m.y; a.yaw = atan2(-m.x, -m.y)
			a.y = lerp(a.y, (14.0 if a.st == "flee" else 7.0) + sin(a.ph * 0.7) * 1.5, dt)
			var flap: float = sin(a.ph * (14.0 if a.st == "flee" else (3.0 if a.k == "vulture" else 8.0))) * 0.6
			for i in a.wing.size(): a.wing[i].rotation.z = flap * (1 if i == 0 else -1)
			if a.pk != null: a.pk.state = "fly" if a.st == "flee" or fmod(a.ph, 7.0) < 3.5 else "glide"   # flap, then soar
			a.node.position = Vector3(a.x, a.y + Wild.gy(a.x, a.z), a.z); a.node.rotation.y = a.yaw
			return
		"fish":
			# swims about, now and then leaps out in an arc
			if a.t <= 0.0:
				a.t = 1.5 + randf() * 3.0
				var ang2 := randf() * TAU
				a.tx = a.x + cos(ang2) * 3.0; a.tz = a.z + sin(ang2) * 3.0
				if randf() < 0.3: a.jump = 0.0
			var v2 := Vector2(a.tx - a.x, a.tz - a.z)
			if v2.length() > 0.1 and W.in_water(a.x + v2.normalized().x * 0.6, a.z + v2.normalized().y * 0.6):
				var m2 := v2.normalized() * DB.fauna_v("fish", "swim", 1.2) * dt; a.x += m2.x; a.z += m2.y; a.yaw = atan2(-m2.x, -m2.y)
			else: a.tx = a.x; a.tz = a.z
			var y := -0.3
			var pitch := 0.0
			if a.has("jump"):
				a.jump += dt
				var jt: float = a.jump / 0.8
				y = -0.3 + sin(jt * PI) * 1.1; pitch = cos(jt * PI) * 0.9
				var fwd := Vector2(-sin(a.yaw), -cos(a.yaw)) * DB.fauna_v("fish", "leap", 2.0) * dt; a.x += fwd.x; a.z += fwd.y
				if jt >= 1.0: a.erase("jump")
			a.node.position = Vector3(a.x, y, a.z); a.node.rotation = Vector3(pitch, a.yaw, 0)
			if a.pk != null: a.pk.speed = 3.0 if a.has("jump") else 1.2
			return
	# ground animals: graze, wander, and bolt away from you
	var shy := 7.0 if a.k == "deer" else 4.5
	if d < shy and a.st != "flee":
		a.st = "flee"; a.t = 2.5
		var away := Vector2(a.x - p.x, a.z - p.z).normalized()
		a.tx = a.x + away.x * 14.0; a.tz = a.z + away.y * 14.0
	if a.t <= 0.0:
		if a.st == "flee" or a.st == "walk": a.st = "idle"; a.t = 1.5 + randf() * 4.0
		else:
			a.st = "walk"; a.t = 2.0 + randf() * 3.0
			var ang3 := randf() * TAU
			a.tx = a.x + cos(ang3) * 5.0; a.tz = a.z + sin(ang3) * 5.0
	if a.st != "idle":
		# (speeds: data/monster_speed.json "fauna")
		speed = DB.fauna_v("flee", a.k, {"deer": 6.5, "rabbit": 5.0, "hare": 5.5, "lizard": 4.0}[a.k]) if a.st == "flee" else DB.fauna_v("walk", a.k, {"deer": 1.2, "rabbit": 1.4, "hare": 1.5, "lizard": 1.0}[a.k])
		var v3 := Vector2(a.tx - a.x, a.tz - a.z)
		if v3.length() < 0.2: a.st = "idle"; a.t = 1.0 + randf() * 3.0
		else:
			var m3 := v3.normalized() * speed * dt
			if _free(a.x + m3.x, a.z + m3.y): a.x += m3.x; a.z += m3.y; a.yaw = atan2(-m3.x, -m3.y)
			else: a.st = "idle"; a.t = 0.5
	if a.pk != null:
		# the pack clips do the hopping, running and grazing
		a.pk.speed = speed
		a.pk.state = "eat" if a.st == "idle" and fmod(a.ph, 6.0) < 3.0 else ""
		a.node.position = Vector3(a.x, Wild.gy(a.x, a.z), a.z)
		a.node.rotation.y = lerp_angle(a.node.rotation.y, a.yaw, min(1.0, dt * 8.0))
		return
	var hop := 0.0
	if a.k in ["rabbit", "hare"] and speed > 0.0: hop = abs(sin(a.ph * (12.0 if a.st == "flee" else 7.0))) * 0.22
	var bob := 0.0
	if a.k == "deer" and a.st == "idle": a.body.rotation.x = lerp(a.body.rotation.x, 0.35 if fmod(a.ph, 6.0) < 3.0 else 0.0, dt * 2.0)   # head down to graze
	else: a.body.rotation.x = lerp(a.body.rotation.x, 0.0, dt * 4.0)
	if a.k == "deer" and speed > 2.0: bob = abs(sin(a.ph * 9.0)) * 0.12
	elif a.k == "deer" and speed > 0.0: bob = abs(sin(a.ph * 5.0)) * 0.04   # a walking deer steps, it doesn't glide
	# a lizard has no legs to swing: it wriggles side to side as it runs, quicker when it bolts
	if a.k == "lizard": a.body.rotation.y = sin(a.ph * (22.0 if a.st == "flee" else 11.0)) * 0.3 if speed > 0.0 else lerp(a.body.rotation.y, 0.0, dt * 6.0)
	a.node.position = Vector3(a.x, Wild.gy(a.x, a.z) + hop + bob, a.z)
	a.node.rotation.y = lerp_angle(a.node.rotation.y, a.yaw, min(1.0, dt * 8.0))
