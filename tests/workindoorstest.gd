extends Node
## Working townsfolk indoors (owner, 21 Dec 2026): every keeper in Aldmoor, a road town, a kingdom and its market works
## inside a building of their own. For each one: their station has a room, the keeper stands in it, you can walk from the
## street through the doorway to the spot in front of them (on the real collision), it is offered at their counter and not
## already at the door, you can't use it from outside, and using it there opens their page. Run: -- --workindoorstest
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


## a path over free tiles from `from` to `to` (tile centres), or [] when there is none
func path(from: Vector2, to: Vector2, r := 90) -> Array:
	var a := Vector2i(floori(from.x), floori(from.y)); var b := Vector2i(floori(to.x), floori(to.y))
	var prev := {a: a}; var q: Array = [a]
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		if c == b: break
		for dv in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nb: Vector2i = c + dv
			if prev.has(nb) or absi(nb.x - a.x) > r or absi(nb.y - a.y) > r: continue
			# on the real collision: a body's width at the tile's middle, and nothing thin between the two tiles (Interiors)
			# (the goal's own tile is never walked to its middle: the last leg goes straight to the spot, which in a thin-walled
			# room may stand nearer a counter than a tile's half)
			if (nb != b and g.dun.collide(nb.x + 0.5, nb.y + 0.5, 0.2)) or g.dun.seg_wall(c.x + 0.5, c.y + 0.5, nb.x + 0.5, nb.y + 0.5): continue
			prev[nb] = c; q.append(nb)
	if not prev.has(b): return []
	var L: Array = []; var c2: Vector2i = b
	while c2 != a: L.push_front(Vector2(c2.x + 0.5, c2.y + 0.5)); c2 = prev[c2]
	L[L.size() - 1] = to
	return L


var came_in := Vector2.INF   # on the last walk: where you stepped into the room, and where its keeper was first offered
var offered := Vector2.INF


## walk to station s step by step on the game's own collision; true when you end up on the spot
func walk(from: Vector2, s: Dictionary, near: Callable) -> bool:
	var p = g.player; var to := Vector2(s.x, s.z)
	came_in = Vector2.INF; offered = Vector2.INF
	p.x = from.x; p.z = from.y
	var L := path(from, to)
	if L.is_empty(): return false
	for wp: Vector2 in L:
		for i in 200:
			var d := Vector2(wp.x - p.x, wp.y - p.z)
			if d.length() < 0.05: break
			var st := d.limit_length(0.08)
			g.dun.move(p, st.x, st.y, p.RADIUS)
			var at := Vector2(p.x, p.z)
			if came_in == Vector2.INF and (s.room as Rect2).has_point(at): came_in = at
			if offered == Vector2.INF and is_same(near.call(), s): offered = at
	return Vector2(p.x - to.x, p.z - to.y).length() < 0.2


func any_open() -> bool:
	return g.stations.visible or g.book.visible or g.forge_ui.visible or g.craft.visible


func close_all() -> void:
	if g.stations.visible: g.stations.close()
	if g.book.visible: g.book.close()
	if g.forge_ui.visible: g.forge_ui.close()
	if g.craft.visible: g.craft.close()
	if g.talk_ui.visible: g.talk_ui.close()


## from outside the room, near the spot, the station is not offered
func not_from_outside(s: Dictionary, near: Callable) -> bool:
	var p = g.player
	var r: Rect2 = s.room
	for dz in range(-3, 4):
		for dx in range(-3, 4):
			var q := Vector2(floori(s.x) + dx + 0.5, floori(s.z) + dz + 0.5)
			if r.grow(0.05).has_point(q) or g.dun.is_wall(q.x, q.y): continue
			if Vector2(q.x - s.x, q.y - s.z).length() > 2.2: continue
			p.x = q.x; p.z = q.y
			var n = near.call()
			if n != null and n.key == s.key and n.x == s.x and n.z == s.z: return false
	return true


