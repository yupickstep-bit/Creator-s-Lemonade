extends Node
## Fixes from the whole-game play-through (22 Dec 2026, batch 1: fights, balance, monsters, Depths progress):
## your deepest floor only counts real Depths floors (not the wild's or a gate's level, not a death out there), a gate
## death is named for the gate, the first named boss is beatable, Floor 10 is cried when it falls, shots hit what
## the crosshair is on (a fleeing gnome 8 m away), slimes don't melt a new character, the plains ramp more gently with
## no Golems/Burrowers/Gazers near town, water near town is gentle and keeps out of quiet ground, nothing outruns your
## sprint, fists follow your level, a starting weapon and a shop that fits it, riding beats sprinting, and a gnome's stash.
## Run: -- --playfixtest
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


## wait s seconds of the game's clock (at most 12 s for real)
func wait_game(s: float) -> void:
	var t0: float = g.time; var r0 := Time.get_ticks_msec()
	while g.time - t0 < s and Time.get_ticks_msec() - r0 < 12000:
		await get_tree().process_frame


func mon(body: String) -> Dictionary:
	for m in DB.MONS:
		if m.body == body and not m.get("boss", false) and not m.get("elder", false) and str(m.get("el", "")) == "": return m
	return {}


func clear_foes() -> void:
	for e in g.enemies.duplicate():
		g.enemies.erase(e); e.queue_free()
	for q in g.pshots.duplicate():
		q.mesh.queue_free(); g.pshots.erase(q)
	for q in g.eshots.duplicate():
		q.mesh.queue_free(); g.eshots.erase(q)
	for h in g.hazards.duplicate():
		h.mesh.queue_free(); g.hazards.erase(h)


## an open round room round you on this Depths floor
func arena() -> void:
	var p = g.player
	var D = g.dun
	var c := int(D.N / 2)
	for j in range(c - 12, c + 13):
		for i in range(c - 12, c + 13):
			if Vector2(i - c, j - c).length() <= 12.0:
				D.map[j * D.N + i] = 0
				D.door_at.erase(j * D.N + i)
	p.x = c + 0.5; p.z = c + 0.5


