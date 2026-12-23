extends Node
## The bosses of the Depths: their health by floor (data/monsters.json _tune.boss_hp), the Colossus waking stage by stage
## as you fight it (stages 1-5 on floor 10, 6-10 on floor 20, fully awake below), and the ending when it falls on floor 20.
## Run: -- --bosstest
const DT := 0.05
var g
var fails := 0


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


## the game's own frames, by hand
func run(secs: float, until := Callable()) -> bool:
	for i in ceili(secs / DT):
		heal(); g._process(DT)
		if i % 10 == 9: await get_tree().process_frame
		if until.is_valid() and until.call(): return true
	return false


func floor_at(f: int) -> void:
	seed(f)   # (the same dungeon each time, and never a Mob Rush)
	g.floor_n = f; g.start_floor(); await frames(1)


## health enough for any of it (put on again every frame: a level or a rank works it out anew)
func heal() -> void: g.player.max_hp = 1e6; g.player.hp = 1e6


func kind(f: int) -> String: return "colossus" if f % 10 == 0 else ("named" if f % 5 == 0 else "lord")


## what the Colossus's parts are made of
func part(nm: String) -> String:
	var m: MeshInstance3D = MegaArt.part(g.extras.colo.g, nm)
	return m.get_surface_override_material(0).resource_name


## the stones it has shaken loose go: they fight on their own
func alone(e) -> void:
	for o in g.enemies.duplicate(): if o != e: g.enemies.erase(o); o.queue_free()


## awake and between two moves, its next one far off
func idle(C: Dictionary) -> void:
	await run(6.0, func(): return C.st == "idle"); C.cd = 99.0


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	g.talk_ui.no_intros = true
	await frames(3)
	g.set_process(false); g.autosave_t = 1e12
	var p = g.player
	_table()
	await _floors()
	await _crowds()
	await _rush()
	await _hall(p)
	await _waking(p)
	await _ending()
	Saves.delete_slot(5)
	print("BOSSTEST OK (%d failed)" % fails)
	get_tree().quit(1 if fails else 0)


# ---------------------------------------------------------------- the table

func _table() -> void:
	var last := {}; var top := 0.0; var bad: Array = []; var under: Array = []
	for f in range(1, 201):   # past the table's last points too: the Depths have no end
		var k := kind(f); var h: float = DB.boss_hp(k, f)
		if h <= float(last.get(k, 0.0)): bad.append(f)
		if f % 5 == 0 and h <= top: under.append(f)
		last[k] = h; top = maxf(top, h)
	check(bad.is_empty(), "each kind of boss has more health the deeper it stands, floors 1-200 (%s)" % str(bad))
	check(under.is_empty(), "and every boss on a 5th floor has more than every boss before it (%s)" % str(under))


func _floors() -> void:
	g.leave_town(1)
	var wrong: Array = []; var dm := {}; var S: Dictionary = {}
	for f in [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 15, 19, 20, 25, 30, 40, 45, 50, 60, 70, 80, 85, 90, 95, 100]:
		await floor_at(f)
		var e = g.guard
		if e == null or absf(e.max_hp - DB.boss_hp(kind(f), f)) > 1.0 or e.hp != e.max_hp: wrong.append(f)
		if e != null: dm[f] = e.dmg
		if g.extras.colo != null: S[f] = g.extras.colo.t if is_instance_valid(g.extras.colo.g) else -1
	check(wrong.is_empty(), "the boss who stands on a floor has the table's health (%s)" % str(wrong))
	check(S == {10: 1, 20: 6, 30: 10, 40: 10, 50: 10, 60: 10, 70: 10, 80: 10, 90: 10, 100: 10}, "the Colossus begins at stage 1 on floor 10, 6 on floor 20, and is fully awake below (%s)" % str(S))
	var steps: Array = []
	for q in [[1, 2], [2, 3], [3, 4], [4, 6], [6, 7], [7, 8], [8, 9]]: steps.append(snappedf(pow(dm[q[1]] / dm[q[0]], 1.0 / (q[1] - q[0])), 0.01))
	check(steps.all(func(s): return s > 1.05 and s < 1.33) and steps.slice(3).all(func(s): return s < 1.25), "the lords' blows grow evenly over the first floors, with no step after the fourth: times %s a floor" % str(steps))


