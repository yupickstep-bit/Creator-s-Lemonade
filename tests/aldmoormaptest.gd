extends Node
## Aldmoor's 80x80 map (AldmoorMap, package A): no two buildings overlap, every doorway, station and townsfolk spot can be
## walked to from the West Gate, every building's wall stops you beside its door and its doorway lets you through,
## everyone is home in bed at 23:00 (talkable, nothing to take) and out at work at 09:00, and walking out of the keep
## keeps the same townsfolk (the town is never rebuilt). Run: -- --aldmoormaptest
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


## every tile you can walk to from just inside the West Gate (a body's width at tile middles, nothing thin between)
func reached() -> Dictionary:
	var N: int = g.dun.N
	var s: Vector2 = g.town.gate_at + Vector2(1.5, 0.0)
	var a := Vector2i(floori(s.x), floori(s.y))
	var seen := {a: true}; var q: Array = [a]
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		for dv in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nb: Vector2i = c + dv
			if seen.has(nb) or nb.x < 0 or nb.y < 0 or nb.x >= N or nb.y >= N: continue
			if g.dun.collide(nb.x + 0.5, nb.y + 0.5, 0.2) or g.dun.seg_wall(c.x + 0.5, c.y + 0.5, nb.x + 0.5, nb.y + 0.5): continue
			seen[nb] = true; q.append(nb)
	return seen


## a spot you can stand on, next to a reached tile with nothing in between
func reach(R: Dictionary, q: Vector2) -> bool:
	if g.dun.collide(q.x, q.y, 0.25): return false
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var t := Vector2i(floori(q.x) + dx, floori(q.y) + dz)
			if R.has(t) and not g.dun.seg_wall(t.x + 0.5, t.y + 0.5, q.x, q.y): return true
	return false


