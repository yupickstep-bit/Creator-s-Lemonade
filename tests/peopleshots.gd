extends Node
## Pictures of the people indoors for checking them by eye: sleepers in bed, a family at the table, keepers behind their
## counters, plus a warcamp's pavilion, Sandhaven's market row on arrival and the castle's bailey. Needs a real display:
##   PEOPLE_SHOTS=sleep_aldmoor,shop_general SHOTS_DIR=/tmp/x xvfb-run -a -s "-screen 0 1280x800x24" godot --path . --rendering-driver vulkan --resolution 1280x800 -- --peopleshots
## PEOPLE_SHOTS=<name starts> takes only those; SHOTS_QUALITY=<low|medium|high|ultra>.
var g
var out := ""
var only: PackedStringArray = []


func _ready() -> void:
	g = get_parent()
	out = OS.get_environment("SHOTS_DIR")
	if out == "": out = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out)
	only = OS.get_environment("PEOPLE_SHOTS").split(",", false)
	if OS.get_environment("SHOTS_QUALITY") != "": Settings.S["quality"] = OS.get_environment("SHOTS_QUALITY")
	Settings.S["hints"] = false
	Settings.apply(g)
	await _wait(3)
	Saves.delete_slot(4); g.new_game(4)
	g.lemon.S().seen = true
	g.talk_ui.no_intros = true
	await _wait(5)
	if g.hud: g.hud.visible = false
	# Aldmoor
	if _want("shop_general") or _want("shop_bank") or _want("shop_lemon"):
		_hour(13.0); g.enter_town(false); await _wait(5)
		for q in [["shop", "shop_general"], ["bank", "shop_bank"], ["lemon", "shop_lemon"]]:
			if _want(q[1]): await _keeper(g.town.stations.filter(func(s): return s.key == q[0])[0], q[1])
	if _want("bailey"):
		_hour(11.0); g.enter_town(false); await _wait(5)
		for q in [["bailey_arch", Vector2(56.0, 40.5), Vector2(68.0, 45.0)], ["bailey_south", Vector2(65.0, 38.5), Vector2(65.0, 47.0)], ["bailey_east", Vector2(74.0, 47.5), Vector2(58.0, 40.0)]]:
			if _want(q[0]) or only.has("bailey"): await _shot_at(q[1], q[2], -0.08, q[0], 20)
	if _want("sleep_aldmoor"):
		_hour(23.0); g.enter_town(false); await _wait(5)
		var L: Array = g.people.list.filter(func(f): return f.asleep)
		for i in 3: await _bed(L[i * 4 % L.size()].home.bed, "sleep_aldmoor_%d" % i, L[i * 4 % L.size()].node)
	# the wild
	if _want("sleep_frost") or _want("table_frost"): await _kingdom("frosthelm")
	if _want("table_road") or _want("sleep_road") or _want("shop_road"): await _road_town(Realms.towns[0])
	if _want("market"):
		await _go(Realms.K.sandhaven.x + 0.5, Realms.K.sandhaven.z + 24.0, 11.0)
		var K: Dictionary = Realms.K.sandhaven
		var c := Vector2(K.x + 0.5, K.z + 24.5)
		for i in 600: g.roads._crowds(0.1); _stand(c)
		await _shot_at(c, c + Vector2(-6, 4), -0.05, "market_row", 40)
		await _shot_at(c, c + Vector2(6, 4), -0.05, "market_row_e", 20)
	if _want("camp"):
		var C: Dictionary = Realms.camps[0]
		var PV: Dictionary = Shattered.plans["c:" + str(C.id)]
		await _go((PV.out as Vector2).x, (PV.out as Vector2).y, 11.0)
		var at: Vector2 = (PV.out as Vector2) + (PV.nv as Vector2) * 4.5 + (PV.u as Vector2) * 3.0
		await _shot_at(at, PV["in"], 0.02, "camp_front", 60)
		await _shot_at((PV.out as Vector2) + (PV.nv as Vector2) * 1.0 - (PV.u as Vector2) * 7.0, (PV.rect as Rect2).get_center(), 0.02, "camp_side", 30)
		await _shot_at((PV.out as Vector2) - (PV.nv as Vector2) * 0.6, (PV.rect as Rect2).get_center() - (PV.nv as Vector2) * 1.5, 0.05, "camp_inside", 30)
	print("PEOPLESHOTS DONE")
	get_tree().quit()


func _want(n: String) -> bool:
	if only.is_empty(): return true
	for o in only: if n.begins_with(o) or o.begins_with(n): return true
	return false


func _hour(h: float) -> void:
	g.sky.tod = fposmod(h - 6.0, 24.0) / 24.0; g.sky.force_wx = "clear"


func _go(x: float, z: float, h: float) -> void:
	_hour(h)
	if not g.in_wild: g.enter_wild(); await _wait(5)
	g.player.x = x; g.player.z = z
	g.wild.stream(x, z, true)
	await _wait(20)
	g.realm_world.tick(0.1); g.roads.tick(0.1)
	await _wait(5)


