extends Node
## Play-test round 2 (22 Dec 2026): a gnome's mines lie apart, monsters keep off your horse, a lord's slash is one wave,
## void and burning meet your armour behind a gate, a save made at home wakes you at home, the sack is a sack, text is
## measured once, and what the world lane's walks found (roads, rails, stairs).
## Run: -- --playfix3test
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func mon(body: String) -> Dictionary:
	for m in DB.MONS:
		if m.body == body and not m.get("boss", false) and not m.get("elder", false) and str(m.get("el", "")) == "": return m
	return {}


func clear_foes() -> void:
	for e in g.enemies.duplicate(): g.enemies.erase(e); e.queue_free()
	for q in g.pshots + g.eshots: q.mesh.queue_free()
	for h in g.hazards: h.mesh.queue_free()
	g.pshots.clear(); g.eshots.clear(); g.hazards.clear()


## an open round room round you on this Depths floor
func arena() -> void:
	var p = g.player; var D = g.dun; var c := int(D.N / 2)
	for j in range(c - 12, c + 13):
		for i in range(c - 12, c + 13):
			if Vector2(i - c, j - c).length() <= 12.0: D.map[j * D.N + i] = 0; D.door_at.erase(j * D.N + i)
	p.x = c + 0.5; p.z = c + 0.5


func hurt(dmg: float, el: String, secs := 0.0) -> float:   # what one blow takes, with its burning or poison
	var p = g.player
	p.max_hp = 1000.0; p.hp = 1000.0; p.burn = 0.0; p.pT = 0.0; p.pd = 0.0; p.inv = 0.0; p.dash_t = -1.0
	p.hurt_by(dmg, el)
	var t := 0.0
	while t < secs:
		if p.burn > 0.0: p.burn -= 0.05; p.hp -= p.bd * 0.05
		if p.pT > 0.0: p.pT -= 0.05; p.hp -= p.pd * 0.05
		t += 0.05
	return 1000.0 - p.hp