## who lives on a floor: about as many to a room as can take turns with you, few of them Elders, and all of them together worth
## as much as the crowd that stood there before (floor 18 threw up to 14 into one room, seven in ten of them Elders)
func _crowds() -> void:
	for q in [[3, 1], [7, 1], [17, 1], [18, 1], [18, 2], [18, 3]]:   # floor, seed (none of them a Mob Rush)
		var f: int = q[0]; g.floor_n = f; seed(q[1]); g.start_floor(); await frames(1)
		var L: Array = g.enemies.filter(func(e): return e.worth > 1.0)
		var most := 0; var eld: int = L.filter(func(e): return e.m.get("elder", false)).size()
		for R in g.dun.rooms: most = maxi(most, L.filter(func(e): return Rect2(R.x, R.z, R.w, R.h).has_point(Vector2(e.x, e.z))).size())
		var sum: float = L.reduce(func(s, e): return s + e.worth, 0.0)
		check(L.size() >= 12 and L.size() <= 15 and most <= 5 and eld <= 3 and absf(sum - minf(30.0, 5 + roundi(f * 3.5))) < 0.1, "floor %d: %d monsters, at most %d in a room, %d Elders, worth %.1f" % [f, L.size(), most, eld, sum])


## a Mob Rush's champion is one of the eight named bosses, drawn by lot: its health goes by the floor, not by the draw
func _rush() -> void:
	var X = g.extras; var got: Array = []; var who := {}
	for f in [11, 19, 28]:
		g.floor_n = f; g._clear(); X.rush_floor(); g._floor_done(DB.biome_of(f)); await frames(1)
		var hs := {}
		for i in 16:
			alone(null)
			X.rush = {"wave": 3, "queue": 0, "t": 0.0, "boss": false, "done": false}; X.rush_tick(DT)
			hs[roundi(g.guard.max_hp)] = 1; who[g.guard.m.name] = 1
		got.append(hs.keys())
	check(who.size() > 3 and got.all(func(L): return L.size() == 1) and got[0][0] < got[1][0] and got[1][0] < got[2][0], "a Mob Rush's champion has its floor's health whichever of %d it is: floors 11, 19 and 28 %s" % [who.size(), got])


# ---------------------------------------------------------------- a lord's hall

## it sleeps while you look in from the passage, wakes as you step inside (or shoot it), and once shut its doors still let you in
func _hall(p) -> void:
	await floor_at(2)
	var R = g.extras.boss_room; var e = g.guard
	var d: Dictionary = g.dun.doors.filter(func(q): return q.room == R)[0]
	var at := Vector2(d.x + 0.5, d.z + 0.5)
	var way := (at - Vector2(clampf(at.x, R.x, R.x + R.w), clampf(at.y, R.z, R.z + R.h))).normalized()   # out of the hall
	var stand := func(m: float) -> void: p.x = at.x + way.x * m; p.z = at.y + way.y * m
	alone(e); e.x = at.x - way.x * 3.0; e.z = at.y - way.y * 3.0
	stand.call(1.0); await run(0.6)
	check(d.open > 0.9 and g.dun.los(e.x, e.z, p.x, p.z) and e.dormant and not d.lock, "a lord sleeps on while you look in through its doorway")
	e.flash = 0.1; await run(0.1)
	check(not e.dormant and d.lock, "shot from there it wakes, and its doors shut")
	e.stunT = 99.0; stand.call(2.5); await run(1.0)
	var was: float = d.open
	stand.call(1.0); await run(0.4)
	check(was < 0.1 and d.open > 0.5, "from outside they let you in")
	g.extras.lock_boss_doors(false); e.dormant = true; e.stunT = 0.0; stand.call(-1.0); await run(1.0)
	check(not e.dormant and d.lock and d.open < 0.1, "stepping in wakes it, and they slam behind you")