## does anything solid stand on the line a -> b (tiles or thin walls), sampled every 5 cm
func blocked(a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b) / 0.05)
	for i in n + 1:
		var q := a.lerp(b, float(i) / n)
		if g.dun.is_wall(q.x, q.y): return true
	return false


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(3)
	g.new_game(3)
	g.talk_ui.no_intros = true
	g.lemon.S().seen = true
	Aldmoor.rh(g).tier = 2   # a Townhouse on your plot, so it is walked to as well
	g.prog.rgoal = {}
	g.sky.tod = (19.0 - 6.0) / 24.0
	g.enter_town(false)
	await frames(2)
	var T = g.town; var PE = g.people; var p = g.player
	# ---- the map: buildings inside the walls, clear of each other and of the corner towers
	var FP: Dictionary = AldmoorMap.footprints()
	var over: Array = []
	var keys: Array = FP.keys()
	for i in keys.size():
		for j in range(i + 1, keys.size()):
			if (FP[keys[i]] as Rect2i).intersects(FP[keys[j]]): over.append("%s/%s" % [keys[i], keys[j]])
	check(over.is_empty() and keys.size() >= 25, "%d buildings, no two overlap (%s)" % [keys.size(), over])
	var outp: Array = keys.filter(func(k): return k != "keep" and not AldmoorMap.PLAY.encloses(FP[k]))
	check(outp.is_empty(), "every building stands inside the town walls (%s)" % [outp])
	var tw: Array = AldmoorMap.tower_cells()
	var on_t: Array = keys.filter(func(k): return k != "keep" and tw.any(func(c): return (FP[k] as Rect2i).has_point(c)))
	check(on_t.is_empty() and tw.size() >= 4 * 36, "the four corner towers stand on solid ground of their own, no building on it (%s)" % [on_t])
	var open_t := 0
	for c: Vector2i in tw:
		if g.dun.map[c.y * g.dun.N + c.x] == 0: open_t += 1
	check(open_t == 0, "every tile under a corner tower is solid (%d open)" % open_t)
	check(AldmoorMap.TOWER_R >= 3.0, "the corner towers are big and fat again (radius %.1f m)" % AldmoorMap.TOWER_R)
	# ---- reachable from the gate: every doorway (both sides), every station, every townsfolk spot
	var R := reached()
	check(R.size() > 1500, "the streets reach far from the West Gate (%d tiles)" % R.size())
	var bad: Array = []
	var nd := 0
	for RM: Dictionary in T.rooms:
		if (RM.door as Vector2) == Vector2.INF: bad.append(str(RM.id) + " has no door"); continue
		nd += 1
		var d: Vector2 = RM.door; var nv: Vector2 = RM.nv
		if not reach(R, d + nv * 0.7): bad.append(str(RM.id) + " outside its door")
		if not reach(R, d - nv * 0.7): bad.append(str(RM.id) + " inside its door")
	check(bad.is_empty() and nd >= 25, "every building's doorway, outside and in, is reached from the gate (%d doors; %s)" % [nd, bad])
	bad = []
	for RM: Dictionary in T.rooms:
		if (RM.door as Vector2) == Vector2.INF: continue
		var dq: Vector2 = (RM.door as Vector2) + (RM.nv as Vector2) * 2.2
		if g.dun.collide(dq.x, dq.y, 0.25) or blocked(RM.door as Vector2, dq): bad.append(str(RM.id))
	check(bad.is_empty(), "every front door has 2.2 m of open ground before it, no blank wall (P1#15; %s)" % [bad])
	bad = []
	# nothing is offered through a wall: the Housing Office stands 1.9 m from the south-west corner of Rosa's tavern
	var through: Array = []
	for RT in T.rooms:
		for c in [Vector2(0.5, 0.5), Vector2(0.5, RT.r.size.y - 0.5), Vector2(RT.r.size.x - 0.5, 0.5), RT.r.size - Vector2(0.5, 0.5)]:
			p.x = RT.r.position.x + c.x; p.z = RT.r.position.y + c.y
			var ns = T.near_station()
			if ns != null and T.room_at(ns.x, ns.z) != str(RT.id): through.append("%s: %s" % [RT.id, ns.n])
	check(through.is_empty(), "no prompt comes through a room's wall %s" % str(through.slice(0, 4)))
	for s in T.stations:   # near enough to use it (Town.near_station: 2.2 m), nothing between
		if s.key == "gate": continue
		var ok_s := false
		for dz in range(-2, 3):
			for dx in range(-2, 3):
				var t := Vector2i(floori(s.x) + dx, floori(s.z) + dz)
				if not R.has(t) or Vector2(t.x + 0.5 - s.x, t.y + 0.5 - s.z).length() > 1.6: continue
				# a keeper indoors is used from inside their room; a person standing is solid, so no line to the point itself
				if s.get("room") is Rect2: ok_s = ok_s or (s.room as Rect2).has_point(Vector2(t.x + 0.5, t.y + 0.5))
				else: ok_s = ok_s or not g.dun.seg_wall(t.x + 0.5, t.y + 0.5, s.x, s.z)
		if not ok_s: bad.append("%s (%.1f, %.1f)" % [s.key, s.x, s.z])
	check(bad.is_empty(), "every station's spot is reached from the gate (%d; %s)" % [T.stations.size(), bad])
	bad = []
	for k in AldmoorMap.PEOPLE:
		if not reach(R, AldmoorMap.PEOPLE[k]): bad.append(k)
	check(bad.is_empty(), "every townsfolk spot is reached from the gate (%s)" % [bad])
	var gp: Vector2 = AldmoorMap.PEOPLE.gate
	check(absf(gp.y - g.town.gate_at.y) > 2.5 and reach(R, gp), "P3#20: the guards' spot by the West Gate is to one side of its way (%.1f, %.1f)" % [gp.x, gp.y])
	# P3#20: waking in the plaza you face open ground, not a wall at arm's length
	var sp: Vector2 = AldmoorMap.SPOT.spawn
	var yw: float = T.open_yaw(sp)
	var fw := Vector2(-sin(yw), -cos(yw))
	check(range(1, 7).all(func(k): return not g.dun.is_wall(sp.x + fw.x * k * 0.5, sp.y + fw.y * k * 0.5)), "you wake in the plaza facing 3 m of open ground")
	# P1#17: a pedestal for every named boss in the Hall of Trophies, inside its room
	var trr: Rect2 = (T.rooms.filter(func(r): return r.id == "trophies")[0] as Dictionary).r
	check(T.pedestals.size() == DB.BOSS_DEFS.size() and T.pedestals.all(func(q): return trr.has_point(Vector2(q.x, q.z)) and g.dun.is_wall(q.x, q.z)), "a pedestal for each of the %d named bosses in the Hall of Trophies" % DB.BOSS_DEFS.size())
	# ---- each wall blocks beside its door, each doorway admits
	var leaks: Array = []; var shut: Array = []
	for RM: Dictionary in T.rooms:
		if (RM.door as Vector2) == Vector2.INF: continue
		var d: Vector2 = RM.door; var nv: Vector2 = RM.nv; var u := Vector2(-nv.y, nv.x)
		if blocked(d + nv * 0.9, d - nv * 0.9): shut.append(RM.id)
		var gap := AldmoorMap.KEEP_DOOR_W if RM.id == "castle" else 1.2
		for s: float in [-1.0, 1.0]:
			var o := u * s * (gap / 2.0 + 0.75)
			if not blocked(d + nv * 0.9 + o, d - nv * 0.9 + o): leaks.append("%s %+d" % [RM.id, int(s)])
	check(shut.is_empty(), "every doorway lets you through (%s)" % [shut])
	check(leaks.is_empty(), "every wall beside a doorway stops you (%s)" % [leaks])
	# ---- homes: lived in, nothing to take
	var homes: Array = T.rooms.filter(func(r): return str(r.id).begins_with("home:"))
	check(homes.size() == AldmoorMap.HOMES.size(), "%d homes: cottages, Rosa's tavern, the chapel house, the guard post" % homes.size())
	var takes: Array = g.pickups.filter(func(q): return T.room_at(q.x, q.z).begins_with("home:"))
	var sts: Array = T.stations.filter(func(s): return T.room_at(s.x, s.z).begins_with("home:"))
	check(takes.is_empty() and sts.is_empty(), "nothing to take or use in anyone's home (%d, %d)" % [takes.size(), sts.size()])
	var housed: Array = PE.list.filter(func(f): return not (f.home as Dictionary).is_empty())
	check(housed.size() == PE.list.size(), "every townsperson has a home and a bed (%d of %d)" % [housed.size(), PE.list.size()])
	# ---- 23:00: everyone walks home and goes to bed
	p.x = 65.0; p.z = 12.0   # out of everyone's way, in the keep
	g.sky.tod = (23.0 - 6.0) / 24.0
	for f in PE.list: f.hr = -1
	for i in 3000:
		PE.tick(0.1)
		if PE.list.all(func(f): return f.asleep or not f.vis): break
	var awake: Array = PE.list.filter(func(f): return not f.asleep and f.vis).map(func(f): return "%s (%.1f, %.1f)" % [f.fid, f.x, f.z])
	var wrong: Array = PE.list.filter(func(f): return f.asleep and T.room_at(f.x, f.z) != str(f.home.id)).map(func(f): return f.fid)
	var abed: int = PE.list.filter(func(f): return f.asleep).size()
	check(awake.is_empty() and wrong.is_empty() and abed >= PE.list.size() - 2, "at 23:00 everyone is home in bed (%d asleep; up: %s; wrong house: %s)" % [abed, awake, wrong])
	var sl: Array = PE.list.filter(func(f): return f.asleep)
	if not sl.is_empty():
		var f0: Dictionary = sl[0]
		p.x = f0.x + 0.6; p.z = f0.z
		if g.dun.collide(p.x, p.z, 0.25): p.x = f0.x - 0.6
		var tt = g.talk_target()
		check(tt != null and tt.get("extra", {}).get("asleep", false), "you can talk to someone asleep in their bed (%s)" % (tt.name if tt else "-"))
	# ---- 09:00: everyone up and out at work
	p.x = 65.0; p.z = 12.0
	g.sky.tod = (9.0 - 6.0) / 24.0
	for f in PE.list: f.hr = -1
	for i in 3000:
		PE.tick(0.1)
		var done := true
		for f in PE.list:
			var pl: Dictionary = f.plan
			if f.asleep or (f.vis and pl.k != "away" and not f.path.is_empty()): done = false; break
		if done: break
	var still: Array = PE.list.filter(func(f): return f.asleep).map(func(f): return f.fid)
	var at_work: Array = []; var off: Array = []
	for f in PE.list:
		var pl: Dictionary = f.plan
		if pl.k != "work": continue
		var spot: Vector2 = AldmoorMap.PEOPLE.get(str(pl.at), Vector2(-99, -99))
		if Vector2(f.x - spot.x, f.z - spot.y).length() < 2.8: at_work.append(f.fid)   # they idle about up to 2.6 m from it
		else: off.append("%s (%.1f, %.1f) for %s" % [f.fid, f.x, f.z, pl.at])
	check(still.is_empty() and off.is_empty() and at_work.size() >= 6, "at 09:00 everyone is up and at work (%d at work; still abed: %s; not there: %s)" % [at_work.size(), still, off])
	# ---- the tavern of an evening: Rosa behind her bar, every guest on a seat of their own (they all stood in one another,
	# and you could only ever speak to the first of them)
	var inn: Array = PE.list.filter(func(f): return "tavern" in f.d.eve)
	for f in inn: f.plan = {"k": "evening", "at": "tavern"}; PE.settle(f)
	PE.tick(0.1)
	var mute: Array = inn.filter(func(f): p.x = f.x; p.z = f.z; return g.talk_target().get("folk") != f or (f.fid != "rosa" and not f.node.rest.begins_with("sit"))).map(func(f): return f.fid)
	var ro: Dictionary = inn.filter(func(f): return f.fid == "rosa")[0]
	p.x = ro.x; p.z = ro.z + 0.5
	while g.dun.collide(p.x, p.z, p.RADIUS): p.z += 0.05   # up against the bar, across from her
	check(inn.size() >= 8 and mute.is_empty() and p.z - ro.z < 1.8 and g.talk_target().get("folk") == ro, "in the evening the %d at Rosa's each have their own place, and you can speak to her over the bar (not so: %s; %.2f m)" % [inn.size(), mute, p.z - ro.z])
	# ---- walking out of the keep keeps the same people (nothing rebuilt)
	var nodes0: Array = PE.list.map(func(f): return f.node)
	var st0: int = T.stations.size()
	var kd: Vector2 = T.rooms.filter(func(r): return r.id == "castle")[0].door
	p.x = kd.x; p.z = kd.y - 4.0
	var ok := true
	for i in 100:
		var nz: float = p.z + 0.08
		if g.dun.collide(p.x, nz, 0.3): ok = false; break
		p.z = nz
		T.tick(0.05); PE.tick(0.05)
	var nodes1: Array = PE.list.map(func(f): return f.node)
	check(ok and T.room == "" and nodes0 == nodes1 and nodes1.all(func(n): return is_instance_valid(n)) and T.stations.size() == st0, "walking out of the keep keeps the same %d townsfolk and %d stations" % [nodes1.size(), st0])
	# a trophy you have won stands on its pedestal the next time you come home
	g.prog["trophies"] = {"dragon": 1, "lich": 1}
	g.enter_town(true); await frames(3)
	var won: Array = g.town.pedestals.filter(func(q): return q.has).map(func(q): return q.body)
	check(won.size() == 2 and "dragon" in won and "lich" in won, "the trophies you have won stand on their pedestals (%s)" % [won])
	Saves.delete_slot(3)
	print("ALDMOORMAPTEST %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	get_tree().quit()