func _ready() -> void:
	g = get_parent()
	await frames(1)
	check(g.prebuild.all(func(j): return EnemyLook.resolve(j[1]) == ""), "the title screen builds old monster shapes only for bodies without a model (%d)" % g.prebuild.size())
	for i in 60: if not g._fx_left.is_empty(): await frames(1)
	var kept: int = g.fx_kept.get_child_count()
	check(g._fx_left.is_empty() and kept >= 14 and not g.fx_kept.is_visible_in_tree() and g.feel._sparks.size() == 8, "and keeps one hidden example of each early effect, so none is built in a fight (%d)" % kept)
	check(AttackFx._meshes.has("warm%d" % AttackFx.tier()) and g.kit._idle.size() > 10 and g.kit._live.is_empty() and g.kit._marks.is_empty(), "the monsters' attack effects are readied there too, and nothing of them stays on the title")
	# ---- text is measured once
	for s in ["The gates of Aldmoor stay shut.", "+12 EXP"]:
		for z in [13, 24]: check(is_equal_approx(UIKit.measure(s, z), UIFont.at(z).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, z).x) and UIKit._wide.values().any(func(W): return W.has(s)), "'%s' at %d is as wide as the font says, and remembered" % [s, z])
	Saves.delete_slot(5); g.new_game(5); g.talk_ui.no_intros = true
	await frames(3)
	var p = g.player
	UIKit.begin(g.hud); UIKit._ext[g.hud.get_instance_id()] = [true, Rect2(0, 0, 10, 10)]
	UIKit.button(g.hud, Rect2(5, 5, -40, 28), "no room")
	check(UIKit.end(g.hud) == Rect2(0, 0, 10, 10), "a button with no room is not drawn")
	# ---- a gnome's mines lie apart
	g.floor_n = 1; g.leave_town(1); await frames(2)
	clear_foes(); arena(); await frames(1)
	var gn = g.spawn(mon("gnome"), p.x + 5.0, p.z); gn.dormant = false; gn.cd = 1e6
	for i in 4: g.attack(gn, "mine")
	var mines: Array = g.hazards.filter(func(h): return h.kind == "mine")
	check(mines.size() == 1 and gn.mines == 1, "a gnome that stands still lays one mine, not a heap (%d)" % mines.size())
	gn.x += 2.1; g.attack(gn, "mine")
	check(g.hazards.filter(func(h): return h.kind == "mine").size() == 2, "and another once it has moved on")
	clear_foes()
	# ---- a lord's slash is one curved wave
	var lord = g.spawn(DB.make_guardian(1), p.x + 6.0, p.z); lord.dormant = false; lord.cd = 1e6
	g.attack(lord, "slash")
	g._tick_eshots(0.4)
	var W: Array = g.eshots
	var gap := 0.0
	for i in W.size() - 1: gap = maxf(gap, W[i].pos.distance_to(W[i + 1].pos) / W[i].mesh.scale.x)
	check(W.size() >= 7 and W.all(func(q): return q.has("wave") and q.mesh.mesh is ArrayMesh) and gap < 1.05, "a lord's slash is %d pieces that touch (%.2f of a piece apart)" % [W.size(), gap])
	check(range(W.size() - 1).all(func(i): return is_equal_approx(W[i].wh.x, W[i + 1].wh.y)) and W[0].wh.y == 0.0 and W[-1].wh.x == 0.0, "each as high as the next where they meet, thinning out to nothing at the ends")
	clear_foes()
	# ---- void, burning and poison behind a gate
	p.st.def = 1000.0
	var out_void := hurt(500.0, "void"); var out_ice := hurt(500.0, "frost")
	g.gates.inside = {"theme": "bone_ossuary"}
	var in_void := hurt(500.0, "void"); var in_ice := hurt(500.0, "frost"); var in_fire := hurt(500.0, "fire", 4.0); var in_pois := hurt(500.0, "poison", 5.0)
	g.gates.inside = {}
	check(out_void == 500.0 and is_equal_approx(out_ice, in_ice), "outside a gate a void blow still ignores armour, and a frost one is the same in both (%.0f)" % in_ice)
	check(in_void < 500.0 * 0.2 and in_void > in_ice * 1.3, "behind a gate a void blow meets half of it: %.0f (frost %.0f)" % [in_void, in_ice])
	check(in_fire < in_ice * 2.0 and in_pois < in_ice * 2.5, "and burning (%.0f) and poison (%.0f) follow what got through" % [in_fire, in_pois])
	p.recompute(); p.hp = p.max_hp; p.burn = 0.0; p.pT = 0.0
	# ---- your sack
	var S: Node3D = g.graves._sack()
	var cloth := S.find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.mesh is ArrayMesh)
	check(not cloth.is_empty() and cloth[0].get_aabb().size.y > 0.5 and cloth[0].get_aabb().position.y > -0.02, "your sack stands on the ground, tied at the neck")
	S.free()
	# ---- out of the West Gate: the news waits at the side
	g.enter_town(false); g.enter_wild(); await frames(2)
	g.gates._spawn_t = 0.0
	for i in 40: g.gates.tick(0.1); g.transport.tick(0.1)
	var mid: Array = g.msgs.filter(func(m): return not bool(m.get("feed", false)))
	check(mid.size() <= 2 and not mid.any(func(m): return str(m.t).contains("tears open") or str(m.t).contains("Coach post")), "walking out of town puts %d lines in the middle" % mid.size())
	# ---- the land outside is built while you walk to the gate, and looking for landmarks as you travel never makes ground here
	g.enter_town(false); p.x = g.town.gate_at.x + 20.0; p.z = g.town.gate_at.y
	g.prog.gates = 1; await frames(3)
	check(g.wild.jobs.size() >= 1 and g.wild.built.is_empty(), "twenty paces from the gate the land outside is already being built")
	for i in 9000:
		if g.wild.done_q.filter(func(r: Array) -> bool: return r[3] == g.wild.epoch).size() >= 49: break
		await frames(1); p.x = g.town.gate_at.x + 20.0; p.z = g.town.gate_at.y
	g.enter_wild()
	check(g.wild.built.size() == 49, "and all of it stands as you step out (%d of 49 pieces)" % g.wild.built.size())
	await frames(3)
	var x9: float = p.x; p.x -= 1500.0
	var made: int = g.wild.data.size()
	p.mv.sites_tick(); g.transport._sites_tick()
	check(g.wild.data.size() == made and not g.wild.ground_jobs.is_empty(), "looking for what lies ahead asks the workers for its ground (%d pieces) and makes none itself" % g.wild.ground_jobs.size())
	p.x = x9; await frames(30)
	# ---- monsters keep off your horse
	p.x = Wild.KX - 95.0; p.z = Wild.KZ + 24.0; p.coins = 100000; g.mounts.build_stable("horse")
	var horse := Mounts.roll("horse"); g.mounts.rhc().horse.append(horse); g.mounts.rhc().act = horse.id
	g.mounts.call_mount(); await frames(3)
	clear_foes()
	for body in ["goblin", "rat"]:
		var e = null
		while e == null or e.gear in ["archer", "bomb", "shaman"]:   # (two goblins in five keep their distance)
			clear_foes(); e = g.spawn(mon(body), p.x + 3.0, p.z)
		e.dormant = false; e.aggro = true; e.hp = 1e6; e.max_hp = 1e6; e.sk_on = 0   # (the old way of fighting: it presses in and touches. One with a table of attacks stands off between them)
		var least := 9.0; var near_n := 0
		for i in 900:
			if near_n > 60: break
			e.tick(0.03, g); p.inv = 0.0; p.hp = p.max_hp
			var d := Vector2(e.x - p.x, e.z - p.z).length()
			least = minf(least, d)
			if d < float(Final.REACH.fist[0]) + e.cr: near_n += 1
		check(g.mounts.riding() and least > e.cr + 0.85 and near_n > 60, "a %s stops %.2f m off a rider, still in reach of your fists" % [body, least])
		clear_foes()
	g.mounts.dismount(true); await frames(2)
	# ---- the roads go round what was built beside them
	var hit := {}
	for id in Realms.routes:
		var n := 0
		for q: Vector2 in Realms.routes[id]: if Realms._in_way(q): n += 1
		if n > 0: hit[id] = n
	print("roads that touch a building, and at how many of their points: ", hit)
	for k in ["loweraldmoor", "millbrook"]:
		var at := Vector2(Wild.KX - 70.0, Wild.KZ + 22.0) if k == "loweraldmoor" else Vector2(2895.0, 3195.0)
		var bad := 0; var seen := 0
		for id in Realms.routes:
			for q: Vector2 in Realms.routes[id]:
				if q.distance_to(at) < 60.0: seen += 1; bad += int(Realms._in_way(q))
		check(seen > 10 and bad == 0, "%s: no road runs into a house (%d of %d points)" % [k, bad, seen])
	# ---- a cart rides from halt to halt on rails all the way
	var T: Transport = g.transport; var from = null; var line := {}
	for k in Transport.plan().halts:
		var s = p.mv.site_at("rail", k.x, k.y)
		for e in T.lines_of(s): if Transport.way_len(e.way) > 330.0: from = s; line = e; break
		if from != null: break
	p.x = from.x; p.z = from.z; g.wild.stream(p.x, p.z, true)
	for i in 600:
		if T.sites.any(func(a): return a.key == from.key): break
		T.t = 0.0; await frames(1)
	T.ui = {"kind": "rail", "o": T.sites.filter(func(a): return a.key == from.key)[0].rail}
	T.act("trnrail", "%d:%d" % [line.o.si - from.si, line.o.sj - from.sj])
	T.ride.v = 0.0   # wait for the workers to make the ground it runs over
	for i in 1500:
		if T.sites.any(func(a): return a.key == line.o.key) and not T.track_q.any(func(Q): return is_instance_valid(Q[0]) and Vector2(Q[1], Q[2]).distance_to(Vector2(line.o.x, line.o.z)) < 2.0): break
		await frames(1)
	var ends: Array = T.sites.filter(func(a): return a.key in [from.key, line.o.key])
	var laid := 0.0
	for A in ends:
		var way: PackedVector2Array = T.lines_of(p.mv.site_at("rail", A.rail.si, A.rail.sj)).filter(func(e): return e.o.key in [from.key, line.o.key])[0].way
		laid += minf(Transport.way_len(way) / 2.0, Transport.TRACK_FAR)
	check(ends.size() == 2 and laid > Transport.way_len(line.way) - 1.0, "both halts stand the whole ride (%d) and their rails meet: %.0f of %.0f m" % [ends.size(), laid, Transport.way_len(line.way)])
	T.ride_end(true); p.x = Wild.KX - 95.0; p.z = Wild.KZ + 24.0; await frames(3)
	# ---- a save made at home wakes you at home
	Aldmoor.rh(g).tier = 2; g.enter_town(false); g.save_now()
	g.to_title(); g.continue_game(5); await frames(2)
	check(g.in_town and g.town.room_at(p.x, p.z) == "house", "a save made with a house of your own wakes you in it")
	check(g.fx_kept.get_child_count() == kept, "the examples are still there after all that")
	print("PLAYFIX3TEST %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	get_tree().quit(0 if fails == 0 else 1)