# ---------------------------------------------------------------- the Colossus wakes as you fight it

func _waking(p) -> void:
	for f in [10, 20]:
		await floor_at(f)
		var C: Dictionary = g.extras.colo; var e = g.guard; var first: int = C.t
		p.x = 22.5; p.z = 21.5
		await run(0.5)
		check(C.st == "wake" and g.boss_fight, "floor %d: it wakes as you come near" % f)
		var song: String = g.soundtrack.natural()
		check(song == ("final" if f == 20 else "colossus"), "floor %d: the song of its fight (%s)" % [f, song])
		await idle(C)
		var parts: Array = Extras.COLO_PARTS
		for t in range(first, first + 5):
			if t > first:
				# its marks, shots and shock wave are on you as the blow lands that wakes it
				alone(e)
				e.hp = e.max_hp * (1.0 - (t - first) / 5.0) - 1.0
				g.hz({"x": p.x, "z": p.z, "R": 2.0, "t": 0.3, "dmg": 50.0, "el": "", "src": e, "c": "#ff5a2a"})
				g.e_proj(e, Vector3(p.x, 1.0, p.z - 1.0), Vector3(0, 0, 2.0), {})
				g.extras._colo_wave(p.x, p.z - 1.0, 3.0, 0.2)
				C.cd = 99.0
				await run(DT)
				var hp0: float = p.hp; var beat := 0.0
				check(C.st == "wake", "floor %d: a fifth of its health gone, it stops and wakes further" % f)
				var bar: float = e.hp
				g.hit(e, 10.0, g.ABIT)
				while C.st == "wake" and beat < 3.0: g._process(DT); beat += DT
				await frames(1)
				check(p.hp >= hp0 and beat >= 1.1 and beat <= 1.6, "nothing of it hurts you for that beat (%.2f s)" % beat)
				check(e.hp < bar, "but your blow counts")
				C.cd = 99.0
			var on: Array = parts.filter(func(n): return part(n) == "mega_flesh")
			check(C.t == t and e.m.name == Extras.COLO_NAMES[t - 1] and on == parts.slice(0, t - 1) and C.P.has("wings") == (t == 10),
				"stage %d of 10: %s, %d parts awake%s" % [C.t, e.m.name, on.size(), " and its wings" if C.P.has("wings") else ""])
			# its new power is the first thing it does
			var ab: String = Extras.COLO_MOVE[t - 1]
			var d := 9.0 if ab in ["leap", "boulder"] else 6.0
			p.x = 22.5; p.z = 21.5
			alone(e)
			e.x = p.x; e.z = p.z - d; C.cd = 0.0
			await run(DT)
			check(C.st == "act" and C.ab == ab, "and it uses its new power first: %s (%s)" % [Extras.COLO_POW[t - 1][0], C.ab])
			await idle(C)
		e.hp = e.max_hp * 0.01
		await run(1.0)
		check(C.t == first + 4 and C.st != "wake", "floor %d: that is as far as it wakes there (%d)" % [f, C.t])
	# one blow, however strong, does not fell it before it is fully awake
	await floor_at(20)
	var D: Dictionary = g.extras.colo; var b = g.guard; var seen: Array = [D.t]
	p.x = 22.5; p.z = 21.5
	await run(0.5); await idle(D)
	b.hp = -1.0
	var t0 := 0.0
	while not D.dead and t0 < 12.0:
		heal(); g._process(DT); t0 += DT
		if D.t != seen[-1]: seen.append(D.t)
		if D.t == 10 and D.st == "idle": break
	check(not D.dead and seen == [6, 7, 8, 9, 10] and b.hp > 0.0, "a blow that would kill it wakes it through every stage first (%s, %.1f s)" % [str(seen), t0])


# ---------------------------------------------------------------- the end of the story

