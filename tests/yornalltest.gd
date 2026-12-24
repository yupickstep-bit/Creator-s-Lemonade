extends Node
## The parts of the Yornlands together (docs/Yornlands_Spec.md), as one long visit: an outpost with its people, an oath in Varrowhold,
## a ruler's task done at a cocoon, a Great Beast left in the middle of a fight, down a ladder and up again, the outpost lost to a
## war band while you stand in it, saved and loaded there, your own crown turning on you, and nothing left behind in town.
## Each part by itself: --yornwartest, --yornlandstest, --yorncitytest, --yorntroopstest, --yornbeaststest, --yorncourttest.
## Run: -- --yornalltest
const HOLD := "thal"         # Cinderwatch
const MINE := "varrowmark"   # the crown you swear to; its rival is your enemy from that day
const METAS := ["ysol", "yb", "cocoon", "yhunt"]
var g
var y: Yornlands
var p
var Y: Dictionary
var W: Vector2
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


## waits until something is so, a few seconds at most
func until(ok: Callable, n := 900) -> bool:
	for i in n:
		if ok.call(): return true
		await get_tree().process_frame
	return ok.call()


func told(t: String) -> bool: return g.msgs.any(func(m): return t in str(m.t))


func go(x: float, z: float) -> void:
	p.x = x; p.z = z; g.wild.stream(x, z, true)
	for i in 30: p.x = x; p.z = z; await get_tree().process_frame


## the men of the war near you, soldiers or the monsters they became: {id: crown}
func men(ok: Callable) -> Array: return y.troops._men(ok)
func side(u) -> String: return str(u.get_meta("ysol")) if u is Enemy else str(u.side)
func leftovers() -> Array: return g.enemies.filter(func(e): return is_instance_valid(e) and METAS.any(func(m): return e.has_meta(m)))


func whose(id: String, own: String) -> void: Y.o[id].own = own; Y.o[id].dmg = 0.0; Y.o[id].gar = 100.0; Y.o[id].until = 0