## look straight at a point (yaw and pitch, as the mouse would)
func look_at_pt(x: float, y: float, z: float) -> void:
	var p = g.player
	var ht := Vector2(x - p.x, z - p.z).length()
	p.yaw = atan2(-(x - p.x), -(z - p.z)); p.pitch = atan2(y - Player.EYE, ht)
	p.rotation = Vector3(p.pitch, p.yaw, 0.0)


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	g.talk_ui.no_intros = true
	await frames(3)
	var p = g.player
	# ---- a starting weapon, and a Weaponsmith that fits a new character
	var w0 = p.hot[0]
	check(w0 is Dictionary and w0.get("cat", "") == "atk" and int(w0.rar) == 0 and str(w0.mod) == "", "a new character starts with a plain %s (data/start.json)" % (str(w0.name) if w0 is Dictionary else "nothing"))
	var stock: Array = Forge.shop_stock(g, "weaponsmith")
	var top := 0.0; var names := []
	for o in stock:
		top = maxf(top, float(o.it.get("dmg", 0.0)) / maxf(0.1, float(o.it.get("cd", 1.0))))
		names.append("%s %.0f/%.2fs" % [o.it.name, float(o.it.dmg), float(o.it.get("cd", 1.0))])
	print("  stock: ", ", ".join(names))
	check(not stock.is_empty() and top < 60.0, "a level-1 character's Weaponsmith stock is made for them (%d pieces, best %.0f damage a second; a 105-116 blade was on offer)" % [stock.size(), top])
	# ---- 1. the wild's and gates' levels are not Depths floors; dying out there clears nothing
	var best0 := maxi(1, int(g.prog.get("best", 0)))   # (a new character's record is floor 1)
	g.enter_wild(); await frames(3)
	p.hp = 0.0; g.floor_n = 48
	g.die(); await frames(2)
	check(int(g.prog.get("best", 0)) <= best0 and int(Saves.load_prog(5).get("best", 0)) <= best0 and g.best_floor <= best0, "dying in the wild at level 48 leaves your deepest floor at %d (%d)" % [best0, int(Saves.load_prog(5).get("best", 0))])
	check(int(g.life.get("maxFloor", 0)) <= maxi(1, best0), "and your record of floors reached (%d)" % int(g.life.get("maxFloor", 0)))
	g.enter_wild(); await frames(3)
	var GT = g.gates
	var Q: Dictionary = GT.make_gate(p.x + 6.0, p.z, "B", "")
	GT.enter(Q); await frames(4)
	check(g.in_cave and g.cave.has("gate"), "into a Rank B gate (level %d)" % int(Q.lv))
	g.save_now()
	check(int(Saves.load_prog(5).get("best", 0)) <= best0, "saving inside a gate leaves your deepest floor alone (%d)" % int(Saves.load_prog(5).get("best", 0)))
	p.hp = 0.0
	g.die(); await frames(2)
	check(int(g.prog.get("best", 0)) <= best0 and g.best_floor <= best0, "dying in a gate leaves it too (%d)" % int(g.prog.get("best", 0)))
	check(str(g.death_msg[0]).contains("gate") and not str(g.death_msg[0]).contains("cave"), "a gate death is named for the gate: \"%s\"" % str(g.death_msg[0]))
	var gl: Array = g.graves.list()
	check(gl.is_empty() or str(gl[-1].where).contains("gate"), "and so is the sack left behind")
	# ---- 3/4. the first named boss: beatable, and its trophy message doesn't crash
	g.floor_n = 5; g.leave_town(5); await frames(3)
	var gb = g.guard
	check(gb != null and is_instance_valid(gb) and gb.max_hp < 5000.0 and gb.dmg < 35.0, "floor 5's named boss is gentler (%.0f health, %.1f damage; was 6534 / 65.5)" % [gb.max_hp if gb else 0.0, gb.dmg if gb else 0.0])
	check(not g.msgs.any(func(m): return str(m.t).contains("HUGE")), "and not called HUGE")
	if gb != null:
		var trophies: Dictionary = g.prog.get("trophies", {}).duplicate()
		g.prog.trophies = {}
		gb.hp = 0.0
		await wait_game(3.2)
		check(g.msgs.any(func(m): return str(m.t).begins_with("A trophy of")), "its trophy message shows (the freed boss is not held by the message)")
		g.prog.trophies = trophies
	# ---- 5. Floor 10 is cried when its guardian falls, not on arrival
	g.prog.erase("rGateTold")
	g.deep.on_floor(10, 9)
	check(not g.prog.has("rGateTold"), "arriving on floor 10 does not cry it cleared")
	g.deep.on_cleared(10)
	check(g.prog.has("rGateTold"), "its guardian falling does")
	# ---- 6. shots hit what the crosshair is on: a fleeing gnome 8 m away
	g.floor_n = 3; g.start_floor(); await frames(3)
	clear_foes(); arena(); await frames(2)
	var bow := DB.make_weapon(DB.WEAPONS.filter(func(x): return x.pat == "bow")[0], 3, 0)
	bow.traits = []; bow.mod = ""; bow.ench = []; bow.elems = []
	var gn = g.spawn(mon("gnome"), p.x + 8.0, p.z)
	gn.dormant = false; gn.aggro = true; gn.aware_t = 5.0; gn.hp = 1e6; gn.max_hp = 1e6; gn.cd = 99.0
	var hits := 0; var shots := 14
	for k in shots:
		if gn.hp <= 0.0 or not is_instance_valid(gn): break
		if Vector2(gn.x - p.x, gn.z - p.z).length() < 6.0 or Vector2(gn.x - p.x, gn.z - p.z).length() > 10.0:
			var a := randf() * TAU
			gn.x = p.x + cos(a) * 8.0; gn.z = p.z + sin(a) * 8.0
		gn.cd = 99.0
		await frames(4)
		look_at_pt(gn.x, gn.eye_y(g.time), gn.z)
		var h0: float = gn.hp
		g.player_fire(bow)
		for i in 60:
			await frames(1)
			if gn.hp < h0 or g.pshots.is_empty(): break
		if gn.hp < h0: hits += 1
	check(hits * 2 >= shots, "with the crosshair on a fleeing gnome 8 m away, %d of %d arrows hit (was 0 of 41)" % [hits, shots])
	clear_foes()
	# ---- 7. a floor-1 slime no longer melts a new character
	g.floor_n = 1; g.start_floor(); await frames(3)
	clear_foes(); arena(); await frames(2)
	var sl = g.spawn(mon("slime"), p.x + 1.0, p.z)
	sl.dormant = false; sl.aggro = true; sl.hp = 1e6; sl.max_hp = 1e6
	var AC: Dictionary = DB.mt("acid", {})
	var dps: float = sl.dmg * sl.touch_k / float((DB.mt("touch", {}) as Dictionary).get("every", 0.9)) + sl.dmg * float(AC.get("hit", 1.0)) / (float(sl.m.rate) * sl.rate_k)
	check(dps <= 6.0, "a floor-1 slime's touch and acid do at most %.1f a second (was about 14, before its pools)" % dps)
	p.hp = 100.0; p.max_hp = 100.0; p.inv = 0.0; p.pT = 0.0; p.pd = 0.0
	await wait_game(6.0)
	check(p.hp > 55.0, "a fresh character standing still by a floor-1 slime, in its pools, for 6 s still has %.0f of 100 (it died in 5.6-6.6 s)" % p.hp)
	clear_foes()
	# ---- 10. nothing outruns your sprint
	var rt = g.spawn(mon("rat"), p.x + 6.0, p.z)
	rt.dormant = false; rt.aggro = true; rt.spd = 9.0; rt.cd = 99.0
	var x0: float = rt.x; var z0: float = rt.z; var t0: float = g.time
	await wait_game(0.6)
	var v: float = Vector2(rt.x - x0, rt.z - z0).length() / maxf(0.01, g.time - t0)
	check(v <= DB.mv("move_cap", 99.0) * 1.05 + 0.1, "a monster pushed to speed 9 still covers only %.2f m/s (sprint %.2f)" % [v, Player.SPEED * 1.55])
	clear_foes()
	# ---- the gnome's stash
	var c0: int = g.pickups.filter(func(q): return q.kind == "coin").size()
	var sg = g.spawn(mon("gnome"), p.x + 2.0, p.z)
	sg.hp = 0.0
	await frames(3)
	var c1: int = g.pickups.filter(func(q): return q.kind == "coin").size()
	check(c1 > c0, "a gnome run down drops its stash (%d coin piles)" % (c1 - c0))
	# ---- damage numbers sit off the target
	var tg = g.spawn(mon("goblin"), p.x + 3.0, p.z)
	tg.dormant = false; tg.hp = 1e6; tg.max_hp = 1e6
	look_at_pt(tg.x, tg.eye_y(g.time), tg.z)
	var nf: int = g.fx.size()
	g.hit(tg, 30.0, bow)
	var num = null
	for f in g.fx.slice(nf):
		if f.kind == "num": num = f.node
	check(num != null and Vector2(num.position.x - tg.x, num.position.z - tg.z).length() > tg.cr + 0.1 and num.font_size <= 24, "a damage number is beside the foe, not over it (font %d)" % (num.font_size if num else 0))
	var n0: int = g.fx.size()
	g.pop_text(tg, "DODGE", Color.WHITE); g.pop_text(tg, "DODGE", Color.WHITE)
	check(g.fx.size() - n0 <= 1, "DODGE shows at most once in a short while")
	clear_foes()
	# ---- 18. a body (or a shot) the camera is inside fades instead of filling the screen
	var bg = g.spawn(mon("golem"), p.x + 3.0, p.z)
	bg.dormant = true
	await frames(2)
	if bg.look != null and not bg.look.meshes.is_empty():
		var cam: Camera3D = get_viewport().get_camera_3d()
		bg.global_position = Vector3(cam.global_position.x + 0.2, bg.global_position.y, cam.global_position.z)   # the camera stands inside it
		bg._cam_fade(g)
		var tr: float = (bg.look.meshes[0] as GeometryInstance3D).transparency
		check(tr > 0.5, "a golem the camera is inside fades out (%.2f see-through)" % tr)
		bg.global_position.x += 8.0
		bg._cam_fade(g)
		tr = (bg.look.meshes[0] as GeometryInstance3D).transparency
		check(tr < 0.05, "and is solid again 8 m off (%.2f)" % tr)
	clear_foes()
	# ---- 11. fists follow your level, not the land's
	g.enter_town(false); await frames(2)
	g.enter_wild(); await frames(3)
	g.floor_n = 72
	p.hot[0] = null; p.sync_hands()
	var plv := int(Skills.sk(g).get("L", 1))
	check(p.fists() and is_equal_approx(float(p.weapons[0].dmg), float(DB.make_fist(plv).dmg)) and float(p.weapons[0].dmg) < 12.0, "a level-%d character's fists do %.1f in a level-72 land" % [plv, float(p.weapons[0].dmg)])
	# ---- 8. the plains ramp gently, and the heavy bodies stay away from town
	var lv_n := Wild.level_at(3150, 2500)
	check(lv_n <= 6, "700 m north of Aldmoor the wild is level %d (was 10)" % lv_n)
	var late := ["golem", "worm", "eye"]
	var near_ok := true
	for b in late:
		for m in DB.MONS.filter(func(x): return x.body == b):
			if StartArea.pool_ok(m, 3150, 2500): near_ok = false
	check(near_ok, "no Golem, Burrower or Gazer may come there")
	# ---- 9. water near town: gentle and few, none on quiet ground, crabs don't web
	var SA := StartArea.aqua(2440, 2610)
	check(not SA.is_empty() and int(SA.max) <= 2 and not ("shark" in SA.kinds) and not ("eel" in SA.kinds), "the level-%d plains lake 750 m out sends at most %d, of %s" % [Wild.level_at(2440, 2610), int(SA.get("max", 0)), str(SA.get("kinds", []))])
	check(g.myth.aqua_def("crab").get("kit", []) == ["single"], "an Ironclaw Crab has its own attack, not the spider's web")
	var zc := Vector2(3114, 3229)
	if SafeZone.near(g, zc.x, zc.y):
		p.x = zc.x; p.z = zc.y
		var cr = g.myth.aqua_spawn("crab", zc.x + 1.0, zc.y + 1.0, 1)
		g.myth.rip_t = 0.0; g.myth.aqua_tick(0.1)
		await frames(1)
		check(not is_instance_valid(cr) or not (cr in g.enemies), "a water monster on Lower Aldmoor's quiet ground swims off")
	# ---- 17. riding is clearly faster than sprinting
	check(1.45 * Mounts.ride_k() * Player.SPEED >= 1.5 * Player.SPEED * 1.55 - 0.05, "the slowest horse rides at %.1f m/s against a %.2f m/s sprint" % [1.45 * Mounts.ride_k() * Player.SPEED, Player.SPEED * 1.55])
	Saves.delete_slot(5)
	print("PLAYFIXTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