## the last blow, and the seconds after it. True if the ending's pages opened
func fell(f: int) -> bool:
	await floor_at(f)
	if g.extras.colo != null: g.extras.colo.t = g.extras.colo.top
	g.guard.dormant = false; g.guard.hp = 0.0
	await run(4.0, func(): return g.pages.on)
	return g.pages.on


func _ending() -> void:
	g.prog.erase("endless"); g.quests.ach().erase("f50"); g.life.erase("endless"); g.life.maxFloor = 19
	check(not await fell(10) and not g.prog.has("endless"), "no ending on floor 10")
	check(not await fell(19) and not g.prog.has("endless"), "none on floor 19")
	check(await fell(20), "the Colossus falls on floor 20: the ending's pages")
	check(g.pages.txt.text.contains("twentieth floor") and not g.stairs_sealed and g.extras.colo.dead, "they name the twentieth floor, and the stairs are open")
	check(not g.story.lines().any(func(l): return "boss waits" in l[1]), "and the tracker no longer says that a big boss waits")
	var off: Array = []
	for b in g.extras.colo.bits:
		var y0 := INF; var y1 := -INF; var V: PackedVector3Array = b.m.mesh.get_faces()
		for i in range(0, V.size(), 5):
			var y: float = (b.m.global_transform * V[i]).y
			y0 = minf(y0, y); y1 = maxf(y1, y)
		if y0 > 0.4 or y0 < -0.4: off.append("%s %.1f to %.1f m" % [b.m.name, y0, y1])
	check(off.is_empty(), "by then its pieces lie on the floor, none hangs in the air or sinks into it (%s)" % str(off))
	g.pages.next(); g.pages.next(); g.pages.next()
	check(not g.pages.on and int(g.prog.get("endless", 0)) == 1 and g.msgs.any(func(m): return "Endless" in m.t), "then Endless mode opens")
	await run(1.5)
	check(g.quests.ach().has("f50"), "and Legend of the Depths is yours, there and then")
	check(not await fell(20) and not await fell(30), "it plays once")
	# nothing that happens in the seconds before the pages open takes them from you
	for q in [["you die", func(): g.die()], ["you leave the game", func(): g.save_now(); g.to_title(); await run(4.0); g.continue_game(5)]]:
		g.prog.erase("endless"); await floor_at(20); g.extras.colo.t = g.extras.colo.top; g.guard.dormant = false; g.guard.hp = 0.0
		await run(1.0); var early: bool = g.pages.on or not g.prog.has("end_due")
		await q[1].call(); await run(8.0, func(): return g.pages.on)
		check(not early and g.pages.on and not g.in_title and g.death_t <= 0.0 and not g.prog.has("end_due"), "%s before the ending's pages open: they come when you are back" % q[0])
		g.pages.close(); await run(0.2)
	# below it the Depths go on
	await floor_at(21)
	check(g.guard != null and int(g.prog.best) >= 21 and g.extras.elevator != null, "the floors below 20 are open, and the lift")
	g.prog.cleared = 100; g.prog.best = 100; g.enter_town(false); g.enter_wild()
	var L: Array = g.story.lines().filter(func(l): return "Colossus" in l[1])
	check(L.size() == 1 and "floor 110" in L[0][1], "the tracker names the next Colossus, however deep (%s)" % str(L))
	# a save from before, already past floor 20, that never saw the end
	g.prog.erase("endless"); g.prog.best = 47; g.prog.cleared = 46; g.best_floor = 47
	g.leave_wild(); g.enter_town(false); g.save_now()
	g.continue_game(5); await frames(3)
	check(g.in_town and int(g.prog.best) == 47 and not g.prog.has("endless"), "a save from before, on floor 47, loads as it was")
	seed(47); g.leave_town(47); await frames(1)
	check(g.guard != null and g.floor_n == 47, "and goes on from there")
	check(not await fell(45), "a named boss is not the end")
	check(await fell(50), "it sees the ending the next time it fells a Colossus")
	g.pages.close(); await run(0.2)
	check(not await fell(20), "and once only")