## the war's clock stands still: what happens from here on is what this test does
func still() -> void: Y.last = Time.get_unix_time_from_system() + 3000.0


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	CombatFeel.D().death.s = 0.0
	Saves.delete_slot(5); g.new_game(5)
	seed(815); YornWar.rng.seed = 815
	y = g.yorn; p = g.player; p.max_hp = 1e9; p.hp = 1e9; g.best_floor = 12
	Y = y.war(); W = YornWar.at(HOLD); still()
	Y.c.clear(); Y.b = null; whose(HOLD, MINE)
	# ---------------------------------------------------------------- an outpost and its people
	g.enter_wild(W + Vector2(0, 12))
	check(await until(func(): return y.holds.built.has(HOLD) and y.troops.units.size() >= 6 and not y.court.people.get(HOLD, []).is_empty()), "Cinderwatch stands, with %d soldiers and its captain" % y.troops.units.size())
	check(await until(func(): return y.troops.units.all(func(u): return u.node != null) and y.court.people[HOLD][0].f != null), "each of them somebody you see")
	check(y.troops.units.all(func(u): return u.side == MINE) and y.court.people[HOLD][0].k == MINE, "all of them the Queen's")
	var c0: Dictionary = y.court.people[HOLD][0]; var at: Vector3 = c0.par.position + c0.at
	await go(at.x, at.z + 1.6)
	check(str(g.talk_target().get("name", "")) == c0.n and y.use() and g.stations.visible, "you can speak with %s" % c0.n)
	if g.stations.visible: g.stations.close()
	# ---------------------------------------------------------------- an oath, where the Queen sits
	var Q := YornWar.at("calloway"); var S := YornHolds.seats("calloway")
	await go(Q.x + S.ruler.x, Q.y + S.ruler.z)
	check(await until(func(): return y.holds.built.has("calloway") and y.stations.any(func(s): return s.key == "ruler")), "Varrowhold, and the Queen in it")
	var qs: Array = y.stations.filter(func(s): return s.key == "ruler")
	if not qs.is_empty():
		p.x = qs[0].x + sin(S.ruler.y) * 2.8; p.z = qs[0].z + cos(S.ruler.y) * 2.8; await frames(2)
		check(not g.wild.collide(p.x, p.z, p.RADIUS) and y.near_station() != null and y.near_station().key == "ruler", "there is room to stand before her")
		check(y.use() and g.stations.mode == "yruler", "she hears you")
	else: y.court.open(MINE)
	y.court.act(g.stations, "yoswear", null)
	check(Y.sworn == MINE and YornWar.standing(Y, MINE) == 20 and YornWar.standing(Y, "saelith") == -30 and YornWar.hostile(Y, "saelith"), "sworn to the Queen, and her rival's men are your enemies")
	var n := 0
	while n < 40 and not (Y.get("task") is Dictionary): n += 1; y.court.act(g.stations, "yotask", null)
	check(Y.task is Dictionary and Y.task.by == MINE and not y.court.tracker().is_empty(), "with a task from her, on the list at the side (%s)" % [y.court.tracker()])
	if g.stations.visible: g.stations.close()
	# a save made before the throne: you load it, and there she sits, though you look straight at her
	p.x = Q.x + S.ruler.x + sin(S.ruler.y) * 2.8; p.z = Q.y + S.ruler.z + cos(S.ruler.y) * 2.8; p.yaw = S.ruler.y; g.save_now()
	g.to_title(); await frames(3); g.continue_game(5); Y = y.war(); p.yaw = S.ruler.y
	check(await until(func(): return y.near_station() != null and y.near_station().key == "ruler", 300) and g.in_view(Q.x + S.ruler.x, Q.y + S.ruler.z), "a save made before the Queen: she is there when you come back to it")
	# ---------------------------------------------------------------- the task: a cocoon, with both crowns round it
	Y.task = {"k": "cocoon", "by": MINE, "n": 1, "have": 0}
	var q := await _open_ground(70.0)
	var c := YornWar.lay(Y, q + Vector2(24, 0), "common", 0.5); var cid := int(c.id)
	check(await until(func(): return y.beasts.cocoons.has(cid)), "a cocoon, half grown")
	var both := await until(func():
		var L := men(func(u): return u.cid == cid).map(side)
		return MINE in L and "saelith" in L, 2400)
	check(both, "men of both crowns round it (%s)" % [men(func(u): return u.cid == cid).map(side)])
	check(await until(func(): return g.enemies.any(func(e): return is_instance_valid(e) and str(e.get_meta("ysol", "")) == "saelith"), 1200), "her rival's are monsters to you")
	check(not g.enemies.any(func(e): return is_instance_valid(e) and str(e.get_meta("ysol", "")) == MINE), "hers are not")
	var coins: int = p.coins; var ys := YornWar.standing(Y, MINE); var hearts := _hearts()
	if y.beasts.cocoons.has(cid): g.kill(y.beasts.cocoons[cid])
	await frames(3)
	check(YornWar.cocoon(Y, cid).is_empty() and Y.task == null and _hearts() > hearts, "you break it: yornhearts, and the task is done")
	check(YornWar.standing(Y, MINE) == ys + 6 + 25 and p.coins >= coins + int(YornWar.D().tasks.cocoon.coins), "paid for: standing %d with the Queen" % YornWar.standing(Y, MINE))
	check(men(func(u): return u.cid == cid).is_empty(), "nobody stands guard over nothing")
	check(await until(func(): return y.troops.units.filter(func(u): return u.job == "escort").size() == 2, 2400), "she thinks well enough of you now to send two along")
	# ---------------------------------------------------------------- a Great Beast, and down a ladder in the middle of it
	var b0 := await _open_ground(60.0)
	var e = y.beasts.wake("thornmaw", b0.x + 16.0, b0.y)
	check(e != null and Y.b != null and Y.b.id == "thornmaw", "Thornmaw is loose")
	check(await until(func(): return g.boss_fight and is_same(g.guard, e), 600), "and turns on you: its bar at the top")
	if e != null: e.hp = e.max_hp * 0.5
	await frames(90)
	var ld := _ladder()
	check(ld.has("x"), "a ladder")
	if ld.has("x"):
		p.x = ld.x + 0.5 + ld.dir.x; p.z = ld.z + 0.5 + ld.dir.y; g.shattered.climb(ld); await frames(4)
		check(Wild.deep and y.beasts.beast == null and g.guard == null and not g.boss_fight and y.troops.units.is_empty() and leftovers().is_empty(), "down the ladder: no beast, no bar, no soldiers")
		check(Y.b != null and absf(float(Y.b.hp) - 0.5) < 0.06, "it is as hurt as you left it (%.2f)" % float(Y.b.get("hp", 1.0)))
		check(y.near_station() == null and y.talk_rows().is_empty(), "nobody up there to talk with")
		ld = ld.duplicate(); ld.down = false; g.shattered.climb(ld); await frames(4)
		check(not Wild.deep, "and up again")
	# ---------------------------------------------------------------- it dies
	var S0 := [YornWar.standing(Y, MINE), YornWar.standing(Y, "saelith")]
	e = y.beasts.beast if y.beasts.beast != null else y.beasts.wake("thornmaw", p.x + 14.0, p.z)
	await frames(3)
	check(e != null and is_same(y.beasts.beast, e) and e.hp < e.max_hp * 0.6, "Thornmaw again, no healthier")
	if e != null: g.kill(e)
	await frames(3)
	check(Y.b == null and y.beasts.beast == null and int(Y.slain.get("thornmaw", 0)) == 1 and g.guard == null and not g.boss_fight, "it falls, and the war knows")
	check(YornWar.standing(Y, MINE) == mini(100, S0[0] + 10) and YornWar.standing(Y, "saelith") == S0[1] + 10, "both crowns think better of you (%d, %d)" % [YornWar.standing(Y, MINE), YornWar.standing(Y, "saelith")])
	check(_hearts("yorn.gemheart.thornmaw") == 1, "its yornheart is yours")
	# ---------------------------------------------------------------- the outpost is lost while you stand in it
	Y.st.saelith = -30; whose(HOLD, MINE)
	await go(W.x, W.y + 6.0)
	await until(func(): return y.holds.built.has(HOLD) and y.troops._garrison(HOLD).size() >= 5)
	var cap := str(y.court.people[HOLD][0].n)
	n = 0
	while n < 60 and not y.troops.band(HOLD): n += 1; await frames(10)
	check(men(func(u): return u.job == "band").size() >= 4, "a war band marches on Cinderwatch (%d men)" % men(func(u): return u.job == "band").size())
	var tick := await _cost()
	for u in y.troops._garrison(HOLD): if u is Dictionary: y.troops._fall(u)
	for u in men(func(v): return v.job == "band"): u.x = W.x + randf_range(-2.0, 2.0); u.z = W.y + randf_range(-2.0, 2.0)
	y.troops._back[HOLD] = g.time + 999.0
	check(await until(func(): return Y.o[HOLD].own == "saelith", 2400), "nobody is left to stop them: Saelith has it")
	await frames(8)
	check(y.holds.built[HOLD].own == "saelith" and y.holds.get_child_count() == 1 and not y.court.people[HOLD].any(func(r): return r.n == cap) and y.court.people[HOLD][0].k == "saelith", "other cloth, other people; %s is gone" % cap)
	check(not y.stations.any(func(s): return s.key == "captain"), "and their captain has nothing to say to you")
	# ---------------------------------------------------------------- saved and loaded there
	var was := {"st": Y.st.duplicate(), "sworn": Y.sworn, "own": YornWar.D().holds.keys().map(func(h): return Y.o[h].own), "news": Y.news.size(), "slain": Y.slain.duplicate()}
	g.save_now(); g.to_title(); await frames(3)
	check(leftovers().is_empty() and y.troops.units.is_empty() and y.stations.is_empty(), "the title: none of it is left standing")
	g.continue_game(5); await frames(6)
	Y = y.war(); still(); p = g.player; p.max_hp = 1e9; p.hp = 1e9
	check(int(Y.st[MINE]) == int(was.st[MINE]) and int(Y.st.saelith) == int(was.st.saelith) and Y.sworn == was.sworn and Y.news.size() == was.news and int(Y.slain.thornmaw) == 1 and YornWar.D().holds.keys().map(func(h): return Y.o[h].own) == was.own, "loaded: the war, your oath and what you did are as you left them")
	if not g.in_wild: g.enter_wild(W + Vector2(0, 12))
	await go(W.x, W.y + 12.0)
	check(await until(func(): return y.holds.built.has(HOLD) and y.holds.built[HOLD].own == "saelith" and men(func(u): return u.job == "post").size() >= 3, 1500), "and Cinderwatch stands in Saelith's colours, manned")
	# ---------------------------------------------------------------- your own crown turns on you
	YornWar.add_standing(Y, MINE, -200)
	check(await until(func(): return Y.sworn == "", 600), "at %d with the Queen your oath is over" % YornWar.standing(Y, MINE))
	n = 0
	while n < 60 and not y.troops.hunt(MINE): n += 1; await frames(10)
	check(await until(func(): return g.enemies.filter(func(o): return is_instance_valid(o) and o.has_meta("yhunt")).size() == 3, 900), "and she sends three after you")
	# ---------------------------------------------------------------- away
	g.enter_town(false, true); await frames(5)
	check(leftovers().is_empty() and y.troops.units.is_empty() and y.troops._fallen.is_empty() and y.beasts.cocoons.is_empty() and y.beasts.beast == null and y.court.people.is_empty() and y.stations.is_empty() and y.holds.get_child_count() == 0 and YornWar.live.is_empty(), "in town nothing of it is left")
	check(g.guard == null and not g.boss_fight and not g.enemies.any(func(o): return is_instance_valid(o) and o.has_meta("goals")), "no bar, no fight, nobody still marching")
	print("a frame of it, with a war band in an outpost: %.2f ms on average, %.2f at worst" % tick)
	Saves.delete_slot(5)
	print("YORNALLTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()


## open plateau ground at least so far from Cinderwatch, with you standing on it
func _open_ground(r0: float) -> Vector2:
	for r in range(int(r0), 400, 10):
		for k in 24:
			var q := W + Vector2.from_angle(k * TAU / 24.0) * r
			if [Vector2.ZERO, Vector2(16, 0), Vector2(24, 0)].all(func(o): return YornWar.open_at(q.x + o.x, q.y + o.y)) and not g.wild.is_wall(q.x, q.y):
				await go(q.x, q.y); return q
	return W


## the nearest ladder down from where you are: what Shattered.climb wants
func _ladder() -> Dictionary:
	var best := {}; var bd := INF
	for dz in range(-60, 61):
		for dx in range(-60, 61):
			var lx := floori(p.x) + dx; var lz := floori(p.z) + dz; var d: Vector2i = g.wild.ladder_at(lx, lz)
			if d != Vector2i.ZERO and dx * dx + dz * dz < bd: bd = dx * dx + dz * dz; best = {"x": lx, "z": lz, "dir": d, "down": true}
	return best


## yornhearts in your bags: all of them, or one kind
func _hearts(id := "") -> int:
	var s := 0; var M: Dictionary = p.mats
	for k in M: if (k == id) if id != "" else ("gemheart" in str(k)): s += int(M[k])
	return s


## [average, worst]: what a frame of the war near you costs, in milliseconds
func _cost() -> Array:
	var sum := 0.0; var most := 0.0
	for i in 120:
		var t := Time.get_ticks_usec(); y.tick(0.0166); var d := (Time.get_ticks_usec() - t) / 1000.0
		sum += d; most = maxf(most, d)
		if i % 4 == 0: await get_tree().process_frame
	return [sum / 120.0, most]