func _kingdom(id: String) -> void:
	var K: Dictionary = Realms.K[id]
	var cid := "k:" + id
	for q in [["sleep_frost", 23.0], ["table_frost", 20.0]]:
		if not _want(q[0]): continue
		await _go(K.x + 0.5, K.z + 3.0, q[1])
		for i in 1200: g.roads._crowds(0.1)
		await _homes(g.roads.crowds[cid].list, cid, str(q[0]))


func _road_town(T: Dictionary) -> void:
	for q in [["sleep_road", 23.0], ["table_road", 20.0], ["shop_road", 13.0]]:
		if not _want(q[0]): continue
		await _go(T.x + 0.5, T.z + 3.0, q[1])
		if q[0] == "shop_road":
			for s in g.roads.stations.filter(func(s): return s.get("town", "") == T.id).slice(0, 3):
				await _shot_at(Vector2(s.x, s.z), Vector2(s.x, s.z) + _in_dir(s) * 1.5, -0.12, "shop_road_%s" % str((s.shop as Dictionary).sk), 30)
			continue
		for i in 1200: g.roads._crowds(0.1)
		await _homes(g.roads.crowds[T.id].list, T.id, str(q[0]))


## away from the door a station stands near: the counter's side
func _in_dir(s: Dictionary) -> Vector2:
	for k in Roads.plans:
		for P: Dictionary in Roads.plans[k]:
			if Interiors.hit_point(P.room, s.x, s.z, 0.0): return -(Roads.keeper_spots(P).you as Vector2 - Roads.keeper_spots(P).keeper).normalized()
	return Vector2(0, -1)


## the fullest houses of a crowd: their beds or tables
func _homes(list: Array, owner: String, tag: String) -> void:
	var by := {}
	for v: Dictionary in list:
		if int(v.hi) >= 0 and str(v.pose).begins_with("sleep" if tag.begins_with("sleep") else "sit"): by[v.hi] = (by.get(v.hi, []) as Array) + [v]
	var ks := by.keys(); ks.sort_custom(func(a, b): return (by[a] as Array).size() > (by[b] as Array).size())
	for i in mini(2, ks.size()):
		var H: Dictionary = Interiors.houses[owner][ks[i]]
		var v: Dictionary = by[ks[i]][0]
		if tag.begins_with("sleep"): await _bed({"at": Vector2(v.x, v.z), "ry": v.ry}, "%s_%d" % [tag, i], v.node)
		else:
			var s: Dictionary = (H.P.seats as Array)[0]
			var c: Vector2 = s.get("face", s.at)
			var P: Dictionary = H.P
			var from: Vector2 = P["in"]
			if from.distance_to(c) < 1.5: from = c + (from - c).normalized() * 1.7
			await _shot_at(from, c, -0.28, "%s_%d" % [tag, i], 40)


## from beside the foot of a bed, looking down at who lies in it
func _bed(b: Dictionary, name: String, who: Node3D) -> void:
	var hd := Vector2(sin(float(b.ry)), cos(float(b.ry)))
	var sd := Vector2(hd.y, -hd.x)
	var c: Vector2 = b.at
	var best := c - hd * 1.35
	for q: Vector2 in [c + sd * 0.78 + hd * 0.1, c - sd * 0.78 + hd * 0.1, c + sd * 0.78 - hd * 0.5, c - sd * 0.78 - hd * 0.5]:   # whichever side is open floor
		if not g.dun.collide(q.x, q.y, 0.1) and not g.dun.collide(lerpf(q.x, c.x, 0.35), lerpf(q.y, c.y, 0.35), 0.02): best = q; break
	await _shot_at(best, c + hd * 0.6, -0.75, name, 40)
	print("  bed ", name, " clip ", (who as Folk)._clip, " job ", (who as Folk).job_id)


func _keeper(s: Dictionary, name: String) -> void:
	var k := Vector2((s.node as Node3D).global_position.x, (s.node as Node3D).global_position.z)
	var y := Vector2(s.x, s.z)
	var from := k + (y - k).normalized() * minf(2.4, k.distance_to(y))
	(s.node as Folk).motion = (s.node as Folk).motion
	await _shot_at(from + (y - k).normalized().orthogonal() * 0.5, k, -0.06, name, 40)


func _stand(q: Vector2) -> void:
	g.player.x = q.x; g.player.z = q.y


func _shot_at(from: Vector2, to: Vector2, pitch: float, name: String, n: int) -> void:
	var p = g.player
	p.pitch = pitch; p.yaw = atan2(-(to.x - from.x), -(to.y - from.y))
	for i in n:
		_stand(from); await _wait(1)
	p.pitch = pitch; p.yaw = atan2(-(to.x - from.x), -(to.y - from.y))
	await _wait(1)
	get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("SHOT ", name)


func _wait(n: int) -> void:
	for i in n: await get_tree().process_frame