func one(s: Dictionary, from: Vector2, near: Callable, use: Callable, label: String) -> void:
	var r = s.get("room")
	check(r is Rect2, "%s has a room" % label)
	if not (r is Rect2): return
	var node = s.get("node")
	if node is Node3D and is_instance_valid(node):
		var np: Vector3 = node.global_position if node.is_inside_tree() else node.position
		check(r.grow(0.05).has_point(Vector2(np.x, np.z)), "%s stands inside (%.1f, %.1f)" % [label, np.x, np.z])
	check(walk(from, s, near), "%s: walked in through the door to the counter" % label)
	check(offered != Vector2.INF and offered.distance_to(came_in) >= 0.5, "%s is offered at the counter, not at the door (%.1f m in)" % [label, offered.distance_to(came_in)])
	if node is Node3D and is_instance_valid(node) and s.key != "manvil":
		var kd := Vector2((node as Node3D).position.x, (node as Node3D).position.z).distance_to(Vector2(s.x, s.z))
		check(kd < 2.2, "%s: only the counter lies between you (%.1f m)" % [label, kd])
	if node is Node3D and is_instance_valid(node) and node.is_inside_tree():   # you look at who you want (Town.near_station picks what you face)
		var lv: Vector3 = (node as Node3D).global_position - Vector3(g.player.x, 0.0, g.player.z)
		if Vector2(lv.x, lv.z).length() > 0.3: g.player.yaw = atan2(-lv.x, -lv.z)
	var n = near.call()
	check(n != null and n.key == s.key, "%s is offered from inside (%s)" % [label, str(n.key) if n != null else "nothing"])
	close_all()
	use.call(s)
	await frames(2)
	check(any_open(), "%s opens" % label)
	close_all()
	check(not_from_outside(s, near), "%s is not used from the street" % label)


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(3)
	g.new_game(3)
	g.enter_town(false)
	await frames(2)
	var p = g.player
	p.coins = 100000
	# Aldmoor: every keeper who used to stand at a counter or stall in the street
	var want := ["shop", "enchant", "gamble", "bank", "trophies", "stairs", "wsmith", "brandt", "stable", "wshop", "manvil", "guild", "armorer", "cart"]
	# where to walk from: the plaza, where you arrive in town (AldmoorMap.SPOT.spawn)
	var from: Vector2 = AldmoorMap.SPOT.spawn
	for k in want:
		var L: Array = g.town.stations.filter(func(s): return s.key == k and g.town.room_at(s.x, s.z) != "hall")   # the Hall's guild board is another way to the same page
		check(L.size() == 1, "Aldmoor has %s" % k)
		if L.is_empty(): continue
		await one(L[0], from, func(): return g.town.near_station(), func(s): g._station_go(s), "Aldmoor " + k)
	# P1#13: two keepers side by side in one room: G offers the one you look at, wherever in reach you stand
	for pair in [["brandt", "wsmith"], ["wshop", "manvil"]]:
		var SA: Dictionary = g.town.stations.filter(func(s): return s.key == pair[0])[0]
		var SB: Dictionary = g.town.stations.filter(func(s): return s.key == pair[1] and g.town.room_at(s.x, s.z) != "hall")[0]
		var picks: Array = []
		var mid := Vector2((SA.x + SB.x) / 2.0, (SA.z + SB.z) / 2.0)
		for at: Vector2 in [Vector2(SA.x, SA.z), Vector2(SB.x, SB.z), mid]:
			p.x = at.x; p.z = at.y
			for want_s: Dictionary in [SA, SB]:
				if Vector2(want_s.x - p.x, want_s.z - p.z).length() >= WorkRooms.REACH: continue   # out of its reach: it isn't offered at all
				var lv: Vector3 = (want_s.node as Node3D).global_position - Vector3(p.x, 0.0, p.z)
				p.yaw = atan2(-lv.x, -lv.z)
				var got = g.town.near_station()
				picks.append("%s->%s" % [want_s.key, got.key if got != null else "none"])
		check(picks.all(func(t): return t.split("->")[0] == t.split("->")[1]), "%s and %s: G offers the one you look at, at either one's counter or between them (%s)" % [pair[0], pair[1], picks])
	# the Old Kings' Hall: each crown, the Chronicle and the great chest, stood at and looked at, is the one offered
	g.town.go_inside("kings")
	await frames(2)
	var kpicks: Array = []
	for ks in g.town.stations.filter(func(s): return str(s.key).begins_with("gk:crown:") or s.key in ["gk:book:chron", "gk:final"]):
		p.x = ks.x; p.z = ks.z; p.yaw = 0.0   # facing north, at the shelf
		var kg = g.town.near_station()
		if kg == null or kg.key != ks.key: kpicks.append("%s->%s" % [ks.key, kg.key if kg != null else "none"])
	check(kpicks.is_empty(), "in the Old Kings' Hall each crown, the Chronicle and the great chest offer themselves (P1#13; %s)" % [kpicks])
	g.town.go_out()
	await frames(2)
	var outside: Array = g.town.stations.filter(func(s): return s.has("node") and s.node is Folk and not s.has("room")).map(func(s): return s.key)
	check(outside.all(func(k): return k in ["king", "mtrade", "person"] or str(k).begins_with("gk:") or str(k).begins_with("sty:")), "only the King on his dais and the Material Trader in Market Row work outside (%s)" % [outside])
	# a road town: the inn and its three shops
	g.enter_wild()
	await frames(2)
	var T: Dictionary = Realms.towns[0]
	p.x = T.x + 0.5; p.z = T.z + 2.5
	await frames(4)
	g.roads.tick(0.1)
	var TS: Array = g.roads.stations.filter(func(s): return s.get("town", "") == T.id)
	check(TS.size() == 4, "%s has an inn and three shops (%d)" % [T.name, TS.size()])
	for s in TS:
		await one(s, Vector2(T.x + 0.5, T.z + 2.5), func(): return g.roads.near_station(), func(_s): g.interact(), "%s: %s" % [T.name, s.n])
	# a kingdom: its Guild Master and Material Trader, and the shops of its market
	var kid := ""
	for id in Realms.K:
		if not Realms.K[id].get("home", false): kid = id; break
	var K: Dictionary = Realms.K[kid]
	p.x = K.x + 0.5; p.z = K.z + 0.5
	await frames(4)
	g.realm_world.tick(0.1); g.roads.tick(0.1)
	for k in ["guild", "mtrade"]:
		var L2: Array = g.realm_world.stations.filter(func(s): return s.realm == kid and s.key == k)
		check(L2.size() == 1, "%s has its %s" % [K.name, k])
		if L2.size() == 1:
			await one(L2[0], Vector2(K.x + 0.5, K.z + 0.5), func(): return g.realm_world.near_station(), func(_s): g.interact(), "%s %s" % [K.name, k])
	var MS: Array = g.roads.stations.filter(func(s): return s.get("town", "") == "m:" + kid)
	check(MS.size() == 4, "%s's market has four shops (%d)" % [K.name, MS.size()])
	for s in MS:
		await one(s, Vector2(K.x + 0.5, K.z + 23.5), func(): return g.roads.near_station(), func(_s): g.interact(), "%s market: %s" % [K.name, s.n])
	print("WORKINDOORSTEST OK (0 failed)" if fails == 0 else "WORKINDOORSTEST FAILED (%d failed)" % fails)
	get_tree().quit()
